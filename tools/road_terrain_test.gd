extends SceneTree
## Headless test of the ground fitting at road edges (TileBuilder._fit_ground, _verge_strips; owner's request 4).
## Builds a made-up tile on real survey ground: one residential street with pavements laid 0.3 m above the ground,
## and one footway sunk 0.3 m below it, nothing else. Before the fitting the check must find gaps along the street
## and raised ground through the footway; after it, none without a reason, and the stitching must be sound.
##   godot --headless --path . --script res://tools/road_terrain_test.gd
## Prints "TEST road_terrain PASS/FAIL (n failed)".

const KEY := "1_0"
var failed := 0


func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		failed += 1
	print("  %s %s %s" % ["ok  " if ok else "FAIL", name, detail])


func way(tags: Dictionary, pts: Array, lift: float) -> Dictionary:
	var p := []
	var e := []
	for q: Vector2 in pts:
		p.append(roundi(q.x * 10.0))
		p.append(roundi(q.y * 10.0))
		e.append(roundi((Terrain.height(q.x, q.y) + lift) * 10.0))
	return {"t": tags, "p": p, "e": e}


func feats() -> Array:
	# a straight street and a footway well clear of it, in open ground of tile 1_0
	var street := []
	for k in 9:
		street.append(Vector2(1400.0 + k * 10.0, 520.0 + k * 1.5))
	var path := []
	for k in 7:
		path.append(Vector2(1410.0 + k * 9.0, 470.0 - k * 2.0))
	return [way({"highway": "residential", "name": "Test Street"}, street, 0.3),
		way({"highway": "footway", "name": "Test Path"}, path, -0.3)]


func _init() -> void:
	Terrain.setup()
	var Chk = load("res://tools/road_terrain_check.gd")
	var data := feats()
	TileBuilder.fit_verges = false
	var before: Dictionary = TileBuilder.build(data, KEY)
	var rb: Dictionary = Chk.check(KEY, data, before)
	TileBuilder.fit_verges = true
	var after: Dictionary = TileBuilder.build(data, KEY)
	var ra: Dictionary = Chk.check(KEY, data, after)
	print("TEST road_terrain: before %d gaps, %d raised; after %d gaps, %d raised, %d explained" % [rb.gap_spots, rb.raised_spots, ra.gap_spots, ra.raised_spots, ra.explained])
	check("verge_lines_recorded", (after.verge as Array).size() == 2, str((after.verge as Array).size()))
	var street: TileBuilder.VergeLine = after.verge[0]
	check("street_has_pavements", is_equal_approx(street.outer.x, street.half + 2.0) and is_equal_approx(street.outer.y, street.half + 2.0), str(street.outer))
	check("baseline_finds_gaps", rb.gap_spots > 0, str(rb.gap_spots))
	check("baseline_finds_raised", rb.raised_spots > 0, str(rb.raised_spots))
	check("fitted_no_gaps", ra.gap_spots == 0, str(ra.gap_spots))
	check("fitted_no_raised", ra.raised_spots == 0, str(ra.raised_spots))
	check("fitted_nothing_excused", ra.explained == 0, str(ra.explained))
	check("fitted_samples_taken", ra.n > 200, str(ra.n))
	# the stitching: strips appended after the grid and its skirts, with UVs that match the ground's
	var near: Array = after.ground.near
	var v: PackedVector3Array = near[0]
	var uv: PackedVector2Array = near[2]
	var idx: PackedInt32Array = near[3]
	var m := Terrain.n
	var grid_idx := ((m - 1) * (m - 1) * 2 + (4 * m - 1) * 2) * 3
	var base_v := m * m + 8 * m
	check("strips_added", idx.size() > grid_idx and v.size() > base_v, "%d indices, %d vertices" % [idx.size() - grid_idx, v.size() - base_v])
	check("arrays_match", v.size() == uv.size() and v.size() == (near[1] as PackedVector3Array).size() and idx.size() % 3 == 0)
	var uv_bad := 0
	for k in range(base_v, v.size()):
		if not uv[k].is_equal_approx(Vector2((v[k].x - 1000.0) / 1000.0, (v[k].z - 0.0) / 1000.0)):
			uv_bad += 1
	check("strip_uvs_follow_ground", uv_bad == 0, str(uv_bad))
	var idx_bad := 0
	for k in range(grid_idx, idx.size()):
		if idx[k] < base_v or idx[k] >= v.size():
			idx_bad += 1
	check("strip_indices_own_vertices", idx_bad == 0, str(idx_bad))
	# collision ground under the carriageway stays below the road's own collision surface (road + 0.04)
	var faces: PackedVector3Array = after.ground.faces
	var worst := -INF
	for k in faces.size():
		var q := Vector2(faces[k].x, faces[k].z)
		for i in street.p.size() - 1:
			var a := street.p[i]
			var b := street.p[i + 1]
			var t := clampf((q - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			if (a + (b - a) * t).distance_to(q) < street.half - 0.1 and t > 0.0 and t < 1.0:
				worst = maxf(worst, faces[k].y - lerpf(street.h[i], street.h[i + 1], t))
	check("collision_under_road", worst < 0.04, "%.3f" % worst)
	# the raw survey is untouched (the fitting works on a copy)
	var raw := Terrain.tile(1, 0)
	var p0 := street.p[4]
	check("survey_untouched", absf(Terrain.height(p0.x, p0.y) - (street.h[4] - 0.3)) < 0.06)
	# away from every road the ground is the survey's
	var far := Vector2(1900.0, 900.0)
	check("far_ground_unchanged", absf(Terrain.mesh_height(raw, 1, 0, far.x, far.y) - Chk.Ground.new(after.ground, 1000.0, 0.0).height(far)) < 0.001)
	# the stitching faces up as the grid does on both sides of every line (the terrain shader is double-sided and
	# turns a back face's normal down)
	var g0 := signf(((v[idx[1]] - v[idx[0]]).cross(v[idx[2]] - v[idx[0]])).y)
	var wrong := 0
	for k in range(grid_idx, idx.size(), 3):
		var y := ((v[idx[k + 1]] - v[idx[k]]).cross(v[idx[k + 2]] - v[idx[k]])).y
		if absf(y) > 1e-6 and signf(y) != g0:
			wrong += 1
	check("strips_face_up", wrong == 0, "%d of %d reversed" % [wrong, (idx.size() - grid_idx) / 3])
	# a street raised off the survey running over the tile's west edge, which the map keeps in this tile's file only:
	# both tiles fit their shared row to it, to the same heights, and each draws its half of the stitching strips
	var cross := []
	for k in 8:
		cross.append(Vector2(985.0 + k * 6.0, 300.0 + k * 0.5))
	var seam_data := [way({"highway": "residential", "name": "Seam Street"}, cross, 0.4)]
	TileBuilder._bx_cache.clear()
	TileBuilder._bx_tile("0_0", [])   # the next tile has nothing of its own
	var sb: Dictionary = TileBuilder.build(seam_data, KEY)
	var west: Dictionary = TileBuilder.build([], "0_0")
	var sv: PackedVector3Array = sb.ground.near[0]
	var wv: PackedVector3Array = west.ground.near[0]
	var edge_bad := 0
	var edge_moved := 0
	for gz in m:
		if absf(sv[gz * m].y - wv[gz * m + m - 1].y) > 1e-5:
			edge_bad += 1
		if absf(sv[gz * m].y - raw[gz * m]) > 0.1:
			edge_moved += 1
	check("seam_rows_agree", edge_bad == 0, str(edge_bad))
	check("seam_row_fitted", edge_moved > 0, str(edge_moved))
	var lo_e := {}
	var lo_w := {}
	for f in [[sb, lo_e], [west, lo_w]]:
		# (the grid's own triangles, first in the list: the strips follow)
		for q: Vector3 in (f[0].ground.faces as PackedVector3Array).slice(0, (m - 1) * (m - 1) * 6):
			if absf(q.x - 1000.0) < 0.01:
				f[1][roundi(q.z)] = q.y
	var cbad := 0
	for z in lo_e:
		if absf(lo_e[z] - lo_w.get(z, INF)) > 1e-5:
			cbad += 1
	check("seam_collision_agrees", lo_e.size() == m and cbad == 0, "%d of %d" % [cbad, lo_e.size()])
	# no strip reaches over the edge, and the two halves lie at the same height on it, right across the verge
	var over := 0
	for part in [[sb, 1000.0, 2000.0], [west, 0.0, 1000.0]]:
		var pv: PackedVector3Array = part[0].ground.near[0]
		var pi: PackedInt32Array = part[0].ground.near[3]
		for k in range(grid_idx, pi.size()):
			if pv[pi[k]].x < part[1] - 1e-3 or pv[pi[k]].x > part[2] + 1e-3:
				over += 1
	check("seam_strips_cut_on_edge", over == 0, str(over))
	var ge = Chk.Ground.new(sb.ground, 1000.0, 0.0)
	var gw = Chk.Ground.new(west.ground, 0.0, 0.0)
	var sl: TileBuilder.VergeLine = sb.verge[0]
	var worst_step := 0.0
	var looked := 0
	for side: float in [-1.0, 1.0]:
		for k in 8:
			var z := 301.25 + side * (sl.outer.x + 0.03 + k * 0.25)
			var a: float = ge.strip_height(Vector2(1000.001, z))
			var b: float = gw.strip_height(Vector2(999.999, z))
			if is_nan(a) != is_nan(b):
				worst_step = INF
			elif not is_nan(a):
				looked += 1
				worst_step = maxf(worst_step, absf(a - b))
	check("seam_strips_meet", looked >= 10 and worst_step < 0.005, "%d places, %.4f m" % [looked, worst_step])
	var rs: Dictionary = Chk.check(KEY, seam_data, sb)
	var rw: Dictionary = Chk.check("0_0", [], west)
	check("seam_street_flush_both_sides", rs.gap_spots + rs.raised_spots + rs.explained + rw.gap_spots + rw.raised_spots == 0, "%s %s" % [rs.spots, rw.spots.slice(0, 3)])
	check("seam_neighbour_walked", rw.n > 10, str(rw.n))
	# feet and wheels stand on the strips: the collision ground 0.3 m and 1 m beyond the street's edge is the drawn one
	var gr = Chk.Ground.new(after.ground, 1000.0, 0.0)
	var stand := 0.0
	var off_drawn := 0.0
	var drawn: RefCounted = TileBuilder.Drawn.make(1, 0, after.verge)
	for i in range(1, street.p.size() - 2):
		var c := (street.p[i] + street.p[i + 1]) * 0.5
		var u := (street.p[i + 1] - street.p[i]).normalized()
		for off: float in [-1.0, -0.3, 0.3, 1.0]:
			var q := c + Vector2(-u.y, u.x) * (off + signf(off) * street.outer.x)
			var top := -INF
			for k in range(0, faces.size(), 3):
				if absf(faces[k].x - q.x) < 8.0 and absf(faces[k].z - q.y) < 8.0:
					var bc: Vector3 = Chk.Ground._bary(q, faces[k], faces[k + 1], faces[k + 2])
					if minf(bc.x, minf(bc.y, bc.z)) >= -1e-4:
						top = maxf(top, faces[k].y * bc.x + faces[k + 1].y * bc.y + faces[k + 2].y * bc.z)
			stand = maxf(stand, absf(top - gr.height(q)))
			off_drawn = maxf(off_drawn, absf(drawn.height(q.x, q.y) - gr.height(q)))
	check("collision_on_the_drawn_verge", stand < 0.06, "%.3f" % stand)
	check("drawn_height_is_the_drawn_ground", off_drawn < 0.05, "%.3f" % off_drawn)
	# the ground stops under a road's own edge on both sides, whichever way it runs: no open slot beside it, no ground on it
	var slot := 0
	for dir: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(0.8, 0.6), Vector2(-0.6, 0.8)]:
		var a := Vector2(500.13, 500.37)
		var mg := {"asphalt": TileBuilder._asphalt_mask([[PackedVector2Array([a, a + dir * 40.0]), 6.5]], Vector2.ZERO), "near": after.ground.near}
		var g2 = Chk.Ground.new(mg, 0.0, 0.0)
		for s in range(2, 38):
			for sd: float in [-1.0, 1.0]:
				var e := a + dir * s
				var nv := Vector2(-dir.y, dir.x) * sd
				if g2.hidden(e + nv * 3.3) or not g2.hidden(e + nv * 3.1):
					slot += 1
	check("asphalt_mask_ends_at_the_edge", slot == 0, str(slot))
	print("TEST road_terrain %s (%d failed)" % ["PASS" if failed == 0 else "FAIL", failed])
	quit(1 if failed else 0)
