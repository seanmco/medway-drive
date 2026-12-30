extends SceneTree
## Real crossings: puts the OpenStreetMap points on the game's roads and writes data/crossings.json (2.3.2).
##   godot --headless --path . --script res://tools/crossings_fit.gd -- --src=<crossings_game.json>          (1: fit)
##   godot --headless --path . --script res://tools/crossings_fit.gd -- --check=0/2 --out=<report.json>      (2: which have pavements to join; half the tiles)
##   godot --headless --path . --script res://tools/crossings_fit.gd -- --prune=<report.json>,<report.json>  (3: drop those that have not)
## An entry: {"p": [x, z], "kind", "g": group of signals that change together, "jn": [x, z] of the game's own signal junction,
## "tac": 1 tactile paving, "isl": 1 refuge, "own": 1 the tile builder draws it already (Strood)}.
const NOT_CAR := ["service", "track", "pedestrian", "busway", "motorway", "motorway_link"]
const RANKK := {"signals": 0, "zebra": 1, "marked": 2, "island": 3, "plain": 4}
const REACH := 8.0
const DATA := "res://data/crossings.json"
var tiles := {}      # Vector2i -> {"roads": [...], "strood": [...], "sig": [...]}


func arg(n: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + n + "="): return a.substr(n.length() + 3)
	return ""


func _init() -> void:
	if arg("src") != "": fit(arg("src"))
	elif arg("check") != "": check(arg("check"))
	elif arg("prune") != "": prune(arg("prune"))
	quit(0)


func save(l: Array) -> void:
	var s := "[\n"
	for i in l.size(): s += JSON.stringify(l[i]) + (",\n" if i < l.size() - 1 else "\n")
	var f := FileAccess.open(DATA, FileAccess.WRITE)
	f.store_string(s + "]\n")


## One tile's car roads: [points, half width, highway, name, oneway, bridge, tunnel, ring], and what the game signals or
## draws there itself.
func tile(k: Vector2i) -> Dictionary:
	if tiles.has(k): return tiles[k]
	var out := {"roads": [], "strood": [], "sig": []}
	tiles[k] = out
	var path := "res://data/tiles/t_%d_%d.json" % [k.x, k.y]
	if not FileAccess.file_exists(path): return out
	var feats: Array = JSON.parse_string(FileAccess.get_file_as_string(path))
	var ends := {}
	for f in feats:
		var t: Dictionary = f["t"]
		var hw: String = t.get("highway", "")
		if not TileBuilder.ROAD.has(hw) or str(t.get("area", "")) == "yes": continue
		var p := PackedVector2Array()
		for i in range(0, f["p"].size() - 1, 2): p.append(Vector2(f["p"][i], f["p"][i + 1]) * 0.1)
		if p.size() < 2: continue
		var br: bool = t.get("bridge", "no") != "no"
		var rb: bool = t.get("junction", "") in ["roundabout", "circular"]
		var one := 1 if t.get("oneway", "") == "yes" or rb or hw == "motorway" else (-1 if t.get("oneway", "") == "-1" else 0)
		out.roads.append([p, TileBuilder.road_width(t, br) * 0.5, hw, t.get("name", ""), one, br, t.get("tunnel", "no") != "no", rb])
		if hw in ["service", "track", "pedestrian", "busway"]: continue
		for i in p.size() - 1:
			for q in [p[i], p[i + 1]]:
				var key := Traffic.jkey(q)
				if not ends.has(key): ends[key] = [q, 0, 0, false]
				ends[key][1] += 1
				if Traffic.rank_of(["", "", hw]) >= 2 and not hw.ends_with("_link"): ends[key][2] += 1
				if rb or hw.begins_with("motorway"): ends[key][3] = true
	for e in ends.values():       # traffic.gd _scan_step(): four roads or more, three of them major
		if e[1] >= 4 and e[2] >= 3 and not e[3]: out.sig.append(e[0])
	# tile_builder.gd _strood_crossings()
	for f in feats:
		if f["t"].get("highway", "") not in ["footway", "path", "pedestrian"]: continue
		var p: Array = f["p"]
		for i in range(0, p.size() - 3, 2):
			var a := Vector2(p[i], p[i + 1]) * 0.1
			var b := Vector2(p[i + 2], p[i + 3]) * 0.1
			if not (TileBuilder._strood_hs(a) or TileBuilder._strood_hs(b)): continue
			for r in out.roads:
				if r[2] not in ["primary", "secondary"]: continue
				for s in r[0].size() - 1:
					var hit = Geometry2D.segment_intersects_segment(a, b, r[0][s], r[0][s + 1])
					if hit == null: continue
					var near := false
					for d in out.strood: near = near or d.distance_to(hit) < 12.0
					if not near: out.strood.append(hit)
	return out


func around(q: Vector2, r: float) -> Array:
	var out := []
	for tx in range(floori((q.x - r) / 1000.0), floori((q.x + r) / 1000.0) + 1):
		for tz in range(floori((q.y - r) / 1000.0), floori((q.y + r) / 1000.0) + 1):
			for rd in tile(Vector2i(tx, tz)).roads: out.append(rd)
	return out


## Nearest point of a road's line: [distance, point, direction].
static func on_line(p: PackedVector2Array, q: Vector2) -> Array:
	var best := [INF, q, Vector2.RIGHT]
	for i in p.size() - 1:
		var l := p[i].distance_to(p[i + 1])
		if l < 0.01: continue
		var c := Geometry2D.get_closest_point_to_segment(q, p[i], p[i + 1])
		if c.distance_to(q) < best[0]: best = [c.distance_to(q), c, (p[i + 1] - p[i]) / l]
	return best


## Does another road's carriageway run over the strip 3.4 m wide across the road at q?
func in_mouth(q: Vector2, d: Vector2, half: float, roads: Array, own: Array) -> bool:
	var n := Vector2(-d.y, d.x)
	# where a wider one-way road runs into this one, cars come in from beside it and still swing over the kerb
	if own[4] != 0:
		for rd in roads:
			if rd[4] == 0 or rd[1] < half + 1.0: continue
			var e: Vector2 = rd[0][rd[0].size() - 1] if rd[4] > 0 else rd[0][0]
			if on_line(own[0], e)[0] < 1.0 and e.distance_to(q) < 22.0 and (q - e).dot(d) * own[4] > 0.0: return true
	for rd in roads:
		if rd[2] in ["service", "track", "pedestrian", "busway"]: continue
		if on_line(rd[0], q)[0] > half + rd[1] + 3.0: continue
		for u: float in [-1.7, 0.0, 1.7]:
			for w: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				var c := on_line(rd[0], q + d * u + n * w * half)
				if c[0] < rd[1] - 0.2 and absf((c[2] as Vector2).dot(d)) < 0.9: return true
	# somewhere to stand at either end (walk_graph.gd _real_crossing())
	for e: float in [1.0, -1.0]:
		var off := half + 1.0
		var free := false
		while off < half + 6.5 and not free:
			free = true
			for rd in roads:
				if rd[2] in ["service", "track", "pedestrian", "busway"]: continue
				var c := on_line(rd[0], q + n * e * off)
				# cars cut the corner where a road joins at an angle: nobody should have to wait there
				if c[0] < rd[1] + (0.5 if absf((c[2] as Vector2).dot(d)) > 0.96 else 2.2): free = false
			off += 0.5
		if not free: return true
	return false


func fit(src: String) -> void:
	var pts: Array = JSON.parse_string(FileAccess.get_file_as_string(src)).points
	var why := {}
	var got := []
	pts.sort_custom(func(a, b): return RANKK[a[0]] < RANKK[b[0]])
	var came := {}
	for r in pts:
		var kind: String = r[0]
		came[kind] = int(came.get(kind, 0)) + 1
		var at := Vector2(r[1], r[2])
		var roads := around(at, 40.0)
		var best := []
		var bd := REACH
		var other := ""
		var od := REACH
		for rd in roads:
			var l := on_line(rd[0], at)
			if rd[2] in NOT_CAR:
				if l[0] < od:
					od = l[0]
					other = "on a motorway" if rd[2].begins_with("motorway") else "on a service road, car park or track (no traffic or pavements there)"
			elif l[0] < bd:
				bd = l[0]
				best = [rd, l]
		var no := ""
		if best.is_empty() or od < bd - 0.5: no = other if other != "" else "no car road within 8 m"
		elif best[0][6]: no = "in a tunnel"
		elif best[0][7]: no = "on a roundabout's ring"
		if no != "":
			why[[no, kind]] = int(why.get([no, kind], 0)) + 1
			continue
		var rd: Array = best[0]
		var q: Vector2 = best[1][1]
		var d: Vector2 = best[1][2]
		var own := false
		for s in tile(Vector2i((q / 1000.0).floor())).strood:
			if s.distance_to(q) < 14.0 and on_line(rd[0], s)[0] < 1.0:
				q = s
				own = true
				if kind != "zebra": kind = "signals"
		if not own and in_mouth(q, d, rd[1], roads, rd):
			var ok := false
			for s: float in [1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7, 8, -8, 9, -9, 10, -10, 11, -11, 12, -12]:
				var c := on_line(rd[0], q + d * s)
				if c[0] < 0.6 and absf((c[1] as Vector2).distance_to(q) - absf(s)) < 0.7 and not in_mouth(c[1], c[2], rd[1], roads, rd):
					q = c[1]
					d = c[2]
					ok = true
					break
			if not ok:
				no = "in the mouth of a junction or between two roads, no room beside it"
				why[[no, kind]] = int(why.get([no, kind], 0)) + 1
				continue
		var twin := false
		for g in got:
			if absf(g.q.x - q.x) > 20.0 or absf(g.q.y - q.y) > 20.0: continue
			var v: Vector2 = g.q - q
			# (two carriageways with no room for people to stand between them are crossed in one go)
			var beside: bool = absf(v.cross(d)) < g.hw + rd[1] + 2.2
			if absf((g.d as Vector2).dot(d)) > 0.8 and absf(v.dot(d)) < 7.5 and beside:
				twin = true
				if int(r[4]) == 1: g.tac = 1
		if twin:
			no = "double: another within 7.5 m on the same road, or on the other half with nowhere to stand between"
			why[[no, kind]] = int(why.get([no, kind], 0)) + 1
			continue
		var isl: bool = (int(r[3]) == 1 or kind == "island") and rd[4] == 0 and rd[1] >= 3.5
		if kind == "island" and not isl: kind = "plain"
		elif isl and kind in ["plain", "marked"]: kind = "island"
		got.append({"q": q, "d": d, "kind": kind, "tac": int(r[4]), "isl": 1 if isl else 0, "own": own, "hw": rd[1]})
	# signals within 32 m of each other change together, with the game's own lights at a junction it signals
	var seeds := []
	for e in got:
		if e.kind != "signals": continue
		var j := Vector2.INF
		for t in tiles.values():
			for s in t.sig:
				if s.distance_to(e.q) < 26.0 and (j == Vector2.INF or s.distance_to(e.q) < j.distance_to(e.q)): j = s
		e["j"] = j
		var lit := j != Vector2.INF
		var c: Vector2 = j if lit else e.q
		var mine := -1
		for k in seeds.size():
			if seeds[k][1] == lit and seeds[k][0].distance_to(c) < (0.5 if lit else 32.0): mine = k
		if mine < 0:
			mine = seeds.size()
			seeds.append([c, lit])
		e["g"] = mine
	var out := []
	var kinds := {}
	for e in got:
		var o := {"p": [snappedf(e.q.x, 0.01), snappedf(e.q.y, 0.01)], "kind": e.kind}
		if e.has("g"): o["g"] = e.g
		if e.has("j") and e.j != Vector2.INF: o["jn"] = [snappedf(e.j.x, 0.01), snappedf(e.j.y, 0.01)]
		if e.tac: o["tac"] = 1
		if e.isl: o["isl"] = 1
		if e.own: o["own"] = 1
		out.append(o)
		kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
	save(out)
	print("FIT came ", came, "; placed ", out.size(), " ", kinds, "; signal groups ", seeds.size(), ", at the game's own lights ", seeds.filter(func(s): return s[1]).size())
	var keys := why.keys()
	keys.sort_custom(func(a, b): return a[0] + a[1] < b[0] + b[1])
	for k in keys: print("FIT out: %s, %s: %d" % [k[0], k[1], why[k]])


func check(part: String) -> void:
	var ab := part.split("/")
	Terrain.setup()
	load("res://scripts/house_kit.gd").warm()
	var WG = load("res://scripts/walk_graph.gd")
	var by := {}
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	for i in list.size():
		var k := "%d_%d" % [floori(list[i].p[0] / 1000.0), floori(list[i].p[1] / 1000.0)]
		if not by.has(k): by[k] = []
		by[k].append(i)
	var ks := by.keys()
	ks.sort()
	var rep := {"no pavement or footway to join": [], "height does not match (bridge)": []}
	var t0 := Time.get_ticks_msec()
	for n in ks.size():
		if n % int(ab[1]) != int(ab[0]): continue
		var k: String = ks[n]
		var data: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % k))
		var res := TileBuilder.build(data, k)
		load("res://scripts/speed_humps.gd").apply(res, data, k)
		var banks = load("res://scripts/lm_sv_banks.gd")      # (as in main.gd's _job())
		banks.walk_feats(k, data)
		var g = WG.new().build(res, load("res://scripts/lm_roch_a.gd").walk_feats(data, k), k)
		banks.unlink(g, k)
		for i in by[k]:
			var q := Vector2(list[i].p[0], list[i].p[1])
			var c = null
			for x in g.crossings:
				if Vector2(x.pos.x - q.x, x.pos.z - q.y).length() < 4.0: c = x
			if c == null:
				rep["no pavement or footway to join"].append(i)
				continue
			var y := INF
			for o in range(0, res.segs.size(), 7):
				var a := Vector2(res.segs[o], res.segs[o + 1])
				var b := Vector2(res.segs[o + 2], res.segs[o + 3])
				var p := Geometry2D.get_closest_point_to_segment(q, a, b)
				if p.distance_to(q) < 1.0:
					var h := lerpf(res.segs[o + 5], res.segs[o + 6], a.distance_to(p) / maxf(a.distance_to(b), 0.01))
					if absf(h - c.pos.y) < absf(y): y = h - c.pos.y
			if absf(y) > 1.0: rep["height does not match (bridge)"].append(i)
		Terrain.forget(int(k.split("_")[0]), int(k.split("_")[1]))
	print("FIT checked %s, %d of %d squares in %d s: " % [part, (ks.size() + 1) / int(ab[1]), ks.size(), (Time.get_ticks_msec() - t0) / 1000], rep.values().map(func(l): return l.size()))
	FileAccess.open(arg("out"), FileAccess.WRITE).store_string(JSON.stringify(rep))


func prune(files: String) -> void:
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var cut := {}
	var n := {}
	for f in files.split(","):
		var r: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(f))
		for w in r:
			for i in r[w]:
				cut[int(i)] = true
				var k := "%s, %s" % [w, list[int(i)].kind]
				n[k] = int(n.get(k, 0)) + 1
	var out := []
	var kinds := {}
	for i in list.size():
		if cut.has(i): continue
		out.append(list[i])
		kinds[list[i].kind] = int(kinds.get(list[i].kind, 0)) + 1
	save(out)
	print("FIT pruned ", n, "; stand ", out.size(), " ", kinds)
