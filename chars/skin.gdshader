shader_type spatial;
// Skin. COLOR.r (kitstep/mend.py) is how much light reaches a point past the brows, lids and lips: it dims the lamps' light AND
// their shine there, which a plain material cannot (the lower lids shone as bright lines under a street lamp).
// Never add subsurface scattering here: one such material makes Godot build a second, larger set of ALL shaders of the game.
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float bump = 1.0;
uniform float gain = 1.0;
uniform vec3 through : source_color = vec3(0.10, 0.022, 0.012);
void fragment() {
	ALBEDO = texture(albedo, UV).rgb * gain;
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = bump;
	ROUGHNESS = texture(rough, UV).g;
	SPECULAR = 0.4;
	BACKLIGHT = through;
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 1.0;
}
