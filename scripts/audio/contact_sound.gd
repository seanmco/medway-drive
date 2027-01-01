extends Node
## Where the player's car touches something: tyres sliding, brakes, kerbs and bumps, crashes, car doors. Made and driven by
## vehicle_audio.gd, which keeps the rolling loop, the wind and the collision counters. It only reads the vehicle: nothing
## here changes how it drives.
## VOICES. Everything of the player's car together: 8, on Low graphics 6, counting the engine's two and one event. So the
## loops of vehicle_audio.gd and of this file share LOOPS places (admit()), the more important first, and crashes, bumps,
## brake squeal and handbrake share ONE player (event()), where a crash is not cut off by a bump.
## Files: assets/audio/ct_*.ogg, made by a script from filtered noise, struck-metal models and the game's own Kenney knocks.

const Layers = preload("res://scripts/layers.gd")

const LOOPS := 5                # 8 less engine 2 less event 1
const LOOPS_LOW := 3
## Files of each set of one-shots: ct_<set>_0 .. n-1. The same one never comes twice running.
const SETS := {"tap_car": 4, "tap_wall": 3, "tap_wood": 3, "crunch_car": 4, "crunch_wall": 4, "crunch_wood": 3,
	"heavy_car": 4, "heavy_wall": 4, "heavy_wood": 3, "rubber": 4, "land": 3, "bump": 4, "kerb": 4,
	"brake_squeal": 4, "hand_on": 3, "hand_off": 3, "squeal": 3,
	"door_open_std": 2, "door_open_heavy": 2, "door_open_old": 2, "door_shut_std": 3, "door_shut_heavy": 3, "door_shut_old": 3}
const LOOP_FILES := ["ct_scrub_dry", "ct_scrub_cobble", "ct_slide_gravel", "ct_slide_grass", "ct_slide_wet", "ct_brake_rub"]
enum {DRY, COBBLE, GRAVEL, GRASS, WET}
const SCRUB_VOL := [0.62, 0.85, 1.1, 0.95, 0.85]
const SQUEAL_VOL := [0.75, 0.35, 0.0, 0.0, 0.25]
const HEAVY_DOORS := ["van", "suv", "smallvan", "pickup", "bus"]
const OLD_DOORS := ["mini"]
# m/s change of velocity: up to CRUNCH a tap, up to HEAVY a crunch. vehicle_audio.gd counts hits from 3; from TOUCH to there
# it is a touch, heard but not counted
const TOUCH := 1.2
const CRUNCH := 6.0
const HEAVY := 12.0
const CORNER := 8.5             # m/s2 sideways at which a car's tyres are at their limit (a kart's: more)
const CORNER_KART := 13.0
const BUMP_RATE := 0.55         # m/s: how fast a wheel is pushed up when it is heard
const KERB_RATE := 1.1
const KIND := ["tap", "crunch", "heavy"]
enum {P_BUMP, P_BRAKE, P_TAP, P_CRUNCH, P_HEAVY}

var mgr: Node = null
var va: Node = null
var scrub: AudioStreamPlayer3D
var squeal: AudioStreamPlayer3D
var brake: AudioStreamPlayer3D
var ev: AudioStreamPlayer3D
var heard := {}                 # tests: set -> times played
var last_set := ""
var last_i := -1
var slip := 0.0                 # 0..1, the worst wheel, weighted by its load
var sliding := 0.0              # 0..1, how much of the rolling sound the slide takes away
var load_now := 1.0             # what that wheel carries against its share at rest
var locked := 0                 # wheels standing still while the car moves
var wet := 0.0
var wet_override := -1.0        # tests

var _order: Array[Node] = []    # the loops, most important first
var _max := LOOPS
var _streams := {}              # set -> its streams
var _last := {}
var _rng := RandomNumberGenerator.new()
var _look := 0.0
var _scrub_l := 0.0
var _squeal_l := 0.0
var _brake_l := 0.0
var _squeal_t := 0.0            # s this squeal has lasted
var _wander := 0.0
var _wander_to := 0.0
var _wander_t := 0.0
var _kind := DRY
var _y := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _rest := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _yt := 0.0
var _have := false
var _air := 0.0                 # s with no wheel down, and how fast it was falling
var _fall := 0.0
var _bump_cd := 0.0
var _bump_said := 9.0
var _touch_cd := 0.0
var _stop_from := 0.0
var _full := 0.0                # s the brake has been right down
var _hand := false
var _pv := Vector3.ZERO
var _prio := 0
var _ev_t := 99.0
var _push := Vector3.ZERO       # the way the car was going into what it hit
var _ray := PhysicsRayQueryParameters3D.new()


func setup(v_audio: Node) -> void:
	va = v_audio
	mgr = va.mgr
	name = "ContactSound"
	_rng.randomize()
	squeal = va.skid
	squeal.stream = mgr.stream("ct_squeal_0")
	scrub = va._p3(va.engine, LOOP_FILES[DRY])
	brake = va._p3(va.engine, "ct_brake_rub")
	ev = AudioStreamPlayer3D.new()
	ev.bus = mgr.BUS_SFX
	ev.unit_size = 8.0
	ev.max_distance = 150.0
	va.engine.add_child(ev)
	_order = [va.horn, squeal, va.tyre, va.scrape, scrub, brake, va.gas, va.slap, va.whistle, va.wind]
	_ray.collision_mask = Layers.WORLD | Layers.TERRAIN | Layers.CARS | Layers.TRUNKS
	_ray.hit_from_inside = true


## Every file, for the loading screen.
static func all_files() -> PackedStringArray:
	var o := PackedStringArray(LOOP_FILES)
	for s: String in SETS:
		for i in int(SETS[s]):
			o.append("ct_%s_%d" % [s, i])
	return o


static func is_loop(file: String) -> bool:
	return file.begins_with("ct_squeal") or LOOP_FILES.has(file)


## A vehicle got in or out of.
func reset(v: Node3D) -> void:
	_have = false
	_air = 0.0
	_scrub_l = 0.0
	_squeal_l = 0.0
	_brake_l = 0.0
	_stop_from = 0.0
	slip = 0.0
	sliding = 0.0
	locked = 0
	_look = 0.0
	_bump_said = 9.0
	scrub.stop()
	brake.stop()
	squeal.stop()
	if v != null:
		_hand = v.get("handbrake") == true
		_ray.exclude = [v.get_rid()] if v is CollisionObject3D else []


# ------------------------------------------------------------------ the shared places

func loops_on() -> int:
	var n := 0
	for p in _order:
		if p.playing: n += 1
	return n


## May this loop sound? If all places are taken the least important one that matters less than p gives its place up.
func admit(p: Node) -> bool:
	if p.playing:
		return true
	if loops_on() < _max:
		return true
	for i in range(_order.size() - 1, -1, -1):
		if _order[i] == p:
			return false
		if _order[i].playing:
			_order[i].stop()
			return true
	return false


func _set_max(n: int) -> void:
	_max = n
	var on := loops_on()
	for i in range(_order.size() - 1, -1, -1):
		if on <= _max:
			return
		if _order[i].playing:
			_order[i].stop()
			on -= 1


# ------------------------------------------------------------------ one-shots

## One of a set, never the one played last.
func pick(s: String) -> AudioStream:
	if not _streams.has(s):
		var a := []
		for i in int(SETS[s]):
			var st: AudioStream = mgr.stream("ct_%s_%d" % [s, i])
			if st != null: a.append(st)
		_streams[s] = a
		_last[s] = -1
	var list: Array = _streams[s]
	if list.is_empty():
		return null
	var n := list.size()
	var was: int = _last[s]
	var i := _rng.randi() % n if was < 0 or n < 2 else (was + 1 + _rng.randi() % (n - 1)) % n
	_last[s] = i
	last_i = i
	last_set = s
	heard[s] = int(heard.get(s, 0)) + 1
	return list[i]


## Play one of a set on the car's event player. False if something more important is still sounding there.
func event(s: String, db: float, pitch: float, prio: int) -> bool:
	if ev.playing and prio < _prio and _ev_t < ev.stream.get_length() * 0.6:
		return false
	var st := pick(s)
	if st == null:
		return false
	ev.position = Vector3.ZERO
	ev.stream = st
	ev.volume_db = db
	ev.pitch_scale = pitch * _rng.randf_range(0.95, 1.05)
	ev.play()
	_prio = prio
	_ev_t = 0.0
	mgr.played += 1
	return true


## Which way the car was pushing when it was stopped (vehicle_audio.gd, just before mgr.impact).
func aim(push: Vector3) -> void:
	_push = push


## A crash by strength and by what was hit (mgr.impact).
func crash(pos: Vector3, dv: float) -> void:
	var what := _what(pos)
	_push = Vector3.ZERO
	_bump_cd = 0.25
	_touch_cd = 0.25
	if _is_kart():           # rubber bumpers: no glass, no bodywork
		event("rubber", lerpf(-12.0, 1.0, clampf(dv / 12.0, 0.0, 1.0)), lerpf(1.1, 0.75, clampf(dv / 14.0, 0.0, 1.0)), P_TAP if dv < CRUNCH else P_CRUNCH)
		return
	if what == "ground" and dv < HEAVY:
		event("land", lerpf(-8.0, 1.0, clampf(dv / HEAVY, 0.0, 1.0)), 1.0, P_TAP if dv < CRUNCH else P_CRUNCH)
		return
	if what == "ground":
		what = "car"         # dropped from high up: bodywork and glass, no masonry
	var k := 0 if dv < CRUNCH else (1 if dv < HEAVY else 2)
	var db := lerpf(-10.0, -1.0, clampf((dv - TOUCH) / (CRUNCH - TOUCH), 0.0, 1.0))
	if k == 1: db = lerpf(-0.5, 0.8, (dv - CRUNCH) / (HEAVY - CRUNCH))
	elif k == 2: db = lerpf(1.0, 2.5, clampf((dv - HEAVY) / 12.0, 0.0, 1.0))
	event(KIND[k] + "_" + what, db, lerpf(1.05, 0.92, clampf(dv / 25.0, 0.0, 1.0)), P_TAP + k)
	if ev.is_inside_tree():
		ev.global_position = pos


## "car", "wall", "wood" or "ground": a look along the way the car was going; straight on, then to either side.
func _what(pos: Vector3) -> String:
	if _push.length_squared() < 0.01 or va.vehicle == null or not va.vehicle.is_inside_tree():
		return "car"
	var d := _push.normalized()
	if absf(d.y) > 0.75:
		return "ground"
	d.y = 0.0
	d = d.normalized()
	var space: PhysicsDirectSpaceState3D = va.vehicle.get_world_3d().direct_space_state
	_ray.from = pos + Vector3.UP * 0.7
	for a in [0.0, 0.45, -0.45, 0.9, -0.9]:
		_ray.to = _ray.from + d.rotated(Vector3.UP, a) * 3.6
		var hit := space.intersect_ray(_ray)
		if hit.is_empty(): continue
		var on := int(hit.collider.get("collision_layer")) if hit.collider != null else 0
		if on & Layers.CARS: return "car"
		if on & Layers.TRUNKS: return "wood"
		if on & Layers.WORLD: return "wall"
		return "ground"
	return "car"


## A car door (mgr.car_door). st: the car's style, "" if not known.
func door(pos: Vector3, open: bool, st: String) -> void:
	var s := ("door_open_" if open else "door_shut_") + ("heavy" if HEAVY_DOORS.has(st) else ("old" if OLD_DOORS.has(st) else "std"))
	var stream := pick(s)
	if stream != null:
		mgr.play_stream_at(stream, pos, -3.0 if open else -1.0, _rng.randf_range(0.96, 1.04))


## details.gd hears the handbrake at a standstill and jolts of the body; the sound of them is here. extra: its dB.
func stand_in(n: String, extra: float) -> bool:
	if n == "handbrake_on" or n == "handbrake_off":
		if not _is_kart(): event("hand_on" if n == "handbrake_on" else "hand_off", -3.0, 1.0, P_BUMP)
		return true
	if n != "bump":
		return false
	if _bump_said > 0.2:      # unless the wheels have said it already
		_bump_said = 0.0
		event("bump", -7.0 + extra, 1.0, P_BUMP)
	return true


func _is_kart() -> bool:
	return va.vehicle != null and va.vehicle.get("IS_KART") == true


# ------------------------------------------------------------------ per frame

## Once a frame for a car or kart, from vehicle_audio.gd's tyre block. Returns whether a wheel is down.
func drive(v: Node3D, dt: float, lv: Vector3, spd: float, fs: float) -> bool:
	_ev_t += dt
	_bump_cd = maxf(0.0, _bump_cd - dt)
	_touch_cd = maxf(0.0, _touch_cd - dt)
	_bump_said += dt
	_look -= dt
	if _look <= 0.0:
		_look = 0.25
		_around()
	var kart := _is_kart()
	var brk := float(v.get("brake_in")) if fs > 0.3 else (float(v.get("throttle_in")) if fs < -0.5 else 0.0)
	var hand: bool = v.get("handbrake") == true
	_full = _full + dt if brk > 0.9 else 0.0
	var down := _wheels(v, dt, spd, brk, hand, kart)
	# --- how hard the tyres work. First what they are asked for (a corner near the limit scrubs), then real sliding.
	var s := slip
	if down > 0 and spd > 1.0:
		var av = v.get("angular_velocity")
		if av is Vector3:
			var ask := absf(av.y) * spd / (CORNER_KART if kart else CORNER)
			s = maxf(s, 0.46 * smoothstep(0.55, 1.1, ask) * load_now)
		var side := absf(lv.dot(v.global_basis.x))
		if side > 0.6:
			s = maxf(s, smoothstep(0.06, 0.34, atan2(side, absf(fs) + 1.0)))
		if hand: s = maxf(s, 0.85)
		# this car's wheels never stand still on the brakes: a pedal held right down for a while sounds as if they nearly did
		s = maxf(s, 0.64 * smoothstep(0.25, 0.7, _full) * smoothstep(3.0, 9.0, spd))
	s = clampf(s, 0.0, 1.0) * smoothstep(0.6, 4.0, spd) * down
	var kind := _ground()
	if kind != _kind:
		_scrub_l = move_toward(_scrub_l, 0.0, dt * 10.0)
		if _scrub_l <= 0.0:
			_kind = kind
			scrub.stop()
			scrub.stream = mgr.stream(LOOP_FILES[kind])
	var loose := _kind == GRAVEL or _kind == GRASS
	var to_scrub := smoothstep(0.06, 0.45, s)
	if not loose: to_scrub *= 1.0 - 0.45 * smoothstep(0.6, 1.0, s)      # the squeal takes over
	if kind == _kind:
		_scrub_l = move_toward(_scrub_l, to_scrub, dt * (7.0 if to_scrub > _scrub_l else 5.0))
	sliding = 0.5 * _scrub_l
	var carry := lerpf(0.7, 1.15, clampf(load_now - 0.5, 0.0, 1.0))
	va._loop(scrub, _scrub_l * SCRUB_VOL[_kind] * carry, clampf(0.72 + spd / 55.0 + 0.12 * s, 0.6, 1.6))
	# squeal: only when the slide is real, lower for a loaded tyre, higher with slip and speed, never on one note, tiring
	var to_sq := smoothstep(0.48, 0.9, s) * smoothstep(2.0, 7.0, spd)
	if to_sq > 0.02 and _squeal_l < 0.02 and not squeal.playing and SQUEAL_VOL[_kind] > 0.0:
		squeal.stream = pick("squeal")
		_squeal_t = 0.0
	_squeal_l = move_toward(_squeal_l, to_sq, dt * (6.0 if to_sq > _squeal_l else 7.0))
	_squeal_t += dt
	_wander_t -= dt
	if _wander_t <= 0.0:
		_wander_t = _rng.randf_range(0.12, 0.4)
		_wander_to = _rng.randf_range(-1.0, 1.0)
	_wander += (_wander_to - _wander) * minf(1.0, dt * 7.0)
	var tired := lerpf(1.0, 0.5, smoothstep(0.8, 3.0, _squeal_t))
	va._loop(squeal, _squeal_l * SQUEAL_VOL[_kind] * carry * tired * (1.0 + 0.22 * _wander) * (0.7 if kart else 1.0),
			clampf(0.80 + 0.22 * s + spd / 130.0 + 0.07 * _wander - 0.10 * (load_now - 1.0) + (0.15 if kart else 0.0), 0.65, 1.5))
	# --- brakes: pads by pressure and speed
	var turning := clampf(1.0 - locked / 4.0, 0.0, 1.0)
	_brake_l = move_toward(_brake_l, pow(brk, 0.6) * smoothstep(0.3, 9.0, spd) * turning, dt * 8.0)
	va._loop(brake, _brake_l * (0.25 if kart else 0.5), clampf(0.62 + spd / 42.0, 0.6, 1.5))
	# the squeal at the end of a hard stop, once
	if brk < 0.5:
		_stop_from = 0.0
	else:
		_stop_from = maxf(_stop_from, spd)
		if spd < 2.4 and _stop_from > 8.0 and down > 0.0:
			if not kart: event("brake_squeal", -10.0 - 5.0 * wet, 1.0, P_BRAKE)
			_stop_from = 0.0
	# the handbrake on the move (at a standstill details.gd asks for it)
	if hand != _hand:
		_hand = hand
		if spd >= 3.0 and not kart: event("hand_on" if hand else "hand_off", -7.0, 1.0, P_BUMP)
	# a touch too light to count as a hit
	if _have and _touch_cd <= 0.0:
		var dx := lv.x - _pv.x
		var dz := lv.z - _pv.z
		var j := sqrt(dx * dx + dz * dz) - 14.0 * dt
		if j > TOUCH and j <= va.HIT_DV:
			aim(_pv - lv)
			crash(v.global_position, j)
	_pv = lv
	_have = true
	return down > 0.0


## The wheels: which are down (0..1 of them), how far each slides and what it carries, which are locked, and knocks from below.
func _wheels(v: Node3D, dt: float, spd: float, brk: float, hand: bool, kart: bool) -> float:
	var wheels = v.get("wheels")
	slip = 0.0
	locked = 0
	if not (wheels is Array) or wheels.is_empty():
		return 0.0
	_yt += dt
	var n := mini(wheels.size(), _y.size())
	var down := 0
	var moved := false
	var left := 0.0
	var right := 0.0
	var ld := 1.0
	var most := 0.0
	var av = v.get("angular_velocity")
	var calm: bool = brk < 0.05 and not hand and (not (av is Vector3) or absf(av.y) * spd < 1.0)      # learn what a wheel carries at rest
	for i in n:
		var w := wheels[i] as VehicleWheel3D
		if w == null: continue
		var y := w.position.y
		if not _have: _rest[i] = y
		elif y != _y[i]:
			moved = true
			var up := (y - _y[i]) / _yt
			if w.position.x < 0.0: left = maxf(left, up)
			else: right = maxf(right, up)
		_y[i] = y
		if calm: _rest[i] += (y - _rest[i]) * minf(1.0, dt * 2.0)
		if not w.is_in_contact(): continue
		down += 1
		var carried := clampf(1.0 + (y - _rest[i]) * (60.0 if kart else 14.0), 0.3, 1.8)      # springs: about 7 cm down at rest
		var sl := (1.0 - w.get_skidinfo()) * 1.3
		if spd > 3.0 and (brk > 0.1 or hand) and absf(w.get_rpm()) * w.wheel_radius * 0.1047 < 0.15 * spd:
			locked += 1
			sl = maxf(sl, 0.45 + 0.4 * (1.0 if hand else brk))
		most = maxf(most, carried)
		if sl * carried > slip * ld:
			slip = sl
			ld = carried
	if slip <= 0.0 and down > 0: ld = most      # nothing slides: the wheel that works hardest
	load_now += (ld - load_now) * minf(1.0, dt * 10.0)
	slip = clampf(slip * lerpf(1.0, load_now, 0.5), 0.0, 1.0)
	if moved: _yt = 0.0
	if down == 0:
		_air += dt
		_fall = -_pv.y
	elif _air > 0.0:
		if _air > 0.2 and _fall > 2.0:
			_bump_cd = 0.3
			_bump_said = 0.0
			event("land", lerpf(-12.0, 0.0, clampf((_fall - 2.0) / 7.0, 0.0, 1.0)) - (6.0 if kart else 0.0), 1.2 if kart else 1.0, P_TAP)
		_air = 0.0
	var hit := maxf(left, right)
	var least := BUMP_RATE * (1.6 if kart else 1.0)
	if _have and hit > least and spd > 1.0 and _bump_cd <= 0.0:
		_bump_cd = 0.14
		_bump_said = 0.0
		var one_side := minf(left, right) < hit * 0.35
		var k := clampf((hit - least) / 2.2, 0.0, 1.0) * lerpf(0.3, 1.0, smoothstep(2.0, 16.0, spd))
		event("kerb" if one_side and hit > KERB_RATE else "bump", lerpf(-14.0, 0.0, sqrt(k)) - (5.0 if kart else 0.0), lerpf(1.06, 0.92, k) * (1.25 if kart else 1.0), P_BUMP)
	return float(down) / n


func _ground() -> int:
	match va._tyre_sound(va.surface):
		"tyre_gravel": return GRAVEL
		"tyre_grass": return GRASS
		"tyre_cobble": return COBBLE if wet < 0.35 else WET
	return DRY if wet < 0.35 else WET


## Four times a second: graphics on Low, and how wet the road is.
func _around() -> void:
	var g: Node = mgr.game
	var q = g.get("quality") if g != null else null
	var m := LOOPS_LOW if q != null and int(q) == 0 else LOOPS
	if m != _max: _set_max(m)
	wet = wet_override if wet_override >= 0.0 else 0.0
	if wet_override < 0.0 and g != null:
		var r = g.get("rain")
		if r is Object and r.get("weather") is Object:
			wet = float(r.weather.get("wet"))
