// Is there a roof above? (rain_cover.gd draws the picture: tops of roofs and bridges from above, 128 m round the camera)
global uniform sampler2D rain_cover_map : filter_nearest, repeat_disable, hint_default_black;
global uniform vec4 rain_cover_rect;     // corner x, z, 1 / size, height that counts as 0
// 1 in the open, 0 under something
float open_sky(vec3 w) {
	vec2 uv = (w.xz - rain_cover_rect.xy) * rain_cover_rect.z; vec2 e = min(uv, 1.0 - uv);
	float c = textureLod(rain_cover_map, uv, 0.0).r;
	return 1.0 - step(0.005, c) * step(w.y + 1.2, c + rain_cover_rect.w) * smoothstep(0.0, 0.12, min(e.x, e.y));
}
// for the drops: one point of the picture wider on every side, or single drops come through the hairline seams of a tunnel
float open_drop(vec3 w) {
	const float r = 0.45;
	return min(min(open_sky(w + vec3(r, 0.0, 0.0)), open_sky(w - vec3(r, 0.0, 0.0))), min(open_sky(w + vec3(0.0, 0.0, r)), open_sky(w - vec3(0.0, 0.0, r))));
}
// the same with a soft edge about 3 m wide: rain blows in a little. Eight looks, shifted grain by grain so no steps show.
float open_soft(vec3 w) {
	vec2 g = floor(w.xz * 50.0); float j = fract(sin(dot(mod(g, 512.0), vec2(12.9898, 78.233))) * 43758.5453); float s = 0.0;
	for (int i = 0; i < 8; i++) { float a = 2.39996 * float(i) + 6.2832 * j; float r = 1.6 * sqrt((float(i) + j) / 8.0); s += open_sky(w + vec3(cos(a) * r, 0.0, sin(a) * r)); }
	return s / 8.0;
}
