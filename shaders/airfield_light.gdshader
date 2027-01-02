// Runway lights seen from afar: one little glow for each lamp that always faces the viewer and never gets smaller than a few
// pixels, so the runway can be found at night from the air. scripts/airfield.gd puts them out as one multimesh.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

global uniform float night;
varying float dist;

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	dist = length(c - CAMERA_POSITION_WORLD);
	float s = clamp(dist * 0.0055, 0.35, 9.0);
	mat4 m = mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, vec4(c, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

void fragment() {
	float r = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	float k = r * r * 0.9 + smoothstep(0.62, 0.8, r) * 2.2;
	ALBEDO = COLOR.rgb * k;
	ALPHA = night * exp(-dist / 2600.0);
}