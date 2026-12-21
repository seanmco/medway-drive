extends SceneTree
## Writes tools/blender/hs_heights.json for the Old High Street dip models (tools/blender/hs_models.py):
## LIDAR ground on a 1 m grid over the dip and over the railway bridge, and the High Street centre line there
## with its mapped heights and the corrected ones (LmBridges.road_fix).
##   godot --headless --path . --script res://tools/hs_heights.gd

const GRIDS := {"dip": [-1365, 590, -1275, 685], "bridge": [-1255, 655, -1195, 715]}


func _init() -> void:
	Terrain.setup()
	var out := {}
	for name in GRIDS:
		var r: Array = GRIDS[name]
		var vals: Array = []
		for z in range(int(r[1]), int(r[3]) + 1):
			for x in range(int(r[0]), int(r[2]) + 1):
				vals.append(snappedf(Terrain.height(float(x), float(z)), 0.01))
		out[name] = {"x0": r[0], "z0": r[1], "nx": int(r[2]) - int(r[0]) + 1, "nz": int(r[3]) - int(r[1]) + 1, "h": vals}
	var data: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_-2_0.json"))
	var roads: Array = []
	for f in data:
		var t: Dictionary = f["t"]
		if t.get("name", "") != "High Street" or not f.has("e"):
			continue
		var p := PackedVector2Array()
		var a: Array = f["p"]
		for k in range(0, a.size() - 1, 2):
			p.append(Vector2(float(a[k]) * 0.1, float(a[k + 1]) * 0.1))
		var near := false
		for q in p:
			if q.x > -1360 and q.x < -1195 and q.y > 590 and q.y < 700:
				near = true
		if not near:
			continue
		var h := PackedFloat32Array()
		for e in f["e"]:
			h.append(float(e) * 0.1)
		var old := h.duplicate()
		LmBridges.road_fix("-2_0", t, p, h)
		var pts: Array = []
		for k in p.size():
			pts.append([p[k].x, p[k].y, snappedf(old[k], 0.01), snappedf(h[k], 0.01)])
		roads.append({"highway": t.get("highway", ""), "pts": pts})
	out["high_street"] = roads
	var f := FileAccess.open("res://tools/blender/hs_heights.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("HS heights written: ", roads.size(), " High Street ways")
	quit(0)
