shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Per-house tint parts of the Blender house models (surfaces exported as tint_door, tint_wall, tint_bin),
// so a repeated model does not look copied. scripts/house_kit.gd sets `part` and the texture per surface.
//
// The tint comes from INSTANCE_CUSTOM when the mesh is drawn by a MultiMesh with use_custom_data
// (custom.rgb = sRGB colour of the door of the house east of the party wall, custom.a = 0..1 seed for
// everything else). A plain MeshInstance3D has INSTANCE_CUSTOM = 0, and then the instance uniform `tint`
// (sRGB door colour) and `seed` are used instead (set them with set_instance_shader_parameter).

instance uniform vec3 tint = vec3(0.141, 0.314, 0.561);   // sRGB, no hint: converted in the shader
instance uniform float seed = 0.5;

uniform int part = 0;                  // 0 door, 1 garden wall (brick photo texture), 2 wheelie bin
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
uniform float per_m = 0.8;             // texture repeats per metre, world projected like the game's walls
uniform vec3 base_col : source_color = vec3(1.0);
uniform float rough = 0.85;

varying flat vec4 v_custom;     // flat: the same number for the whole house, or doors come out in two colours
varying vec3 v_wpos;
varying vec3 v_wnrm;
varying flat float v_west;

// door colours (sRGB): navy, black, oxblood, racing green, cream, indigo, oak, slate blue
const vec3 DOORS[8] = vec3[8](vec3(0.141, 0.314, 0.561), vec3(0.11, 0.11, 0.12), vec3(0.42, 0.12, 0.14),
	vec3(0.18, 0.35, 0.23), vec3(0.91, 0.89, 0.85), vec3(0.23, 0.25, 0.43), vec3(0.48, 0.35, 0.23), vec3(0.35, 0.42, 0.45));
// garden wall brick, as multipliers on the yellow stock photo: stock, red, painted white, soot grey
const vec3 WALLS[4] = vec3[4](vec3(1.0), vec3(1.22, 0.66, 0.52), vec3(1.55, 1.55, 1.5), vec3(0.72, 0.7, 0.68));
// council wheelie bins (sRGB): black, grey, blue, green, brown, burgundy
const vec3 BINS[6] = vec3[6](vec3(0.16, 0.17, 0.19), vec3(0.42, 0.43, 0.44), vec3(0.12, 0.25, 0.52),
	vec3(0.17, 0.4, 0.2), vec3(0.36, 0.24, 0.15), vec3(0.4, 0.1, 0.14));

float h1(float n) {
	return fract(sin(n * 12.9898 + 78.233) * 43758.5453);
}

vec3 to_linear(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(2.2));
}

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	if (dot(v_custom, v_custom) < 1e-8) {
		v_custom = vec4(tint, seed);
	}
	v_west = VERTEX.x < 0.0 ? 1.0 : 0.0;
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// the models are stretched unevenly along the street and in depth: the normal matrix keeps normals true
	v_wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float s = v_custom.a;
	vec3 col;
	if (part == 0) {
		// the east house's door is the instance colour; the west house of a pair picks its own
		vec3 d = v_custom.rgb;
		if (v_west > 0.5) {
			d = DOORS[int(h1(s * 31.7 + 3.0) * 7.999)];
		}
		col = to_linear(d);
	} else if (part == 1) {
		vec3 b = base_col;
		if (use_tex) {
			vec3 w = pow(abs(v_wnrm), vec3(8.0));
			w /= max(w.x + w.y + w.z, 1e-4);
			b *= texture(tex, v_wpos.zy * per_m).rgb * w.x + texture(tex, v_wpos.xz * per_m).rgb * w.y
				+ texture(tex, v_wpos.xy * per_m).rgb * w.z;
		}
		col = b * WALLS[int(h1(s * 17.3 + 1.0) * 3.999)];
	} else {
		col = to_linear(BINS[int(h1(s * 7.1 + v_west * 5.0) * 5.999)]);
	}
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = rough;
	SPECULAR = 0.4;
}
