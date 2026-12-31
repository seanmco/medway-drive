extends RefCounted
## Values that shaders share (project.godot, [shader_globals]). A game that was updated runs a new pack in an OLD
## program file, and project settings come from the program file: a value that is newer than it would be missing, and
## every material that reads it would be drawn wrongly. ensure() adds what is missing. main.gd calls it as it loads.
## A new value has to stand in project.godot AND here: tools/shader_globals_test.gd compares the two.

const ALL := {
	"wet": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0],
	"lamp_field": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, null],
	"lamp_walls": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, null],
	"lamp_up": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, null],
	"lamp_rect": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 0, 0)],
	"wet_sharp": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, null],
	"wet_soft": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, null],
	"rain_cover_map": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, null],
	"rain_cover_rect": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 0, 0)],
	"rain": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0],
	"pools": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0],
	"cloud_over": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0],
	"night": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0],
	"dusk": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0],
	"sun_dir": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(-0.61, 0.62, -0.49)],
}


static var _done := false


## Adds the values this program file does not know (its settings are the ones in ProjectSettings); returns their names.
static func ensure() -> PackedStringArray:
	var added := PackedStringArray()
	if _done: return added
	_done = true
	for n: String in ALL:
		if not ProjectSettings.has_setting("shader_globals/" + n):
			RenderingServer.global_shader_parameter_add(n, ALL[n][0], ALL[n][1])
			added.append(n)
	return added
