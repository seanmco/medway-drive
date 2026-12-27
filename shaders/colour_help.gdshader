shader_type canvas_item;
// Settings, "Colours for colour blindness" (scripts/play_settings.gd): over the whole finished picture, what an eye that is
// weak in one colour cannot tell apart is moved into the colours it can. What it sees is worked out with the matrices of
// Machado, Oliveira and Fernandes (2009) for a full loss, in linear light; the difference is what is moved.
render_mode unshaded;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform int kind = 0;        // 1 red-weak, 2 green-weak, 3 blue-weak

const mat3 RED = mat3(vec3(0.152286, 0.114503, -0.003882), vec3(1.052583, 0.786281, -0.048116), vec3(-0.204868, 0.099216, 1.051998));
const mat3 GREEN = mat3(vec3(0.367322, 0.280085, -0.011820), vec3(0.860646, 0.672501, 0.042940), vec3(-0.227968, 0.047413, 0.968881));
const mat3 BLUE = mat3(vec3(1.255528, -0.078411, 0.004733), vec3(-0.076749, 0.930809, 0.691367), vec3(-0.178779, 0.147602, 0.303900));

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

vec3 to_screen(vec3 c) {
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
}

void fragment() {
	vec3 c = to_linear(textureLod(screen, SCREEN_UV, 0.0).rgb);
	vec3 lost = c - (kind == 1 ? RED : (kind == 2 ? GREEN : BLUE)) * c;
	vec3 more = kind == 3 ? vec3(lost.r + 0.7 * lost.b, lost.g + 0.7 * lost.b, 0.0) : vec3(0.0, 0.7 * lost.r + lost.g, 0.7 * lost.r + lost.b);
	COLOR = vec4(to_screen(clamp(c + more, 0.0, 1.0)), 1.0);
}
