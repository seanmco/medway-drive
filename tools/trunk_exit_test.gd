extends SceneTree
## Nobody is put into a tree: getting out of a car and off a boat beside a trunk, and "back on the path" (scripts/unstick.gd).
## Tree trunks are on a layer of their own (Layers.TRUNKS), which every check for a free place to stand has to name.
##   godot --headless --path . --fixed-fps 60 --script res://tools/trunk_exit_test.gd
## Loads the place by the tunnel's west end. A line "TEST trunk_exit PASS" or FAIL; exit code 1 when something fails.

const GAME := "extends \"res://scripts/main.gd\"\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\n"
const Layers = preload("res://scripts/layers.gd")
const Greenery = preload("res://scripts/greenery.gd")
const Boat = preload("res://scripts/boat.gd")
const TREES := 8
const OUT := 3               # of them, the player really gets out of the car
const BODY := 0.28           # half the player's width

var g: Node3D
var checks := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok: failed += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var s := GDScript.new()
	s.source_code = GAME
	s.reload()
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	g.set_script(s)
	root.add_child(g)
	for i in 5: await process_frame
	g.autotest = true
	g.traffic.max_cars = 0
	g.wanted.enabled = false
	g._police_on(false)
	g._street_events_off()
	g.menu.visible = false
	g.playing = true
	await g._spawn_at(Vector2(-798, -1239))
	await g._await_models()
	for i in 20: await physics_frame
	var trees := _trees()
	_check(trees.size() == TREES, "%d trees with a solid trunk near the road" % trees.size())
	var beside := 0
	for at: Vector3 in trees:
		_check(g.car_entry._room(at + Vector3(0.1, 0.2, 0), [g.car.get_rid(), g.player.get_rid()]).is_empty(), "no place to get out inside the trunk at %s" % at)
		_check(g.unstick._stand(at + Vector3(0.1, 0.2, 0), [], [], []) == Vector3.INF, "nor is it a way back on the path")
		for o in [Vector3(1.5, 0.2, 0), Vector3(-1.5, 0.2, 0), Vector3(0, 0.2, 1.5), Vector3(0, 0.2, -1.5)]:
			if g.unstick._stand(at + o, [], [], []) != Vector3.INF: beside += 1
	_check(beside >= trees.size() * 2, "%d of %d places 1.5 m beside the trunks are free" % [beside, trees.size() * 4])
	for at: Vector3 in trees.slice(0, OUT): await _out_of_car(at)
	await _off_boat()
	print("TEST trunk_exit %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(mini(failed, 1))


## Trees whose trunk is there and solid.
func _trees() -> Array:
	var out := []
	var space := g.get_world_3d().direct_space_state
	for n in g.find_children("Plants", "", true, false):
		if not n is PlantField: continue
		for cell: Array in n._cells.values():
			for j in cell[0].size():
				var at: Vector3 = cell[1][j]
				if out.size() >= TREES or at.distance_to(g.car.global_position) > 500.0: continue
				var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(4, 1, 0), at + Vector3(0, 1, 0), Layers.TRUNKS | Layers.SOLID))
				if h.is_empty() or not (h.collider.collision_layer & Layers.TRUNKS) or h.position.distance_to(at + Vector3(0, 1, 0)) > 0.8: continue
				out.append(at)
	return out


## The car stands with the driver's side at the tree, and the player gets out as in the game.
func _out_of_car(at: Vector3) -> void:
	var e = g.car_entry
	var door: Vector3 = e.stand_local(g.car.style, -1.0)
	e.start_on_foot(g.car.global_position + Vector3(3, 1, 0), 0.0)
	g.car.freeze = true
	g.car.global_transform = Transform3D(Basis(), at - Vector3(door.x, -0.45, door.z))
	for i in 5: await physics_frame
	e.state = e.DRIVE
	e._begin_exit()
	for i in 600:
		await physics_frame
		if e.state == e.FOOT: break
	var p: Vector3 = g.player.global_position
	var far := Vector2(p.x - at.x, p.z - at.z).length()
	_check(e.state == e.FOOT and far > BODY + 0.12, "out of the car with its door at the trunk %s: the player stands %.2f m from its middle" % [at, far])
	var was := p
	g.player.auto_move = Vector3(p.x - at.x, 0, p.z - at.z).normalized()
	for i in 60: await physics_frame
	g.player.auto_move = Vector3.ZERO
	p = g.player.global_position
	_check(Vector2(p.x - was.x, p.z - was.z).length() > 0.5, "and can walk away (%.2f m in a second)" % Vector2(p.x - was.x, p.z - was.z).length())
	g.car.freeze = false


## A boat at a quay, with a tree where the driver would step off.
func _off_boat() -> void:
	Boat.water_override = func(_x, _z): return true
	Boat.bed_override = func(_x, _z): return -20.0
	var y: float = Boat.surface_y() + 0.3
	for kind in ["launch", "rib"]:
		var b: RigidBody3D = Boat.spawn(g, kind, Vector3(30000, 0, 30000), 0.0)      # far from everything
		b.freeze = true
		var quay := BoxShape3D.new()
		quay.size = Vector3(200, 1, 200)
		var q := _solid(Layers.WORLD, quay, Vector3(30000, y - 0.5, 30000))
		for i in 2: await physics_frame
		var free: Array = b.exit_spot()
		_check(not free.is_empty(), "%s: a place to step off" % kind)
		if not free.is_empty():
			var f := PackedVector3Array()
			Greenery.post(f, Vector3.ZERO, 10.0)
			var sh := ConcavePolygonShape3D.new()
			sh.backface_collision = true
			sh.set_faces(f)
			var t := _solid(Layers.TRUNKS, sh, Vector3(free[0].x, y, free[0].z))
			for i in 2: await physics_frame
			var now: Array = b.exit_spot()
			_check(now.is_empty() or Vector2(now[0].x - free[0].x, now[0].z - free[0].z).length() > BODY + 0.12, "%s: with a trunk there, off at another place %s" % [kind, now])
			t.queue_free()
		b.queue_free()
		q.queue_free()
		for i in 2: await physics_frame


func _solid(layer: int, shape: Shape3D, at: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	c.shape = shape
	b.add_child(c)
	g.add_child(b)
	b.global_position = at
	return b
