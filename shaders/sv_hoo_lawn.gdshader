// Raised lawns of the Hoo street fronts: the same grass as shaders/terrain.gdshader draws beside them.
shader_type spatial;

#include "res://shaders/noise.gdshaderinc"

uniform sampler2D detail_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = abs(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	// steep faces are drawn from the side, or the grass would run down them in streaks
	vec2 at = wn.y > 0.45 ? wpos.xz : (wn.x > wn.z ? wpos.zy : wpos.xy);
	float d = fbm(wpos.xz * 0.35);
	float v = vnoise(wpos.xz * 0.077) * 0.6 + vnoise(wpos.xz * 1.4) * 0.4;
	float dist = length(VERTEX);
	float l = dot(texture(detail_tex, at * 0.28).rgb, vec3(0.299, 0.587, 0.114)) / 0.131;      // terrain_mat's detail_luma
	ALBEDO = COLOR.rgb * vec3(0.78, 0.67, 0.77) * (0.82 + 0.36 * d) * (0.80 + 0.40 * v) * mix(clamp(l, 0.55, 1.45), 1.0, smoothstep(60.0, 220.0, dist));
	ROUGHNESS = 0.95;
	SPECULAR = 0.25;
}
