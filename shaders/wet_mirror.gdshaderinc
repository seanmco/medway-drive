// What a wet road mirrors (wet_mirror.gd draws it): sharp for puddles, drawn out for wet tarmac.
global uniform sampler2D wet_sharp : filter_linear, repeat_disable, hint_default_black;
global uniform sampler2D wet_soft : filter_linear, repeat_disable, hint_default_black;
global uniform float rain;              // 0 none .. 1 heavy

// Rings where drops fall into standing water: how far the surface leans (x, z).
vec2 rain_rings(vec2 p, float t) {
	vec2 lean = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (k == 0 ? 2.6 : 3.7) + float(k) * 17.3; vec2 i = floor(q);
		float h = hash12(i + 3.1); float tt = t * 1.35 + h; float n = floor(tt); float f = fract(tt);
		if (hash12(i + n * 7.7) > rain * 0.85 + 0.05) { continue; }
		vec2 c = i + 0.35 + 0.3 * vec2(hash12(i + n * 1.3), hash12(i + n * 2.1 + 9.0));
		vec2 d = q - c; float r = length(d); float R = f * 0.34;
		float wv = sin((r - R) * 62.0) * exp(-abs(r - R) * 26.0) * (1.0 - f) * (1.0 - smoothstep(0.25, 0.35, r));
		lean += d / max(r, 1e-3) * wv;
	}
	return lean;
}
