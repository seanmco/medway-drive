extends Node
## Sound of the vehicle the player drives (2.0.0, owner request 7): engine by style (EngineSound, rpm from a
## gearbox model), gear-change clunk, tyre roll and skid by surface, wind by speed, collisions scaled by the
## change of velocity, horn, indicator tick, and for boats the outboard and water slap.
## Owned by AudioManager (audio_manager.gd); attach(vehicle) when the player gets in, attach(null) when out.
## All players are made once in setup(); update() allocates nothing.

const Synth = preload("res://scripts/audio/synth.gd")
const EngineSound = preload("res://scripts/audio/engine_sound.gd")

const HIT_DV := 3.0           # m/s change of velocity in one frame (beyond gravity) that counts as a collision
const HIT_COOLDOWN := 0.25
const SURFACE_EVERY := 0.25   # s between surface probes
const INDICATOR_HALF := 0.37  # s between tick and tock

var mgr: Node = null
var vehicle: Node3D = null
var is_boat := false
var engine: EngineSound = null
var tyre: AudioStreamPlayer3D
var skid: AudioStreamPlayer3D
var horn: AudioStreamPlayer3D
var slap: AudioStreamPlayer3D
var wind: AudioStreamPlayer
## Callable(pos: Vector3) -> String: "asphalt" | "gravel" | "grass" | "cobble" (anything else counts as asphalt).
var surface_probe: Callable = Callable()
var surface := "asphalt"
var horn_on := false
var indicator := 0            # -1 left, 1 right, 2 hazards, 0 off
var hits := 0                 # collisions heard (tests)
var last_hit_dv := 0.0

var _prev_v := Vector3.ZERO
var _hit_cd := 0.0
var _surf_t := 0.0
var _ind_t := 0.0
var _ind_tock := false
var _boat_rpm := 900.0
var _have_prev := false


func setup(manager: Node) -> void:
	mgr = manager
	name = "VehicleAudio"
	engine = EngineSound.new()
	engine.setup("petrol", mgr.engine_streams("petrol"), mgr.BUS_SFX)
	add_child(engine)
	engine.gear_changed.connect(_on_gear)
	tyre = _p3(engine, "tyre_asphalt")
	skid = _p3(engine, "skid_asphalt")
	horn = _p3(engine, "horn")
	slap = _p3(engine, "water_slap")
	wind = AudioStreamPlayer.new()
	wind.bus = mgr.BUS_SFX
	wind.stream = mgr.stream("wind")
	add_child(wind)


func _p3(parent: Node, sound: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = mgr.BUS_SFX
	p.stream = mgr.stream(sound)
	p.unit_size = 8.0
	p.max_distance = 150.0
	parent.add_child(p)
	return p


## The vehicle the player is in (a Car or a boat), or null on foot.
func attach(v: Node3D) -> void:
	if v == vehicle:
		return
	vehicle = v
	_have_prev = false
	if v == null or not is_instance_valid(v):
		vehicle = null
		_silence()
		return
	is_boat = v.get("in_water") != null
	var style := str(v.get("style")) if v.get("style") != null else "civic"
	var prof := "outboard" if is_boat else Synth.profile_for(style)
	engine.set_profile(prof, mgr.engine_streams(prof))
	engine.global_position = v.global_position
	_boat_rpm = float(Synth.PROFILES[prof].idle)


func set_indicator(dir: int) -> void:
	indicator = dir
	_ind_t = 0.0


func set_horn(on: bool) -> void:
	horn_on = on


func update(dt: float) -> void:
	if vehicle != null and not is_instance_valid(vehicle):
		attach(null)
	if vehicle == null:
		return
	var v := vehicle
	engine.global_position = v.global_position   # the players stay ours, so a freed vehicle cannot take them
	var running: bool = v.get("driver_present") == true and v.get("wrecked") != true
	var lv: Vector3 = v.get("linear_velocity")
	var spd := lv.length()
	var fwd: Vector3 = v.call("fwd") if v.has_method("fwd") else -v.global_basis.z
	var fs := lv.dot(fwd)
	var thr := float(v.get("throttle_in"))
	var brk := float(v.get("brake_in"))
	if fs < 1.0 and brk > 0.0:
		thr = maxf(thr, brk)     # reversing
	engine.set_running(running)
	if running:
		if is_boat:
			var p: Dictionary = engine.profile
			var target := float(p.idle) + (float(p.red) - float(p.idle)) * clampf(maxf(absf(thr) * 0.85, spd / 14.0), 0.0, 1.0)
			_boat_rpm += (target - _boat_rpm) * minf(1.0, dt * 4.0)
			engine.set_rpm(_boat_rpm, absf(thr))
		else:
			var top := float(v.get("top_speed")) if v.get("top_speed") != null else 50.0
			engine.drive(fs, top, thr, dt)
	# surface
	_surf_t -= dt
	if _surf_t <= 0.0:
		_surf_t = SURFACE_EVERY
		var s := "asphalt"
		if surface_probe.is_valid():
			s = str(surface_probe.call(v.global_position))
		if s != surface:
			surface = s
			tyre.stream = mgr.stream(_tyre_sound(s))
			skid.stream = mgr.stream("skid_asphalt" if _tyre_sound(s) == "tyre_asphalt" or s == "cobble" else "tyre_gravel")
	if is_boat:
		var wet: bool = v.get("in_water") == true
		_loop(slap, (0.25 + 0.75 * clampf(spd / 8.0, 0.0, 1.0)) if wet else 0.0, 0.8 + spd / 30.0)
		_loop(tyre, 0.0, 1.0)
		_loop(skid, 0.0, 1.0)
	else:
		var contact := false
		var min_skid := 1.0
		var wheels = v.get("wheels")
		if wheels is Array:
			for w in wheels:
				if w is VehicleWheel3D:
					if w.is_in_contact():
						contact = true
						min_skid = minf(min_skid, w.get_skidinfo())
		var roll := clampf(spd / 22.0, 0.0, 1.0) if contact else 0.0
		_loop(tyre, roll * (1.2 if surface == "gravel" else 1.0), clampf(0.6 + spd / 30.0, 0.5, 2.0))
		var lat := absf(lv.dot(v.global_basis.x))
		var slip := maxf((1.0 - min_skid) * 1.3, clampf((lat - 2.0) / 6.0, 0.0, 1.0))
		if v.get("handbrake") == true:
			slip = maxf(slip, 0.7)
		var sk := clampf(slip, 0.0, 1.0) * clampf(spd / 4.0, 0.0, 1.0) if contact else 0.0
		_loop(skid, sk, 0.9 + 0.2 * sk)
		_loop(slap, 0.0, 1.0)
	_loop(wind, clampf(pow(spd / 45.0, 2.0), 0.0, 1.0), clampf(0.8 + spd / 80.0, 0.5, 2.0))
	# horn: the "horn" action when the integrator has added it, or set_horn()
	var h := horn_on
	if running and not v.get("auto_input") == true and InputMap.has_action(&"horn"):
		h = h or Input.is_action_pressed(&"horn")
	_loop(horn, 1.0 if (h and running) else 0.0, 1.0 if not is_boat else 0.8)
	# indicators
	if indicator != 0 and running:
		_ind_t -= dt
		if _ind_t <= 0.0:
			_ind_t = INDICATOR_HALF
			_ind_tock = not _ind_tock
			mgr.play_ui("indicator_tock" if _ind_tock else "indicator_tick", -10.0)
	# collisions: a jump in velocity beyond what gravity gives in one frame
	_hit_cd = maxf(0.0, _hit_cd - dt)
	if _have_prev:
		var dv := (lv - _prev_v).length() - 9.81 * dt
		if dv > HIT_DV and _hit_cd <= 0.0:
			_hit_cd = HIT_COOLDOWN
			hits += 1
			last_hit_dv = dv
			mgr.impact(v.global_position, dv, is_boat)
	_prev_v = lv
	_have_prev = true


func _tyre_sound(s: String) -> String:
	match s:
		"gravel", "dirt", "track": return "tyre_gravel"
		"grass", "mud", "sand": return "tyre_grass"
		"cobble", "cobbles", "sett": return "tyre_cobble"
	return "tyre_asphalt"


## Run a looping player at linear volume vol (stopped below 1%, so it is not mixed).
func _loop(p: Node, vol: float, pitch: float) -> void:
	if vol < 0.01:
		if p.playing:
			p.stop()
		return
	p.volume_db = linear_to_db(vol)
	p.pitch_scale = pitch
	if not p.playing:
		p.play()


func _silence() -> void:
	for p in [tyre, skid, horn, slap, wind]:
		p.stop()
	engine.set_running(false)


func _on_gear(_g: int) -> void:
	if vehicle != null and not is_boat:
		mgr.play_at("gear_change", vehicle.global_position, -16.0, 1.0)
