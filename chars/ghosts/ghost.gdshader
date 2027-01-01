shader_type spatial;
// The four ghosts (scripts/ghosts.gd): see-through, glowing at the edges, with the shape of face and clothes just to be read.
// ghost_depth.gdshader is drawn first (render priority 1, this one 2), so only the nearest surface is ever seen, never one behind.
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled;

#include "res://chars/ghosts/ghost_move.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.75, 0.88, 1.0, 1.0);
uniform float glow = 1.3;
uniform float hem = 0.5;              // below this height (m above the feet) the ghost thins out
uniform sampler2D colour_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;      // a = shade in folds and hollows
uniform sampler2D normal_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	over = w.y - MODEL_MATRIX[3].y;
	w = loose(w, COLOR.r, COLOR.g);
	wpos = w;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0));
}

void fragment() {
	float edge;
	if (gone(wpos, over, edge)) {
		discard;
	}
	vec4 c = texture(colour_map, UV);
	c.a = mix(0.45, 1.0, c.a);
	vec3 nm = texture(normal_map, UV).xyz * 2.0 - 1.0;
	vec3 n = normalize(TANGENT * nm.x + BINORMAL * nm.y + NORMAL * nm.z);
	float fres = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.2);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float moon = 0.5 + 0.5 * dot(n, normalize(up * 0.75 + vec3(-0.55, 0.0, 0.35)));
	float lum = dot(c.rgb, vec3(0.30, 0.55, 0.15));
	float drift = vnoise(vec2(wpos.x * 2.5 + wpos.z * 2.5, wpos.y * 3.0 - TIME * 0.7 + seed));
	float band = 0.5 + 0.5 * sin(wpos.y * 38.0 - TIME * 2.6);
	float flick = 0.9 + 0.1 * sin(TIME * 7.1 + seed * 3.0);
	float body = (0.05 + 0.75 * lum / (1.0 + 0.9 * lum) * moon * moon) * c.a;      // (white cloth must stay see-through too)
	float a = (body + 0.62 * fres * (0.35 + 0.65 * c.a)) * (0.7 + 0.3 * drift) * (0.94 + 0.06 * band) * flick * fade;
	a *= mix(0.22, 1.0, smoothstep(0.0, max(hem, 0.01), over));
	ALBEDO = mix(tint.rgb, tint.rgb * c.rgb / max(lum, 0.04), 0.45) * glow;
	ALPHA = clamp(a + edge * 0.9, 0.0, 1.0);
}
