shader_type spatial;
// second pass, near model only: the soft edges of the strands, blended over the solid part
// hair, beard, brow and lash cards. The normals point away from the head; on the back of a card they stay as they are
render_mode cull_disabled, depth_draw_never, blend_mix, specular_schlick_ggx;
uniform sampler2D strands : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float gain = 1.0;
uniform float back = 0.08;
uniform float rough = 0.62;
uniform float mip_gain = 0.10;
void fragment() {
	vec4 t = texture(strands, UV);
	vec2 px = UV * vec2(textureSize(strands, 0));
	float mip = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = clamp(t.a * (1.0 + mip * mip_gain), 0.0, 1.0);   // far away the strands do not thin out
	if (!FRONT_FACING) { NORMAL = -NORMAL; }              // Godot turns it over on back faces: turned back here
	ALBEDO = t.rgb * gain;
	ROUGHNESS = rough;
	SPECULAR = 0.16;
	BACKLIGHT = t.rgb * back;
}
