extends SceneTree
## Times every hand-made landmark model, tile by tile, and lists the slow ones.
## godot --headless --path . --script res://tools/prof_models.gd [-- key key ...]
func _init() -> void:
	Terrain.setup()
	var keys: Array = Array(OS.get_cmdline_user_args())
	if keys.is_empty():
		for f in DirAccess.get_files_at("res://data/tiles"):
			if f.begins_with("t_") and f.ends_with(".json"):
				keys.append(f.substr(2, f.length() - 7))
	var total := 0
	for key in keys:
		var t0 := Time.get_ticks_msec()
		for extra in LmBridges.build(key, LmBridges.prepare(key)):
			extra.free()
		var tb := Time.get_ticks_msec() - t0
		if tb > 300:
			print("MODEL %s bridges %d ms" % [key, tb])
		for maker in LandmarkSets.factories(key):
			var m0 := Time.get_ticks_msec()
			var built = (maker as Callable).call() if maker is Callable else maker
			var ms := Time.get_ticks_msec() - m0
			total += ms
			var bn: String = String(built.name) if built is Node else "parts"
			if ms > 300:
				print("MODEL %s %s %d ms" % [key, bn, ms])
			if built is Node:
				built.free()
			elif built is Array:
				for p in built:
					if p is Node:
						p.free()
	print("MODEL done, %d ms in all" % total)
	quit(0)
