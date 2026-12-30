extends SceneTree
## Headless test of the whole joined High Street, Rochester Bridge to Chatham (lm_rochester, lm_roch_a to _d, lm_sv_roch_west,
## _west2, _east, _east2, lm_sv_banks, _banks2), on the real tiles built as main.gd builds them:
##   godot --headless --path . --script res://tools/roch_join_test.gd
## Every SKIP point meets a mapped building; no skipped building is left without a model and none
## that is still drawn has a model over it; no two parts draw the same building, along the seams above all; a near model and
## its far one are switched by the same box; every model named is there and none is left over; lamps hang over the ground and
## light the street from end to end; nothing solid stands in the High Street, and no walkers' line is blocked.
## Prints "TEST roch_join PASS/FAIL (n failed of N checks)".

const WalkGraph = preload("res://scripts/walk_graph.gd")
const KEYS := ["-2_-1", "-2_0", "-1_0"]
const NEARBY := ["-2_-1", "-2_0", "-1_0", "-3_-1", "-3_0", "-2_-2"]
const CELL := 0.75
## The street's middle, bridge to Chatham.
const LINE := [Vector2(-1948, -188), Vector2(-1905, -122), Vector2(-1838, -4), Vector2(-1795, 85), Vector2(-1742, 180), Vector2(-1680, 285),
	Vector2(-1600, 405), Vector2(-1540, 468), Vector2(-1470, 508), Vector2(-1420, 545), Vector2(-1340, 605), Vector2(-1240, 678), Vector2(-1140, 705)]
var failed := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


func _from_street(q: Vector2) -> float:
	var d := INF
	for i in LINE.size() - 1:
		d = minf(d, Geometry2D.get_closest_point_to_segment(q, LINE[i], LINE[i + 1]).distance_to(q))
	return d


func _run() -> void:
	Terrain.setup()
	var parts := {"rochester": LmRochester, "a": LmRochA, "b": LmRochB, "c": LmRochC, "west": LmSvRochWest, "west2": LmSvRochWest2, "east": LmSvRochEast, "east2": LmSvRochEast2, "banks": LmSvBanks, "banks2": LmSvBanks2, "blueboar": LmSvBlueBoar}
	var feats := {}
	for key: String in NEARBY:
		feats[key] = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
	# the levels under St Margaret's Banks are in the map file itself: the tiles round it read that too
	var again: Array = (feats["-2_0"] as Array).duplicate(true)
	LmSvBanks.fix_feats("-2_0", again)
	var moved := 0
	for i in mini(again.size(), feats["-2_0"].size()):
		var e0: Array = feats["-2_0"][i].get("e", [])
		var e1: Array = again[i].get("e", [])
		if e0.size() != e1.size() or range(e0.size()).any(func(k: int) -> bool: return absf(e0[k] - e1[k]) > 0.011) or feats["-2_0"][i].get("p") != again[i].get("p"): moved += 1
	_check(again.size() == feats["-2_0"].size() and moved == 0, "the map file has the street's corrected levels (%d ways of %d, %d would still change)" % [again.size(), feats["-2_0"].size(), moved])
	# a lane that turns back up the hill must not get the lower half's levels (Nags Head Lane lay 9 m deep in a cutting)
	var steep := []
	for f: Dictionary in feats["-2_0"]:
		if not str((f["t"] as Dictionary).get("name", "")) in ["Nags Head Lane", "Leech Court", "Bath Hard Lane", "High Street"] or not (f["t"] as Dictionary).has("highway") or f["t"].highway == "steps": continue
		var p := TileBuilder._pts(f["p"])
		var e: Array = f.get("e", [])
		for i in mini(p.size(), e.size()) - 1:
			var rise := absf(float(e[i + 1]) - float(e[i])) * 0.1
			if rise > 1.0 and rise > 0.3 * p[i].distance_to(p[i + 1]): steep.append("%s %s: %.1f m in %.1f m" % [f["t"].name, p[i], rise, p[i].distance_to(p[i + 1])])
	_check(steep.is_empty(), "no lane of the street jumps up or down %s" % [steep])
	# ---- the lists
	var points := []                     # [point, part]
	for n: String in parts:
		for q: Vector2 in parts[n].SKIP:
			points.append([q, n])
	# a and rochester keep the points of buildings the newer parts have taken over; b and c hold nothing else
	var twice := []
	for i in points.size():
		if points[i][1] in ["rochester", "a", "b", "c"]: continue
		for k in range(i + 1, points.size()):
			if points[k][1] not in ["rochester", "a", "b", "c"] and points[i][1] != points[k][1] and (points[i][0] as Vector2).distance_to(points[k][0]) < 0.05: twice.append("%s %s and %s" % [points[i][0], points[i][1], points[k][1]])
	print("  points in the lists of two parts that draw (a corner two houses share; the roofs below tell): ", twice)
	var hit := {}
	var gone := []
	var kept := []
	for key: String in NEARBY:
		for f: Dictionary in feats[key]:
			if not (f["t"] as Dictionary).has("building"): continue
			var p := TileBuilder._pts(f["p"])
			if p.size() < 3 or _from_street(p[0]) > 130.0: continue
			var by := ""
			for q: Array in points:
				if (q[0] as Vector2).distance_to(p[0]) < 1.5:
					hit[q[0]] = true
					by = q[1]
			var id := "%.1f,%.1f %s %.0f m2" % [p[0].x, p[0].y, f["t"].get("name", f["t"].building), absf(TileBuilder.area(p))]
			if by != "": gone.append([p, id, by])
			elif not LandmarkSets.skipped(p[0]): kept.append([p, id])
	var none := points.filter(func(q: Array) -> bool: return _from_street(q[0]) < 120.0 and not hit.has(q[0]))
	_check(none.is_empty(), "every SKIP point by the street meets a mapped building %s" % [none])
	# ---- built as main.gd builds them
	var root3 := Node3D.new()
	root.add_child(root3)
	var tiles := {}
	var made := []
	for key: String in KEYS:
		var res := TileBuilder.build(feats[key], key)
		LmSvBanks.walk_feats(key, feats[key])
		res["walk"] = WalkGraph.new().build(res, LmRochA.walk_feats(feats[key], key), key)
		LmSvBanks.unlink(res["walk"], key)
		LmRochD.apply(res, feats[key], key)
		LmSvRochWest.apply(res, feats[key], key)
		LmSvRochWest2.apply(res, feats[key], key)
		LmSvBlueBoar.apply(res, key)
		res["heads"] = res.get("heads", []) + LandmarkSets.lamp_heads(key)
		tiles[key] = res
		for src: Array in [["rochester", LmRochester], ["a", LmRochA], ["d", LmRochD], ["west", LmSvRochWest], ["west2", LmSvRochWest2], ["east", LmSvRochEast], ["east2", LmSvRochEast2], ["banks", LmSvBanks], ["banks2", LmSvBanks2], ["blueboar", LmSvBlueBoar], ["chatham", LmChatham]]:
			for c: Callable in src[1].factories(key) + ([Landmarks.eastgate] if key == "-2_0" and src[0] == "rochester" else []):
				var got = c.call()
				for node in (got if got is Array else [got]):
					if not node is Node3D: continue
					node.set_meta("part", src[0])
					root3.add_child(node)
					made.append(node)
	await physics_frame
	await physics_frame
	# ---- roofs seen from above: cell -> {group: height}
	var roofs := {}
	for node: Node3D in made:
		var part: String = node.get_meta("part")
		if part == "d": continue
		for g: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
			if g.visibility_range_begin > 0.0 or g.mesh == null: continue
			var v := g.mesh.get_faces()
			var xf := g.global_transform
			for i in range(0, v.size(), 3):
				var a := xf * v[i]
				var b := xf * v[i + 1]
				var c := xf * v[i + 2]
				var n := (b - a).cross(c - a)
				if absf(n.y) < 0.2 * n.length() or n.length() < 0.02: continue
				var top := maxf(a.y, maxf(b.y, c.y))
				if top < Terrain.height(a.x, a.z) + 2.6 or _from_street(Vector2(a.x, a.z)) > 150.0: continue
				var ta := Vector2(a.x, a.z)
				var tb := Vector2(b.x, b.z)
				var tc := Vector2(c.x, c.z)
				var lo := ta.min(tb).min(tc) / CELL
				var hi := ta.max(tb).max(tc) / CELL
				for y in range(floori(lo.y), ceili(hi.y) + 1):
					for x in range(floori(lo.x), ceili(hi.x) + 1):
						if Geometry2D.point_is_inside_triangle(Vector2(x, y) * CELL, ta, tb, tc):
							(roofs.get_or_add(Vector2i(x, y), {}) as Dictionary)["%s/%s" % [part, node.name]] = top
	var bare := []
	for g: Array in gone:
		var s := _covered(g[0], roofs)
		if s[1] * CELL * CELL < 10.0: continue                 # a bus shelter, drawn as one
		if g[1].begins_with("-1140.8,704.0 yes"): continue     # the lean-to behind the gable house, whose point it shares: grass, as in the survey of banks2
		if s[1] > 6 and s[0] < 0.6 * s[1]: bare.append("%s (%s): %.0f%%" % [g[1], g[2], 100.0 * s[0] / s[1]])
	_check(gone.size() > 200 and bare.is_empty(), "no skipped building is left without a model (%d of them) %s" % [gone.size(), bare])
	var over := []
	for g: Array in kept:
		var s := _covered(g[0], roofs)
		if (s[2] as Dictionary).keys().all(func(w: String) -> bool: return w.begins_with("rochester/")): continue      # as in the game before: castle, register office
		if s[0] * CELL * CELL > maxf(5.0, 0.12 * s[1] * CELL * CELL): over.append("%s: %.0f of %.0f m2 under %s" % [g[1], s[0] * CELL * CELL, s[1] * CELL * CELL, s[2]])
	_check(over.is_empty(), "no building still drawn has a model over it (%d of them) %s" % [kept.size(), over])
	var pairs := {}
	for c: Vector2i in roofs:
		var who: Array = (roofs[c] as Dictionary).keys()
		for i in who.size():
			for k in range(i + 1, who.size()):
				var pr := "%s + %s" % [who[i], who[k]]
				var e: Array = pairs.get_or_add(pr, [0, Vector2(c) * CELL])
				e[0] += 1
	var doubled := []
	for pr: String in pairs:
		var m2: float = pairs[pr][0] * CELL * CELL
		if m2 > 6.0: print("    over one another: %s %.0f m2, first at %s" % [pr, m2, pairs[pr][1]])
		var two := pr.split(" + ")
		if two[0].get_slice("/", 0) == two[1].get_slice("/", 0): continue         # one part's own pieces: eaves, upper floors
		if pr.contains("High Street railway bridge") and pr.contains("viaduct") and m2 < 40.0: continue      # its abutment under the deck
		if m2 > 25.0: doubled.append("%s %.0f m2 at %s" % [pr, m2, pairs[pr][1]])
	_check(doubled.is_empty(), "no two parts draw the same building %s" % [doubled])
	_one_box(made)
	# ---- the files
	var src := ""
	for f in DirAccess.get_files_at("res://scripts"):
		if f.ends_with(".gd"): src += FileAccess.get_file_as_string("res://scripts/" + f)
	var lost := []
	var models := 0
	for f in DirAccess.get_files_at("res://assets/models"):
		if not f.ends_with(".glb"): continue
		var pre := false
		for p: String in ["ra_", "rb_", "rc_", "rs_", "sv_", "sw_", "sx_", "sb_", "s2_"]: pre = pre or f.begins_with(p)
		if not pre: continue
		models += 1
		var stem := f.trim_suffix(".glb").trim_suffix("_far")
		if src.contains(stem): continue
		var ok := false                    # named in two pieces: "sv_re_" + id
		for p: String in ["sv_re_", "sv_re2_", "sv_roch_east_", "sv_roch_east2_", "sv_banks_", "sv_banks2_", "sb_", "sb2_", "s2_", "sx_", "sw_"]:
			if stem.begins_with(p) and src.contains("\"%s\"" % stem.trim_prefix(p)) and src.contains("\"" + p + "\""): ok = true
		if not ok: lost.append(f)
	_check(lost.is_empty(), "no street model without a use (%d of them) %s" % [models, lost])
	# ---- lamps
	var heads := []
	for key: String in KEYS: heads.append_array(tiles[key].heads)
	var astray := []
	for h: Array in heads:
		var p: Vector3 = h[0]
		if _from_street(Vector2(p.x, p.z)) > 60.0: continue
		var up := p.y - Terrain.height(p.x, p.z)
		if up < 1.7 or up > 13.0: astray.append(p.snappedf(0.1))
	_check(astray.is_empty(), "every lamp by the street hangs 1.7 to 13 m over the ground %s" % [astray])
	var dark := []
	var n_at := 0
	for i in LINE.size() - 1:
		var a: Vector2 = LINE[i]
		var b: Vector2 = LINE[i + 1]
		for k in int(a.distance_to(b) / 5.0):
			var q := a.lerp(b, k * 5.0 / a.distance_to(b))
			var best := INF
			for h: Array in heads:
				best = minf(best, Vector2(h[0].x, h[0].z).distance_to(q))
			n_at += 1
			if best > 17.0: dark.append("%s %.0f m" % [q.snappedf(1.0), best])
	_check(dark.is_empty(), "a light within 17 m of every place on the street (%d places) %s" % [n_at, dark])
	# ---- solid things in the High Street, and across the walkers' lines by it
	var space := root.get_world_3d().direct_space_state
	var as_before := [0, 0]
	var in_road := {}
	var n_road := 0
	var bx := BoxShape3D.new()
	bx.size = Vector3(2.0, 1.3, 1.0)
	var q3 := PhysicsShapeQueryParameters3D.new()
	q3.shape = bx
	for key: String in KEYS:
		var segs: PackedFloat32Array = tiles[key].segs
		for o in range(0, segs.size(), TileBuilder.SEG):
			var rd: Array = tiles[key].roads[int(segs[o + 4])]
			var a := Vector2(segs[o], segs[o + 1])
			var b := Vector2(segs[o + 2], segs[o + 3])
			if a.distance_to(b) < 0.3 or rd[2] in ["service", "track"] or _from_street((a + b) * 0.5) > 40.0: continue
			var side := Vector2(-(b - a).y, (b - a).x).normalized()
			for k in maxi(1, int(a.distance_to(b) / 1.0)):
				var t := (k + 0.5) / maxi(1, int(a.distance_to(b) / 1.0))
				for w: float in ([0.0] if rd[0] == "Bath Hard Lane" else [-0.5, 0.5]):      # which goes through the viaduct's arch, one car wide
					var c := a.lerp(b, t) + side * w * maxf(0.0, float(rd[3]) - 2.4)
					q3.transform = Transform3D(Basis(Vector3.UP, atan2(b.x - a.x, b.y - a.y)), Vector3(c.x, lerpf(segs[o + 5], segs[o + 6], t) + 1.25, c.y))
					n_road += 1
					for h: Dictionary in space.intersect_shape(q3, 4):
						if _old_wall(c, 1.6, gone): as_before[0] += 1
						else: in_road["%s in %s" % [_owner(h.collider), rd[0]]] = c.snappedf(0.1)
	_check(n_road > 1500 and in_road.is_empty(), "nothing solid in the streets beyond the mapped walls (%d places; %d on them, as before) %s" % [n_road, as_before[0], in_road])
	var stopped := {}
	var links := 0
	for key: String in KEYS:
		var wg = tiles[key].walk
		for i in wg.pos.size():
			if _from_street(Vector2(wg.pos[i].x, wg.pos[i].z)) > 40.0: continue
			for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
				var o: int = wg.adj[k]
				if o <= i: continue
				links += 1
				var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(wg.pos[i] + Vector3(0, 0.9, 0), wg.pos[o] + Vector3(0, 0.9, 0)))
				if h.is_empty() or absf(h.normal.y) > 0.5: continue        # a step or a slope is walked on
				if _old_wall(Vector2(h.position.x, h.position.z), 0.45, gone): as_before[1] += 1
				else: (stopped.get_or_add(_owner(h.collider), []) as Array).append([Vector2(h.position.x, h.position.z).snappedf(0.01), snappedf(h.position.y, 0.01), snappedf(wg.pos[i].distance_to(wg.pos[o]), 0.1)])
	var n_stop := 0
	for w in stopped: n_stop += (stopped[w] as Array).size()
	print("  walkers' links by the street %d, met by something solid %d: %s" % [links, n_stop, stopped])
	_check(links > 800 and n_stop == 0, "walkers' lines are open beyond the mapped walls (%d of %d stopped; %d on them, as before)" % [n_stop, links, as_before[1]])
	# ---- the feet: the heights kept along a link begin at its own node and end at its neighbour's
	var astep := []
	var n_prof := 0
	for key: String in KEYS:
		var wg = tiles[key].walk
		if wg.adj_prof.size() != wg.adj.size() or wg.adj_pn.size() != wg.adj.size() or wg.adj_k0.size() != wg.adj.size() or wg.adj_k1.size() != wg.adj.size(): astep.append("%s: %d links, heights for %d" % [key, wg.adj.size(), wg.adj_pn.size()])
		for i in wg.pos.size():
			for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
				if wg.adj_pn[k] == 0: continue
				n_prof += 1
				var off := maxf(absf(wg.foot_y(i, k, 0.0) - wg.pos[i].y), absf(wg.foot_y(i, k, 1.0) - wg.pos[wg.adj[k]].y))
				if off > 0.3: astep.append("%s %.1f,%.1f: %.2f m" % [key, wg.pos[i].x, wg.pos[i].z, off])
	_check(n_prof > 1000 and astep.is_empty(), "walkers' feet follow their own link's heights (%d links with heights, %d wrong) %s" % [n_prof, astep.size(), astep.slice(0, 8)])
	root3.queue_free()
	print("TEST roch_join %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	quit(1 if failed > 0 else 0)


## Is q in, or within r of, the outline of a mapped building that a model stands for? The game had its wall there already.
func _old_wall(q: Vector2, r: float, gone: Array) -> bool:
	for g: Array in gone:
		var p: PackedVector2Array = g[0]
		if q.distance_to(p[0]) > 90.0: continue
		if Geometry2D.is_point_in_polygon(q, p): return true
		for i in p.size():
			if Geometry2D.get_closest_point_to_segment(q, p[i], p[(i + 1) % p.size()]).distance_to(q) < r: return true
	return false


func _owner(n: Node) -> String:
	while n != null and not n.has_meta("part"): n = n.get_parent()
	return "?" if n == null else "%s/%s" % [n.get_meta("part"), n.name]


## [cells of an outline that a model covers, all its cells, the models]
func _covered(p: PackedVector2Array, roofs: Dictionary) -> Array:
	var box := Rect2(p[0], Vector2.ZERO)
	for q in p: box = box.expand(q)
	var out := [0, 0, {}]
	for y in range(floori(box.position.y / CELL), ceili(box.end.y / CELL) + 1):
		for x in range(floori(box.position.x / CELL), ceili(box.end.x / CELL) + 1):
			if not Geometry2D.is_point_in_polygon(Vector2(x, y) * CELL, p): continue
			out[1] += 1
			var r: Dictionary = roofs.get(Vector2i(x, y), {})
			if not r.is_empty():
				out[0] += 1
				for w in r: out[2][w] = out[2].get(w, 0) + 1
	return out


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
			if not (g.mesh.resource_path.contains(".glb") or g.visibility_range_begin > 0.0): continue      # paving is laid here, with no far one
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
		if false: print("    %s %s: %d near and %d far, boxes differ %.3f m, switched at %.2f m (differ %.3f), stand out %.2f m" % [node.get_meta("part"), node.name, near.size(), far.size(), worst, near[0].visibility_range_end, gap, out])
		if worst > 0.001 or gap > 0.001 or out > 0.0:
			bad.append("%s: %.3f m apart, distances %.3f m apart, %.2f m out of the box" % [node.name, worst, gap, out])
	_check(pairs >= 18 and bad.is_empty(), "the near and the far of every one of %d models share a box %s" % [pairs, bad])


func _range_box(g: MeshInstance3D) -> AABB:
	return g.custom_aabb if g.custom_aabb.size != Vector3.ZERO else g.mesh.get_aabb()
