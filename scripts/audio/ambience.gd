extends Node
## Town ambience (2.0.0, owner request 7), all synthesised: traffic hum by road size, birds by day, gulls near
## the river and estuary, pub chatter near pubs at night, trains crossing the railway bridges, wind on the
## marshes. Six looping players, made once; levels are re-aimed every PROBE_EVERY s and eased every frame; a bed
## at silence is stopped so it costs no mixing. update() allocates nothing.
##
## The world is described by the integrator (all optional; anything missing stays silent or uses a fallback):
##   road_probe:  Callable(pos) -> float 0..1, how big the roads near pos are (0 lanes, 0.3 residential,
##                0.6 B road, 1.0 A road / dual carriageway). Fallback: traffic cars within 120 m / 10.
##   water_probe: Callable(pos) -> float metres to the Medway or the estuary shore (gulls within GULL_DIST).
##   marsh_probe: Callable(pos) -> float 0..1, how open / marshy the ground round pos is.
##   add_pub(pos), add_rail_bridge(a, b): positions from the map data (pubs as points, bridges as end points).
##   daynight: the DayNight node (reads .night 0..1 and .hour).

const PROBE_EVERY := 0.5
const GULL_DIST := 260.0
const PUB_DIST := 45.0
const TRAIN_NEAR := 450.0          # a train is only sent over a bridge this close to the listener
const TRAIN_GAP := Vector2(70.0, 160.0)
const TRAIN_TIME := 9.0            # s to cross a bridge

var mgr: Node = null
var daynight: Node = null
var traffic: Node = null
var road_probe: Callable = Callable()
var water_probe: Callable = Callable()
var marsh_probe: Callable = Callable()
var pubs := PackedVector3Array()
var bridges := PackedVector3Array()   # pairs: a0, b0, a1, b1, ...
var night_override := -1.0            # tests: >= 0 replaces daynight.night

var hum: AudioStreamPlayer
var birds: AudioStreamPlayer
var gulls: AudioStreamPlayer
var marsh: AudioStreamPlayer
var pub: AudioStreamPlayer3D
var train: AudioStreamPlayer3D
## Target and current linear levels: hum, birds, gulls, marsh, pub.
var target := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
var level := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
var trains := 0

var _probe_t := 0.0
var _train_t := 40.0
var _train_left := 0.0
var _train_a := Vector3.ZERO
var _train_b := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func setup(manager: Node) -> void:
	mgr = manager
	name = "Ambience"
	_rng.seed = 777
	hum = _p2("amb_traffic")
	birds = _p2("amb_birds")
	gulls = _p2("amb_gulls")
	marsh = _p2("amb_marsh")
	pub = AudioStreamPlayer3D.new()
	pub.bus = mgr.BUS_AMBIENCE
	pub.stream = mgr.stream("amb_pub")
	pub.unit_size = 6.0
	pub.max_distance = PUB_DIST + 20.0
	add_child(pub)
	train = AudioStreamPlayer3D.new()
	train.bus = mgr.BUS_AMBIENCE
	train.stream = mgr.stream("train")
	train.unit_size = 40.0
	train.max_distance = TRAIN_NEAR + 100.0
	add_child(train)


func _p2(sound: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = mgr.BUS_AMBIENCE
	p.stream = mgr.stream(sound)
	add_child(p)
	return p


func add_pub(pos: Vector3) -> void:
	pubs.append(pos)


func add_rail_bridge(a: Vector3, b: Vector3) -> void:
	bridges.append(a)
	bridges.append(b)


func night() -> float:
	if night_override >= 0.0:
		return night_override
	if daynight != null and is_instance_valid(daynight) and daynight.get("night") != null:
		return float(daynight.get("night"))
	return 0.0


func update(dt: float, lis: Vector3) -> void:
	_probe_t -= dt
	if _probe_t <= 0.0:
		_probe_t = PROBE_EVERY
		_aim(lis)
	var k := minf(1.0, dt * 0.8)
	for i in 5:
		level[i] += (target[i] - level[i]) * k
	_bed(hum, level[0])
	_bed(birds, level[1])
	_bed(gulls, level[2])
	_bed(marsh, level[3])
	_bed(pub, level[4])
	_trains(dt, lis)


func _aim(lis: Vector3) -> void:
	var n := night()
	var day := 1.0 - n
	var road := 0.0
	if road_probe.is_valid():
		road = clampf(float(road_probe.call(lis)), 0.0, 1.0)
	else:
		road = clampf(_cars_near(lis, 120.0) / 10.0, 0.0, 1.0)
	target[0] = road * (0.55 + 0.45 * day) * 0.8
	var open := clampf(float(marsh_probe.call(lis)), 0.0, 1.0) if marsh_probe.is_valid() else 0.0
	var water := 1.0
	if water_probe.is_valid():
		water = 1.0 - clampf(float(water_probe.call(lis)) / GULL_DIST, 0.0, 1.0)
	else:
		water = 0.0
	target[1] = day * day * (0.65 - 0.35 * road) * (1.0 - 0.5 * water)
	target[2] = water * (0.4 + 0.6 * day) * 0.8
	target[3] = open * 0.85
	var pub_lvl := 0.0
	if n > 0.35 and pubs.size() > 0:
		var best := INF
		var bi := -1
		for i in pubs.size():
			var d := pubs[i].distance_squared_to(lis)
			if d < best:
				best = d
				bi = i
		if best < PUB_DIST * PUB_DIST:
			pub.global_position = pubs[bi]
			pub_lvl = clampf((n - 0.35) / 0.3, 0.0, 1.0)
	target[4] = pub_lvl


func _cars_near(lis: Vector3, r: float) -> float:
	if traffic == null or not is_instance_valid(traffic):
		return 0.0
	var cars = traffic.get("cars")
	if not (cars is Array):
		return 0.0
	var n := 0.0
	var r2 := r * r
	for c in cars:
		if c != null and c.alive and c.global_position.distance_squared_to(lis) < r2:
			n += 1.0
	return n


func _bed(p: Node, vol: float) -> void:
	if vol < 0.01:
		if p.playing:
			p.stop()
		return
	p.volume_db = linear_to_db(vol)
	if not p.playing:
		p.play(_rng.randf() * 2.0)


func _trains(dt: float, lis: Vector3) -> void:
	if _train_left > 0.0:
		_train_left -= dt
		var t := 1.0 - _train_left / TRAIN_TIME
		train.global_position = _train_a.lerp(_train_b, t)
		var edge := minf(t, 1.0 - t) * 6.0
		train.volume_db = linear_to_db(clampf(edge, 0.05, 1.0))
		if _train_left <= 0.0:
			train.stop()
		return
	if bridges.size() < 2:
		return
	_train_t -= dt
	if _train_t > 0.0:
		return
	_train_t = _rng.randf_range(TRAIN_GAP.x, TRAIN_GAP.y)
	var best := INF
	var bi := -1
	for i in range(0, bridges.size() - 1, 2):
		var mid := (bridges[i] + bridges[i + 1]) * 0.5
		var d := mid.distance_to(lis)
		if d < best:
			best = d
			bi = i
	if bi < 0 or best > TRAIN_NEAR:
		return
	# run past the bridge ends so the train is heard coming and going
	var a := bridges[bi]
	var b := bridges[bi + 1]
	if _rng.randf() < 0.5:
		var s := a
		a = b
		b = s
	var dir := (b - a).normalized()
	_train_a = a - dir * 120.0
	_train_b = b + dir * 120.0
	_train_left = TRAIN_TIME
	trains += 1
	train.global_position = _train_a
	train.play()


## Send a train now over the nearest bridge (tests, missions).
func send_train(lis: Vector3) -> void:
	_train_t = 0.0
	_trains(0.0, lis)
