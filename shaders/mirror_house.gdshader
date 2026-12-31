// A house of the house kit as the wet road mirrors it: its plain far shape, upside down about its own foot, in lamp light.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "res://shaders/lamp_field.gdshaderinc"
uniform vec3 ambient = vec3(0.006, 0.007, 0.010);
varying vec3 wpos;
varying flat vec3 wn;
varying flat float foot;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = MODEL_NORMAL_MATRIX * NORMAL; foot = MODEL_MATRIX[3].y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wpos.x, 2.0 * foot - wpos.y, wpos.z, 1.0);
}
void fragment() {
	vec3 n = normalize(wn);
	ALBEDO = vec3(0.20, 0.14, 0.10) * (lamp_wall(wpos, n) * step(abs(n.y), 0.5) + ambient);
}
