// River and estuary water: moving ripples, sky reflections, sun glints.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/cuts.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.10, 0.17, 0.20);
uniform vec3 murky : source_color = vec3(0.22, 0.27, 0.24);

uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec4 rect;
uniform bool use_mask = false;

varying vec3 wpos;

float waves(vec2 p, float t) {
	return vnoise(p * 0.12 + vec2(t * 0.05, t * 0.03)) * 0.6
		+ vnoise(p * 0.45 - vec2(t * 0.12, -t * 0.08)) * 0.3
		+ vnoise(p * 1.7 + vec2(t * 0.3, t * 0.2)) * 0.12;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (in_cut(wpos.xz)) {
		discard;
	}
	if (use_mask) {
		vec2 uv = (wpos.xz - rect.xy) / rect.zw;
		if (uv.x <= 0.0 || uv.y <= 0.0 || uv.x >= 1.0 || uv.y >= 1.0 || texture(mask, uv).r < 0.5) {
			discard;
		}
	}
	float distance_fade=smoothstep(32.,420.,length(VERTEX));
	float e = 0.3 + 1.2*distance_fade;
	float h0 = waves(wpos.xz, TIME);
	float hx = waves(wpos.xz + vec2(e, 0.0), TIME);
	float hz = waves(wpos.xz + vec2(0.0, e), TIME);
	vec3 nw = normalize(vec3((h0 - hx) * 0.9, e, (h0 - hz) * 0.9));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = mix(deep, murky, fbm(wpos.xz * 0.004));
	ROUGHNESS = 0.14+0.19*distance_fade;
	METALLIC = 0.0;
	SPECULAR = 0.65;
}
