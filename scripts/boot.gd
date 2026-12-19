extends Node
## First scene. If an update pack has been downloaded and is newer than this build,
## it is mounted over the game's files before anything else loads, then the game starts.
## Keep this script free of the game's own classes: they may be replaced by the update.

const STATE := "user://update/installed.cfg"


func _ready() -> void:
	var base: String = ProjectSettings.get_setting("application/config/version", "0")
	var cfg := ConfigFile.new()
	if cfg.load(STATE) == OK:
		var ver: String = cfg.get_value("update", "version", "0")
		var path: String = cfg.get_value("update", "path", "")
		if newer(ver, base) and FileAccess.file_exists(path):
			if ProjectSettings.load_resource_pack(path, true):
				print("Using update ", ver)
			else:
				push_warning("Update pack %s could not be loaded; starting version %s" % [path, base])
	get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")


## True when version string a ("1.2.10") is later than b.
static func newer(a: String, b: String) -> bool:
	var pa := a.split(".")
	var pb := b.split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return x > y
	return false
