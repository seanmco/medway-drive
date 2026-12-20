extends SceneTree
## Fits the ground to the roads, once, offline.
## The ground is a 5 m grid. Where a town street runs beside a retaining wall the grid smears the wall, so the
## street ends up a metre or more above or below the grass beside it, and the tile builder has to make up the
## difference with an embankment or a cutting wall for each stretch of road. Where several roads meet those
## overlap and stand in each other's lanes. This bakes the surveyed road heights into the grid instead:
## inside a road and 1.5 m beyond its edge the ground takes the road's height, easing back to the survey over
## the next 8 m. Real embankments and cuttings (over 4 m, gone by 7 m) are left to the builder, as are
## bridges, tunnels, roads below ground level and water. Where roads meet, their heights are averaged by
## the square of their pull, which leaves no ridge between them (suggested by Gemini).
## The untouched survey is kept in tools/terrain_raw; every run starts again from it.
## godot --headless --path . --script res://tools/conform_terrain.gd
const SHOULDER := 1.5
const BLEND := 8.0
const FULL := 4.0
const NONE := 7.0
const RES := 5.0
const N := 201

var raw_dir := ProjectSettings.globalize_path("res://tools/terrain_raw")
var dst_dir := ProjectSettings.globalize_path("res://data/terrain")
var acc := {}   # Vector2i tile -> [num, den, maxw] PackedFloat32Arrays of N*N
var orig := {}  # Vector2i tile -> heights


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(raw_dir)
	# keep the survey once, then always restore it first so the road heights below are worked out on it
	for f in DirAccess.get_files_at(dst_dir):
		if f.begins_with("h_") and f.ends_with(".bin") and not FileAccess.file_exists(raw_dir + "/" + f):
			DirAccess.copy_absolute(dst_dir + "/" + f, raw_dir + "/" + f)
	for f in DirAccess.get_files_at(raw_dir):
		if f.begins_with("h_") and f.ends_with(".bin"):
			DirAccess.copy_absolute(raw_dir + "/" + f, dst_dir + "/" + f)
	Terrain.setup()
	var water := (Terrain.info.classes as Array).find("water") + 1
	var t0 := Time.get_ticks_msec()
	var nseg := 0
	for key in JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/index.json")):
		var path := "res://data/tiles/t_%s.json" % key
		if not FileAccess.file_exists(path):
			continue
		var feats = JSON.parse_string(FileAccess.get_file_as_string(path))
		var fix: Dictionary = TileBuilder._bx_solve(key, feats)["fix"]
		for fi in feats.size():
			var f: Dictionary = feats[fi]
			var t: Dictionary = f.t
			var hw: String = t.get("highway", "")
			if not TileBuilder.ROAD.has(hw) or t.get("area", "") == "yes" or not f.has("e"):
				continue
			if t.get("bridge", "no") != "no" or (t.get("tunnel", "no") != "no" and t.get("tunnel", "") != "building_passage"):
				continue
			if t.has("layer") and str(t.layer).is_valid_int() and int(str(t.layer)) < 0:
				continue
			if t.get("covered", "no") != "no" or t.get("indoor", "no") != "no":
				continue
			var p := TileBuilder._pts(f.p)
			var e: Array = f.e
			if p.size() < 2 or e.size() != p.size():
				continue
			var hts := PackedFloat32Array()
			for v in e:
				hts.append(float(v) * 0.1)
			TileBuilder.survey_fix(key, t, p, hts, false)
			TileBuilder.ease_grade(p, hts)
			var lift = fix.get(fi)
			if lift != null and (lift as PackedFloat32Array).size() == hts.size():
				hts = lift
			var half := TileBuilder.road_width(t, false) * 0.5
			for i in p.size() - 1:
				_splat(p[i], p[i + 1], hts[i], hts[i + 1], half)
				nseg += 1
			if t.get("junction", "") in ["roundabout", "circular"]:
				rings.append([p, hts])
		_islands()
		rings.clear()
	print("CONFORM %d road stretches in %d ms" % [nseg, Time.get_ticks_msec() - t0])
	var changed := 0
	var moved := 0
	var worst := 0.0
	for tk in acc:
		var h: PackedFloat32Array = orig[tk]
		var a: Array = acc[tk]
		var num: PackedFloat32Array = a[0]
		var den: PackedFloat32Array = a[1]
		var mw: PackedFloat32Array = a[2]
		var land := Terrain.land(tk.x, tk.y)
		var ln := int(Terrain.info.get("land_n", 500))
		var lres := float(Terrain.info.get("land_res", 2))
		var out := h.duplicate()
		var any := false
		for k in h.size():
			if den[k] <= 1e-4:
				continue
			if not land.is_empty():
				var lx := clampi(int((k % N) * RES / lres), 0, ln - 1)
				var lz := clampi(int((k / N) * RES / lres), 0, ln - 1)
				if land[lz * ln + lx] == water:
					continue
			var v := lerpf(h[k], num[k] / den[k], mw[k])
			# never above a road whose carriageway this is: a higher road beside it (a bridge approach) must not bury it
			var lo: PackedFloat32Array = a[3]
			v = minf(v, lo[k])
			if absf(v - h[k]) > 0.05:
				any = true
				moved += 1
				worst = maxf(worst, absf(v - h[k]))
			out[k] = v
		if not any:
			continue
		var b := PackedByteArray()
		b.resize(out.size() * 2)
		for k in out.size():
			b.encode_s16(k * 2, clampi(roundi(out[k] * 10.0), -32768, 32767))
		var fa := FileAccess.open(dst_dir + "/h_%d_%d.bin" % [tk.x, tk.y], FileAccess.WRITE)
		fa.store_buffer(b.compress(FileAccess.COMPRESSION_GZIP))
		fa.close()
		changed += 1
	print("CONFORM %d tiles rewritten, %d samples moved, largest move %.1f m, %d ms" % [changed, moved, worst, Time.get_ticks_msec() - t0])
	quit(0)


var rings: Array = []   # [points, heights] of the roundabout ways of the tile being read


## Roundabout islands: the ways of a roundabout (often mapped in several pieces) are joined end to end into a
## ring, and the ground inside it is laid level with the ring, a little proud, instead of keeping whatever
## mound the survey found there.
func _islands() -> void:
	var left := rings.duplicate()
	while not left.is_empty():
		var first: Array = left.pop_back()
		var pts: PackedVector2Array = (first[0] as PackedVector2Array).duplicate()
		var hs: PackedFloat32Array = (first[1] as PackedFloat32Array).duplicate()
		var grown := true
		while grown and pts[0].distance_to(pts[pts.size() - 1]) > 0.5:
			grown = false
			for k in left.size():
				var q: PackedVector2Array = left[k][0]
				if q[0].distance_to(pts[pts.size() - 1]) < 0.5:
					pts.append_array(q.slice(1))
					hs.append_array((left[k][1] as PackedFloat32Array).slice(1))
					left.remove_at(k)
					grown = true
					break
		if pts.size() < 4 or pts[0].distance_to(pts[pts.size() - 1]) > 0.5:
			continue
		var ring := pts.slice(0, pts.size() - 1)
		var mean := 0.0
		for h in hs:
			mean += h
		mean /= hs.size()
		var lo := ring[0]
		var hi := ring[0]
		for v in ring:
			lo = lo.min(v)
			hi = hi.max(v)
		if hi.x - lo.x > 120.0 or hi.y - lo.y > 120.0:
			continue   # a gyratory round whole blocks, not an island
		for gz in range(ceili(lo.y / RES), floori(hi.y / RES) + 1):
			for gx in range(ceili(lo.x / RES), floori(hi.x / RES) + 1):
				var q := Vector2(gx * RES, gz * RES)
				if not Geometry2D.is_point_in_polygon(q, ring):
					continue
				var tis := [floori(gx / 200.0)]
				if posmod(gx, 200) == 0:
					tis.append(tis[0] - 1)
				var tjs := [floori(gz / 200.0)]
				if posmod(gz, 200) == 0:
					tjs.append(tjs[0] - 1)
				for ti in tis:
					for tj in tjs:
						var tk := Vector2i(ti, tj)
						if not _ensure(tk):
							continue
						var k: int = (gz - tj * 200) * N + (gx - ti * 200)
						if absf(mean - orig[tk][k]) >= NONE:
							continue
						var arr: Array = acc[tk]
						arr[0][k] += (mean + 0.15) * 4.0
						arr[1][k] += 4.0
						arr[2][k] = 1.0


## Adds one stretch of road to every grid sample it pulls on, in every tile that holds the sample.
func _splat(a: Vector2, b: Vector2, ha: float, hb: float, half: float) -> void:
	var reach := half + SHOULDER + BLEND
	var gx0 := ceili((minf(a.x, b.x) - reach) / RES)
	var gx1 := floori((maxf(a.x, b.x) + reach) / RES)
	var gz0 := ceili((minf(a.y, b.y) - reach) / RES)
	var gz1 := floori((maxf(a.y, b.y) + reach) / RES)
	var d := b - a
	var l2 := d.length_squared()
	for gz in range(gz0, gz1 + 1):
		for gx in range(gx0, gx1 + 1):
			var q := Vector2(gx * RES, gz * RES)
			var t := 0.0 if l2 < 1e-6 else clampf((q - a).dot(d) / l2, 0.0, 1.0)
			var dist := q.distance_to(a + d * t)
			var edge := dist - (half + SHOULDER)
			if edge >= BLEND:
				continue
			var w_dist := 1.0 - smoothstep(0.0, 1.0, clampf(edge / BLEND, 0.0, 1.0))
			var rh := lerpf(ha, hb, t)
			if edge <= 0.0:
				rh -= 0.05   # a hair below the road, so the grid never pokes through it between samples
			# every tile that holds this sample (edge rows are shared)
			var tis := [floori(gx / 200.0)]
			if posmod(gx, 200) == 0:
				tis.append(tis[0] - 1)
			var tjs := [floori(gz / 200.0)]
			if posmod(gz, 200) == 0:
				tjs.append(tjs[0] - 1)
			for ti in tis:
				for tj in tjs:
					var tk := Vector2i(ti, tj)
					if not _ensure(tk):
						continue
					var k: int = (gz - tj * 200) * N + (gx - ti * 200)
					var g: float = orig[tk][k]
					var delta := absf(rh - g)
					if delta >= NONE:
						continue
					var w := w_dist
					if delta > FULL:
						w *= 1.0 - smoothstep(0.0, 1.0, (delta - FULL) / (NONE - FULL))
					if w <= 1e-4:
						continue
					var arr: Array = acc[tk]
					var w2 := w * w
					arr[0][k] += rh * w2
					arr[1][k] += w2
					if w > arr[2][k]:
						arr[2][k] = w
					if edge <= 0.0 and delta <= FULL and rh < arr[3][k]:
						arr[3][k] = rh


func _ensure(tk: Vector2i) -> bool:
	if acc.has(tk):
		return true
	if orig.has(tk):
		return false
	var h := Terrain.tile(tk.x, tk.y)
	if h.size() != N * N or not FileAccess.file_exists(dst_dir + "/h_%d_%d.bin" % [tk.x, tk.y]):
		orig[tk] = null
		return false
	orig[tk] = h
	var z := PackedFloat32Array()
	z.resize(N * N)
	var lo := PackedFloat32Array()
	lo.resize(N * N)
	lo.fill(INF)
	acc[tk] = [z, z.duplicate(), z.duplicate(), lo]
	return true
