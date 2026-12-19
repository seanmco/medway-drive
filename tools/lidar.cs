// Environment Agency LIDAR (Open Government Licence) for the Medway map:
// ground (composite DTM) and first-return surface (composite DSM), fetched from the
// Defra WCS service in 2 km British National Grid chunks, cached on disk, and resampled
// onto the game's local metre grid. Compiled together with build-tiles.ps1 (C# 5).
using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Threading.Tasks;

public static class Lidar {
  const string DTM_URL = "https://environment.data.gov.uk/spatialdata/lidar-composite-digital-terrain-model-dtm-1m/wcs";
  const string DTM_ID = "13787b9a-26a4-4775-8523-806d13af58fc__Lidar_Composite_Elevation_DTM_1m";
  const string DSM_URL = "https://environment.data.gov.uk/spatialdata/lidar-composite-digital-surface-model-first-return-dsm-1m/wcs";
  const string DSM_ID = "df4e3ec3-315e-48aa-aaaf-b5ae74d7b2bb__Lidar_Composite_Elevation_FZ_DSM_1m";
  public const double CHUNK = 4000.0, DTM_RES = 5.0, DSM_RES = 2.5;

  static double LAT0, LON0, LATM, LONM;
  static string cache;
  public static long bytesDownloaded = 0;
  public static int chunksDownloaded = 0, chunksCached = 0, chunksMissing = 0;

  // ---------- coordinates: local metres -> WGS84 -> OSGB36 British National Grid ----------
  public static void LocalToBng(double x, double z, out double e, out double n) {
    ToBng(LAT0 - z / LATM, LON0 + x / LONM, out e, out n);
  }

  public static void ToBng(double latDeg, double lonDeg, out double E, out double N) {
    double d2r = Math.PI / 180.0;
    // WGS84 geodetic -> cartesian
    double a = 6378137.0, b = 6356752.314245, e2 = 1 - b * b / (a * a);
    double phi = latDeg * d2r, lam = lonDeg * d2r;
    double sp = Math.Sin(phi), cp = Math.Cos(phi);
    double nu = a / Math.Sqrt(1 - e2 * sp * sp);
    double x = nu * cp * Math.Cos(lam), y = nu * cp * Math.Sin(lam), z = (1 - e2) * nu * sp;
    // Helmert WGS84 -> OSGB36
    double tx = -446.448, ty = 125.157, tz = -542.060, s = 20.4894e-6;
    double rx = -0.1502 / 3600 * d2r, ry = -0.2470 / 3600 * d2r, rz = -0.8421 / 3600 * d2r;
    double x2 = tx + (1 + s) * x - rz * y + ry * z;
    double y2 = ty + rz * x + (1 + s) * y - rx * z;
    double z2 = tz - ry * x + rx * y + (1 + s) * z;
    // cartesian -> Airy 1830 geodetic
    a = 6377563.396; b = 6356256.909; e2 = 1 - b * b / (a * a);
    double p = Math.Sqrt(x2 * x2 + y2 * y2);
    phi = Math.Atan2(z2, p * (1 - e2));
    for (int i = 0; i < 6; i++) { sp = Math.Sin(phi); nu = a / Math.Sqrt(1 - e2 * sp * sp); phi = Math.Atan2(z2 + e2 * nu * sp, p); }
    lam = Math.Atan2(y2, x2);
    // Transverse Mercator (National Grid)
    double F0 = 0.9996012717, phi0 = 49 * d2r, lam0 = -2 * d2r, N0 = -100000, E0 = 400000;
    double n = (a - b) / (a + b), n2 = n * n, n3 = n2 * n;
    sp = Math.Sin(phi); cp = Math.Cos(phi);
    double tp = Math.Tan(phi), t2 = tp * tp;
    nu = a * F0 / Math.Sqrt(1 - e2 * sp * sp);
    double rho = a * F0 * (1 - e2) / Math.Pow(1 - e2 * sp * sp, 1.5), eta2 = nu / rho - 1;
    double dp = phi - phi0, sum = phi + phi0;
    double M = b * F0 * ((1 + n + 1.25 * n2 + 1.25 * n3) * dp - (3 * n + 3 * n2 + 21.0 / 8 * n3) * Math.Sin(dp) * Math.Cos(sum)
      + (15.0 / 8 * n2 + 15.0 / 8 * n3) * Math.Sin(2 * dp) * Math.Cos(2 * sum) - 35.0 / 24 * n3 * Math.Sin(3 * dp) * Math.Cos(3 * sum));
    double I = M + N0, II = nu / 2 * sp * cp, III = nu / 24 * sp * cp * cp * cp * (5 - t2 + 9 * eta2);
    double IIIA = nu / 720 * sp * Math.Pow(cp, 5) * (61 - 58 * t2 + t2 * t2);
    double IV = nu * cp, V = nu / 6 * cp * cp * cp * (nu / rho - t2);
    double VI = nu / 120 * Math.Pow(cp, 5) * (5 - 18 * t2 + t2 * t2 + 14 * eta2 - 58 * t2 * eta2);
    double dl = lam - lam0, dl2 = dl * dl;
    N = I + II * dl2 + III * dl2 * dl2 + IIIA * dl2 * dl2 * dl2;
    E = E0 + IV * dl + V * dl2 * dl + VI * dl2 * dl2 * dl;
  }

  // ---------- GeoTIFF (float32, tiled or stripped, uncompressed) ----------
  public class Raster { public int w, h; public float[] v; public double e0, n0, res; }   // e0/n0: top-left corner

  static Raster ReadTiff(byte[] b) {
    bool le = b[0] == 0x49;
    Func<int, int> U16 = o => le ? (b[o] | b[o + 1] << 8) : (b[o] << 8 | b[o + 1]);
    Func<int, long> U32 = o => le ? (long)(uint)(b[o] | b[o + 1] << 8 | b[o + 2] << 16 | b[o + 3] << 24) : (long)(uint)(b[o] << 24 | b[o + 1] << 16 | b[o + 2] << 8 | b[o + 3]);
    Func<int, double> F64 = o => { var t = new byte[8]; Array.Copy(b, o, t, 0, 8); if (le != BitConverter.IsLittleEndian) Array.Reverse(t); return BitConverter.ToDouble(t, 0); };
    Func<int, float> F32 = o => { var t = new byte[4]; Array.Copy(b, o, t, 0, 4); if (le != BitConverter.IsLittleEndian) Array.Reverse(t); return BitConverter.ToSingle(t, 0); };
    int ifd = (int)U32(4), cnt = U16(ifd);
    var tags = new Dictionary<int, long[]>(); var types = new Dictionary<int, int>();
    for (int i = 0; i < cnt; i++) {
      int o = ifd + 2 + i * 12, tag = U16(o), type = U16(o + 2); long count = U32(o + 4);
      int size = type == 3 ? 2 : (type == 4 ? 4 : (type == 12 ? 8 : 1));
      int vo = size * count <= 4 ? o + 8 : (int)U32(o + 8);
      var vals = new long[count];
      for (int k = 0; k < count; k++) vals[k] = type == 3 ? U16(vo + k * 2) : (type == 4 ? U32(vo + k * 4) : (type == 12 ? vo + k * 8 : b[vo + k]));
      tags[tag] = vals; types[tag] = type;
    }
    if (tags[259][0] != 1) throw new Exception("compressed TIFF not supported");
    if (tags[258][0] != 32) throw new Exception("expected float32 TIFF");
    var r = new Raster(); r.w = (int)tags[256][0]; r.h = (int)tags[257][0]; r.v = new float[r.w * r.h];
    if (tags.ContainsKey(322)) {
      int tw = (int)tags[322][0], th = (int)tags[323][0]; var offs = tags[324];
      int across = (r.w + tw - 1) / tw;
      for (int t = 0; t < offs.Length; t++) {
        int tx0 = (t % across) * tw, ty0 = (t / across) * th; int o = (int)offs[t];
        for (int y = 0; y < th; y++) for (int x = 0; x < tw; x++) {
          int X = tx0 + x, Y = ty0 + y;
          if (X < r.w && Y < r.h) r.v[Y * r.w + X] = F32(o + (y * tw + x) * 4);
        }
      }
    } else {
      var offs = tags[273]; int rps = tags.ContainsKey(278) ? (int)tags[278][0] : r.h; int row = 0;
      foreach (var off in offs) for (int y = 0; y < rps && row < r.h; y++, row++)
        for (int x = 0; x < r.w; x++) r.v[row * r.w + x] = F32((int)off + (y * r.w + x) * 4);
    }
    if (tags.ContainsKey(34264)) {   // ModelTransformation
      long o = tags[34264][0]; r.res = F64((int)o); r.e0 = F64((int)o + 24); r.n0 = F64((int)o + 56);
    } else {                          // ModelPixelScale + ModelTiepoint
      r.res = F64((int)tags[33550][0]); r.e0 = F64((int)tags[33922][3]); r.n0 = F64((int)tags[33922][4]);
    }
    for (int i = 0; i < r.v.Length; i++) if (float.IsNaN(r.v[i]) || r.v[i] < -1000 || r.v[i] > 5000) r.v[i] = float.NaN;
    return r;
  }

  // ---------- chunked download with cache ----------
  static Raster Fetch(bool dsm, int ce, int cn) {
    string kind = dsm ? "dsm" : "dtm";
    string path = Path.Combine(cache, kind + "_" + ce + "_" + cn + ".tif");
    if (!File.Exists(path)) {
      double scale = 1.0 / (dsm ? DSM_RES : DTM_RES);
      string url = (dsm ? DSM_URL : DTM_URL) + "?service=WCS&version=2.0.1&request=GetCoverage&coverageId=" + (dsm ? DSM_ID : DTM_ID)
        + "&subset=E(" + ce + "," + (ce + (int)CHUNK) + ")&subset=N(" + cn + "," + (cn + (int)CHUNK) + ")&scaleFactor="
        + scale.ToString(System.Globalization.CultureInfo.InvariantCulture) + "&format=image/tiff";
      byte[] data = null; bool noData = false;
      // the service allows only a modest request rate: one request at a time, a pause after each,
      // and a long wait whenever it answers 429 Too Many Requests
      for (int attempt = 0; attempt < 12 && data == null && !noData; attempt++) {
        int wait = 2500;
        try {
          using (var wc = new WebClient()) {
            wc.Headers.Add("User-Agent", "MedwayDriveMapBuilder/1.0");
            var d = wc.DownloadData(url);
            if (d.Length > 8 && (d[0] == 0x49 || d[0] == 0x4D) && d[1] == d[0]) data = d;
            else { Console.WriteLine("  LIDAR " + kind + " " + ce + "," + cn + ": " + System.Text.Encoding.ASCII.GetString(d, 0, Math.Min(d.Length, 200)).Replace("\n", " ")); noData = true; }
          }
        } catch (WebException ex) {
          var hr = ex.Response as HttpWebResponse;
          int code = hr == null ? 0 : (int)hr.StatusCode;
          if (code == 429) wait = 90000;
          else if (code >= 400 && code < 500) { Console.WriteLine("  LIDAR " + kind + " " + ce + "," + cn + ": HTTP " + code); noData = true; }
          else wait = 10000 * (attempt + 1);
          if (!noData) Console.WriteLine("  LIDAR " + kind + " " + ce + "," + cn + ": " + (code == 429 ? "rate limited, waiting 90 s" : ex.Message));
        }
        System.Threading.Thread.Sleep(data != null ? 1500 : wait);
      }
      if (data == null) {
        lock (cache) chunksMissing++;
        if (noData) File.WriteAllBytes(path + ".none", new byte[0]);
        return null;
      }
      File.WriteAllBytes(path + ".part", data);
      if (File.Exists(path)) File.Delete(path);
      File.Move(path + ".part", path);
      lock (cache) { bytesDownloaded += data.Length; chunksDownloaded++; }
    } else lock (cache) chunksCached++;
    return ReadTiff(File.ReadAllBytes(path));
  }

  static Dictionary<long, Raster> dtm = new Dictionary<long, Raster>(), dsm = new Dictionary<long, Raster>();
  static long CK(int ce, int cn) { return ((long)ce << 32) | (uint)cn; }

  static void FetchAll(bool isDsm, HashSet<long> keys) {
    var todo = new List<long>();
    var store = isDsm ? dsm : dtm;
    foreach (var k in keys) if (!store.ContainsKey(k)) todo.Add(k);
    var opts = new ParallelOptions(); opts.MaxDegreeOfParallelism = 1;
    Parallel.ForEach(todo, opts, k => {
      int ce = (int)(k >> 32), cn = (int)(uint)(k & 0xffffffff);
      string none = Path.Combine(cache, (isDsm ? "dsm_" : "dtm_") + ce + "_" + cn + ".tif.none");
      Raster r = File.Exists(none) ? null : Fetch(isDsm, ce, cn);
      lock (store) store[k] = r;
      int done; lock (store) done = store.Count;
      if (done % 5 == 0) Console.WriteLine("  LIDAR " + (isDsm ? "surface" : "ground") + " " + done + "/" + todo.Count);
    });
  }

  static float SampleBng(Dictionary<long, Raster> store, double e, double n) {
    int ce = (int)(Math.Floor(e / CHUNK) * CHUNK), cn = (int)(Math.Floor(n / CHUNK) * CHUNK);
    Raster r; if (!store.TryGetValue(CK(ce, cn), out r) || r == null) return float.NaN;
    double fx = (e - r.e0) / r.res - 0.5, fy = (r.n0 - n) / r.res - 0.5;   // pixel centres
    int x = (int)Math.Floor(fx), y = (int)Math.Floor(fy); double ax = fx - x, ay = fy - y;
    x = Math.Max(0, Math.Min(r.w - 2, x)); y = Math.Max(0, Math.Min(r.h - 2, y));
    float a = r.v[y * r.w + x], b = r.v[y * r.w + x + 1], c = r.v[(y + 1) * r.w + x], d = r.v[(y + 1) * r.w + x + 1];
    if (float.IsNaN(a) || float.IsNaN(b) || float.IsNaN(c) || float.IsNaN(d)) {
      // nearest valid of the four
      float best = float.NaN; double bd = 9;
      double[] dx = { ax, 1 - ax, ax, 1 - ax }, dy = { ay, ay, 1 - ay, 1 - ay }; float[] vv = { a, b, c, d };
      for (int i = 0; i < 4; i++) if (!float.IsNaN(vv[i]) && dx[i] * dx[i] + dy[i] * dy[i] < bd) { bd = dx[i] * dx[i] + dy[i] * dy[i]; best = vv[i]; }
      return best;
    }
    return (float)((a * (1 - ax) + b * ax) * (1 - ay) + (c * (1 - ax) + d * ax) * ay);
  }

  // ---------- the local ground grid ----------
  public static double gx0, gz0; public static int gw, gh;   // grid nodes every DTM_RES metres from (gx0, gz0)
  public static float[] G;                                    // ground height (m above Ordnance Datum) per node
  static double[] bngE, bngN; static int cw, ch; const double COARSE = 50.0;

  static void Bng(double x, double z, out double e, out double n) {
    double fx = (x - gx0) / COARSE, fz = (z - gz0) / COARSE;
    int i = Math.Max(0, Math.Min(cw - 2, (int)Math.Floor(fx))), j = Math.Max(0, Math.Min(ch - 2, (int)Math.Floor(fz)));
    double ax = fx - i, az = fz - j;
    int k = j * cw + i;
    e = (bngE[k] * (1 - ax) + bngE[k + 1] * ax) * (1 - az) + (bngE[k + cw] * (1 - ax) + bngE[k + cw + 1] * ax) * az;
    n = (bngN[k] * (1 - ax) + bngN[k + 1] * ax) * (1 - az) + (bngN[k + cw] * (1 - ax) + bngN[k + cw + 1] * ax) * az;
  }

  /// British National Grid -> local metres (Newton steps on the forward mapping).
  public static void BngToLocal(double e, double n, out double x, out double z) {
    double cx = gx0 + gw * DTM_RES * 0.5, cz = gz0 + gh * DTM_RES * 0.5, ce, cn;
    Bng(cx, cz, out ce, out cn);
    x = cx + (e - ce); z = cz - (n - cn);
    for (int it = 0; it < 4; it++) {
      double e0, n0, ex, nx, ez, nz; Bng(x, z, out e0, out n0); Bng(x + 1, z, out ex, out nx); Bng(x, z + 1, out ez, out nz);
      double a = ex - e0, b = ez - e0, c = nx - n0, d = nz - n0, det = a * d - b * c;
      double de = e - e0, dn = n - n0;
      x += (d * de - b * dn) / det; z += (-c * de + a * dn) / det;
    }
  }

  static HashSet<long> ChunksFor(IEnumerable<double[]> pts, double pad) {
    var keys = new HashSet<long>();
    foreach (var p in pts) {
      double e, n; Bng(p[0], p[1], out e, out n);
      for (int dx = -1; dx <= 1; dx++) for (int dy = -1; dy <= 1; dy++) {
        double ee = e + dx * pad, nn = n + dy * pad;
        keys.Add(CK((int)(Math.Floor(ee / CHUNK) * CHUNK), (int)(Math.Floor(nn / CHUNK) * CHUNK)));
      }
    }
    return keys;
  }

  /// Sets up the ground grid over [x0, x0+w] x [z0, z0+h] (local metres) and fills it from the DTM.
  /// isWater(x, z) marks river/sea, used where the LIDAR has no data.
  public static string Init(string cacheDir, double lat0, double lon0, double latm, double lonm,
                            double x0, double z0, double w, double h, Func<double, double, bool> isWater) {
    cache = cacheDir; Directory.CreateDirectory(cache);
    LAT0 = lat0; LON0 = lon0; LATM = latm; LONM = lonm;
    ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12;
    ServicePointManager.DefaultConnectionLimit = 8;
    gx0 = Math.Floor(x0 / DTM_RES) * DTM_RES; gz0 = Math.Floor(z0 / DTM_RES) * DTM_RES;
    gw = (int)Math.Ceiling((x0 + w - gx0) / DTM_RES) + 1; gh = (int)Math.Ceiling((z0 + h - gz0) / DTM_RES) + 1;
    cw = (int)Math.Ceiling(gw * DTM_RES / COARSE) + 2; ch = (int)Math.Ceiling(gh * DTM_RES / COARSE) + 2;
    bngE = new double[cw * ch]; bngN = new double[cw * ch];
    for (int j = 0; j < ch; j++) for (int i = 0; i < cw; i++) {
      double e, n; LocalToBng(gx0 + i * COARSE, gz0 + j * COARSE, out e, out n); bngE[j * cw + i] = e; bngN[j * cw + i] = n;
    }
    var corners = new List<double[]>();
    for (int j = 0; j < ch; j += 4) for (int i = 0; i < cw; i += 4) corners.Add(new double[] { gx0 + i * COARSE, gz0 + j * COARSE });
    corners.Add(new double[] { gx0 + (cw - 1) * COARSE, gz0 + (ch - 1) * COARSE });
    var keys = ChunksFor(corners, 250);
    FetchAll(false, keys);
    G = new float[gw * gh];
    Parallel.For(0, gh, j => {
      for (int i = 0; i < gw; i++) { double e, n; Bng(gx0 + i * DTM_RES, gz0 + j * DTM_RES, out e, out n); G[j * gw + i] = SampleBng(dtm, e, n); }
    });
    // fill gaps: water -> low tide mud level, land -> spread from neighbours
    int holes = 0;
    for (int k = 0; k < G.Length; k++) if (float.IsNaN(G[k])) { holes++; if (isWater(gx0 + (k % gw) * DTM_RES, gz0 + (k / gw) * DTM_RES)) G[k] = -2.5f; }
    for (int pass = 0; pass < 200; pass++) {
      bool any = false; var next = (float[])G.Clone();
      for (int j = 0; j < gh; j++) for (int i = 0; i < gw; i++) {
        int k = j * gw + i; if (!float.IsNaN(G[k])) continue;
        double s = 0; int c = 0;
        if (i > 0 && !float.IsNaN(G[k - 1])) { s += G[k - 1]; c++; }
        if (i < gw - 1 && !float.IsNaN(G[k + 1])) { s += G[k + 1]; c++; }
        if (j > 0 && !float.IsNaN(G[k - gw])) { s += G[k - gw]; c++; }
        if (j < gh - 1 && !float.IsNaN(G[k + gw])) { s += G[k + gw]; c++; }
        if (c > 0) next[k] = (float)(s / c); else any = true;
      }
      G = next; if (!any) break;
    }
    for (int k = 0; k < G.Length; k++) if (float.IsNaN(G[k])) G[k] = 0;
    return string.Format("LIDAR ground {0}x{1} at {2} m ({3} DTM chunks, {4} gaps filled)", gw, gh, DTM_RES, keys.Count, holes);
  }

  /// Ground height (m) at local x, z.
  public static float Ground(double x, double z) {
    double fx = (x - gx0) / DTM_RES, fz = (z - gz0) / DTM_RES;
    int i = Math.Max(0, Math.Min(gw - 2, (int)Math.Floor(fx))), j = Math.Max(0, Math.Min(gh - 2, (int)Math.Floor(fz)));
    double ax = Math.Max(0, Math.Min(1, fx - i)), az = Math.Max(0, Math.Min(1, fz - j));
    int k = j * gw + i;
    return (float)((G[k] * (1 - ax) + G[k + 1] * ax) * (1 - az) + (G[k + gw] * (1 - ax) + G[k + gw + 1] * ax) * az);
  }

  /// Downloads the surface model (buildings, bridge decks, trees) around the given local points.
  public static void LoadSurface(IEnumerable<double[]> pts) { FetchAll(true, ChunksFor(pts, 60)); }

  /// Surface height (m) at local x, z, or NaN where not loaded or no data.
  public static float Surface(double x, double z) { double e, n; Bng(x, z, out e, out n); return SampleBng(dsm, e, n); }
}
