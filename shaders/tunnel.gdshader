// Tunnel lining: panelled walls, little sky light gets in, so ambient light is mostly blocked.
shader_type spatial;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float along = wpos.x + wpos.z;
	float joint = step(0.96, fract(along / 4.0)) + step(0.97, fract(wpos.y / 1.2));
	ALBEDO = COLOR.rgb * (1.0 - 0.25 * clamp(joint, 0.0, 1.0));
	ROUGHNESS = 0.45;
	SPECULAR = 0.5;
	AO = 0.08;
	AO_LIGHT_AFFECT = 0.0;
}
