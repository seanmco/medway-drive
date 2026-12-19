// Open cuttings (tunnel approaches): ground-level surfaces are cut away over them.
// Each entry is a segment a.xy -> b.zw with a radius in cut_r.
uniform vec4 cuts[96];
uniform float cut_r[96];
uniform int cut_count = 0;

bool in_cut(vec2 p) {
	for (int i = 0; i < cut_count; i++) {
		vec2 a = cuts[i].xy;
		vec2 ab = cuts[i].zw - a;
		float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
		if (length(p - (a + ab * t)) < cut_r[i]) {
			return true;
		}
	}
	return false;
}
