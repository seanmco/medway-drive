// Every flat map layer (fields, pavements, kerbs, roads, markings): takes the place of surface.gdshader, same settings.
// The surface comes from what the map already says: rough 0.78 = a road (dark: tarmac, pale grey: concrete), vertex alpha
// below 0.36 = paving slabs, below 0.91 = block paving, and with kerb = true (the pavement layer) alpha 1 = kerbstones,
// or tarmac where it is dark.
// Everything else keeps today's look. Two texture reads near, one with `simple` (Low), none far away.
shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/cuts.gdshaderinc"
#include "res://shaders/layers.gdshaderinc"
#include "res://shaders/surfaces.gdshaderinc"

uniform float grain = 0.3;
uniform float rough = 0.85;
uniform sampler2DArray ch : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // colour, height
uniform sampler2DArray nra : filter_linear_mipmap_anisotropic, repeat_enable;                // normal x, y, roughness, shade
uniform int kind = -1;             // -1: as above; else a number from surfaces.gdshaderinc
uniform bool kerb = false;
uniform bool simple = false;
uniform float dirt : hint_range(0.0, 1.0) = 0.5;
uniform float moss : hint_range(0.0, 1.0) = 0.3;
uniform float wear : hint_range(0.0, 1.0) = 0.4;       // cracks in tarmac
uniform float puddles : hint_range(0.0, 1.0) = 0.6;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// distance to the nearest edge of an uneven net of cells 1 unit wide: cracks
float net_edge(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); float a = 9.0; float b = 9.0;
	for (int y = -1; y <= 1; y++) { for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y)); vec2 q = i + g;
		vec2 d = g + vec2(hash12(q), hash12(q + 31.7)) - f; float l = length(d);
		if (l < a) { b = a; a = l; } else if (l < b) { b = l; }
	} }
	return b - a;
}

int ground_kind(vec4 c, bool road) {
	if (c.a < 0.36) { return 2; }
	if (c.a < 0.91) { return 3; }
	if (kerb) { return max(c.r, max(c.g, c.b)) > 0.21 ? 4 : 0; }      // a dark pavement (Hoo) is tarmac, not kerbstones
	if (!road) { return -1; }
	float hi = max(c.r, max(c.g, c.b)); float lo = min(c.r, min(c.g, c.b));
	if (hi < 0.13) { return hi < 0.0365 ? 1 : 0; }      // the main roads' darker grey: newer tarmac
	return lo > hi * 0.82 ? 5 : -1;                     // pale grey: concrete; gravel, tracks and buff paving as today
}

void fragment() {
	// ground-level layers (fields, paths) are cut away over a cutting; the sunken road itself is lower
	if (abs(wpos.y) < 0.08 && in_cut(wpos.xz)) {
		discard;
	}
	bool road = rough > 0.77 && rough < 0.79;
	int k = kind < 0 ? ground_kind(COLOR, road) : kind;
	float n = vnoise(wpos.xz * 0.15) * 0.5 + vnoise(wpos.xz * 1.3) * 0.3 + hash12(floor(wpos.xz * 12.0)) * 0.2;
	float r_out = rough - 0.15 * n; float sp = 0.35;
	vec3 col = COLOR.rgb * (1.0 - grain * 0.5 + grain * n);
	vec3 rel = (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
	vec3 gn = cross(dFdy(rel), dFdx(rel));
	float dist = length(VERTEX);
	float dry_edge = 0.0; float hgt = 0.5;
	vec3 wn = vec3(0.0, 1.0, 0.0);
	vec2 p = wpos.xz;
	if (k >= 0) {
		float seen = 1.0 - smoothstep(k < 2 ? 35.0 : 50.0, k < 2 ? 90.0 : 120.0, dist);
		// the direction of the pattern: paving as today's joints lie, kerbstones along the kerb
		vec3 ax = vec3(1.0, 0.0, 0.0); vec3 ay = vec3(0.0, 0.0, 1.0);
		if (k == 2 || k == 3) { ax = vec3(0.894, 0.0, 0.448); ay = vec3(-0.448, 0.0, 0.894); }
		if (k == 4) {
			gn *= sign(gn.y);
			float gl = length(gn.xz);
			if (gl > length(gn) * 0.12) { ax = normalize(vec3(gn.z, 0.0, -gn.x)); ay = normalize(cross(ax, gn)); }
		}
		vec2 m = vec2(dot(ax, wpos), dot(ay, wpos));
		vec2 st;
		if (k == 4) {
			// the kerb's direction is worked out in every pixel, with a little noise: measured from a point close by,
			// or 14 km from the map's middle that noise is metres
			vec3 near = CAMERA_POSITION_WORLD - floor(wpos / 16.0) * 16.0;
			st = vec2(dot(ax, rel + near), dot(ay, rel + near)) / GROUND_M[k];
		} else {
			st = (vec2(dot(ax, rel), dot(ay, rel)) + mod(vec2(dot(ax, CAMERA_POSITION_WORLD), dot(ay, CAMERA_POSITION_WORLD)), GROUND_M[k])) / GROUND_M[k];
		}
		vec2 dm = vec2(max(fwidth(m.x), fwidth(m.y)));
		vec2 dx = vec2(dot(ax, dFdx(rel)), dot(ay, dFdx(rel))) / GROUND_M[k]; vec2 dy = vec2(dot(ax, dFdy(rel)), dot(ay, dFdy(rel))) / GROUND_M[k];
		float big = fbm(p * 0.21 + 5.0);
		vec3 base = COLOR.rgb;
		vec3 tone = vec3(1.0); vec4 t = vec4(0.5, 0.5, k < 2 ? 0.86 : 0.85, 1.0);
		// single stones are seen at your feet; from a few metres on, tarmac is one even surface
		float calm = k < 2 ? smoothstep(2.5, 14.0, dist) : 0.0;
		if (seen > 0.0) {
			vec4 c = textureGrad(ch, vec3(st, float(k)), dx, dy);
			hgt = mix(0.5, c.a, seen);
			tone = mix(vec3(1.0), tone_of(c.rgb, GROUND_MEAN[k], GROUND_FAR[k], dx, dy, textureSize(ch, 0).x), seen * (k < 2 ? 0.72 * (1.0 - 0.55 * calm) : 0.9));
			if (!simple) { t = mix(t, textureGrad(nra, vec3(st, float(k)), dx, dy), seen); }
		}
		col = base * tone * (0.80 + 0.40 * big);
		r_out = t.b;
		vec2 nxy = (t.xy * 2.0 - 1.0) * (1.0 - 0.7 * calm);
		wn = normalize(vec3(0.0, sqrt(max(1.0 - dot(nxy, nxy), 0.05)), 0.0) + ax * nxy.x - ay * nxy.y);
		AO = t.a; AO_LIGHT_AFFECT = 0.4;
		if (k < 2) {
			float med = vnoise(p * 1.1 + vnoise(p * 2.7) * 0.4);
			col *= 0.93 + 0.14 * med;
			float cf = 1.0 - smoothstep(14.0, 34.0, dist);
			if (k == 0 && cf > 0.0 && !simple) {
				// cracks, thin and only in tired places
				float tired = smoothstep(0.52, 0.72, vnoise(p * 0.13 + 9.0) * 0.7 + 0.3 * vnoise(p * 0.9));
				if (tired > 0.0) {
					float e = net_edge(p * vec2(0.42, 0.55) + (vec2(vnoise(p * 9.0), vnoise(p * 9.0 + 40.0)) - 0.5) * 0.07 + (vec2(vnoise(p * 27.0), vnoise(p * 27.0 + 40.0)) - 0.5) * 0.022);
					float cr = (1.0 - smoothstep(0.001, 0.006 + dm.x * 0.5, e)) * tired * wear * 1.3 * cf;
					col *= 1.0 - 0.72 * clamp(cr, 0.0, 1.0); hgt -= cr * 0.4;
				}
			}
		} else if (!simple) {
			if (k == 2) {
				// each slab a little different
				float row = floor(m.y / 0.45);
				col *= 1.0 + (hash12(vec2(floor((m.x + 0.3 * mod(abs(row), 2.0)) / 0.6), row)) - 0.5) * 0.16 * shows(0.45, dm.x);
			}
			if (k < 4) {
				float mo = moss * smoothstep(0.55, 0.30, hgt) * smoothstep(0.45, 0.72, vnoise(p * 0.8 + 3.0)) * seen;
				col = mix(col, vec3(0.045, 0.062, 0.022), clamp(mo, 0.0, 0.8));
			}
		}
		// oil and grime
		col *= 1.0 - dirt * (k < 2 ? 0.34 : 0.26) * smoothstep(0.60, 0.80, vnoise(p * 0.55 + 21.0));
	}
	if (wet > 0.0) {
		soak_in(wet, col, r_out, sp);
		if (road || (k >= 2 && k != 4)) {
			// puddles stand where the ground dips: a slow pattern, with the stones breaking the edge; fewer on paving
			float dip = 1.0 - (vnoise(p * 0.55 + 2.0) * 0.62 + vnoise(p * 1.7) * 0.26 + vnoise(p * 5.0) * 0.12);
			float lvl = dip + (0.5 - hgt) * 0.10 - (1.0 - puddles * wet * (road ? 0.53 : 0.44));
			float pud = smoothstep(-0.015, 0.03, lvl);
			col *= 1.0 - 0.45 * pud; r_out = mix(r_out, 0.04, pud); sp = mix(sp, 0.55, pud);
			wn = normalize(mix(wn, vec3(0.0, 1.0, 0.0), pud));
		}
	}
	if (k >= 0 || (wet > 0.0 && road)) {
		// laid on the slope of the road, not on the map
		vec3 up = NORMAL; vec3 flat_up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		NORMAL = normalize(up + (VIEW_MATRIX * vec4(wn, 0.0)).xyz - flat_up);
	}
	if (rough < 0.65) { col *= 0.76 + 0.24 * vnoise(wpos.xz * 12.0); }
	ALBEDO = col;
	ROUGHNESS = r_out;
	SPECULAR = sp;
}
