shader_type spatial;
// The simple models that only cast the shadow of trees and bushes: nothing but the clear parts of the leaves and the lean.
render_mode cull_disabled, skip_vertex_transform, unshaded;

uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform float ring_to = 190.0;
uniform float wind = 1.0;
uniform float bend_height = 14.0;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	if (distance(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, root) > ring_to) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float up = max(p.y - root.y, 0.0);       // the same lean as in plants.gdshader
		float slow = TIME * 0.9 + dot(root.xz, vec2(0.071, 0.053));
		float gust = 0.55 + 0.45 * sin(TIME * 0.31 + dot(root.xz, vec2(0.021, 0.017)));
		float lean = up * up / (bend_height * bend_height) * 0.16 * wind * gust;
		p.xz += vec2(0.8, 0.6) * lean * (1.0 + 0.6 * sin(slow)) + vec2(-0.6, 0.8) * lean * 0.5 * sin(slow * 1.37 + 1.0);
		VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	}
}

void fragment() {
	ALPHA = texture(sheet, UV).a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}