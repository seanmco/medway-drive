extends SceneTree
## Street lamps (scripts/street_lamps.gd) and rain (scripts/rain.gd): the lamps stand where the tile's rule puts them, no old
## column is left, a post that would stand in a tree or a hedge has moved along its kerb and its light with it, nothing of a tile stays behind; fuel stations are dry under their roofs and have lights of their own; without rain nothing of it exists, and after rain everything is as before.
## Run: godot --headless --path . --script res://tools/rain_lamps_test.gd

var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(what: String, ok: bool) -> void:
	bad += 0 if ok else 1
	print("TEST rain_lamps %s %s" % [what, "PASS" if ok else "FAIL"])


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var g: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await _frames(5)
	g.autotest = true
	g.daynight.frozen = true
	g.menu.visible = false
	g.playing = true
	await g._spawn_at(Vector2(2136, 480))
	var lamps: Node = g.daynight.lamps
	var Lamps: GDScript = lamps.get_script()

	# a made-up tile: one column of the rule, a wall beside it, and a lantern drawn by a hand-made street
	var lens := TileBuilder.lin("#d8d8d0")
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var box := func(at: Vector3, size: Vector3, col: Color) -> void:
		var m := BoxMesh.new()
		m.size = size
		var a := m.surface_get_arrays(0)
		for i in a[Mesh.ARRAY_INDEX]:
			v.append(a[Mesh.ARRAY_VERTEX][i] + at)
			n.append(a[Mesh.ARRAY_NORMAL][i])
			c.append(col)
	box.call(Vector3(3, 1, 0), Vector3(1, 2, 1), Color.RED)
	box.call(Vector3(0, 4, 0), Vector3(0.16, 8, 0.16), Color.GRAY)
	box.call(Vector3(0.65, 7.95, 0), Vector3(1.3, 0.1, 0.1), Color.GRAY)
	box.call(Vector3(1.3, 7.88, 0), Vector3(0.5, 0.1, 0.2), lens)
	box.call(Vector3(-3, 1, 0), Vector3(1, 2, 1), Color.BLUE)
	var g0 := Terrain.height(40.0, 0.0)
	var res := {"heads": [[Vector3(1.3, 7.88, 0), Vector2(1, 0), 0.5, 0.2], [Vector3(40, g0 + 3.0, 0), Vector2(1, 0), 0.3, 0.3]], "detail": [v, n, c], "grid": {}, "segs": PackedFloat32Array(), "roads": []}
	var list: Array = Lamps.of_tile(res, [])
	_check("one post and one lantern", list.size() == 2 and list[0].size() == 4 and list[1].size() == 5)
	_check("the post stands where the old one stood", list[0][0].distance_to(Vector3.ZERO) < 0.05 and is_equal_approx(list[0][3], 8.0))
	_check("the old column is gone, the rest is there", res.detail[0].size() == 72 and res.detail[1].size() == 72 and res.detail[2].count(Color.RED) == 36 and res.detail[2].count(Color.BLUE) == 36)
	_check("only the lantern keeps its glow plate", res.plates.size() == 1 and is_equal_approx(res.plates[0][0].x, 40.0))

	# the same column beside a road that runs along z, with a tree or a garden hedge in its place
	var with := func(trees: PackedFloat32Array, hedge: bool, wall := false) -> Array:
		var s := TileBuilder.Solid.new()
		s.v = v.duplicate()
		s.n = n.duplicate()
		s.c = c.duplicate()
		if hedge: s.block(Vector2(-0.1, 0.4), Vector2(0, 1), -0.2, 2.02, 1.25, 0.75, TileBuilder.lin(TileBuilder.GARDEN_STYLES[0][0]))
		if wall: s.block(Vector2(-0.1, 0.0), Vector2(0, 1), 0.0, 30.0, 2.0, 0.24, Color.RED)
		var t := {"heads": [[Vector3(1.3, 7.88, 0), Vector2(0, 1), 0.5, 0.2]], "detail": [s.v, s.n, s.c], "trees": trees, "walls": [PackedVector3Array()], "grid": {}, "roads": [["A Road", "", "residential", 6.0, 0, 2, false]],
			"segs": PackedFloat32Array([3.55, -60, 3.55, 60, 0, 5, 11])}
		for z in range(-2, 2): t.grid[Vector2i(0, z)] = [0]
		return [Lamps.of_tile(t, []), t]
	var clear: Array = with.call(PackedFloat32Array([0, 0.7, 0.5, 0, 9.0]), false)
	_check("a post 0.7 m from a tree stays", clear[0][0][0].distance_to(Vector3.ZERO) < 0.001 and clear[1].heads[0][0] == Vector3(1.3, 7.88, 0))
	var tree: Array = with.call(PackedFloat32Array([0, 0.3, 0.5, 0, 9.0]), false)
	var foot: Vector3 = tree[0][0][0]
	_check("a post in a tree moves along the kerb to the nearest spot %s" % foot, absf(foot.x) < 0.01 and foot.z < -0.69 and foot.z > -0.96 and is_equal_approx(foot.y, foot.z * 6.0 / 120.0))
	_check("... its light goes with it", tree[1].heads[0][0].is_equal_approx(Vector3(1.3, 7.88, 0) + foot) and tree[0][0][1].is_equal_approx(Vector2(1.3, 0)) and lamps.make(tree[0]).lamps[0][0].distance_to(foot + Vector3(1.0, 7.88, 0)) < 0.05)
	_check("... and the old column is gone", tree[1].detail[0].size() == 72)
	foot = with.call(PackedFloat32Array(), true)[0][0][0]
	_check("a post in a garden hedge moves out of it %s" % foot, absf(foot.x) < 0.01 and foot.z < -0.6 and foot.z > -1.3)
	foot = with.call(PackedFloat32Array([0, 0.3, 0.5, 0, 9.0]), false, true)[0][0][0]
	_check("without a free spot it stays", foot.distance_to(Vector3.ZERO) < 0.001)

	# the real tiles
	var ready_n := 0
	var left := 0
	for t in g.tiles.values():
		if t.get("state", "") != "ready": continue
		ready_n += 1
		for mi in (t.node as Node).get_children():
			if not (mi is MeshInstance3D) or mi.mesh == null: continue
			for s in mi.mesh.get_surface_count():
				var col = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_COLOR]
				if col is PackedColorArray:
					for x in col:
						if absf(x.r - lens.r) < 0.004 and absf(x.g - lens.g) < 0.004 and absf(x.b - lens.b) < 0.004: left += 1
	print("TEST rain_lamps old lens corners left: %d" % left)
	_check("every ready tile has its lamps", ready_n > 0 and lamps._tiles.size() == ready_n and lamps.count() > 100)
	_check("no old columns in the tiles", left == 0)
	g.daynight.set_hour(13.0)
	await _frames(5)
	_check("dark by day", lamps._lights.all(func(l): return not l.visible) and lamps._round.all(func(l): return not l.visible))
	g.daynight.set_hour(22.0)
	await _frames(5)
	_check("lit at night", lamps._lights.any(func(l): return l.visible) or lamps._round.any(func(l): return l.visible))

	# rain
	var rain: Node = g.rain
	_check("without rain nothing of it exists", not rain.on and rain.get_child_count() == 0 and rain.mirror == null)
	var fog := Vector2(g.env.fog_depth_begin, g.env.fog_depth_end)
	var ssr: bool = g.env.ssr_enabled
	var spec: float = g.daynight.moon.light_specular
	rain.now(1.0)
	await _frames(60)
	_check("rain copies the tiles near by", rain.on and rain.fall.visible and not rain._tiles.is_empty() and rain.mirror.sharp.get_child_count() > 10)
	_check("less far to see", g.env.fog_depth_end < fog.y)
	_check("drops only outside the car", rain.fall._d.material_override.get_shader_parameter("car_size").x > 0.5)
	await g._spawn_at(Vector2(-1850, -30))
	await _frames(60)
	var stale := func(d: Dictionary) -> bool: return d.keys().any(func(k): return not is_instance_valid(k) or not k.is_inside_tree())
	_check("another town: no lamp left behind", not stale.call(lamps._tiles) and not lamps._tiles.is_empty())
	_check("another town: no copy left behind", not stale.call(rain._tiles) and not rain._tiles.is_empty())
	# a fuel station
	await g._spawn_at(Vector2(-2237, -466))
	await g._await_models()
	await _frames(90)
	var st: Node = g.find_child("Fuel_strood_high_street", true, false)
	_check("the station stands", st != null)
	if st != null:
		var in_world := func(where: Node, part: String) -> bool:
			return where.get_children().any(func(q): return q is MeshInstance3D and q.mesh == (st.get_node(part) as MeshInstance3D).mesh)
		_check("no rain through its roof", in_world.call(rain.cover.vp, "Far"))
		_check("the wet road mirrors it once", in_world.call(rain.mirror.sharp, "Mid") and not in_world.call(rain.mirror.sharp, "Near"))
		var floor_: MeshInstance3D = g.find_child("Forecourt_strood_high_street", true, false).get_node("Floor")
		_check("its forecourt is not in the mirror nor a roof", not (rain.mirror.sharp.get_children() + rain.cover.vp.get_children()).any(func(q): return q is MeshInstance3D and q.mesh == floor_.mesh))
	var mine: Array = Lamps.of_tile({"heads": [], "detail": [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]}, FuelStations.lamp_heads("-3_-1"), "-3_-1")
	_check("its lights are no street lanterns", mine.size() == FuelStations.lamp_heads("-3_-1").size() and mine.all(func(e): return e[2] != "lantern" and e.size() == 5 and e[3] > 1.9 and e[3] < 9.1))
	for f in ["terrain", "terrain_whole"]:
		_check("lamp light on the ground: " + f, "terrain_body.gdshaderinc" in (load("res://shaders/%s.gdshader" % f) as Shader).code)
	_check("... is in the part both read", "lamp_ground(wpos)" in (load("res://shaders/terrain_body.gdshaderinc") as ShaderInclude).code)
	rain.now(0.0)
	await _frames(5)
	_check("dry again, all taken away", not rain.on and rain.get_children().all(func(c): return c == rain.get("sound")) and rain._tiles.is_empty())
	_check("dry again, haze and reflections as before", Vector2(g.env.fog_depth_begin, g.env.fog_depth_end).is_equal_approx(fog) and g.env.ssr_enabled == ssr and is_equal_approx(g.daynight.moon.light_specular, spec))
	print("TEST rain_lamps %s" % ("PASS" if bad == 0 else "FAIL %d" % bad))
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad > 0 else 0)
