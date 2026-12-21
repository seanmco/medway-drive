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
	# a street raised off the survey running over the tile's west edge: the edge row keeps the survey, which the
	# next tile's grid also has there, so the two meet with no step
	var cross := []
	for k in 8:
		cross.append(Vector2(985.0 + k * 6.0, 300.0 + k * 0.5))
	var seam_data := [way({"highway": "residential", "name": "Seam Street"}, cross, 0.4)]
	var sb: Dictionary = TileBuilder.build(seam_data, KEY)
	var sv: PackedVector3Array = sb.ground.near[0]
	var edge_bad := 0
	var inner_moved := 0
	for gz in m:
		for gx in m:
			var k := gz * m + gx
			var d := absf(sv[k].y - raw[k])
			if gx == 0 or gz == 0 or gx == m - 1 or gz == m - 1:
				if d > 1e-4:
					edge_bad += 1
			elif d > 0.1:
				inner_moved += 1
	check("seam_rows_keep_survey", edge_bad == 0, str(edge_bad))
	check("seam_street_still_fitted", inner_moved > 0, str(inner_moved))
	var sf: PackedVector3Array = sb.ground.faces
	var cbad := 0
	for k in sf.size():
		if (absf(sf[k].x - 1000.0) < 0.01 or absf(sf[k].x - 2000.0) < 0.01 or absf(sf[k].z) < 0.01 or absf(sf[k].z - 1000.0) < 0.01) and absf(sf[k].y - Terrain.height(sf[k].x, sf[k].z)) > 1e-3:
			cbad += 1
	check("seam_collision_keeps_survey", cbad == 0, str(cbad))
	print("TEST road_terrain %s (%d failed)" % ["PASS" if failed == 0 else "FAIL", failed])
	quit(1 if failed else 0)
