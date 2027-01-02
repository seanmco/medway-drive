// Single trees of the simple map (scripts/far_map.gd): a pointed ball of eight triangles that sinks into the ground far off.
shader_type spatial;
render_mode world_vertex_coords, cull_disabled;

#include "res://shaders/noise.gdshaderinc"
uniform float reach = 2600.0;
instance uniform float gone = 0.0;
varying vec3 col;
varying vec3 wn;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float far = reach * (0.7 + 0.3 * hash12(o.xz));
	float k = (1.0 - gone) * (1.0 - smoothstep(far * 0.8, far, distance(o, CAMERA_POSITION_WORLD)));
	wn = normalize(VERTEX - o - vec3(0.0, 0.45 * MODEL_MATRIX[1].y, 0.0));
	VERTEX = o + (VERTEX - o) * k - vec3(0.0, k <= 0.0 ? 50.0 : 0.0, 0.0);
	col = mix(vec3(0.050, 0.085, 0.022), vec3(0.085, 0.110, 0.030), hash12(o.zx)) * (0.75 + 0.35 * wn.y);
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}