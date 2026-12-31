// Light of all street lamps without a real light, from one picture seen from above (street_lamps.gd draws it).
// rgb: light on level ground. a: brightness x height of the ground under the lamp, so a road below a bridge stays dark.
global uniform sampler2D lamp_field : filter_linear, repeat_disable, hint_default_transparent;
global uniform vec4 lamp_rect;        // x, z of the corner, 1 / size in metres, height that counts as 0

vec4 lamp_read(vec2 p) {
	vec2 uv = (p - lamp_rect.xy) * lamp_rect.z;
	vec2 e = smoothstep(vec2(0.0), vec2(0.06), uv) * (1.0 - smoothstep(vec2(0.94), vec2(1.0), uv));   // fades out at the picture's edge
	return textureLod(lamp_field, uv, 0.0) * e.x * e.y;
}
float lamp_base(vec4 f) { return f.a / max(dot(f.rgb, vec3(0.3, 0.55, 0.15)), 1e-5) + lamp_rect.w; }

vec3 lamp_ground(vec3 wpos) {
	vec4 f = lamp_read(wpos.xz);
	return f.rgb * (1.0 - smoothstep(3.0, 6.0, abs(wpos.y - lamp_base(f))));
}
// A wall: strength from the second picture (it knows from which side the light comes), colour from the first.
global uniform sampler2D lamp_walls : filter_linear, repeat_disable, hint_default_transparent;
global uniform sampler2D lamp_up : filter_linear, repeat_disable, hint_default_transparent;      // light of glass lanterns above their own height
vec3 lamp_wall(vec3 wpos, vec3 n) {
	vec2 p = wpos.xz + n.xz * 0.6;
	vec4 f = lamp_read(p + n.xz * 1.6);
	float y = wpos.y - lamp_base(f);
	vec4 w = textureLod(lamp_walls, (p - lamp_rect.xy) * lamp_rect.z, 0.0);
	float e = dot(w, vec4(max(n.x, 0.0), max(-n.x, 0.0), max(n.z, 0.0), max(-n.z, 0.0)));
	return f.rgb / max(dot(f.rgb, vec3(0.3, 0.55, 0.15)), 1e-4) * e * smoothstep(0.0, 0.02, f.g + f.r)
		* smoothstep(-5.0, 0.0, y) * mix(0.72, 1.12, smoothstep(0.0, 4.0, y)) * (1.0 - smoothstep(3.8, 6.6, y));
}
// Light of the glass lanterns above their own height. foot: metres above the ground of the wall.
vec3 lantern_wall(vec3 wpos, vec3 n, float foot) {
	if (foot < 1.0 || foot > 12.0) { return vec3(0.0); }
	vec4 u = textureLod(lamp_up, (wpos.xz + n.xz * 0.6 - lamp_rect.xy) * lamp_rect.z, 0.0);
	return vec3(1.0, 0.70, 0.40) * dot(u, vec4(max(n.x, 0.0), max(-n.x, 0.0), max(n.z, 0.0), max(-n.z, 0.0))) * smoothstep(1.0, 3.4, foot) * (1.0 - smoothstep(4.6, 12.0, foot));
}
