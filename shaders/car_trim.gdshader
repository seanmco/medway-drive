shader_type spatial;
// Everything on a modelled car that is opaque and not paint: bumpers, rubber, chrome, cabin, far windows, wheels.
// One material for all of it, so it is one draw call. tools/bake_cars.gd puts metallic and roughness in UV and the
// colour (sRGB, 8 bits each, as one number) in UV2.x. Not in COLOR: a MultiMesh tints that with the car's paint.
render_mode cull_disabled;

varying flat vec3 tone;

void vertex() {
	float n = floor(UV2.x + 0.5);
	vec3 c = vec3(floor(n / 65536.0), mod(floor(n / 256.0), 256.0), mod(n, 256.0)) / 255.0;
	tone = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
	// The physics engine gives a VehicleWheel3D a mirrored basis. On a mirrored mesh front and back faces change places,
	// and a shader without culling then lights every face from behind: the player's wheels were dark. Turned back here.
	NORMAL *= sign(determinant(mat3(MODEL_MATRIX)));
}

void fragment() {
	ALBEDO = tone;
	METALLIC = UV.x;
	ROUGHNESS = UV.y;
}