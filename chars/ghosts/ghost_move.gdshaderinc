// How the ghosts' loose cloth and hair move, the same for the picture (ghost.gdshader) and the depth pass (ghost_depth.gdshader).
// COLOR of the mesh: r = how loose (0 tight, 1 hem of a long skirt, ends of long hair), g = a slow noise, so that not all moves alike.
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;
uniform vec3 drag = vec3(0.0);        // metres the loosest cloth stays behind when the ghost moves (world)

varying vec3 wpos;
varying float over;                   // height above the ghost's feet

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 loose(vec3 w, float free, float ph) {
	float t = TIME + seed;
	float a = free * free * (0.6 + 0.4 * free);
	vec3 s = vec3(sin(t * 0.83 + ph * 5.0 + w.y * 2.6), 0.35 * sin(t * 1.31 + ph * 7.0), cos(t * 0.67 + ph * 6.0 + w.y * 3.1));
	return w + (s * 0.030 + drag) * a;
}

bool gone(vec3 w, float top, out float edge) {
	float dis = vnoise(vec2(w.x * 6.0 + w.z * 4.0 + seed, w.y * 6.0));
	float cut = fade * 1.1 - 0.05;
	edge = smoothstep(cut - 0.1, cut, dis) * step(fade, 0.98);
	return dis > cut;
}
