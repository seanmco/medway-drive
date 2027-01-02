// Street lamps of the simple map after dark (scripts/far_map.gd): one point of light for each, as the glow round a lamp's head.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

global uniform float night;
varying float power;

void vertex() {
	float d = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	// 2 m of glow; far off a point keeps its size on the screen and grows fainter instead
	float px = 2.6 * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 / max(d, 1.0);
	POINT_SIZE = clamp(px, 2.5, 9.0);
	power = night * min(1.0, max(px / 2.5, 0.25));
}

void fragment() {
	float r = length(POINT_COORD - vec2(0.5)) * 2.0;
	ALBEDO = vec3(1.0, 0.80, 0.55) * power * 1.6 * pow(max(1.0 - r, 0.0), 1.5);
}