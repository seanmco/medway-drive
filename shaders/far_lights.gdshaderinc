// Lit windows of the simple map's buildings after dark. w: metres along the wall and up; far off their average.
global uniform float night;
vec3 far_windows(vec2 w, float seed, float dist) {
	if (night < 0.02) { return vec3(0.0); }
	vec2 g = w / vec2(3.2, 3.1);
	vec2 id = floor(g);
	float on = step(0.72, hash12(id + seed * 97.0));
	vec2 f = abs(fract(g) - 0.5);
	float pane = on * step(f.x, 0.2) * step(f.y, 0.24);
	float k = mix(pane, 0.035, smoothstep(600.0, 1700.0, dist));
	return vec3(1.0, 0.72, 0.42) * k * night * 0.75;
}