extends SceneTree
## Prints the LIDAR ground height at points: godot --headless --path . --script res://tools/probe.gd -- x,z x,z ...

func _init() -> void:
	Terrain.setup()
	for a in OS.get_cmdline_user_args():
		var p: PackedStringArray = a.split(",")
		if p.size() == 2:
			print("%s -> %.2f" % [a, Terrain.height(float(p[0]), float(p[1]))])
	quit()
