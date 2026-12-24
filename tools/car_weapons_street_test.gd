extends SceneTree
## Headless scenario test of the roof gun in the open world: a real Car on a made-up road with the real Traffic,
## TrafficCar, Police, Wanted, Weapons and Pedestrians scripts.
##   godot --headless --path . --fixed-fps 120 --script res://tools/car_weapons_street_test.gd
## Prints "TEST car_weapons_street PASS/FAIL (n failed of m checks)".

const CW = preload("res://scripts/car_weapons.gd")
const Layers = preload("res://scripts/layers.gd")
const Wanted = preload("res://scripts/wanted.gd")
const Police = preload("res://scripts/police.gd")
const Weapons = preload("res://scripts/weapons.gd")
const Pedestrians = preload("res://scripts/pedestrians.gd")
const HALF := 600                  # m of road each way

class Seat extends Node:
	var on := true
	func driving() -> bool:
		return on
	func camera_on_foot() -> bool:
		return not on

class Fake extends Node3D:
	var playing := true
	var waiting_spawn := false
	var tiles := {}
	var car: Car
	var player: CharacterBody3D
	var car_entry: Seat
	var cam: Camera3D
	var traffic: Traffic
	var police: Node
	var wanted: Node
	var weapons: Node
	var pedestrians: Node3D
	var ragdolls: Node = null
	var missions: Jobs = null

class Jobs extends Node:
	var active := {}

## A character with health, as crews.gd and guards.gd make them.
class Person extends CharacterBody3D:
	var hp := 100.0
	var hits := 0
	func take_hit(dmg: float, _p: Vector3, _d: Vector3, _by: Node) -> bool:
		hits += 1
		var was := hp
		hp -= dmg
		return was > 0.0 and hp <= 0.0

var failed := 0
var checks := 0
var g := Fake.new()
var gun: Node3D
var allowed := true
var seg := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _road() -> void:
	var segs := PackedFloat32Array()
	var grid := {}
	for i in 24:
		var z0 := -HALF + i * 50.0
		segs.append_array(PackedFloat32Array([0.0, z0, 0.0, z0 + 50.0, 0, 0.0, 0.0]))
		for k in range(floori(z0 / 40.0) - 1, floori((z0 + 50.0) / 40.0) + 2):
			for x in [-1, 0]:
				var c := Vector2i(x, k)
				if not grid.has(c):
					grid[c] = []
				grid[c].append(i)
	g.tiles = {"0_0": {"state": "ready", "segs": segs, "roads": [["Test Road", "", "primary", 8.0, 0, 2, false]], "grid": grid, "heads": [], "i": 0, "j": 0}}


func _setup() -> void:
	root.add_child(g)
	_road()
	var ground := StaticBody3D.new()
	ground.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(3000, 1, 3000)
	cs.shape = b
	ground.add_child(cs)
	ground.position.y = -0.5
	g.add_child(ground)
	g.car = Car.new()
	g.car.auto_input = true
	g.car.collision_layer = Layers.CARS
	g.car.collision_mask = Layers.CAR_MASK
	g.add_child(g.car)
	g.player = CharacterBody3D.new()
	g.player.collision_layer = 0
	g.add_child(g.player)
	g.car_entry = Seat.new()
	g.add_child(g.car_entry)
	g.cam = Camera3D.new()
	g.add_child(g.cam)
	g.cam.current = true
	g.traffic = Traffic.new()
	g.traffic.game = g
	g.traffic.max_cars = 0
	g.add_child(g.traffic)
	g.wanted = Wanted.new()
	g.add_child(g.wanted)
	g.wanted.setup(g)
	g.police = Police.new()
	g.police.patrol = false
	g.police.can_bust = false
	g.add_child(g.police)
	g.police.setup(g)
	g.weapons = Weapons.new()
	g.add_child(g.weapons)
	g.weapons.setup(g)
	g.weapons.blood_override = 1
	g.pedestrians = Pedestrians.new()
	g.pedestrians.game = g
	g.add_child(g.pedestrians)
	g.pedestrians.set_process(false)
	g.pedestrians.set_physics_process(false)
	# what main.gd does (docs/INTEGRATE_2_1.md)
	gun = CW.attach(g.car)
	gun.game = g
	gun.fire_allowed = func() -> bool: return allowed
	gun.fired_in_public.connect(func(k: String, p: Vector3) -> void: g.wanted.report(k, p))


func _place(z: float, v := 0.0) -> void:
	g.car.place(Vector3(2.0, 0.05, z), Vector3(0, 0, 1))
	g.car.linear_velocity = Vector3(0, 0, v)
	g.car.brake_in = 0.0 if v > 0.0 else 1.0
	g.car.brake_hold = v <= 0.0
	g.cam.global_position = Vector3(2.0, 3.0, z - 7.0)


## An ordinary traffic car on the road at z, driving +z.
func _traffic_car(z: float, v: float, style := "civic") -> TrafficCar:
	var c := g.traffic._obtain(style, Color.RED, 0)
	var s: Dictionary = g.traffic.seg_near(Vector2(0, z), Vector2(0, 1), 20.0)
	c.start(s, s.frac)
	c.speed = v
	g.traffic.cars.append(c)
	return c


func _walker(i: int, at: Vector3) -> void:
	var p := g.pedestrians
	p._state[i] = 1
	p._pos[i] = at
	p._dir[i] = Vector2(1, 0)
	p._a[i] = -1
	p._flee[i] = 0.0
	p._shot[i] = 0


func _kills(said: Array) -> int:
	return said.count("kill")


## Shots fired on foot, and other people's, among passers-by.
func _on_foot() -> void:
	print("-- passers-by and guns on foot")
	var w := g.weapons
	var p := g.pedestrians
	for i in p.MAX_WALKERS:
		p._free(i)
	g.missions = Jobs.new()
	g.add_child(g.missions)
	g.wanted.clear()
	var said: Array = []
	var hear := func(k: String, _at: Vector3) -> void: said.append(k)
	g.wanted.crime.connect(hear)
	g.car.global_position = Vector3(60, 0.5, 0)
	g.player.global_position = Vector3(2, 0, 0)
	var from := Vector3(2, 1.35, 1)
	var fwd := Vector3(0, 0, 1)
	w.blood_override = 1
	w.clear_marks()
	_walker(0, Vector3(2, 0, 10))
	_walker(1, Vector3(14, 0, 10))
	_walker(2, Vector3(2, 0, 90))
	var r: Dictionary = w.fire(g.player, from, fwd, "carbine", true)
	_check(int(r.hits) == 1 and p._state[0] == 5 and absf(r.end.z - 10.0) < 0.5, "hit: he goes down and the shot ends there")
	_check(w.blood_count() == 1 and _kills(said) == 1 and said.has("shots"), "  one mark, one kill and the shots reported: %s" % [said])
	_check(p._flee[1] > 0.0 and p._flee[2] == 0.0, "  the people near run, one 90 m off does not")
	# up again and shot again: the same person is not reported twice
	p._free(0)
	_walker(0, Vector3(2, 0, 10))
	p._shot[0] = 1
	await _ticks(60)
	w.fire(g.player, from, fwd, "carbine", true)
	_check(p._state[0] == 5 and _kills(said) == 1, "the same person again: down, not a second crime")
	p._free(0)
	_walker(0, Vector3(4, 0, 10))
	await _ticks(60)
	r = w.fire(g.player, from, fwd, "carbine", true)
	_check(int(r.hits) == 0 and p._state[0] == 1 and _kills(said) == 1, "miss: 2 m to the side, still walking")
	var wall := StaticBody3D.new()
	wall.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(6, 4, 0.3)
	cs.shape = b
	wall.add_child(cs)
	g.add_child(wall)
	wall.global_position = Vector3(2, 2, 6)
	_walker(0, Vector3(2, 0, 10))
	await _ticks(60)
	r = w.fire(g.player, from, fwd, "carbine", true)
	_check(int(r.hits) == 0 and r.end.z < 6.1 and p._state[0] == 1, "behind a wall: safe")
	wall.global_position = Vector3(2, 2, 40)
	# through the camera, over the shoulder: the wall is far behind him
	g.cam.look_at_from_position(Vector3(2.8, 1.9, -3.5), Vector3(2, 1.2, 10))
	w.player_weapon = "carbine"
	w.blood_override = 0
	w.clear_marks()
	var hits := 0
	for i in 6:
		p._free(0)
		_walker(0, Vector3(2, 0, 10))
		await _ticks(20)
		hits += int(w.player_fire(true).get("hits", 0))
	_check(hits >= 5, "under the crosshair with a wall 30 m behind him: %d of 6 hit" % hits)
	_check(w.blood_count() == 0, "  blood off: no mark")
	w.player_weapon = ""
	wall.free()
	# somebody else's bullets
	said.clear()
	var thug := Node3D.new()
	g.add_child(thug)
	thug.global_position = Vector3(2, 0, 0)
	p._free(0)
	_walker(0, Vector3(2, 0, 10))
	_walker(1, Vector3(14, 0, 10))
	w.fire(thug, from, fwd, "carbine", true)
	_check(p._state[0] == 5 and p._flee[1] > 0.0 and said.is_empty(), "a gang's or an officer's stray shot: he goes down, people run, no crime of the player's %s" % [said])
	g.missions.active = {"id": "test"}
	p._free(0)
	_walker(0, Vector3(2, 0, 10))
	_walker(1, Vector3(14, 0, 10))
	await _ticks(130)
	r = w.fire(thug, from, fwd, "carbine", true)
	_check(not r.is_empty() and p._state[0] == 5 and p._flee[1] > 0.0 and said.is_empty(), "the same on a mission")
	g.missions.active = {}
	# the cost of one look, only when a shot is fired
	for i in p.MAX_WALKERS:
		_walker(i, Vector3(-60.0 + i, 0, 30))
	var t0 := Time.get_ticks_usec()
	for i in 200:
		p.walker_on_line(from, from + fwd * 110.0)
	print("     one look along a shot among %d people: %.0f us (nothing while nobody shoots)" % [p.MAX_WALKERS, (Time.get_ticks_usec() - t0) / 200.0])
	for i in p.MAX_WALKERS:
		p._free(i)
	g.wanted.crime.disconnect(hear)
	thug.free()
	g.wanted.clear()
	_place(0.0)
	gun.refill()
	await _ticks(10)


func _run() -> void:
	seed(5)
	_setup()
	await _ticks(5)
	print("-- no gun")
	_check(not gun.is_physics_processing() and gun.get_child_count() == 0 and not is_instance_valid(CW._fx), "nothing fitted: no tick, no nodes, no effects")
	print("-- chasing a traffic car and shooting it")
	gun.fit_from({"gun": 2, "ammo": 360})
	gun.set_seed(3)
	_place(-560.0, 13.0)
	var tc := _traffic_car(-535.0, 13.0)
	var seen := {}
	var t := 0
	while not CW.is_wrecked(tc) and t < 3000:
		g.car.throttle_in = clampf((minf(tc.speed, 13.0) - g.car.linear_velocity.z) * 0.6 + 0.3, 0.0, 1.0)
		g.car.steer_in = clampf((2.0 - g.car.global_position.x) * 0.15 - g.car.linear_velocity.x * 0.1, -0.3, 0.3)
		g.cam.global_position = g.car.global_position + Vector3(0, 3, -7)
		gun.set_input(CW.target_point(tc), true)
		await physics_frame
		t += 1
		var st := int(tc.parts.dmg_stage)
		if not seen.has(st):
			seen[st] = [t / 120.0, CW.damage_of(tc)]
		if not seen.has("smoke") and CW.effects(gun).burning(tc) and not CW.is_wrecked(tc):
			seen["smoke"] = [t / 120.0, CW.damage_of(tc)]
	gun.trigger = false
	print("     look, at seconds and damage: %s" % [seen])
	_check(CW.is_wrecked(tc) and t / 120.0 < 14.0, "wrecked on the move in %.1f s (%d of %d shots landed)" % [t / 120.0, gun.hits, gun.shots])
	_check(seen.has(1) and seen.has(2) and seen.has(3) and seen.has("smoke") and seen.smoke[1] >= 70.0, "  dented, then smoking, then burnt out")
	var at := tc.global_position
	await _ticks(300)
	var rolled := tc.global_position.distance_to(at)
	_check(rolled > 2.0 and rolled < 17.0 and tc.speed == 0.0 and absf(tc.global_position.y) < 0.2 and tc.alive, "  it rolls %.1f m to a stand and stays, burning" % rolled)
	_check(CW.effects(gun).burning(tc), "  still smoking")
	_check(g.wanted.level >= 1, "  and the player is wanted (level %d)" % g.wanted.level)
	g.car.throttle_in = 0.0
	g.car.brake_in = 1.0
	g.cam.global_position = tc.global_position + Vector3(0, 3, -30)
	CW._clear_wreck(tc.get_instance_id(), int(tc.get_meta(&"cw_n")))
	await _ticks(3)
	_check(tc.alive, "  not taken away while it can be seen from near by")
	_place(300.0)
	CW._clear_wreck(tc.get_instance_id(), int(tc.get_meta(&"cw_n")))
	await _ticks(3)
	_check(not g.traffic.cars.has(tc) and not tc.has_meta(&"cw_wrecked") and not tc.has_meta(&"cw_coast") and int(tc.parts.dmg_stage) == 0, "  gone once the player is far off, and whole again in the pool")
	print("-- how fast the police come")
	g.police.enabled = false
	for watched in [false, true]:
		g.police.clear()
		g.wanted.clear()
		g.wanted._seen_at = -100.0
		gun._public_at = {}
		gun.refill()
		var at_t := {}
		for i in 2400:
			if watched:
				g.wanted.note_seen(g.car.global_position)
			gun.set_input(Vector3(2, 40, 500), i % 120 < 60)
			await physics_frame
			if not at_t.has(g.wanted.level):
				at_t[g.wanted.level] = snappedf(i / 120.0, 0.1)
		gun.trigger = false
		print("     bursts into the air, %s: level at seconds %s" % ["a police car watching" if watched else "nobody official about", at_t])
		_check((g.wanted.level == 3 and float(at_t[2]) < 2.0 and float(at_t[3]) > 12.0) if watched else (g.wanted.level == 2 and float(at_t[2]) < 5.0), "  level %d" % g.wanted.level)
	print("-- shooting a police car")
	g.police.enabled = true
	g.wanted.clear()
	g.police.clear()
	g.wanted.set_level(2)
	t = 0
	while g.police.units.is_empty() and t < 4000:
		if t % 60 == 0:
			g.police._spawn_t = 0.0
		await physics_frame
		t += 1
	_check(not g.police.units.is_empty(), "a unit comes after %.0f s" % (t / 120.0))
	if not g.police.units.is_empty():
		var pc: TrafficCar = g.police.units[0].car
		g.police._spawn_t = 9999.0
		t = 0
		while pc.global_position.distance_to(g.car.global_position) > 60.0 and t < 6000:
			await physics_frame
			t += 1
		var level: int = g.wanted.level
		gun.refill()
		var ends := 0
		while not CW.is_wrecked(pc) and ends < 4000:
			gun.heat = 0.0
			gun.set_input(CW.target_point(pc), true)
			await physics_frame
			ends += 1
		gun.trigger = false
		_check(CW.is_wrecked(pc) and not pc.has_meta("police"), "the unit's car is wrecked in %.1f s" % (ends / 120.0))
		var listed := false
		for u in g.police.units:
			listed = listed or u.car == pc
		_check(not listed and pc.alive and pc.is_inside_tree(), "  police.gd has dropped it, the wreck stays in the road")
		_check(g.wanted.level > level, "  the chase steps up: level %d to %d" % [level, g.wanted.level])
		var p0 := pc.global_position
		await _ticks(400)
		_check(pc.speed == 0.0 and pc.global_position.distance_to(p0) < 17.0, "  and it does not drive off again")
		g.police._spawn_t = 0.0
		t = 0
		while g.police.units.is_empty() and t < 4000:
			if t % 60 == 0:
				g.police._spawn_t = 0.0
			await physics_frame
			t += 1
		_check(not g.police.units.is_empty(), "  another unit is sent")
	print("-- people")
	g.police.enabled = false
	g.police.clear()
	g.traffic.clear()
	g.wanted.clear()
	_place(0.0)
	await _ticks(60)
	gun.refill()
	gun._spec = gun._spec.duplicate()
	gun._spec.spread = 0.0
	gun._spec.spread_hot = 0.0
	_walker(0, Vector3(2, 0, 20))
	_walker(1, Vector3(20, 0, 10))
	_walker(2, Vector3(2, 0, 90))
	var marks: int = g.weapons.blood_count()
	gun.set_input(Vector3(2, 1.0, 20), false)
	await _ticks(60)
	var before: int = gun.shots
	while gun.shots == before:
		gun.set_input(Vector3(2, 1.0, 20), true)
		await physics_frame
	gun.trigger = false
	_check(g.pedestrians._state[0] == 5 and int(g.pedestrians._rd[0]) >= 0 and gun.people_hit == 1, "a passer-by who is hit goes down as the usual ragdoll")
	_check(g.weapons.blood_count() == marks + 1, "  one blood mark, from weapons.gd")
	_check(g.wanted.heat >= 70.0 and g.wanted.level == 2, "  the wanted level hears shots and a kill (heat %.0f, level %d)" % [g.wanted.heat, g.wanted.level])
	_check(g.pedestrians._flee[1] > 0.0 and g.pedestrians._flee[2] == 0.0, "  people near run, one 90 m off does not")
	_walker(0, Vector3(2, 0, 20))
	g.weapons.blood_override = 0
	g.weapons.clear_marks()
	gun._cool = 0.0
	before = gun.shots
	while gun.shots == before:
		gun.set_input(Vector3(2, 1.0, 20), true)
		await physics_frame
	gun.trigger = false
	_check(gun.people_hit == 2 and g.weapons.blood_count() == 0, "blood setting off: no mark")
	g.pedestrians._free(1)
	g.pedestrians._free(2)
	var heats: Array = []
	for foot in [true, false]:
		g.wanted.clear()
		var who := Person.new()
		who.collision_layer = Layers.PEOPLE | Layers.SHOTS
		who.collision_mask = 0
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.35
		cap.height = 1.8
		cs.shape = cap
		cs.position.y = 0.9
		who.add_child(cs)
		who.add_to_group("people")
		who.position = Vector3(2, 0, 25)
		g.add_child(who)
		await _ticks(3)
		gun._public_at = {}
		g.weapons._last_report = -99.0
		t = 0
		while who.hp > 0.0 and t < 600:
			if foot:
				g.weapons.fire(g.player, Vector3(2, 1.4, 5), Vector3(0, -0.01, 1).normalized(), "carbine", true)
			else:
				gun.set_input(Vector3(2, 1.0, 25), true)
			await physics_frame
			t += 1
		gun.trigger = false
		heats.append([who.hits, snappedf(t / 120.0, 0.01), g.wanted.heat])
		who.free()
		await _ticks(2)
	print("     a character with 100 health [hits, seconds, heat]: carbine on foot %s, roof gun %s" % heats)
	_check(heats[1][0] == 5 and heats[1][2] >= heats[0][2] and heats[1][1] <= heats[0][1] + 0.2, "take_hit() as on foot, and as wanted for it")
	await _on_foot()
	print("-- where it may not fire")
	before = gun.shots
	allowed = false
	gun.set_input(Vector3(2, 1, 60), true)
	await _ticks(60)
	_check(gun.shots == before, "main.gd says no (a job, a menu): silent")
	allowed = true
	g.car.driver_present = false
	await _ticks(60)
	_check(gun.shots == before and gun.gun == 2, "the driver has got out: silent, and the gun stays on the car")
	g.car.driver_present = true
	g.car.set_style("civic")
	gun.fit_from({})
	_check(not gun.is_armed() and gun._mount == null, "another car: only what is fitted to it")
	print("TEST car_weapons_street %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	quit(1 if failed > 0 else 0)
