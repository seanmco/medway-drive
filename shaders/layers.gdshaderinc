// Shared by surf_wall and surf_ground. `wet` is one value for the whole game: 0 dry, 1 soaked.
global uniform float wet;

// Water darkens a porous surface and makes it smoother. soak: how much of the wet reaches this spot.
void soak_in(float soak, inout vec3 col, inout float rough, inout float spec) {
	col *= mix(vec3(1.0), vec3(0.56, 0.58, 0.61), soak);
	rough = mix(rough, 0.42, soak * 0.75);
	spec = mix(spec, 0.5, soak);
}

// The surface's own colour against its mean, so the colour given by the map takes the mean's place. Small mipmaps
// average a little darker than the true mean; `far` is what the smallest shows, so a wall keeps its colour with distance.
vec3 tone_of(vec3 c, vec3 mean, vec3 far, vec2 dx, vec2 dy, int size) {
	float lod = 0.5 * log2(max(max(dot(dx, dx), dot(dy, dy)), 1e-14)) + log2(float(size));
	return c / mix(mean, far, clamp(lod / 5.0, 0.0, 1.0));
}

// 1 where a detail `size` metres across is wider than two pixels
float shows(float size, float px) {
	return 1.0 - smoothstep(size * 0.25, size * 0.6, px);
}
