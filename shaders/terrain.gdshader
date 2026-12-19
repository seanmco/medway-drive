// LIDAR ground: land cover from the map (fields, woods, housing, car parks) over grass and soil,
// mud on the tidal foreshore, bare earth on steep banks. Cut away over open cuttings.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/cuts.gdshaderinc"

uniform sampler2D land : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D asphalt : filter_linear, repeat_disable;
uniform bool has_asphalt = false;
uniform bool has_land = false;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec4 rect; // x0, z0, width, height of the water map in metres
uniform float water_level = 1.0;
uniform vec4 hole = vec4(0.0, 0.0, -1.0, 0.0); // far ground only: x, z, radius where the detailed tiles are
uniform vec3 grass : source_color = vec3(0.36, 0.47, 0.25);
uniform vec3 dry : source_color = vec3(0.52, 0.55, 0.33);
uniform vec3 mud : source_color = vec3(0.40, 0.36, 0.29);
uniform vec3 soil : source_color = vec3(0.45, 0.38, 0.28);
uniform vec3 chalk : source_color = vec3(0.78, 0.76, 0.68);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (has_asphalt && texture(asphalt,UV).r>0.5) discard;
	if (in_cut(wpos.xz)) {
		discard;
	}
	if (hole.z > 0.0 && length(wpos.xz - hole.xy) < hole.z) {
		discard;
	}
	float n = fbm(wpos.xz * 0.02);
	float d = fbm(wpos.xz * 0.35);
	vec3 col = mix(grass, dry, smoothstep(0.35, 0.75, n)) * (0.85 + 0.3 * d);
	if (has_land) {
		vec4 lc = texture(land, UV);
		col = mix(col, lc.rgb * (0.82 + 0.36 * d), lc.a * 0.92);
	}
	// steep slopes: worn grass, then bare soil, then the chalk of the North Downs pits
	float steep = 1.0 - wnrm.y;
	col = mix(col, soil * (0.8 + 0.4 * d), smoothstep(0.12, 0.3, steep));
	col = mix(col, chalk * (0.85 + 0.25 * d), smoothstep(0.45, 0.65, steep) * smoothstep(8.0, 20.0, wpos.y));
	// tidal mud below and just above the water line, along the river and the sea only
	vec2 muv = (wpos.xz - rect.xy) / rect.zw;
	float wet = 0.0;
	if (muv.x > 0.0 && muv.y > 0.0 && muv.x < 1.0 && muv.y < 1.0) {
		wet = texture(mask, muv).r;
	}
	wet = max(smoothstep(0.0, 0.3, wet), step(wpos.y, water_level));
	col = mix(col, mud * (0.8 + 0.3 * d), wet * (1.0 - smoothstep(water_level + 0.4, water_level + 1.6, wpos.y)));
	float variation = vnoise(wpos.xz*.077)*.6+vnoise(wpos.xz*1.4)*.4;
	float green=smoothstep(.0,.038,col.g-col.r);
	col=mix(col,col*vec3(.78,.67,.77),green);
	col*=.80+.40*variation;
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.45, 1.0 - smoothstep(water_level, water_level + 0.8, wpos.y));
	SPECULAR = 0.25;
}
