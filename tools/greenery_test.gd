extends SceneTree
## The trees of the plant kit in the running game (scripts/greenery.gd): every tree of the map stands as a plant of about its
## height, on its ground; solid trunks keep clear of every road and stop a car; the graphics preset and the player's tree
## distance reach those that stand; tiles that go take their plants with them.
##   godot --headless --path . --script res://tools/greenery_test.gd
## Prints "TEST greenery PASS" or FAIL, exit code 1 on a failure.
const GAME := "extends \"res://scripts/main.gd\"\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\n"
const Greenery = preload("res://scripts/greenery.gd")
const PS = preload("res://scripts/play_settings.gd")
const Layers = preload("res://scripts/layers.gd")
var g: Node3D
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	print("TEST greenery %s %s" % ["PASS" if yes else "FAIL", what])
	if not yes: bad += 1


func frames(n: int) -> void:
	for i in n: await process_frame


func fields() -> Array:
	var out := []
	for key in g.tiles:
		if key == "global": continue        # the map's own ways for everywhere: it always stays
		var node = g.tiles[key].get("node")
		if node != null and is_instance_valid(node) and node.has_node("Plants"): out.append(node.get_node("Plants"))
	return out


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	# the lists alone, for a few tiles of town, wood and field
	Terrain.setup()
	PlantKit.warm()
	for key: String in ["1_0", "-1_-3", "3_3", "-3_1"]:
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
		var res: Dictionary = TileBuilder.build(data, key)
		var t0 := Time.get_ticks_usec()
		var f: Node3D = Greenery.trees(res)
		var us := Time.get_ticks_usec() - t0
		var n := 0
		for c in f.get_children(): n += (c as MultiMeshInstance3D).multimesh.instance_count
		var far := 0.0
		for cell: Array in f._cells.values():
			for j in cell[0].size():
				var kind: int = cell[0][j]
				var tall: float = cell[2][j][5] * (PlantKit.TALL[kind / 3][kind % 3] if kind < 18 else PlantKit.BUSH_TALL[kind - 18])
				var best := INF
				var at: Vector3 = cell[1][j]
				for i in range(0, res.trees.size() - 4, 5):
					if absf(res.trees[i] - at.x) < 0.02 and absf(res.trees[i + 1] - at.z) < 0.02:
						best = minf(best, absf(Greenery._height(res.trees, i) - tall) + absf(res.trees[i + 3] - 0.12 - at.y))
				far = maxf(far, best)
		ok(n == res.trees.size() / 5 and far < 0.05, "tile %s: %d plants for %d trees, height and ground within %.2f m, made in %.0f ms" % [key, n, res.trees.size() / 5, far, us / 1000.0])
		var posts: PackedVector3Array = Greenery.trunks(res)
		var near := INF
		for i in range(0, posts.size(), 24):
			var q := (posts[i] + posts[i + 12]) * 0.5
			for o in range(0, res.segs.size(), TileBuilder.SEG):
				var p := Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.z), Vector2(res.segs[o], res.segs[o + 1]), Vector2(res.segs[o + 2], res.segs[o + 3]))
				near = minf(near, p.distance_to(Vector2(q.x, q.z)) - float(res.roads[int(res.segs[o + 4])][3]) * 0.5)
		ok(near > 0.9, "tile %s: %d solid trunks, the nearest %.1f m from the edge of a road" % [key, posts.size() / 24, near])
		f.free()
		var before: int = res.detail[0].size()
		t0 = Time.get_ticks_usec()
		var list: Array = Greenery.garden_hedges(res)
		us = Time.get_ticks_usec() - t0
		var m := 0.0
		for h: Dictionary in list:
			for i in h.line.size() - 1: m += h.line[i].distance_to(h.line[i + 1])
		var left := 0
		for i in range(0, res.detail[2].size(), 3): left += int(Greenery.is_hedge(res.detail[2][i]))
		ok(left == 0 and before - res.detail[0].size() == roundi(m / 2.0) * 36 or absf((before - res.detail[0].size()) / 18.0 - m) < m * 0.03, "tile %s: %.0f m of garden hedges in %d lines in place of %d corners, %d left, found in %.0f ms" % [key, m, list.size(), before - res.detail[0].size(), left, us / 1000.0])
	# in the game
	var s := GDScript.new()
	s.source_code = GAME
	s.reload()
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	g.set_script(s)
	root.add_child(g)
	await frames(5)
	g.autotest = true
	g.quality = 2
	g._apply_quality()
	g.traffic.max_cars = 0
	g.wanted.enabled = false
	g._police_on(false)
	g._street_events_off()
	g.menu.visible = false
	g.playing = true
	await g._spawn_at(Vector2(-2250, 3113))
	await g._await_models()
	await frames(60)
	var fs := fields()
	ok(fs.size() > 0 and PlantKit.preset == 2, "%d tiles with plants stand" % fs.size())
	# the shadow bodies of hedges are never seen themselves, also not those that came with a landmark set (tunnel west)
	await g._spawn_at(Vector2(-798, -1239))
	await g._await_models()
	await frames(30)
	var beds := 0
	var seen := 0
	for n: Node in g.find_children("*_shade", "MultiMeshInstance3D", true, false):
		if not n.get_parent() is PlantBed: continue
		beds += 1
		if n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: seen += 1
	ok(beds > 0 and seen == 0, "%d shadow bodies of hedges, %d of them to be seen" % [beds, seen])
	fs = fields()
	var p: Node3D = fs[0]
	var was: float = p._reach[1]
	PS.put("trees", 0, g)
	await frames(3)
	ok(is_equal_approx(p._reach[1], PlantKit.RINGS[2][1] * 0.6), "tree distance nearer: middle models to %.0f m, before %.0f m" % [p._reach[1], was])
	PS.put("trees", 1, g)
	g.quality = 0
	g._apply_quality()
	await frames(3)
	ok(is_equal_approx(p._reach[1], PlantKit.RINGS[0][1]), "on Low: to %.0f m" % p._reach[1])
	g.quality = 2
	g._apply_quality()
	await frames(20)
	# a car runs into a trunk that nothing else stands before
	var hit := false
	var tried := 0
	var spots := []                     # taken first: tiles come and go while the car is moved about
	for f: Node3D in fields():
		for cell: Array in f._cells.values(): spots.append(cell)
	for once in 1:
		for cell: Array in spots:
			for j in cell[0].size():
				if hit or tried > 12 or cell[0][j] >= 18: continue
				var at: Vector3 = cell[1][j]
				if at.distance_to(g.car.global_position) > 700.0: continue
				var space := g.get_world_3d().direct_space_state
				var side := Vector3(9, 1.0, 0)
				var ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + side, at + Vector3(0, 1.0, 0), Layers.TRUNKS | Layers.SOLID))
				if ray.is_empty() or ray.position.distance_to(at + Vector3(0, 1.0, 0)) > 0.8: continue
				tried += 1
				g.car.place(at + Vector3(8, 0.9, 0), Vector3(-1, 0, 0))
				g.car.freeze = false
				for i in 90:
					if i < 50: g.car.linear_velocity = Vector3(-9, minf(g.car.linear_velocity.y, 0.0), 0)
					await physics_frame
				var gone: float = at.x - g.car.global_position.x
				if gone < 0.5: hit = true
	ok(hit, "a trunk stops the car (%d tried)" % tried)
	ok(Layers.SIGHT_MASK & Layers.TRUNKS == 0 and Layers.GROUND_MASK & Layers.TRUNKS == 0, "no sight line or ground probe meets a trunk")
	# streaming: far away and back, nothing stays behind
	await g._spawn_at(Vector2(12957, -7562))
	await g._await_models()
	await frames(120)
	var old := 0
	for i in fs.size():
		var f = fs[i]
		if is_instance_valid(f) and f.is_inside_tree(): old += 1
	ok(old == 0, "after 18 km none of the %d tiles' plants is left (%d)" % [fs.size(), old])
	print("TEST greenery %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad > 0 else 0)
