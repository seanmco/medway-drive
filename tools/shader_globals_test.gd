extends SceneTree
## The table in scripts/shader_globals.gd holds exactly the shared shader values of project.godot, and no other setting is new since the last
## release. After a release: copy its project.godot to tools/project_released.txt.
##   godot --headless --path . --script res://tools/shader_globals_test.gd

const G = preload("res://scripts/shader_globals.gd")
const TYPES := {"float": RenderingServer.GLOBAL_VAR_TYPE_FLOAT, "vec3": RenderingServer.GLOBAL_VAR_TYPE_VEC3,
	"vec4": RenderingServer.GLOBAL_VAR_TYPE_VEC4, "sampler2D": RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D}
var failed := 0


func _check(ok: bool, what: String) -> void:
	if not ok: failed += 1
	print("TEST %s %s" % [what, "PASS" if ok else "FAIL"])


func _initialize() -> void:
	var cfg := ConfigFile.new()
	_check(cfg.load("res://project.godot") == OK, "project.godot is read")
	var keys := cfg.get_section_keys("shader_globals")
	for k in keys:
		var d: Dictionary = cfg.get_value("shader_globals", k)
		var mine: Array = G.ALL.get(k, [])
		var same: bool = mine.size() == 2 and mine[0] == TYPES.get(d.type, -1)
		if same and d.type != "sampler2D": same = mine[1] == d.value
		_check(same, "%s is in the table with the same type and value" % k)
	for k in G.ALL: _check(k in keys, "%s is in project.godot" % k)
	_check("static func _static_init() -> void:\n\tShaderGlobals.ensure()" in FileAccess.get_file_as_string("res://scripts/main.gd").replace("\r", ""), "main.gd calls it as it loads")
	# an updated game runs with the project settings of its old program file: nothing else may differ from the last release
	var old := ConfigFile.new()
	_check(old.load("res://tools/project_released.txt") == OK, "tools/project_released.txt (project.godot of the last release) is read")
	var other := PackedStringArray()
	for pair in [[cfg, old], [old, cfg]]:
		for sec: String in pair[0].get_sections():
			if sec == "shader_globals": continue
			for k: String in pair[0].get_section_keys(sec):
				if k != "config/version" and var_to_str(pair[0].get_value(sec, k)) != var_to_str(pair[1].get_value(sec, k, "(missing)")) and not (sec + "/" + k) in other: other.append(sec + "/" + k)
	_check(other.is_empty(), "no other project setting is new: %s" % ", ".join(other))
	print("TEST shader_globals %s" % ("PASS" if failed == 0 else "FAIL"))
	quit(mini(failed, 1))
