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
#include "res://shaders/lamp_field.gdshaderinc"
#include "res://shaders/wet_mirror.gdshaderinc"
#include "res://shaders/rain_cover.gdshaderinc"
global uniform float pools;             // standing water, 0..1: fills after the road is wet, lasts longer
#include "res://shaders/surfaces.gdshaderinc"

global uniform float night;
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
uniform float near_lighter = 2.0;      // wet tarmac close to the car by day: 0 = as dark as it soaks, 2 = clearly lighter

varying vec3 wpos;

void vertex() {
	// a paved, gravel or concrete road and the tarmac it meets are drawn in one plane, and swapped as the camera moved:
	// tarmac lies 1 mm higher and the others 1 mm lower (the ground is 3 mm under the edge of a road)
	if (!kerb && rough > 0.77 && rough < 0.79) {
		VERTEX.y += COLOR.a > 0.91 && max(COLOR.r, max(COLOR.g, COLOR.b)) < 0.13 ? 0.001 : -0.001;
	}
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
	float dry_edge = 0.0; float hgt = 0.5; float pud = 0.0; vec2 ring = vec2(0.0);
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
	float open = wet > 0.0 ? open_soft(wpos) : 1.0;       // dry under bridges, a little damp
	float wt = wet * mix(0.12, 1.0, open);
	if (wet > 0.0) {
		soak_in(wt, col, r_out, sp);
		if (road) { col *= 1.0 + near_lighter * wt * (1.0 - night) * (1.0 - smoothstep(12.0, 24.0, dist)); }
		if (road || (k >= 2 && k != 4)) {
			// puddles stand where the ground dips: a slow pattern, with the stones breaking the edge; fewer on paving
			float dip = 1.0 - (vnoise(p * 0.55 + 2.0) * 0.62 + vnoise(p * 1.7) * 0.26 + vnoise(p * 5.0) * 0.12);
			float lvl = dip + (0.5 - hgt) * 0.10 - (1.0 - puddles * mix(0.72, 1.0, pools) * open * (road ? 0.53 : 0.44));
			pud = smoothstep(-0.015, 0.03, lvl) * smoothstep(0.0, 0.08, pools * open);
			col *= 1.0 - 0.25 * pud; r_out = mix(r_out, simple ? 0.22 : 0.06, pud); sp = mix(sp, 0.55, pud);
			wn = normalize(mix(wn, vec3(0.0, 1.0, 0.0), pud));
			float near = 1.0 - smoothstep(9.0, 20.0, dist);
			if (rain > 0.0 && near > 0.0 && !simple) { ring = rain_rings(p, mod(TIME, 600.0)) * near * open * (0.25 + 0.75 * pud); wn = normalize(wn + vec3(ring.x, 0.0, ring.y) * 0.5); }
		}
	}
	if (k >= 0 || (wet > 0.0 && road)) {
		// laid on the slope of the road, not on the map
		vec3 up = NORMAL; vec3 flat_up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		NORMAL = normalize(up + (VIEW_MATRIX * vec4(wn, 0.0)).xyz - flat_up);
	}
	if (rough < 0.65) { col *= 0.76 + 0.24 * vnoise(wpos.xz * 12.0); }
	vec3 lit = lamp_ground(wpos);
	EMISSION = col * lit;
	if (wet > 0.0 && (road || k >= 2)) {
		// water mirrors little from above and much at a flat angle
		float cv = clamp(-normalize(rel).y, 0.0, 1.0);
		float fres = 0.02 + 0.98 * pow(1.0 - cv, 5.0);
		if (simple) {
			EMISSION += (lit * (0.10 + 0.35 * fres) + vec3(0.060, 0.052, 0.046) * night * pow(1.0 - cv, 3.0)) * pud * wt;          // Low: a soft shine
			EMISSION += vec3(0.36, 0.39, 0.42) * (1.0 - night) * (road ? 0.75 : 0.45) * fres * (1.0 + 0.35 * pud) * wt;      // and by day the sky, without a mirror picture; brightest in the puddles
		} else {
			vec2 lean = vec2(dot((VIEW_MATRIX * vec4(wn.x, 0.0, wn.z, 0.0)).xyz, vec3(1.0, 0.0, 0.0)), length(wn.xz) * sign(wn.x + wn.z));
			vec2 uv = SCREEN_UV + lean * vec2(0.035, 0.06) * mix(0.35, 1.0, pud);
			vec3 sh = pud > 0.0 ? textureLod(wet_sharp, uv, 0.0).rgb : vec3(0.0);
			vec3 so = textureLod(wet_soft, uv, 0.0).rgb;
			float still = 0.05 + 0.95 * pow(1.0 - cv, 3.4);              // standing water: more than the book says, it is what the eye looks for
			vec3 glow = mix(vec3(0.0), vec3(0.050, 0.043, 0.038), night);
			float film = (road ? 0.75 : 0.45) * (0.75 + 0.5 * hgt) * mix(0.62, 1.0, night);     // between the stones the film is thinner; by day less, or a far road turns white
			// by day a puddle shows the mirror picture and less than half of the engine's own sky: so houses stand darker before the sky
			float day = 1.0 - night;
			vec3 pool = (sh * mix(0.9, 0.75, day) + so * mix(0.35, 0.25, day) + glow) * mix(still, 0.06 + 0.94 * pow(1.0 - cv, 4.0), day);
			pool = max(pool, so * film * fres * day);                    // never darker than the wet road round it
			sp *= 1.0 - 0.6 * pud * day;
			EMISSION += wt * mix(so * film * fres, pool, pud);
		}
	}
	ALBEDO = col;
	ROUGHNESS = r_out;
	SPECULAR = sp;
}
