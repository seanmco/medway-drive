// Every wall and roof of the game: takes the place of walls.gdshader and tiles.gdshader.
// Walls: UV.x runs along the wall in window bays, UV.y counts floors from the ground; vertex colour = the building's colour,
// its alpha below 0.75 = shops on the ground floor. Roofs (ROOF, surf_roof.gdshader): vertex colour only.
// The surface is chosen from the colour, or set with `kind` (the numbers are in surfaces.gdshaderinc).
// Two texture reads near, one with `simple` (Low), none far away.

#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/layers.gdshaderinc"
#include "res://shaders/lamp_field.gdshaderinc"
#include "res://shaders/surfaces.gdshaderinc"

uniform vec3 frame : source_color = vec3(0.92, 0.91, 0.88);
global uniform float night;

#ifdef HOUSE
varying flat float v_roof;
#define roof (v_roof > 0.5)
#elif defined(ROOF)
const bool roof = true;
#else
const bool roof = false;
#endif
uniform sampler2DArray ch : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // colour, height
uniform sampler2DArray nra : filter_linear_mipmap_anisotropic, repeat_enable;                // normal x, y, roughness, shade
uniform int kind = -1;              // -1: from the colour
uniform bool windows = true;        // false: a plain wall (garden walls, models)
uniform bool simple = false;        // Low: colour only, no layers but dirt and wet
uniform float dirt : hint_range(0.0, 1.0) = 0.5;
uniform float streaks : hint_range(0.0, 1.0) = 0.5;
uniform float moss : hint_range(0.0, 1.0) = 0.15;
uniform float wear : hint_range(0.0, 1.0) = 0.4;

varying vec3 wpos;
varying flat vec3 wnrm;
varying flat int auto_kind;         // worked out once per corner: one surface for a whole wall, no speckles

// one brick, tile or slate of each surface: width, height in metres, shift of every second row (0 width: no pieces)
const vec3 PIECE[12] = vec3[12](vec3(0.3375, 0.075, 0.16875), vec3(0.3375, 0.075, 0.16875), vec3(0.225, 0.075, 0.1125), vec3(0.0),
	vec3(0.0), vec3(0.0), vec3(40.0, 0.15, 0.0), vec3(0.0), vec3(0.0), vec3(0.165, 0.103125, 0.0825), vec3(0.3, 0.1875, 0.15), vec3(0.33, 0.33, 0.0));

int wall_kind(vec3 c, float lum) {
	float gr = c.g / max(c.r, 0.001); float br = c.b / max(c.r, 0.001);
	if (lum < 0.35) {
		if (br > 0.72) { return 4; }                    // grey: pebbledash (concrete looks like a bunker on a house)
		return gr < 0.45 ? 0 : (gr < 0.66 ? 2 : 1);     // red, brown, yellow brick
	}
	float h = hash12(floor(c.rg * 400.0));              // pale: pebbledash or render, one per colour; painted brick only by `kind`
	return h < 0.45 ? 4 : 5;
}

int roof_kind(vec3 c) {
	if (c.g < c.r * 0.50) { return 9; }                 // red: clay
	return c.b > c.r * 0.95 ? 10 : 11;                  // blue-grey: slate, else concrete
}

// The surface at this spot. base: the building's colour. m: metres along and up. low: 1 at the foot of the wall.
void lay(int k, vec3 base, vec2 m, vec2 m_tex, vec3 along, vec3 up, vec3 n, float dist, float low, float under, vec2 g,
		out vec3 col, out vec3 nrm, out float ao, out float rough, out float spec) {
	float lum = dot(base, vec3(0.3, 0.55, 0.15));
	bool brick = k < 3;
	float px = max(fwidth(m.x), fwidth(m.y));
	float seen = 1.0 - smoothstep(70.0, 150.0, dist);
	vec2 st = vec2(m_tex.x, -m_tex.y) / WALL_M[k];
	vec2 dx = dFdx(vec2(m.x, -m.y)) / WALL_M[k]; vec2 dy = dFdy(vec2(m.x, -m.y)) / WALL_M[k];
	col = brick || k == 9 ? mix(base, vec3(lum), 0.20) : base;    // (real brick is greyer than the flat colour)
	nrm = n; ao = 1.0; rough = roof ? 0.82 : 0.9; spec = roof ? 0.24 : 0.3;
	float big = fbm(m * 0.35 + 3.0);
	float face = 1.0;
	if (seen > 0.0) {
		vec4 c = textureGrad(ch, vec3(st, float(k)), dx, dy);
		face = (k < 4 || k == 7) ? smoothstep(0.42, 0.62, c.a) : 1.0;
		vec3 tone = mix(vec3(1.0), tone_of(c.rgb, WALL_MEAN[k], WALL_FAR[k], dx, dy, textureSize(ch, 0).x), k == 7 ? 1.0 : (k == 8 || k == 5 ? 0.5 : 0.80));
		vec3 pc = PIECE[k];
		if (pc.x > 0.0 && !simple) {
			// each piece a little different, so the picture never shows its repeat
			float row = floor(-m.y / pc.y);
			float bx = (m.x + pc.z * mod(abs(row), 2.0)) / pc.x;
			vec2 id = vec2(floor(bx) * 2.0 + (k < 2 ? step(0.6667, fract(bx)) : 0.0), row);
			tone *= 1.0 + face * shows(pc.y, px) * (hash12(id + 11.0) - 0.5) * (k == 6 ? 0.06 : 1.0) * vec3(0.20, 0.25, 0.27);
		}
		col *= mix(vec3(1.0), tone, seen);
		if (!simple) {
			vec4 t = textureGrad(nra, vec3(st, float(k)), dx, dy);
			vec2 nxy = (t.xy * 2.0 - 1.0) * seen;
			nrm = normalize(n * sqrt(max(1.0 - dot(nxy, nxy), 0.05)) + along * nxy.x + up * nxy.y);
			ao = mix(1.0, t.a, seen); rough = mix(rough, t.b, seen);
		}
	}
	bool plain = k == 5;                                  // smooth render shows every blotch: fainter, finer dirt
	col *= plain ? 0.94 + 0.12 * big : 0.88 + 0.24 * big;
	float pale = smoothstep(0.30, 0.45, lum);
	float g1 = vnoise(m * vec2(1.3, 0.9)); float g2 = simple ? 0.5 : vnoise(m * 7.0);
	if (plain && !simple) { g2 = 0.5 + (vnoise(m * 31.0) - 0.5) * 0.5 + (vnoise(m * vec2(13.0, 5.0)) - 0.5) * 0.4; }
	float run = 0.0;
	if (roof) {
		// dark weathering that runs down the slope, moss on the shaded courses
		float s = vnoise(vec2(m.x * 1.7, m.y * 0.35)) * 0.6 + 0.4 * big;
		col *= 1.0 - dirt * 0.42 * smoothstep(0.42, 0.72, s);
		if (!simple) {
			float mo = moss * 1.2 * smoothstep(0.52, 0.80, g1 * 0.5 + g2 * 0.28 + (1.0 - ao) * 0.5 + big * 0.2);
			col = mix(col, vec3(0.045, 0.060, 0.022) * (0.7 + 0.6 * g2), clamp(mo, 0.0, 0.75));
		}
	} else {
		col = mix(col, col * mix(vec3(0.56, 0.54, 0.51), vec3(0.60, 0.59, 0.55), pale), clamp(low * dirt * (plain ? 0.75 : 1.0) * (0.65 + 0.7 * g2), 0.0, 0.85));
		if (!simple) {
			col *= 1.0 - dirt * 0.16 * (1.0 - face) * seen * smoothstep(0.35, 0.7, big);
			// rain streaks below the window sills, and long faint ones down pale walls
			run = smoothstep(0.42, 0.78, vnoise(vec2(m.x * 11.0, m.y * 0.5)) * 0.7 + 0.3 * vnoise(vec2(m.x * 37.0, m.y * 1.1)));
			float ends = 0.45 + 0.55 * smoothstep(0.17, 0.30, abs(g.x - 0.5));
			col *= 1.0 - mix(0.62, 0.42, pale) * streaks * under * run * ends;
			col *= 1.0 - pale * streaks * 0.16 * run * smoothstep(0.45, 0.75, big);
			float mo = moss * (plain ? 0.35 : 1.0) * low * smoothstep(0.35, 0.75, g2 + (1.0 - face) * 0.35 - 0.25 * (1.0 - low));
			col = mix(col, vec3(0.045, 0.062, 0.022) * (0.7 + 0.6 * g2), clamp(mo * 1.6, 0.0, 0.8));
			// pale worn patches where the face of the brick has weathered
			if (brick) { col = mix(col, col * 1.28 + 0.012, wear * face * smoothstep(0.60, 0.78, g1 * 0.5 + big * 0.62) * seen); }
		}
	}
	if (wet > 0.0) {
		// rain reaches a wall unevenly, most at the foot and under the sills; a roof all over
		float s = roof ? wet : wet * clamp(0.45 + 0.55 * low + 0.2 * under * run + 0.4 * (big - 0.5), 0.0, 1.0);
		soak_in(s * (k == 3 || k == 6 ? 0.45 : 1.0), col, rough, spec);
	}
}

#ifndef HOUSE
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = MODEL_NORMAL_MATRIX * NORMAL;
	auto_kind = kind >= 0 ? kind : (roof ? roof_kind(COLOR.rgb) : wall_kind(COLOR.rgb, dot(COLOR.rgb, vec3(0.3, 0.55, 0.15))));
}

void fragment() {
	vec3 n = normalize(wnrm);
	if (roof && n.y < -0.02) { n = -n; }
	bool flat_top = abs(n.y) > 0.994;
	vec3 along = flat_top ? vec3(1.0, 0.0, 0.0) : normalize(vec3(n.z, 0.0, -n.x));
	vec3 up = cross(n, along);
	// (from the camera, not from the map's corner: 14 km out a float has only millimetre steps, and the bricks would tremble)
	vec3 rel = (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
	vec2 m = vec2(dot(along, wpos), dot(up, wpos));
	vec2 cam_m = vec2(dot(along, CAMERA_POSITION_WORLD), dot(up, CAMERA_POSITION_WORLD));
	vec2 rel_m = vec2(dot(along, rel), dot(up, rel));
	float dist = length(VERTEX);
	vec3 s_nrm; float s_ao; float s_rough; float s_spec; vec3 wall;
	if (roof) {
		int rk = flat_top ? 8 : auto_kind;
		lay(rk, COLOR.rgb, m, rel_m + mod(cam_m, WALL_M[rk]), along, up, n, dist, 0.0, 0.0, vec2(0.0), wall, s_nrm, s_ao, s_rough, s_spec);
		ALBEDO = wall; ROUGHNESS = s_rough; SPECULAR = s_spec; AO = s_ao; AO_LIGHT_AFFECT = 0.5;
		NORMAL = normalize((VIEW_MATRIX * vec4(s_nrm, 0.0)).xyz);
	} else {
	vec2 g = fract(UV);
	vec2 cell = floor(UV);
	bool shop = windows && COLOR.a < 0.75 && UV.y < 1.0;
	float pane_on = windows ? 1.0 : 0.0;
	float win = pane_on * step(0.24, g.x) * step(g.x, 0.76) * step(0.28, g.y) * step(g.y, 0.82);
	float sill = pane_on * step(0.2, g.x) * step(g.x, 0.8) * step(0.22, g.y) * step(g.y, 0.28);
	float bars = step(abs(g.x - 0.5), 0.015) * win;
	float r = hash12(cell + floor(wpos.xz * 0.05) * 13.0);
	float closeup=1.-smoothstep(48.,120.,length(VERTEX));
	int k = auto_kind;
	// height above the ground from the floors in UV.y; gable ends have one fixed UV and no foot
	float foot = fwidth(UV.y) > 1e-7 ? UV.y * 2.9 : 9.0;
	float low = 1.0 - smoothstep(0.05, 0.95, foot + (vnoise(m * vec2(1.3, 0.9)) - 0.5) * 0.7);
	float under = pane_on * smoothstep(0.17, 0.23, g.x) * smoothstep(0.83, 0.77, g.x) * smoothstep(-0.35, 0.21, g.y) * step(g.y, 0.22) * step(0.12, UV.x);
	lay(k, COLOR.rgb, m, rel_m + mod(cam_m, WALL_M[k]), along, up, n, dist, low, under, g, wall, s_nrm, s_ao, s_rough, s_spec);
	vec3 glass = mix(vec3(0.03, 0.04, 0.05), vec3(0.16, 0.2, 0.24), r);
	glass *= 0.6 + 0.55*g.y;
	glass *= 1.0-0.36*step(0.72,g.y);
	bars = max(bars,win*step(abs(g.y-0.64),0.012));
	vec2 inset=abs(g-vec2(.5,.55))/vec2(.26,.27);
	float trim=pane_on*(1.-smoothstep(1.05,1.12,max(inset.x,inset.y)))*(1.-win);
	vec3 reveal=mix(wall,frame*.64,trim*closeup);
	float net=step(.68,r)*smoothstep(.28,.43,abs(g.x-.5)*2.);
	glass=mix(glass,vec3(.31,.27,.21),net*(.65+.2*sin(g.x*120.)));
	glass *= .75+.55*smoothstep(.49,.78,g.y+.07*vnoise(wpos.xz*2.));
	vec3 col = mix(reveal, glass, win);
	float shade=pane_on*step(.20,g.x)*step(g.x,.80)*smoothstep(.14,.22,g.y)*step(g.y,.22);
	col*=1.-.33*shade*closeup;
	col = mix(col, frame, max(sill, bars));
	// at night a bit under half the windows are lit, each by its own room: tungsten, warm white, through
	// orange curtains, or the blue of a television. Kept well under 1 so a close window never clips to white;
	// brighter near the ceiling lamp, dimmer at the sill and the reveals, and some with curtains half drawn.
	float on = step(0.56, hash12(cell * 1.37 + floor(wpos.xz * 0.05) * 7.1 + 3.3));
	float tone = hash12(cell + 9.1);
	// (linear colours: a pale linear value shows as near-white on screen)
	vec3 room = vec3(1.0, 0.4, 0.11);
	room = mix(room, vec3(1.0, 0.56, 0.24), step(0.42, tone));
	room = mix(room, vec3(0.9, 0.28, 0.07), step(0.74, tone));
	room = mix(room, vec3(0.22, 0.32, 0.72), step(0.92, tone));
	float level = mix(0.3, 0.78, fract(tone * 7.0));
	vec2 wl = vec2((g.x - 0.24) / 0.52, (g.y - 0.28) / 0.54);
	float fall = 0.55 + 0.45 * smoothstep(0.05, 0.95, wl.y);
	float reveal_dim = mix(0.6, 1.0, smoothstep(0.0, 0.14, wl.x) * smoothstep(0.0, 0.14, 1.0 - wl.x));
	float drawn = step(0.55, fract(tone * 13.0)) * (1.0 - smoothstep(0.16, 0.24, min(wl.x, 1.0 - wl.x)));
	vec3 night_glow = room * level * fall * reveal_dim * (1.0 - 0.65 * drawn) * win * (1.0 - bars) * on * night;
	// a window filling the view blooms paler than a far one: a little less light close to the camera
	night_glow *= mix(1.0, 0.72, closeup);
	float rough = mix(s_rough, 0.05, win * (1.0 - bars));
	float metal = mix(0.0, 0.2, win);
	if (shop) {
		// wide shop window under a coloured fascia, a pilaster every bay
		float pane = step(0.06, g.x) * step(g.x, 0.94) * step(0.04, g.y) * step(g.y, 0.7);
		float fascia = step(0.74, g.y) * step(g.y, 0.95);
		float sr = hash12(vec2(floor(UV.x / 3.0), floor(wpos.x * 0.01 + wpos.z * 0.013)));
		vec3 sign=mix(vec3(.028,.065,.06),vec3(.082,.034,.023),step(.45,sr));
		sign=mix(sign,vec3(.057,.088,.135),step(.72,sr));
		sign=mix(sign,vec3(.46,.40,.31),step(.9,sr));
		float door=step(.72,hash12(cell+2.));
		float mullion=step(abs(g.x-.5),.015)+step(abs(g.y-.56),.018);
		float shelf=step(.91,fract(g.y*7.))*step(g.y,.39);
		float goods=hash12(floor(vec2(g.x*19.,g.y*7.)));
		vec3 interior=mix(vec3(.024,.019,.014),vec3(.27,.165,.075),goods*.54+shelf*.32);
		vec3 reflection=mix(vec3(.038,.055,.069),vec3(.26,.33,.4),smoothstep(.28,.61,g.y+.13*vnoise(wpos.xz*.8)));
		vec3 lit=mix(interior,reflection,.36+.46*g.y);
		float plinth=1.-step(.18-door*.13,g.y);
		float frame_mask=max(plinth,min(mullion,1.));
		col=mix(sign,lit,pane*(1.-frame_mask));
		col=mix(col,sign,fascia);
		col=mix(col,sign*1.7,step(.91,g.y));
		rough=mix(.86,.14,pane*(1.-frame_mask));
		metal=.06;
		EMISSION=interior*pane*.055+(vec3(1.,.62,.32)*(.12+.3*goods)+interior*1.2)*pane*(1.-frame_mask)*night*mix(.25,1.,step(.4,sr))+sign*fascia*night*2.;
		night_glow=vec3(0.);
	}
	// darker at street level, like grime and shade
	if (windows) { col *= mix(0.75, 1.0, smoothstep(0.0, 0.8, UV.y)); }
	EMISSION += night_glow + col * (1.0 - win * 0.8) * (lamp_wall(wpos, n) + lantern_wall(wpos, n, foot));
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = mix(s_spec, 0.8, win);
	if (!shop) {
		float solid = 1.0 - clamp(win + sill + trim * closeup, 0.0, 1.0);
		vec3 bump = (VIEW_MATRIX * vec4(s_nrm, 0.0)).xyz;
		NORMAL = normalize(mix((VIEW_MATRIX * vec4(n, 0.0)).xyz, bump, solid));
		AO = mix(1.0, s_ao, solid); AO_LIGHT_AFFECT = 0.5;
	}
	}
}
#endif
