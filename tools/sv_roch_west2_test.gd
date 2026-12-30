extends SceneTree
## sv_roch_west_test.gd with scripts/lm_sv_roch_west2.gd (and lm_sv_roch_east.gd) joined in as well:
##   godot --headless --path . --script res://tools/sv_roch_west2_test.gd
## Every SKIP point meets a mapped building; no new building stands in a building that is still drawn, or in another new
## one; nothing solid or low stands in a carriageway or across a walkers' line; walls you see are walls you hit.
## Prints "TEST sv_roch_west2 PASS/FAIL (n failed of N checks)".

const WalkGraph = preload("res://scripts/walk_graph.gd")
const KEYS := ["-2_-1", "-2_0"]
const NEARBY := ["-2_-1", "-2_0", "-3_-1", "-3_0", "-2_-2"]
const LOW := 3.9              # nothing may hang lower than this over a carriageway
const PORCH := Vector2(-1903.1, -100.7)      # but for the hotel's porch and the passage under it, where a yard road is mapped
const GATE := Vector2(-1832.2, 35.9)         # and the medieval gate, which a lane narrower than its mapped width goes through
## Outlines used by lm_roch_a.gd (they stand inside its factories).
const A_RINGS := {
	"Royal Crown": [-1937.3, -141.6, -1945.6, -152.0, -1946.9, -152.9, -1948.4, -153.2, -1950.5, -152.5, -1958.6, -145.7, -1952.9, -138.8, -1946.8, -132.7],
	"Esplanade block": [-1958.6, -145.7, -1965.4, -138.9, -1952.1, -124.1, -1946.1, -132.1, -1952.9, -138.8],
	"Corner pub": [-1890.1, -128.5, -1904.6, -134.6, -1908.2, -130.4, -1900.9, -117.8, -1888.5, -125.4],
	"Guildhall": [-1870.1, -92.5, -1868.0, -88.8, -1882.1, -81.9, -1884.0, -85.2, -1879.6, -87.8, -1887.1, -100.7, -1890.5, -99.1, -1893.7, -104.6, -1871.9, -117.8, -1868.3, -112.6, -1871.7, -110.4, -1870.0, -108.2, -1868.1, -109.4, -1859.3, -95.1, -1860.5, -94.4, -1862.2, -97.2],
	"Corn Exchange": [-1836.9, -8.7, -1829.6, 1.5, -1817.4, -5.7, -1805.5, -11.9, -1802.2, -13.8, -1806.0, -20.4, -1808.5, -19.3, -1810.5, -22.2, -1816.2, -18.5, -1817.4, -20.6]}
var failed := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


func _ring(flat: Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		r.append(Vector2(flat[i], flat[i + 1]))
	return r


func _area(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var s := 0.0
	for p: PackedVector2Array in Geometry2D.intersect_polygons(a, b):
		s += absf(TileBuilder.area(p)) * (-1.0 if Geometry2D.is_polygon_clockwise(p) else 1.0)
	return s


func _run() -> void:
	Terrain.setup()
	var feats := {}
	for key: String in NEARBY:
		feats[key] = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
	# ---- outlines
	var new := {}
	for n: String in A_RINGS:
		new[n] = _ring(A_RINGS[n])
	for part: Array in [["castle", LmSvRochWest2.CASTLE], ["guild", LmSvRochWest2.GUILD], ["yard", LmSvRochWest2.YARD]]:
		for i in (part[1] as Array).size():
			new["%s %d" % [part[0], i]] = _ring(part[1][i][2])
	for id: String in LmRochC.RINGS:
		if id == "george": continue
		for r: Array in LmRochC.RINGS[id]:
			new[r[0]] = _ring(r.slice(3))
	for r: Array in LmSvRochWest2.GEORGE:
		new[r[0]] = _ring(r.slice(3))
	var skip: Array[Vector2] = []
	skip.append_array(LmRochA.SKIP); skip.append_array(LmRochB.SKIP); skip.append_array(LmRochC.SKIP); skip.append_array(LmSvRochWest.SKIP); skip.append_array(LmSvRochEast.SKIP); skip.append_array(LmSvRochWest2.SKIP)
	var hits := {}
	var kept := []                       # outlines still drawn by tile_builder
	var old := []                        # mapped outlines of the replaced buildings: where the game already had a wall
	for key: String in NEARBY:
		for f: Dictionary in feats[key]:
			if not (f["t"] as Dictionary).has("building"):
				continue
			var p := TileBuilder._pts(f["p"])
			if p.size() < 3 or p[0].distance_to(Vector2(-1870, -40)) > 520.0:
				continue
			for q in skip:
				if q.distance_to(p[0]) < 1.5:
					hits[q] = hits.get(q, 0) + 1
			if LandmarkSets.skipped(p[0]):
				old.append(p)
			else:
				kept.append([p, "%.1f,%.1f %s" % [p[0].x, p[0].y, f["t"].get("name", "")]])
	var none := []
	for q in skip:
		if not hits.has(q): none.append(q)
	_check(none.is_empty(), "every one of %d SKIP points meets a mapped building %s" % [skip.size(), none])
	var over := []
	for n: String in new:
		for k: Array in kept:
			var a := _area(new[n], k[0])
			if a > 0.5: over.append("%s in kept %s: %.1f m2" % [n, k[1], a])
	_check(over.is_empty(), "no new building in one still drawn (%d kept outlines) %s" % [kept.size(), over])
	over = []
	var names := new.keys()
	for i in names.size():
		for j in range(i + 1, names.size()):
			var a := _area(new[names[i]], new[names[j]])
			if a > 0.5: over.append("%s / %s: %.1f m2" % [names[i], names[j], a])
	_check(over.is_empty(), "no two new buildings overlap %s" % [over])
	# ---- the nodes, in the world
	var root3 := Node3D.new()
	root.add_child(root3)
	var tiles := {}
	var made := []
	var rings: Array = kept.map(func(k): return k[0])
	for n in new: rings.append(new[n])
	rings.append_array(old)
	for key: String in KEYS:
		var res := TileBuilder.build(feats[key], key)
		res["walk"] = WalkGraph.new().build(res, LmRochA.walk_feats(feats[key], key), key)
		LmRochD.apply(res, feats[key], key)
		LmSvRochWest.apply(res, feats[key], key)
		LmSvRochWest2.apply(res, feats[key], key)
		print("  left out %s: %s" % [key, LmSvRochWest2._plan[key].left_out])
		_check((LmSvRochWest2._plan[key].left_out as Array).all(func(n: String) -> bool: return not n.begins_with("pier")), "all eight piers stand")
		if key == LmSvRochWest.TILE:
			_check((LmSvRochWest._plan.left_out as Array).is_empty(), "every listed yard piece has room %s" % [LmSvRochWest._plan.left_out])
			var on_road := []
			var tris := 0
			for part: PackedVector3Array in LmSvRochWest._plan.slabs:
				for i in range(0, part.size(), 3):
					var q := (part[i] + part[i + 1] + part[i + 2]) / 3.0
					var r := LmRochD._road(res, Vector2(q.x, q.z))
					var top := maxf(Terrain.height(q.x, q.z), r[1])
					for o: Vector2 in [Vector2(1.5, 0), Vector2(-1.5, 0), Vector2(0, 1.5), Vector2(0, -1.5)]:      # the bank of a higher road close by
						top = maxf(top, LmRochD._road(res, Vector2(q.x, q.z) + o)[1])
					tris += 1
					if r[0] < 0.0 or q.y > top + 0.3:
						on_road.append([q.snappedf(0.01), snappedf(r[0], 0.01), snappedf(q.y - maxf(Terrain.height(q.x, q.z), r[1]), 0.01), res.roads[r[5]].slice(0, 4)])
			_check(on_road.is_empty(), "no slab in a carriageway or standing proud (%d parts, %d triangles, %d bad) %s" % [(LmSvRochWest._plan.slabs as Array).size(), tris, on_road.size(), range(0, on_road.size(), 9).map(func(i): return on_road[i])])
		tiles[key] = res
		for src in [["A", LmRochA.factories(key)], ["D", LmRochD.factories(key)], ["W", LmSvRochWest.factories(key)], ["E", LmSvRochEast.factories(key)], ["W2", LmSvRochWest2.factories(key)]]:
			for c: Callable in src[1]:
				var node: Node3D = c.call()
				node.set_meta("part", "D" if node.name in [&"Rochester west yards and forecourts", &"Roch_sx_street"] or String(node.name).begins_with("Roch_sx_street") else src[0])
				root3.add_child(node)
				made.append(node)
	await physics_frame
	await physics_frame
	var space := root.get_world_3d().direct_space_state
	# ---- a van through the hotel's carriage way, and a person through the Guildhall gate
	for way: Array in [["a van drives through the hotel's carriage way", LmSvRochWest._hotel(8.42, 5.0), LmSvRochWest._hotel(8.42, -18.0), Vector3(2.1, 1.9, 5.0)],
			["a person walks through the Guildhall gate", [-1896.6, -106.1], [-1890.0, -109.2], Vector3(0.6, 1.5, 0.6)],
			["a car drives through College Gate", [-1825.4, 32.0], [-1837.0, 38.8], Vector3(1.8, 1.4, 4.0)],
			["a car drives up George Lane", [-1860.0, -45.9], [-1838.0, -59.7], Vector3(1.8, 1.4, 4.0)],
			["two abreast walk between the piers", [-1840.5, -4.0], [-1857.0, 2.4], Vector3(1.6, 1.5, 0.6)]]:
		var a := Vector2(way[1][0], way[1][1])
		var b := Vector2(way[2][0], way[2][1])
		var hits_at := {}
		for i in 60:
			var c := a.lerp(b, i / 59.0)
			var q := PhysicsShapeQueryParameters3D.new()
			var bx := BoxShape3D.new()
			bx.size = way[3]
			q.shape = bx
			q.transform = Transform3D(Basis(Vector3.UP, atan2(b.x - a.x, b.y - a.y)), Vector3(c.x, Terrain.height(c.x, c.y) + 0.3 + bx.size.y * 0.5, c.y))
			for h: Dictionary in space.intersect_shape(q):
				hits_at[(h.collider as Node).get_parent().name] = c.snappedf(0.1)
		_check(hits_at.is_empty(), "%s %s" % [way[0], hits_at])
	# ---- what is solid: walls as lines with a bottom and a top
	var walls := []                      # [a, b, y0, y1, node name]
	var boxes := 0
	for node: Node3D in made:
		for cs: CollisionShape3D in node.find_children("*", "CollisionShape3D", true, false):
			var xf := cs.global_transform
			if cs.shape is ConcavePolygonShape3D:
				var f: PackedVector3Array = (cs.shape as ConcavePolygonShape3D).get_faces()
				for i in range(0, f.size(), 6):
					var lo := INF
					var hi := -INF
					for k in 6:
						lo = minf(lo, (xf * f[i + k]).y); hi = maxf(hi, (xf * f[i + k]).y)
					var a := xf * f[i]
					var b := xf * f[i + 1]
					if Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)) > 0.05:
						walls.append([Vector2(a.x, a.z), Vector2(b.x, b.z), lo, hi, node.name])
			elif cs.shape is BoxShape3D:
				boxes += 1
				var h: Vector3 = (cs.shape as BoxShape3D).size * 0.5
				var c := []
				for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var p := xf * Vector3(h.x * s.x, 0, h.z * s.y)
					c.append(Vector2(p.x, p.z))
				for i in 4:
					walls.append([c[i], c[(i + 1) % 4], xf.origin.y - h.y, xf.origin.y + h.y, node.name, Vector2(xf.origin.x, xf.origin.z)])
	print("  %d nodes, %d wall lines, %d boxes" % [made.size(), walls.size(), boxes])
	# ---- roads and walkers' lines against the solid parts
	var bad := []
	var mapped := 0
	for w: Array in walls:
		var n := maxi(1, ceili((w[0] as Vector2).distance_to(w[1]) / 0.25))
		for i in n + 1:
			var q := (w[0] as Vector2).lerp(w[1], float(i) / n)
			for key: String in KEYS:
				var r := LmRochD._road(tiles[key], q)
				if r[0] < -0.05 and w[2] < r[1] + LOW and w[3] > r[1] + 0.2:
					if _on(old, q): mapped += 1
					else: bad.append("%s at %.1f,%.1f %.2f m into %s" % [w[4], q.x, q.y, -r[0], tiles[key].roads[r[5]].slice(0, 4)])
	_check(bad.is_empty(), "nothing solid in a carriageway beyond the mapped outlines (%d points; %d on them, as before) %s" % [bad.size(), mapped, bad.slice(0, 12)])
	bad = []
	mapped = 0
	for key: String in KEYS:
		var wg = tiles[key].walk
		for i in wg.pos.size():
			for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
				var j: int = wg.adj[k]
				if j <= i: continue
				var a := Vector2(wg.pos[i].x, wg.pos[i].z)
				var b := Vector2(wg.pos[j].x, wg.pos[j].z)
				var y: float = (wg.pos[i].y + wg.pos[j].y) * 0.5
				for w: Array in walls:
					if w[2] > y + 1.8 or w[3] < y + 0.3: continue
					var hit = Geometry2D.segment_intersects_segment(a, b, w[0], w[1])
					if hit != null:
						if _on(old, hit): mapped += 1
						else: bad.append("%s at %.1f,%.1f" % [w[4], hit.x, hit.y])
	_check(bad.is_empty(), "no walkers' line runs into a wall beyond the mapped outlines (%d; %d on them, as before) %s" % [bad.size(), mapped, bad.slice(0, 20)])
	# ---- the street pieces against the new walls, columns and tower
	bad = []
	for key: String in KEYS:
		var put: Dictionary = (LmRochD._plan[key].put as Dictionary).duplicate()
		if key == LmSvRochWest.TILE:
			for m: String in LmSvRochWest._plan.put:
				if m not in ["sw_yard_rail", "sw_yard_gate", "sw_board_gate", "sw_evergreen", "sw_tree", "sw_gate"]:      # fences meet the walls; crowns are high up
					put[m] = put.get(m, []) + LmSvRochWest._plan.put[m]
		for m: String in LmSvRochWest2._plan[key].put:
			if not m.begins_with("sx_") and m != "sw_tree": put[m] = put.get(m, []) + LmSvRochWest2._plan[key].put[m]
		for model: String in put:
			if model in ["rs_lantern_wall", "rs_flower_bowl"]: continue
			var bb := LmRochD._model(model).get_aabb()
			if model.begins_with("rs_column"): bb = AABB(Vector3(-0.11, 0, -0.11), Vector3(0.22, 1, 0.22))
			for xf: Transform3D in put[model]:
				var gap := INF
				var who := ""
				for a in 5:
					for b in 5:
						var p := xf * Vector3(lerpf(bb.position.x, bb.end.x, a / 4.0), 0, lerpf(bb.position.z, bb.end.z, b / 4.0))
						var q := Vector2(p.x, p.z)
						for w: Array in walls:
							if w[4] in [&"Rochester street parts", &"Rochester west yards and forecourts", &"Roch_sx_street"] or String(w[4]).begins_with("@"): continue
							if w[2] > p.y + 2.0 or w[3] < p.y + 0.2: continue
							var d := q.distance_to(Geometry2D.get_closest_point_to_segment(q, w[0], w[1]))
							if d < gap: gap = d; who = w[4]
				if gap < 0.9: print("    %s at %.1f,%.1f stands %.2f m from %s" % [model, xf.origin.x, xf.origin.z, gap, who])
				if gap < 0.08: bad.append("%s at %.1f,%.1f in %s" % [model, xf.origin.x, xf.origin.z, who])
	_check(bad.is_empty(), "no street piece in a new wall %s" % [bad])
	# ---- what is seen: near meshes
	var tms := []
	var low := {}
	var shown := {}
	var near := {}                       # road lookups, a fifth of a metre apart
	for node: Node3D in made:
		var part: String = node.get_meta("part")
		for g: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
			if g is Label3D: continue
			var far := g.visibility_range_begin > 0.0
			var tally: Array = shown.get_or_add(part + (" far" if far else " near"), [0, 0, 0])
			var mesh: Mesh = (g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D else (g as MeshInstance3D).mesh
			var count: int = (g as MultiMeshInstance3D).multimesh.instance_count if g is MultiMeshInstance3D else 1
			var v := mesh.get_faces()
			tally[0] += v.size() / 3 * count
			tally[1] += mesh.get_surface_count()
			tally[2] += 1
			if far or part == "D": continue          # the street pieces have their own test
			for m in count:
				var xf := g.global_transform * ((g as MultiMeshInstance3D).multimesh.get_instance_transform(m) if g is MultiMeshInstance3D else Transform3D.IDENTITY)
				for i in v.size():
					var p: Vector3 = xf * v[i]
					if p.y > 20.0: continue
					var cell := Vector2i(roundi(p.x * 5.0), roundi(p.z * 5.0))
					var r: Array = near.get(cell, [])
					if r.is_empty():
						for key: String in KEYS:
							var rr := LmRochD._road(tiles[key], Vector2(p.x, p.z))
							if r.is_empty() or rr[0] < r[0]: r = rr
						near[cell] = r
					if r[0] < -(0.1 if p.y < r[1] + 3.3 else 0.6) and p.y > r[1] + 0.25 and p.y < r[1] + LOW and Vector2(p.x, p.z).distance_to(PORCH) > 4.0 and Vector2(p.x, p.z).distance_to(GATE) > 7.5 and not _on(old, Vector2(p.x, p.z), 0.6):
						if node.name == &"Royal Victoria and Bull Hotel" and p.y > r[1] + 2.6: continue      # the ceiling of its carriage way
						var id := "%s/%s" % [part, node.name]
						if not low.has(id) or low[id][0] > r[0]: low[id] = [snappedf(r[0], 0.01), p, "%.2f over" % (p.y - r[1])]
				if g is MeshInstance3D:
					tms.append([mesh.generate_triangle_mesh(), xf.affine_inverse(), node.name, xf * mesh.get_aabb()])
	print("  triangles, surfaces, instances: ", shown)
	for id: String in low.keys():         # that part has its own test: told, not counted
		if id.begins_with("E/"):
			print("  east quarter, not counted: ", id, low[id])
			low.erase(id)
	_check(low.is_empty(), "nothing seen hangs under %.1f m over a carriageway %s" % [LOW, low])
	# ---- seen and solid walls agree at chest height along every outer wall
	var n_rays := 0
	var ghost := {}
	var unseen := {}
	for w: Array in walls:
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var L := a.distance_to(b)
		if L < 0.8 or String(w[4]).begins_with("SvRochEast") or w.size() > 5 and (w[4] in [&"Rochester street parts", &"Rochester west yards and forecourts", &"Roch_sx_street"] or String(w[4]).begins_with("@")): continue
		var o := Vector2(-(b - a).y, (b - a).x) / L
		for i in maxi(1, int(L)):
			var q := a.lerp(b, (i + 0.5) / maxi(1, int(L)))
			for s: float in ([1.0] if w[4] == &"Rail wall" else [-1.0, 1.0]):      # the railway side of its wall is out of reach
				var out := q + o * s * 1.0
				var covered: bool = w.size() > 5 and out.distance_to(w[5]) < q.distance_to(w[5])      # inside a box
				for r: PackedVector2Array in rings:
					if Geometry2D.is_point_in_polygon(out, r) or Geometry2D.is_point_in_polygon(q + o * s * 0.3, r):
						covered = true
						break
				if covered: continue
				var y := maxf(Terrain.height(out.x, out.y), w[2]) + 1.25
				if y > w[3]: continue
				var from := Vector3(out.x, y, out.y)
				var to := Vector3(q.x - o.x * s * 1.0, y, q.y - o.y * s * 1.0)
				var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
				var solid := from.distance_to(h.position) if not h.is_empty() else INF
				var seen := INF
				var box := AABB(from, Vector3.ZERO).expand(to)
				for t: Array in tms:
					if not (t[3] as AABB).grow(0.1).intersects(box): continue
					var l0: Vector3 = t[1] * from
					var l1: Vector3 = t[1] * to
					var e: Dictionary = (t[0] as TriangleMesh).intersect_segment(l0, l1)
					if not e.is_empty(): seen = minf(seen, l0.distance_to(e.position))
				n_rays += 1
				if seen < solid - 0.45:
					ghost.get_or_add(String(w[4]), []).append([snappedf(q.x, 0.1), snappedf(q.y, 0.1), snappedf(solid - seen, 0.01)])
				elif seen > solid + 0.45:
					unseen.get_or_add(String(w[4]), []).append([snappedf(q.x, 0.1), snappedf(q.y, 0.1), snappedf(seen - solid, 0.01)])
	var ng := 0
	for k in ghost: ng += (ghost[k] as Array).size()
	var nu := 0
	for k in unseen: nu += (unseen[k] as Array).size()
	print("  rays %d; seen well before solid %d %s" % [n_rays, ng, ghost])
	print("  solid with no wall seen within 0.45 m %d %s" % [nu, unseen])
	_check(n_rays > 500 and ng + nu < n_rays / 25, "seen and solid walls agree (%d and %d of %d rays differ)" % [ng, nu, n_rays])
	root3.queue_free()
	print("TEST sv_roch_west2 %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	quit(1 if failed > 0 else 0)


## Is q on the line of a replaced building's mapped outline, or inside one?
func _on(old: Array, q: Vector2, near := 0.2) -> bool:
	for r: PackedVector2Array in old:
		if Geometry2D.is_point_in_polygon(q, r): return true
		for i in r.size():
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, r[i], r[(i + 1) % r.size()])) < near: return true
	return false
