// A lamp, headlight, tail light or lit sign as the wet road mirrors it. Per light: rgb colour x strength, a: height above its own ground.
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/lamp_life.gdshaderinc"
uniform bool lamps = true;              // lamps come on at dusk by their own number; other lights are set by the script
varying flat vec4 cu;
void vertex() {
	cu = INSTANCE_CUSTOM;
	vec3 w = MODEL_MATRIX[3].xyz; w.y -= 2.0 * cu.a;
	vec3 c = (VIEW_MATRIX * vec4(w, 1.0)).xyz; float d = length(c);
	vec2 s = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec2 big = max(s, vec2(d * 0.0045));      // far off never thinner than a point of the picture, but dimmer
	if (!lamps) { big.y = max(big.y, min(d * 0.24, 1.5 + d * 0.045)); }      // lights of cars: an upright streak, or a puddle shows them as a hard round dot
	cu.rgb *= s.x * s.y / (big.x * big.y) * (1.0 - smoothstep(180.0, 260.0, d));
	if (lamps) { cu.rgb *= lamp_on(COLOR.r) * lamp_flicker(COLOR.r); }
	POSITION = PROJECTION_MATRIX * vec4(c + vec3(VERTEX.xy * 2.0 * big, 0.0), 1.0);
	if (!lamps) {      // as if a little nearer, or the mirror image of its own car cuts the streak off
		vec4 n = PROJECTION_MATRIX * vec4(c * (1.0 - min(1.2 / max(d, 0.01), 0.4)), 1.0);
		POSITION.z = n.z / n.w * POSITION.w;
	}
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	if (lamps) { ALBEDO = cu.rgb * (1.0 - smoothstep(0.45, 1.0, length(q))); }
	else { float a = 1.0 - q.x * q.x; float b = 1.0 - abs(q.y); ALBEDO = cu.rgb * a * a * b * b * (0.4 + 0.6 * b) * 2.4; }      // soft on every side, as much light in all as the round one
}
