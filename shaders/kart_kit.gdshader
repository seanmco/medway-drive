shader_type spatial;
// Kart and circuit parts, all in one surface (kart_kit.gd joins them). COLOR.rgb: colour (sRGB), COLOR.a: 1 where the
// kart's own colour goes. UV: metallic, roughness. UV2: shade in the corners, 1 = a lamp.
// One material for everything: the colour and the lamps are set for each mesh (instance shader parameters).
instance uniform vec3 paint : source_color = vec3(0.58, 0.02, 0.02);
instance uniform float lamp = 0.0;            // brightness of the lamp faces (start lights, floodlights)
varying vec3 lp;
void vertex() { lp = VERTEX; }
vec3 lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }
void fragment() {
	float p = step(0.5, COLOR.a);
	vec3 c = mix(lin(COLOR.rgb), paint, p);
	float ao = UV2.x;
	ALBEDO = c * mix(0.45, 1.0, ao) * mix(1.0, 0.16, UV2.y);
	METALLIC = UV.x;
	ROUGHNESS = UV.y;
	SPECULAR = 0.5 * ao;
	AO = ao;
	EMISSION = c * UV2.y * lamp;
}
