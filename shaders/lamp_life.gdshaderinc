// When a lamp comes on, and which ones flicker, from its own number 0..1. The same sums are in street_lamps.gd.
global uniform float night;
uniform float now = 0.0;             // seconds, from street_lamps.gd, so the glass and the real light flicker together
float lamp_on(float id) { return smoothstep(0.12 + 0.34 * id, 0.17 + 0.34 * id, night); }
float lamp_flicker(float id) {
	if (fract(id * 97.0) > 1.0 / 150.0) { return 1.0; }
	float t = floor(now * 11.0);
	float a = fract(sin(t * 12.9898 + id * 78.233) * 43758.5453);
	return fract(now * 0.13 + id * 7.0) < 0.45 ? 1.0 : 0.25 + 0.75 * step(0.45, a);
}
