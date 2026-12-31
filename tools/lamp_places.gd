extends SceneTree
## Where every street lamp of the map stands, and how far it is from hedges and tree trunks. No window needed.
## Run: godot --headless --path . --script res://tools/lamp_places.gd -- --out=file.json [--old=path/of/an/older/street_lamps.gd] [--part=0/4] [-1_0 2_0 ...]
## --old: the same tiles also with another street_lamps.gd; the file then holds both lists, lamp for lamp. --part: every fourth tile from the first.

const Greenery = preload("res://scripts/greenery.gd")
const Lamps = preload("res://scripts/street_lamps.gd")
const HouseKit = preload("res://scripts/house_kit.gd")
const HouseSwap = preload("res://scripts/house_swap.gd")
const SpeedHumps = preload("res://scripts/speed_humps.gd")
const WalkGraph = preload("res://scripts/walk_graph.gd")


func _init() -> void:
	var keys: Array = []
	var to := ""
	var old: GDScript = null
	var part := [0, 1]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): to = a.substr(6)
		elif a.begins_with("--old="):
			old = GDScript.new()
			old.source_code = FileAccess.get_file_as_string(a.substr(6))
			old.reload()
		elif a.begins_with("--part="): part = [int(a.substr(7).get_slice("/", 0)), int(a.substr(7).get_slice("/", 1))]
		else: keys.append(a)
	Terrain.setup()
	HouseKit.warm()
	HouseSwap.warm()
	PlantKit.warm()
	FuelStations.warm()
	if keys.is_empty():
		keys = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/index.json"))
		keys.sort()
	var out := {}
	var ms := 0
	for n in keys.size():
		if n % int(part[1]) != int(part[0]): continue
		var key: String = keys[n]
		var res := tile(key)
		var one := {}
		if old != null:
			var r := res.duplicate()          # (of_tile takes the old columns out of it)
			one["old"] = _list(old.of_tile(r, LandmarkSets.lamp_heads(key), key), res)
		var t := Time.get_ticks_usec()
		var mine := res.duplicate()
		var list: Array = Lamps.of_tile(mine, LandmarkSets.lamp_heads(key), key)
		one["ms"] = (Time.get_ticks_usec() - t) / 1000.0
		one["new"] = _list(list, mine)
		one["heads"] = mine.get("heads", []).size()
		out[key] = one
		ms += Time.get_ticks_usec() - t
		print("LAMPS %s: %d" % [key, one.new.size()])
		Terrain.forget(int(key.get_slice("_", 0)), int(key.get_slice("_", 1)))
	if to != "": FileAccess.open(to, FileAccess.WRITE).store_string(JSON.stringify(out, "", false, true))
	print("LAMPS done")
	quit(0)


## One tile as main.gd's _job() makes it, up to the street lamps.
static func tile(key: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
	FuelStations.before(data, key)
	var res := TileBuilder.build(data, key)
	SpeedHumps.apply(res, data, key)
	LmSvHooFronts.tidy(key, res)
	if res.has("heads"): res["heads"].append_array(LmSvTunnelWest.lamp_heads(key))
	LmSvBanks.walk_feats(key, data)
	res["walk"] = WalkGraph.new().build(res, LmRochA.walk_feats(data, key), key)
	LmSvBanks.unlink(res["walk"], key)
	LmRochD.apply(res, data, key)
	LmSvRochWest.apply(res, data, key)
	LmSvRochWest2.apply(res, data, key)
	LmSvBlueBoar.apply(res, key)
	FuelStations.apply(res, key)
	HouseSwap.apply(res, data, key)
	return res


## [x, y, z, arm x, arm z, kind, height, 1 for a post of the rule, to the nearest tree's or bush's middle, to the nearest garden hedge's side]
static func _list(list: Array, res: Dictionary) -> Array:
	var hedges: Array = Greenery.garden_hedges(res.duplicate())
	var out: Array = []
	for e: Array in list:
		var q := Vector2(e[0].x, e[0].z)
		var trunk := 99.0
		var tr: PackedFloat32Array = res.trees
		for i in range(0, tr.size() - 4, 5):
			if absf(tr[i] - q.x) < 9.0: trunk = minf(trunk, q.distance_to(Vector2(tr[i], tr[i + 1])))
		var hedge := 99.0
		for h: Dictionary in hedges:
			var l: PackedVector3Array = h.line
			for i in l.size() - 1:
				var a := Vector2(l[i].x, l[i].z)
				var b := Vector2(l[i + 1].x, l[i + 1].z)
				if minf(q.distance_to(a), q.distance_to(b)) < 60.0:
					hedge = minf(hedge, q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) - float(h.deep) * 0.5)
		out.append([e[0].x, e[0].y, e[0].z, e[1].x, e[1].y, e[2], e[3], 1 if e.size() == 4 else 0, trunk, hedge])
	return out
