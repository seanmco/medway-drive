extends SceneTree
## Times TileBuilder.build stage by stage on a few busy and quiet tiles.
## godot --headless --path . --script res://tools/prof_tiles.gd [-- key key ...]
func _init() -> void:
	Terrain.setup()
	var keys: Array = Array(OS.get_cmdline_user_args())
	if keys.is_empty():
		keys = ["-2_0", "-1_0", "0_1", "1_0", "-3_1"]
	for key in keys:
		var path := "res://data/tiles/t_%s.json" % key
		if not FileAccess.file_exists(path):
			print("PROF %s: no tile" % key)
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		var t0 := Time.get_ticks_msec()
		var res := TileBuilder.build(data if data is Array else [], key)
		print("PROF %s total %d ms: %s" % [key, Time.get_ticks_msec() - t0, res.get("build_ms", {})])
	quit(0)
