// House fronts as the wet road mirrors them: every point goes as far below its own ground as it stands above it.
// Only the light they give: lit windows, shop windows and the lamp light on the wall. The window sums are those of surf_wall_roof.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/lamp_field.gdshaderinc"
global uniform float night;
uniform vec3 ambient = vec3(0.006, 0.007, 0.010);
varying vec3 wpos;
varying flat vec3 wn;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = MODEL_NORMAL_MATRIX * NORMAL;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wpos - vec3(0.0, UV.y * 2.9 * 2.0, 0.0), 1.0);
}
void fragment() {
	vec2 g = fract(UV); vec2 cell = floor(UV);
	float win = step(0.24, g.x) * step(g.x, 0.76) * step(0.28, g.y) * step(g.y, 0.82);
	float bars = max(step(abs(g.x - 0.5), 0.015), step(abs(g.y - 0.64), 0.012));
	float on = step(0.56, hash12(cell * 1.37 + floor(wpos.xz * 0.05) * 7.1 + 3.3));
	float tone = hash12(cell + 9.1);
	vec3 room = mix(vec3(1.0, 0.4, 0.11), vec3(1.0, 0.56, 0.24), step(0.42, tone));
	room = mix(room, vec3(0.9, 0.28, 0.07), step(0.74, tone)); room = mix(room, vec3(0.22, 0.32, 0.72), step(0.92, tone));
	vec3 c = room * mix(0.3, 0.78, fract(tone * 7.0)) * 0.8 * win * (1.0 - bars) * on * night;
	if (COLOR.a < 0.75 && UV.y < 1.0) {
		float pane = step(0.06, g.x) * step(g.x, 0.94) * step(0.18, g.y) * step(g.y, 0.7);
		float sr = hash12(vec2(floor(UV.x / 3.0), floor(wpos.x * 0.01 + wpos.z * 0.013)));
		c = vec3(1.0, 0.62, 0.32) * 0.75 * pane * night * mix(0.25, 1.0, step(0.4, sr)); win = pane;
	}
	// (by day the wall counts as one even surface: its windows, a dark one every few metres, were drawn out into stripes on the road)
	c += COLOR.rgb * ((1.0 - 0.8 * win) * (lamp_wall(wpos, normalize(wn)) + lantern_wall(wpos, normalize(wn), UV.y * 2.9)) + mix(0.78, 1.0 - 0.8 * win, night) * ambient);
	ALBEDO = c;
}
