extends SceneTree
## Headless test of armed police (scripts/police_armed.gd), on flat empty ground with the real police, wanted, weapons
## and traffic modules:
##   godot --headless --path . --fixed-fps 60 --script res://tools/police_armed_test.gd
## Until the steps in docs/INTEGRATE_2_2.md are made in scripts/police.gd, this test makes the same edits to a copy of
## it in memory (PATCHES), so it also checks that their anchors still fit. No files are written.
## Measures how long a player lasts on foot in the open, behind a wall and in a moving car, and checks: no shot before
## the warning, tyre bursts, giving up, arrest, shooting back, run over, going back to the car, vans, the cool-down
## rule, and that nothing runs below level 4. Prints "TEST police_armed PASS/FAIL (n failed)".

const Armed = preload("res://scripts/police_armed.gd")
const Wanted = preload("res://scripts/wanted.gd")
const Weapons = preload("res://scripts/weapons.gd")
const Layers = preload("res://scripts/layers.gd")
const TyreDamage = preload("res://scripts/tyre_damage.gd")

const O := Vector3(40000.0, 0.0, 40000.0)     # off the map: the terrain is flat 0 here
const DT := 1.0 / 60.0

## [text in police.gd now, what it becomes]: the same edits as docs/INTEGRATE_2_2.md.
const PATCHES := [
	["var units: Array = []\n", "var units: Array = []\nvar armed: Node = null            # scripts/police_armed.gd (levels 4 and 5), set by main.gd\nvar heli: Node = null             # scripts/police_heli.gd, set by main.gd\n"],
	["			if u.state != \"patrol\":\n				_go_leave(u)", "			if u.state != \"patrol\" and not (armed != null and armed.controls(u)):\n				_go_leave(u)"],
	["		u.cap =road_cap(_road_under(uc), level)\n", "		u.cap = road_cap(_road_under(uc), level)\n		if armed != null:\n			u.cap = armed.cap_for(u, u.cap)\n"],
	["	if _seen_now:\n		_seen_vel = _pvel\n", "	if (heli != null and heli.sees_player()) or (armed != null and armed.sees_player()):\n		_seen_now = true\n	if _seen_now:\n		_seen_vel = _pvel\n"],
	["		if level > 0 and u.state != \"leave\":\n			if _seen_now:\n", "		if armed != null and armed.controls(u):\n			i -= 1\n			continue\n		if level > 0 and u.state != \"leave\":\n			if _seen_now:\n"],
	["		c.keep_gap = c.half_len + GAP_FOOT\n", "		c.keep_gap = c.half_len + (armed.STANDOFF if armed != null and level >= armed.ARMED_LEVEL else GAP_FOOT)\n"],
	["		if not traffic.seg_near(Vector2(cand.x, cand.z)", "		if armed != null and armed.in_view(cand):\n			continue\n		if not traffic.seg_near(Vector2(cand.x, cand.z)"],
	["	var c: TrafficCar = traffic.spawn_special(STYLE, pos, pp - pos, LIVERY)\n", "	var kind: String = armed.next_kind(level) if armed != null else \"patrol\"\n	var c: TrafficCar = traffic.spawn_special(armed.style_for(kind) if armed != null else STYLE, pos, pp - pos, LIVERY)\n"],
	["	units.append(u)\n", "	units.append(u)\n	if armed != null:\n		armed.unit_spawned(u, kind)\n"],
	["	if level <= 0 or not _player_on_foot():\n		return\n	for u in units:\n", "	if level <= 0 or not _player_on_foot():\n		return\n	if armed != null and armed.active():\n		return                    # armed officers make the arrest\n	for u in units:\n"],
]


class FakeGame extends Node3D:
	var tiles := {}
	var playing := true
	var waiting_spawn := false
	var car: Node3D
	var cam: Camera3D
	var traffic: Node
	var wanted: Node
	var police: Node
	var weapons: Node
	var nav: RefCounted = null
	var daynight: Node = null
	var player: Node3D = null
	var car_entry: Node = null
	var hud: Node = null


class FakeEntry extends Node:
	signal entered(car: Node)
	var in_car := false
	func driving() -> bool: return in_car
	func camera_on_foot() -> bool: return not in_car


class FakePlayer extends CharacterBody3D:
	var below := false
	var control_enabled := true
	var active := true


class FakeCar extends RigidBody3D:
	var style := "civic"
	var paint := Color(0.2, 0.3, 0.4)
	var top_speed := 50.0
	var damage := 0.0
	var wrecked := false
	var wheels: Array[Node3D] = []
	var tyres := TyreDamage.new()
	func fwd() -> Vector3: return global_transform.basis.z
	func take_weapon_hit(a: float, _p: Vector3, _d: Vector3, _by: Node) -> bool:
		damage = minf(100.0, damage + a)
		return damage >= 100.0


## A main road north (+z) with a side road off to the east 100 m on.
class FakeNav extends RefCounted:
	var ready := true
	var nodes := PackedVector2Array()
	var adj := []
	var e_cls := PackedInt32Array([1, 1, 3])
	var e_len := PackedFloat32Array([400.0, 400.0, 300.0])
	var ends := [[0, 1], [1, 2], [1, 3]]
	func setup(o: Vector2) -> void:
		nodes = PackedVector2Array([o + Vector2(0, -300), o + Vector2(0, 100), o + Vector2(0, 500), o + Vector2(300, 100)])
		adj = [PackedInt32Array([0]), PackedInt32Array([0, 1, 2]), PackedInt32Array([1]), PackedInt32Array([2])]
	func nearest_node(p: Vector2) -> int:
		var b := 0
		for i in 4:
			if nodes[i].distance_to(p) < nodes[b].distance_to(p): b = i
		return b
	func edge_points(e: int, from: int) -> PackedVector2Array:
		var x: Array = ends[e]
		var a: int = x[0] if x[0] == from else x[1]
		var b: int = x[1] if x[0] == from else x[0]
		return PackedVector2Array([nodes[a], nodes[b]])
	func route(p: Vector2, _f: Vector2, q: Vector2) -> Dictionary:
		return {"pts": PackedVector2Array([p, nodes[1], q])}


var fails := 0
var g: FakeGame
var tr: Traffic
var w: Node
var pol: Node
var wp: Node
var ar: Node
var entry: FakeEntry
var pl: FakePlayer
var car: FakeCar
var wall: StaticBody3D
var shout_at := -1.0
var first_shot := -1.0
var down_at := -1.0
var sim_t := 0.0
var busts := 0
var main_down := false


func check(n: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [n, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func _initialize() -> void:
	Engine.physics_ticks_per_second = 60
	_dog()
	_run.call_deferred()


func _dog() -> void:
	await create_timer(3000.0, true, true, true).timeout      # simulated seconds under --fixed-fps
	print("TEST police_armed FAIL (timed out)")
	quit(2)


func police_script() -> GDScript:
	var src := FileAccess.get_file_as_string("res://scripts/police.gd").replace("\r\n", "\n")
	if src.contains("var armed: Node"):
		print("TEST info: police.gd already has the integration edits")
		return load("res://scripts/police.gd")
	var missing := 0
	for p in PATCHES:
		if src.count(p[0]) != 1:
			missing += 1
			print("  anchor found %d times: %s" % [src.count(p[0]), String(p[0]).strip_edges().left(70)])
		src = src.replace(p[0], p[1])
	check("police_patch_anchors", missing == 0, "%d edits" % PATCHES.size())
	var s := GDScript.new()
	s.source_code = src
	check("police_patch_compiles", s.reload() == OK)
	return s


func ticks(n: int) -> void:
	for i in n:
		await physics_frame
		sim_t += DT


func setup() -> void:
	seed(11)
	g = FakeGame.new()
	root.add_child(g)
	var floor_b := StaticBody3D.new()
	floor_b.collision_layer = Layers.TERRAIN
	var fs := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(4000, 2, 4000)
	fs.shape = fb
	floor_b.add_child(fs)
	g.add_child(floor_b)
	floor_b.global_position = O + Vector3.DOWN
	wall = StaticBody3D.new()
	wall.collision_layer = 0
	var ws := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(6.0, 3.0, 0.4)
	ws.shape = wb
	wall.add_child(ws)
	g.add_child(wall)
	pl = FakePlayer.new()
	pl.collision_layer = Layers.PEOPLE
	pl.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.9
	pl.add_child(cs)
	g.add_child(pl)
	g.player = pl
	car = FakeCar.new()
	car.freeze = true
	car.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	car.collision_layer = Layers.CARS
	var bs := CollisionShape3D.new()
	var bb := BoxShape3D.new()
	bb.size = Vector3(1.8, 1.1, 4.3)
	bs.shape = bb
	bs.position.y = 0.85
	car.add_child(bs)
	for p in [Vector3(-0.75, 0.32, 1.3), Vector3(0.75, 0.32, 1.3), Vector3(-0.75, 0.32, -1.3), Vector3(0.75, 0.32, -1.3)]:
		var n := Node3D.new()
		n.position = p
		car.add_child(n)
		car.wheels.append(n)
	g.add_child(car)
	g.car = car
	entry = FakeEntry.new()
	g.add_child(entry)
	g.car_entry = entry
	g.cam = Camera3D.new()
	g.add_child(g.cam)
	g.cam.global_position = O + Vector3(0, 3000, 0)
	tr = Traffic.new()
	tr.game = g
	tr.max_cars = 0
	g.add_child(tr)
	g.traffic = tr
	w = Wanted.new()
	g.add_child(w)
	w.setup(g)
	g.wanted = w
	pol = police_script().new()
	g.add_child(pol)
	pol.setup(g)
	pol._rng.seed = 5
	pol.patrol = false
	g.police = pol
	pol.busted.connect(func() -> void: busts += 1)
	wp = Weapons.new()
	g.add_child(wp)
	wp.setup(g)
	wp.blood_override = 0
	g.weapons = wp
	ar = Armed.new()
	g.add_child(ar)
	ar.setup(g)
	pol.armed = ar
	ar.officer_shout.connect(func(_p: Vector3, l: String) -> void:
		if l == "armed_police": shout_at = sim_t)
	wp.shot.connect(func(s: Node, _a: Vector3, _b: Vector3) -> void:
		if s != pl and first_shot < 0.0: first_shot = sim_t)
	wp.player_down.connect(func() -> void:
		down_at = sim_t
		if main_down:                   # what main.gd _on_player_down() does (docs/INTEGRATE_2_2.md)
			w.clear()
			ar.clear()
			pol.clear()
			wp.heal_player())


func reset(sd: int, on_foot: bool, at := O) -> void:
	w.clear()
	ar.clear()
	pol.clear()
	tr.clear()
	wall.collision_layer = 0
	entry.in_car = not on_foot
	pl.collision_layer = Layers.PEOPLE if on_foot else 0
	pl.global_position = at if on_foot else O + Vector3(0, 0, -900)
	car.global_transform = Transform3D(Basis.IDENTITY, O + Vector3(0, 0, -900) if on_foot else at)
	car.damage = 0.0
	car.tyres = TyreDamage.new()
	ar.tyres = 0
	ar.shots = 0
	ar.hits_player = 0
	ar.car_hits = 0
	ar._tyre_at = -100.0
	wp.heal_player()
	wp.player_weapon = ""
	wp.player_inv = {}
	ar._rng.seed = sd
	wp._rng.seed = sd * 7 + 1
	shout_at = -1.0
	first_shot = -1.0
	down_at = -1.0
	busts = 0
	await ticks(3)


func unit(kind: String, at: Vector3, face: Vector3) -> Dictionary:
	var c: TrafficCar = tr.spawn_special(ar.style_for(kind), at, face, pol.LIVERY)
	c.set_meta("police", true)
	var u := {"car": c, "bar": pol._take_bar(c), "state": "patrol", "sees": false, "t": 0.0, "foot": -1,
		"sub": "follow", "sub_t": 0.0, "aim": null, "cap": 12.0, "jp": PackedVector2Array(),
		"jv": PackedFloat32Array(), "pkey": Vector3.INF, "touch": false, "pit_cd": 4.0, "pit_side": 1,
		"back_t": 0.0, "vel": Vector2.ZERO, "last_q": Vector2(INF, INF)}
	pol.units.append(u)
	ar.unit_spawned(u, kind)
	pol._go_chase(u, pol._player_node())
	return u


func two_cars() -> void:
	unit("response", pl.global_position + Vector3(12, 0, 48), Vector3(-0.2, 0, -1))
	unit("response", pl.global_position + Vector3(-46, 0, 20), Vector3(1, 0, -0.3))


## How long he lasts (s from the shout; `cap_s` if he outlasts it). how: "moving", "still", "wall".
func survive(sd: int, how: String, cap_s: float, level := 4) -> float:
	await reset(sd, true)
	wp.player_weapon = "pistol"           # in his hand: no giving up
	wp.player_inv = {"pistol": 24}
	w.set_level(level)
	two_cars()
	if level == 5:
		unit("van", O + Vector3(30, 0, -40), Vector3(-0.6, 0, 0.8))
	var t0 := sim_t
	while down_at < 0.0 and sim_t - t0 < cap_s + 14.0 and (shout_at < 0.0 or sim_t - shout_at < cap_s):
		await ticks(1)
		if how == "wall" and shout_at >= 0.0 and sim_t - shout_at > 3.0:
			wall.global_position = O + Vector3(0, 1.5, 0.9)      # he gets behind a wall 3 s after the shout
			wall.collision_layer = Layers.WORLD
		if how == "moving":
			var k := sim_t - t0
			# two seconds at a jog, a second and a half standing to shoot, and back
			if fmod(k, 3.5) < 2.0:
				var sgn := 1.0 if fmod(k, 7.0) < 3.5 else -1.0
				pl.global_position += Vector3(sgn * 3.6 * DT, 0, 0)
	if shout_at < 0.0:
		return -1.0
	return (down_at if down_at >= 0.0 else sim_t) - shout_at


func median(a: Array) -> float:
	var b := a.duplicate()
	b.sort()
	return (float(b[b.size() / 2]) + float(b[(b.size() - 1) / 2])) * 0.5


func series(how: String, n: int, cap_s: float, level := 4) -> Array:
	var out := []
	for i in n:
		out.append(snappedf(await survive(100 + i * 13, how, cap_s, level), 0.1))
	return out


func _run() -> void:
	setup()
	await ticks(3)
	await t_sleep()
	await t_survival()
	await t_car()
	await t_surrender()
	await t_shot_back()
	await t_back_to_car()
	await t_down_clears()
	await t_each_crew_warns()
	await t_no_free_officer()
	await t_crew_lost()
	await t_arrest_broken_off()
	await t_car_taken_back()
	await t_van()
	await t_cool()
	await t_dress()
	await t_real_models()
	await t_cost()
	print("TEST police_armed %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


func t_sleep() -> void:
	await reset(1, true)
	var off0: bool = not ar.is_physics_processing()
	w.set_level(3)
	var off3: bool = not ar.is_physics_processing()
	var k3: String = ar.next_kind(3)
	w.set_level(4)
	check("asleep_below_4", off0 and off3 and ar.is_physics_processing() and k3 == "patrol")
	check("unit_kinds", ar.next_kind(4) == "response" and ar.next_kind(5) == "response")
	w.clear()
	await ticks(10)
	check("asleep_again", not ar.is_physics_processing())


func t_survival() -> void:
	var a: Array = await series("moving", 10, 60.0)
	check("open_moving_12_to_20_s", median(a) >= 12.0 and median(a) <= 20.0, "median %.1f s of %s" % [median(a), str(a)])
	check("nobody_dropped_at_once", a.min() >= 5.0, "quickest %.1f s" % a.min())
	check("warned_before_first_shot", first_shot - shout_at >= Armed.WARN_T, "last run: %.1f s after the shout" % (first_shot - shout_at))
	var b: Array = await series("still", 6, 60.0)
	print("TEST info: standing still, weapon drawn: median %.1f s of %s" % [median(b), str(b)])
	var c: Array = await series("wall", 4, 45.0)
	check("cover_lasts_longer", median(c) > median(a) * 1.5, "median %.1f s of %s (45 = never hit)" % [median(c), str(c)])
	var d: Array = await series("moving", 6, 60.0, 5)
	check("level_5_survivable", median(d) >= 8.0, "median %.1f s of %s" % [median(d), str(d)])


## Past two parked crews at a steady speed, again and again.
func t_car() -> void:
	var bursts := 0
	var dmg := 0.0
	var fired := 0
	for i in 6:
		await reset(300 + i, false)
		w.set_level(4)
		unit("response", O + Vector3(7, 0, 26), Vector3(-0.1, 0, -1))
		unit("response", O + Vector3(-8, 0, 30), Vector3(0.1, 0, -1))
		var t0 := sim_t
		while shout_at < 0.0 and sim_t - t0 < 12.0:
			await ticks(1)
		await ticks(20)
		var v := 0.0
		for k in 60 * 12:
			v = minf(v + 4.0 * DT, 18.0)
			car.global_position += Vector3(0, 0, v * DT)
			await ticks(1)
		bursts += car.tyres.flat_count()
		dmg += ar.car_hits * Armed.CAR_DAMAGE
		fired += ar.shots
	check("car_drives_out", dmg / 6.0 < 40.0 and fired > 0, "driving off past two crews: %.1f shots, %.1f damage, %.2f tyres a time" % [fired / 6.0, dmg / 6.0, bursts / 6.0])
	# a car that stays put with its engine running, for the tyre limits
	await reset(330, false)
	w.set_level(4)
	unit("response", O + Vector3(9, 0, 30), Vector3(-0.2, 0, -1))
	unit("response", O + Vector3(-30, 0, 6), Vector3(1, 0, -0.1))
	for k in 60 * 40:
		car.global_position += Vector3(0, 0, (1.4 if k % 240 < 120 else -1.4) * DT)
		await ticks(1)
	check("tyres_limited", car.tyres.flat_count() >= 1 and car.tyres.flat_count() <= Armed.TYRES_MAX, "%d burst, %d body hits of %d shots in 40 s" % [car.tyres.flat_count(), ar.car_hits, ar.shots])


func t_surrender() -> void:
	await reset(400, true)
	w.set_level(4)
	two_cars()
	for k in 60 * 30:
		await ticks(1)
		if busts > 0:
			break
	check("gives_up_not_shot", wp.player_hp == wp.PLAYER_HP and ar.shots == 0, "hp %.0f, %d shots" % [wp.player_hp, ar.shots])
	check("arrested", busts == 1 and w.level == 0, "%d bust" % busts)
	await ticks(60 * 15)
	check("officers_leave_after", ar.officer_count() == 0 and not ar.is_physics_processing(), "%d still out" % ar.officer_count())


func t_shot_back() -> void:
	await reset(500, true)
	w.set_level(4)
	two_cars()
	var t0 := sim_t
	while ar.officer_count() < 4 and sim_t - t0 < 15.0:
		await ticks(1)
	check("two_from_each_car", ar.officer_count() == 4, "%d out" % ar.officer_count())
	var o = ar._pool[0]
	var at: Vector3 = o.global_position + Vector3.UP * 0.9
	var n := 0
	while o.st != Armed.St.DOWN and n < 12:
		n += 1
		if n == 1:
			var r: Object = null
			var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 3, 0), at, wp.SHOT_RAY_MASK)
			await ticks(1)
			var h := g.get_world_3d().direct_space_state.intersect_ray(q)
			r = h.get("collider")
			check("shots_find_officers", r == o)
		wp._apply_hit(o, o.global_position + Vector3.UP * 1.3, Vector3.FORWARD, 34.0, pl, true)
	check("officer_can_be_shot", n == 3 and ar.officer_count() == 3, "down after %d pistol hits" % n)
	# run over
	entry.in_car = true
	pl.collision_layer = 0
	var o2 = ar._pool[1]
	o2.st = Armed.St.COVER
	car.global_position = o2.global_position + Vector3(0, 0, -20)
	await ticks(30)
	for k in 100:
		car.global_position += Vector3(0, 0, 14.0 * DT)
		await ticks(1)
	check("run_over", o2.st == Armed.St.DOWN)


func t_back_to_car() -> void:
	await reset(600, false)
	w.set_level(4)
	unit("response", O + Vector3(5, 0, 28), Vector3(0, 0, -1))
	var t0 := sim_t
	while ar.officer_count() < 2 and sim_t - t0 < 12.0:
		await ticks(1)
	var got: int = ar.officer_count()
	for k in 60 * 4:                                   # rolling about, so nobody thinks he has given up
		car.global_position += Vector3(0, 0, (1.5 if k % 120 < 60 else -1.5) * DT)
		await ticks(1)
	car.global_position = O + Vector3(0, 0, -300)       # he is a long way off now
	t0 = sim_t
	while pol.units.size() > 0 and pol.units[0].state == "armed" and sim_t - t0 < 20.0:
		await ticks(1)
	check("back_in_car_and_after_him", got == 2 and ar.officer_count() == 0 and pol.units.size() == 1 and pol.units[0].state != "armed",
		"%.1f s, then %s" % [sim_t - t0, pol.units[0].state if pol.units.size() else "gone"])


## He goes down in the middle of an officer's burst and main.gd clears everybody away from inside that shot.
func t_down_clears() -> void:
	main_down = true
	var left := 0
	var downs := 0
	for i in 8:
		await reset(1100 + i * 7, true)
		wp.player_weapon = "pistol"
		w.set_level(4)
		two_cars()
		var t0 := sim_t
		while down_at < 0.0 and sim_t - t0 < 60.0:
			await ticks(1)
		await ticks(20)
		downs += 1 if down_at >= 0.0 else 0
		if ar.officer_count() != 0 or ar._on != 0 or ar.is_physics_processing():
			left += 1
			for o in ar._pool:
				o.st = Armed.St.OFF
			ar._on = 0
	main_down = false
	check("nobody_left_after_he_goes_down", downs >= 6 and left == 0, "%d of %d times somebody was left" % [left, downs])


## A crew that arrives later in the chase shouts and waits like the first one.
func t_each_crew_warns() -> void:
	var least := INF
	for i in 6:
		await reset(1200 + i * 3, true)
		wp.player_weapon = "pistol"
		w.set_level(4)
		unit("response", O + Vector3(6, 0, 30), Vector3(0, 0, -1))
		var t0 := sim_t
		while ar.officer_count() < 2 and sim_t - t0 < 12.0:
			await ticks(1)
		await ticks(60 * 5)
		for o in ar._pool:
			if o.st != Armed.St.OFF:
				ar._down(o, Vector3.ZERO, o.global_position)
		wp.heal_player()
		first_shot = -1.0
		shout_at = -1.0
		unit("response", O + Vector3(-28, 0, 3), Vector3(1, 0, 0))
		t0 = sim_t
		while first_shot < 0.0 and sim_t - t0 < 25.0:
			await ticks(1)
		if first_shot >= 0.0:
			least = minf(least, first_shot - shout_at)
	check("each_crew_warns_first", least >= Armed.WARN_T and least < INF, "a later crew's first shot at the soonest %.1f s after its shout" % least)


## Four crewed vehicles and six officers: the one with nobody to send drives on instead of stopping and starting.
func t_no_free_officer() -> void:
	await reset(1300, true)
	wp.player_weapon = "pistol"
	w.set_level(5)
	for k in 4:
		var a := k * PI * 0.5 + 0.4
		unit("response" if k < 2 else "van", O + Vector3(sin(a), 0, cos(a)) * 26.0, Vector3(-sin(a), 0, -cos(a)))
	var flips := 0
	var was := ["", "", "", ""]
	for k in 60 * 10:
		wp.heal_player()
		await ticks(1)
		for i in pol.units.size():
			var m := String(pol.units[i].get("armed", ""))
			if i < 4 and m != was[i]:
				flips += 1
				was[i] = m
	check("no_stop_and_start", ar.officer_count() == 6 and flips <= 10, "%d changes of mind in 10 s" % flips)


## Both officers shot on their way back: the car does not drive itself, and it goes once it is all over.
func t_crew_lost() -> void:
	await reset(1400, true)
	wp.player_weapon = "pistol"
	w.set_level(4)
	var u := unit("response", O + Vector3(6, 0, 30), Vector3(0, 0, -1))
	var t0 := sim_t
	while ar.officer_count() < 2 and sim_t - t0 < 12.0:
		await ticks(1)
	await ticks(60 * 3)
	var at: Vector3 = u.car.global_position
	for o in ar._pool:
		if o.st != Armed.St.OFF:                 # out in the open, so the way back takes a moment
			o.global_position += Vector3(0, 0, 9)
	w.set_level(3)
	while u.armed != "mount" and sim_t - t0 < 30.0:
		await ticks(1)
	for o in ar._pool:
		if o.st != Armed.St.OFF:
			ar._down(o, Vector3.ZERO, o.global_position)
	await ticks(60 * 4)
	check("no_driverless_car", u.car.global_position.distance_to(at) < 0.5 and u.state == "armed", "moved %.1f m, state %s" % [u.car.global_position.distance_to(at), u.state])
	w.clear()
	pl.global_position = O + Vector3(0, 0, -120)
	await ticks(60 * 16)
	check("empty_car_taken_away", pol.units.is_empty() and not ar.is_physics_processing(), "%d units, awake %s" % [pol.units.size(), ar.is_physics_processing()])


## He gives up, then draws a gun with the officer beside him: nobody shoots from there, and nobody at once.
func t_arrest_broken_off() -> void:
	await reset(1500, true)
	w.set_level(4)
	two_cars()
	var t0 := sim_t
	var o = null
	while o == null and sim_t - t0 < 40.0:
		await ticks(1)
		for q in ar._pool:
			if q.st == Armed.St.ARREST and q.global_position.distance_to(pl.global_position) < 6.0:
				o = q
	check("officer_comes_to_him", o != null)
	if o == null:
		return
	wp.player_weapon = "pistol"
	first_shot = -1.0
	var broke := sim_t
	var far := 0.0
	for k in 60 * 12:
		wp.heal_player()
		await ticks(1)
		for q in ar._pool:
			if q.st == Armed.St.AIM or q.st == Armed.St.FIRE:
				far = maxf(far, q.global_position.distance_to(q.car.global_position))
	check("arrest_broken_off", far < 4.0 and first_shot - broke > 1.7, "aimed at most %.1f m from their car, first shot %.1f s after" % [far, first_shot - broke])


## The traffic takes a car back and hands it out again at once: its old crew has nothing to do with it.
func t_car_taken_back() -> void:
	await reset(1600, true)
	wp.player_weapon = "pistol"
	w.set_level(4)
	var u := unit("response", O + Vector3(6, 0, 30), Vector3(0, 0, -1))
	var t0 := sim_t
	while ar.officer_count() < 2 and sim_t - t0 < 12.0:
		await ticks(1)
	var c: TrafficCar = u.car
	tr.release(c)
	var again: TrafficCar = tr.spawn_special("suv", O + Vector3(200, 0, 0), Vector3(1, 0, 0), pol.LIVERY)
	await ticks(30)
	check("car_taken_back", again == c and ar.officer_count() == 0 and ar._on == 0, "%d of its crew still out" % ar.officer_count())
	tr.release(again)


func t_van() -> void:
	await reset(700, false, O + Vector3(0, 0, -60))
	var nav := FakeNav.new()
	nav.setup(Vector2(O.x, O.z))
	g.nav = nav
	w.set_level(5)
	var u := unit("van", O + Vector3(60, 0, 40), Vector3(-0.3, 0, 1))
	var c: TrafficCar = u.car
	var top := 0.0
	var held := false
	var near_road := INF
	for k in 60 * 30:
		# he drives up the main road towards the junction, slowing to a crawl short of it
		var z: float = car.global_position.z - O.z
		car.global_position += Vector3(0, 0, (7.0 if z < 20.0 else 1.0) * DT)
		await ticks(1)
		top = maxf(top, c.speed)
		if u.get("armed", "") == "van_hold":
			held = true
			near_road = absf(c.global_position.x - O.x)
			break
	var across := absf(c.f2.dot(Vector2(1, 0)))
	check("van_blocks_side_road", held and c.global_position.distance_to(O + Vector3(11, 0, 100)) < 12.0 and across < 0.75,
		"at %s, %.0f deg to the side road" % [str((c.global_position - O).round()), rad_to_deg(acos(clampf(across, 0, 1)))])
	check("main_road_left_open", near_road - c.half_len > 1.5, "%.1f m from its middle" % (near_road - c.half_len))
	check("van_slow", top <= Armed.VAN_TOP + 0.1 and ar.cap_for(u, 15.0) < 11.0, "top %.1f m/s" % top)
	for k in 60 * 12:
		car.global_position += Vector3(0, 0, 20.0 * DT)
		await ticks(1)
	check("van_rejoins", String(u.get("armed", "")) == "" , "state %s" % u.state)
	g.nav = null


func t_cool() -> void:
	await reset(800, false)
	pol.enabled = false
	w.set_level(4)
	await ticks(60)
	car.paint = Color(0.9, 0.1, 0.1)
	entry.entered.emit(car)
	var early: int = w.level
	await ticks(60 * 3)
	car.paint = Color(0.1, 0.8, 0.1)
	entry.entered.emit(car)
	var one: int = w.level
	car.paint = Color(0.1, 0.1, 0.9)
	var soon: bool = ar.note_car_changed("respray")
	ar._cool_at = -100.0
	w.note_seen(car.global_position)
	car.paint = Color(0.5, 0.1, 0.9)
	var seen: bool = ar.note_car_changed("respray")
	await ticks(60 * 5)
	car.paint = Color(0.5, 0.5, 0.9)
	var resp: bool = ar.note_car_changed("respray")
	var two: int = w.level
	ar._cool_at = -100.0
	var again: bool = ar.note_car_changed("car")
	check("cool_down_rule", early == 4 and one == 3 and not soon and not seen and resp and two == 1 and not again,
		"early %d, car %d, too soon %s, seen %s, respray %d, same car %s" % [early, one, soon, seen, two, again])
	pol.enabled = true


## A stand-in for the Blender models, so this does not need them imported.
func t_dress() -> void:
	await reset(850, true)
	var top := Node3D.new()
	for n in ["Body", "Beacon_L", "Beacon_R", "Door_FR"]:
		var mi := MeshInstance3D.new()
		mi.name = n
		mi.mesh = BoxMesh.new()
		top.add_child(mi)
		mi.owner = top
	var ps := PackedScene.new()
	ps.pack(top)
	top.free()
	var real: Array = ar._scenes["response"]
	var spare: Array = ar._spare["response"]
	ar._scenes["response"] = [ps, ps]
	ar._spare["response"] = []
	w.set_level(4)
	var u := unit("response", O + Vector3(0, 0, 60), Vector3(0, 0, -1))
	var c: TrafficCar = u.car
	await ticks(20)
	var d: Dictionary = ar._dressed.get(c.get_instance_id(), {})
	var on: bool = not d.is_empty() and not u.bar.visible and d.left.size() == 2 \
		and d.left[0].material_override == u.bar.get_child(1).material_override and d.left[0].material_override != null
	var shown := 0
	for v in c.parts.root.find_children("*", "VisualInstance3D", true, false):
		if v.layers == 1 and not d.node.is_ancestor_of(v):
			shown += 1
	tr.release(c)
	await ticks(3)
	var back := 0
	for v in c.parts.root.find_children("*", "VisualInstance3D", true, false):
		if v.layers == 0:
			back += 1
	check("models_on_and_off", on and shown == 0 and back == 0 and ar._dressed.is_empty() and ar._spare["response"].size() == 1,
		"%d of its own parts still shown, %d left hidden after" % [shown, back])
	ar._spare["response"][0].free()
	ar._scenes["response"] = real
	ar._spare["response"] = spare


## The Blender models themselves, once they are imported: beacons, the opening door, three levels of detail.
func t_real_models() -> void:
	if (ar._scenes["response"] as Array).is_empty():
		print("TEST info: pol_response.glb is not imported; plain bodies used")
		return
	await reset(870, true)
	w.set_level(5)
	for kind in ["response", "van"]:
		var u := unit(kind, O + Vector3(0, 0, 90), Vector3(0, 0, -1))
		await ticks(20)
		var d: Dictionary = ar._dressed.get(u.car.get_instance_id(), {})
		var lit: bool = not d.is_empty() and not d.left.is_empty() and not d.right.is_empty() and d.left[0].material_override == u.bar.get_child(1).material_override
		check("real_model_" + kind, lit and d.doors.size() >= 1 and d.node.get_child_count() == 3,
			"" if d.is_empty() else "%d left and %d right beacon parts, %d door, %d levels of detail" % [d.left.size(), d.right.size(), d.doors.size(), d.node.get_child_count()])


func t_cost() -> void:
	await reset(900, true)
	wp.player_weapon = "pistol"
	w.set_level(5)
	two_cars()
	unit("van", O + Vector3(30, 0, -40), Vector3(-0.6, 0, 0.8))
	await ticks(60 * 8)
	var us := 0
	for k in 300:
		wp.heal_player()
		await ticks(1)
		var a := Time.get_ticks_usec()
		ar._physics_process(DT)
		us += Time.get_ticks_usec() - a
	check("cost", us / 300.0 < 1000.0, "%.0f us a frame with %d officers out" % [us / 300.0, ar.officer_count()])
	w.clear()
