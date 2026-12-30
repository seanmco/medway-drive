class_name LmSvChathamBrook
## The Brook and Dock Road, Chatham, from the Street View survey notes of December 2026 (looked at only): the range beside
## the former Town Hall, the corner of Whiffen's Avenue, Brook House, the Magistrates' Court on its retaining wall, the
## Jobcentre block, the leaning concrete frame of the Pentagon Centre and its ramp piers, the multi-storey car park, the
## retail shed and the Old Brook Pumping Station. The former Town Hall itself stays LmChatham's. Models: tools/models/lm_sv_chatham_brook.py, on the mapped
## outlines, one near and one far file a group. Lettering is real text here; shops have trade words.
##
## Joining: SKIP goes with LandmarkSets.skipped, `factories(key)` with LandmarkSets.factories, and three lines of
## LmChatham.factories come out (REPLACES).

## First points of the mapped outlines these models replace.
const SKIP: Array[Vector2] = [
	Vector2(-328.6, 477.4),    # Dock Road range, N of the Town Hall
	Vector2(-279.8, 580.5),    # corner of Whiffen's Avenue, and Brook House (both outlines start here)
	Vector2(-242.6, 563.8),    # rear wing on Whiffen's Avenue
	Vector2(-236.8, 637.3),    # Magistrates' Court
	Vector2(-204.9, 695.9),    # Jobcentre block
	Vector2(-176.6, 739.3),    # pale house
	Vector2(-128.4, 854.7),    # retail shed
	Vector2(-178.3, 868.8),    # Old Brook Pumping Station
	Vector2(-287.6, 654.5),    # Pentagon Centre, inner block W
	Vector2(-282.0, 698.7),    # Pentagon Centre, inner block E
	Vector2(-396.7, 696.9),    # Pentagon Centre, the whole mapped outline: pentagon_outer() builds the part that belongs to it
	Vector2(-296.0, 751.5), Vector2(-268.6, 743.0), Vector2(-248.6, 730.9),    # three small blocks set into them
	Vector2(-268.4, 725.0),    # small block inside block W: roof_box() keeps the part that stands on the roof
]
## Parts of LmChatham.factories("-1_0") that must go when this file is joined. The brick facing of the
## Pentagon Centre is taken over by pentagon_brickwork(), its plain walls and collision by pentagon_outer().
const REPLACES := ["_reclad(\"Pentagon Centre brickwork\", ...)", "_fascia(\"Halfords Chatham\", ...)",
	"_reclad(\"Old Brook Pumping Station brickwork\", ...)"]

const PRE := "lm_sv_chatham_brook_"
const NEAR_M := 190.0      # beyond this the far version stands in
const FAR_M := 1500.0

## Half-size copies of the game's own photos, imported with mipmaps (the originals have none, so brick courses shimmered).
## PHOTO below has repeats per metre and the lightest tint; the rest of each colour is in the mesh, so keys share materials.
const TEX := "res://assets/tex/lm_sv_chatham_brook/%s_%s.jpg"

## Fronts (x, z, x, z) with paving laid from the wall to the footway: the ground builder leaves grass before a landmark.
const APRONS := [
	[-303.8, 539.4, -292.8, 557.5, 2.0], [-303.5, 535.7, -303.8, 539.4, 1.0],                     # Town Hall forecourt
	[-326.5, 482.1, -312.3, 516.6, 0.8], [-285.4, 571.4, -279.8, 580.5, 2.2], [-279.8, 580.5, -272.0, 593.3, 2.2],
]

## The Pentagon Centre's mapped outline. Edges whose first point is in BARE have models of their own.
const PENTAGON: Array = [-396.7, 696.9, -381.3, 672.0, -376.2, 663.7, -378.8, 662.0, -375.2, 656.2, -372.8, 657.7, -360.4, 636.8, -338.4, 636.0, -319.8, 626.6, -281.3, 613.6, -257.9, 654.1, -237.8, 689.0, -232.8, 697.8, -226.0, 708.8, -210.5, 740.2, -216.0, 742.6, -209.8, 752.9, -193.7, 779.1, -178.4, 796.6, -147.9, 831.4, -158.7, 841.2, -171.6, 852.9, -190.7, 831.7, -205.9, 814.9, -215.9, 804.2, -233.8, 819.4, -239.8, 813.3, -263.7, 823.3, -257.7, 829.1, -277.2, 848.2, -295.5, 829.6, -296.4, 822.8, -293.1, 805.3, -303.9, 799.0, -313.2, 793.4, -320.0, 790.8, -325.4, 787.6, -322.2, 781.4, -328.8, 777.2, -323.2, 767.2, -320.6, 761.6, -322.2, 755.2, -335.0, 751.1, -347.6, 743.7, -366.9, 726.4, -378.9, 714.1, -384.7, 708.2, -395.3, 698.3]
## What the game's own builder leaves of that outline outside the service lanes: the ring round the inner blocks. Fixed here, because
## the builder also cuts out the ground the inner blocks stand on, and keeps or drops that ragged leftover by its shape alone: when
## the lanes' heights changed (December 2026) it was kept, as a pale five-storey block with shop fronts through the brick ones.
const MALL: Array = [-317.244, 625.549, -315.834, 626.489, -315.423, 627.974, -316.109, 628.229, -323.109, 630.829, -323.109, 630.829, -331.49, 633.942, -332.785, 633.239, -333.59, 634.722, -335.171, 635.309, -334.658, 636.69, -336.599, 640.265, -336.625, 640.251, -337.881, 642.627, -339.161, 644.985, -339.135, 644.999, -341.576, 649.617, -344.085, 654.173, -344.125, 654.151, -345.377, 656.519, -346.668, 658.862, -346.627, 658.885, -349.079, 663.524, -351.585, 668.139, -355.399, 675.165, -355.425, 675.151, -356.681, 677.527, -357.961, 679.885, -357.935, 679.899, -360.376, 684.517, -362.885, 689.073, -362.925, 689.051, -364.177, 691.419, -365.467, 693.763, -365.427, 693.785, -367.879, 698.423, -371.544, 705.174, -373.103, 707.037, -372.726, 707.353, -372.961, 707.785, -370.826, 708.944, -366.745, 712.36, -364.571, 714.224, -364.601, 714.26, -362.539, 715.966, -360.507, 717.707, -360.476, 717.671, -359.377, 718.58, -359.397, 718.604, -357.31, 720.29, -355.24, 722.001, -355.22, 721.977, -354.178, 722.82, -354.193, 722.839, -352.088, 724.507, -349.996, 726.197, -349.98, 726.178, -346.797, 728.7, -343.541, 731.393, -343.66, 731.564, -341.537, 733.05, -339.54, 734.701, -339.407, 734.541, -335.448, 737.312, -331.555, 740.056, -331.56, 740.064, -329.354, 741.608, -327.149, 743.163, -327.144, 743.155, -323.348, 745.812, -319.455, 748.556, -319.46, 748.564, -317.252, 750.109, -315.049, 751.663, -315.044, 751.655, -311.246, 754.313, -307.355, 757.056, -307.36, 757.064, -305.152, 758.609, -302.949, 760.163, -302.944, 760.155, -301.26, 761.333, -301.326, 761.436, -299.097, 762.848, -296.936, 764.36, -296.866, 764.26, -295.282, 765.264, -295.309, 765.308, -293.023, 766.695, -290.764, 768.126, -290.736, 768.082, -286.922, 770.395, -281.5, 773.83, -280.468, 775.594, -279.556, 775.06, -278.664, 775.626, -277.57, 773.899, -273.968, 771.794, -262.806, 765.268, -260.942, 764.178, -260.926, 764.204, -258.624, 762.823, -256.306, 761.468, -256.322, 761.442, -252.125, 758.923, -243.306, 753.768, -236.806, 749.968, -234.843, 748.82, -234.763, 748.941, -232.574, 747.494, -230.306, 746.168, -230.38, 746.043, -226.323, 743.36, -221.055, 739.932, -219.636, 740.332, -219.178, 738.71, -217.764, 737.79, -218.568, 736.555, -218.249, 735.423, -217.93, 735.471, -217.555, 732.97, -217.194, 731.69, -216.832, 730.958, -216.762, 730.954, -216.768, 730.83, -215.904, 729.08, -210.5, 740.2, -216, 742.6, -209.8, 752.9, -193.7, 779.1, -178.4, 796.6, -147.9, 831.4, -158.7, 841.2, -171.6, 852.9, -190.7, 831.7, -205.9, 814.9, -215.9, 804.2, -230.31, 816.436, -231.386, 815.315, -234.694, 818.491, -239.8, 813.3, -241, 812, -243.4, 808.5, -263.7, 823.3, -257.7, 829.1, -277.2, 848.2, -295.5, 829.6, -293.2, 825.1, -296.4, 822.8, -300.8, 819.7, -293.1, 805.3, -303.9, 799, -313.2, 793.4, -314.3, 794.3, -320, 790.8, -325.4, 787.6, -322.2, 781.4, -328.8, 777.2, -323.2, 767.2, -320.6, 761.6, -318.8, 758.3, -319.9, 757.5, -319.6, 757.1, -322.2, 755.2, -335, 751.1, -347.6, 743.7, -366.9, 726.4, -370.9, 722.3, -378.9, 714.1, -384.7, 708.2, -395.3, 698.3, -396.7, 696.9, -381.3, 672, -376.2, 663.7, -378.8, 662, -377.4, 659.5, -375.2, 656.2, -372.8, 657.7, -360.4, 636.8, -359.7, 634.9, -356.6, 634.1, -338.4, 636, -319.8, 626.6, -316.991, 625.169]
const MALL_TAGS := {"building": "retail", "shop": "mall", "_g": "35", "_hw": "121", "_hr": "194", "roof:shape": "flat", "building:colour": "#b6b5ae"}
## The small mapped block that stands up through the roof of inner block W: seen as a windowed box on the roof.
const ROOF_BOX: Array = [-268.4, 725.0, -265.1, 730.5, -259.3, 727.1, -262.5, 721.6]
const ROOF_BOX_TAGS := {"building": "yes", "_g": "39", "_hw": "183", "_hr": "198"}
const ROOF_BOX_FROM := 18.8      # just under that roof (18.9 m)
const MALL_SIGN := [-281.3, 613.6, -257.9, 654.1]      # the wall that carries the game's name board
const BARE_FROM := 9       # edge index: (-281.3, 613.6), the N end of the frame
const BARE_TO := 23        # last bare edge: (-205.9, 814.9) to (-215.9, 804.2)
## All surfaces of a model are one surface (tools/models/lm_sv_chatham_brook_merge.gd joins them at import), so that a group costs one
## draw call, not one per material. The kind of surface is in the alpha of the vertex colour; each branch does what the separate
## material of that kind did. The order is that of KINDS in the merge script.
const ALL := """render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;      // as StandardMaterial3D
global uniform float night;
uniform sampler2D col_0 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_0 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D col_1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_1 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D col_2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_2 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D col_3 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_3 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D col_4 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_4 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D col_5 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_5 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D col_6 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_6 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D col_7 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_7 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D col_8 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_8 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D col_9 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_9 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D col_10 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_10 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D col_11 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_11 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D col_12 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_12 : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint[13];
uniform float per_m[13];
uniform vec3 plain[2];
varying flat int kind;
varying flat int pic;
varying vec3 weight;
varying vec3 at;
vec3 photo(int k, vec2 uv) {
	if (k == 0) return texture(col_0, uv).rgb;
	if (k == 1) return texture(col_1, uv).rgb;
	if (k == 2) return texture(col_2, uv).rgb;
	if (k == 3) return texture(col_3, uv).rgb;
	if (k == 4) return texture(col_4, uv).rgb;
	if (k == 5) return texture(col_5, uv).rgb;
	if (k == 6) return texture(col_6, uv).rgb;
	if (k == 7) return texture(col_7, uv).rgb;
	if (k == 8) return texture(col_8, uv).rgb;
	if (k == 9) return texture(col_9, uv).rgb;
	if (k == 10) return texture(col_10, uv).rgb;
	if (k == 11) return texture(col_11, uv).rgb;
	return texture(col_12, uv).rgb;
}
vec3 bump(int k, vec2 uv) {
	if (k == 0) return texture(nrm_0, uv).rgb;
	if (k == 1) return texture(nrm_1, uv).rgb;
	if (k == 2) return texture(nrm_2, uv).rgb;
	if (k == 3) return texture(nrm_3, uv).rgb;
	if (k == 4) return texture(nrm_4, uv).rgb;
	if (k == 5) return texture(nrm_5, uv).rgb;
	if (k == 6) return texture(nrm_6, uv).rgb;
	if (k == 7) return texture(nrm_7, uv).rgb;
	if (k == 8) return texture(nrm_8, uv).rgb;
	if (k == 9) return texture(nrm_9, uv).rgb;
	if (k == 10) return texture(nrm_10, uv).rgb;
	if (k == 11) return texture(nrm_11, uv).rgb;
	return texture(nrm_12, uv).rgb;
}
void vertex() {
	kind = int(COLOR.a * 19.6153846 + 0.5);
	pic = kind == 17 ? 4 : (kind == 18 ? 7 : kind);
	if (kind < 14) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
	vec3 n = MODEL_NORMAL_MATRIX * NORMAL;
	TANGENT = vec3(0.0, 0.0, -1.0) * abs(n.x) + vec3(1.0, 0.0, 0.0) * abs(n.y) + vec3(1.0, 0.0, 0.0) * abs(n.z);
	TANGENT = inverse(MODEL_NORMAL_MATRIX) * normalize(TANGENT);
	BINORMAL = vec3(0.0, 1.0, 0.0) * abs(n.x) + vec3(0.0, 0.0, -1.0) * abs(n.y) + vec3(0.0, 1.0, 0.0) * abs(n.z);
	BINORMAL = inverse(MODEL_NORMAL_MATRIX) * normalize(BINORMAL);
	weight = pow(abs(n), vec3(14.0));
	weight /= dot(weight, vec3(1.0));
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * (pic < 13 ? per_m[pic] : 1.0) * vec3(1.0, -1.0, 1.0);
}
void fragment() {
	NORMAL_MAP_DEPTH = 0.0;
	if (pic < 13) {                  // the photo laid on from three sides, as Landmarks.pbr does
		vec2 side = at.zy * vec2(-1.0, 1.0);
		ALBEDO = (kind > 16 ? plain[kind - 17] : tint[pic] * COLOR.rgb) * (photo(pic, at.xy) * weight.z + photo(pic, at.xz) * weight.y + photo(pic, side) * weight.x);
		NORMAL_MAP = bump(pic, at.xy) * weight.z + bump(pic, at.xz) * weight.y + bump(pic, side) * weight.x;
		NORMAL_MAP_DEPTH = 0.5;
		ROUGHNESS = 1.0;
	} else if (kind == 13) {         // paint
		ALBEDO = COLOR.rgb;
		ROUGHNESS = 0.7;
	} else if (kind == 14) {         // window panes: dark by day; at night the rooms marked in the mesh colour are lit
		ALBEDO = vec3(0.03, 0.04, 0.055);
		METALLIC = 0.35;
		ROUGHNESS = 0.18;
		EMISSION = COLOR.rgb * vec3(1.0, 0.88, 0.7) * night * 0.3;
	} else if (kind == 15) {         // shop windows
		ALBEDO = COLOR.rgb * 0.35;
		ROUGHNESS = 0.25;
		EMISSION = COLOR.rgb * night * 0.35;
	} else {                         // lamps
		ALBEDO = vec3(0.8);
		EMISSION = vec3(1.0, 0.93, 0.78) * (0.15 + 1.8 * night);
	}
}
"""

static var _own := {}      # materials that are shaders, so they cannot live in the shared table of standard ones
static var _ready := false


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	if key != "-1_0":
		return []
	var out: Array = []
	for id: String in DATA:
		out.append(_group.bind(id))
	out.append(_aprons)
	out.append(pentagon_outer)
	out.append(roof_box)
	out.append(pentagon_brickwork)
	return out


## Town walkers have nothing solid: they would go through the feet under the Pentagon's front. The points of the pavement line there
## move to the lane side of the row, each into the middle of a gap between two feet, and nobody strays sideways between them.
static func walkers(key: String, res: Dictionary) -> void:
	var wg = res.get("walk")
	if key != "-1_0" or wg == null:
		return
	const A := Vector2(-237.8, 689.0)            # S end of the front on The Brook
	const D := Vector2(-0.49972, -0.86619)       # along it, northwards
	const O := Vector2(0.86619, -0.49972)        # out towards The Brook
	var pos: PackedVector3Array = wg.pos
	var fl: PackedByteArray = wg.adj_flag
	var weight: PackedFloat32Array = wg.weight
	var moved := {}
	for i in pos.size():
		var q := Vector2(pos[i].x, pos[i].z) - A
		if wg.kind[i] == 0 and q.dot(D) > 5.0 and q.dot(D) < 87.0 and q.dot(O) > 1.6 and q.dot(O) < 4.6:
			var p := A + D * (12.5 + 7.0 * roundf((q.dot(D) - 12.5) / 7.0)) + O * 1.95
			pos[i] = Vector3(p.x, pos[i].y, p.y)
			weight[i] = 0.0                          # nobody starts here, half a metre to the side: they walk in
			moved[i] = true
	for i in pos.size():
		for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
			if moved.has(i) or moved.has(wg.adj[k]):     # also the links that lead there: a walker takes a few steps to come in
				fl[k] |= 4 | 8                       # WalkGraph.F_OFF_NEG and F_OFF_POS
	wg.pos = pos
	wg.adj_flag = fl
	wg.weight = weight


static func _shader(key: String, code: String) -> void:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\n" + code
	var m := ShaderMaterial.new()
	m.shader = sh
	_own[PRE + key] = m


static func _materials() -> void:
	if _ready:
		return
	_ready = true
	for k: String in PHOTO:
		var m := StandardMaterial3D.new()              # as Landmarks.pbr()
		m.albedo_color = PHOTO[k][1]
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.albedo_texture = Landmarks._tex(TEX % [k, "col"])
		m.normal_enabled = true
		m.normal_texture = Landmarks._tex(TEX % [k, "nrm"])
		m.normal_scale = 0.5
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_triplanar_sharpness = 14.0
		m.uv1_scale = Vector3.ONE * float(PHOTO[k][0])
		m.roughness = 1.0
		Landmarks._mats[PRE + "ph_" + k] = m
	for q in [["facing", "Bricks051", "ch_brick_red"], ["band", "Concrete048", "ch_conc"]]:      # LmChatham's colours, no mesh colour
		var f: StandardMaterial3D = Landmarks._mats[PRE + "ph_" + q[1]].duplicate()
		f.vertex_color_use_as_albedo = false
		f.albedo_color = LmChatham._m(q[2]).albedo_color
		Landmarks._mats[PRE + q[0]] = f
	var p := StandardMaterial3D.new()                 # every flat paint colour, one material: the colour is in the mesh
	p.vertex_color_use_as_albedo = true
	p.vertex_color_is_srgb = true
	p.roughness = 0.7
	Landmarks._mats[PRE + "paint"] = p
	# window panes: dark by day; at night the rooms marked in the mesh colour are lit
	_shader("glass", "global uniform float night;\nvoid fragment() {\n\tALBEDO = vec3(0.03, 0.04, 0.055);\n\tMETALLIC = 0.35;\n\tROUGHNESS = 0.18;\n\tEMISSION = COLOR.rgb * vec3(1.0, 0.88, 0.7) * night * 0.3;\n}\n")
	_shader("shop", "global uniform float night;\nvoid fragment() {\n\tALBEDO = COLOR.rgb * 0.35;\n\tROUGHNESS = 0.25;\n\tEMISSION = COLOR.rgb * night * 0.35;\n}\n")
	_shader("lamp", "global uniform float night;\nvoid fragment() {\n\tALBEDO = vec3(0.8);\n\tEMISSION = vec3(1.0, 0.93, 0.78) * (0.15 + 1.8 * night);\n}\n")
	_shader("all", ALL)                               # the one material that stands for all of these
	var all: ShaderMaterial = _own[PRE + "all"]
	var tint := PackedVector3Array()
	var per := PackedFloat32Array()
	for k: String in PHOTO:
		var one: StandardMaterial3D = Landmarks._mats[PRE + "ph_" + k]
		all.set_shader_parameter("col_%d" % per.size(), one.albedo_texture)
		all.set_shader_parameter("nrm_%d" % per.size(), one.normal_texture)
		tint.append(_linear(one.albedo_color))
		per.append(PHOTO[k][0])
	all.set_shader_parameter("tint", tint)
	all.set_shader_parameter("per_m", per)
	all.set_shader_parameter("plain", PackedVector3Array([_linear(Landmarks._mats[PRE + "facing"].albedo_color), _linear(Landmarks._mats[PRE + "band"].albedo_color)]))


static func _linear(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)


static func _group(id: String) -> Node3D:
	_materials()
	var d: Dictionary = DATA[id]
	var root := Node3D.new()
	root.name = "SvBrook_" + id
	var o: Vector2 = d.origin
	var pair: Array[MeshInstance3D] = []
	var near_m := 900.0 if id == "jobcentre" else NEAR_M      # its far version has other lit windows and no window posts: a jump at 190 m
	for far in [false, true]:
		var n := LmChatham._blender("%s%s%s.glb" % [PRE, id, "_far" if far else ""], "far" if far else "near", o.x, 0.0, o.y, [], 0.0)
		root.add_child(n)
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var src := mi.mesh.surface_get_material(s)
				if src != null and _own.has(src.resource_name):
					mi.set_surface_override_material(s, _own[src.resource_name])
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if far:
				root.add_child(_shadow(mi, o))
			pair.append(mi)
			mi.visibility_range_begin = near_m if far else 0.0
			mi.visibility_range_end = FAR_M if far else near_m
			mi.visibility_range_begin_margin = 0.0
			mi.visibility_range_end_margin = 0.0
	# one common box, so that both versions measure the same distance and change places at the same moment
	var box := pair[0].mesh.get_aabb().merge(pair[1].mesh.get_aabb())
	for mi in pair:
		mi.custom_aabb = box
	for s: Array in d.signs:
		root.add_child(_lettering(s))
	var faces := PackedVector3Array()
	for r: Array in d.solid:
		var n := (r.size() - 3) / 2
		for i in n:
			var j := (i + 1) % n
			var a0 := Vector3(r[3 + i * 2], r[1], r[4 + i * 2])
			var b0 := Vector3(r[3 + j * 2], r[1], r[4 + j * 2])
			var up := Vector3(0.0, float(r[2]) - float(r[1]), 0.0)
			faces.append_array([a0, b0, b0 + up, a0, b0 + up, a0 + up])
	for i in range(0, d.floor.size(), 3):
		faces.append(Vector3(d.floor[i], d.floor[i + 1], d.floor[i + 2]))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	body.add_child(cs)
	root.add_child(body)
	return root


## One plain mesh a group, made from the far model, throws the shadow for both versions: one draw a shadow pass, not one a material.
static func _shadow(far: MeshInstance3D, o: Vector2) -> MeshInstance3D:
	var vs := PackedVector3Array()
	var ix := PackedInt32Array()
	for s in far.mesh.get_surface_count():
		var a := far.mesh.surface_get_arrays(s)
		var n := vs.size()
		vs.append_array(a[Mesh.ARRAY_VERTEX])
		for i: int in a[Mesh.ARRAY_INDEX]:
			ix.append(n + i)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_INDEX] = ix
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := StandardMaterial3D.new()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	me.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.name = "Shadow"
	mi.mesh = me
	mi.position = Vector3(o.x, 0.0, o.y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mi.visibility_range_end = FAR_M
	return mi


static func _aprons() -> Node3D:
	var k := Landmarks.Kit.new()
	for a: Array in APRONS:
		# the street lies on the right-hand side going from the first point to the second
		var p := Vector2(a[0], a[1])
		var q := Vector2(a[2], a[3])
		var d := (q - p).normalized()
		var side := Vector2(-d.y, d.x)
		var out := side * float(a[4])
		p -= side * 0.1
		q -= side * 0.1
		LmChatham._drape(k, [p.x, p.y, q.x, q.y, q.x + out.x, q.y + out.y, p.x + out.x, p.y + out.y], 0.07, "ch_paving", 0.8)
	return Landmarks._batch(k, "Brook paving")


## The brick facing LmChatham._reclad gave the whole Pentagon Centre, without the edges that now have models.
static func pentagon_brickwork() -> Node3D:
	_materials()
	var k := LmChatham._kit(0, 0, 1, 0, 0)
	var ring := PackedVector2Array()
	for i in range(0, PENTAGON.size(), 2):
		ring.append(Vector2(PENTAGON[i], PENTAGON[i + 1]))
	for i in ring.size():
		if i >= BARE_FROM and i <= BARE_TO:
			continue
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var d := b - a
		if d.length() < 1.5:
			continue
		d = d.normalized()
		var sgn := -1.0 if Geometry2D.is_point_in_polygon((a + b) * 0.5 + Vector2(d.y, -d.x) * 0.4, ring) else 1.0
		LmChatham._seg(k, a - d * 0.15, b + d * 0.15, sgn * 0.14, 7.9, 9.3, 0.26, PRE + "facing")
		for bd in [[7.4, 0.6], [12.3, 0.4], [16.9, 0.55]]:
			LmChatham._seg(k, a - d * 0.25, b + d * 0.25, sgn * 0.22, bd[0], bd[1], 0.3, PRE + "band")
	return _one_surface(Landmarks._batch(k, "Pentagon Centre brickwork"))


## Brick facing and concrete bands as one mesh with the material that stands for all: one draw, not two.
static func _one_surface(root: Node3D) -> Node3D:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var first: MeshInstance3D = null
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi.material_override if mi.material_override != null else mi.get_active_material(0)
		var kind := [Landmarks._mats[PRE + "facing"], Landmarks._mats[PRE + "band"]].find(m)
		if kind < 0:
			continue
		var a := mi.mesh.surface_get_arrays(0)
		vs.append_array(a[Mesh.ARRAY_VERTEX])
		ns.append_array(a[Mesh.ARRAY_NORMAL])
		var c := PackedColorArray()
		c.resize(vs.size() - cs.size())
		c.fill(Color8(255, 255, 255, (17 + kind) * 13))
		cs.append_array(c)
		if first == null:
			first = mi
		else:
			mi.free()
	if first == null:
		return root
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	first.mesh = me
	first.material_override = _own[PRE + "all"]
	return root


## The outer ring of the Pentagon Centre as the game's own builder makes it: same walls, roof, collision and name board.
static func pentagon_outer() -> Node3D:
	var root := _game_block("Pentagon Centre outer ring", MALL, MALL_TAGS)
	root.add_child(_mall_board())
	return root


static func roof_box() -> Node3D:
	return _game_block("Pentagon Centre roof box", ROOF_BOX, ROOF_BOX_TAGS, ROOF_BOX_FROM)


## One building made by the game's own builder, with collision; walls start at `from` where that is above their foot.
static func _game_block(nm: String, pts: Array, tags: Dictionary, from := -INF) -> Node3D:
	var ring := PackedVector2Array()
	for i in range(0, pts.size(), 2):
		ring.append(Vector2(pts[i], pts[i + 1]))
	ring.append(ring[0])
	var walls := TileBuilder.Solid.new()
	var roofs := TileBuilder.Solid.new()
	TileBuilder._building(ring, tags, walls, roofs, {}, TileBuilder.Solid.new(), {}, PackedFloat32Array())
	var lo := INF
	var hi := -INF
	var v_hi := 0.0
	for i in walls.v.size():
		lo = minf(lo, walls.v[i].y)
		hi = maxf(hi, walls.v[i].y)
		v_hi = maxf(v_hi, walls.uv[i].y)
	if from > lo:
		for i in walls.v.size():
			if walls.v[i].y < from:
				walls.v[i].y = from
				walls.uv[i].y = v_hi * (from - lo) / (hi - lo)      # the windows stay where they were
	var root := Node3D.new()
	root.name = nm
	for q in [[walls, "walls"], [roofs, "tiles"]]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % q[1])
		var mi := MeshInstance3D.new()
		mi.mesh = TileBuilder.array_mesh(q[0].v, q[0].n, q[0].c, q[0].uv if q[1] == "walls" else PackedVector2Array(), m)
		root.add_child(mi)
	var faces: PackedVector3Array = walls.v.duplicate()
	faces.append_array(roofs.v)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	body.add_child(cs)
	root.add_child(body)
	return root


## The board the game puts on the mall's wall (TileBuilder._signs and main.gd _shop_sign), in the same place and size.
static func _mall_board() -> Node3D:
	var a := Vector2(MALL_SIGN[0], MALL_SIGN[1])
	var b := Vector2(MALL_SIGN[2], MALL_SIGN[3])
	var m := (a + b) * 0.5
	var d := (b - a).normalized()
	var n := Vector2(d.y, -d.x)            # towards The Brook
	var ground := float(MALL_TAGS["_g"]) * 0.1
	var y := clampf(Terrain.height(m.x, m.y), ground - 0.15, ground + 1.35) + 2.82
	var text := "The Pentagon Shopping Centre"
	var root := Node3D.new()
	root.transform = Transform3D(Basis.looking_at(-Vector3(n.x, 0.0, n.y), Vector3.UP), Vector3(m.x + n.x * 0.19, y, m.y + n.y * 0.19))
	var w := clampf(text.length() * 0.42 + 0.8, 2.0, 12.0)
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, 0.75, 0.12)
	board.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#2b2b2e")
	mat.roughness = 0.5
	board.material_override = mat
	board.visibility_range_end = 260.0
	root.add_child(board)
	var l := Label3D.new()
	l.text = text
	l.font_size = 72
	l.outline_size = 0
	l.modulate = Color(1.0, 0.97, 0.9)
	l.position = Vector3(0.0, 0.0, 0.07)
	l.width = w / 0.0075
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.pixel_size = 0.0075 * minf(1.0, (w - 0.3) / (text.length() * 72 * 0.55 * 0.0075))
	l.double_sided = false
	l.visibility_range_end = 160.0
	root.add_child(l)
	return root


## One line of lettering: [text, x, y, z, facing x, facing z, letter height (m), colour, widest it may be (m)].
static func _lettering(s: Array) -> Label3D:
	var l := Label3D.new()
	l.text = s[0]
	l.font_size = 48
	l.outline_size = 0
	l.pixel_size = float(s[6]) / 34.5                       # capitals are about 34 px high at this size
	if float(s[8]) > 0.0:
		l.pixel_size = minf(l.pixel_size, float(s[8]) / (float(String(s[0]).length()) * 32.0))
	l.modulate = Color(s[7])
	l.shaded = true
	l.double_sided = false
	l.visibility_range_end = 160.0
	l.transform = Transform3D(Basis.looking_at(-Vector3(s[4], 0.0, s[5]), Vector3.UP), Vector3(s[1], s[2] + float(s[6]) * 0.5, s[3]))
	return l


# Written by tools/models/lm_sv_chatham_brook.py: do not edit below this line.
const PHOTO := {
	"castle_wall_slates": [0.5, Color(1.5, 1.6131, 1.8897)],
	"large_sandstone_blocks_01": [0.75, Color(1.2568, 1.3045, 1.4327)],
	"yellow_brick": [0.6, Color(1.0182, 1.0055, 0.9089)],
	"Bricks097": [0.6, Color(1.1184, 0.8373, 0.8393)],
	"Bricks051": [0.6, Color(1.0, 0.8058, 0.629)],
	"clay_roof_tiles_02": [0.5, Color(0.6845, 0.8875, 1.2616)],
	"Plaster001": [0.5, Color(1.0523, 1.0391, 1.0)],
	"Concrete048": [0.4, Color(1.1806, 1.2368, 1.3222)],
	"CorrugatedSteel005": [0.5, Color(0.5931, 0.6468, 0.6155)],
	"slate_gemini": [0.45, Color(0.9747, 0.9684, 0.9706)],
	"cladding_gemini": [0.35, Color(1.1243, 1.1257, 1.088)],
	"stock_brick_gemini": [0.8, Color(1.0877, 1.0789, 1.0065)],
	"grass_bank_gemini": [0.8, Color(0.6526, 0.8561, 0.8026)],
}
const DATA := {
	"dockroad": {"origin": Vector2(-313, 492),
		"solid": [
			["Dock Road range", 5.0, 15.0, -328.6, 477.4, -326.5, 482.1, -325.8, 482.0, -320.6, 494.6, -303.1, 489.9, -297.8, 487.7, -300.0, 475.3, -302.6, 467.5],
			["Low brick block", 5.0, 10.6, -320.6, 494.6, -321.2, 494.8, -319.0, 499.9, -318.5, 499.8, -312.3, 516.6, -304.9, 516.8, -302.1, 515.5, -298.4, 508.7, -304.9, 495.4, -304.3, 495.1, -304.9, 493.6, -302.1, 492.2, -303.1, 489.9]],
		"signs": [
			["DOCK ROAD", -321.511, 6.9, 492.812, -0.9244, 0.3815, 0.2, "#20242a", 1.7]], "floor": []},
	"corner": {"origin": Vector2(-268, 566),
		"solid": [
			["Whiffens Avenue corner", 3.8, 13.6, -279.8, 580.5, -285.4, 571.4, -285.1, 570.2, -284.8, 568.5, -270.2, 559.6, -263.6, 570.3],
			["Rear wing W", 4.4, 10.6, -262.7, 569.7, -269.5, 559.0, -258.7, 552.2, -251.9, 562.9, -256.4, 565.8],
			["Rear wing E", 4.4, 12.7, -258.7, 552.2, -255.0, 549.9, -251.7, 549.7, -242.6, 563.8, -248.9, 567.7, -251.9, 562.9]],
		"signs": [], "floor": []},
	"brookhouse": {"origin": Vector2(-264, 580),
		"solid": [
			["Brook House", 3.6, 15.5, -279.8, 580.5, -272.0, 593.3, -260.1, 586.2, -259.2, 585.6, -253.4, 582.1, -248.3, 579.0, -256.4, 565.8, -262.7, 569.7, -263.6, 570.3, -263.4, 570.6],
			["Stair block", 3.4, 14.4, -271.32, 593.06, -268.7, 597.38, -261.61, 593.06, -264.24, 588.74],
			["Three-storey block", 3.4, 12.6, -268.27, 597.12, -261.3, 608.56, -253.35, 603.72, -260.33, 592.28],
			["Planter", 3.4, 5.6, -261.31, 608.92, -258.87, 612.93, -256.13, 611.27, -258.58, 607.25]],
		"signs": [
			["BROOK HOUSE", -273.654, 6.96, 590.97, -0.8539, 0.5204, 0.26, "#e9e8e2", 2.6]], "floor": []},
	"court": {"origin": Vector2(-212, 650),
		"solid": [
			["Magistrates Court", 5.5, 17.0, -236.8, 637.3, -212.7, 677.9, -183.5, 660.7, -207.6, 620.2],
			["Retaining wall", 2.5, 7.7, -243.6, 642.5, -221.65, 679.47, -221.99, 679.68, -243.94, 642.7]],
		"signs": [
			["MEDWAY MAGISTRATES' COURT", -224.802, 8.6, 657.631, -0.8599, 0.5104, 0.42, "#e4e1d8", 6.6]], "floor": []},
	"jobcentre": {"origin": Vector2(-184, 713),
		"solid": [
			["Jobcentre", 3.5, 17.2, -204.9, 695.9, -191.3, 687.7, -181.8, 703.2, -168.8, 695.3, -162.2, 706.0, -177.0, 714.9, -167.5, 730.2, -179.4, 737.4],
			["Pale house", 3.5, 10.4, -176.6, 739.3, -170.3, 735.3, -165.4, 743.1, -171.7, 747.0]],
		"signs": [
			["JOBCENTRE", -202.56, 7.72, 700.587, -0.852, 0.5235, 0.32, "#f3f3ee", 2.6]], "floor": []},
	"yard": {"origin": Vector2(-168, 768),
		"solid": [
			["Garden wall", 3.0, 5.833181999999999, -187.45, 736.71, -182.65, 744.51, -182.39, 744.35, -187.19, 736.55],
			["Garden wall", 3.0, 6.019970000000004, -182.65, 744.51, -179.25, 750.01, -178.99, 749.85, -182.39, 744.35],
			["White rubble wall", 3.0, 5.871400000000003, -166.48, 763.75, -159.04, 771.9, -158.71, 771.6, -166.15, 763.45],
			["White rubble wall", 3.0, 5.6237984, -159.04, 771.9, -153.96, 778.18, -153.61, 777.9, -158.69, 771.62],
			["White rubble wall", 3.0, 5.746643599999997, -153.96, 778.18, -146.93, 787.13, -146.58, 786.85, -153.61, 777.9],
			["White rubble wall", 3.0, 5.832978399999998, -146.93, 787.13, -142.29, 793.58, -141.92, 793.32, -146.56, 786.87],
			["Blue yard wall", 3.0, 5.552137600000002, -121.24, 825.78, -114.45, 834.77, -114.25, 834.62, -121.04, 825.63],
			["Blue yard wall", 3.0, 5.552137600000002, -114.45, 834.77, -108.06, 843.06, -107.86, 842.91, -114.25, 834.62],
			["Blue yard wall", 3.0, 5.552137600000002, -108.06, 843.06, -101.66, 851.25, -101.46, 851.1, -107.86, 842.91]],
		"signs": [], "floor": []},
	"frame": {"origin": Vector2(-250, 670),
		"solid": [
			["Frame foot 0", 0.0, 7.4, -239.39, 681.26, -240.89, 678.66, -240.32, 678.33, -238.82, 680.93],
			["Frame foot 1", 0.0, 7.4, -242.59, 675.71, -244.09, 673.11, -243.52, 672.78, -242.02, 675.38],
			["Frame foot 2", 0.0, 7.4, -246.35, 669.45, -247.85, 666.85, -247.28, 666.52, -245.78, 669.12],
			["Frame foot 3", 0.0, 7.4, -250.11, 663.18, -251.61, 660.58, -251.04, 660.25, -249.54, 662.85],
			["Frame foot 4", 0.0, 7.4, -253.61, 657.11, -255.11, 654.52, -254.54, 654.19, -253.04, 656.78],
			["Frame foot 5", 0.0, 7.4, -257.11, 651.05, -258.61, 648.45, -258.04, 648.12, -256.54, 650.72],
			["Frame foot 6", 0.0, 7.4, -260.61, 644.98, -262.11, 642.38, -261.54, 642.05, -260.04, 644.65],
			["Frame foot 7", 0.0, 7.4, -264.11, 638.91, -265.61, 636.31, -265.04, 635.98, -263.54, 638.58],
			["Frame foot 8", 0.0, 7.4, -267.46, 633.1, -268.96, 630.51, -268.39, 630.18, -266.89, 632.77],
			["Frame foot 9", 0.0, 7.4, -270.81, 627.3, -272.31, 624.7, -271.74, 624.37, -270.24, 626.97],
			["Frame foot 10", 0.0, 7.4, -274.41, 621.06, -275.91, 618.46, -275.34, 618.13, -273.84, 620.73],
			["Inner deck", 3.0, 7.5, -230.14, 728.62, -235.08, 718.46, -234.9, 718.37, -229.96, 728.53],
			["Ramp pier", 1.0, 12.8, -225.63, 706.49, -231.42, 696.78, -229.79, 695.81, -224.0, 705.51]],
		"signs": [], "floor": []},
	"carpark": {"origin": Vector2(-180, 795),
		"solid": [
			["Car park front", 3.2, 18.1, -210.5, 740.2, -215.31, 730.31, -214.77, 730.04, -209.96, 739.94],
			["Car park front", 3.2, 18.1, -216.0, 742.6, -210.5, 740.2, -210.0, 741.35, -215.5, 743.75],
			["Car park front", 3.2, 18.1, -209.8, 752.9, -216.0, 742.6, -214.93, 741.96, -208.73, 752.26],
			["Car park front", 3.2, 18.1, -193.7, 779.1, -209.8, 752.9, -208.74, 752.25, -192.64, 778.45],
			["Car park front", 3.2, 18.1, -178.4, 796.6, -193.7, 779.1, -192.76, 778.28, -177.46, 795.78],
			["Car park front", 3.2, 19.55, -151.33, 827.49, -178.4, 796.6, -177.46, 795.78, -150.39, 826.67],
			["Car park front", 3.2, 19.55, -158.7, 841.2, -151.6, 834.76, -150.76, 835.69, -157.86, 842.13],
			["Car park front", 3.2, 19.55, -171.6, 852.9, -158.7, 841.2, -157.86, 842.13, -170.76, 853.83],
			["Car park front", 3.2, 19.55, -190.7, 831.7, -171.6, 852.9, -172.05, 853.3, -191.15, 832.1],
			["Car park front", 3.2, 19.55, -205.9, 814.9, -190.7, 831.7, -191.14, 832.1, -206.34, 815.3],
			["Car park front", 3.2, 19.55, -215.9, 804.2, -205.9, 814.9, -206.34, 815.31, -216.34, 804.61],
			["Slip road wall", 3.0, 4.917114537190514, -174.95, 792.04, -178.58, 787.88, -178.36, 787.69, -174.72, 791.84],
			["Slip road wall", 3.0, 5.2404389734860075, -178.58, 787.88, -182.2, 783.75, -181.97, 783.55, -178.36, 787.69],
			["Slip road wall", 3.0, 5.563763409781502, -182.2, 783.75, -185.75, 779.68, -185.52, 779.49, -181.97, 783.55],
			["Slip road wall", 3.0, 5.887087846076995, -185.75, 779.68, -189.17, 775.77, -188.93, 775.59, -185.52, 779.49],
			["Slip road wall", 3.0, 6.225670276861597, -189.17, 775.77, -192.06, 771.08, -191.81, 770.91, -188.93, 775.59],
			["Slip road wall", 3.0, 6.564252707646197, -192.06, 771.08, -195.01, 766.27, -194.76, 766.11, -191.81, 770.91],
			["Slip road wall", 3.0, 6.902835138430799, -195.01, 766.27, -198.02, 761.38, -197.76, 761.22, -194.76, 766.11],
			["Slip road wall", 3.0, 7.2414175692153995, -198.02, 761.38, -201.04, 756.47, -200.78, 756.31, -197.76, 761.22],
			["Slip road wall", 3.0, 7.58, -201.04, 756.47, -204.06, 751.54, -203.81, 751.38, -200.78, 756.31],
			["Slip road end", 3.0, 7.95, -203.81, 751.38, -208.83, 754.47, -208.68, 754.73, -203.65, 751.64],
			["Stair tower", 3.2, 22.2, -150.61, 835.9, -147.0, 832.74, -146.67, 832.36, -146.45, 831.92, -146.35, 831.43, -146.38, 830.94, -146.54, 830.47, -146.82, 830.05, -150.11, 826.29, -155.15, 830.71]],
		"signs": [], "floor": [-179.16, 3.94, 795.73, -182.80, 4.27, 791.57, -178.36, 4.27, 787.69, -179.16, 3.94, 795.73, -178.36, 4.27, 787.69, -174.72, 3.94, 791.84, -182.80, 4.27, 791.57, -186.43, 4.59, 787.41, -181.97, 4.59, 783.55, -182.80, 4.27, 791.57, -181.97, 4.59, 783.55, -178.36, 4.27, 787.69, -186.43, 4.59, 787.41, -190.07, 4.91, 783.26, -185.52, 4.91, 779.49, -186.43, 4.59, 787.41, -185.52, 4.91, 779.49, -181.97, 4.59, 783.55, -190.07, 4.91, 783.26, -193.70, 5.24, 779.10, -188.93, 5.24, 775.59, -190.07, 4.91, 783.26, -188.93, 5.24, 775.59, -185.52, 4.91, 779.49, -193.70, 5.24, 779.10, -196.73, 5.58, 774.17, -191.81, 5.58, 770.91, -193.70, 5.24, 779.10, -191.81, 5.58, 770.91, -188.93, 5.24, 775.59, -196.73, 5.58, 774.17, -199.75, 5.91, 769.25, -194.76, 5.91, 766.11, -196.73, 5.58, 774.17, -194.76, 5.91, 766.11, -191.81, 5.58, 770.91, -199.75, 5.91, 769.25, -202.78, 6.25, 764.32, -197.76, 6.25, 761.22, -199.75, 5.91, 769.25, -197.76, 6.25, 761.22, -194.76, 5.91, 766.11, -202.78, 6.25, 764.32, -205.81, 6.59, 759.40, -200.78, 6.59, 756.31, -202.78, 6.25, 764.32, -200.78, 6.59, 756.31, -197.76, 6.25, 761.22, -205.81, 6.59, 759.40, -208.83, 6.93, 754.47, -203.81, 6.93, 751.38, -205.81, 6.59, 759.40, -203.81, 6.93, 751.38, -200.78, 6.59, 756.31]},
	"shed": {"origin": Vector2(-126, 880),
		"solid": [
			["Retail shed", 3.3, 11.6, -128.4, 854.7, -148.2, 868.1, -147.8, 868.7, -123.5, 904.0, -115.5, 898.6, -103.7, 890.6]],
		"signs": [
			["MOTOR SPARES", -135.922, 7.4, 886.537, -0.8237, 0.567, 0.5, "#f6f3ea", 5.0],
			["MOTOR SPARES", -115.778, 8.55, 872.463, 0.8238, -0.5668, 1.05, "#f6f3ea", 12.0]], "floor": []},
	"pumping": {"origin": Vector2(-166, 862),
		"solid": [
			["Old Brook Pumping Station", 3.2, 9.4, -178.3, 868.8, -173.6, 865.2, -174.9, 863.5, -171.7, 861.1, -173.3, 859.1, -165.9, 853.4, -164.5, 855.3, -162.0, 853.3, -153.7, 864.1, -158.0, 867.3, -159.2, 865.7, -162.1, 868.0, -160.9, 869.6, -165.0, 872.7, -166.6, 870.7, -167.8, 871.6, -169.2, 869.8, -172.2, 872.1, -173.5, 870.4, -175.7, 872.1],
			["Railings", 3.4, 5.5, -177.63, 858.27, -182.93, 863.22, -182.87, 863.28, -177.57, 858.33],
			["Railings", 3.4, 5.5, -182.93, 863.28, -178.43, 868.73, -178.37, 868.67, -182.87, 863.22],
			["Yard wall", 3.0, 6.863124999999998, -172.02, 873.82, -165.27, 880.17, -165.03, 879.93, -171.78, 873.58],
			["Yard wall", 3.0, 6.7449449999999995, -164.99, 880.12, -160.74, 870.47, -161.06, 870.33, -165.31, 879.98]],
		"signs": [], "floor": []},
	"inner": {"origin": Vector2(-290, 690),
		"solid": [
			["Inner block 506", 1.0, 7.4, -328.5, 644.8, -326.5, 648.7, -327.1, 649.3, -324.9, 653.6, -321.3, 651.49, -318.42, 658.96, -328.51, 663.3, -328.87, 662.86, -330.4, 664.11, -332.22, 664.89, -332.0, 665.41, -332.21, 665.16, -333.06, 665.88, -333.32, 665.65, -334.2, 666.67, -334.44, 666.51, -335.65, 667.58, -335.47, 667.88, -336.34, 668.61, -336.16, 668.82, -337.05, 669.92, -336.87, 670.07, -343.22, 681.04, -349.39, 688.57, -349.76, 688.36, -351.0, 690.4, -351.9, 690.4, -351.9, 691.31, -352.31, 691.4, -352.1, 692.4, -352.59, 692.67, -352.44, 692.96, -352.76, 693.49, -352.25, 693.79, -352.55, 694.1, -351.9, 694.75, -351.9, 695.5, -351.49, 695.5, -351.3, 696.41, -350.77, 696.3, -350.33, 697.19, -349.75, 696.9, -340.85, 706.06, -329.21, 716.85, -319.09, 729.71, -312.66, 734.57, -308.59, 737.08, -308.71, 737.45, -307.75, 737.77, -307.8, 738.15, -306.45, 738.35, -306.08, 738.9, -304.91, 739.13, -304.74, 738.83, -303.68, 739.19, -303.05, 738.94, -302.2, 739.11, -301.64, 738.5, -299.69, 738.0, -299.77, 737.63, -298.91, 737.28, -299.02, 737.02, -286.26, 729.79, -281.36, 737.56, -281.54, 737.71, -281.05, 738.6, -279.1, 740.99, -292.77, 749.57, -290.33, 753.47, -275.87, 744.39, -275.93, 744.81, -274.92, 746.1, -275.42, 746.6, -274.26, 747.75, -274.48, 748.04, -271.88, 750.16, -272.08, 750.68, -271.15, 751.13, -284.0, 759.5, -284.5, 759.5, -287.4, 757.6, -296.0, 751.5, -293.8, 748.3, -295.9, 746.3, -294.5, 744.5, -297.8, 741.3, -302.3, 747.0, -332.2, 725.9, -330.5, 723.4, -348.4, 705.1, -348.7, 705.1, -352.2, 709.1, -362.17, 699.23, -358.0, 691.6, -341.5, 664.3, -336.8, 656.0, -328.9, 644.5],
			["Inner block 506", 1.0, 7.4, -285.1, 641.67, -283.65, 646.98, -287.8, 648.92, -289.95, 649.02, -290.06, 648.59, -292.05, 649.11, -294.1, 649.2, -294.08, 649.65, -294.57, 649.77, -294.7, 649.48, -298.71, 650.86, -298.63, 651.17, -308.29, 655.24, -309.77, 655.67, -310.82, 655.05, -311.54, 656.28, -314.15, 657.26, -317.93, 647.5, -308.08, 643.99, -286.57, 637.27],
			["Inner block 506", 1.0, 7.4, -277.42, 632.28, -269.54, 645.52, -275.1, 648.0, -280.44, 650.97, -280.09, 650.38, -278.64, 649.7, -278.8, 649.36, -278.28, 649.21, -278.62, 647.94, -277.94, 646.81, -279.12, 646.1, -279.99, 642.45, -282.52, 634.88, -281.91, 633.67, -283.12, 633.07, -283.55, 631.79, -283.89, 631.62, -285.2, 632.03, -286.43, 631.41, -287.02, 632.59, -307.38, 638.88, -319.43, 643.04, -320.33, 642.39, -321.24, 643.67, -322.73, 644.14, -322.75, 645.78, -323.9, 642.6, -325.3, 641.5, -324.0, 639.6, -310.26, 634.8, -309.91, 635.96, -308.63, 635.58, -307.57, 636.38, -306.48, 634.93, -299.91, 632.96, -299.7, 634.6, -296.7, 633.9, -296.97, 632.14, -280.5, 627.17],
			["Inner block 506", 1.0, 7.4, -238.7, 698.1, -235.2, 704.2, -231.43, 709.48, -227.61, 716.22, -226.69, 715.93, -225.76, 717.22, -222.71, 723.32, -222.59, 724.18, -231.39, 727.78, -231.65, 727.17, -233.45, 727.88, -235.22, 727.52, -235.47, 728.76, -235.79, 728.89, -236.0, 728.57, -240.36, 730.92, -240.2, 731.28, -242.46, 732.8, -244.9, 728.7, -248.6, 730.9, -247.5, 732.8, -252.8, 735.9, -251.4, 738.2, -252.28, 738.8, -252.51, 738.58, -254.3, 740.07, -254.16, 740.34, -261.8, 745.0, -265.0, 740.5, -268.6, 743.0, -265.65, 747.03, -267.22, 746.73, -271.27, 743.11, -271.97, 741.95, -264.95, 737.59, -260.42, 735.71, -260.49, 735.43, -237.57, 721.68, -236.33, 721.99, -236.0, 720.7, -234.81, 719.84, -235.21, 719.24, -234.77, 718.99, -235.25, 718.13, -234.89, 717.05, -235.87, 716.72, -236.23, 715.31, -236.75, 715.44, -243.04, 705.99, -242.75, 705.7, -243.4, 705.05, -243.11, 704.47, -244.53, 703.77, -245.15, 702.39, -245.83, 702.62, -246.2, 702.25, -246.63, 702.68, -247.63, 702.21, -248.15, 703.26, -250.44, 704.02, -250.3, 704.51, -264.03, 712.41, -264.42, 712.21, -265.59, 712.68, -266.36, 712.63, -268.49, 713.53, -268.42, 713.81, -269.69, 714.32, -270.88, 715.44, -270.59, 714.75, -269.12, 712.67, -260.75, 707.54, -249.09, 701.39, -239.7, 695.97],
			["Inner block 506", 1.0, 7.4, -307.52, 662.32, -304.81, 666.34, -324.9, 673.7, -327.4, 678.6, -336.5, 693.3, -332.1, 698.0, -336.0, 702.2, -333.8, 704.4, -329.7, 700.4, -307.9, 721.9, -312.7, 725.5, -308.9, 729.2, -303.9, 726.1, -302.6, 727.4, -302.4, 727.3, -287.0, 718.3, -276.3, 711.5, -275.56, 712.49, -276.73, 714.33, -276.37, 714.56, -278.59, 720.11, -302.9, 733.92, -303.82, 734.07, -304.88, 733.88, -308.21, 731.89, -315.09, 726.76, -316.48, 725.37, -324.4, 715.45, -324.25, 715.3, -327.18, 712.06, -327.34, 712.2, -336.01, 704.23, -347.12, 693.03, -339.86, 684.54, -333.25, 673.02, -331.32, 670.41, -331.13, 670.64, -327.65, 668.22, -327.78, 668.0, -314.65, 662.34, -310.23, 660.73],
			["Inner block 506", 1.0, 7.4, -287.6, 654.5, -291.5, 656.6, -291.4, 656.9, -282.9, 668.2, -287.1, 670.6, -287.1, 670.9, -284.7, 674.5, -284.3, 674.9, -283.6, 674.5, -275.9, 687.1, -281.28, 690.29, -289.68, 677.27, -296.6, 667.67, -296.42, 667.39, -297.43, 665.77, -297.54, 663.97, -298.36, 664.02, -299.95, 661.01, -290.43, 655.44, -286.6, 653.48, -285.4, 653.42],
			["Inner block 506", 1.0, 7.4, -244.12, 712.67, -240.57, 718.08, -263.43, 731.8, -268.18, 733.79, -268.07, 734.06, -274.76, 738.28, -276.42, 736.67, -282.27, 727.5, -276.41, 724.22, -274.7, 724.91, -273.81, 722.69, -265.98, 717.81, -264.53, 717.35, -264.26, 717.84, -262.65, 716.93, -261.13, 716.65, -260.61, 716.37, -260.75, 715.83, -247.21, 708.03],
			["Inner block 506, upper part", 7.4, 19.5, -287.6, 654.5, -291.5, 656.6, -291.4, 656.9, -282.9, 668.2, -287.1, 670.6, -287.1, 670.9, -284.7, 674.5, -284.3, 674.9, -283.6, 674.5, -275.9, 687.1, -285.5, 692.9, -291.0, 683.9, -303.6, 665.9, -324.9, 673.7, -327.4, 678.6, -336.5, 693.1, -332.1, 698.0, -336.0, 702.2, -333.8, 704.4, -329.7, 700.4, -308.4, 721.4, -307.9, 721.9, -312.7, 725.5, -308.9, 729.2, -303.9, 726.1, -302.6, 727.4, -302.4, 727.3, -287.0, 718.3, -276.3, 711.5, -275.4, 712.7, -271.7, 713.5, -268.1, 710.7, -262.9, 707.3, -247.1, 698.6, -247.9, 696.8, -240.9, 693.4, -237.5, 700.5, -235.2, 704.2, -221.4, 723.4, -222.1, 724.0, -233.6, 728.8, -242.1, 733.4, -244.9, 728.7, -248.6, 730.9, -247.5, 732.8, -252.8, 735.9, -251.1, 738.7, -261.8, 745.0, -265.0, 740.5, -268.6, 743.0, -265.3, 747.5, -284.0, 759.5, -284.5, 759.5, -287.4, 757.6, -296.0, 751.5, -293.8, 748.3, -295.9, 746.3, -294.5, 744.5, -297.8, 741.3, -302.3, 747.0, -332.2, 725.9, -330.5, 723.4, -348.4, 705.1, -348.7, 705.1, -352.2, 709.1, -362.2, 699.2, -358.0, 691.6, -341.5, 664.3, -336.8, 656.0, -328.9, 644.5, -328.3, 644.8, -326.5, 648.7, -327.1, 649.3, -324.9, 653.6, -320.8, 651.2, -323.9, 642.6, -325.3, 641.5, -324.0, 639.6, -300.1, 631.5, -299.7, 634.6, -296.7, 633.9, -297.2, 630.6, -283.4, 626.2, -278.6, 627.7, -268.7, 645.0],
			["Inner block 433", 1.0, 7.4, -255.31, 669.41, -242.3, 691.24, -252.61, 697.03, -256.0, 689.6, -275.1, 699.1, -277.0, 695.6, -282.0, 698.7, -284.02, 695.36, -279.84, 693.08, -281.28, 690.29, -275.9, 687.1, -280.3, 679.9, -258.5, 668.7, -256.0, 668.3],
			["Inner block 433, upper part", 7.4, 21.8, -282.0, 698.7, -277.0, 695.6, -275.1, 699.1, -256.0, 689.6, -251.8, 698.8, -242.9, 694.3, -241.5, 691.5, -256.0, 668.3, -258.5, 668.7, -280.3, 679.9, -275.9, 687.1, -285.5, 692.9],
			["Inner block 434", 1.0, 7.4, -294.5, 744.5, -295.9, 746.3, -293.8, 748.3, -296.0, 751.5, -302.3, 747.0, -297.8, 741.3],
			["Inner block 434, upper part", 7.4, 21.0, -296.0, 751.5, -302.3, 747.0, -297.8, 741.3, -294.5, 744.5, -295.9, 746.3, -293.8, 748.3],
			["Inner block 430", 1.0, 7.4, -261.8, 745.0, -264.39, 746.85, -265.65, 747.03, -268.6, 743.0, -265.0, 740.5],
			["Inner block 430, upper part", 7.4, 21.0, -268.6, 743.0, -265.3, 747.5, -261.8, 745.0, -265.0, 740.5],
			["Inner block 431", 1.0, 7.4, -242.46, 732.8, -251.4, 738.2, -252.8, 735.9, -247.5, 732.8, -248.6, 730.9, -244.9, 728.7],
			["Inner block 431, upper part", 7.4, 21.0, -248.6, 730.9, -247.5, 732.8, -252.8, 735.9, -251.1, 738.7, -242.1, 733.4, -244.9, 728.7]],
		"signs": [], "floor": []},
	"site": {"origin": Vector2(-310, 595),
		"solid": [
			["Hoarding", 2.6969747256527175, 6.596974725652718, -290.57, 606.45, -309.59, 578.66, -309.66, 578.71, -290.63, 606.5],
			["Hoarding", 3.125864605302252, 7.025864605302251, -309.59, 578.66, -314.5, 579.11, -314.49, 579.19, -309.58, 578.74],
			["Hoarding", 3.007924125432675, 6.907924125432675, -314.5, 579.11, -319.01, 577.94, -319.03, 578.02, -314.52, 579.19],
			["Hoarding", 2.8206348328650197, 6.72063483286502, -319.01, 577.94, -323.09, 578.93, -323.07, 579.01, -318.99, 578.02],
			["Hoarding", 2.573670342993717, 6.473670342993717, -323.09, 578.93, -331.14, 582.92, -331.11, 582.99, -323.05, 579.01],
			["New frame", 3.0764004999999983, 17.276400499999998, -312.49, 580.68, -300.34, 598.41, -311.07, 605.76, -323.21, 588.02],
			["Crane base", 3.2, 9.7, -327.0, 605.0, -325.0, 605.0, -325.0, 607.0, -327.0, 607.0]],
		"signs": [], "floor": []},
}
