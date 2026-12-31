// All plants near by and at middle distance, and the simple ones that only cast the shadow. One sheet, one material.
// Vertex colour: R light that reaches the place, G how far it flutters, B phase, A 1 leaf / 0.6 solid heart of a tuft or body of a hedge / 0 wood.
// A spray is drawn only when its outer side faces the camera: half the leaves of a crown cost nothing, and as a spray
// has thinned out by the time it turns away, none is seen to vanish.
// Custom data of each plant: x hue, y brightness, z autumn (0 green .. 1 turned), w spare.

global uniform float dusk;
global uniform float night;
#ifdef PLAIN
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
#else
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#endif
uniform float ring_from = 0.0;       // drawn from here ..
uniform float ring_to = 1000.0;      // .. to here, metres from the camera
uniform float band = 6.0;            // before the change: the next model comes in spray by spray, and only then the old one goes
uniform float wind = 1.0;
uniform float bend_height = 14.0;    // how tall a plant bends by the full amount
uniform float under = 1.3;          // how much lighter the underside of the leaves is
uniform float sheen = 1.10;          // in place of the sun through the leaves
uniform float edge = 1.0;            // how early a spray seen from its edge thins out; 0 for grass
uniform bool shrink = false;         // grass: sinks into the ground at the end of its ring

varying flat vec3 tint;
varying float thin;
varying vec3 lift;

void vertex() {
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	float d = distance(eye, root);
	vec2 fade = vec2(ring_from > 0.0 ? clamp((d - ring_from + band) / (band * 0.5), 0.0, 1.0) : 1.0, clamp((ring_to - d) / (shrink ? band : band * 0.5), 0.0, 1.0));
	// each spray (one UV2) has its own moment to come and go, so a change needs no dots; wood and bodies come first and go last
	float turn = COLOR.a < 0.75 ? 0.0 : 0.98 * fract(sin(dot(UV2 + fract(root.xz * 0.37), vec2(12.9898, 78.233))) * 4375.85);
	if (fade.x <= turn || (shrink ? fade.y <= 0.0 : fade.y <= turn)) {
		VERTEX = vec3(0.0, 0.0, 10.0);       // all corners on one point behind the camera: nothing is drawn
	} else {
		vec3 v = VERTEX;
		if (shrink) {
			v.y *= fade.y;
		}
		vec3 p = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
		// the whole plant leans and swings, the sprays flutter
		float up = max(p.y - root.y, 0.0);
		float slow = TIME * 0.9 + dot(root.xz, vec2(0.071, 0.053));
		float gust = 0.55 + 0.45 * sin(TIME * 0.31 + dot(root.xz, vec2(0.021, 0.017)));
		float lean = up * up / (bend_height * bend_height) * 0.16 * wind * gust;
		p.xz += vec2(0.8, 0.6) * lean * (1.0 + 0.6 * sin(slow)) + vec2(-0.6, 0.8) * lean * 0.5 * sin(slow * 1.37 + 1.0);
		float q = TIME * 3.1 + COLOR.b * 6.2832 + dot(p, vec3(0.9, 0.7, 1.1));
		p += vec3(sin(q), 0.6 * sin(q * 1.31 + 1.7), cos(q * 0.87)) * COLOR.g * 0.035 * wind * (0.5 + gust);
		VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	}
	// UV2 holds the way a spray really faces. Seen from its edge it would show as a streak: it thins out instead
	vec2 o = UV2 * 2.0 - 1.0;
	vec3 way = vec3(o, 1.0 - abs(o.x) - abs(o.y));
	way.xy -= sign(way.xy) * max(-way.z, 0.0);
	way = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * way);
	float face = -dot(way, normalize(VERTEX));
	float leaf = step(0.75, COLOR.a);
	thin = edge > 0.0 ? mix(1.0, smoothstep(0.14 * edge, 0.50 * edge, face), leaf) : 1.0;
	// the underside of a crown is lit from the ground and through the leaves: a little lighter, and warm at the golden hour
	float below = clamp(-(mat3(MODEL_MATRIX) * NORMAL).y / max(length(mat3(MODEL_MATRIX) * NORMAL), 0.001) + 0.35, 0.0, 1.0) * leaf;
	lift = mix(1.0, sheen, leaf) * (1.0 + below * under) * mix(vec3(1.0), vec3(1.32, 1.07, 0.78), dusk * leaf);
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * NORMAL);
	vec3 green = mix(vec3(0.84, 0.98, 0.80), vec3(1.17, 1.05, 0.86), INSTANCE_CUSTOM.x);
	tint = mix(green, vec3(1.9, 1.05, 0.45), INSTANCE_CUSTOM.z) * INSTANCE_CUSTOM.y;
}

void fragment() {
	vec4 t = texture(sheet, UV);
	ALPHA = t.a * thin;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 c = t.rgb * COLOR.r * mix(vec3(1.0), tint, min(COLOR.a * 1.7, 1.0)) * lift;
	ALBEDO = c * mix(1.0, 0.5, night);      // the lightening above is for the sun: in the light of a street lamp the leaves glowed
	ROUGHNESS = 0.85;
	SPECULAR = 0.12;
	if (!FRONT_FACING) {      // grass only
		NORMAL = -NORMAL;      // undo the engine's turn: a spray is lit by where it hangs, not by which side is seen
	}
}