// Falling rain round the camera: thin streaks that wrap round in a box, lit by the street lamps' own light picture.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/lamp_field.gdshaderinc"
#include "res://shaders/rain_cover.gdshaderinc"
global uniform float rain;
global uniform float night;
uniform vec3 box = vec3(22.0, 12.0, 22.0);
uniform vec3 fall = vec3(0.9, -8.5, 0.4);    // metres a second, with the wind
uniform vec3 drift;                          // how far the rain has fallen (script, wrapped)
uniform vec3 cam_v;                          // the camera's own speed: driving makes the streaks lean
uniform mat4 car = mat4(1.0);                 // world to the player's car: no rain in there
uniform vec3 car_size = vec3(0.0);           // half width, height, half length
varying flat vec3 li;
varying flat float al;
float in_car(vec3 w) { vec3 q = (car * vec4(w, 1.0)).xyz; return step(abs(q.x), car_size.x) * step(-0.3, q.y) * step(q.y, car_size.y) * step(abs(q.z), car_size.z); }
void vertex() {
	vec4 cu = INSTANCE_CUSTOM;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = fract(cu.xyz + (drift - cam) / box) * box - box * 0.5; float d = length(p);
	vec3 v = fall * (0.85 + 0.3 * cu.w) - cam_v; vec3 len = v * mix(0.017, 0.034, rain);
	vec3 side = normalize(cross(v, p)); float w = max(0.0032, d * 0.0008);
	vec3 wp = cam + p + len * VERTEX.y + side * VERTEX.x * 2.0 * w;
	al = step(cu.w, rain) * smoothstep(0.6, 1.8, d) * (1.0 - smoothstep(0.35, 0.5, max(abs(p.x) / box.x, abs(p.z) / box.z))) * 0.0032 / w * mix(0.8, 1.9, rain);
	vec3 at = cam + p; al *= open_drop(at - vec3(0.0, 1.2, 0.0)); vec4 f = lamp_read(at.xz);
	if (car_size.x > 0.0) { al *= 1.0 - max(max(in_car(at), in_car(at + len * 0.5)), max(in_car(at - len * 0.5), max(in_car(at + len * 0.25), in_car(at - len * 0.25)))); }
	li = f.rgb * (1.0 - smoothstep(6.0, 10.0, at.y - lamp_base(f))) * 1.1 + mix(vec3(0.22, 0.24, 0.26), vec3(0.045, 0.045, 0.050), night);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	if (al <= 0.0) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }
}
void fragment() { ALBEDO = li * al * (1.0 - abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.7, UV.y); }
