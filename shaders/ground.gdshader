// Grass everywhere, cut away where the water map says river or sea (the water plane sits below).
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/cuts.gdshaderinc"

uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec4 rect; // x0, z0, width, height of the water map in metres
uniform vec3 grass : source_color = vec3(0.36, 0.47, 0.25);
uniform vec3 dry : source_color = vec3(0.52, 0.55, 0.33);
uniform vec3 mud : source_color = vec3(0.42, 0.38, 0.30);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = (wpos.xz - rect.xy) / rect.zw;
	float m = 0.0;
	if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
		m = texture(mask, uv).r;
	}
	if (m > 0.5 || in_cut(wpos.xz)) {
		discard;
	}
	float n = fbm(wpos.xz * 0.02);
	float d = fbm(wpos.xz * 0.35);
	vec3 col = mix(grass, dry, smoothstep(0.35, 0.75, n)) * (0.85 + 0.3 * d);
	col = mix(col, mud, smoothstep(0.2, 0.48, m));
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
