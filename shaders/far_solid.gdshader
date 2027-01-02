// Big buildings of other shapes, and bridges, of the simple map (scripts/far_map.gd). CUSTOM0: the colour; its a: 1 roof or road, 0 wall.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/far_lights.gdshaderinc"
instance uniform float gone = 0.0;

varying vec3 wpos;
varying vec4 col;

void vertex() {
	col = CUSTOM0;
	VERTEX.y -= 0.35 * gone;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	if (dot(n, VIEW) < 0.0) { n = -n; }
	NORMAL = n;
	vec3 w = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	ALBEDO = col.rgb * (col.a > 0.5 ? 0.95 : 0.85);
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
	if (col.a < 0.5 && abs(w.y) < 0.3) { EMISSION = far_windows(vec2(dot(wpos.xz, normalize(vec2(-w.z, w.x))), wpos.y), 0.3, length(VERTEX)); }
}