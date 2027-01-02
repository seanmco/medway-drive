extends Node
## Sound of the vehicle the player drives (2.0.0, owner request 7): engine by style (EngineSound, rpm from a
## gearbox model), gear-change clunk, tyre roll and skid by surface, wind by speed, collisions scaled by the
## change of velocity, horn, indicator tick, and for boats the outboard and water slap.
## 2.1, from the Car: turbo whistle and blow-off, nitrous, sill scrape, overheat warning, burst tyres, and an
## exhaust that makes the engine louder and brighter.
## Owned by AudioManager (audio_manager.gd); attach(vehicle) when the player gets in, attach(null) when out.
## All players are made once in setup(); update() allocates nothing.

const Synth = preload("res://scripts/audio/synth.gd")
const EngineSound = preload("res://scripts/audio/engine_sound.gd")
const EngineLive = preload("res://scripts/audio/engine_live.gd")
const EngineTable = preload("res://scripts/audio/engine_table.gd")
const Spec = preload("res://scripts/vehicle_spec.gd")
const ContactSound = preload("res://scripts/audio/contact_sound.gd")

const WIND_VOL := 0.25          # 2.9.0: 12 dB under 2.8.0, or it drowns the engine at speed
const HIT_DV := 3.0           # m/s change of velocity in one frame (beyond gravity) that counts as a collision
const HIT_COOLDOWN := 0.25
const SURFACE_EVERY := 0.25   # s between surface probes
const TYRE_VOL := {"gravel": 1.2, "block": 0.5}   # block paving drums less than setts; the rest 1
const INDICATOR_HALF := 0.37  # s between tick and tock
const EXHAUST_DB := 4.5       # a straight-through exhaust over the standard one (at 6 the whole mix clipped)
const EXHAUST_HZ := Vector2(6000.0, 16000.0)   # the engine's far-off dullness (players' filter), by exhaust_tone

var mgr: Node = null
var vehicle: Node3D = null
var is_boat := false
var engine: EngineSound = null
var live: EngineLive = null   # the recorded engine (2.9), for the styles engine_table.gd gives one
var on_live := false          # this vehicle has one: `engine` is silent then
var starter := false          # the driver has just got in on foot: the next time the engine runs it is started first
var _low := false
var _turbo := ""             # end of the turbo sounds' names
var _dragged := false         # out of traffic: that engine is running already
var tyre: AudioStreamPlayer3D
var skid: AudioStreamPlayer3D          # the squeal (contact_sound.gd)
var contact: ContactSound              # tyres sliding, brakes, bumps, crashes, doors
var horn: AudioStreamPlayer3D
var slap: AudioStreamPlayer3D
var wind: AudioStreamPlayer
var whistle: AudioStreamPlayer3D
var gas: AudioStreamPlayer3D
var scrape: AudioStreamPlayer3D
## Callable(pos: Vector3) -> String: "asphalt" | "gravel" | "grass" | "cobble" (anything else counts as asphalt).
var surface_probe: Callable = Callable()
var surface := "asphalt"
var _surf_next := "asphalt"   # what the last probe said: a change counts when two in a row say the same
var _surf_fade := 1.0         # 0..1: the new surface comes in over a fifth of a second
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
var _whistle_to := 0.0        # what car.turbo_whistle last said
var _whistle_l := 0.0
var _gas_l := 0.0
var _scrape_l := 0.0
var _tone := -1.0
var _style := ""             # the car style the engine sounds like now


func setup(manager: Node) -> void:
	mgr = manager
	name = "VehicleAudio"
	engine = EngineSound.new()
	engine.setup("petrol", mgr.engine_streams("petrol"), mgr.BUS_SFX)
	add_child(engine)
	engine.gear_changed.connect(_on_gear)
	live = EngineLive.new()
	add_child(live)
	live.setup(mgr.BUS_SFX)
	live.gear_changed.connect(engine.gear_changed.emit)      # one signal for whoever listens (details.gd)
	tyre = _p3(engine, "tyre_asphalt")
	skid = _p3(engine, "skid_asphalt")
	horn = _p3(engine, "horn")
	slap = _p3(engine, "water_slap")
	whistle = _p3(engine, "fx_whistle")
	gas = _p3(engine, "fx_nos")
	scrape = _p3(engine, "fx_scrape")
	wind = AudioStreamPlayer.new()
	wind.bus = mgr.BUS_SFX
	wind.stream = mgr.stream("wind")
	add_child(wind)
	contact = ContactSound.new()
	add_child(contact)
	contact.setup(self)


func _p3(parent: Node, sound: String) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = mgr.BUS_SFX
	p.stream = mgr.stream(sound)
	p.unit_size = 8.0
	p.max_distance = 150.0
	parent.add_child(p)
	return p


## The vehicle the player is in (a Car or a boat), or null on foot. leaving: the driver gets out and switches off.
func attach(v: Node3D, leaving := false) -> void:
	if v == vehicle:
		return
	if vehicle != null and is_instance_valid(vehicle):
		_listen(vehicle, false)
	vehicle = v
	_have_prev = false
	contact.reset(v)
	_whistle_to = 0.0
	_whistle_l = 0.0
	_gas_l = 0.0
	_scrape_l = 0.0
	if v == null or not is_instance_valid(v):
		var off: bool = leaving and on_live and v == null
		vehicle = null
		_silence(off)
		return
	is_boat = v.get("in_water") != null
	_fit_engine(v)
	engine.global_position = v.global_position
	_listen(v, true)


## The engine loops of this vehicle's style: on getting in, and when the lock-up swaps the car round the player.
func _fit_engine(v: Node3D) -> void:
	var st = v.get("style")
	_style = str(st) if st != null else "civic"
	_low = _is_low()
	var own := EngineTable.engine(_style) if st is String and not is_boat and not v.has_method("engine_note") else EngineTable.SYNTH
	on_live = own != EngineTable.SYNTH
	_turbo = "_" + _style if on_live and EngineTable.OWN_TURBO.has(_style) else ""
	whistle.stream = mgr.stream("fx_whistle" + _turbo)
	if on_live:
		var sp = v.get("spec")
		live.fit(own, sp if sp is Spec else Spec.for_style(_style), _low)
	else:
		live.silence()
	var prof := "bus" if v.get("IS_AIRCRAFT") != null else "outboard" if is_boat else Synth.profile_for(_style)      # (an aircraft: air.gd _sound())
	engine.set_profile(prof, mgr.engine_streams(prof))
	_boat_rpm = float(Synth.PROFILES[prof].idle)


func _is_low() -> bool:
	return mgr.game != null and mgr.game.get("quality") is int and mgr.game.get("quality") == 0


## A door of this car opens: fetch its engine now, so that it is there when the driver sits.
func expect(car: Node) -> void:
	var ce = mgr.game.get("car_entry") if mgr.game != null else null
	_dragged = ce != null and ce.get("_drag") == true
	var st = car.get("style")
	if st is String and car.get("in_water") == null and EngineTable.engine(st) != EngineTable.SYNTH:
		live.want(EngineTable.engine(st), _is_low())


## The driver has sat down (car_entry.entered).
func seated() -> void:
	starter = not _dragged
	_dragged = false


## Hear (or stop hearing) the 2.1 signals of a Car; a boat has none of them.
func _listen(v: Node3D, on: bool) -> void:
	for pair in [["turbo_whistle", _on_whistle], ["turbo_blow_off", _on_blow_off], ["nos_purge", _on_purge],
			["nos_empty", _on_nos_empty], ["overheated", _on_overheated]]:
		_link(v, pair[0], pair[1], on)
	var ty = v.get("tyres")          # scripts/tyre_damage.gd
	if ty is Object:
		_link(ty, "burst_tyre", _on_burst, on)


static func _link(o: Object, sig: String, to: Callable, on: bool) -> void:
	if not o.has_signal(sig) or o.is_connected(sig, to) == on:
		return
	if on:
		o.connect(sig, to)
	else:
		o.disconnect(sig, to)


func _on_whistle(level: float) -> void:
	_whistle_to = clampf(level, 0.0, 1.0)


func _on_blow_off(strength: float) -> void:
	var s := clampf(strength, 0.0, 1.0)
	mgr.play_at("fx_blow_off" + _turbo, engine.global_position, lerpf(-14.0, 0.0, s), lerpf(1.15, 0.9, s))


func _on_purge() -> void:
	mgr.play_at("fx_purge", engine.global_position, -4.0)


func _on_nos_empty() -> void:
	mgr.play_at("fx_sputter", engine.global_position, -6.0)


func _on_overheated(on: bool) -> void:
	if on:
		mgr.play_ui("fx_overheat", -8.0)


func _on_burst(_wheel: int, pos: Vector3) -> void:
	mgr.play_at("fx_tyre_burst", pos if pos != Vector3.ZERO else engine.global_position, 2.0)


## Exhaust, turbo, nitrous and scrape, each frame. A standard car: four property reads, nothing playing.
func _parts(v: Node3D, running: bool, spd: float, dt: float) -> void:
	var loud = v.get("exhaust_loudness")
	engine.volume_db = EXHAUST_DB * float(loud) if loud != null else 0.0
	var tone := float(v.get("exhaust_tone")) if loud != null else 0.0
	if tone != _tone:
		_tone = tone
		for p in engine.players:
			p.attenuation_filter_cutoff_hz = lerpf(EXHAUST_HZ.x, EXHAUST_HZ.y, tone)
	live.volume_db = engine.volume_db
	live.tone = tone
	_whistle_l = move_toward(_whistle_l, _whistle_to if running else 0.0, dt * 4.0)
	_loop(whistle, 0.45 * _whistle_l, 0.55 + 0.55 * _whistle_l)
	_gas_l = move_toward(_gas_l, 1.0 if running and v.get("nos_active") == true else 0.0, dt * 8.0)
	_loop(gas, 0.8 * _gas_l, 0.85 + 0.15 * _gas_l)
	# the car says so a few times a second at most over a bumpy road: rise at once, fall away over a fifth of a second
	var sc := clampf(spd / 14.0, 0.25, 1.0) if v.get("scraping") == true else 0.0
	_scrape_l = maxf(sc, _scrape_l - dt * 5.0)
	_loop(scrape, _scrape_l, clampf(0.75 + spd / 45.0, 0.75, 1.4))


func set_indicator(dir: int) -> void:
	indicator = dir
	_ind_t = 0.0


func set_horn(on: bool) -> void:
	horn_on = on


func update(dt: float) -> void:
	live.tick(dt)
	if vehicle != null and not is_instance_valid(vehicle):
		attach(null)
	if vehicle == null:
		return
	var v := vehicle
	engine.global_position = v.global_position   # the players stay ours, so a freed vehicle cannot take them
	var seated: bool = v.get("driver_present") == true and v.get("wrecked") != true
	var running: bool = seated and v.get("engine_dead") != true      # out of fuel (scripts/fuel.gd): the horn still works
	var lv: Vector3 = v.get("linear_velocity")
	var spd := lv.length()
	var fwd: Vector3 = v.call("fwd") if v.has_method("fwd") else -v.global_basis.z
	var fs := lv.dot(fwd)
	var thr := float(v.get("throttle_in"))
	var brk := float(v.get("brake_in"))
	if fs < 1.0 and brk > 0.0:
		thr = maxf(thr, brk)     # reversing
	if v.get("engine_cut") == true: thr = 0.0
	if not is_boat and v.get("style") is String and (v.get("style") != _style or (on_live and _is_low() != _low)):
		_fit_engine(v)
	engine.set_running(running and not on_live)
	if on_live:
		_recorded(v, running, fs, dt)
	elif running:
		if is_boat:
			var p: Dictionary = engine.profile
			var target := float(p.idle) + (float(p.red) - float(p.idle)) * clampf(maxf(absf(thr) * 0.85, spd / 14.0), 0.0, 1.0)
			_boat_rpm += (target - _boat_rpm) * minf(1.0, dt * 4.0)
			engine.set_rpm(_boat_rpm, absf(thr))
		elif v.has_method("engine_note"):          # a kart: one gear, it knows its own engine speed
			var note: Array = v.engine_note()
			engine.set_rpm(note[0], note[1])
		else:
			var top := float(v.get("top_speed")) if v.get("top_speed") != null else 50.0
			engine.drive(fs, top, thr, dt, int(v.gear) if v.has_method("manual_box") and v.manual_box() else -1)
	_parts(v, running, spd, dt)
	# surface
	_surf_t -= dt
	if _surf_t <= 0.0:
		_surf_t = SURFACE_EVERY
		var s := "asphalt"
		if surface_probe.is_valid():
			s = str(surface_probe.call(v.global_position))
		if s != surface and s == _surf_next:
			var now := _tyre_sound(s)
			if now != _tyre_sound(surface):
				tyre.stream = mgr.stream(now)
				_surf_fade = 0.0
			surface = s
		_surf_next = s
	_surf_fade = minf(1.0, _surf_fade + dt * 5.0)
	if is_boat:
		var wet: bool = v.get("in_water") == true
		_loop(slap, (0.25 + 0.75 * clampf(spd / 8.0, 0.0, 1.0)) if wet else 0.0, 0.8 + spd / 30.0)
		_loop(tyre, 0.0, 1.0)
		_loop(skid, 0.0, 1.0)
	else:
		var down: bool = contact.drive(v, dt, lv, spd, fs)
		var roll := clampf(spd / 22.0, 0.0, 1.0) if down else 0.0
		_loop(tyre, roll * (1.0 - contact.sliding) * _surf_fade * float(TYRE_VOL.get(surface, 1.0)), clampf(0.6 + spd / 30.0, 0.5, 2.0))
		_loop(slap, 0.0, 1.0)
	_loop(wind, WIND_VOL * clampf(pow(spd / 45.0, 2.0), 0.0, 1.0), clampf(0.8 + spd / 80.0, 0.5, 2.0))
	# horn: the "horn" action when the integrator has added it, or set_horn()
	var h := horn_on
	if seated and not v.get("auto_input") == true and v.get("IS_AIRCRAFT") == null and InputMap.has_action(&"horn"):
		h = h or Input.is_action_pressed(&"horn")
	_loop(horn, 1.0 if (h and seated) else 0.0, 1.0 if not is_boat else 0.8)
	# indicators
	if indicator != 0 and seated:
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
			contact.aim(_prev_v - lv)
			mgr.impact(v.global_position, dv, is_boat)
	_prev_v = lv
	_have_prev = true


## The recorded engine: on, off and driven.
func _recorded(v: Node3D, running: bool, fs: float, dt: float) -> void:
	live.global_position = v.global_position
	if not running:
		if live.state == EngineLive.RUN and v.get("wrecked") != true and v.get("engine_dead") == true:
			live.switch_off()       # out of fuel: it runs down
			starter = true
		elif live.state != EngineLive.STOP or v.get("wrecked") == true:
			live.silence()
		return
	live.inside = mgr.game != null and mgr.game.get("cam_mode") is int and mgr.game.get("cam_mode") == 1
	# at a stop the brake pedal is reverse, but not while it is still held from braking (car.gd reverse_ready)
	var thr := float(v.get("throttle_in"))
	var brk := float(v.get("brake_in"))
	if fs < 1.0 and brk > 0.0 and v.get("reverse_ready") != false:
		thr = maxf(thr, brk)
		brk = 0.0
	if v.get("engine_cut") == true: thr = 0.0
	live.run(starter)
	if live.state != EngineLive.OFF: starter = false
	var top := float(v.get("top_speed")) if v.get("top_speed") != null else 50.0
	live.drive(fs, top, thr, brk, dt, int(v.gear) if v.has_method("manual_box") and v.manual_box() else -1)
	engine.rpm = live.rpm       # for whoever asks the engine
	engine.gear = live.gear


func _tyre_sound(s: String) -> String:
	match s:
		"gravel", "dirt", "track": return "tyre_gravel"
		"grass", "mud", "sand": return "tyre_grass"
		"cobble", "cobbles", "sett", "block": return "tyre_cobble"
	return "tyre_asphalt"


## Run a looping player at linear volume vol (stopped below 1%, so it is not mixed).
func _loop(p: Node, vol: float, pitch: float) -> void:
	if vol < 0.01 or not contact.admit(p):
		if p.playing:
			p.stop()
		return
	p.volume_db = linear_to_db(vol)
	p.pitch_scale = pitch
	if not p.playing:
		p.play()


func _silence(switched_off := false) -> void:
	starter = false
	if switched_off: live.switch_off()
	else: live.silence()
	for p in [tyre, skid, horn, slap, wind, whistle, gas, scrape]:
		p.stop()
	engine.set_running(false)


func _on_gear(_g: int) -> void:
	if vehicle != null and not is_boat and not on_live:      # (a recorded engine has its own thump)
		mgr.play_at("gear_change", vehicle.global_position, -16.0, 1.0)
