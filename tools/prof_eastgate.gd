extends SceneTree
func _init() -> void:
	Terrain.setup()
	for key in ["-2_0", "-1_-1"]:
		for run in 2:
			var t0 := Time.get_ticks_usec()
			var nb := LmBridges.build(key, LmBridges.prepare(key))
			var t1 := Time.get_ticks_usec()
			var slow := {}
			for maker in LandmarkSets.factories(key):
				var m0 := Time.get_ticks_usec()
				var built = (maker as Callable).call()
				var nm: String = String(built.name) if built is Node else "parts"
				slow[nm] = (Time.get_ticks_usec() - m0) / 1000
			print("PROF %s run %d: bridges %d ms, factories %d ms, each %s" % [key, run, (t1 - t0) / 1000, (Time.get_ticks_usec() - t1) / 1000, slow])
	quit(0)