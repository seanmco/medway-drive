// Flat map layers (fields, pavements, roads, markings): vertex colour plus world-space grain.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/cuts.gdshaderinc"

uniform float grain = 0.3;
uniform float rough = 0.85;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// ground-level layers (fields, paths) are cut away over a cutting; the sunken road itself is lower
	if (abs(wpos.y) < 0.08 && in_cut(wpos.xz)) {
		discard;
	}
	float n = vnoise(wpos.xz * 0.15) * 0.5 + vnoise(wpos.xz * 1.3) * 0.3 + hash12(floor(wpos.xz * 12.0)) * 0.2;
	ALBEDO = COLOR.rgb * (1.0 - grain * 0.5 + grain * n);
	float near_detail = 1.0 - smoothstep(12.0,50.0,length(VERTEX));
	if (rough > 0.77 && rough < 0.79 && near_detail > 0.0) {
		float grit = hash12(floor(wpos.xz * 45.0))-0.5;
		float patch = smoothstep(0.55,0.72,vnoise(wpos.xz*0.37+vnoise(wpos.xz*1.5)*0.15));
		ALBEDO *= 1.0 + near_detail*(0.14*grit - 0.11*patch);
	}
	ROUGHNESS = rough - 0.15 * n;
	SPECULAR = 0.35;
}
