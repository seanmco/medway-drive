// Painted lines, arrows, drips and tyre marks on the forecourts of the fuel stations.
shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/lamp_field.gdshaderinc"
#include "res://shaders/wet_mirror.gdshaderinc"
#include "res://shaders/rain_cover.gdshaderinc"
global uniform float wet;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

uniform sampler2D color_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec4 c = texture(color_tex, UV);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ROUGHNESS = 0.7;
	SPECULAR = 0.3;
	vec3 glow = vec3(0.0);
	if (wet > 0.0) {      // paint and stains lie in the same film of water as the concrete
		float wt = wet * mix(0.12, 1.0, open_soft(wpos));
		ALBEDO *= 1.0 - 0.38 * wt;
		ROUGHNESS = mix(0.7, 0.42, wt);
		glow = textureLod(wet_soft, SCREEN_UV, 0.0).rgb * 0.6 * wt * (0.02 + 0.98 * pow(1.0 - clamp((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).y, 0.0, 1.0), 5.0));
	}
	EMISSION = ALBEDO * lamp_ground(wpos) + glow;
}
