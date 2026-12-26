// Everything of the Hoo street fronts but leaves, paving and lawns, in one material. COLOR = the thing's own colour; its
// alpha says what it is of: 1 brick, 0.8 wood, 0.6 concrete, 0.4 paint. The bricks are those of shaders/sv_hoo_house.gdshader,
// of the same size and as quiet, so that a garden wall belongs to the house behind it.
shader_type spatial;

#include "res://shaders/noise.gdshaderinc"

uniform sampler2D brick_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D conc_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float brick_per_m = 1.05;
uniform vec3 brick_mean : source_color = vec3(0.52, 0.416, 0.33);
uniform vec3 conc_mean : source_color = vec3(0.64, 0.6, 0.53);

varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(w_nrm);
	vec2 uv = abs(n.y) > 0.7 ? w_pos.xz : vec2(dot(w_pos.xz, normalize(vec2(-n.z, n.x) + vec2(1e-5))), -w_pos.y);
	vec3 brick = texture(brick_tex, uv * brick_per_m).rgb / brick_mean;
	vec3 conc = texture(conc_tex, uv * 0.4).rgb / conc_mean;
	vec3 col = COLOR.rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
	if (COLOR.a > 0.9) {
		col *= vec3(1.15, 1.35, 1.35) * mix(vec3(1.0), brick, 0.5) * (0.84 + 0.28 * fbm(uv * vec2(0.74, 0.53)));
	} else if (COLOR.a > 0.7) {
		// boards: a little grain along them
		col *= 0.9 + 0.2 * vnoise(vec2(uv.x * 60.0, uv.y * 3.0)) * (1.0 - smoothstep(8.0, 25.0, length(VERTEX)));
	} else if (COLOR.a > 0.5) {
		col *= mix(vec3(1.0), conc, 0.8) * (0.82 + 0.3 * fbm(w_pos.xz * 3.0 + w_pos.y * 2.0));
	} else {
		ROUGHNESS = 0.6;
		SPECULAR = 0.35;
	}
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
}
