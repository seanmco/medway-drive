// Clipped hedges, shrubs and crowns of the Hoo street fronts: leaf-sized light and dark in the instance's colour.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/noise.gdshaderinc"

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV.x > 0.001) {
		// a leaf card: lit as part of the round mass it stands on
		NORMAL = normalize(UV.x > 1.5 ? vec3(0.0, VERTEX.y - 0.55, VERTEX.z) : VERTEX - vec3(0.0, 0.42, 0.0));
	}
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float leaves(vec2 p) {
	return vnoise(p * 27.0) * 0.6 + vnoise(p * 11.0 + 3.7) * 0.4;
}

void fragment() {
	if (!FRONT_FACING) {
		// the back of a leaf card is lit like its front
		NORMAL = -NORMAL;
	}
	vec3 b = abs(wnrm);
	b /= b.x + b.y + b.z;
	float n = leaves(wpos.zy) * b.x + leaves(wpos.xz) * b.y + leaves(wpos.xy) * b.z;
	float big = vnoise(wpos.xz * 1.6 + wpos.y * 1.3);
	float mid = vnoise(wpos.xz * 5.3 + wpos.y * 4.1) * b.y + vnoise(wpos.xy * 5.3) * b.z + vnoise(wpos.zy * 5.3) * b.x;
	// the outline breaks up into leaves instead of ending in a smooth edge
	float rim = abs(dot(normalize(NORMAL), VIEW));
	if (UV.x > 0.001) {
		vec2 q = (UV.x > 1.5 ? UV - vec2(2.0, 0.0) : UV) * 2.0 - 1.0;
		float cut = vnoise(q * 3.1 + wpos.xz * 2.0) * 0.55 + vnoise(q * 7.5 + wpos.yx * 3.0) * 0.45;
		if (length(q) + (0.5 - cut) * 1.5 > 0.82) discard;
	} else if (rim < 0.62 && n * 0.6 + mid * 0.4 < 0.52 - rim * 0.7) discard;
	float far = smoothstep(18.0, 70.0, length(VERTEX));
	float l = mix(smoothstep(0.3, 0.7, n), 0.5, far);
	vec3 c = COLOR.rgb * (0.48 + 1.1 * l) * (0.8 + 0.3 * big) * (0.72 + 0.62 * smoothstep(0.2, 0.8, mid));
	c = mix(c, c * vec3(1.25, 1.12, 0.8), smoothstep(0.72, 0.9, n) * (1.0 - far));
	ALBEDO = c;
	NORMAL = normalize(NORMAL + (l - 0.5) * 0.5 * vec3(1.0, -0.4, 0.3) * (1.0 - far));
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
