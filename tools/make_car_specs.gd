extends SceneTree
## Writes data/cars/<style>.tres for every drivable CarModel style from VehicleSpec.from_style() (2.1).
##   godot --headless --path . --script res://tools/make_car_specs.gd
## Run once for the 2.0.0 cars; a file that already exists is left alone unless "-- --force" is given, so
## hand-tuned specs are not overwritten.

const Spec = preload("res://scripts/vehicle_spec.gd")


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Spec.DIR))
	var force := "--force" in OS.get_cmdline_user_args()
	for style in CarModel.STYLES:
		var path: String = Spec.DIR + String(style) + ".tres"
		if FileAccess.file_exists(path) and not force:
			print("kept ", path)
			continue
		var err := ResourceSaver.save(Spec.from_style(style), path)
		print("wrote " if err == OK else "FAILED ", path)
	quit(0)
