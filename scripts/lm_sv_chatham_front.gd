class_name LmSvChathamFront
## Chatham waterfront and centre: the bus station's canopies and long shelter, the riverside flats, the Medway Street
## sheds and corner buildings, Military Road, and Mountbatten House over the west side of the Pentagon.
## Models: tools/models/lm_sv_chatham_front.py (pure Python, writes the .glb files and the tables below).
## Shapes and colours follow the written Street View survey (dates in the survey); unseen fronts are kept plain.
##
## Replaces LmChatham._bus_station(), LmChatham._mountbatten() and the orange "B&M Bargains Chatham" fascia.

## First point of each mapped footprint that a model here replaces. The two oval canopies, the small round shelter and
## the long shelter are already in LmChatham.SKIP.
const SKIP: Array[Vector2] = [
	Vector2(-479.6, 610.2),    # Pioneer Wharf
	Vector2(-526.5, 623.6),    # Sterlet Wharf
	Vector2(-498.1, 592.6),    # Ardent Wharf
	Vector2(-536.1, 595.7),    # Orion Wharf
	Vector2(-569.6, 596.0),    # Conway Wharf
	Vector2(-575.0, 592.5),    # variety store shed
	Vector2(-505.9, 695.1),    # furniture warehouse
	Vector2(-384.7, 708.2),    # Mountbatten House
	Vector2(-417.2, 668.3),    # pink corner, Military Road / Globe Lane
	Vector2(-408.9, 672.5),    # Military Road, west parade: eight houses
	Vector2(-411.6, 677.8),
	Vector2(-414.5, 683.7),
	Vector2(-419.2, 693.1),
	Vector2(-421.5, 697.9),
	Vector2(-424.2, 703.3),
	Vector2(-426.3, 707.3),
	Vector2(-428.2, 710.5),
	Vector2(-449.0, 730.4),    # stone corner, Military Road / High Street
	Vector2(-395.3, 698.3),    # Military Road, east side: cream shop
	Vector2(-401.3, 710.3),    # ... brown brick shop
	Vector2(-405.2, 717.6),    # ... post-war parade: three plots
	Vector2(-416.9, 751.3),
	Vector2(-407.3, 756.0),
	Vector2(-622.8, 676.9),    # corner Medway Street / High Street
	Vector2(-661.3, 701.4),    # arched building by the Sun Pier lane
	Vector2(-403.6, 505.3),    # The White House
	Vector2(-503.2, 527.9),    # Rats Bay Pumping Station
]

const K := "lm_sv_chatham_front_"
## Half-size copies of the game's own photos, imported with mipmaps: the originals have none, so brick courses broke up
## into wavy bands a street's width away.
const TEX := "res://assets/tex/lm_sv_chatham_front/%s_%s.jpg"

## Walls and roofs: key -> [photo texture, repeats per metre, average colour wanted].
const MATS := {
	"buff": ["stock_brick_gemini", 0.78, "#a88a73"],
	"brown": ["stock_brick_gemini", 0.78, "#7f6757"],
	"conway": ["stock_brick_gemini", 0.78, "#99705a"],
	"shed": ["stock_brick_gemini", 0.78, "#ae8a60"],
	"ware": ["stock_brick_gemini", 0.78, "#7b4f3c"],
	"warebuff": ["stock_brick_gemini", 0.78, "#a57c55"],
	"tower": ["Bricks051", 0.6, "#96483a"],
	"conc": ["Concrete048", 0.4, "#b9b6ae"],
	"sill": ["Concrete048", 0.4, "#b7b2a6"],
	"pink": ["Plaster001", 0.5, "#dca98f"],
	"cream": ["Plaster001", 0.5, "#dccfb4"],
	"creamr": ["Plaster001", 0.5, "#e6dcbb"],
	"white": ["Plaster001", 0.5, "#ececea"],
	"creambr": ["stock_brick_gemini", 0.78, "#cbbda4"],
	"dkred": ["Bricks051", 0.6, "#8c4a3a"],
	"orange": ["stock_brick_gemini", 0.78, "#a4694d"],
	"stone": ["Concrete048", 0.35, "#a89a84"],
	"stonew": ["Concrete048", 0.35, "#d6d2c8"],
	"yellow": ["stock_brick_gemini", 0.78, "#8d765a"],
	"red": ["Bricks051", 0.6, "#9c4a35"],
	"arch": ["Bricks097", 0.6, "#94604a"],
	"pebble": ["Plaster001", 0.4, "#77726a"],
	"frame": ["Concrete048", 0.4, "#a5a29a"],
	"low": ["Bricks051", 0.6, "#8f4a38"],
	"tile": ["clay_roof_tiles_02", 0.5, "#6b5f55"],
	"slate": ["roof_slates_02", 0.4, "#55565a"],
	"felt": ["Concrete048", 0.3, "#6d6e6c"],
	"palefelt": ["Concrete048", 0.3, "#848684"],
	"greybr": ["stock_brick_gemini", 0.78, "#6d5f54"],
	"brownroof": ["Concrete048", 0.3, "#69503d"],
	"soffit": ["weatherboard_gemini", 0.6, "#a9713f"],
}

## Average colour of each photo, taken in linear light.
const MEAN := {
	"stock_brick_gemini": "#af9b75",
	"Bricks097": "#89715b",
	"brick_bridge_gemini": "#5f463b",
	"Bricks051": "#a87263",
	"Concrete048": "#a29887",
	"Plaster001": "#d7d3d0",
	"large_sandstone_blocks_01": "#94876b",
	"clay_roof_tiles_02": "#97532d",
	"roof_slates_02": "#928878",
	"weatherboard_gemini": "#dcdcd8",
}

## Lettering: model -> [text, x, y, z, facing x, facing z, letter height, colour, widest]. Trade words, invented names,
## street and public building names only.
const SIGNS := {
	"store": [
		["ROPEWALK STORES", -602.851, 10.7, 626.353, -0.9433, 0.3319, 0.95, "#2a4fa0", 11],
		["ROPEWALK STORES", -577.448, 10.7, 641.951, 0.3275, 0.9449, 0.95, "#2a4fa0", 11],
	],
	"podium": [
		["SHOES", -362.156, 7.95, 638.584, -0.86, -0.5103, 0.42, "#f0eee6", 2.66],
		["BAKERY", -367.116, 7.95, 646.944, -0.86, -0.5103, 0.42, "#f0eee6", 2.66],
		["CARDS & GIFTS", -372.076, 7.95, 655.304, -0.86, -0.5103, 0.42, "#f0eee6", 2.66],
		["OPTICIAN", -380.554, 7.95, 669.61, -0.8509, -0.5254, 0.42, "#f0eee6", 2.68],
		["TRAVEL", -388.242, 7.95, 682.06, -0.8509, -0.5254, 0.42, "#f0eee6", 2.68],
		["PENTAGON", -377.561, 11.6, 658.752, -0.8496, -0.5274, 0.85, "#7e3426", 4.6],
	],
	"parade_w": [
		["FLORIST", -400.526, 8.15, 680.012, 0.8944, 0.4472, 0.34, "#f0eee6", 5.04],
		["NEWS", -406.077, 8.15, 691.064, 0.8909, 0.4542, 0.34, "#f0eee6", 4.72],
		["HAIR & BEAUTY", -410.829, 8.15, 700.267, 0.8829, 0.4696, 0.34, "#f0eee6", 4.32],
		["PHONES", -413.478, 8.15, 705.315, 0.8878, 0.4603, 0.34, "#f0eee6", 5.08],
		["TAILOR", -416.238, 8.15, 710.183, 0.8469, 0.5318, 0.34, "#f0eee6", 4.08],
	],
	"stone_corner": [
		["BANK CHAMBERS", -442.456, 8.75, 734.481, -0.5059, 0.8626, 0.5, "#f0eee6", 8],
		["HOMEWARES", -426.22, 8.75, 726.908, 0.8568, 0.5156, 0.5, "#f0eee6", 8],
	],
	"cream_shop": [
		["ESTATE AGENTS", -398.524, 7.75, 704.188, -0.8944, -0.4472, 0.34, "#f0eee6", 12.42],
	],
	"brown_shop": [
		["LETTINGS", -403.471, 7.95, 713.832, -0.882, -0.4712, 0.34, "#f0eee6", 7.28],
	],
	"parade_e": [
		["JEWELLER", -406.632, 8.65, 719.946, -0.8807, -0.4737, 0.4, "#f0eee6", 4.09],
		["CLOTHES", -409.232, 8.65, 724.779, -0.8807, -0.4737, 0.4, "#f0eee6", 4.09],
		["TOYS", -414.432, 8.65, 734.446, -0.8807, -0.4737, 0.4, "#f0eee6", 4.09],
		["SPORTS", -419.632, 8.65, 744.112, -0.8807, -0.4737, 0.4, "#f0eee6", 4.09],
		["JEWELLER", -414.566, 8.65, 752.61, -0.4397, 0.8981, 0.4, "#f0eee6", 3.94],
		["CLOTHES", -409.766, 8.65, 754.96, -0.4397, 0.8981, 0.4, "#f0eee6", 3.94],
		["TOYS", -401.673, 8.65, 759.281, -0.4837, 0.8752, 0.4, "#f0eee6", 2.94],
	],
}

## Collision outlines of the low things beside the road: [ground, top, outline ...]
const SOLID := [
	[3.71, 4.76, -536.76, 628.05, -533.78, 627.75, -533.64, 629.15, -536.62, 629.45],
	[3.55, 4.60, -493.17, 623.12, -491.99, 625.44, -493.23, 626.08, -494.41, 623.76],
	[3.66, 4.71, -470.53, 626.62, -467.59, 627.21, -467.87, 628.58, -470.81, 627.99],
	[4.14, 5.19, -444.98, 630.48, -442.01, 630.93, -442.22, 632.32, -445.19, 631.87],
	[3.60, 4.99, -517.01, 640.62, -490.01, 639.42, -489.99, 639.78, -516.99, 640.98],
	[3.60, 4.89, -482.97, 638.62, -463.97, 641.62, -464.03, 641.98, -483.03, 638.98],
	[3.91, 6.46, -449.48, 645.54, -437.98, 649.94, -438.02, 650.06, -449.52, 645.66],
]

const NEAR := 170.0          # past this (plus half the model's length) the plain far version is drawn
const FAR := 1800.0
## Models that keep the detailed version for longer (one draw call as well now): in their far versions other windows are lit after dark, and
## the far Mountbatten House has other coloured panels and plain window bands, which showed as a jump from Medway Street.
const NEAR_OF := {"mountbatten": 900.0, "pioneer": 900.0, "sterlet": 900.0, "ardent": 900.0, "orion": 900.0, "warehouse": 900.0, "podium": 900.0,
	"corner": 900.0, "parade_e": 900.0, "mansard": 900.0, "low_arched": 900.0, "white_house": 900.0}

## All opaque surfaces of a model are one surface (tools/models/lm_sv_chatham_front_merge.gd joins them at import), so that a model
## costs one draw call, not one per material. The kind of surface is in the alpha of the vertex colour: first the keys of MATS in their
## order, then paint and the lit ones; each branch does what the separate material of that kind does.
const PHOTOS := ["stock_brick_gemini", "Bricks051", "Bricks097", "Concrete048", "Plaster001", "clay_roof_tiles_02", "roof_slates_02", "weatherboard_gemini"]
const ALL := """shader_type spatial;
render_mode diffuse_burley;       // as StandardMaterial3D, which the walls and the paint were
global uniform float night;
uniform sampler2D pic0 : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pic1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pic2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pic3 : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pic4 : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pic5 : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pic6 : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pic7 : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D nrm0 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm1 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm2 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm3 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm4 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm5 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm6 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm7 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint[31];
uniform float per_m[31];
uniform int photo_of[31];
varying flat int kind;
varying vec3 wp;
varying vec3 wn;
varying vec3 weight;
varying vec3 at;
vec3 photo(int k, vec2 uv) {
	if (k == 0) return texture(pic0, uv).rgb;
	if (k == 1) return texture(pic1, uv).rgb;
	if (k == 2) return texture(pic2, uv).rgb;
	if (k == 3) return texture(pic3, uv).rgb;
	if (k == 4) return texture(pic4, uv).rgb;
	if (k == 5) return texture(pic5, uv).rgb;
	if (k == 6) return texture(pic6, uv).rgb;
	return texture(pic7, uv).rgb;
}
vec3 bump(int k, vec2 uv) {
	if (k == 0) return texture(nrm0, uv).rgb;
	if (k == 1) return texture(nrm1, uv).rgb;
	if (k == 2) return texture(nrm2, uv).rgb;
	if (k == 3) return texture(nrm3, uv).rgb;
	if (k == 4) return texture(nrm4, uv).rgb;
	if (k == 5) return texture(nrm5, uv).rgb;
	if (k == 6) return texture(nrm6, uv).rgb;
	return texture(nrm7, uv).rgb;
}
void vertex() {
	kind = int(COLOR.a * 42.5 + 0.5);
	if (kind == 31) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = MODEL_NORMAL_MATRIX * NORMAL;
	TANGENT = vec3(0.0, 0.0, -1.0) * abs(wn.x) + vec3(1.0, 0.0, 0.0) * abs(wn.y) + vec3(1.0, 0.0, 0.0) * abs(wn.z);
	TANGENT = inverse(MODEL_NORMAL_MATRIX) * normalize(TANGENT);
	BINORMAL = vec3(0.0, 1.0, 0.0) * abs(wn.x) + vec3(0.0, 0.0, -1.0) * abs(wn.y) + vec3(0.0, 1.0, 0.0) * abs(wn.z);
	BINORMAL = inverse(MODEL_NORMAL_MATRIX) * normalize(BINORMAL);
	weight = pow(abs(wn), vec3(14.0));
	weight /= dot(weight, vec3(1.0));
	at = wp * (kind < 31 ? per_m[kind] : 1.0) * vec3(1.0, -1.0, 1.0);
}
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
// position along the wall, for upright slats and ribs
float along() { vec2 n = normalize(wn.xz + vec2(1e-5)); return dot(wp.xz, vec2(-n.y, n.x)); }
void fragment() {
	NORMAL_MAP_DEPTH = 0.0;
	if (kind < 31) {                 // walls and roofs: the photo laid on from three sides
		int k = photo_of[kind];
		vec2 side = at.zy * vec2(-1.0, 1.0);
		ALBEDO = tint[kind] * (photo(k, at.xy) * weight.z + photo(k, at.xz) * weight.y + photo(k, side) * weight.x);
		NORMAL_MAP = bump(k, at.xy) * weight.z + bump(k, at.xz) * weight.y + bump(k, side) * weight.x;
		NORMAL_MAP_DEPTH = 0.4;
		ROUGHNESS = 0.95;
	} else if (kind == 31) {
		ALBEDO = COLOR.rgb;
		ROUGHNESS = 0.8;
	} else if (kind == 32) {         // shop
		ALBEDO = vec3(0.05, 0.058, 0.062) + lin(COLOR.rgb) * 0.12;
		ROUGHNESS = 0.12;
		EMISSION = lin(COLOR.rgb) * (0.03 + night * (0.2 + 0.3 * fract(sin(floor(along() / 1.4) * 91.7) * 437.5)));
	} else if (kind == 33) {         // gold
		float s = abs(fract(along() * 9.0) - 0.5) * 2.0;
		float w = clamp(fwidth(along()) * 9.0, 0.0, 1.0);
		float gap = mix(smoothstep(0.62, 0.72, s), 0.33, w);
		ALBEDO = mix(vec3(0.45, 0.32, 0.045), vec3(0.045, 0.034, 0.018), gap);
		METALLIC = 0.15;
		ROUGHNESS = 0.5;
	} else if (kind == 34) {         // rib
		float s = abs(fract(along() * 3.0) - 0.5) * 2.0;
		float w = clamp(fwidth(along()) * 3.0, 0.0, 1.0);
		ALBEDO = lin(COLOR.rgb) * mix(mix(1.0, 0.72, smoothstep(0.7, 0.9, s)), 0.94, w);
		ROUGHNESS = 0.55;
	} else if (kind == 35) {         // lamp
		ALBEDO = vec3(0.75);
		EMISSION = lin(COLOR.rgb) * 2.4 * night;
	} else if (kind == 36) {         // beacon
		ALBEDO = vec3(0.85, 0.36, 0.02);
		EMISSION = vec3(1.0, 0.42, 0.03) * (0.15 + 1.6 * night) * step(0.5, fract(TIME * 0.75));
	} else if (kind == 37) {         // glassblue
		ALBEDO = vec3(0.13, 0.175, 0.235);
		ROUGHNESS = 0.18;
		EMISSION = lin(COLOR.rgb) * 0.55 * night;
	} else if (kind == 38) {         // glass
		ALBEDO = vec3(0.055, 0.07, 0.088);
		ROUGHNESS = 0.1;
		EMISSION = lin(COLOR.rgb) * 0.55 * night;
	}
}
"""

static var _shaders := {}


static func _shader(key: String, code: String) -> void:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nglobal uniform float night;\nvarying vec3 wp;\nvarying vec3 wn;\nvoid vertex() {\n\twp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;\n\twn = MODEL_NORMAL_MATRIX * NORMAL;\n}\nvec3 lin(vec3 c) { return pow(c, vec3(2.2)); }\n// position along the wall, for upright slats and ribs\nfloat along() { vec2 n = normalize(wn.xz + vec2(1e-5)); return dot(wp.xz, vec2(-n.y, n.x)); }\nvoid fragment() {\n" + code + "}\n"
	var m := ShaderMaterial.new()
	m.shader = sh
	_shaders[key] = m


static func _materials() -> void:
	if _shaders.has("glass"):
		return
	for key: String in MATS:
		var want := Color(MATS[key][2]).srgb_to_linear()
		var mean := Color(MEAN[MATS[key][0]]).srgb_to_linear()
		var m := StandardMaterial3D.new()       # as Landmarks.pbr(), with photos that carry mipmaps
		m.albedo_color = Color(want.r / mean.r, want.g / mean.g, want.b / mean.b).linear_to_srgb()
		m.albedo_texture = Landmarks._tex(TEX % [MATS[key][0], "col"])
		m.normal_enabled = true
		m.normal_texture = Landmarks._tex(TEX % [MATS[key][0], "nrm"])
		m.normal_scale = 0.4
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_triplanar_sharpness = 14.0
		m.uv1_scale = Vector3.ONE * float(MATS[key][1])
		m.roughness = 0.95
		Landmarks._mats[K + key] = m
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.8
	Landmarks._mats[K + "paint"] = paint
	var clear := StandardMaterial3D.new()
	clear.albedo_color = Color(0.75, 0.85, 0.88, 0.22)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.cull_mode = BaseMaterial3D.CULL_DISABLED
	clear.roughness = 0.1
	Landmarks._mats[K + "clear"] = clear
	# the one material that stands for all the opaque ones
	var sh := Shader.new()
	sh.code = ALL
	var all := ShaderMaterial.new()
	all.shader = sh
	for i in PHOTOS.size():
		all.set_shader_parameter("pic%d" % i, Landmarks._tex(TEX % [PHOTOS[i], "col"]))
		all.set_shader_parameter("nrm%d" % i, Landmarks._tex(TEX % [PHOTOS[i], "nrm"]))
	var tint := PackedVector3Array()
	var per := PackedFloat32Array()
	var photo := PackedInt32Array()
	for key: String in MATS:
		var c := (Landmarks._mats[K + key] as StandardMaterial3D).albedo_color.srgb_to_linear()
		tint.append(Vector3(c.r, c.g, c.b))
		per.append(MATS[key][1])
		photo.append(PHOTOS.find(MATS[key][0]))
	all.set_shader_parameter("tint", tint)
	all.set_shader_parameter("per_m", per)
	all.set_shader_parameter("photo_of", photo)
	Landmarks._mats[K + "all"] = all
	# window glass: dark by day; the vertex colour is the light behind it after dark (black = nobody in)
	_shader("shop", "\tALBEDO = vec3(0.05, 0.058, 0.062) + lin(COLOR.rgb) * 0.12;\n\tROUGHNESS = 0.12;\n\tEMISSION = lin(COLOR.rgb) * (0.03 + night * (0.2 + 0.3 * fract(sin(floor(along() / 1.4) * 91.7) * 437.5)));\n")
	_shader("gold", "\tfloat s = abs(fract(along() * 9.0) - 0.5) * 2.0;\n\tfloat w = clamp(fwidth(along()) * 9.0, 0.0, 1.0);\n\tfloat gap = mix(smoothstep(0.62, 0.72, s), 0.33, w);\n\tALBEDO = mix(vec3(0.45, 0.32, 0.045), vec3(0.045, 0.034, 0.018), gap);\n\tMETALLIC = 0.15;\n\tROUGHNESS = 0.5;\n")
	_shader("rib", "\tfloat s = abs(fract(along() * 3.0) - 0.5) * 2.0;\n\tfloat w = clamp(fwidth(along()) * 3.0, 0.0, 1.0);\n\tALBEDO = lin(COLOR.rgb) * mix(mix(1.0, 0.72, smoothstep(0.7, 0.9, s)), 0.94, w);\n\tROUGHNESS = 0.55;\n")
	_shader("lamp", "\tALBEDO = vec3(0.75);\n\tEMISSION = lin(COLOR.rgb) * 2.4 * night;\n")
	_shader("beacon", "\tALBEDO = vec3(0.85, 0.36, 0.02);\n\tEMISSION = vec3(1.0, 0.42, 0.03) * (0.15 + 1.6 * night) * step(0.5, fract(TIME * 0.75));\n")
	_shader("glassblue", "\tALBEDO = vec3(0.13, 0.175, 0.235);\n\tROUGHNESS = 0.18;\n\tEMISSION = lin(COLOR.rgb) * 0.55 * night;\n")
	_shader("glass", "\tALBEDO = vec3(0.055, 0.07, 0.088);\n\tROUGHNESS = 0.1;\n\tEMISSION = lin(COLOR.rgb) * 0.55 * night;\n")


static func _mat(nm: String) -> Material:
	var short := nm.trim_prefix(K)
	return _shaders[short] if _shaders.has(short) else Landmarks._mats.get(nm, Landmarks._mats[K + "paint"])


## One model with its far version, its lettering and a collision wall round each outline in `solid` ([low, high, x, z ...]).
static func _model(nm: String, solid: Array) -> Node3D:
	var root := Node3D.new()
	root.name = K + nm
	var box := AABB()
	var swap := NEAR
	for far: bool in [false, true]:
		var path := "res://assets/models/%s%s%s.glb" % [K, nm, "_far" if far else ""]
		var known := ResourceLoader.has_cached(path)
		var ps: PackedScene = load(path)
		if ps == null:
			continue
		var cost := 0.0
		var inst := ps.instantiate()
		for src: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := MeshInstance3D.new()
			mi.name = "Far" if far else "Near"
			mi.mesh = src.mesh
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, _mat(mi.mesh.surface_get_material(s).resource_name))
				if not known:
					cost += Landmarks.PACE_SURFACE_US + Landmarks.PACE_VERTEX_US * (mi.mesh as ArrayMesh).surface_get_array_len(s)
			if not far:                          # both are switched by the distance to the middle of the same box
				box = mi.mesh.get_aabb().grow(0.5)
				swap = NEAR_OF.get(nm, NEAR) + maxf(box.size.x, box.size.z) * 0.5
			mi.custom_aabb = box
			mi.visibility_range_begin = swap if far else 0.0
			mi.visibility_range_end = FAR if far else swap
			root.add_child(mi)
		inst.free()
		Landmarks.pace(cost)
	for t: Array in SIGNS.get(nm, []):
		root.add_child(_label(t))
	_solid(root, solid)
	return root


static func _label(t: Array) -> Label3D:
	var l := Label3D.new()
	l.text = t[0]
	l.font_size = 64
	l.outline_size = 0
	l.modulate = Color(t[7])
	l.shaded = false        # as the shop signs next door, readable after dark
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.pixel_size = minf(float(t[6]) / 46.0, (float(t[8]) / (t[0].length() * 41.0)) if float(t[8]) > 0.0 else 1.0)
	l.position = Vector3(t[1], t[2], t[3])
	l.rotation.y = atan2(t[4], t[5])
	l.visibility_range_end = 120.0
	return l


static func _solid(root: Node3D, rings: Array) -> void:
	var faces := PackedVector3Array()
	for r: Array in rings:
		var n := (r.size() - 2) / 2
		for i in n:
			var a := Vector2(r[2 + i * 2], r[3 + i * 2])
			var b := Vector2(r[2 + (i + 1) % n * 2], r[3 + (i + 1) % n * 2])
			var a0 := Vector3(a.x, r[0], a.y)
			var b0 := Vector3(b.x, r[0], b.y)
			var a1 := Vector3(a.x, r[1], a.y)
			var b1 := Vector3(b.x, r[1], b.y)
			faces.append_array([a0, b0, b1, a0, b1, a1])
	if faces.is_empty():
		return
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	body.add_child(cs)
	root.add_child(body)


## Models to add for one map tile ("i_j"); empty for every tile but "-1_0". The bus station is not solid: buses, cars and
## people pass under and between its roofs, as before.
static func factories(key: String) -> Array:
	if key != "-1_0":
		return []
	_materials()
	return [
		func(): return _model("pioneer", [[2.6, 29.9, -479.6, 610.2, -468.0, 623.6, -463.8, 625.7, -440.5, 627.9, -437.7, 626.6, -437.1, 624.4, -437.1, 620.0, -437.4, 615.8, -438.2, 613.1, -441.5, 608.7, -479.2, 604.8, -480.0, 605.3, -480.5, 606.2, -480.6, 607.4]]),
		func(): return _model("sterlet", [[2.5, 26.4, -526.5, 623.6, -525.8, 624.5, -521.9, 628.4, -521.3, 628.8, -520.4, 628.9, -499.6, 627.2, -498.8, 627.0, -498.3, 626.7, -498.1, 626.3, -497.7, 625.6, -496.4, 620.3, -496.4, 619.1, -496.7, 617.5, -497.4, 616.0, -498.3, 614.8, -503.3, 609.6, -503.9, 609.3, -504.7, 609.1, -505.6, 609.1, -523.1, 609.7, -523.9, 610.0, -525.3, 611.6, -527.5, 616.5, -527.8, 617.7, -527.8, 619.1, -527.0, 622.6]]),
		func(): return _model("ardent", [[2.6, 26.9, -498.1, 592.6, -498.4, 594.3, -497.8, 597.0, -496.4, 598.1, -458.0, 594.3, -457.2, 593.7, -456.8, 592.4, -456.8, 590.5, -458.4, 587.0, -477.4, 574.2, -484.6, 575.0]]),
		func(): return _model("orion", [[2.6, 16.9, -539.17, 592.28, -532.65, 592.66, -511.25, 573.84, -510.87, 567.38, -518.03, 559.42, -524.55, 559.04, -545.95, 577.86, -546.33, 584.32]]),
		func(): return _model("conway", [[2.7, 26.2, -569.6, 596.0, -555.7, 631.8, -542.0, 626.6, -556.0, 590.8]]),
		func(): return _model("store", [[3.2, 11.9, -575.0, 592.5, -559.9, 635.7, -595.1, 647.9, -610.3, 604.7]]),
		func(): return _model("warehouse", [[3.4, 14.6, -505.9, 695.1, -505.2, 686.8, -505.1, 683.9, -505.2, 680.6, -505.4, 675.8, -505.9, 671.6, -506.7, 666.2, -490.7, 667.3, -489.1, 667.4, -486.0, 656.5, -473.9, 660.6, -473.0, 657.9, -463.8, 661.2, -464.0, 662.0, -458.2, 664.1, -457.3, 661.7, -452.6, 663.3, -453.4, 665.9, -449.3, 667.3, -445.5, 668.6, -461.3, 697.9, -467.0, 695.9, -471.9, 693.8, -476.9, 704.7, -479.1, 703.8, -486.1, 701.0, -492.7, 698.8, -498.5, 697.0]]),
		func(): return _model("mountbatten", [[2.7, 49.2, -384.7, 708.2, -381.8, 709.0, -379.5, 705.1, -382.0, 702.3, -347.7, 645.3, -344.8, 646.8, -338.4, 636.0, -356.6, 634.1, -359.7, 634.9, -360.4, 636.8, -372.8, 657.7, -375.2, 656.2, -377.4, 659.5, -378.8, 662.0, -376.2, 663.7, -381.3, 672.0, -396.7, 696.9, -395.3, 698.3]]),
		func(): return _model("podium", [[2.7, 17.3, -360.79, 636.57, -361.35, 636.24, -361.55, 636.58, -361.17, 637.22, -362.88, 640.11, -363.62, 640.07, -364.03, 640.76, -363.65, 641.40, -365.36, 644.29, -366.10, 644.25, -366.51, 644.94, -366.13, 645.58, -367.84, 648.47, -368.58, 648.43, -368.99, 649.12, -368.61, 649.76, -370.32, 652.65, -371.06, 652.61, -371.47, 653.30, -371.09, 653.94, -372.80, 656.83, -373.54, 656.79, -373.75, 657.14, -373.19, 657.47, -375.35, 655.58, -375.58, 655.96, -376.11, 655.64, -379.71, 661.44, -379.18, 661.76, -379.42, 662.15, -376.58, 663.46, -377.14, 663.12, -377.35, 663.46, -376.98, 664.10, -378.75, 666.98, -379.49, 666.93, -379.91, 667.61, -379.54, 668.25, -381.31, 671.13, -382.05, 671.08, -382.47, 671.76, -382.10, 672.40, -383.88, 675.28, -384.61, 675.23, -385.03, 675.91, -384.66, 676.55, -386.44, 679.43, -387.18, 679.38, -387.60, 680.06, -387.23, 680.70, -389.00, 683.58, -389.74, 683.53, -390.16, 684.21, -389.79, 684.85, -391.56, 687.73, -392.30, 687.68, -392.72, 688.36, -392.35, 689.00, -394.13, 691.88, -394.86, 691.83, -395.28, 692.51, -394.91, 693.15, -396.69, 696.03, -397.43, 695.98, -397.64, 696.32, -397.08, 696.66, -397.23, 697.01, -395.62, 698.62, -393.00, 696.00, -372.00, 663.00, -369.60, 657.50, -358.60, 639.00]]),
		func(): return _model("parade_w", [[3.3, 15.4, -408.9, 672.5, -411.6, 677.8, -402.1, 682.6, -399.4, 677.2],
			[3.3, 15.4, -411.6, 677.8, -414.5, 683.7, -405.0, 688.4, -402.1, 682.6],
			[3.3, 15.4, -414.5, 683.7, -417.0, 688.8, -407.6, 693.5, -405.0, 688.4],
			[3.3, 15.4, -419.2, 693.1, -417.0, 688.8, -407.6, 693.5, -409.8, 697.8],
			[3.3, 15.4, -421.5, 697.9, -419.2, 693.1, -409.8, 697.8, -412.3, 702.5],
			[3.3, 15.4, -424.2, 703.3, -421.5, 697.9, -412.3, 702.5, -415.1, 707.9],
			[3.3, 15.4, -426.3, 707.3, -424.2, 703.3, -415.1, 707.9, -417.8, 712.2],
			[3.3, 15.4, -428.2, 710.5, -426.3, 707.3, -417.8, 712.2, -419.6, 715.5]]),
		func(): return _model("corner", [[3.2, 15.6, -417.2, 668.3, -411.1, 656.2, -393.2, 665.0, -399.4, 677.2, -408.9, 672.5]]),
		func(): return _model("stone_corner", [[3.4, 16.6, -449.00, 730.40, -439.02, 736.25, -435.51, 732.43, -430.93, 734.33, -419.60, 715.50, -428.20, 710.50, -434.70, 706.60],
			[3.4, 8.3, -435.40, 737.40, -435.00, 737.40, -435.00, 737.80, -435.40, 737.80],
			[3.4, 8.3, -433.80, 737.20, -433.40, 737.20, -433.40, 737.60, -433.80, 737.60]]),
		func(): return _model("cream_shop", [[3.2, 11.6, -395.3, 698.3, -401.3, 710.3, -391.2, 715.7, -384.7, 708.2]]),
		func(): return _model("brown_shop", [[3.2, 11.3, -401.3, 710.3, -405.2, 717.6, -396.4, 722.2, -391.2, 715.7]]),
		func(): return _model("parade_e", [[3.4, 15.2, -405.2, 717.6, -420.8, 746.6, -418.1, 750.7, -416.9, 751.3, -410.7, 742.5, -396.4, 722.2],
			[3.4, 15.2, -416.9, 751.3, -407.3, 756.0, -400.8, 743.6, -396.3, 737.4, -378.9, 714.1, -384.7, 708.2, -391.2, 715.7, -396.4, 722.2, -410.7, 742.5],
			[3.2, 15.2, -407.3, 756.0, -399.7, 760.2, -393.8, 748.8, -389.5, 742.7, -370.9, 722.3, -378.9, 714.1, -396.3, 737.4, -400.8, 743.6]]),
		# ("mansard" and "low_arched", first points (-622.8, 676.9) and (-661.3, 701.4): lm_sv_banks2.gd draws both houses with their row)
		func(): return _model("white_house", [[4.3, 11.3, -403.6, 505.3, -400.9, 511.3, -400.4, 512.5, -399.9, 513.4, -397.7, 518.3, -389.5, 513.7, -385.4, 511.4, -385.7, 510.7, -382.2, 509.4, -384.9, 503.2, -386.8, 499.4, -389.9, 500.6, -390.3, 499.7]]),
		func(): return _model("pumping", [[2.4, 12.4, -503.2, 527.9, -518.0, 546.5, -515.4, 548.5, -510.8, 552.1, -508.3, 549.0, -496.6, 558.0, -487.3, 546.1, -498.3, 537.4, -494.8, 532.8]]),
		func(): return _model("bus_station", []),
		func(): return _model("bus_things", []),
		func(): return _model("street_things", SOLID),
	]
