shader_type spatial;
// Trousers under a loose top. Where COLOR.r is 1 (waist and hips, kitstep/mend.py) they are drawn as if they were a little further
// away, on the same spot of the screen: a thigh that comes through the hem in a step stays behind it.
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float bump = 1.0;
uniform float gain = 1.0;
uniform float back = 0.035;
void vertex() {
	if (!IN_SHADOW_PASS) {
		vec3 eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		VERTEX += normalize(VERTEX - eye) * back * COLOR.r;
	}
}
void fragment() {
	ALBEDO = texture(albedo, UV).rgb * gain;
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = bump;
	ROUGHNESS = texture(rough, UV).g;
	SPECULAR = 0.3;
}
