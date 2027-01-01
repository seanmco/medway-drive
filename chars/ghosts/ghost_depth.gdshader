shader_type spatial;
// Drawn before ghost.gdshader: adds no light, only lays the ghost's nearest surface into the depth buffer (4 mm further off, so that the
// picture itself always passes).
render_mode blend_add, unshaded, cull_back, depth_draw_always, shadows_disabled;

#include "res://chars/ghosts/ghost_move.gdshaderinc"

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	over = w.y - MODEL_MATRIX[3].y;
	w = loose(w, COLOR.r, COLOR.g);
	wpos = w;
	vec4 v = VIEW_MATRIX * vec4(w, 1.0);
	v.z -= 0.004;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float edge;
	if (gone(wpos, over, edge)) {
		discard;
	}
	ALBEDO = vec3(0.0);
	ALPHA = 1.0;
}
