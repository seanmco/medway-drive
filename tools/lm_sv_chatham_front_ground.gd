extends SceneTree
## godot --headless --path . -s tools/lm_sv_chatham_front_ground.gd : ground heights for tools/models/lm_sv_chatham_front.py,
## one float a metre, x -720 to -80, z 440 to 960.
func _init() -> void:
	Terrain.setup()
	var f := FileAccess.open("res://tools/models/lm_sv_chatham_front_ground.bin", FileAccess.WRITE)
	for z in range(440, 961):
		for x in range(-720, -79):
			f.store_float(Terrain.height(x, z))
	f.close()
	quit()
