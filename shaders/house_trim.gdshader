// Paint, glass and metal of the house types, no pictures. UV2 = (slot, window number); UV = place in the window; for glass COLOR.rg = its size / 4 m, COLOR.b = 1 mirrored.
// 20 window frame, 21 door, 22 window, 23 iron, 24 chimney pot, 25 bin, 26 leaves, 27 door glass, 28 white, 29 brass
shader_type spatial;
#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/layers.gdshaderinc"
#include "res://shaders/lamp_field.gdshaderinc"
#include "res://shaders/house_look.gdshaderinc"
global uniform float night;
uniform bool simple = false;
varying vec3 wpos;
varying flat vec3 wn;
varying float foot;
varying flat vec4 h;
varying flat ivec2 id;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = MODEL_NORMAL_MATRIX * NORMAL; foot = VERTEX.y; h = INSTANCE_CUSTOM; id = ivec2(int(UV2.x + 0.5), int(UV2.y + 0.5)); }
void fragment() {
	vec3 n = normalize(wn); int s = id.x; vec3 col; vec3 glow = vec3(0.0); float rough = 0.45; float spec = 0.45; float metal = 0.0; float dist = length(VERTEX);
	if (s == 22 || s == 27) {
		vec2 size = max(COLOR.rg * 4.0, vec2(0.1)); int room = room_of(id.y); float own = h.w;
		float r1 = hash12(vec2(own, float(room) + 3.0)); float r2 = hash12(vec2(own + 31.0, float(room))); vec3 lit = room_light(own, room) * night;
		// what is behind the glass, shifted by how deep it lies
		vec3 along = normalize(vec3(n.z, 0.0, -n.x) + vec3(1e-5, 0.0, 0.0)); vec3 d = normalize(wpos - CAMERA_POSITION_WORLD); float into = max(-dot(d, n), 0.12);
		vec2 off = vec2(dot(d, along) * (COLOR.b > 0.5 ? -1.0 : 1.0), d.y) / into; vec2 near_ = UV + off * 0.14 / size; vec2 back = UV + off * 2.4 / size;
		vec3 room_col = vec3(0.012, 0.011, 0.010) * (0.6 + 0.8 * r2); float shut = 0.0; vec3 cloth = mix(vec3(0.46, 0.40, 0.31), mix(vec3(0.24, 0.10, 0.075), vec3(0.17, 0.21, 0.24), step(0.5, r2)), step(0.45, fract(r2 * 9.0)));
		if (s == 27) { cloth = vec3(0.10, 0.11, 0.11); shut = 0.75; }
		else if (!simple || dist < 60.0) {
			float fx = near_.x * size.x; float fold = 0.86 + 0.14 * sin(fx * 31.0 + 2.6 * sin(fx * 7.3 + own)) * (1.0 - smoothstep(18.0, 45.0, dist));
			if (r1 < 0.42) { float e = mix(0.13, 0.27, r2); shut = 1.0 - smoothstep(e - 0.01, e + 0.01, min(near_.x, 1.0 - near_.x)); cloth *= fold; }             // curtains drawn back
			else if (r1 < 0.60) { shut = 0.80; cloth = vec3(0.50, 0.49, 0.46) * mix(fold, 1.0, 0.6); }                                                              // nets
			else if (r1 < 0.74) { float e = mix(0.35, 0.8, r2); shut = step(e, near_.y); cloth = mix(vec3(0.52, 0.49, 0.42), cloth, step(0.7, r2)); }                 // roller blind
			else if (r1 < 0.84) { float sl = fract(near_.y * size.y * 18.0); shut = mix(0.72, step(0.30, sl), 1.0 - smoothstep(12.0, 30.0, dist)); cloth = vec3(0.52, 0.51, 0.48) * (0.75 + 0.25 * sl); }   // slats
			else if (r1 < 0.92) { shut = 1.0; cloth *= fold; }                                                                                                     // drawn
		}
		// the far wall of the room: a paler patch, a door, a picture, enough to see depth in
		vec2 b = fract(back * 0.45 + r2); room_col += vec3(0.020, 0.017, 0.013) * step(0.55, b.x) * step(b.y, 0.7) + vec3(0.03, 0.028, 0.024) * step(abs(b.x - 0.3), 0.08) * step(abs(b.y - 0.55), 0.1);
		float sky = 0.35 + 0.65 * clamp(UV.y, 0.0, 1.0);
		col = mix(room_col, cloth * 0.34 * sky, shut);
		if (s == 27) { lit = room_light(own, 20) * night * 0.8; col = cloth * 0.35; }
		vec3 inside = lit * (0.55 + 0.45 * smoothstep(-0.3, 1.0, back.y)) * (0.75 + 9.0 * room_col.r); vec3 through = lit * (0.25 + 0.75 * cloth / max(max(cloth.r, cloth.g), 0.05)) * 0.62;
		glow = mix(inside, through, shut) * mix(1.0, 0.75, 1.0 - smoothstep(20.0, 90.0, dist));
		rough = 0.06; spec = 0.85; metal = 0.15; n = normalize(n + (vec3(vnoise(wpos.xy * 1.7 + own), vnoise(wpos.zy * 1.9), vnoise(wpos.xz * 1.3)) - 0.5) * 0.012);
	} else {
		float g = simple ? 0.5 : vnoise(vec2(dot(wpos, vec3(1.0, 0.0, 1.0)) * 9.0, wpos.y * 3.0)); float k = COLOR.r;
		int dc = part_of(h.y, 8, 12);
		if (s == 20) { col = FRAME_COL[part_of(h.z, 1, 8) % 5]; rough = 0.35; }
		else if (s == 21) { col = DOOR_COL[dc]; rough = 0.32; }
		else if (s == 23) { col = vec3(0.022, 0.023, 0.025) + 0.10 * COLOR.g; rough = 0.5; }
		else if (s == 24) { col = vec3(0.33, 0.125, 0.062) * (0.75 + 0.4 * g); rough = 0.85; }
		else if (s == 25) { col = BIN_COL[part_of(h.z, 64, 4)]; rough = 0.5; }
		else if (s == 26) { float l = vnoise(wpos.xy * 21.0 + wpos.z * 17.0) * 0.5 + vnoise(vec2(wpos.x + wpos.z, wpos.y * 1.2) * 43.0) * 0.3 + vnoise(wpos.xz * 5.0 + wpos.y * 3.0) * 0.2; col = mix(vec3(0.012, 0.028, 0.008), vec3(0.075, 0.125, 0.030), l) * (dist < 40.0 ? 0.6 + 0.8 * l : 1.0); rough = 0.8; spec = 0.25;
			n = normalize(n + (vec3(vnoise(wpos.xy * 31.0), vnoise(wpos.yz * 33.0), vnoise(wpos.zx * 29.0)) - 0.5) * 0.7); }
		else if (s == 28) { col = vec3(0.70, 0.69, 0.66); rough = 0.4; }
		else { col = vec3(0.55, 0.38, 0.13); rough = 0.3; metal = 0.8; }
		col *= k * (0.90 + 0.14 * g); col *= mix(0.86, 1.0, smoothstep(0.0, 1.2, foot));
		if (wet > 0.0 && s != 28) { soak_in(wet * 0.35, col, rough, spec); }
	}
	EMISSION = glow + col * (lamp_wall(wpos, n) + lantern_wall(wpos, n, foot));
	ALBEDO = col; ROUGHNESS = rough; SPECULAR = spec; METALLIC = metal; NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
