// A soft glow round each lamp, facing the camera. Far off it never gets smaller than a few pixels, so a road shows its line of lamps.
shader_type spatial;
render_mode blend_add, unshaded, shadows_disabled, depth_draw_never, cull_disabled, fog_disabled;
#include "res://shaders/lamp_life.gdshaderinc"
uniform float strength = 1.0;
varying flat vec4 cu;
varying flat float k;
void vertex() {
	cu = INSTANCE_CUSTOM;
	vec3 c = (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float d = length(c);
	float size = max(0.75, d * 0.0065) * length(MODEL_MATRIX[0].xyz);   // small lamps have a small glow
	c *= 1.0 - min(0.35 / d, 0.5);                       // a little towards the camera, in front of the lamp's own head
	POSITION = PROJECTION_MATRIX * vec4(c + vec3(VERTEX.xy * 2.0 * size, 0.0), 1.0);
	k = smoothstep(4.0, 22.0, d) * (1.0 - smoothstep(700.0, 1150.0, d)) * lamp_on(cu.a);
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float g = max(1.0 - r, 0.0); g = g * g * g * 0.35 + pow(max(1.0 - r * 2.4, 0.0), 2.0) * 1.1;
	ALBEDO = cu.rgb * g * k * strength * lamp_flicker(cu.a);
}
