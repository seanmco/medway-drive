// Water thrown up behind the wheels of a car on a wet road: soft puffs, facing the camera, lit by the street lamps' picture.
// Per puff: the transform is a place and a size; custom data: strength, red light of the car's own tail lamps, a number of its own, height above the road.
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/lamp_field.gdshaderinc"
global uniform float night;
varying flat vec4 cu;
varying flat vec3 li;
varying float high;      // metres above the road
void vertex() {
	cu = INSTANCE_CUSTOM;
	vec3 w = MODEL_MATRIX[3].xyz; float size = length(MODEL_MATRIX[0].xyz);
	vec4 f = lamp_read(w.xz);
	li = f.rgb * (1.0 - smoothstep(3.0, 6.0, abs(w.y - lamp_base(f)))) * 0.55 + mix(vec3(0.46, 0.48, 0.50), vec3(0.080, 0.075, 0.070), night) + vec3(0.55, 0.022, 0.014) * cu.g;
	high = cu.a + VERTEX.y * 2.0 * size;
	vec3 c = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	cu.r *= smoothstep(0.8, 2.5, length(c));
	vec3 v = c + vec3(VERTEX.xy * 2.0 * size, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
	vec4 n = PROJECTION_MATRIX * vec4(v * (1.0 - min(1.4 / max(length(v), 0.01), 0.5)), 1.0);      // as if 1.4 m nearer, so the road never cuts a puff
	POSITION.z = n.z / n.w * POSITION.w;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float r = length(q);
	float body = max(1.0 - r, 0.0); body *= body * (0.6 + 0.8 * vnoise(q * 2.3 + cu.b * 40.0));
	ALBEDO = li; ALPHA = clamp(body * cu.r * smoothstep(-0.35, 0.25, high), 0.0, 0.6);      // no hard line where a puff meets the road
}
