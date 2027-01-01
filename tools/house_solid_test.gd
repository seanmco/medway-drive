extends SceneTree
## Headless test of what 2.8 mended on the house types (scripts/house_swap.gd, house_types.gd), on real tiles built by TileBuilder:
## a walker's body cannot get into a bay window or closed porch and still reaches the front doors; paths and drives lie on the ground and meet
## the pavement; the small windows of end walls are not behind bricks; the porch leaves the garage door free.
## Run: godot --headless --path . --script res://tools/house_solid_test.gd [-- 3_1 0_1 ...]

const HouseSwap = preload("res://scripts/house_swap.gd")
const HouseKit = preload("res://scripts/house_kit.gd")
const Layers = preload("res://scripts/layers.gd")
const R := 0.3                 # the walker: a capsule
var bad := 0


func _initialize() -> void: _run.call_deferred()


func ok(what: String, good: bool, more := "") -> void:
	print("TEST house_solid %s: %s %s" % [what, "PASS" if good else "FAIL", more])
	if not good: bad += 1


func _run() -> void:
	var keys: Array = Array(OS.get_cmdline_user_args())
	if keys.is_empty(): keys = ["0_1", "2_1", "3_1", "3_4"]
	Terrain.setup()
	HouseKit.warm()
	HouseSwap.warm()
	HouseSwap.only = []
	_windows()
	for key: String in keys: await _tile(key)
	print("TEST house_solid overall: %s" % ("PASS" if bad == 0 else "FAIL (%d)" % bad))
	quit(0 if bad == 0 else 1)


## Glass in the end walls of types 1 and 2: outside the plain side at x 2.40, inside the bricks round it at 2.50.
func _windows() -> void:
	for part in ["end", "end_m", "s_end", "s_end_m"]:
		var me: Mesh = HouseTypes._m[part]
		var lo := INF
		var hi := 0.0
		for s in me.get_surface_count():
			var a := me.surface_get_arrays(s)
			var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
			for i in u.size():
				if int(u[i].x + 0.5) != 22: continue
				lo = minf(lo, absf(a[Mesh.ARRAY_VERTEX][i].x))
				hi = maxf(hi, absf(a[Mesh.ARRAY_VERTEX][i].x))
		ok("%s: its glass is before the plain side" % part, lo > 2.402 and hi < 2.5, "%.3f to %.3f" % [lo, hi])


## How far a walker gets from `from` along `way`, 0 to 1; -1 when it stands in something already.
func _walk(space: PhysicsDirectSpaceState3D, shape: Shape3D, from: Vector3, way: Vector3) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis(), from)
	q.collision_mask = Layers.WORLD
	if not space.intersect_shape(q, 1).is_empty(): return -1.0
	q.motion = way
	return space.cast_motion(q)[0]


func _tile(key: String) -> void:
	var feats: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
	var res := TileBuilder.build(feats, key)
	var before := (res.col as PackedVector3Array).size()
	HouseSwap.apply(res, feats, key)
	var p: Dictionary = res.get("types", {})
	ok("%s has houses" % key, not p.is_empty())
	if p.is_empty(): return
	# all that is solid, as main.gd _prebuild() makes it
	var t0 := Time.get_ticks_usec()
	var own: PackedVector3Array = (res.col as PackedVector3Array).slice(before)
	var only := ConcavePolygonShape3D.new()
	if not own.is_empty(): only.set_faces(own)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var faces: PackedVector3Array = (res.walls[0] as PackedVector3Array).duplicate()
	faces.append_array(res.roofs[0])
	faces.append_array((res.houses as Dictionary).get("col", PackedVector3Array()))
	faces.append_array(own)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	body.add_child(cs)
	root.add_child(body)
	await physics_frame
	await physics_frame
	var space := root.world_3d.direct_space_state
	var man := CapsuleShape3D.new()
	man.radius = R
	man.height = 1.3
	var asked := 0
	var inside := 0
	var other := 0
	var doors := 0
	var shut := 0
	var paving := 0
	Terrain._mutex.lock()
	var d = Terrain._drawn.get(Vector2i(int(key.get_slice("_", 0)), int(key.get_slice("_", 1))))
	Terrain._mutex.unlock()
	for e: Dictionary in p.houses:
		var t: Transform3D = e.at
		var n := t.basis.z.normalized()
		for q: Array in HouseTypes.pieces(e)[0]:
			var part: String = q[0]
			var b := part.trim_suffix("_m")
			if q[2] != 0: continue
			if b.begins_with("bay_") or b.begins_with("d_bay_") or b in ["c_door_3", "e_door_2"]:
				# straight at its front, from 1.5 m before it
				var lo := Vector3(INF, INF, INF)
				var hi := -lo
				for v in (HouseTypes._m[part] as Mesh).get_faces():
					if v.z < 0.3 or v.y < 0.3 or v.y > 2.0: continue
					lo = lo.min(v)
					hi = hi.max(v)
				var front: Vector3 = q[1] * Vector3((lo.x + hi.x) * 0.5, 0.0, hi.z)
				front.y = t.origin.y + 1.2
				var far := _walk(space, man, front + n * 1.5, -n * 1.5)
				if far < 0.0: other += 1
				else:
					asked += 1
					if far * 1.5 > 1.5 - R + 0.12: inside += 1
				if d != null and HouseSwap._paved(d, Vector2(front.x, front.z) + Vector2(n.x, n.z) * -0.05): paving += 1
			elif b.contains("door_") and b != "e_door_2":
				# the door itself is still reached: its middle, up to the wall line
				var x: float = {1: 1.65, 2: 1.65, 3: 2.10, 4: 1.76, 5: 0.14}[e.type] * (-1.0 if part.ends_with("_m") else 1.0)
				var at := t * Vector3(x, 0.0, 0.0) + Vector3(0, 1.3, 0)
				var far := _walk(space, man, at + n * 2.0, -n * 2.0)
				if far < 0.0: other += 1
				else:
					doors += 1
					# (the wall of the map may stand up to 1.3 m before the model's: asked with the walls alone in _split())
					if far * 2.0 < 2.0 - R - 0.75: shut += 1
	ok("%s nobody walks into a bay or porch" % key, asked > 10 and inside == 0, "%d of %d got in, %d not asked" % [inside, asked, other])
	ok("%s the doors are reached" % key, shut * 50 <= doors, "%d of %d shut" % [shut, doors])
	ok("%s bays and porches off the paving" % key, paving * 50 <= asked, "%d of %d" % [paving, asked])
	ok("%s few solid parts" % key, own.size() / 3 < p.houses.size() * 20, "%d triangles for %d houses, %.1f ms for their shape; house types in all %.0f ms" % [own.size() / 3, p.houses.size(), ms, p.ms])
	body.queue_free()
	_paths(key, p, d)
	_garages(key, p)


func _paths(key: String, p: Dictionary, d) -> void:
	var paths := 0
	var under := 0
	var short := 0
	var step := 0
	for e: Dictionary in p.houses:
		var x := HouseTypes.path_span(e)
		if x == Vector2.ZERO: continue
		paths += 1
		var way := []
		for q: Array in HouseTypes.pieces(e)[0]:
			if q[2] == 0 and ((q[0] as String).contains("gslab_") or (q[0] as String).contains("gpath_")): way.append(q[1])
		var asked := 0
		var over := 0
		var end := Vector2.ZERO
		for t: Transform3D in way:
			for u: float in [0.1, 0.5, 0.9]:
				var a: float = lerpf(x.x, x.y, u) / (e.at as Transform3D).basis.x.length()
				for w: float in [0.05, 0.3, 0.55, 0.8, 0.95]:
					var q := t * Vector3(a, 0.045, w)
					if (q - e.at.origin).dot(e.at.basis.z.normalized()) < 0.2: continue
					asked += 1
					if HouseSwap._lie(d, Vector2(q.x, q.z)) > q.y + 0.005: over += 1
		if over * 20 > asked: under += 1
		var last: Transform3D = way[-1]
		var m := last * Vector3((x.x + x.y) * 0.5 / (e.at as Transform3D).basis.x.length(), 0.045, 1.0)
		end = Vector2(m.x, m.z)
		if not HouseSwap._paved(d, end + (e.n as Vector2) * 0.1): short += 1
		if absf(m.y - HouseSwap._lie(d, end + (e.n as Vector2) * 0.1)) > 0.12: step += 1
	if paths == 0: return
	ok("%s no grass over paths" % key, under * 50 <= paths, "%d of %d" % [under, paths])
	ok("%s paths reach the pavement" % key, short * 100 <= paths * 15, "%d of %d end before it" % [short, paths])
	ok("%s no step at their ends" % key, step * 100 <= paths * 5, "%d of %d" % [step, paths])


## The solid outline of a porch keeps 25 cm from a garage door beside it (at x 1.02, or -1.02 mirrored).
func _garages(key: String, p: Dictionary) -> void:
	var met := 0
	var near := 0
	for e: Dictionary in p.houses:
		if e.type != 5: continue
		var ps: Array = HouseTypes.pieces(e)[0].filter(func(q): return q[2] == 0)
		if not ps.any(func(q): return (q[0] as String).begins_with("e_garage")): continue
		for q: Array in ps:
			if not (q[0] as String).begins_with("e_door_2"): continue
			met += 1
			var side := -1.0 if (q[0] as String).ends_with("_m") else 1.0
			var t: Transform3D = (e.at as Transform3D).affine_inverse() * q[1]
			if (t * Vector3(0.88 * side, 0, 0)).x * side > 1.02 - 0.25: near += 1
	if met > 0: ok("%s porches beside garage doors" % key, near == 0, "%d of %d too near" % [near, met])
