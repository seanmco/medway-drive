extends Node
## Armed police (2.2, docs/PLAN_2_2_OPEN_WORLD.md section 1, levels 4 and 5), on top of scripts/police.gd.
##
## - Armed response cars ("response" units, levels 4 and 5): once such a unit sees the player within DEPLOY_R and he
##   is slow or on foot, it stops and two officers get out. They shout first (WARN_T s before that crew's first shot),
##   go to the far side of their car or behind an open front door, crouch, stand up to aim (REACT s, he can be seen
##   doing it), fire one burst of BURST rounds, and crouch again. At most SHOOTERS[level] officers aim or fire at
##   once, whatever the number out. Every shot is a weapons.gd ray (walls, cars and people in the way stop it), and
##   no officer aims without a clear line of his own. They never go more than their car's length from it.
## - They aim at the player on foot, or at the car he drives: about half the bursts at a tyre. A round that passes
##   through a wheel bursts it through tyre_damage's burst(wheel_index), at most one every TYRE_GAP s and TYRES_MAX in
##   a chase; one that hits the body does CAR_DAMAGE points. Nobody inside a car is hurt by a shot.
## - They stop at once when the player gives up (surrendering()): on foot with no weapon in hand, or in a car, standing
##   still for GIVE_UP_T s while officers have him in sight. One officer then walks over and arrests him through
##   police.gd's own bust. At level 0 (busted, escaped) they go back to their car and it drives off.
## - Shooting back uses the ordinary rules: the bodies are on PEOPLE | SHOTS with take_hit(), OFFICER_HP points,
##   weapons.gd reports a "kill". An open door takes most of the harm of a low shot from the front. A car the player
##   drives into an officer knocks him down.
## - Armoured vans ("van" units, level 5): slower (VAN_CAP) and slow to pick up. A van drives to a side road ahead of
##   the player and stops across its mouth (never on the road the player is on), then joins the chase again once he
##   has gone by. Found a player standing, its two officers get out like the others.
## - Cool down: getting into a different car, or a respray, while nobody has seen the player for UNSEEN_T s lowers the
##   level: COOL_CAR steps for a car, COOL_RESPRAY for a respray. A car the police already know does not count.
##
## API
##   setup(game)                          after police and weapons; reads game.police, wanted, weapons, traffic, car,
##                                        player, car_entry, nav, cam, ragdolls, garage; car.tyres (all optional)
##   next_kind(level) -> String           what police.gd sends next: "patrol", "response" or "van"
##   style_for(kind) -> String            the CarModel style to ask the traffic for
##   unit_spawned(unit, kind)             police.gd made this unit
##   controls(unit) -> bool               this module is driving that unit; police.gd leaves its state alone
##   cap_for(unit, cap) -> float          the unit's speed cap (vans are slower)
##   active() -> bool                     officers are out
##   sees_player() -> bool                an officer has him in sight
##   surrendering() -> bool               the player has given up
##   note_car_changed(how) -> bool        "respray" or "car": the cool-down rule; true if the level fell
##   in_view(pos, reach) -> bool          the camera could see something put at pos
##   officer_count(), clear()
## Signals: radio(line) for the radio sounds ("armed_deployed", "suspect_in_sight", "officer_down",
##   "suspect_surrendered", "van_blocking", "tyre_hit"), officer_shout(pos, line) ("armed_police", "stay_there"),
##   surrendered(on), tyre_shot(wheel), cooled_down(how, level). Shots are heard through weapons.shot as usual.
##
## Models: assets/models/pol_response.glb and pol_van.glb with _lod1 and _lod2 (docs/POLICE_MODELS.md)
## on the suv and van; their beacons follow police.gd's light bar. Not there: the plain bodies with its livery.
## Cost: nothing below level 4 (no process at all). At 4 and 5: ten looks a second with one ray an officer.
## Integration: docs/INTEGRATE_2_2.md "Armed police and helicopter". Test: tools/police_armed_test.gd

const Layers = preload("res://scripts/layers.gd")
const Figure = preload("res://scripts/figure.gd")
const CW = preload("res://scripts/car_weapons.gd")

signal radio(line: String)
signal officer_shout(pos: Vector3, line: String)
signal surrendered(on: bool)
signal tyre_shot(wheel: int)
signal cooled_down(how: String, level: int)

const ARMED_LEVEL := 4
const VAN_LEVEL := 5
const RESPONSE_UNITS := 2
const VAN_UNITS := 2
const MODELS := {"response": "res://assets/models/pol_response.glb", "van": "res://assets/models/pol_van.glb"}
const STYLES := {"patrol": "police", "response": "suv", "van": "van"}
const LOD_AT := [25.0, 80.0]  # m: pol_<kind>_lod1.glb from here, _lod2.glb from there
const TICK := 0.1
const MAX_OFFICERS := 6
const CREW := 2

# ---- getting out, going back ----
const DEPLOY_R := 34.0        # m: a unit this near a slow player stops and its officers get out
const DEPLOY_V := 6.0         # m/s: ... the player slower than this
const GETOUT_T := 0.8
const RUN := 3.8
const WALK := 1.8
const LOSE_R := 75.0          # m: farther off than this they go back to the car
const LOSE_T := 7.0           # s: ... or unseen this long
const DRIVE_OFF_V := 9.0      # m/s: ... or driving off this fast, DRIVE_OFF_R m away
const DRIVE_OFF_R := 45.0
const MOUNT_T := 12.0         # s: back in the car by then
const EMPTY_R := 80.0         # m: a car left with no crew goes this far off, unseen, under level 4
const STANDOFF := 14.0        # m an ordinary unit keeps from an armed player on foot (police.gd _keep_gap)

# ---- shooting ----
const WEAPON := "carbine"
const SHOOTERS := [0, 0, 0, 0, 2, 3]
const BLIND_COST := 0.5
const FIRE_R := 60.0          # m
const WARN_T := 2.5           # s from the first shout to the crew's first shot
const REACT := Vector2(0.65, 1.05)      # s standing and aiming before a burst
const REST := Vector2(1.7, 3.0)         # s crouched between bursts
const BURST := 3
const ROUND_GAP := 0.15
const SPREAD := 1.5           # deg on top of the weapon's own
const SPREAD_SPEED := 0.3     # deg more for each m/s the target moves
const SPREAD_CAR := 0.06      # ... for a car
const AIM_LAG := 0.18         # s: they aim at where he was
const AIM_LAG_CAR := 0.05     # ... for a car, which is easier to lead
const CAR_DAMAGE := 2.5
const TYRE_SHARE := 0.5
const TYRE_GAP := 6.0
const TYRES_MAX := 2
const OFFICER_HP := 100.0
const DOOR_KEEPS := 0.4       # share of the harm that comes through an open door

# ---- giving up ----
const GIVE_UP_T := 1.5
const GIVE_UP_V := 0.4        # m/s
const RESUME_V := 1.2
const ARREST_R := 1.6
const ARREST_T := 2.0
const RUN_OVER_V := 3.0

# ---- vans ----
const VAN_CAP := 0.72
const VAN_TOP := 19.0         # m/s
const VAN_ACC := 1.5          # m/s2
const VAN_IN := 11.0          # m up the side road from the junction
const VAN_AHEAD := [60.0, 95.0, 130.0]
const VAN_PASSED := 220.0
const VAN_THINK := 2.0

# ---- cooling down ----
const UNSEEN_T := 3.0
const COOL_CAR := 1
const COOL_RESPRAY := 2
const COOL_GAP := 20.0        # s between two of them

enum St { OFF, GETOUT, MOVE, COVER, AIM, FIRE, ARREST, RETURN, DOWN }


## One officer: the body weapons.gd hits, and everything that is remembered about him.
class Officer extends CharacterBody3D:
	var owner_node: Node = null
	var fig: Node3D = null
	var gun: MeshInstance3D = null
	var cap: CapsuleShape3D = null
	var cs: CollisionShape3D = null
	var st := 0
	var t := 0.0
	var hp := 100.0
	var car: TrafficCar = null
	var side := 1.0               # the side of the car he got out of (+1 the car's left)
	var slot := Vector2.ZERO      # his cover, in the car's own space (x, z)
	var at_door := false
	var low := false
	var wait := 0.0
	var rounds := 0
	var wheel := -1
	var blind := 0
	var clear := false
	var bust_t := 0.0
	var warned := 0.0             # when his crew shouted (_clock)
	var gy_t := 0

	func take_hit(damage: float, pos: Vector3, dir: Vector3, shooter: Node) -> bool:
		if shooter is Officer:
			return false
		return owner_node != null and owner_node._on_officer_hit(self, damage, pos, dir)


var game: Node = null
var enabled := true
var shots := 0
var hits_player := 0
var car_hits := 0
var tyres := 0
var deployments := 0

var _rng := RandomNumberGenerator.new()
var _pool: Array[Officer] = []
var _on := 0                       # officers in the world, DOWN ones too
var _q := PhysicsRayQueryParameters3D.new()
var _ex_foot: Array[RID] = []
var _tick_t := 0.0
var _clock := 0.0
var _level := 0
var _pp := Vector3.ZERO
var _pprev := Vector3.INF
var _pv := Vector3.ZERO            # the player's velocity, from where he is
var _foot := false
var _ride := false            # he is in an aircraft or a boat: they never shoot at it
var _away := false            # ... and no car can follow him (police.gd out_of_reach())
var _still := 0.0
var _giving_up := false
var _sees := false
var _unseen := 0.0
var _tyre_at := -100.0
var _van_t := 0.0
var _hot := {}                     # looks of the cars the police know
var _cool_at := -100.0
var _was_wanted := false
var _scenes := {}                  # kind -> [PackedScene], nearest first
var _spare := {}                   # kind -> [Node3D] made and not in use
var _dressed := {}                 # TrafficCar id -> {"node", "kind", "hidden", "bar", "left", "right", "doors"}


func setup(g: Node) -> void:
	game = g
	_rng.randomize()
	_q.collision_mask = Layers.SHOT_MASK | Layers.PEOPLE
	set_physics_process(false)
	for k in MODELS:
		var list := []
		for tail in ["", "_lod1", "_lod2"]:
			var path := String(MODELS[k]).replace(".glb", tail + ".glb")
			if ResourceLoader.exists(path) and (tail == "" or not list.is_empty()):
				list.append(load(path))
		_scenes[k] = list
		_spare[k] = [] if list.is_empty() else [_make_model(k)]
	var w = _sys("wanted")
	if w != null:
		w.level_changed.connect(_on_level)
		w.crime.connect(func(_k: String, _p: Vector3) -> void: _know_car())
	var tr = _sys("traffic")
	if tr != null and tr.has_signal("car_pooled"):
		tr.car_pooled.connect(_undress)
	var ce = _sys("car_entry")
	if ce != null and ce.has_signal("entered"):
		ce.entered.connect(func(_c: Node) -> void: note_car_changed("car"))
	var ga = _sys("garage")
	if ga != null:
		hook_garage(ga)


## garage.gd is made after this module in main.gd: call this once it exists.
func hook_garage(ga: Node) -> void:
	if ga.has_signal("car_taken"):
		ga.car_taken.connect(func(_s: String) -> void: note_car_changed("car"))
	if ga.has_signal("resprayed"):
		ga.resprayed.connect(func() -> void: note_car_changed("respray"))


func _sys(n: String) -> Variant:
	return game.get(n) if game != null else null


# ---------- for police.gd ----------

func next_kind(level: int) -> String:
	if not enabled or level < ARMED_LEVEL:
		return "patrol"
	if _count_kind("response") < RESPONSE_UNITS:
		return "response"
	if level >= VAN_LEVEL and _count_kind("van") < VAN_UNITS:
		return "van"
	return "patrol"


func style_for(kind: String) -> String:
	return STYLES.get(kind, "police")


func unit_spawned(u: Dictionary, kind: String) -> void:
	u["kind"] = kind
	u["armed"] = ""
	var c: TrafficCar = u.car
	if kind == "van":
		c.acc_up = VAN_ACC
	if kind != "patrol":
		_dress(c, kind, u.get("bar"))


func controls(u: Dictionary) -> bool:
	return String(u.get("armed", "")) != ""


func cap_for(u: Dictionary, cap: float) -> float:
	return minf(cap * VAN_CAP, VAN_TOP) if String(u.get("kind", "")) == "van" else cap


func active() -> bool:
	for o in _pool:
		if o.st != St.OFF and o.st != St.DOWN:
			return true
	return false


func sees_player() -> bool:
	return _sees


func surrendering() -> bool:
	return _giving_up


func officer_count() -> int:
	var n := 0
	for o in _pool:
		if o.st != St.OFF and o.st != St.DOWN:
			n += 1
	return n


func in_view(pos: Vector3, reach := 300.0) -> bool:      # police.gd's SPAWN_MAX and the camera's own distance
	var cam = _sys("cam")
	if not (cam is Camera3D) or not (cam as Camera3D).is_inside_tree():
		return false
	var c := cam as Camera3D
	return c.global_position.distance_to(pos) < reach and c.is_position_in_frustum(pos + Vector3.UP)


## Everybody away (menu, teleport). Units are police.gd's to clear.
func clear() -> void:
	for o in _pool:
		_off(o)
	for u in _units():
		u["armed"] = ""
	_sees = false
	_giving_up = false
	_pprev = Vector3.INF
	_still = 0.0
	_unseen = 0.0
	_sleep_or_wake()


func _units() -> Array:
	var p = _sys("police")
	return p.units if p != null else []


func _count_kind(k: String) -> int:
	var n := 0
	for u in _units():
		if String(u.get("kind", "")) == k and u.state != "leave":
			n += 1
	return n


func _on_level(level: int, _old: int) -> void:
	_level = level
	if level == 0:
		_was_wanted = false
		_hot.clear()
		tyres = 0
	elif not _was_wanted:
		_was_wanted = true
		_know_car()
	_sleep_or_wake()


func _sleep_or_wake() -> void:
	var on: bool = enabled and (_level >= ARMED_LEVEL or _on > 0 or (_level > 0 and not _dressed.is_empty()) or _any_controlled())
	if not on:
		_flash()                    # the beacons as police.gd left them (off), and nothing more to do
	set_physics_process(on)


func _any_controlled() -> bool:
	for u in _units():
		if controls(u):
			return true
	return false


# ---------- the loop ----------

func _physics_process(dt: float) -> void:
	if game == null or game.get("playing") == false:
		return
	var pn := _player()
	if pn == null:
		return
	_clock += dt
	_pp = pn.global_position
	if _pprev != Vector3.INF and dt > 0.0:
		var v := (_pp - _pprev) / dt
		if v.length() > 90.0:
			v = Vector3.ZERO
		_pv = _pv.lerp(v, minf(1.0, dt * 10.0))
	_pprev = _pp
	var dr = _sys("director")
	if dr != null and dr.get("active") == true:      # a scene: they stand where they are, and shout again before they shoot
		for o in _pool:
			if o.st != St.OFF and o.st != St.DOWN:
				o.warned = _clock
				o.bust_t = 0.0
				o.fig.set_motion(0.0, true, 0.0)
		return
	for o in _pool:
		if o.st != St.OFF and o.st != St.DOWN:
			_move(o, dt)
	_tick_t -= dt
	if _tick_t > 0.0:
		return
	_tick_t += TICK
	_tick_t = maxf(_tick_t, 0.0)
	_think(TICK)


func _player() -> Node3D:
	var ce = _sys("car_entry")
	_foot = ce != null and ce.has_method("driving") and not ce.driving() and game.get("player") != null
	_ride = not _foot and ce != null and ce.has_method("in_boat") and ce.in_boat()
	var p = _sys("police")
	_away = _ride and p != null and p.has_method("out_of_reach") and p.out_of_reach()
	if _ride:
		return ce.vehicle
	return game.player if _foot else _sys("car")


func _think(dt: float) -> void:
	_look(dt)
	_give_up(dt)
	_think_units(dt)
	for o in _pool:
		if o.st != St.OFF:
			_think_officer(o, dt)
	_run_over()
	_flash()
	if _level < ARMED_LEVEL:
		_sleep_or_wake()


## One ray an officer: is the line from his standing height to the player clear?
func _look(dt: float) -> void:
	_sees = false
	var space := _space()
	var pbody := _player_body()
	for o in _pool:
		o.clear = false
		if o.st == St.OFF or o.st == St.DOWN or o.st == St.RETURN or o.st == St.GETOUT:
			continue
		if o.global_position.distance_to(_pp) > LOSE_R:
			continue
		o.clear = _line(space, o, pbody)
		if o.clear:
			_sees = true
	if _sees:
		_unseen = 0.0
		var w = _sys("wanted")
		if w != null and _level > 0:
			w.note_seen(_pp)
	else:
		var p = _sys("police")
		_unseen = 0.0 if p != null and p.sees_player() else _unseen + dt


func _line(space: PhysicsDirectSpaceState3D, o: Officer, pbody: CollisionObject3D) -> bool:
	if space == null:
		return false
	var from := o.global_position + Vector3.UP * 1.35
	_ex_foot.clear()
	_ex_foot.append(o.get_rid())
	_q.exclude = _ex_foot
	_q.from = from
	_q.to = _aim_centre()
	var r := space.intersect_ray(_q)
	return r.is_empty() or r.collider == pbody


func _player_body() -> CollisionObject3D:
	return _player() as CollisionObject3D


func _aim_centre() -> Vector3:
	return _pp + Vector3.UP * (1.05 if _foot else 0.8)


func _space() -> PhysicsDirectSpaceState3D:
	if game is Node3D and (game as Node3D).is_inside_tree():
		return (game as Node3D).get_world_3d().direct_space_state
	return get_viewport().world_3d.direct_space_state if get_viewport() != null else null


## Has the player given up? Standing still, no weapon in hand, with an officer looking at him.
func _give_up(dt: float) -> void:
	var v := Vector2(_pv.x, _pv.z).length()
	_still = _still + dt if v < GIVE_UP_V else 0.0
	var was := _giving_up
	if _level <= 0 or _away or not active() or _armed_player():
		_giving_up = false
	elif _giving_up:
		_giving_up = v < RESUME_V
	else:
		_giving_up = _sees and _still >= GIVE_UP_T
	if _giving_up == was:
		return
	surrendered.emit(_giving_up)
	if _giving_up:
		radio.emit("suspect_surrendered")
		var o := _nearest_officer()
		if o != null:
			officer_shout.emit(o.global_position, "stay_there")
	for o in _pool:
		if o.st == St.ARREST and is_instance_valid(o.car):
			_stand(o, true)
			o.st = St.MOVE               # back behind his car before anything else
			_pick_slot(o)
		elif o.st == St.AIM or o.st == St.FIRE or o.st == St.ARREST or o.st == St.COVER:
			_cover(o)                    # from COVER too: a moment's grace when it is off again


func _armed_player() -> bool:
	if _foot:
		var wp = _sys("weapons")
		return wp != null and String(wp.player_weapon) != ""
	if _ride:
		return false
	var cw := CW.of(_sys("car"))
	return cw != null and cw.trigger


func _nearest_officer() -> Officer:
	var best: Officer = null
	var bd := INF
	for o in _pool:
		if o.st == St.OFF or o.st == St.DOWN or o.st == St.RETURN:
			continue
		var d := o.global_position.distance_squared_to(_pp)
		if d < bd:
			bd = d
			best = o
	return best


# ---------- units: stopping, getting out, going back, vans ----------

func _think_units(dt: float) -> void:
	_van_t -= dt
	var plan_vans := _van_t <= 0.0
	if plan_vans:
		_van_t = VAN_THINK
		if _level >= ARMED_LEVEL:
			_make_room()
	var v := Vector2(_pv.x, _pv.z).length()
	var empty: Variant = null
	for u in _units():
		var kind := String(u.get("kind", "patrol"))
		if kind == "patrol" or not is_instance_valid(u.car):
			continue
		var c: TrafficCar = u.car
		var d := c.global_position.distance_to(_pp)
		var mode := String(u.get("armed", ""))
		if mode == "" and _level < ARMED_LEVEL:
			continue
		match mode:
			"":
				if u.state == "chase" and bool(u.sees) and d < DEPLOY_R and (_foot or v < DEPLOY_V) and _anybody_free():
					_take(u, "stop")
				elif kind == "van" and _level >= VAN_LEVEL and plan_vans and not _foot and not _ride and v > DEPLOY_V:
					_plan_van(u)
			"stop":
				c.stop_here()
				if _level < ARMED_LEVEL or _away:
					_give_back(u)
				elif c.speed < 0.3:
					_deploy(u)
			"out":
				if c.mode != "stop":
					c.stop_here()       # level 0: police.gd sent it off; it waits for its officers
				_crew_out(u, d, v)
				if _level < ARMED_LEVEL and d > EMPTY_R and _crew(c) == 0 and not in_view(c.global_position):
					empty = u
			"mount":
				if c.mode != "stop":
					c.stop_here()
				u["armed_t"] = float(u.get("armed_t", 0.0)) + dt
				if _crew(c, true) == 0 or float(u["armed_t"]) > MOUNT_T:
					for o in _pool:
						if o.car == c and o.st == St.RETURN:
							_board(o)
					if int(u.get("aboard", 0)) > 0:
						_give_back(u)
					else:
						u["armed"] = "out"      # shot on their way back: nobody left to drive it
			"van_go", "van_turn", "van_hold":
				_van_step(u, mode, d, dt)
	if empty != null:                 # a car with no crew left, out of sight once it is over: taken away
		var units := _units()
		for i in units.size():
			if is_same(units[i], empty):
				_sys("police")._release_unit(empty)
				units.remove_at(i)
				break


func _take(u: Dictionary, mode: String) -> void:
	u["armed"] = mode
	u["armed_t"] = 0.0
	if String(u.get("sub", "follow")) != "follow":
		u["sub"] = "follow"
	u.state = "armed"
	if mode == "stop":
		(u.car as TrafficCar).stop_here()


## Hand the unit back to police.gd: searching (it goes on to chase by itself), or leaving at level 0.
func _give_back(u: Dictionary) -> void:
	u["armed"] = ""
	var c: TrafficCar = u.car
	var p = _sys("police")
	if p == null:
		return
	if _level <= 0:
		p._go_leave(u)
	else:
		p._go_search(u)
	_doors(c, false)


func _anybody_free() -> bool:
	if _pool.size() < MAX_OFFICERS:
		return true
	for o in _pool:
		if o.st == St.OFF:
			return true
	return false


func _deploy(u: Dictionary) -> void:
	var c: TrafficCar = u.car
	u["aboard"] = 0
	var n := 0
	for k in CREW:
		var o := _obtain()
		if o == null:
			break
		n += 1
		o.car = c
		o.side = -1.0 if k == 0 else 1.0
		o.st = St.GETOUT
		o.t = 0.0
		o.hp = OFFICER_HP
		o.warned = _clock
		o.bust_t = 0.0
		o.blind = 0
		o.at_door = false
		_place(o, _car_point(c, Vector2(o.side * (c.half_w + 0.55), 0.1)))
		_on += 1
		_show(o, true)
	if n == 0:
		_give_back(u)          # nobody free: it goes on as an ordinary unit
		return
	_doors(c, true)
	u["armed"] = "out"
	deployments += 1
	radio.emit("armed_deployed")
	officer_shout.emit(c.global_position + Vector3.UP * 1.5, "armed_police")


## Officers of car c still about (alive); `returning`: only those on their way back.
func _crew(c: TrafficCar, returning := false) -> int:
	var n := 0
	for o in _pool:
		if o.car == c and o.st != St.OFF and o.st != St.DOWN and (not returning or o.st == St.RETURN):
			n += 1
	return n


func _crew_out(u: Dictionary, d: float, v: float) -> void:
	var c: TrafficCar = u.car
	var alive := _crew(c)
	if alive == 0:
		return                    # nobody left to drive it: it stays where it stands
	var back := _level < ARMED_LEVEL or _away or d > LOSE_R or _unseen > LOSE_T \
		or (not _foot and v > DRIVE_OFF_V and d > DRIVE_OFF_R)
	if not back:
		return
	u["armed"] = "mount"
	u["armed_t"] = 0.0
	for o in _pool:
		if o.car == c and o.st != St.OFF and o.st != St.DOWN:
			_stand(o, true)
			o.st = St.RETURN
			o.t = 0.0


## The level went up with ordinary units filling every place: one that is far off and out of view makes way.
func _make_room() -> void:
	var p = _sys("police")
	if p == null or next_kind(_level) == "patrol":
		return
	var units: Array = p.units
	if units.size() < int(p.PER_LEVEL[mini(_level, 5)]):
		return
	for i in range(units.size() - 1, -1, -1):
		var u: Dictionary = units[i]
		if String(u.get("kind", "patrol")) != "patrol" or not is_instance_valid(u.car):
			continue
		var at := (u.car as Node3D).global_position
		if at.distance_to(_pp) > 90.0 and not in_view(at, 400.0):
			p._release_unit(u)
			units.remove_at(i)
			return


## A side road ahead for a van to stand across: a junction about VAN_AHEAD m in front of the player, an arm of it
## that leaves his road at an angle. Never his own road, and one van to a junction.
func _plan_van(u: Dictionary) -> void:
	var nav = _sys("nav")
	if nav == null or not nav.ready:
		return
	var p2 := Vector2(_pp.x, _pp.z)
	var f := Vector2(_pv.x, _pv.z).normalized()
	for ahead in VAN_AHEAD:
		var nd: int = nav.nearest_node(p2 + f * float(ahead))
		if nd < 0:
			continue
		var j: Vector2 = nav.nodes[nd]
		var adj: PackedInt32Array = nav.adj[nd]
		if adj.size() < 3 or (j - p2).dot(f) < 40.0 or j.distance_to(p2 + f * float(ahead)) > 40.0 or _van_at(j):
			continue
		for e in adj:
			var ep: PackedVector2Array = nav.edge_points(e, nd)
			if ep.size() < 2 or int(nav.e_cls[e]) <= 1 or float(nav.e_len[e]) < VAN_IN + 8.0:
				continue
			var dir := (ep[1] - ep[0]).normalized()
			if absf(dir.dot(f)) > 0.6:
				continue
			var spot := j + dir * VAN_IN
			_take(u, "van_go")
			u["van_j"] = j
			var aim := _van_aim(u)
			aim.global_position = Vector3(spot.x, _pp.y, spot.y)
			u["van_spot"] = spot
			u["van_dir"] = dir
			(u.car as TrafficCar).set_chase(aim)
			return


func _van_at(j: Vector2) -> bool:
	for u in _units():
		if controls(u) and u.has("van_j") and (u["van_j"] as Vector2).distance_to(j) < 30.0:
			return true
	return false


func _van_aim(u: Dictionary) -> Node3D:
	return _sys("police")._aim_of(u)


func _van_step(u: Dictionary, mode: String, d: float, dt: float) -> void:
	var c: TrafficCar = u.car
	var spot: Vector2 = u["van_spot"]
	var p := Vector2(c.global_position.x, c.global_position.z)
	var j: Vector2 = u["van_j"]
	var pp2 := Vector2(_pp.x, _pp.z)
	u["armed_t"] = float(u["armed_t"]) + dt
	# he has gone by, gone elsewhere, or got out: back to the chase (or out of the van)
	var v2 := Vector2(_pv.x, _pv.z)
	var gone := pp2.distance_to(j) > VAN_PASSED or (pp2.distance_to(j) > 60.0 and v2.dot((j - pp2).normalized()) < -3.0)
	if _level < VAN_LEVEL or _ride or gone or (mode == "van_go" and float(u["armed_t"]) > 40.0):
		u.erase("van_j")
		_give_back(u)
		return
	if d < DEPLOY_R and (_foot or v2.length() < DEPLOY_V) and c.speed < 0.5 and _unseen < 1.0 and _anybody_free():
		u.erase("van_j")
		_take(u, "stop")
		return
	match mode:
		"van_go":
			if p.distance_to(spot) < 9.5:
				# across the road: steer for a point off to one side until it stands at an angle
				var dir: Vector2 = u["van_dir"]
				var off := Vector2(dir.y, -dir.x) * 14.0
				if off.dot(c.f2) < 0.0:
					off = -off
				var a := _van_aim(u)
				a.global_position = Vector3(p.x + off.x, c.global_position.y, p.y + off.y)
				u["armed"] = "van_turn"
				u["armed_t"] = 0.0
		"van_turn":
			var dr: Vector2 = u["van_dir"]
			if absf(c.f2.dot(dr)) < 0.55 or float(u["armed_t"]) > 2.0:
				c.stop_here()
				u["armed"] = "van_hold"
				radio.emit("van_blocking")


# ---------- officers ----------

func _obtain() -> Officer:
	for o in _pool:
		if o.st == St.OFF:
			return o
	if _pool.size() >= MAX_OFFICERS:
		return null
	var o := Officer.new()
	o.name = "ArmedOfficer%d" % _pool.size()
	o.owner_node = self
	o.collision_mask = 0
	o.collision_layer = 0
	o.cs = CollisionShape3D.new()
	o.cap = CapsuleShape3D.new()
	o.cap.radius = 0.3
	o.cap.height = 1.75
	o.cs.shape = o.cap
	o.cs.position.y = 0.88
	o.add_child(o.cs)
	o.fig = Figure.new()
	o.fig.configure({"cast": "police", "top": "#1a2230", "legs": "#141922", "shoes": "#0b0b0c", "hair": "#2a2018", "height": 1.8})
	o.add_child(o.fig)
	o.gun = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.11, 0.62)
	o.gun.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.05, 0.05, 0.055)
	m.roughness = 0.6
	o.gun.material_override = m
	o.gun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# figure.gd's raised arm is the left one (hold_l, the torch): the gun is carried there
	var hand: Node3D = o.fig.attach("hand_l")
	if hand != null:
		hand.add_child(o.gun)
	else:
		o.fig.add_child(o.gun)
		o.gun.position = Vector3(-0.2, 1.3, -0.35)
	o.visible = false
	add_child(o)
	_pool.append(o)
	return o


func _show(o: Officer, on: bool) -> void:
	o.visible = on
	o.collision_layer = (Layers.PEOPLE | Layers.SHOTS) if on else 0
	if on:
		o.fig.visible = true
		o.fig.play("")
		_stand(o, true)


func _off(o: Officer) -> void:
	if o.st == St.OFF:
		return
	o.st = St.OFF
	o.car = null
	o.clear = false
	_on -= 1
	_show(o, false)


## Back in his car.
func _board(o: Officer) -> void:
	for u in _units():
		if is_same(u.car, o.car):
			u["aboard"] = int(u.get("aboard", 0)) + 1
	_off(o)


func _place(o: Officer, at: Vector3) -> void:
	o.global_position = Vector3(at.x, _ground(at), at.z)
	o.gy_t = 0


func _ground(at: Vector3) -> float:
	var tr = _sys("traffic")
	return tr.ground_at(Vector2(at.x, at.z), at.y) if tr != null else at.y


## A point given in a car's own space (x to its left, z to its nose) on the ground.
static func _car_point(c: TrafficCar, p: Vector2) -> Vector3:
	return c.global_position + Vector3(c.f2.y, 0.0, -c.f2.x) * p.x + Vector3(c.f2.x, 0.0, c.f2.y) * p.y


func _stand(o: Officer, up: bool) -> void:
	o.low = not up
	o.fig.crouch = o.low
	o.fig.hold_l = up and (o.st == St.AIM or o.st == St.FIRE)
	o.cap.height = 1.75 if up else 1.15
	o.cs.position.y = o.cap.height * 0.5 + 0.005


func _cover(o: Officer) -> void:
	o.st = St.COVER
	o.t = 0.0
	o.wait = _rng.randf_range(REST.x, REST.y)
	_stand(o, false)


## The best place round his car against a threat at _pp: behind the body as seen from there, or behind an open front
## door when the car points at the player. Nobody shares one. `not_this`: he saw nothing from there.
func _pick_slot(o: Officer, not_this := Vector2.INF) -> void:
	var c := o.car
	var rel := Vector2(_pp.x - c.global_position.x, _pp.z - c.global_position.z)
	var t := Vector2(rel.dot(Vector2(c.f2.y, -c.f2.x)), rel.dot(c.f2)).normalized()
	var hw := c.half_w
	var hl := c.half_len
	var best := -INF
	for k in 10:
		var sx := 1.0 if k % 2 == 0 else -1.0
		var s := Vector2.ZERO
		var door := false
		match k / 2:
			0:
				s = Vector2(sx * (hw + 0.6), 0.1)
				door = true
			1: s = Vector2(sx * (hw + 0.55), -hl * 0.6)
			2: s = Vector2(sx * hw * 0.75, -(hl + 0.6))
			3: s = Vector2(sx * hw * 0.75, hl + 0.6)
			4: s = Vector2(sx * (hw + 0.38), -(hl + 0.35))      # at a back corner, leaning out past it
		if s.is_equal_approx(not_this):
			continue
		var score := -s.normalized().dot(t)
		if door and t.y > 0.6 and _has_door(c, sx):
			score = 1.05
		else:
			door = false
			if _crosses(s, s + t * 6.0, hw, hl):
				score -= BLIND_COST       # his own car is in the way of anything he could see from there
		score -= 0.04 * s.distance_to(Vector2(o.side * hw, 0.0))
		for q in _pool:
			if q != o and q.car == c and q.st != St.OFF and q.st != St.DOWN and q.slot.distance_to(s) < 0.8:
				score -= 5.0
		if score > best:
			best = score
			o.slot = s
			o.at_door = door
	o.blind = 0


func _think_officer(o: Officer, dt: float) -> void:
	o.t += dt
	if o.st == St.DOWN:
		if o.t > 12.0 and not in_view(o.global_position, 80.0) or o.t > 60.0:
			_off(o)
		return
	var has_car := is_instance_valid(o.car) and o.car.alive
	if not has_car or not _has_unit(o.car):
		# his car has gone or is wrecked: he fights on from beside a wreck, and is taken away once it is over (or
		# the player is far off) and nobody is looking
		if not has_car or _level < ARMED_LEVEL or o.global_position.distance_to(_pp) > LOSE_R:
			if not in_view(o.global_position, 120.0):
				_off(o)
			elif o.st != St.COVER:
				_cover(o)
			return
	match o.st:
		St.GETOUT:
			if o.t >= GETOUT_T:
				o.st = St.MOVE
				_pick_slot(o)
		St.COVER:
			if _giving_up:
				if o == _nearest_officer():
					o.st = St.ARREST
					o.bust_t = 0.0
					_stand(o, true)
				return
			if o.t < o.wait:
				return
			if not o.clear:
				o.t = o.wait - 0.5
				o.blind += 1
				if o.blind >= 5 and _unseen < LOSE_T:
					o.st = St.MOVE
					_pick_slot(o, o.slot)
				return
			o.blind = 0
			if _may_shoot(o):
				o.st = St.AIM
				o.t = 0.0
				o.wait = _rng.randf_range(REACT.x, REACT.y)
				_choose_target(o)
				_stand(o, true)
		St.AIM:
			if not o.clear:
				_cover(o)
			elif o.t >= o.wait:
				o.st = St.FIRE
				o.rounds = BURST
				o.wait = 0.0
				o.t = 0.0
		St.FIRE:
			if not o.clear or _level < ARMED_LEVEL:
				_cover(o)


func _has_unit(c: TrafficCar) -> bool:
	for u in _units():
		if is_same(u.car, c):
			return true
	return false


func _may_shoot(o: Officer) -> bool:
	if _giving_up or _ride or _level < ARMED_LEVEL or _clock - o.warned < WARN_T:
		return false
	if o.global_position.distance_to(_pp) > FIRE_R:
		return false
	var wp = _sys("weapons")
	if wp == null or not wp.enabled or (_foot and float(wp.player_hp) <= 0.0):
		return false
	if _foot and game.player.get("control_enabled") == false:
		return false                    # a scene, or getting into a car: he can do nothing about it
	if not _foot and (CW.is_wrecked(_sys("car")) or not _sys("car").visible):
		return false
	var n := 0
	for q in _pool:
		if q.st == St.AIM or q.st == St.FIRE:
			n += 1
	return n < int(SHOOTERS[clampi(_level, 0, 5)])


## In a car: a tyre on the side he can see, or the car itself.
func _choose_target(o: Officer) -> void:
	o.wheel = -1
	if _foot or tyres >= TYRES_MAX or _rng.randf() > TYRE_SHARE:
		return
	var car = _sys("car")
	var ws = car.get("wheels")
	if not (ws is Array) or (ws as Array).is_empty():
		return
	var bd := INF
	for i in (ws as Array).size():
		var d: float = (ws[i] as Node3D).global_position.distance_to(o.global_position) + _rng.randf() * 1.5
		if d < bd:
			bd = d
			o.wheel = i


func _move(o: Officer, dt: float) -> void:
	var goal := Vector3.INF
	var spd := RUN
	var face := _pp
	match o.st:
		St.MOVE:
			if is_instance_valid(o.car):
				goal = _car_point(o.car, _round_car(o))
		St.RETURN:
			if is_instance_valid(o.car):
				var save := o.slot
				o.slot = Vector2(o.side * (o.car.half_w + 0.55), 0.1)
				goal = _car_point(o.car, _round_car(o))
				o.slot = save
		St.ARREST:
			spd = WALK if o.global_position.distance_to(_pp) < 6.0 else RUN
			var reach := ARREST_R if _foot else ARREST_R + 1.0
			var far := Vector2(o.global_position.x - _pp.x, o.global_position.z - _pp.z).length()
			if far > reach - 0.3:
				goal = _pp
				if is_instance_valid(o.car) and _inside_car(o.car, o.global_position, _pp):
					o.slot = _corner_towards(o.car, _pp)
					goal = _car_point(o.car, _round_car(o))
			if far < reach:
				o.bust_t += dt
				if o.bust_t > ARREST_T:
					o.bust_t = 0.0
					var p = _sys("police")
					if p != null:
						p._bust()
						if p.can_bust:
							return
			else:
				o.bust_t = 0.0
		St.FIRE:
			o.wait -= dt
			if o.wait <= 0.0:
				_shoot(o)
	var moved := 0.0
	if goal != Vector3.INF:
		var to := goal - o.global_position
		to.y = 0.0
		var d := to.length()
		if d < 0.2:
			if o.st == St.MOVE and _at_slot(o):
				_cover(o)
				o.wait = _rng.randf_range(0.3, 1.0)      # the first look over the bonnet
			elif o.st == St.RETURN and _at_door(o):
				_board(o)
				return
		else:
			var at := o.global_position + to / d * minf(spd * dt, d)
			o.gy_t -= 1
			if o.gy_t <= 0:
				o.gy_t = 10
				at.y = _ground(at)
			o.global_position = at
			moved = spd
			face = at + to
	var look := face - o.global_position
	if Vector2(look.x, look.z).length() > 0.1:
		var yaw := atan2(-look.x, -look.z)
		o.fig.rotation.y += clampf(wrapf(yaw - o.fig.rotation.y, -PI, PI), -7.0 * dt, 7.0 * dt)
	o.fig.set_motion(moved, true, 0.0)
	if o.st == St.AIM or o.st == St.FIRE:
		var gt := _aim_centre() - o.gun.global_position
		if gt.length() > 0.5 and absf(gt.normalized().y) < 0.98:
			o.gun.global_basis = Basis.looking_at(gt, Vector3.UP)


func _local(c: TrafficCar, p: Vector3) -> Vector2:
	var r := Vector2(p.x - c.global_position.x, p.z - c.global_position.z)
	return Vector2(r.dot(Vector2(c.f2.y, -c.f2.x)), r.dot(c.f2))


func _at_slot(o: Officer) -> bool:
	return _local(o.car, o.global_position).distance_to(o.slot) < 0.3


func _at_door(o: Officer) -> bool:
	return _local(o.car, o.global_position).distance_to(Vector2(o.side * (o.car.half_w + 0.55), 0.1)) < 0.3


## Next point on the way to o.slot round the outside of his car, not through it.
func _round_car(o: Officer) -> Vector2:
	var c := o.car
	var a := _local(c, o.global_position)
	var b := o.slot
	var hw := c.half_w + 0.3
	var hl := c.half_len + 0.3
	if not _crosses(a, b, hw, hl):
		return b
	# by way of the corner that makes the shortest path and can be reached directly
	var best := b
	var bd := INF
	for k in 4:
		var q := Vector2((hw + 0.3) * (1.0 if k < 2 else -1.0), (hl + 0.3) * (1.0 if k % 2 == 0 else -1.0))
		if a.distance_to(q) < 0.25 or _crosses(a, q, hw, hl):
			continue
		var d := a.distance_to(q) + q.distance_to(b) + (4.0 if _crosses(q, b, hw, hl) else 0.0)
		if d < bd:
			bd = d
			best = q
	return best


static func _crosses(a: Vector2, b: Vector2, hw: float, hl: float) -> bool:
	for k in range(1, 12):
		var p := a.lerp(b, k / 12.0)
		if absf(p.x) < hw and absf(p.y) < hl:
			return true
	return false


func _inside_car(c: TrafficCar, a: Vector3, b: Vector3) -> bool:
	var la := _local(c, a)
	var lb := _local(c, b)
	return _crosses(la, la + (lb - la).limit_length(8.0), c.half_w + 0.3, c.half_len + 0.3)


func _corner_towards(c: TrafficCar, p: Vector3) -> Vector2:
	var l := _local(c, p)
	return Vector2(signf(l.x) * (c.half_w + 0.6), signf(l.y) * (c.half_len + 0.6))


func _shoot(o: Officer) -> void:
	var wp = _sys("weapons")
	if wp == null or o.rounds <= 0 or not o.clear or _giving_up:
		_cover(o)
		return
	var car = _sys("car")
	var at := _aim_centre() - _pv * (AIM_LAG if _foot else AIM_LAG_CAR)
	if not _foot and o.wheel >= 0:
		at = (car.wheels[o.wheel] as Node3D).global_position - _pv * AIM_LAG_CAR
	var from := o.global_position + Vector3.UP * 1.35
	var dir := (at - from).normalized()
	from += dir * 0.45
	var v := _pv.length()
	var extra := SPREAD + (v * SPREAD_SPEED if _foot else v * SPREAD_CAR)
	var r: Dictionary = wp.fire(o, from, dir, WEAPON, false, extra)
	if o.st != St.FIRE:
		return                          # that shot put the player down and main.gd has cleared everybody away
	o.wait = ROUND_GAP
	if r.is_empty():
		if o.rounds < BURST:
			return                      # a moment early: the weapon is still cycling
		_cover(o)                       # changing magazines
		return
	o.rounds -= 1
	shots += 1
	if _foot:
		if r.target == game.get("player"):
			hits_player += 1
	else:
		_car_shot(car, from, r.end)
	if o.rounds <= 0 and o.st == St.FIRE:
		_cover(o)


## What a round did to the car he drives: weapons.gd has no damage for it.
func _car_shot(car: Node3D, from: Vector3, end: Vector3) -> void:
	var dir := (end - from).normalized()
	# a wheel first: the round's line passes through the tyre
	var ws = car.get("wheels")
	if ws is Array and tyres < TYRES_MAX and _clock - _tyre_at >= TYRE_GAP:
		var beyond := end + dir * 0.5
		for i in (ws as Array).size():
			var wc: Vector3 = (ws[i] as Node3D).global_position
			if Geometry3D.get_closest_point_to_segment(wc, from, beyond).distance_to(wc) < 0.33:
				if _burst(car, i):
					_tyre_at = _clock
					tyres += 1
					tyre_shot.emit(i)
					radio.emit("tyre_hit")
				return
	var l := car.to_local(end)
	if absf(l.x) < 1.15 and absf(l.z) < 2.8 and l.y > -0.2 and l.y < 2.0:
		car_hits += 1
		CW.apply_hit(car, CAR_DAMAGE, end, dir, null, "gun")


## tyre_damage.gd's burst(wheel_index), on car.gd's own `tyres`. False: already flat, or a car without them.
func _burst(car: Node, i: int) -> bool:
	var t = car.get("tyres")
	return t != null and t.has_method("burst") and bool(t.burst(i, (car.wheels[i] as Node3D).global_position))


# ---------- officers hurt ----------

func _on_officer_hit(o: Officer, damage: float, pos: Vector3, dir: Vector3) -> bool:
	if o.st == St.OFF or o.st == St.DOWN:
		return false
	if o.at_door and (o.st == St.COVER or o.st == St.AIM or o.st == St.FIRE) and is_instance_valid(o.car) \
			and pos.y - o.global_position.y < 1.1 and Vector2(dir.x, dir.z).dot(o.car.f2) < -0.5:
		damage *= DOOR_KEEPS
	o.hp -= damage
	if o.hp > 0.0:
		if o.st == St.AIM or o.st == St.FIRE:
			_cover(o)                    # a hit spoils his aim
		return false
	_down(o, dir * 2.5, pos)
	return true


func _down(o: Officer, push: Vector3, pos: Vector3) -> void:
	_stand(o, true)
	o.st = St.DOWN
	o.t = 0.0
	o.clear = false
	o.collision_layer = 0
	radio.emit("officer_down")
	var rd = _sys("ragdolls")
	if rd != null and rd.has_method("spawn"):
		var xf := Transform3D(Basis(Vector3.UP, o.fig.rotation.y), o.global_position)
		rd.spawn(xf, o.fig.look, push, pos, 8.0, false, o.fig)
		o.fig.visible = false
	else:
		o.fig.play("knocked_down")


func _run_over() -> void:
	if _foot or _ride or _on == 0:
		return
	var car = _sys("car")
	var v := Vector2(_pv.x, _pv.z).length()
	if car == null or v < RUN_OVER_V:
		return
	for o in _pool:
		if o.st == St.OFF or o.st == St.DOWN:
			continue
		var l: Vector3 = (car as Node3D).to_local(o.global_position)
		if absf(l.x) < 1.2 and absf(l.z) < 2.5 + v * TICK * 0.5 and absf(l.y) < 2.0:
			_down(o, _pv * 0.7 + Vector3.UP * 1.5, o.global_position + Vector3.UP * 0.6)
			var w = _sys("wanted")
			if w != null:
				w.report("hit_person", o.global_position)


# ---------- cooling down ----------

func _car_look() -> String:
	var c = _sys("car")
	if c == null or c.get("style") == null:
		return ""
	return "%s %s" % [str(c.get("style")), str(c.get("paint"))]


func _know_car() -> void:
	var ce = _sys("car_entry")
	if ce != null and ce.has_method("driving") and not ce.driving():
		return
	_hot[_car_look()] = true


## The player is in another car, or this one has been resprayed. Out of sight it throws them off.
func note_car_changed(how: String) -> bool:
	var w = _sys("wanted")
	if w == null or int(w.level) <= 0 or w.frozen:
		return false
	var look := _car_look()
	var known := _hot.has(look)
	_hot[look] = true
	if known or w.is_seen() or float(w.unseen_t) < UNSEEN_T:
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - _cool_at < COOL_GAP:
		return false
	_cool_at = now
	var keep: float = w.unseen_t
	w.set_level(maxi(0, int(w.level) - (COOL_RESPRAY if how == "respray" else COOL_CAR)))
	if int(w.level) == 0:
		w.clear()
	else:
		w.unseen_t = keep          # still out of sight: the wait goes on from where it was
	cooled_down.emit(how, int(w.level))
	return true


# ---------- the vehicles' looks ----------

## One dressed-up body: the three levels of detail under one node, swapped by the renderer's visibility ranges.
func _make_model(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "ArmedBody"
	var list: Array = _scenes[kind]
	for i in list.size():
		var m: Node3D = (list[i] as PackedScene).instantiate()
		root.add_child(m)
		for v in m.find_children("*", "GeometryInstance3D", true, false):
			v.visibility_range_begin = 0.0 if i == 0 else float(LOD_AT[i - 1])
			v.visibility_range_end = float(LOD_AT[i]) if i < list.size() - 1 else 0.0
	return root


func _dress(c: TrafficCar, kind: String, bar: Variant) -> void:
	if (_scenes.get(kind, []) as Array).is_empty() or _dressed.has(c.get_instance_id()):
		return
	var spare: Array = _spare[kind]
	var m: Node3D = spare.pop_back() if not spare.is_empty() else _make_model(kind)
	var hidden: Array = []
	for v in (c.parts.root as Node).find_children("*", "VisualInstance3D", true, false):
		if (v as VisualInstance3D).layers == 1:
			v.layers = 0                  # not `visible`: the traffic's level of detail switches that
			hidden.append(v)
	(c.parts.root as Node3D).add_child(m)
	if bar is Node3D:
		(bar as Node3D).visible = false   # the model has its own light bar and livery
	_dressed[c.get_instance_id()] = {"node": m, "kind": kind, "hidden": hidden, "bar": bar,
		"left": m.find_children("Beacon_L*", "GeometryInstance3D", true, false),
		"right": m.find_children("Beacon_R*", "GeometryInstance3D", true, false),
		"doors": m.find_children("Door_FR*", "Node3D", true, false)}
	_sleep_or_wake()


## The model's beacons show what police.gd puts on its own (hidden) light bar: off, blue in turn, or the white strobe.
func _flash() -> void:
	for d in _dressed.values():
		if d.bar == null or not is_instance_valid(d.bar) or (d.bar as Node).get_child_count() < 3:
			continue
		for v in d.left:
			v.material_override = ((d.bar as Node).get_child(1) as MeshInstance3D).material_override
		for v in d.right:
			v.material_override = ((d.bar as Node).get_child(2) as MeshInstance3D).material_override


## The front doors: the model's (the driver's only) or the car body's own.
func _doors(c: TrafficCar, open: bool) -> void:
	if _dressed.has(c.get_instance_id()):
		for n in _dressed[c.get_instance_id()].doors:
			create_tween().tween_property(n, "rotation:y", 1.05 if open else 0.0, 0.4)
		return
	var cd := CarDoors.of(c)
	if cd == null:
		return
	for sg in [-1, 1]:
		if open:
			cd.open(CarDoors.side_name(sg), 0.4)
		else:
			cd.close(CarDoors.side_name(sg), 0.4)


func _has_door(c: TrafficCar, sx: float) -> bool:
	if _dressed.has(c.get_instance_id()):
		return sx < 0.0 and not (_dressed[c.get_instance_id()].doors as Array).is_empty()
	return true


## The traffic took the car back: its own looks and pace again.
func _undress(c: Node) -> void:
	if c is TrafficCar and (c as TrafficCar).style == "van":
		(c as TrafficCar).acc_up = float(CarModel.spec("van").get("t_acc", 2.6))
	if c.has_meta(&"cw_keep"):      # a wreck, still standing in the road
		return
	for o in _pool:
		if o.st != St.OFF and is_same(o.car, c):
			o.car = null            # the traffic may hand it out again at once: it is not his any more
	var id := c.get_instance_id()
	if not _dressed.has(id):
		return
	var d: Dictionary = _dressed[id]
	_dressed.erase(id)
	for v in d.hidden:
		if is_instance_valid(v):
			v.layers = 1
	if is_instance_valid(d.node):
		for n in d.doors:
			n.rotation.y = 0.0
		(d.node as Node).get_parent().remove_child(d.node)
		(_spare[d.kind] as Array).append(d.node)


func _exit_tree() -> void:
	for k in _spare:
		for n in _spare[k]:
			(n as Node).free()
		(_spare[k] as Array).clear()