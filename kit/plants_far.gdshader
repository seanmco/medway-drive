shader_type spatial;
// Far trees and bushes: one picture that turns to the camera (2 triangles). There are pictures from sixteen sides at three
// heights; the nearest are mixed. Their alpha is the distance to the outline, so the outline of the mixture creeps from one
// picture to the next as the camera goes past or rises: no dots, no leap, never two crowns at once. A second
// sheet says which way each leaf is lit from, so sun and shade fall as on the middle model, which the pictures were drawn from.
// All kinds share one mesh, so a whole block of mixed trees is one draw.
// Custom data of each plant: x hue, y brightness, z autumn, w number of the plant.
render_mode cull_disabled, skip_vertex_transform, shadows_disabled;

const int MANY = 21;
global uniform float dusk;
global uniform float night;
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D facing : filter_linear_mipmap, repeat_disable;
uniform vec4 cells[63];         // of each plant level, from 35 and from 70 degrees: place and size of the first of sixteen pictures
uniform vec2 sheet_size = vec2(4096.0, 4096.0);
uniform vec4 size[MANY];        // half width, half height, brightness, what the outline loses half way between two pictures
uniform float ring_from = 0.0;
uniform float ring_to = 1000.0;
uniform float band = 12.0;
uniform float shine : hint_range(0.0, 1.0) = 0.6;
uniform float under = 1.3;
uniform float shaded = 0.55;     // the crown's own shadow on the side away from the sun

varying flat vec3 tint;
varying flat float grow;         // how much the outline is drawn in or let out
varying flat vec4 cell_a;
varying flat vec4 cell_b;
varying flat vec4 pick;          // the two sides, how far towards the second, how far towards the second height
varying flat vec3 ax;
varying flat vec3 ay;
varying flat vec3 az;

void vertex() {
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 fade;
	int n = clamp(int(INSTANCE_CUSTOM.w + 0.5), 0, MANY - 1);
	float d = distance(eye, root);
	fade = vec2(ring_from > 0.0 ? clamp((d - ring_from + band) / (band * 0.5), 0.0, 1.0) : 1.0, clamp((ring_to - d) / (band * 4.0), 0.0, 1.0));
	float hw = size[n].x * length(MODEL_MATRIX[0].xyz);
	float hh = size[n].y * length(MODEL_MATRIX[1].xyz);
	vec3 mid = root + vec3(0.0, hh, 0.0);
	vec3 to = eye - mid;
	float far = max(length(to), 1.0);
	to /= far;
	to.y = max(to.y, 0.0);
	vec2 f = normalize(to.xz + vec2(0.0001, 0.0));
	float se = to.y;
	float ce = sqrt(max(1.0 - se * se, 0.0));
	to = vec3(f.x * ce, se, f.y * ce);
	vec3 right = vec3(f.y, 0.0, -f.x);
	vec3 up = vec3(-f.x * se, ce, -f.y * se);
	float e = clamp(degrees(asin(clamp(se, 0.0, 1.0))) / 35.0, 0.0, 1.999);
	int k = int(e);
	cell_a = cells[n * 3 + k];
	cell_b = cells[n * 3 + k + 1];
	vec2 own = vec2(dot(normalize(MODEL_MATRIX[0].xyz), vec3(f.x, 0.0, f.y)), dot(normalize(MODEL_MATRIX[2].xyz), vec3(f.x, 0.0, f.y)));
	float side = fract(atan(own.x, own.y) / 6.2831853 + 1.0) * 16.0;
	pick = vec4(mod(floor(side), 16.0), mod(floor(side) + 1.0, 16.0), (fract(side)), smoothstep(0.20, 0.80, fract(e)));
	// while it comes or goes the crown grows out of its middle or shrinks into it
	grow = size[n].w * 4.0 * (pick.z * (1.0 - pick.z) + pick.w * (1.0 - pick.w)) - 0.65 * (1.0 - min(fade.x, fade.y));
	vec2 q = VERTEX.xy * 2.0 - vec2(0.0, 1.0);       // -1 .. 1
	UV = vec2(q.x, -q.y) * 0.5 + 0.5;
	vec2 px = cell_a.zw * sheet_size;
	q *= px / (px - 6.0);          // three clear pixels round every picture
	// seen from above the picture is drawn a little nearer, in front of the crown's middle, and so much smaller
	float pull = hw * se;
	float s = (far - pull) / far;
	vec3 p = mid + to * pull + (right * q.x * hw + up * q.y * (hh * ce + hw * se)) * s;
	VERTEX = min(fade.x, fade.y) <= 0.0 ? vec3(0.0, 0.0, 10.0) : (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	ax = mat3(VIEW_MATRIX) * right;
	ay = mat3(VIEW_MATRIX) * up;
	az = mat3(VIEW_MATRIX) * to;
	NORMAL = az;
	vec3 green = mix(vec3(0.84, 0.98, 0.80), vec3(1.17, 1.05, 0.86), INSTANCE_CUSTOM.x);
	tint = mix(green, vec3(1.9, 1.05, 0.45), INSTANCE_CUSTOM.z) * INSTANCE_CUSTOM.y * size[n].z * (n < 18 ? 1.0 + 0.18 * dusk : 1.0 + 0.08 * dusk) * mix(vec3(1.0), vec3(1.32, 1.07, 0.78), dusk);
}

vec4 blend(vec4 a, vec4 b, float ink, float line) {
	return vec4(mix(a.rgb, b.rgb, ink), mix(a.a, b.a, line));
}

void fragment() {
	vec2 at = clamp(UV, 0.004, 0.996);
	vec2 gx = dFdx(UV) * cell_a.zw;
	vec2 gy = dFdy(UV) * cell_a.zw;
	vec2 one = cell_a.xy + (vec2(pick.x, 0.0) + at) * cell_a.zw;
	vec2 two = cell_a.xy + (vec2(pick.y, 0.0) + at) * cell_a.zw;
	float ink = smoothstep(0.2, 0.8, pick.z);       // the colours change quicker than the outline: less blur
	vec4 t = blend(textureGrad(sheet, one, gx, gy), textureGrad(sheet, two, gx, gy), ink, pick.z);
	vec3 o = mix(textureGrad(facing, one, gx, gy).xyz, textureGrad(facing, two, gx, gy).xyz, pick.z);
	if (pick.w > 0.0) {      // from the ground there is only the level picture
		one = cell_b.xy + (vec2(pick.x, 0.0) + at) * cell_b.zw;
		two = cell_b.xy + (vec2(pick.y, 0.0) + at) * cell_b.zw;
		t = mix(t, blend(textureGrad(sheet, one, gx, gy), textureGrad(sheet, two, gx, gy), ink, pick.z), pick.w);
		o = mix(o, mix(textureGrad(facing, one, gx, gy).xyz, textureGrad(facing, two, gx, gy).xyz, pick.z), pick.w);
	}
	ALPHA = clamp(t.a + grow, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	o = o * 2.0 - 1.0;
	NORMAL = normalize(ax * o.x + ay * o.y + az * o.z);
	float wy = dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = t.rgb * tint * (1.0 + clamp(0.35 - wy, 0.0, 1.0) * under) * mix(1.0, 0.5, night);      // as plants.gdshaderinc
	BACKLIGHT = ALBEDO * shine * mix(vec3(1.0), vec3(1.6, 1.25, 0.8), dusk);
	ROUGHNESS = 0.85;
	SPECULAR = 0.12;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float day = max(nl, 0.0) / PI;
	float own = mix(1.0 - shaded, 1.0, smoothstep(-0.35, 0.45, nl));
	DIFFUSE_LIGHT += (vec3(day) + (1.0 / PI - day) * BACKLIGHT) * LIGHT_COLOR * ATTENUATION * own;
}