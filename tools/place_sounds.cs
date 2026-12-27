// Medway Drive: the sounds of places (plan section 14), made from nothing (sines, noise, simple physical models)
// or by layering the Kenney CC0 recordings already in third_party/sfx. Nothing else is sampled.
// Compiled and run by tools/make-place-sounds.ps1 (C# 5, Windows PowerShell 5.1). Same seed, same sound.
using System;
using System.Collections.Generic;
using System.IO;
using System.Text;

public class PlaceSounds
{
    public const int SR = 32000;
    const double TAU = Math.PI * 2.0;
    Random R = new Random(1);
    string srcDir;
    public string Report = "";

    // ------------------------------------------------------------------ small tools
    static int NS(double sec) { return Math.Max(1, (int)Math.Round(sec * SR)); }
    static double[] Blank(double sec) { return new double[NS(sec)]; }
    double U(double a, double b) { return a + (b - a) * R.NextDouble(); }
    double W() { return R.NextDouble() * 2.0 - 1.0; }
    static double Clamp(double v, double a, double b) { return v < a ? a : (v > b ? b : v); }
    static double Smooth(double a, double b, double x) { double t = Clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }

    double[] White(double sec) { var o = Blank(sec); for (int i = 0; i < o.Length; i++) o[i] = W(); return o; }
    double[] Pink(double sec)
    {
        var o = Blank(sec); double b0 = 0, b1 = 0, b2 = 0;
        for (int i = 0; i < o.Length; i++)
        {
            double w = W();
            b0 = 0.99765 * b0 + w * 0.0990460; b1 = 0.96300 * b1 + w * 0.2965164; b2 = 0.57000 * b2 + w * 1.0526913;
            o[i] = (b0 + b1 + b2 + w * 0.1848) * 0.25;
        }
        return o;
    }

    class BQ
    {
        double b0, b1, b2, a1, a2, x1, x2, y1, y2;
        public static BQ LP(double f, double q) { return Make(0, f, q, 0); }
        public static BQ HP(double f, double q) { return Make(1, f, q, 0); }
        public static BQ BP(double f, double q) { return Make(2, f, q, 0); }
        public static BQ PK(double f, double q, double db) { return Make(3, f, q, db); }
        public static BQ HS(double f, double db) { return Make(4, f, 0.7, db); }
        static BQ Make(int kind, double f, double q, double db) { var b = new BQ(); b.Set(kind, f, q, db); return b; }
        public void Set(int kind, double f, double q, double db)
        {
            f = Clamp(f, 10, SR * 0.47); double w = TAU * f / SR, c = Math.Cos(w), s = Math.Sin(w), al = s / (2 * q), a0 = 1 + al;
            double A = Math.Pow(10, db / 40);
            if (kind == 0) { b0 = (1 - c) / 2; b1 = 1 - c; b2 = b0; a1 = -2 * c; a2 = 1 - al; }
            else if (kind == 1) { b0 = (1 + c) / 2; b1 = -(1 + c); b2 = b0; a1 = -2 * c; a2 = 1 - al; }
            else if (kind == 2) { b0 = al; b1 = 0; b2 = -al; a1 = -2 * c; a2 = 1 - al; }
            else if (kind == 3) { b0 = 1 + al * A; b1 = -2 * c; b2 = 1 - al * A; a0 = 1 + al / A; a1 = -2 * c; a2 = 1 - al / A; }
            else
            {
                double sq = 2 * Math.Sqrt(A) * al;
                b0 = A * ((A + 1) + (A - 1) * c + sq); b1 = -2 * A * ((A - 1) + (A + 1) * c); b2 = A * ((A + 1) + (A - 1) * c - sq);
                a0 = (A + 1) - (A - 1) * c + sq; a1 = 2 * ((A - 1) - (A + 1) * c); a2 = (A + 1) - (A - 1) * c - sq;
            }
            b0 /= a0; b1 /= a0; b2 /= a0; a1 /= a0; a2 /= a0;
        }
        public double P(double x)
        {
            double y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
            x2 = x1; x1 = x; y2 = y1; y1 = y; return y;
        }
    }
    static double[] Fx(double[] s, params BQ[] f)
    {
        var o = (double[])s.Clone();
        foreach (var b in f) for (int i = 0; i < o.Length; i++) o[i] = b.P(o[i]);
        return o;
    }
    static double[] LP(double[] s, double f) { return Fx(s, BQ.LP(f, 0.7)); }
    static double[] HP(double[] s, double f) { return Fx(s, BQ.HP(f, 0.7)); }
    static double[] BP(double[] s, double f, double q) { return Fx(s, BQ.BP(f, q)); }

    static void Add(double[] dst, double[] s, double at, double g)
    {
        int o = (int)(at * SR);
        for (int i = 0; i < s.Length && o + i < dst.Length; i++) if (o + i >= 0) dst[o + i] += s[i] * g;
    }
    static double[] Gain(double[] s, Func<double, double> g)
    {
        for (int i = 0; i < s.Length; i++) s[i] *= g(i / (double)SR);
        return s;
    }
    static double Rms(double[] s, int a, int b) { double e = 0; for (int i = a; i < b; i++) e += s[i] * s[i]; return Math.Sqrt(e / Math.Max(1, b - a)); }
    static double[] Unit(double[] s) { double r = Rms(s, 0, s.Length); if (r > 1e-9) for (int i = 0; i < s.Length; i++) s[i] /= r; return s; }
    static double[] Peak1(double[] s) { double m = 0; foreach (var v in s) m = Math.Max(m, Math.Abs(v)); if (m > 1e-9) for (int i = 0; i < s.Length; i++) s[i] /= m; return s; }
    static double[] Mul(double[] s, double g) { for (int i = 0; i < s.Length; i++) s[i] *= g; return s; }

    /// A slow random curve between lo and hi, a new target every `every` seconds or so.
    Func<double, double> Drift(double sec, double every, double lo, double hi)
    {
        int n = (int)(sec / every) + 4; var p = new double[n];
        for (int i = 0; i < n; i++) p[i] = U(lo, hi);
        return delegate(double t) { double x = t / every; int i = Math.Min((int)x, n - 2); double f = x - i; f = f * f * (3 - 2 * f); return p[i] + (p[i + 1] - p[i]) * f; };
    }

    /// Feedback-delay reverb, for a sound's own space or its distance.
    static double[] Verb(double[] s, double rt, double wet, double damp, double tail)
    {
        int[] d = { 1423, 1777, 2137, 2473, 2843, 3251, 3571, 3989 };
        var o = new double[s.Length + NS(tail)]; var line = new double[8][]; var ix = new int[8]; var lp = new double[8]; var g = new double[8];
        for (int k = 0; k < 8; k++) { line[k] = new double[d[k]]; g[k] = Math.Pow(10, -3.0 * d[k] / (rt * SR)); }
        double kd = 1 - Math.Exp(-TAU * damp / SR);
        for (int i = 0; i < o.Length; i++)
        {
            double x = i < s.Length ? s[i] : 0, sum = 0, w = 0;
            var v = new double[8];
            for (int k = 0; k < 8; k++) { v[k] = line[k][ix[k]]; sum += v[k]; w += (k % 2 == 0 ? 1 : -1) * v[k]; }
            for (int k = 0; k < 8; k++)
            {
                double y = (v[k] - sum * 0.25) * g[k]; lp[k] += kd * (y - lp[k]);
                line[k][ix[k]] = x + lp[k]; ix[k] = (ix[k] + 1) % d[k];
            }
            o[i] = x + w * wet * 0.35;
        }
        return o;
    }
    /// Air and houses between the ear and the sound: duller, and more of its echo.
    static double[] Far(double[] s, double metres)
    {
        double f = Clamp(14000.0 * Math.Exp(-metres / 160.0), 700, 15000);
        double w = Clamp(metres / 400.0, 0.05, 0.8);
        return Verb(LP(s, f), 1.3 + metres / 500.0, w, Math.Min(f, 3500), Math.Min(1.8, 0.3 + metres / 250.0));
    }

    /// A seamless loop of `sec`: the tail past the end is faded into the head. Tones must fit the loop exactly.
    static double[] Loop(double[] s, double sec, bool tonal)
    {
        int n = NS(sec), x = Math.Min(s.Length - n, n / 2); var o = new double[n];
        for (int i = 0; i < n; i++)
        {
            if (i < x)
            {
                double t = (i + 0.5) / x, a = tonal ? t : Math.Sin(t * Math.PI / 2), b = tonal ? 1 - t : Math.Cos(t * Math.PI / 2);
                o[i] = s[i] * a + s[n + i] * b;
            }
            else o[i] = s[i];
        }
        return o;
    }
    static double Fit(double f, double sec) { return Math.Round(f * sec) / sec; }

    /// Struck bodies: decaying partials. f, decay to -60 dB (s), level.
    void Modal(double[] b, double at, double[] f, double[] t60, double[] a, double g, double jitter)
    {
        int o = (int)(at * SR);
        for (int k = 0; k < f.Length; k++)
        {
            double fr = f[k] * (1 + jitter * W()); if (fr > SR * 0.46) continue;
            double w = TAU * fr / SR, d = Math.Exp(-6.91 / (t60[k] * SR)), e = a[k] * g, ph = U(0, 0.4);
            for (int i = 0; o + i < b.Length && e > 1e-6; i++) { double at0 = i < 32 ? i / 32.0 : 1; if (o + i >= 0) b[o + i] += Math.Sin(w * i + ph) * e * at0; e *= d; }
        }
    }
    void Burst(double[] b, double at, double dur, double lo, double hi, double g, double att)
    {
        var s = Blank(dur); var h = BQ.HP(lo, 0.7); var l = BQ.LP(hi, 0.7); int a = NS(att);
        for (int i = 0; i < s.Length; i++) s[i] = l.P(h.P(W())) * Math.Min(1, i / (double)a) * Math.Exp(-5.0 * i / s.Length) * Math.Min(1, (s.Length - i) / 100.0);
        Add(b, s, at, g);
    }
    /// One air bubble in water (Minnaert ring, rising as it closes).
    void Bubble(double[] b, double at, double f, double g)
    {
        double d = 0.13 * f + 0.0072 * Math.Pow(f, 1.5) * 0.4, ph = 0, e = g; int o = (int)(at * SR); double k = Math.Exp(-d / SR), up = U(0, 0.12) * d;
        for (int i = 0; o + i < b.Length && e > 1e-5 * g + 1e-7; i++)
        {
            ph += f * (1 + up * i / SR) / SR; if (o + i >= 0) b[o + i] += Math.Sin(TAU * ph) * e * Math.Min(1, i / 24.0); e *= k;
        }
    }
    /// A tone along a curve of pitch and level, with a little breath.
    double[] Whistle(double dur, Func<double, double> f, Func<double, double> amp, double h2, double breath)
    {
        var s = Blank(dur); double ph = 0; var bp = BQ.BP(1000, 3);
        for (int i = 0; i < s.Length; i++)
        {
            double t = i / (double)s.Length, fr = f(t); ph += fr / SR;
            if (i % 32 == 0 && breath > 0) bp.Set(2, fr, 6, 0);
            double v = Math.Sin(TAU * ph) + h2 * Math.Sin(2 * TAU * ph) + h2 * 0.4 * Math.Sin(3 * TAU * ph);
            if (breath > 0) v += breath * bp.P(W()) * 3;
            s[i] = v * amp(t);
        }
        return s;
    }
    static double Hump(double t, double a, double r) { return Math.Min(1, t / a) * Math.Min(1, (1 - t) / r); }

    /// Firing pulses through an exhaust. rate(t): firings a second.
    double[] Engine(double sec, Func<double, double> rate, double res, double tau, double noise, double clatter, double lp)
    {
        var s = Blank(sec); double ph = 0, last = 0, amp = 1; var l = BQ.LP(lp, 0.7);
        for (int i = 0; i < s.Length; i++)
        {
            double t = i / (double)SR, r = rate(t); ph += r / SR;
            if (ph >= 1) { ph -= 1; last = t; amp = U(0.8, 1.05); }
            double q = t - last, v = amp * Math.Exp(-q / tau) * (Math.Sin(TAU * res * q) + 0.4 * Math.Sin(TAU * res * 2.1 * q));
            v += noise * W() * Math.Exp(-q / (tau * 2)); if (q < 0.0015) v += clatter * W();
            s[i] = l.P(v);
        }
        return HP(s, 30);
    }

    /// Voices that say nothing: buzz through three wandering mouth shapes, in bursts the length of syllables.
    double[] Babble(double sec, int voices, double open, double pause, double hiF0)
    {
        double[][] V = { new[] { 700.0, 1150, 2500 }, new[] { 450.0, 1900, 2550 }, new[] { 330.0, 2200, 2900 }, new[] { 500.0, 900, 2400 }, new[] { 380.0, 850, 2300 }, new[] { 560.0, 1500, 2500 }, new[] { 620.0, 1300, 2600 } };
        var o = Blank(sec);
        for (int v = 0; v < voices; v++)
        {
            bool woman = R.NextDouble() < hiF0; double f0 = woman ? U(170, 240) : U(90, 145), scale = woman ? 1.15 : 1.0, lvl = Math.Pow(U(0.35, 1), 1.5), tilt = U(700, 1600);
            var f1 = BQ.BP(500, 6); var f2 = BQ.BP(1500, 9); var f3 = BQ.BP(2500, 9); var con = BQ.BP(U(2500, 5000), 1.2); var lp = BQ.LP(tilt, 0.6);
            double ph = R.NextDouble(), t = -U(0, 2); double[] cur = { 500, 1500, 2500 }; double pc = f0;
            while (t < sec)
            {
                double syl = U(0.10, 0.24) * (R.NextDouble() < 0.15 ? 1.6 : 1), gap = U(0.0, 0.05), stress = U(0.45, 1);
                var to = V[R.Next(V.Length)]; double pt = f0 * U(0.85, 1.25), cAmp = R.NextDouble() < 0.55 ? U(0.05, 0.25) : 0, cLen = U(0.03, 0.08);
                int n = NS(syl), st = (int)(t * SR);
                for (int i = 0; i < n; i++)
                {
                    double x = i / (double)n, sw = Smooth(0, 0.45, x);
                    if (i % 32 == 0)
                    {
                        f1.Set(2, (cur[0] + (to[0] * open - cur[0]) * sw) * scale, 5, 0); f2.Set(2, (cur[1] + (to[1] - cur[1]) * sw) * scale, 9, 0); f3.Set(2, (cur[2] + (to[2] - cur[2]) * sw) * scale, 9, 0);
                    }
                    double p = pc + (pt - pc) * x; ph += p * (1 + 0.012 * W()) / SR; if (ph >= 1) ph -= 1;
                    double g = lp.P((1 - 2 * ph) + 0.12 * W()), e = Math.Pow(Math.Sin(Math.PI * Clamp(x * 0.93 + 0.05, 0, 1)), 0.7) * stress;
                    double y = (f1.P(g) * 1.0 + f2.P(g) * 0.7 + f3.P(g) * 0.35) * e + con.P(W()) * cAmp * Math.Max(0, 1 - i / (cLen * SR));
                    int ix = st + i; if (ix >= 0 && ix < o.Length) o[ix] += y * lvl;
                }
                cur = new[] { to[0] * open, to[1], to[2] }; pc = pt; t += syl + gap;
                if (R.NextDouble() < 0.14) { t += U(0.3, 1.0) * pause; if (R.NextDouble() < 0.4) t += U(0.5, 3.0) * pause; pc = f0 * 1.15; }
            }
        }
        return o;
    }

    // ------------------------------------------------------------------ recordings already in the project (Kenney CC0)
    Dictionary<string, double[]> kc = new Dictionary<string, double[]>();
    double[] K(string name)
    {
        double[] r;
        if (!kc.TryGetValue(name, out r))
        {
            var b = File.ReadAllBytes(Path.Combine(srcDir, name + ".f32")); r = new double[b.Length / 4];
            for (int i = 0; i < r.Length; i++) r[i] = BitConverter.ToSingle(b, i * 4);
            Peak1(r); kc[name] = r;
        }
        return (double[])r.Clone();
    }
    static double[] Pitch(double[] s, double p)
    {
        var o = new double[(int)(s.Length / p)];
        for (int i = 0; i < o.Length; i++) { double x = i * p; int k = (int)x; double f = x - k; o[i] = k + 1 < s.Length ? s[k] * (1 - f) + s[k + 1] * f : 0; }
        return o;
    }

    // ------------------------------------------------------------------ the sounds
    double[] Gusty(double sec, double lo, double hi, double depth, double every)
    {
        var s = Fx(Pink(sec), BQ.HP(lo, 0.7), BQ.LP(hi, 0.6)); var g = Drift(sec, every, 1 - depth, 1);
        return Gain(s, g);
    }
    double[] Water(double sec, double rate, double fLo, double fHi, double g)
    {
        var o = Blank(sec); double t = 0;
        while (t < sec) { Bubble(o, t, fLo * Math.Pow(fHi / fLo, R.NextDouble()), g * Math.Pow(R.NextDouble(), 2)); t += -Math.Log(1 - R.NextDouble() * 0.999) / rate; }
        return o;
    }
    double[] Rain(double sec, double hiss, double lo, double hi, double drops, double dLo, double dHi, double dg)
    {
        var o = Mul(Unit(Fx(White(sec), BQ.HP(lo, 0.6), BQ.LP(hi, 0.6))), hiss); double t = 0;
        while (t < sec) { Burst(o, t, U(0.004, 0.018), dLo, dHi, dg * Math.Pow(R.NextDouble(), 3), 0.0004); t += -Math.Log(1 - R.NextDouble() * 0.999) / drops; }
        return o;
    }
    static readonly double[] BellR = { 0.5, 1.0, 1.183, 1.506, 2.0, 2.514, 2.662, 3.011, 4.166, 5.43, 6.79, 8.21 };
    double[] Bell(double strike, double secs, double bright)
    {
        var b = Blank(secs); double[] f = new double[24], t = new double[24], a = new double[24];
        double[] dec = { 1.0, 0.62, 0.42, 0.30, 0.24, 0.16, 0.14, 0.12, 0.08, 0.055, 0.04, 0.03 }, amp = { 0.55, 0.6, 0.55, 0.3, 0.9, 0.25, 0.25, 0.35, 0.25, 0.16, 0.1, 0.06 };
        for (int k = 0; k < 12; k++)
        {   // each partial is a close pair, which is what makes a real bell beat
            f[k] = strike * 0.5 * BellR[k]; f[k + 12] = f[k] * (1 + U(0.0006, 0.0022)); t[k] = t[k + 12] = secs * 1.1 * dec[k]; a[k] = amp[k] * (k > 4 ? bright : 1); a[k + 12] = a[k] * U(0.3, 0.7);
        }
        Modal(b, 0.002, f, t, a, 0.3, 0); Burst(b, 0, 0.03, 900, 6000, 0.25 * bright, 0.0006); return b;
    }
    double[] Clang(double sec, double f0, double ring, int parts, double noise)
    {
        var b = Blank(sec); var f = new double[parts]; var t = new double[parts]; var a = new double[parts];
        for (int k = 0; k < parts; k++) { f[k] = f0 * (1 + k * 0.62 + 0.16 * k * k) * U(0.94, 1.06); t[k] = ring / (1 + 0.35 * k) * U(0.7, 1.2); a[k] = U(0.4, 1) / (1 + 0.25 * k); }
        Modal(b, 0.001, f, t, a, 0.3, 0); Burst(b, 0, 0.025, 500, 9000, noise, 0.0004); return b;
    }
    double[] Pips(double f, double on, double off, int count, double soft)
    {
        var b = Blank(count * (on + off) + 0.05);
        for (int i = 0; i < count; i++)
        {
            var s = Whistle(on, delegate(double t) { return f; }, delegate(double t) { return Hump(t, 0.003 / on, 0.006 / on); }, soft, 0); Add(b, s, i * (on + off), 0.6);
        }
        return b;
    }
    double[] Hiss(double sec, double lo, double hi, double tau, double att)
    {
        var s = Fx(White(sec), BQ.HP(lo, 0.8), BQ.LP(hi, 0.7)); return Gain(s, delegate(double t) { return Math.Min(1, t / att) * Math.Exp(-t / tau) * Math.Min(1, (sec - t) / 0.02); });
    }
    /// A vehicle going by at `v` m/s, `near` metres away: tyres, engine, Doppler and dulling with distance.
    double[] PassBy(double sec, double v, double near, double fire, double res, double engine, double tyre, double tyreHz)
    {
        double mid = sec / 2; Func<double, double> dist = delegate(double t) { double x = v * (t - mid); return Math.Sqrt(x * x + near * near); };
        Func<double, double> dop = delegate(double t) { double x = v * (t - mid); return 1 / (1 + (v * x / dist(t)) / 340.0); };
        var e = Unit(Engine(sec, delegate(double t) { return fire * dop(t); }, res, 0.006, 0.3, 0.05, 1400)); var n = Unit(Fx(Pink(sec), BQ.HP(90, 0.7), BQ.PK(tyreHz, 0.9, 9)));
        var o = Blank(sec); double lp = 0;
        for (int i = 0; i < o.Length; i++)
        {
            double t = i / (double)SR, d = dist(t), g = Math.Pow(near / d, 1.25), fc = Clamp(9000 * Math.Exp(-d / 90.0), 500, 9000);
            lp += (1 - Math.Exp(-TAU * fc / SR)) * (e[i] * engine + n[i] * tyre - lp); o[i] = lp * g * Math.Min(1, Math.Min(t, sec - t) / 0.6);
        }
        return o;
    }
    double[] Mix(double sec, params object[] parts)
    {
        var o = Blank(sec); for (int i = 0; i < parts.Length; i += 3) Add(o, (double[])parts[i], Convert.ToDouble(parts[i + 1]), Convert.ToDouble(parts[i + 2])); return o;
    }

    double[] Make(string name, int v, out bool loop, out double lufs)
    {
        loop = false; lufs = -20; double L; double[] o, a;
        switch (name)
        {
            // ---- beds: people
            case "bed_crowd": loop = true; L = 16; o = Babble(L + 3, 34, 1.0, 1.0, 0.5); o = Verb(LP(HP(o, 160), 2600), 0.9, 0.5, 2200, 0); return Loop(o, L, false);
            case "bed_crowd_few": loop = true; L = 18; o = Babble(L + 3, 11, 1.0, 2.2, 0.45); o = Verb(LP(HP(o, 170), 2100), 1.0, 0.6, 1800, 0); return Loop(o, L, false);
            case "bed_crowd_hall": loop = true; L = 14; o = Babble(L + 3, 26, 1.0, 1.0, 0.5); o = Verb(LP(HP(o, 160), 1900), 2.2, 1.0, 1700, 0); return Loop(o, L, false);
            case "bed_stadium":
                loop = true; L = 20; a = Babble(L + 3, 60, 1.25, 0.6, 0.25); o = Unit(LP(HP(a, 200), 1300)); a = Unit(BP(Pink(L + 3), 620, 0.7)); Add(o, a, 0, 0.7);
                Gain(o, Drift(L + 3, 2.4, 0.55, 1.0)); o = Verb(o, 2.2, 0.8, 1300, 0); return Loop(o, L, false);
            case "stadium_roar":
                {
                    double sec = v == 0 ? 5.5 : 4.2, pk = v == 0 ? 0.9 : 0.5; a = Blank(sec); var bk = new BQ[4]; double[] fm = { 560, 760, 1080, 1500 }; for (int k = 0; k < 4; k++) bk[k] = BQ.BP(fm[k] * U(0.95, 1.05), 1.6);
                    for (int i = 0; i < a.Length; i++) { double w = W(), t = i / (double)SR; double x = 0; for (int k = 0; k < 4; k++) x += bk[k].P(w) * (1.2 - 0.25 * k); a[i] = x * Smooth(0, pk, t) * Math.Exp(-Math.Max(0, t - pk) / 1.5); }
                    o = Unit(a); a = Unit(Gain(LP(Babble(sec, 50, 1.4, 0.1, 0.3), 1700), delegate(double t) { return Smooth(0, pk, t) * Math.Exp(-Math.Max(0, t - pk) / 1.8); })); Add(o, a, 0, 0.8); return Far(o, 260);
                }
            case "whistle_ref":
                o = Blank(v == 0 ? 0.9 : 1.3); for (int k = 0; k < (v == 0 ? 1 : 2); k++)
                {
                    double tr = U(38, 44); a = Whistle(v == 0 ? 0.55 : 0.3 + 0.35 * k, delegate(double t) { return 2850 + 130 * Math.Sin(TAU * tr * t * 0.5); }, delegate(double t) { return Hump(t, 0.05, 0.1) * (0.65 + 0.35 * Math.Sin(TAU * tr * t * 0.5)); }, 0.12, 0.25); Add(o, a, 0.4 * k, 0.6);
                }
                return Far(o, 200);

            // ---- beds: water and boats
            case "bed_water_wall":
                loop = true; L = 14; o = Mul(Unit(Gusty(L + 3, 120, 900, 0.8, 0.9)), 0.35); a = Unit(Water(L + 3, 55, 350, 1900, 1)); Gain(a, Drift(L + 3, 0.6, 0.05, 1)); Add(o, a, 0, 0.7);
                for (double t = 0.4; t < L + 2.5; t += U(0.9, 2.1)) { Burst(o, t, U(0.18, 0.4), 90, U(700, 1500), U(1.2, 3.0), 0.03); for (int k = 0; k < 7; k++) Bubble(o, t + U(0.05, 0.4), U(280, 1300), U(0.3, 1.1)); }
                return Loop(o, L, false);
            case "bed_shore":
                {
                    loop = true; L = 18; o = Blank(L + 4); for (double t = -1; t < L + 4; t += U(2.6, 4.2))
                    {
                        double len = U(2.4, 3.6), pk = U(0.35, 0.5), g = U(0.6, 1); a = Fx(White(len), BQ.HP(300, 0.6), BQ.LP(U(3500, 5500), 0.6)); int n = a.Length; for (int i = 0; i < n; i++) { double x = i / (double)n; a[i] *= x < pk ? Math.Pow(x / pk, 2.2) : Math.Pow((1 - x) / (1 - pk), 1.6); }
                        Add(o, a, t, g);
                    }
                    Unit(o); a = Unit(Gusty(L + 4, 80, 500, 0.5, 2)); Add(o, a, 0, 0.25); return Loop(o, L, false);
                }
            case "bed_rigging":
                loop = true; L = 16; o = Mul(Unit(Gusty(L + 3, 200, 1500, 0.7, 1.3)), 0.6); for (int k = 0; k < 4; k++)
                { double f = new double[] { 610, 870, 1190, 1630 }[k]; var d = Drift(L + 3, 0.9, 0.0, 1); var q = BQ.BP(f, 28); a = White(L + 3); for (int i = 0; i < a.Length; i++) a[i] = q.P(a[i]) * Math.Pow(d(i / (double)SR), 2.5); Add(o, a, 0, 1.6 - 0.25 * k); }
                for (double t = 0.3; t < L + 2.6; t += U(0.35, 2.2)) { a = Clang(0.5, U(1500, 2100), U(0.18, 0.4), 5, 0.12); Add(o, a, t, U(0.25, 0.9)); if (R.NextDouble() < 0.4) Add(o, a, t + U(0.09, 0.2), U(0.15, 0.5)); }
                return Loop(o, L, false);
            case "bed_boat": loop = true; L = 6; { double r = Fit(11, L); o = Engine(L + 1.5, delegate(double t) { return r; }, 78, 0.016, 0.22, 0.05, 900); a = Unit(Gusty(L + 1.5, 200, 1200, 0.6, 0.4)); Unit(o); Add(o, a, 0, 0.16); return Loop(o, L, false); }
            case "bed_stream": loop = true; L = 12; o = Unit(Water(L + 2, 230, 500, 3200, 1)); a = Unit(Gusty(L + 2, 400, 3500, 0.25, 0.7)); Add(o, a, 0, 0.3); return Loop(o, L, false);
            case "ship_horn":
                {
                    double f = v == 0 ? 92 : 138, len = v == 0 ? 3.4 : 2.2; o = Blank(len); for (int k = 1; k < 14; k++) { double fk = f * k * U(0.9995, 1.0005), ak = 1 / Math.Pow(k, 0.75), ph = 0; for (int i = 0; i < o.Length; i++) { double t = i / (double)SR; ph += fk * (1 - 0.035 * Math.Exp(-t / 0.12)) / SR; o[i] += ak * Math.Sin(TAU * ph) * (0.93 + 0.07 * Math.Sin(TAU * 5.2 * t + k)); } }
                    Gain(o, delegate(double t) { return Smooth(0, 0.22, t) * Smooth(0, 0.3, len - t); }); return Verb(LP(o, 750), 3.4, 0.9, 700, 3.0);
                }
            case "buoy_bell": o = Blank(5); { double t = 0.05; for (int k = 0; k < 4; k++) { Add(o, Bell(620 + 6 * v, 2.6, 0.5), t, U(0.4, 1)); t += U(0.45, 1.3); } } return Far(o, 220);
            case "halyard": o = Blank(1.6); { double t = 0.01, f = U(1400, 2300); int n = 3 + v; for (int k = 0; k < n; k++) { Add(o, Clang(0.6, f, 0.35, 6, 0.15), t, U(0.4, 1)); t += U(0.11, 0.34); } } return Far(o, 35);
            case "mooring_creak": o = Blank(1.8); a = Pitch(K(v == 0 ? "creak1" : "creak3"), v == 0 ? 0.55 : 0.62); Add(o, LP(a, 2600), 0, 1); return Verb(o, 0.7, 0.3, 1800, 0.4);
            case "chain": o = Blank(1.7); { double t = 0; while (t < 1.4) { Add(o, Clang(0.22, U(1700, 3400), U(0.06, 0.16), 6, 0.3), t, U(0.2, 0.8) * (1 - t / 2)); t += U(0.03, 0.12); } } return Far(o, 45);
            case "dock_clang": o = Blank(3.0); Add(o, Clang(2.8, v == 0 ? 170 : 240, v == 0 ? 2.4 : 1.7, 9, 0.6), 0, 1); Add(o, Pitch(K("impactMetal_heavy_00" + v), 0.55), 0, 1.4); return Verb(LP(o, 2600), 3.2, 0.9, 1500, 2.0);

            // ---- beds: wind, plants, creatures
            case "bed_reeds": loop = true; L = 16; { o = Unit(Fx(White(L + 3), BQ.HP(1500, 0.6), BQ.LP(7500, 0.6), BQ.PK(3400, 0.8, 5))); var g = Drift(L + 3, 0.8, 0.0, 1); var g2 = Drift(L + 3, 0.09, 0.75, 1); Gain(o, delegate(double t) { double x = g(t); return (0.12 + 0.88 * x * x) * g2(t); }); a = Unit(Gusty(L + 3, 120, 700, 0.7, 1.4)); Add(o, a, 0, 0.35); return Loop(o, L, false); }
            case "bed_leaves": loop = true; L = 16; { o = Unit(Fx(White(L + 3), BQ.HP(900, 0.5), BQ.LP(6000, 0.5), BQ.PK(2200, 0.7, 4))); var g = Drift(L + 3, 1.6, 0.0, 1); var g2 = Drift(L + 3, 0.12, 0.8, 1); Gain(o, delegate(double t) { double x = g(t); return (0.2 + 0.8 * x * x) * g2(t); }); a = Unit(Gusty(L + 3, 90, 500, 0.6, 2)); Add(o, a, 0, 0.3); return Loop(o, L, false); }
            case "bed_wind_hill": loop = true; L = 18; { o = Unit(Gusty(L + 3, 70, 480, 0.75, 1.7)); var d = Drift(L + 3, 1.7, 260, 620); var g = Drift(L + 3, 1.7, 0.1, 1); var q = BQ.BP(400, 4); a = White(L + 3); for (int i = 0; i < a.Length; i++) { double t = i / (double)SR; if (i % 64 == 0) q.Set(2, d(t), 4, 0); a[i] = q.P(a[i]) * g(t) * g(t); } Unit(a); Add(o, a, 0, 0.5); return Loop(o, L, false); }
            case "bed_wind_bridge": loop = true; L = 16; { o = Unit(Gusty(L + 3, 60, 420, 0.6, 1.4)); foreach (double f in new double[] { 146, 219, 331 }) { var q = BQ.BP(f, 35); var g = Drift(L + 3, 2.1, 0.0, 1); a = White(L + 3); for (int i = 0; i < a.Length; i++) a[i] = q.P(a[i]) * g(i / (double)SR); Unit(a); Add(o, a, 0, 0.28); } return Loop(o, L, false); }
            case "bed_crickets":
                loop = true; L = 12; o = Blank(L + 2); for (int k = 0; k < 7; k++)
                { double f = U(4300, 6800), rate = U(1.6, 3.2), g = Math.Pow(U(0.15, 1), 2), t = U(0, 0.6); while (t < L + 1.6) { int n = R.Next(3, 5); for (int j = 0; j < n; j++) Add(o, Whistle(0.016, delegate(double x) { return f; }, delegate(double x) { return Math.Sin(Math.PI * x); }, 0.05, 0), t + j * 0.027, g); t += U(0.9, 1.1) / rate; if (R.NextDouble() < 0.06) t += U(0.6, 2); } }
                return Loop(LP(o, 9000), L, false);
            case "owl":
                {   // tawny owl: a long hoot, a pause, then a wavering one. Close to a pure tone, so a sine is fair
                    double f = v == 0 ? 780 : 830; o = Blank(4.6); a = Whistle(0.85, delegate(double t) { return f * (0.94 + 0.08 * Math.Sin(Math.PI * Math.Min(1, t * 1.2))); }, delegate(double t) { return Hump(t, 0.18, 0.35); }, 0.05, 0.10); Add(o, a, 0, 0.7);
                    Add(o, Whistle(0.12, delegate(double t) { return f * 0.95; }, delegate(double t) { return Hump(t, 0.3, 0.4); }, 0.05, 0.1), 2.35, 0.4);
                    a = Whistle(1.7, delegate(double t) { return f * (0.98 + 0.05 * Math.Sin(Math.PI * t) - 0.05 * t); }, delegate(double t) { return Hump(t, 0.12, 0.3) * (t < 0.55 ? 0.55 + 0.45 * Math.Sin(TAU * 9.5 * t * 1.7) : 1); }, 0.05, 0.10); Add(o, a, 2.75, 0.75); return Far(o, 130);
                }
            case "wood_pigeon":
                {   // coo COO coo, coo-coo, two or three times over
                    double f = v == 0 ? 455 : 425; o = Blank(5.6); double t0 = 0; double[] len = { 0.28, 0.62, 0.42, 0.24, 0.30 }, gp = { 0.07, 0.09, 0.22, 0.08, 0.42 }, lv = { 0.6, 1, 0.75, 0.6, 0.6 }, pf = { 0.95, 1.06, 1.0, 1.0, 0.93 };
                    for (int r = 0; r < 2; r++) for (int k = 0; k < 5; k++) { double fk = f * pf[k]; a = Whistle(len[k], delegate(double t) { return fk * (1 - 0.05 * t); }, delegate(double t) { return Hump(t, 0.22, 0.35); }, 0.22, 0.45); Add(o, a, t0, lv[k] * 0.6); t0 += len[k] + gp[k]; }
                    return Far(LP(o, 1500), 40);
                }
            case "collared_dove": { double f = v == 0 ? 560 : 590; o = Blank(4.2); double t0 = 0; double[] len = { 0.3, 0.55, 0.3 }, gp = { 0.08, 0.1, 0.55 }, pf = { 0.96, 1.05, 0.94 }; for (int r = 0; r < 2; r++) for (int k = 0; k < 3; k++) { double fk = f * pf[k]; a = Whistle(len[k], delegate(double t) { return fk; }, delegate(double t) { return Hump(t, 0.2, 0.35); }, 0.15, 0.3); Add(o, a, t0, 0.6 * (k == 1 ? 1 : 0.7)); t0 += len[k] + gp[k]; } return Far(LP(o, 1900), 45); }
            case "cuckoo": o = Blank(6.2); for (int k = 0; k < 4; k++) { Add(o, Whistle(0.17, delegate(double t) { return 690 - 25 * t; }, delegate(double t) { return Hump(t, 0.2, 0.4); }, 0.06, 0.12), k * 1.5, 0.7); Add(o, Whistle(0.27, delegate(double t) { return 552 - 12 * t; }, delegate(double t) { return Hump(t, 0.15, 0.45); }, 0.06, 0.12), k * 1.5 + 0.36, 0.65); } return Far(o, 170);
            case "great_tit": o = Blank(2.6); { double hi = v == 0 ? 4600 : 4100, lo = v == 0 ? 3500 : 3250, t = 0; for (int k = 0; k < 6; k++) { Add(o, Whistle(0.13, delegate(double x) { return hi; }, delegate(double x) { return Hump(x, 0.12, 0.3); }, 0.04, 0.03), t, 0.6); Add(o, Whistle(0.16, delegate(double x) { return lo; }, delegate(double x) { return Hump(x, 0.12, 0.3); }, 0.04, 0.03), t + 0.17, 0.55); t += 0.40; } } return Far(o, 35);
            case "chiffchaff": o = Blank(3.4); { double t = 0; for (int k = 0; k < 9; k++) { double f = R.NextDouble() < 0.5 ? 4700 : 3900; f *= U(0.98, 1.02); Add(o, Whistle(0.1, delegate(double x) { return f * (1.18 - 0.2 * Math.Min(1, x * 2.5)); }, delegate(double x) { return Hump(x, 0.08, 0.5); }, 0.04, 0.03), t, 0.6); t += U(0.30, 0.38); } } return Far(o, 40);
            case "woodpecker": { double sec = v == 0 ? 0.62 : 0.75; int n = v == 0 ? 11 : 13; o = Blank(1.1); double f = v == 0 ? 880 : 1040; for (int k = 0; k < n; k++) { double x = k / (double)n, t = 0.01 + sec * (x - 0.12 * x * x); Modal(o, t, new[] { f, f * 1.72, f * 2.61, f * 3.7 }, new[] { 0.07, 0.05, 0.035, 0.025 }, new[] { 1, 0.6, 0.35, 0.2 }, (0.55 + 0.6 * Math.Sin(Math.PI * Math.Min(1, x * 1.2 + 0.15))) * U(0.9, 1.05), 0.004); Burst(o, t, 0.008, 1200, 7000, 0.35, 0.0003); } return Verb(LP(o, 5000), 1.7, 0.85, 2500, 1.2); }
            case "wings": o = Blank(1.5); { double t = 0; int k = 0; while (t < 1.2) { double g = Math.Exp(-t / 0.7); Burst(o, t, 0.05, 350, 3200, g * U(0.6, 1), 0.004); if (k < 4) Burst(o, t, 0.012, 900, 7000, g * 0.6, 0.0005); t += U(0.085, 0.105); k++; } } return Verb(o, 0.5, 0.2, 2500, 0.3);
            case "curlew":
                {   // rising "cour-lee", then on the second a bubbling run
                    o = Blank(4.2); double t0 = 0; int n = v == 0 ? 3 : 2; for (int k = 0; k < n; k++) { double g = U(0.7, 1), top = U(2050, 2300); a = Whistle(0.62, delegate(double t) { return t < 0.35 ? 1380 + 120 * t : 1420 + (top - 1420) * Smooth(0.35, 0.75, t) - 250 * Smooth(0.8, 1, t); }, delegate(double t) { return Hump(t, 0.12, 0.25); }, 0.12, 0.05); Add(o, a, t0, g * 0.6); t0 += U(0.78, 0.95); }
                    if (v == 1) for (int k = 0; k < 14; k++) { double g = Math.Sin(Math.PI * (k + 1) / 15.0); a = Whistle(0.1, delegate(double t) { return 1650 + 45 * k + 420 * t; }, delegate(double t) { return Hump(t, 0.2, 0.3); }, 0.12, 0.05); Add(o, a, t0 + k * 0.122, g * 0.55); }
                    return Far(o, 150);
                }
            case "oystercatcher": o = Blank(2.6); { double t0 = 0; int n = v == 0 ? 7 : 11; for (int k = 0; k < n; k++) { double g = U(0.6, 1), f = 2900 * U(0.98, 1.03); a = Whistle(0.1, delegate(double t) { return f * (0.86 + 0.16 * Math.Sin(Math.PI * Math.Min(1, t * 1.15))); }, delegate(double t) { return Hump(t, 0.12, 0.4); }, 0.2, 0.05); Add(o, a, t0, g * 0.6); t0 += v == 0 ? U(0.24, 0.32) : U(0.14, 0.22); } } return Far(o, 110);
            case "redshank": o = Blank(2.4); { double t0 = 0; for (int r = 0; r < (v == 0 ? 2 : 3); r++) { double[] fs = { 2650, 2350, 2300 }; for (int k = 0; k < 3; k++) { double f = fs[k] * U(0.99, 1.01), l = k == 0 ? 0.17 : 0.1; a = Whistle(l, delegate(double t) { return f * (1.05 - 0.13 * t); }, delegate(double t) { return Hump(t, 0.1, 0.35); }, 0.15, 0.05); Add(o, a, t0, 0.6); t0 += l + 0.05; } t0 += U(0.2, 0.35); } } return Far(o, 120);

            // ---- roads and traffic
            case "bed_road": loop = true; L = 14; { o = Unit(Fx(Pink(L + 3), BQ.HP(60, 0.7), BQ.PK(850, 0.7, 9), BQ.LP(2600, 0.6))); var g = Drift(L + 3, 1.3, 0.35, 1); Gain(o, g); a = Unit(LP(Pink(L + 3), 160)); Add(o, a, 0, 0.45); return Loop(Verb(o, 0.8, 0.25, 1800, 0), L, false); }
            case "bed_motorway": loop = true; L = 16; { o = Unit(Fx(Pink(L + 3), BQ.HP(50, 0.7), BQ.PK(950, 0.6, 11), BQ.LP(3600, 0.6))); Gain(o, Drift(L + 3, 1.0, 0.65, 1)); a = Unit(LP(Pink(L + 3), 130)); Add(o, a, 0, 0.6); return Loop(Verb(o, 1.0, 0.3, 2200, 0), L, false); }
            case "bed_town_night": loop = true; L = 18; { o = Unit(Fx(Pink(L + 3), BQ.HP(45, 0.7), BQ.LP(330, 0.6))); Gain(o, Drift(L + 3, 3, 0.6, 1)); a = Unit(BP(Pink(L + 3), 700, 0.8)); Gain(a, Drift(L + 3, 3.5, 0, 1)); Add(o, a, 0, 0.18); return Loop(o, L, false); }
            case "car_pass": lufs = -21; return PassBy(v == 2 ? 6.5 : 5.5, new double[] { 13, 16, 11 }[v], 9, new double[] { 62, 78, 55 }[v], 140, v == 2 ? 0.55 : 0.3, 1, 900);
            case "lorry_pass": lufs = -20; o = PassBy(8, 12, 10, 48 + 6 * v, 82, 1.0, 0.9, 700); for (int k = 0; k < 5; k++) Add(o, Pitch(K("impactMetal_medium_00" + (k % 3)), U(0.5, 0.8)), 3.4 + U(0, 1.4), 0.10); return o;
            case "motorbike_far": { double sec = 7; a = Engine(sec, delegate(double t) { double g = t < 2.2 ? 70 + 45 * t : (t < 4.3 ? 95 + 32 * (t - 2.2) : 105 + 20 * (t - 4.3)); return g * (1 + 0.004 * Math.Sin(30 * t)); }, 210, 0.0035, 0.35, 0.02, 1800); Gain(a, delegate(double t) { return Math.Pow(Math.Sin(Math.PI * Clamp(t / sec, 0, 1)), 1.3); }); lufs = -22; return Far(a, 280); }
            case "horn_far": { double f = v == 0 ? 405 : 350; o = Blank(v == 0 ? 0.5 : 0.95); foreach (double m in new double[] { 1, 1.26 }) for (int k = 1; k < 9; k++) for (int i = 0; i < o.Length; i++) o[i] += Math.Sin(TAU * f * m * k * i / SR) / k * (k % 2 == 0 ? 0.6 : 1); if (v == 0) Gain(o, delegate(double t) { return (t < 0.13 || (t > 0.24)) ? 1 : 0; }); Gain(o, delegate(double t) { return Math.Min(1, t / 0.01) * Math.Min(1, (o.Length / (double)SR - t) / 0.02); }); lufs = -23; return Far(LP(o, 4500), 160); }
            case "car_alarm_far": { o = Blank(7); double ph = 0; for (int i = 0; i < o.Length; i++) { double t = i / (double)SR, sw = (t * 2.2) % 1.0; ph += (1500 + 900 * sw) / SR; o[i] = Math.Tanh(2 * Math.Sin(TAU * ph)) * 0.5 * Math.Min(1, Math.Min(t, 7 - t) / 0.02); } lufs = -26; return Far(o, 330); }
            case "siren_far": { o = Blank(9); double ph = 0; for (int i = 0; i < o.Length; i++) { double t = i / (double)SR, x = (t / 4.4) % 1.0; ph += (640 + 800 * (0.5 - 0.5 * Math.Cos(TAU * x))) / SR; o[i] = Math.Tanh(1.8 * Math.Sin(TAU * ph)) * Math.Sin(Math.PI * t / 9); } lufs = -26; return Far(LP(o, 2200), 600); }
            case "bus_brake": o = Blank(1.5); a = Whistle(0.75, delegate(double t) { return 2350 - 260 * t + 25 * Math.Sin(TAU * 11 * t); }, delegate(double t) { return Hump(t, 0.3, 0.3) * 0.35; }, 0.25, 0.2); Add(o, a, 0, v == 0 ? 0.5 : 0.25); Add(o, Hiss(0.7, 1300, 9500, 0.16, 0.006), 0.7, 1); return Verb(o, 0.7, 0.25, 3000, 0.4);
            case "air_brake": o = Blank(1.3); Add(o, Hiss(0.9, 900 + 500 * v, 9000, 0.12 + 0.05 * v, 0.004), 0, 1); Add(o, Hiss(0.25, 2000, 9000, 0.05, 0.003), 0.55 + 0.1 * v, 0.4); return Verb(o, 0.7, 0.25, 3000, 0.3);
            case "bus_doors": o = Blank(2.2); Add(o, Hiss(0.6, 1200, 8000, 0.13, 0.01), 0, 0.8); a = Gain(Unit(BP(Pink(0.8), 500, 0.8)), delegate(double t) { return Hump(t / 0.8, 0.2, 0.2) * 0.12; }); Add(o, a, 0.1, 1); Add(o, Pitch(K("impactSoft_heavy_001"), 0.8), 0.85, 0.7); Add(o, Pips(1450, 0.09, 0.09, 4, 0.1), 1.15, 0.12); return Verb(o, 0.6, 0.2, 3000, 0.3);
            case "bus_pull_away": { o = Engine(6.5, delegate(double t) { return t < 2.6 ? 33 + 25 * t : (t < 2.9 ? 98 - 120 * (t - 2.6) : 62 + 13 * (t - 2.9)); }, 74, 0.009, 0.3, 0.12, 1300); Gain(o, delegate(double t) { return Math.Min(1, t / 0.3) * Math.Pow(Clamp((6.5 - t) / 5, 0, 1), 1.2); }); lufs = -21; return Far(o, 60); }
            case "bed_bus_idle": loop = true; L = 5; { double r = Fit(32.4, L); o = Engine(L + 1, delegate(double t) { return r; }, 72, 0.010, 0.3, 0.2, 1500); return Loop(o, L, false); }
            case "bike_pass": o = Blank(3.4); { double t = 0; while (t < 3.2) { double g = Math.Pow(Math.Sin(Math.PI * t / 3.4), 2); Modal(o, t, new[] { 3900.0, 6200, 9100 }, new[] { 0.012, 0.009, 0.006 }, new[] { 1, 0.7, 0.4 }, 0.3 * g, 0.02); t += 0.034; } a = Gain(Unit(Fx(Pink(3.4), BQ.HP(500, 0.7), BQ.LP(4000, 0.7))), delegate(double x) { return Math.Pow(Math.Sin(Math.PI * x / 3.4), 3) * 0.05; }); Add(o, a, 0, 1); lufs = -26; return o; }
            case "bike_bell": o = Blank(1.6); foreach (double t in new double[] { 0, 0.055, 0.32, 0.375 }) Modal(o, t, new[] { 2480.0, 2494, 5120, 8300 }, new[] { 1.0, 0.9, 0.5, 0.25 }, new[] { 1, 0.6, 0.5, 0.25 }, 0.4, 0.001); lufs = -23; return Verb(o, 0.5, 0.15, 4000, 0.2);
            case "crossing": // a puffin crossing's pips: quick, even, for about four seconds
                o = Blank(4.2); { a = Blank(4.2); for (int i = 0; i < a.Length; i++) { double t = i / (double)SR, ph = (t * 7.7) % 1.0; if (t < 4.1) a[i] = (Math.Sin(TAU * 1900 * t) + 0.25 * Math.Sin(TAU * 3800 * t)) * (ph < 0.5 ? Math.Min(1, Math.Min(ph, 0.5 - ph) * 40) : 0); } } lufs = -23; return Verb(LP(a, 6000), 0.6, 0.2, 3500, 0.3);

            // ---- shops and streets
            case "shop_bell": o = Blank(1.8); { double f = v == 0 ? 2150 : 1880, t = 0.02; for (int k = 0; k < 5; k++) { Modal(o, t, new[] { f, f * 1.006, f * 2.31, f * 3.9 }, new[] { 0.9, 0.8, 0.5, 0.25 }, new[] { 1, 0.6, 0.5, 0.25 }, 0.45 * Math.Exp(-k * 0.45), 0.002); t += U(0.07, 0.15); } } Add(o, LP(K("doorOpen_1"), 3500), 0, 0.35); lufs = -23; return Verb(o, 0.4, 0.15, 3500, 0.2);
            case "shop_door": o = Blank(1.4); a = K(v == 0 ? "doorClose_1" : "doorClose_4"); Add(o, a, 0, 1); lufs = -22; return Verb(LP(o, 5000), 0.5, 0.2, 2800, 0.3);
            case "shutter": o = Blank(3.4); { double t = 0.05; while (t < 2.9) { Add(o, Clang(0.12, U(420, 900), 0.09, 6, 0.5), t, U(0.4, 1)); t += U(0.026, 0.036); } Add(o, Pitch(K("impactPlate_heavy_001"), 0.7), 2.95, 2.0); } lufs = -21; return Verb(LP(o, 5500), 0.9, 0.35, 2600, 0.6);
            case "trolley": o = Blank(2.6); { double t = 0; while (t < 2.4) { double g = Hump(t / 2.5, 0.2, 0.25); Add(o, Clang(0.16, U(1300, 3600), U(0.04, 0.12), 6, 0.3), t, U(0.1, 0.8) * g); t += U(0.02, 0.09); } a = Gain(Unit(Fx(Pink(2.6), BQ.HP(200, 0.7), BQ.LP(1500, 0.7))), delegate(double x) { return Hump(x / 2.6, 0.2, 0.25) * 0.10; }); Add(o, a, 0, 1); if (v == 1) for (int k = 0; k < 3; k++) Add(o, Pitch(K("impactMetal_light_00" + k), 1.2), 2.3 + 0.05 * k, 0.8); } lufs = -23; return Verb(o, 0.4, 0.15, 3500, 0.2);
            case "wheelie_bin": o = Blank(3.0); { a = Gain(Unit(Fx(Pink(2.4), BQ.HP(80, 0.7), BQ.PK(240, 1.5, 9), BQ.LP(1500, 0.7))), delegate(double x) { return Hump(x / 2.4, 0.1, 0.15) * (0.75 + 0.25 * Math.Sin(TAU * 13 * x)) * 0.25; }); Add(o, a, 0, 1); for (double t = 0.1; t < 2.2; t += U(0.12, 0.3)) Add(o, Pitch(K("impactPlank_medium_00" + R.Next(5)), U(0.6, 0.8)), t, 0.3); Add(o, Pitch(K("impactPlank_medium_002"), 0.55), 2.45, 1.2); } lufs = -22; return Verb(LP(o, 3500), 0.6, 0.25, 2200, 0.3);
            case "skate": o = Blank(3.8); { a = Gain(Unit(Fx(Pink(3.8), BQ.HP(150, 0.7), BQ.PK(700, 0.9, 8), BQ.LP(4000, 0.7))), delegate(double x) { return Hump(x / 3.8, 0.35, 0.4) * 0.16; }); Add(o, a, 0, 1); for (double t = 0.5; t < 3.4; t += 0.42) { Burst(o, t, 0.02, 200, 3000, 0.4, 0.001); Burst(o, t + 0.07, 0.02, 200, 3000, 0.35, 0.001); } } lufs = -24; return Verb(o, 0.6, 0.2, 3000, 0.3);
            case "bed_bass": // our own four-to-the-bar thump behind a closed door
                loop = true; L = 15.0; o = Blank(L + 1); { double beat = 60 / 128.0; int n = (int)Math.Round((L + 1) / beat); double[] line = { 55, 55, 65.4, 55, 49, 49, 41.2, 49 }; for (int k = 0; k < n; k++) { double t = k * beat; Add(o, Whistle(0.28, delegate(double x) { return 48 + 70 * Math.Exp(-x * 14); }, delegate(double x) { return Math.Min(1, x * 30) * Math.Exp(-x * 4) * Math.Min(1, (1 - x) * 8); }, 0, 0), t, 1); double f = line[(k / 4) % 8]; Add(o, Whistle(beat * 0.45, delegate(double x) { return f; }, delegate(double x) { return Hump(x, 0.08, 0.3); }, 0.4, 0), t + beat * 0.5, 0.55); } } return Loop(LP(o, 210), L, true);
            case "ice_cream":
                {   // our own little tune on a chime, not one any van plays
                    double[] n = { 0, 4, 7, 12, 11, 7, 9, 5, 2, 7, 4, 0 }, d = { 1, 1, 1, 2, 1, 1, 2, 1, 1, 1, 1, 3 }; o = Blank(7.5); double t = 0; for (int k = 0; k < n.Length; k++) { double f = 1046.5 * Math.Pow(2, n[k] / 12.0); Modal(o, t, new[] { f, f * 1.003, f * 2.76, f * 5.4 }, new[] { 1.1, 1.0, 0.35, 0.12 }, new[] { 1, 0.5, 0.35, 0.15 }, 0.4, 0); t += d[k] * 0.29; } lufs = -24; return Far(Fx(o, BQ.HP(500, 0.7), BQ.PK(1600, 1, 6)), 230);
                }

            // ---- bells and churches
            case "bell_hour": lufs = -17; return Verb(LP(Bell(233, 7.0, 0.7), 4200), 2.4, 0.5, 2200, 1.5);
            case "bell_parish": lufs = -19; return Verb(LP(Bell(349, 5.0, 0.7), 4500), 2.0, 0.5, 2200, 1.2);
            case "bell_peal": { o = Blank(17); double[] f = { 587.3, 523.3, 493.9, 440, 392, 349.2 }; int[][] rows = { new[] { 0, 1, 2, 3, 4, 5 }, new[] { 0, 1, 2, 3, 4, 5 }, new[] { 1, 0, 3, 2, 5, 4 }, new[] { 1, 3, 0, 5, 2, 4 }, new[] { 3, 1, 5, 0, 4, 2 }, new[] { 3, 5, 1, 4, 0, 2 }, new[] { 0, 1, 2, 3, 4, 5 } }; var b = new double[6][]; for (int k = 0; k < 6; k++) b[k] = Bell(f[k], 3.2, 0.7); double t = 0; for (int r = 0; r < rows.Length; r++) { foreach (int k in rows[r]) { Add(o, b[k], t + U(-0.012, 0.012) + 0.02, 0.5); t += 0.29; } if (r % 2 == 1) t += 0.29; } lufs = -20; return Far(o, 300); }
            case "school_bell": o = Blank(3.2); { double t = 0; while (t < 2.7) { Modal(o, t, new[] { 1340.0, 2210, 3480, 5100 }, new[] { 0.5, 0.35, 0.2, 0.12 }, new[] { 1, 0.8, 0.5, 0.3 }, 0.12, 0.002); t += 0.041; } } lufs = -23; return Far(o, 150);
            case "bed_flag": loop = true; L = 10; o = Blank(L + 2); { var g = Drift(L + 2, 0.9, 0.05, 1); for (double t = 0; t < L + 1.8; t += U(0.09, 0.19)) { double x = g(t); Burst(o, t, U(0.05, 0.12), 180, U(1500, 4200), x * U(0.4, 1), 0.004); } a = Unit(Gusty(L + 2, 100, 800, 0.6, 1)); Unit(o); Add(o, a, 0, 0.35); } return Loop(o, L, false);

            // ---- houses, gardens, farms
            case "bed_mower": loop = true; L = 8; { double r = Fit(24.5, L); o = Engine(L + 1.5, delegate(double t) { return r * (1 + 0.012 * Math.Sin(TAU * t * 2 / L)); }, 165, 0.007, 0.5, 0.15, 2300); a = Unit(BP(Pink(L + 1.5), 1100, 0.8)); Unit(o); Add(o, a, 0, 0.35); return Loop(Verb(LP(o, 2600), 1.0, 0.4, 1800, 0), L, false); }
            case "bed_strimmer": loop = true; L = 8; { var d = Drift(L + 1.5, 0.7, 0.72, 1); o = Engine(L + 1.5, delegate(double t) { return 105 * d(t); }, 420, 0.0022, 0.5, 0.05, 3200); return Loop(Verb(LP(o, 3000), 1.0, 0.4, 1800, 0), L, false); }
            case "bed_tractor": loop = true; L = 7; { double r = Fit(41, L); o = Engine(L + 1.5, delegate(double t) { return r; }, 88, 0.009, 0.32, 0.3, 1500); return Loop(Verb(o, 1.0, 0.3, 1200, 0), L, false); }
            case "gate": o = Blank(2.0); if (v == 0) { Add(o, Pitch(K("creak2"), 1.05), 0, 0.8); Add(o, K("metalLatch"), 0.95, 0.9); } else { Add(o, Pitch(K("creak1"), 1.25), 0, 0.7); Add(o, K("impactWood_medium_001"), 0.9, 0.8); Add(o, K("metalClick"), 0.96, 0.6); } lufs = -24; return Verb(o, 0.4, 0.15, 3000, 0.3);
            case "house_door": o = Blank(1.4); Add(o, Pitch(K(v == 0 ? "doorClose_2" : "doorClose_3"), 0.92), 0, 1); Add(o, K("metalLatch"), 0.35, 0.3); lufs = -23; return Verb(LP(o, 3800), 0.5, 0.25, 2500, 0.3);
            case "car_door_far": o = Blank(1.0); Add(o, Pitch(K("impactMetal_heavy_000"), 0.7), 0, 0.5); Add(o, Pitch(K("impactSoft_heavy_002"), 0.75), 0, 1); if (v == 1) { Add(o, Pips(1750, 0.06, 0.08, 2, 0.2), 0.6, 0.2); } lufs = -23; return Far(o, 60);
            case "football": o = Blank(2.8); { double t = 0; int n = v == 0 ? 3 : 4; for (int k = 0; k < n; k++) { double g = U(0.6, 1); Add(o, Pitch(K("impactPunch_medium_00" + k), 0.8), t, g * 0.6); Modal(o, t, new[] { 118.0, 235, 610 }, new[] { 0.16, 0.1, 0.05 }, new[] { 1, 0.5, 0.2 }, g, 0.02); t += U(0.45, 0.8); } } lufs = -23; return Far(o, 50);
            case "shears": o = Blank(2.4); { double t = 0; while (t < 2.1) { Add(o, Pitch(K("knifeSlice" + (R.NextDouble() < 0.5 ? "" : "2")), U(1.3, 1.6)), t, 0.5); Add(o, K("metalClick"), t + 0.1, 0.25); t += U(0.3, 0.42); } } lufs = -26; return Far(o, 30);
            case "wind_chime": o = Blank(4.0); { double[] f = { 1174.7, 1318.5, 1568, 1760, 2093 }; double t = 0.05; for (int k = 0; k < 7; k++) { double q = f[R.Next(5)]; Modal(o, t, new[] { q, q * 2.756, q * 5.404 }, new[] { 2.4, 0.9, 0.3 }, new[] { 1, 0.35, 0.12 }, U(0.1, 0.4), 0.001); t += U(0.06, 0.6); } } lufs = -27; return Far(o, 30);
            case "farm_gate": o = Blank(2.4); Add(o, Clang(1.6, 310, 1.1, 8, 0.4), 0.02, 0.8); Add(o, Clang(1.2, 330, 0.8, 8, 0.3), 0.27, 0.5); Add(o, Clang(0.8, 350, 0.6, 8, 0.2), 0.45, 0.25); lufs = -23; return Far(o, 90);
            case "plane_high": { o = Unit(Fx(Pink(18), BQ.HP(50, 0.7), BQ.LP(380, 0.6))); var g = Drift(18, 0.8, 0.7, 1); Gain(o, delegate(double t) { return Math.Pow(Math.Sin(Math.PI * t / 18), 1.6) * g(t); }); lufs = -26; return o; }
            case "plane_light": { double sec = 14; o = Engine(sec, delegate(double t) { return 82 * (1.03 - 0.06 * Smooth(3, 11, t)); }, 190, 0.004, 0.25, 0.0, 1300); Gain(o, delegate(double t) { return Math.Pow(Math.Sin(Math.PI * t / sec), 1.5) * (0.85 + 0.15 * Math.Sin(TAU * 0.7 * t)); }); lufs = -25; return Far(o, 260); }

            // ---- industry
            case "bed_fans": loop = true; L = 10; { o = Unit(Fx(Pink(L + 2), BQ.HP(70, 0.7), BQ.PK(320, 1.0, 6), BQ.LP(1800, 0.6))); foreach (double f in new double[] { 49.5, 99, 148.5, 247.5, 396 }) { double ff = Fit(f, L), ph = U(0, 6); for (int i = 0; i < o.Length; i++) o[i] += (0.28 / Math.Sqrt(f / 49.5)) * Math.Sin(TAU * ff * i / SR + ph); } double b = Fit(5.6, L); Gain(o, delegate(double t) { return 0.93 + 0.07 * Math.Sin(TAU * b * t); }); return Loop(o, L, false); }
            case "bed_factory": loop = true; L = 16; { o = Unit(Fx(Pink(L + 3), BQ.HP(50, 0.7), BQ.LP(700, 0.6))); foreach (double f in new double[] { 100, 150, 200, 300 }) { double ff = Fit(f, L); for (int i = 0; i < o.Length; i++) o[i] += 0.16 * Math.Sin(TAU * ff * i / SR + f); } for (double t = 0.3; t < L + 2; t += 1.6) { Burst(o, t, 0.25, 60, 500, 1.6, 0.01); Burst(o, t + 0.8, 0.18, 200, 1500, 0.6, 0.01); } return Loop(Verb(LP(o, 1700), 1.8, 0.7, 1200, 0), L, false); }
            case "bed_far_works": loop = true; L = 18; { o = Unit(Fx(Pink(L + 3), BQ.HP(40, 0.7), BQ.LP(240, 0.7))); foreach (double f in new double[] { 50, 100, 200 }) { double ff = Fit(f, L); for (int i = 0; i < o.Length; i++) o[i] += 0.18 * Math.Sin(TAU * ff * i / SR + f); } Gain(o, Drift(L + 3, 3.5, 0.6, 1)); return Loop(Verb(o, 2.5, 0.6, 500, 0), L, false); }
            case "reverse_beep": lufs = -23; return Far(Pips(1250 + 180 * v, 0.42, 0.46, 6, 0.3), 70);
            case "forklift": { o = Blank(5); double ph = 0; for (int i = 0; i < o.Length; i++) { double t = i / (double)SR, g = Smooth(0, 1.2, t) * Smooth(0, 1.4, 4.8 - t); ph += (180 + 420 * g) / SR; o[i] = (0.5 * Math.Sin(TAU * ph) + 0.25 * Math.Sin(TAU * ph * 2) + 0.1 * Math.Sin(TAU * ph * 5)) * g * 0.25; } foreach (double t in new double[] { 1.6, 1.75, 3.4 }) Add(o, Pitch(K("impactMetal_medium_001"), 0.8), t, 0.6); Add(o, Pips(620, 0.16, 0.1, 2, 0.5), 0.3, 0.35); lufs = -23; return Far(o, 60); }
            case "metal_drop": o = Blank(1.8); { Add(o, Pitch(K("impactPlate_heavy_00" + v), 0.75), 0, 1); Add(o, Clang(1.4, new double[] { 260, 390, 520 }[v], 0.9, 8, 0.2), 0, 0.5); Add(o, Pitch(K("impactPlate_medium_00" + v), 0.85), U(0.16, 0.26), 0.5); } lufs = -21; return Far(o, 75);
            case "pallet": o = Blank(1.2); Add(o, Pitch(K("impactWood_heavy_00" + v), 0.65), 0, 1); Add(o, Pitch(K("impactPlank_medium_00" + v), 0.6), 0.05, 0.8); Add(o, Pitch(K("impactPlank_medium_00" + (v + 2)), 0.7), 0.17, 0.4); lufs = -21; return Far(o, 60);
            case "hammering": o = Blank(3.4); { double t = 0; int n = v == 0 ? 6 : 8; for (int k = 0; k < n; k++) { double g = U(0.6, 1); if (v == 0) Add(o, Clang(0.5, 780, 0.3, 7, 0.4), t, g); else { Add(o, Pitch(K("impactWood_medium_00" + (k % 5)), 1.1), t, g); } t += v == 0 ? U(0.42, 0.52) : U(0.27, 0.34); } } lufs = -23; return Far(o, 110);
            case "grinder": { double sec = v == 0 ? 3.2 : 2.3; o = Blank(sec); double ph = 0; var q = BQ.BP(5200, 1.1); for (int i = 0; i < o.Length; i++) { double t = i / (double)SR, sp = Smooth(0, 0.35, t) * (1 - 0.7 * Smooth(sec - 0.8, sec, t)), cut = Smooth(0.5, 0.6, t) * (1 - Smooth(sec - 0.95, sec - 0.85, t)); ph += (640 * sp * (1 - 0.13 * cut)) / SR; o[i] = (Math.Sin(TAU * ph) + 0.5 * Math.Sin(TAU * 2 * ph) + 0.3 * Math.Sin(TAU * 3 * ph)) * 0.16 * sp + q.P(W()) * (0.12 + 0.9 * cut) * sp * (0.8 + 0.2 * Math.Sin(TAU * 31 * t)); o[i] *= Smooth(0, 0.3, sec - t); } lufs = -24; return Far(o, 110); }
            case "air_wrench": o = Blank(1.7); foreach (double[] seg in new double[][] { new[] { 0.0, 0.5 }, new[] { 0.75, v == 0 ? 0.35 : 0.7 } }) { double t = seg[0]; while (t < seg[0] + seg[1]) { Modal(o, t, new[] { 1150.0, 2300, 3900 }, new[] { 0.03, 0.02, 0.015 }, new[] { 1, 0.7, 0.4 }, 0.4, 0.02); Burst(o, t, 0.012, 800, 9000, 0.6, 0.0005); t += 0.043; } } lufs = -24; return Far(o, 70);
            case "roller_door": o = Blank(5.2); { a = Whistle(4.6, delegate(double t) { return 118; }, delegate(double t) { return Hump(t, 0.05, 0.05) * 0.14; }, 0.7, 0); Add(o, a, 0, 1); for (double t = 0.1; t < 4.5; t += U(0.10, 0.12)) Add(o, Clang(0.15, U(300, 700), 0.1, 6, 0.4), t, U(0.2, 0.6)); Add(o, Pitch(K("impactPlate_heavy_002"), 0.6), 4.65, 1.4); } lufs = -22; return Far(o, 65);

            // ---- railway
            case "train_pass":
                {
                    double sec = 13, v0 = v == 0 ? 24 : 17, near = 14, len = v == 0 ? 160 : 80, mid = sec / 2; o = Blank(sec); a = Unit(Fx(Pink(sec), BQ.HP(60, 0.7), BQ.PK(620, 0.7, 8), BQ.LP(4200, 0.7))); double lp = 0, ph = 0;
                    for (int i = 0; i < o.Length; i++) { double t = i / (double)SR, x = v0 * (t - mid), d = Math.Sqrt(Math.Pow(Math.Max(0, Math.Abs(x) - len / 2), 2) + near * near), g = Math.Pow(near / d, 1.3), fc = Clamp(8000 * Math.Exp(-d / 90), 400, 8000); ph += 520 * (x < 0 ? 1.05 : 0.95) / SR; lp += (1 - Math.Exp(-TAU * fc / SR)) * (a[i] + 0.18 * Math.Sin(TAU * ph) - lp); o[i] = lp * g; }
                    for (double c = 0; c <= len; c += 20) foreach (double w in new double[] { 1.5, 4.1, 15.5, 18.1 }) { double t = mid + (c + w - len / 2) / v0; Burst(o, t, 0.07, 80, 1800, 2.6, 0.002); Burst(o, t, 0.02, 1500, 6000, 0.8, 0.001); }
                    Gain(o, delegate(double t) { return Math.Min(1, Math.Min(t, sec - t) / 1.2); }); lufs = -17; return Verb(o, 0.9, 0.25, 2500, 0.3);
                }
            case "train_far": { double sec = 14; o = Unit(Fx(Pink(sec), BQ.HP(70, 0.7), BQ.PK(300, 0.8, 7), BQ.LP(900, 0.7))); for (double t = 2; t < 12; t += 0.83) { Burst(o, t, 0.07, 90, 900, 2.0, 0.004); Burst(o, t + 0.11, 0.07, 90, 900, 1.8, 0.004); } Gain(o, delegate(double t) { return Math.Pow(Math.Sin(Math.PI * t / sec), 1.8); }); lufs = -24; return Far(o, 500); }
            case "train_horn": { o = Blank(1.7); double t0 = 0; foreach (double f in new double[] { 370, 311 }) { a = Blank(0.62); for (int k = 1; k < 10; k++) for (int i = 0; i < a.Length; i++) a[i] += Math.Sin(TAU * f * k * i / SR + k) / Math.Pow(k, 0.8); Gain(a, delegate(double t) { return Math.Min(1, t / 0.03) * Math.Min(1, (0.62 - t) / 0.05); }); Add(o, a, t0, 0.3); t0 += 0.64; } lufs = -22; return Far(LP(o, 3200), 330); }
            case "station_chime": { double[] f = { 392, 493.9, 587.3 }; o = Blank(3.2); for (int k = 0; k < 3; k++) Modal(o, 0.01 + k * 0.42, new[] { f[k], f[k] * 2, f[k] * 3.01, f[k] * 4.2 }, new[] { 2.2, 1.2, 0.6, 0.3 }, new[] { 1, 0.35, 0.15, 0.08 }, 0.5, 0); lufs = -22; return Verb(Fx(o, BQ.HP(280, 0.7), BQ.LP(3600, 0.7)), 1.6, 0.6, 2400, 1.0); }
            case "train_doors": o = Blank(3.4); Add(o, Pips(1100, 0.12, 0.12, 6, 0.3), 0, 0.35); a = Gain(Unit(Fx(Pink(1.1), BQ.HP(200, 0.7), BQ.LP(2200, 0.7))), delegate(double t) { return Hump(t / 1.1, 0.15, 0.1) * 0.14; }); Add(o, a, 1.5, 1); Add(o, Pitch(K("impactSoft_heavy_003"), 0.75), 2.55, 0.9); Add(o, K("metalLatch"), 2.6, 0.25); lufs = -23; return Verb(o, 1.1, 0.4, 2600, 0.6);
            case "rail_sing": { double sec = 5; o = Blank(sec); foreach (double f in new double[] { 1720, 2630, 3870, 5200 }) { var q = BQ.BP(f, 45); var g = Drift(sec, 0.12, 0.2, 1); a = White(sec); for (int i = 0; i < a.Length; i++) { double t = i / (double)SR; a[i] = q.P(a[i]) * g(t); } Unit(a); Add(o, a, 0, 1 / Math.Sqrt(f / 1720)); } Gain(o, delegate(double t) { return Math.Pow(t / sec, 2) * Math.Min(1, (sec - t) / 0.5); }); lufs = -27; return o; }
            case "bed_train_idle": loop = true; L = 10; { o = Unit(Fx(Pink(L + 2), BQ.HP(120, 0.7), BQ.PK(700, 0.7, 5), BQ.LP(3000, 0.7))); foreach (double f in new double[] { 100, 200, 300, 400, 600 }) { double ff = Fit(f, L); for (int i = 0; i < o.Length; i++) o[i] += 0.14 * Math.Sin(TAU * ff * i / SR + f); } return Loop(o, L, false); }

            // ---- closed places
            case "bed_tunnel": loop = true; L = 14; { o = Unit(Fx(Pink(L + 3), BQ.HP(40, 0.7), BQ.PK(140, 1.2, 8), BQ.LP(600, 0.6))); Gain(o, Drift(L + 3, 2, 0.6, 1)); return Loop(Verb(o, 2.8, 0.7, 700, 0), L, false); }
            case "drip": o = Blank(0.5); { double f = new double[] { 1250, 1650, 980 }[v]; Bubble(o, 0.005, f, 1); Burst(o, 0, 0.006, 1500, 9000, 0.2, 0.0003); Bubble(o, 0.03, f * 1.35, 0.35); } lufs = -27; return Verb(o, 2.6, 1.3, 3000, 2.2);
            case "carpark_squeal": { double len = v == 0 ? 0.8 : 1.2; a = Whistle(len, delegate(double t) { return 940 + 160 * Math.Sin(Math.PI * t) + 14 * Math.Sin(TAU * 9 * t); }, delegate(double t) { return Hump(t, 0.2, 0.3); }, 0.45, 0.6); lufs = -27; return Verb(LP(a, 4000), 2.4, 1.2, 2200, 2.0); }

            // ---- weather
            case "bed_rain_road": loop = true; L = 12; return Loop(Rain(L + 2, 0.25, 900, 11000, 900, 1500, 11000, 1.6), L, false);
            case "bed_rain_roof": loop = true; L = 12; { o = Rain(L + 2, 0.10, 300, 5000, 160, 300, 4500, 2.2); double t = 0; while (t < L + 1.9) { Modal(o, t, new[] { U(210, 420), U(500, 900) }, new[] { 0.05, 0.03 }, new[] { 1, 0.5 }, 0.8 * Math.Pow(R.NextDouble(), 2), 0); t += U(0.005, 0.05); } return Loop(o, L, false); }
            case "bed_rain_water": loop = true; L = 12; { o = Unit(Water(L + 2, 420, 1800, 9000, 1)); a = Unit(Fx(White(L + 2), BQ.HP(1500, 0.6), BQ.LP(11000, 0.6))); Add(o, a, 0, 0.5); return Loop(o, L, false); }
            case "bed_rain_leaves": loop = true; L = 12; return Loop(Rain(L + 2, 0.22, 600, 6500, 420, 500, 5000, 2.0), L, false);
            case "thunder": { double sec = 7 + v; o = Unit(Fx(Pink(sec), BQ.HP(28, 0.7), BQ.LP(170 + 60 * v, 0.6))); var g = Drift(sec, 0.28, 0.1, 1); Gain(o, delegate(double t) { return g(t) * g(t) * Smooth(0, 0.5 + 0.2 * v, t) * Math.Exp(-t / (2.0 + 0.4 * v)); }); lufs = -20; return Verb(o, 3.5, 0.6, 400, 1.5); }
            case "splash_pass": o = Blank(2.4); a = Fx(White(2.4), BQ.HP(500, 0.6), BQ.LP(8000, 0.6)); Gain(a, delegate(double t) { return Smooth(0, 0.35, t) * Math.Exp(-Math.Max(0, t - 0.35) / 0.4); }); Unit(a); Add(o, a, 0, 1); Add(o, Unit(Gain(Water(2.4, 260, 500, 3500, 1), delegate(double t) { return Smooth(0.2, 0.6, t) * Math.Exp(-t / 0.7); })), 0, 0.5); lufs = -23; return o;

            // ---- steps
            case "step_puddle": o = Blank(0.6); Burst(o, 0, 0.16, 350, 6000 + 800 * v, 1.0, 0.006); for (int k = 0; k < 14; k++) Bubble(o, 0.02 + 0.3 * Math.Pow(R.NextDouble(), 1.6), U(450, 2600), 0.5 * U(0.2, 1)); Add(o, LP(K("footstep_concrete_00" + v), 2500), 0, 0.4); lufs = -22; return o;
            case "step_mud": o = Blank(0.5); Add(o, Pitch(LP(K("footstep_grass_00" + v), 2600), 0.7), 0, 0.9); Burst(o, 0.05, 0.14, 150, 1100, 0.8, 0.03); for (int k = 0; k < 6; k++) Bubble(o, 0.12 + U(0, 0.18), U(220, 700), 0.4 * U(0.3, 1)); lufs = -23; return o;
            case "step_metal": o = Blank(0.9); Add(o, Pitch(K("impactPlate_light_00" + v), 0.62), 0, 0.7); Modal(o, 0, new[] { 96.0, 171, 262, 437 }, new[] { 0.5, 0.4, 0.3, 0.2 }, new[] { 1, 0.7, 0.5, 0.25 }, 0.5, 0.03); Add(o, K("footstep_concrete_00" + v), 0, 0.5); lufs = -22; return o;
            case "step_shingle": o = Blank(0.6); Add(o, Pitch(K("footstep0" + v), 1.05), 0, 0.8); for (int k = 0; k < 16; k++) Modal(o, 0.01 + 0.25 * Math.Pow(R.NextDouble(), 1.5), new[] { U(2200, 5200), U(5200, 8000) }, new[] { 0.012, 0.008 }, new[] { 1, 0.5 }, U(0.1, 0.4), 0); lufs = -22; return o;

            // ---- the car
            case "handbrake_on": o = Blank(0.6); for (int k = 0; k < 6; k++) { double t = 0.01 + k * (0.048 + 0.004 * k); Add(o, Pitch(K("metalClick"), 1.25 + 0.03 * k), t, 0.5 + 0.06 * k); Burst(o, t, 0.008, 1500, 9000, 0.3, 0.0003); } lufs = -24; return LP(o, 7000);
            case "handbrake_off": o = Blank(0.45); Add(o, Pitch(K("metalClick"), 0.95), 0, 0.7); Add(o, Pitch(K("impactSoft_medium_001"), 0.9), 0.1, 0.8); Add(o, Pitch(K("metalLatch"), 0.8), 0.09, 0.3); lufs = -25; return LP(o, 5000);
            case "gear_stick": o = Blank(0.35); Add(o, Pitch(K("impactSoft_medium_00" + v), 1.15), 0, 0.8); Add(o, Pitch(K("metalClick"), 0.75), 0.05, 0.35); lufs = -26; return LP(o, 3500);
            case "belt_click": o = Blank(0.9); a = Gain(Unit(Fx(Pink(0.45), BQ.HP(1200, 0.7), BQ.LP(6000, 0.7))), delegate(double t) { return Hump(t / 0.45, 0.2, 0.2) * 0.07; }); Add(o, a, 0, 1); Add(o, Pitch(K("metalClick"), 1.1), 0.55, 0.9); lufs = -26; return o;
            case "bump": o = Blank(0.55); { double f = new double[] { 62, 74, 55 }[v]; Modal(o, 0, new[] { f, f * 2.1, f * 3.7 }, new[] { 0.22, 0.13, 0.08 }, new[] { 1, 0.4, 0.2 }, 1, 0.02); Add(o, Pitch(K("impactSoft_heavy_00" + v), 0.6), 0, 0.8); Burst(o, 0.03, 0.06, 400, 2500, 0.12, 0.004); } lufs = -21; return LP(o, 1800);
            case "joint": o = Blank(0.4); foreach (double t in new double[] { 0, 0.11 + 0.02 * v }) { Modal(o, t, new[] { 88.0, 190 }, new[] { 0.09, 0.06 }, new[] { 1, 0.5 }, 0.9, 0.02); Burst(o, t, 0.03, 150, 1600, 0.35, 0.002); } lufs = -24; return LP(o, 1800);
            case "stone_ping": o = Blank(0.35); Modal(o, 0, new[] { U(900, 1500), U(2100, 3200), U(4200, 6000) }, new[] { 0.09, 0.06, 0.03 }, new[] { 1, 0.7, 0.3 }, 0.8, 0); Burst(o, 0, 0.006, 1000, 9000, 0.5, 0.0003); lufs = -26; return o;
        }
        throw new Exception("no sound called " + name);
    }

    // ------------------------------------------------------------------ levels, checks and files
    /// Loudness as the ear weighs it (BS.1770 curve): whole length for a loop, loudest 0.4 s for the rest.
    static double Loud(double[] s, bool whole)
    {
        var k = Fx(s, BQ.HS(1680, 4), BQ.HP(38, 0.5)); if (whole) return 20 * Math.Log10(Rms(k, 0, k.Length) + 1e-9) - 0.7;
        int w = Math.Min(k.Length, NS(0.4)), st = NS(0.05); double m = 0; for (int i = 0; i + w <= k.Length; i += st) m = Math.Max(m, Rms(k, i, i + w)); return 20 * Math.Log10(m * Math.Sqrt(w / (double)NS(0.4)) + 1e-9) - 0.7;
    }
    public static double[] Bands(double[] s)
    {   // share of the energy in 8 octave bands from 62 Hz to 8 kHz, dB
        var o = new double[8]; double tot = 1e-12; for (int k = 0; k < 8; k++) { var b = Fx(s, BQ.BP(62.5 * Math.Pow(2, k), 1.41)); double e = 0; foreach (var x in b) e += x * x; o[k] = e; tot += e; }
        for (int k = 0; k < 8; k++) o[k] = 10 * Math.Log10(o[k] / tot + 1e-9); return o;
    }
    static double PeakOf(double[] s) { double m = 0; foreach (var v in s) m = Math.Max(m, Math.Abs(v)); return m; }

    public static string[] Names()
    {
        // name:variants
        return ("bed_crowd bed_crowd_few bed_crowd_hall bed_stadium stadium_roar:2 whistle_ref:2 bed_water_wall bed_shore bed_rigging bed_boat bed_stream ship_horn:2 buoy_bell:2 halyard:3 mooring_creak:2 chain dock_clang:2 " +
            "bed_reeds bed_leaves bed_wind_hill bed_wind_bridge bed_crickets owl:2 wood_pigeon:2 collared_dove:2 cuckoo great_tit:2 chiffchaff:2 woodpecker:2 wings curlew:2 oystercatcher:2 redshank:2 " +
            "bed_road bed_motorway bed_town_night car_pass:3 lorry_pass:2 motorbike_far horn_far:2 car_alarm_far siren_far bus_brake:2 air_brake:2 bus_doors bus_pull_away bed_bus_idle bike_pass bike_bell crossing " +
            "shop_bell:2 shop_door:2 shutter trolley:2 wheelie_bin skate bed_bass ice_cream bell_hour bell_parish bell_peal school_bell bed_flag " +
            "bed_mower bed_strimmer bed_tractor gate:2 house_door:2 car_door_far:2 football:2 shears wind_chime:2 farm_gate plane_high plane_light " +
            "bed_fans bed_factory bed_far_works reverse_beep:2 forklift metal_drop:3 pallet:2 hammering:2 grinder:2 air_wrench:2 roller_door " +
            "train_pass:2 train_far train_horn station_chime train_doors rail_sing bed_train_idle bed_tunnel drip:3 carpark_squeal:2 " +
            "bed_rain_road bed_rain_roof bed_rain_water bed_rain_leaves thunder:3 splash_pass step_puddle:4 step_mud:4 step_metal:4 step_shingle:4 " +
            "handbrake_on handbrake_off gear_stick:2 belt_click bump:3 joint:2 stone_ping:3").Split(' ');
    }

    public static string Run(string src, string outDir, string only)
    {
        var sb = new StringBuilder(); sb.Append("file\tseconds\tloop\tloudness\tpeak_db\tseam_step\tstep_99\tseam_rms_db\tb62\tb125\tb250\tb500\tb1k\tb2k\tb4k\tb8k\n");
        foreach (var spec in Names())
        {
            var p = spec.Split(':'); int n = p.Length > 1 ? int.Parse(p[1]) : 1; if (only != "" && ("," + only + ",").IndexOf("," + p[0] + ",") < 0) continue;
            for (int v = 0; v < n; v++)
            {
                var me = new PlaceSounds(); me.srcDir = src; int h = 17; foreach (char c in p[0]) h = h * 31 + c; me.R = new Random((h & 0x7fffff) + v * 7919);
                bool loop; double lufs; var s = me.Make(p[0], v, out loop, out lufs); if (loop) lufs = -24;
                if (!loop)
                {   // drop the silent end, then fades of 1 ms in and 25 ms out
                    double pk = PeakOf(s); int e = s.Length; while (e > 200 && Math.Abs(s[e - 1]) < pk * 0.0015) e--; Array.Resize(ref s, e); s = HP(s, 25);
                    int fi = NS(0.001), fo = Math.Min(NS(0.025), e / 4); for (int i = 0; i < fi; i++) s[i] *= i / (double)fi; for (int i = 0; i < fo; i++) s[e - 1 - i] *= i / (double)fo;
                }
                else
                {   // take off the average only: a filter would spoil the join
                    double m = 0; foreach (var x in s) m += x; m /= s.Length; for (int i = 0; i < s.Length; i++) s[i] -= m;
                }
                double g = Math.Pow(10, (lufs - Loud(s, loop)) / 20), top = 0.84; if (PeakOf(s) * g > top) g = top / PeakOf(s); Mul(s, g);
                string file = "pl_" + p[0] + (n > 1 ? "_" + v : ""); WriteWav(Path.Combine(outDir, file + ".wav"), s); sb.Append(Line(file, s, loop));
            }
        }
        return sb.ToString();
    }
    public static string Line(string file, double[] s, bool loop)
    {
        var st = new double[s.Length - 1]; for (int i = 0; i < st.Length; i++) st[i] = Math.Abs(s[i + 1] - s[i]); Array.Sort(st); double seam = Math.Abs(s[0] - s[s.Length - 1]);
        int w = NS(0.05); double near = 0; if (loop) { double a = Rms(s, s.Length - w, s.Length), b = Rms(s, 0, w); near = 20 * Math.Log10((b + 1e-9) / (a + 1e-9)); }
        var bd = Bands(s); var c = System.Globalization.CultureInfo.InvariantCulture; var o = file + "\t" + (s.Length / (double)SR).ToString("0.00", c) + "\t" + (loop ? 1 : 0) + "\t" + Loud(s, loop).ToString("0.0", c) + "\t" + (20 * Math.Log10(PeakOf(s) + 1e-9)).ToString("0.0", c) + "\t" + seam.ToString("0.0000", c) + "\t" + st[(int)(st.Length * 0.99)].ToString("0.0000", c) + "\t" + near.ToString("0.0", c);
        foreach (var x in bd) o += "\t" + x.ToString("0", c); return o + "\n";
    }
    static void WriteWav(string path, double[] s)
    {
        using (var f = new BinaryWriter(File.Create(path)))
        {
            f.Write(Encoding.ASCII.GetBytes("RIFF")); f.Write(36 + s.Length * 2); f.Write(Encoding.ASCII.GetBytes("WAVEfmt ")); f.Write(16); f.Write((short)1); f.Write((short)1); f.Write(SR); f.Write(SR * 2); f.Write((short)2); f.Write((short)16); f.Write(Encoding.ASCII.GetBytes("data")); f.Write(s.Length * 2);
            var r = new Random(3); foreach (var v in s) f.Write((short)Math.Round(Clamp(v * 32767 + r.NextDouble() - 0.5, -32767, 32767)));
        }
    }
    /// The same numbers for raw 32 kHz mono files (the finished .ogg read back, or a real recording to compare with).
    public static string Check(string dir, string[] loops)
    {
        var sb = new StringBuilder(); var L = new HashSet<string>(loops);
        foreach (var f in Directory.GetFiles(dir, "*.f32")) { var b = File.ReadAllBytes(f); if (b.Length < 4000) continue; var s = new double[b.Length / 4]; for (int i = 0; i < s.Length; i++) s[i] = BitConverter.ToSingle(b, i * 4); var n = Path.GetFileNameWithoutExtension(f); sb.Append(Line(n, s, L.Contains(n))); }
        return sb.ToString();
    }
}
