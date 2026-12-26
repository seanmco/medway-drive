// Blue Boar Lane car park, Rochester: tarmac, markings, kerbs, paving, grass, the city wall and the Casino Rooms in one
// material, so that all of it is two or three draws. COLOR = the thing's own colour; COLOR.a * 20 says what it is made of:
// 1 tarmac, 2 worn road paint, 3 paving slabs, 4 paint or metal, 5 kerb stone, 6 ragstone, 7 grass, 8 slate, 9 brick,
// 10 dressed stone, 11 a sign or lamp that shows at night.
shader_type spatial;

#include "res://shaders/noise.gdshaderinc"

uniform sampler2D rag_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slate_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D conc_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 rag_mean : source_color = vec3(0.54, 0.49, 0.4);
uniform vec3 brick_mean : source_color = vec3(0.52, 0.416, 0.33);
uniform vec3 slate_mean : source_color = vec3(0.35, 0.37, 0.4);
uniform vec3 grass_mean : source_color = vec3(0.3, 0.36, 0.16);
uniform vec3 conc_mean : source_color = vec3(0.64, 0.6, 0.53);

varying vec3 w_pos;
varying vec3 w_nrm;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

// the tarmac at q (metres across and along the aisles)
vec3 tarmac(vec3 base, vec2 q, float px) {
	float near = 1.0 - smoothstep(0.02, 0.09, px);
	vec3 c = base * (0.8 + 0.4 * fbm(q * 0.31));
	// relaid patches, each with a darker sealed joint
	vec2 cell = vec2(9.3, 7.1);
	vec2 id = floor(q / cell);
	vec2 f = q - id * cell;
	float h = hash12(id + 3.7);
	vec2 lo = vec2(0.6, 0.7) + 2.2 * vec2(hash12(id + 11.0), hash12(id + 23.0));
	vec2 hi = lo + vec2(1.4, 1.1) + 3.6 * vec2(hash12(id + 31.0), hash12(id + 41.0));
	vec2 e = min(f - lo, hi - f);
	float ed = min(e.x, e.y);
	if (h < 0.3) {
		c = mix(c, base * (h < 0.17 ? 0.74 : 1.3), smoothstep(-0.02, 0.03 + px, ed));
		c *= 1.0 - 0.35 * (1.0 - smoothstep(0.02, 0.06 + px, abs(ed)));
	}
	// the bays that were relaid in brown by the city wall
	vec2 b = min(q - vec2(-8.0, -3.2), vec2(-2.75, 3.2) - q);
	c = mix(c, vec3(0.13, 0.085, 0.066) * (0.85 + 0.3 * vnoise(q * 1.7)), smoothstep(0.0, 0.05 + px, min(b.x, b.y)));
	// cracks and oil
	float k = abs(fbm(q * 0.42 + 7.0) - 0.47);
	c *= 1.0 - 0.4 * near * (1.0 - smoothstep(0.0015, 0.005, k));
	c *= 1.0 - 0.22 * smoothstep(0.7, 0.9, vnoise(q * 0.8 + 40.0));
	// stones in it
	c *= 1.0 + near * 0.55 * (hash12(floor(q * 55.0)) - 0.5);
	return c;
}

void fragment() {
	vec3 n = normalize(w_nrm);
	int kind = int(COLOR.a * 20.0 + 0.5);
	vec3 col = COLOR.rgb;
	vec2 rel = w_pos.xz - vec2(-1665.3, 192.1);
	vec2 q = vec2(dot(rel, vec2(0.799, 0.602)), dot(rel, vec2(0.602, -0.799)));
	float px = max(length(fwidth(w_pos)), 0.0005);
	vec2 uv = abs(n.y) > 0.7 ? w_pos.xz : vec2(dot(w_pos.xz, normalize(vec2(-n.z, n.x) + vec2(1e-5))), -w_pos.y);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	if (kind == 1) {
		col = tarmac(col, q, px);
		ROUGHNESS = 0.86;
	} else if (kind == 2) {
		float worn = 0.6 * vnoise(q * 5.0) + 0.4 * vnoise(q * 21.0);
		col = mix(col * (0.8 + 0.25 * vnoise(q * 2.0)), vec3(0.055), 0.85 * smoothstep(0.52, 0.74, worn));
	} else if (kind == 3) {
		vec2 p = q / 0.6;
		p.x += 0.5 * mod(floor(p.y), 2.0);
		vec2 e = min(fract(p), 1.0 - fract(p)) * 0.6;
		float joint = (1.0 - smoothstep(0.006, 0.012 + px, min(e.x, e.y))) * clamp(0.03 / px, 0.0, 1.0);
		col *= (0.82 + 0.3 * hash12(floor(p))) * (0.88 + 0.24 * fbm(q * 0.9));
		col = mix(col, col * 0.35, joint);
	} else if (kind == 5) {
		float j = abs(fract(q.x * 0.55 + q.y * 0.55) - 0.5);
		col *= 0.85 + 0.3 * vnoise(q * 3.0);
		col *= 1.0 - 0.4 * smoothstep(0.485, 0.5, j) * clamp(0.04 / px, 0.0, 1.0);
	} else if (kind == 6) {
		vec3 t = textureGrad(rag_tex, uv * 0.33, dx * 0.33, dy * 0.33).rgb / rag_mean;
		col *= t * (0.72 + 0.5 * fbm(uv * vec2(0.23, 0.4)));
		// lime runs and damp near the foot
		col *= mix(1.0, 0.72, smoothstep(0.55, 0.8, vnoise(vec2(uv.x * 0.9, uv.y * 0.17))));
	} else if (kind == 7) {
		vec3 t = textureGrad(grass_tex, uv * 0.4, dx * 0.4, dy * 0.4).rgb / grass_mean;
		col *= mix(vec3(1.0), t, 0.8) * (0.75 + 0.45 * fbm(q * 0.5));
		// fallen leaves
		col = mix(col, vec3(0.2, 0.09, 0.03), 0.8 * step(0.93, hash12(floor(q * 9.0))) * (1.0 - smoothstep(0.03, 0.12, px)));
	} else if (kind == 8) {
		col *= textureGrad(slate_tex, uv * 0.45, dx * 0.45, dy * 0.45).rgb / slate_mean * (0.8 + 0.35 * fbm(uv * 0.6));
		ROUGHNESS = 0.7;
	} else if (kind == 9) {
		vec3 t = textureGrad(brick_tex, uv * 1.05, dx * 1.05, dy * 1.05).rgb / brick_mean;
		col *= mix(vec3(1.0), t, 0.55) * (0.82 + 0.32 * fbm(uv * vec2(0.74, 0.53)));
	} else if (kind == 10) {
		vec3 t = textureGrad(conc_tex, uv * 0.4, dx * 0.4, dy * 0.4).rgb / conc_mean;
		col *= mix(vec3(1.0), t, 0.6) * (0.82 + 0.3 * fbm(uv * 0.9));
	} else {
		ROUGHNESS = 0.55;
		SPECULAR = 0.35;
		if (kind == 11) {
			EMISSION = col * 0.12;
		}
	}
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
}
