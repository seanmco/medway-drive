extends SceneTree
## How many of the map's houses are drawn as one of the five house types, by neighbourhood, and why the others are not. No window needed.
## Run: godot --headless --path . --script res://tools/house_types_count.gd [-- 3_1 0_1 ... --fast --out=file.json]
## --fast: roads and outlines only, without the tile builder (heights of the ground from the survey, nothing cut back from roads).

const HouseSwap = preload("res://scripts/house_swap.gd")
const HouseKit = preload("res://scripts/house_kit.gd")
const AREAS := {"Twydall": [3680, 1650], "Parkwood": [4520, 4600], "Lordswood": [1090, 5490], "Walderslade": [-230, 5500], "Hempstead": [2950, 5000], "Wigmore": [3850, 4350], "Darland": [2240, 2170], "Luton": [650, 1950]}


func _init() -> void:
	var keys: Array = []
	var fast := false
	var to := ""
	for a in OS.get_cmdline_user_args():
		if a == "--fast": fast = true
		elif a.begins_with("--out="): to = a.substr(6)
		else: keys.append(a)
	Terrain.setup()
	HouseKit.warm()
	HouseSwap.warm()
	HouseSwap.only = []
	if keys.is_empty():
		var seen := {}
		for l: Array in HouseSwap.streets.values():
			for s: Array in l:
				for dx in [-300.0, 300.0]:
					for dz in [-300.0, 300.0]: seen["%d_%d" % [floori((s[0] + dx) / 1000.0), floori((s[1] + dz) / 1000.0)]] = true
		keys = seen.keys()
	var by := {}
	var why := {}
	var streets := {}
	var types := {}
	var note := []
	var worst := 0.0
	for key: String in keys:
		var path := "res://data/tiles/t_%s.json" % key
		if not FileAccess.file_exists(path): continue
		var feats: Array = JSON.parse_string(FileAccess.get_file_as_string(path))
		var res: Dictionary = _roads(feats) if fast else TileBuilder.build(feats, key)
		var t := Time.get_ticks_usec()
		var p: Dictionary = HouseSwap.plan(res, feats, key, true)
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		worst = maxf(worst, ms)
		print("tile %s: outlines asked %d, taken %d, houses drawn %d, %.0f ms" % [key, p.counts.get("asked", 0), p.blocks.size(), p.houses.size(), ms])
		for h in p.blocks: _add(by, _area(h.c), "taken")
		for e: Dictionary in p.houses:
			_add(by, _area(Vector2(e.at.origin.x, e.at.origin.z)), "houses of type %d" % e.type)
			types[e.type] = types.get(e.type, 0) + 1
			note.append([e.at.origin.x, e.at.origin.z, e.type, e.width, e.depth, e.garden, e.left, e.right, e.at.basis.y.y, e.n.x, e.n.y, e.wings.size(), e.at.origin.y - e.low])
		for w: Array in p.tell:
			_add(by, _area(w[0]), "not")
			_add(why, "type %d" % w[2], w[1])
			_add(why, _area(w[0]), w[1])
		for s: String in p.streets: _add(streets, "%s (%d)" % [s, p.streets[s][1]], key, p.streets[s][0])
	print("\nBY NEIGHBOURHOOD")
	for a: String in by: print("  %-12s %s" % [a, by[a]])
	print("WHY NOT")
	for a: String in why:
		var l: Array = why[a].keys()
		l.sort_custom(func(x, y): return why[a][x] > why[a][y])
		print("  %-12s %s" % [a, ", ".join(l.map(func(x): return "%s %d" % [x, why[a][x]]))])
	print("TYPES ", types, "  slowest tile %.0f ms" % worst)
	var best := streets.keys()
	best.sort_custom(func(x, y): return streets[x].values().reduce(func(m, n): return m + n) > streets[y].values().reduce(func(m, n): return m + n))
	print("STREETS ", ", ".join(best.slice(0, 40).map(func(x): return "%s %s" % [x, streets[x]])))
	if to != "": FileAccess.open(to, FileAccess.WRITE).store_string(JSON.stringify({"houses": note, "why": why, "by": by}))
	quit(0)


func _add(d: Dictionary, a: String, b: String, n := 1) -> void:
	if not d.has(a): d[a] = {}
	d[a][b] = int(d[a].get(b, 0)) + n


func _area(q: Vector2) -> String:
	var best := 1e9
	var out := ""
	for a: String in AREAS:
		var d := q.distance_to(Vector2(AREAS[a][0], AREAS[a][1]))
		if d < best:
			best = d
			out = a
	return out


## The roads as TileBuilder keeps them, and every outline as a plain span, so that plan() finds each house.
func _roads(feats: Array) -> Dictionary:
	var segs := PackedFloat32Array()
	var roads: Array = []
	var grid := {}
	var walls := TileBuilder.Solid.new()
	var spans := PackedInt32Array()
	for f: Dictionary in feats:
		var t: Dictionary = f["t"]
		if not f.has("p"): continue
		var p := TileBuilder._pts(f["p"])
		if t.has("building") and p.size() > 3:
			var ring := p.slice(0, p.size() - 1)
			if TileBuilder.area(ring) < 0.0: ring.reverse()
			var from := walls.v.size()
			for q in ring: walls.v.append(Vector3(q.x, 0, q.y))
			spans.append_array(PackedInt32Array([0, from, walls.v.size(), 0, 0]))
		if not t.has("highway") or not TileBuilder.ROAD.has(t["highway"]) or t.get("area", "") == "yes": continue
		roads.append([t.get("name", ""), t.get("ref", ""), t["highway"], TileBuilder.road_width(t, false), 0, 2, false])
		for i in p.size() - 1:
			var si := segs.size() / 7
			segs.append_array(PackedFloat32Array([p[i].x, p[i].y, p[i + 1].x, p[i + 1].y, roads.size() - 1, Terrain.height(p[i].x, p[i].y), Terrain.height(p[i + 1].x, p[i + 1].y)]))
			TileBuilder._grid_add(grid, minf(p[i].x, p[i + 1].x), minf(p[i].y, p[i + 1].y), maxf(p[i].x, p[i + 1].x), maxf(p[i].y, p[i + 1].y), si)
	return {"segs": segs, "roads": roads, "grid": grid, "bspans": spans, "walls": [walls.v]}
