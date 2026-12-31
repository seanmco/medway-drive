// Small crowns of water where drops hit the road, close to the camera.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/lamp_field.gdshaderinc"
#include "res://shaders/rain_cover.gdshaderinc"
global uniform float rain;
global uniform float night;
uniform vec3 ground = vec3(0.0);       // height at the camera, slope along x and z
uniform float t = 0.0;
varying flat vec3 li;
varying flat float age;
void vertex() {
	vec4 cu = INSTANCE_CUSTOM; float tt = t * 3.2 + cu.w; float n = floor(tt); age = fract(tt);
	vec2 cam = CAMERA_POSITION_WORLD.xz; vec2 s = vec2(hash12(cu.xy * 91.0 + n * 3.7), hash12(cu.yz * 77.0 + n * 5.3));
	vec2 p = fract(s - cam / 22.0) * 22.0 - 11.0; float d = length(p);
	vec3 w = vec3(cam.x + p.x, ground.x + dot(ground.yz, p), cam.y + p.y);
	vec3 right = normalize(vec3(-p.y, 0.0, p.x)); float k = 0.45 + 0.55 * age;
	w += right * VERTEX.x * 0.10 * k + vec3(0.0, (VERTEX.y + 0.5) * 0.055 * sin(3.1416 * min(age * 1.3, 1.0)) + 0.004, 0.0);
	vec4 f = lamp_read(w.xz);
	li = (f.rgb * 0.8 + mix(vec3(0.16), vec3(0.012, 0.014, 0.018), night)) * step(cu.x, rain) * (1.0 - age) * (1.0 - smoothstep(6.0, 11.0, d)) * open_sky(w);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0; q.y = -q.y;                   // up is +1
	float rim = abs(length(vec2(q.x, (q.y + 1.0) * 0.6)) - 0.75); float spikes = 0.5 + 0.5 * sin(q.x * 19.0);
	ALBEDO = li * (1.0 - smoothstep(0.0, 0.30, rim)) * mix(0.4, 1.0, spikes);
}
