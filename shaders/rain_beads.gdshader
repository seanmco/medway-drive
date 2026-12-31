// Drops on paint and glass: put it on a car's body and windows as material_overlay, near cars only.
shader_type spatial;
render_mode blend_mix, cull_back, shadows_disabled, depth_draw_never;
#include "res://shaders/noise.gdshaderinc"
global uniform float wet;
varying vec3 o;
varying vec3 on;
void vertex() { on = NORMAL; o = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); }
vec3 beads(vec2 p, float cell, float amount) {      // lean x, y and how much of a drop
	vec2 q = p / cell; vec2 i = floor(q); float h = hash12(i + 5.0);
	vec2 c = i + 0.3 + 0.4 * vec2(hash12(i + 1.7), hash12(i + 8.3)); float r = 0.12 + 0.20 * h * h;
	vec2 d = (q - c) / r; float l = dot(d, d);
	return h > 1.0 - amount || l > 1.0 ? vec3(0.0) : vec3(d, 1.0 - smoothstep(0.7, 1.0, l));
}
void fragment() {
	float dist = length(VERTEX); float seen = 1.0 - smoothstep(6.0, 11.0, dist);
	if (wet < 0.05 || seen <= 0.0) { discard; }
	vec3 a = abs(on); vec2 p; vec3 u; vec3 v;
	if (a.y > a.x && a.y > a.z) { p = o.xz; u = vec3(1, 0, 0); v = vec3(0, 0, 1); }
	else if (a.x > a.z) { p = o.zy; u = vec3(0, 0, 1); v = vec3(0, 1, 0); }
	else { p = o.xy; u = vec3(1, 0, 0); v = vec3(0, 1, 0); }
	if (a.y < 0.7) { float lane = floor(p.x / 0.016); p.y += TIME * 0.02 * step(0.82, hash12(vec2(lane, 3.0))) ; }     // some run down steep faces
	vec3 b = beads(p, 0.016, 0.75 * wet); if (b.z <= 0.0) { b = beads(p + 0.31, 0.009, 0.6 * wet); }
	if (b.z <= 0.0) { discard; }
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(u * b.x + v * b.y, 0.0)).xyz * 0.8);
	ALBEDO = vec3(0.02); ROUGHNESS = 0.08; SPECULAR = 0.6; ALPHA = b.z * 0.42 * seen;
}
