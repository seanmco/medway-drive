extends Node3D
## The engine of the player's car from recordings (2.9.0): the loops of engine_loops.gd, played as in the three test drives the
## owner heard. One voice holds the exhaust and the engine bay (on Low: both baked into one layer, half the loops), one more start, switch-off and thump.
## All loops are started together and never stopped while the engine runs, so they stay in step; which are heard follows
## revs and throttle. (Two voices, one a layer, were tried: the mixer may start them a block apart, and the tone then differs
## from start to start.) Only drive() moves revs: throttle lag, clutch, the cut at a
## gear change, the wander at idle. Idle, redline and gears are the car's own (data/cars).
## Files load on a worker (want()); until they are in, the engine is silent, never late for the wheels.

const Loops = preload("res://scripts/audio/engine_loops.gd")
const Table = preload("res://scripts/audio/engine_table.gd")

signal gear_changed(gear: int)

enum { OFF, START, RUN, STOP }

const BUS := "Engine"
const BASE_RPM := 960.0        # what every loop turns at when pitch is 1
const SILENT := -80.0
const LEVEL_DB := -12.2         # the whole engine against the rest of the game: as loud as the three clips
const CEILING_DB := -0.5       # a soft limit on the engine's own peaks, as the clips had
const TONE_HZ := [22.0, 32.0, 44.0, 63.0, 90.0, 125.0, 175.0, 250.0, 350.0, 500.0, 700.0, 1000.0, 1400.0, 2000.0, 2800.0, 4000.0, 5600.0, 8000.0, 11000.0, 16000.0, 22000.0]
## Inside the car: dB on those bands. The body keeps the bass in and the rest out (shape after the BMW 120d recorded inside).
const CABIN := [3.0, 3.0, 3.0, 3.0, 3.0, 2.0, 0.0, -2.0, -4.0, -6.0, -8.0, -9.0, -10.0, -11.0, -12.0, -13.0, -14.0, -15.0, -16.0, -16.0, -16.0]
const CABIN_A := -3.0          # dB: the exhaust is behind you, the engine in front
const CABIN_B := 3.0
const CABIN_T := 0.2           # s, outside to inside
const EXHAUST_HI := 5.0        # dB over 1 kHz from a straight-through exhaust (car.exhaust_tone 1)
const DEFAULTS := {"up": 0.9, "cut": 0.3, "clutch": 2200.0, "hunt": 0.011, "flare": 1700.0, "crank": 1.0, "blip": false,
	"trim_db": 0.0, "on_db": 0.0, "off_db": -19.0, "idle_db": -15.0, "fade_in": 0.0}
const DOWNSHIFT := 0.38        # share of the redline

var engine_name := ""          # of engine_table.gd; "" = not in use
var loops: Loops = null
var state := OFF
var rpm := 0.0
var engine_load := 0.0
var gear := 0
var volume_db := 0.0           # louder exhaust
var tone := 0.0                # brighter exhaust, 0..1
var inside := false
var idle := 850.0
var red := 6500.0
var tops := PackedFloat32Array([0.24, 0.41, 0.59, 0.79, 1.0])
var weights := PackedFloat32Array()      # as last set, before the loops' own gains (tests)

var _a: AudioStreamPlayer3D
var _ev: AudioStreamPlayer3D
var _pa: AudioStreamPlaybackPolyphonic = null
var _ida := PackedInt64Array()
var _idb := PackedInt64Array()
var _sent_a := PackedFloat32Array()
var _sent_b := PackedFloat32Array()
var _eq: AudioEffectEQ21 = null
var _eq_sent := Vector2(-1.0, -1.0)
var _cabin := 0.0
var _path := ""                # being loaded
var _start_wanted := false
var _run_wanted := false
var _p := {}
var _up := 0.9
var _cut_s := 0.3
var _clutch_rpm := 2200.0
var _hunt_s := 0.011
var _trim_db := 0.0
var _on_db := 0.0
var _off_db := -19.0
var _idle_db := -15.0
var _blip := false
var _t := 0.0                  # s in this state
var _thr := 0.0
var _hunt := 0.0
var _cut := 0.0
var _down := false             # the running gear change is one down
var _since := 9.0              # s since the last gear went in
var _level := 1.0
var _lg := PackedFloat32Array()          # log of the steps
var _wob := Vector2.ZERO       # slow life in the level: from, to
var _wob_t := 0.0
var _pitch_fix := 0.0          # the pitch the rounding was last corrected for
var _ev_fade := -1.0
var _ev_db := 0.0
var _rng := RandomNumberGenerator.new()


func setup(sfx_bus: String) -> void:
	name = "EngineLive"
	_rng.randomize()
	ensure_bus(sfx_bus)
	_eq = AudioServer.get_bus_effect(AudioServer.get_bus_index(BUS), 0) as AudioEffectEQ21
	_a = _voice(BUS)
	_ev = _voice(sfx_bus)


## The engine's own bus, under the effects bus, so that slider still rules it. Made in code: updated games keep their old project file.
static func ensure_bus(sfx_bus: String) -> void:
	if AudioServer.get_bus_index(BUS) != -1:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, sfx_bus)
	AudioServer.add_bus_effect(i, AudioEffectEQ21.new())
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = CEILING_DB
	AudioServer.add_bus_effect(i, lim)


func _voice(bus: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = bus
	p.unit_size = 8.0
	p.max_distance = 220.0
	p.attenuation_filter_cutoff_hz = 20500.0      # off: the tone is the loops' own
	p.panning_strength = 0.4
	add_child(p)
	return p


# ------------------------------------------------------------------ which engine

## Begin to fetch an engine's loops (getting into a car asks as soon as the door opens).
func want(engine: String, low: bool) -> void:
	var f := Table.file(engine, low)
	if f == _path or (loops != null and loops.resource_path == f):
		return
	_path = f
	ResourceLoader.load_threaded_request(f)


## Be this car: an engine of the table, and the car's numbers (VehicleSpec).
func fit(engine: String, spec: Resource, low: bool) -> void:
	idle = float(spec.idle_rpm)
	red = float(spec.redline_rpm)
	tops = spec.gear_tops
	gear = 0
	if engine == engine_name and loops != null and loops.resource_path == Table.file(engine, low):
		return
	silence()
	engine_name = engine
	want(engine, low)
	_take()


## Loops in? Then make ready. Never waits.
func _take() -> bool:
	if _path == "":
		return loops != null and loops.resource_path.begins_with(Table.DIR + engine_name)
	match ResourceLoader.load_threaded_get_status(_path):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		ResourceLoader.THREAD_LOAD_LOADED:
			var got := ResourceLoader.load_threaded_get(_path) as Loops
			_path = ""
			silence()
			loops = got
			_ready_loops()
			return loops != null
	push_error("engine_live.gd: cannot load " + _path)
	_path = ""
	return false


func _ready_loops() -> void:
	_p = DEFAULTS.duplicate()
	_p.merge(loops.params, true)
	_up = _p.up
	_cut_s = _p.cut
	_clutch_rpm = _p.clutch
	_hunt_s = _p.hunt
	_trim_db = _p.trim_db
	_on_db = _p.on_db
	_off_db = _p.off_db
	_idle_db = _p.idle_db
	_blip = _p.blip
	_lg.resize(loops.grid.size())
	for i in _lg.size():
		_lg[i] = log(loops.grid[i])
	weights.resize(loops.a.size())
	_sent_a.resize(loops.a.size())
	_sent_b.resize(loops.b.size())
	_ida.resize(loops.a.size())
	_idb.resize(loops.b.size())
	_eq_sent = Vector2(-1.0, -1.0)
	var s := AudioStreamPolyphonic.new()
	s.polyphony = loops.a.size() + loops.b.size()
	_a.stream = s


# ------------------------------------------------------------------ on and off

## Key turned (starter: the driver has just got in) or engine already running.
func run(starter: bool) -> void:
	if state == RUN or state == START:
		return
	_run_wanted = true
	_start_wanted = starter
	_wake()


func _wake() -> void:
	if not _run_wanted or not _take():
		return
	_run_wanted = false
	_thr = 0.0
	_cut = 0.0
	_since = 9.0
	_hunt = 0.0
	_t = 0.0
	_ev_fade = -1.0
	engine_load = 0.0
	_voices()
	if _start_wanted:
		state = START
		rpm = 230.0
		_event(loops.start, loops.gain_start)
	else:
		state = RUN
		rpm = idle
	_start_wanted = false


## The driver switches off: the last beats run down. drive() is not needed for it, only tick().
func switch_off() -> void:
	_run_wanted = false
	if state != RUN and state != START:
		silence()
		return
	state = STOP
	_t = 0.0
	_event(loops.stop, loops.gain_stop)


## Silent at once (a wreck, an empty tank, out of the game).
func silence() -> void:
	_run_wanted = false
	state = OFF
	if _a == null: return
	_a.stop()
	_ev.stop()
	_pa = null


func voices() -> int:
	return int(_a.playing) + int(_ev.playing)


func _event(s: AudioStreamWAV, gain: float) -> void:
	_ev.stream = s
	_ev_db = linear_to_db(gain) + LEVEL_DB + _trim_db
	_ev.volume_db = _ev_db
	_ev_fade = -1.0
	_ev.play()


## All loops start in one go, with the mixer held for it: from then on they turn together.
func _voices() -> void:
	_a.volume_db = SILENT
	_a.pitch_scale = idle / BASE_RPM
	_a.play()
	_pa = _a.get_stream_playback()
	AudioServer.lock()
	for i in loops.a.size():
		_ida[i] = _pa.play_stream(loops.a[i], 0.0, SILENT)
		_sent_a[i] = 0.0
	for i in loops.b.size():
		_idb[i] = _pa.play_stream(loops.b[i], 0.0, SILENT)
		_sent_b[i] = 0.0
	AudioServer.unlock()
	_pitch_fix = 0.0


# ------------------------------------------------------------------ each frame

## speed m/s (signed), the car's top speed, throttle and brake 0..1; box: the gear the player has chosen, or -1.
func drive(speed: float, top_speed: float, throttle: float, brake: float, dt: float, box := -1) -> void:
	if _run_wanted: _wake()
	if state == STOP or state == OFF or dt <= 0.0:
		return
	_t += dt
	var v := absf(speed)
	_wander(dt)
	if state == START and not _starting(v, throttle, dt):
		_apply(rpm, dt)
		return
	# gears
	var top := maxf(top_speed, 5.0)
	var last := tops.size() - 1
	gear = clampi(gear, 0, last)
	if box >= 0:
		if mini(box, last) != gear: _shift(mini(box, last))
	elif _cut <= 0.0:
		var now := v / (top * tops[gear]) * red
		if gear < last and now > red * _up and throttle > 0.05:
			_shift(gear + 1)
		elif gear > 0 and (now < red * DOWNSHIFT or (brake > 0.6 and v / (top * tops[gear - 1]) < 0.62)):
			_shift(gear - 1)
	if _cut > 0.0:
		_cut = maxf(0.0, _cut - dt)
		if _cut <= 0.0:
			_since = 0.0
			if not _ev.playing: _event(loops.thump, loops.gain_thump)
	else:
		_since += dt
	var wheel := v / (top * tops[gear]) * red
	var shifting := _cut > 0.0
	var pedal := clampf(throttle, 0.0, 1.0)
	if shifting: pedal = 0.5 if _blip and _down else 0.0
	_thr += clampf(pedal - _thr, -dt / 0.07, dt / 0.10)
	var free := throttle < 0.05 and ((brake > 0.05 and v < 4.0) or rpm < idle * 1.25 or v < 0.3)
	var to := 0.0
	var rate := 5.0
	if free:
		to = idle * (1.0 + _hunt)
	elif shifting:
		to = maxf(wheel, idle * 0.95)
		rate = 3.25 / _cut_s
	elif gear == 0 and wheel < _clutch_rpm:
		to = maxf(idle + (_clutch_rpm - idle) * minf(1.0, _thr * 1.15), wheel)
		rate = 7.0
	else:
		to = maxf(wheel, idle * 0.93)
		rate = 26.0
	rpm = minf(rpm + (to - rpm) * (1.0 - exp(-rate * dt)), red * 1.02)
	engine_load += (_thr - engine_load) * (1.0 - exp(-dt / (0.08 if _thr > engine_load else 0.11)))
	_level = 1.0
	# the driveline takes up the slack: a short shiver in the revs
	var r := rpm * (1.0 + 0.012 * exp(-_since * 7.0) * sin(_since * TAU * 5.5)) if _since < 0.8 else rpm * (1.0 + 0.25 * _hunt)
	_apply(r, dt)


func _shift(g: int) -> void:
	_down = g < gear
	_cut = _cut_s * (1.1 if _down else 1.0)
	gear = g
	gear_changed.emit(g)


## Starter, catch, settling. True once it is over: at once when the driver wants to go.
func _starting(v: float, throttle: float, dt: float) -> bool:
	var u: float = _t - float(_p.crank)
	if throttle > 0.05 or v > 2.0:
		state = RUN
		rpm = maxf(rpm, idle)
		if u < 0.3: _ev_fade = 0.12
		return true
	if u < 0.0:
		rpm = 230.0
	else:
		var to: float = float(_p.flare) if u < 0.3 else idle * (1.0 + _hunt) * 1.08
		rpm += (to - rpm) * (1.0 - exp(-(14.0 if u < 0.3 else 3.2) * dt))
	var l := 0.55 if u >= 0.0 and u < 0.28 else 0.0
	engine_load += (l - engine_load) * (1.0 - exp(-dt / (0.08 if l > engine_load else 0.11)))
	var fade := float(_p.fade_in)
	_level = 0.0 if u < 0.0 else (1.0 if fade <= 0.0 else clampf(u / fade, 0.0, 1.0))
	if u > 1.1:
		state = RUN
	return false


## For when drive() is not called: the run-down after switching off, and the event's fade.
func tick(dt: float) -> void:
	if _ev_fade >= 0.0:
		_ev_fade -= dt
		_ev.volume_db = _ev_db + lerpf(-40.0, 0.0, maxf(_ev_fade, 0.0) / 0.12)
		if _ev_fade < 0.0: _ev.stop()
	if state != STOP:
		return
	_t += dt
	if _t > 0.62:
		state = OFF
		_a.stop()
		_pa = null
		return
	if _t > 0.05: rpm = maxf(0.0, rpm - maxf(rpm, idle) / maxf(0.67 - _t, 0.05) * dt)
	engine_load *= exp(-dt / 0.11)
	_level = pow(clampf(1.0 - _t / 0.6, 0.0, 1.0), 0.8)
	_apply(rpm, dt)


func _wander(dt: float) -> void:
	var d := minf(dt, 0.05)
	_hunt += -_hunt * 1.6 * d + _hunt_s * sqrt(3.2 * d) * _rng.randfn()


## Revs and load to pitch and loudness of the loops.
func _apply(r: float, dt: float) -> void:
	if _pa == null:
		return
	r = maxf(r, 60.0)
	var pitch := r / BASE_RPM
	if absf(pitch - _pitch_fix) > 0.08 * _pitch_fix: _fix_rounding(pitch)
	_a.pitch_scale = pitch
	# which two steps, and how much of each
	var n := _lg.size()
	var lr := log(maxf(r, 100.0))
	var k := 0
	while k < n - 2 and lr > _lg[k + 1]: k += 1
	var f := clampf((lr - _lg[k]) / (_lg[k + 1] - _lg[k]), 0.0, 1.0)
	var on := clampf(engine_load / 0.75, 0.0, 1.0)
	on = on * on * (3.0 - 2.0 * on)
	var u := clampf((r - idle) / (red - idle), 0.0, 1.0)
	var at_idle := clampf(1.0 - (r - idle * 1.05) / (idle * 0.55), 0.0, 1.0) * clampf(1.0 - engine_load / 0.25, 0.0, 1.0)
	var g_on := sqrt(on * (1.0 - at_idle)) * db_to_linear(_on_db - 6.5 + 6.5 * pow(u, 0.7))
	var g_off := sqrt((1.0 - on) * (1.0 - at_idle)) * db_to_linear(_off_db + 8.5 * pow(u, 0.8))
	var w0 := sin((1.0 - f) * PI * 0.5)
	var w1 := sin(f * PI * 0.5)
	weights.fill(0.0)
	weights[0] = sqrt(at_idle) * db_to_linear(_idle_db)
	weights[1 + k] = w0 * g_on
	weights[2 + k] = w1 * g_on
	weights[1 + n + k] = w0 * g_off
	weights[2 + n + k] = w1 * g_off
	_cabin = move_toward(_cabin, 1.0 if inside else 0.0, dt / CABIN_T)
	var two := not loops.b.is_empty()
	var la := db_to_linear(CABIN_A * _cabin) if two else 1.0
	var lb := db_to_linear(CABIN_B * _cabin)
	for i in weights.size():
		var w := weights[i] if weights[i] > 1e-4 else 0.0
		if absf(w * la - _sent_a[i]) > 0.004 * _sent_a[i]:
			_sent_a[i] = w * la
			_pa.set_stream_volume(_ida[i], linear_to_db(w * la * loops.gain_a[i]) if w > 0.0 else SILENT)
		if two and absf(w * lb - _sent_b[i]) > 0.004 * _sent_b[i]:
			_sent_b[i] = w * lb
			_pa.set_stream_volume(_idb[i], linear_to_db(w * lb * loops.gain_b[i]) if w > 0.0 else SILENT)
	# slow life in the level, outside or inside, louder exhaust
	_wob_t -= dt
	if _wob_t <= 0.0:
		_wob_t += 0.11
		if _wob_t < 0.0: _wob_t = 0.11
		_wob = Vector2(_wob.y, _rng.randfn() * 0.35)
	var db := LEVEL_DB + _trim_db + volume_db + lerpf(_wob.y, _wob.x, _wob_t / 0.11) + (linear_to_db(_level) if _level > 0.0001 else SILENT)
	_a.volume_db = maxf(db, SILENT)
	var e := Vector2(_cabin, tone)
	if e != _eq_sent:
		_eq_sent = e
		for i in TONE_HZ.size():
			_eq.set_band_gain_db(i, loops.eq[i] + CABIN[i] * _cabin + EXHAUST_HI * tone * clampf((TONE_HZ[i] - 500.0) / 900.0, 0.0, 1.0))


## The mixer steps through a loop in whole 1/65536 of a sample and always rounds down, each loop by another bit: unmended, the
## loops would slowly slide out of step. Half a step more on each makes the error even out.
func _fix_rounding(pitch: float) -> void:
	_pitch_fix = pitch
	var half := 0.5 / 65536.0 * AudioServer.get_mix_rate() / pitch
	for i in loops.a.size():
		_pa.set_stream_pitch_scale(_ida[i], 1.0 + half / loops.a[i].mix_rate)
	for i in loops.b.size():
		_pa.set_stream_pitch_scale(_idb[i], 1.0 + half / loops.b[i].mix_rate)
