extends SceneTree
## Headless test of the car the player has left behind (Car.hold_for_ground, main.gd _hold_parked_car) and of the
## downforce cap:
##   godot --headless --path . --fixed-fps 60 --script res://tools/parked_car_test.gd
## The ground is one tile of the map, a box that is taken away and put back as main.gd does with a tile's node; the
## real _physics_process() part of main.gd decides. Prints "TEST parked_car PASS/FAIL (n failed of N checks)".

const Layers = preload("res://scripts/layers.gd")
const Entry = preload("res://scripts/car_entry.gd")

var fails := 0
var count := 0
var car: Car
var game: Node
var world: Node3D
var ground: StaticBody3D
var holding := false


func _initialize() -> void:
	_watchdog()
	_run.call_deferred()


func _watchdog() -> void:
	await create_timer(500.0, true, true, true).timeout
	print("TEST parked_car FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	count += 1
	if not ok:
		fails += 1
	print("  %s %s %s" % ["ok  " if ok else "FAIL", name, detail])


func ticks(n: int) -> void:
	for i in n:
		await physics_frame
		if holding and game.has_method("_hold_parked_car"):
			game.call("_hold_parked_car")


func slab(top: float) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(400, 1, 400)
	cs.shape = bs
	b.add_child(cs)
	b.position = Vector3(500, top - 0.5, 500)
	world.add_child(b)
	return b


func unload() -> void:
	ground.free()
	game.tiles.clear()


func load_again(top: float) -> void:
	game.tiles["0_0"] = {"state": "loading", "i": 0, "j": 0}
	await ticks(30)
	ground = slab(top)
	await ticks(2)
	game.tiles["0_0"].state = "ready"


## A car on its side rolls over by itself: it only stays so between two walls, 1.8 m apart, across `up`.
func walls(up: Vector3) -> Array:
	var out := []
	for d: float in [-0.25, 1.75]:
		var b := StaticBody3D.new()
		b.collision_layer = Layers.WORLD
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = Vector3(0.2, 12.0, 8.0)
		b.add_child(cs)
		b.position = Vector3(500, 13, 500) + Vector3(signf(up.x), 0, 0) * d
		world.add_child(b)
		out.append(b)
	return out


## Leave the car lying as told, take the ground away for 5 s and bring it back.
func away_and_back(what: String, roll: float, slope: float, deck: bool) -> void:
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(slope))
	ground.basis = tilt
	var top: StaticBody3D = slab(13.2) if deck else null
	car.place(Vector3(500, 13.8 if deck else 12.6, 500), Vector3(0, 0, 1))
	car.global_transform = Transform3D(tilt * car.global_basis * Basis(Vector3(0, 0, 1), deg_to_rad(roll)), car.global_position + Vector3.UP * (1.4 if roll > 0.0 else 0.2))
	var up := car.global_basis.y
	var sides := walls(up) if roll == 90.0 else []
	await ticks(360)
	var was := car.global_transform
	var stood := absf(was.basis.y.angle_to(tilt.y) - deg_to_rad(roll)) < 0.35 and was.origin.y > (12.9 if deck else 11.9)
	unload()
	if deck:
		top.free()
	for b in sides:
		b.free()
	await ticks(300)
	var held := car.global_position.distance_to(was.origin)
	ground = slab(12.0)
	ground.basis = tilt
	sides = walls(up) if roll == 90.0 else []
	if deck:
		game.jobs = 1
		game.tiles["0_0"] = {"state": "ready", "i": 0, "j": 0}
		await ticks(60)
		top = slab(13.2)
		await ticks(2)
		game.jobs = 0
	else:
		await ticks(2)
	game.tiles["0_0"] = {"state": "ready", "i": 0, "j": 0}
	var most := 0.0
	for i in 240:
		await ticks(1)
		most = maxf(most, car.global_position.distance_to(was.origin))
	var turned := rad_to_deg(car.global_basis.y.angle_to(was.basis.y))
	check("left %s, it lies there again" % what, stood and held < 0.02 and not car.freeze and most < 0.15 and turned < 3.0,
		"%.2f m off at most, turned %.1f deg, height %.2f, lay so before %s" % [most, turned, car.global_position.y - was.origin.y, stood])
	if deck:
		top.free()
	for b in sides:
		b.free()
	ground.basis = Basis.IDENTITY
	await ticks(2)


## A deck of two halves with a crack 3 cm wide between them, right under the car's middle and in the direction `along`.
func cracked_deck(top: float, along: float) -> Array:
	var out := []
	for side: float in [-1.0, 1.0]:
		var b := StaticBody3D.new()
		b.collision_layer = Layers.WORLD
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = Vector3(20, 1, 40)
		b.add_child(cs)
		b.basis = Basis(Vector3.UP, along)
		b.position = Vector3(500, top - 0.5, 500) + b.basis.x * side * 10.015
		world.add_child(b)
		out.append(b)
	return out


func open_below(p: Vector3, down: float) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN * down, Layers.WORLD, [car.get_rid()])
	return root.world_3d.direct_space_state.intersect_ray(q).is_empty()


## Left with its middle over a crack in a bridge deck `high` m over the ground; the deck comes back after the ground.
func over_a_crack(high: float, along: float) -> void:
	var top := 12.0 + high
	var halves := cracked_deck(top, along)
	car.place(Vector3(500, top + 0.3, 500), Vector3(0, 0, 1))
	await ticks(240)
	var was := car.global_position
	var stood := absf(was.y - top) < 0.5 and open_below(was, 1.5)
	unload()
	for b in halves:
		b.free()
	await ticks(120)
	ground = slab(12.0)
	game.jobs = 1
	game.tiles["0_0"] = {"state": "ready", "i": 0, "j": 0}
	await ticks(60)
	var waited := car.global_position.distance_to(was)
	halves = cracked_deck(top, along)
	await ticks(2)
	game.jobs = 0
	var most := 0.0
	for i in 240:
		await ticks(1)
		most = maxf(most, car.global_position.distance_to(was))
	check("left over a crack (%.0f deg) in a deck %.0f m up, it stands there again" % [rad_to_deg(along), high], stood and waited < 0.02 and not car.freeze and most < 0.05,
		"%.2f m off at most, %.2f while the deck was away, over the crack before %s" % [most, waited, stood])
	for b in halves:
		b.free()
	await ticks(2)


## Frozen while it was still in the air, with no ground near: it is let go there and falls by itself, it is not put down.
func let_go_in_the_air() -> void:
	car.place(Vector3(500, 32.0, 500), Vector3(0, 0, 1))
	unload()
	await ticks(60)
	var y := car.global_position.y
	ground = slab(12.0)
	await ticks(2)
	game.tiles["0_0"] = {"state": "ready", "i": 0, "j": 0}
	await ticks(6)
	var fell := y - car.global_position.y
	var free := not car.freeze
	await ticks(400)
	check("held in the air, it is let go where it is", y > 31.0 and free and fell < 0.5 and absf(car.global_position.y - 12.0) < 0.5,
		"held at %.2f, %.2f m lower 0.1 s after, comes to rest at %.2f" % [y, fell, car.global_position.y])


func _run() -> void:
	world = Node3D.new()
	root.add_child(world)
	car = Car.new()
	car.auto_input = true
	car.collision_layer = Layers.CARS
	car.collision_mask = Layers.CAR_MASK
	world.add_child(car)
	# the real main.gd, not started: only the fields its check reads
	game = load("res://scripts/main.gd").new()
	game.car = car
	game.car_entry = Entry.new()
	game.playing = true
	game.waiting_spawn = false
	game.index = {"0_0": true}
	game.tiles = {"0_0": {"state": "ready", "i": 0, "j": 0}}

	# 1. left standing: ground away for 20 s and back
	ground = slab(12.0)
	car.place(Vector3(500, 12.6, 500), Vector3(0.6, 0, 0.8))
	car.driver_present = false
	game.car_entry.state = Entry.FOOT
	holding = true
	await ticks(180)
	var at := car.global_transform
	check("the car stands on its tile", absf(at.origin.y - 12.0) < 0.5 and not car.freeze, "at %.2f" % at.origin.y)
	unload()
	await ticks(1200)
	check("it stays where it is without ground", car.global_position.distance_to(at.origin) < 0.02, "moved %.2f m, speed %.1f m/s" % [car.global_position.distance_to(at.origin), car.linear_velocity.length()])
	check("frozen meanwhile", car.freeze)
	await load_again(12.0)
	await ticks(120)
	check("awake on the ground again", not car.freeze and absf(car.global_position.y - at.origin.y) < 0.03 and car.linear_velocity.length() < 0.1,
		"height off by %.3f m, speed %.2f" % [car.global_position.y - at.origin.y, car.linear_velocity.length()])
	check("facing as it was left", car.global_transform.basis.z.dot(at.basis.z) > 0.999)

	# 2. the ground comes back a little higher and a little lower (another level of detail)
	for off: float in [0.6, -0.8]:
		unload()
		await ticks(120)
		await load_again(12.0 + off)
		await ticks(180)
		check("right height on ground %+.1f m" % off, not car.freeze and absf(car.global_position.y - at.origin.y - off) < 0.06, "height %.2f, wanted %.2f" % [car.global_position.y, at.origin.y + off])
		unload()
		await ticks(30)
		await load_again(12.0)
		await ticks(180)

	# 2b. left on its roof or its side, on the level, on a slope and on a deck that loads after the ground under it
	for w: Array in [["on its roof", 180.0, 0.0, false], ["on its side", 90.0, 0.0, false], ["on its wheels on a slope", 0.0, 9.0, false],
			["on its roof on a slope", 180.0, 9.0, false], ["on its side on a slope", 90.0, 9.0, false],
			["on its wheels on a deck", 0.0, 0.0, true], ["on its roof on a deck", 180.0, 0.0, true], ["on its side on a deck", 90.0, 0.0, true]]:
		await away_and_back(w[0], w[1], w[2], w[3])

	# 2c. its middle over a hairline crack in a bridge deck (Rochester Bridge 17 m, M2 41 m up; 3 m: the ground is in reach)
	for w: Array in [[17.0, 0.0], [17.0, 90.0], [41.0, 35.0], [3.0, 90.0]]:
		await over_a_crack(w[0], deg_to_rad(w[1]))
	await let_go_in_the_air()

	# 3. taken somewhere else while it is held: it is free there
	unload()
	await ticks(60)
	ground = slab(12.0)
	game.tiles["0_0"] = {"state": "ready", "i": 0, "j": 0}
	car.place(Vector3(400, 12.6, 400), Vector3(0, 0, 1))
	await ticks(180)
	check("placed elsewhere while held", not car.freeze and absf(car.global_position.y - at.origin.y) < 0.05, "at %.2f" % car.global_position.y)

	# 4. at the wheel nothing is held (main.gd _check_stream_edge looks after a moving car)
	game.car_entry.state = Entry.DRIVE
	game.tiles["0_0"].state = "loading"
	await ticks(30)
	check("not held with the driver in", not car.freeze)
	game.tiles["0_0"].state = "ready"
	holding = false

	# 5. downforce: as it was at any speed a car here drives, and no runaway fall
	var top := 0.0
	for s in CarModel.STYLES:
		top = maxf(top, float((load("res://scripts/vehicle_spec.gd").for_style(s)).top_speed))
	var cap := float(car.get("DOWNFORCE_MAX")) if car.get("DOWNFORCE_MAX") != null else INF
	check("downforce unchanged up to the fastest car's top speed and a tenth more", cap >= pow(top * 1.1, 2.0), "top %.0f m/s, cap from %.0f m/s" % [top, sqrt(cap)])
	ground.free()
	ground = null
	car.place(Vector3(500, 9000, 500), Vector3(0, 0, 1))
	var v := 0.0
	for i in 60 * 60:
		await physics_frame
		v = maxf(v, car.linear_velocity.length()) if car.linear_velocity.is_finite() else INF
	check("a falling car stops gaining speed", v < 300.0, "at most %.0f m/s in 60 s" % v)

	game.car_entry.free()
	game.free()
	print("TEST parked_car %s (%d failed of %d checks)" % ["PASS" if fails == 0 else "FAIL", fails, count])
	quit(1 if fails else 0)
