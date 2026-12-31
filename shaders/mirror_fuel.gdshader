// A fuel station as the wet road mirrors it: what glows, and the rest in the light of its own lamps. Glass is left out.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
#include "res://shaders/lamp_field.gdshaderinc"
global uniform float night;
uniform sampler2D color_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D glow_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 ambient = vec3(0.006, 0.007, 0.010);
uniform bool clear = false;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (clear) { discard; }
	ALBEDO = texture(color_tex, UV).rgb * (ambient + lamp_read(wpos.xz).rgb * 0.35) + texture(glow_tex, UV).rgb * mix(0.45, 2.2, night);
}
