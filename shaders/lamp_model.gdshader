// Lamp post and its glass in one material. Vertex colour: paint, alpha below 0.5 = glass.
// Per lamp (custom data): rgb colour x strength of the glass, a: its own number 0..1 (when it comes on, whether it flickers).
shader_type spatial;
#include "res://shaders/lamp_life.gdshaderinc"
global uniform float wet;
uniform float glow = 5.0;
uniform vec2 reach = vec2(0.0, 1e6);   // this level of detail shows between these distances, lamp by lamp
varying flat vec4 cu;
void vertex() {
	cu = INSTANCE_CUSTOM;
	float d = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
	if (d < reach.x || d >= reach.y) { VERTEX = vec3(0.0); }
}
void fragment() {
	float glass = 1.0 - step(0.5, COLOR.a);
	ALBEDO = COLOR.rgb; ROUGHNESS = mix(mix(0.55, 0.35, wet), 0.25, glass); METALLIC = 0.0; SPECULAR = 0.4;
	EMISSION = cu.rgb * glow * glass * lamp_on(cu.a) * lamp_flicker(cu.a);
}
