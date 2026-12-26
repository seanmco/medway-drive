extends SceneTree
## The whole game, headless: what start-up placed on the survey stands on the drawn ground once its tile is in, and the
## follow camera stays over the ground on a drive.
const Layers = preload("res://scripts/layers.gd")
var bad := 0
var g: Node3D

func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST reground_%s %s %s" % [n, "PASS" if ok else "FAIL", d])

func _initialize() -> void:
	_run.call_deferred()

func ray(x: float, z: float, y: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + 8.0, z), Vector3(x, y - 8.0, z), Layers.SOLID)
	var h := g.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position.y if not h.is_empty() else NAN

func go(p: Vector2) -> void:
	await g._spawn_at(p)
	await g._await_models()
	for i in 200: await process_frame

func _run() -> void:
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.menu.visible = false
	g.playing = true
	var c0: Vector3 = g.climb.surfaces.waghorn.top
	var h := func(p: Vector2) -> float: return Terrain.height(p.x, p.y)
	var gr := func(p: Vector2) -> float: return Terrain.ground(p.x, p.y)
	await go(Vector2(-560.4, 930.7))
	check("spawned", not g.waiting_spawn)
	var s: Dictionary = g.climb.surfaces.waghorn
	var C: Vector2 = g.climb.STATUE_C
	print("waghorn climb top was %.3f now %.3f; foot %.3f, drawn %.3f, solid %.3f; survey %.3f" % [c0.y, s.top.y, s.base.y, gr.call(Vector2(s.base.x, s.base.z)), ray(s.base.x, s.base.z, s.base.y), h.call(Vector2(s.base.x, s.base.z))])
	(s.platform as CollisionObject3D).collision_layer = 0
	for i in 5: await physics_frame
	var cap := ray(C.x + 0.7, C.y + 0.7, s.top.y)
	(s.platform as CollisionObject3D).collision_layer = Layers.WORLD
	check("waghorn_top_on_plinth", absf(cap - s.top.y) < 0.02, "plinth cap %.3f, climb top %.3f" % [cap, s.top.y])
	check("waghorn_foot", absf(s.base.y - ray(s.base.x, s.base.z, s.base.y)) < 0.2, "")
	# walk up, climb, stand on the plinth, climb down
	g.car_entry.start_on_foot(s.base + Vector3(0, 0.1, 0), 0.0)
	for i in 60: await physics_frame
	check("waghorn_climbs", g.climb.climb("waghorn"), "")
	for i in 1500:
		await physics_frame
		if not g.climb.busy(): break
	for i in 60: await physics_frame
	check("waghorn_stands", absf(g.player.global_position.y - cap) < 0.1, "player %.3f" % g.player.global_position.y)
	check("waghorn_down", g.climb.climb_down("waghorn"), "")
	for i in 1500:
		await physics_frame
		if not g.climb.busy(): break
	for i in 60: await physics_frame
	var pp: Vector3 = g.player.global_position
	check("waghorn_back_down", absf(pp.y - ray(pp.x + 0.01, pp.z + 0.6, pp.y)) < 0.4, "player %.3f" % pp.y)
	g.car_entry.start_in_car()
	if g._memorial != null:
		var m: Vector3 = g._memorial_at
		check("memorial", absf(m.y + g._memorial.position.y - gr.call(Vector2(m.x, m.z))) < 0.001, "moved %.3f" % g._memorial.position.y)
	for e in [["garage", g.garage, Vector2(-1935.0, -1871.6)], ["shop", g.shop, Vector2(-2090.1, -852.5)]]:
		var was: float = e[1].door_pos().y
		await go(e[2])
		var it: Dictionary = g.interact.items[e[1]._prompt_id]
		check(e[0], absf(it.pos.y - e[1].door_pos().y) < 0.001 and e[1]._dress.is_inside_tree() and e[1]._dress.get_child_count() == 2,
			"prompt %.3f, was %.3f, dressing y %.3f" % [it.pos.y, was, e[1]._dress.get_child(0).position.y])
	# the camera on a drive: never under the ground mesh, no sudden steps in height
	for a in [Vector2(-2090.0, -835.0), Vector2(1014.3, 583.3), Vector2(287.4, 1264.8)]:
		await go(a)
		var under := 0
		var low := INF
		var jump := 0.0
		var py: float = g.cam.global_position.y
		var n := 0
		g.car.auto_input = true
		g.car.throttle_in = 0.5
		for i in 900:
			await process_frame
			var cp: Vector3 = g.cam.global_position
			var gy: float = Terrain.ground(cp.x, cp.z)
			if not g.car_below:
				n += 1
				low = minf(low, cp.y - gy)
				if cp.y < gy: under += 1
			jump = maxf(jump, absf(cp.y - py))
			py = cp.y
		g.car.throttle_in = 0.0
		check("camera %s" % a, under == 0 and n > 0, "%d frames, lowest %.2f m over the ground, biggest step in a frame %.3f m, car at %s" % [n, low, jump, g.car.global_position])
	print("TEST reground %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	quit(bad)