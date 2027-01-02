// Buildings of the simple map (scripts/far_map.gd): one block with a roof, drawn once for every building.
// UV: 0 wall, 1 roof / side (the face's kind) and y code (0 foot, 1 eaves, 2 ridge). UV2: where on the block, -0.5 to 0.5.
shader_type spatial;
render_mode world_vertex_coords, cull_disabled;

#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/far_lights.gdshaderinc"

uniform float reach = 6000.0;              // m: further off only the picture on the ground shows the houses
instance uniform float gone = 0.0;         // 1: the full tile is there, and this stands inside its buildings until all of them are

varying flat vec3 roof_col;
varying flat float seed;
varying vec3 wn;
varying vec3 wpos;
varying vec2 wall;

void vertex() {
	vec3 sx = MODEL_MATRIX[0].xyz; vec3 sz = MODEL_MATRIX[2].xyz;
	float lx = length(sx); float lz = length(sz); float h = MODEL_MATRIX[1].y;
	vec3 o = MODEL_MATRIX[3].xyz;
	float hip = step(6.0, INSTANCE_CUSTOM.a);
	float rise = (INSTANCE_CUSTOM.a - 8.0 * hip) * h;
	float inset = hip * min(0.45, 0.5 * lz / lx);
	vec2 p = UV2;
	if (UV.y > 1.5) { p.x *= 1.0 - 2.0 * inset; }
	vec3 ax = sx / lx; vec3 az = sz / lz;
	// size on the screen: small ones go sooner, sinking into the ground
	float mine = reach * clamp(0.55 * pow(lx * lz * h / 450.0, 0.3333), 0.45, 1.0);
	float stand = 1.0 - smoothstep(mine * 0.8, mine, distance(o, CAMERA_POSITION_WORLD));
	float y = UV.y < 0.5 ? 0.0 : (UV.y < 1.5 ? h : h + rise);
	p *= vec2(1.0) - min(vec2(0.9 * gone) / vec2(lx, lz), vec2(0.5));
	VERTEX = o + sx * p.x + sz * p.y + vec3(0.0, (y - 0.6 * gone * step(0.5, y)) * stand, 0.0);
	if (stand <= 0.0) { VERTEX = o - vec3(0.0, 50.0, 0.0); }
	vec3 n;
	if (UV.x < 0.5) { n = abs(NORMAL.y) > 0.5 ? vec3(0.0, 1.0, 0.0) : (UV.x > 0.2 ? ax * sign(p.x) : az * sign(p.y)); }
	else if (UV.x < 1.5) { n = normalize(az * sign(UV2.y) * rise + vec3(0.0, lz * 0.5, 0.0)); }
	else { n = hip > 0.5 ? normalize(ax * sign(UV2.x) * rise + vec3(0.0, inset * lx + 0.01, 0.0)) : ax * sign(UV2.x); }
	NORMAL = n;
	wn = n;
	wpos = VERTEX;
	seed = COLOR.a;
	roof_col = (UV.x > 0.5 && (UV.x < 1.5 || hip > 0.5)) ? INSTANCE_CUSTOM.rgb : vec3(-1.0);
	wall = vec2(UV.x > 0.2 ? p.y * lz : p.x * lx, y);
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);      // (the engine has turned it round on faces wound the other way)
	if (roof_col.r >= 0.0) {
		ALBEDO = roof_col * (0.86 + 0.24 * vnoise(wpos.xz * 0.35));
		ROUGHNESS = 0.82;
		SPECULAR = 0.24;
	} else {
		ALBEDO = COLOR.rgb * 0.80;
		ROUGHNESS = 0.85;
		SPECULAR = 0.3;
		EMISSION = far_windows(wall, seed, length(VERTEX));
	}
}