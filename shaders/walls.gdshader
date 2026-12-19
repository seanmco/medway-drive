// Building walls: UV.x runs along the wall in window bays, UV.y counts floors from the ground.
// Vertex colour alpha below 0.75 marks a building with shops: shop windows and a fascia sign
// on the ground floor. Pale walls are render or pebbledash, darker ones brick.
shader_type spatial;

#include "res://shaders/noise.gdshaderinc"

uniform vec3 frame : source_color = vec3(0.92, 0.91, 0.88);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = fract(UV);
	vec2 cell = floor(UV);
	bool shop = COLOR.a < 0.75 && UV.y < 1.0;
	float win = step(0.24, g.x) * step(g.x, 0.76) * step(0.28, g.y) * step(g.y, 0.82);
	float sill = step(0.2, g.x) * step(g.x, 0.8) * step(0.22, g.y) * step(g.y, 0.28);
	float bars = step(abs(g.x - 0.5), 0.015) * win;
	float r = hash12(cell + floor(wpos.xz * 0.05) * 13.0);
	float lum = dot(COLOR.rgb, vec3(0.3, 0.55, 0.15));
	vec3 wall = COLOR.rgb * (0.85 + 0.2 * fbm(wpos.xz * 0.8 + wpos.y * 0.7));
	if (lum < 0.35) {
		// brick courses
		float course = wpos.y * 13.0;
		float brick = UV.x * 16.0 + 0.5 * mod(floor(course), 2.0);
		float mortar = max(1.0-smoothstep(0.06,0.15,fract(course)),1.0-smoothstep(0.02,0.055,fract(brick)));
		float detail = 1.0-smoothstep(0.15,0.75,fwidth(course));
		wall *= 1.0 + (hash12(floor(vec2(brick,course)))-0.5)*0.21*detail;
		wall = mix(wall,vec3(0.36,0.31,0.25),mortar*0.46*detail);
	} else {
		// render / pebbledash: fine speckle and streaks of weathering
		wall *= 0.93 + 0.1 * hash12(floor(vec2(wpos.x + wpos.z, wpos.y) * 40.0));
		wall *= 1.0 - 0.12 * smoothstep(0.55, 0.9, fbm(vec2((wpos.x + wpos.z) * 0.6, wpos.y * 0.08)));
	}
	vec3 glass = mix(vec3(0.03, 0.04, 0.05), vec3(0.16, 0.2, 0.24), r);
	glass *= 0.6 + 0.55*g.y;
	glass *= 1.0-0.36*step(0.72,g.y);
	bars = max(bars,win*step(abs(g.y-0.64),0.012));
	vec3 col = mix(wall, glass, win);
	col = mix(col, frame, max(sill, bars));
	float rough = mix(0.9, 0.05, win * (1.0 - bars));
	float metal = mix(0.0, 0.2, win);
	if (shop) {
		// wide shop window under a coloured fascia, a pilaster every bay
		float pane = step(0.06, g.x) * step(g.x, 0.94) * step(0.04, g.y) * step(g.y, 0.7);
		float fascia = step(0.74, g.y) * step(g.y, 0.95);
		float sr = hash12(vec2(floor(UV.x / 3.0), floor(wpos.x * 0.01 + wpos.z * 0.013)));
		vec3 sign = 0.5 + 0.5 * cos(6.2831 * (sr + vec3(0.0, 0.33, 0.67)));
		sign = mix(vec3(dot(sign, vec3(0.33))), sign, 0.55) * 0.7;
		sign = mix(sign, vec3(0.06), step(0.75, sr));
		sign = mix(sign, vec3(0.85, 0.84, 0.8), step(0.9, sr));
		vec3 lit = mix(vec3(0.1, 0.11, 0.12), vec3(0.55, 0.5, 0.42), hash12(cell * 1.7 + 3.0));
		col = mix(wall * 0.9, lit, pane);
		col = mix(col, sign, fascia);
		rough = mix(0.85, 0.08, pane);
		metal = 0.0;
		EMISSION = lit * pane * 0.12;
	}
	// darker at street level, like grime and shade
	col *= mix(0.75, 1.0, smoothstep(0.0, 0.8, UV.y));
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = mix(0.3, 0.8, win);
}
