extends SceneTree
## INTEGRATION (road edges flush with the ground, owner's request 4; also in docs/INTEGRATE_OWNER_REQUESTS.md)
##   Nothing in main.gd or any other file has to change: the fitting is inside TileBuilder.build (scripts/
##   tile_builder.gd, _ground -> _fit_ground and _verge_strips; Terrain.mesh_from / collision_from / mesh_height in
##   scripts/terrain.gd). The stitching strips are appended to ground.near's own arrays [vertices, normals, uvs,
##   indices], so main.gd's _prebuild draws them with the terrain material as it is; ground.mid, ground.far and
##   ground.faces (collision) are built from the fitted heights. The build result gains a key "verge" (Array of
##   TileBuilder.VergeLine) that main.gd can ignore.
##   Kill switch: TileBuilder.fit_verges = false gives the old ground (e.g. from a low-quality setting if the extra
##   ~1.5 s per busy tile on the worker thread ever shows as slower streaming; about 1 s before 2.0.1).
##   2.0.1: the fitted grid lies 4.5 cm under the edges it meets (TileBuilder.VG_DROP, 2 cm before) with the strips
##   covering the step, and a vertex up to 7.7 m from an edge is held down to it (5 m before). The ground mesh's
##   "asphalt" image keeps a second channel on tiles with a paved town centre (TileBuilder._asphalt_mask): main.gd
##   passes the image to the terrain material as before.
##   The rows of the ground grid two tiles share are fitted in both, to the roads of both (TileBuilder.VG_NEAR), and
##   each draws its half of a stitching strip that crosses the edge, cut exactly on it.
##   Terrain.height() still returns the raw survey: things placed with it within ~8 m of a road edge can sit up to
##   1.5 m off the drawn ground. Terrain.ground(x, z) gives the drawn height (grid, strips and road surfaces) of any
##   tile that has been built, the survey's elsewhere: use it to stand things on the ground.
##   ground.faces (collision) holds the stitching strips too, not only the 5 m grid (2.0.1).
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
## Neighbouring bad samples on one side of one road are reported as one spot with its length and worst size, at
## the worst sample's own position (x, z in the --out file).
## A pavement is measured against its edge as drawn (Flat.verge mitres it from point to point of the line, so on a
## bend the edge and its heights lie inside the square offset of the centre line); a carriageway or a footway
## against the square offset, which is how Flat.ribbon draws it.
## 2.0.1: every spot also carries its cause ("grid above": the 5 m grid itself stands over the surface; "strip
## above": a stitching strip does; "no strip": the ground is low where no strip covers it; "strip low": under a
## strip that is itself low), and the spots with no reason are counted by cause at the end, so they can be
## fixed a cause at a time. New reasons: "bend", "bank" and "grade" (REASONS).
## The next tiles' roads that reach over the edge count as this tile's do (ground.verge): the ground beside them is
## walked too, up to the edge, and a spot under one of them is not taken for open ground.
## Also fails any two tiles (of those built) whose ground grids differ on the row they share: the ground would part.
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
	"bend": "inside a bend of the same road or path, where the stretch round the corner lies more than 4.5 cm higher or lower beside this spot (the strip itself lies a few millimetres under its edge) (a steep path turning, its two surfaces lapping over each other at different heights): the ground keeps each stretch's own height up to the line halfway between them, so past that line it is level with the other stretch",
	"bank": "a corner of the 5 m ground cell the spot lies in is surveyed more than 1.5 m above or below the edge (a bank, a wall or a drop a few metres off, or a road at another level): the fitting leaves ground that far from the edge's height alone, and a 5 m grid cannot turn from one to the other inside one cell",
	"grade": "the road or path itself climbs or falls more than 1 in 8 here or on the next stretch (steps, a ramp, a path up a bank) and no other reason applies: the ground beside it is a 5 m grid held to the line's height at the nearest point of each vertex, and where so steep a profile bends or ends the grid between two vertices cannot stay within 5 cm of it",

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
	var seam_pairs := 0
	var t0 := Time.get_ticks_msec()
	var task := WorkerThreadPool.add_group_task(_one, keys.size(), -1, true, "road_terrain_check")
	WorkerThreadPool.wait_for_group_task_completion(task)
	# the rows two tiles share must be the same in both
	var edges := {}
	for k in keys.size():
		if (results[k] as Dictionary).has("rows"):
			edges[keys[k]] = results[k].rows
	for k in keys.size():
		var r: Dictionary = results[k]
		if not r.has("rows"):
			continue
		var ij: PackedStringArray = String(keys[k]).split("_")
		for side in 2:
			var other = edges.get("%d_%d" % [int(ij[0]) + 1 - side, int(ij[1]) + side])
			if other == null:
				continue
			seam_pairs += 1
			var mine: PackedFloat32Array = r.rows[1 + side * 2]
			var its: PackedFloat32Array = other[side * 2]
			for v in mine.size():
				if absf(mine[v] - its[v]) > 1e-3:
					r.seam_bad += 1
					r.seam_worst = maxf(r.seam_worst, absf(mine[v] - its[v]))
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
			print("RTC tile %s: %d edge vertices off the next tile's (worst %.3f m): the ground parts there" % [keys[k], r.seam_bad, r.seam_worst])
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
		f.store_line("kind\ttile\tx\tz\tsize_m\tlength_m\tside\twhere\troad\treason\tcause\town_edge_m\toutside_m")
		for s in spots:
			f.store_line("%s\t%s\t%.1f\t%.1f\t%.2f\t%.1f\t%d\t%s\t%s\t%s\t%s\t%.2f\t%.2f" % [s[0], s[1], s[2], s[3], s[4], s[5], s[6], s[7], s[8], s[9], s[10], s[11], s[12]])
		f.close()
	var reasons := {}
	var causes := {}
	var listed := 0
	for s in spots:
		reasons[s[9]] = reasons.get(s[9], 0) + 1
		if s[9] == "":
			var ck: String = "%s, %s, %s" % [s[0], s[7], s[10]]
			causes[ck] = causes.get(ck, 0) + 1
		if s[9] == "" and listed < list_n:
			listed += 1
			print("RTC worst: %s %.2f m over %.1f m at (%.1f, %.1f) tile %s, %s, side %d, %s" % [s[0], s[4], s[5], s[2], s[3], s[1], s[7], s[6], s[8]])
	for rk in reasons:
		print("RTC spots %s: %d" % ["with no reason" if rk == "" else "explained, " + REASONS[rk], reasons[rk]])
	for ck in causes:
		print("RTC cause of spots with no reason: %s: %d" % [ck, causes[ck]])
	print("RTC total: %d tiles, %d samples, %d gaps and %d raised bits over 5 cm with no reason, %d spots explained (%d gap and %d raised samples in all), %d s; spots in %s" % [keys.size(), samples, gaps, raised, explained, gs, rs, (Time.get_ticks_msec() - t0) / 1000, ProjectSettings.globalize_path(out_path)])
	var beside := 0
	var between := 0
	for s in spots:
		if s[11] == 0.0:
			beside += 1
		elif s[12] == 0.0:
			between += 1
	print("RTC of all %d spots: %d with the ground flush with a nearer edge than the one measured from, %d on a slope between two edges at different heights within 1 m, %d neither (a hole or a lump)" % [spots.size(), beside, between, spots.size() - beside - between])
	print("RTC seams: %d pairs of tiles compared, %d shared vertices differ" % [seam_pairs, seam_bad])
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
	var out := {"n": 0, "seam_bad": 0, "seam_worst": 0.0, "explained": 0, "gap_spots": 0, "raised_spots": 0, "gap_n": 0, "raised_n": 0, "gap_worst": 0.0, "raised_worst": 0.0, "spots": []}
	var gd: Dictionary = res.get("ground", {})
	var lines: Array = gd.get("verge", [])
	if lines.is_empty():
		lines = res.get("verge", [])
	if gd.is_empty() or lines.is_empty():
		return out
	var ij := key.split("_")
	var ox := int(ij[0]) * 1000.0
	var oz := int(ij[1]) * 1000.0
	var g := Ground.new(gd, ox, oz)
	# the tile's outer rows (west, east, north, south), for comparing with the next tiles'
	var m := Terrain.n
	out["rows"] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	for k in m:
		out.rows[0].append(g.v[k * m].y)
		out.rows[1].append(g.v[k * m + m - 1].y)
		out.rows[2].append(g.v[k].y)
		out.rows[3].append(g.v[(m - 1) * m + k].y)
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
				var pav := outer > l.half + 0.01
				var y_edge := l.y_out if pav else l.y_in
				# a pavement is drawn mitred from point to point of the line (Flat.verge), so on a bend its edge and
				# its heights lie where that puts them, not square to the centre line: measure against what is drawn
				var e0: Array = TileBuilder._strip_end(l, i, false, float(side), nrm, outer, y_edge, pav) if pav else []
				var e1: Array = TileBuilder._strip_end(l, i, true, float(side), nrm, outer, y_edge, pav) if pav else []
				var n := maxi(1, int(L / STEP))
				for s in n:
					var along := (s + 0.5) * L / n
					var c := a + u * along
					var hc := lerpf(l.h[i], l.h[i + 1], along / L)
					var eo: Vector2 = (e0[1] as Vector2).lerp(e1[1], along / L) if pav else c + nrm * outer
					var worst := 0.0
					var what := ""
					var where := ""
					var cause := ""
					var at := eo   # the worst sample
					var own_worst := 0.0   # the worst of those that are not beside a nearer edge the ground is flush with
					var out_worst := 0.0   # and how far the ground there lies outside the heights of the edges within a metre
					# the edge and the verge band beyond it
					# Where another road or footway comes within a metre of the verge sample the ground between them is a
					# slope from one edge to the other, level with neither: only the edge is held to 5 cm there. Where it
					# comes within 0.3 m of the edge itself the two surfaces meet in a step (a kerb), with no ground
					# between them to measure; where another surface lies over the edge (a footway mapped on top of the
					# road's own pavement) the ground meets that one instead.
					var kerb := index.near_other(li, eo, 0.3) or index.covered(li, i, eo - nrm * 0.05, true)
					var shared := kerb or index.near_other(li, eo + nrm * 0.5, 1.0)
					for off in [0.05, 0.5]:
						if (shared and off > 0.1) or kerb:
							continue
						var q: Vector2 = eo + nrm * off
						if not rect.has_point(q) or g.hidden(q) or _in_cuts(cuts, q) or index.covered(li, i, q) or _in_building(bgrid, q):
							continue
						out.n += 1
						var d: float = g.height(q) - (hc + y_edge)
						if absf(d) > TOL and absf(d) > absf(worst):
							worst = d
							where = "edge" if off < 0.1 else "verge"
							cause = g.cause(q, hc + y_edge, d)
							at = q
						if absf(d) > TOL:
							var nb := _nearby(g, index, li, i, q, q.distance_to(eo), hc + y_edge)
							if not nb[0]:
								own_worst = maxf(own_worst, absf(d))
								out_worst = maxf(out_worst, nb[1])
					# through the surface where the ground is drawn under it: pavement, footway, unmasked road
					var inner: Array = []
					if outer > l.half + 0.5:
						inner.append([eo - nrm * 0.4, l.y_out, "pavement"])
					if not l.masked:
						inner.append([c + nrm * (l.half * 0.5), l.y_in, "footway" if l.foot else "surface"])
					for e in inner:
						var q: Vector2 = e[0]
						if not rect.has_point(q) or g.hidden(q) or _in_cuts(cuts, q) or _in_building(bgrid, q) or index.covered(li, i, q):
							continue
						out.n += 1
						var d: float = g.height(q) - (hc + float(e[1]))
						if d > TOL and d > absf(worst):
							worst = d
							where = e[2]
							cause = g.cause(q, hc + float(e[1]), d)
							at = q
						if d > TOL:
							own_worst = maxf(own_worst, d)
							out_worst = maxf(out_worst, d)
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
						run = [what, absf(worst), c, c, where, at, _reason(index, rect, li, i, eo, nrm, c, hc + y_edge, at), cause, own_worst, out_worst]
					else:
						if absf(worst) > run[1]:
							run[1] = absf(worst)
							run[4] = where
							run[5] = at
							run[6] = _reason(index, rect, li, i, eo, nrm, c, hc + y_edge, at)
							run[7] = cause
						run[8] = maxf(run[8], own_worst)
						run[9] = maxf(run[9], out_worst)
						run[3] = c
			_close(run, out, key, side, l)
	return out


## What else a bad sample lies beside, for information only (it is counted like any other): [true if a drawn edge lies
## nearer to q than the one q was measured from (at distance away, height top), of another road or path or of another
## stretch of the same one, and the ground at q is within TOL of that edge's height; how far the ground at q lies above
## or below all the edges within a metre of it, 0 if between them]. Between two edges at different heights a point can be
## level with one of them at most, and it should be the nearer.
static func _nearby(g: Ground, index: TileBuilder.VergeIndex, li: int, si: int, q: Vector2, away: float, top: float) -> Array:
	var lo := top
	var hi := top
	var gy := g.height(q)
	var pairs := index.candidates(li, si, index.wide_of(index.lines[li]) + 2.5)
	for sj in (index.lines[li] as TileBuilder.VergeLine).p.size() - 1:
		if sj != si:
			pairs.append(li)
			pairs.append(sj)
	var best := away - 0.02
	var y := NAN
	for k in range(0, pairs.size(), 2):
		var o: TileBuilder.VergeLine = index.lines[pairs[k]]
		var sj := pairs[k + 1]
		var d := o.p[sj + 1] - o.p[sj]
		if d.length() < 0.05 or index.kinds[pairs[k]][sj] != 0:
			continue
		if Geometry2D.get_closest_point_to_segment(q, o.p[sj], o.p[sj + 1]).distance_to(q) > index.wide_of(o) * 1.5 + 1.0:
			continue
		for sd: float in [-1.0, 1.0]:
			var nv := Vector2(-d.y, d.x).normalized() * sd
			var out: float = o.outer.x if sd < 0.0 else o.outer.y
			var pav := out > o.half + 0.01
			var lift := o.y_out if pav else o.y_in
			var e0: Array = TileBuilder._strip_end(o, sj, false, sd, nv, out, lift, pav)
			var e1: Array = TileBuilder._strip_end(o, sj, true, sd, nv, out, lift, pav)
			var ab: Vector2 = (e1[1] as Vector2) - (e0[1] as Vector2)
			if ab.dot(d) <= 0.0:
				continue
			var t := clampf((q - (e0[1] as Vector2)).dot(ab) / ab.length_squared(), 0.0, 1.0)
			var far := ((e0[1] as Vector2) + ab * t).distance_to(q)
			var ye := lerpf(e0[3], e1[3], t)
			if far <= 1.0:
				lo = minf(lo, ye)
				hi = maxf(hi, ye)
			if far < best:
				best = far
				y = ye
	return [not is_nan(y) and absf(gy - y) <= TOL, 0.0 if gy >= lo - TOL and gy <= hi + TOL else maxf(lo - gy, gy - hi)]


static func _close(run: Array, out: Dictionary, key: String, side: int, l: TileBuilder.VergeLine) -> Array:
	if run.is_empty():
		return []
	var at: Vector2 = run[5]
	var length: float = (run[2] as Vector2).distance_to(run[3]) + STEP
	(out.spots as Array).append([run[0], key, at.x, at.y, run[1], length, side, run[4], l.name, run[6], run[7], run[8], run[9]])
	if run[6] != "":
		out.explained += 1
	elif run[0] == "gap":
		out.gap_spots += 1
	else:
		out.raised_spots += 1
	return []


## Why a bad sample cannot be flush, as a REASONS key, or "".
static func _reason(index: TileBuilder.VergeIndex, rect: Rect2, li: int, si: int, e: Vector2, nrm: Vector2, c: Vector2, top: float, at: Vector2) -> String:
	var outer := e.distance_to(c)

	var cands := index.candidates(li, si, outer + 2.5)
	if not cands.is_empty():
		for off in [0.05, 0.5, 1.0, 1.5, 2.0]:
			var ed := index.edge_in(cands, e + nrm * float(off), Vector2(INF, INF))
			if ed.z > 0.0 or (ed.x <= 2.0 - float(off) and absf(ed.y - top) > TOL):
				return "two levels"
	# inside a bend of the line itself: the stretch round the corner, where the sample lies beside it (not past its
	# end, as it does outside a bend or on a straight)
	var l: TileBuilder.VergeLine = index.lines[li]
	for sj: int in [si - 1, si + 1]:
		if sj < 0 or sj >= l.p.size() - 1:
			continue
		var a := l.p[sj]
		var ab := l.p[sj + 1] - a
		var l2 := ab.length_squared()
		if l2 < 1e-4:
			continue
		for off in [0.05, 0.5]:
			var q: Vector2 = e + nrm * float(off)
			var t := (q - a).dot(ab) / l2
			if t <= 0.0 or t >= 1.0:
				continue
			var r := maxf(l.outer.y if ab.cross(q - a) > 0.0 else l.outer.x, l.half)
			var oe: float = l.outer.y if ab.cross(q - a) > 0.0 else l.outer.x
			var yo := lerpf(l.h[sj], l.h[sj + 1], t) + (l.y_out if oe > l.half + 0.01 else l.y_in)
			if (a + ab * t).distance_to(q) - r <= 2.0 - float(off) and absf(yo - top) > TOL - 0.005:
				return "bend"
	for off in [-outer, 0.5, 1.0, 2.0, 3.0]:
		var q: Vector2 = e + nrm * float(off)
		if absf(Terrain.height(q.x, q.y) - top) > 0.6:
			return "steep"
	# the line's own grade here and on the stretches either side
	for sj: int in [si - 1, si, si + 1]:
		if sj < 0 or sj >= l.p.size() - 1:
			continue
		var run := l.p[sj].distance_to(l.p[sj + 1])
		if run > 0.3 and absf(l.h[sj + 1] - l.h[sj]) / run > 0.125:
			return "grade"
	# the corners of the 5 m ground cell the worst sample lies in, as surveyed
	var cx := floorf(at.x / Terrain.res) * Terrain.res
	var cz := floorf(at.y / Terrain.res) * Terrain.res
	for k in 4:
		if absf(Terrain.height(cx + (k % 2) * Terrain.res, cz + (k / 2) * Terrain.res) - top) > TileBuilder.VG_CORE_MAX:
			return "bank"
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

	## Where the terrain shader does not draw the ground: the mask read between its pixels, as the shader reads it.
	func hidden(q: Vector2) -> bool:
		if mask == null:
			return false
		var u := (q.x - ox) * 2.0 - 0.5
		var w := (q.y - oz) * 2.0 - 0.5
		var a := floori(u)
		var b := floori(w)
		var fx := u - a
		var fz := w - b
		var x0 := clampi(a, 0, mask.get_width() - 1)
		var x1 := clampi(a + 1, 0, mask.get_width() - 1)
		var z0 := clampi(b, 0, mask.get_height() - 1)
		var z1 := clampi(b + 1, 0, mask.get_height() - 1)
		return lerpf(lerpf(mask.get_pixel(x0, z0).r, mask.get_pixel(x1, z0).r, fx), lerpf(mask.get_pixel(x0, z1).r, mask.get_pixel(x1, z1).r, fx), fz) > 0.5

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

	## What is wrong at q (top: the surface's height there, d: the ground's height less that), for grouping the
	## spots: the 5 m grid itself stands above the surface; a stitching strip does; the ground is low with no strip
	## over it; or under a strip that is itself low.
	func cause(q: Vector2, top: float, d: float) -> String:
		var st := strip_height(q)
		if d > 0.0:
			var fx := (q.x - ox) / Terrain.res
			var fz := (q.y - oz) / Terrain.res
			var a := clampi(floori(fx), 0, m - 2)
			var b := clampi(floori(fz), 0, m - 2)
			var tx := clampf(fx - a, 0.0, 1.0)
			var tz := clampf(fz - b, 0.0, 1.0)
			var k := b * m + a
			var y := 0.0
			if tx + tz <= 1.0:
				y = v[k].y + tx * (v[k + 1].y - v[k].y) + tz * (v[k + m].y - v[k].y)
			else:
				y = v[k + m + 1].y + (1.0 - tx) * (v[k + m].y - v[k + m + 1].y) + (1.0 - tz) * (v[k + 1].y - v[k + m + 1].y)
			return "grid above" if y - top > TOL else "strip above"
		return "no strip" if is_nan(st) else "strip low"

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

	## Worked out from q (2.0.1): with map coordinates of 15,000 m single precision is a millimetre out, and a point on
	## the edge two triangles share was found in neither of them, a gap that was not there.
	static func _bary(q: Vector2, p0: Vector3, p1: Vector3, p2: Vector3) -> Vector3:
		var ax := p0.x - q.x
		var ay := p0.z - q.y
		var bx := p1.x - q.x
		var by := p1.z - q.y
		var cx := p2.x - q.x
		var cy := p2.z - q.y
		var den := (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
		if absf(den) < 1e-9:
			return Vector3(-1, -1, -1)
		return Vector3((bx * cy - by * cx) / den, (cx * ay - cy * ax) / den, (ax * by - ay * bx) / den)
