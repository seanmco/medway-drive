extends Node
## Police (roadmap 2.0.0): pooled police cars that answer the wanted level (scripts/wanted.gd).
##
## - Units are traffic special vehicles: traffic.spawn_special("police", ...). "police" is a CarModel
##   style whose body has its own livery, lettering and beacons: _lamps() flashes those. On any other body (or
##   while that model is missing, when it is a lofted estate) the unit is painted white and gets a kit from this module's own
##   pool: a roof light bar (two blue lamps that flash alternately, one shared pair of materials, so flashing
##   costs two material writes a frame for all units together), a battenburg-style side band (two rows of blue
##   and yellow squares, one shared vertex-coloured mesh per body style, one draw call) and "POLICE" on the
##   bonnet and tailgate (no force name or crest). Band and text are drawn within LIVERY_RANGE metres only.
## - Driving like a real car (owner request 2.0, section 1: "the police are too op"). Every physics frame a
##   speed governor sets each chasing unit's TrafficCar.chase_top to the lowest of:
##     * the road-type cap: Traffic.SPEED of the road under the unit x CAP_MARGIN[level] + CAP_ADD, never above
##       CAP_ABS nor PLAYER_TOP_FRAC of the player's car's own top speed (road_cap());
##     * corners on the sat-nav route ahead: the speed the player's tyres hold round that bend (A_LAT, the
##       sideways grip car.gd gives a grip-1.0 car) plus the braking room to it (DEC_PLAN);
##     * junctions on the route: give-way and turning junctions JUNCTION_V, signal junctions SIGNAL_V, again
##       with braking room; straight on along the main road past a side road costs nothing;
##     * close behind the player (no route), the bends he has just driven round (his trail);
##     * the turn the unit is making now (pure-pursuit radius to its aim, and TURN_V for a hard turn: the
##       TrafficCar turns at up to 1.85 rad/s, which is more sideways g than tyres give above ~6 m/s);
##     * people in its path (Traffic's people provider), straight ahead, towards its aim and along its route
##       legs: it brakes to a stand short of them, as traffic does;
##     * the player coming straight at it: it pulls up (no head-on), then turns and follows.
## - No ramming at levels 1 and 2: units follow (FOLLOW_GAP + FOLLOW_HEADWAY x the player's speed, bumper to
##   bumper), flash and sound the siren; when the player stops (under BOX_SPEED for BOX_T s) the nearest unit
##   closes up behind to BOX_GAP and the next one drives round to block the front (box in). A boxed-in
##   stopped car is busted after BUST_CAR_T seconds, as before.
## - From PIT_LEVEL (3) a unit may try one deliberate, telegraphed PIT: it lines up beside the player's rear
##   quarter ("pit_line"), its light bar strobes white for PIT_WARN seconds and the signal pit_warning(car, side)
##   fires ("pit_warn"), then it steers in ("pit_go"); on contact the player's car gets a sideways shove at the
##   rear (PIT_DV) and the unit drops back (PIT_BACK_T). Each unit then waits PIT_COOLDOWN s, and any unit
##   PIT_GAP[level] s (30 s at level 3, 18 s at 5). It is called off if the player slows, turns hard, gets away
##   or leaves the car; a PIT cut short (search, leave, fresh chase) still costs both cooldowns (_pit_abandon).
##   The shove lands only on a side-on touch on the unit's own side. Contacts of a unit that is pitting, or that drives into the
##   player, are never the player's crime (wanted.gd).
## - Sight: four times a second each unit within SIGHT m casts one ray (Layers.SIGHT_MASK: buildings, ground,
##   hedges; cars and people do not block) from its roof to the player. Beyond SIGHT_ALL_ROUND m a unit does
##   not see straight behind itself (REAR_BLIND). A clear ray tells wanted.note_seen().
## - A sat-nav route that leads round the block (one-way streets) while the unit stands on the way he went is not
##   taken: the unit follows his track as far as he was seen (_take_track).
## - Search: not seen, units drive to where the player was last seen plus SEARCH_LEAD s of his speed then
##   (at most SEARCH_LEAD_MAX m), then cruise the roads around it (TrafficCar "road" mode, ordinary traffic
##   speeds). Out of sight long enough and the wanted level drains (wanted.gd); at level 0 the units switch the
##   lights off, rejoin traffic and are released once far away.
## - One patrol car (no lights) cruises the roads near the player at level 0 when `patrol` is on, so crimes
##   can be seen by the police (seen crimes count double in wanted.gd).
## - Foot officers: when the player is on foot and a chasing unit stops within FOOT_RANGE, an officer gets out
##   (the shared figure rig, scripts/figure.gd, if it is there; a plain capsule otherwise), at most MAX_FOOT,
##   pooled. An officer who reaches the player, or a unit that boxes in a stopped player's car, busts him.
## - Sirens: no sound yet. `siren_ready` is true and the flag `sirens` (any unit chasing with lights) plus the
##   signal siren_changed(on) let the sound module start and stop a siren; units[i].car is the TrafficCar to
##   attach an AudioStreamPlayer3D to.
## - Counters for tests and the debug printout: rams (a unit's body overlapping the player's car while it
##   closes on him, PIT contacts not included), rams_at[level], pits (PIT shoves given), pit_warns.
##
## ======================================== INTEGRATION (main.gd) ========================================
## See the block at the top of scripts/wanted.gd (steps 1, 2 and 4). Make wanted before police:
##        police = Police.new(); police.name = "Police"; add_child(police); police.setup(self)
## setup(game) reads game.traffic, game.wanted, game.car, game.cam, game.daynight (optional), game.nav
## (optional: junctions on the route), and for the on-foot player game.player and game.car_entry (optional:
## driving() decides which body is chased). game.car.top_speed (car.gd) caps police speed.
## main.gd must call police.clear() on menu return and on every teleport (with wanted.clear()).
## Signals: busted() - the player was caught; wanted is cleared by this module; main/missions decide what it
## costs (for example a fine through missions, or a mission fail). siren_changed(on: bool).
## NEW (owner requests 2.0, police feel; optional but wanted for the telegraph):
##        police.pit_warning.connect(func(_car, _side): _message("Police lining up to spin you: brake or swerve!"))
##    pit_warning(car: Node3D, side: int) fires once when a unit starts its PIT warning (PIT_WARN s before it
##    steers in); pit_struck(car: Node3D) when the shove lands. A sound module can play a short siren
##    "yelp" on pit_warning.
## Options: police.patrol = false (no level-0 patrol car), police.enabled = false (missions with no police),
## police.can_bust = false (a scripted chase the player must not lose by stopping), police.can_pit = false
## (no PIT at any level, e.g. an easy mission).
## Optional test printout in main.gd _traffic_stats(): print("TEST police: units %d, foot %d, busts %d, rams %d, pits %d" %
##        [police.units.size(), police.foot_count(), police.busts, police.rams, police.pits])
## Reads TrafficCar's chase internals (_path, _pi, _yaw) and Traffic's people query (_pn, _people_ahead,
## _sig) without changing them; if those are renamed, update _govern() / _scan_path().
## No input actions. No command-line flags. Tests: tools/wanted_test.gd (police part) and
## tools/police_feel_test.gd (speed caps, rams per minute by level, escape, people) on real road data.
## Cost: 4 Hz AI tick with <= 6 sight rays and one road lookup a unit; a per-frame governor per unit (a few
## dozen vector operations). Budget 1.5 ms (with weapons) - typically well under 0.1 ms.
## =========================================================================================================

const Layers = preload("res://scripts/layers.gd")

signal busted
signal siren_changed(on: bool)
signal pit_warning(car: Node3D, side: int)
signal pit_struck(car: Node3D)

const STYLE := "police"
const LIVERY := Color(0.93, 0.93, 0.91)
const PER_LEVEL := [0, 1, 2, 3, 4, 6]
const MAX_UNITS := 6
const SPAWN_MIN := 160.0
const SPAWN_MAX := 260.0
const SPAWN_GAP := 2.5        # seconds between new units
const SIGHT := 140.0          # metres in daylight; 0.7 of it at night
const AIR_SIGHT := 90.0       # metres from a car up to an aircraft
const SIGHT_ALL_ROUND := 35.0 # nearer than this a unit sees all round
const REAR_BLIND := -0.6      # farther away, nothing whose direction . heading is below this (a cone behind)
const TICK := 0.25
const DESPAWN := 520.0
const LEAVE_DIST := 160.0     # released at level 0 once this far away
const SEARCH_REACHED := 30.0
const SEARCH_LEAD := 3.0      # seconds of the player's last seen speed added to the search point
const SEARCH_LEAD_MAX := 70.0
const FOOT_RANGE := 18.0
const MAX_FOOT := 4
const FOOT_SPEED := 4.0
const BUST_FOOT := 1.6        # metres officer to player
const BUST_FOOT_T := 2.0
const BUST_GAP := 4.0         # metres bumper to bumper, unit to stopped player car
const BUST_CAR_T := 4.0
const PLAYER_HALF := 2.2      # half the length of a typical player car (CarModel STYLES are 4.2 to 4.8 m)
const PLAYER_HW := 0.9        # half its width
const GAP_CAR := 1.0          # bumper gap a unit never closes below, to the player's car
const GAP_FOOT := 2.5         # metres from the unit's nose to a player on foot
const AVOID_MASK := Layers.WORLD | Layers.CARS   # what a chasing unit's look-ahead rays steer round

# ---- driving like a car (the speed governor) ----
const A_LAT := 8.5            # m/s2 sideways: what car.gd lets a grip-1.0 car pull (hold = 8.5 * grip)
const DEC_PLAN := 6.0         # m/s2 braking planned for bends and junctions (the unit can brake at 8)
const CAP_ADD := 2.0          # m/s over the road's traffic speed x margin
const CAP_MARGIN := [1.0, 1.12, 1.18, 1.28, 1.34, 1.4]   # by wanted level
const CAP_ABS := 40.0         # m/s (90 mph) whatever the road
const PLAYER_TOP_FRAC := 0.8  # never above this share of the player's car's top speed
const OFF_ROAD := "residential"   # road class used where no road is under the unit (car parks, open ground)
## Nav edge classes (nav.gd e_cls: 0 motorway/trunk, 1 primary/secondary, 2 tertiary, 3 local, 4 service) as the
## Traffic.SPEED road class whose cap applies on them.
const NAV_ROAD := ["trunk", "primary", "tertiary", "residential", "residential"]
const CORNER_HALF := 10.0     # metres of a polyline leg that count towards a bend's radius (junction corners)
const JUNCTION_V := [9.0, 9.0, 9.0, 11.0, 12.0, 13.0]   # m/s through a give-way or turning junction, by level
const SIGNAL_V := 8.0         # m/s through a signal junction (blue lights, but they look)
const TURN_V := 6.3           # m/s while turning hard (heading error > TURN_SHARP): TrafficCar then turns at
                              # 0.25 + v / 6 rad/s, and v x that rate stays within A_LAT up to about 6.3 m/s
const TURN_SHARP := 0.35      # radians
const PEOPLE_DEC := 7.0       # m/s2: stop short of a person in the path

# ---- following, boxing in, PIT ----
const FOLLOW_GAP := [0.0, 9.0, 8.0, 5.0, 4.5, 4.0]          # metres bumper to bumper, by level
const FOLLOW_HEADWAY := [0.0, 0.9, 0.8, 0.55, 0.5, 0.45]   # plus seconds x the player's speed
const BOX_SPEED := 1.5        # the player counts as stopped below this (m/s)
const BOX_T := 1.0            # ... for this long before the units box him in
const BOX_GAP := 1.2          # metres bumper to bumper when boxing in
const AIM_LEAD := 6.5         # TrafficCar stops ~7 m short of its target: the aim node sits this far past a slot
const PIT_LEVEL := 3
const PIT_WARN := 1.4         # seconds of strobe before steering in
const PIT_COOLDOWN := 30.0    # per unit
const PIT_GAP := [0.0, 0.0, 0.0, 30.0, 24.0, 18.0]   # seconds between PITs by any unit, by level
const PIT_BACK_T := 2.5       # after a PIT the unit drops back for this long
const PIT_BACK_DV := 4.0      # ... this much slower than the player
const PIT_MIN_V := 8.0        # the player's speed window for a PIT (m/s)
const PIT_MAX_V := 30.0
const PIT_RANGE := 35.0       # a unit this near, behind the player, may line up
const PIT_LINE_T := 7.0       # give up lining up after this
const PIT_GO_T := 1.5         # give up steering in after this
const PIT_SIDE := 0.55        # metres of air between the cars while lined up
const PIT_OVERLAP := 1.4      # the unit's nose this far past the player's rear bumper
const PIT_DV := 2.8           # m/s sideways given to the player's car at the rear on contact
const PIT_TURN := 0.45        # rad/s: no PIT while the player turns harder than this

var game: Node = null
var wanted: Node = null
var traffic: Node = null
var enabled := true
var patrol := true
var can_bust := true          # missions with a scripted chase may switch busts off
var can_pit := true
var siren_ready := true
var sirens := false
var busts := 0
var rams := 0                 # contacts a unit drove into (PITs not included)
var rams_at := [0, 0, 0, 0, 0, 0]
var pits := 0
var pit_warns := 0
var tracked := 0              # times a unit followed his track, not the sat nav's way round (_take_track)
## [{"car": TrafficCar, "bar": Node3D, "state": "patrol"|"chase"|"search"|"leave", "sees": bool, "t": float,
##   "foot": index into _foot or -1, "sub": "follow"|"box_front"|"pit_line"|"pit_warn"|"pit_go", "aim": Node3D,
##   "cap": float, "road": String, ...}]
var units: Array = []
var armed: Node = null            # scripts/police_armed.gd (levels 4 and 5), set by main.gd
var heli: Node = null             # scripts/police_heli.gd, set by main.gd

var _rng := RandomNumberGenerator.new()
var _tick_t := 0.0
var _spawn_t := 0.0
var _q: PhysicsRayQueryParameters3D
var _target: Node3D            # the last known place, for searching units
var _bars_free: Array[Node3D] = []
var _mat_a: StandardMaterial3D
var _mat_b: StandardMaterial3D
var _mat_off: StandardMaterial3D
var _mat_w: StandardMaterial3D # PIT warning strobe
var _flash_t := 0.0
var _flash := false
var _strobe_t := 0.0
var _foot: Array = []          # [{"node": Node3D, "fig": Node3D, "car": TrafficCar, "on": bool, "bust_t": float, "back": bool}]
var _figure_script: Script = null
var _bust_t := 0.0
var _seen_now := false
var _clock := 0.0
# the player as the police see him, updated every physics frame
var _pp_prev := Vector3.INF
var _pvel := Vector2.ZERO      # metres a second on the ground
var _pfwd := Vector2(0.0, 1.0) # heading on the ground
var _pturn := 0.0              # rad/s, smoothed
var _still_t := 0.0            # seconds under BOX_SPEED
var _seen_vel := Vector2.ZERO
var _pit_gap_t := 0.0
var _trail := PackedVector2Array()   # where the player drove, a point every TRAIL_STEP m (bends to brake for)
const TRAIL_STEP := 3.0
const TRAIL_MAX := 80
# the way he went, as far as he was seen: a unit takes it when the sat nav would send it round the block (_take_track)
var _track := PackedVector2Array()
var _was_on_foot := false
var _away := false             # out_of_reach() at the last tick
var _roamed := false           # he has been out of reach since they last saw him on the ground
var _lk := Vector3.INF
var _lk_road := Vector3.INF
const TRACK_NEAR := 12.0       # metres: the unit is on his track when this near to it
const TRACK_WORTH := 60.0      # metres the sat nav's way must be longer than the track ...
const TRACK_TIMES := 1.5       # ... and this many times as long
const TRACK_ROAD := 14.0       # metres: his track counts only where it keeps this near to a road


func setup(g: Node) -> void:
	game = g
	_rng.randomize()
	traffic = g.get("traffic") if g != null else null
	wanted = g.get("wanted") if g != null else null
	_q = PhysicsRayQueryParameters3D.new()
	_q.collision_mask = Layers.SIGHT_MASK
	_target = Node3D.new()
	_target.name = "PoliceSearchPoint"
	add_child(_target)
	_mat_a = _lamp_mat(Color(0.15, 0.35, 1.0), 4.0)
	_mat_b = _lamp_mat(Color(0.15, 0.35, 1.0), 4.0)
	_mat_off = _lamp_mat(Color(0.1, 0.16, 0.35), 0.0)
	_mat_w = _lamp_mat(Color(0.85, 0.9, 1.0), 6.0)
	if ResourceLoader.exists("res://scripts/figure.gd"):
		_figure_script = load("res://scripts/figure.gd")
	if wanted != null and wanted.has_signal("level_changed"):
		wanted.level_changed.connect(_on_level)
	# a unit's car can leave the world without this module asking (traffic.clear() on a teleport or a test,
	# the player taking the car over through car_entry): drop the unit at once so its light bar and officer
	# are never left on a car the traffic hands out again
	if traffic != null and traffic.has_signal("car_pooled") and not traffic.car_pooled.is_connected(_on_car_pooled):
		traffic.car_pooled.connect(_on_car_pooled)


func _on_car_pooled(c: Node) -> void:
	for i in range(units.size() - 1, -1, -1):
		var u: Dictionary = units[i]
		if u.state != "gone" and is_same(u.car, c):
			_drop_unit(i)


## Forget unit i without handing its car back (the traffic already took it).
func _drop_unit(i: int) -> void:
	var u: Dictionary = units[i]
	u.state = "gone"
	var fk := int(u.foot)
	u.foot = -1
	if fk >= 0:
		_foot_off(fk)
	if u.bar != null:
		_give_bar(u.bar)
		u.bar = null
	_free_aim(u)
	units.remove_at(i)


## Take every unit and officer out of the world (menu, teleport, mission start).
func clear() -> void:
	for u in units:
		_release_unit(u)
	units.clear()
	for k in _foot.size():
		_foot_off(k)
	_set_sirens(false)
	_bust_t = 0.0
	_seen_now = false     # no unit is left to see anyone (a stale flag made sees_player() true after a clear)
	_pp_prev = Vector3.INF
	_pvel = Vector2.ZERO
	_seen_vel = Vector2.ZERO
	_still_t = 0.0
	_pit_gap_t = 0.0
	_trail.clear()
	_track.clear()
	_roamed = false
	_lk = Vector3.INF
	_lk_road = Vector3.INF


func foot_count() -> int:
	var n := 0
	for f in _foot:
		if f.on:
			n += 1
	return n


## Any unit had the player in sight at the last check.
func sees_player() -> bool:
	return _seen_now


func _on_level(level: int, _old: int) -> void:
	if level == 0:
		for u in units:
			if u.state != "patrol" and not (armed != null and armed.controls(u)):
				_go_leave(u)
		_set_sirens(false)


## The most a unit may do on a road of class `hw` at wanted level `level` (m/s).
func road_cap(hw: String, level: int) -> float:
	var base: float = Traffic.SPEED.get(hw, Traffic.SPEED[OFF_ROAD])
	var v: float = base * float(CAP_MARGIN[clampi(level, 0, 5)]) + CAP_ADD
	return minf(minf(v, CAP_ABS), player_top() * PLAYER_TOP_FRAC)


## The player's car's top speed (car.gd top_speed), or a typical hatchback's.
func player_top() -> float:
	var c = game.get("car") if game != null else null
	if c != null:
		var t = c.get("top_speed")
		if t != null and float(t) > 1.0:
			return float(t)
	return 50.0


# ---------- the AI tick ----------

func _physics_process(dt: float) -> void:
	if game == null or not enabled or traffic == null or game.get("playing") == false:
		return
	_clock += dt
	_flash_t -= dt
	if _flash_t <= 0.0:
		_flash_t = 0.18
		_flash = not _flash
		_mat_a.emission_energy_multiplier = 4.0 if _flash else 0.15
		_mat_b.emission_energy_multiplier = 0.15 if _flash else 4.0
	_strobe_t -= dt
	if _strobe_t <= 0.0:
		_strobe_t = 0.06
		_mat_w.emission_energy_multiplier = 0.1 if _mat_w.emission_energy_multiplier > 1.0 else 7.0
	if _in_scene():
		_hold()
		return
	_after_scene = maxf(_after_scene - dt, 0.0)
	if not _foot.is_empty():
		_move_foot(dt)
	_drive_units(dt)
	_tick_t -= dt
	_spawn_t -= dt
	if _tick_t > 0.0:
		return
	_tick_t = TICK
	_ai(TICK)


const AFTER_SCENE := 3.0      # seconds after a scene before an arrest: he has only just got the controls back
var _after_scene := 0.0

## A scene (director.gd) has the controls: the player can do nothing about the police.
func _in_scene() -> bool:
	var d = game.get("director")
	return d != null and is_instance_valid(d) and d.get("active") == true


## While a scene plays the chase stands still: units brake, officers wait where they are, every count to an arrest starts again.
func _hold() -> void:
	_after_scene = AFTER_SCENE
	_bust_t = 0.0
	for f in _foot:
		if f.on:
			f.bust_t = 0.0
			if f.fig != null and f.fig.has_method("set_motion"):
				f.fig.set_motion(0.0, true, 0.0)
	for u in units:
		if is_instance_valid(u.car) and (u.car as TrafficCar).mode == "chase":
			(u.car as TrafficCar).chase_top = 0.0


## One AI step (tests call this directly with a fake game).
func _ai(dt: float) -> void:
	var pnode := _player_node()
	if pnode == null:
		return
	var pp := pnode.global_position
	var level: int = wanted.level if wanted != null else 0
	_pit_gap_t = maxf(_pit_gap_t - dt, 0.0)
	_away = out_of_reach()
	# units whose car is gone (freed, pooled or reused by the traffic) are dropped first
	for k in range(units.size() - 1, -1, -1):
		var uc: Variant = units[k].car
		if not is_instance_valid(uc) or not (uc as TrafficCar).alive or not (uc as TrafficCar).special:
			_drop_unit(k)
	# sight. Traffic (and so every unit) is on CARS, which SIGHT_MASK leaves out, so other traffic never
	# blocks a sight ray. The player's car is excluded by RID as well: it stays on WORLD until main.gd sets
	# car.collision_layer = Layers.CARS (step B), and a ray must not stop on the car it looks at.
	_seen_now = false
	var space := _space()
	var excl: Array[RID] = []
	var pc = game.get("car")
	if pc is CollisionObject3D:
		excl.append((pc as CollisionObject3D).get_rid())
	if pnode is CollisionObject3D and pnode != pc:
		excl.append((pnode as CollisionObject3D).get_rid())
	_q.exclude = excl
	# chase driving: look-ahead rays round the world and other cars, and a gap kept to the player
	var on_foot := _player_on_foot()
	var tex: Array[RID] = []
	if not on_foot and pnode is CollisionObject3D:
		tex.append((pnode as CollisionObject3D).get_rid())   # do not swerve round the car being chased
	for u in units:
		var uc: TrafficCar = u.car
		uc.avoid_mask = AVOID_MASK
		uc.avoid_exclude = tex
		u.cap = road_cap(_road_under(uc), level)
		if armed != null:
			u.cap = armed.cap_for(u, u.cap)
		_scan_path(u, level)
	var rng_sight := SIGHT * (0.7 if game.get("daynight") != null and float(game.daynight.night) > 0.5 else 1.0)
	if _away and _airborne():
		rng_sight = minf(rng_sight, AIR_SIGHT)
	for u in units:
		var c: TrafficCar = u.car
		u.sees = false
		var d := c.global_position.distance_to(pp)
		if d > rng_sight:
			continue
		if d > SIGHT_ALL_ROUND:
			var to := Vector2(pp.x - c.global_position.x, pp.z - c.global_position.z) / maxf(d, 0.01)
			if to.dot(c.f2) < REAR_BLIND:
				continue      # straight behind and not close: not seen
		u.sees = _clear_line(space, c.global_position + Vector3.UP * 1.7, pp + Vector3.UP * 1.0)
		if u.sees:
			_seen_now = true
	if (heli != null and heli.sees_player()) or (armed != null and armed.sees_player()):
		_seen_now = true
	if _seen_now:
		_seen_vel = _pvel
		_track = _trail
		if wanted != null:
			wanted.note_seen(pp)
	if _away:
		_roamed = true
	elif _seen_now:
		_roamed = false
	if wanted != null and wanted.last_known != Vector3.INF:
		var lead := _seen_vel * SEARCH_LEAD
		if lead.length() > SEARCH_LEAD_MAX:
			lead = lead.normalized() * SEARCH_LEAD_MAX
		if _roamed:
			_target.global_position = _for_cars(wanted.last_known)
		else:
			_target.global_position = wanted.last_known + (Vector3.ZERO if _seen_now else Vector3(lead.x, 0.0, lead.y))
	elif level > 0:
		_target.global_position = pp     # a scripted level (set_level) with no crime: they know where you are
	# units: states
	var i := units.size() - 1
	while i >= 0:
		var u: Dictionary = units[i]
		var c: TrafficCar = u.car
		var d := c.global_position.distance_to(pp)
		u.t = float(u.t) + dt
		u.pit_cd = maxf(float(u.pit_cd) - dt, 0.0)
		if d > DESPAWN or (u.state == "leave" and d > LEAVE_DIST and float(u.t) > 3.0) or not is_instance_valid(c):
			_release_unit(u)
			units.remove_at(i)
			i -= 1
			continue
		if armed != null and armed.controls(u):
			i -= 1
			continue
		if level > 0 and _away:
			if u.state != "search" or c.mode == "chase":
				_go_search(u)
				if int(u.foot) >= 0:
					c.stop_here()          # it waits for its officer first
				else:
					c.set_road()
			elif c.mode == "stop" and int(u.foot) < 0:
				c.set_road()
		elif level > 0 and u.state != "leave":
			if _seen_now:
				if u.state != "chase" or c.mode != "chase":
					_go_chase(u, pnode)
				elif String(u.sub) == "follow" and c.chase_target != pnode:
					c.chase_target = pnode      # the player got in or out of a car
			elif u.state == "chase" or u.state == "patrol":
				_go_search(u)
			elif u.state == "search":
				var dt_target := c.global_position.distance_to(_target.global_position)
				if c.mode == "chase" and dt_target < SEARCH_REACHED:
					c.set_road()      # cruise the streets around the last known place
				elif c.mode != "chase" and dt_target > 4.0 * SEARCH_REACHED:
					c.set_chase(_target)   # a newer report came in: head there
		elif level > 0 and u.state == "leave":
			if _seen_now:
				_go_chase(u, pnode)
			else:
				_go_search(u)
		i -= 1
	_tactics(pp, level, on_foot)
	# how many units
	var want := 0
	if level > 0:
		want = PER_LEVEL[mini(level, 5)]
	elif patrol:
		want = 1
	var active := 0
	for u in units:
		if u.state != "leave":
			active += 1
	if active < want and units.size() < MAX_UNITS and _spawn_t <= 0.0 and not (_away and _airborne()):
		_spawn_t = SPAWN_GAP
		_spawn_unit(pp, level)
	# foot officers and busts
	_check_foot(pp, level)
	_check_car_bust(pp, level, dt)
	var any_chase := false
	for u in units:
		if u.state == "chase" or u.state == "search":
			any_chase = true
	_set_sirens(any_chase and level > 0)


func _player_node() -> Node3D:
	var ce = game.get("car_entry")
	if ce != null and ce.has_method("driving") and not ce.driving() and game.get("player") != null:
		return game.player
	if ce != null and ce.has_method("in_boat") and ce.in_boat():
		return ce.vehicle            # an aircraft or a boat: his empty car is no business of theirs
	return game.get("car")


## Where no car can follow: in the air, or in a boat. The units do not drive after him then, they go about the streets with
## their lights on and look out for him; no arrest, and nobody new is sent while he flies.
func out_of_reach() -> bool:
	var ce = game.get("car_entry") if game != null else null
	if ce == null or not ce.has_method("in_boat") or not ce.in_boat():
		return false
	return _airborne() or ce.vehicle.get("IS_AIRCRAFT") == null or ce.vehicle.get("in_water") == true


func _airborne() -> bool:
	var air = game.get("air")
	return air != null and air.airborne()


## The last place known, for cars: over water or open country from the air it is the last one that had a road near.
func _for_cars(p: Vector3) -> Vector3:
	if p != _lk:
		_lk = p
		if not traffic.seg_near(Vector2(p.x, p.z), Vector2(0.0, 1.0), 60.0).is_empty():
			_lk_road = p
	return _lk_road if _lk_road != Vector3.INF else p


func _player_on_foot() -> bool:
	var ce = game.get("car_entry")
	return ce != null and ce.has_method("driving") and not ce.driving()


func _space() -> PhysicsDirectSpaceState3D:
	var w: World3D = null
	if game is Node3D:
		w = (game as Node3D).get_world_3d()
	elif get_viewport() != null:
		w = get_viewport().world_3d
	return w.direct_space_state if w != null else null


func _clear_line(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	if space == null:
		return true
	_q.from = a
	_q.to = b
	return space.intersect_ray(_q).is_empty()


## The class of the road under a unit ("residential", "primary", ...), OFF_ROAD if none is near.
func _road_under(c: TrafficCar) -> String:
	if c.mode == "road" and not c.route.is_empty():
		return String(c.route[0].road[2])
	var gp := c.global_position
	var p := Vector2(gp.x, gp.z)
	# like Traffic.seg_near, but a piece across the unit's heading (the side road at a junction) scores worse
	var cx := floori(p.x / 40.0)
	var cz := floori(p.y / 40.0)
	var best := OFF_ROAD
	var bd := 12.0
	for t in game.tiles.values():
		if t.state != "ready":
			continue
		var grid: Dictionary = t.grid
		var segs: PackedFloat32Array = t.segs
		var roads: Array = t.roads
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var k := Vector2i(cx + dx, cz + dz)
				if not grid.has(k):
					continue
				for si in grid[k]:
					var o := int(si) * TileBuilder.SEG
					var road: Array = roads[int(segs[o + 4])]
					if road[2] in Traffic.NO_TRAFFIC:
						continue
					var a := Vector2(segs[o], segs[o + 1])
					var b := Vector2(segs[o + 2], segs[o + 3])
					var L := a.distance_to(b)
					if L < 0.1:
						continue
					var score := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) \
						+ (1.0 - absf((b - a).dot(c.f2) / L)) * 8.0
					if score < bd:
						bd = score
						best = String(road[2])
	return best


# ---------- tactics: follow, box in, PIT ----------

## Once a tick: who boxes in a stopped player, who lines up a PIT, and the gap each unit keeps.
func _tactics(pp: Vector3, level: int, on_foot: bool) -> void:
	var pspeed := _pvel.length()
	var chasing: Array = []
	for u in units:
		if u.state == "chase" and (u.car as TrafficCar).mode == "chase":
			chasing.append(u)
		elif String(u.sub) != "follow":
			_set_sub(u, "follow")
	# called off: on foot, level too low, out of sight, the player's speed or turning out of the window
	for u in chasing:
		var sub := String(u.sub)
		if sub.begins_with("pit"):
			var off := on_foot or level < PIT_LEVEL or not can_pit or not _seen_now or pspeed < PIT_MIN_V - 2.0 \
				or pspeed > PIT_MAX_V + 3.0 or absf(_pturn) > PIT_TURN * 1.6
			if sub == "pit_line" and float(u.sub_t) > PIT_LINE_T:
				off = true
			if sub == "pit_go" and float(u.sub_t) > PIT_GO_T:
				off = true
			if off:
				_end_pit(u)
		elif sub == "box_front" and (pspeed > 3.0 or on_foot):
			_set_sub(u, "follow")
	if level <= 0 or chasing.is_empty():
		return
	chasing.sort_custom(func(a, b): return (a.car as TrafficCar).global_position.distance_squared_to(pp) < (b.car as TrafficCar).global_position.distance_squared_to(pp))
	# box in: the nearest unit closes up behind (follow with BOX_GAP), the next drives round to the front
	if not on_foot and _still_t >= BOX_T and _seen_now:
		var have_front := false
		for u in chasing:
			if u.sub == "box_front":
				have_front = true
		if not have_front and chasing.size() >= 2:
			var u2: Dictionary = chasing[1]
			if String(u2.sub) == "follow" and (u2.car as TrafficCar).global_position.distance_to(pp) < 90.0:
				_set_sub(u2, "box_front")
	# PIT: one unit at a time, behind the player and near, from PIT_LEVEL up
	if can_pit and not on_foot and _player_node() == game.get("car") and level >= PIT_LEVEL and _seen_now and _pit_gap_t <= 0.0 \
			and pspeed >= PIT_MIN_V and pspeed <= PIT_MAX_V and absf(_pturn) < PIT_TURN:
		var busy := false
		for u in chasing:
			if String(u.sub).begins_with("pit"):
				busy = true
		if not busy:
			var pc := Vector2(pp.x, pp.z)
			for u in chasing:
				var c: TrafficCar = u.car
				var rel := Vector2(c.global_position.x, c.global_position.z) - pc
				if String(u.sub) == "follow" and float(u.pit_cd) <= 0.0 and u.sees and rel.length() < PIT_RANGE \
						and rel.dot(_pfwd) < -2.0 and c.f2.dot(_pfwd) > 0.8:
					var sd := Vector2(_pfwd.y, -_pfwd.x)
					u.pit_side = 1 if rel.dot(sd) >= 0.0 else -1
					_set_sub(u, "pit_line")
					break


func _set_sub(u: Dictionary, sub: String) -> void:
	if String(u.sub) == sub:
		return
	u.sub = sub
	u.sub_t = 0.0
	var c: TrafficCar = u.car
	if sub == "follow":
		var p := _player_node()
		if p != null and c.mode == "chase" and u.state == "chase":
			c.chase_target = p
		_lights(u, u.state != "leave" and u.state != "patrol")
	else:
		c.chase_target = _aim_of(u)
		if sub == "pit_warn":
			_lights_warn(u)
			pit_warns += 1
			pit_warning.emit(c, int(u.pit_side))
			c.set_meta("pit_until", _now() + PIT_WARN + PIT_GO_T + 2.0)


func _end_pit(u: Dictionary) -> void:
	u.pit_cd = PIT_COOLDOWN
	var level: int = wanted.level if wanted != null else PIT_LEVEL
	_pit_gap_t = maxf(_pit_gap_t, float(PIT_GAP[clampi(level, PIT_LEVEL, 5)]))
	u.back_t = PIT_BACK_T      # drop back before following again
	_set_sub(u, "follow")


## A PIT cut short by a state change (lost sight: search; level 0: leave; a fresh chase): the cooldowns still
## apply, or the unit could warn again the moment it sees him once more.
func _pit_abandon(u: Dictionary) -> void:
	if not String(u.get("sub", "follow")).begins_with("pit"):
		return
	u.pit_cd = PIT_COOLDOWN
	var level: int = wanted.level if wanted != null else PIT_LEVEL
	_pit_gap_t = maxf(_pit_gap_t, float(PIT_GAP[clampi(level, PIT_LEVEL, 5)]))
	var c: Variant = u.car
	if is_instance_valid(c) and (c as Node).has_meta("pit_until"):
		(c as Node).remove_meta("pit_until")


func _aim_of(u: Dictionary) -> Node3D:
	if u.get("aim") == null or not is_instance_valid(u.aim):
		var n := Node3D.new()
		n.name = "PoliceAim"
		add_child(n)
		u.aim = n
	return u.aim


func _free_aim(u: Dictionary) -> void:
	var a: Variant = u.get("aim")
	if a != null and is_instance_valid(a):
		(a as Node).queue_free()
	u.aim = null


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


# ---------- every physics frame: aim, gap and speed ----------

func _drive_units(dt: float) -> void:
	var pnode := _player_node()
	if pnode == null:
		return
	var pp := pnode.global_position
	# the player's ground speed, heading and turn rate, from where he is (works for any body)
	if _pp_prev != Vector3.INF and dt > 0.0:
		var mv := Vector2(pp.x - _pp_prev.x, pp.z - _pp_prev.z) / dt
		if mv.length() > 60.0:
			mv = Vector2.ZERO        # a teleport
			_trail.clear()
			_track.clear()
		var old_f := _pfwd
		_pvel = _pvel.lerp(mv, 0.35)
		if _pvel.length() > 2.0:
			_pfwd = _pvel.normalized()
		elif pnode.has_method("fwd"):
			var f3: Vector3 = pnode.fwd()
			if Vector2(f3.x, f3.z).length() > 0.1:
				_pfwd = Vector2(f3.x, f3.z).normalized()
		_pturn = lerpf(_pturn, old_f.angle_to(_pfwd) / dt, 0.2)
	_pp_prev = pp
	var p2 := Vector2(pp.x, pp.z)
	var on_foot := _player_on_foot()
	var away := out_of_reach()
	if away:
		_trail.clear()           # nor the way he flew
		_track.clear()
	if on_foot != _was_on_foot:
		_was_on_foot = on_foot
		_trail.clear()           # a car does not follow where he walked
		_track.clear()
	if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(p2) >= TRAIL_STEP:
		_trail.append(p2)
		if _trail.size() > TRAIL_MAX:
			_trail.remove_at(0)
	_still_t = _still_t + dt if _pvel.length() < BOX_SPEED else 0.0
	var level: int = wanted.level if wanted != null else 0
	var pc := Vector2(pp.x, pp.z)
	for u in units:
		var c: TrafficCar = u.car
		if not is_instance_valid(c) or not c.alive:
			continue
		u.sub_t = float(u.sub_t) + dt
		u.back_t = maxf(float(u.back_t) - dt, 0.0)
		# how the unit really moved this frame (TrafficCar.speed stays up while keep_off holds it in place)
		var cq := Vector2(c.global_position.x, c.global_position.z)
		var lastq: Vector2 = u.last_q
		u.vel = (cq - lastq) / dt if dt > 0.0 and lastq.x < 1e20 and cq.distance_to(lastq) < 5.0 else c.f2 * c.speed
		u.last_q = cq
		# lining up or warning beside him and he turns hard or slows: call it off this frame, not at the next
		# 4 Hz tick (his car sweeps sideways into the slot in a turn, which was a ram nobody telegraphed)
		var sub0 := String(u.sub)
		if (sub0 == "pit_line" or sub0 == "pit_warn") and (absf(_pturn) > PIT_TURN * 1.6 or _pvel.length() < PIT_MIN_V - 2.0):
			_end_pit(u)
		_keep_gap(u, level, on_foot)
		if away:
			c.keep_off = null        # he is over them, not in front of them
		if String(u.sub) != "follow":
			_place_aim(u, pp, level)
		if c.mode == "chase":
			if c._repath > float(u.get("repath", 0.0)) and not on_foot:
				_take_track(u)
			u.repath = c._repath
			_govern(u, level)
		if not on_foot and not away:
			_check_touch(u, pc, level)


## The gap a unit keeps to the player (TrafficCar.keep_off / keep_gap, centre to centre).
func _keep_gap(u: Dictionary, level: int, on_foot: bool) -> void:
	var c: TrafficCar = u.car
	var sub := String(u.sub)
	var pnode := _player_node()
	c.keep_off = pnode
	if on_foot:
		c.keep_gap = c.half_len + (armed.STANDOFF if armed != null and level >= armed.ARMED_LEVEL else GAP_FOOT)
	elif sub.begins_with("pit"):
		# lining up beside him: TrafficCar's keep-off rule would hold the unit back to a crawl next to a moving
		# car (it adds the target's speed only when keep_off is the chase target), so it keeps off its own aim
		# node instead; the slot itself leaves PIT_SIDE of air until the unit steers in
		c.keep_off = _aim_of(u)
		c.keep_gap = 0.5
	elif sub == "box_front":
		c.keep_gap = c.half_len + PLAYER_HALF + BOX_GAP - 0.3
	elif _still_t >= BOX_T or level <= 0:
		c.keep_gap = c.half_len + PLAYER_HALF + (BOX_GAP if level > 0 else GAP_CAR)
	else:
		var l := clampi(level, 1, 5)
		c.keep_gap = c.half_len + PLAYER_HALF + float(FOLLOW_GAP[l]) + float(FOLLOW_HEADWAY[l]) * _pvel.length()


## Where a boxing or pitting unit aims: a slot beside or in front of the player, with the aim node AIM_LEAD
## past it (TrafficCar.set_chase stops about 7 m short of its target at the target's own speed).
func _place_aim(u: Dictionary, pp: Vector3, _level: int) -> void:
	var c: TrafficCar = u.car
	var aim := _aim_of(u)
	var pc := Vector2(pp.x, pp.z)
	var q := Vector2(c.global_position.x, c.global_position.z)
	var sd := Vector2(_pfwd.y, -_pfwd.x)
	var sub := String(u.sub)
	var slot := pc
	var lead := _pfwd
	if sub == "box_front":
		slot = pc + _pfwd * (PLAYER_HALF + c.half_len + BOX_GAP)
		var to := slot - q
		lead = to.normalized() if to.length() > 2.0 else c.f2
		# round the player's car, not through it: aim at a point on a circle about him, stepping towards the slot
		var r := c.keep_gap + 1.0
		var near := Geometry2D.get_closest_point_to_segment(pc, q, slot)
		if near.distance_to(pc) < r - 0.2 and q.distance_to(slot) > 2.0:
			var a_u := (q - pc).angle()
			var a_s := (slot - pc).angle()
			var step := clampf(wrapf(a_s - a_u, -PI, PI), -0.8, 0.8)
			slot = pc + Vector2.from_angle(a_u + step) * maxf(r, (q - pc).length())
			lead = (slot - q).normalized()
	else:
		var side := float(u.pit_side)
		var lat := PLAYER_HW + c.half_w + (PIT_SIDE if sub != "pit_go" else -0.3)
		slot = pc + sd * side * lat - _pfwd * (PLAYER_HALF + c.half_len - PIT_OVERLAP) + _pvel * 0.1
		if sub == "pit_line":
			var rel := q - slot
			if rel.length() < 1.3 and absf(c.speed - _pvel.length()) < 3.0:
				_set_sub(u, "pit_warn")
		elif sub == "pit_warn" and float(u.sub_t) >= PIT_WARN:
			_set_sub(u, "pit_go")
	aim.global_position = Vector3(slot.x + lead.x * AIM_LEAD, pp.y, slot.y + lead.y * AIM_LEAD)


## The unit has just got a new sat-nav route (TrafficCar). At a junction the player, or the point ahead of him that
## a searching unit makes for, can lie nearest to a one-way side street: the route then leads round the block, and a
## unit that had him in plain sight turned round and lost him. When it stands on the way he went and that way is
## much shorter, it follows him: his track up to where he was last seen, then on to the target.
func _take_track(u: Dictionary) -> void:
	var c: TrafficCar = u.car
	var path: PackedVector2Array = c._path
	var t: Node3D = c.chase_target
	var n := _track.size()
	if path.size() < 2 or n < 2 or String(u.sub) != "follow" or t == null or (t != _target and t != _player_node()):
		return
	var p := Vector2(c.global_position.x, c.global_position.z)
	var tp := Vector2(t.global_position.x, t.global_position.z)
	var way := 0.0
	for i in range(1, path.size()):
		way += path[i - 1].distance_to(path[i])
	if way < TRACK_WORTH:
		return
	# the last place where his track passes the unit
	var i0 := n - 1
	while i0 >= 0 and p.distance_to(_track[i0]) > TRACK_NEAR:
		i0 -= 1
	if i0 < 0:
		return
	while i0 > 0 and p.distance_to(_track[i0 - 1]) < p.distance_to(_track[i0]):
		i0 -= 1
	var mine := PackedVector2Array([p])
	var length := 0.0
	for i in range(i0 + 1, n):
		length += mine[mine.size() - 1].distance_to(_track[i])
		mine.append(_track[i])
	length += mine[mine.size() - 1].distance_to(tp)
	mine.append(tp)
	if way < length + TRACK_WORTH or way < length * TRACK_TIMES:
		return
	# only along roads (he may have come over a field, a car park or water)
	for i in range(i0, n, 5):
		var d := _track[mini(i + 1, n - 1)] - _track[maxi(i - 1, 0)]
		if traffic.seg_near(_track[i], d.normalized() if d.length() > 0.1 else c.f2, TRACK_ROAD).is_empty():
			return
	c._path = mine
	c._pi = 0
	tracked += 1


## Speed governor for a chasing unit: sets chase_top for this frame.
func _govern(u: Dictionary, level: int) -> void:
	var c: TrafficCar = u.car
	var t: Node3D = c.chase_target
	if t == null or not is_instance_valid(t):
		return
	var gp := c.global_position
	var p := Vector2(gp.x, gp.z)
	var spd := c.speed
	var v: float = float(u.cap)
	var tp := Vector2(t.global_position.x, t.global_position.z)
	var dist := p.distance_to(tp)
	# corners on the route ahead (only while following the route; near the target it steers straight at it)
	var path: PackedVector2Array = c._path
	var n := path.size()
	var aim := tp
	if dist > 40.0 and n >= 2 and c._pi < n - 1:
		var j: int = c._pi + 1
		aim = path[j]
		var look := 8.0 + spd * 0.6
		var walked := p.distance_to(path[j])
		var k := j
		while walked < look and k < n - 1:
			walked += path[k].distance_to(path[k + 1])
			k += 1
			aim = path[k]
		v = minf(v, _corner_cap(p, path, j, spd))
	elif t == _player_node() and _trail.size() >= 3:
		# close behind him: brake for the bends he has just driven round (his trail), as the player would
		var best := INF
		var i0 := -1
		for m in range(_trail.size() - 1, maxi(_trail.size() - 40, 0) - 1, -1):
			var dd := p.distance_squared_to(_trail[m])
			if dd < best:
				best = dd
				i0 = m
		if i0 >= 1 and i0 < _trail.size() - 1 and best < 400.0:
			v = minf(v, _corner_cap(p, _trail, i0 + 1, spd))
	# junctions on the route (found once a tick by _scan_path)
	var jp: PackedVector2Array = u.jp
	var jv: PackedFloat32Array = u.jv
	for m in jp.size():
		var r2 := jp[m] - p
		var dj := r2.length()
		if dj < 90.0 and r2.dot(c.f2) > -1.0:
			v = minf(v, sqrt(jv[m] * jv[m] + 2.0 * DEC_PLAN * maxf(dj - 3.0, 0.0)))
	# the turn it is making now: the heading error TrafficCar steers out, with its obstacle bias added the way
	# _drive_chase adds it (a bias that holds it off a wall is no turn)
	var want := aim - p
	if want.length() > 0.5:
		var ang := absf(wrapf(atan2(want.x, want.y) - c._yaw, -PI, PI)
			+ c._avoid * TrafficCar.AVOID_TURN * clampf((dist - 8.0) / 10.0, 0.0, 1.0))
		if ang > TURN_SHARP:
			v = minf(v, TURN_V)
		elif ang > 0.05:
			v = minf(v, sqrt(A_LAT * want.length() / (2.0 * sin(ang))))
	# people in its path
	if int(traffic.get("_pn")) > 0:
		var look_p := 8.0 + spd * 1.6
		var pw := c.half_w + 0.9
		var pd: float = traffic._people_ahead(p, c.f2, gp.y, look_p, pw)
		# along the way it is about to turn too, not just straight down its bonnet: towards its aim, and leg by leg
		# along its sat-nav route (a person round a bend is otherwise seen only when it is too late to stop)
		var to_aim := aim - p
		if to_aim.length() > 1.0:
			pd = minf(pd, traffic._people_ahead(p, to_aim.normalized(), gp.y, minf(look_p, to_aim.length() + 4.0), pw))
		if n >= 2 and c._pi < n - 1:
			var a0 := p
			var acc := 0.0
			var k2: int = c._pi + 1
			while acc < look_p and k2 < n:
				var leg := path[k2] - a0
				var ll := leg.length()
				if ll > 0.5:
					# wider than the bonnet check: the unit cuts corners off its route line by a metre or so
					var hit: float = traffic._people_ahead(a0, leg / ll, gp.y, minf(ll, look_p - acc) + 1.0, pw + 0.6)
					if hit < INF:
						pd = minf(pd, acc + hit)
						break
				acc += ll
				a0 = path[k2]
				k2 += 1
		if pd < INF:
			v = minf(v, sqrt(2.0 * PEOPLE_DEC * maxf(pd - c.half_len - 2.5, 0.0)))
	# boxing in: come up slowly
	if String(u.sub) == "box_front":
		v = minf(v, 2.0 + sqrt(2.0 * 3.0 * maxf(dist - AIM_LEAD, 0.0)))
	if t == _player_node():
		var rel := tp - p
		# just after a PIT: drop back
		if float(u.back_t) > 0.0:
			v = minf(v, maxf(_pvel.length() - PIT_BACK_DV, 2.0))
		# he is coming straight at us: no head-on, pull up and let him by (then turn and follow)
		elif dist < 60.0 and rel.dot(c.f2) > 0.0 and _pvel.dot(-rel / maxf(dist, 0.1)) > 3.0 and c.f2.dot(_pfwd) < -0.3:
			v = minf(v, 1.5)
	c.chase_top = maxf(v, 0.0)


## The most a unit at p doing spd may drive so it takes every bend of polyline pts from index j on within the
## player's grip, braking at DEC_PLAN (bends within its braking distance plus 30 m).
static func _corner_cap(p: Vector2, pts: PackedVector2Array, j: int, spd: float) -> float:
	var n := pts.size()
	var v := 999.0
	var reach := spd * spd / (2.0 * DEC_PLAN) + 30.0
	var acc := p.distance_to(pts[j])
	while j < n - 1 and acc < reach:
		var a := pts[j - 1]
		var b := pts[j]
		var e := pts[j + 1]
		var l1 := a.distance_to(b)
		var l2 := b.distance_to(e)
		if l1 > 0.3 and l2 > 0.3:
			var th := acos(clampf((b - a).dot(e - b) / (l1 * l2), -1.0, 1.0))
			if th > 0.08:
				var r := maxf(minf(0.5 * minf(l1, l2), CORNER_HALF) / tan(minf(th, 3.0) * 0.5), 4.0)
				v = minf(v, sqrt(A_LAT * r + 2.0 * DEC_PLAN * maxf(acc - 2.0, 0.0)))
		acc += l2
		j += 1
	return v


## Junctions on a unit's sat-nav route: [points], [speeds through them]. Recomputed when the route changes.
func _scan_path(u: Dictionary, level: int) -> void:
	var c: TrafficCar = u.car
	var path: PackedVector2Array = c._path if c.mode == "chase" else PackedVector2Array()
	var nav = game.get("nav")
	if path.size() < 3 or nav == null or not nav.ready:
		if (u.jp as PackedVector2Array).size() > 0:
			u.jp = PackedVector2Array()
			u.jv = PackedFloat32Array()
		u.pkey = Vector3.INF
		return
	var key := Vector3(path[0].x, path[0].y, path.size())
	if key == u.pkey:
		return
	u.pkey = key
	var jp := PackedVector2Array()
	var jv := PackedFloat32Array()
	var jlv: float = JUNCTION_V[clampi(level, 0, 5)]
	for j in range(1, mini(path.size() - 1, 80)):
		var b := path[j]
		var nd: int = nav.nearest_node(b)
		if nd < 0 or nav.nodes[nd].distance_to(b) > 1.5:
			continue
		var adj: PackedInt32Array = nav.adj[nd]
		if adj.size() < 2:
			continue
		# which edge the route comes in on and leaves by
		var din := (path[j - 1] - b).normalized()
		var dout := (path[j + 1] - b).normalized()
		var e_in := -1
		var e_out := -1
		var b_in := -2.0
		var b_out := -2.0
		var top_cls := 9
		for e in adj:
			var ep: PackedVector2Array = nav.edge_points(e, nd)
			if ep.size() < 2:
				continue
			var dd := (ep[1] - ep[0]).normalized()
			if dd.dot(din) > b_in:
				b_in = dd.dot(din)
				e_in = e
			if dd.dot(dout) > b_out:
				b_out = dd.dot(dout)
				e_out = e
			top_cls = mini(top_cls, int(nav.e_cls[e]))
		# onto a smaller road: be down to its cap by here
		var v_here := 99.0
		if e_out >= 0:
			v_here = road_cap(NAV_ROAD[clampi(int(nav.e_cls[e_out]), 0, 4)], level)
		if adj.size() >= 3:
			if _signal_at(b):
				v_here = minf(v_here, SIGNAL_V)
			else:
				# give way when entering a bigger road, slow for any turn at a junction. Straight on along the
				# bigger road past a side road: no slowing.
				var turning := din.dot(-dout) < 0.85
				var give_way := e_in >= 0 and int(nav.e_cls[e_in]) > top_cls
				if turning or give_way:
					v_here = minf(v_here, jlv)
		if v_here < 98.0:
			jp.append(b)
			jv.append(v_here)
	u.jp = jp
	u.jv = jv


## A signal junction (Traffic's signal table) at or right by point b.
func _signal_at(b: Vector2) -> bool:
	var sig = traffic.get("_sig")
	if sig == null or (sig as Dictionary).is_empty():
		return false
	var k := Traffic.jkey(b)
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			if (sig as Dictionary).has(k + Vector2i(dx, dz)):
				return true
	return false


## Count a ram (a unit's body overlapping the player's car while it drives into him), and land a PIT.
func _check_touch(u: Dictionary, pc: Vector2, level: int) -> void:
	var c: TrafficCar = u.car
	var q := Vector2(c.global_position.x, c.global_position.z)
	var d := q.distance_to(pc)
	var sub := String(u.sub)
	if sub == "pit_go":
		var sd := Vector2(_pfwd.y, -_pfwd.x)
		var rel := q - pc
		# a side-on touch on its own side of him (not a nudge from straight behind, which is no PIT)
		var lat := rel.dot(sd) * float(u.pit_side)
		if lat > 0.4 and lat < PLAYER_HW + c.half_w + 0.15 and absf(rel.dot(_pfwd)) < PLAYER_HALF + c.half_len - 0.4:
			_strike(u)
			return
	if d > c.half_len + PLAYER_HALF + 1.0:
		u.touch = false
		return
	var over := _obb_overlap(q, c.f2, c.half_len, c.half_w, pc, _pfwd, PLAYER_HALF, PLAYER_HW)
	if over and not bool(u.touch):
		# the unit's doing when it was closing on him faster than he was closing on it (as wanted.gd judges it);
		# the moments after a PIT are part of the PIT
		var nrm := (pc - q).normalized()
		var uv: Vector2 = u.vel
		if uv.dot(nrm) > _pvel.dot(-nrm) + 0.5 and sub != "pit_go" and float(u.back_t) <= 0.0:
			rams += 1
			rams_at[clampi(level, 0, 5)] += 1
	u.touch = over


func _strike(u: Dictionary) -> void:
	var c: TrafficCar = u.car
	var car = game.get("car")
	pits += 1
	c.set_meta("pit_until", _now() + 2.0)
	if car is RigidBody3D and not (car as RigidBody3D).freeze:
		var rb := car as RigidBody3D
		var sd := Vector3(_pfwd.y, 0.0, -_pfwd.x)
		var push := -sd * float(u.pit_side)      # away from the unit
		rb.apply_impulse(push * rb.mass * PIT_DV, -Vector3(_pfwd.x, 0.0, _pfwd.y) * 1.5)
	u.touch = true
	pit_struck.emit(c)
	_end_pit(u)


## Two boxes on the ground overlap (separating axis test).
static func _obb_overlap(a: Vector2, af: Vector2, ahl: float, ahw: float, b: Vector2, bf: Vector2, bhl: float, bhw: float) -> bool:
	var a_s := Vector2(af.y, -af.x)
	var b_s := Vector2(bf.y, -bf.x)
	var d := b - a
	for ax in [af, a_s, bf, b_s]:
		var axis: Vector2 = ax
		var ra := ahl * absf(af.dot(axis)) + ahw * absf(a_s.dot(axis))
		var rb := bhl * absf(bf.dot(axis)) + bhw * absf(b_s.dot(axis))
		if absf(d.dot(axis)) > ra + rb:
			return false
	return true


# ---------- units ----------

func _spawn_unit(pp: Vector3, level: int) -> void:
	var back := Vector3.BACK
	if game.get("cam") != null and (game.cam as Node3D).is_inside_tree():
		back = (game.cam as Node3D).global_transform.basis.z   # the camera looks along -Z: +Z is behind it
	back.y = 0.0
	if back.length() < 0.01:
		back = Vector3.BACK
	back = back.normalized()
	# up to 8 candidate places, behind the camera first, then anywhere round; the first with a road wins
	var pos := Vector3.INF
	for k in 8:
		var spread := 1.2 if k < 4 else PI
		var dir := back.rotated(Vector3.UP, _rng.randf_range(-spread, spread))
		var cand := pp + dir * _rng.randf_range(SPAWN_MIN, SPAWN_MAX)
		var to := pp - cand
		if armed != null and armed.in_view(cand):
			continue
		if not traffic.seg_near(Vector2(cand.x, cand.z), Vector2(to.x, to.z).normalized(), 24.0).is_empty():
			pos = cand
			break
	if pos == Vector3.INF:
		return
	var kind: String = armed.next_kind(level) if armed != null else "patrol"
	var c: TrafficCar = traffic.spawn_special(armed.style_for(kind) if armed != null else STYLE, pos, pp - pos, LIVERY)
	if c == null:
		return
	if c.mode == "stop":
		traffic.release(c)     # no road there: try another place next time
		return
	c.set_meta("police", true)
	var u := {"car": c, "bar": _take_bar(c), "state": "patrol", "sees": false, "t": 0.0, "foot": -1,
		"sub": "follow", "sub_t": 0.0, "aim": null, "cap": road_cap(_road_under(c), level), "jp": PackedVector2Array(),
		"jv": PackedFloat32Array(), "pkey": Vector3.INF, "touch": false, "pit_cd": 4.0, "pit_side": 1,
		"back_t": 0.0, "vel": Vector2.ZERO, "last_q": Vector2(INF, INF), "repath": 0.0}
	units.append(u)
	if armed != null:
		armed.unit_spawned(u, kind)
	if level > 0:
		if _away or (wanted != null and wanted.last_known != Vector3.INF and not _seen_now):
			_go_search(u)
		else:
			_go_chase(u, _player_node())
	else:
		_lights(u, false)


func _go_chase(u: Dictionary, target: Node3D) -> void:
	var c: TrafficCar = u.car
	if u.state == "leave" and int(u.foot) >= 0:
		_foot_off(int(u.foot))     # an officer walking back gets in at once when the chase starts again
	_pit_abandon(u)
	u.sub = "follow"
	u.sub_t = 0.0
	c.set_chase(target)
	u.state = "chase" if target != _target else "search"
	_lights(u, true)


func _go_search(u: Dictionary) -> void:
	_go_chase(u, _target)


func _go_leave(u: Dictionary) -> void:
	var c: TrafficCar = u.car
	u.state = "leave"
	u.t = 0.0
	_pit_abandon(u)
	u.sub = "follow"
	_lights(u, false)
	if int(u.foot) >= 0:
		_foot[int(u.foot)].back = true
		c.stop_here()          # wait for the officer; _foot_off() sends the car on its way
	elif c.mode != "road":
		c.set_road()


func _release_unit(u: Dictionary) -> void:
	var c: Variant = u.car
	u.state = "gone"
	var fk := int(u.foot)
	u.foot = -1
	if fk >= 0:
		_foot_off(fk)
	if u.bar != null:
		_give_bar(u.bar)
		u.bar = null
	_free_aim(u)
	if is_instance_valid(c):
		var tc := c as TrafficCar
		if tc.has_meta("police"):
			tc.remove_meta("police")
		if tc.has_meta("pit_until"):
			tc.remove_meta("pit_until")
		traffic.release(tc)


func _lights(u: Dictionary, on: bool) -> void:
	var bar: Node3D = u.bar
	if bar == null:
		return
	_lamps(bar, _mat_a if on else _mat_off, _mat_b if on else _mat_off)


## Light the bar, and the beacons of the car it stands on when that body has its own (the bar is then hidden; it
## still says what the lamps are doing, for police_armed.gd and the roadblocks).
func _lamps(bar: Node3D, right: Material, left: Material) -> void:
	(bar.get_child(1) as MeshInstance3D).material_override = right
	(bar.get_child(2) as MeshInstance3D).material_override = left
	var c := bar.get_parent() as TrafficCar
	if c != null and c.parts.has("beacons"):
		for b in c.parts.beacons[0]:
			(b as MeshInstance3D).material_override = left
		for b in c.parts.beacons[1]:
			(b as MeshInstance3D).material_override = right


## The PIT telegraph: both lamps strobe white together.
func _lights_warn(u: Dictionary) -> void:
	var bar: Node3D = u.bar
	if bar == null:
		return
	_lamps(bar, _mat_w, _mat_w)


func _set_sirens(on: bool) -> void:
	if on == sirens:
		return
	sirens = on
	siren_changed.emit(on)


# ---------- light bars (pooled) ----------

func _lamp_mat(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


func _take_bar(c: TrafficCar) -> Node3D:
	var bar: Node3D
	if _bars_free.is_empty():
		bar = Node3D.new()
		bar.name = "LightBar"
		var base := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.1, 0.1, 0.26)
		base.mesh = bm
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.06, 0.06, 0.07)
		base.material_override = dark
		base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bar.add_child(base)
		var lm := BoxMesh.new()
		lm.size = Vector3(0.44, 0.1, 0.22)
		for side in [-1.0, 1.0]:
			var lamp := MeshInstance3D.new()
			lamp.mesh = lm
			lamp.position = Vector3(0.27 * side, 0.1, 0.0)
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bar.add_child(lamp)
		# child 3: the side livery (one shared mesh per body style, one draw call); 4, 5: "POLICE" on the
		# bonnet and the tailgate. Visual only, near the camera only.
		var liv := MeshInstance3D.new()
		liv.name = "Livery"
		liv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		liv.visibility_range_end = LIVERY_RANGE
		bar.add_child(liv)
		for k in 2:
			var lab := Label3D.new()
			lab.text = "POLICE"
			lab.font_size = 64
			lab.outline_size = 0
			lab.modulate = Color(0.05, 0.12, 0.45)
			lab.visibility_range_end = LIVERY_RANGE
			bar.add_child(lab)
	else:
		bar = _bars_free.pop_back()
		bar.get_parent().remove_child(bar)
	c.add_child(bar)
	bar.position = Vector3(0.0, CarModel.roof_top(c.style) + 0.03, -0.15)
	if c.parts.has("beacons"):
		bar.visible = false        # the patrol car's body has its own light bar, livery and lettering
		return bar
	_fit_livery(bar, c.style)
	bar.visible = true
	return bar


## Place the livery children of a light bar for a body style (the bar sits on the roof; these are in car space).
func _fit_livery(bar: Node3D, style: String) -> void:
	var back := -bar.position
	var liv := bar.get_child(3) as MeshInstance3D
	liv.mesh = _livery_mesh(style)
	liv.position = back
	var shell := CarModel._profile(style, "shell")
	var nose := CarModel._reach(shell, 0.85, 1.0)
	var tail := CarModel._reach(shell, 0.8, -1.0)
	# bonnet: flat, the text's top towards the windscreen so it reads to someone in front of the car
	var bz := nose - 0.55
	var bonnet := CarModel._span(shell, bz).y
	var lb := bar.get_child(4) as Label3D
	lb.pixel_size = 0.0042
	lb.position = back + Vector3(0.0, bonnet + 0.02, bz)
	lb.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	# tailgate, facing back
	var lt := bar.get_child(5) as Label3D
	lt.pixel_size = 0.0026
	lt.position = back + Vector3(0.0, 0.8, tail - 0.02)
	lt.rotation = Vector3(0.0, PI, 0.0)


## Battenburg-style side band for a body style: two rows of alternating blue and yellow squares along each
## side at door height, as flat quads standing just off the paint. Built once per style and shared.
static var _liv_meshes := {}
const LIVERY_RANGE := 160.0
const BAND_BLUE := Color(0.06, 0.2, 0.62)
const BAND_YELLOW := Color(0.98, 0.84, 0.05)

static func _livery_mesh(style: String) -> Mesh:
	if _liv_meshes.has(style):
		return _liv_meshes[style]
	var st: Dictionary = CarModel.spec(style)
	var shell := CarModel._profile(style, "shell")
	var hl := float(st.get("len", 4.2)) * 0.5
	var y0 := 0.5
	var y2 := 0.84
	var y1 := (y0 + y2) * 0.5
	# from just ahead of the rear bumper to where the bonnet drops below the band's top edge
	var z0 := CarModel._reach(shell, y2, -1.0) + 0.3
	var z1 := CarModel._reach(shell, y2, 1.0) - 0.35
	z0 = maxf(z0, -hl + 0.3)
	z1 = minf(z1, hl - 0.6)
	var n := maxi(4, int(round((z1 - z0) / 0.36)))
	var dz := (z1 - z0) / n
	var stool := SurfaceTool.new()
	stool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		for i in n:
			var za := z0 + dz * i
			var zb := za + dz
			var hw := CarModel._half(st, (za + zb) * 0.5)
			for row in 2:
				var ya := y0 if row == 0 else y1
				var yb := y1 if row == 0 else y2
				# the side leans in towards the top (CarModel.SEC_SHELL): about 1 cm at the bottom, 3 cm at the top
				var xa: float = side * (hw - 0.01 * (1 - row) - 0.02 * row + 0.008)
				var xb: float = side * (hw - 0.02 * (1 - row) - 0.03 * row + 0.008)
				var col := BAND_BLUE if (i + row) % 2 == 0 else BAND_YELLOW
				var q := [Vector3(xa, ya, za), Vector3(xa, ya, zb), Vector3(xb, yb, zb), Vector3(xb, yb, za)]
				for idx in [0, 1, 2, 0, 2, 3]:
					stool.set_color(col)
					stool.set_normal(Vector3(side, 0.0, 0.0))
					stool.add_vertex(q[idx])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.35
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := stool.commit()
	mesh.surface_set_material(0, m)
	_liv_meshes[style] = mesh
	return mesh


func _give_bar(b: Variant) -> void:
	if not is_instance_valid(b) or (b as Node3D).is_queued_for_deletion():
		return
	var bar: Node3D = b
	_lamps(bar, _mat_off, _mat_off)
	if bar.get_parent() != null:
		bar.get_parent().remove_child(bar)
	add_child(bar)
	bar.visible = false
	_bars_free.append(bar)


# ---------- on foot ----------

func _check_foot(pp: Vector3, level: int) -> void:
	if level <= 0 or not _player_on_foot():
		return
	if armed != null and armed.active():
		return                    # armed officers make the arrest
	for u in units:
		if int(u.foot) >= 0 or u.state != "chase":
			continue
		var c: TrafficCar = u.car
		if c.speed < 2.0 and c.global_position.distance_to(pp) < FOOT_RANGE:
			var k := _foot_take()
			if k < 0:
				return
			var f: Dictionary = _foot[k]
			f.car = c
			f.on = true
			f.back = false
			f.bust_t = 0.0
			f.gy_t = 0
			u.foot = k
			var side := Vector3(c.f2.y, 0.0, -c.f2.x) * (c.half_w + 0.6)
			var n: Node3D = f.node
			n.visible = true
			n.global_position = c.global_position + side


## Index of a free officer (made if the pool is not full), or -1.
func _foot_take() -> int:
	for k in _foot.size():
		if not _foot[k].on:
			return k
	if _foot.size() >= MAX_FOOT:
		return -1
	var n := Node3D.new()
	n.name = "Officer"
	var fig: Node3D = null
	if _figure_script != null:
		fig = _figure_script.new()
		if fig.has_method("configure"):
			fig.configure({"cast": "police", "top": "#1a2230", "legs": "#141922", "shoes": "#0b0b0c", "hair": "#2a2018", "height": 1.8})
		n.add_child(fig)
	else:
		var mi := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.28
		cap.height = 1.8
		mi.mesh = cap
		mi.position.y = 0.9
		n.add_child(mi)
	add_child(n)
	n.visible = false
	_foot.append({"node": n, "fig": fig, "car": null, "on": false, "bust_t": 0.0, "back": false, "gy_t": 0})
	return _foot.size() - 1


func _foot_off(k: int) -> void:
	var f: Dictionary = _foot[k]
	f.on = false
	(f.node as Node3D).visible = false
	f.car = null
	for u in units:
		if int(u.foot) == k:
			u.foot = -1
			var c: Variant = u.car
			if u.state == "leave" and is_instance_valid(c) and (c as TrafficCar).mode == "stop":
				(c as TrafficCar).set_road()


func _move_foot(dt: float) -> void:
	var pnode := _player_node()
	if pnode == null:
		return
	var pp := pnode.global_position
	var level: int = wanted.level if wanted != null else 0
	for k in _foot.size():
		var f: Dictionary = _foot[k]
		if not f.on:
			continue
		var n: Node3D = f.node
		var goal := pp
		if f.back or level == 0 or not _player_on_foot():
			var car = f.car
			if car == null or not is_instance_valid(car):
				_foot_off(k)
				continue
			goal = (car as Node3D).global_position
			var back := goal - n.global_position
			if Vector2(back.x, back.z).length() < (car as TrafficCar).half_w + 1.4:
				_foot_off(k)
				continue
		elif not _seen_now and wanted != null and wanted.last_known != Vector3.INF:
			goal = wanted.last_known
		var to := goal - n.global_position
		to.y = 0.0
		var d := to.length()
		var spd := 0.0
		if d > 1.2:
			spd = FOOT_SPEED
			var step := to / d * minf(spd * dt, d - 1.1)
			var p := n.global_position + step
			f.gy_t = int(f.gy_t) - 1
			if int(f.gy_t) <= 0:      # the ground under the officer, eight times a second is plenty
				f.gy_t = 8
				p.y = traffic.ground_at(Vector2(p.x, p.z), p.y)
			n.global_position = p
			n.rotation.y = atan2(-to.x, -to.z)
		var fig = f.fig
		if fig != null and fig.has_method("set_motion"):
			fig.set_motion(spd, true, 0.0)
		# bust: close to the player, who is on foot, while wanted
		if level > 0 and not f.back and _player_on_foot() and n.global_position.distance_to(pp) < BUST_FOOT:
			f.bust_t = float(f.bust_t) + dt
			if f.bust_t > BUST_FOOT_T:
				_bust()
				return
		else:
			f.bust_t = 0.0


func _check_car_bust(pp: Vector3, level: int, dt: float) -> void:
	if level <= 0 or _player_on_foot() or out_of_reach():
		_bust_t = 0.0
		return
	var car = _player_node()
	var still := car != null and car is RigidBody3D and (car as RigidBody3D).linear_velocity.length() < 1.0 and _pvel.length() < 1.0
	var near := false
	for u in units:
		var c: TrafficCar = u.car
		if u.state == "chase" and c.global_position.distance_to(pp) - c.half_len - PLAYER_HALF < BUST_GAP:
			near = true
	if still and near:
		_bust_t += dt
		if _bust_t > BUST_CAR_T:
			_bust()
	else:
		_bust_t = 0.0


func _bust() -> void:
	if not can_bust or _after_scene > 0.0 or _in_scene():
		return
	busts += 1
	_bust_t = 0.0
	if wanted != null:
		wanted.clear()
	for f in _foot:
		if f.on:
			f.back = true
	busted.emit()
