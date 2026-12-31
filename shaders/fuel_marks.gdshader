// Painted lines, arrows, drips and tyre marks on the forecourts of the fuel stations.
shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

uniform sampler2D color_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec4 c = texture(color_tex, UV);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ROUGHNESS = 0.7;
	SPECULAR = 0.3;
}
