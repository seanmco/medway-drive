// Bridges, retaining walls, cuttings and embankments (TileBuilder.Works): photo textures projected in
// world space (the generated meshes have no UVs), tinted by the vertex colour so every part keeps the
// shade it was built with. Brick-coloured faces (the retaining walls) take the brick texture, the rest
// concrete. The embankment mesh uses the same shader with the grass texture and no brick.
shader_type spatial;
render_mode cull_back;

uniform sampler2D main_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 main_mean = vec3(0.47, 0.45, 0.40);   // linear average colour of main_tex
uniform vec3 brick_mean = vec3(0.11, 0.06, 0.04);  // linear average colour of brick_tex
uniform float main_scale = 0.25;                   // repeats per metre
uniform float brick_scale = 0.5;
uniform bool use_brick = true;
uniform float tint_mix = 0.75;                     // how far the vertex colour sets the shade
uniform float rough = 0.92;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 tri(sampler2D t, vec3 p, vec3 n, float s) {
	vec3 w = pow(abs(n), vec3(8.0));
	w /= (w.x + w.y + w.z + 1e-5);
	vec3 a = texture(t, p.zy * s).rgb;
	vec3 b = texture(t, p.xz * s).rgb;
	vec3 c = texture(t, p.xy * s).rgb;
	return a * w.x + b * w.y + c * w.z;
}

void fragment() {
	vec3 vc = COLOR.rgb;
	bool brick = use_brick && vc.r > vc.b * 2.2 + 0.02 && vc.r > vc.g * 1.6;
	vec3 tex;
	vec3 mean;
	if (brick) {
		// bricks are laid level: courses come from the height, never from the face's slope
		tex = tri(brick_tex, wpos, wnrm, brick_scale);
		mean = brick_mean;
	} else {
		tex = tri(main_tex, wpos, wnrm, main_scale);
		mean = main_mean;
	}
	vec3 tinted = tex * clamp(vc / max(mean, vec3(0.02)), vec3(0.2), vec3(3.0));
	ALBEDO = mix(tex, tinted, tint_mix);
	ROUGHNESS = rough;
}
