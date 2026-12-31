extends SceneTree
## Headless test of scripts/house_swap.gd, house_field.gd and house_types.gd on real tiles built by TileBuilder: places, gaps, roads, what stays, the change-over.
## No shader is compiled without a window: that is asked by the first picture (s280/next.sh), whose log must have no SHADER ERROR.
## Run: godot --headless --path . --script res://tools/house_types_test.gd [-- 3_1 0_1 ...]

const HouseSwap = preload("res://scripts/house_swap.gd")
const HouseKit = preload("res://scripts/house_kit.gd")
const HouseField = preload("res://scripts/house_field.gd")
var bad := 0
var wings_met := 0
var garden_met := 0
var pairs_met := 0


func _initialize() -> void: _run.call_deferred()


func ok(what: String, good: bool, more := "") -> void:
	print("TEST house_types %s: %s %s" % [what, "PASS" if good else "FAIL", more])
	if not good: bad += 1


func _run() -> void:
	var keys: Array = Array(OS.get_cmdline_user_args())
	if keys.is_empty(): keys = ["0_1", "2_1", "4_1", "3_3"]
	Terrain.setup()
	HouseKit.warm()
	HouseSwap.warm()
	HouseSwap.only = []
	ok("shaders: the lamps' light comes with the walls", FileAccess.get_file_as_string("res://shaders/surf_wall_roof.gdshaderinc").count("lamp_field.gdshaderinc") == 1 and not FileAccess.get_file_as_string("res://shaders/house_wall.gdshader").contains("lamp_field.gdshaderinc"))
	ok("far mesh from where main.gd has its own", FileAccess.get_file_as_string("res://scripts/main.gd").contains("const FAR_BEGIN := %.1f" % HouseSwap.FAR_FROM))
	ok("blocks far enough behind the models", HouseSwap.BLOCK_FROM - 177.0 > HouseField.MIDDLE[3] + HouseField.SLACK and HouseSwap.FAR_FROM - 740.0 > HouseField.MIDDLE[3] + HouseField.SLACK)
	ok("models", HouseTypes._m.size() > 200, "%d parts" % HouseTypes._m.size())
	var seen := {}
	for key: String in keys: await _tile(key, seen)
	ok("back wings, old garden pieces, pairs met", wings_met > 0 and garden_met > 0 and pairs_met > 0, "%d, %d, %d" % [wings_met, garden_met, pairs_met])
	ok("all five types met", seen.size() == 5, str(seen))
	# Hoo and Rochester have none
	for key in ["2_-4", "-2_0"]:
		var feats: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
		var res := TileBuilder.build(feats, key)
		HouseSwap.apply(res, feats, key)
		ok("%s left alone" % key, not res.has("types"))
	print("TEST house_types overall: %s" % ("PASS" if bad == 0 else "FAIL (%d)" % bad))
	quit(0 if bad == 0 else 1)


func _tile(key: String, seen: Dictionary) -> void:
	var feats: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
	var res := TileBuilder.build(feats, key)
	var solid := hash(res.walls[0]) + hash(res.roofs[0])
	var kit_col := hash((res.houses as Dictionary).get("col"))
	var spans := (res.bspans as PackedInt32Array).size() / 5
	var kits := ((res.houses as Dictionary).get("inst", []) as Array).size()
	var again := HouseSwap.plan(res, feats, key)
	var weak := _weak(again)
	var detail: Array = res.detail
	HouseSwap.apply(res, feats, key)
	var p: Dictionary = res.get("types", {})
	if p.is_empty():
		ok("%s has houses" % key, false)
		return
	ok("%s has houses" % key, p.houses.size() > 20, "%d houses for %d outlines, plan %.0f ms, all %.0f ms, %d old small triangles gone" % [p.houses.size(), p.blocks.size(), p.plan_ms, p.ms, p.get("cleared", 0)])
	ok("%s the same twice" % key, var_to_str(again.houses) == var_to_str(p.houses))
	again = {}
	var alive := weak.filter(func(w: WeakRef): return w.get_ref() != null).size()
	ok("%s houses freed" % key, alive == 0 and weak.size() > 0, "%d of %d stay" % [alive, weak.size()])
	_wings(key, p)
	_garden_pieces(key, p, detail, res.detail)
	_service(key, p, res)
	_pairs(key, p)
	ok("%s solid blocks unchanged" % key, solid == hash(res.walls[0]) + hash(res.roofs[0]) and kit_col == hash((res.houses as Dictionary).get("col")))
	var left := (res.bspans as PackedInt32Array).size() / 5
	ok("%s nothing drawn twice or lost" % key, left + p.spans.size() == spans and ((res.houses as Dictionary).get("inst", []) as Array).size() + p.kit.size() == kits, "%d blocks = %d + %d" % [spans, left, p.spans.size()])
	var rc := HouseKit._road_ctx(res.segs, res.grid, res.roads)
	var foot := []
	for f: Dictionary in feats:
		if f.t.has("highway") and TileBuilder.FOOT.has(f.t.highway): foot.append([TileBuilder._pts(f.p), (float(f.t["_w"]) * 0.1 if f.t.has("_w") else float(TileBuilder.FOOT[f.t.highway])) * 0.5])
	var rings := {}
	for h in p.blocks: rings[h.i] = h.ring
	var on_road := 0
	var on_path := 0
	var away := 0
	var outside := 0
	var gaps := 0
	var ends := {}
	var last := {}
	var tall := 0
	for e: Dictionary in p.houses:
		seen[e.type] = seen.get(e.type, 0) + 1
		var t: Transform3D = e.at
		var size: Vector3 = HouseTypes.SIZE[e.type]
		var out: float = float(HouseSwap.FIT[e.type].out) / t.basis.z.length()
		for x in [-0.5, 0.0, 0.5]:
			for z: float in [out, maxf(out, float(e.garden) / t.basis.z.length()), -size.z]:
				var q := t * Vector3(x * size.x, 0, z)
				var road := HouseKit._road_rc(rc, Vector2(q.x, q.z))
				if z > 0.0 and road.z > 0.0 and Vector2(road.x, road.y).distance_to(Vector2(q.x, q.z)) < road.z * 0.5 + (0.98 if e.type == 2 else 1.95):
					on_road += 1
					print("  on the pavement: ", q, " type ", e.type, " garden ", e.garden, " short of ", road.z * 0.5 + 2.0 - Vector2(road.x, road.y).distance_to(Vector2(q.x, q.z)))
				if z > 0.0:
					for f: Array in foot:
						for k in f[0].size() - 1:
							if Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.z), f[0][k], f[0][k + 1]).distance_to(Vector2(q.x, q.z)) < f[1] - 0.05: on_path += 1
		var mid := t.origin
		var to := HouseKit._road_rc(rc, Vector2(mid.x, mid.z))
		if Vector2(to.x - mid.x, to.y - mid.z).normalized().dot(Vector2(t.basis.z.x, t.basis.z.z).normalized()) < -0.3:      # a street at its side is a corner
				away += 1
				print("  turned away: ", mid, " type ", e.type, " faces ", e.n, " street at ", to)
		for c: Vector3 in [Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(-0.5, 0, -1), Vector3(0.5, 0, -1)]:
			var q := t * (c * size)
			var qq := Vector2(q.x, q.z)
			if Geometry2D.is_point_in_polygon(qq, rings[e.block]): continue
			var d := 1e9
			var r: PackedVector2Array = rings[e.block]
			for k in r.size(): d = minf(d, Geometry2D.get_closest_point_to_segment(qq, r[k], r[(k + 1) % r.size()]).distance_to(qq))
			if d > 1.35: outside += 1
		if absf(t.basis.y.y - 1.0) > 0.141: tall += 1
		if not last.is_empty() and not e.left and last.row == e.row and last.type == e.type and e.type != 3:
			var a: Vector3 = last.at * Vector3(size.x * 0.5, 0, 0)
			var b: Vector3 = t * Vector3(-size.x * 0.5, 0, 0)
			var n := t.basis.z.normalized()
			if absf(Vector3(a.x - b.x, 0, a.z - b.z).dot(last.at.basis.x.normalized())) > 0.06:
				gaps += 1
				print("  gap: ", a, " to ", b, " type ", e.type)
		last = e
	ok("%s none on road or pavement" % key, on_road == 0, str(on_road))
	ok("%s none on a path" % key, on_path == 0, str(on_path))
	ok("%s fronts to the street" % key, away == 0, str(away))
	ok("%s inside the map's outlines" % key, outside == 0, str(outside))
	ok("%s no gaps in a row" % key, gaps == 0, str(gaps))
	ok("%s heights in bounds" % key, tall == 0, str(tall))
	# the nodes, and the change-over as the camera comes near
	var node := Node3D.new()
	var mat := StandardMaterial3D.new()
	var t0 := Time.get_ticks_usec()
	HouseSwap.nodes(node, res, mat, mat, func(): pass)
	print("  nodes made in %.0f ms: %d and %d squares" % [(Time.get_ticks_usec() - t0) / 1000.0, node.get_child_count(), node.get_node("TypeCells").get_child_count()])
	_far(key, node)
	var cam := Camera3D.new()
	root.add_child(cam)
	root.add_child(node)
	cam.make_current()
	var f: Node3D = node.get_node("TypeField")
	var wrong := 0
	var most := 0
	for e: Dictionary in p.houses.filter(func(x): return true).slice(0, 1) + [p.houses[p.houses.size() / 2]]:
		for d in [900.0, 200.0, 100.0, 30.0, 5.0, 60.0, 400.0]:
			cam.global_position = e.at.origin + e.at.basis.z.normalized() * d + Vector3.UP * 2.0
			f._look(cam.global_position)
			var drawn := {0: 0, 1: 0}
			for l in 2:
				for part: String in f._sets[l]:
					var mi: MultiMeshInstance3D = f._sets[l][part]
					if mi.visible and (part.trim_prefix("s_").trim_prefix("d_").trim_prefix("c_").trim_prefix("e_").begins_with("body" if l == 0 else "mid_")): drawn[l] += mi.multimesh.visible_instance_count
			var hidden := 0
			for c: Array in f.cells.values():
				if c[1] != null and c[1].visible == c[3]: wrong += 1
				if c[3]: hidden += 1
			var need := 0
			for s: Array in f._subs.values():
				if s[3] < 2:
					for part: String in s[2]:
						if part.trim_prefix("s_").trim_prefix("d_").trim_prefix("c_").trim_prefix("e_").begins_with("mid_"): need += s[2][part].size() / 16
			if drawn[0] + drawn[1] != need: wrong += 1
			if d < 20.0 and drawn[0] == 0: wrong += 1
			if d > 500.0 and p.houses.size() == need: wrong += 1
			most = maxi(most, drawn[0])
	ok("%s every house drawn once at every distance" % key, wrong == 0, "wrong %d, most in full %d, slowest refill %.2f ms" % [wrong, most, f.worst_us / 1000.0])
	node.queue_free()
	cam.queue_free()
	await process_frame


func _weak(p: Dictionary) -> Array:
	var out := []
	for h in p.blocks: out.append(weakref(h))
	return out


## What the outline has behind the model must be drawn as a wing: points of it that no wing covers (a piece under 3 m2 may be missing).
func _wings(key: String, p: Dictionary) -> void:
	var by := {}
	var rings := {}
	for h in p.blocks: rings[h.i] = h.ring
	for e: Dictionary in p.houses:
		if not by.has(e.block): by[e.block] = []
		by[e.block].append_array(e.wings)
		wings_met += e.wings.size()
	var asked := 0
	var bare := 0
	for e: Dictionary in p.houses:
		var o := Vector2(e.at.origin.x, e.at.origin.z)
		var n: Vector2 = e.n
		for x in [-0.4, -0.2, 0.0, 0.2, 0.4]:
			var z: float = e.depth + 1.5
			while z < e.depth + 9.0:
				var q: Vector2 = o + Vector2(n.y, -n.x) * (x * float(e.width)) - n * z
				z += 0.5
				if not Geometry2D.is_point_in_polygon(q, rings[e.block]): continue
				asked += 1
				if not (by[e.block] as Array).any(func(r: PackedVector2Array): return Geometry2D.is_point_in_polygon(q, r)): bare += 1
	ok("%s back wings drawn" % key, bare * 20 <= asked, "%d of %d points bare" % [bare, asked])


## The boxes of a tile's small parts: [middle, width of the first side] each, and how many corners are in none.
func _boxes(d: Array) -> Array:
	var out := []
	var loose := 0
	var i := 0
	while i < d[0].size():
		if HouseSwap._is_block(d[0], d[1], d[2], i):
			var box := AABB(d[0][i], Vector3.ZERO)
			for k in range(1, 36): box = box.expand(d[0][i + k])
			out.append([box.get_center(), absf((d[0][i + 6] - d[0][i]).dot(d[1][i]))])
			i += 36
		else:
			loose += 3
			i += 3
	return [out, loose]


## Old hedges and garden walls go whole or stay whole, and none stands on the front of a new garden.
func _garden_pieces(key: String, p: Dictionary, before: Array, after: Array) -> void:
	var a := _boxes(before)
	var b := _boxes(after)
	ok("%s no box of the old fronts cut up" % key, b[1] <= a[1] and before[0].size() - after[0].size() == (a[0].size() - b[0].size()) * 36 + a[1] - b[1] and after[0].size() == after[1].size() and after[0].size() == after[2].size(), "%d boxes, %d gone, loose corners %d -> %d" % [a[0].size(), a[0].size() - b[0].size(), a[1], b[1]])
	var grid := {}
	for e: Dictionary in p.houses:
		var g: Vector3 = e.at.origin + Vector3(e.n.x, 0, e.n.y) * float(e.garden)
		var k := Vector2i(floori(g.x / 16.0), floori(g.z / 16.0))
		if not grid.has(k): grid[k] = []
		grid[k].append(e)
	var left := [0, 0]
	for turn in 2:
		for q: Array in [a, b][turn][0]:
			if absf(q[1] - 2.04) > 0.03: continue
			var hit := false
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					for e: Dictionary in grid.get(Vector2i(floori(q[0].x / 16.0) + dx, floori(q[0].z / 16.0) + dz), []):
						var v: Vector3 = q[0] - e.at.origin
						var w := Vector2(v.x, v.z)
						var z: float = w.dot(e.n) - e.garden
						if absf(w.dot(Vector2(e.n.y, -e.n.x))) < e.width * 0.5 - 0.05 and z > -1.5 and z < 2.2 and absf(v.y) < 2.0: hit = true
			left[turn] += int(hit)
	garden_met += left[0]
	ok("%s no old hedge or wall on a new garden" % key, left[1] == 0, "%d before, %d left" % [left[0], left[1]])


## No front, bay or garden on a service road or a track (HouseKit's own question leaves those out).
func _service(key: String, p: Dictionary, res: Dictionary) -> void:
	var rc := HouseKit._road_ctx(res.segs, res.grid, res.roads)
	var skip := PackedByteArray()
	var some := 0
	for r: Array in res.roads:
		var back: bool = String(r[2]) in ["service", "track"]
		skip.append(0 if back else 1)
		some += int(back)
	rc[3] = skip
	var on := 0
	var near := 0
	for e: Dictionary in p.houses:
		var o := Vector2(e.at.origin.x, e.at.origin.z)
		for x in [-0.45, 0.0, 0.45]:
			for z: float in [float(HouseSwap.FIT[e.type].out), float(e.garden) * 0.5, float(e.garden)]:
				var q: Vector2 = o + Vector2(e.n.y, -e.n.x) * (x * float(e.width)) + e.n * z
				var road := HouseKit._road_rc(rc, q)
				if road.z <= 0.0: continue
				var d := Vector2(road.x, road.y).distance_to(q) - road.z * 0.5
				near += int(d < 6.0)
				on += int(d < 0.05)
	ok("%s none on a service road or track" % key, on == 0, "%d on, %d points near one, %d such roads" % [on, near, some])


## A semi is always drawn as two halves.
func _pairs(key: String, p: Dictionary) -> void:
	var by := {}
	for e: Dictionary in p.houses:
		if e.type == 3: by[e.row] = by.get(e.row, 0) + 1
	var alone := by.values().filter(func(k: int): return k != 2).size()
	pairs_met += by.size()
	ok("%s no half of a semi alone" % key, alone == 0, "%d of %d" % [alone, by.size()])


## The blocks for the distance: squares of 250 m, and one mesh of them all from FAR_FROM, each hidden while the coarser one shows.
func _far(key: String, node: Node3D) -> void:
	var squares := node.get_children().filter(func(x): return String(x.name).begins_with("Types"))
	var corners := 0
	var wrong := 0
	var far: MeshInstance3D = node.get_node_or_null("TypeFar/TypesFar")
	for mi: MeshInstance3D in squares:
		corners += mi.mesh.surface_get_array_len(0)
		if mi.visibility_range_begin != HouseSwap.BLOCK_FROM or mi.visibility_range_end != 0.0: wrong += 1
		if far != null and mi.get_node_or_null(mi.visibility_parent) != far: wrong += 1
	for mi: MeshInstance3D in node.get_node("TypeCells").get_children():
		if mi.get_node_or_null(mi.visibility_parent) not in squares: wrong += 1
	if far != null:
		if far.visibility_range_begin != HouseSwap.FAR_FROM: wrong += 1
		for s in far.mesh.get_surface_count(): corners -= far.mesh.surface_get_array_len(s)
	elif squares.size() <= 2: corners = 0
	ok("%s blocks for the distance" % key, wrong == 0 and corners == 0, "%d squares, wrong %d, corners missing %d" % [squares.size(), wrong, corners])
