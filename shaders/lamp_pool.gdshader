// One lamp's light on level ground, drawn into the picture from above. The sums are the engine's own for a spot light
// that points straight down, so a pool looks the same whether a real light or the picture makes it.
shader_type canvas_item;
render_mode blend_add, unshaded;
#include "res://shaders/lamp_life.gdshaderinc"
uniform float y0;
uniform bool up = false;       // the third: lanterns only, on walls 2 m above the lamp
uniform bool walls = false;    // the second picture: light on upright walls that face +x, -x, +z, -z, taken 2.5 m above the ground
varying flat vec4 cu;
varying flat vec4 co;
varying vec2 q;
void vertex() { cu = INSTANCE_CUSTOM; co = COLOR; q = VERTEX; }          // the quad runs from -1 to 1 (its UV is upside down here)
void fragment() {
	// cu: head height, range, the lamp's own number, height of the ground. co: colour x strength, share not lit by a real light
	const float cut = 0.2419;       // 76 degrees
	if (up) {
		float s = length(q) * cu.y; float d = sqrt(s * s + 4.0); float nd = d / cu.y; nd *= nd; nd *= nd; nd = max(1.0 - nd, 0.0);
		vec2 to = -q * cu.y / d * nd * nd / d * 0.55 * co.a * dot(co.rgb, vec3(0.3, 0.55, 0.15)) * lamp_on(cu.z);
		vec4 w = vec4(max(to.x, 0.0), max(-to.x, 0.0), max(to.y, 0.0), max(-to.y, 0.0)); float al = sqrt(w.a + 1e-6);
		COLOR = dot(w, vec4(1.0)) > 1e-5 ? vec4(w.rgb / al, al) : vec4(0.0);
	} else if (walls) {
		float s = length(q) * cu.y; float h = max(cu.x - 2.5, 0.15); float d = sqrt(s * s + h * h); float c = h / d;
		float nd = d / cu.y; nd *= nd; nd *= nd; nd = max(1.0 - nd, 0.0); nd *= nd;
		float e = nd / d * (1.0 - pow(max(1e-4, (1.0 - max(c, cut)) / (1.0 - cut)), 0.625)) * co.a * lamp_on(cu.z) * dot(co.rgb, vec3(0.3, 0.55, 0.15));
		vec2 to = -q * cu.y / max(d, 0.5) * e;
		vec4 w = vec4(max(to.x, 0.0), max(-to.x, 0.0), max(to.y, 0.0), max(-to.y, 0.0));
		float al = sqrt(w.a + 1e-6);     // adding light multiplies by alpha, alpha itself too
		COLOR = dot(w, vec4(1.0)) > 1e-5 ? vec4(w.rgb / al, al) : vec4(0.0);
	} else {
	float s = length(q) * cu.y; float d = sqrt(s * s + cu.x * cu.x); float c = cu.x / d;
	float nd = d / cu.y; nd *= nd; nd *= nd; nd = max(1.0 - nd, 0.0); nd *= nd;
	float rim = max(1e-4, (1.0 - max(c, cut)) / (1.0 - cut));
	float e = nd * pow(d, -1.0) * (1.0 - pow(rim, 0.625)) * c * co.a * lamp_on(cu.z);
	vec3 l = co.rgb * e;
	float a = sqrt(max(dot(l, vec3(0.3, 0.55, 0.15)) * (cu.w - y0), 0.0));
	COLOR = a > 1e-5 ? vec4(l / a, a) : vec4(0.0);
	}
}
