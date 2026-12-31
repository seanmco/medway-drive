// A car's body in the mirror picture: black, so lamps behind it leave no streak through it.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
varying flat float gy;
void vertex() {
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0); w.y = 2.0 * INSTANCE_CUSTOM.x - w.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * w;
}
void fragment() { ALBEDO = vec3(0.0); }
