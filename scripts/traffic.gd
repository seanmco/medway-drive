class_name Traffic
extends Node3D
## Other vehicles. They follow the road network around the player: keep left, obey one-way streets,
## pick a way at each junction, slow for bends and queue behind each other and the player.
## They are spawned out of sight around the player and put back in a pool once far away.
##
## 1.8.0: vehicle types (cars, panel van, SUV, estate, single-deck bus), give way at the end of
## minor roads and at roundabout entries, traffic signals, braking for people, a vehicle pool, distance
## level of detail, and special vehicles (spawn_special) with a "chase" mode for the police later.
##
## ---------------------------------------------------------------------------------------------
## INTEGRATION (what main.gd does / may do)
##  - Already in main.gd, unchanged:  traffic = Traffic.new(); traffic.game = self; add_child(traffic)
##    (setup(game) does the same as `traffic.game = self` and may be used instead).
##    traffic.max_cars (quality table), traffic.clear(), traffic.set_physics_process(), traffic.cars,
##    traffic.rb_done, traffic.last_us keep working as before.
##  - Pedestrians module: traffic.set_people_provider(callable). The callable is called as
##    callable.call(centre: Vector3, radius: float) and must return a PackedVector3Array (or an Array of
##    Vector3) of the people near `centre` (feet positions). Cars brake for anyone in their path.
##    Pass Callable() to switch it off. It is called every second physics step.
##  - Police (later): var c: TrafficCar = traffic.spawn_special("estate", pos, heading)   # any CarModel
##    style, heading a Vector3/Vector2 direction or a yaw in radians; it snaps to the nearest road within
##    25 m (else stands still at pos). c.set_chase(target_node) drives toward a Node3D; c.set_road()
##    returns to normal traffic; c.stop_here() stops; traffic.release(c) returns it to the pool.
##    Special vehicles are not removed for distance and do not count toward max_cars.
##  - Optional, for the test printout in main.gd _traffic_stats(): add
##      print("TEST traffic rules: signals %d, signal stops %d, give-way stops %d, people brakes %d, pooled %d" % [traffic.signal_count(), traffic.signal_stops, traffic.gave_way, traffic.people_brakes, traffic.pooled()])
##  - Optional: traffic.show_signals = false hides the signal heads drawn by this module (for when the
##    street-furniture module draws its own heads; it can read traffic.signal_state()/signals_near()).
##  - On foot (player.gd INTEGRATION step 11) is ALREADY DONE here: when game.car_entry.camera_on_foot(),
##    traffic spawns, despawns and switches LOD around game.player, still queues behind / gives way to the
##    empty game.car where it stands, and brakes for the player on foot like for any person. Do not edit _step.
##  - signal car_pooled(car) fires whenever a vehicle leaves the world (distance, clear(), release(), dead);
##    police.gd connects to it by itself. A car with alive == false (car_entry's _shell_from_traffic) is
##    removed at the next step, special or not.
##  - REQUIRED fix in scripts/car_entry.gd (not owned by this module; the integration agent must make it):
##    the single-deck "bus" is in CarModel.TRAFFIC_ONLY, not CarModel.STYLES, and car_entry indexes
##    CarModel.STYLES[style] (gap(), _box_shape(), seat_local(), door_local(), _make_shell(), _try_enter()),
##    so pressing the enter key within 8 m of a bus crashes. In car_entry.find_car(), in the traffic loop,
##    right after `var style := _traffic_style(c)` add:
##        if not CarModel.STYLES.has(style):
##            continue      # buses are not drivable
##    and, so a police unit is not taken mid-chase (optional), skip `c.special and c.mode == "chase"`.
##  - --autotest / --bench drive suites: set game.wanted.enabled = false and game.police.enabled = false
##    there (see wanted.gd), or bumps into traffic during the drive test raise a wanted level.
## No input actions. Headless test: tools/traffic_test.gd
##   godot --headless --path . --script res://tools/traffic_test.gd
## ---------------------------------------------------------------------------------------------
##
## Signals: the map data (data/tiles) has no highway=traffic_signals points (checked 20 Dec 2026), so
## signals go by rule: a junction node where four or more drivable road pieces meet, at least three of
## them tertiary or bigger (two main roads crossing), none a motorway, not on a roundabout, is
## signal-controlled. Two phases split by the
## biggest road's axis; 15 s green, 3 s amber, 2 s all-red each, offset per junction.
## Give way: at a junction of three or more road pieces (no signals, not a roundabout), a car gives way
## when its road is of a lower class than another road there, or of the same class but ends there (no
## straight-on continuation of the same class). Slip roads merge without stopping.

var game: Node = null
var max_cars := 60
var blocks: Node = null           # scripts/police_roadblocks.gd: where traffic must queue
var cars: Array[TrafficCar] = []
var _spawn_t := 0.0
var _rng := RandomNumberGenerator.new()
var _tick := 0
var last_us := 0   # time spent last physics step, for the test
var rb_done := 0  # cars that went round a roundabout and left by an exit (for the test)
var gave_way := 0        # cars that came to a stop at a give-way line for crossing traffic (for the test)
var signal_stops := 0    # cars that came to a stop at a red or amber signal (for the test)
var people_brakes := 0   # times a car braked for someone in its path (for the test)
var show_signals := true

const NO_TRAFFIC := ["track", "pedestrian", "service", "living_street", "busway", "raceway", "road"]
const SPEED := {   # m/s
	"motorway": 31.0, "motorway_link": 18.0, "trunk": 26.0, "trunk_link": 16.0,
	"primary": 17.0, "primary_link": 13.0, "secondary": 15.5, "secondary_link": 12.0,
	"tertiary": 13.5, "tertiary_link": 11.0, "unclassified": 12.0, "residential": 10.5,
}
const RANK := {"motorway": 6, "trunk": 5, "primary": 4, "secondary": 3, "tertiary": 2, "unclassified": 1, "residential": 1}
const COLOURS := ["#e8e8e8", "#1b1c1e", "#5d6166", "#a8adb3", "#1d3b6e", "#7a1215", "#2f4f3a",
	"#c9c4b8", "#0f2a4a", "#e2e2dc", "#3a3d42", "#8a6a3c", "#b22222", "#24476b", "#f0f0f0", "#26282b"]
const VAN_COLOURS := ["#f2f2f0", "#f2f2f0", "#e8e8e8", "#a8adb3", "#1d3b6e", "#3a3d42"]
const BUS_COLOURS := ["#1d6b4f", "#c8a43a", "#24476b", "#7a1215"]
const CAR_STYLES := ["hatch", "civic", "fiesta", "golf"]
## Shares of all traffic but buses (docs/INTEGRATE_2_1.md, new cars step 4); the rest is CAR_STYLES in equal parts.
const STYLE_WEIGHTS := [["van", 0.09], ["smallvan", 0.05], ["pickup", 0.03], ["suv", 0.12], ["estate", 0.10],
	["saloon", 0.04], ["city", 0.07], ["hothatch", 0.03], ["coupe", 0.02], ["mini", 0.01], ["tuner", 0.007],
	["wedge", 0.006], ["gt", 0.007], ["executive", 0.02]]

# one far mesh instead of the body and wheels: from FAR_OUT m, until back within FAR_IN (the body's own far level of
# detail starts at CarModel.LOD_MID, so the change of node does not change the picture)
const FAR_OUT := 95.0
const FAR_IN := 84.0

# pool of vehicles out of use, by style
const POOL_MAX := 90
var _pool := {}
var _pool_n := 0
var _n_special := 0
var _path_budget := 0
var _clock := 0.0
var _dt := 1.0 / 60.0

# per-step copies of each car's state (index = index in `cars`), so the look-ahead loops do not
# call into the engine for transforms
var _cp := PackedVector2Array()
var _cy := PackedFloat32Array()
var _cf := PackedVector2Array()
var _cv := PackedFloat32Array()
var _crb := PackedByteArray()
var _chl := PackedFloat32Array()
var _chw := PackedFloat32Array()
var _ck: Array[Vector4i] = []         # the piece of road it is on (TrafficCar.seg_key), how far along it, its lane offset
var _cd := PackedFloat32Array()
var _cl := PackedFloat32Array()
const STAND := 0.3               # m/s: slower than this is standing
const RING_WAIT := 6.0           # seconds that every car of a ring must have stood before one is let go
var rings: Array[int] = []       # sizes of the rings of waiting cars that had to be opened (for the test)
var _mroom := INF                # side outputs of _room() and _first_of()
var _o_w := 0
var _o_a := []
var _o_b := []

# people (pedestrians module): positions bucketed in 16 m cells via a sorted key list (no allocation)
const PCELL := 16.0
var _people_cb := Callable()
var _ppl := PackedVector3Array()
var _pkeys := PackedInt64Array()
var _pn := 0
var _on_foot := false            # the player is out of the car this step (car_entry.camera_on_foot())
var _foot_p := Vector3.ZERO      # ... standing here

## Emitted when a vehicle leaves the world for the pool (or is freed because the pool is full), whoever
## removed it (distance, clear(), release(), taken over by the player). Police drop their unit on it.
signal car_pooled(car: TrafficCar)

# signals: junction key -> {"p": Vector2, "h": float, "axis": Vector2, "back": float, "off": float, "apps": [[dir in, width], ...]}
const SIG_GREEN := 15.0
const SIG_AMBER := 3.0
const SIG_CYCLE := 40.0
const SCAN_CHUNK := 500
const MAX_POSTS := 32
var _sig := {}
var _sig_tile := {}     # tile key -> [junction keys]
var _scanned := {}      # tile key -> the tile Dictionary that was scanned
var _scan := {}         # tile being scanned now
var _stale := []        # keys of unloaded tiles whose junctions are still to be forgotten, one per step
# Periodic jobs that are due. At most one runs per step, and none in a step that built or placed a car, so
# their costs never add up in one physics step (2.0.1).
var _lod_due := false
var _scan_due := false
var _vis_due := false
var _placed := false    # this step built a car or took one from the pool (it may have gone straight back)
var _ltouch := []       # side output of links(): [[road, far end, can traffic come in along it], ...] for every piece touching the point
var _mm_pole: MultiMeshInstance3D = null
var _mm_lamp: MultiMeshInstance3D = null


func _ready() -> void:
	_rng.randomize()
	# the far meshes' materials, made before main.gd starts any tile worker: the workers fill the same table
	# (CarModel.parked_mesh, under main.park_lock, which a physics step must not wait for), so from here on
	# TrafficCar.far_mesh() only reads it
	for m in TrafficCar.FAR_MATS + ["car_trim", "glass_clear"]:
		CarModel._shared(m)
	# the same for the door table, which a worker loading a parked car's body reads (CarModel._load_set)
	for st in CarModel.STYLES.keys() + CarModel.TRAFFIC_ONLY.keys():
		CarModel.doors_of(st)


func setup(g: Node) -> void:
	game = g


func clear() -> void:
	for c in cars:
		_to_pool(c)
	cars.clear()
	_n_special = 0


## Vehicles waiting in the pool.
func pooled() -> int:
	return _pool_n


func signal_count() -> int:
	return _sig.size()


func set_people_provider(cb: Callable) -> void:
	_people_cb = cb
	if not cb.is_valid():
		_pn = 0


func _physics_process(dt: float) -> void:
	if game == null or not game.playing or game.waiting_spawn:
		return
	var t0 := Time.get_ticks_usec()
	_step(dt)
	last_us = Time.get_ticks_usec() - t0


func _step(dt: float) -> void:
	_clock += dt
	_dt = dt
	_path_budget = 1
	# pp: the player's car (an obstacle to queue behind and give way to, wherever it stands).
	# fp: where the player is (the car, or the person on foot): traffic spawns, despawns and is drawn around it.
	var pp: Vector3 = game.car.global_position
	var fp := pp
	_on_foot = false
	var ce = game.get("car_entry")
	if ce != null and ce.has_method("camera_on_foot") and ce.camera_on_foot() and game.get("player") != null:
		_on_foot = true
		fp = (game.player as Node3D).global_position
		_foot_p = fp
	_placed = false
	_spawn_t -= dt
	if _spawn_t <= 0.0 and cars.size() - _n_special < max_cars:
		_spawn_t = 0.05 if cars.size() - _n_special < max_cars / 2 else 0.25
		for k in 8:
			if _try_spawn(fp) or _placed:
				break
	var i := cars.size() - 1
	while i >= 0:
		var c := cars[i]
		# dead cars go (a special vehicle too, e.g. one the player took over: car_entry sets alive = false)
		if not is_instance_valid(c):
			cars.remove_at(i)
		elif not c.alive or (not c.special and c.position.distance_to(fp) > 480.0):
			cars.remove_at(i)
			if c.special:
				_n_special -= 1
			_to_pool(c)
		i -= 1
	_tick += 1
	_cache()
	if _people_cb.is_valid() and _tick % 2 == 0:
		_refresh_people(fp)
	for k in cars.size():
		var c := cars[k]
		if c.mode == "road" and (k + _tick) % 3 == 0:   # the look-ahead is the costly part: each car updates it every third step
			c.target_speed = _target_speed(c, k, pp)
		c.drive(dt)
	if _tick % 15 == 0:
		_lod_due = true
	elif _tick % 15 == 7:
		_vis_due = true
	if _tick % 20 == 3:
		_scan_due = true
	if _placed:
		return
	if _lod_due:
		_lod_due = _lod_pass(fp)
	elif _vis_due:
		_vis_due = false
		_signal_visuals(fp)
	else:
		_scan_step()


func _cache() -> void:
	var n := cars.size()
	if _cp.size() != n:
		_cp.resize(n)
		_cy.resize(n)
		_cf.resize(n)
		_cv.resize(n)
		_crb.resize(n)
		_chl.resize(n)
		_chw.resize(n)
		_ck.resize(n)
		_cd.resize(n)
		_cl.resize(n)
	for k in n:
		var c := cars[k]
		var p := c.position
		_cp[k] = Vector2(p.x, p.z)
		_cy[k] = p.y
		_cf[k] = c.f2
		_cv[k] = c.speed
		_crb[k] = 1 if c.cur_rb else 0
		_chl[k] = c.half_len
		_chw[k] = c.half_w
		_ck[k] = c.on_seg if c.mode == "road" else TrafficCar.NO_SEG
		_cd[k] = c.on_d
		_cl[k] = c.on_off


## Speed limit, bends, keeping a gap to whatever is in front, roundabouts, give-way lines, signals
## and people in the road.
func _target_speed(c: TrafficCar, ci: int, pp: Vector3) -> float:
	var v: float = c.limit
	v = minf(v, c.bend_speed())
	c.urgent = false
	var f := c.f2
	var p := _cp[ci]
	var y := _cy[ci]
	var side := Vector2(f.y, -f.x)
	var look := 8.0 + c.speed * 2.2
	var near := look + 8.0
	var gap := INF
	var n := _cp.size()
	c.find_merges(maxf(look, 25.0))
	if not c.merges.is_empty():
		near = maxf(near, 2.0 * float(c.merges.back()[TrafficCar.M_DIST]) + 12.0)      # one that goes first is nearer to the point than c
	near *= near
	var by := 0            # the car that c stands for (instance id), 0 for none
	var mby := 0
	var mgap := INF
	var other := false     # c has to stand for something that is not a car in traffic
	var held := false      # ... for a red light or at a give-way line
	for k in n:
		if k == ci or _cp[k].distance_squared_to(p) > near:
			continue
		var room := _room(c, ci, k, look)
		if room < gap:
			gap = room
			by = cars[k].get_instance_id()
		if _mroom < mgap:
			mgap = _mroom
			mby = cars[k].get_instance_id()
	var rp := Vector2(pp.x, pp.z) - p
	var ap := rp.dot(f)
	if ap > 0.0 and ap < look and absf(rp.dot(side)) < 2.4 and absf(pp.y - y) < 3.0:
		other = (ap - 2.1 - c.half_len - 2.8) * 0.55 < STAND
		gap = minf(gap, ap - 2.1 - c.half_len)
	if gap < INF:
		v = minf(v, maxf(0.0, (gap - 2.8) * 0.55))
	if v >= STAND:
		by = 0
	# give way to traffic already on a roundabout (it comes from the right)
	if not c.cur_rb:
		var ent: Array = c.rb_entry_ahead(40.0)
		if not ent.is_empty():
			var e: Vector2 = ent[1]
			var busy := false
			for k in n:
				if k == ci or _crb[k] == 0:
					continue
				var op := _cp[k]
				var de := op.distance_to(e)
				if de < 24.0 and _cf[k].dot(e - op) > -1.0 and _cv[k] > 0.5:
					busy = true
					break
			var pe := Vector2(pp.x, pp.z)
			if pe.distance_to(e) < 16.0 and pe.distance_to(p) > 6.0 and game.car.linear_velocity.length() > 1.0:
				busy = true
			var d: float = ent[0]
			if busy:
				v = minf(v, maxf(0.0, (d - 3.5) * 0.6))
				other = other or (d - 3.5) * 0.6 < STAND
			else:
				v = minf(v, maxf(6.0, d * 0.5))   # slow down to enter
	# give-way lines and signals
	var jn: Array = c.junction_ahead(70.0)
	if jn.is_empty():
		c.jgo = TrafficCar.NO_KEY
		c.jstopped = TrafficCar.NO_KEY
		c.jwait_key = TrafficCar.NO_KEY
	else:
		var seg: Dictionary = jn[1]
		var key: Vector2i = seg.jp
		if c.jgo != key:
			c.jgo = TrafficCar.NO_KEY
		if c.jstopped != key:
			c.jstopped = TrafficCar.NO_KEY
		var stop_d: float = float(jn[0]) - float(seg.jb) - c.half_len   # front bumper to the stop line
		if stop_d > -0.8:
			var jk := int(seg.jk)
			if jk == 2:
				var st := signal_state(key, seg.ja)
				var stop := false
				var box := 0
				var comfy := c.acc_dn * 0.8
				if c.jgo != key:
					if st == 2:
						# red: stop, unless even an emergency stop would end past the line
						if stop_d - 0.5 < c.speed * c.speed / (2.0 * 9.0) and c.speed > 2.0:
							c.jgo = key
						else:
							stop = true
					elif st == 1:
						if stop_d - 0.5 > c.speed * c.speed / (2.0 * comfy) or c.speed < 2.0:
							stop = true
						else:
							c.jgo = key   # too close to stop: go on amber
					else:
						box = _box_busy(seg.a, float(seg.jb), f, ci)
					if box != 0:
						stop = true   # green, but someone is still crossing
					elif st == 0 and stop_d < 2.0 and c.speed > 2.0:
						c.jgo = key   # crossing the line on green: carry on whatever comes next
				if stop:
					var room := maxf(stop_d - 0.5, 0.0)
					var vs := minf(sqrt(2.0 * comfy * room), room * 1.5)
					if vs < STAND:
						if box == 0:
							held = true
						elif by == 0:
							by = box
							gap = minf(gap, 2.8)
					v = minf(v, vs)
					if c.speed * c.speed > 2.0 * comfy * (room + 0.5):
						c.urgent = true
					if c.speed < 0.5 and stop_d < 4.0 and c.jstopped != key:
						c.jstopped = key
						signal_stops += 1
			elif jk == 1 and stop_d < 35.0:
				if c.jwait_key != key:
					c.jwait_key = key
					c.jwait = 0.0
				if c.jwait < 7.0 and _conflict(seg.a, f, ci, pp):
					var room := maxf(stop_d - 0.5, 0.0)
					v = minf(v, minf(sqrt(1.6 * c.acc_dn * room), room * 1.5))
					held = room * 1.5 < STAND
					if c.speed < 0.5 and stop_d < 4.0:
						c.jwait += _dt * 3.0   # this look-ahead runs every third step
						if c.jstopped != key:
							c.jstopped = key
							gave_way += 1
				else:
					v = minf(v, maxf(4.5, stop_d * 0.45 + 3.0))   # look before pulling out
	# people in the road (the provider's people, and the player on foot)
	var pd := INF
	if _pn > 0:
		pd = _people_ahead(p, f, y, look + 4.0, c.half_w + 0.9)
	if _on_foot and absf(_foot_p.y - y) < 3.0:
		var r := Vector2(_foot_p.x - p.x, _foot_p.z - p.y)
		var a := r.dot(f)
		if a > 0.0 and a < look + 4.0 and absf(r.dot(side)) < c.half_w + 0.9:
			pd = minf(pd, a)
	if pd < INF:
		var vp := maxf(0.0, (pd - c.half_len - 2.0) * 0.9)
		other = other or vp < STAND
		if vp < v:
			v = vp
			c.urgent = true
			if c.speed > vp + 0.5:
				people_brakes += 1
	if blocks != null:
		var vb: float = blocks.hold_speed(c)
		v = minf(v, vb)
		other = other or vb < STAND
	c.stuck_t = c.stuck_t + _dt * 3.0 if v < STAND and c.speed < STAND else 0.0
	if mgap < INF:
		var vm := maxf(0.0, (mgap - 2.8) * 0.55)
		v = minf(v, vm)
		if by == 0 and vm < STAND:
			by = mby
	# at a red light c keeps in mind the car it stood for on green: the lights of a ring need not be green together
	c.waits_for = 0 if other or c.speed >= STAND else (c.waits_for if held and by == 0 else by)
	c.waits_room = -INF if held else minf(gap, mgap)
	c.waits_t = c.waits_t + _dt * 3.0 if c.waits_for != 0 else 0.0
	if c.waits_t > RING_WAIT:
		_open_ring(c)
	return v


## Cars that come together at a point (two roads merging, a road losing a lane) pass it one at a time, the nearest
## first. Without an order two cars side by side at an angle each see the other in front and both wait for ever.
## Of two entries of TrafficCar.merges for the same point: 0 their paths do not meet there, 1 the first goes first,
## -1 the second does. A car behind its own stop or give-way line does not hold up one that is not, nor does one that is
## stuck short of the point (2, -2: go round it, if it is out of the way; see _first()).
static func merge_order(a: Array, b: Array, a_low: bool) -> int:
	if a[TrafficCar.M_FROM] == b[TrafficCar.M_FROM]:
		var din: float = a[TrafficCar.M_LAT_IN] - b[TrafficCar.M_LAT_IN]
		if absf(din) < 0.5:
			return 0      # nose to tail in one lane
		var dout: float = a[TrafficCar.M_LAT_OUT] - b[TrafficCar.M_LAT_OUT]
		if a[TrafficCar.M_TO] == b[TrafficCar.M_TO]:
			if absf(dout) > 1.9:
				return 0      # side by side, before and after
		else:
			var dl: float = a[TrafficCar.M_LEFT] - b[TrafficCar.M_LEFT]
			if din * dl >= 0.0 and dout * signf(dl) > 1.9:
				return 0      # they part without crossing
	elif a[TrafficCar.M_TO] != b[TrafficCar.M_TO]:
		return 0
	else:
		var ha: bool = a[TrafficCar.M_HELD]
		var hb: bool = b[TrafficCar.M_HELD]
		if ha and hb:
			return 0      # the lights or the give-way lines sort these out
		if ha != hb:
			return -1 if ha else 1
	if a[TrafficCar.M_STUCK] != b[TrafficCar.M_STUCK]:
		return -2 if a[TrafficCar.M_STUCK] else 2
	var da: float = a[TrafficCar.M_DIST]
	var db: float = b[TrafficCar.M_DIST]
	if absf(da - db) < 0.05:
		return 1 if a_low else -1
	return 1 if da < db else -1


## How far car k is ahead of c in c's own lane, however the road bends (a car round a corner is not straight ahead),
## or INF.
func _on_way(c: TrafficCar, k: int) -> float:
	var way: Variant = c.way.get(_ck[k])
	if way == null or absf(float(way[1]) - _cl[k]) >= 1.0:
		return INF
	var on: float = float(way[0]) + _cd[k]
	return on if on > 0.0 else INF


## How far car k is ahead of car i, straight on and in its path, or INF.
func _in_front(i: int, k: int) -> float:
	var r := _cp[k] - _cp[i]
	var f := _cf[i]
	var ahead := r.dot(f)
	if ahead <= 0.0 or absf(_cy[k] - _cy[i]) > 3.0 or _cf[k].dot(f) <= -0.2 \
			or absf(r.dot(Vector2(f.y, -f.x))) >= _chw[i] + _chw[k] + 0.25:
		return INF
	return ahead


## Which of two cars goes first: 1 car i, -1 car k, 0 neither is in the other's way. This is the only place that says so,
## and one car waits for another only when the answer is that the other goes first. It is worked out for the pair, lower
## index first, and turned round for the other of the two: so of any two cars at most one waits for the other.
func _first(i: int, k: int) -> int:
	return _first_of(i, k) if i < k else -_first_of(k, i)


## _first() for i < k. Leaves in _o_w, _o_a and _o_b what the merge they share says and the entries of i and k there.
func _first_of(i: int, k: int) -> int:
	var a := cars[i]
	var b := cars[k]
	_o_w = 0
	var ra := a.mode == "road"
	var rb := b.mode == "road"
	if ra and rb:
		# the merge that comes first for the two of them, if their paths meet at one
		var best := INF
		for ma: Array in a.merges:
			for mb: Array in b.merges:
				if ma[0] == mb[0] and float(ma[TrafficCar.M_DIST]) + float(mb[TrafficCar.M_DIST]) < best:
					var w := merge_order(ma, mb, true)
					if w != 0:
						best = float(ma[TrafficCar.M_DIST]) + float(mb[TrafficCar.M_DIST])
						_o_w = w
						_o_a = ma
						_o_b = mb
		if absi(_o_w) == 1:
			return _o_w
	var wa := _on_way(a, k) if ra else INF
	var wb := _on_way(b, i) if rb else INF
	var fa := _in_front(i, k)
	var fb := _in_front(k, i)
	var sa := minf(wa, fa)      # what a has of b in front of it
	var sb := minf(wb, fb)
	if ra != rb:
		# a police car does not wait for traffic
		return 0 if (sa if ra else sb) == INF else (-1 if ra else 1)
	if _o_w != 0:
		# one of them is stuck short of the merge: the other goes, unless the stuck one is plainly in its way
		var stuck_first := (sb < INF and sa == INF) if _o_w < 0 else (sa < INF and sb == INF)
		return -signi(_o_w) if stuck_first else signi(_o_w)
	if sa == INF or sb == INF:
		return 0 if sa == sb else (-1 if sa < INF else 1)
	# each has the other in front of it
	if wa < INF or wb < INF:
		if wa == INF or wb == INF:
			return -1 if wa < INF else 1      # the one already on the other's road
		return 1 if wa >= wb else -1          # round a small loop: the one with the more room
	return 1 if fa - fb < 0.05 else -1      # at an angle, nose by nose: the one farther on


## The room c has to car k, INF when it need not wait for it. _mroom: the room to it at a merge ahead, measured along the
## road as if it were already in front. (At a stop or give-way line c waits for the lights or for _conflict(), and takes
## its turn here once it is past the line.)
func _room(c: TrafficCar, ci: int, k: int, look: float) -> float:
	_mroom = INF
	var o := cars[k]
	var reach := look + _chl[k]
	var d := minf(_on_way(c, k), _in_front(ci, k))
	var seen := d < reach
	if not seen and (c.merges.is_empty() or o.merges.is_empty() or o.mode != "road"):
		return INF
	if c.pass_id != 0:
		if _clock > c.pass_until:
			c.pass_id = 0
		elif c.pass_id == o.get_instance_id():
			return INF
	if _first(ci, k) >= 0:
		return INF
	if _o_w != 0:
		var a := _o_a if ci < k else _o_b
		var b := _o_b if ci < k else _o_a
		if (_o_w < 0) == (ci < k) and not a[TrafficCar.M_HELD]:
			var ahead: float = float(a[TrafficCar.M_DIST]) - float(b[TrafficCar.M_DIST])
			if ahead < reach:
				_mroom = ahead - _chl[k] - c.half_len
	return d - _chl[k] - c.half_len if seen else INF


## A ring of cars, each standing for the next, has no end by itself. _first() leaves no ring of two; this is for three
## and more (a full roundabout, two junctions close together). From c along waits_for: if that comes back to c, the one
## with the most room lets the car it waits for be and goes.
func _open_ring(c: TrafficCar) -> void:
	var by_id := {}
	for q in cars:
		by_id[q.get_instance_id()] = q
	var o := c
	var best := c
	for step in cars.size():
		if o.waits_t <= RING_WAIT or not by_id.has(o.waits_for):
			return            # that one stands for something else, or has not stood for long
		if o.waits_room > best.waits_room:
			best = o
		o = by_id[o.waits_for]
		if o == c:
			if best.waits_room == -INF:
				return        # all at red lights: later
			best.pass_id = best.waits_for
			best.pass_until = _clock + 5.0
			rings.append(step + 1)
			for q in cars:
				q.waits_t = 0.0
			return


## A car still in the middle of the signal junction at j, across our way (its instance id, 0 for none). One that stands
## there for us does not count.
func _box_busy(j: Vector2, back: float, f: Vector2, ci: int) -> int:
	for k in _cp.size():
		if k != ci and _cp[k].distance_squared_to(j) < back * back and absf(_cy[k] - _cy[ci]) < 3.0 and absf(_cf[k].dot(f)) < 0.7 and cars[k].mode == "road":
			if cars[k].get_instance_id() == cars[ci].pass_id:
				continue
			if _cv[k] < STAND and (minf(_room(cars[k], k, ci, 8.0), _mroom) - 2.8) * 0.55 < STAND:
				continue
			return cars[k].get_instance_id()
	return 0

## Is anything about to cross junction point j (from another direction) soon?
func _conflict(j: Vector2, f: Vector2, ci: int, pp: Vector3) -> bool:
	var y := _cy[ci]
	for k in _cp.size():
		if k == ci or _cv[k] < 1.5 or absf(_cy[k] - y) > 4.0:
			continue
		var to := j - _cp[k]
		var d := to.length()
		if d > 30.0 or d < 1.0:
			continue
		if _cf[k].dot(f) > 0.85:
			continue   # going our way: ahead of or behind us in our own stream
		if _cf[k].dot(to) < 0.5 * d:
			continue   # not heading for the junction
		if d / _cv[k] > 5.0:
			continue
		return true
	var pv: Vector3 = game.car.linear_velocity
	var sp := Vector2(pv.x, pv.z).length()
	if sp > 1.5 and absf(pp.y - y) < 4.0:
		var to := j - Vector2(pp.x, pp.z)
		var d := to.length()
		if d < 30.0 and d > 1.0 and Vector2(pv.x, pv.z).dot(to) > 0.5 * d * sp and d / sp < 5.0:
			return true
	return false


# ---------- people ----------

static func _ckey(cx: int, cz: int) -> int:
	return (cx + 4096) * 8192 + (cz + 4096)


func _refresh_people(pp: Vector3) -> void:
	var res: Variant = _people_cb.call(pp, 260.0)
	if res is PackedVector3Array:
		_ppl = res
	elif res is Array:
		var a: Array = res
		_ppl.resize(a.size())
		for i in a.size():
			_ppl[i] = a[i]
	else:
		_pn = 0
		return
	_pn = mini(_ppl.size(), 1023)
	_pkeys.resize(_pn)
	for i in _pn:
		var q := _ppl[i]
		_pkeys[i] = _ckey(floori(q.x / PCELL), floori(q.z / PCELL)) * 1024 + i
	_pkeys.sort()


## Distance ahead to the nearest person within `halfw` of the car's path, or INF.
func _people_ahead(p: Vector2, f: Vector2, y: float, look: float, halfw: float) -> float:
	var e := p + f * look
	var side := Vector2(f.y, -f.x)
	var best := INF
	var x0 := floori((minf(p.x, e.x) - halfw) / PCELL)
	var x1 := floori((maxf(p.x, e.x) + halfw) / PCELL)
	var z0 := floori((minf(p.y, e.y) - halfw) / PCELL)
	var z1 := floori((maxf(p.y, e.y) + halfw) / PCELL)
	for cx in range(x0, x1 + 1):
		for cz in range(z0, z1 + 1):
			var base := _ckey(cx, cz) * 1024
			var i := _pkeys.bsearch(base)
			while i < _pn and _pkeys[i] < base + 1024:
				var q := _ppl[_pkeys[i] - base]
				i += 1
				if absf(q.y - y) > 3.0:
					continue
				var r := Vector2(q.x - p.x, q.z - p.y)
				var a := r.dot(f)
				if a <= 0.0 or a > look:
					continue
				if absf(r.dot(side)) < halfw:
					best = minf(best, a)
	return best


# ---------- pool and level of detail ----------

func _obtain(style: String, col: Color, lane: int) -> TrafficCar:
	_placed = true
	var arr: Array = _pool.get(style, [])
	var c: TrafficCar
	if arr.is_empty():
		c = TrafficCar.new(self, col, lane, style)
		add_child(c)
	else:
		c = arr.pop_back()
		_pool_n -= 1
		c.reuse(col, lane)
	_apply_lights(c)
	return c


func _to_pool(c: TrafficCar) -> void:
	car_pooled.emit(c)
	if _pool_n >= POOL_MAX:
		c.queue_free()
		return
	c.park_in_pool()
	if not _pool.has(c.style):
		_pool[c.style] = []
	_pool[c.style].append(c)
	_pool_n += 1


func _apply_lights(c: TrafficCar) -> void:
	var lit := false
	if game != null and game.get("daynight") != null:
		lit = game.daynight.cars_lit()
	CarModel.set_lights(c.parts, lit)


## Swaps cars between the full body and the far mesh by distance. Makes at most one style's far mesh per call:
## returns true when another car still waits for its style's mesh (call again next step).
func _lod_pass(pp: Vector3) -> bool:
	var made := false
	var more := false
	var eye := pp
	if game.get("cam") != null and game.cam.is_inside_tree():
		eye = game.cam.global_position
	for k in cars.size():
		var c := cars[k]
		var d := Vector3(_cp[k].x, _cy[k], _cp[k].y).distance_squared_to(eye) if k < _cp.size() else c.position.distance_squared_to(eye)
		if d > FAR_OUT * FAR_OUT:
			if not TrafficCar.has_far_mesh(c.style):
				if made:
					more = true
					continue
				made = true
			c.set_far(true)
		elif d < FAR_IN * FAR_IN:
			c.set_far(false)
	return more


func _pick_style(road: Array) -> String:
	var hw: String = road[2]
	if hw in ["trunk", "primary", "secondary", "tertiary"] and _rng.randf() < 0.04:
		return "bus"
	var r := _rng.randf()
	for w in STYLE_WEIGHTS:
		r -= float(w[1])
		if r < 0.0:
			return String(w[0])
	return CAR_STYLES[_rng.randi() % CAR_STYLES.size()]


func _colour_for(style: String) -> Color:
	var list: Array = COLOURS
	if style == "bus":
		list = BUS_COLOURS
	elif style == "van" or style == "smallvan":
		list = VAN_COLOURS
	return Color.html(list[_rng.randi() % list.size()]).srgb_to_linear()


# ---------- special vehicles (police later) ----------

## A vehicle of style `kind` (any CarModel style; unknown kinds give an estate) at pos, heading along
## `heading` (Vector3 or Vector2 direction, or a yaw in radians). On the nearest road within 25 m it
## drives on as traffic ("road" mode), else it stands at pos ("stop" mode). Call set_chase(target) on it
## to chase. It stays until release(car).
func spawn_special(kind: String, pos: Vector3, heading: Variant = Vector3.FORWARD, col := Color(-1, 0, 0)) -> TrafficCar:
	var style := kind if CarModel.has_style(kind) else "estate"
	if col.r < 0.0:
		col = Color.html(String(CarModel.spec(style).get("colour", "#e8e8e8"))).srgb_to_linear()
	var dir := Vector2(0.0, 1.0)
	if heading is Vector3:
		dir = Vector2(heading.x, heading.z)
	elif heading is Vector2:
		dir = heading
	elif heading is float or heading is int:
		dir = Vector2(sin(float(heading)), cos(float(heading)))
	if dir.length() < 0.01:
		dir = Vector2(0.0, 1.0)
	dir = dir.normalized()
	var c := _obtain(style, col, 0)
	c.special = true
	var seg := seg_near(Vector2(pos.x, pos.z), dir, 25.0)
	if seg.is_empty() or not c.start(seg, float(seg.frac)):
		c.start_free(pos, dir)
	cars.append(c)
	_n_special += 1
	return c


## Take a vehicle (special or not) out of the world and back into the pool.
func release(c: TrafficCar) -> void:
	var i := cars.find(c)
	if i < 0:
		return
	cars.remove_at(i)
	if c.special:
		_n_special -= 1
	_to_pool(c)


## The drivable road piece nearest p within `radius`, directed along `dir` where one-way rules allow:
## {a, b, ha, hb, road, frac} or {}.
func seg_near(p: Vector2, dir: Vector2, radius: float) -> Dictionary:
	var cells := int(ceil(radius / 40.0))
	var cx := floori(p.x / 40.0)
	var cz := floori(p.y / 40.0)
	var best := {}
	var bd := radius
	for t in game.tiles.values():
		if t.state != "ready":
			continue
		var grid: Dictionary = t.grid
		var segs: PackedFloat32Array = t.segs
		var roads: Array = t.roads
		for dx in range(-cells, cells + 1):
			for dz in range(-cells, cells + 1):
				var k := Vector2i(cx + dx, cz + dz)
				if not grid.has(k):
					continue
				for si in grid[k]:
					var o := int(si) * TileBuilder.SEG
					var road: Array = roads[int(segs[o + 4])]
					if road[2] in NO_TRAFFIC:
						continue
					var a := Vector2(segs[o], segs[o + 1])
					var b := Vector2(segs[o + 2], segs[o + 3])
					if a.distance_squared_to(b) < 0.01:
						continue
					var q := Geometry2D.get_closest_point_to_segment(p, a, b)
					var ow: int = road[4] if road.size() > 4 else 0
					var fwd := (b - a).dot(dir) >= 0.0
					if ow > 0:
						fwd = true
					elif ow < 0:
						fwd = false
					var score := p.distance_to(q)
					if ((b - a).dot(dir) >= 0.0) != fwd:
						score += 5.0   # one-way the other way
					if score < bd:
						bd = score
						var tt := a.distance_to(q) / a.distance_to(b)
						if fwd:
							best = {"a": a, "b": b, "ha": segs[o + 5], "hb": segs[o + 6], "road": road, "frac": tt}
						else:
							best = {"a": b, "b": a, "ha": segs[o + 6], "hb": segs[o + 5], "road": road, "frac": 1.0 - tt}
	return best


## One sat-nav route search per physics step at most, shared by all chasing vehicles.
func take_path_budget() -> bool:
	if _path_budget > 0:
		_path_budget -= 1
		return true
	return false


## Road route from p to q over data/nav.json (game.nav), or an empty array.
func road_path(p: Vector2, f: Vector2, q: Vector2) -> PackedVector2Array:
	if game == null or game.get("nav") == null or not game.nav.ready:
		return PackedVector2Array()
	var r: Dictionary = game.nav.route(p, f, q)
	return r.get("pts", PackedVector2Array())


## Road surface height near p (preferring a road near height y_hint), else the terrain.
func ground_at(p: Vector2, y_hint: float) -> float:
	var cell := Vector2i(floori(p.x / 40.0), floori(p.y / 40.0))
	var bd := 10.0
	var bh := NAN
	for t in game.tiles.values():
		if t.state != "ready" or not (t.grid as Dictionary).has(cell):
			continue
		var segs: PackedFloat32Array = t.segs
		for si in t.grid[cell]:
			var o := int(si) * TileBuilder.SEG
			var a := Vector2(segs[o], segs[o + 1])
			var b := Vector2(segs[o + 2], segs[o + 3])
			var q := Geometry2D.get_closest_point_to_segment(p, a, b)
			var L := a.distance_to(b)
			var h := lerpf(segs[o + 5], segs[o + 6], 0.0 if L < 0.01 else a.distance_to(q) / L)
			var score := p.distance_to(q) + absf(h - y_hint) * 0.5
			if score < bd:
				bd = score
				bh = h
	if not is_nan(bh):
		return bh + TrafficCar.ROAD_LIFT
	return Terrain.ground(p.x, p.y)


static func is_rb(road: Array) -> bool:
	return road.size() > 6 and road[6]


static func rank_of(road: Array) -> int:
	var hw: String = road[2]
	if hw.ends_with("_link"):
		return 1
	return RANK.get(hw, 0)


## Key of a junction point (25 cm grid), shared by the signal scan and the route annotation.
static func jkey(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x * 4.0), roundi(p.y * 4.0))


# ---------- road network ----------

## Directed segments leaving point p: [{a, b, ha, hb, road}], obeying one-way streets.
## Also leaves every drivable piece touching p in _ltouch as [road, far end].
func links(p: Vector2) -> Array:
	var out := []
	_ltouch.clear()
	var cell := Vector2i(floori(p.x / 40.0), floori(p.y / 40.0))
	for t in game.tiles.values():
		if t.state != "ready" or not (t.grid as Dictionary).has(cell):
			continue
		var segs: PackedFloat32Array = t.segs
		var roads: Array = t.roads
		for si in t.grid[cell]:
			var o := int(si) * TileBuilder.SEG
			var road: Array = roads[int(segs[o + 4])]
			if road[2] in NO_TRAFFIC:
				continue
			var a := Vector2(segs[o], segs[o + 1])
			var b := Vector2(segs[o + 2], segs[o + 3])
			var ow: int = road[4] if road.size() > 4 else 0
			if a.distance_squared_to(p) < 0.04:
				_ltouch.append([road, b, ow <= 0])
				if ow >= 0:
					out.append({"a": a, "b": b, "ha": segs[o + 5], "hb": segs[o + 6], "road": road})
			elif b.distance_squared_to(p) < 0.04:
				_ltouch.append([road, a, ow >= 0])
				if ow <= 0:
					out.append({"a": b, "b": a, "ha": segs[o + 6], "hb": segs[o + 5], "road": road})
	return out


## Which way to go after segment `prev`: mostly straight on along the same road.
## On a roundabout the car keeps going round until its chosen exit (1st, 2nd or 3rd).
func next_seg(prev: Dictionary, car: TrafficCar = null) -> Dictionary:
	var opts := links(prev.b)
	var d0: Vector2 = (prev.b - prev.a).normalized()
	var best := {}
	var bw := -1.0
	var back := {}
	if is_rb(prev.road):
		var cont := []
		var exits := []
		for s in opts:
			if s.b.distance_squared_to(prev.a) < 0.04:
				continue
			if is_rb(s.road):
				cont.append(s)
			else:
				exits.append(s)
		if car != null and car.rb_exit < 0:
			car.rb_exit = _rng.randi_range(1, 3)
		if not exits.is_empty() and car != null:
			car.rb_exit -= 1
			if car.rb_exit <= 0 or car.rb_len > 220.0 or cont.is_empty():
				car.rb_exit = -1
				car.rb_len = 0.0
				return exits[_rng.randi() % exits.size()]
		elif not exits.is_empty() and cont.is_empty():
			return exits[0]
		if not cont.is_empty():
			if car != null:
				car.rb_len += (prev.b as Vector2).distance_to(cont[0].b)
			return cont[0]
		return back
	for s in opts:
		var d: Vector2 = (s.b - s.a).normalized()
		if s.b.distance_squared_to(prev.a) < 0.04:
			back = s
			continue
		var turn := d0.dot(d)
		if is_rb(s.road):
			if car != null:
				car.rb_exit = _rng.randi_range(1, 3)
				car.rb_len = 0.0
			return s   # entering a roundabout: the only way on is round to the left
		if turn < -0.6:
			continue   # no hairpins
		var w := 0.5 + turn
		if s.road[0] == prev.road[0] and s.road[1] == prev.road[1]:
			w += 1.5
		if (prev.road[2] as String).begins_with("motorway") and not (s.road[2] as String).begins_with("motorway"):
			w *= 0.3
		w *= _rng.randf_range(0.2, 1.0)
		if w > bw:
			bw = w
			best = s
	if best.is_empty():
		return back   # dead end: turn round (empty if one-way, and the car is removed)
	_annotate(prev, best)
	return best


## Mark segment `s` (leaving prev's end) with what the junction there asks of a car arriving along
## prev: "jk" 0 nothing, 1 give way, 2 signals; "jp" the junction key, "jb" how far before the junction
## point the stop line is, "ja" which signal phase (signals only).
func _annotate(prev: Dictionary, s: Dictionary) -> void:
	s["jk"] = 0
	if is_rb(prev.road) or is_rb(s.road):
		return
	var j: Vector2 = prev.b
	s["mg"] = TrafficCar.lanes_of(prev.road) != TrafficCar.lanes_of(s.road)
	for t in _ltouch:
		if t[2] and (t[1] as Vector2).distance_squared_to(prev.a) > 0.04 and (t[1] as Vector2).distance_squared_to(s.b) > 0.04:
			s["mg"] = true      # another road comes in here: see merge_order()
	var key := jkey(j)
	s["jp"] = key
	var d0: Vector2 = (prev.b - prev.a).normalized()
	if _sig.has(key):
		var sg: Dictionary = _sig[key]
		s["jk"] = 2
		s["ja"] = absf(d0.dot(sg.axis)) > 0.7071
		s["jb"] = sg.back
		return
	if _ltouch.size() < 3:
		return
	var hw: String = prev.road[2]
	if hw.ends_with("_link"):
		return   # slip roads merge
	var own := rank_of(prev.road)
	var other := -1
	var cont := false
	var maxw := 0.0
	for t in _ltouch:
		var road: Array = t[0]
		var far: Vector2 = t[1]
		if far.distance_squared_to(prev.a) < 0.04:
			continue   # the way we came
		var r := rank_of(road)
		if r == own and d0.dot((far - j).normalized()) > 0.85:
			cont = true   # the same class of road goes straight on
			continue
		if is_same(road, prev.road):
			cont = true
			continue
		other = maxi(other, r)
		maxw = maxf(maxw, float(road[3]))
	if other < 0:
		return
	if own < other or (own == other and not cont):
		s["jk"] = 1
		s["jb"] = maxw * 0.5 + 1.5


## Returns true when a car was added.
func _try_spawn(pp: Vector3) -> bool:
	var near := cars.size() - _n_special < max_cars / 2
	var ang := _rng.randf() * TAU
	var dist := _rng.randf_range(40.0, 300.0) if near else _rng.randf_range(200.0, 400.0)
	var p := Vector2(pp.x, pp.z) + Vector2(cos(ang), sin(ang)) * dist
	var cell := Vector2i(floori(p.x / 40.0), floori(p.y / 40.0))
	var cands := []
	for t in game.tiles.values():
		if t.state != "ready" or not (t.grid as Dictionary).has(cell):
			continue
		for si in t.grid[cell]:
			cands.append([t, int(si)])
	if cands.is_empty():
		return false
	var pick: Array = cands[_rng.randi() % cands.size()]
	var segs: PackedFloat32Array = pick[0].segs
	var o: int = pick[1] * TileBuilder.SEG
	var road: Array = pick[0].roads[int(segs[o + 4])]
	if road[2] in NO_TRAFFIC:
		return false
	var a := Vector2(segs[o], segs[o + 1])
	var b := Vector2(segs[o + 2], segs[o + 3])
	var ha := segs[o + 5]
	var hb := segs[o + 6]
	var ow: int = road[4] if road.size() > 4 else 0
	if ow < 0 or (ow == 0 and _rng.randf() < 0.5):
		var tmp := a; a = b; b = tmp
		var th := ha; ha = hb; hb = th
	var mid := (a + b) * 0.5
	var y := lerpf(ha, hb, 0.5)
	var m3 := Vector3(mid.x, y, mid.y)
	if m3.distance_to(pp) < 45.0:
		return false
	if not near and game.cam.is_position_in_frustum(m3) and m3.distance_to(pp) < 350.0:
		return false   # don't pop into view
	var style := _pick_style(road)
	var room := 14.0 if style != "bus" else 20.0
	for c in cars:
		if c.position.distance_to(m3) < room:
			return false
	for i in _pn:
		if _ppl[i].distance_squared_to(m3) < 25.0 * 25.0:
			return false   # never appear on top of someone
	var c := _obtain(style, _colour_for(style), 0 if style == "bus" else _rng.randi_range(0, 3))
	if not c.start({"a": a, "b": b, "ha": ha, "hb": hb, "road": road}, 0.5):
		_to_pool(c)
		return false
	cars.append(c)
	return true


# ---------- signals ----------

## 0 green, 1 amber, 2 red for an approach in phase A (true) or B at junction `key`; 0 if no signals.
func signal_state(key: Vector2i, phase_a: bool) -> int:
	var sg: Variant = _sig.get(key)
	if sg == null:
		return 0
	var t := fmod(_clock + float(sg.off), SIG_CYCLE)
	if not phase_a:
		t = fmod(t + SIG_CYCLE * 0.5, SIG_CYCLE)
	if t < SIG_GREEN:
		return 0
	if t < SIG_GREEN + SIG_AMBER:
		return 1
	return 2


## Signal-controlled junctions within r of p: [[key, {p, h, axis, back, apps}], ...].
func signals_near(p: Vector2, r: float) -> Array:
	var out := []
	for k in _sig:
		if (_sig[k].p as Vector2).distance_squared_to(p) < r * r:
			out.append([k, _sig[k]])
	return out


## Finds the signal junctions of each loaded tile, a chunk of road pieces per step; forgets the
## junctions of tiles that were unloaded, one tile per step (this is often the last reference to the tile's
## data, and freeing a whole neighbourhood at once after a teleport took 13 ms).
func _scan_step() -> void:
	if not _stale.is_empty():
		var old: String = _stale.pop_back()
		for sk in _sig_tile.get(old, []):
			_sig.erase(sk)
		_sig_tile.erase(old)
		_scanned.erase(old)
		return
	if _scan.is_empty():
		if not _scan_due:
			return
		for tk in _scanned:
			var tt: Variant = game.tiles.get(tk)
			if tt == null or tt.state != "ready" or not is_same(tt, _scanned[tk]):
				_stale.append(tk)
		if not _stale.is_empty():
			return   # still due: look for a tile to scan once these are gone
		_scan_due = false
		for tk in game.tiles:
			var t: Dictionary = game.tiles[tk]
			if t.state == "ready" and not _scanned.has(tk) and t.has("segs"):
				_scan = {"key": tk, "t": t, "i": 0, "phase": 0, "cnt": {}, "det": {}}
				break
		return
	var t: Dictionary = _scan.t
	if t.state != "ready" or not is_same(game.tiles.get(_scan.key), t):
		_scan = {}
		return
	var segs: PackedFloat32Array = t.segs
	var roads: Array = t.roads
	var nseg := segs.size() / TileBuilder.SEG
	var i0: int = _scan.i
	var i1 := mini(i0 + SCAN_CHUNK, nseg)
	var cnt: Dictionary = _scan.cnt
	var det: Dictionary = _scan.det
	var phase: int = _scan.phase
	for si in range(i0, i1):
		var o := si * TileBuilder.SEG
		var road: Array = roads[int(segs[o + 4])]
		if road[2] in NO_TRAFFIC:
			continue
		for e in 2:
			var here := Vector2(segs[o + e * 2], segs[o + e * 2 + 1])
			var k := jkey(here)
			if phase == 0:
				cnt[k] = int(cnt.get(k, 0)) + 1
			elif int(cnt.get(k, 0)) >= 4:
				if not det.has(k):
					det[k] = []
				var far := Vector2(segs[o + (1 - e) * 2], segs[o + (1 - e) * 2 + 1])
				# can traffic travel along this piece toward the junction?
				var ow: int = road[4] if road.size() > 4 else 0
				var inbound := ow == 0 or (ow > 0 and e == 1) or (ow < 0 and e == 0)
				(det[k] as Array).append([road, far, here, segs[o + 5 + e], inbound])
	_scan.i = i1
	if i1 < nseg:
		return
	if phase == 0:
		_scan.phase = 1
		_scan.i = 0
		return
	var found := []
	for k in det:
		var lst: Array = det[k]
		if lst.size() < 4:
			continue
		var major := 0
		var best := -1
		var axis := Vector2.ZERO
		var maxw := 0.0
		var skip := false
		var jp: Vector2 = lst[0][2]
		var h: float = lst[0][3]
		var apps := []
		for e in lst:
			var road: Array = e[0]
			var hw: String = road[2]
			if is_rb(road) or hw.begins_with("motorway"):
				skip = true
				break
			var r := rank_of(road)
			if r >= 2 and not hw.ends_with("_link"):
				major += 1
			var din: Vector2 = ((e[2] as Vector2) - (e[1] as Vector2)).normalized()
			if r > best:
				best = r
				axis = din
			maxw = maxf(maxw, float(road[3]))
			if e[4]:
				apps.append([din, float(road[3])])
		if skip or major < 3:
			continue   # a minor road crossing one main road keeps its give-way lines
		_sig[k] = {"p": jp, "h": h, "axis": axis, "back": maxw * 0.5 + 2.0,
			"off": float(absi(k.x * 7 + k.y * 13) % int(SIG_CYCLE)), "apps": apps}
		found.append(k)
	_sig_tile[_scan.key] = found
	_scanned[_scan.key] = t
	_scan = {}


## Signal heads at the signal junctions nearest the player: two MultiMeshes (posts, lamps), so at
## most two draw calls whatever the number of heads.
func _signal_visuals(pp: Vector3) -> void:
	if not show_signals or _sig.is_empty():
		if _mm_pole:
			_mm_pole.multimesh.visible_instance_count = 0
			_mm_lamp.multimesh.visible_instance_count = 0
		return
	if _mm_pole == null:
		_make_signal_meshes()
	var p2 := Vector2(pp.x, pp.z)
	var near := []
	for k in _sig:
		var d := (_sig[k].p as Vector2).distance_squared_to(p2)
		if d < 200.0 * 200.0:
			near.append([d, k])
	near.sort()
	var used := 0
	var pm := _mm_pole.multimesh
	var lm := _mm_lamp.multimesh
	for nk in near:
		var k: Vector2i = nk[1]
		var sg: Dictionary = _sig[k]
		for app in sg.apps:
			if used >= MAX_POSTS:
				break
			var din: Vector2 = app[0]
			var w: float = app[1]
			var left := Vector2(din.y, -din.x)
			var at: Vector2 = sg.p - din * (float(sg.back) + 0.5) + left * (w * 0.5 + 0.7)
			var xf := Transform3D(Basis.looking_at(Vector3(din.x, 0.0, din.y), Vector3.UP), Vector3(at.x, float(sg.h), at.y))
			pm.set_instance_transform(used, xf)
			var st := signal_state(k, absf(din.dot(sg.axis)) > 0.7071)
			for l in 3:
				var lx := xf * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 3.2 - l * 0.3, 0.12))
				lm.set_instance_transform(used * 3 + l, lx)
				var on := (l == 0 and st == 2) or (l == 1 and st == 1) or (l == 2 and st == 0)
				lm.set_instance_color(used * 3 + l, _LAMP_ON[l] if on else _LAMP_OFF[l])
			used += 1
		if used >= MAX_POSTS:
			break
	pm.visible_instance_count = used
	lm.visible_instance_count = used * 3


const _LAMP_ON := [Color(3.0, 0.12, 0.06), Color(3.0, 1.3, 0.08), Color(0.15, 2.6, 0.9)]
const _LAMP_OFF := [Color(0.16, 0.03, 0.02), Color(0.16, 0.1, 0.02), Color(0.02, 0.12, 0.05)]


func _make_signal_meshes() -> void:
	var post := ArrayMesh.new()
	# joined on the CPU: SurfaceTool.append_from() reads the boxes back from the graphics card (a 30 ms wait)
	post.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, TrafficCar.join_arrays([
		[TrafficCar.box_arrays(Vector3(0.12, 3.0, 0.12)), [Transform3D(Basis(), Vector3(0.0, 1.5, 0.0))]],
		[TrafficCar.box_arrays(Vector3(0.34, 1.0, 0.22)), [Transform3D(Basis(), Vector3(0.0, 2.9, 0.0))]]]))
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.06, 0.06, 0.065)
	dark.roughness = 0.6
	post.surface_set_material(0, dark)
	var lamp := CylinderMesh.new()
	lamp.top_radius = 0.09
	lamp.bottom_radius = 0.09
	lamp.height = 0.04
	lamp.radial_segments = 10
	lamp.rings = 0
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.vertex_color_use_as_albedo = true
	lamp.material = lmat
	_mm_pole = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = MAX_POSTS
	mm.visible_instance_count = 0
	mm.mesh = post
	_mm_pole.multimesh = mm
	_mm_pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mm_pole)
	_mm_lamp = MultiMeshInstance3D.new()
	var ml := MultiMesh.new()
	ml.transform_format = MultiMesh.TRANSFORM_3D
	ml.use_colors = true
	ml.instance_count = MAX_POSTS * 3
	ml.visible_instance_count = 0
	ml.mesh = lamp
	_mm_lamp.multimesh = ml
	_mm_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mm_lamp)
