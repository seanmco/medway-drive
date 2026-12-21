extends RefCounted
## Original procedural music for the in-car radio (2.0.0, owner request 7). Three invented stations; every loop
## is composed here from a seeded chord progression, drum pattern, bass line and a generated motif, then
## synthesised with AudioSynth's tones and noise. No real songs, artists or station names.
## tools/audio_bake.gd renders each station once to assets/audio/radio_station_<i>.ogg (render() takes
## several seconds per station in GDScript, so the game never renders a station at run time).

const Synth = preload("res://scripts/audio/synth.gd")

const STATIONS := [
	{"name": "Tideline 97.3", "genre": "synth-pop", "bpm": 116.0, "key": 57, "style": 0, "seed": 11,
		"prog": [[0, "m"], [8, "M"], [3, "M"], [10, "M"]]},
	{"name": "Slipway Soul 101.9", "genre": "late-night soul", "bpm": 84.0, "key": 62, "style": 1, "seed": 22,
		"prog": [[0, "maj7"], [9, "m7"], [2, "m7"], [7, "7"]]},
	{"name": "Hulk Beats 88.6", "genre": "two-step garage", "bpm": 132.0, "key": 53, "style": 2, "seed": 33,
		"prog": [[0, "m"], [8, "M"], [10, "M"], [7, "M"]]},
]

const CHORD := {"M": [0, 4, 7], "m": [0, 3, 7], "maj7": [0, 4, 7, 11], "m7": [0, 3, 7, 10], "7": [0, 4, 7, 10]}
const PENTA_MINOR := [0, 3, 5, 7, 10]
const PENTA_MAJOR := [0, 2, 4, 7, 9]
const BARS := 16


static func hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


static func loop_seconds(station: int, bars := BARS) -> float:
	return bars * 4.0 * 60.0 / float(STATIONS[station].bpm)


## Render one station's loop (bars of 4/4). Seamless: everything wraps round the end.
static func render(station: int, bars := BARS) -> PackedFloat32Array:
	var st: Dictionary = STATIONS[station]
	var beat := 60.0 / float(st.bpm)
	var buf := Synth.blank(loop_seconds(station, bars))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(st.seed)
	var style: int = st.style
	var key: int = st.key
	var prog: Array = st.prog
	# a two-bar motif of 8 steps (scale degree or -1 rest), varied in the second half
	var scale: Array = PENTA_MINOR if style != 1 else PENTA_MAJOR
	var motif := PackedInt32Array()
	for i in 8:
		motif.append(-1 if rng.randf() < 0.25 else rng.randi() % scale.size())
	for bar in bars:
		var t0 := bar * 4.0 * beat
		var ch: Array = prog[bar % prog.size()]
		var root: int = key + int(ch[0])
		if root > key + 6:
			root -= 12
		var tones: Array = CHORD[ch[1]]
		_drums(buf, t0, beat, style, bar, rng)
		_bass(buf, t0, beat, style, root)
		_chords(buf, t0, beat, style, root, tones)
		if bar >= 2:
			var vary := bar >= bars / 2
			_lead(buf, t0, beat, style, key, scale, motif, bar, vary)
	for i in buf.size():
		buf[i] = tanh(buf[i] * 0.9)
	return Synth.normalise(buf, 0.8)


static func _drums(buf: PackedFloat32Array, t0: float, beat: float, style: int, bar: int,
		rng: RandomNumberGenerator) -> void:
	var s16 := beat / 4.0
	var kicks: Array
	var snares: Array
	var hats: Array
	match style:
		0:
			kicks = [0, 8, 10] if bar % 2 == 1 else [0, 8]
			snares = [4, 12]
			hats = [0, 2, 4, 6, 8, 10, 12, 14]
		1:
			kicks = [0, 7, 8]
			snares = [4, 12]
			hats = [0, 3, 4, 7, 8, 11, 12, 15]
		_:
			kicks = [0, 7, 10] if bar % 2 == 0 else [0, 6, 10]
			snares = [4, 12]
			hats = [2, 3, 6, 7, 10, 11, 14, 15]
	for k in kicks:
		Synth.add_tone(buf, t0 + k * s16, 0.28, 125.0, 42.0, 0.9 if style != 1 else 0.6, 0.001, 0.22, 0, true)
	for k in snares:
		var amp := 0.5 if style != 1 else 0.3
		Synth.add_noise(buf, t0 + k * s16, 0.2, amp, 5200.0, 450.0, 0.06, 0.001, 1000 + bar * 16 + k, true)
		Synth.add_tone(buf, t0 + k * s16, 0.1, 200.0, 165.0, amp * 0.6, 0.001, 0.08, 0, true)
	for k in hats:
		var swing := s16 * 0.33 if (style == 1 and k % 2 == 1) else 0.0
		Synth.add_noise(buf, t0 + k * s16 + swing, 0.05, 0.16 * rng.randf_range(0.7, 1.0), 9500.0, 6000.0, 0.014,
				0.0005, 2000 + bar * 16 + k, true)


static func _bass(buf: PackedFloat32Array, t0: float, beat: float, style: int, root: int) -> void:
	var f := hz(root - 24)
	match style:
		0:
			for i in 8:
				Synth.add_tone(buf, t0 + i * beat * 0.5, beat * 0.42, f, f, 0.32, 0.003, 0.05, 2, true)
		1:
			var steps := [0, 7, 12, 7]
			for i in 4:
				var g := hz(root - 24 + steps[i])
				Synth.add_tone(buf, t0 + i * beat, beat * 0.9, g, g, 0.4, 0.01, 0.1, 0, true)
		_:
			Synth.add_tone(buf, t0, beat * 1.4, f, f, 0.55, 0.005, 0.1, 0, true)
			Synth.add_tone(buf, t0 + beat * 1.75, beat * 0.6, f, f * 1.06, 0.5, 0.005, 0.1, 0, true)
			Synth.add_tone(buf, t0 + beat * 2.5, beat * 1.3, hz(root - 24 + 7), hz(root - 24 + 7), 0.5, 0.005, 0.1,
					0, true)


static func _chords(buf: PackedFloat32Array, t0: float, beat: float, style: int, root: int, tones: Array) -> void:
	for iv in tones:
		var f := hz(root + int(iv))
		match style:
			0:
				Synth.add_tone(buf, t0, beat * 4.0, f, f, 0.07, 0.25, 0.4, 1, true)
			1:
				Synth.add_tone(buf, t0, beat * 1.4, f, f, 0.12, 0.004, 0.5, 3, true)
				Synth.add_tone(buf, t0 + beat * 2.5, beat * 1.3, f, f, 0.1, 0.004, 0.5, 3, true)
			_:
				for k in [1.5, 3.5]:
					Synth.add_tone(buf, t0 + beat * k, beat * 0.3, f * 2.0, f * 2.0, 0.06, 0.002, 0.08, 2, true)


static func _lead(buf: PackedFloat32Array, t0: float, beat: float, style: int, key: int, scale: Array,
		motif: PackedInt32Array, bar: int, vary: bool) -> void:
	var step := beat * 0.5 if style != 1 else beat
	var half := (bar % 2) * 4
	for i in 4:
		var deg := motif[half + i]
		if deg < 0:
			continue
		if vary and i == 3:
			deg = (deg + 2) % scale.size()
		var octave := 12 if style != 2 else 24
		var f := hz(key + octave + int(scale[deg]))
		var t := t0 + (i * step) + (beat * 2.0 if style != 1 and bar % 4 == 3 else 0.0)
		match style:
			0: Synth.add_tone(buf, t, step * 0.9, f, f, 0.12, 0.004, 0.08, 2, true)
			1: Synth.add_tone(buf, t, step * 0.95, f, f, 0.14, 0.04, 0.2, 0, true)
			_: Synth.add_tone(buf, t, step * 1.5, f, f, 0.14, 0.002, 0.2, 3, true)
