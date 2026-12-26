extends Node
## The night meet on Medway City Estate (plan 2.1). Three nights in five, from nine in the evening until half
## past three, tuned cars gather in a car park off Sir Thomas Longley Road (the amenity=parking area in tile
## t_-1_-1, beside the road's east side): CarModel styles in loud paint, lowered, cambered, some with a glow
## underneath, lamps on. One of them waits on the road's long straight west side (also Sir Thomas Longley
## Road, 250 m ruler-straight in data/nav.json). Pull up beside it on the right, hold still, and a 3-2-1
## starts a sprint to the line 250 m on; the rival is a car on rails that pulls as its spec and mods say.
## The police take an interest: nitrous flames and a loud exhaust on the boil near the meet, and every
## sprint, each nudge the wanted level through its own report() call (never past two stars from this).
## The cars are scenery with a box to bump into; nothing here is traffic, and none of it exists unless the
## meet is on and the player is within 380 m.
##
## ======================================== INTEGRATION (main.gd) ========================================
## Exact lines are in docs/INTEGRATE_2_1.md ("Chain: tuning, HUD and street events"). In short:
##   const NightMeet = preload("res://scripts/night_meet.gd")     var night_meet: Node = null
##   in _setup_story(), after wanted and missions exist:
##       night_meet = NightMeet.new(); night_meet.name = "NightMeet"; add_child(night_meet); night_meet.setup(self)
##   wherever inventory.set_story_mode(x) is called:  night_meet.set_story_mode(x)
##   every teleport and _show_menu():  night_meet.clear()
##   map: night_meet.get_map_marker() ({} when no meet is on)
## Reads (all optional): game.car (global_transform, linear_velocity, nos_active, exhaust_loudness, rpm, spec,
##   throttle_in, style), game.car_entry.driving(), game.daynight.hour, game.wanted (level, report()),
##   game.missions (active, money, _set_money), game._message(), game.playing.
## Headless test: godot --headless --path . --script res://tools/street_test.gd
## Cost: off, one clock read twice a second. On and near: up to eight parked show cars (meshes and one box
##   each, no scripts running), a noise check four times a second; in a sprint, one moving box.
## =========================================================================================================

const Layers = preload("res://scripts/layers.gd")
const Spec = preload("res://scripts/vehicle_spec.gd")
const Mods = preload("res://scripts/vehicle_mods.gd")
const ShowCar = preload("res://scripts/show_car.gd")

signal meet_started
signal meet_ended
signal sprint_started(rival: String)
signal sprint_finished(won: bool, player_s: float, rival_s: float)
signal sprint_called_off(reason: String)
signal police_nudged(why: String)

const NAME := "Night meet"
const MAP_COLOUR := Color(0.85, 0.35, 1.0)
## The car park: OpenStreetMap amenity=parking, metres (x east, z south).
const CAR_PARK := [Vector2(-875.9, -86.0), Vector2(-883.5, -85.8), Vector2(-886.3, -85.8), Vector2(-887.8, -144.8),
	Vector2(-838.6, -146.3), Vector2(-839.0, -126.3), Vector2(-844.2, -125.8), Vector2(-845.2, -113.0),
	Vector2(-848.1, -102.1), Vector2(-876.6, -110.2)]
## The sprint: the centre line of Sir Thomas Longley Road's west side, north to south (data/nav.json).
## The straight runs from z -340 to z -80; after it the road eases left and then bends east.
const SPRINT_LINE := [Vector2(-1031.0, -357.0), Vector2(-1031.0, -339.6), Vector2(-1028.5, -264.8), Vector2(-1026.5, -197.5),
	Vector2(-1025.4, -157.0), Vector2(-1024.2, -115.3), Vector2(-1022.8, -80.3), Vector2(-1022.0, -54.3), Vector2(-1021.2, -24.6),
	Vector2(-1020.0, -5.4), Vector2(-1017.2, 10.6), Vector2(-1015.4, 17.5), Vector2(-1012.6, 26.8), Vector2(-1009.2, 36.2),
	Vector2(-1006.0, 43.9), Vector2(-1001.2, 53.9), Vector2(-996.7, 63.9), Vector2(-994.6, 68.1), Vector2(-991.4, 70.5), Vector2(-989.1, 71.3)]
const START_S := 22.0             # m along SPRINT_LINE to the start line
const LENGTH := 250.0             # m from start line to finish line
const LANE := 1.7                 # m from the centre line to each car
const FROM_HOUR := 21.0
const TO_HOUR := 3.5
const SPAWN_R := 380.0
const DESPAWN_R := 520.0
const BOX_R := 3.2                # m: the player's grid slot
const FACING := 0.6
const STILL := 0.6
const HOLD := 1.5
const COUNT := 3.0
const JUMP := 2.0
const REARM := 15.0
const REACTION := 0.25            # s the rival takes to move after the lights
const RIVAL_BRAKE := 7.0          # m/s2 after the line
const TURBO_LAG := 0.92           # share of full-boost power the rival averages
const AFTER_S := 10.0
const TIMEOUT := 45.0
const OFF_LINE := 80.0            # m from the sprint line: called off
const PRIZE := 40                 # £ for a win, story mode
const PAID_WINS := 3              # wins a night that pay (a quick car could otherwise win one every half minute)
const NOISE_R := 160.0            # m from the meet or the line where noise carries
const LOUD := 0.7                 # exhaust loudness the police hear
const LOUD_REVS := 0.55           # share of the redline
const NUDGE_S := 5.0              # s of noise for one nudge (nitrous counts double)
const NUDGE_MAX_LEVEL := 2        # no nudges at or above this wanted level
const CRIME := "street_racing"    # not in wanted.gd's table, so it weighs as its lightest (6 heat)

## Who turns up: body style, paint (sRGB), the mods that set the stance and the parts that show, a glow
## colour ("" none). A style that is not in CarModel.STYLES is left out (line_up() checks).
const REGULARS := [
	{"style": "tuner", "paint": "#ff5a00", "mods": {"ride": -0.18, "turbo": 3, "exhaust": 3}, "glow": "#ff5a00"},
	{"style": "civic", "paint": "#1ad6c4", "mods": {"ride": -0.12, "turbo": 2, "exhaust": 2}, "glow": ""},
	{"style": "hothatch", "paint": "#b4f000", "mods": {"ride": -0.16, "turbo": 2, "remap": 2, "exhaust": 2}, "glow": "#7dff3a"},
	{"style": "mini", "paint": "#ff2d95", "mods": {"ride": -0.18, "exhaust": 3}, "glow": "#ff2d95"},
	{"style": "gt", "paint": "#3d1466", "mods": {"ride": -0.06, "exhaust": 3, "tyres": 3}, "glow": "#8a4dff"},
	{"style": "coupe", "paint": "#0b0b0d", "mods": {"ride": -0.14, "turbo": 2, "exhaust": 3}, "glow": ""},
	{"style": "golf", "paint": "#f4f4f6", "mods": {"ride": -0.1, "turbo": 3, "exhaust": 1}, "glow": "#2d7dff"},
	{"style": "saloon", "paint": "#c40d1e", "mods": {"ride": -0.18, "remap": 1, "exhaust": 2}, "glow": ""},
	{"style": "wedge", "paint": "#f5c400", "mods": {"ride": -0.03, "exhaust": 3}, "glow": ""},
	{"style": "fiesta", "paint": "#6a00ff", "mods": {"ride": -0.18, "turbo": 1, "exhaust": 3}, "glow": "#6a00ff"},
	{"style": "tuner", "paint": "#e9e9ee", "mods": {"ride": -0.1, "turbo": 2, "tyres": 3, "exhaust": 2}, "glow": ""},
	{"style": "estate", "paint": "#12305c", "mods": {"ride": -0.15, "turbo": 2}, "glow": ""},
]
## Who lines up to race, one a night.
const RIVALS := [
	{"style": "civic", "paint": "#ffd000", "mods": {"ride": -0.08, "turbo": 1, "exhaust": 2}},
	{"style": "hothatch", "paint": "#00a2ff", "mods": {"ride": -0.1, "turbo": 1, "remap": 1, "exhaust": 2}},
	{"style": "fiesta", "paint": "#ff3b1f", "mods": {"ride": -0.12, "turbo": 2, "remap": 2, "tyres": 2}},
	{"style": "coupe", "paint": "#101014", "mods": {"ride": -0.05, "exhaust": 3, "remap": 1}},
	{"style": "tuner", "paint": "#19e36b", "mods": {"ride": -0.1, "turbo": 2, "remap": 2, "tyres": 3, "exhaust": 3}},
	{"style": "gt", "paint": "#7a0c14", "mods": {"ride": -0.05, "exhaust": 3}},
]
## Stand-ins if a rival's or a regular's style is missing from this build.
const FALLBACK_STYLE := "civic"
var game: Node = null
var enabled := true
var story := false
var forced := false               # the meet is on whatever the clock says (tests, a mission)
var night := 0                    # which night it is: goes up by one each noon
var hour := 13.0
var spawned := false
var state := "idle"               # idle, countdown, race, after
var message := ""
var nudges := 0
var wins := 0
var sprints := 0
var race_t := 0.0
var player_s := -1.0
var rival_s := -1.0

var _check_t := 0.0
var _noise := 0.0
var _noise_t := 0.0
var _cars: Array = []             # Node3D
var _rival: Node3D = null
var _rival_def := {}
var _rival_v := 0.0
var _rival_at := 0.0              # m along SPRINT_LINE
var _rival_y := 0.0               # road height at the start line
var _rival_oy := 0.0
var _rival_dy := 0.0              # the road above the mapped ground at the start line (kept along the run)
var _rival_spec: Spec = null
var _rival_mods: Mods = null
var _paid := 0                    # prizes paid on night _paid_night
var _paid_night := -1
var _hold := 0.0
var _armed := true
var _count_t := 0.0
var _count_pos := Vector3.ZERO
var _prev := Vector3.INF
var _after_t := 0.0
var _idle_t := 0.0
var _last_digit := -1
var _unsettled: Array = []        # parked cars not yet stood on the loaded ground
var _glow_tex: Texture2D = null


func setup(g: Node) -> void:
	game = g
	night = int(Time.get_date_dict_from_system().get("day", 1))     # a different night each real day


func set_story_mode(on: bool) -> void:
	story = on


# ---------- when ----------

## Three nights in five.
static func meet_night(n: int) -> bool:
	return posmod(n * 7 + 3, 5) < 3


static func in_hours(h: float) -> bool:
	return h >= FROM_HOUR or h < TO_HOUR


func is_on() -> bool:
	return enabled and (forced or (meet_night(night) and in_hours(hour)))


## The game clock moved to h: a new night starts each noon.
func set_hour(h: float) -> void:
	if hour < 12.0 and h >= 12.0:
		night += 1
	hour = h


func racing() -> bool:
	return state == "countdown" or state == "race"


# ---------- where ----------

static func park_centre() -> Vector2:
	var c := Vector2.ZERO
	for p in CAR_PARK:
		c += p
	return c / float(CAR_PARK.size())


## Point `s` metres along the sprint line, and the direction of travel there.
static func line_at(s: float) -> Array:
	var left := maxf(s, 0.0)
	for k in range(1, SPRINT_LINE.size()):
		var a: Vector2 = SPRINT_LINE[k - 1]
		var b: Vector2 = SPRINT_LINE[k]
		var d := a.distance_to(b)
		if left <= d or k == SPRINT_LINE.size() - 1:
			return [a.lerp(b, clampf(left / d, 0.0, 1.0)), (b - a).normalized()]
		left -= d
	return [SPRINT_LINE[0], Vector2(0, 1)]


static func line_length() -> float:
	var total := 0.0
	for k in range(1, SPRINT_LINE.size()):
		total += (SPRINT_LINE[k] as Vector2).distance_to(SPRINT_LINE[k - 1])
	return total


## The nearside (left) of a direction of travel, x and z.
static func left_of(d: Vector2) -> Vector2:
	return Vector2(d.y, -d.x)


## Where the player lines up (the right-hand lane at the start line) and which way to face.
static func player_slot() -> Array:
	var at := line_at(START_S)
	return [(at[0] as Vector2) - left_of(at[1]) * LANE, at[1]]


## The finish line as a gate: [centre, direction, half width].
static func finish_gate() -> Array:
	var at := line_at(START_S + LENGTH)
	return [at[0], at[1], 8.0]


## Parking spots inside a polygon: [[centre, facing], ...], nose out, along its two longest sides, each clear
## of the edges and at least `gap` metres from the next.
static func bays(poly: Array, gap := 3.3, depth := 3.5) -> Array:
	var packed := PackedVector2Array(poly)
	var edges: Array = []
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		edges.append([a.distance_to(b), a, b])
	edges.sort_custom(func(x, y): return float(x[0]) > float(y[0]))
	var out: Array = []
	for e in edges.slice(0, 2):
		var a: Vector2 = e[1]
		var b: Vector2 = e[2]
		var along := (b - a).normalized()
		var inward := Vector2(-along.y, along.x)
		if not Geometry2D.is_point_in_polygon((a + b) * 0.5 + inward * 1.0, packed):
			inward = -inward
		var s := 4.5
		while s <= float(e[0]) - 4.5:
			var c := a + along * s + inward * depth
			var ok := Geometry2D.is_point_in_polygon(c, packed) and Geometry2D.is_point_in_polygon(c + inward * 2.4, packed) \
				and Geometry2D.is_point_in_polygon(c - inward * 2.4 + along * 0.9, packed) and Geometry2D.is_point_in_polygon(c - inward * 2.4 - along * 0.9, packed)
			if ok:
				for o in out:
					if (o[0] as Vector2).distance_to(c) < gap:
						ok = false
						break
			if ok:
				out.append([c, inward])
			s += gap
	return out


## Tonight's cars: up to `most` of the regulars, a different set and order each night.
static func line_up(n: int, most := 8) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(n * 7919 + 13)
	var pool: Array = REGULARS.duplicate()
	var out: Array = []
	var want := mini(most, 6 + rng.randi_range(0, 2))
	while out.size() < want and not pool.is_empty():
		var d: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		if CarModel.STYLES.has(str(d.style)):
			out.append(d)
	return out


static func rival_for(n: int) -> Dictionary:
	var d: Dictionary = RIVALS[posmod(n, RIVALS.size())]
	if CarModel.STYLES.has(str(d.style)):
		return d
	var alt := d.duplicate()
	alt["style"] = FALLBACK_STYLE
	return alt


## What a rival's car does on the sprint: one tick of speed from its spec and mods (launch grip, then power
## over speed, less drag and rolling resistance).
static func rival_accel(sp: Spec, m: Mods, v: float) -> float:
	var power := sp.power_w() * m.peak_power_mul() * (TURBO_LAG if m.turbo_stage > 0 else 1.0)
	return minf(sp.launch_a, power / (sp.mass * maxf(v, 1.0))) - sp.drag_c() * v * v / sp.mass - 0.13


## Seconds the rival takes from the lights to the finish line.
static func rival_time(def: Dictionary, dt := 1.0 / 120.0) -> float:
	var sp: Spec = Spec.for_style(str(def.style)) as Spec
	var m: Mods = Mods.from_dict(def.get("mods", {})) as Mods
	var t := REACTION
	var v := 0.0
	var s := 0.0
	while s < LENGTH and t < 120.0:
		var before := s
		v = maxf(0.0, v + rival_accel(sp, m, v) * dt)
		s += v * dt
		if s >= LENGTH:
			return t + dt * (LENGTH - before) / maxf(s - before, 0.000001)
		t += dt
	return t


static func rival_name(def: Dictionary) -> String:
	var sp: Spec = Spec.for_style(str(def.style)) as Spec
	var m: Dictionary = def.get("mods", {})
	var bits := PackedStringArray()
	if int(m.get("turbo", 0)) > 0:
		bits.append("stage %d turbo" % int(m.turbo))
	if int(m.get("remap", 0)) > 0:
		bits.append("mapped")
	if bits.is_empty() and int(m.get("exhaust", 0)) > 0:
		bits.append("straight-piped")
	return sp.display_name + ("" if bits.is_empty() else ", " + ", ".join(bits))


# ---------- the sprint ----------

## A mission is on, a time trial is running or the tuning overlay is up: no sprint starts then.
func busy() -> bool:
	if game == null:
		return false
	var tt = game.get("time_trials")
	if tt is Node and is_instance_valid(tt) and tt.has_method("running") and tt.running():
		return true
	var tu = game.get("tuning")
	if tu is Node and is_instance_valid(tu) and tu.get("is_open") == true:
		return true
	var ms = game.get("missions")
	if ms == null:
		return false
	var a = ms.get("active")
	return a is Dictionary and not (a as Dictionary).is_empty()


## One physics tick with the player's car at xf doing speed (m/s).
func step(xf: Transform3D, speed: float, dt: float, driving := true) -> void:
	if not spawned:
		return
	var pos := xf.origin
	match state:
		"idle":
			_idle_t -= dt
			if _idle_t <= 0.0:
				_idle_step(xf, speed, 0.1 - _idle_t, driving)
				_idle_t = 0.1
		"countdown":
			if not driving:
				_call_off("Sprint called off")
			elif pos.distance_to(_count_pos) > JUMP:
				_call_off("Jumped the start")
			else:
				_count_t -= dt
				var digit := ceili(_count_t)
				if digit != _last_digit and digit > 0:
					_last_digit = digit
					_say(str(digit))
				if _count_t <= 0.0001:
					state = "race"
					race_t = maxf(-_count_t, 0.0)
					player_s = -1.0
					rival_s = -1.0
					_prev = pos
					_say("GO")
					sprint_started.emit(rival_name(_rival_def))
		"race":
			_race_step(pos, dt, driving)
		"after":
			_move_rival(dt)
			_after_t -= dt
			# back to the line once it has pulled up (or after a long while, come what may)
			if _after_t <= 0.0 and (_rival_v < 0.1 or _after_t < -15.0):
				_reset_rival()
				state = "idle"
	_prev = pos


func _idle_step(xf: Transform3D, speed: float, dt: float, driving: bool) -> void:
	var slot := player_slot()
	var p := Vector2(xf.origin.x, xf.origin.z)
	var d := p.distance_to(slot[0])
	if d > REARM:
		_armed = true
	var f3 := xf.basis.z
	var facing := Vector2(f3.x, f3.z).normalized().dot(slot[1])
	if not driving or not _armed or d > BOX_R or facing < FACING or busy():
		_hold = 0.0
		return
	if speed > STILL:
		_hold = 0.0
		_say("Sprint against the %s\nHold still on the line" % rival_name(_rival_def))     # in one line it ran under the minimap
		return
	_hold += dt
	if _hold >= HOLD:
		_hold = 0.0
		begin(xf.origin)


## Start the countdown with the player's car at pos (the grid slot does this; tests call it).
func begin(pos: Vector3) -> bool:
	if not spawned or racing():
		return false
	_reset_rival()
	state = "countdown"
	_count_t = COUNT
	_count_pos = pos
	_last_digit = -1
	_prev = pos
	sprints += 1
	return true


func _race_step(pos: Vector3, dt: float, driving: bool) -> void:
	var rival_before := _rival_at
	_move_rival(dt)
	var fin := START_S + LENGTH
	if rival_s < 0.0 and _rival_at >= fin:
		rival_s = race_t + dt * (fin - rival_before) / maxf(_rival_at - rival_before, 0.000001)
	if player_s < 0.0 and _prev.is_finite():
		var g := finish_gate()
		var c: Vector2 = g[0]
		var gd: Vector2 = g[1]
		var da := (Vector2(_prev.x, _prev.z) - c).dot(gd)
		var db := (Vector2(pos.x, pos.z) - c).dot(gd)
		if da <= 0.0 and db > 0.0:
			var f := -da / (db - da)
			var hit := Vector2(_prev.x, _prev.z).lerp(Vector2(pos.x, pos.z), f)
			if absf((hit - c).dot(Vector2(-gd.y, gd.x))) <= float(g[2]):
				player_s = race_t + dt * f
	race_t += dt
	if player_s >= 0.0 and (rival_s >= 0.0 or race_t > player_s + 0.05):
		_result()
		return
	if rival_s >= 0.0 and race_t > rival_s + 6.0:
		_result()          # the rival is long gone
		return
	if not driving:
		_call_off("Sprint called off")
		return
	var here := Vector2(pos.x, pos.z)
	var off := INF
	for k in range(1, SPRINT_LINE.size()):
		off = minf(off, here.distance_to(Geometry2D.get_closest_point_to_segment(here, SPRINT_LINE[k - 1], SPRINT_LINE[k])))
	if off > OFF_LINE or race_t > TIMEOUT:
		_call_off("Sprint called off")


func _result() -> void:
	var total := rival_time(_rival_def)
	var rs := rival_s if rival_s >= 0.0 else total
	var won := player_s >= 0.0 and player_s < rs
	rival_s = rs
	var line := ""
	if won:
		wins += 1
		line = "You took the %s by %.2f s" % [rival_name(_rival_def), rs - player_s]
		if story:
			if _paid_night != night:
				_paid_night = night
				_paid = 0
			var ms = game.get("missions") if game != null else null
			if _paid >= PAID_WINS:
				line += "\nNobody is putting money up any more tonight"
			elif ms is Node and ms.has_method("_set_money") and ms.has_method("money"):
				_paid += 1
				ms._set_money(int(ms.money()) + PRIZE)
				line += ". £%d" % PRIZE
	elif player_s >= 0.0:
		line = "The %s had you by %.2f s" % [rival_name(_rival_def), player_s - rs]
	else:
		line = "The %s is gone" % rival_name(_rival_def)
	_say(line)
	state = "after"
	_after_t = AFTER_S
	_armed = false
	var at := line_at(START_S + LENGTH)
	_nudge(Vector3((at[0] as Vector2).x, _rival_y, (at[0] as Vector2).y), "sprint")
	sprint_finished.emit(won, player_s, rs)


func _call_off(reason: String) -> void:
	state = "idle"
	_armed = false
	_hold = 0.0
	_reset_rival()
	_say(reason)
	sprint_called_off.emit(reason)


## The rival along the line: off the mark after its reaction time, flat out to the finish, then braking to
## stop before the bend.
func _move_rival(dt: float) -> void:
	if _rival_def.is_empty():
		return
	if _rival_spec == null or _rival_mods == null:
		# once a rival, not once a tick
		_rival_spec = Spec.for_style(str(_rival_def.style)) as Spec
		_rival_mods = Mods.from_dict(_rival_def.get("mods", {})) as Mods
	var sp := _rival_spec
	var m := _rival_mods
	var fin := START_S + LENGTH
	if _rival_at < fin and (state == "race" or state == "after"):
		# beaten or not, it runs on to the line
		if race_t + dt > REACTION:
			_rival_v = maxf(0.0, _rival_v + rival_accel(sp, m, _rival_v) * dt)
	else:
		_rival_v = maxf(0.0, _rival_v - RIVAL_BRAKE * dt)
	var room := line_length() - 8.0 - _rival_at
	if _rival_at >= fin:
		_rival_v = minf(_rival_v, sqrt(maxf(2.0 * RIVAL_BRAKE * room, 0.0)))
	_rival_at += _rival_v * dt
	_place_rival()


func _reset_rival() -> void:
	_rival_v = 0.0
	_rival_at = START_S
	_place_rival()


func _place_rival() -> void:
	if _rival == null or not is_instance_valid(_rival):
		return
	var at := line_at(_rival_at)
	var d: Vector2 = at[1]
	var p: Vector2 = (at[0] as Vector2) + left_of(d) * LANE
	var f := Vector3(d.x, 0.0, d.y)
	# the road is not dead level over 300 m: the car keeps to the ground's rise and fall from the start line
	var y := Terrain.ground(p.x, p.y) + _rival_dy
	_rival.global_transform = Transform3D(Basis.looking_at(-f, Vector3.UP), Vector3(p.x, y + _rival_oy, p.y))


# ---------- the police ----------

## The player's car made a noise near the meet for dt seconds (nitrous counts double).
func hear(c: Node, dt: float) -> void:
	if c == null or not spawned:
		return
	var on_gas := bool(c.get("nos_active"))
	var sp = c.get("spec")
	var red := float(sp.redline_rpm) if sp != null else 6500.0
	var loud := c.get("exhaust_loudness") != null and float(c.get("exhaust_loudness")) >= LOUD \
		and float(c.get("rpm")) > red * LOUD_REVS and float(c.get("throttle_in")) > 0.4
	if on_gas:
		_noise += dt * 2.0
	elif loud:
		_noise += dt
	else:
		_noise = maxf(0.0, _noise - dt * 0.25)
	if _noise >= NUDGE_S:
		_noise = 0.0
		_nudge((c as Node3D).global_position, "nitrous" if on_gas else "exhaust")


func _nudge(pos: Vector3, why: String) -> void:
	var w = game.get("wanted") if game != null else null
	if w == null or not is_instance_valid(w) or not w.has_method("report"):
		return
	if int(w.get("level")) >= NUDGE_MAX_LEVEL:
		return
	w.report(CRIME, pos)
	nudges += 1
	police_nudged.emit(why)


# ---------- the game around it ----------

func _car() -> Node3D:
	if game == null:
		return null
	var c = game.get("car")
	return c if c is Node3D and is_instance_valid(c) else null


func _driving() -> bool:
	var ce = game.get("car_entry") if game != null else null
	if ce != null and ce.has_method("driving"):
		return ce.driving() and not (ce.has_method("in_boat") and ce.in_boat())
	return true


func _say(t: String) -> void:
	message = t
	if game != null and game.has_method("_message"):
		game.call("_message", t)


func _physics_process(dt: float) -> void:
	if not spawned or game == null or game.get("playing") == false or game.get("waiting_spawn") == true:
		return          # (or the loading screen is still up: put down on the slot, the countdown would run behind it)
	var c := _car()
	if c == null:
		return
	var speed := (c as RigidBody3D).linear_velocity.length() if c is RigidBody3D else 0.0
	step(c.global_transform, speed, dt, _driving())


func _process(dt: float) -> void:
	if game == null:
		return
	_check_t -= dt
	if _check_t <= 0.0:
		_check_t = 0.5
		var dn = game.get("daynight")
		if dn != null and dn.get("hour") != null:
			set_hour(float(dn.hour))
		var c := _car()
		if c != null and game.get("playing") != false:
			update(c.global_position)
			_settle()
	if spawned:
		_noise_t += dt
		if _noise_t >= 0.25:
			var c2 := _car()
			if c2 != null and _driving() and _near_meet(c2.global_position, NOISE_R):
				hear(c2, _noise_t)
			_noise_t = 0.0


func _near_meet(pos: Vector3, r: float) -> bool:
	var p := Vector2(pos.x, pos.z)
	if p.distance_to(park_centre()) < r:
		return true
	return p.distance_to(line_at(START_S)[0]) < r or p.distance_to(line_at(START_S + LENGTH)[0]) < r


## Bring the meet in or take it away for a player at pos (twice a second; tests call it).
func update(pos: Vector3) -> void:
	var on := is_on()
	if not spawned and on and _near_meet(pos, SPAWN_R):
		_spawn(pos.y)
	elif spawned and not racing() and (not on or not _near_meet(pos, DESPAWN_R)):
		clear()


## Take everything away (a teleport, the menu, the morning).
func clear() -> void:
	var was := spawned
	for n in _cars:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_cars.clear()
	_unsettled.clear()
	if _rival != null and is_instance_valid(_rival):
		_rival.queue_free()
	_rival = null
	spawned = false
	state = "idle"
	_hold = 0.0
	_noise = 0.0
	_prev = Vector3.INF
	if was:
		meet_ended.emit()


func get_map_marker() -> Dictionary:
	if not is_on():
		return {}
	return {"pos": park_centre(), "label": NAME, "color": MAP_COLOUR, "goal": false}


# ---------- the cars ----------

func _world() -> Node:
	return game if game is Node3D else self


func _spawn(_hint_y: float) -> void:
	spawned = true
	var spots := bays(CAR_PARK)
	var cars := line_up(night)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(night * 31 + 5)
	for i in mini(cars.size(), spots.size()):
		var pick := rng.randi_range(0, spots.size() - 1)
		var spot: Array = spots.pop_at(pick)
		var p: Vector2 = spot[0]
		var d: Vector2 = spot[1]
		_cars.append(_make_car(cars[i], Vector3(p.x, Terrain.ground(p.x, p.y), p.y), d, false))
	_unsettled = _cars.duplicate()
	_rival_def = rival_for(night)
	var at := line_at(START_S)
	var rp: Vector2 = (at[0] as Vector2) + left_of(at[1]) * LANE
	_rival_y = _road_y(rp, _hint_y)
	_rival_dy = _rival_y - Terrain.ground(rp.x, rp.y)
	_rival_spec = null
	_rival_mods = null
	_rival = _make_car(_rival_def, Vector3(rp.x, _rival_y, rp.y), at[1], true)
	_reset_rival()
	state = "idle"
	_armed = true
	_say("Night meet tonight. Sprint start: Sir Thomas Longley Road")
	meet_started.emit()


## The meet is set out from a long way off, when its ground may not be loaded, and the car park's lanes lie above the bare
## ground: each parked car is stood on what is really under its wheels, tilted with it, as soon as that is there.
func _settle() -> void:
	if _unsettled.is_empty() or not (game is Node3D):
		return
	# roads are only found on a tile whose every piece of ground is in
	if game.has_method("nearest_road") and (game.nearest_road(park_centre(), 2) as Dictionary).is_empty():
		return
	var space := (game as Node3D).get_world_3d().direct_space_state
	var skip: Array[RID] = []
	for n in _cars:
		skip.append((n as CollisionObject3D).get_rid())
	for i in range(_unsettled.size() - 1, -1, -1):
		var car: Node3D = _unsettled[i]
		var half: Vector2 = car.get_meta(&"stance")
		var pts: Array[Vector3] = []
		for c: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var f := car.global_basis.z
			var flat := Vector3(f.x, 0.0, f.z).normalized()
			var p := car.global_position + Vector3(flat.z, 0.0, -flat.x) * half.x * c.x + flat * half.y * c.y
			var ground := Terrain.ground(p.x, p.z)
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, ground + 0.8, p.z), Vector3(p.x, ground - 0.8, p.z), Layers.SOLID)
			q.exclude = skip
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				break
			pts.append(hit.position)
		if pts.size() < 4:
			continue
		var fwd := (pts[0] + pts[1] - pts[2] - pts[3]).normalized()
		var side := (pts[0] + pts[2] - pts[1] - pts[3]).normalized()
		var up := fwd.cross(side).normalized()
		var mid := (pts[0] + pts[1] + pts[2] + pts[3]) * 0.25
		car.global_transform = Transform3D(Basis(up.cross(fwd).normalized(), up, fwd), mid + up * float(car.get_meta(&"origin_y")))
		_unsettled.remove_at(i)


func _road_y(p: Vector2, hint_y: float) -> float:
	if game != null and game.has_method("nearest_road"):
		var n: Dictionary = game.nearest_road(p, 1, true, hint_y)
		if not n.is_empty() and float(n.d) < 8.0:
			return float(n.h)
	return Terrain.ground(p.x, p.y)


## One show car on the ground at `at`, nose along `dir`. moving: the rival (a body that can be driven along
## the line and still pushes the player's car); otherwise a parked car with a fixed box.
func _make_car(def: Dictionary, at: Vector3, dir: Vector2, moving: bool) -> Node3D:
	var style := str(def.style)
	var sp: Spec = Spec.for_style(style) as Spec
	var m: Mods = Mods.from_dict(def.get("mods", {})) as Mods
	var made: Dictionary = ShowCar.make(style, Color.html(str(def.paint)).srgb_to_linear(), m.drop(sp), deg_to_rad(m.camber_deg(sp)), true)
	var body: Node3D = made.root
	CarModel.set_lights(made.parts, true)
	CarModel.fit_parts(made.parts, m.turbo_stage, m.exhaust)      # big tailpipes, an intercooler
	var holder: PhysicsBody3D
	if moving:
		var ab := AnimatableBody3D.new()
		ab.sync_to_physics = false
		ab.collision_layer = Layers.CARS
		ab.collision_mask = Layers.TRAFFIC_MASK
		holder = ab
		_rival_oy = float(made.origin_y)
	else:
		var sb := StaticBody3D.new()
		sb.collision_layer = Layers.WORLD
		sb.collision_mask = Layers.STATIC_MASK
		holder = sb
	holder.name = "MeetCar_" + style
	var half: Vector3 = made.half
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(half.x * 2.0, half.y - 0.25, half.z * 2.0)
	cs.shape = box
	cs.position.y = 0.25 + (half.y - 0.25) * 0.5
	holder.add_child(cs)
	holder.add_child(body)
	var glow := str(def.get("glow", ""))
	if glow != "":
		# light thrown on the ground whatever its shape (a flat sheet cut in and out of the bumps)
		var under := Decal.new()
		under.size = Vector3(half.x * 2.0 + 1.6, 0.5, half.z * 2.0 + 1.4)
		under.texture_emission = _glow_texture()
		under.modulate = Color.html(glow)
		under.emission_energy = 1.6
		under.albedo_mix = 0.0
		under.upper_fade = 0.05
		under.lower_fade = 0.05
		under.distance_fade_enabled = true
		under.distance_fade_begin = 90.0
		under.distance_fade_length = 30.0
		under.position.y = -0.1 - float(made.origin_y)
		holder.add_child(under)
	holder.set_meta(&"stance", Vector2(sp.wheel_x, (sp.wheel_z_front + sp.wheel_z_rear) * 0.5))
	holder.set_meta(&"origin_y", float(made.origin_y))
	_world().add_child(holder)
	var f := Vector3(dir.x, 0.0, dir.y)
	holder.global_transform = Transform3D(Basis.looking_at(-f, Vector3.UP), at + Vector3(0.0, float(made.origin_y), 0.0))
	return holder


## A soft-edged block of light: full under the car, nothing at the rim.
func _glow_texture() -> Texture2D:
	if _glow_tex == null:
		var img := Image.create(32, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 32:
				var d := Vector2(maxf(absf(x - 15.5) / 16.0 - 0.45, 0.0) / 0.55, maxf(absf(y - 31.5) / 32.0 - 0.65, 0.0) / 0.35).length()
				var v := pow(clampf(1.0 - d, 0.0, 1.0), 1.6)
				img.set_pixel(x, y, Color(v, v, v, v))
		_glow_tex = ImageTexture.create_from_image(img)
	return _glow_tex
