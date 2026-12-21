extends SceneTree
## INTEGRATION (road edges flush with the ground, owner's request 4; also in docs/INTEGRATE_OWNER_REQUESTS.md)
##   Nothing in main.gd or any other file has to change: the fitting is inside TileBuilder.build (scripts/
##   tile_builder.gd, _ground -> _fit_ground and _verge_strips; Terrain.mesh_from / collision_from / mesh_height in
##   scripts/terrain.gd). The stitching strips are appended to ground.near's own arrays [vertices, normals, uvs,
##   indices], so main.gd's _prebuild draws them with the terrain material as it is; ground.mid, ground.far and
##   ground.faces (collision) are built from the fitted heights. The build result gains a key "verge" (Array of
##   TileBuilder.VergeLine) that main.gd can ignore.
##   Kill switch: TileBuilder.fit_verges = false gives the old ground (e.g. from a low-quality setting if the extra
##   ~1 s per busy tile on the worker thread ever shows as slower streaming).
##   The outer row of every tile's ground grid keeps the raw survey (the next tile fits it to its own roads only),
##   so the ground near a seam is fitted only from the second row in (5 m).
##   Terrain.height() still returns the raw survey: things placed with it within ~5 m of a road edge can sit up to
##   a few centimetres (rarely up to 1.5 m) off the drawn ground. Terrain.mesh_height(h, i, j, x, z) gives the
##   drawn height for a fitted grid if a placement ever needs it.
## Ground against road edges, over every tile (owner's request 4, 20 Dec 2026).
## Builds each tile with TileBuilder.build, the same code the game runs, and walks every road and footway at ground
## level (TileBuilder.VergeLine, result "verge") every 2 m on both sides. At each station it samples the ground
## the game draws (the near ground mesh, including the verge stitching, where the asphalt mask and the open
## cuttings do not hide it):
##   gap    the ground just beyond the outer edge (the back of the pavement, or the carriageway edge) or in the
##          verge band 0.5 m out is more than 5 cm below the surface edge: a step down, a hole under the edge
##   raised the ground in the verge band is more than 5 cm above the surface edge, or pokes more than 5 cm through
##          a pavement, footway or unmasked road surface
## Left out on purpose: bridges and tunnels (not in the list), stretches the builder gives an embankment, a cutting
## or a retaining wall (Works.structure: road over 0.6 m above the ground or over 0.6 m below it), samples inside
## another road's surface or embankment, inside a building, inside an open cutting, or on another tile.
## Neighbouring bad samples on one side of one road are reported as one spot with its length and worst size.
## Also fails any tile whose ground grid has an outer-row vertex off the survey: those rows are shared with the next
## tile, which fits its own roads only, so both must keep the survey there or the ground parts at the seam.
##   godot --headless --path . --script res://tools/road_terrain_check.gd [-- key key ... --out=path --list=n --all --baseline]
## --baseline: the ground as it was before the fitting (TileBuilder.fit_verges off); --all: a line for every tile.
## Prints totals per tile and overall and "TEST road_terrain_check PASS/FAIL (n failed)"; every spot goes to the
## --out file (default user://road_terrain_check.tsv).

const TOL := 0.05
const STEP := 2.0
const CELL := 10.0
## Spots the ground cannot meet flush, by cause. Each is listed with its reason and does not fail the test.
const REASONS := {
	"two levels": "another road or footway within 2 m of the edge lies more than 5 cm higher or lower: the ground between them slopes from one edge to the other (the stitching strips meet halfway), so it is level with neither",
	"steep": "the survey ground at the centre line or within 3 m of the edge is more than 0.6 m above or below the edge (a path in a hollow or on a causeway, a bank or a drop beside a road) where the builder puts no embankment, cutting or wall: one to model by hand",
	"seam": "within 5 m (one survey cell) of the tile's edge: the edge row keeps the survey in both tiles so their ground meets, and the next tile's ground takes over",
}

var keys: Array = []
var results: Array = []
var out_path := "user://road_terrain_check.tsv"
var list_n := 25
var lock := Mutex.new()


func _init() -> void:
	Terrain.setup()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
		elif a == "--baseline":
			TileBuilder.fit_verges = false
		elif a == "--all":
			pass
		elif a.begins_with("--list="):
			list_n = int(a.substr(7))
		else:
			keys.append(a)
	if keys.is_empty():
		for k in JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/index.json")):
			if FileAccess.file_exists("res://data/tiles/t_%s.json" % k):
				keys.append(k)
	results.resize(keys.size())
	var t0 := Time.get_ticks_msec()
	var task := WorkerThreadPool.add_group_task(_one, keys.size(), -1, true, "road_terrain_check")
	WorkerThreadPool.wait_for_group_task_completion(task)
	var gaps := 0
	var raised := 0
	var gs := 0
	var rs := 0
	var samples := 0
	var broken := 0
	var seam_bad := 0
	var explained := 0
	var spots: Array = []
	for k in keys.size():
		var r: Dictionary = results[k]
		if r.is_empty() or not r.has("done"):
			if not r.has("skip"):
				broken += 1
				print("RTC tile %s: the check did not finish" % keys[k])
			continue
		samples += r.n
		seam_bad += r.seam_bad
		if r.seam_bad > 0:
			print("RTC tile %s: %d edge vertices off the survey: the ground parts from the next tile's there" % [keys[k], r.seam_bad])
		gaps += r.gap_spots
		explained += r.explained
		raised += r.raised_spots
		gs += r.gap_n
		rs += r.raised_n
		spots.append_array(r.spots)
		if r.gap_spots + r.raised_spots > 0 or "--all" in OS.get_cmdline_user_args():
			print("RTC tile %s: %d samples, %d gaps, %d raised bits with no reason; %d explained; bad samples %d gap (worst %.2f m), %d raised (worst %.2f m)" % [keys[k], r.n, r.gap_spots, r.raised_spots, r.explained, r.gap_n, r.gap_worst, r.raised_n, r.raised_worst])
	spots.sort_custom(func(a, b): return a[4] > b[4])
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f:
		f.store_line("kind\ttile\tx\tz\tsize_m\tlength_m\tside\twhere\troad\treason")
		for s in spots:
			f.store_line("%s\t%s\t%.1f\t%.1f\t%.2f\t%.1f\t%d\t%s\t%s\t%s" % [s[0], s[1], s[2], s[3], s[4], s[5], s[6], s[7], s[8], s[9]])
		f.close()
	var reasons := {}
	var listed := 0
	for s in spots:
		reasons[s[9]] = reasons.get(s[9], 0) + 1
		if s[9] == "" and listed < list_n:
			listed += 1
			print("RTC worst: %s %.2f m over %.1f m at (%.1f, %.1f) tile %s, %s, side %d, %s" % [s[0], s[4], s[5], s[2], s[3], s[1], s[7], s[6], s[8]])
	for rk in reasons:
		print("RTC spots %s: %d" % ["with no reason" if rk == "" else "explained, " + REASONS[rk], reasons[rk]])
	print("RTC total: %d tiles, %d samples, %d gaps and %d raised bits over 5 cm with no reason, %d spots explained (%d gap and %d raised samples in all), %d s; spots in %s" % [keys.size(), samples, gaps, raised, explained, gs, rs, (Time.get_ticks_msec() - t0) / 1000, ProjectSettings.globalize_path(out_path)])
	var failed := gaps + raised + broken + seam_bad
	print("TEST road_terrain_check %s (%d failed)" % ["PASS" if failed == 0 else "FAIL", failed])
	quit(0 if failed == 0 else 1)


func _one(idx: int) -> void:
	var key: String = keys[idx]
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
	if not data is Array:
		lock.lock()
		results[idx] = {"skip": true}
		lock.unlock()
		return
	var res := TileBuilder.build(data, key)
	var r := check(key, data, res)
	r["done"] = true
	lock.lock()
	results[idx] = r
	lock.unlock()


## The check on one built tile. Static so the unit test can run it on a made-up tile.
static func check(key: String, feats: Array, res: Dictionary) -> Dictionary:
	var out := {"n": 0, "seam_bad": 0, "explained": 0, "gap_spots": 0, "raised_spots": 0, "gap_n": 0, "raised_n": 0, "gap_worst": 0.0, "raised_worst": 0.0, "spots": []}
	var gd: Dictionary = res.get("ground", {})
	var lines: Array = res.get("verge", [])
	if gd.is_empty() or lines.is_empty():
		return out
	var ij := key.split("_")
	var ox := int(ij[0]) * 1000.0
	var oz := int(ij[1]) * 1000.0
	var g := Ground.new(gd, ox, oz)
	# the tile's outer rows must keep the survey, which the next tile's grid has there too, or the two part at the seam
	var raw := Terrain.tile(int(ij[0]), int(ij[1]))
	var m := Terrain.n
	if raw.size() == m * m:
		for k in m * m:
			var gx := k % m
			var gz := k / m
			if (gx == 0 or gz == 0 or gx == m - 1 or gz == m - 1) and absf(g.v[k].y - raw[k]) > 1e-3:
				out.seam_bad += 1
	var cuts: PackedFloat32Array = res.get("cuts", PackedFloat32Array())
	# buildings: the ground inside them is not seen
	var bgrid := {}
	for f in feats:
		var t: Dictionary = f.get("t", {})
		if not t.has("building") or t.has("highway"):
			continue
		var ring := TileBuilder._pts(f["p"])
		if ring.size() < 3:
			continue
		var bb := Rect2(ring[0], Vector2.ZERO)
		for q in ring:
			bb = bb.expand(q)
		TileBuilder._grid_add(bgrid, bb.position.x, bb.position.y, bb.end.x, bb.end.y, ring)
	# what the builder puts along every stretch (0 plain, 1 embankment, 2 cutting) and how far it reaches
	var index := TileBuilder.VergeIndex.new(lines)
	var kinds: Array = index.kinds
	var rect := Rect2(ox, oz, 1000.0, 1000.0)
	for li in lines.size():
		var l: TileBuilder.VergeLine = lines[li]
		for side: int in [-1, 1]:
			var run: Array = []   # the spot being followed along this side: [kind, worst, start, last, where]
			for i in l.p.size() - 1:
				var a := l.p[i]
				var b := l.p[i + 1]
				var L := a.distance_to(b)
				if L < 0.5 or kinds[li][i] != 0:
					run = _close(run, out, key, side, l)
					continue
				var u := (b - a) / L
				var nrm: Vector2 = Vector2(-u.y, u.x) * float(side)
				var outer: float = l.outer.x if side < 0 else l.outer.y
				var y_edge := l.y_out if outer > l.half + 0.01 else l.y_in
				var n := maxi(1, int(L / STEP))
				for s in n:
					var along := (s + 0.5) * L / n
					var c := a + u * along
					var hc := lerpf(l.h[i], l.h[i + 1], along / L)
					var worst := 0.0
					var what := ""
					var where := ""
					# the edge and the verge band beyond it
					# Where another road or footway comes within a metre of the verge sample the ground between them is a
					# slope from one edge to the other, level with neither: only the edge is held to 5 cm there. Where it
					# comes within 0.3 m of the edge itself the two surfaces meet in a step (a kerb), with no ground
					# between them to measure; where another surface lies over the edge (a footway mapped on top of the
					# road's own pavement) the ground meets that one instead.
					var kerb := index.near_other(li, c + nrm * outer, 0.3) or index.covered(li, i, c + nrm * (outer - 0.05), true)
					var shared := kerb or index.near_other(li, c + nrm * (outer + 0.5), 1.0)
					for off in [outer + 0.05, outer + 0.5]:
						if (shared and off > outer + 0.1) or kerb:
							continue
						var q: Vector2 = c + nrm * off
						if not rect.has_point(q) or g.hidden(q) or _in_cuts(cuts, q) or index.covered(li, i, q) or _in_building(bgrid, q):
							continue
						out.n += 1
						var d: float = g.height(q) - (hc + y_edge)
						if absf(d) > TOL and absf(d) > absf(worst):
							worst = d
							where = "edge" if off < outer + 0.1 else "verge"
					# through the surface where the ground is drawn under it: pavement, footway, unmasked road
					var inner: Array = []
					if outer > l.half + 0.5:
						inner.append([outer - 0.4, l.y_out, "pavement"])
					if not l.masked:
						inner.append([l.half * 0.5, l.y_in, "footway" if l.foot else "surface"])
					for e in inner:
						var q: Vector2 = c + nrm * float(e[0])
						if not rect.has_point(q) or g.hidden(q) or _in_cuts(cuts, q) or _in_building(bgrid, q) or index.covered(li, i, q):
							continue
						out.n += 1
						var d: float = g.height(q) - (hc + float(e[1]))
						if d > TOL and d > absf(worst):
							worst = d
							where = e[2]
					if worst == 0.0:
						run = _close(run, out, key, side, l)
						continue
					what = "gap" if worst < 0.0 else "raised"
					if what == "gap":
						out.gap_n += 1
						out.gap_worst = maxf(out.gap_worst, -worst)
					else:
						out.raised_n += 1
						out.raised_worst = maxf(out.raised_worst, worst)
					if not run.is_empty() and (run[0] != what or (run[3] as Vector2).distance_to(c) > STEP * 1.6):
						run = _close(run, out, key, side, l)
					if run.is_empty():
						run = [what, absf(worst), c, c, where, c + nrm * outer, _reason(index, rect, li, i, c, nrm, outer, hc + y_edge)]
					else:
						if absf(worst) > run[1]:
							run[1] = absf(worst)
							run[4] = where
							run[5] = c + nrm * outer
							run[6] = _reason(index, rect, li, i, c, nrm, outer, hc + y_edge)
						run[3] = c
			_close(run, out, key, side, l)
	return out


static func _close(run: Array, out: Dictionary, key: String, side: int, l: TileBuilder.VergeLine) -> Array:
	if run.is_empty():
		return []
	var at: Vector2 = run[5]
	var length: float = (run[2] as Vector2).distance_to(run[3]) + STEP
	(out.spots as Array).append([run[0], key, at.x, at.y, run[1], length, side, run[4], l.name, run[6]])
	if run[6] != "":
		out.explained += 1
	elif run[0] == "gap":
		out.gap_spots += 1
	else:
		out.raised_spots += 1
	return []


## Why a bad sample cannot be flush, as a REASONS key, or "".
static func _reason(index: TileBuilder.VergeIndex, rect: Rect2, li: int, si: int, c: Vector2, nrm: Vector2, outer: float, top: float) -> String:
	var e := c + nrm * outer
	if not rect.grow(-Terrain.res).has_point(e):
		return "seam"
	var cands := index.candidates(li, si, outer + 2.5)
	if not cands.is_empty():
		for off in [0.05, 0.5, 1.0, 1.5, 2.0]:
			var ed := index.edge_in(cands, e + nrm * float(off), Vector2(INF, INF))
			if ed.z > 0.0 or (ed.x <= 2.0 - float(off) and absf(ed.y - top) > TOL):
				return "two levels"
	for off in [-outer, 0.5, 1.0, 2.0, 3.0]:
		var q: Vector2 = e + nrm * float(off)
		if absf(Terrain.height(q.x, q.y) - top) > 0.6:
			return "steep"
	return ""


static func _in_cuts(cuts: PackedFloat32Array, q: Vector2) -> bool:
	for i in range(0, cuts.size(), 5):
		var p := Geometry2D.get_closest_point_to_segment(q, Vector2(cuts[i], cuts[i + 1]), Vector2(cuts[i + 2], cuts[i + 3]))
		if p.distance_to(q) < cuts[i + 4]:
			return true
	return false


static func _in_building(bgrid: Dictionary, q: Vector2) -> bool:
	return TileBuilder._in_building(bgrid, q)


## The ground as the game draws it near the camera: the 5 m grid of the near mesh, and any stitching triangles
## appended after the grid and its skirts (the highest surface wins), with the asphalt mask's holes.
class Ground:
	var v: PackedVector3Array
	var m := 201
	var ox := 0.0
	var oz := 0.0
	var mask: Image = null
	var extra := {}   # 2 m cells -> triangle start indices (into idx) of the stitching
	var idx: PackedInt32Array

	func _init(gd: Dictionary, x0: float, z0: float) -> void:
		var near: Array = gd["near"]
		v = near[0]
		idx = near[3]
		ox = x0
		oz = z0
		m = Terrain.n
		mask = gd.get("asphalt", null)
		# grid triangles, then the skirts (4 sides of m, two triangles per step); anything after is stitching
		var grid_tris := (m - 1) * (m - 1) * 2
		var skirt_tris := (4 * m - 1) * 2
		for t in range((grid_tris + skirt_tris) * 3, idx.size(), 3):
			var a := v[idx[t]]
			var b := v[idx[t + 1]]
			var c := v[idx[t + 2]]
			for cx in range(floori(minf(a.x, minf(b.x, c.x)) / 2.0), floori(maxf(a.x, maxf(b.x, c.x)) / 2.0) + 1):
				for cz in range(floori(minf(a.z, minf(b.z, c.z)) / 2.0), floori(maxf(a.z, maxf(b.z, c.z)) / 2.0) + 1):
					var k := Vector2i(cx, cz)
					if not extra.has(k):
						extra[k] = PackedInt32Array()
					extra[k].append(t)

	func hidden(q: Vector2) -> bool:
		if mask == null:
			return false
		var px := clampi(int((q.x - ox) * 2.0), 0, mask.get_width() - 1)
		var pz := clampi(int((q.y - oz) * 2.0), 0, mask.get_height() - 1)
		return mask.get_pixel(px, pz).r > 0.5

	func height(q: Vector2) -> float:
		var fx := (q.x - ox) / Terrain.res
		var fz := (q.y - oz) / Terrain.res
		var a := clampi(floori(fx), 0, m - 2)
		var b := clampi(floori(fz), 0, m - 2)
		var tx := clampf(fx - a, 0.0, 1.0)
		var tz := clampf(fz - b, 0.0, 1.0)
		var k := b * m + a
		var y := 0.0
		# the mesh splits each cell along the diagonal from (a + 1, b) to (a, b + 1)
		if tx + tz <= 1.0:
			y = v[k].y + tx * (v[k + 1].y - v[k].y) + tz * (v[k + m].y - v[k].y)
		else:
			y = v[k + m + 1].y + (1.0 - tx) * (v[k + m].y - v[k + m + 1].y) + (1.0 - tz) * (v[k + 1].y - v[k + m + 1].y)
		var st := strip_height(q)
		return y if is_nan(st) else maxf(y, st)

	## Height of the highest stitching triangle over q, NAN where there is none.
	func strip_height(q: Vector2) -> float:
		var y := NAN
		var cell = extra.get(Vector2i(floori(q.x / 2.0), floori(q.y / 2.0)))
		if cell != null:
			for t in cell:
				var p0 := v[idx[t]]
				var p1 := v[idx[t + 1]]
				var p2 := v[idx[t + 2]]
				var bc := _bary(q, p0, p1, p2)
				if bc.x >= -1e-4 and bc.y >= -1e-4 and bc.z >= -1e-4:
					var ys := p0.y * bc.x + p1.y * bc.y + p2.y * bc.z
					y = ys if is_nan(y) else maxf(y, ys)
		return y

	static func _bary(q: Vector2, p0: Vector3, p1: Vector3, p2: Vector3) -> Vector3:
		var a := Vector2(p0.x, p0.z)
		var b := Vector2(p1.x, p1.z)
		var c := Vector2(p2.x, p2.z)
		var den := (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
		if absf(den) < 1e-9:
			return Vector3(-1, -1, -1)
		var w0 := ((b.y - c.y) * (q.x - c.x) + (c.x - b.x) * (q.y - c.y)) / den
		var w1 := ((c.y - a.y) * (q.x - c.x) + (a.x - c.x) * (q.y - c.y)) / den
		return Vector3(w0, w1, 1.0 - w0 - w1)
