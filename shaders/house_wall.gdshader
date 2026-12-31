// Brick, stone, slate and concrete of the house types: the surfaces of surf_wall and surf_roof, chosen for each part of each house.
// UV2.x: 0 wall, 1 dressing, 2 roof, 3 chimney, 4 concrete, 5 garden wall, 6 ridge and floor tiles, 7 path. COLOR.r shade, COLOR.g streaks below a sill.
shader_type spatial;
#define HOUSE
#include "res://shaders/surf_wall_roof.gdshaderinc"
#include "res://shaders/house_look.gdshaderinc"
varying flat vec3 v_col;
varying flat int v_kind;
varying float v_foot;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wnrm = MODEL_NORMAL_MATRIX * NORMAL; v_foot = VERTEX.y;
	vec4 h = INSTANCE_CUSTOM; int slot = int(UV2.x + 0.5); int wl = part_of(h.x, 1, 32) % 20; int dr = part_of(h.x, 32, 8); int rf = part_of(h.y, 1, 8); int gw = part_of(h.z, 8, 8) % 4;
	int orig = wl; if (WALL_KIND[wl] > 2) { orig = part_of(h.z, 256, 8); }           // what is under the paint: chimneys and garden walls are seldom painted
	v_kind = WALL_KIND[wl]; v_col = WALL_COL[wl]; v_roof = 0.0; float t = 0.92 + 0.16 * fract(h.w * 0.377);
	if (slot == 0) { v_col *= t; }
	else if (slot == 1) { v_kind = DRESS_KIND[dr]; v_col = DRESS_COL[dr]; }
	else if (slot == 2) { v_kind = ROOF_KIND[rf]; v_col = ROOF_COL[rf] * t; v_roof = 1.0; }
	else if (slot == 3) { v_kind = WALL_KIND[orig]; v_col = WALL_COL[orig] * 0.72; }
	else if (slot == 4) { v_kind = 8; v_col = vec3(0.36, 0.34, 0.30); }
	else if (slot == 5) { v_kind = gw == 3 ? 5 : (gw == 0 ? WALL_KIND[orig] : gw - 1); v_col = gw == 3 ? vec3(0.60, 0.57, 0.50) : (gw == 0 ? WALL_COL[orig] : (gw == 1 ? vec3(0.26, 0.10, 0.065) : vec3(0.37, 0.27, 0.15))); }
	else if (slot == 6) { v_kind = 5; v_col = vec3(0.17, 0.062, 0.040); }
	else { v_kind = 8; v_col = mix(vec3(0.33, 0.31, 0.27), vec3(0.20, 0.13, 0.10), step(0.6, fract(h.w * 0.731))); }
}
void fragment() {
	vec3 n = normalize(wnrm); bool flat_top = abs(n.y) > 0.994;
	vec3 along = flat_top ? vec3(1.0, 0.0, 0.0) : normalize(vec3(n.z, 0.0, -n.x)); vec3 up = cross(n, along);
	vec3 rel = (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
	vec2 m = vec2(dot(along, wpos), dot(up, wpos)); vec2 cam_m = vec2(dot(along, CAMERA_POSITION_WORLD), dot(up, CAMERA_POSITION_WORLD)); vec2 rel_m = vec2(dot(along, rel), dot(up, rel));
	if (v_kind == 6) { m.x *= 0.25; cam_m.x *= 0.25; rel_m.x *= 0.25; }      // boards run far between their joints
	float low = flat_top ? 0.0 : 1.0 - smoothstep(0.05, 0.95, v_foot + (vnoise(m * vec2(1.3, 0.9)) - 0.5) * 0.7);
	vec3 s_nrm; float s_ao; float s_rough; float s_spec; vec3 col;
	lay(v_kind, v_col, m, rel_m + mod(cam_m, WALL_M[v_kind]), along, up, n, length(VERTEX), low, COLOR.g, vec2(0.5 + 0.2 * COLOR.g), col, s_nrm, s_ao, s_rough, s_spec);
	col *= COLOR.r * mix(0.82, 1.0, smoothstep(0.0, 1.6, v_foot));
	EMISSION = col * (lamp_wall(wpos, n) + lantern_wall(wpos, n, v_foot));
	ALBEDO = col; ROUGHNESS = s_rough; SPECULAR = s_spec; AO = s_ao; AO_LIGHT_AFFECT = 0.5; NORMAL = normalize((VIEW_MATRIX * vec4(s_nrm, 0.0)).xyz);
}
