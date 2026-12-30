extends SceneTree
## Writes lm_sv_canterbury_top_ground.json: the ground as the game draws it (TileBuilder.build: fitted to the roads, with
## its stitching strips) along the top of Canterbury Street, for lm_sv_canterbury_top.py. Run again after any ground change:
##   godot --headless --path . --script res://tools/blender/lm_sv_canterbury_top_ground.gd

func _init() -> void:
	Terrain.setup()
	var r: Dictionary = TileBuilder.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_1_1.json")), "1_1")
	var near: Array = r.ground.near
	var v: PackedVector3Array = near[0]
	var idx: PackedInt32Array = near[3]
	var out := PackedStringArray()
	for t in idx.size() / 3:
		var a := v[idx[t * 3]]
		var b := v[idx[t * 3 + 1]]
		var c := v[idx[t * 3 + 2]]
		if maxf(a.x, maxf(b.x, c.x)) < 1330.0 or minf(a.x, minf(b.x, c.x)) > 1680.0 or maxf(a.z, maxf(b.z, c.z)) < 1310.0 or minf(a.z, minf(b.z, c.z)) > 1880.0:
			continue
		if absf((b - a).cross(c - a).y) < 1e-5:
			continue   # an upright skirt
		out.append("[%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f]" % [a.x, a.z, a.y, b.x, b.z, b.y, c.x, c.z, c.y])
	var f := FileAccess.open("res://tools/blender/lm_sv_canterbury_top_ground.json", FileAccess.WRITE)
	f.store_string("[\n" + ",\n".join(out) + "\n]\n")
	f.close()
	print("ground triangles written: ", out.size())
	quit()
