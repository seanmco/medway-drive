extends SceneTree
## Headless test of the joined Rochester work (lm_roch_a.gd to lm_roch_d.gd) on the real tiles:
##   godot --headless --path . --script res://tools/roch_join_test.gd
## Every SKIP point meets a mapped building; no new building stands in a building that is still drawn, or in another new
## one; no wall is nearer a road or path than the walls the game had before (tools/roch_live_walls.json) if that puts it in the
## carriageway or the footway; every mapped building that is skipped has a model in its place; a near model and its far one
## are switched by the same box; nothing solid or low stands across a walkers' line; walls you see are walls you hit.
## Prints "TEST roch_join PASS/FAIL (n failed of N checks)".

const WalkGraph = preload("res://scripts/walk_graph.gd")
const KEYS := ["-2_-1", "-2_0"]
const NEARBY := ["-2_-1", "-2_0", "-3_-1", "-3_0", "-2_-2"]
const LOW := 3.9              # nothing may hang lower than this over a carriageway
const PORCH := Vector2(-1903.1, -100.7)      # but for the hotel's porch, over the mouth of its yard road
const ARCH := Vector2(-1911.4, -95.1)        # and the range over that road, as far back as this
const PORCH_LOW := 3.6        # which hang higher than the canopy that was there before (3.0 m), and no lower than this
const PAVED := ["residential", "living_street", "tertiary", "secondary", "primary", "unclassified"]     # roads with a footway
const FOOTWAY := 2.0          # its width beyond the edge of the carriageway
const NEARER := 0.12          # a wall may be this much nearer than before: the width of a skirting
const GATE := Vector2(-1832.2, 35.9)         # and the medieval gate, which a lane narrower than its mapped width goes through
## Outlines used by lm_roch_a.gd (they stand inside its factories).
const A_RINGS := {
	"Royal Crown": [-1937.3, -141.6, -1945.6, -152.0, -1946.9, -152.9, -1948.4, -153.2, -1950.5, -152.5, -1958.6, -145.7, -1952.9, -138.8, -1946.8, -132.7],
	"Esplanade block": [-1958.6, -145.7, -1965.4, -138.9, -1954.15, -126.35, -1948.3, -134.2, -1952.9, -138.8],
	"Corner pub": [-1890.1, -128.5, -1904.6, -134.6, -1908.2, -130.4, -1900.9, -117.8, -1888.5, -125.4],
	"Guildhall": [-1870.1, -92.5, -1868.0, -88.8, -1882.1, -81.9, -1884.0, -85.2, -1879.6, -87.8, -1887.1, -100.7, -1890.5, -99.1, -1893.7, -104.6, -1871.9, -117.8, -1868.3, -112.6, -1871.7, -110.4, -1870.0, -108.2, -1868.1, -109.4, -1859.3, -95.1, -1860.5, -94.4, -1862.2, -97.2],
	"Corn Exchange": [-1836.9, -8.7, -1829.6, 1.5, -1817.4, -5.7, -1805.5, -11.9, -1802.2, -13.8, -1806.0, -20.4, -1808.5, -19.3, -1810.5, -22.2, -1816.2, -18.5, -1817.4, -20.6]}
var live := []                 # the walls of the game before this work: [a, b, bottom, top]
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
	for w: Array in JSON.parse_string(FileAccess.get_file_as_string("res://tools/roch_live_walls.json")).walls:
		live.append([Vector2(w[0], w[1]), Vector2(w[2], w[3]), w[4], w[5]])
	_check(live.size() > 1300, "%d walls of the game as it was" % live.size())
	var feats := {}
	for key: String in NEARBY:
		feats[key] = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
	# ---- outlines
	var new := {}
	for n: String in A_RINGS:
		new[n] = _ring(A_RINGS[n])
	for md: Array in LmRochB.MODELS:
		for i in (md[2] as Array).size():
			new["%s %d" % [md[0], i]] = _ring(md[2][i][2])
	for id: String in LmRochC.RINGS:
		for r: Array in LmRochC.RINGS[id]:
			new[r[0]] = _ring(r.slice(3))
	var skip: Array[Vector2] = []
	skip.append_array(LmRochA.SKIP); skip.append_array(LmRochB.SKIP); skip.append_array(LmRochC.SKIP)
	var hits := {}
	var kept := []                       # outlines still drawn by tile_builder
	var gone := []                       # and those the SKIP points take out: a point can be shared by two
	for key: String in NEARBY:
		for f: Dictionary in feats[key]:
			if not (f["t"] as Dictionary).has("building"):
				continue
			var p := TileBuilder._pts(f["p"])
			if p.size() < 3 or p[0].distance_to(Vector2(-1870, -40)) > 260.0:
				continue
			for q in skip:
				if q.distance_to(p[0]) < 1.5:
					hits[q] = hits.get(q, 0) + 1
					if gone.is_empty() or gone.back()[0] != p:
						gone.append([p, "%.1f,%.1f %s %.0f m2" % [p[0].x, p[0].y, f["t"].get("name", f["t"].building), absf(TileBuilder.area(p))]])
			if not LandmarkSets.skipped(p[0]):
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
	for key: String in KEYS:
		var res := TileBuilder.build(feats[key], key)
		res["walk"] = WalkGraph.new().build(res, LmRochA.walk_feats(feats[key], key), key)
		LmRochD.apply(res, feats[key], key)
		tiles[key] = res
		for src in [["A", LmRochA.factories(key)], ["B", LmRochB.factories(key)], ["C", LmRochC.factories(key)], ["D", LmRochD.factories(key)]]:
			for c: Callable in src[1]:
				var node: Node3D = c.call()
				node.set_meta("part", src[0])
				root3.add_child(node)
				made.append(node)
	await physics_frame
	await physics_frame
	var space := root.get_world_3d().direct_space_state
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
	# ---- every mapped road and path against the solid parts, measured beside the walls that were there before
	var ways := []                       # [a, b, height at a, at b, half width, footway, name]
	for key: String in KEYS:
		var segs: PackedFloat32Array = tiles[key].segs
		for o in range(0, segs.size(), TileBuilder.SEG):
			var rd: Array = tiles[key].roads[int(segs[o + 4])]
			ways.append([Vector2(segs[o], segs[o + 1]), Vector2(segs[o + 2], segs[o + 3]), segs[o + 5], segs[o + 6], float(rd[3]) * 0.5, FOOTWAY if rd[2] in PAVED else 0.0, "%s (%s)" % [rd[0], rd[2]]])
	for key: String in NEARBY:
		for f: Dictionary in LmRochA.walk_feats(feats[key], key):
			var hw := str((f["t"] as Dictionary).get("highway", ""))
			if not TileBuilder.FOOT.has(hw) or f["t"].get("bridge", "no") != "no" or f["t"].get("tunnel", "no") != "no": continue
			var p := TileBuilder._pts(f["p"])
			for i in p.size() - 1:
				ways.append([p[i], p[i + 1], Terrain.height(p[i].x, p[i].y), Terrain.height(p[i + 1].x, p[i + 1].y), TileBuilder.FOOT[hw] * 0.5, 0.0, "%s (%s)" % [f["t"].get("name", "path"), hw]])
	var bad := []
	var kerb := {}                       # wall and way -> [points, the worst of them]
	var as_before := 0
	for w: Array in walls:
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var n := maxi(1, ceili(a.distance_to(b) / 0.25))
		var box := Rect2(a, Vector2.ZERO).expand(b)
		for y: Array in ways:
			var reach: float = y[4] + y[5]
			if not Rect2(y[0], Vector2.ZERO).expand(y[1]).grow(reach).intersects(box, true): continue
			for i in n + 1:
				var q := a.lerp(b, float(i) / n)
				var c := Geometry2D.get_closest_point_to_segment(q, y[0], y[1])
				var d := q.distance_to(c)
				if d > reach - 0.02: continue
				var h := lerpf(y[2], y[3], c.distance_to(y[0]) / maxf(0.01, (y[0] as Vector2).distance_to(y[1])))
				if w[2] > h + (LOW if d < y[4] else 2.2) or w[3] < h + 0.4: continue
				if w[2] > h + PORCH_LOW and q.distance_to(Geometry2D.get_closest_point_to_segment(q, PORCH, ARCH)) < 4.0: continue
				var dir := (q - c) / d if d > 0.02 else (b - a).normalized().orthogonal()
				var was := minf(_live_gap(c, dir, h), INF if d > 0.02 else _live_gap(c, -dir, h))
				if was < d + NEARER:
					as_before += 1
					continue
				var id := "%s / %s" % [w[4], y[6]]
				var e: Array = kerb.get_or_add(id, [0, INF, ""])
				e[0] += 1
				if d < e[1]:
					e[1] = d
					e[2] = "%.1f,%.1f %.2f m from its middle, before %s" % [q.x, q.y, d, "%.2f" % was if was < 9.0 else "none"]
	for id: String in kerb: bad.append("%s: %d points, worst %s" % [id, kerb[id][0], kerb[id][2]])
	_check(bad.is_empty(), "no wall in a carriageway or footway nearer than the walls before (%d places; %d points as before) %s" % [bad.size(), as_before, bad])
	# ---- the hotel's yard road is open right through: a van's box along it
	var van := BoxShape3D.new()
	van.size = Vector3(2.2, 2.6, 5.2)
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = van
	bad = []
	for i in 65:
		var s0 := Vector2(-1899.6, -103.4)
		var way: Array = [s0, Vector2(-1904.5, -100.3), Vector2(-1909.1, -96.8), Vector2(-1913.8, -93.4), Vector2(-1918.4, -89.9), Vector2(-1923.1, -85.4)]
		var t := i / 64.0 * (way.size() - 1.001)
		var c: Vector2 = (way[int(t)] as Vector2).lerp(way[int(t) + 1], t - int(t))
		var u: Vector2 = (way[int(t) + 1] - way[int(t)]).normalized()
		probe.transform = Transform3D(Basis(Vector3.UP, atan2(u.x, u.y)), Vector3(c.x, Terrain.height(c.x, c.y) + 1.9, c.y))
		for hit: Dictionary in space.intersect_shape(probe, 4):
			bad.append("%.1f,%.1f %s" % [c.x, c.y, (hit.collider as Node).get_parent().name])
	_check(bad.is_empty(), "a van fits through the hotel's archway to the yard %s" % [bad.slice(0, 8)])
	bad = []
	var mapped := 0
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
						if _live_on(a, b, hit, y): mapped += 1
						else: bad.append("%s at %.1f,%.1f" % [w[4], hit.x, hit.y])
	_check(bad.is_empty(), "no walkers' line runs into a wall where there was none before (%d; %d as before) %s" % [bad.size(), mapped, bad.slice(0, 20)])
	# ---- the street pieces against the new walls, columns and tower
	bad = []
	for key: String in KEYS:
		var put: Dictionary = LmRochD._plan[key].put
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
							if w[4] == &"Rochester street parts" or String(w[4]).begins_with("@"): continue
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
					if r[0] < -(0.1 if p.y < r[1] + 3.3 else 0.6) and p.y > r[1] + 0.25 and p.y < r[1] + (LOW if Vector2(p.x, p.z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), PORCH, ARCH)) > 4.0 else PORCH_LOW) and Vector2(p.x, p.z).distance_to(GATE) > 7.5 and not _live_near(r[3], Vector2(p.x, p.z), r[1]):
						var id := "%s/%s" % [part, node.name]
						if not low.has(id) or low[id][0] > r[0]: low[id] = [snappedf(r[0], 0.01), p, "%.2f over" % (p.y - r[1])]
				if g is MeshInstance3D:
					tms.append([mesh.generate_triangle_mesh(), xf.affine_inverse(), node.name, xf * mesh.get_aabb()])
	print("  triangles, surfaces, instances: ", shown)
	_no_gaps(gone, new, tms)
	_one_box(made)
	_check(low.is_empty(), "nothing seen hangs under %.1f m over a carriageway %s" % [LOW, low])
	# ---- seen and solid walls agree at chest height along every outer wall
	var n_rays := 0
	var ghost := {}
	var unseen := {}
	for w: Array in walls:
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var L := a.distance_to(b)
		if L < 0.8 or w.size() > 5 and (w[4] == &"Rochester street parts" or String(w[4]).begins_with("@")): continue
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
	print("TEST roch_join %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	quit(1 if failed > 0 else 0)


## Every outline taken out by a SKIP point has a new outline over it, and a near model that is seen from above.
func _no_gaps(gone: Array, new: Dictionary, tms: Array) -> void:
	var bare := []
	var least := [1.0, 1.0]
	for g: Array in gone:
		var p: PackedVector2Array = g[0]
		var ringed := 0.0
		for n: String in new:
			ringed += _area(new[n], p)
		ringed /= maxf(0.01, absf(TileBuilder.area(p)))
		var box := Rect2(p[0], Vector2.ZERO)
		for q in p: box = box.expand(q)
		var n := 0
		var roofed := 0
		var x := box.position.x + 0.25
		while x < box.end.x:
			var z := box.position.y + 0.25
			while z < box.end.y:
				if Geometry2D.is_point_in_polygon(Vector2(x, z), p):
					n += 1
					var from := Vector3(x, 60.0, z)
					var to := Vector3(x, Terrain.height(x, z) + 2.0, z)
					for t: Array in tms:
						if (t[3] as AABB).intersects_segment(from, to) and not (t[0] as TriangleMesh).intersect_segment(t[1] * from, t[1] * to).is_empty():
							roofed += 1
							break
				z += 0.75
			x += 0.75
		var seen := float(roofed) / maxi(1, n)
		least = [minf(least[0], ringed), minf(least[1], seen)]
		if ringed < 0.75 or seen < 0.75:
			bare.append("%s: %.0f%% inside new outlines, %.0f%% roofed" % [g[1], ringed * 100.0, seen * 100.0])
	print("  %d skipped outlines, the least covered: %.0f%% inside new outlines, %.0f%% roofed" % [gone.size(), least[0] * 100.0, least[1] * 100.0])
	_check(gone.size() > 35 and bare.is_empty(), "no skipped mapped building is left without a model %s" % [bare])


## A visibility range counts from the middle of a mesh's box: where a near model and its far one have different middles, there
## are distances at which neither is drawn. What appears at some distance must take over from something that ends there, with the
## same box in the world, and no mesh may stand out of its box.
func _one_box(made: Array) -> void:
	var bad := []
	var pairs := 0
	for node: Node3D in made:
		var near := []
		var far := []
		for g: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			if g.visibility_range_begin > 0.0: far.append(g)
			elif g.visibility_range_end > 0.0: near.append(g)
		if far.is_empty(): continue
		pairs += 1
		if near.is_empty():
			bad.append("%s: no near model" % node.name)
			continue
		var worst := 0.0
		var gap := 0.0
		var out := 0.0
		var box: AABB = near[0].global_transform * _range_box(near[0])
		for g: MeshInstance3D in near + far:
			var b: AABB = g.global_transform * _range_box(g)
			worst = maxf(worst, maxf(b.position.distance_to(box.position), b.end.distance_to(box.end)))
			gap = maxf(gap, absf((g.visibility_range_begin if g in far else g.visibility_range_end) - near[0].visibility_range_end))
			var own: AABB = g.global_transform * g.mesh.get_aabb()
			var over := (box.position - own.position).max(own.end - box.end)
			out = maxf(out, maxf(over.x, maxf(over.y, over.z)))
		print("    %s %s: %d near and %d far, boxes differ %.3f m, switched at %.2f m (differ %.3f), stand out %.2f m" % [node.get_meta("part"), node.name, near.size(), far.size(), worst, near[0].visibility_range_end, gap, out])
		if worst > 0.001 or gap > 0.001 or out > 0.0:
			bad.append("%s: %.3f m apart, distances %.3f m apart, %.2f m out of the box" % [node.name, worst, gap, out])
	_check(pairs >= 18 and bad.is_empty(), "the near and the far of every one of %d models share a box %s" % [pairs, bad])


func _range_box(g: MeshInstance3D) -> AABB:
	return g.custom_aabb if g.custom_aabb.size != Vector3.ZERO else g.mesh.get_aabb()


## How far a wall of the game before this work is from c, looking along dir at street height y (INF: none within 9 m).
func _live_gap(c: Vector2, dir: Vector2, y: float) -> float:
	var best := INF
	for w: Array in live:
		if w[2] > y + 2.2 or w[3] < y + 0.4: continue
		if c.distance_to(Geometry2D.get_closest_point_to_segment(c, w[0], w[1])) > 9.0: continue
		var h = Geometry2D.segment_intersects_segment(c, c + dir * 9.0, w[0], w[1])
		if h != null: best = minf(best, c.distance_to(h))
		for e: Vector2 in [w[0], w[1]]:                  # a corner that is only grazed counts
			var t := (e - c).dot(dir)
			if t > 0.0 and t < best and absf((e - c).cross(dir)) < 0.12: best = t
	return best


## Was a wall already across the walkers' line a-b within a metre of `hit`, or along it there (within a quarter of a metre)?
func _live_on(a: Vector2, b: Vector2, hit: Vector2, y: float) -> bool:
	for w: Array in live:
		if w[2] > y + 1.8 or w[3] < y + 0.3: continue
		if hit.distance_to(Geometry2D.get_closest_point_to_segment(hit, w[0], w[1])) < 0.25: return true
		var h = Geometry2D.segment_intersects_segment(a, b, w[0], w[1])
		if h != null and hit.distance_to(h) < 1.0: return true
	return false


## Was a wall already as near the road's middle c as q is (within a quarter of a metre)?
func _live_near(c: Vector2, q: Vector2, y: float) -> bool:
	var d := c.distance_to(q)
	return d > 0.02 and _live_gap(c, (q - c) / d, y) < d + 0.25
