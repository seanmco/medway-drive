extends Node3D
## One engine voice (2.0.0, owner request 7): three pre-synthesised loops of the car style's engine profile
## (AudioSynth.PROFILES, at that profile's three rpms), crossfaded by equal power in rpm and each pitched by
## rpm / loop rpm. A small gearbox model turns road speed, top speed and throttle into rpm with gear changes, so
## the note climbs through each gear and drops at the shift. Load (throttle) sets loudness.
## Only the one or two loops with weight play; the rest are stopped, so it costs at most two mixer voices.
## Built once; update() allocates nothing.

const Synth = preload("res://scripts/audio/synth.gd")

## Share of top speed at the top of each gear (5 speeds).
const GEAR_TOP := [0.24, 0.41, 0.59, 0.79, 1.0]
const UPSHIFT := 0.9          # share of redline that shifts up
const DOWNSHIFT := 0.38       # share of redline that shifts down
const SHIFT_T := 0.2          # seconds the throttle is cut for a gear change

signal gear_changed(gear: int)

var pname := "petrol"
var profile: Dictionary = {}
var rpm := 900.0
var engine_load := 0.0
var gear := 0
var running := true
var volume_db := 0.0          # overall trim
var players: Array[AudioStreamPlayer3D] = []
var loop_rpm := PackedFloat32Array([900.0, 2800.0, 5600.0])
var weights := PackedFloat32Array([1.0, 0.0, 0.0])
var _shift_t := 0.0
var _idle := 850.0
var _red := 6500.0


## streams: the three loops (AudioManager.engine_streams(profile)); bus: "SFX".
func setup(profile_name: String, streams: Array, bus: String, unit_size := 8.0) -> void:
	name = "EngineSound"
	for i in 3:
		var p := AudioStreamPlayer3D.new()
		p.bus = bus
		p.unit_size = unit_size
		p.max_distance = 220.0
		p.attenuation_filter_cutoff_hz = 6000.0
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		add_child(p)
		players.append(p)
	set_profile(profile_name, streams)


func set_profile(profile_name: String, streams: Array) -> void:
	pname = profile_name if Synth.PROFILES.has(profile_name) else "petrol"
	profile = Synth.PROFILES[pname]
	_idle = float(profile.idle)
	_red = float(profile.red)
	for i in 3:
		loop_rpm[i] = float(profile.rpms[i])
		if i < streams.size() and players[i].stream != streams[i]:
			players[i].stream = streams[i]
	rpm = _idle
	gear = 0


## Gearbox model for a driven car: speed (m/s, signed), the car's top speed, throttle 0..1.
## box: the gear the player has chosen himself (0 = first), or -1.
func drive(speed: float, top_speed: float, throttle: float, dt: float, box := -1) -> void:
	var v := absf(speed)
	var top := maxf(top_speed, 5.0)
	_shift_t = maxf(0.0, _shift_t - dt)
	var g_top: float = top * GEAR_TOP[gear]
	var wheel_rpm := v / g_top * _red
	if box >= 0:
		if mini(box, 4) != gear: _change_gear(mini(box, 4))
	elif gear < 4 and wheel_rpm > _red * UPSHIFT and throttle > 0.05:
		_change_gear(gear + 1)
	elif gear > 0 and wheel_rpm < _red * DOWNSHIFT:
		_change_gear(gear - 1)
	g_top = top * GEAR_TOP[gear]
	wheel_rpm = v / g_top * _red
	var thr := 0.0 if _shift_t > 0.0 else clampf(throttle, 0.0, 1.0)
	# below about 3 m/s the clutch slips: the engine revs with the throttle
	var free_rpm := _idle + thr * (_red * 0.55 - _idle)
	var slip := clampf(1.0 - v / 3.0, 0.0, 1.0) if gear == 0 else 0.0
	var target := maxf(_idle, lerpf(wheel_rpm, maxf(wheel_rpm, free_rpm), slip))
	target = minf(target, _red)
	var rate := 10.0 if target > rpm else 7.0
	rpm += (target - rpm) * minf(1.0, dt * rate)
	engine_load += (thr - engine_load) * minf(1.0, dt * 8.0)
	apply()


## Stateless rpm for a vehicle at speed v (traffic, boats): the gear it would be in, no history.
static func rpm_for_speed(p: Dictionary, v: float, top_speed: float, throttle := 0.5) -> float:
	var top := maxf(top_speed, 5.0)
	var red: float = p.red
	var idle: float = p.idle
	var g := 0
	while g < 4 and v > top * float(GEAR_TOP[g]) * 0.8:
		g += 1
	var r := absf(v) / (top * float(GEAR_TOP[g])) * red
	if g == 0 and v < 3.0:
		r = maxf(r, idle + throttle * (red * 0.35 - idle) * (1.0 - v / 3.0))
	return clampf(r, idle, red)


## Set rpm and engine_load directly (boat, tests) and apply.
func set_rpm(r: float, l: float) -> void:
	rpm = clampf(r, _idle * 0.8, _red * 1.05)
	engine_load = clampf(l, 0.0, 1.0)
	apply()


func set_running(on: bool) -> void:
	if on == running:
		return
	running = on
	if not on:
		for p in players:
			p.stop()
		rpm = _idle
		gear = 0


func _change_gear(g: int) -> void:
	if g > gear:
		_shift_t = SHIFT_T
	gear = g
	gear_changed.emit(g)


## Crossfade weights and pitches from rpm (equal power between neighbouring loops).
func apply() -> void:
	var w0 := 0.0
	var w1 := 0.0
	var w2 := 0.0
	if rpm <= loop_rpm[0]:
		w0 = 1.0
	elif rpm < loop_rpm[1]:
		var t := (rpm - loop_rpm[0]) / (loop_rpm[1] - loop_rpm[0])
		w0 = cos(t * PI * 0.5)
		w1 = sin(t * PI * 0.5)
	elif rpm < loop_rpm[2]:
		var t := (rpm - loop_rpm[1]) / (loop_rpm[2] - loop_rpm[1])
		w1 = cos(t * PI * 0.5)
		w2 = sin(t * PI * 0.5)
	else:
		w2 = 1.0
	weights[0] = w0
	weights[1] = w1
	weights[2] = w2
	var loud := (0.5 + 0.5 * engine_load) * (0.75 + 0.25 * clampf((rpm - _idle) / (_red - _idle), 0.0, 1.0))
	for i in 3:
		var p := players[i]
		var w := weights[i]
		if not running or w < 0.02 or p.stream == null:
			if p.playing:
				p.stop()
			continue
		p.pitch_scale = clampf(rpm / loop_rpm[i], 0.3, 3.5)
		p.volume_db = linear_to_db(w * loud) + volume_db
		if not p.playing:
			p.play()


## The pitch of the loudest loop (tests, debugging).
func dominant_pitch() -> float:
	var best := 0
	for i in 3:
		if weights[i] > weights[best]:
			best = i
	return players[best].pitch_scale if not players.is_empty() else rpm / loop_rpm[best]


func dominant_loop() -> int:
	var best := 0
	for i in 3:
		if weights[i] > weights[best]:
			best = i
	return best
