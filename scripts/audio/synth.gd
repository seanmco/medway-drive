extends RefCounted
## Procedural sound for Medway Drive (2.0.0, owner request 7): every sound the Kenney CC0 packs do not cover is
## synthesised here from sine waves and filtered noise. Nothing is sampled from any recording.
##
## make(name) returns mono float samples at SR; to_wav() wraps them in an AudioStreamWAV. tools/audio_bake.gd
## runs make() for every name in NAMES once and writes assets/audio/<name>.wav (loops) or .ogg (long beds and
## the radio), so the game only loads files; AudioManager falls back to make() at run time for a missing file.
##
## Loops are made seamless by rendering the loop twice through the same filters (the first pass warms the filter
## state) with every tone and LFO a whole number of cycles long, and noise read from a table of the loop length.

const SR := 22050

## Engine character per profile. cyl: cylinders; two: two-stroke; rpms: the three loop speeds the player
## crossfades between; res: exhaust resonance (Hz); tau: pulse decay (s); noise: combustion roar; clat: diesel
## clatter; uneven: firing-pulse unevenness (V8 burble); lp: brightness (low-pass, Hz); gain: loudness.
const PROFILES := {
	"petrol": {"cyl": 4, "two": false, "idle": 850.0, "red": 6500.0, "rpms": [900.0, 2800.0, 5600.0],
		"res": 150.0, "tau": 0.0045, "noise": 0.35, "clat": 0.0, "uneven": 0.12, "lp": 1800.0, "gain": 0.9},
	"diesel": {"cyl": 4, "two": false, "idle": 750.0, "red": 4400.0, "rpms": [800.0, 2000.0, 3800.0],
		"res": 105.0, "tau": 0.006, "noise": 0.3, "clat": 0.6, "uneven": 0.1, "lp": 2600.0, "gain": 0.95},
	"bus": {"cyl": 6, "two": false, "idle": 600.0, "red": 2500.0, "rpms": [650.0, 1300.0, 2200.0],
		"res": 72.0, "tau": 0.009, "noise": 0.3, "clat": 0.45, "uneven": 0.08, "lp": 1500.0, "gain": 1.0},
	"v8": {"cyl": 8, "two": false, "idle": 750.0, "red": 7000.0, "rpms": [800.0, 3000.0, 6200.0],
		"res": 90.0, "tau": 0.007, "noise": 0.28, "clat": 0.0, "uneven": 0.4, "lp": 1400.0, "gain": 1.0},
	"v12": {"cyl": 12, "two": false, "idle": 1000.0, "red": 8200.0, "rpms": [1100.0, 3800.0, 7400.0],
		"res": 210.0, "tau": 0.003, "noise": 0.25, "clat": 0.0, "uneven": 0.06, "lp": 3200.0, "gain": 0.95},
	"outboard": {"cyl": 3, "two": true, "idle": 900.0, "red": 5800.0, "rpms": [950.0, 3000.0, 5400.0],
		"res": 260.0, "tau": 0.003, "noise": 0.5, "clat": 0.15, "uneven": 0.15, "lp": 3000.0, "gain": 0.85},
}

## Car style (CarModel.STYLES / TRAFFIC_ONLY, boat styles) to engine profile; anything else is "petrol".
const STYLE_PROFILE := {
	"hatch": "petrol", "civic": "petrol", "fiesta": "petrol", "golf": "petrol", "estate": "petrol",
	"suv": "diesel", "van": "diesel", "pickup": "diesel", "smallvan": "diesel", "bus": "bus", "gt": "v8", "wedge": "v12", "launch": "outboard",
	"rib": "outboard", "dinghy": "outboard", "boat": "outboard",
}

## Every synthesised sound. Loops end in a seamless join; the rest are one-shots.
const LOOPS := ["tyre_asphalt", "tyre_gravel", "tyre_grass", "tyre_cobble", "skid_asphalt", "wind", "horn",
	"siren_twotone", "siren_wail", "phone_ring", "amb_traffic", "amb_birds", "amb_gulls", "amb_pub", "amb_marsh",
	"train", "water_slap", "breath", "fx_whistle", "fx_nos", "fx_scrape", "fx_rotor"]
const ONESHOTS := ["indicator_tick", "indicator_tock", "police_radio_0", "police_radio_1", "police_radio_2",
	"police_radio_3", "busted", "text_ping", "sting_pass", "sting_fail", "radio_tune", "gear_change",
	"gun_pistol", "gun_shotgun", "gun_carbine", "fx_blow_off", "fx_purge", "fx_sputter", "fx_overheat", "fx_tyre_burst"]


static func engine_names() -> PackedStringArray:
	var out := PackedStringArray()
	for p in PROFILES:
		for i in 3:
			out.append("engine_%s_%d" % [p, i])
	return out


static func all_names() -> PackedStringArray:
	var out := engine_names()
	for n in LOOPS:
		out.append(n)
	for n in ONESHOTS:
		out.append(n)
	return out


static func profile_for(style: String) -> String:
	return STYLE_PROFILE.get(style, "petrol")


static func is_loop(name: String) -> bool:
	return name.begins_with("engine_") or name.begins_with("radio_station") or LOOPS.has(name)


static func make(name: String) -> PackedFloat32Array:
	if name.begins_with("engine_"):
		var parts := name.split("_")
		return engine(parts[1], int(parts[2]))
	if name.begins_with("police_radio_"):
		return police_radio(int(name.right(1)))
	match name:
		"tyre_asphalt": return noise_bed(0.75, 11, 45.0, 380.0, 3, 0.25, 0.9)
		"tyre_grass": return noise_bed(0.75, 12, 260.0, 1900.0, 7, 0.45, 0.7)
		"tyre_gravel": return gravel(0.9, 13)
		"tyre_cobble": return cobble(0.96, 14)
		"skid_asphalt": return skid(1.0)
		"wind": return noise_bed(4.0, 15, 220.0, 2600.0, 3, 0.5, 0.8)
		"amb_marsh": return noise_bed(12.0, 16, 110.0, 1100.0, 3, 0.75, 0.8)
		"amb_traffic": return traffic_hum(10.0)
		"horn": return horn()
		"indicator_tick": return click(2600.0, 0.012)
		"indicator_tock": return click(1900.0, 0.014)
		"gear_change": return click(140.0, 0.06)
		"siren_twotone": return siren_twotone()
		"siren_wail": return siren_wail()
		"busted": return busted()
		"phone_ring": return phone_ring()
		"text_ping": return text_ping()
		"sting_pass": return sting(true)
		"sting_fail": return sting(false)
		"amb_birds": return birds(12.0)
		"amb_gulls": return gulls(14.0)
		"amb_pub": return pub(10.0)
		"train": return train(4.0)
		"water_slap": return water_slap(4.0)
		"breath": return breath()
		"radio_tune": return radio_tune()
		"gun_pistol": return gunshot(0.35, 900.0, 1.0, 21)
		"gun_shotgun": return gunshot(0.6, 600.0, 1.0, 22)
		"gun_carbine": return gunshot(0.28, 1400.0, 0.85, 23)
		"fx_whistle": return whistle(0.8)
		"fx_nos": return nos_roar(1.2)
		"fx_scrape": return scrape(0.9)
		"fx_rotor": return rotor(1.0)
		"fx_blow_off": return blow_off()
		"fx_purge": return purge()
		"fx_sputter": return sputter()
		"fx_overheat": return overheat()
		"fx_tyre_burst": return tyre_burst()
	push_warning("AudioSynth: unknown sound " + name)
	return PackedFloat32Array([0.0])


# ------------------------------------------------------------------ helpers

static func to_wav(s: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var b := PackedByteArray()
	b.resize(s.size() * 2)
	for i in s.size():
		b.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = false
	w.data = b
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = s.size()
	return w


static func lp_k(fc: float) -> float:
	return 1.0 - exp(-TAU * fc / SR)


static func normalise(s: PackedFloat32Array, peak := 0.8) -> PackedFloat32Array:
	var m := 0.0
	for v in s:
		m = maxf(m, absf(v))
	if m > 0.00001:
		var k := peak / m
		for i in s.size():
			s[i] *= k
	return s


static func noise_table(n: int, seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var t := PackedFloat32Array()
	t.resize(n)
	for i in n:
		t[i] = rng.randf_range(-1.0, 1.0)
	return t


## Seconds to a whole number of samples.
static func ns(sec: float) -> int:
	return maxi(1, int(round(sec * SR)))


## Add a tone to buf: glide f0 -> f1, linear attack/release (s), shape 0 sine, 1 soft square, 2 saw-like,
## 3 bell, 4 organ/keys. Wraps past the end when wrap (loops).
static func add_tone(buf: PackedFloat32Array, start: float, dur: float, f0: float, f1: float, amp: float,
		att := 0.005, rel := 0.05, shape := 0, wrap := false) -> void:
	var n := buf.size()
	var i0 := int(start * SR)
	var cnt := ns(dur)
	var a := maxi(1, ns(att))
	var r := maxi(1, ns(rel))
	var ph := 0.0
	for j in cnt:
		var idx := i0 + j
		if idx >= n:
			if not wrap:
				return
			idx = idx % n
		var f := f0 + (f1 - f0) * float(j) / float(cnt)
		ph += f / SR
		var x := TAU * ph
		var v := 0.0
		match shape:
			0: v = sin(x)
			1: v = tanh(3.0 * sin(x)) * 0.8
			2: v = sin(x) + 0.5 * sin(2.0 * x) + 0.33 * sin(3.0 * x) + 0.25 * sin(4.0 * x)
			3: v = (sin(x) + 0.45 * sin(2.76 * x) * exp(-float(j) / (0.08 * SR))) * exp(-float(j) / (0.45 * SR))
			4: v = sin(x) + 0.35 * sin(2.0 * x) + 0.15 * sin(3.0 * x)
		var e := 1.0
		if j < a:
			e = float(j) / a
		if j > cnt - r:
			e *= float(cnt - j) / r
		buf[idx] += v * e * amp


## Add a band of noise: one-pole low-pass at lo_hz.. high-passed at hp_hz, exponential decay (s, 0 = flat).
static func add_noise(buf: PackedFloat32Array, start: float, dur: float, amp: float, lp_hz: float, hp_hz: float,
		decay := 0.0, att := 0.002, seed := 1, wrap := false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var n := buf.size()
	var i0 := int(start * SR)
	var cnt := ns(dur)
	var a := maxi(1, ns(att))
	var kl := lp_k(lp_hz)
	var kh := lp_k(hp_hz)
	var l := 0.0
	var h := 0.0
	for j in cnt:
		var idx := i0 + j
		if idx >= n:
			if not wrap:
				return
			idx = idx % n
		l += kl * (rng.randf_range(-1.0, 1.0) - l)
		h += kh * (l - h)
		var e := minf(1.0, float(j) / a)
		if decay > 0.0:
			e *= exp(-float(j) / (decay * SR))
		else:
			e *= minf(1.0, float(cnt - j) / a)
		buf[idx] += (l - h) * e * amp


static func blank(sec: float) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(ns(sec))
	return s


# ------------------------------------------------------------------ engines

## One engine loop: profile p, loop index 0..2 (PROFILES[p].rpms). Firing pulses ring an exhaust resonance, with
## per-cylinder unevenness, combustion noise and (diesel) clatter. A whole, even number of crank turns long.
static func engine(pname: String, idx: int) -> PackedFloat32Array:
	var p: Dictionary = PROFILES.get(pname, PROFILES.petrol)
	var rpm: float = p.rpms[clampi(idx, 0, 2)]
	var crank := rpm / 60.0
	var k := maxi(2, int(round(crank * 0.5)))
	if k % 2 == 1:
		k += 1
	var n := int(round(k * SR / crank))
	crank = k * float(SR) / n
	var cyl: int = p.cyl
	var fire: float = crank * (float(cyl) if bool(p.two) else cyl / 2.0)
	var nt := noise_table(n, 100 + idx + cyl)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 * cyl + idx
	var amps := PackedFloat32Array()
	for c in cyl:
		amps.append(1.0 - float(p.uneven) * rng.randf())
	var tau: float = p.tau
	var res: float = p.res
	var noise: float = p.noise
	var clat: float = p.clat
	var kl := lp_k(p.lp)
	var out := PackedFloat32Array()
	out.resize(n)
	var l := 0.0
	var l2 := 0.0
	var dc := 0.0
	for pass_i in 2:
		for i in n:
			var t := float(i) / SR
			var fp := t * fire
			var fi := int(fp)
			var tl := (fp - fi) / fire
			var env := exp(-tl / tau)
			var v := amps[fi % cyl] * env * (sin(TAU * res * tl) + 0.45 * sin(TAU * res * 2.07 * tl))
			v += noise * exp(-tl / (tau * 2.5)) * nt[i]
			if clat > 0.0 and tl < 0.0018:
				v += clat * nt[(i * 7) % n] * (1.0 - tl / 0.0018)
			v += 0.3 * sin(TAU * fire * t) + 0.12 * sin(TAU * crank * t)
			l += kl * (v - l)
			l2 += kl * (l - l2)
			dc += 0.003 * (l2 - dc)
			if pass_i == 1:
				out[i] = l2 - dc
	return normalise(out, 0.8 * float(p.gain))


# ------------------------------------------------------------------ noise beds

## Band-passed noise with a slow gust LFO of `gusts` whole cycles over the loop.
static func noise_bed(sec: float, seed: int, hp_hz: float, lp_hz: float, gusts: int, depth: float,
		peak: float) -> PackedFloat32Array:
	var n := ns(sec)
	var nt := noise_table(n, seed)
	var kl := lp_k(lp_hz)
	var kh := lp_k(hp_hz)
	var kl2 := lp_k(lp_hz * 0.5)
	var out := PackedFloat32Array()
	out.resize(n)
	var l := 0.0
	var l2 := 0.0
	var h := 0.0
	for pass_i in 2:
		for i in n:
			l += kl * (nt[i] - l)
			l2 += kl2 * (l - l2)
			h += kh * (l2 - h)
			var ph := float(i) / n
			var g := 1.0 - depth * (0.5 + 0.5 * sin(TAU * gusts * ph) * sin(TAU * (gusts + 1) * ph + 1.3))
			if pass_i == 1:
				out[i] = (l2 - h) * g
	return normalise(out, peak)


static func gravel(sec: float, seed: int) -> PackedFloat32Array:
	var out := noise_bed(sec, seed, 500.0, 3500.0, 2, 0.2, 0.25)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var t := 0.0
	while t < sec:
		add_noise(out, t, 0.03, rng.randf_range(0.3, 0.9), 4500.0, 900.0, 0.008, 0.001, rng.randi(), true)
		t += rng.randf_range(0.012, 0.045)
	return normalise(out, 0.8)


static func cobble(sec: float, seed: int) -> PackedFloat32Array:
	var out := noise_bed(sec, seed, 45.0, 380.0, 3, 0.2, 0.5)
	var t := 0.0
	var i := 0
	while t < sec - 0.001:
		add_tone(out, t, 0.07, 95.0 + 10.0 * (i % 3), 60.0, 0.6, 0.002, 0.06, 0, true)
		add_noise(out, t, 0.04, 0.25, 900.0, 120.0, 0.012, 0.001, 300 + i, true)
		t += sec / 8.0
		i += 1
	return normalise(out, 0.8)


# ------------------------------------------------------------------ fitted parts and police (2.1)

## Sine partials [Hz, loudness] over a loop, each a whole number of cycles so the join is silent.
static func _partials(buf: PackedFloat32Array, list: Array) -> void:
	var n := buf.size()
	for p in list:
		var w := TAU * roundf(float(p[0]) * n / SR) / n
		for i in n:
			buf[i] += float(p[1]) * sin(w * i)


## Turbo whistle at full boost (played slower while it spools): a thin tone, a little beating, and rushing air.
static func whistle(sec: float) -> PackedFloat32Array:
	var out := noise_bed(sec, 111, 2200.0, 7000.0, 2, 0.15, 0.22)
	_partials(out, [[3400.0, 0.3], [3412.5, 0.16], [6800.0, 0.05], [1700.0, 0.05]])
	return normalise(out, 0.5)


## Nitrous flowing: a hard hiss over a low roar.
static func nos_roar(sec: float) -> PackedFloat32Array:
	var out := noise_bed(sec, 112, 1500.0, 8000.0, 5, 0.2, 0.5)
	var low := noise_bed(sec, 113, 60.0, 420.0, 7, 0.35, 0.6)
	for i in out.size():
		out[i] += low[i]
	return normalise(out, 0.8)


## A sill on the road: grating noise with a hard metal ring that catches and lets go.
static func scrape(sec: float) -> PackedFloat32Array:
	var out := noise_bed(sec, 114, 900.0, 6500.0, 6, 0.5, 0.6)
	var ring := blank(sec)
	_partials(ring, [[1130.0, 0.2], [1810.0, 0.18], [2660.0, 0.13], [3920.0, 0.08]])
	var n := out.size()
	for i in n:
		var ph := TAU * float(i) / n
		out[i] += ring[i] * (0.55 + 0.45 * sin(11.0 * ph) * sin(17.0 * ph + 0.7))
	var rng := RandomNumberGenerator.new()
	rng.seed = 115
	var t := 0.0
	while t < sec:
		add_noise(out, t, 0.03, rng.randf_range(0.2, 0.6), 7000.0, 1500.0, 0.008, 0.001, rng.randi(), true)
		t += rng.randf_range(0.03, 0.1)
	return normalise(out, 0.8)


## Helicopter: twelve blade slaps a second over the turbine and the downwash.
static func rotor(sec: float) -> PackedFloat32Array:
	var out := noise_bed(sec, 116, 40.0, 700.0, 12, 0.3, 0.3)
	_partials(out, [[620.0, 0.05], [1240.0, 0.04], [2210.0, 0.02]])
	var slaps := maxi(1, int(round(12.0 * sec)))
	for i in slaps:
		var t := sec * i / slaps
		add_tone(out, t, 0.075, 105.0, 48.0, 0.8 if i % 2 == 0 else 0.7, 0.002, 0.06, 0, true)
		add_noise(out, t, 0.05, 0.4, 1600.0, 150.0, 0.014, 0.001, 700 + i, true)
	return normalise(out, 0.85)


## The valve that dumps the boost when the driver lifts: a burst of air that falls away with a flutter.
static func blow_off() -> PackedFloat32Array:
	var out := blank(0.5)
	add_noise(out, 0.0, 0.48, 1.0, 6500.0, 900.0, 0.11, 0.004, 117)
	add_tone(out, 0.0, 0.22, 2600.0, 900.0, 0.12, 0.004, 0.18, 0)
	for i in out.size():
		var t := float(i) / SR
		out[i] *= 1.0 - 0.35 * minf(1.0, t / 0.1) * (0.5 + 0.5 * sin(TAU * 26.0 * t))
	return normalise(out, 0.75)


static func purge() -> PackedFloat32Array:
	var out := blank(0.75)
	add_noise(out, 0.0, 0.7, 1.0, 9000.0, 2200.0, 0.2, 0.012, 118)
	add_noise(out, 0.0, 0.05, 0.4, 2500.0, 300.0, 0.012, 0.001, 119)
	return normalise(out, 0.7)


## The bottle running out: puffs of gas, each weaker.
static func sputter() -> PackedFloat32Array:
	var out := blank(0.7)
	for i in 5:
		add_noise(out, [0.0, 0.11, 0.2, 0.34, 0.5][i], 0.09, 1.0 - 0.17 * i, 5000.0, 700.0, 0.025, 0.002, 120 + i)
	return normalise(out, 0.6)


## Two soft warning notes: the engine has cut its power.
static func overheat() -> PackedFloat32Array:
	var out := blank(0.8)
	add_tone(out, 0.0, 0.3, 880.0, 880.0, 0.5, 0.003, 0.2, 3)
	add_tone(out, 0.32, 0.45, 698.5, 698.5, 0.5, 0.003, 0.3, 3)
	return normalise(out, 0.6)


## A tyre going: a bang, then the rubber flapping round the rim.
static func tyre_burst() -> PackedFloat32Array:
	var out := blank(0.9)
	add_noise(out, 0.0, 0.3, 1.0, 5000.0, 90.0, 0.05, 0.0005, 126)
	add_tone(out, 0.0, 0.18, 130.0, 45.0, 0.8, 0.0005, 0.15, 0)
	add_noise(out, 0.05, 0.6, 0.35, 6000.0, 1500.0, 0.16, 0.01, 127)
	for i in 5:
		add_noise(out, 0.3 + 0.11 * i, 0.05, 0.4 - 0.05 * i, 900.0, 80.0, 0.015, 0.001, 128 + i)
	return normalise(out, 0.9)


static func traffic_hum(sec: float) -> PackedFloat32Array:
	var out := noise_bed(sec, 31, 30.0, 260.0, 2, 0.35, 0.6)
	# distant engines drifting, each a whole number of cycles
	for f in [57.0, 71.0, 88.0, 113.0]:
		var cycles: float = round(f * sec)
		add_tone(out, 0.0, sec, cycles / sec, cycles / sec, 0.05, 0.0001, 0.0001, 4, true)
	return normalise(out, 0.7)


static func skid(sec: float) -> PackedFloat32Array:
	var n := ns(sec)
	var out := noise_bed(sec, 41, 700.0, 2600.0, 5, 0.4, 0.3)
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		var f := 1050.0 + 60.0 * sin(TAU * 7.0 * t) + 25.0 * sin(TAU * 13.0 * t)
		ph += f / SR
		var a := 0.55 + 0.25 * sin(TAU * 3.0 * t)
		out[i] += a * (sin(TAU * ph) + 0.3 * sin(TAU * 2.0 * ph))
	# make the tone loop seamlessly: whole number of cycles is not guaranteed by the vibrato; fade 10 ms at the join
	var fade := ns(0.01)
	for i in fade:
		var w := float(i) / fade
		out[i] = out[i] * w + out[n - fade + i] * (1.0 - w)
	out.resize(n - fade)   # the blended head now follows on from the sample before the cut tail
	return normalise(out, 0.7)


# ------------------------------------------------------------------ vehicles and town

static func horn() -> PackedFloat32Array:
	var out := blank(0.2)   # 82 and 102 whole cycles
	add_tone(out, 0.0, 0.2, 410.0, 410.0, 0.5, 0.0001, 0.0001, 1)
	add_tone(out, 0.0, 0.2, 510.0, 510.0, 0.45, 0.0001, 0.0001, 1)
	return normalise(out, 0.75)


static func click(f: float, dur: float) -> PackedFloat32Array:
	var out := blank(dur + 0.02)
	add_tone(out, 0.0, dur, f, f * 0.7, 0.7, 0.0005, dur * 0.8, 0)
	add_noise(out, 0.0, dur, 0.4, 6000.0, 1500.0, dur * 0.3, 0.0005, int(f))
	return normalise(out, 0.7)


## Two-tone siren: 0.6 s high, 0.6 s low, whole cycles each.
static func siren_twotone() -> PackedFloat32Array:
	var out := blank(1.2)
	add_tone(out, 0.0, 0.6, 925.0, 925.0, 0.6, 0.004, 0.004, 1)
	add_tone(out, 0.6, 0.6, 725.0, 725.0, 0.6, 0.004, 0.004, 1)
	return normalise(out, 0.8)


## Wail: a 4 s rise and fall, frequency scaled so the loop holds a whole number of cycles.
static func siren_wail() -> PackedFloat32Array:
	var n := ns(4.0)
	var out := PackedFloat32Array()
	out.resize(n)
	var total := 0.0
	for i in n:
		total += _wail_f(float(i) / n) / SR
	var k: float = round(total) / total
	var ph := 0.0
	for i in n:
		ph += _wail_f(float(i) / n) * k / SR
		out[i] = tanh(2.5 * sin(TAU * ph))
	return normalise(out, 0.8)


static func _wail_f(t: float) -> float:
	return 650.0 + 650.0 * (0.5 - 0.5 * cos(TAU * t))


## Police radio: squelch bleep, a few seconds of band-limited babble (no words, no voices), closing bleep.
static func police_radio(seed: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + seed
	var cnt := rng.randf_range(1.4, 2.4)
	var out := blank(cnt + 0.45)
	add_tone(out, 0.0, 0.07, 1650.0, 1650.0, 0.4, 0.002, 0.01, 0)
	var t := 0.12
	while t < cnt:
		var syl := rng.randf_range(0.06, 0.16)
		add_noise(out, t, syl, rng.randf_range(0.6, 1.0), rng.randf_range(1800.0, 3000.0), 350.0, 0.0, 0.01,
				rng.randi())
		add_tone(out, t, syl, rng.randf_range(160.0, 240.0), rng.randf_range(140.0, 220.0), 0.25, 0.01, 0.03, 1)
		t += syl + rng.randf_range(0.01, 0.09)
		if rng.randf() < 0.12:
			t += 0.2
	add_noise(out, cnt + 0.08, 0.22, 0.45, 5000.0, 700.0, 0.08, 0.001, seed)
	add_tone(out, cnt + 0.06, 0.06, 1250.0, 1250.0, 0.35, 0.002, 0.01, 0)
	# light crackle throughout
	add_noise(out, 0.0, cnt + 0.3, 0.07, 6000.0, 2000.0, 0.0, 0.01, 77 + seed)
	return normalise(out, 0.7)


static func busted() -> PackedFloat32Array:
	var out := blank(1.8)
	for i in 3:
		var t := i * 0.28
		add_tone(out, t, 0.24, [196.0, 185.0, 147.0][i], [196.0, 185.0, 147.0][i] * 0.98, 0.5, 0.01, 0.08, 2)
		add_tone(out, t, 0.24, [233.0, 220.0, 156.0][i], [233.0, 220.0, 156.0][i], 0.35, 0.01, 0.08, 2)
		add_noise(out, t, 0.12, 0.3, 2500.0, 200.0, 0.04, 0.001, 50 + i)
	add_tone(out, 0.84, 0.9, 110.0, 98.0, 0.6, 0.01, 0.5, 2)
	add_tone(out, 0.84, 0.9, 165.0, 147.0, 0.35, 0.01, 0.5, 1)
	return normalise(out, 0.85)


## A British-style double ring (400 + 450 Hz): 0.4 on, 0.2 off, 0.4 on, 2.0 off.
static func phone_ring() -> PackedFloat32Array:
	var out := blank(3.0)
	for st in [0.0, 0.6]:
		add_tone(out, st, 0.4, 400.0, 400.0, 0.45, 0.005, 0.01, 0)
		add_tone(out, st, 0.4, 450.0, 450.0, 0.45, 0.005, 0.01, 0)
	# a little warble like a phone speaker
	for i in out.size():
		out[i] *= 0.8 + 0.2 * sin(TAU * 25.0 * float(i) / SR)
	return normalise(out, 0.7)


static func text_ping() -> PackedFloat32Array:
	var out := blank(0.45)
	add_tone(out, 0.0, 0.18, 1318.5, 1318.5, 0.5, 0.002, 0.15, 3)
	add_tone(out, 0.12, 0.3, 1760.0, 1760.0, 0.5, 0.002, 0.25, 3)
	return normalise(out, 0.7)


## Short original jingles: passed = rising major arpeggio over a bright chord; failed = falling minor line.
static func sting(passed: bool) -> PackedFloat32Array:
	var out := blank(2.2)
	if passed:
		var notes := [523.25, 659.25, 783.99, 1046.5]
		for i in notes.size():
			add_tone(out, i * 0.11, 0.35, notes[i], notes[i], 0.35, 0.005, 0.2, 4)
		for f in [523.25, 659.25, 783.99, 1046.5, 261.63]:
			add_tone(out, 0.46, 1.5, f, f, 0.22, 0.01, 1.1, 4)
		add_noise(out, 0.46, 0.5, 0.12, 9000.0, 5000.0, 0.15, 0.001, 3)
	else:
		var notes := [392.0, 349.23, 311.13, 261.63]
		for i in notes.size():
			add_tone(out, i * 0.22, 0.4, notes[i], notes[i] * 0.995, 0.35, 0.01, 0.25, 2)
		for f in [130.81, 155.56, 196.0]:
			add_tone(out, 0.9, 1.2, f, f * 0.97, 0.25, 0.02, 0.9, 2)
	return normalise(out, 0.8)


static func birds(sec: float) -> PackedFloat32Array:
	var out := blank(sec)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var t := 0.1
	while t < sec:
		var kind := rng.randi() % 3
		var phrase := rng.randi_range(2, 6)
		var base := rng.randf_range(2600.0, 4800.0)
		var amp := rng.randf_range(0.15, 0.45)
		for k in phrase:
			var d := rng.randf_range(0.04, 0.11)
			match kind:
				0: add_tone(out, t, d, base, base * 1.3, amp, 0.004, 0.03, 0, true)
				1: add_tone(out, t, d, base * 1.2, base * 0.8, amp, 0.004, 0.03, 0, true)
				_: add_tone(out, t, d * 0.6, base, base, amp * 0.8, 0.002, 0.02, 0, true)
			t += d + rng.randf_range(0.02, 0.08)
		t += rng.randf_range(0.3, 1.6)
	add_noise(out, 0.0, sec, 0.03, 2500.0, 300.0, 0.0, 0.5, 5, true)   # leaves
	return normalise(out, 0.6)


static func gulls(sec: float) -> PackedFloat32Array:
	var out := noise_bed(sec, 61, 60.0, 500.0, 5, 0.6, 0.2)    # water lapping underneath
	var rng := RandomNumberGenerator.new()
	rng.seed = 606
	var t := 0.4
	while t < sec:
		var calls := rng.randi_range(1, 4)
		var f := rng.randf_range(1100.0, 1600.0)
		var amp := rng.randf_range(0.25, 0.55)
		for k in calls:
			var d := rng.randf_range(0.22, 0.4)
			add_tone(out, t, d, f * 1.15, f * 0.7, amp, 0.02, 0.12, 2, true)
			add_noise(out, t, d, amp * 0.25, 3000.0, 900.0, 0.0, 0.02, rng.randi(), true)
			t += d + rng.randf_range(0.05, 0.15)
		t += rng.randf_range(1.0, 3.5)
	return normalise(out, 0.6)


## Pub chatter: many overlapping "syllables" of formant-shaped noise and glides (no words), laughs, glass clinks.
static func pub(sec: float) -> PackedFloat32Array:
	var out := noise_bed(sec, 71, 150.0, 900.0, 3, 0.3, 0.15)
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
	for v in 7:
		var t := rng.randf_range(0.0, 1.0)
		var pitch := rng.randf_range(100.0, 230.0)
		while t < sec:
			var d := rng.randf_range(0.07, 0.2)
			add_noise(out, t, d, 0.35, rng.randf_range(900.0, 2200.0), 250.0, 0.0, 0.02, rng.randi(), true)
			add_tone(out, t, d, pitch * rng.randf_range(0.9, 1.15), pitch * rng.randf_range(0.85, 1.1), 0.18, 0.02,
					0.04, 1, true)
			t += d + rng.randf_range(0.02, 0.12)
			if rng.randf() < 0.1:
				t += rng.randf_range(0.4, 1.2)
	for k in 3:   # laughs
		var t := rng.randf_range(0.0, sec)
		for j in 5:
			add_tone(out, t + j * 0.13, 0.09, 260.0, 230.0, 0.25, 0.01, 0.04, 1, true)
	for k in 4:   # glasses
		var t := rng.randf_range(0.0, sec)
		add_tone(out, t, 0.4, rng.randf_range(2800.0, 3600.0), 3200.0, 0.12, 0.001, 0.35, 3, true)
	return normalise(out, 0.6)


## A train on a bridge: rumble, motor whine and the wheel clacks of bogie pairs (pitch it with the speed).
static func train(sec: float) -> PackedFloat32Array:
	var out := noise_bed(sec, 81, 35.0, 420.0, 4, 0.3, 0.45)
	var cycles: float = round(310.0 * sec)
	add_tone(out, 0.0, sec, cycles / sec, cycles / sec, 0.06, 0.0001, 0.0001, 0, true)
	var t := 0.0
	var i := 0
	while t < sec - 0.001:
		for off in [0.0, 0.11]:
			add_tone(out, t + off, 0.06, 140.0, 80.0, 0.5, 0.001, 0.05, 0, true)
			add_noise(out, t + off, 0.05, 0.45, 3500.0, 600.0, 0.015, 0.001, 800 + i, true)
		t += sec / 4.0
		i += 1
	return normalise(out, 0.8)


static func water_slap(sec: float) -> PackedFloat32Array:
	var out := noise_bed(sec, 91, 80.0, 900.0, 3, 0.5, 0.25)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var t := 0.05
	while t < sec:
		add_noise(out, t, 0.14, rng.randf_range(0.4, 0.9), 1400.0, 120.0, 0.04, 0.004, rng.randi(), true)
		t += rng.randf_range(0.18, 0.5)
	return normalise(out, 0.7)


static func breath() -> PackedFloat32Array:
	var out := blank(1.4)   # in 0.5 s, out 0.6 s
	add_noise(out, 0.0, 0.5, 0.5, 2200.0, 500.0, 0.0, 0.2, 3)
	add_noise(out, 0.62, 0.6, 0.7, 1500.0, 300.0, 0.0, 0.1, 4)
	return normalise(out, 0.6)


static func radio_tune() -> PackedFloat32Array:
	var out := blank(0.35)
	add_noise(out, 0.0, 0.35, 0.8, 7000.0, 300.0, 0.0, 0.01, 12)
	add_tone(out, 0.0, 0.35, 3000.0, 700.0, 0.15, 0.01, 0.05, 0)
	return normalise(out, 0.6)


static func gunshot(dur: float, body_hz: float, amp: float, seed: int) -> PackedFloat32Array:
	var out := blank(dur + 0.05)
	add_noise(out, 0.0, dur, 1.0 * amp, body_hz * 6.0, 120.0, dur * 0.18, 0.0005, seed)
	add_tone(out, 0.0, dur * 0.6, body_hz * 0.12, 40.0, 0.8 * amp, 0.0005, dur * 0.5, 0)
	add_noise(out, 0.0, dur, 0.25 * amp, 1200.0, 80.0, dur * 0.45, 0.005, seed + 1)   # room tail
	return normalise(out, 0.9)
