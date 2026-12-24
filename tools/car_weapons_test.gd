extends SceneTree
## Headless test of the car weapons core (scripts/car_weapons.gd, car_weapon_aim.gd, car_weapon_fx.gd):
##   godot --headless --path . --fixed-fps 120 --script res://tools/car_weapons_test.gd
## Real Cars and TrafficCars on flat, empty ground: the saved state, the roof mounts, rate, heat, ammo, the turret,
## time to wreck a standard car per level, walls and people, rockets (straight, chasing, dodged, walls), mines,
## the ram plate, traffic and police cars, the vetoes, the aim, the cost. Rockets, mines and the ram plate are
## switched off in the game (data/car_weapons.json "offered"): the first test checks that nothing of them is left,
## then they are switched on here so that their code stays tested. Prints measured numbers and
## "TEST car_weapons PASS/FAIL (n failed)".

const CW = preload("res://scripts/car_weapons.gd")
const CarAim = preload("res://scripts/car_weapon_aim.gd")
const Layers = preload("res://scripts/layers.gd")

const STYLE := "civic"

class FakeGame extends Node3D:
	var playing := false          # traffic does not step by itself
	var waiting_spawn := false
	var car: Node3D = null

var failed := 0
var checks := 0
var game: FakeGame
var traffic: Traffic
var x0 := 0.0                     # each test has its own strip of ground


func _initialize() -> void:
	_watchdog()
	_run.call_deferred()


func _watchdog() -> void:
	await create_timer(600.0, true, true, true).timeout
	print("TEST car_weapons FAIL (timed out)")
	quit(2)


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


func _run() -> void:
	seed(7)
	game = FakeGame.new()
	root.add_child(game)
	_static_box(Vector3(0, -0.5, 0), Vector3(24000, 1, 3000))
	traffic = Traffic.new()
	traffic.game = game
	game.add_child(traffic)
	await _ticks(2)
	_test_offered()
	CW.data()["offered"] = CW.PARTS
	_test_state()
	_test_roofs()
	await _test_gun()
	await _test_wreck_times()
	await _test_blocks_and_people()
	await _test_models()
	await _test_rockets()
	await _test_gone()
	await _test_mines()
	await _test_ram()
	await _test_traffic()
	await _test_vetoes()
	await _test_aim()
	await _test_cost()
	print("TEST car_weapons %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	quit(1 if failed > 0 else 0)


# ---------- helpers ----------

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _strip() -> float:
	x0 += 60.0
	return x0


func _static_box(at: Vector3, size: Vector3, layer := Layers.WORLD) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.add_child(cs)
	b.position = at
	game.add_child(b)
	return b


func _person(at: Vector3) -> CharacterBody3D:
	var p := CharacterBody3D.new()
	p.collision_layer = Layers.PEOPLE | Layers.SHOTS
	p.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.6
	s.height = 2.4
	cs.shape = s
	cs.position.y = 1.2
	p.add_child(cs)
	p.add_to_group("people")
	p.position = at
	game.add_child(p)
	return p


func _car(at: Vector3, dir := Vector3(0, 0, 1), parts := {}, style := STYLE) -> Car:
	var c := Car.new()
	c.auto_input = true
	c.collision_layer = Layers.CARS
	c.collision_mask = Layers.CAR_MASK
	game.add_child(c)
	if style != c.style:
		c.set_style(style)
	c.place(at + Vector3.UP * 0.05, dir)
	c.brake_in = 1.0
	c.brake_hold = true
	var w := CW.attach(c)
	if not parts.is_empty():
		w.fit_from(parts)
	return c


func _parts(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		CW.set_level_in(out, k, d[k])
	return out


func _go(c: Car, v: float) -> void:
	c.brake_in = 0.0
	c.brake_hold = false
	c.linear_velocity = c.fwd() * v


## Hold a car near a speed.
func _hold_speed(c: Car, v: float) -> void:
	var s := c.linear_velocity.length()
	c.throttle_in = clampf((v - s) * 0.5 + 0.3, 0.0, 1.0)


func _drop(nodes: Array) -> void:
	CW.clear_world()
	for n in nodes:
		if is_instance_valid(n):
			n.queue_free()


# ---------- only the roof gun ----------

func _test_offered() -> void:
	print("-- only the roof gun is offered")
	_check(CW.data().offered == ["gun"], "data/car_weapons.json offers %s" % [CW.data().offered])
	var d := {"gun": 2.0, "ammo": 50.0, "rocket": 1, "rockets": 3, "mine": 1, "mines": 5, "ram": 1, "sel": "mine"}
	_check(CW.sanitised(d) == {"gun": 2, "ammo": 50}, "a save that has all four keeps only the gun: %s" % [CW.sanitised(d)])
	_check(CW.is_stock_state({"rocket": 1, "mine": 1, "ram": 1}) and not CW.is_stock_state(d), "  and without a gun is a standard car")
	var none := {}
	for p in ["rocket", "mine", "ram"]:
		CW.set_level_in(none, p, 1)
	_check(none.is_empty() and CW.max_level("rocket") == 0 and CW.max_level("mine") == 0 and CW.max_level("ram") == 0 and CW.max_level("gun") == 3, "  the others cannot be fitted")
	_check(CW.refill_cost(d) == ceili((360 - 50) * 0.4), "  a refill charges for rounds only: %d" % CW.refill_cost(d))
	var c := _car(Vector3(_strip(), 0, 0))
	var w := CW.of(c)
	w.fit_from(d)
	_check(d == {"gun": 2, "ammo": 50} and w.to_dict() == d and w.selected == "" and w.rocket == 0 and w._ram_n == null, "  fitted: a gun and nothing else, and the live state is cleaned")
	_check(w.fire_secondary() != "" and not c.contact_monitor, "  no second weapon to fire")
	var empty := {}
	w.fit_from(empty)
	_check(empty.is_empty() and not w.is_physics_processing(), "  an empty state stays empty, so the car still counts as standard")
	var shell := StaticBody3D.new()
	shell.set_meta("style", "van")
	game.add_child(shell)
	var sw := CW.attach(shell)
	sw.fit_from({"gun": 3, "ammo": 7})
	sw.set_input(Vector3(0, 0, 50), true)
	_check(sw._muzzle != null and sw._mount.position == CW.roof_point("van") and not sw.is_physics_processing() and not sw.can_fire(), "  a car left in the street shows its gun, which cannot fire")
	var bus := StaticBody3D.new()
	bus.set_meta("style", "bus")
	game.add_child(bus)
	var bw := CW.attach(bus)
	bw.fit_from({"gun": 1})
	_check(not bw.is_armed() and not CW.can_mount("bus") and CW.can_mount("pickup"), "  no gun for the bus")
	for n in [c, shell, bus]:
		n.queue_free()


# ---------- the saved state ----------

func _test_state() -> void:
	print("-- state")
	var d := _parts({"gun": 2, "rocket": 1, "mine": 1, "ram": 1})
	d.ammo = 123
	d.rockets = 2
	d.sel = "mine"
	var back: Dictionary = JSON.parse_string(JSON.stringify({"mods": {"weapons": d}})).mods.weapons
	var s := CW.sanitised(back)
	_check(s == CW.sanitised(d) and s.ammo == 123 and typeof(s.ammo) == TYPE_INT and s.sel == "mine", "JSON round trip: %s" % [s])
	var c := _car(Vector3(_strip(), 0, 0))
	var w := CW.of(c)
	w.fit_from(back)
	_check(w.to_dict() == s, "fit_from -> to_dict gives the same state")
	w.add_ammo("rocket", 1)
	_check(int(back.rockets) == 3 and w.add_ammo("rocket", 99) == 1, "ammo is written back to the Dictionary it came from, and stops at the full load")
	var bad := CW.sanitised({"gun": 9, "ammo": 99999, "rocket": "x", "rockets": NAN, "mine": -2, "ram": 5.0, "sel": 4, "junk": 1})
	_check(bad == {"gun": 3, "ammo": 420, "rocket": 0, "rockets": 0, "mine": 0, "mines": 0, "ram": 1, "sel": ""}, "junk is clamped or dropped: %s" % [bad])
	_check(CW.is_stock_state({}) and not CW.is_stock_state(d), "is_stock_state")
	var p := _parts({"gun": 1})
	_check(p.ammo == 300 and CW.refill_cost(p) == 0, "a new gun comes full")
	p.ammo = 200
	_check(CW.refill_cost(p) == 40, "100 rounds cost %d" % CW.refill_cost(p))
	_check(CW.price("gun", 3) > CW.price("gun", 2) and CW.price("gun", 0) == 0, "prices %d / %d / %d" % [CW.price("gun", 1), CW.price("gun", 2), CW.price("gun", 3)])
	w.strip()
	_check(not w.is_physics_processing() and not w.is_armed() and int(back.gun) == 2, "stripped: no tick, and the car's own Dictionary is not emptied")
	c.queue_free()


func _test_roofs() -> void:
	print("-- roof mounts")
	var bad: Array = []
	var line := ""
	var styles: Array = CarModel.STYLES.keys() + CarModel.TRAFFIC_ONLY.keys()
	for s in CarModel.STYLES:
		for blender in [false, true]:
			line += _feet(s, blender, bad)
	print(line)
	_check(bad.is_empty() and styles.size() >= 18, "every style, both bodies: four feet in the roof, nothing floating or sunk %s" % [bad])
	_check(CW.roof_point("no such style").is_finite() and CW.roof_point("bus").is_finite(), "a style with no row still gets a place")


## The gap under the worst of the gun's four rubber feet (their undersides are 44 mm below the mount), and how far the
## highest bit of roof under it stands into the plate; + is bad in both.
func _feet(s: String, blender: bool, bad: Array) -> String:
	var root: Node3D
	if blender:
		root = (load("res://assets/models/car_%s.glb" % s) as PackedScene).instantiate()
	else:
		CarModel.force_loft = true
		root = CarModel.body(Color.RED, 1.0, false, s).root
		CarModel.force_loft = false
	var holder := Node3D.new()
	holder.add_child(root)
	if CW._blender_body(holder) != blender:
		bad.append([s, "taken for the wrong kind of body"])
	var tm := TriangleMesh.new()
	tm.create_from_faces(_faces(root, Transform3D()))
	holder.free()
	var at := CW.roof_point(s, blender)
	var gap := -9.0
	for x in [-0.42, 0.42]:
		for z in [-0.24, 0.24]:
			var h := tm.intersect_ray(Vector3(x, 5, at.z + z), Vector3.DOWN)
			gap = maxf(gap, at.y - 0.044 - (h.position.y if h else 0.0))
	var into := -9.0
	for i in 9:
		for k in 13:
			var h := tm.intersect_ray(Vector3(-0.4 + i * 0.1, 5, at.z - 0.24 + k * 0.04), Vector3.DOWN)
			into = maxf(into, (h.position.y if h else 0.0) - at.y)
	if gap > 0.0015 or into > 0.0:
		bad.append([s, blender, gap, into])
	return "     %s %s: feet %.0f mm, plate %.0f mm\n" % [s, "new body" if blender else "body", -gap * 1000.0, -into * 1000.0]


func _faces(n: Node, xf: Transform3D) -> PackedVector3Array:
	var here := xf * (n as Node3D).transform if n is Node3D else xf
	var out := PackedVector3Array()
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append_array(here * (n as MeshInstance3D).mesh.get_faces())
	for c in n.get_children():
		out.append_array(_faces(c, here))
	return out


# ---------- the gun ----------

func _test_gun() -> void:
	print("-- rate, heat, ammo, turret")
	for lv in [1, 2, 3]:
		var c := _car(Vector3(_strip(), 0, 0), Vector3(0, 0, 1), _parts({"gun": lv}))
		var w := CW.of(c)
		var row: Dictionary = CW.data().gun[lv]
		var ev := {"on": 0, "off": 0}
		w.overheated.connect(func(on: bool) -> void: ev["on" if on else "off"] += 1)
		await _ticks(10)
		var t := 0
		while not w.is_overheated and t < 3000:
			w.set_input(c.global_position + Vector3(0, 8, 80), true)
			await physics_frame
			t += 1
		var n: int = w.shots
		var held := t / 120.0
		var lock := 0
		while w.is_overheated and lock < 3000:
			await physics_frame
			lock += 1
		_check(absf(n / held - float(row.rate)) < 0.5, "level %d: %.1f shots a second" % [lv, n / held])
		_check(held > 3.0 and held < 8.0 and w.shots <= n + 1 and ev.on == 1 and ev.off == 1, "  overheats after %.1f s held (%d shots), locked out %.1f s, none fired while locked" % [held, n, lock / 120.0])
		if lv == 1:
			w.trigger = false
			w.cool_down()
			var e := {"n": 0}
			w.empty.connect(func(_k: String) -> void: e.n += 1)
			w._set_count("gun", 5)
			var had: int = w.shots
			for i in 240:
				w.set_input(c.global_position + Vector3(0, 8, 80), true)
				await physics_frame
			_check(w.shots == had + 5 and w.ammo == 0 and e.n == 2, "5 rounds left: 5 shots, then an empty click (%d signals)" % e.n)
			w.refill()
			_check(w.ammo == 300, "refilled")
			# turret: from ahead to behind
			w.trigger = false
			for i in 60:
				w.set_input(w.pivot_point() + Vector3(0, 0, 50), false)
				await physics_frame
			var y0: float = w.yaw
			var top := 0.0
			var tt := 0
			while absf(w.yaw) < deg_to_rad(179.0) and tt < 1000:
				var was: float = w.yaw
				w.set_input(w.pivot_point() + Vector3(0.2, 0, -50), false)
				await physics_frame
				top = maxf(top, absf(angle_difference(was, w.yaw)) * 120.0)
				tt += 1
			_check(absf(y0) < 0.01 and absf(rad_to_deg(top) - 150.0) < 3.0, "turret: half a turn in %.2f s, never over %.0f degrees a second" % [tt / 120.0, rad_to_deg(top)])
			_check(w.aim_dir().dot(Vector3(0, 0, -1)) > 0.999, "  and points where it was told")
			for i in 200:
				w.set_input(w.pivot_point() + Vector3(0, -30, 10), false)
				await physics_frame
			_check(absf(rad_to_deg(w.pitch) + 12.0) < 0.1 and w.aim_error > 0.5, "  stops at %.0f degrees down; aim_error says it cannot reach" % rad_to_deg(w.pitch))
			w.set_input(Vector3(NAN, 0, 0), true)
			await _ticks(5)
			_check(w.aim_dir().is_finite() and w.aim_point.is_finite(), "a NaN aim point is ignored")
		_drop([c])


func _test_wreck_times() -> void:
	print("-- time to wreck a standard car (%s, 25 m, standing)" % STYLE)
	var want := {1: 9.0, 2: 6.0, 3: 4.0}
	for lv in [1, 2, 3]:
		for cold in [true, false]:
			var x := _strip()
			var a := _car(Vector3(x, 0, 0), Vector3(0, 0, 1), _parts({"gun": lv}))
			var b := _car(Vector3(x, 0, 25), Vector3(1, 0, 0))
			var w := CW.of(a)
			var got := {"wreck": 0, "hits": 0}
			w.wreck.connect(func(_t: Node3D, _k: String) -> void: got.wreck += 1)
			w.hit_confirm.connect(func(_t: Node3D, _a: float, _p: Vector3, _k: String) -> void: got.hits += 1)
			await _ticks(60)
			var t := 0
			while not b.wrecked and t < 6000:
				if cold:
					w.heat = 0.0
				w.set_input(CW.target_point(b), true)
				await physics_frame
				t += 1
			var secs := t / 120.0
			if cold:
				_check(absf(secs - want[lv]) < 0.8 and got.wreck == 1, "level %d: wrecked after %.1f s of hits (%d of %d shots landed; wanted about %.0f s)" % [lv, secs, got.hits, w.shots, want[lv]])
				_check(b.damage >= 100.0 and int(b._parts.dmg_stage) == 4 and CW.last_attacker(b) == a, "  car.damage 100, burnt-out look, attacker remembered")
				var n: int = w.hits
				await _ticks(60)
				_check(w.hits == n and got.wreck == 1, "  a wreck takes no more hits")
			else:
				print("     level %d with its heat: %.1f s of holding the trigger" % [lv, secs])
				_check(b.wrecked and secs < want[lv] * 2.2, "  still wrecked through the lock-outs")
			_drop([a, b])
			await _ticks(2)


func _test_blocks_and_people() -> void:
	print("-- walls and people")
	var x := _strip()
	var a := _car(Vector3(x, 0, 0), Vector3(0, 0, 1), _parts({"gun": 3, "rocket": 1}))
	var b := _car(Vector3(x, 0, 30), Vector3(1, 0, 0))
	var w := CW.of(a)
	var crowd: Array = []
	for i in 6:
		crowd.append(_person(Vector3(x + (i - 2.5) * 1.1, 0, 15)))
	var bone := StaticBody3D.new()
	bone.collision_layer = Layers.RAGDOLLS
	game.add_child(bone)
	await _ticks(40)
	for i in 60:
		w.set_input(CW.target_point(b), true)
		await physics_frame
	w.trigger = false
	_check(w.shots > 4 and b.damage == 0.0, "people in the line of fire stop the shots, as on foot (%d shots, the car behind untouched)" % w.shots)
	var none := true
	for k in ["gun", "rocket", "mine", "ram"]:
		none = none and CW.apply_hit(crowd[0], 50.0, Vector3.ZERO, Vector3.FORWARD, a, k) == CW.NONE
	none = none and CW.apply_hit(bone, 50.0, Vector3.ZERO, Vector3.FORWARD, a) == CW.NONE
	_check(none, "apply_hit() is for cars: people go through weapons.gd (tools/car_weapons_street_test.gd)")
	_check(CW.HIT_MASK == (load("res://scripts/weapons.gd") as GDScript).SHOT_RAY_MASK, "the gun's shots look for exactly what shots on foot look for")
	for c in crowd:
		c.free()
	crowd.clear()
	await _ticks(2)
	var r := {"at": Vector3.INF}
	w.exploded.connect(func(p: Vector3, _k: String) -> void: r.at = p)
	b.repair()
	var wall := _static_box(Vector3(x, 2, 20), Vector3(12, 6, 0.4))
	await _ticks(3)
	var h: int = w.hits
	for i in 60:
		w.set_input(CW.target_point(b), true)
		await physics_frame
	w.trigger = false
	_check(w.hits == h and b.damage == 0.0, "a wall stops the gun")
	r.at = Vector3.INF
	w._sec_cool = 0.0
	w.fire_secondary()
	await _ticks(180)
	_check(r.at.is_finite() and r.at.z < 20.0 and b.damage == 0.0, "a rocket bursts on the wall (%.1f m) and the car behind it is sheltered" % r.at.z)
	wall.collision_layer = Layers.TERRAIN
	a.collision_mask = Layers.CAR_MASK_BELOW
	await _ticks(2)
	_check(w.hit_mask() & Layers.TERRAIN == 0 and CW.resolve(w.ray(w.pivot_point(), CW.target_point(b)).get("collider")) == b, "under a bridge the ground mesh is ignored, as the car ignores it")
	_check(CW.apply_hit(b, NAN, Vector3.ZERO, Vector3.ZERO) == CW.NONE and CW.apply_hit(b, -5.0, Vector3.ZERO, Vector3.ZERO) == CW.NONE and b.damage == 0.0, "NaN and negative damage are refused")
	_drop([a, b, wall, bone] + crowd)
	await _ticks(2)


# ---------- the Blender models' rules ----------

## A stand-in for rg_gun_N.glb: Base, Yaw, Pitch and Muzzle, nested or side by side, barrel along +Z or -Z.
func _fake_gun(z: float, nested: bool) -> PackedScene:
	var top := Node3D.new()
	var n := {}
	for k in ["Base", "Yaw", "Pitch", "Muzzle"]:
		n[k] = Node3D.new()
		n[k].name = k
	top.add_child(n.Base)
	(n.Base if nested else top).add_child(n.Yaw)
	(n.Yaw if nested else top).add_child(n.Pitch)
	(n.Pitch if nested else top).add_child(n.Muzzle)
	n.Yaw.position = Vector3(0, 0.1, 0)
	n.Pitch.position = Vector3(0, 0.15, 0) if nested else Vector3(0, 0.25, 0)
	n.Muzzle.position = Vector3(0, 0, z) if nested else Vector3(0, 0.25, z)
	for k in n:
		n[k].owner = top
	var ps := PackedScene.new()
	ps.pack(top)
	top.free()
	return ps


func _test_models() -> void:
	print("-- gun models")
	var path: String = CW.data().gun[1].model
	var had: Variant = CW._scenes.get(path)
	for z in [0.9, -0.9]:
		for nested in [true, false]:
			CW._scenes[path] = _fake_gun(z, nested)
			var a := _car(Vector3(_strip(), 0, 0), Vector3(0, 0, 1), _parts({"gun": 1}))
			var w := CW.of(a)
			await _ticks(30)
			var worst := 0.0
			for to in [Vector3(0, 5, 40), Vector3(30, 12, -20), Vector3(-25, -2, 15)]:
				for i in 200:
					w.set_input(w.pivot_point() + to, false)
					await physics_frame
				worst = maxf(worst, (w.muzzle_point() - w.pivot_point()).angle_to(w.aim_dir()))
				worst = maxf(worst, w.aim_dir().angle_to(to))
			_check(worst < 0.02 and is_equal_approx(w._pivot.y, 0.25), "barrel along %sZ, %s: the model points where the shots go (worst %.4f rad)" % ["+" if z > 0.0 else "-", "nested" if nested else "side by side", worst])
			_drop([a])
			await _ticks(2)
	if had == null:
		CW._scenes.erase(path)
	else:
		CW._scenes[path] = had
	print("     real models present: %s" % [ResourceLoader.exists(path)])


## Cars that leave the world while something of theirs is in the air.
func _test_gone() -> void:
	print("-- cars that go away")
	var x := _strip()
	var a := _car(Vector3(x, 0, 0), Vector3(0, 0, 1), _parts({"gun": 1, "rocket": 1, "mine": 1}))
	var b := _car(Vector3(x, 0, 60), Vector3(1, 0, 0))
	var w := CW.of(a)
	for i in 200:
		w.set_input(CW.target_point(b), false)
		await physics_frame
	var lost := {"n": 0}
	w.rocket_locked.connect(func(t: Node3D) -> void: lost.n += 1 if t == null else 0)
	var had: bool = w.lock_target == b
	w.fire_secondary()
	await _ticks(20)
	b.free()
	await _ticks(60)
	_check(had and w.lock_target == null and lost.n == 1, "the target is freed: the lock is lost once, the rocket flies on")
	w.next_secondary()
	w._sec_cool = 0.0
	w.fire_secondary()
	var o := CW.ordnance(w)
	_check(o.live_mines() == 1, "a mine is down")
	a.free()
	await _ticks(130)
	_check(o.live_rockets() == 0 and o.live_mines() == 1, "the car that fired is freed: its rocket goes, its mine stays")
	var c := _car(o.mines[0].node.global_position + Vector3(0, 0, -20), Vector3(0, 0, 1))
	await _ticks(20)
	_go(c, 15.0)
	await _ticks(240)
	_check(o.live_mines() == 0 and c.damage > 35.0, "  and still works (damage %.0f)" % c.damage)
	_drop([c])
	await _ticks(2)


# ---------- rockets ----------

## One rocket at a car `gap` m ahead driving away at v, or across. dodge: how far off the rocket is when the target
## turns hard (0: never). Returns [damage, nearest pass, was it a direct hit].
func _rocket_run(gap: float, v: float, dodge: float, across := false) -> Array:
	var x := _strip() + 200.0
	x0 = x
	var a := _car(Vector3(x, 0, -600), Vector3(0, 0, 1), _parts({"gun": 1, "rocket": 1}))
	var b := _car(Vector3(x - (30.0 if across else 0.0), 0, -600 + gap), Vector3(1, 0, 0) if across else Vector3(0, 0, 1))
	var w := CW.of(a)
	w.set_input(Vector3(x, 60, -600), false)     # looking at the sky: no lock yet
	await _ticks(60)
	_go(b, v)
	if not across:
		_go(a, v)
	w.trigger = false
	var locked := 0
	while w.lock_target != b and locked < 360:
		w.set_input(CW.target_point(b), false)
		if v > 0.0:
			_hold_speed(b, v)
			if not across:
				_hold_speed(a, v)
		await physics_frame
		locked += 1
	var out := {"boom": false, "kind": ""}
	w.exploded.connect(func(_p: Vector3, _k: String) -> void: out.boom = true)
	w.fire_secondary()
	var o := CW.ordnance(w)
	var rk = null
	for r in o.rockets:
		if r.on:
			rk = r
	var near := INF
	var bad := false
	for i in 720:
		if rk == null or not rk.on:
			break
		var d: float = rk.node.global_position.distance_to(CW.target_point(b))
		near = minf(near, d)
		bad = bad or not rk.node.global_position.is_finite()
		if v > 0.0:
			_hold_speed(b, v)
		if dodge > 0.0 and d < dodge:
			b.steer_in = 1.0
			b.throttle_in = 0.0
		await physics_frame
	await _ticks(3)
	var res := [b.damage, near, locked / 120.0, bad]
	_drop([a, b])
	await _ticks(2)
	return res


func _test_rockets() -> void:
	print("-- rockets")
	var r := await _rocket_run(50.0, 0.0, 0.0)
	_check(r[0] > 35.0 and r[2] > 0.5 and r[2] < 1.5, "standing car at 50 m: locked in %.1f s, damage %.0f" % [r[2], r[0]])
	r = await _rocket_run(45.0, 22.0, 0.0)
	_check(r[0] > 35.0, "driving straight away at 49 mph: hit, damage %.0f" % r[0])
	for v in [25.0, 31.0]:
		r = await _rocket_run(45.0, v, 28.0)
		_check(r[0] < 15.0, "turning hard at %.0f mph when it is 28 m off: missed by %.1f m, damage %.0f" % [v * 2.237, r[1], r[0]])
		_check(not r[3], "  no NaN in flight")
	r = await _rocket_run(45.0, 12.0, 28.0)
	_check(r[0] > 35.0, "the same turn at 27 mph is not enough: damage %.0f" % r[0])
	r = await _rocket_run(60.0, 18.0, 45.0)
	print("     turning early (45 m off) at 40 mph: passed %.1f m from the car's middle, damage %.0f" % [r[1], r[0]])
	r = await _rocket_run(45.0, 25.0, 9.0)
	_check(r[0] > 20.0, "turning too late (9 m off): damage %.0f" % r[0])
	# out into the open: it runs out of life
	var x := _strip()
	var a := _car(Vector3(x, 0, 0), Vector3(0, 0, 1), _parts({"rocket": 1}))
	await _ticks(30)
	var w := CW.of(a)
	var n: int = w.rockets
	_check(w.fire_secondary() == "" and w.fire_secondary() == "Not ready" and w.rockets == n - 1, "one at a time, one round each; no gun needed (fires along the nose)")
	await _ticks(620)
	_check(CW.ordnance(w).live_rockets() == 0 and not CW.ordnance(w).is_physics_processing(), "a miss burns out after 5 s and the pool goes to sleep")
	w._set_count("rocket", 0)
	w._sec_cool = 0.0
	_check(w.fire_secondary() == "Empty", "none left: Empty")
	_drop([a])
	await _ticks(2)


# ---------- mines ----------

func _test_mines() -> void:
	print("-- mines")
	var x := _strip()
	var a := _car(Vector3(x, 0, 0), Vector3(0, 0, 1), _parts({"mine": 1}))
	await _ticks(40)
	var w := CW.of(a)
	_check(w.fire_secondary() == "" and w.mines == 4, "dropped")
	var o := CW.ordnance(w)
	var m = o.mines[0]
	_check(m.node.global_position.z < -3.0 and absf(m.node.global_position.y) < 0.1, "behind the car, on the ground (%s)" % m.node.global_position.snappedf(0.1))
	await _ticks(60)
	var early: bool = m.armed
	await _ticks(60)
	_check(not early and m.armed, "safe at 0.5 s, armed at 1 s")
	var p := _person(m.node.global_position)
	await _ticks(20)
	_check(m.on, "a person standing on it does not set it off")
	p.queue_free()
	# the owner backs over it
	a.linear_velocity = Vector3(0, 0, -6)
	a.brake_in = 0.0
	a.brake_hold = false
	await _ticks(90)
	_check(m.on and a.damage < 1.0, "nor does the car that dropped it")
	a.place(Vector3(x, 0, 80), Vector3(0, 0, 1))
	await _ticks(10)
	var b := _car(Vector3(x, 0, -40), Vector3(0, 0, 1))
	await _ticks(20)
	_go(b, 20.0)
	var t := 0
	while m.on and t < 480:
		_hold_speed(b, 20.0)
		await physics_frame
		t += 1
	await _ticks(2)
	_check(not m.on and b.damage > 35.0 and b.damage < 80.0 and a.damage == 0.0, "a car driving over it at 45 mph sets it off: damage %.0f" % b.damage)
	w._sec_cool = 0.0
	w.fire_secondary()
	await _ticks(int(31.0 * 120.0))
	_check(o.live_mines() == 0 and not o.is_physics_processing(), "one left alone is gone after 30 s")
	var c := _car(Vector3(x + 30, 0, 0), Vector3(0, 0, 1), _parts({"mine": 1}))
	await _ticks(5)
	CW.of(c).infinite_ammo = true
	for i in 25:
		CW.of(c)._sec_cool = 0.0
		CW.of(c).fire_secondary()
	_check(o.live_mines() == 20, "25 dropped in a row: %d live (the oldest are reused)" % o.live_mines())
	_drop([a, b, c])
	await _ticks(2)


# ---------- ram plate ----------

func _ram_run(plate: bool, v: float, wall := false) -> Array:
	var x := _strip()
	var a := _car(Vector3(x, 0, 0), Vector3(0, 0, 1), _parts({"ram": 1}) if plate else {})
	var o: Node3D
	if wall:
		o = _static_box(Vector3(x, 2, 22), Vector3(14, 4, 1))
	else:
		o = _car(Vector3(x, 0, 20), Vector3(1, 0, 0))
	await _ticks(40)
	_go(a, v)
	for i in 200:
		if i < 60:
			_hold_speed(a, v)
		else:
			a.throttle_in = 0.0
		await physics_frame
	var res := [a.damage, 0.0 if wall else (o as Car).damage, a.wrecked]
	_drop([a, o])
	await _ticks(2)
	return res


func _test_ram() -> void:
	print("-- ram plate (side-on into a standing car)")
	for v in [12.0, 18.0]:
		var bare := await _ram_run(false, v)
		var ram := await _ram_run(true, v)
		print("     %.0f mph: without  own %.0f, theirs %.0f;  with  own %.0f, theirs %.0f" % [v * 2.237, bare[0], bare[1], ram[0], ram[1]])
		_check(ram[1] > bare[1] + 10.0 and ram[0] <= bare[0] * 0.6 + 0.5, "%.0f mph: the plate deals more and takes less" % (v * 2.237))
	var w0 := await _ram_run(false, 16.0, true)
	var w1 := await _ram_run(true, 16.0, true)
	_check(w0[0] > 20.0 and w1[0] < w0[0] * 0.6 and w1[0] > 0.0, "into a wall at 36 mph: %.0f without, %.0f with" % [w0[0], w1[0]])
	var x := _strip()
	var a := _car(Vector3(x, 0, 0), Vector3(0, 0, 1), _parts({"ram": 1}))
	CW.apply_hit(a, 10.0, a.global_position, Vector3(0, 0, -1))
	var front := a.damage
	a.repair()
	CW.apply_hit(a, 10.0, a.global_position, Vector3(0, 0, 1))
	_check(is_equal_approx(front, 7.0) and is_equal_approx(a.damage, 10.0), "shots from ahead do %.0f instead of 10, from behind %.0f" % [front, a.damage])
	_drop([a])
	await _ticks(2)


# ---------- traffic and police ----------

func _test_traffic() -> void:
	print("-- traffic and police cars")
	var x := _strip()
	var a := _car(Vector3(x, 0, 0), Vector3(0, 0, 1), _parts({"gun": 3}))
	var w := CW.of(a)
	var said := {"shots": 0, "shot_car": 0, "shot_police": 0, "wreck_police": 0, "pooled": 0}
	w.fired_in_public.connect(func(k: String, _p: Vector3) -> void: said[k] += 1)
	traffic.car_pooled.connect(func(_c: TrafficCar) -> void: said.pooled += 1)
	var tc := traffic._obtain(STYLE, Color.RED, 0)
	tc.start_free(Vector3(x, 0, 25), Vector2(1, 0))
	traffic.cars.append(tc)
	w.target_provider = func() -> Array: return traffic.cars
	await _ticks(20)
	var t := 0
	while not CW.is_wrecked(tc) and t < 3000:
		w.heat = 0.0
		w.set_input(CW.target_point(tc), true)
		await physics_frame
		t += 1
	w.trigger = false
	_check(CW.is_wrecked(tc) and absf(t / 120.0 - 4.0) < 0.8, "a traffic car is wrecked in %.1f s by level 3" % (t / 120.0))
	_check(int(tc.parts.dmg_stage) == 4 and tc.mode == "stop" and tc.alive and not CW.is_target(tc), "  it burns, stops and stays in the road")
	# one report every 2 s; the first waits for the turret and the last may fall just after the wreck
	_check(absi(said.shots - ceili(t / 240.0)) <= 1 and said.shots >= 1 and said.shot_car >= 1 and said.shot_police == 0, "  the wanted level hears: shots x%d, shot_car x%d" % [said.shots, said.shot_car])
	CW._clear_wreck(tc.get_instance_id(), int(tc.get_meta(&"cw_n")))
	_check(not tc.alive, "  with nobody near it is taken away later")
	traffic.cars.erase(tc)
	traffic._to_pool(tc)
	var again := traffic._obtain(STYLE, Color.BLUE, 0)
	_check(again == tc and CW.damage_of(again) == 0.0 and not CW.is_wrecked(again) and int(again.parts.dmg_stage) == 0, "  and is a whole car when the pool hands it out again")
	# police
	var pc := traffic._obtain("estate", Color.WHITE, 0)
	pc.special = true
	pc.set_meta("police", true)
	pc.start_free(Vector3(x + 8, 0, 25), Vector2(1, 0))
	traffic.cars.append(pc)
	await _ticks(2)
	said.pooled = 0
	CW.apply_hit(pc, 60.0, pc.global_position, Vector3.FORWARD, a)
	_check(CW.damage_of(pc) == 60.0 and said.shot_police == 1 and said.pooled == 0, "a police car hit: shot_police reported")
	var res := CW.apply_hit(pc, 60.0, pc.global_position, Vector3.FORWARD, a)
	_check(res == CW.WRECKED and said.pooled == 1 and said.wreck_police == 1 and not pc.has_meta("police") and pc.is_inside_tree() and pc.visible and CW.is_wrecked(pc), "  wrecked: police.gd is told through car_pooled and the wreck stays")
	var bus := traffic._obtain("bus", Color.GREEN, 0)
	bus.start_free(Vector3(x + 20, 0, 25), Vector2(1, 0))
	CW.apply_hit(bus, 30.0, bus.global_position, Vector3.FORWARD, a)
	_check(is_equal_approx(CW.damage_of(bus), 10.0), "a bus takes three times as much")
	_drop([a])
	traffic.clear()
	bus.queue_free()
	again.queue_free()
	await _ticks(2)


# ---------- vetoes, networking ----------

func _test_vetoes() -> void:
	print("-- when it may fire")
	var x := _strip()
	var a := _car(Vector3(x, 0, 0), Vector3(0, 0, 1), _parts({"gun": 1, "rocket": 1, "mine": 1}))
	var b := _car(Vector3(x, 0, 20), Vector3(1, 0, 0))
	var w := CW.of(a)
	await _ticks(20)
	var ok := {"v": false}
	w.fire_allowed = func() -> bool: return ok.v
	for i in 60:
		w.set_input(CW.target_point(b), true)
		await physics_frame
	_check(w.shots == 0 and w.fire_secondary() == "Not here", "fire_allowed false: neither gun nor rocket")
	ok.v = true
	await _ticks(30)
	_check(w.shots > 0, "true: fires")
	a.driver_present = false
	var n: int = w.shots
	await _ticks(30)
	_check(w.shots == n, "nobody in the car: silent")
	a.driver_present = true
	a.brake_in = 1.0
	b.repair()
	w.authority = false
	n = w.shots
	await _ticks(60)
	_check(w.shots > n and b.damage == 0.0, "authority false (another PC's car): shots are shown, nothing is hurt")
	w.authority = true
	var asked := {"n": 0}
	CW.damage_gate = func(_t: Node3D, _a: float, _p: Vector3, _d: Vector3, _by: Node, _k: String) -> bool:
		asked.n += 1
		return false
	await _ticks(60)
	CW.damage_gate = Callable()
	_check(asked.n > 0 and b.damage == 0.0, "damage_gate sees every hit (%d) and can stop it" % asked.n)
	w.public_place = false
	var pub := {"n": 0}
	w.fired_in_public.connect(func(_k: String, _p: Vector3) -> void: pub.n += 1)
	await _ticks(300)
	_check(pub.n == 0, "in an arena nobody calls the police")
	b.repair()
	b.freeze = true
	w.cool_down()
	await _ticks(60)
	_check(b.damage == 0.0, "a car held still (countdown, scene) is not hurt")
	w.next_secondary()
	_check(w.selected == "mine", "rockets and mines swap")
	a.wrecked = true
	n = w.shots
	w.cool_down()
	await _ticks(60)
	_check(w.shots == n and not w.can_fire(), "a wreck does not shoot")
	a.repair()
	a.set_style("van")
	await _ticks(2)
	_check(not w.is_armed() and not w.is_physics_processing(), "set_style() to another car takes the weapons off")
	_drop([a, b])
	await _ticks(2)


# ---------- aim ----------

func _test_aim() -> void:
	print("-- aim")
	var cam := Camera3D.new()
	game.add_child(cam)
	cam.current = true
	cam.fov = 70.0
	var x := _strip()
	var a := _car(Vector3(x, 0, 0), Vector3(0, 0, 1), _parts({"gun": 2}))
	var b := _car(Vector3(x + 3, 0, 40), Vector3(1, 0, 0))
	var tail := _car(Vector3(x, 0, -5.0), Vector3(0, 0, 1))
	await _ticks(20)
	var w := CW.of(a)
	cam.look_at_from_position(Vector3(x, 3.1, -7.5), Vector3(x, 1.0, 3.0))
	var view := cam.get_viewport().get_visible_rect().size
	var worst := 0.0
	for p in [Vector2.ZERO, Vector2(0.5, 0.3), Vector2(-0.9, -0.7), Vector2(1, 1)]:
		var mine := CarAim.screen_ray(cam.global_transform, cam.fov, view.x / view.y, p)
		worst = maxf(worst, mine.angle_to(cam.project_ray_normal((Vector2(p.x, -p.y) + Vector2.ONE) * 0.5 * view)))
	_check(worst < 0.002, "screen point to world ray matches the camera (worst %.4f rad)" % worst)
	var aim := CarAim.new()
	var to_b := (CW.target_point(b) - cam.global_position).normalized()
	aim.aim_at(cam.global_position, to_b, w)
	_check(aim.on_target == b and aim.aim_point.distance_to(CW.target_point(b)) < 1.5, "chase view: the reticle on a car gives that car, though another stands between the camera and ours")
	cam.global_position = a.to_global(a.eye_local())
	aim.aim_at(cam.global_position, (CW.target_point(b) - cam.global_position).normalized(), w)
	_check(aim.on_target == b, "driver's view: the same")
	aim.aim_at(cam.global_position, Vector3(0, -1, 0.05).normalized(), w)
	_check(aim.aim_point.distance_to(w.pivot_point()) >= 3.5, "looking at the car's own floor still gives a point away from the gun")
	# soft assist, pad only
	var off := to_b.rotated(Vector3.UP, 0.03)
	var from := w.pivot_point() as Vector3
	var d0 := (CW.target_point(b) - from).normalized()
	off = d0.rotated(Vector3.UP, 0.03)
	var bent := aim.bend(from, off, w)
	_check(bent.angle_to(d0) < 0.025 and bent.angle_to(d0) > 0.003, "pad assist: 1.7 degrees off becomes %.1f" % rad_to_deg(bent.angle_to(d0)))
	_check(aim.bend(from, d0.rotated(Vector3.UP, 0.09), w).angle_to(d0.rotated(Vector3.UP, 0.09)) < 0.0001, "  and nothing outside its cone")
	# reticle
	for i in 60:
		aim.move(1.0 / 60.0, Vector2.ZERO, Vector2(1, 0), 16.0 / 9.0, false)
	_check(aim.reticle.x == 1.0 and aim.look_yaw < 0.0 and aim.holding, "stick right: the reticle reaches the edge and turns the camera right")
	aim.on_target = null
	for i in 400:
		aim.move(1.0 / 60.0, Vector2.ZERO, Vector2.ZERO, 16.0 / 9.0, false)
	_check(aim.reticle.distance_to(CarAim.HOME) < 0.01 and not aim.holding and aim.look_yaw == 0.0, "left alone it comes home and lets the camera go")
	# a whole tick, with real actions
	InputMap.add_action(&"gun_fire")
	InputMap.add_action(&"gun_secondary")
	aim.manage_mouse = false
	cam.look_at_from_position(Vector3(x, 3.1, -7.5), Vector3(x, 1.0, 3.0))
	Input.action_press(&"gun_fire")
	for i in 30:
		aim.tick(1.0 / 120.0, cam, w, true)
		await physics_frame
	_check(w.trigger and w.shots > 0 and w.aim_point == aim.aim_point, "tick(): fires while gun_fire is held")
	aim.tick(1.0 / 120.0, cam, w, false)
	_check(not w.trigger and not aim.active, "switched off (menu, on foot): the trigger is let go")
	Input.action_release(&"gun_fire")
	_drop([a, b, tail, cam])
	await _ticks(2)


# ---------- cost ----------

func _test_cost() -> void:
	print("-- cost")
	var x := _strip()
	var a := _car(Vector3(x, 0, 0))
	var w := CW.of(a)
	_check(not w.is_physics_processing() and not w.is_processing() and w.get_child_count() == 0, "a car with nothing fitted: no tick, no nodes")
	w.fit_from(_parts({"gun": 3, "rocket": 1, "mine": 1, "ram": 1}))
	await _ticks(10)
	w.set_input(w.pivot_point() + Vector3(5, 0, 60), false)
	var t0 := Time.get_ticks_usec()
	for i in 2000:
		w._physics_process(1.0 / 120.0)
	var idle := (Time.get_ticks_usec() - t0) / 2000.0
	w.trigger = true
	w.infinite_ammo = true
	var n0: int = w.shots
	t0 = Time.get_ticks_usec()
	for i in 2000:
		w.heat = 0.0
		w._physics_process(1.0 / 120.0)
	var busy := (Time.get_ticks_usec() - t0) / 2000.0
	print("     (%d shots in the second run)" % (w.shots - n0))
	print("     armed and aiming %.1f us a tick, firing flat out %.1f us" % [idle, busy])
	_check(idle < 60.0 and busy < 150.0, "eight armed cars firing: %.2f ms a tick" % (busy * 8.0 / 1000.0))
	w.trigger = false
	w.infinite_ammo = false
	var fx := CW.effects(w)
	await create_timer(1.0).timeout
	await process_frame
	_check(not fx.is_processing(), "the effects go to sleep when nothing shows (%s)" % [fx.shown])
	var n := fx.get_child_count()
	for i in 200:
		fx.explosion(a.global_position, 4.0)
		fx.tracer(a.global_position, a.global_position + Vector3(0, 0, 50))
		fx.impact(a.global_position, Vector3.UP, i % 2 == 0)
	_check(fx.get_child_count() == n, "200 of each at once make no new nodes")
	CW.clear_world()
	_check(not fx.is_processing(), "clear_world() stops everything")
	_drop([a])
	await _ticks(2)
