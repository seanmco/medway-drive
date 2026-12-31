// The mirror picture drawn out up and down, as a rough wet road shows it. Two passes: first small and smooth, then long.
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D src : filter_linear, repeat_disable;
uniform bool wide = false;
global uniform float night;
void fragment() {
	vec3 s = vec3(0.0); float w = 0.0;
	if (!wide) {
		for (int y = -3; y <= 3; y++) { for (int x = -1; x <= 1; x++) { s += texture(src, UV + vec2(float(x) * 1.5, float(y) * 1.6) / vec2(textureSize(src, 0))).rgb; } }
		COLOR = vec4(s / 21.0, 1.0);
	} else {
		// by day also to the sides, or doors, windows and gaps stand as stripes on the grey road; at night lights keep their narrow streak
		float side = 0.05 * (1.0 - night);
		for (int i = -20; i <= 20; i++) { float t = float(i) / 20.0; float k = exp(-abs(t) * 2.4) * (1.0 - t * t); s += k * texture(src, UV + vec2((fract(float(i + 20) * 0.618034) - 0.5) * side, t * 0.26)).rgb; w += k; }
		COLOR = vec4(s / w, 1.0);
	}
}
