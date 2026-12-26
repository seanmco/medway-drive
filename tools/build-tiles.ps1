param([string]$Pbf, [string]$Out, [string]$Cache = (Join-Path $env:TEMP "medway-lidar"), [string]$OsZip = "")
# Cuts Medway out of an OpenStreetMap .osm.pbf extract (e.g. Geofabrik's kent-latest.osm.pbf)
# and writes 1 km tiles as JSON for the Godot game.
# Usage: powershell -ExecutionPolicy Bypass -File tools\build-tiles.ps1 -Pbf C:\path\kent-latest.osm.pbf -Out C:\path\game\data\tiles
$ErrorActionPreference = 'Stop'
$lidarSrc = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'lidar.cs')) -replace '(?m)^using [^;]+;', ''
Add-Type -ReferencedAssemblies System.Web.Extensions, System.Drawing, System.IO.Compression, System.IO.Compression.FileSystem -TypeDefinition (@'
using System;
using System.Net;
using System.Threading.Tasks;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Text;
using System.Web.Script.Serialization;

class PB {
  public byte[] b; public int p, end;
  public PB(byte[] b, int s, int e) { this.b = b; p = s; end = e; }
  public bool More { get { return p < end; } }
  public ulong V() { ulong r = 0; int sh = 0; while (true) { byte x = b[p++]; r |= (ulong)(x & 0x7f) << sh; if ((x & 0x80) == 0) return r; sh += 7; } }
  public long S() { ulong v = V(); return (long)(v >> 1) ^ -(long)(v & 1); }
  public int Key(out int wt) { ulong k = V(); wt = (int)(k & 7); return (int)(k >> 3); }
  public PB Sub() { int len = (int)V(); var s = new PB(b, p, p + len); p += len; return s; }
  public string Str() { int len = (int)V(); var s = Encoding.UTF8.GetString(b, p, len); p += len; return s; }
  public void Skip(int wt) { if (wt == 0) V(); else if (wt == 1) p += 8; else if (wt == 2) { int l = (int)V(); p += l; } else if (wt == 5) p += 4; else throw new Exception("wire type " + wt); }
  public List<long> Packed(bool zig, bool delta) {
    var s = Sub(); var r = new List<long>(); long acc = 0;
    while (s.More) { long v = zig ? s.S() : (long)s.V(); if (delta) { acc += v; r.Add(acc); } else r.Add(v); }
    return r;
  }
}

public static class TileBuilder {
  const double LAT0 = 51.39, LON0 = 0.53, LATM = 110540.0;
  static readonly double LONM = 111320.0 * Math.Cos(LAT0 * Math.PI / 180.0);
  const double S = 51.315, W = 0.420, N = 51.490, E = 0.735, MARGIN = 0.012;
  const int TILE = 1000;
  static readonly HashSet<string> KEEP = new HashSet<string> {"highway","name","ref","oneway","lanes","building","height","building:levels","landuse","natural",
    "leisure","waterway","railway","tunnel","bridge","area","sidewalk","service","amenity","layer","water","junction","maxspeed","surface","tunnel:name","bridge:name",
    "roof:shape","roof:colour","building:colour","building:material","roof:levels","roof:material","shop","min_height","building:min_level","access","historic","tourism","man_made","healthcare"};

  static Dictionary<string, List<object>> tiles = new Dictionary<string, List<object>>();
  static List<object> global = new List<object>();
  static Dictionary<long, long> nodes = new Dictionary<long, long>(3000000);
  static Dictionary<long, List<int[]>> wayGeom = new Dictionary<long, List<int[]>>();
  static Dictionary<long, List<List<int[]>>> wayCut = new Dictionary<long, List<List<int[]>>>();   // ways that run off the map edge
  static int nWays = 0, nRels = 0;
  static List<List<int[]>> coast = new List<List<int[]>>();
  static List<List<int[]>> waterPolys = new List<List<int[]>>();
  static List<List<int[]>> riverPolys = new List<List<int[]>>();   // rivers mapped as areas (above the coastline)
  static List<List<int[]>> riverLines = new List<List<int[]>>();

  // ---------- road and rail heights: bridges, ramps, tunnels ----------
  class NL { public Dictionary<string, object> t; public List<long> refs; public bool rail, bridge, tunnel, hidden, seed, deep; public double grade, H, D; }
  static List<NL> net = new List<NL>();
  static List<object[]> pois = new List<object[]>();   // named shops, pubs, sights mapped as single points
  static Dictionary<long, double> height = new Dictionary<long, double>();
  static readonly HashSet<string> PATHS = new HashSet<string> { "footway", "path", "cycleway", "steps", "bridleway", "corridor" };
  static readonly HashSet<string> NOSEED = new HashSet<string> { "proposed", "construction", "abandoned", "disused", "razed" };

  static int[] P(long id) { long v; if (!nodes.TryGetValue(id, out v)) return null; return new int[] { (int)(v >> 32), (int)(v & 0xffffffff) }; }
  static long NodeKey(NL n, long id) { return id * 2 + (n.rail ? 1 : 0); }   // road and rail are separate networks

  static byte[] wgrid; static int wgw, wgh; static double wgx0, wgz0;
  static bool InPoly(List<int[]> r, double x, double z) {
    bool c = false;
    for (int i = 0, j = r.Count - 1; i < r.Count; j = i++) {
      double xi = r[i][0], zi = r[i][1], xj = r[j][0], zj = r[j][1];
      if ((zi > z) != (zj > z) && x < (xj - xi) * (z - zi) / (zj - zi) + xi) c = !c;
    }
    return c;
  }
  static bool IsWater(double xdm, double zdm) {   // decimetre coordinates
    int cx = (int)((xdm / 10.0 - wgx0) / CELL), cz = (int)((zdm / 10.0 - wgz0) / CELL);
    if (wgrid != null && cx >= 0 && cz >= 0 && cx < wgw && cz < wgh && wgrid[cz * wgw + cx] == 1) return true;
    foreach (var p in waterPolys) if (InPoly(p, xdm, zdm)) return true;
    return false;
  }
  static bool Cross(int[] a, int[] b, int[] c, int[] d) {
    Func<int[], int[], int[], double> o = (p, q, r) => (double)(q[0] - p[0]) * (r[1] - p[1]) - (double)(q[1] - p[1]) * (r[0] - p[0]);
    double d1 = o(c, d, a), d2 = o(c, d, b), d3 = o(a, b, c), d4 = o(a, b, d);
    return ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) && ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0));
  }

  static void Elevate() {
    // classify
    foreach (var n in net) {
      string hw = Tag(n.t, "highway"), tun = Tag(n.t, "tunnel"), br = Tag(n.t, "bridge");
      n.bridge = br != null && br != "no";
      n.tunnel = tun != null && tun != "no" && tun != "building_passage";
      n.hidden = n.tunnel && (n.rail || PATHS.Contains(hw ?? ""));   // rail tunnels and subways stay underground, unseen
      // Only the tunnel under the river is given a depth here. Most short "tunnels" are archways through a building, on
      // level ground; a real underpass is measured against the survey later (SetUnderpasses).
      n.deep = n.tunnel && !n.hidden && Tag(n.t, "name") == "Medway Tunnel";
      n.seed = !n.hidden && !NOSEED.Contains(hw ?? "") && !NOSEED.Contains(Tag(n.t, "railway") ?? "");
      if (n.rail) n.grade = 0.025;
      else if (hw.StartsWith("motorway") || hw.StartsWith("trunk")) n.grade = 0.045;
      else if (hw.StartsWith("primary") || hw.StartsWith("secondary")) n.grade = 0.055;
      else if (PATHS.Contains(hw)) n.grade = 0.12;
      else n.grade = 0.07;
    }
    // segment grid, to see what each bridge passes over
    var sg = new Dictionary<long, List<int[]>>();
    for (int li = 0; li < net.Count; li++) {
      var r = net[li].refs;
      for (int i = 0; i < r.Count - 1; i++) {
        int[] a = P(r[i]), b = P(r[i + 1]); if (a == null || b == null) continue;
        for (int cx = Math.Min(a[0], b[0]) / 500; cx <= Math.Max(a[0], b[0]) / 500; cx++)
          for (int cz = Math.Min(a[1], b[1]) / 500; cz <= Math.Max(a[1], b[1]) / 500; cz++) {
            long k = (long)cx * 100000 + cz; List<int[]> l; if (!sg.TryGetValue(k, out l)) { l = new List<int[]>(); sg[k] = l; } l.Add(new int[] { li, i });
          }
      }
    }
    int nb = 0, nt = 0;
    for (int li = 0; li < net.Count; li++) {
      var n = net[li]; if (!n.seed || !(n.bridge || n.tunnel)) continue;
      double len = 0, under = 0; bool water = false; var r = n.refs;
      for (int i = 0; i < r.Count - 1; i++) {
        int[] a = P(r[i]), b = P(r[i + 1]); if (a == null || b == null) continue;
        double L = Math.Sqrt(Math.Pow(a[0] - b[0], 2) + Math.Pow(a[1] - b[1], 2)) / 10.0; len += L;
        if (n.bridge) for (double s = 0; s <= L; s += 8) { double f = L > 0 ? s / L : 0; if (IsWater(a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f)) { water = true; break; } }
        if (n.bridge) foreach (var rl in riverLines) for (int k = 0; k < rl.Count - 1 && !water; k++) if (Cross(a, b, rl[k], rl[k + 1])) water = true;
        for (int cx = Math.Min(a[0], b[0]) / 500; cx <= Math.Max(a[0], b[0]) / 500; cx++)
          for (int cz = Math.Min(a[1], b[1]) / 500; cz <= Math.Max(a[1], b[1]) / 500; cz++) {
            List<int[]> l; if (!sg.TryGetValue((long)cx * 100000 + cz, out l)) continue;
            foreach (var e in l) {
              var o = net[e[0]]; if (e[0] == li || o.hidden || !o.seed && !o.rail) continue;
              long c0 = o.refs[e[1]], c1 = o.refs[e[1] + 1];
              if (c0 == r[i] || c0 == r[i + 1] || c1 == r[i] || c1 == r[i + 1]) continue;
              int[] c = P(c0), d = P(c1); if (c == null || d == null || !Cross(a, b, c, d)) continue;
              if (o.bridge) continue;
              if (n.tunnel && !n.deep && !o.tunnel && o.seed && Level(o) > Level(n) && (o.rail || !PATHS.Contains(Tag(o.t, "highway") ?? "")))
                underpasses.Add(new Underpass { n = n, at = len - L + L * Along(a, b, c, d), x = a[0] / 10.0 + (b[0] - a[0]) / 10.0 * Along(a, b, c, d), z = a[1] / 10.0 + (b[1] - a[1]) / 10.0 * Along(a, b, c, d), ux = (d[0] - c[0]) / 10.0, uz = (d[1] - c[1]) / 10.0 });
              under = Math.Max(under, o.rail || !PATHS.Contains(Tag(o.t, "highway") ?? "") ? 7.0 : 4.5);
            }
          }
      }
      if (n.bridge) {
        double H = 0;
        if (len > 60) H = 5.0;
        if (water) H = len > 150 ? Math.Min(24, Math.Max(8, 4 + len * 0.012)) : (len > 30 ? 4.0 : 0.6);
        H = Math.Max(H, under);
        int layer; if (int.TryParse(Tag(n.t, "layer") ?? "1", out layer) && layer >= 2 && H >= 4) H += 6.5 * (layer - 1);
        n.H = H; if (H > 0) nb++;
      } else { n.D = n.deep ? 11.0 : 0.0; if (n.D > 0) nt++; }
    }
    // A street or path mapped to a point along the deep tunnel, or where two pieces of it join, is overhead, not in it:
    // the depth leaves the tunnel only at its open ends.
    var pieces = new Dictionary<long, int>();
    foreach (var n in net) if (n.deep) {
      var once = new HashSet<long>();
      foreach (var id in n.refs) { long k = NodeKey(n, id); if (!once.Add(k)) continue; int o; pieces.TryGetValue(k, out o); pieces[k] = o + (id == n.refs[0] || id == n.refs[n.refs.Count - 1] ? 1 : 2); }
    }
    foreach (var kv in pieces) if (kv.Value > 1) overhead.Add(kv.Key);
    // graph
    var adj = new Dictionary<long, List<double[]>>();   // [toKey, length, grade, 1 in a tunnel]
    foreach (var n in net) {
      if (n.hidden) continue;
      for (int i = 0; i < n.refs.Count - 1; i++) {
        int[] a = P(n.refs[i]), b = P(n.refs[i + 1]); if (a == null || b == null) continue;
        double L = Math.Sqrt(Math.Pow(a[0] - b[0], 2) + Math.Pow(a[1] - b[1], 2)) / 10.0;
        long ka = NodeKey(n, n.refs[i]), kb = NodeKey(n, n.refs[i + 1]);
        List<object[]> ln; if (!links.TryGetValue(ka, out ln)) { ln = new List<object[]>(); links[ka] = ln; } ln.Add(new object[] { kb, L, n });
        if (!links.TryGetValue(kb, out ln)) { ln = new List<object[]>(); links[kb] = ln; } ln.Add(new object[] { ka, L, n });
        int rk; topRank.TryGetValue(ka, out rk); topRank[ka] = Math.Max(rk, Rank(n)); topRank.TryGetValue(kb, out rk); topRank[kb] = Math.Max(rk, Rank(n));
        List<double[]> l;
        if (!adj.TryGetValue(ka, out l)) { l = new List<double[]>(); adj[ka] = l; } l.Add(new double[] { kb, L, n.grade, n.tunnel ? 1 : 0 });
        if (!adj.TryGetValue(kb, out l)) { l = new List<double[]>(); adj[kb] = l; } l.Add(new double[] { ka, L, n.grade, n.tunnel ? 1 : 0 });
      }
    }
    // ramps: each structure holds its height and the network eases back to ground at its own gradient
    Func<bool, Dictionary<long, double>> spread = (up) => {
      var val = new Dictionary<long, double>();
      var pq = new SortedSet<Tuple<double, long>>();
      foreach (var n in net) {
        double v = up ? (n.bridge ? n.H : 0) : (n.deep ? n.D : 0);
        if (!n.seed || v <= 0) continue;
        foreach (var id in n.refs) { long k = NodeKey(n, id); double cur; if (!val.TryGetValue(k, out cur) || cur < v) { if (val.ContainsKey(k)) pq.Remove(Tuple.Create(cur, k)); val[k] = v; pq.Add(Tuple.Create(v, k)); } }
      }
      while (pq.Count > 0) {
        var top = pq.Max; pq.Remove(top);
        List<double[]> l; if (!adj.TryGetValue(top.Item2, out l)) continue;
        foreach (var e in l) {
          if (!up && e[3] == 0 && overhead.Contains(top.Item2)) continue;
          long to = (long)e[0]; double nv = top.Item1 - e[1] * e[2]; if (nv <= 0.05) continue;
          double cur; if (val.TryGetValue(to, out cur)) { if (cur >= nv) continue; pq.Remove(Tuple.Create(cur, to)); }
          val[to] = nv; pq.Add(Tuple.Create(nv, to));
        }
      }
      return val;
    };
    spreadNet = spread;
    var hp = spread(true); var hn = spread(false);
    riseRel = hp; depthRel = hn;
    foreach (var kv in hp) height[kv.Key] = kv.Value;
    foreach (var kv in hn) { double c; height.TryGetValue(kv.Key, out c); height[kv.Key] = c - kv.Value; }
    Console.WriteLine("raised bridges " + nb + ", tunnels " + nt + ", nodes off the ground " + height.Count);
  }

  static void EmitNet() {
    foreach (var n in net) {
      if (n.hidden) continue;
      var runs = new List<List<long>>(); var cur = new List<long>();
      foreach (var id in n.refs) { if (P(id) != null) cur.Add(id); else { if (cur.Count >= 2) runs.Add(cur); cur = new List<long>(); } }
      if (cur.Count >= 2) runs.Add(cur);
      for (int ri = 0; ri < runs.Count; ri++) {
        var run = runs[ri]; var pts = new List<int[]>(); var el = new List<int>();
        foreach (var id in run) {
          var p = P(id); if (pts.Count > 0 && Same(pts[pts.Count - 1], p)) continue;
          pts.Add(p); double h; height.TryGetValue(NodeKey(n, id), out h); el.Add((int)Math.Round(h * 10));
        }
        if (pts.Count < 2) continue;
        bool ps = n.tunnel && run[0] == n.refs[0], pe = n.tunnel && run[run.Count - 1] == n.refs[n.refs.Count - 1];
        AddLine(n.t, pts, el, ps, pe);
      }
    }
  }

  // ======================= Ordnance Survey OpenMap Local: buildings OSM is missing =======================
  static double[] Centroid(List<int[]> r) {
    double sx = 0, sz = 0; int n = r.Count - 1; if (n < 1) n = 1;
    for (int i = 0; i < n; i++) { sx += r[i][0]; sz += r[i][1]; }
    return new double[] { sx / n, sz / n };
  }
  static bool InPolyI(List<int[]> r, double x, double z) {
    bool c = false;
    for (int i = 0, j = r.Count - 1; i < r.Count; j = i++)
      if ((r[i][1] > z) != (r[j][1] > z) && x < (double)(r[j][0] - r[i][0]) * (z - r[i][1]) / (r[j][1] - r[i][1]) + r[i][0]) c = !c;
    return c;
  }

  /// Reads TQ_Building.shp straight out of the OS OpenMap Local zip and adds every building that
  /// OpenStreetMap does not already have (no overlap either way).
  public static string AddOsBuildings(string zipPath) {
    if (string.IsNullOrEmpty(zipPath) || !File.Exists(zipPath)) return ", no OS OpenMap Local file";
    const int G = 500;   // index cell, decimetres
    var grid = new Dictionary<long, List<int>>();
    for (int b = 0; b < osmBuildings.Count; b++) {
      var r = osmBuildings[b]; int x0 = int.MaxValue, z0 = int.MaxValue, x1 = int.MinValue, z1 = int.MinValue;
      foreach (var p in r) { x0 = Math.Min(x0, p[0]); x1 = Math.Max(x1, p[0]); z0 = Math.Min(z0, p[1]); z1 = Math.Max(z1, p[1]); }
      for (int cx = x0 / G - 1; cx <= x1 / G; cx++) for (int cz = z0 / G - 1; cz <= z1 / G; cz++) {
        long k = ((long)cx << 32) ^ (uint)cz; List<int> l; if (!grid.TryGetValue(k, out l)) { l = new List<int>(); grid[k] = l; } l.Add(b);
      }
    }
    double mx0 = (W - LON0) * LONM, mx1 = (E - LON0) * LONM, mz0 = -(N - LAT0) * LATM, mz1 = -(S - LAT0) * LATM;
    double e0, n0, e1, n1, e2, n2, e3, n3;
    Lidar.LocalToBng(mx0, mz0, out e0, out n0); Lidar.LocalToBng(mx1, mz0, out e1, out n1);
    Lidar.LocalToBng(mx0, mz1, out e2, out n2); Lidar.LocalToBng(mx1, mz1, out e3, out n3);
    double bE0 = Math.Min(e0, e2), bE1 = Math.Max(e1, e3), bN0 = Math.Min(n2, n3), bN1 = Math.Max(n0, n1);
    int seen = 0, added = 0, dup = 0;
    var tags = new Dictionary<string, object> { { "building", "yes" }, { "_src", "os" } };
    using (var zip = System.IO.Compression.ZipFile.OpenRead(zipPath)) {
      System.IO.Compression.ZipArchiveEntry ent = null;
      foreach (var en in zip.Entries) if (en.FullName.EndsWith("_Building.shp") && !en.FullName.Contains("Important")) ent = en;
      if (ent == null) return ", OS zip has no Building layer";
      var ms = new MemoryStream(); using (var s = ent.Open()) s.CopyTo(ms);
      var b = ms.GetBuffer(); int len = (int)ms.Length; int o = 100;
      Func<int, int> BE = q => (b[q] << 24) | (b[q + 1] << 16) | (b[q + 2] << 8) | b[q + 3];
      while (o + 8 <= len) {
        int clen = BE(o + 4) * 2; int rec = o + 8; o = rec + clen;
        if (BitConverter.ToInt32(b, rec) != 5) continue;
        double bx0 = BitConverter.ToDouble(b, rec + 4), by0 = BitConverter.ToDouble(b, rec + 12), bx1 = BitConverter.ToDouble(b, rec + 20), by1 = BitConverter.ToDouble(b, rec + 28);
        if (bx1 < bE0 || bx0 > bE1 || by1 < bN0 || by0 > bN1) continue;
        int nParts = BitConverter.ToInt32(b, rec + 36), nPts = BitConverter.ToInt32(b, rec + 40);
        int partsAt = rec + 44, ptsAt = partsAt + nParts * 4;
        for (int pi = 0; pi < nParts; pi++) {
          int s0 = BitConverter.ToInt32(b, partsAt + pi * 4), s1 = pi + 1 < nParts ? BitConverter.ToInt32(b, partsAt + (pi + 1) * 4) : nPts;
          if (s1 - s0 < 4) continue;
          double area = 0; var ring = new List<int[]>();
          for (int k = s0; k < s1; k++) {
            double ex = BitConverter.ToDouble(b, ptsAt + k * 16), ny = BitConverter.ToDouble(b, ptsAt + k * 16 + 8);
            if (k + 1 < s1) area += ex * BitConverter.ToDouble(b, ptsAt + (k + 1) * 16 + 8) - BitConverter.ToDouble(b, ptsAt + (k + 1) * 16) * ny;
            double lx, lz; Lidar.BngToLocal(ex, ny, out lx, out lz);
            ring.Add(new int[] { (int)Math.Round(lx * 10), (int)Math.Round(lz * 10) });
          }
          if (area > 0) continue;              // anticlockwise = hole
          if (-area / 2 < 8) continue;         // tiny
          seen++;
          var c = Centroid(ring);
          if (c[0] < mx0 * 10 || c[0] > mx1 * 10 || c[1] < mz0 * 10 || c[1] > mz1 * 10) { seen--; continue; }
          bool clash = false;
          int rx0 = int.MaxValue, rz0 = int.MaxValue, rx1 = int.MinValue, rz1 = int.MinValue;
          foreach (var p in ring) { rx0 = Math.Min(rx0, p[0]); rx1 = Math.Max(rx1, p[0]); rz0 = Math.Min(rz0, p[1]); rz1 = Math.Max(rz1, p[1]); }
          var checkedSet = new HashSet<int>();
          for (int cx = rx0 / G - 1; cx <= rx1 / G && !clash; cx++) for (int cz = rz0 / G - 1; cz <= rz1 / G && !clash; cz++) {
            List<int> l; if (!grid.TryGetValue(((long)cx << 32) ^ (uint)cz, out l)) continue;
            foreach (var bi in l) {
              if (!checkedSet.Add(bi)) continue;
              var orr = osmBuildings[bi];
              if (InPolyI(orr, c[0], c[1])) { clash = true; break; }
              var oc = Centroid(orr); if (InPolyI(ring, oc[0], oc[1])) { clash = true; break; }
              int hits = 0; foreach (var p in ring) if (InPolyI(orr, p[0], p[1])) hits++;
              if (hits * 3 > ring.Count) { clash = true; break; }
            }
          }
          if (clash) { dup++; continue; }
          AddPoly(new Dictionary<string, object>(tags), ring); added++;
        }
      }
    }
    return string.Format(", OS OpenMap Local: {0} buildings in the area, {1} already in OSM, {2} added", seen, dup, added);
  }

  // ======================= LIDAR: absolute heights, terrain, land cover =======================
  // Heaps of earth in a survey flown before the estate there was built: steep mounds 4 to 11 m high, standing alone on
  // level ground, with finished streets drawn across them. The land is taken straight across. x0 z0 x1 z1 radius
  static readonly double[][] HEAPS = {
    new double[] {-3100,515,-3060,515,46}, new double[] {-3075,545,-3075,530,40}, new double[] {-3048,505,-3062,528,40},   // Knights Templar Way, Strood
    new double[] {-3032,580,-3008,558,34}, new double[] {-2985,545,-2965,528,34}, new double[] {-2974,412,-2968,428,25},
    new double[] {778,-1133,782,-1130,28}, new double[] {734,-1152,734,-1150,22} };                                       // Portside View, St Mary's Island
  static Dictionary<int, float> cleared = new Dictionary<int, float>(), heapOld = new Dictionary<int, float>();
  /// How much was cleared here: trees and buildings are measured from the surface survey of the same day as the old ground.
  static float Cleared(double x, double z) {
    float v; return cleared.TryGetValue((int)Math.Round((z - Lidar.gz0) / Lidar.DTM_RES) * Lidar.gw + (int)Math.Round((x - Lidar.gx0) / Lidar.DTM_RES), out v) ? v : 0f;
  }
  static void ClearHeaps() {
    int gw = Lidar.gw, gh = Lidar.gh; var on = new HashSet<int>(); var near = new HashSet<int>(); double top = 0;
    foreach (var c in HEAPS) {
      double r = c[4], x0 = Math.Min(c[0], c[2]) - r, x1 = Math.Max(c[0], c[2]) + r, z0 = Math.Min(c[1], c[3]) - r, z1 = Math.Max(c[1], c[3]) + r;
      for (int j = (int)((z0 - Lidar.gz0) / Lidar.DTM_RES); j <= (z1 - Lidar.gz0) / Lidar.DTM_RES; j++)
        for (int i = (int)((x0 - Lidar.gx0) / Lidar.DTM_RES); i <= (x1 - Lidar.gx0) / Lidar.DTM_RES; i++) {
          if (i < 1 || j < 1 || i >= gw - 1 || j >= gh - 1) continue;
          double t; if (OffLine(Lidar.gx0 + i * Lidar.DTM_RES, Lidar.gz0 + j * Lidar.DTM_RES, c[0], c[1], c[2], c[3], out t) <= r) near.Add(j * gw + i);
        }
    }
    // a railway beside a heap keeps its bank
    var bank = new HashSet<int>();
    foreach (var n in net) if (n.rail && !n.hidden) for (int i = 0; i + 1 < n.refs.Count; i++) {
      int[] a = P(n.refs[i]), b = P(n.refs[i + 1]); if (a == null || b == null) continue;
      double L = Math.Sqrt(Math.Pow(a[0] - b[0], 2) + Math.Pow(a[1] - b[1], 2)) / 10.0; bool by = false;
      foreach (var c in HEAPS) if (Math.Abs(a[0] / 10.0 - c[0]) < 400 + L && Math.Abs(a[1] / 10.0 - c[1]) < 400 + L) by = true;
      if (by) for (double s = 0; s <= L; s += 3) for (int dz = -1; dz <= 1; dz++) for (int dx = -1; dx <= 1; dx++)
        bank.Add(((int)Math.Round(((a[1] + (b[1] - a[1]) * s / L) / 10.0 - Lidar.gz0) / Lidar.DTM_RES) + dz) * gw + (int)Math.Round(((a[0] + (b[0] - a[0]) * s / L) / 10.0 - Lidar.gx0) / Lidar.DTM_RES) + dx);
    }
    foreach (int k in near) if (!bank.Contains(k)) on.Add(k);
    var was = new Dictionary<int, float>(); foreach (int k in on) was[k] = Lidar.G[k];
    for (int it = 0; it < 3000; it++) foreach (int k in on) Lidar.G[k] = 0.25f * (Lidar.G[k - 1] + Lidar.G[k + 1] + Lidar.G[k - gw] + Lidar.G[k + gw]);
    // a heap is only ever taken away: ground already lower stays as surveyed
    foreach (int k in on) { if (Lidar.G[k] > was[k]) Lidar.G[k] = was[k]; cleared[k] = was[k] - Lidar.G[k]; heapOld[k] = was[k]; top = Math.Max(top, was[k] - Lidar.G[k]); }
    Console.WriteLine("old heaps cleared at " + on.Count + " points, up to " + top.ToString("F1") + " m");
  }
  /// Distance from x,z to the line ab, and how far along it (0 to 1).
  static double OffLine(double x, double z, double ax, double az, double bx, double bz, out double t) {
    double dx = bx - ax, dz = bz - az, q = dx * dx + dz * dz; t = q < 1e-9 ? 0 : Math.Max(0, Math.Min(1, ((x - ax) * dx + (z - az) * dz) / q));
    return Math.Sqrt(Math.Pow(x - ax - dx * t, 2) + Math.Pow(z - az - dz * t, 2));
  }
  // Road decks the map does not mark as bridges. The bare-ground survey cuts them away and shows the hollow beneath;
  // the surface survey shows an even road, and these heights are read from it. x0 z0 h0 x1 z1 h1
  static readonly double[][] DECKS = {
    new double[] {-237.7,1160.3,23.7, -195.3,1172.3,20.7}, new double[] {-226.7,1181.9,23.4, -195.0,1188.5,20.9}, new double[] {-226.7,1186.0,23.4, -196.7,1193.4,20.9},   // New Road over Claremont Way, Chatham
    new double[] {-1957,-199.4,10.0, -1941.5,-185.6,8.9}, new double[] {-1941.5,-185.6,8.9, -1928.4,-172.7,8.0}, new double[] {-1928.4,-172.7,8.0, -1919.4,-166.8,7.5},   // Rochester Bridge, east
    new double[] {-1957,-199.4,10.0, -1945.2,-180.2,8.9}, new double[] {-1945.2,-180.2,8.9, -1949,-168.4,8.3},
    new double[] {-2106.6,-324.1,8.0, -2130.3,-348,6.4}, new double[] {-2130.3,-348,6.4, -2137.6,-355.3,6.1},              // Rochester Bridge, Strood side
    new double[] {-2094.3,-337.4,8.1, -2118.5,-360.9,6.2}, new double[] {-2118.5,-360.9,6.2, -2125.4,-367.6,5.8},
    new double[] {-2616.3,-141.8,8.0, -2635,-119,7.9},                                                                    // Medway Valley Line, north end of its bridge at Strood
    new double[] {-201.5,1109.2,12.9, -193.7,1098.9,13.1},                                                                // Rhode Street under the Best Street bridge: low enough for a bus (the survey reads 14.6)
    new double[] {10766.5,5315.9,42.7, 10764,5325.9,42.9} };                                                              // end of the bridleway bridge over the A249, Chestnut Street
  static bool onDeck;   // the way being measured can lie on one of DECKS
  static bool DeckLine(double x, double z, ref double h) {
    double best = 5.0; bool hit = false;
    foreach (var c in DECKS) { double t, d = OffLine(x, z, c[0], c[1], c[3], c[4], out t); if (d < best) { best = d; h = c[2] + (c[5] - c[2]) * t; hit = true; } }
    return hit;
  }
  // Roads and railways that a mapped tunnel passes under, where the map has no bridge for them.
  class Underpass { public NL n; public double at, x, z, ux, uz; }
  static List<Underpass> underpasses = new List<Underpass>();
  static Func<bool, Dictionary<long, double>> spreadNet;
  const double UNDER = 6.0;   // from the road in a tunnel to the road or railway over it: the 5.6 m lining the game draws, and a deck
  const double LOW = 3.2;     // ceiling over a service way, track or path in a short tunnel: these are low arches (Formby Road, Street View Jul 2026)
  static int Level(NL n) { int l; return int.TryParse(Tag(n.t, "layer") ?? (n.tunnel ? "-1" : "0"), out l) ? l : 0; }
  static double Along(int[] a, int[] b, int[] c, int[] d) {   // where ab meets cd, 0 at a and 1 at b
    double rx = b[0] - a[0], rz = b[1] - a[1], sx = d[0] - c[0], sz = d[1] - c[1];
    return ((double)(c[0] - a[0]) * sz - (double)(c[1] - a[1]) * sx) / (rx * sz - rz * sx);
  }
  /// The survey holds the cutting that leads to an underpass, blurred by its 5 m grid. Each one is dug only as much
  /// deeper as it needs to clear what passes over it, and never more than 6 m.
  static void SetUnderpasses() {
    foreach (var u in underpasses) {
      var r = u.n.refs; int[] a = P(r[0]), b = P(r[r.Count - 1]); if (a == null || b == null) continue;
      double len = 0; for (int i = 0; i + 1 < r.Count; i++) { int[] p = P(r[i]), q = P(r[i + 1]); if (p != null && q != null) len += Math.Sqrt(Math.Pow(p[0] - q[0], 2) + Math.Pow(p[1] - q[1], 2)) / 10.0; }
      double ha = SmoothGround(a[0] / 10.0, a[1] / 10.0), hb = SmoothGround(b[0] / 10.0, b[1] / 10.0);
      // the way over it, as its own smoothing will leave it (SmoothProfile spreads about 21 m each way)
      double L = Math.Sqrt(u.ux * u.ux + u.uz * u.uz) + 1e-6, over = 0, sum = 0;
      onDeck = true;
      for (int k = -6; k <= 6; k++) { double w = Math.Exp(-k * k * 64.0 / 882.0); over += w * WayGround(u.x + u.ux / L * k * 8, u.z + u.uz / L * k * 8); sum += w; }
      over /= sum; onDeck = false;
      double floor = ha + (hb - ha) * (len > 0.01 ? u.at / len : 0.5), need = Math.Min(6.0, UNDER - (over - floor));
      bool low = Rank(u.n) == 1 && len <= 60; if (low) { need = Math.Min(6.0, LOW + 0.4 - (over - floor)); u.n.t["_c"] = ((int)Math.Round(LOW * 10)).ToString(); }
      // the bank over Claremont Way's tunnel is only 4 to 6 m above the road; the road is signed for low vehicles
      if (Tag(u.n.t, "name") == "Claremont Way") u.n.t["_c"] = "40";
      if (need > u.n.D) u.n.D = need;
      Console.WriteLine(string.Format("underpass at {0:F1}, {1:F1} {2}: {3:F1} m deeper than the survey", u.x, u.z, Tag(u.n.t, "name"), Math.Max(0, need)));
    }
    depthRel = spreadNet(false);
    // The way down to an underpass is dug on the ways that lead to it. A busier road it joins stays where the survey
    // has it, and a service way may be as steep as 15 %.
    foreach (var u in underpasses) {
      if (u.n.D <= 0) continue;
      int own = Rank(u.n); var val = new Dictionary<long, double>(); var q = new List<long>();
      foreach (var id in u.n.refs) { long k = NodeKey(u.n, id); val[k] = u.n.D; q.Add(k); }
      for (int h = 0; h < q.Count; h++) {
        List<object[]> l; if (!links.TryGetValue(q[h], out l)) continue; double v = val[q[h]];
        foreach (var e in l) {
          var w = (NL)e[2]; long to = (long)e[0]; int busiest; topRank.TryGetValue(to, out busiest);
          if (busiest > own && busiest >= 3) continue;
          double nv = v - (double)e[1] * (Rank(w) == 1 ? Math.Max(w.grade, 0.15) : w.grade), cur; if (nv <= 0.05) continue;
          if (val.TryGetValue(to, out cur) && cur >= nv) continue;
          val[to] = nv; q.Add(to);
        }
      }
      foreach (var kv in val) { double cur; if (!depthRel.TryGetValue(kv.Key, out cur) || cur < kv.Value) depthRel[kv.Key] = kv.Value; }
    }
  }
  static Dictionary<long, List<object[]>> links = new Dictionary<long, List<object[]>>();   // node: next node, length, way
  static Dictionary<long, int> topRank = new Dictionary<long, int>();
  static int Rank(NL n) {
    if (n.rail) return 9; string h = (Tag(n.t, "highway") ?? "").Replace("_link", "");
    switch (h) { case "motorway": return 7; case "trunk": return 6; case "primary": return 5; case "secondary": return 4; case "tertiary": return 3; case "unclassified": case "residential": case "living_street": return 2; default: return 1; }
  }
  static HashSet<long> overhead = new HashSet<long>();   // where pieces of a deep tunnel join under the streets
  // The survey east of the border, at Sittingbourne. The grid ends at the border; ways and houses are drawn up to 830 m
  // beyond it, on a copy of the grid's last column. There the High Street ran up to 8 m above the true ground.
  // From z 4700 (where the copy is right to a metre or so on the marsh) to 5000 the copy passes into the survey.
  static float[] east; static double eastX0, eastZ0; static int eastW, eastH;
  static double GridEnd() { return Lidar.gx0 + (Lidar.gw - 1) * Lidar.DTM_RES; }
  static float GroundAt(double x, double z) {
    float g = Lidar.Ground(x, z); if (east == null || x <= GridEnd() || z <= 4700) return g;
    double fx = (x - eastX0) / Lidar.DTM_RES, fz = (z - eastZ0) / Lidar.DTM_RES;
    int i = Math.Max(0, Math.Min(eastW - 2, (int)Math.Floor(fx))), j = Math.Max(0, Math.Min(eastH - 2, (int)Math.Floor(fz)));
    double tx = Math.Max(0, Math.Min(1, fx - i)), tz = Math.Max(0, Math.Min(1, fz - j)), w = Math.Min(1, (z - 4700) / 300); int k = j * eastW + i;
    return (float)(g + (((east[k] * (1 - tx) + east[k + 1] * tx) * (1 - tz) + (east[k + eastW] * (1 - tx) + east[k + eastW + 1] * tx) * tz) - g) * w);
  }
  static float[] dry;   // the survey before the river bed was set, for ways along the edge of the water
  /// Ground under a road or path: the survey, also where the bed of the river has been set lower.
  static float WayGround(double x, double z) {
    double dk = 0; if (onDeck && DeckLine(x, z, ref dk)) return (float)dk;
    float g = GroundAt(x, z); if (dry == null || x > GridEnd()) return g;
    double fx = (x - Lidar.gx0) / Lidar.DTM_RES, fz = (z - Lidar.gz0) / Lidar.DTM_RES;
    int i = Math.Max(0, Math.Min(Lidar.gw - 2, (int)Math.Floor(fx))), j = Math.Max(0, Math.Min(Lidar.gh - 2, (int)Math.Floor(fz)));
    double tx = Math.Max(0, Math.Min(1, fx - i)), tz = Math.Max(0, Math.Min(1, fz - j)); int k = j * Lidar.gw + i;
    float d = (float)((dry[k] * (1 - tx) + dry[k + 1] * tx) * (1 - tz) + (dry[k + Lidar.gw] * (1 - tx) + dry[k + Lidar.gw + 1] * tx) * tz);
    // only where the bed has really pulled the way down (over 1.2 m); all of the difference from 1.6 m
    float w = Math.Max(0f, Math.Min(1f, (d - g - 1.2f) / 0.4f)); return g + (d - g) * w;
  }
  static Dictionary<long, double> riseRel = new Dictionary<long, double>(), depthRel = new Dictionary<long, double>();
  public const double WATER_LEVEL = 1.0;   // tidal Medway / Thames surface, metres above Ordnance Datum
  static readonly Dictionary<string, double> RW = new Dictionary<string, double> {
    {"motorway",15},{"trunk",14},{"primary",11},{"secondary",10},{"tertiary",8.5},{"unclassified",7},{"residential",6.5},
    {"living_street",5.5},{"service",4},{"track",3.2},{"pedestrian",5},{"road",6},{"busway",7},
    {"motorway_link",7},{"trunk_link",7},{"primary_link",7},{"secondary_link",7},{"tertiary_link",6.5} };
  static double Width(NL n) { if (n.rail) return 4.6; double w; return RW.TryGetValue(Tag(n.t, "highway") ?? "", out w) ? w : 2.5; }
  static List<double[]> carve = new List<double[]>();   // x0 z0 h0 x1 z1 h1 halfwidth (metres)

  static float Median(List<float> v) { if (v.Count == 0) return float.NaN; v.Sort(); return v[v.Count / 2]; }

  /// Bridge deck height from the surface model: median of samples along and across the line.
  static float Deck(double x, double z, double ux, double uz) {
    var s = new List<float>();
    for (int a = -1; a <= 1; a++) for (int c = -1; c <= 1; c++) {
      float v = Lidar.Surface(x + ux * a * 2.0 - uz * c * 1.2, z + uz * a * 2.0 + ux * c * 1.2);
      if (!float.IsNaN(v)) s.Add(v);
    }
    return s.Count >= 4 ? Median(s) : float.NaN;
  }

  /// Ground under a junction: median over a few metres, so one noisy LIDAR cell cannot make a step.
  static double SmoothGround(double x, double z) {
    var s = new List<float>();
    for (int a = -2; a <= 2; a++) for (int b = -2; b <= 2; b++) s.Add(WayGround(x + a * 2.5, z + b * 2.5));
    return Median(s);
  }
  /// Road heights along a way: a wide smoothing (about 40 m) so the road has no bumps, then a limit on
  /// steepness (16%, steeper only where the real hill forces it between two junctions).
  static void SmoothProfile(List<int[]> pts, List<int> el, List<bool> pin, double G = 0.16, int passes = 14) {
    int n = el.Count; if (n < 3) return;
    var h = new double[n]; var d = new double[n];
    for (int i = 0; i < n; i++) { h[i] = el[i] / 10.0; if (i > 0) d[i] = d[i - 1] + Math.Sqrt(Math.Pow(pts[i][0] - pts[i - 1][0], 2) + Math.Pow(pts[i][1] - pts[i - 1][1], 2)) / 10.0; }
    for (int pass = 0; pass < passes; pass++) {
      var c = (double[])h.Clone();
      for (int i = 1; i < n - 1; i++) if (!pin[i]) h[i] = 0.25 * c[i - 1] + 0.5 * c[i] + 0.25 * c[i + 1];
    }
    for (int it = 0; it < 3; it++) {
      for (int i = 1; i < n; i++) if (!pin[i]) { double s = d[i] - d[i - 1]; h[i] = Math.Max(h[i - 1] - G * s, Math.Min(h[i - 1] + G * s, h[i])); }
      for (int i = n - 2; i >= 0; i--) if (!pin[i]) { double s = d[i + 1] - d[i]; h[i] = Math.Max(h[i + 1] - G * s, Math.Min(h[i + 1] + G * s, h[i])); }
    }
    // where a pinned junction still leaves a step, spread it evenly back to the previous junction
    int last = 0;
    for (int i = 1; i < n; i++) {
      if (!pin[i] && i != n - 1) continue;
      double rise = h[i] - h[last], run = d[i] - d[last];
      bool steep = false;
      for (int k = last + 1; k <= i; k++) { double s = d[k] - d[k - 1]; if (s > 0.01 && Math.Abs(h[k] - h[k - 1]) / s > G + 0.01) steep = true; }
      if (steep && run > 0.01) for (int k = last + 1; k < i; k++) {
        double lin = h[last] + rise * (d[k] - d[last]) / run;
        double lo = Math.Min(h[last], h[i]), hi = Math.Max(h[last], h[i]);
        h[k] = Math.Max(lo, Math.Min(hi, 0.5 * h[k] + 0.5 * lin));
      }
      last = i;
    }
    for (int k = 0; k < 2; k++) { var c = (double[])h.Clone(); for (int i = 1; i < n - 1; i++) if (!pin[i]) h[i] = 0.25 * c[i - 1] + 0.5 * c[i] + 0.25 * c[i + 1]; }
    for (int i = 0; i < n; i++) el[i] = (int)Math.Round(h[i] * 10);
  }

  static readonly Dictionary<string, int> NAV_CLASS = new Dictionary<string, int> {
    {"motorway",0},{"motorway_link",0},{"trunk",0},{"trunk_link",0},{"primary",1},{"primary_link",1},{"secondary",1},{"secondary_link",1},
    {"tertiary",2},{"tertiary_link",2},{"unclassified",3},{"residential",3},{"living_street",3},{"service",4}};
  /// The whole drivable road network, for the full-screen map and the sat nav: junction nodes, and edges
  /// between them with their shape, class, one-way flag and name.
  static string WriteNav(string dataDir, JavaScriptSerializer js) {
    var use = new Dictionary<long, int>(); var ways = new List<NL>();
    foreach (var n in net) {
      if (n.rail) continue; string hw = Tag(n.t, "highway"); if (hw == null || !NAV_CLASS.ContainsKey(hw)) continue;
      string sv = Tag(n.t, "service"); if (hw == "service" && sv != null) continue;   // driveways, car-park aisles
      if (Tag(n.t, "access") == "private" || Tag(n.t, "access") == "no") continue;
      ways.Add(n);
      for (int i = 0; i < n.refs.Count; i++) { int o; use.TryGetValue(n.refs[i], out o); use[n.refs[i]] = o + (i == 0 || i == n.refs.Count - 1 ? 2 : 1); }
    }
    var nid = new Dictionary<long, int>(); var nodesOut = new List<int>(); var edges = new List<int>(); var pts = new List<int>();
    var names = new List<string> { "" }; var nameIx = new Dictionary<string, int> { { "", 0 } };
    Func<long, int> node = id => { int k; if (nid.TryGetValue(id, out k)) return k; var q = P(id); k = nodesOut.Count / 2; nodesOut.Add(q[0]); nodesOut.Add(q[1]); nid[id] = k; return k; };
    foreach (var n in ways) {
      string hw = Tag(n.t, "highway"), ow = Tag(n.t, "oneway"), jn = Tag(n.t, "junction");
      int dir = ow == "-1" ? -1 : ((ow == "yes" || jn == "roundabout" || jn == "circular" || hw == "motorway") ? 1 : 0);
      string nm = Tag(n.t, "name") ?? Tag(n.t, "ref") ?? ""; string rf = Tag(n.t, "ref");
      if (rf != null && Tag(n.t, "name") != null) nm = rf + " " + Tag(n.t, "name");
      int ni; if (!nameIx.TryGetValue(nm, out ni)) { ni = names.Count; names.Add(nm); nameIx[nm] = ni; }
      int start = -1; var shape = new List<int>(); double len = 0;
      for (int i = 0; i < n.refs.Count; i++) {
        var q = P(n.refs[i]); if (q == null) { start = -1; shape.Clear(); len = 0; continue; }
        if (shape.Count >= 2) len += Math.Sqrt(Math.Pow(q[0] - shape[shape.Count - 2], 2) + Math.Pow(q[1] - shape[shape.Count - 1], 2)) / 10.0;
        shape.Add(q[0]); shape.Add(q[1]);
        bool junc = use[n.refs[i]] > 2 || i == 0 || i == n.refs.Count - 1;
        if (!junc) continue;
        int here = node(n.refs[i]);
        if (start >= 0 && shape.Count >= 4) {
          edges.Add(start); edges.Add(here); edges.Add(dir); edges.Add(NAV_CLASS[hw]); edges.Add(ni); edges.Add(pts.Count / 2); edges.Add(shape.Count / 2); edges.Add((int)Math.Round(len * 10));
          pts.AddRange(shape);
        }
        start = here; shape.Clear(); shape.Add(q[0]); shape.Add(q[1]); len = 0;
      }
    }
    var o2 = new Dictionary<string, object> { { "nodes", nodesOut }, { "edges", edges }, { "pts", pts }, { "names", names } };
    File.WriteAllText(Path.Combine(dataDir, "nav.json"), js.Serialize(o2), new UTF8Encoding(false));
    return ", sat nav graph " + nodesOut.Count / 2 + " junctions, " + edges.Count / 8 + " links";
  }

  /// Named places for the sat nav search and the map labels: landmarks, hospitals, shopping centres, stations,
  /// and every named shop, pub, school and church.
  static string WritePlaces(string dataDir, JavaScriptSerializer js) {
    var list = new List<object>(); var seen = new HashSet<string>();
    foreach (var f in AllFeatures()) {
      var t = (Dictionary<string, object>)f["t"]; string nm = Tag(t, "name"); if (nm == null) continue;
      string kind = null;
      string am = Tag(t, "amenity"), b = Tag(t, "building"), sh = Tag(t, "shop"), le = Tag(t, "leisure"), hs = Tag(t, "historic"), tr = Tag(t, "tourism"), rw = Tag(t, "railway");
      if (am == "hospital" || b == "hospital" || Tag(t, "healthcare") == "hospital") kind = "hospital";
      else if (hs != null || tr == "attraction" || tr == "museum" || b == "cathedral" || b == "castle") kind = "landmark";
      else if (sh == "mall" || b == "retail" && nm.Contains("Centre") || nm == "Dockside" || nm.Contains("Outlet") || nm.Contains("Gun Wharf")) kind = "shopping";
      else if (rw == "station" || b == "train_station") kind = "station";
      else if (am == "place_of_worship") kind = "church";
      else if (am == "school" || am == "university" || am == "college" || b == "school" || b == "university") kind = "school";
      else if (am == "pub" || am == "restaurant" || am == "cafe" || am == "fast_food") kind = "food";
      else if (sh != null) kind = "shop";
      else if (le == "park" || le == "stadium" || le == "sports_centre" || b == "stadium") kind = "leisure";
      else if (b != null && (nm.Contains("House") || nm.Contains("Hall") || nm.Contains("Gun Wharf") || nm.Contains("Pentagon"))) kind = "landmark";
      if (kind == null) continue;
      var p = (int[])f["p"]; if (p.Length < 2) continue;
      double cx = 0, cz = 0; int k = p.Length / 2; for (int i = 0; i < p.Length; i += 2) { cx += p[i]; cz += p[i + 1]; } cx /= k; cz /= k;
      string key = nm + "|" + ((int)(cx / 2000)) + "|" + ((int)(cz / 2000)); if (!seen.Add(key)) continue;
      double g = 0; object gv; if (t.TryGetValue("_g", out gv)) g = double.Parse((string)gv) / 10.0; else g = Lidar.Ground(cx / 10.0, cz / 10.0);
      double hr = 0; object hv; if (t.TryGetValue("_hr", out hv)) hr = double.Parse((string)hv) / 10.0;
      list.Add(new object[] { nm, kind, (int)cx, (int)cz, (int)Math.Round(g * 10), (int)Math.Round(hr * 10) });
    }
    // Medway Maritime Hospital has no name in OpenStreetMap: place it at the middle of its hospital buildings (Windmill Road)
    { double sx = 0, sz = 0; int cnt = 0;
      foreach (var f in AllFeatures()) { var t = (Dictionary<string, object>)f["t"]; if (Tag(t, "building") != "hospital") continue; var p = (int[])f["p"]; if (p.Length < 2) continue;
        if (Math.Abs(p[0] / 10.0 - 1000) < 600 && Math.Abs(p[1] / 10.0 - 1000) < 600) { sx += p[0]; sz += p[1]; cnt++; } }
      if (cnt > 0) list.Add(new object[] { "Medway Maritime Hospital", "hospital", (int)(sx / cnt), (int)(sz / cnt), (int)Math.Round(Lidar.Ground(sx / cnt / 10.0, sz / cnt / 10.0) * 10), 0 }); }
    foreach (var po in pois) {
      var t = (Dictionary<string, object>)po[0]; string nm = (string)t["name"]; int cx = (int)po[1], cz = (int)po[2];
      string key = nm + "|" + (cx / 2000) + "|" + (cz / 2000); if (!seen.Add(key)) continue;
      string am = Tag(t, "amenity"); string kind = am == "hospital" ? "hospital" : (Tag(t, "historic") != null || Tag(t, "tourism") == "attraction" || Tag(t, "tourism") == "museum") ? "landmark"
        : Tag(t, "railway") == "station" ? "station" : (am == "pub" || am == "restaurant" || am == "cafe" || am == "fast_food") ? "food" : Tag(t, "shop") != null ? "shop" : am == "place_of_worship" ? "church" : null;
      if (kind == null) continue;
      list.Add(new object[] { nm, kind, cx, cz, (int)Math.Round(Lidar.Ground(cx / 10.0, cz / 10.0) * 10), 0 });
    }
    File.WriteAllText(Path.Combine(dataDir, "places.json"), js.Serialize(list), new UTF8Encoding(false));
    return ", places " + list.Count;
  }

  /// A shop mapped as a point gives its name (and shop type) to the building it stands in, so the sign shows it.
  static string NamePoiBuildings() {
    int named = 0;
    foreach (var po in pois) {
      var nt = (Dictionary<string, object>)po[0]; double x = (int)po[1] / 10.0, z = (int)po[2] / 10.0;
      int ti = (int)Math.Floor(x / TILE), tj = (int)Math.Floor(z / TILE); bool done = false;
      for (int a = -1; a <= 1 && !done; a++) for (int b = -1; b <= 1 && !done; b++) {
        List<object> l; if (!tiles.TryGetValue((ti + a) + "_" + (tj + b), out l)) continue;
        foreach (var o in l) {
          var f = (Dictionary<string, object>)o; var t = (Dictionary<string, object>)f["t"];
          if (!t.ContainsKey("building") || t.ContainsKey("name")) continue;
          var p = (int[])f["p"]; if (p.Length < 6) continue;
          if (!InRing(Ring(f), x, z)) continue;
          t["name"] = nt["name"];
          foreach (var k in new[] { "shop", "amenity", "tourism", "historic" }) if (nt.ContainsKey(k) && !t.ContainsKey(k)) t[k] = nt[k];
          named++; done = true; break;
        }
      }
    }
    return "point shops and sights: " + pois.Count + " (" + named + " named onto their buildings)";
  }

  static int nHill = 0;
  // Gibraltar Hill, Chatham: two roads and two paths meet on one sheet of tarmac beside Railway Street, on a cross slope. Each is
  // drawn level from side to side, so the far ones are eased down (by up to 0.4 m) for the surfaces to run together. x z height
  static readonly double[][] LEVELS = { new double[] {-551.9,988.6,18.2}, new double[] {-549.0,989.4,18.4}, new double[] {-548.1,989.4,18.5},
    new double[] {-547.1,989.4,18.6}, new double[] {-545.2,988.8,18.8}, new double[] {-544.4,988.4,18.9}, new double[] {-543.1,987.5,19.0}, new double[] {-536.9,986.5,19.9},
    new double[] {-541.0,991.4,19.4}, new double[] {-545.1,996.2,19.1}, new double[] {-547.3,998.7,19.0}, new double[] {-540.8,999.1,19.7},
    new double[] {-548.6,992.6,18.6}, new double[] {-548.7,994.1,18.7}, new double[] {-548.6,995.5,18.8}, new double[] {-547.7,987.0,18.6},
    new double[] {-547.7,986.7,18.6}, new double[] {-547.7,986.4,18.6}, new double[] {-547.7,985.9,18.6}, new double[] {-546.0,1001.6,19.2}, new double[] {-545.5,1002.8,19.3},
    new double[] {14659.4,5420.9,13.2}, new double[] {14666.4,5422.5,13.1}, new double[] {14673.4,5424.0,13.0} };   // the last three: railway over Crown Quay Lane, Sittingbourne
  // Ends of service ways that climb with the ground: nothing shows that the survey is wrong there.
  static readonly double[][] STAY = { new double[] {1440.7,2015.9}, new double[] {-2.5,837} };
  // Footways that climb to a raised road, not up a hill: a point of each.
  static readonly double[][] RAMPS = { new double[] {-591.8,897.2} };   // beside New Road Avenue, Chatham
  // Ways whose tags change as they are written (x, z of the first and the last point); heights and ground stay as worked out.
  // NOT_DRAWN: the Pentagon's service ramp, Chatham: 12 m up in 8 m, a wall across the way beside it.
  // NO_TUNNEL: the way in off Goddington Road, Strood: it lies on the ground, and a tunnel there leaves grass across its mouth.
  static readonly double[] NOT_DRAWN = { -236.3, 690.9, -232.8, 697.8 }, NO_TUNNEL = { -2266.0, -1035.6, -2257.1, -1042.5 };
  static bool Runs(double[] l, List<int[]> p) { int[] a = p[0], b = p[p.Count - 1]; return Math.Abs(l[0] - a[0] / 10.0) < 0.15 && Math.Abs(l[1] - a[1] / 10.0) < 0.15 && Math.Abs(l[2] - b[0] / 10.0) < 0.15 && Math.Abs(l[3] - b[1] / 10.0) < 0.15; }
  // Building floors at the pavement: these stand on a slope, and the lowest ground under them is far below the street
  // they open on. Middle of the building, floor.
  static readonly double[][] FLOORS = {
    new double[] {-506.2,922.5,19.9}, // was 12.9: The Paddock
    new double[] {-77.3,1604.5,49.5}, // was 48.1: Ernest Road
    new double[] {-67.7,1598.1,48.4}, // was 47.3: Hilda Road
    new double[] {-96.6,1565.6,50.3}, // was 46.9: Leopold Road
    new double[] {-1289.0,626.9,5.6}, // was 5.0: High Street
    new double[] {-1299.3,666.4,7.6}, // was 6.5: The Nags Head, Nags Head Lane
    new double[] {-1334.1,599.5,5.4}, // was 4.1: High Street
    new double[] {-1344.0,590.3,5.0}, // was 4.2: Bourne Court
    new double[] {-1356.9,580.7,5.3}, // was 4.1: High Street
    new double[] {-1656.7,473.7,8.2}, // was 5.9: Davy Court
    new double[] {-1668.9,443.7,8.0}, // was 5.9: Davy Court
    new double[] {-1175.2,3573.9,115.8}, // was 114.6: 
    new double[] {-2226.5,-961.4,12.5}, // was 9.1: Frindsbury Road
    new double[] {-2265.1,-1021.8,15.9}, // was 12.5: Goddington Road
    new double[] {-2225.0,-1009.6,13.5}, // was 12.7: Frindsbury Road
    new double[] {588.4,1629.4,16.5}, // was 14.3: Fryday's Fish & Chips, Luton Road
    new double[] {927.6,1868.2,24.4}, // was 22.4: Constitution Road
    new double[] {10.9,1672.3,49.3}, // was 47.9: Ernest Road
    new double[] {858.2,1976.8,17.8}, // was 17.3: Connaught Road
    new double[] {529.3,1718.5,13.4}, // was 11.9: Reform Road
    new double[] {569.3,1680.9,13.4}, // was 12.3: 4 Continents Stores, Reform Road
    new double[] {603.0,1672.1,14.3}, // was 12.8: Castle Road
    new double[] {576.9,1567.5,17.7}, // was 17.1: Constitution Hill
    new double[] {973.3,2005.1,19.0}, // was 18.1: Pheasant Road
    new double[] {1370.5,255.5,35.4}, // was 33.9: Victoria Street
    new double[] {1371.7,251.4,35.4}, // was 33.8: Victoria Street
    new double[] {1372.9,247.4,35.4}, // was 33.8: Victoria Street
    new double[] {1388.2,190.9,35.4}, // was 34.0: Victoria Street
    new double[] {1381.8,200.3,35.4}, // was 33.7: Victoria Street
    new double[] {1030.8,1941.7,22.6}, // was 21.4: Ambrose Hill
    new double[] {1413.3,2213.7,43.5}, // was 41.2: Beacon Road
    new double[] {1394.9,2226.9,39.1}, // was 36.3: 
    new double[] {3202.3,145.7,10.8}, // was 8.6: Conqueror Drive
  };
  static int OnList(double[][] l, int[] p, double r) { for (int i = 0; i < l.Length; i++) if (Math.Abs(l[i][0] - p[0] / 10.0) < r && Math.Abs(l[i][1] - p[1] / 10.0) < r) return i; return -1; }
  /// Heights of nodes the survey alone would set badly: the end of a dead-end road that the map draws a few metres
  /// into a bank or over an edge, and two junctions a few metres apart with a step between them.
  static Dictionary<long, double> SettleJoins(Dictionary<long, int> flags, Dictionary<long, int> uses, Dictionary<long, double> endH) {
    var o = new Dictionary<long, double>(); int ends = 0; var shortOnes = new List<object[]>();
    foreach (var n in net) {
      if (n.hidden || n.rail || n.bridge) continue; string hw = Tag(n.t, "highway") ?? ""; if (!NAV_CLASS.ContainsKey(hw)) continue;
      int m = n.refs.Count; bool whole = true; foreach (var id in n.refs) if (P(id) == null) whole = false; if (!whole || m < 2) continue;
      if (!n.tunnel) foreach (int e in new int[] { 0, m - 1 }) {
        long k = NodeKey(n, n.refs[e]); if (uses[k] > 1 || n.refs.IndexOf(n.refs[e]) != n.refs.LastIndexOf(n.refs[e])) continue;
        int di = e == 0 ? 1 : -1; double run = 0, x8 = 0, z8 = 0, x24 = 0, z24 = 0; bool a8 = false, a24 = false;
        for (int i = e; i + di >= 0 && i + di < m && !a24; i += di) {
          int[] p = P(n.refs[i]), q = P(n.refs[i + di]); double L = Math.Sqrt(Math.Pow(p[0] - q[0], 2) + Math.Pow(p[1] - q[1], 2)) / 10.0;
          if (!a8 && run + L >= 8) { double t = (8 - run) / L; x8 = (p[0] + (q[0] - p[0]) * t) / 10.0; z8 = (p[1] + (q[1] - p[1]) * t) / 10.0; a8 = true; }
          if (!a24 && run + L >= 24) { double t = (24 - run) / L; x24 = (p[0] + (q[0] - p[0]) * t) / 10.0; z24 = (p[1] + (q[1] - p[1]) * t) / 10.0; a24 = true; }
          run += L;
        }
        if (!a24) continue; var pe = P(n.refs[e]);
        double g = WayGround(pe[0] / 10.0, pe[1] / 10.0), h8 = SmoothGround(x8, z8), h24 = SmoothGround(x24, z24), s = Math.Max(-0.12, Math.Min(0.12, (h8 - h24) / 16.0));
        if (OnList(STAY, pe, 1.5) >= 0) continue;
        if (g - (h8 + s * 8) < 2.0) continue;   // only an end that climbs into a bank; one that runs down to lower ground may be a real ramp
        o[k] = h8 + s * 8; ends++; Console.WriteLine(string.Format("dead end at {0:F1}, {1:F1} {2} {3}: {4:F1} to {5:F1}", pe[0] / 10.0, pe[1] / 10.0, hw, Tag(n.t, "name"), g, o[k]));
      }
      double since = 0; int last = -1;
      for (int i = 0; i < m; i++) {
        int[] p = P(n.refs[i]); if (i > 0) { var q = P(n.refs[i - 1]); since += Math.Sqrt(Math.Pow(p[0] - q[0], 2) + Math.Pow(p[1] - q[1], 2)) / 10.0; }
        if (uses[NodeKey(n, n.refs[i])] < 2) continue;
        if (last >= 0 && since > 0.5 && since < 14) shortOnes.Add(new object[] { NodeKey(n, n.refs[last]), NodeKey(n, n.refs[i]), since, n.refs[last], n.refs[i] });
        last = i; since = 0;
      }
    }
    var moved = new HashSet<long>();
    for (int it = 0; it < 12; it++) foreach (var e in shortOnes) {
      long ka = (long)e[0], kb = (long)e[1]; double L = (double)e[2]; int[] a = P((long)e[3]), b = P((long)e[4]);
      double da, db; depthRel.TryGetValue(ka, out da); depthRel.TryGetValue(kb, out db); if (da > 0 || db > 0) continue;
      if (endH.ContainsKey(ka) || endH.ContainsKey(kb) || (flags[ka] & 1) != 0 || (flags[kb] & 1) != 0) continue;
      double ha, hb; if (!o.TryGetValue(ka, out ha)) ha = SmoothGround(a[0] / 10.0, a[1] / 10.0); if (!o.TryGetValue(kb, out hb)) hb = SmoothGround(b[0] / 10.0, b[1] / 10.0);
      if (it == 0 && Math.Abs(ha - hb) / L < 0.25) continue; if (Math.Abs(ha - hb) / L < 0.17) continue; if (it > 0 && !moved.Contains(ka) && !moved.Contains(kb)) continue;
      double cut = (Math.Abs(ha - hb) - 0.16 * L) * 0.5 * Math.Sign(ha - hb); o[ka] = ha - cut; o[kb] = hb + cut; moved.Add(ka); moved.Add(kb);
      if (it == 0) Console.WriteLine(string.Format("short steep piece at {0:F1}, {1:F1}: {2:F1} m long, {3:F1} to {4:F1}, now {5:F1} to {6:F1}", a[0] / 10.0, a[1] / 10.0, L, ha, hb, o[ka], o[kb]));
    }
    Console.WriteLine("dead ends settled " + ends + ", junctions eased " + moved.Count);
    return o;
  }

  static void EmitNetAbs() {
    // which kinds of way meet at each node
    var flags = new Dictionary<long, int>();
    foreach (var n in net) {
      if (n.hidden) continue;
      int f = n.bridge ? 1 : (n.tunnel ? 4 : 2);
      foreach (var id in n.refs) { long k = NodeKey(n, id); int o; flags.TryGetValue(k, out o); flags[k] = o | f; }
    }
    // how many visible ways use each node: junctions keep their height so roads still meet
    var uses = new Dictionary<long, int>();
    foreach (var n in net) { if (n.hidden) continue; var seen = new HashSet<long>(); foreach (var id in n.refs) { long k = NodeKey(n, id); if (!seen.Add(k)) continue; int o; uses.TryGetValue(k, out o); uses[k] = o + 1; } }
    // where a bridge meets an ordinary road, both start at the measured deck height (the DTM has the river bank
    // under it), and the approach road then climbs to it gently instead of the bridge rising as a wedge
    var endH = new Dictionary<long, double>();
    foreach (var n in net) {
      if (n.hidden || !n.bridge) continue;
      for (int i = 0; i < n.refs.Count; i++) {
        long k = NodeKey(n, n.refs[i]); if (flags[k] != 3) continue;
        var q = P(n.refs[i]); int j = i == 0 ? 1 : i - 1; if (j >= n.refs.Count) continue; var r = P(n.refs[j]); if (q == null || r == null) continue;
        double x = q[0] / 10.0, z = q[1] / 10.0, ux = (r[0] - q[0]) / 10.0, uz = (r[1] - q[1]) / 10.0, L = Math.Sqrt(ux * ux + uz * uz) + 1e-6;
        float deck = Deck(x + ux / L * Math.Min(6, L * 0.5), z + uz / L * Math.Min(6, L * 0.5), ux / L, uz / L);
        double g = SmoothGround(x, z), dk = 0; if (DeckLine(x, z, ref dk)) { endH[k] = dk; continue; }
        if (!float.IsNaN(deck) && deck > g + 0.5 && deck < g + 25) endH[k] = deck; else endH[k] = g;
      }
    }
    var settled = SettleJoins(flags, uses, endH);
    int nDeck = 0, nDeckMiss = 0;
    foreach (var n in net) {
      if (n.hidden) continue;
      onDeck = !n.tunnel && !n.bridge && Rank(n) != 1 || Tag(n.t, "highway") == "cycleway" || Tag(n.t, "highway") == "footway" || Tag(n.t, "highway") == "steps" || Tag(n.t, "highway") == "bridleway";
      double half = Width(n) * 0.5;
      var runs = new List<List<long>>(); var cur = new List<long>();
      foreach (var id in n.refs) { if (P(id) != null) { if (cur.Count == 0 || !Same(P(cur[cur.Count - 1]), P(id))) cur.Add(id); } else { if (cur.Count >= 2) runs.Add(cur); cur = new List<long>(); } }
      if (cur.Count >= 2) runs.Add(cur);
      foreach (var run in runs) {
        int m = run.Count;
        var xs = new double[m]; var zs = new double[m]; var hv = new double[m]; var dep = new double[m]; var dist = new double[m];
        for (int i = 0; i < m; i++) {
          var p = P(run[i]); xs[i] = p[0] / 10.0; zs[i] = p[1] / 10.0;
          if (i > 0) dist[i] = dist[i - 1] + Math.Sqrt((xs[i] - xs[i - 1]) * (xs[i] - xs[i - 1]) + (zs[i] - zs[i - 1]) * (zs[i] - zs[i - 1]));
          long k = NodeKey(n, run[i]); double d; depthRel.TryGetValue(k, out d); if (!n.tunnel && overhead.Contains(k)) d = 0; dep[i] = d;
          int f = flags[k]; double g = WayGround(xs[i], zs[i]); int lv0 = OnList(LEVELS, p, 0.15);
          if (lv0 >= 0) hv[i] = LEVELS[lv0][2];
          else if (n.bridge && f == 1) {
            int a = Math.Max(0, i - 1), b = Math.Min(m - 1, i + 1);
            double ux = xs[b] - xs[a], uz = zs[b] - zs[a], L = Math.Sqrt(ux * ux + uz * uz) + 1e-6;
            float deck = Deck(xs[i], zs[i], ux / L, uz / L);
            if (!float.IsNaN(deck) && deck > g + 1.0) { hv[i] = deck; nDeck++; } else { hv[i] = double.NaN; nDeckMiss++; }
          } else if (n.tunnel && f == 4) hv[i] = double.NaN;
          else if (endH.ContainsKey(k)) hv[i] = endH[k];
          else hv[i] = (settled.ContainsKey(k) ? settled[k] : uses[k] > 1 ? SmoothGround(xs[i], zs[i]) : g) - d;
        }
        // a bridge the surface survey sees only in part is not lower than the line between its two ends
        if (n.bridge && m > 2 && !double.IsNaN(hv[0]) && !double.IsNaN(hv[m - 1]))
          for (int i = 1; i < m - 1; i++) if (!endH.ContainsKey(NodeKey(n, run[i])) && hv[i] < hv[0] + (hv[m - 1] - hv[0]) * dist[i] / dist[m - 1] - 1.5) hv[i] = double.NaN;
        // fill unknown nodes along the run from the known ones
        bool anyKnown = false; foreach (var v in hv) if (!double.IsNaN(v)) anyKnown = true;
        for (int i = 0; i < m; i++) {
          if (!double.IsNaN(hv[i])) continue;
          if (!anyKnown) {
            double r; riseRel.TryGetValue(NodeKey(n, run[i]), out r);
            hv[i] = WayGround(xs[i], zs[i]) + (n.bridge ? Math.Max(r, 0) : -Math.Max(dep[i], n.D));
            continue;
          }
          int a = i - 1; while (a >= 0 && double.IsNaN(hv[a])) a--;
          int b = i + 1; while (b < m && double.IsNaN(hv[b])) b++;
          if (a < 0) hv[i] = hv[b]; else if (b >= m) hv[i] = hv[a];
          else hv[i] = hv[a] + (hv[b] - hv[a]) * (dist[i] - dist[a]) / Math.Max(1e-6, dist[b] - dist[a]);
        }
        // densify to <= 8 m so the line follows the ground, and lift bridge decks to the measured surface
        var pts = new List<int[]>(); var el = new List<int>(); var orig = new List<bool>(); var pin = new List<bool>();
        for (int i = 0; i < m - 1; i++) {
          double L = dist[i + 1] - dist[i]; int steps = Math.Max(1, (int)Math.Ceiling(L / 8.0));
          double ux = (xs[i + 1] - xs[i]) / Math.Max(L, 1e-6), uz = (zs[i + 1] - zs[i]) / Math.Max(L, 1e-6);
          for (int s = 0; s < steps; s++) {
            double t = (double)s / steps, x = xs[i] + (xs[i + 1] - xs[i]) * t, z = zs[i] + (zs[i + 1] - zs[i]) * t;
            double h = hv[i] + (hv[i + 1] - hv[i]) * t;
            if (s > 0) {
              if (n.bridge) { float deck = Deck(x, z, ux, uz); if (!float.IsNaN(deck) && deck > h && deck < h + 30) h = deck; }
              else if (!n.tunnel) h = WayGround(x, z) - (dep[i] + (dep[i + 1] - dep[i]) * t);
            }
            pts.Add(new int[] { (int)Math.Round(x * 10), (int)Math.Round(z * 10) }); el.Add((int)Math.Round(h * 10)); orig.Add(s == 0);
            pin.Add(s == 0 && (i == 0 || uses[NodeKey(n, run[i])] > 1));
          }
        }
        pts.Add(new int[] { (int)Math.Round(xs[m - 1] * 10), (int)Math.Round(zs[m - 1] * 10) }); el.Add((int)Math.Round(hv[m - 1] * 10)); orig.Add(true); pin.Add(true);
        if (n.tunnel) { }
        else if (n.bridge) SmoothProfile(pts, el, pin, 0.08, 6);   // decks: gentle, no lumps from parapets or lamp posts
        else {
          for (int i = 0; i < pts.Count; i++) { int lv = OnList(LEVELS, pts[i], 0.15); if (lv >= 0) { el[i] = (int)Math.Round(LEVELS[lv][2] * 10); pin[i] = true; } }
          var raw = new List<int>(el); SmoothProfile(pts, el, pin);
          // a footpath up a hill steeper than a road is held on the hill, not carried above it
          bool off = false; bool ramp = false; foreach (var q in pts) if (OnList(RAMPS, q, 0.5) >= 0) ramp = true; if (!ramp && Rank(n) == 1 && PATHS.Contains(Tag(n.t, "highway") ?? "")) for (int i = 0; i < el.Count; i++) if (el[i] - raw[i] > 25) off = true;
          if (off) { el = raw; SmoothProfile(pts, el, pin, 0.4); nHill++; }
        }
        // terrain under at-grade roads is flattened to the road
        bool cutting = false; foreach (var dv in dep) if (dv > 0.5) cutting = true;
        bool walled = Tag(n.t, "name") == "Rhode Street" && n.refs.Count > 0 && Math.Abs(xs[0] + 207) < 8 && Math.Abs(zs[0] - 1120) < 14; if (walled) n.t["layer"] = "-1";
        string chw = Tag(n.t, "highway"); bool carRoad = chw != null && (NAV_CLASS.ContainsKey(chw) || chw == "road");
        if (!n.bridge && !n.tunnel)
          for (int i = 0; i < pts.Count - 1; i++) {
            if (walled) continue;
            if (cutting && el[i] < WayGround(pts[i][0] / 10.0, pts[i][1] / 10.0) * 10 - 15) continue;   // in a tunnel approach cutting
            carve.Add(new double[] { pts[i][0] / 10.0, pts[i][1] / 10.0, el[i] / 10.0, pts[i + 1][0] / 10.0, pts[i + 1][1] / 10.0, el[i + 1] / 10.0, half, carRoad ? 2 : 1 });
          }
        bool ps = n.tunnel && run[0] == n.refs[0], pe = n.tunnel && run[m - 1] == n.refs[n.refs.Count - 1];
        AddLine(n.t, pts, el, ps, pe);
      }
    }
    onDeck = false; Console.WriteLine("paths held on a steep hill: " + nHill);
    Console.WriteLine("bridge deck points measured from LIDAR: " + nDeck + " (estimated: " + nDeckMiss + ")");
  }

  static IEnumerable<Dictionary<string, object>> AllFeatures() {
    foreach (var kv in tiles) foreach (var o in kv.Value) yield return (Dictionary<string, object>)o;
    foreach (var o in global) yield return (Dictionary<string, object>)o;
  }
  static List<double[]> Ring(Dictionary<string, object> f) {
    var p = (int[])f["p"]; var r = new List<double[]>();
    for (int i = 0; i < p.Length; i += 2) r.Add(new double[] { p[i] / 10.0, p[i + 1] / 10.0 });
    return r;
  }
  static bool InRing(List<double[]> r, double x, double z) {
    bool c = false;
    for (int i = 0, j = r.Count - 1; i < r.Count; j = i++)
      if ((r[i][1] > z) != (r[j][1] > z) && x < (r[j][0] - r[i][0]) * (z - r[i][1]) / (r[j][1] - r[i][1]) + r[i][0]) c = !c;
    return c;
  }

  /// Streams and ditches follow the ground; buildings get their ground level and measured heights;
  /// inland lakes get their water level.
  // town-centre shopping streets: buildings fronting them get shop fronts in the game
  static readonly HashSet<string> SHOP_STREETS = new HashSet<string> { "High Street", "Railway Street", "King Street", "Canterbury Street",
    "Military Road", "The Brook", "Station Road", "Twydall Green", "Chatham Hill", "Medway Street", "Globe Lane", "Skinner Street", "Green Street", "Luton High Street", "Luton Road", "Luton Arches" };
  static Dictionary<long, List<double[]>> ShopRoads() {
    var g = new Dictionary<long, List<double[]>>();
    foreach (var n in net) {
      if (n.rail) continue; string nm = Tag(n.t, "name"); if (nm == null || !SHOP_STREETS.Contains(nm)) continue;
      int[] prev = null;
      foreach (var id in n.refs) {
        var q = P(id); if (q == null) { prev = null; continue; }
        if (prev != null) {
          var s = new double[] { prev[0] / 10.0, prev[1] / 10.0, q[0] / 10.0, q[1] / 10.0 };
          for (int cx = (int)Math.Floor(Math.Min(s[0], s[2]) / 50) - 1; cx <= (int)Math.Floor(Math.Max(s[0], s[2]) / 50) + 1; cx++)
            for (int cz = (int)Math.Floor(Math.Min(s[1], s[3]) / 50) - 1; cz <= (int)Math.Floor(Math.Max(s[1], s[3]) / 50) + 1; cz++) {
              long k = ((long)cx << 32) ^ (uint)cz; List<double[]> l; if (!g.TryGetValue(k, out l)) { l = new List<double[]>(); g[k] = l; } l.Add(s);
            }
        }
        prev = q;
      }
    }
    return g;
  }
  static bool NearShopRoad(Dictionary<long, List<double[]>> g, List<double[]> ring) {
    foreach (var q in ring) {
      List<double[]> l; if (!g.TryGetValue(((long)Math.Floor(q[0] / 50) << 32) ^ (uint)Math.Floor(q[1] / 50), out l)) continue;
      foreach (var s in l) {
        double dx = s[2] - s[0], dz = s[3] - s[1], L2 = dx * dx + dz * dz;
        double t = L2 < 1e-9 ? 0 : Math.Max(0, Math.Min(1, ((q[0] - s[0]) * dx + (q[1] - s[1]) * dz) / L2));
        double ex = s[0] + dx * t - q[0], ez = s[1] + dz * t - q[1];
        if (ex * ex + ez * ez < 11.0 * 11.0) return true;
      }
    }
    return false;
  }

  static int nFloor = 0;
  static string Measure() {
    int nb = 0, nm = 0, nl = 0, ns = 0;
    var shopRoads = ShopRoads();
    foreach (var f in AllFeatures()) {
      var t = (Dictionary<string, object>)f["t"]; var p = (int[])f["p"];
      string ww = Tag(t, "waterway");
      if (ww != null && ww != "riverbank" && ww != "dock" && !f.ContainsKey("e")) {
        var pts = new List<int>(); var el = new List<int>();
        int np = p.Length / 2;
        for (int k = 0; k < np; k++) {
          int i = k * 2; double x0 = p[i] / 10.0, z0 = p[i + 1] / 10.0;
          if (k == np - 1) { pts.Add(p[i]); pts.Add(p[i + 1]); el.Add((int)Math.Round(GroundAt(x0, z0) * 10)); break; }
          double x1 = p[i + 2] / 10.0, z1 = p[i + 3] / 10.0, L = Math.Sqrt((x1 - x0) * (x1 - x0) + (z1 - z0) * (z1 - z0));
          int steps = Math.Max(1, (int)Math.Ceiling(L / 8.0));
          for (int s = 0; s < steps; s++) {
            double x = x0 + (x1 - x0) * s / steps, z = z0 + (z1 - z0) * s / steps;
            pts.Add((int)Math.Round(x * 10)); pts.Add((int)Math.Round(z * 10)); el.Add((int)Math.Round(GroundAt(x, z) * 10));
          }
        }
        f["p"] = pts.ToArray(); f["e"] = el.ToArray();
        continue;
      }
      if (t.ContainsKey("building") && !t.ContainsKey("highway")) {
        nb++;
        var r = Ring(f); double x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9; double gmin = 1e9;
        foreach (var q in r) { x0 = Math.Min(x0, q[0]); x1 = Math.Max(x1, q[0]); z0 = Math.Min(z0, q[1]); z1 = Math.Max(z1, q[1]); gmin = Math.Min(gmin, GroundAt(q[0], q[1])); }
        var nd = new List<float>(); int total = 0;
        for (double z = z0 + 1.25; z < z1; z += 2.5) for (double x = x0 + 1.25; x < x1; x += 2.5) {
          if (!InRing(r, x, z)) continue;
          gmin = Math.Min(gmin, GroundAt(x, z));
          float s = Lidar.Surface(x, z); if (float.IsNaN(s)) continue;
          total++; float h = s - GroundAt(x, z) - Cleared(x, z); if (h > 1.8f) nd.Add(h);
        }
        if (total == 0) { float s = Lidar.Surface((x0 + x1) / 2, (z0 + z1) / 2); if (!float.IsNaN(s)) { total = 1; float h = s - GroundAt((x0 + x1) / 2, (z0 + z1) / 2); if (h > 1.8f) nd.Add(h); } }
        int fl = OnList(FLOORS, new int[] { (int)Math.Round((x0 + x1) * 5), (int)Math.Round((z0 + z1) * 5) }, 0.3); 
        double over = 0; if (fl >= 0) { double sum = 0; int cnt = 0; foreach (var q in r) { sum += GroundAt(q[0], q[1]); cnt++; } gmin = FLOORS[fl][2]; over = Math.Max(0, gmin - sum / cnt); nFloor++; }
        t["_g"] = ((int)Math.Round(gmin * 10)).ToString();
        string bt = Tag(t, "building");
        if ((x1 - x0) * (z1 - z0) < 4000 && bt != "garage" && bt != "garages" && bt != "shed" && bt != "church" && NearShopRoad(shopRoads, r)) { t["_shop"] = "1"; ns++; }
        if (nd.Count > 0 && nd.Count * 10 >= total * 4 && !t.ContainsKey("height")) {
          nd.Sort();
          double hw = nd[(int)(nd.Count * 0.3)], hr = nd[Math.Min(nd.Count - 1, (int)(nd.Count * 0.92))];
          hw -= over; hr -= over;   // the roof stays where it was measured
          hw = Math.Max(2.4, Math.Min(150, hw)); hr = Math.Max(hw, Math.Min(hw + 8, hr));
          t["_hw"] = ((int)Math.Round(hw * 10)).ToString(); t["_hr"] = ((int)Math.Round(hr * 10)).ToString(); nm++;
        }
        continue;
      }
      if (Tag(t, "natural") == "water" || Tag(t, "landuse") == "reservoir" || Tag(t, "landuse") == "basin" || ww == "riverbank" || ww == "dock") {
        var r = Ring(f); var gs = new List<float>();
        double x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9;
        foreach (var q in r) { x0 = Math.Min(x0, q[0]); x1 = Math.Max(x1, q[0]); z0 = Math.Min(z0, q[1]); z1 = Math.Max(z1, q[1]); }
        double step = Math.Max(5, Math.Max(x1 - x0, z1 - z0) / 40);
        for (double z = z0 + step / 2; z < z1; z += step) for (double x = x0 + step / 2; x < x1; x += step) if (InRing(r, x, z)) gs.Add(GroundAt(x, z));
        foreach (var q in r) gs.Add(GroundAt(q[0], q[1]));
        gs.Sort();
        double wl = gs[(int)(gs.Count * 0.15)];
        if (wl > WATER_LEVEL + 0.8) { t["_wl"] = ((int)Math.Round((wl + 0.1) * 10)).ToString(); nl++; }
        else t["_wl"] = "sea";
      }
    }
    Console.WriteLine("floors set at the pavement: " + nFloor + " of " + FLOORS.Length);
    return string.Format(", {0} buildings ({1} with LIDAR heights, {3} with shop fronts), {2} inland lakes", nb, nm, nl, ns);
  }

  /// Real trees: tops of the tree canopy in the LIDAR surface model (local highest points of
  /// surface minus ground, away from buildings, bridges and water). One feature of points per tile.
  static string LidarTrees() {
    const double R = 5.0; const int G = 500;
    var bgrid = new Dictionary<long, List<List<int[]>>>();
    foreach (var f in AllFeatures()) {
      var t = (Dictionary<string, object>)f["t"]; if (!t.ContainsKey("building") || t.ContainsKey("highway")) continue;
      var p = (int[])f["p"]; var ring = new List<int[]>(); int x0 = int.MaxValue, z0 = int.MaxValue, x1 = int.MinValue, z1 = int.MinValue;
      for (int i = 0; i < p.Length; i += 2) { ring.Add(new int[] { p[i], p[i + 1] }); x0 = Math.Min(x0, p[i]); x1 = Math.Max(x1, p[i]); z0 = Math.Min(z0, p[i + 1]); z1 = Math.Max(z1, p[i + 1]); }
      for (int cx = (int)Math.Floor((x0 - 40) / (double)G); cx <= (int)Math.Floor((x1 + 40) / (double)G); cx++)
        for (int cz = (int)Math.Floor((z0 - 40) / (double)G); cz <= (int)Math.Floor((z1 + 40) / (double)G); cz++) {
          long k = ((long)cx << 32) ^ (uint)cz; List<List<int[]>> l; if (!bgrid.TryGetValue(k, out l)) { l = new List<List<int[]>>(); bgrid[k] = l; } l.Add(ring);
        }
    }
    var avoid = new HashSet<long>();   // 20 m cells near bridges and raised roads
    foreach (var n in net) if (n.bridge || n.rail) foreach (var id in n.refs) { var q = P(id); if (q != null) for (int a = -1; a <= 1; a++) for (int b = -1; b <= 1; b++) avoid.Add(((long)(q[0] / 200 + a) << 32) ^ (uint)(q[1] / 200 + b)); }
    Func<double, double, bool> inBuilding = (x, z) => {
      foreach (var o in new double[][] { new double[] { 0, 0 }, new double[] { 2.5, 0 }, new double[] { -2.5, 0 }, new double[] { 0, 2.5 }, new double[] { 0, -2.5 } }) {
        double qx = (x + o[0]) * 10, qz = (z + o[1]) * 10;
        List<List<int[]>> l; if (!bgrid.TryGetValue(((long)Math.Floor(qx / G) << 32) ^ (uint)Math.Floor(qz / G), out l)) continue;
        foreach (var r in l) if (InPolyI(r, qx, qz)) return true;
      }
      return false;
    };
    int gw = Lidar.gw, gh = Lidar.gh; var nd = new float[gw * gh];
    System.Threading.Tasks.Parallel.For(0, gh, j => {
      for (int i = 0; i < gw; i++) {
        double x = Lidar.gx0 + i * R, z = Lidar.gz0 + j * R;
        float s = Lidar.Surface(x, z); nd[j * gw + i] = float.IsNaN(s) ? 0 : s - (heapOld.ContainsKey(j * gw + i) ? heapOld[j * gw + i] : Lidar.G[j * gw + i]);
      }
    });
    var perTile = new Dictionary<string, List<int>>(); int total = 0;
    var rnd = new Random(7);
    for (int j = 1; j < gh - 1; j++) for (int i = 1; i < gw - 1; i++) {
      float h = nd[j * gw + i]; if (h < 2.5f || h > 32f) continue;
      bool top = true;
      for (int b = -1; b <= 1 && top; b++) for (int a = -1; a <= 1; a++) { if (a == 0 && b == 0) continue; if (nd[(j + b) * gw + i + a] > h) { top = false; break; } }
      if (!top) continue;
      // canopy, not a wall edge: most neighbours are raised too, and not all at the same height (roofs are flat)
      int raised = 0; float mn = h, mx = h;
      for (int b = -1; b <= 1; b++) for (int a = -1; a <= 1; a++) { float v = nd[(j + b) * gw + i + a]; if (v > 1.5f) raised++; mn = Math.Min(mn, v); mx = Math.Max(mx, v); }
      if (raised < 4) continue;
      double x = Lidar.gx0 + i * R + (rnd.NextDouble() - 0.5) * 2.0, z = Lidar.gz0 + j * R + (rnd.NextDouble() - 0.5) * 2.0;
      if (Lidar.G[j * gw + i] < WATER_LEVEL + 0.3) continue;
      if (avoid.Contains(((long)Math.Floor(x * 10 / 200) << 32) ^ (uint)Math.Floor(z * 10 / 200))) continue;
      if (inBuilding(x, z)) continue;
      string key = Key((int)(x * 10), (int)(z * 10));
      List<int> l; if (!perTile.TryGetValue(key, out l)) { l = new List<int>(); perTile[key] = l; }
      l.Add((int)Math.Round(x * 10)); l.Add((int)Math.Round(z * 10)); l.Add((int)Math.Round(Lidar.Ground(x, z) * 10)); l.Add((int)Math.Round(h * 10));
      total++;
    }
    foreach (var kv in perTile) {
      var f = new Dictionary<string, object>(); f["t"] = new Dictionary<string, object> { { "_trees", "1" } }; f["p"] = new int[0]; f["tr"] = kv.Value.ToArray();
      List<object> l; if (!tiles.TryGetValue(kv.Key, out l)) { l = new List<object>(); tiles[kv.Key] = l; } l.Add(f);
    }
    return ", " + total + " trees from LIDAR canopy";
  }

  // Ground cut back round the end of a road at the foot of a cliff. x z radius height
  static readonly double[][] CLEAR = { new double[] {1352.7,1938.6,9.0,66.4} };   // Ward View, Gillingham
  static void Carve() {
    int gw = Lidar.gw, gh = Lidar.gh; double res = Lidar.DTM_RES;
    var wt = new float[gw * gh]; var tv = new float[gw * gh]; var pr = new byte[gw * gh];
    foreach (var c in carve) {
      double half = c[6], core = half + 3.0, outer = half + 12.0;
      double minx = Math.Min(c[0], c[3]) - outer, maxx = Math.Max(c[0], c[3]) + outer, minz = Math.Min(c[1], c[4]) - outer, maxz = Math.Max(c[1], c[4]) + outer;
      int i0 = Math.Max(0, (int)Math.Floor((minx - Lidar.gx0) / res)), i1 = Math.Min(gw - 1, (int)Math.Ceiling((maxx - Lidar.gx0) / res));
      int j0 = Math.Max(0, (int)Math.Floor((minz - Lidar.gz0) / res)), j1 = Math.Min(gh - 1, (int)Math.Ceiling((maxz - Lidar.gz0) / res));
      double dx = c[3] - c[0], dz = c[4] - c[1], L2 = dx * dx + dz * dz;
      for (int j = j0; j <= j1; j++) for (int i = i0; i <= i1; i++) {
        double x = Lidar.gx0 + i * res, z = Lidar.gz0 + j * res;
        double t = L2 > 1e-9 ? Math.Max(0, Math.Min(1, ((x - c[0]) * dx + (z - c[1]) * dz) / L2)) : 0;
        double px = c[0] + dx * t - x, pz = c[1] + dz * t - z, d = Math.Sqrt(px * px + pz * pz);
        if (d > outer) continue;
        double w = d <= core ? 1.0 : 1.0 - (d - core) / (outer - core); w = w * w * (3 - 2 * w);
        int k = j * gw + i;
        // roads cars drive on win over footpaths, so a path can never lift the ground through a road
        byte prio = (byte)(c.Length > 7 ? c[7] : 1); bool inCore = d <= half + 1.0;
        byte pk = (byte)(inCore ? prio * 2 : 1);
        if (pk > pr[k] || (pk == pr[k] && w > wt[k])) { pr[k] = pk; wt[k] = (float)w; tv[k] = (float)(c[2] + (c[5] - c[2]) * t - (prio == 2 ? 0.35 : 0.2)); }
      }
    }
    for (int k = 0; k < gw * gh; k++) if (wt[k] > 0) Lidar.G[k] = Lidar.G[k] * (1 - wt[k]) + tv[k] * wt[k];
  }

  static void WriteGz(string path, byte[] data) {
    using (var fs = File.Create(path)) using (var gz = new GZipStream(fs, CompressionLevel.Optimal)) gz.Write(data, 0, data.Length);
  }

  static string LandKind(Dictionary<string, object> t) {
    if (t.ContainsKey("building")) return null;
    string ww = Tag(t, "waterway"), lu = Tag(t, "landuse"), hw = Tag(t, "highway");
    if (Tag(t, "natural") == "water" || lu == "reservoir" || lu == "basin" || ww == "riverbank" || ww == "dock") return "water";
    if (hw != null) return Tag(t, "area") == "yes" ? "hw:" + hw : null;
    if (t.ContainsKey("leisure")) return Tag(t, "leisure");
    if (lu != null) return lu;
    if (t.ContainsKey("natural")) return Tag(t, "natural");
    if (Tag(t, "amenity") == "parking") return "parking";
    return null;
  }

  /// Per-tile files: h_i_j.bin (201 x 201 ground heights, 5 m, int16 decimetres) and
  /// l_i_j.bin (500 x 500 land cover classes, 2 m, uint8), both gzip; plus a coarse 50 m ground map.
  static string WriteTerrain(string dataDir, List<string> keys) {
    string dir = Path.Combine(dataDir, "terrain"); Directory.CreateDirectory(dir);
    foreach (var f in Directory.GetFiles(dir, "*.bin")) File.Delete(f);
    // land cover polygons, painted biggest first, water and paved areas last
    var classes = new List<string>(); var polys = new List<object[]>();
    foreach (var f in AllFeatures()) {
      var t = (Dictionary<string, object>)f["t"]; string kind = LandKind(t); if (kind == null) continue;
      var p = (int[])f["p"]; if (p.Length < 8 || p[0] != p[p.Length - 2] || p[1] != p[p.Length - 1]) continue;
      int ci = classes.IndexOf(kind); if (ci < 0) { classes.Add(kind); ci = classes.Count - 1; }
      var r = Ring(f); double a = 0; for (int i = 0, j = r.Count - 1; i < r.Count; j = i++) a += (r[j][0] - r[i][0]) * (r[j][1] + r[i][1]);
      int prio = kind == "water" ? 2 : (kind.StartsWith("hw:") ? 1 : 0);
      polys.Add(new object[] { r, ci + 1, prio, Math.Abs(a / 2) });
    }
    polys.Sort((A, B) => (int)A[2] != (int)B[2] ? ((int)A[2]).CompareTo((int)B[2]) : ((double)B[3]).CompareTo((double)A[3]));
    int ti0 = (int)Math.Floor(Lidar.gx0 / TILE), ti1 = (int)Math.Floor((Lidar.gx0 + (Lidar.gw - 1) * Lidar.DTM_RES - 1) / TILE);
    int tj0 = (int)Math.Floor(Lidar.gz0 / TILE), tj1 = (int)Math.Floor((Lidar.gz0 + (Lidar.gh - 1) * Lidar.DTM_RES - 1) / TILE);
    const int LN = 500; const double LR = 2.0; const int HN = 201;
    var land = new Dictionary<string, byte[]>();
    for (int tj = tj0; tj <= tj1; tj++) for (int ti = ti0; ti <= ti1; ti++) land[ti + "_" + tj] = new byte[LN * LN];
    foreach (var po in polys) {
      var r = (List<double[]>)po[0]; byte cls = (byte)(int)po[1];
      double x0 = 1e9, x1 = -1e9, z0 = 1e9, z1 = -1e9;
      foreach (var q in r) { x0 = Math.Min(x0, q[0]); x1 = Math.Max(x1, q[0]); z0 = Math.Min(z0, q[1]); z1 = Math.Max(z1, q[1]); }
      int r0 = (int)Math.Floor(z0 / LR), r1 = (int)Math.Ceiling(z1 / LR);
      var xsx = new List<double>();
      for (int row = r0; row <= r1; row++) {
        double zc = (row + 0.5) * LR; xsx.Clear();
        for (int i = 0, j = r.Count - 1; i < r.Count; j = i++)
          if ((r[i][1] > zc) != (r[j][1] > zc)) xsx.Add(r[i][0] + (zc - r[i][1]) * (r[j][0] - r[i][0]) / (r[j][1] - r[i][1]));
        xsx.Sort();
        int tj = (int)Math.Floor(zc / TILE); int py = row - tj * (TILE / (int)LR);
        for (int k = 0; k + 1 < xsx.Count; k += 2) {
          int c0 = (int)Math.Ceiling(xsx[k] / LR - 0.5), c1 = (int)Math.Floor(xsx[k + 1] / LR - 0.5);
          for (int col = c0; col <= c1; col++) {
            int ti = (int)Math.Floor(col * LR / TILE); byte[] arr;
            if (!land.TryGetValue(ti + "_" + tj, out arr)) continue;
            arr[py * LN + (col - ti * (TILE / (int)LR))] = cls;
          }
        }
      }
    }
    int written = 0; var have = new HashSet<string>(keys);
    for (int tj = tj0; tj <= tj1; tj++) for (int ti = ti0; ti <= ti1; ti++) {
      string key = ti + "_" + tj;
      var hb = new byte[HN * HN * 2];
      for (int b = 0; b < HN; b++) for (int a = 0; a < HN; a++) {
        int gi = Math.Max(0, Math.Min(Lidar.gw - 1, (int)Math.Round((ti * TILE + a * Lidar.DTM_RES - Lidar.gx0) / Lidar.DTM_RES)));
        int gj = Math.Max(0, Math.Min(Lidar.gh - 1, (int)Math.Round((tj * TILE + b * Lidar.DTM_RES - Lidar.gz0) / Lidar.DTM_RES)));
        double wx = ti * TILE + a * Lidar.DTM_RES, wz = tj * TILE + b * Lidar.DTM_RES; float hg = wx > GridEnd() && wz > 4700 ? GroundAt(wx, wz) : Lidar.G[gj * Lidar.gw + gi];
        short v = (short)Math.Max(-32000, Math.Min(32000, Math.Round(hg * 10)));
        hb[(b * HN + a) * 2] = (byte)(v & 0xff); hb[(b * HN + a) * 2 + 1] = (byte)((v >> 8) & 0xff);
      }
      WriteGz(Path.Combine(dir, "h_" + key + ".bin"), hb);
      WriteGz(Path.Combine(dir, "l_" + key + ".bin"), land[key]);
      if (!have.Contains(key)) { keys.Add(key); have.Add(key); File.WriteAllText(Path.Combine(dataDir, "tiles", "t_" + key + ".json"), "[]"); }
      written++;
    }
    // coarse map for the distant view
    const int STEP = 10; int cw = (Lidar.gw - 1) / STEP + 1, ch = (Lidar.gh - 1) / STEP + 1;
    var cb = new byte[cw * ch * 2];
    for (int j = 0; j < ch; j++) for (int i = 0; i < cw; i++) {
      short v = (short)Math.Round(Lidar.G[(j * STEP) * Lidar.gw + i * STEP] * 10);
      cb[(j * cw + i) * 2] = (byte)(v & 0xff); cb[(j * cw + i) * 2 + 1] = (byte)((v >> 8) & 0xff);
    }
    WriteGz(Path.Combine(dir, "coarse.bin"), cb);
    var inv = System.Globalization.CultureInfo.InvariantCulture;
    var cl = new StringBuilder(); for (int i = 0; i < classes.Count; i++) cl.Append((i > 0 ? "," : "") + "\"" + classes[i].Replace("\"", "") + "\"");
    File.WriteAllText(Path.Combine(dir, "terrain.json"), string.Format(inv,
      "{{\"res\":{0},\"n\":{1},\"land_res\":{2},\"land_n\":{3},\"water_level\":{4},\"coarse\":{{\"x0\":{5},\"z0\":{6},\"res\":{7},\"w\":{8},\"h\":{9}}},\"classes\":[{10}]}}",
      Lidar.DTM_RES, HN, LR, LN, WATER_LEVEL, Lidar.gx0, Lidar.gz0, Lidar.DTM_RES * STEP, cw, ch, cl));
    return ", terrain tiles " + written + ", land classes " + classes.Count;
  }

  // Water map: the coastline has land on its left and water on its right. Rasterise it as walls,
  // split the map into connected regions, and let probes on each side vote on which regions are water.
  const double CELL = 5.0;
  static string BuildMask(string dataDir) {
    double mx0 = (W - LON0) * LONM, mx1 = (E - LON0) * LONM, mz0 = -(N - LAT0) * LATM, mz1 = -(S - LAT0) * LATM;
    int gw = (int)Math.Ceiling((mx1 - mx0) / CELL), gh = (int)Math.Ceiling((mz1 - mz0) / CELL);
    var wall = new byte[gw * gh];
    Action<double, double> mark = (x, z) => {
      int cx = (int)((x - mx0) / CELL), cz = (int)((z - mz0) / CELL);
      for (int a = 0; a < 2; a++) for (int b = 0; b < 2; b++) { int X = cx + a, Z = cz + b; if (X >= 0 && Z >= 0 && X < gw && Z < gh) wall[Z * gw + X] = 1; }
    };
    var votes = new List<int[]>();
    foreach (var run in coast) for (int i = 0; i < run.Count - 1; i++) {
      double ax = run[i][0] / 10.0, az = run[i][1] / 10.0, bx = run[i+1][0] / 10.0, bz = run[i+1][1] / 10.0;
      double dx = bx - ax, dz = bz - az, L = Math.Sqrt(dx * dx + dz * dz); if (L < 0.01) continue;
      int n = (int)(L / (CELL * 0.4)) + 1;
      for (int k = 0; k <= n; k++) mark(ax + dx * k / n, az + dz * k / n);
      double rx = -dz / L, rz = dx / L;
      for (double s = L / 2 % 25; s < L; s += 25) {
        double px = ax + dx * s / L, pz = az + dz * s / L;
        votes.Add(new int[] { (int)((px + rx * 20 - mx0) / CELL), (int)((pz + rz * 20 - mz0) / CELL), 1 });
        votes.Add(new int[] { (int)((px - rx * 20 - mx0) / CELL), (int)((pz - rz * 20 - mz0) / CELL), -1 });
      }
    }
    var label = new int[gw * gh]; int nl = 0; var q = new Queue<int>();
    for (int i = 0; i < label.Length; i++) {
      if (wall[i] == 1 || label[i] != 0) continue;
      label[i] = ++nl; q.Enqueue(i);
      while (q.Count > 0) {
        int c = q.Dequeue(), x = c % gw, z = c / gw;
        if (x > 0 && wall[c-1] == 0 && label[c-1] == 0) { label[c-1] = nl; q.Enqueue(c-1); }
        if (x < gw-1 && wall[c+1] == 0 && label[c+1] == 0) { label[c+1] = nl; q.Enqueue(c+1); }
        if (z > 0 && wall[c-gw] == 0 && label[c-gw] == 0) { label[c-gw] = nl; q.Enqueue(c-gw); }
        if (z < gh-1 && wall[c+gw] == 0 && label[c+gw] == 0) { label[c+gw] = nl; q.Enqueue(c+gw); }
      }
    }
    var score = new int[nl + 1];
    foreach (var v in votes) { if (v[0] < 0 || v[1] < 0 || v[0] >= gw || v[1] >= gh) continue; int c = v[1] * gw + v[0]; if (wall[c] == 0) score[label[c]] += v[2]; }
    wgrid = new byte[gw * gh]; wgw = gw; wgh = gh; wgx0 = mx0; wgz0 = mz0;
    for (int i = 0; i < wgrid.Length; i++) wgrid[i] = (byte)(wall[i] == 0 && score[label[i]] > 0 ? 1 : 0);
    // rivers mapped as areas: fill them in too
    var extra = new byte[gw * gh]; int filled = 0;
    foreach (var r in riverPolys) {
      int z0 = int.MaxValue, z1 = int.MinValue; foreach (var p in r) { z0 = Math.Min(z0, p[1]); z1 = Math.Max(z1, p[1]); }
      int r0 = Math.Max(0, (int)Math.Floor((z0 / 10.0 - mz0) / CELL)), r1 = Math.Min(gh - 1, (int)Math.Ceiling((z1 / 10.0 - mz0) / CELL));
      var xs = new List<double>();
      for (int row = r0; row <= r1; row++) {
        double zc = mz0 + (row + 0.5) * CELL; xs.Clear();
        for (int i = 0, j = r.Count - 1; i < r.Count; j = i++) {
          double zi = r[i][1] / 10.0, zj = r[j][1] / 10.0;
          if ((zi > zc) != (zj > zc)) xs.Add(r[i][0] / 10.0 + (zc - zi) * (r[j][0] - r[i][0]) / 10.0 / (zj - zi));
        }
        xs.Sort();
        for (int k = 0; k + 1 < xs.Count; k += 2) {
          int c0 = Math.Max(0, (int)Math.Ceiling((xs[k] - mx0) / CELL - 0.5)), c1 = Math.Min(gw - 1, (int)Math.Floor((xs[k + 1] - mx0) / CELL - 0.5));
          for (int col = c0; col <= c1; col++) { int c = row * gw + col; if (wgrid[c] == 0) filled++; wgrid[c] = 1; extra[c] = 1; }
        }
      }
    }
    Console.WriteLine("river areas added to the water map: " + riverPolys.Count + " (" + filled + " cells)");
    int ow = gw / 2, oh = gh / 2, waterPx = 0;
    using (var bmp = new System.Drawing.Bitmap(ow, oh, System.Drawing.Imaging.PixelFormat.Format24bppRgb)) {
      var bd = bmp.LockBits(new System.Drawing.Rectangle(0, 0, ow, oh), System.Drawing.Imaging.ImageLockMode.WriteOnly, bmp.PixelFormat);
      var row = new byte[bd.Stride];
      for (int y = 0; y < oh; y++) {
        for (int x = 0; x < ow; x++) {
          double sum = 0;
          for (int a = 0; a < 2; a++) for (int b = 0; b < 2; b++) { int c = (y * 2 + b) * gw + x * 2 + a; sum += extra[c] == 1 ? 1 : (wall[c] == 1 ? 0.5 : (score[label[c]] > 0 ? 1 : 0)); }
          byte val = (byte)Math.Round(sum / 4 * 255); if (val > 127) waterPx++;
          row[x * 3] = row[x * 3 + 1] = row[x * 3 + 2] = val;
        }
        System.Runtime.InteropServices.Marshal.Copy(row, 0, bd.Scan0 + y * bd.Stride, bd.Stride);
      }
      bmp.UnlockBits(bd);
      bmp.Save(Path.Combine(dataDir, "water_mask.png"), System.Drawing.Imaging.ImageFormat.Png);
      // a coloured copy for the minimap: blue water, see-through land
      using (var mm = new System.Drawing.Bitmap(ow / 2, oh / 2, System.Drawing.Imaging.PixelFormat.Format32bppArgb)) {
        var blue = System.Drawing.Color.FromArgb(255, 74, 128, 176);
        for (int y = 0; y < oh / 2; y++) for (int x = 0; x < ow / 2; x++)
          if (bmp.GetPixel(x * 2, y * 2).R > 127) mm.SetPixel(x, y, blue);
        mm.Save(Path.Combine(dataDir, "water_map.png"), System.Drawing.Imaging.ImageFormat.Png);
      }
    }
    File.WriteAllText(Path.Combine(dataDir, "meta.json"), string.Format(System.Globalization.CultureInfo.InvariantCulture,
      "{{\"x0\":{0:F2},\"z0\":{1:F2},\"w\":{2:F2},\"h\":{3:F2},\"lat0\":{4},\"lon0\":{5},\"lonm\":{6:F4},\"latm\":{7}}}", mx0, mz0, ow * CELL * 2, oh * CELL * 2, LAT0, LON0, LONM, LATM));
    return ", water map " + ow + "x" + oh + " (" + (100.0 * waterPx / (ow * oh)).ToString("F1") + "% water)";
  }

  static string Key(int x, int z) { return ((int)Math.Floor(x / (TILE * 10.0))) + "_" + ((int)Math.Floor(z / (TILE * 10.0))); }
  static void Add(string key, Dictionary<string, object> tags, List<int[]> pts, List<int> el = null) {
    var flat = new int[pts.Count * 2];
    for (int i = 0; i < pts.Count; i++) { flat[i*2] = pts[i][0]; flat[i*2+1] = pts[i][1]; }
    var f = new Dictionary<string, object>(); f["t"] = tags; f["p"] = flat;
    if (el != null) { bool any = false; foreach (var h in el) if (h != 0) { any = true; break; } if (any) f["e"] = el.ToArray(); }
    if (key == null) { global.Add(f); return; }
    List<object> l; if (!tiles.TryGetValue(key, out l)) { l = new List<object>(); tiles[key] = l; }
    l.Add(f);
  }
  static List<List<int[]>> osmBuildings = new List<List<int[]>>();
  static void AddPoly(Dictionary<string, object> tags, List<int[]> pts) {
    if (pts.Count < 4) return;
    if (tags.ContainsKey("building")) osmBuildings.Add(pts);
    if (Tag(tags, "natural") == "water" || Tag(tags, "waterway") == "riverbank") waterPolys.Add(pts);
    string wt = Tag(tags, "water");
    if (Tag(tags, "waterway") == "riverbank" || (Tag(tags, "natural") == "water" && (wt == "river" || wt == "tidal" || wt == "canal" || wt == "stream_pool" || wt == "lock"))) riverPolys.Add(pts);
    int x0=int.MaxValue,z0=int.MaxValue,x1=int.MinValue,z1=int.MinValue;
    foreach (var p in pts) { x0=Math.Min(x0,p[0]); x1=Math.Max(x1,p[0]); z0=Math.Min(z0,p[1]); z1=Math.Max(z1,p[1]); }
    if (x1 - x0 > 20000 || z1 - z0 > 20000) Add(null, tags, pts);   // over 2 km across: always loaded
    else Add(Key((x0+x1)/2, (z0+z1)/2), tags, pts);
  }
  static void AddLine(Dictionary<string, object> tags, List<int[]> pts, List<int> el = null, bool ps = false, bool pe = false) {
    if (pts.Count < 2) return;
    if (Runs(NOT_DRAWN, pts)) { tags = new Dictionary<string, object>(tags); tags["highway"] = "proposed"; }
    if (Runs(NO_TUNNEL, pts)) { tags = new Dictionary<string, object>(tags); tags.Remove("tunnel"); tags.Remove("layer"); ps = pe = false; }
    int start = 0; string cur = Key(pts[0][0], pts[0][1]);
    for (int i = 1; i < pts.Count; i++) {
      string k = Key(pts[i][0], pts[i][1]);
      if (k != cur || i == pts.Count - 1) {
        var t = tags;
        bool first = start == 0, last = i == pts.Count - 1;
        if ((ps && first) || (pe && last)) { t = new Dictionary<string, object>(tags); if (ps && first) t["_ps"] = "1"; if (pe && last) t["_pe"] = "1"; }
        Add(cur, t, pts.GetRange(start, i - start + 1), el == null ? null : el.GetRange(start, i - start + 1));
        start = i; cur = k;
      }
    }
  }
  static bool Same(int[] a, int[] b) { return a[0]==b[0] && a[1]==b[1]; }
  /// closeAtEdge: an outline that runs off the map is closed with a straight line where both loose ends
  /// lie in the margin outside the playable area (big rivers mapped as one huge area).
  static bool InMargin(int[] p) {
    double x = p[0] / 10.0, z = p[1] / 10.0;
    double mx0 = (W - LON0) * LONM, mx1 = (E - LON0) * LONM, mz0 = -(N - LAT0) * LATM, mz1 = -(S - LAT0) * LATM;
    return x < mx0 + 50 || x > mx1 - 50 || z < mz0 + 50 || z > mz1 - 50;
  }
  static List<List<int[]>> Stitch(List<List<int[]>> parts, bool closeAtEdge = false) {
    var rings = new List<List<int[]>>(); var open = new List<List<int[]>>();
    var pool = new List<List<int[]>>(parts);
    while (pool.Count > 0) {
      var cur = new List<int[]>(pool[pool.Count-1]); pool.RemoveAt(pool.Count-1);
      bool grew = true;
      while (!Same(cur[0], cur[cur.Count-1]) && grew) {
        grew = false;
        for (int i = 0; i < pool.Count; i++) {
          var s = pool[i]; var last = cur[cur.Count-1];
          if (Same(s[0], last)) cur.AddRange(s.GetRange(1, s.Count-1));
          else if (Same(s[s.Count-1], last)) { var r = new List<int[]>(s); r.Reverse(); cur.AddRange(r.GetRange(1, r.Count-1)); }
          else continue;
          pool.RemoveAt(i); grew = true; break;
        }
      }
      if (Same(cur[0], cur[cur.Count-1]) && cur.Count >= 4) rings.Add(cur);
      else if (closeAtEdge && cur.Count >= 3) open.Add(cur);
    }
    // join loose chains end to start through the margin, nearest first, then close
    while (open.Count > 0) {
      var cur = open[open.Count - 1]; open.RemoveAt(open.Count - 1);
      for (int guard = 0; guard < 50 && open.Count > 0; guard++) {
        var last = cur[cur.Count - 1]; if (!InMargin(last)) break;
        int bi = -1; bool rev = false; double bd = double.MaxValue;
        for (int i = 0; i < open.Count; i++) {
          var a = open[i][0]; var b = open[i][open[i].Count - 1];
          double da = Math.Pow(a[0] - last[0], 2) + Math.Pow(a[1] - last[1], 2), db = Math.Pow(b[0] - last[0], 2) + Math.Pow(b[1] - last[1], 2);
          if (InMargin(a) && da < bd) { bd = da; bi = i; rev = false; }
          if (InMargin(b) && db < bd) { bd = db; bi = i; rev = true; }
        }
        double close = Math.Pow(cur[0][0] - last[0], 2) + Math.Pow(cur[0][1] - last[1], 2);
        if (bi < 0 || close <= bd) break;
        var nx = new List<int[]>(open[bi]); if (rev) nx.Reverse(); open.RemoveAt(bi); cur.AddRange(nx);
      }
      if (InMargin(cur[0]) && InMargin(cur[cur.Count - 1]) && cur.Count >= 3) { cur.Add(cur[0]); rings.Add(cur); }
    }
    return rings;
  }
  static string Tag(Dictionary<string, object> t, string k) { object v; return t.TryGetValue(k, out v) ? (string)v : null; }

  static void Way(Dictionary<string, object> tags, long id, List<long> refs) {
    var pts = new List<int[]>(); var runs = new List<List<int[]>>(); bool complete = true;
    foreach (var r in refs) {
      long v; if (nodes.TryGetValue(r, out v)) { var p = new int[] { (int)(v >> 32), (int)(v & 0xffffffff) }; if (pts.Count == 0 || !Same(pts[pts.Count-1], p)) pts.Add(p); }
      else { complete = false; if (pts.Count >= 2) runs.Add(pts); pts = new List<int[]>(); }
    }
    if (pts.Count >= 2) runs.Add(pts);
    if (runs.Count == 0) return;
    if (complete) wayGeom[id] = runs[0]; else wayCut[id] = runs;
    bool interesting = false; foreach (var k in tags.Keys) if (k != "name" && k != "ref") { interesting = true; break; }
    if (!interesting) return;
    string hw = Tag(tags, "highway"), ww = Tag(tags, "waterway"), nat = Tag(tags, "natural");
    bool isLine = tags.ContainsKey("railway") || (ww != null && ww != "riverbank" && ww != "dock") || nat == "coastline"
      || (hw != null && Tag(tags, "area") != "yes") || tags.ContainsKey("barrier");
    if (nat == "coastline") { coast.AddRange(runs); return; }
    if (isLine && (hw != null || tags.ContainsKey("railway"))) { net.Add(new NL { t = tags, refs = refs, rail = hw == null }); nWays++; return; }
    if (ww == "river" || ww == "canal") riverLines.AddRange(runs);
    if (isLine) { foreach (var r in runs) AddLine(tags, r); nWays++; }
    else if (complete) {
      var p = runs[0];
      if (p.Count > 3 && Same(p[0], p[p.Count-1]) && (tags.ContainsKey("building") || tags.ContainsKey("landuse") || nat != null || tags.ContainsKey("leisure")
          || ww != null || Tag(tags, "amenity") == "parking" || hw != null)) { AddPoly(tags, p); nWays++; }
    }
  }

  static void Block(byte[] data) {
    var strings = new List<string>(); var groups = new List<PB>(); long gran = 100, latOff = 0, lonOff = 0;
    var b = new PB(data, 0, data.Length);
    while (b.More) {
      int wt; int f = b.Key(out wt);
      if (f == 1 && wt == 2) { var st = b.Sub(); while (st.More) { int w2; int f2 = st.Key(out w2); if (f2 == 1 && w2 == 2) strings.Add(st.Str()); else st.Skip(w2); } }
      else if (f == 2 && wt == 2) groups.Add(b.Sub());
      else if (f == 17 && wt == 0) gran = (long)b.V(); else if (f == 19 && wt == 0) latOff = (long)b.V(); else if (f == 20 && wt == 0) lonOff = (long)b.V();
      else b.Skip(wt);
    }
    foreach (var g in groups) {
      while (g.More) {
        int wt; int f = g.Key(out wt);
        if (f == 2 && wt == 2) {   // DenseNodes
          var d = g.Sub(); List<long> ids = null, lats = null, lons = null, kvs = null;
          while (d.More) { int w2; int f2 = d.Key(out w2);
            if (f2 == 1) ids = d.Packed(true, true); else if (f2 == 8) lats = d.Packed(true, true); else if (f2 == 9) lons = d.Packed(true, true);
            else if (f2 == 10) kvs = d.Packed(false, false); else d.Skip(w2); }
          int kp = 0;
          if (ids == null) continue;
          for (int i = 0; i < ids.Count; i++) {
            double lat = 1e-9 * (latOff + gran * lats[i]), lon = 1e-9 * (lonOff + gran * lons[i]);
            Dictionary<string, object> nt = null;
            if (kvs != null) { while (kp < kvs.Count && kvs[kp] != 0) { string k = strings[(int)kvs[kp]], v = strings[(int)kvs[kp + 1]]; kp += 2;
                if (k == "name" || k == "shop" || k == "amenity" || k == "tourism" || k == "historic" || k == "brand" || k == "railway") { if (nt == null) nt = new Dictionary<string, object>(); nt[k] = v; } }
              kp++; }
            if (lat < S - MARGIN || lat > N + MARGIN || lon < W - MARGIN || lon > E + MARGIN) continue;
            int x = (int)Math.Round((lon - LON0) * LONM * 10), z = (int)Math.Round(-(lat - LAT0) * LATM * 10);
            nodes[ids[i]] = ((long)x << 32) | (uint)z;
            if (nt != null && nt.ContainsKey("name") && (nt.ContainsKey("shop") || nt.ContainsKey("amenity") || nt.ContainsKey("tourism") || nt.ContainsKey("historic") || nt.ContainsKey("railway")))
              pois.Add(new object[] { nt, x, z });
          }
        } else if (f == 3 && wt == 2) {   // Way
          var w = g.Sub(); long id = 0; List<long> ks = null, vs = null, refs = null;
          while (w.More) { int w2; int f2 = w.Key(out w2);
            if (f2 == 1) id = (long)w.V(); else if (f2 == 2) ks = w.Packed(false, false); else if (f2 == 3) vs = w.Packed(false, false);
            else if (f2 == 8) refs = w.Packed(true, true); else w.Skip(w2); }
          if (refs == null) continue;
          var tags = new Dictionary<string, object>();
          if (ks != null) for (int i = 0; i < ks.Count; i++) { string k = strings[(int)ks[i]]; if (KEEP.Contains(k)) tags[k] = strings[(int)vs[i]]; }
          Way(tags, id, refs);
        } else if (f == 4 && wt == 2) {   // Relation
          var r = g.Sub(); List<long> ks = null, vs = null, roles = null, mem = null, types = null;
          while (r.More) { int w2; int f2 = r.Key(out w2);
            if (f2 == 2) ks = r.Packed(false, false); else if (f2 == 3) vs = r.Packed(false, false); else if (f2 == 8) roles = r.Packed(false, false);
            else if (f2 == 9) mem = r.Packed(true, true); else if (f2 == 10) types = r.Packed(false, false); else r.Skip(w2); }
          if (ks == null || mem == null) continue;
          var tags = new Dictionary<string, object>(); string type = null;
          for (int i = 0; i < ks.Count; i++) { string k = strings[(int)ks[i]], v = strings[(int)vs[i]]; if (k == "type") type = v; if (KEEP.Contains(k)) tags[k] = v; }
          if (type != "multipolygon") continue;
          if (!(tags.ContainsKey("natural") || tags.ContainsKey("landuse") || tags.ContainsKey("leisure") || tags.ContainsKey("building") || Tag(tags, "waterway") == "riverbank")) continue;
          var parts = new List<List<int[]>>();
          for (int i = 0; i < mem.Count; i++) {
            if (types[i] != 1 || strings[(int)roles[i]] == "inner") continue;
            List<int[]> gw; List<List<int[]>> gc;
            if (wayGeom.TryGetValue(mem[i], out gw)) parts.Add(gw);
            else if (wayCut.TryGetValue(mem[i], out gc)) parts.AddRange(gc);
          }
          var rings = Stitch(parts, Tag(tags, "natural") == "water" || Tag(tags, "waterway") == "riverbank");
          foreach (var ring in rings) AddPoly(tags, ring);
          if (rings.Count > 0) nRels++;
        } else g.Skip(wt);
      }
    }
  }

  static bool ReadAll(Stream s, byte[] buf, int n) { int o = 0; while (o < n) { int r = s.Read(buf, o, n - o); if (r <= 0) return false; o += r; } return true; }

  public static string Run(string pbf, string outDir, string cacheDir, string osZip) {
    using (var fs = File.OpenRead(pbf)) {
      var lb = new byte[4];
      while (ReadAll(fs, lb, 4)) {
        int hl = (lb[0] << 24) | (lb[1] << 16) | (lb[2] << 8) | lb[3];
        var hb = new byte[hl]; ReadAll(fs, hb, hl);
        string type = null; int ds = 0; var h = new PB(hb, 0, hl);
        while (h.More) { int wt; int f = h.Key(out wt); if (f == 1 && wt == 2) type = h.Str(); else if (f == 3 && wt == 0) ds = (int)h.V(); else h.Skip(wt); }
        var bb = new byte[ds]; ReadAll(fs, bb, ds);
        if (type != "OSMData") continue;
        byte[] data = null; int rawSize = 0; var bp = new PB(bb, 0, ds);
        while (bp.More) {
          int wt; int f = bp.Key(out wt);
          if (f == 1 && wt == 2) { int len = (int)bp.V(); data = new byte[len]; Array.Copy(bb, bp.p, data, 0, len); bp.p += len; }
          else if (f == 2 && wt == 0) rawSize = (int)bp.V();
          else if (f == 3 && wt == 2) {
            int len = (int)bp.V(); data = new byte[rawSize];
            using (var z = new DeflateStream(new MemoryStream(bb, bp.p + 2, len - 2), CompressionMode.Decompress)) ReadAll(z, data, rawSize);
            bp.p += len;
          } else bp.Skip(wt);
        }
        if (data != null) Block(data);
      }
    }
    string dataDir = Path.GetDirectoryName(outDir.TrimEnd('\\', '/'));
    string maskInfo = BuildMask(dataDir);
    Elevate();
    double mx0 = (W - LON0) * LONM, mx1 = (E - LON0) * LONM, mz0 = -(N - LAT0) * LATM, mz1 = -(S - LAT0) * LATM;
    Func<double, double, bool> wet = (x, z) => {
      int cx = (int)((x - wgx0) / CELL), cz = (int)((z - wgz0) / CELL);
      return wgrid != null && cx >= 0 && cz >= 0 && cx < wgw && cz < wgh && wgrid[cz * wgw + cx] == 1;
    };
    Lidar.Init(cacheDir, LAT0, LON0, LATM, LONM, mx1 - 5, 4600, MARGIN * LONM + 10, mz1 - 4600, wet);
    east = (float[])Lidar.G.Clone(); eastX0 = Lidar.gx0; eastZ0 = Lidar.gz0; eastW = Lidar.gw; eastH = Lidar.gh;
    Console.WriteLine(Lidar.Init(cacheDir, LAT0, LON0, LATM, LONM, mx0, mz0, mx1 - mx0, mz1 - mz0, wet));
    // LIDAR over the river records the water surface at whatever the tide was during each survey,
    // which leaves straight steps between survey blocks. Inside the river and the sea, set the bed
    // below the water line, deepening away from the banks. (Lakes up on higher ground are left alone.)
    {
      ClearHeaps();
      dry = (float[])Lidar.G.Clone();
      int gw = Lidar.gw, gh = Lidar.gh; var dist = new int[gw * gh]; var q = new Queue<int>(); int lowered = 0;
      for (int k = 0; k < gw * gh; k++) {
        bool w = wet(Lidar.gx0 + (k % gw) * Lidar.DTM_RES, Lidar.gz0 + (k / gw) * Lidar.DTM_RES) && Lidar.G[k] < WATER_LEVEL + 4.0f;
        dist[k] = w ? int.MaxValue : 0; if (!w) q.Enqueue(k);
      }
      while (q.Count > 0) {
        int k = q.Dequeue(), i = k % gw, j = k / gw;
        foreach (var nb in new int[] { i > 0 ? k - 1 : -1, i < gw - 1 ? k + 1 : -1, j > 0 ? k - gw : -1, j < gh - 1 ? k + gw : -1 })
          if (nb >= 0 && dist[nb] == int.MaxValue) { dist[nb] = dist[k] + 1; q.Enqueue(nb); }
      }
      for (int k = 0; k < gw * gh; k++) if (dist[k] > 0 && dist[k] != int.MaxValue) {
        float target = (float)Math.Max(-6.0, WATER_LEVEL - 0.4 - 0.12 * dist[k] * Lidar.DTM_RES);
        if (Lidar.G[k] > target) { Lidar.G[k] = target; lowered++; }
      }
      Console.WriteLine("river and sea bed set below the water line at " + lowered + " points");
    }
    string osInfo = AddOsBuildings(osZip);
    Console.WriteLine(osInfo);
    var sp = new List<double[]>();
    foreach (var f in AllFeatures()) {
      var t = (Dictionary<string, object>)f["t"]; if (!t.ContainsKey("building")) continue;
      var p = (int[])f["p"]; for (int i = 0; i < p.Length; i += 2) sp.Add(new double[] { p[i] / 10.0, p[i + 1] / 10.0 });
    }
    foreach (var n in net) if (n.bridge) foreach (var id in n.refs) { var q = P(id); if (q != null) sp.Add(new double[] { q[0] / 10.0, q[1] / 10.0 }); }
    Lidar.LoadSurface(sp);
    Console.WriteLine(string.Format("LIDAR download: {0} chunks fetched ({1:F1} MB), {2} from cache, {3} unavailable",
      Lidar.chunksDownloaded, Lidar.bytesDownloaded / 1048576.0, Lidar.chunksCached, Lidar.chunksMissing));
    SetUnderpasses();
    EmitNetAbs();
    string poiInfo = NamePoiBuildings();
    Console.WriteLine(poiInfo);
    string measured = Measure();
    string treeInfo = LidarTrees();
    Console.WriteLine(treeInfo);
    Carve();
    foreach (var c in CLEAR) for (int k = 0; k < Lidar.G.Length; k++) { double dx = Lidar.gx0 + (k % Lidar.gw) * Lidar.DTM_RES - c[0], dz = Lidar.gz0 + (k / Lidar.gw) * Lidar.DTM_RES - c[1]; if (dx * dx + dz * dz < c[2] * c[2] && Lidar.G[k] > c[3]) Lidar.G[k] = (float)c[3]; }
    var js = new JavaScriptSerializer(); js.MaxJsonLength = int.MaxValue;
    Directory.CreateDirectory(outDir);
    foreach (var f in Directory.GetFiles(outDir, "*.json")) File.Delete(f);
    var keys = new List<string>();
    foreach (var kv in tiles) { File.WriteAllText(Path.Combine(outDir, "t_" + kv.Key + ".json"), js.Serialize(kv.Value), new UTF8Encoding(false)); keys.Add(kv.Key); }
    File.WriteAllText(Path.Combine(outDir, "global.json"), js.Serialize(global), new UTF8Encoding(false));
    string terr = WriteTerrain(dataDir, keys);
    terr += WriteNav(dataDir, js) + WritePlaces(dataDir, js);
    File.WriteAllText(Path.Combine(outDir, "index.json"), js.Serialize(keys), new UTF8Encoding(false));
    return "nodes " + nodes.Count + ", features " + nWays + ", multipolygons " + nRels + ", tiles " + keys.Count + ", global " + global.Count + maskInfo + osInfo + measured + treeInfo + terr;
  }
}
'@ + "`n" + $lidarSrc)
[TileBuilder]::Run($Pbf, $Out, $Cache, $OsZip)
