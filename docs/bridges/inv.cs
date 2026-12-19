using System;
using System.IO;
using System.IO.Compression;
using System.Collections;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Web.Script.Serialization;

public class Feat {
    public Dictionary<string, string> t = new Dictionary<string, string>();
    public double[] x, z, e;   // metres; e null when missing
    public string tile;
    public int id;
    public bool bridge, tunnel;
    public string kind;        // highway value / "rail:<v>" / "water"
    public bool hasE;
    public string T(string k) { string v; return t.TryGetValue(k, out v) ? v : ""; }
    public double Len() { double s = 0; for (int i = 1; i < x.Length; i++) s += Math.Sqrt((x[i]-x[i-1])*(x[i]-x[i-1]) + (z[i]-z[i-1])*(z[i]-z[i-1])); return s; }
}

public static partial class Inv {
    static string root; public static List<Feat> feats; public static Dictionary<long, List<int[]>> grid; public static long gk(int a,int b){ return ((long)a << 32) ^ (uint)b; } public static bool IsRoad(string k){ return ROAD.ContainsKey(k);} public static bool IsFoot(string k){ return FOOT.ContainsKey(k);}
    static Dictionary<long, float[]> terr = new Dictionary<long, float[]>();
    static float[] Tile(int i, int j) {
        long k = ((long)i << 32) ^ (uint)j;
        float[] got;
        if (terr.TryGetValue(k, out got)) return got;
        string path = Path.Combine(root, "data", "terrain", "h_" + i + "_" + j + ".bin");
        float[] o = null;
        if (File.Exists(path)) {
            using (var fs = File.OpenRead(path)) using (var gz = new GZipStream(fs, CompressionMode.Decompress)) using (var ms = new MemoryStream()) {
                gz.CopyTo(ms);
                var b = ms.ToArray();
                o = new float[b.Length / 2];
                for (int q = 0; q < o.Length; q++) o[q] = BitConverter.ToInt16(b, q * 2) * 0.1f;
            }
        }
        terr[k] = o;
        return o;
    }
    public static double G(double x, double z) {
        int i = (int)Math.Floor(x / 1000.0), j = (int)Math.Floor(z / 1000.0);
        var h = Tile(i, j);
        if (h == null) return 0;
        int n = 201;
        double fx = (x - i * 1000.0) / 5.0, fz = (z - j * 1000.0) / 5.0;
        int a = Math.Max(0, Math.Min(n - 2, (int)Math.Floor(fx))), b = Math.Max(0, Math.Min(n - 2, (int)Math.Floor(fz)));
        double tx = Math.Max(0, Math.Min(1, fx - a)), tz = Math.Max(0, Math.Min(1, fz - b));
        int k = b * n + a;
        double l0 = h[k] + (h[k + 1] - h[k]) * tx, l1 = h[k + n] + (h[k + n + 1] - h[k + n]) * tx;
        return l0 + (l1 - l0) * tz;
    }
    static readonly Dictionary<string, double> ROAD = new Dictionary<string, double> {
        {"motorway",15},{"motorway_link",7.5},{"trunk",14},{"trunk_link",7},{"primary",11},{"primary_link",7},{"secondary",10},{"secondary_link",6.5},
        {"tertiary",8.5},{"tertiary_link",6},{"unclassified",6.5},{"residential",6.5},{"living_street",5.5},{"road",6},{"service",4},{"track",3.2},{"pedestrian",5},{"busway",6}};
    static readonly HashSet<string> MAJOR = new HashSet<string> {"motorway","motorway_link","trunk","trunk_link","primary","primary_link","secondary","secondary_link"};
    static readonly Dictionary<string, double> FOOT = new Dictionary<string, double> {{"footway",1.8},{"path",1.6},{"cycleway",2.0},{"bridleway",1.8},{"steps",1.6}};
    public static double Width(Feat f) {
        string hw = f.T("highway");
        if (hw == "") return 4.6;
        if (!ROAD.ContainsKey(hw)) return FOOT.ContainsKey(hw) ? FOOT[hw] : 0;
        double w = ROAD[hw];
        int lanes; int.TryParse(f.T("lanes"), out lanes);
        if (lanes > 0 && MAJOR.Contains(hw)) w = Math.Max(w * 0.7, lanes * 3.4 + 1.0);
        string svc = f.T("service");
        if (hw == "service" && (svc == "parking_aisle" || svc == "driveway")) w = 3.2;
        return w;
    }
    public static double DeckW(Feat f) {
        double w = Width(f);
        string hw = f.T("highway"); string sw = f.T("sidewalk");
        if ((hw == "residential" || hw == "living_street" || hw == "tertiary" || hw == "secondary" || hw == "primary" || hw == "unclassified") && sw != "no" && sw != "none" && (hw == "residential" || hw == "living_street" || sw != "")) w += 4.0;
        return w;
    }
    static string F(double v) { return v.ToString("0.0", System.Globalization.CultureInfo.InvariantCulture); }

    public static void Run(string rootDir, string outDir) {
        root = rootDir;
        var ser = new JavaScriptSerializer(); ser.MaxJsonLength = int.MaxValue; ser.RecursionLimit = 100;
        feats = new List<Feat>();
        var seen = new HashSet<string>();
        foreach (var path in Directory.GetFiles(Path.Combine(root, "data", "tiles"), "t_*.json")) {
            string key = Path.GetFileNameWithoutExtension(path).Substring(2);
            var arr = ser.DeserializeObject(File.ReadAllText(path)) as object[];
            if (arr == null) continue;
            foreach (Dictionary<string, object> o in arr) {
                var t = o["t"] as Dictionary<string, object>;
                if (t == null || !o.ContainsKey("p")) continue;
                bool hw = t.ContainsKey("highway"), rw = t.ContainsKey("railway"), ww = t.ContainsKey("waterway") || (t.ContainsKey("natural") && Convert.ToString(t["natural"]) == "water");
                if (!hw && !rw && !ww) continue;
                if (t.ContainsKey("building")) continue;
                var f = new Feat(); f.tile = key;
                foreach (var kv in t) f.t[kv.Key] = Convert.ToString(kv.Value);
                var p = o["p"] as object[];
                int n = p.Length / 2;
                if (n < 2) continue;
                f.x = new double[n]; f.z = new double[n];
                for (int i = 0; i < n; i++) { f.x[i] = Convert.ToDouble(p[i * 2]) * 0.1; f.z[i] = Convert.ToDouble(p[i * 2 + 1]) * 0.1; }
                f.e = new double[n];
                var e = o.ContainsKey("e") ? o["e"] as object[] : null;
                f.hasE = e != null && e.Length == n;
                for (int i = 0; i < n; i++) f.e[i] = f.hasE ? Convert.ToDouble(e[i]) * 0.1 : G(f.x[i], f.z[i]);
                f.bridge = f.T("bridge") != "" && f.T("bridge") != "no";
                f.tunnel = f.T("tunnel") != "" && f.T("tunnel") != "no";
                f.kind = hw ? f.T("highway") : rw ? "rail:" + f.T("railway") : "water:" + (f.T("waterway") != "" ? f.T("waterway") : "water");
                string sig = f.kind + "|" + f.x[0] + "," + f.z[0] + "|" + f.x[n - 1] + "," + f.z[n - 1] + "|" + n;
                if (!seen.Add(sig)) continue;
                f.id = feats.Count;
                feats.Add(f);
            }
        }
        // grid of segments, 50 m
        grid = new Dictionary<long, List<int[]>>();

        foreach (var f in feats) {
            for (int i = 0; i < f.x.Length - 1; i++) {
                int x0 = (int)Math.Floor(Math.Min(f.x[i], f.x[i + 1]) / 50), x1 = (int)Math.Floor(Math.Max(f.x[i], f.x[i + 1]) / 50);
                int z0 = (int)Math.Floor(Math.Min(f.z[i], f.z[i + 1]) / 50), z1 = (int)Math.Floor(Math.Max(f.z[i], f.z[i + 1]) / 50);
                for (int a = x0; a <= x1; a++) for (int b = z0; b <= z1; b++) {
                    List<int[]> l; long k = gk(a, b);
                    if (!grid.TryGetValue(k, out l)) { l = new List<int[]>(); grid[k] = l; }
                    l.Add(new[] { f.id, i });
                }
            }
        }
        // endpoint index
        var ends = new Dictionary<string, List<int[]>>();
        foreach (var f in feats) {
            if (f.kind.StartsWith("water")) continue;
            for (int i = 0; i < f.x.Length; i++) {
                string k = Math.Round(f.x[i] * 10) + "," + Math.Round(f.z[i] * 10);
                List<int[]> l;
                if (!ends.TryGetValue(k, out l)) { l = new List<int[]>(); ends[k] = l; }
                l.Add(new[] { f.id, i });
            }
        }
        var sb = new StringBuilder();
        var sus = new StringBuilder();
        sb.AppendLine("id\ttile\tkind\tname\tref\tlayer\tlanes\tw\tdeckw\tn\tx0\tz0\tx1\tz1\tlen\thasE\te0\te1\temin\temax\tmaxAboveG\tmaxGrade\tcrosses\tminClr\tpiers\tendsteps");
        foreach (var f in feats) {
            if (!f.bridge) continue;
            if (f.kind.StartsWith("water")) continue;
            int n = f.x.Length;
            double len = f.Len();
            double emin = f.e.Min(), emax = f.e.Max();
            double maxAbove = -99, maxGrade = 0;
            for (int i = 0; i < n; i++) maxAbove = Math.Max(maxAbove, f.e[i] - G(f.x[i], f.z[i]));
            for (int i = 1; i < n; i++) {
                double d = Math.Sqrt(Math.Pow(f.x[i] - f.x[i - 1], 2) + Math.Pow(f.z[i] - f.z[i - 1], 2));
                if (d > 0.5) maxGrade = Math.Max(maxGrade, Math.Abs(f.e[i] - f.e[i - 1]) / d);
            }
            // crossings
            var cross = new List<string>();
            double minClr = 999;
            var done = new HashSet<int>();
            for (int i = 0; i < n - 1; i++) {
                double ax = f.x[i], az = f.z[i], bx = f.x[i + 1], bz = f.z[i + 1];
                int x0 = (int)Math.Floor(Math.Min(ax, bx) / 50), x1 = (int)Math.Floor(Math.Max(ax, bx) / 50);
                int z0 = (int)Math.Floor(Math.Min(az, bz) / 50), z1 = (int)Math.Floor(Math.Max(az, bz) / 50);
                var segSeen = new HashSet<long>();
                for (int a = x0; a <= x1; a++) for (int b = z0; b <= z1; b++) {
                    List<int[]> l;
                    if (!grid.TryGetValue(gk(a, b), out l)) continue;
                    foreach (var s in l) {
                        if (s[0] == f.id) continue;
                        if (!segSeen.Add(((long)s[0] << 20) ^ s[1])) continue;
                        var o = feats[s[0]];
                        double cx = o.x[s[1]], cz = o.z[s[1]], dx = o.x[s[1] + 1], dz = o.z[s[1] + 1];
                        double r1x = bx - ax, r1z = bz - az, r2x = dx - cx, r2z = dz - cz;
                        double den = r1x * r2z - r1z * r2x;
                        if (Math.Abs(den) < 1e-9) continue;
                        double tt = ((cx - ax) * r2z - (cz - az) * r2x) / den;
                        double uu = ((cx - ax) * r1z - (cz - az) * r1x) / den;
                        if (tt < 0 || tt > 1 || uu < 0 || uu > 1) continue;
                        // skip touches at shared end nodes
                        bool endTouch = (i == 0 && tt < 0.001) || (i == n - 2 && tt > 0.999);
                        if (endTouch && !o.kind.StartsWith("water")) continue;
                        double hb = f.e[i] + (f.e[i + 1] - f.e[i]) * tt;
                        double ho = o.e[s[1]] + (o.e[s[1] + 1] - o.e[s[1]]) * uu;
                        double px = ax + r1x * tt, pz = az + r1z * tt;
                        if (o.kind.StartsWith("water")) {
                            if (done.Add(o.id)) cross.Add(o.kind + (o.T("name") != "" ? "(" + o.T("name") + ")" : ""));
                            continue;
                        }
                        double clr = hb - ho - 1.3;
                        string tag = o.kind + (o.bridge ? "[br]" : "") + (o.tunnel ? "[tun]" : "") + "(" + (o.T("name") != "" ? o.T("name") : o.T("ref")) + ")";
                        cross.Add(tag + " d=" + F(hb - ho) + "@" + F(px) + "," + F(pz));
                        bool car = ROAD.ContainsKey(o.kind);
                        bool rail = o.kind.StartsWith("rail");
                        if (!o.tunnel && hb > ho) {
                            if (car || rail) minClr = Math.Min(minClr, clr);
                            if ((car && clr < 4.5) || (rail && clr < 4.9) || (!car && !rail && clr < 2.2))
                                sus.AppendLine("LOWCLR\t" + f.id + "\t" + f.tile + "\t" + f.kind + "(" + f.T("name") + f.T("ref") + ")\tover " + tag + "\tclear=" + F(clr) + "\tdeck=" + F(hb) + "\tunder=" + F(ho) + "\tat " + F(px) + "," + F(pz) + "\tG=" + F(G(px, pz)));
                        } else if (!o.tunnel && hb <= ho && !o.bridge) {
                            sus.AppendLine("BRIDGE_BELOW\t" + f.id + "\t" + f.tile + "\t" + f.kind + "(" + f.T("name") + f.T("ref") + ")\tbelow/level with " + tag + "\td=" + F(hb - ho) + "\tat " + F(px) + "," + F(pz));
                        }
                    }
                }
            }
            // piers (as Works.structure places them)
            double half = (f.T("highway") != "" ? DeckW(f) : 4.6) * 0.5;
            var piers = new List<string>();
            double dist = 0, next = 14;
            int deckSegs = 0, flatSegs = 0;
            for (int i = 0; i < n - 1; i++) {
                double ax = f.x[i], az = f.z[i], bx = f.x[i + 1], bz = f.z[i + 1];
                double L = Math.Sqrt((bx - ax) * (bx - ax) + (bz - az) * (bz - az));
                if (L < 0.01) continue;
                double ra = f.e[i] - G(ax, az), rb = f.e[i + 1] - G(bx, bz);
                if (Math.Max(ra, rb) > 1.0) {
                    deckSegs++;
                    while (next < dist + L) {
                        double t = (next - dist) / L;
                        double px = ax + (bx - ax) * t, pz = az + (bz - az) * t, top = f.e[i] + (f.e[i + 1] - f.e[i]) * t;
                        if (top - G(px, pz) > 3.0) {
                            // what is under the pier?
                            string under = "";
                            List<int[]> l;
                            for (int a = (int)Math.Floor((px - 12) / 50); a <= (int)Math.Floor((px + 12) / 50); a++) for (int b = (int)Math.Floor((pz - 12) / 50); b <= (int)Math.Floor((pz + 12) / 50); b++) {
                                if (!grid.TryGetValue(gk(a, b), out l)) continue;
                                foreach (var s in l) {
                                    var o = feats[s[0]];
                                    if (o.id == f.id || o.kind.StartsWith("water") || o.tunnel) continue;
                                    double cx = o.x[s[1]], cz = o.z[s[1]], dx = o.x[s[1] + 1], dz = o.z[s[1] + 1];
                                    double vx = dx - cx, vz = dz - cz; double ll = vx * vx + vz * vz;
                                    double u = ll < 1e-9 ? 0 : Math.Max(0, Math.Min(1, ((px - cx) * vx + (pz - cz) * vz) / ll));
                                    double qx = cx + vx * u, qz = cz + vz * u;
                                    double dd = Math.Sqrt((px - qx) * (px - qx) + (pz - qz) * (pz - qz));
                                    double ho = o.e[s[1]] + (o.e[s[1] + 1] - o.e[s[1]]) * u;
                                    double ow = Width(o) * 0.5;
                                    if (ho < top - 2.0 && dd < ow + Math.Max(half * 0.6, 1.0) && !under.Contains(o.kind)) {
                                        bool car = ROAD.ContainsKey(o.kind);
                                        bool blockedByGame = car && dd < ow + 1.5;   // approx: in_lane margin -1.5 at pier centre
                                        under += o.kind + "(" + o.T("name") + ")" + (blockedByGame ? "[skipped by game]" : "[STANDS]") + " ";
                                    }
                                }
                            }
                            piers.Add(F(px) + "," + F(pz) + (under != "" ? " ON " + under : ""));
                            if (under.Contains("[STANDS]"))
                                sus.AppendLine("PIER\t" + f.id + "\t" + f.tile + "\t" + f.kind + "(" + f.T("name") + f.T("ref") + ")\tpier at " + F(px) + "," + F(pz) + "\ton " + under);
                        }
                        next += 34;
                    }
                } else flatSegs++;
                dist += L;
            }
            if (deckSegs == 0) sus.AppendLine("NODECK\t" + f.id + "\t" + f.tile + "\t" + f.kind + "(" + f.T("name") + f.T("ref") + ")\tbridge never >1 m above terrain (no deck/parapet generated); maxAboveG=" + F(maxAbove) + "\tat " + F(f.x[0]) + "," + F(f.z[0]) + " len " + F(len));
            if (maxGrade > 0.12) sus.AppendLine("GRADE\t" + f.id + "\t" + f.tile + "\t" + f.kind + "(" + f.T("name") + f.T("ref") + ")\tmax grade " + maxGrade.ToString("0.00") + "\tat " + F(f.x[0]) + "," + F(f.z[0]) + " len " + F(len) + " e " + string.Join(",", f.e.Select(F)));
            // end steps: height vs connected ways at shared nodes
            var es = new List<string>();
            foreach (int ei in new[] { 0, n - 1 }) {
                string k = Math.Round(f.x[ei] * 10) + "," + Math.Round(f.z[ei] * 10);
                List<int[]> l;
                bool any = false;
                if (ends.TryGetValue(k, out l)) foreach (var s in l) {
                    if (s[0] == f.id) continue;
                    var o = feats[s[0]];
                    if (o.kind.StartsWith("rail") != f.kind.StartsWith("rail")) continue;
                    any = true;
                    double dh = o.e[s[1]] - f.e[ei];
                    if (Math.Abs(dh) > 0.25) {
                        es.Add((ei == 0 ? "start" : "end") + " dh=" + F(dh) + " vs " + o.kind + "(" + o.T("name") + ")");
                        sus.AppendLine("ENDSTEP\t" + f.id + "\t" + f.tile + "\t" + f.kind + "(" + f.T("name") + f.T("ref") + ")\t" + (ei == 0 ? "start" : "end") + " " + F(f.x[ei]) + "," + F(f.z[ei]) + " e=" + F(f.e[ei]) + "\tneighbour " + o.kind + "(" + o.T("name") + ") e=" + F(o.e[s[1]]));
                    }
                }
                if (!any) es.Add((ei == 0 ? "start" : "end") + " unconnected");
            }
            sb.AppendLine(string.Join("\t", new object[] { f.id, f.tile, f.kind, f.T("name"), f.T("ref"), f.T("layer"), f.T("lanes"), F(Width(f)), F(half * 2), n, F(f.x[0]), F(f.z[0]), F(f.x[n - 1]), F(f.z[n - 1]), F(len), f.hasE ? "y" : "n", F(f.e[0]), F(f.e[n - 1]), F(emin), F(emax), F(maxAbove), maxGrade.ToString("0.000"), string.Join("; ", cross), minClr > 900 ? "" : F(minClr), piers.Count + (piers.Count > 0 ? ": " + string.Join(" | ", piers) : ""), string.Join("; ", es) }));
        }
        File.WriteAllText(Path.Combine(outDir, "bridges.tsv"), sb.ToString());
        File.WriteAllText(Path.Combine(outDir, "suspects.tsv"), sus.ToString());
        Console.WriteLine("features " + feats.Count + " bridges " + feats.Count(q => q.bridge && !q.kind.StartsWith("water")));
    }
}

