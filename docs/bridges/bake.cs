using System;
using System.IO;
using System.Collections.Generic;
using System.Linq;
using System.Text;

public static partial class Inv {
    static string N(double v) { return (Math.Round(v * 10) / 10).ToString("0.#", System.Globalization.CultureInfo.InvariantCulture); }
    static bool RailKind(string k) { return k == "rail:rail" || k == "rail:narrow_gauge" || k == "rail:disused" || k == "rail:abandoned" || k == "rail:light_rail"; }
    static double UnderHalf(Feat o) {
        if (o.kind.StartsWith("rail")) return 2.6;
        if (IsRoad(o.kind)) return DeckW(o) * 0.5;
        return 1.5;
    }
    static double SegDist(double px, double pz, double ax, double az, double bx, double bz) {
        double vx = bx - ax, vz = bz - az, ll = vx * vx + vz * vz;
        double u = ll < 1e-9 ? 0 : Math.Max(0, Math.Min(1, ((px - ax) * vx + (pz - az) * vz) / ll));
        double qx = ax + vx * u, qz = az + vz * u;
        return Math.Sqrt((px - qx) * (px - qx) + (pz - qz) * (pz - qz));
    }
    static IEnumerable<int[]> Near(double x, double z, double r) {
        var seen = new HashSet<long>();
        for (int a = (int)Math.Floor((x - r) / 50); a <= (int)Math.Floor((x + r) / 50); a++) for (int b = (int)Math.Floor((z - r) / 50); b <= (int)Math.Floor((z + r) / 50); b++) {
            List<int[]> l;
            if (!grid.TryGetValue(gk(a, b), out l)) continue;
            foreach (var s in l) if (seen.Add(((long)s[0] << 20) ^ s[1])) yield return s;
        }
    }

    public static void Bake(string outDir) {
        var byTile = new SortedDictionary<string, List<string>>();
        var info = new StringBuilder();
        var over = new Dictionary<int, int[]> {   // id -> style, colour
            {7115, new[]{2,3}}, {6994, new[]{2,3}}, {7113, new[]{2,3}}, {6992, new[]{2,3}}, {7111, new[]{2,0}}, {6952, new[]{2,0}},
            {7215, new[]{2,2}}, {7092, new[]{2,2}}, {6865, new[]{2,2}}, {7214, new[]{2,2}}, {7091, new[]{2,2}},
            {28814, new[]{2,5}}, {28817, new[]{9,5}}, {35193, new[]{4,4}}, {35173, new[]{4,4}}, {35175, new[]{5,6}},
            {918, new[]{10,6}}, {10349, new[]{7,0}}, {10350, new[]{7,0}}, {10408, new[]{8,0}}, {10356, new[]{8,0}}, {27087, new[]{4,0}},
            {25114, new[]{2,0}}, {25215, new[]{2,0}} };
        var skip = new HashSet<int> { 6935, 6866, 3135, 3109, 7090, 6867, 20207, 19999, 7236 };
        int count = 0;
        foreach (var f in feats) {
            if (!f.bridge || f.kind.StartsWith("water") || skip.Contains(f.id)) continue;
            bool car = IsRoad(f.kind), rail = RailKind(f.kind), foot = IsFoot(f.kind) && f.kind != "steps";
            if (!car && !rail && !foot) continue;
            int n0 = 0, n1 = f.x.Length - 1;
            // leave the part by Rochester Bridge to lm_rochester.gd
            Func<int, bool> inZone = i => f.x[i] > -2110 && f.x[i] < -1940 && f.z[i] > -360 && f.z[i] < -180;
            while (n0 < n1 && inZone(n0)) n0++;
            while (n1 > n0 && inZone(n1)) n1--;
            if (n1 - n0 < 1) continue;
            int n = n1 - n0 + 1;
            double[] x = f.x.Skip(n0).Take(n).ToArray(), z = f.z.Skip(n0).Take(n).ToArray(), e = f.e.Skip(n0).Take(n).ToArray();
            double[] ch = new double[n];
            for (int i = 1; i < n; i++) ch[i] = ch[i - 1] + Math.Sqrt(Math.Pow(x[i] - x[i - 1], 2) + Math.Pow(z[i] - z[i - 1], 2));
            double len = ch[n - 1];
            if (len < 3) continue;
            double half = car ? DeckW(f) * 0.5 : rail ? 2.3 : Width(f) * 0.5;
            // crossings
            var keep = new List<double[]>();
            bool overVictorian = false, overModern = false, overWater = false, overAny = false;
            double riverCh = -1;
            for (int i = 0; i < n - 1; i++) {
                double ax = x[i], az = z[i], bx = x[i + 1], bz = z[i + 1];
                double r1x = bx - ax, r1z = bz - az, L = Math.Sqrt(r1x * r1x + r1z * r1z);
                if (L < 0.01) continue;
                foreach (var s in Near((ax + bx) * 0.5, (az + bz) * 0.5, L * 0.5 + 5)) {
                    if (s[0] == f.id) continue;
                    var o = feats[s[0]];
                    double cx = o.x[s[1]], cz = o.z[s[1]], dx = o.x[s[1] + 1], dz = o.z[s[1] + 1];
                    double r2x = dx - cx, r2z = dz - cz;
                    double den = r1x * r2z - r1z * r2x;
                    if (Math.Abs(den) < 1e-9) continue;
                    double tt = ((cx - ax) * r2z - (cz - az) * r2x) / den, uu = ((cx - ax) * r1z - (cz - az) * r1x) / den;
                    if (tt < 0 || tt > 1 || uu < 0 || uu > 1) continue;
                    double sc = ch[i] + L * tt;
                    if (o.kind.StartsWith("water")) { overWater = true; if (o.kind == "water:river" && o.T("name") == "Medway") riverCh = sc; continue; }
                    double hb = e[i] + (e[i + 1] - e[i]) * tt, ho = o.e[s[1]] + (o.e[s[1] + 1] - o.e[s[1]]) * uu;
                    if (hb - ho < 0.8) continue;
                    bool oc = IsRoad(o.kind), or = o.kind.StartsWith("rail"), of = IsFoot(o.kind);
                    if (!oc && !or && !of) continue;
                    overAny = true;
                    if (or && !o.T("name").Contains("High Speed")) overVictorian = true;
                    if (or && o.T("name").Contains("High Speed")) overModern = true;
                    if (oc && (o.kind.StartsWith("motorway") || o.kind.StartsWith("trunk") || o.kind.StartsWith("primary"))) overModern = true;
                    double L2 = Math.Sqrt(r2x * r2x + r2z * r2z);
                    double sin = Math.Abs(den) / (L * L2);
                    double hw = Math.Min(30, (UnderHalf(o) + 1.3) / Math.Max(sin, 0.2));
                    keep.Add(new[] { sc - hw, sc + hw });
                }
            }
            keep.Sort((p, q) => p[0].CompareTo(q[0]));
            var merged = new List<double[]>();
            foreach (var k in keep) { if (merged.Count > 0 && k[0] <= merged[merged.Count - 1][1] + 1.0) merged[merged.Count - 1][1] = Math.Max(merged[merged.Count - 1][1], k[1]); else merged.Add(new[] { k[0], k[1] }); }
            // abutments allowed?
            int flags = 0;
            for (int end = 0; end < 2; end++) {
                int i = end == 0 ? 0 : n - 1;
                bool ok = true;
                foreach (var s in Near(x[i], z[i], half + 14)) {
                    var o = feats[s[0]];
                    if (o.id == f.id || o.kind.StartsWith("water")) continue;
                    bool oc = IsRoad(o.kind), or = o.kind.StartsWith("rail"), of = IsFoot(o.kind);
                    if (!oc && !or && !of) continue;
                    double d = SegDist(x[i], z[i], o.x[s[1]], o.z[s[1]], o.x[s[1] + 1], o.z[s[1] + 1]);
                    double ho = (o.e[s[1]] + o.e[s[1] + 1]) * 0.5;
                    if (ho > e[i] - 1.5) continue;   // level with the deck: the approach itself or its footway
                    if (d < UnderHalf(o) + 0.6 + half) { ok = false; break; }
                }
                if (ok) flags |= 1 << end;
            }
            // sides: is there a parallel bridge of the same kind right alongside?
            for (int side = 0; side < 2; side++) {
                int hit = 0, tot = 0;
                foreach (double fr in new[] { 0.25, 0.5, 0.75 }) {
                    double sc = len * fr; int i = 0; while (i < n - 2 && ch[i + 1] < sc) i++;
                    double t = (sc - ch[i]) / Math.Max(ch[i + 1] - ch[i], 0.01);
                    double px = x[i] + (x[i + 1] - x[i]) * t, pz = z[i] + (z[i + 1] - z[i]) * t;
                    double ux = (x[i + 1] - x[i]), uz = (z[i + 1] - z[i]); double ul = Math.Sqrt(ux * ux + uz * uz); ux /= ul; uz /= ul;
                    double nx = -uz * (side == 0 ? 1 : -1), nz = ux * (side == 0 ? 1 : -1);
                    tot++;
                    bool found = false;
                    foreach (var s in Near(px, pz, 12)) {
                        var o = feats[s[0]];
                        if (o.id == f.id || !o.bridge) continue;
                        if (rail) { if (!RailKind(o.kind)) continue; } else if (foot) { if (!IsRoad(o.kind)) continue; } else continue;

                        double reach = rail ? 7.0 : UnderHalf(o) + 3.0;
                        for (double off = 2.0; off <= reach; off += 1.0)
                            if (SegDist(px + nx * off, pz + nz * off, o.x[s[1]], o.z[s[1]], o.x[s[1] + 1], o.z[s[1] + 1]) < 1.2) { found = true; break; }
                        if (found) break;
                    }
                    if (found) hit++;
                }
                if (hit * 2 <= tot) flags |= 4 << side;   // this side is an outside face
            }
            if (foot && (flags & 12) != 12) continue;   // a footway that is the pavement of a road bridge
            if (!f.hasE) flags |= 16;
            if (car) flags |= 32;
            int style, col = 0;
            string nm = f.T("name");
            if (rail) {
                if (nm.Contains("High Speed")) style = 4;
                else if (len > 60 && (nm == "Chatham Main Line" || nm == "North Kent Line" || nm == "Medway Valley Line")) style = 3;
                else style = 2;
            } else if (car) {
                if (!overAny && len < 16) style = 6;
                else if (overVictorian && !overModern && !f.kind.StartsWith("motorway") && !f.kind.StartsWith("trunk") && !f.kind.StartsWith("primary")) style = 1;
                else style = 0;
            } else style = 5;
            int[] ov;
            if (over.TryGetValue(f.id, out ov)) { style = ov[0]; col = ov[1]; }
            var sb = new StringBuilder();
            sb.Append("[" + style + "," + col + "," + N(half) + "," + flags + ",[");
            for (int i = 0; i < n; i++) sb.Append((i > 0 ? "," : "") + N(x[i]) + "," + N(z[i]) + "," + N(e[i]));
            sb.Append("],[");
            sb.Append(string.Join(",", merged.Select(k => N(Math.Max(0, k[0])) + "," + N(Math.Min(len, k[1])))));
            sb.Append("]" + (riverCh >= 0 && (style == 7 || style == 8) ? "," + N(riverCh) : "") + "]");
            List<string> l;
            if (!byTile.TryGetValue(f.tile, out l)) { l = new List<string>(); byTile[f.tile] = l; }
            l.Add(sb.ToString());
            count++;
            info.AppendLine(f.id + "\t" + f.tile + "\t" + f.kind + "\t" + nm + "\t" + f.T("ref") + "\tstyle " + style + " col " + col + "\tflags " + flags + "\tlen " + N(len) + "\t" + N(x[0]) + "," + N(z[0]) + "\tkeep " + merged.Count + (riverCh >= 0 ? "\triver@" + N(riverCh) : ""));
        }
        var outp = new StringBuilder();
        outp.AppendLine("const DATA := {");
        foreach (var kv in byTile) {
            outp.AppendLine("\t\"" + kv.Key + "\": [");
            foreach (var s in kv.Value) outp.AppendLine("\t\t" + s + ",");
            outp.AppendLine("\t],");
        }
        outp.AppendLine("}");
        File.WriteAllText(Path.Combine(outDir, "data.gd.txt"), outp.ToString());
        File.WriteAllText(Path.Combine(outDir, "baked.tsv"), info.ToString());
        Console.WriteLine("baked " + count + " bridges in " + byTile.Count + " tiles, " + outp.Length + " chars");
    }
}



