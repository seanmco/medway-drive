shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// The house types of Hoo (scripts/lm_sv_hoo_knights.gd). One surface a house; UV.y says what a face is:
// 0 brick, 1 roof tiles, 2 hung tiles or panels, 3 glass (UV.x = window number), 4 paint and joinery (UV.x = part), 5 doorsteps.
// COLOR = left roof + 16 * left hung, right roof + 16 * right hung, left brick + 16 * right brick (of 255), seed;
// CUSTOM0 = left door + 16 * right door, left frames + 16 * right frames (of 255); UV2 = place on the model's front.

#include "res://shaders/noise.gdshaderinc"

uniform sampler2D brick_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float brick_per_m = 1.05;
uniform vec3 brick_mean : source_color = vec3(0.52, 0.416, 0.33);
uniform vec3 stone_mean : source_color = vec3(0.54, 0.494, 0.4);
global uniform float night;

// all sRGB
const vec3 TILES[16] = vec3[16](vec3(0.40, 0.325, 0.255), vec3(0.475, 0.31, 0.235), vec3(0.345, 0.275, 0.23), vec3(0.255, 0.23, 0.215),
	vec3(0.4, 0.205, 0.185), vec3(0.55, 0.43, 0.325), vec3(0.285, 0.30, 0.32), vec3(0.66, 0.38, 0.27), vec3(0.36, 0.24, 0.235), vec3(0.9, 0.9, 0.88),
	vec3(0.74, 0.5, 0.47), vec3(0.68, 0.545, 0.4), vec3(0.4, 0.41, 0.41), vec3(0.34, 0.215, 0.195), vec3(0.4, 0.27, 0.225), vec3(0.42, 0.33, 0.26));
const vec3 BRICKS[12] = vec3[12](vec3(0.535, 0.385, 0.305), vec3(0.64, 0.475, 0.4), vec3(0.6, 0.37, 0.28), vec3(0.62, 0.51, 0.37),
	vec3(0.49, 0.365, 0.285), vec3(0.88, 0.87, 0.84), vec3(0.72, 0.73, 0.73),
	vec3(0.47, 0.385, 0.31), vec3(0.63, 0.4, 0.3), vec3(0.84, 0.68, 0.62), vec3(0.42, 0.33, 0.26), vec3(0.6, 0.6, 0.58));
const vec3 DOORS[16] = vec3[16](vec3(0.88, 0.88, 0.86), vec3(0.09, 0.09, 0.1), vec3(0.2, 0.25, 0.31), vec3(0.6, 0.11, 0.11), vec3(0.2, 0.27, 0.38),
	vec3(0.55, 0.62, 0.5), vec3(0.11, 0.25, 0.17), vec3(0.32, 0.2, 0.13), vec3(0.36, 0.08, 0.09), vec3(0.45, 0.24, 0.33), vec3(0.64, 0.75, 0.63), vec3(0.42, 0.44, 0.46),
	vec3(0.3, 0.13, 0.1), vec3(0.11, 0.14, 0.21), vec3(0.62, 0.7, 0.76), vec3(0.6, 0.42, 0.22));
const vec3 FRAMES[4] = vec3[4](vec3(0.9, 0.9, 0.88), vec3(0.24, 0.15, 0.11), vec3(0.24, 0.25, 0.27), vec3(0.07, 0.07, 0.08));
const vec3 PARTS[24] = vec3[24](vec3(0.9), vec3(0.9), vec3(0.87, 0.87, 0.85), vec3(0.13, 0.12, 0.115), vec3(0.6, 0.58, 0.54), vec3(0.42, 0.29, 0.23),
	vec3(0.84, 0.84, 0.82), vec3(0.88, 0.88, 0.86), vec3(0.3, 0.3, 0.3), vec3(0.64, 0.61, 0.54), vec3(0.6, 0.565, 0.485),
	vec3(0.86, 0.68, 0.12), vec3(0.74, 0.75, 0.75), vec3(0.13, 0.24, 0.55), vec3(0.82, 0.47, 0.12), vec3(0.13, 0.14, 0.15), vec3(0.66, 0.11, 0.12),
	vec3(0.29, 0.17, 0.12), vec3(0.17, 0.19, 0.18), vec3(0.84, 0.84, 0.82), vec3(0.72, 0.64, 0.42), vec3(0.12, 0.38, 0.22), vec3(0.05, 0.06, 0.09), vec3(0.6, 0.72, 0.64));

varying vec3 l_pos;
varying float below;        // metres under the top of a doorstep
varying vec3 w_pos;
varying vec3 w_nrm;
varying flat vec4 cust;
varying flat vec4 inst;
varying flat vec2 what;

vec3 lin(vec3 c) {
	return pow(c, vec3(2.2));
}

int idx(float v, bool right) {
	int i = int(v + 0.5);
	return right ? i / 16 : i % 16;
}

void vertex() {
	l_pos = vec3(UV2, 0.0);
	below = -UV2.y;
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	cust = vec4(floor(COLOR.rgb * 255.0 + 0.5), COLOR.a);
	inst = vec4(floor(CUSTOM0.rg * 255.0 + 0.5), 0.0, 0.0);
	what = UV;
}

vec3 brickwork(vec3 tint, vec3 n, inout vec3 bump) {
	vec2 uv;
	if (abs(n.y) > 0.7) uv = w_pos.xz;
	else uv = vec2(dot(w_pos.xz, normalize(vec2(-n.z, n.x))), -w_pos.y);
	uv *= brick_per_m;
	bump = texture(brick_nrm, uv).rgb;
	vec3 c = mix(vec3(1.0), texture(brick_tex, uv).rgb / brick_mean, 0.42) * tint;
	float g = fbm(vec2(uv.x * 0.7, uv.y * 0.5));
	c *= 0.9 + 0.2 * g;
	return c * mix(0.8, 1.0, what.y > 4.5 ? 0.6 : smoothstep(0.0, 0.7, l_pos.y));      // damp and dirt near the ground
}

// tiles in courses: `rib` is the width of one, `course` the height showing
vec3 tilework(vec3 tint, vec3 n, float rib, float course, float moss, inout vec3 nw) {
	vec2 h = normalize(vec2(-n.z, n.x) + vec2(1e-5));
	vec2 q = vec2(dot(w_pos.xz, h) / rib, w_pos.y / max(length(n.xz), 0.25) / course);
	vec2 fw = fwidth(q);
	float near = 1.0 - smoothstep(0.25, 0.7, max(fw.x, fw.y));
	vec2 id = floor(q);
	vec2 f = fract(q);
	float r = hash12(id + floor(cust.a * 91.0));
	float wave = sin(f.x * TAU);
	float shade = 1.0 + near * (0.09 * wave - 0.42 * (1.0 - smoothstep(0.0, 0.16, f.y)) - 0.2 * (1.0 - smoothstep(0.0, 0.08, f.x)));
	nw = normalize(n + near * 0.13 * wave * vec3(h.x, 0.0, h.y));
	vec3 c = tint * shade * (1.0 + mix(0.05, 0.3, near) * (r - 0.5));
	float p = fbm(w_pos.xz * 0.6 + w_pos.y * 0.9);
	c *= 0.8 + 0.42 * p;
	float m = moss * smoothstep(0.5, 0.72, fbm(w_pos.xz * 1.7 + 7.3)) * step(0.3, n.y);
	return mix(c, vec3(0.16, 0.155, 0.075), m * 0.5);
}

// goods in rows: cell = one pack's width and the shelf spacing; near the eye single packs, further off their average
vec3 packs(vec2 p, vec2 cell, float seed, vec3 a, vec3 b, vec3 c) {
	vec2 q = p / cell;
	vec2 id = floor(q);
	vec2 f = fract(q);
	float r = hash12(id + seed);
	float set = hash12(vec2(floor(id.x / 3.0) + seed, id.y * 1.7));      // three or so of a kind side by side
	vec3 k = (set < 0.36 ? a : (set < 0.7 ? b : c)) * (0.7 + 0.5 * r);
	k = mix(k, vec3(0.8), 0.7 * step(0.3, f.y) * step(f.y, 0.48));       // labels
	float tall = 0.45 + 0.35 * hash12(vec2(set * 91.0, id.y));
	float there = step(0.07, f.x) * step(f.y, tall) * step(0.08, r);
	vec3 one = k * there + vec3(0.03) * (1.0 - there);
	one = mix(one, vec3(0.42, 0.41, 0.38), step(0.94, f.y));             // the shelf above
	float near = 1.0 - smoothstep(0.3, 0.9, max(fwidth(q.x), fwidth(q.y)));
	return mix((a + b + c) * 0.2, one, near);
}

// The room behind a shop window, 5.75 m wide: p on the glass in metres from its left end and the pavement, ray from the
// eye (right, up, in). Three depths: what stands in the window, a stand in the middle of the floor, the back wall.
vec3 shop_room(int shop, vec2 p, vec3 ray) {
	vec3 d = ray / ray.z;
	vec3 wall = shop == 4 ? lin(vec3(0.42, 0.36, 0.34)) : (shop == 5 ? lin(vec3(0.6, 0.56, 0.46)) : lin(vec3(0.76, 0.76, 0.72)));
	// the shell: back wall 4.2 m in, side walls, floor, ceiling with two rows of tubes
	float z = 4.2;
	vec3 c = wall;
	float sx = d.x > 0.0 ? (5.75 - p.x) / d.x : (d.x < 0.0 ? -p.x / d.x : 99.0);
	float sy = d.y > 0.0 ? (2.75 - p.y) / d.y : (d.y < 0.0 ? (0.05 - p.y) / d.y : 99.0);
	int face = 0;
	if (sx < z) { z = sx; face = 1; }
	if (sy < z) { z = sy; face = d.y > 0.0 ? 2 : 3; }
	vec2 h = p + d.xy * z;
	if (face == 1) {
		c = wall * 0.75;
		if (shop != 4 && shop != 1 && h.y < 2.0) c = packs(vec2(z, h.y), vec2(0.13, 0.36), 5.0 + float(shop), lin(vec3(0.7, 0.3, 0.2)), lin(vec3(0.75, 0.66, 0.4)), lin(vec3(0.3, 0.42, 0.5))) * 0.8;
	} else if (face == 2) {
		c = wall * 0.7 + vec3(1.1, 1.08, 0.98) * step(abs(fract(h.x / 2.9) - 0.5), 0.03) * (shop == 4 ? 0.1 : 1.0);
	} else if (face == 3) {
		vec2 tile = fract(vec2(h.x, z) / 0.45);
		c = lin(vec3(0.5, 0.47, 0.42)) * (0.85 + 0.15 * step(0.04, tile.x) * step(0.04, tile.y)) * (shop == 1 ? 0.6 : 1.0);
	} else if (shop == 0) {
		// drinks in lit cupboards
		c = packs(h, vec2(0.09, 0.33), 2.0, lin(vec3(0.75, 0.2, 0.15)), lin(vec3(0.25, 0.55, 0.3)), lin(vec3(0.3, 0.45, 0.72))) * 1.25;
		c = mix(c, vec3(0.6), step(fract(h.x / 0.72), 0.07));
		c = h.y > 2.05 ? lin(vec3(0.3, 0.42, 0.55)) : c;
	} else if (shop == 1) {
		// three mirrors with a lamp over each
		vec2 m = vec2(abs(mod(h.x, 1.9) - 0.95), abs(h.y - 1.45));
		c = m.x < 0.42 && m.y < 0.6 ? lin(vec3(0.6, 0.66, 0.68)) : c;
		c = m.x < 0.46 && m.y < 0.64 && (m.x > 0.42 || m.y > 0.6) ? lin(vec3(0.2, 0.19, 0.18)) : c;
		c += vec3(1.0, 0.9, 0.7) * step(m.x, 0.3) * step(abs(h.y - 2.2), 0.04);
	} else if (shop == 2) {
		c = h.y < 2.0 ? packs(h, vec2(0.1, 0.27), 3.0, lin(vec3(0.86, 0.87, 0.85)), lin(vec3(0.55, 0.75, 0.68)), lin(vec3(0.4, 0.5, 0.75))) : c;
	} else if (shop == 5) {
		c = h.y < 2.1 ? packs(h, vec2(0.085, 0.4), 4.0, lin(vec3(0.2, 0.28, 0.16)), lin(vec3(0.3, 0.12, 0.13)), lin(vec3(0.66, 0.58, 0.36))) : c;
	} else if (shop == 4) {
		// a dark curtain in folds
		c = lin(vec3(0.32, 0.17, 0.19)) * (0.7 + 0.35 * sin(h.x * 22.0));
	}
	c *= 1.0 - 0.07 * z;
	// the middle of the floor, 2 m in
	if (z > 2.0) {
		vec2 m = p + d.xy * 2.0;
		if (shop == 0 || shop == 5) {
			float in_row = step(0.5, m.x) * step(m.x, 4.9) * step(0.1, abs(m.x - 2.7));
			if (m.y < 1.38 && in_row > 0.5) c = packs(m, vec2(0.15, 0.34), 7.0 + float(shop), lin(vec3(0.8, 0.58, 0.2)), lin(vec3(0.62, 0.2, 0.18)), lin(vec3(0.36, 0.5, 0.32))) * 0.9;
		} else if (shop == 1) {
			// chairs: seat, back and foot
			float x = abs(mod(m.x, 1.9) - 0.95);
			if ((x < 0.27 && m.y > 0.5 && m.y < 1.12) || (x < 0.36 && m.y > 0.42 && m.y < 0.6) || (x < 0.05 && m.y < 0.5) || (x < 0.25 && m.y < 0.08)) c = lin(vec3(0.13, 0.12, 0.13));
		} else if (shop == 2) {
			if (m.y < 1.0 && m.x > 2.6) c = m.y > 0.94 ? lin(vec3(0.5, 0.42, 0.32)) : lin(vec3(0.82, 0.82, 0.8));
			if (m.y < 1.5 && m.x < 1.9 && m.x > 0.5) c = packs(m, vec2(0.12, 0.3), 9.0, lin(vec3(0.8, 0.62, 0.66)), lin(vec3(0.86, 0.86, 0.82)), lin(vec3(0.4, 0.62, 0.6)));
		}
	}
	// in the window itself, 0.45 m in, from the sill up
	vec2 w = p + d.xy * 0.45;
	float up = w.y - 0.47;
	if (shop == 0) {
		// fruit boxes, tilted, and a stack of cartons
		float b = floor(w.x / 0.56);
		float r = hash12(vec2(b, 3.0));
		float top = r < 0.55 ? 0.24 : (r < 0.75 ? 0.62 : 0.0);
		float in_box = step(0.04, fract(w.x / 0.56));
		if (up > 0.0 && up < top && in_box > 0.5) {
			c = r < 0.55 ? (up < 0.12 ? lin(vec3(0.45, 0.33, 0.2)) : mix(lin(vec3(0.75, 0.42, 0.12)), lin(vec3(0.35, 0.5, 0.18)), step(0.3, r)) * (0.6 + 0.8 * hash12(floor(w * 14.0)))) : lin(vec3(0.6, 0.47, 0.32)) * (0.75 + 0.3 * step(0.03, abs(fract(up / 0.31) - 0.5)));
		}
	} else if (shop == 1) {
		// two pot plants and a row of bottles
		float x = min(abs(w.x - 0.5), abs(w.x - 5.1));
		if (up > 0.0 && up < 0.22 && x < 0.13) c = lin(vec3(0.75, 0.73, 0.68));
		else if (up >= 0.22 && up < 0.85 && x < 0.3 * sin((up - 0.2) * 4.7) * (0.6 + 0.5 * hash12(floor(w * 19.0)))) c = lin(vec3(0.22, 0.34, 0.17)) * (0.6 + 0.7 * hash12(floor(w * 23.0)));
		else if (up > 0.0 && up < 0.2 && w.x > 3.4 && w.x < 4.6 && abs(fract(w.x / 0.11) - 0.5) < 0.33) c = mix(lin(vec3(0.7, 0.35, 0.4)), lin(vec3(0.85, 0.8, 0.7)), hash12(vec2(floor(w.x / 0.11), 1.0)));
	} else if (shop == 2) {
		// two glass shelves of small boxes with gaps
		float s = up < 0.45 ? 0.0 : 0.45;
		float b = floor(w.x / 0.19);
		float r = hash12(vec2(b, s + 5.0));
		if (up > 0.0 && up < 0.9 && abs(up - s) < 0.015) c = lin(vec3(0.6, 0.66, 0.66));
		else if (up > 0.0 && up - s > 0.0 && up - s < 0.1 + 0.18 * fract(r * 7.0) && r > 0.4 && fract(w.x / 0.19) > 0.12 && up < 0.8) c = mix(lin(vec3(0.88)), mix(lin(vec3(0.2, 0.5, 0.42)), lin(vec3(0.3, 0.38, 0.66)), step(0.7, r)), step(0.5, fract(r * 13.0)));
	} else if (shop == 4) {
		// a pale blind across the lower half, two vases of white flowers before it
		if (up < 0.95) c = lin(vec3(0.66, 0.63, 0.58)) * (0.88 + 0.1 * sin(w.x * 46.0));
		float x = min(abs(w.x - 1.3), abs(w.x - 4.5));
		if (up > 0.0 && up < 0.36 && x < 0.07 + 0.05 * sin(up * 8.0)) c = lin(vec3(0.3, 0.3, 0.33));
		float bunch = length(vec2(x, (up - 0.55) * 1.1));
		if (bunch < 0.25 + 0.06 * hash12(floor(w * 17.0))) c = mix(lin(vec3(0.25, 0.34, 0.2)), lin(vec3(0.88, 0.87, 0.8)), step(0.45, hash12(floor(w * 21.0))));
	} else if (shop == 5) {
		// bottles on a low step, standing in groups
		float b = floor(w.x / 0.105);
		float r = hash12(vec2(b, 8.0));
		float group = hash12(vec2(floor(b / 6.0), 2.0));
		float x = abs(fract(w.x / 0.105) - 0.5) * 0.105;
		float tall = 0.27 + 0.05 * r;
		if (up > 0.0 && up < 0.16) c = lin(vec3(0.42, 0.29, 0.18)) * (0.85 + 0.2 * step(0.05, fract(w.x / 0.6)));
		else if (group > 0.3 && up >= 0.16 && up - 0.16 < tall && x < (up - 0.16 < tall * 0.62 ? 0.038 : 0.014)) {
			c = group > 0.7 ? lin(vec3(0.16, 0.26, 0.13)) : (group > 0.5 ? lin(vec3(0.3, 0.1, 0.11)) : lin(vec3(0.62, 0.5, 0.25)));
			if (up - 0.16 > 0.06 && up - 0.16 < 0.15) c = lin(vec3(0.85, 0.82, 0.74));
		}
	}
	return c;
}

void fragment() {
	int kind = int(what.y + 0.5);
	int part = int(what.x + 0.5);
	bool right = l_pos.x >= inst.a;
	vec3 n = normalize(w_nrm);
	vec3 nw = n;
	vec3 col = vec3(0.5);
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
	if (kind == 0) {
		int b = idx(cust.b, right);
		vec3 t = lin(BRICKS[part == 1 ? 7 : b]);       // part 1: a brown, weathered chimney
		if (part == 1) b = 7;
		if (part == 2 || part == 3) {
			// buff, pink and brown bricks mixed, brick by brick near the eye
			vec2 q = vec2(dot(w_pos.xz, normalize(vec2(-n.z, n.x) + vec2(1e-5))) / 0.225, w_pos.y / 0.075);
			q.x += 0.5 * mod(floor(q.y), 2.0);
			float r = hash12(floor(q) + 11.0);
			vec3 one = r < 0.45 ? vec3(0.69, 0.54, 0.41) : (r < 0.72 ? vec3(0.66, 0.475, 0.375) : (r < 0.91 ? vec3(0.58, 0.45, 0.36) : vec3(0.47, 0.375, 0.32)));
			t = mix(lin(vec3(0.645, 0.49, 0.38)), lin(one), 1.0 - smoothstep(0.3, 0.9, max(fwidth(q.x), fwidth(q.y))));
			t *= part == 3 ? 0.22 : 1.0;       // the sides of the passage lie in shade
			b = 3;
		}
		bool render = b == 5 || b == 6 || b == 9 || b == 11;
		if (render && (l_pos.y > 0.35)) {
			col = t * (0.86 + 0.2 * fbm(w_pos.xz + w_pos.y));     // rendered
		} else {
			vec3 bump;
			col = brickwork(render ? lin(BRICKS[4]) : t, n, bump);
			NORMAL_MAP = bump;
			vec3 tg = normalize(vec3(-n.z, 0.0, n.x) + vec3(1e-5, 0.0, 0.0));
			TANGENT = normalize((VIEW_MATRIX * vec4(tg, 0.0)).xyz);
			BINORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
			NORMAL_MAP_DEPTH = 0.0;
		}
	} else if (kind == 1) {
		int t = idx(right ? cust.g : cust.r, false);
		vec3 tint = lin(TILES[t]);
		if (t == 1 || t == 0 || t == 8 || t == 14) tint = mix(tint, lin(vec3(0.375, 0.32, 0.25)), 0.5);      // roofs weather browner than the same tiles hung on a wall
		// parts 3 and 4: the pair behind the green (left half old and mossy, right half redder) and the row in Wylie Road
		if (part == 3) tint = lin(right ? vec3(0.43, 0.31, 0.255) : vec3(0.3, 0.255, 0.205));
		else if (part == 4) tint = lin(vec3(0.33, 0.275, 0.225));
		if (part >= 3) col = tilework(tint, n, 0.3, 0.32, part == 3 && !right ? 1.1 : 0.3, nw);
		else col = tilework(tint, n, 0.3, 0.32, t == 6 || t == 7 || t == 11 || t == 12 ? 0.1 : 0.75, nw);
		ROUGHNESS = 0.86;
	} else if (kind == 2) {
		int t = idx(right ? cust.g : cust.r, true);
		if (t == 9) {
			float b = fract(w_pos.y / 0.15);
			float near = 1.0 - smoothstep(0.2, 0.7, fwidth(w_pos.y / 0.15));
			col = lin(TILES[9]) * (1.0 - 0.3 * near * (1.0 - smoothstep(0.0, 0.14, b)));
			ROUGHNESS = 0.6;
		} else {
			// smooth cladding (6) shows its joints less
			vec3 tint = lin(TILES[t]);
			// parts 3 and 5: the pair behind the green and the row in Wylie Road; 4 and 6: small tiles between their upper windows
			if (part >= 5) tint = lin(part == 6 ? vec3(0.47, 0.315, 0.265) : vec3(0.425, 0.3, 0.26));
			else if (part >= 3) tint = lin(right ? vec3(0.54, 0.36, 0.31) : vec3(0.425, 0.295, 0.255));
			bool small = part == 4 || part == 6;
			col = tilework(tint, n, small ? 0.17 : (t == 6 || t == 12 ? 0.6 : 0.3), t == 7 || small ? 0.11 : 0.34, 0.0, nw);
			ROUGHNESS = 0.8;
		}
	} else if (kind == 3) {
		float r = hash12(vec2(what.x * 1.7 + 3.1, floor(cust.a * 997.0)));
		float r2 = fract(r * 17.3);
		if (part >= 900) {
			// shop window: the room behind the glass, lit after dark unless closed
			vec3 see = w_pos - CAMERA_POSITION_WORLD;
			vec3 ray = vec3(dot(see, vec3(n.z, 0.0, -n.x)), see.y, max(-dot(see, n), 0.05));
			vec3 room = shop_room(part - 900, vec2(l_pos.x + 21.7 - 5.75 * float(part - 900), l_pos.y), ray);
			col = room * 0.62;
			EMISSION = room * mix(0.1, part == 904 ? 0.05 : 0.8, night);
		} else {
			col = mix(vec3(0.03, 0.036, 0.045), vec3(0.09, 0.1, 0.115), r);
			// nets and blinds behind about half of them
			float net = step(0.5, r2);
			col = mix(col, vec3(0.34, 0.34, 0.32) * (0.85 + 0.15 * sin(dot(w_pos.xz, vec2(1.0)) * 46.0)), net * 0.62);
			vec3 room = mix(vec3(1.0, 0.44, 0.14), vec3(1.0, 0.6, 0.28), step(0.5, fract(r * 5.0)));
			room = mix(room, vec3(0.24, 0.34, 0.74), step(0.93, fract(r * 9.0)));
			EMISSION = room * mix(0.25, 0.7, fract(r * 29.0)) * step(0.55, fract(r * 3.7)) * night;
		}
		METALLIC = 0.15;
		ROUGHNESS = 0.08;
		SPECULAR = 0.75;
	} else if (kind == 5) {
		// a worn concrete slab on brickwork, darker where feet go and under its edge
		float worn = fbm(w_pos.xz * 5.0);
		if (n.y > 0.5 || below < 0.055) {
			col = lin(vec3(0.56, 0.53, 0.475)) * (0.7 + 0.45 * worn) * (0.92 + 0.16 * hash12(floor(w_pos.xz * 70.0)));
			col *= n.y > 0.5 ? 1.0 : 0.82;
		} else {
			vec3 bump;
			int b = idx(cust.b, right);
			col = brickwork(lin(BRICKS[b == 5 || b == 6 || b == 9 || b == 11 ? 4 : b]), n, bump) * mix(0.55, 1.0, smoothstep(0.055, 0.1, below));
		}
		ROUGHNESS = 0.92;
	} else {
		vec3 t = PARTS[part];
		ROUGHNESS = 0.5;
		if (part == 0) t = FRAMES[idx(inst.g, right)];
		else if (part == 1 || part == 6) t = DOORS[idx(inst.r, right)];
		col = lin(t);
		if (part == 9 || part == 19) {
			col *= 0.72 + 0.42 * fbm(vec2(w_pos.x + w_pos.z, w_pos.y * 0.6) * 1.3);       // streaked concrete panels
			ROUGHNESS = 0.9;
		} else if (part == 10) {
			vec2 uv = vec2(dot(w_pos.xz, normalize(vec2(-n.z, n.x) + vec2(1e-5))), -w_pos.y) * 0.5;
			col *= mix(vec3(1.0), texture(stone_tex, uv).rgb / stone_mean, 0.6);
			ROUGHNESS = 0.95;
		} else if (part == 4 || part == 8 || part == 5) {
			col *= 0.8 + 0.35 * vnoise(w_pos.xz * 3.0 + w_pos.y);
			ROUGHNESS = 0.9;
		} else if (part >= 11 && part <= 16) {
			EMISSION = col * night * (part == 15 ? 0.1 : 0.55);
		} else if (part == 23) {
			col = mix(col, vec3(0.75), step(0.5, fract(l_pos.x * 6.0)));
			ROUGHNESS = 0.8;
		} else if (part == 17 || part == 18) {
			col *= 0.75 + 0.35 * step(0.35, fract(l_pos.y / 0.09));
		} else if (part == 22) {
			ROUGHNESS = 0.12;
			SPECULAR = 0.7;
		}
	}
	if (nw != n) {
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	}
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
}