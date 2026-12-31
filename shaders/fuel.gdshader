// The fuel stations: one painted sheet for everything, a second for the name. What glows does so faintly by day.
shader_type spatial;

global uniform float night;

uniform sampler2D color_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glow_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool plain = false;          // the name's sheet has colour and glow only

void fragment() {
	ALBEDO = texture(color_tex, UV).rgb;
	if (plain) {
		ROUGHNESS = 0.35;
	} else {
		vec3 orm = texture(orm_tex, UV).rgb;
		ROUGHNESS = orm.g;
		METALLIC = orm.b;
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
	EMISSION = texture(glow_tex, UV).rgb * mix(0.45, 2.2, night);
}
