class_name LmSvTunnelWest
## The Strood side of the Medway Tunnel: the brick cutting and mouths, the A289 to the two roundabouts north of it, and
## Medway City Estate along Anthonys Way down to the south roundabout. Buildings are Blender models on the mapped outlines
## (tools/blender/tw_build.py); walls, barriers, fences, trees, lamps and signs are laid beside the mapped roads here.
## Shapes and colours by eye from street pictures (looked at only). Shop and company names are trade words.
## Nothing has a fixed height: buildings stand on Terrain, roadside things on the road's own mapped heights.
##
## Joining: SKIP goes in LandmarkSets.skipped, factories(key) in LandmarkSets.factories, and in main.gd's _job() after
## TileBuilder.build():  if res.has("heads"): res["heads"].append_array(LmSvTunnelWest.lamp_heads(key))

## First points of the mapped outlines these models replace.
const SKIP: Array[Vector2] = [
	Vector2(-1050, -1203.3),     # fuel canopy
	Vector2(-1028.3, -1202.8),   # fuel shop
	Vector2(-1050.3, -1174.4),   # drive-through
	Vector2(-1165, -1207.9),     # car showroom
	Vector2(-1181.9, -1210.2),   # its workshop
	Vector2(-1175.6, -1163.8),   # office with the outside stair
	Vector2(-1165.5, -1113.9),   # white trade row
	Vector2(-1120.1, -1116.5),   # blue-band blocks, four
	Vector2(-1155.9, -1095.6),
	Vector2(-1144.1, -1063.7),
	Vector2(-1158.1, -1040.1),
	Vector2(-1066.7, -1033.9),   # mustard warehouse
	Vector2(-1003.1, -1100.6),   # modern unit
	Vector2(-1044.6, -1074.7),   # trade counters
	Vector2(-978, -990.1),       # builders' warehouse
	Vector2(-937.1, -928.5),     # ochre offices
	Vector2(-997.5, -923.8),     # brick offices, mapped twice
	Vector2(-991.4, -930.1),
	Vector2(-1010, -886.1),      # their rear block
	Vector2(-1051.1, -998.9),    # shop parade
	Vector2(-893.2, -884.8),     # blue shed
	Vector2(-958.8, -815.7),     # hipped office
	Vector2(-960.6, -802.2),     # yard units
	Vector2(-964.3, -727.9),     # van workshop
	Vector2(-972, -597.7),       # low unit with coloured panels
	Vector2(-934.4, -524.1),     # olive sheds, four
	Vector2(-904.3, -515.7),
	Vector2(-911.5, -511.1),
	Vector2(-948.7, -507.4),
	Vector2(-838.5, -499.9),     # pale shed
]

const TILES: Array[String] = ["-1_-1", "-1_-2", "-2_-1", "-2_-2"]
## True: the walls the builder puts between the two carriageways of the cutting are faced too. Set false once
## tile_builder leaves them out (see wants.md): the real cutting is open across the middle, with a barrier there.
const FACE_MEDIAN := true
## The brick walls end about here (by eye, give or take 30 m); west of it the builder's walls are hidden in scrub.
const WALLS_FROM := -648.0
## The stretch of Wulfere Way with its ivy bank, low barrier and lamps.
const WULFERE := Rect2(-1388, -1995, 200, 150)
## Roundabouts: [middle, 0 collar and scrub, 1 collar and dense trees, 2 mown grass and trees; number of trees].
const ISLANDS := [[Vector2(-1095, -1273), 0, 9], [Vector2(-1414, -1816), 1, 22], [Vector2(-906, -570), 2, 15]]
## Doors the player can go in at that must stay in sight of the road: [door, outward direction, how far out to keep open].
const DOORS := [[Vector2(-827.1, -650.2), Vector2(-0.977, -0.213), 36.0]]      # Kessling Trade Supplies (interiors.gd)
## Yellow bus shelters on the west side of Anthonys Way.
const SHELTERS := [Vector2(-933, -842), Vector2(-866, -653)]
## Stretches of Anthonys Way with each kind of edge.
const PALISADE_WEST: Array[Rect2] = [Rect2(-925, -806, 75, 90)]
const PALISADE_EAST: Array[Rect2] = [Rect2(-985, -930, 60, 92), Rect2(-930, -838, 60, 78)]
const KNEE_EAST: Array[Rect2] = [Rect2(-1062, -1072, 60, 62), Rect2(-1018, -1000, 60, 66)]
const GREEN := "#0f5a3c"

## Every surface is one material (ALL_CODE), so that a building or a stretch of roadside is one draw call. What a face is
## made of lies in the mesh: key -> [kind, colour, spread between bricks]. Kinds are listed in ALL_CODE.
const KIND := {
	"tw_paint": [0, "#ffffff", 0.0], "tw_paint2": [0, "#ffffff", 0.0],
	"tw_brick_red": [1, "#8c5140", 0.25], "tw_brick_buff": [1, "#b59d7c", 0.2], "tw_brick_ochre": [1, "#9c7645", 0.2], "tw_brick_brown": [1, "#5b3a30", 0.3],
	"tw_brick_dark": [1, "#453f3b", 0.2], "tw_brick_base": [1, "#5b3d33", 0.25], "tw_brick_yellow": [1, "#c0a067", 0.2], "tw_brick_unit": [1, "#74493a", 0.25],
	"tw_brick_office": [1, "#a8573a", 0.2], "tw_wallbrick": [1, "#a45d44", 0.25], "tw_wallsoot": [1, "#5f463b", 0.4],
	"tw_sheet_off": [2, "#d3d3ca", 0.0], "tw_sheet_must": [2, "#c2943c", 0.0], "tw_sheet_dgrey": [2, "#6d7376", 0.0], "tw_sheet_silver": [2, "#92989c", 0.0],
	"tw_sheet_blue": [2, "#3d5a70", 0.0], "tw_sheet_olive": [2, "#6b6048", 0.0], "tw_sheet_ggreen": [2, "#76827b", 0.0], "tw_sheet_roof": [2, "#8b9092", 0.0],
	"tw_sheet_white": [2, "#cdd0ce", 0.0], "tw_sheet_streak": [2, "#d0cfc3", 0.0], "tw_sheet_lean": [2, "#969489", 0.0],
	"tw_clad": [2, "#7596a6", 0.0], "tw_claddark": [2, "#414f59", 0.0], "tw_cladpale": [2, "#9fbccb", 0.0], "tw_fin": [2, "#84ada8", 0.0], "tw_findark": [2, "#27313d", 0.0],
	"tw_rust": [2, "#74422f", 0.0], "tw_rustdark": [2, "#4a2a20", 0.0],
	"tw_flat_pale": [3, "#adafaa", 0.0], "tw_flat_light": [3, "#9ba3a6", 0.0], "tw_flat_mid": [3, "#7b8589", 0.0], "tw_flat_green": [3, "#4f5a56", 0.0],
	"tw_glass": [4, "#ffffff", 0.0], "tw_glass_blue": [5, "#ffffff", 0.0], "tw_lamp": [6, "#ffffff", 0.0], "tw_leaf": [7, "#ffffff", 0.0], "tw_paver": [8, "#8f7f6f", 0.0],
	"tw_conc": [9, "#c2b7a4", 0.0], "tw_concdark": [9, "#5a5650", 0.0], "tw_cope": [9, "#b3afa4", 0.0], "tw_tile_brown": [10, "#5a4238", 0.0], "tw_tile_grey": [10, "#6b625a", 0.0],
	"tw_sheet_pale": [2, "#c9cbc6", 0.0], "tw_timber": [11, "#6f6353", 0.0], "tw_grass": [12, "#5a6236", 0.0], "tw_go": [13, "#ffffff", 0.0], "tw_apron": [14, "#ffffff", 0.0], "tw_road": [0, "#2b2d30", 0.0],
}


## Everything but the trees. UV.x is the kind of surface, UV.y the spread between bricks, UV2 metres along and across an apron.
## Brick, sheet and boards are drawn in world space and fade to their average before they get too fine to draw (the photo
## textures have no mipmaps and shimmer on long walls).
const ALL_CODE := "shader_type spatial;
render_mode cull_disabled;
#include \"res://shaders/noise.gdshaderinc\"
global uniform float night;
varying vec3 w;
varying vec3 n;
varying flat vec2 kd;
// noise in space: two flat layers of vnoise, one above the other, so that no slope draws it out into streaks
float solid(vec3 p) {
	float i = floor(p.y);
	float f = smoothstep(0.0, 1.0, p.y - i);
	return mix(vnoise(p.xz + i * vec2(17.3, 9.1)), vnoise(p.xz + (i + 1.0) * vec2(17.3, 9.1)), f);
}
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	kd = UV;
}
void fragment() {
	int k = int(kd.x + 0.5);
	vec3 tone = COLOR.rgb;
	bool wall = length(n.xz) > 0.3;
	vec2 t = wall ? normalize(vec2(-n.z, n.x)) : vec2(1.0, 0.0);
	vec2 p = vec2(dot(w.xz, t), wall ? w.y : w.z);
	vec2 px = fwidth(p) + 0.00001;
	vec2 ax = fwidth(UV2) + 0.00001;
	vec3 c = tone;
	float r = 0.65;
	float m = 0.0;
	float s = 0.5;
	vec3 e = vec3(0.0);
	if (k == 1) {                    // brick, stretcher courses 75 mm high
		vec2 q = p / vec2(0.225, 0.075);
		vec2 fw = px / vec2(0.225, 0.075);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 f = fract(q);
		vec2 g = min(f, 1.0 - f) * vec2(0.225, 0.075);
		vec2 j = smoothstep(vec2(0.003) - px * 0.5, vec2(0.006) + px, g);
		float near = clamp(1.5 - fw.y * 2.2, 0.0, 1.0);
		float stain = vnoise(p * vec2(0.5, 0.8)) * 0.6 + vnoise(p * vec2(2.3, 2.9)) * 0.4;
		c = tone * (1.0 + kd.y * (hash12(floor(q)) - 0.5) * 1.4 * near) * (1.0 + kd.y * (stain - 0.5) * 0.9);
		c = mix(mix(c, vec3(0.3), 0.12), mix(mix(tone, vec3(0.3), 0.45), c, j.x * j.y), near);
		r = 0.9;
		s = 0.3;
	} else if (k == 2 || k == 3) {   // ribbed sheet: 2 upright, 3 lying
		float q = (k == 2 ? p.x : p.y) / 0.25;
		float fw = (k == 2 ? px.x : px.y) / 0.25;
		float near = clamp(1.3 - fw * 2.5, 0.0, 1.0);
		float rib = smoothstep(0.1, 0.3, abs(fract(q) - 0.5) * 2.0);
		float streak = vnoise(vec2(p.x * 1.7, p.y * 0.18)) * 0.6 + vnoise(p * vec2(0.3, 0.5)) * 0.4;
		c = tone * mix(0.93, mix(k == 2 ? 0.62 : 0.8, 1.05, rib), near) * (0.85 + 0.3 * streak);
		r = 0.6;
		m = 0.1;
	} else if (k == 4) {             // window glass, lit at night
		c = vec3(0.045, 0.06, 0.078);
		m = 0.35;
		r = 0.18;
		e = tone * night * 0.55;
	} else if (k == 5) {
		c = vec3(0.06, 0.11, 0.17);
		m = 0.45;
		r = 0.14;
		e = tone * night * 0.5;
	} else if (k == 6) {             // lamps
		c = vec3(0.8, 0.78, 0.7);
		e = vec3(1.0, 0.76, 0.45) * 3.0 * night;
	} else if (k == 7) {             // hedge, ivy, bramble
		float d = clamp(1.4 - length(VERTEX) / 70.0, 0.0, 1.0);
		float g = mix(0.5, solid(w * 14.0), d) * 0.62 + solid(w * 4.1) * 0.28 + vnoise(w.xz * 0.6) * 0.1;
		c = tone * max(0.12, (g - 0.5) * 4.0 + 0.85);
		r = 0.9;
		s = 0.15;
	} else if (k == 8) {             // small brown-grey paving blocks
		vec2 q = w.xz / vec2(0.21, 0.13);
		vec2 fw = fwidth(w.xz) / vec2(0.21, 0.13) + 0.0001;
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 f = fract(q);
		vec2 g = smoothstep(vec2(0.05), vec2(0.14) + fw, min(f, 1.0 - f));
		float near = clamp(1.6 - max(fw.x, fw.y) * 3.0, 0.0, 1.0);
		c = tone * mix(0.95, (0.72 + 0.56 * hash12(floor(q))) * mix(0.3, 1.0, min(g.x, g.y)), near);
		r = 0.85;
	} else if (k == 9) {             // concrete, streaked
		float g = vnoise(vec2(p.x * 2.2, p.y * 0.5)) * 0.4 + vnoise(p * 1.1) * 0.3 + vnoise(p * 9.0) * 0.3 * clamp(1.0 - px.x * 6.0, 0.0, 1.0);
		c = tone * (0.78 + 0.45 * g);
		r = 0.9;
		s = 0.3;
	} else if (k == 10) {            // roof tiles in courses
		vec2 q = vec2(p.x / 0.3, w.y / 0.11);
		vec2 fw = vec2(px.x / 0.3, fwidth(w.y) / 0.11);
		float near = clamp(1.4 - max(fw.x, fw.y) * 2.0, 0.0, 1.0);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		c = tone * mix(1.0, (0.8 + 0.4 * hash12(floor(q))) * mix(0.6, 1.05, smoothstep(0.0, 0.3, fract(q.y))), near) * (0.85 + 0.3 * vnoise(p * 0.7));
		r = 0.85;
	} else if (k == 11) {            // upright boards 0.14 m wide
		float q = p.x / 0.14;
		float fw = px.x / 0.14;
		float near = clamp(1.4 - fw * 2.0, 0.0, 1.0);
		c = tone * mix(0.9, (0.7 + 0.5 * hash12(vec2(floor(q), 3.0))) * smoothstep(0.0, 0.12 + fw, min(fract(q), 1.0 - fract(q))), near) * (0.8 + 0.4 * vnoise(vec2(p.x * 9.0, p.y * 0.8)));
		r = 0.9;
	} else if (k == 12) {            // rough grass
		float d = clamp(1.3 - length(VERTEX) / 40.0, 0.0, 1.0);
		c = tone * (0.55 + 0.5 * vnoise(w.xz * 0.9) + 0.45 * mix(0.5, vnoise(w.xz * 22.0), d));
		r = 0.95;
		s = 0.15;
	} else if (k == 13) {
		c = vec3(0.05, 0.5, 0.2);
		e = vec3(0.05, 0.9, 0.35) * 0.8;
	} else if (k == 14) {            // painted blocks round a roundabout: worn white with thin black chevrons
		vec2 q = UV2 / vec2(0.22, 0.11);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 mid = (floor(q) + 0.5) * vec2(0.22, 0.11);
		mid.x -= 0.11 * mod(floor(q.y), 2.0);
		float black = step(fract((mid.x + abs(mid.y - 1.05) * 1.1) / 2.3), 0.17);
		vec2 f = fract(q);
		vec2 fw = ax / vec2(0.22, 0.11);
		vec2 g = smoothstep(vec2(0.04), vec2(0.12) + fw, min(f, 1.0 - f));
		float near = clamp(1.5 - max(fw.x, fw.y) * 2.0, 0.0, 1.0);
		float h = hash12(floor(q));
		vec3 worn = h > 0.82 ? vec3(0.2, 0.18, 0.15) : vec3(0.5, 0.49, 0.45) * (0.75 + 0.4 * h);
		c = mix(mix(worn, vec3(0.42, 0.41, 0.38), 1.0 - near), vec3(0.045), black);
		c *= mix(0.92, mix(0.35, 1.0, min(g.x, g.y)), near);
		r = 0.9;
	}
	ALBEDO = c;
	EMISSION = e;
	ROUGHNESS = r;
	METALLIC = m;
	SPECULAR = s;
}
"

## The trees. COLOR.a: 1 inner crown, 0.75 leaf cards (leaves cut out by place on the card), 0.5 grey trunk, 0.25 birch trunk.
const TREE_CODE := "shader_type spatial;
render_mode cull_disabled;
#include \"res://shaders/noise.gdshaderinc\"
varying vec3 w;
varying flat float kd;
// noise in space: two flat layers of vnoise, one above the other, so that no slope draws it out into streaks
float solid(vec3 p) {
	float i = floor(p.y);
	float f = smoothstep(0.0, 1.0, p.y - i);
	return mix(vnoise(p.xz + i * vec2(17.3, 9.1)), vnoise(p.xz + (i + 1.0) * vec2(17.3, 9.1)), f);
}
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	kd = COLOR.a;
	// a far crown whose 125 m square still shows its near trees: nothing
	if (INSTANCE_CUSTOM.a > 0.5 && distance(CAMERA_POSITION_WORLD, vec3(INSTANCE_CUSTOM.x + 0.5, 0.12, INSTANCE_CUSTOM.y + 0.5) * 125.0) < 150.0) {
		VERTEX = vec3(0.0);
	}
}
void fragment() {
	vec3 c = COLOR.rgb;
	if (kd < 0.62) {
		c = (kd > 0.37 ? vec3(0.17, 0.145, 0.115) : vec3(0.36, 0.345, 0.31)) * (0.65 + 0.7 * vnoise(vec2((w.x + w.z) * 7.0, w.y * 1.6)));
	} else {
		if (kd < 0.87) {
			vec2 q = UV * 10.0;
			vec2 i = floor(q);
			float a = hash12(i + floor(UV2 * 31.0)) * 6.283;
			vec2 f = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (fract(q) - 0.5);
			if (length(f * vec2(1.0, 1.9)) > 0.5 || hash12(i * 1.7 + UV2 * 9.0) < length(UV - 0.5) * 2.9 - 0.65) {
				discard;
			}
		}
		float d = clamp(1.4 - length(VERTEX) / 70.0, 0.0, 1.0);
		float n = mix(0.5, solid(w * 14.0), d) * 0.62 + solid(w * 4.1) * 0.28 + vnoise(w.xz * 0.6) * 0.1;
		c *= max(0.12, (n - 0.5) * 4.0 + 0.85);
		BACKLIGHT = c * 0.3;
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
"

static var _own := {}
static var _tone := {}                  # the colours of KIND, linear
static var _made := false


static func factories(key: String) -> Array:
	var out: Array = []
	if not key in TILES:
		return out
	for f: Callable in [_buildings, _cutting, _piles, _edges, _planting, _lamps, _signs]:
		out.append(f.bind(key))
	return out


static func _materials() -> void:
	_mx.lock()
	if not _made:
		_make_materials()
		_made = true
	_mx.unlock()


static func _make_materials() -> void:
	for k: String in KIND:
		_tone[k] = Color(KIND[k][1]).srgb_to_linear()
	for e: Array in [["all", ALL_CODE], ["tree", TREE_CODE]]:
		var sh := Shader.new()
		sh.code = e[1]
		var m := ShaderMaterial.new()
		m.shader = sh
		_own[e[0]] = m
	var rg := StandardMaterial3D.new()          # the clear back of a bus shelter
	rg.albedo_color = Color(0.62, 0.7, 0.74, 0.35)
	rg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rg.roughness = 0.1
	_own["tw_rail_glass"] = rg


static func _m(key: String) -> Material:
	return _own[key]


static func _col(hex: String, k := 1.0) -> Color:
	var c := Color(hex).srgb_to_linear()
	return Color(c.r * k, c.g * k, c.b * k)


static func _rnd(a: float, b := 0.0) -> float:
	return absf(fmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0))


# ---------------------------------------------------------------------------------------------- mesh batches

class Batch:
	var cell := 125.0
	var s := {}      # [cell, material] -> [vertices, normals, colours, kind and spread, metres along and across]
	var at := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]      # the last of these for the next triangle

	func tri(m: String, a: Vector3, b: Vector3, d: Vector3, n: Vector3, c: Color) -> void:
		var known := LmSvTunnelWest.KIND.has(m)
		var k := [floori(a.x / cell), floori(a.z / cell), "all" if known else m]
		if not s.has(k):
			s[k] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array()]
		var t: Array = s[k]
		var kd := Vector2.ZERO
		if known:
			kd = Vector2(LmSvTunnelWest.KIND[m][0], LmSvTunnelWest.KIND[m][2])
			c = c * (LmSvTunnelWest._tone[m] as Color)
		var on := (d - a).cross(b - a).dot(n) >= 0.0
		t[0].append(a); t[0].append(b if on else d); t[0].append(d if on else b)
		t[4].append(at[0]); t[4].append(at[1] if on else at[2]); t[4].append(at[2] if on else at[1])
		for i in 3:
			t[1].append(n)
			t[2].append(c)
			t[3].append(kd)

	func quad(m: String, a: Vector3, b: Vector3, d: Vector3, e: Vector3, n: Vector3, c := Color.WHITE) -> void:
		tri(m, a, b, d, n, c)
		tri(m, a, d, e, n, c)

	## Quad of painted blocks: u metres along at its two ends, v metres across.
	func apron(a: Vector3, b: Vector3, d: Vector3, e: Vector3, u0: float, u1: float, v: float) -> void:
		at = [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, v)]
		tri("tw_apron", a, b, d, Vector3.UP, Color.WHITE)
		at = [Vector2(u0, 0), Vector2(u1, v), Vector2(u0, v)]
		tri("tw_apron", a, d, e, Vector3.UP, Color.WHITE)
		at = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]

	## Upright box: middle of its foot, direction of its length, length, height, depth.
	func box(m: String, o: Vector3, d: Vector2, l: float, h: float, w: float, c := Color.WHITE, under := false) -> void:
		var u := Vector3(d.x, 0, d.y) * l * 0.5
		var v := Vector3(-d.y, 0, d.x) * w * 0.5
		var t := Vector3.UP * h
		quad(m, o - u + v, o + u + v, o + u + v + t, o - u + v + t, v.normalized(), c)
		quad(m, o - u - v, o + u - v, o + u - v + t, o - u - v + t, -v.normalized(), c)
		quad(m, o + u - v, o + u + v, o + u + v + t, o + u - v + t, u.normalized(), c)
		quad(m, o - u - v, o - u + v, o - u + v + t, o - u - v + t, -u.normalized(), c)
		quad(m, o - u - v + t, o + u - v + t, o + u + v + t, o - u + v + t, Vector3.UP, c)
		if under:
			quad(m, o - u - v, o + u - v, o + u + v, o - u + v, Vector3.DOWN, c)

	## Member between two points, square in section.
	func bar(m: String, a: Vector3, b: Vector3, w: float, h: float, c := Color.WHITE) -> void:
		var d := (b - a).normalized()
		var sd := d.cross(Vector3.UP)
		sd = Vector3.RIGHT if sd.length() < 0.01 else sd.normalized()
		var up := sd.cross(d).normalized()
		sd *= w * 0.5
		up *= h * 0.5
		quad(m, a + sd - up, b + sd - up, b + sd + up, a + sd + up, sd.normalized(), c)
		quad(m, a - sd - up, b - sd - up, b - sd + up, a - sd + up, -sd.normalized(), c)
		quad(m, a - sd + up, b - sd + up, b + sd + up, a + sd + up, up.normalized(), c)
		quad(m, a - sd - up, b - sd - up, b + sd - up, a + sd - up, -up.normalized(), c)

	func cone(m: String, o: Vector3, r0: float, r1: float, h: float, n: int, c := Color.WHITE, cap := false) -> void:
		for i in n:
			var p := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
			var q := Vector3(cos(TAU * (i + 1) / n), 0, sin(TAU * (i + 1) / n))
			var up := Vector3.UP * h
			var nn := (p + q).normalized()
			tri(m, o + p * r0, o + q * r0, o + q * r1 + up, nn, c)
			if r1 > 0.001:
				tri(m, o + p * r0, o + q * r1 + up, o + p * r1 + up, nn, c)
				if cap:
					tri(m, o + up, o + p * r1 + up, o + q * r1 + up, Vector3.UP, c)

	func node(nm: String, far: float, shadow := true) -> Node3D:
		var root := Node3D.new()
		root.name = nm
		var cells := {}
		for k: Array in s:
			var c := Vector2i(k[0], k[1])
			if not cells.has(c):
				cells[c] = []
			cells[c].append(k)
		for c: Vector2i in cells:
			var am := ArrayMesh.new()
			for k: Array in cells[c]:
				var arr := []
				arr.resize(Mesh.ARRAY_MAX)
				arr[Mesh.ARRAY_VERTEX] = s[k][0]
				arr[Mesh.ARRAY_NORMAL] = s[k][1]
				arr[Mesh.ARRAY_COLOR] = s[k][2]
				if k[2] == "all":
					arr[Mesh.ARRAY_TEX_UV] = s[k][3]
					arr[Mesh.ARRAY_TEX_UV2] = s[k][4]
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				am.surface_set_material(am.get_surface_count() - 1, LmSvTunnelWest._m(k[2]))
				Landmarks.pace(Landmarks.PACE_SURFACE_US + Landmarks.PACE_VERTEX_US * (s[k][0] as PackedVector3Array).size())
			var mi := MeshInstance3D.new()
			mi.mesh = am
			mi.visibility_range_end = far
			mi.visibility_range_end_margin = 30.0
			if not shadow:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		return root


## A model's surfaces made into one: what each was made of goes into the mesh (see KIND).
static func _one(mesh: Mesh) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var mt := mesh.surface_get_material(s)
		var key: String = mt.resource_name if mt != null else "tw_paint"
		var kd: Array = KIND.get(key, KIND["tw_paint"])
		var tone: Color = _tone.get(key, Color.WHITE)
		var base := v.size()
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		v.append_array(vs)
		n.append_array(a[Mesh.ARRAY_NORMAL])
		for i in vs.size():
			c.append((a[Mesh.ARRAY_COLOR][i] as Color) * tone if a[Mesh.ARRAY_COLOR] != null else tone)
			uv.append(Vector2(kd[0], kd[2]))
		if a[Mesh.ARRAY_INDEX] != null:
			for i: int in a[Mesh.ARRAY_INDEX]:
				ix.append(base + i)
		else:
			for i in vs.size():
				ix.append(base + i)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, _m("all"))
	return am


static func _solid(faces: PackedVector3Array, root: Node3D) -> void:
	if faces.is_empty():
		return
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	var body := StaticBody3D.new()
	body.add_child(cs)
	root.add_child(body)


static func _upright(f: PackedVector3Array, a: Vector2, b: Vector2, ya: float, yb: float, ta: float, tb: float) -> void:
	f.append_array([Vector3(a.x, ya, a.y), Vector3(b.x, yb, b.y), Vector3(b.x, tb, b.y), Vector3(a.x, ya, a.y), Vector3(b.x, tb, b.y), Vector3(a.x, ta, a.y)])


# ---------------------------------------------------------------------------------------------- the mapped roads

## One road or footway of the map, with its heights as the builder eases them.
class Way:
	var t := {}
	var p := PackedVector2Array()
	var h := PackedFloat32Array()
	var half := 0.0
	var car := false
	var bridge := false
	var tunnel := false
	var nm := ""

static var _tree_mesh := {}
static var _ways: Array[Way] = []
static var _grid := {}                   # 25 m squares -> [[way, segment], ...]
static var _rings: Array = []            # mapped building outlines: [Rect2, ring]
static var _mx := Mutex.new()


## The four tiles' roads and outlines, read once (the lamp heads are asked for on another worker than the models).
static func _load() -> void:
	_mx.lock()
	if _ways.is_empty():
		_read()
	_mx.unlock()


static func _read() -> void:
	for key: String in TILES:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
		if not data is Array:
			continue
		for f in data:
			if not f is Dictionary or not f.has("t") or not f.has("p"):
				continue
			var t: Dictionary = f["t"]
			if t.has("building"):
				var r := TileBuilder._pts(f["p"])
				if r.size() > 2:
					var bb := Rect2(r[0], Vector2.ZERO)
					for q in r:
						bb = bb.expand(q)
					_rings.append([bb.grow(4.0), r])
				continue
			var hw := str(t.get("highway", ""))
			if hw == "" or t.get("area", "") == "yes" or not (TileBuilder.ROAD.has(hw) or TileBuilder.FOOT.has(hw)):
				continue
			var w := Way.new()
			w.t = t
			w.p = TileBuilder._pts(f["p"])
			if w.p.size() < 2:
				continue
			w.nm = str(t.get("name", ""))
			w.bridge = t.get("bridge", "no") != "no"
			w.tunnel = t.get("tunnel", "no") != "no"
			w.car = TileBuilder.ROAD.has(hw)
			w.half = (TileBuilder.road_width(t, w.bridge) if w.car else float(TileBuilder.FOOT[hw])) * 0.5
			var e: Array = f.get("e", [])
			for i in w.p.size():
				w.h.append(float(e[i]) * 0.1 if e.size() == w.p.size() else Terrain.height(w.p[i].x, w.p[i].y))
			if w.car:
				TileBuilder.ease_grade(w.p, w.h)
			var id := _ways.size()
			_ways.append(w)
			for i in w.p.size() - 1:
				var lo := w.p[i].min(w.p[i + 1]) - Vector2(12, 12)
				var hi := w.p[i].max(w.p[i + 1]) + Vector2(12, 12)
				for gx in range(floori(lo.x / 25.0), floori(hi.x / 25.0) + 1):
					for gz in range(floori(lo.y / 25.0), floori(hi.y / 25.0) + 1):
						var c := Vector2i(gx, gz)
						if not _grid.has(c):
							_grid[c] = []
						_grid[c].append([id, i])


## False where q comes within `margin` of a carriageway (or `foot` of the middle of a footway) that lies at about height y
## or at about the ground there: a service lane may run on the ground above a road in a cutting.
static func _clear(q: Vector2, margin: float, y: float, foot := 1.2, but: Array = []) -> bool:
	var g := INF
	for e: Array in _grid.get(Vector2i(floori(q.x / 25.0), floori(q.y / 25.0)), []):
		var w: Way = _ways[e[0]]
		if w.tunnel or but.has(e[0]):
			continue
		var a := w.p[e[1]]
		var c := Geometry2D.get_closest_point_to_segment(q, a, w.p[e[1] + 1])
		if c.distance_to(q) < (w.half + margin if w.car else foot):
			var l := a.distance_to(w.p[e[1] + 1])
			var h := lerpf(w.h[e[1]], w.h[e[1] + 1], a.distance_to(c) / maxf(l, 0.01))
			if absf(h - y) < 3.0:
				return false
			if g == INF:
				g = Terrain.height(q.x, q.y)
			if absf(h - g) < 3.0:
				return false
	return true


static func _built(q: Vector2, margin := 0.0) -> bool:
	for r: Array in _rings:
		if not (r[0] as Rect2).has_point(q):
			continue
		var ring: PackedVector2Array = r[1]
		if Geometry2D.is_point_in_polygon(q, ring):
			return true
		if margin > 0.0:
			for i in ring.size() - 1:
				if Geometry2D.get_closest_point_to_segment(q, ring[i], ring[i + 1]).distance_to(q) < margin:
					return true
	return false


## Points every `step` metres along way i: [middle, direction, road height].
static func _stations(i: int, step: float) -> Array:
	var w := _ways[i]
	var out: Array = []
	var left := 0.0
	for k in w.p.size() - 1:
		var l := w.p[k].distance_to(w.p[k + 1])
		if l < 0.01:
			continue
		var d := (w.p[k + 1] - w.p[k]) / l
		var s := left
		while s < l:
			out.append([w.p[k].lerp(w.p[k + 1], s / l), d, lerpf(w.h[k], w.h[k + 1], s / l)])
			s += step
		left = s - l
	out.append([w.p[-1], (w.p[-1] - w.p[-2]).normalized(), w.h[-1]])
	return out


## Left (-1) or right (1) of the direction of travel. Traffic keeps left, so left is the outer side of a dual road.
static func _side(d: Vector2, s: int) -> Vector2:
	return Vector2(-d.y, d.x) * s


static func _here(q: Vector2, key: String) -> bool:
	return "%d_%d" % [floori(q.x / 1000.0), floori(q.y / 1000.0)] == key


## Runs of [point, height, direction] beside a way, broken where something is in the way.
static func _beside(i: int, s: int, off: float, step: float, box: Rect2, margin: float, foot: float, keep_off_buildings := true, but: Array = []) -> Array:
	var runs: Array = []
	var run: Array = []
	for st: Array in _stations(i, step):
		var q: Vector2 = st[0] + _side(st[1], s) * off
		if box.has_point(q) and _clear(q, margin, st[2], foot, but) and not (keep_off_buildings and _built(q, 0.4)):
			run.append([q, st[2], st[1]])
		else:
			if run.size() > 1:
				runs.append(run)
			run = []
	if run.size() > 1:
		runs.append(run)
	return runs


static func _v(q: Vector2, y: float) -> Vector3:
	return Vector3(q.x, y, q.y)


## One sign: [text, x, height, z, facing x, facing z, letter height, colour, widest, 1 = reads upwards].
static func _lettering(s: Array, y: float, far := 100.0) -> Label3D:
	var l := Label3D.new()
	l.text = s[0]
	l.font_size = 48
	l.outline_size = 0
	l.pixel_size = float(s[6]) / 34.5
	var longest := 1
	for part in String(s[0]).split("\n"):
		longest = maxi(longest, part.length())
	if float(s[8]) > 0.0:
		l.pixel_size = minf(l.pixel_size, float(s[8]) / (longest * 31.0))
	l.modulate = Color(s[7])
	l.shaded = true
	l.double_sided = false
	l.visibility_range_end = far
	var b := Basis.looking_at(-Vector3(s[4], 0.0, s[5]), Vector3.UP)
	if s[9] == 1:
		b = b * Basis(Vector3.BACK, PI * 0.5)
	l.transform = Transform3D(b, Vector3(s[1], y + float(s[2]), s[3]))
	return l


## Splits runs at tile edges so that each tile makes its own part.
static func _split(runs: Array, key: String) -> Array:
	var out: Array = []
	for run: Array in runs:
		var part: Array = []
		for e: Array in run:
			if _here(e[0], key):
				part.append(e)
			else:
				if not part.is_empty():
					part.append(e)
				if part.size() > 1:
					out.append(part)
				part = []
		if part.size() > 1:
			out.append(part)
	return out


## Low open box barrier: two weathered rails on posts.
static func _beam(k: Batch, f: PackedVector3Array, run: Array, _s: int) -> void:
	var gal := _col("#5c605e")
	for j in run.size() - 1:
		var a: Vector2 = run[j][0]
		var b: Vector2 = run[j + 1][0]
		var ya: float = run[j][1]
		var yb: float = run[j + 1][1]
		k.bar("tw_paint", _v(a, ya + 0.62), _v(b, yb + 0.62), 0.3, 0.16, gal)
		k.box("tw_paint", _v(a, ya - 0.3), run[j][2], 0.1, 0.85, 0.1, _col("#565a58"))
		_upright(f, a, b, ya - 0.2, yb - 0.2, ya + 0.75, yb + 0.75)


## Hedge of a rounded section with uneven faces. wild: a bramble bank instead, low and high by turns, sloping to the ground.
static func _hedge(k: Batch, run: Array, high: float, wide: float, hex: String, wild := false) -> void:
	var prof := [[-0.5, -0.1], [-0.54, 0.6], [-0.34, 0.97], [0.0, 1.04], [0.34, 0.97], [0.54, 0.6], [0.5, -0.1]]
	if wild:
		prof = [[-0.62, -0.1], [-0.52, 0.32], [-0.3, 0.8], [0.02, 1.0], [0.3, 0.75], [0.5, 0.34], [0.62, -0.1]]
	var ring := func(e: Array, end: bool) -> Array:
		var out: Array = []
		var q: Vector2 = e[0]
		var y := Terrain.height(q.x, q.y)
		var n := _side(e[2], 1)
		var tall := high
		if wild:
			tall *= 0.62 + 0.75 * _rnd(floorf(q.x * 0.7), floorf(q.y * 0.7))
			if end:
				tall *= 0.3
		for i in prof.size():
			var r := (0.72 + 0.4 * _rnd(q.x * 3.0 + i, q.y)) if wild else (0.88 + 0.24 * _rnd(q.x * 3.0 + i, q.y))
			out.append(_v(q + n * prof[i][0] * wide * r, y + prof[i][1] * tall * (0.94 + 0.12 * _rnd(q.x + i, 9.0))))
		return out
	var prev: Array = []
	for j in run.size():
		var now: Array = ring.call(run[j], j == 0 or j == run.size() - 1)
		var c := _col(hex, 0.85 if not wild else 0.7 + 0.35 * _rnd(j, 4.0))
		if not prev.is_empty():
			for i in now.size() - 1:
				var mid: Vector3 = (prev[i] + now[i + 1]) * 0.5 - _v(run[j][0], (prev[0] as Vector3).y + high * 0.4)
				var n: Vector3 = ((now[i] - prev[i]) as Vector3).cross(prev[i + 1] - prev[i]).normalized()
				k.quad("tw_leaf", prev[i], now[i], now[i + 1], prev[i + 1], n if n.dot(mid) > 0.0 else -n, c)
		if j == 0 or j == run.size() - 1:
			var n2 := _v(run[j][2], 0.0) * (-1.0 if j == 0 else 1.0)
			for i in range(1, now.size() - 1):
				k.tri("tw_leaf", now[0], now[i], now[i + 1], n2, c)
		prev = now


## Tree of soft lumps on a trunk, 8 m high at scale 1. Kinds: 0 broad, 1 tall, 2 light and airy, 3 a bush 3.4 m high.
## 4 the broad tree for its shadow only: plainer lumps, the same leaf cards. far: the same crown without its leaf cards. COLOR.a says what a face is (see TREE_CODE).
static func _tree(kind: int, far := false) -> ArrayMesh:
	_mx.lock()
	var id := kind + (10 if far else 0)
	if not _tree_mesh.has(id):
		_tree_mesh[id] = _make_tree(kind, far)
	_mx.unlock()
	return _tree_mesh[id]


static func _make_tree(kind: int, far: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(_m("tree"))
	var lumps: Array = [[0.0, 5.4, 0.0, 2.5, 2.1], [1.6, 4.3, 0.5, 1.8, 1.4], [-1.4, 4.4, 0.9, 1.8, 1.5], [0.1, 4.2, -1.6, 1.9, 1.4], [0.4, 6.7, 0.3, 1.5, 1.2]]
	if kind == 1:
		lumps = [[0.0, 5.0, 0.0, 1.9, 2.6], [0.8, 3.4, 0.4, 1.5, 1.5], [-0.8, 3.6, -0.5, 1.5, 1.6], [0.1, 6.9, 0.1, 1.3, 1.3]]
	elif kind == 2:
		lumps = [[0.2, 5.8, 0.1, 1.2, 1.7], [0.9, 4.2, 0.3, 1.0, 1.1], [-0.8, 4.6, 0.4, 1.0, 1.2], [-0.1, 3.4, -0.8, 0.9, 0.9], [0.1, 7.1, -0.2, 0.7, 0.9]]
	elif kind == 3:
		lumps = [[0.0, 1.3, 0.0, 1.8, 1.5], [1.1, 0.8, 0.6, 1.4, 1.1], [-1.1, 0.9, -0.5, 1.4, 1.3], [0.3, 0.7, -1.2, 1.3, 1.1], [0.1, 2.3, -0.1, 1.2, 1.1]]
	var low := 0.0 if kind == 3 else 2.4
	var plain := far or kind == 4
	var nu := 5 if plain else 7
	var nv := 3 if plain else 4
	for li in lumps.size():
		var l: Array = lumps[li]
		var o := Vector3(l[0], l[1], l[2])
		var pt := func(u: int, v: int) -> Vector3:
			var a := TAU * (u % nu) / nu
			var b := PI * v / nv
			var r := (1.05 if far else 0.85) * (1.0 if v == 0 or v == nv else 0.82 + 0.36 * _rnd(u % nu + li * 7.0, v + 2.0))
			return o + Vector3(cos(a) * sin(b) * l[3], cos(b) * l[4], sin(a) * sin(b) * l[3]) * r
		for v in nv:
			for u in nu:
				var q := [pt.call(u, v), pt.call(u + 1, v), pt.call(u + 1, v + 1), pt.call(u, v + 1)]
				for t in ([[0, 1, 2], [0, 2, 3]] if v > 0 and v < nv - 1 else ([[0, 2, 3]] if v == 0 else [[0, 1, 2]])):
					for z: int in t:
						var p: Vector3 = q[z]
						var shade := clampf(0.55 + 0.5 * (p.y - low) / 5.0, 0.4, 1.0) * (1.12 if far else 0.95)
						st.set_color(Color(shade, shade, shade, 1.0))
						st.set_normal(((p - o) / Vector3(l[3], l[4], l[3])).normalized())
						st.set_uv(Vector2.ZERO)
						st.set_uv2(Vector2.ZERO)
						st.add_vertex(p)
	for i in (0 if far else (48 if kind == 3 else 76)):
		var l: Array = lumps[i % lumps.size()]
		var n := Vector3(_rnd(i, 11.0) - 0.5, _rnd(i, 12.0) - (0.2 if kind == 3 else 0.38), _rnd(i, 13.0) - 0.5).normalized()
		var o := Vector3(l[0], l[1], l[2]) + n * Vector3(l[3], l[4], l[3]) * (0.8 + 0.25 * _rnd(i, 14.0))
		var tilt := (n + Vector3(_rnd(i, 15.0) - 0.5, _rnd(i, 16.0) - 0.5, _rnd(i, 17.0) - 0.5) * 1.5).normalized()
		var u := tilt.cross(Vector3.UP if absf(tilt.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := tilt.cross(u)
		var sz: float = (0.62 if kind == 2 else (0.84 if kind == 3 else 1.05)) * (0.75 + 0.5 * _rnd(i, 18.0))
		var shade := clampf(0.95 + 0.5 * (o.y - low) / 5.0, 0.8, 1.5) * 0.66
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_color(Color(shade, shade, shade, 0.75))
			st.set_normal(n)
			st.set_uv(c)
			st.set_uv2(Vector2(_rnd(i, 19.0), _rnd(i, 20.0)))
			st.add_vertex(o + (u * (c.x - 0.5) + v * (c.y - 0.5)) * sz * 2.0)
	if kind != 3:
		var tr := 0.12 if kind == 2 else 0.24
		var m := 4 if far else 6
		for i in m:
			var a := Vector3(cos(TAU * i / m), 0, sin(TAU * i / m))
			var b := Vector3(cos(TAU * (i + 1) / m), 0, sin(TAU * (i + 1) / m))
			for p: Vector3 in [a * tr, Vector3.UP * 6.5, b * tr]:      # to a point inside the crown
				st.set_color(Color(1, 1, 1, 0.25 if kind == 2 else 0.5))
				st.set_normal(Vector3(p.x, 0, p.z).normalized() if p.y == 0.0 else (a + b).normalized())
				st.set_uv(Vector2.ZERO)
				st.set_uv2(Vector2.ZERO)
				st.add_vertex(p)
	return st.commit()


## Trees in 125 m squares: with their leaf cards near by, plain crowns farther off. A square of mixed trees casts one
## shadow, by one kind of tree in the shape of each. The crowns of all kinds go together in 250 m squares; TREE_CODE leaves
## out those whose own 125 m square shows its near trees.
static func _instances(trees: Array, far: float) -> Array:
	var near := {}      # [square, kind] -> trees
	var shade := {}     # square -> stand-ins for those with a trunk
	var crowns := {}    # 250 m square -> stand-ins and their own square
	for kind in trees.size():
		for e: Array in trees[kind]:
			var o: Vector3 = (e[0] as Transform3D).origin
			var c := Vector2i(floori(o.x / 125.0), floori(o.z / 125.0))
			_into(near, [c, kind], e)
			# the broad tree stands for all: narrower for the tall and airy, sunk for a bush
			var x := e[0] as Transform3D
			x.basis = x.basis.scaled([Vector3.ONE, Vector3(0.72, 1.03, 0.72), Vector3(0.55, 1.03, 0.55), Vector3(0.72, 0.62, 0.72)][kind])
			x.origin.y -= x.basis.y.length() * (2.9 if kind == 3 else 0.0)
			if kind != 3:
				_into(shade, c, [x, e[1]])
			_into(crowns, Vector2i(floori(o.x / 250.0), floori(o.z / 250.0)), [x, e[1], c])
	var out: Array = []
	for id: Array in near:
		out.append(_many("Trees%d" % id[1], near[id], _tree(id[1]), id[0], 125.0, 150.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	for c: Vector2i in shade:
		out.append(_many("Shade", shade[c], _tree(4), c, 125.0, 150.0, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY))
	for c: Vector2i in crowns:
		out.append(_many("Crowns_far", crowns[c], _tree(0, true), c, 250.0, far, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	return out


## Middle and inner radius of the mapped roundabout nearest to q, and its road height.
static func _island(q: Vector2) -> Array:
	var lo := Vector2(INF, INF)
	var hi := -lo
	var half := 0.0
	var y := -INF
	for w in _ways:
		if w.car and w.t.get("junction", "") == "roundabout" and w.p[0].distance_to(q) < 34.0:
			for i in w.p.size():
				lo = lo.min(w.p[i])
				hi = hi.max(w.p[i])
				y = maxf(y, w.h[i])
			half = maxf(half, w.half)
	return [(lo + hi) * 0.5, minf(hi.x - lo.x, hi.y - lo.y) * 0.5 - half, y]


## Direction board on two posts: q its middle, d the way it faces.
static func _board(k: Batch, root: Node3D, q: Vector2, y: float, d: Vector2, w: float, h: float, foot: float, back: String, lines: Array, posts := true) -> void:
	var u := Vector2(-d.y, d.x)
	var g := _col("#6f7579")
	if posts:
		for s: float in [-0.32, 0.32]:
			k.box("tw_paint", _v(q + u * w * s, y - 0.4), u, 0.09, foot + h + 0.4, 0.09, g)
	var a := _v(q + d * 0.07, y + foot)
	k.box("tw_paint", a, u, w, h, 0.04, _col("#9a9fa1"), true)
	var f := _v(d * 0.03, 0.0)
	var e := _v(u * w * 0.5, 0.0)
	k.quad("tw_paint", a + f - e, a + f + e, a + f + e + Vector3.UP * h, a + f - e + Vector3.UP * h, _v(d, 0.0), _col("#f0f0ec"))
	var i := _v(u * (w * 0.5 - 0.05), 0.0)
	f *= 1.3
	k.quad("tw_paint", a + f - i + Vector3.UP * 0.05, a + f + i + Vector3.UP * 0.05, a + f + i + Vector3.UP * (h - 0.05), a + f - i + Vector3.UP * (h - 0.05), _v(d, 0.0), _col(back))
	for l: Array in lines:      # [text, height up the board 0..1, letter height, colour]
		root.add_child(_lettering([l[0], (a + f * 1.6).x, foot + h * l[1], (a + f * 1.6).z, d.x, d.y, l[2], l[3], w * 0.92, 0], y, 220.0))


static func _nearest(nm: String, q: Vector2, oneway := false) -> Array:
	var best: Array = []
	var far := INF
	for w in _ways:
		if w.nm != nm or not w.car or w.tunnel or (oneway and w.t.get("oneway", "") != "yes"):
			continue
		for i in w.p.size() - 1:
			var c := Geometry2D.get_closest_point_to_segment(q, w.p[i], w.p[i + 1])
			if c.distance_to(q) < far:
				far = c.distance_to(q)
				var l := w.p[i].distance_to(w.p[i + 1])
				best = [c, (w.p[i + 1] - w.p[i]) / maxf(l, 0.01), lerpf(w.h[i], w.h[i + 1], w.p[i].distance_to(c) / maxf(l, 0.01)), w.half]
	return best


static func _main(w: Way) -> bool:
	return w.car and not w.tunnel and w.t.get("highway", "") == "primary" and "A289" in str(w.t.get("ref", "")) and w.t.get("junction", "") == ""


# ---------------------------------------------------------------------------------------------- buildings

## Every building of ours in the tile in one mesh, and one plainer mesh for far off.
static func _buildings(key: String) -> Node3D:
	_materials()
	var root := Node3D.new()
	root.name = "SvTunnelWest_buildings"
	var parts := [[], []]      # near, far: [mesh, where]
	for g: String in LmSvTunnelWestData.GROUPS:
		_group(key, g, root, parts)
	for far in 2:
		if parts[far].is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Buildings" + ("_far" if far else "")
		mi.mesh = _joined(parts[far])
		mi.custom_aabb = (mi.mesh as ArrayMesh).get_aabb() if far == 0 else (root.get_child(-1) as MeshInstance3D).custom_aabb      # both by one distance
		mi.visibility_range_begin = 600.0 if far else 0.0
		mi.visibility_range_end = 1900.0 if far else 600.0
		if far:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		Landmarks.pace(Landmarks.PACE_SURFACE_US + Landmarks.PACE_VERTEX_US * (mi.mesh as ArrayMesh).surface_get_array_len(0))
	return root


## One mesh of many, each moved to its place.
static func _joined(parts: Array) -> ArrayMesh:
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for p: Array in parts:
		var a := (p[0] as ArrayMesh).surface_get_arrays(0)
		var base := v.size()
		for q: Vector3 in a[Mesh.ARRAY_VERTEX]:
			v.append(q + (p[1] as Vector3))
		n.append_array(a[Mesh.ARRAY_NORMAL])
		c.append_array(a[Mesh.ARRAY_COLOR])
		uv.append_array(a[Mesh.ARRAY_TEX_UV])
		for i: int in a[Mesh.ARRAY_INDEX]:
			ix.append(base + i)
	all[Mesh.ARRAY_VERTEX] = v
	all[Mesh.ARRAY_NORMAL] = n
	all[Mesh.ARRAY_COLOR] = c
	all[Mesh.ARRAY_TEX_UV] = uv
	all[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	am.surface_set_material(0, _m("all"))
	return am


static func _group(key: String, g: String, root: Node3D, parts: Array) -> void:
	var mine: Array = []
	for d: Dictionary in LmSvTunnelWestData.GROUPS[g]:
		if _here(Vector2(d.o[0], d.o[1]), key):
			mine.append(d)
	if mine.is_empty():
		return
	var ps: PackedScene = load("res://assets/models/tw_%s.glb" % g)
	if ps == null:
		return
	var inst := ps.instantiate()
	for d: Dictionary in mine:
		var o := Vector2(d.o[0], d.o[1])
		var ring := PackedVector2Array()
		for i in range(0, (d.r as Array).size(), 2):
			ring.append(Vector2(d.r[i], d.r[i + 1]))
		var pts := ring.duplicate()
		if pts.is_empty():
			for b: Array in d.b:
				pts.append(Vector2(b[0], b[1]))
		# the lower quarter of the ground round the outline: the models carry their walls on down below it
		var hs: Array = []
		for i in pts.size():
			hs.append(Terrain.height(pts[i].x, pts[i].y))
			var q := (pts[i] + pts[(i + 1) % pts.size()]) * 0.5
			hs.append(Terrain.height(q.x, q.y))
		hs.sort()
		var y: float = hs[hs.size() / 4]
		for far in [false, true]:
			var src := inst.find_child(d.n + ("_far" if far else ""), true, false) as MeshInstance3D
			if src == null:
				continue
			parts[1 if far else 0].append([_one(src.mesh), _v(o, y)])
		var f := PackedVector3Array()
		for i in ring.size():
			_upright(f, ring[i], ring[(i + 1) % ring.size()], y - 2.0, y - 2.0, y + d.h, y + d.h)
		if ring.size() > 2:
			for i in Geometry2D.triangulate_polygon(ring):
				f.append(_v(ring[i], y + d.h))
		for b: Array in d.b:
			var r: float = b[2]
			var c := Vector2(b[0], b[1])
			var q := [c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r, r), c + Vector2(-r, r)]
			for i in 4:
				_upright(f, q[i], q[(i + 1) % 4], y - 1.0, y - 1.0, y + b[3], y + b[3])
		_solid(f, root)
		for s: Array in d.s:
			root.add_child(_lettering(s, y))
	inst.free()


# ---------------------------------------------------------------------------------------------- the cutting and the tunnel mouth

## The two mapped tube ends at the mouth: [[point, outward direction, road height, half width], ...] north first.
static func _mouths() -> Array:
	var out: Array = []
	for w in _ways:
		if not w.tunnel or w.nm != "Medway Tunnel":
			continue
		for e: int in [0, w.p.size() - 1]:
			if w.p[e].x < -470.0 and w.p[e].x > -500.0:
				# the road beside it carries the height the builder uses at the mouth
				var h: float = w.h[e]
				for v in _ways:
					if _main(v):
						for z: int in [0, v.p.size() - 1]:
							if v.p[z].distance_to(w.p[e]) < 1.0:
								h = v.h[z]
				out.append([w.p[e], (w.p[e] - w.p[1 if e == 0 else e - 1]).normalized(), h, w.half])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	return out


static func _into(d: Dictionary, k: Variant, e: Array) -> void:
	if not d.has(k):
		d[k] = []
	d[k].append(e)


static func _many(nm: String, list: Array, mesh: ArrayMesh, c: Vector2i, cell: float, far: float, cast: int) -> MultiMeshInstance3D:
	var mid := Vector3((c.x + 0.5) * cell, 0, (c.y + 0.5) * cell)
	var own: bool = (list[0] as Array).size() > 2
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = own
	# the same box for every kind, or the distance is measured from several places and trees go missing in between
	mm.custom_aabb = AABB(Vector3(-cell * 0.5 - 4.0, -15, -cell * 0.5 - 4.0), Vector3(cell + 8.0, 60, cell + 8.0))
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		var x: Transform3D = list[i][0]
		x.origin -= mid
		mm.set_instance_transform(i, x)
		mm.set_instance_color(i, list[i][1])
		if own:
			mm.set_instance_custom_data(i, Color(list[i][2].x, list[i][2].y, 0, 1))
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.position = mid
	mi.visibility_range_end = far
	mi.cast_shadow = cast as GeometryInstance3D.ShadowCastingSetting
	return mi


static func _cutting(key: String) -> Node3D:
	if key != "-1_-2":
		return Node3D.new()
	_materials()
	_load()
	var k := Batch.new()
	var f := PackedVector3Array()
	var ends := _mouths()
	for i in _ways.size():
		var w := _ways[i]
		if not _main(w):
			continue
		for s: int in [-1, 1]:
			if s == 1 and not FACE_MEDIAN:
				continue
			var n := 0
			for z in w.p.size() - 1:
				var a := w.p[z]
				var b := w.p[z + 1]
				var len := a.distance_to(b)
				if len < 0.01 or maxf(a.x, b.x) > -482.0 or minf(a.x, b.x) < -770.0:
					continue
				# the builder walls a whole stretch between two points of the map or not at all, its top a straight line
				if minf(w.h[z] - Terrain.height(a.x, a.y), w.h[z + 1] - Terrain.height(b.x, b.y)) > -0.6:
					continue
				var d := (b - a) / len
				var nr := _side(d, s)
				var ga := a + nr * (w.half + 1.1)
				var gb := b + nr * (w.half + 1.1)
				var ta := maxf(Terrain.height(ga.x, ga.y), w.h[z]) + 0.94
				var tb := maxf(Terrain.height(gb.x, gb.y), w.h[z + 1]) + 0.94
				var m := maxi(1, ceili(len / 2.4))
				for j in m:
					n += 1
					var t0 := float(j) / m
					var t1 := float(j + 1) / m
					var c := a.lerp(b, t1) + d * (0.1 if j == m - 1 else 0.0)      # past the corner, or a crack shows there
					_wall_bay(k, [a.lerp(b, t0) - d * (0.1 if j == 0 else 0.0) + nr * (w.half + 0.72), lerpf(w.h[z], w.h[z + 1], t0), lerpf(ta, tb, t0), nr],
						[c + nr * (w.half + 0.72), lerpf(w.h[z], w.h[z + 1], t1), lerpf(ta, tb, t1), nr], w.half, s == -1, c.y < -1212.0, n, -484.0 - c.x)
	if ends.size() == 2:
		_mouth(k, f, ends)
	var root := k.node("SvTunnelWest_cutting", 900.0)
	_solid(f, root)
	return root


## One bay of facing. a and b: [foot, road height, wall top, direction out of the road]. gone = metres from the mouth.
static func _wall_bay(k: Batch, a: Array, b: Array, half: float, outer: bool, north: bool, n: int, gone: float) -> void:
	var n3 := -_v(a[3], 0.0)
	var p := func(e: Array, y: float, o: float) -> Vector3: return _v(e[0] + e[3] * o, y)
	var ha: float = a[1]
	var hb: float = b[1]
	var ta: float = a[2]
	var tb: float = b[2]
	if (a[0] as Vector2).x < WALLS_FROM:      # no wall stands here in life: scrub hangs over the builder's wall
		var g := _col(["#66733a", "#5b6b34", "#73783a"][n % 3], 0.95)
		var oa := 0.35 + 0.5 * _rnd(n, 2.0)
		var ob := 0.35 + 0.5 * _rnd(n + 1, 2.0)
		k.quad("tw_leaf", p.call(a, ha - 0.1, 0.0), p.call(b, hb - 0.1, 0.0), p.call(b, lerpf(hb, tb, 0.6), -ob * 0.6), p.call(a, lerpf(ha, ta, 0.6), -oa * 0.6), n3, g)
		k.quad("tw_leaf", p.call(a, lerpf(ha, ta, 0.6), -oa * 0.6), p.call(b, lerpf(hb, tb, 0.6), -ob * 0.6), p.call(b, tb + 0.25 + ob * 1.5, 0.2), p.call(a, ta + 0.25 + oa * 1.5, 0.2), (n3 + Vector3.UP).normalized(), g)
		k.quad("tw_leaf", p.call(a, ta + 0.25 + oa * 1.5, 0.2), p.call(b, tb + 0.25 + ob * 1.5, 0.2), p.call(b, tb - 1.0, 1.7 if outer else 0.6), p.call(a, ta - 1.0, 1.7 if outer else 0.6), Vector3.UP, g)
		return
	var pa := minf(1.05, (ta - ha) * 0.5)
	var pb := minf(1.05, (tb - hb) * 0.5)
	var ca := ta - 0.42
	var cb := tb - 0.42
	# block-paved strip between the edge of the road and the wall
	k.quad("tw_paver", p.call(a, ha + 0.045, 0.0), p.call(b, hb + 0.045, 0.0), p.call(b, hb + 0.045, -0.7), p.call(a, ha + 0.045, -0.7), Vector3.UP)
	var pl := "tw_conc" if north else "tw_concdark"
	k.quad(pl, p.call(a, ha - 0.3, -0.12), p.call(b, hb - 0.3, -0.12), p.call(b, hb + pb, -0.12), p.call(a, ha + pa, -0.12), n3)
	k.quad(pl, p.call(a, ha + pa, -0.12), p.call(b, hb + pb, -0.12), p.call(b, hb + pb + 0.05, 0.0), p.call(a, ha + pa + 0.05, 0.0), Vector3.UP)
	if ca > ha + pa and cb > hb + pb:
		k.quad("tw_wallbrick", p.call(a, ha + pa, 0.0), p.call(b, hb + pb, 0.0), p.call(b, cb, 0.0), p.call(a, ca, 0.0), n3)
	k.quad("tw_cope", p.call(a, ca, -0.16), p.call(b, cb, -0.16), p.call(b, tb + 0.06, -0.16), p.call(a, ta + 0.06, -0.16), n3)
	k.quad("tw_cope", p.call(a, ca, -0.16), p.call(b, cb, -0.16), p.call(b, cb, 0.02), p.call(a, ca, 0.02), Vector3.DOWN)
	k.quad("tw_cope", p.call(a, ta + 0.06, -0.16), p.call(b, tb + 0.06, -0.16), p.call(b, tb + 0.06, 0.45), p.call(a, ta + 0.06, 0.45), Vector3.UP)
	k.quad("tw_cope", p.call(a, ta + 0.06, 0.45), p.call(b, tb + 0.06, 0.45), p.call(b, tb - 0.8, 0.45), p.call(a, ta - 0.8, 0.45), -n3)
	var d := ((b[0] as Vector2) - (a[0] as Vector2)).normalized()
	if outer and gone < 27.0:
		# blue-grey ribbed sheets, stepping up towards the mouth, dark at the foot
		var up := 3.3 + 0.75 * floorf(clampf((27.0 - gone) / 9.0, 0.0, 2.0))
		var ya := minf(ha + up, ca - 0.3)
		var yb := minf(hb + up, cb - 0.3)
		k.quad("tw_claddark", p.call(a, ha - 0.2, -0.2), p.call(b, hb - 0.2, -0.2), p.call(b, hb + 1.1, -0.2), p.call(a, ha + 1.1, -0.2), n3)
		k.quad("tw_clad", p.call(a, ha + 1.1, -0.2), p.call(b, hb + 1.1, -0.2), p.call(b, yb, -0.2), p.call(a, ya, -0.2), n3)
		k.quad("tw_clad", p.call(a, ya, -0.2), p.call(b, yb, -0.2), p.call(b, yb, 0.0), p.call(a, ya, 0.0), Vector3.UP)
	# small framed vents: a low row and one under the coping
	if n % 3 == 0:
		for y: float in [ha + 1.55, ca - 0.75]:
			if y < ha + 1.4 or y > ca - 0.6 or (outer and gone < 27.0 and y < ha + 5.2):
				continue
			var m: Vector3 = p.call(a, y, -0.03)
			k.box("tw_paint", m, d, 0.95, 0.5, 0.08, _col("#c9c0b0"))
			k.quad("tw_paint", m - _v(d, 0) * 0.4 + n3 * 0.045 + Vector3.UP * 0.08, m + _v(d, 0) * 0.4 + n3 * 0.045 + Vector3.UP * 0.08, m + _v(d, 0) * 0.4 + n3 * 0.045 + Vector3.UP * 0.42, m - _v(d, 0) * 0.4 + n3 * 0.045 + Vector3.UP * 0.42, n3, _col("#2c2a28"))
	# orange telephone and cabinet doors in a concrete surround on the south wall
	if outer and not north and gone > 27.0 and gone < 29.5:
		var m: Vector3 = p.call(a, ha, -0.12)
		k.box("tw_cope", m, d, 1.6, 1.45, 0.24)
		for z: Array in [[-0.5, 0.44, 0.85, "#d2591c"], [0.0, 0.44, 0.85, "#d2591c"], [0.5, 0.36, 0.5, "#e0641f"]]:
			k.box("tw_paint", m + _v(d, 0) * z[0] + Vector3.UP * (0.4 if z[2] > 0.6 else 0.75) + n3 * 0.1, d, z[1], z[2], 0.1, _col(z[3]))


## Brick head wall over both mouths with shallow arches filled by pale blue sheet, and the fin between the carriageways.
static func _mouth(k: Batch, f: PackedVector3Array, ends: Array) -> void:
	var c0: Vector2 = ends[0][0]
	var c1: Vector2 = ends[1][0]
	var u := (c1 - c0).normalized()
	var out: Vector2 = ends[0][1]
	var sep := c0.distance_to(c1)
	var n3 := _v(out, 0.0)
	var top := -INF
	for e: Array in ends:
		top = maxf(top, maxf(Terrain.height(e[0].x, e[0].y) + 1.3, float(e[2]) + 7.1))
	var at := func(s: float, y: float, o: float) -> Vector3: return _v(c0 + u * s + out * o, y)
	var hw: Array = [float(ends[0][3]) + 0.74, float(ends[1][3]) + 0.74]
	var lo: float = -hw[0] - 1.1
	var hi: float = sep + hw[1] + 1.1
	var foot := minf(ends[0][2], ends[1][2]) - 0.5
	for piece: Array in [[lo, -hw[0]], [hw[0], sep - hw[1]], [sep + hw[1], hi]]:
		if piece[1] > piece[0]:
			k.quad("tw_wallbrick", at.call(piece[0], foot, 0.16), at.call(piece[1], foot, 0.16), at.call(piece[1], top, 0.16), at.call(piece[0], top, 0.16), n3)
	for z in 2:
		var m: float = 0.0 if z == 0 else sep
		var h: float = ends[z][2]
		var w: float = hw[z]
		var n := 14
		var rise := func(t: float) -> float: return h + 5.05 + 1.35 * (1.0 - (2.0 * t - 1.0) * (2.0 * t - 1.0))
		for j in n:
			var t0 := float(j) / n
			var t1 := float(j + 1) / n
			var s0 := m - w + 2.0 * w * t0
			var s1 := m - w + 2.0 * w * t1
			var y0: float = rise.call(t0)
			var y1: float = rise.call(t1)
			k.quad("tw_cladpale", at.call(s0, h + 4.95, 0.1), at.call(s1, h + 4.95, 0.1), at.call(s1, y1, 0.1), at.call(s0, y0, 0.1), n3)
			k.quad("tw_wallbrick", at.call(s0, y0 + 0.24, 0.16), at.call(s1, y1 + 0.24, 0.16), at.call(s1, top, 0.16), at.call(s0, top, 0.16), n3)
			k.quad("tw_wallsoot", at.call(s0, y0, 0.18), at.call(s1, y1, 0.18), at.call(s1, y1 + 0.24, 0.18), at.call(s0, y0 + 0.24, 0.18), n3)
			k.quad("tw_wallsoot", at.call(s0, y0, 0.18), at.call(s1, y1, 0.18), at.call(s1, y1, 0.08), at.call(s0, y0, 0.08), Vector3.DOWN)
		k.quad("tw_paint", at.call(m - w, h + 4.95, 0.1), at.call(m + w, h + 4.95, 0.1), at.call(m + w, h + 4.95, -0.1), at.call(m - w, h + 4.95, -0.1), Vector3.DOWN, _col("#2a2f33"))
		# lane signals over the two lanes, a white plate between them
		for s: float in [-0.45, 0.45]:
			var q := c0 + u * (m + s * float(ends[z][3])) + out * 0.3
			k.box("tw_paint", _v(q, h + 5.02), u, 0.85, 0.8, 0.22, _col("#17191b"), true)
			var g := _v(q + out * 0.12, h + 5.42)
			var U := _v(u, 0.0)
			k.quad("tw_go", g - U * 0.06 + Vector3.UP * 0.28, g + U * 0.06 + Vector3.UP * 0.28, g + U * 0.06, g - U * 0.06, n3)
			k.tri("tw_go", g - U * 0.22, g + U * 0.22, g + Vector3.DOWN * 0.27, n3, Color.WHITE)
		k.box("tw_paint", _v(c0 + u * m + out * 0.24, h + 5.45), u, 0.7, 0.4, 0.05, _col("#e8e9e6"), true)
	k.box("tw_cope", _v(c0 + u * (lo + hi) * 0.5 + out * 0.05, top), u, hi - lo + 0.3, 0.5, 0.75)
	k.quad("tw_wallbrick", at.call(lo, top - 3.0, -0.3), at.call(hi, top - 3.0, -0.3), at.call(hi, top, -0.3), at.call(lo, top, -0.3), -n3)
	# the fin: pale blue-green sheet over a dark foot, falling away from the mouth towards the traffic
	var s0: float = hw[0] - 0.14
	var s1: float = sep - hw[1] + 0.14
	var hm := (float(ends[0][2]) + float(ends[1][2])) * 0.5
	var grade := _grade(ends[0][0], out)
	var long := 13.0
	var ytop := func(o: float) -> float: return lerpf(top - 0.5, hm + grade * o + 1.1, clampf((o - 1.6) / (long - 1.6), 0.0, 1.0))
	var ylow := func(o: float) -> float: return minf(hm + grade * o + 2.15, float(ytop.call(o)) - 0.02)
	for j in 10:
		var o0 := 0.16 + (long - 0.16) * j / 10.0
		var o1 := 0.16 + (long - 0.16) * (j + 1) / 10.0
		for sd: int in [0, 1]:
			var s := s0 if sd == 0 else s1
			var nn := _v(u, 0.0) * (-1.0 if sd == 0 else 1.0)
			k.quad("tw_findark", at.call(s, hm + grade * o0 - 0.4, o0), at.call(s, hm + grade * o1 - 0.4, o1), at.call(s, ylow.call(o1), o1), at.call(s, ylow.call(o0), o0), nn)
			k.quad("tw_fin", at.call(s, ylow.call(o0), o0), at.call(s, ylow.call(o1), o1), at.call(s, ytop.call(o1), o1), at.call(s, ytop.call(o0), o0), nn)
			_upright(f, c0 + u * s + out * o0, c0 + u * s + out * o1, hm - 1.0, hm - 1.0, ytop.call(o0), ytop.call(o1))
		k.quad("tw_paint", at.call(s0 - 0.05, float(ytop.call(o0)) + 0.03, o0), at.call(s1 + 0.05, float(ytop.call(o0)) + 0.03, o0), at.call(s1 + 0.05, float(ytop.call(o1)) + 0.03, o1), at.call(s0 - 0.05, float(ytop.call(o1)) + 0.03, o1), Vector3.UP, _col("#8d9698"))
	k.quad("tw_findark", at.call(s0, hm + grade * long - 0.4, long), at.call(s1, hm + grade * long - 0.4, long), at.call(s1, ytop.call(long), long), at.call(s0, ytop.call(long), long), n3)
	_upright(f, c0 + u * s0 + out * long, c0 + u * s1 + out * long, hm - 1.0, hm - 1.0, ytop.call(long), ytop.call(long))


## Rise of the road per metre going out of the mouth.
static func _grade(c: Vector2, out: Vector2) -> float:
	for w in _ways:
		if _main(w):
			for e: int in [0, w.p.size() - 1]:
				if w.p[e].distance_to(c) < 1.0:
					var o := 1 if e == 0 else e - 1
					return (w.h[o] - w.h[e]) / maxf(w.p[o].distance_to(w.p[e]), 0.1)
	return 0.0


# ---------------------------------------------------------------------------------------------- barriers, sheet piles, fences

## Middle of the strip between the two halves of the A289: runs of [point, height, direction].
static func _middle(key: String, step: float) -> Array:
	var runs: Array = []
	for i in _ways.size():
		var w := _ways[i]
		if not _main(w):
			continue
		var run: Array = []
		for st: Array in _stations(i, step):
			var c: Vector2 = st[0]
			var d: Vector2 = st[1]
			var ok := false
			var q := Vector2.ZERO
			var h: float = st[2]
			if d.x > 0.0 and c.x < -486.0:      # one of the two directions only
				var best := INF
				for e: Array in _near(c, 20.0):
					var v: Way = _ways[e[0]]
					if not _main(v) or (v.p[e[1] + 1] - v.p[e[1]]).normalized().dot(d) > -0.6:
						continue
					var z := Geometry2D.get_closest_point_to_segment(c, v.p[e[1]], v.p[e[1] + 1])
					if z.distance_to(c) < best:
						best = z.distance_to(c)
						q = c + (z - c).normalized() * (w.half + best - v.half) * 0.5
						h = (float(st[2]) + v.h[e[1]]) * 0.5
				ok = best < 22.0 and _clear(q, 0.25, h, 1.6)
				if FACE_MEDIAN and float(st[2]) - Terrain.height(c.x, c.y) < -0.6:
					ok = false
			if ok:
				run.append([q, h, d])
			else:
				if run.size() > 1:
					runs.append(run)
				run = []
		if run.size() > 1:
			runs.append(run)
	return _split(runs, key)


## Road segments in the grid squares round q.
static func _near(q: Vector2, r: float) -> Array:
	var out: Array = []
	var seen := {}
	for gx in range(floori((q.x - r) / 25.0), floori((q.x + r) / 25.0) + 1):
		for gz in range(floori((q.y - r) / 25.0), floori((q.y + r) / 25.0) + 1):
			for e: Array in _grid.get(Vector2i(gx, gz), []):
				var id: int = e[0] * 10000 + e[1]
				if not seen.has(id):
					seen[id] = true
					out.append(e)
	return out


## Rust-red sheet piles in deep ribs under a pale concrete cap, with a post and rail fence on top (Berwick Way).
static func _piles(key: String) -> Node3D:
	if key != "-2_-2":
		return Node3D.new()
	_materials()
	_load()
	var k := Batch.new()
	var f := PackedVector3Array()
	for i in _ways.size():
		var w := _ways[i]
		if w.nm != "Berwick Way" or w.t.get("highway", "") != "primary_link" or w.p[0].distance_to(Vector2(-1119, -1245)) > 3.0:
			continue
		var pts: Array = []
		for st: Array in _stations(i, 2.0):
			var c: Vector2 = st[0]
			if c.y > -1306.0 or c.y < -1462.0:
				continue
			var nr := _side(st[1], -1)
			var o := 15.0
			while o > w.half + 1.4 and _clear(c + nr * (o - 0.5), 0.8, st[2], 1.7):
				o -= 0.5
			pts.append([c, nr, o, st[2]])
		var line: Array = []
		for j in pts.size():
			var o := 0.0
			var n := 0
			for z in range(maxi(0, j - 6), mini(pts.size(), j + 7)):
				o = maxf(o, pts[z][2])
				n += 1
			var c: Vector2 = pts[j][0]
			var tall := lerpf(1.3, 4.2, clampf((-1306.0 - c.y) / 52.0, 0.0, 1.0)) * lerpf(1.0, 0.4, clampf((-1395.0 - c.y) / 67.0, 0.0, 1.0))
			line.append([c + (pts[j][1] as Vector2) * o, pts[j][3], tall, pts[j][1]])
		for j in line.size() - 1:
			var a: Vector2 = line[j][0]
			var b: Vector2 = line[j + 1][0]
			if not _clear((a + b) * 0.5, 0.6, line[j][1], 1.2):      # a path crosses here
				continue
			var n: Vector2 = -(line[j][3] as Vector2)
			var ya: float = line[j][1] - 0.6
			var yb: float = line[j + 1][1] - 0.6
			var ta: float = float(line[j][1]) + float(line[j][2])
			var tb: float = float(line[j + 1][1]) + float(line[j + 1][2])
			var P := func(t: float, o: float, up: bool) -> Vector3: return _v(a.lerp(b, t) + n * o, lerpf(ta, tb, t) if up else lerpf(ya, yb, t))
			var dn := (b - a).normalized()
			for z in 1:      # one deep rib every two metres
				var t := 0.0
				for g: Array in [[0.0, 0.0, 0.45, 0.0], [0.45, 0.0, 0.55, 0.46], [0.55, 0.46, 0.9, 0.46], [0.9, 0.46, 1.0, 0.0]]:
					var nn := n * (float(g[2]) - float(g[0])) * a.distance_to(b) - dn * (float(g[3]) - float(g[1]))
					k.quad("tw_rust" if g[1] + g[3] > 0.8 else "tw_rustdark", P.call(t + g[0], g[1], false), P.call(t + g[2], g[3], false), P.call(t + g[2], g[3], true), P.call(t + g[0], g[1], true), _v(nn.normalized(), 0.0))
			for q: Array in [[0.55, -0.1, 0.55, 0.55, n], [-0.45, -0.1, -0.45, 0.55, -n]]:
				k.quad("tw_cope", _v(a + n * q[0], ta + q[1]), _v(b + n * q[0], tb + q[1]), _v(b + n * q[2], tb + q[3]), _v(a + n * q[2], ta + q[3]), _v(q[4], 0.0))
			k.quad("tw_cope", _v(a + n * 0.55, ta + 0.55), _v(b + n * 0.55, tb + 0.55), _v(b - n * 0.45, tb + 0.55), _v(a - n * 0.45, ta + 0.55), Vector3.UP)
			k.quad("tw_paint", _v(a + n * 0.55, ta - 0.1), _v(b + n * 0.55, tb - 0.1), _v(b, tb - 0.1), _v(a, ta - 0.1), Vector3.DOWN, _col("#6a655c"))
			# ground behind the wall, down or up to the bank
			var ga := a - n * 5.0
			var gb := b - n * 5.0
			k.quad("tw_grass", _v(a - n * 0.4, ta + 0.3), _v(b - n * 0.4, tb + 0.3), _v(gb, Terrain.height(gb.x, gb.y) + 0.02), _v(ga, Terrain.height(ga.x, ga.y) + 0.02), Vector3.UP)
			if j % 2 == 0:
				k.box("tw_paint", _v(a - n * 0.1, ta + 0.5), dn, 0.08, 1.1, 0.08, _col("#a5a69f"))
			for y: float in [1.0, 1.5]:
				k.bar("tw_paint", _v(a - n * 0.1, ta + y), _v(b - n * 0.1, tb + y), 0.05, 0.06, _col("#a5a69f"))
			_upright(f, a + n * 0.4, b + n * 0.4, ya, yb, ta + 0.6, tb + 0.6)
	var root := k.node("SvTunnelWest_piles", 900.0)
	_solid(f, root)
	return root


## Galvanised palisade: pointed pales on two rails.
static func _palisade(k: Batch, f: PackedVector3Array, run: Array) -> void:
	var g := _col("#8f9596")
	for j in run.size() - 1:
		var a: Vector2 = run[j][0]
		var b: Vector2 = run[j + 1][0]
		var ya := Terrain.height(a.x, a.y)
		var yb := Terrain.height(b.x, b.y)
		var d := (b - a).normalized()
		var n3 := _v(Vector2(-d.y, d.x), 0.0)
		k.box("tw_paint", _v(a, ya - 0.4), d, 0.09, 2.5, 0.09, _col("#7c8283"))
		for y: float in [0.45, 1.75]:
			k.bar("tw_paint", _v(a, ya + y), _v(b, yb + y), 0.04, 0.05, _col("#7c8283"))
		var n := maxi(1, int(a.distance_to(b) / 0.21))
		for i in n:
			var t := (i + 0.5) / n
			var q := a.lerp(b, t)
			var y := lerpf(ya, yb, t)
			k.quad("tw_paint2", _v(q - d * 0.035, y + 0.05), _v(q + d * 0.035, y + 0.05), _v(q + d * 0.035, y + 2.2), _v(q - d * 0.035, y + 2.2), n3, g)
			k.tri("tw_paint2", _v(q - d * 0.035, y + 2.2), _v(q + d * 0.035, y + 2.2), _v(q, y + 2.36), n3, g)
		_upright(f, a, b, ya - 0.3, yb - 0.3, ya + 2.3, yb + 2.3)


## Knee-high rail on short posts: timber, or black by the restaurant.
static func _knee(k: Batch, run: Array, post := "#6a5a45", rail := "#77664e") -> void:
	for j in run.size():
		var a: Vector2 = run[j][0]
		var ya := Terrain.height(a.x, a.y)
		k.box("tw_paint", _v(a, ya - 0.3), run[j][2], 0.12, 0.78, 0.12, _col(post))
		if j < run.size() - 1:
			var b: Vector2 = run[j + 1][0]
			k.bar("tw_paint", _v(a, ya + 0.47), _v(b, Terrain.height(b.x, b.y) + 0.47), 0.11, 0.11, _col(rail))


## Wire mesh on tall cranked concrete posts: posts and four wires, the mesh itself left out.
static func _chain(k: Batch, f: PackedVector3Array, run: Array) -> void:
	for j in run.size():
		var a: Vector2 = run[j][0]
		var ya := Terrain.height(a.x, a.y)
		k.box("tw_cope", _v(a, ya - 0.3), run[j][2], 0.14, 2.8, 0.14)
		k.bar("tw_cope", _v(a, ya + 2.5), _v(a + _side(run[j][2], 1) * 0.35, ya + 2.95), 0.12, 0.12)
		if j < run.size() - 1:
			var b: Vector2 = run[j + 1][0]
			var yb := Terrain.height(b.x, b.y)
			for y: float in [0.2, 0.95, 1.7, 2.45]:
				k.bar("tw_paint", _v(a, ya + y), _v(b, yb + y), 0.02, 0.02, _col("#7d8482"))
			_upright(f, a, b, ya, yb, ya + 2.5, yb + 2.5)


## The footway round the south and east of the restaurant's car park, or -1.
static func _grill_path() -> int:
	for i in _ways.size():
		if not _ways[i].car and _ways[i].p[0].distance_to(Vector2(-1082.4, -1160.4)) < 0.5:
			return i
	return -1


static var _street := {}                # tile -> batch: hedges, rails, fences, lamps and boards go into one mesh a 500 m square


static func _edges(key: String) -> Node3D:
	_materials()
	_load()
	var k := Batch.new()
	k.cell = 500.0
	_street[key] = k      # _signs(), the last of these for a tile, makes the mesh
	var f := PackedVector3Array()
	var fine := k
	for run: Array in _middle(key, 3.0):
		_beam(k, f, run, 1)
	for i in _ways.size():
		var w := _ways[i]
		if not w.car or w.tunnel or w.t.get("junction", "") == "roundabout":
			continue
		if w.nm == "Anthonys Way":
			var up := 1 if w.p[-1].y > w.p[0].y else -1      # 1 where the way runs south: its left is then the east side
			var east := -1 * up
			for r: Rect2 in PALISADE_WEST:
				for run: Array in _split(_beside(i, -east, w.half + 3.4, 2.6, r, 1.0, 1.3), key):
					_palisade(fine, f, run)
			for r: Rect2 in PALISADE_EAST:
				for run: Array in _split(_beside(i, east, w.half + 3.4, 2.6, r, 1.0, 1.3), key):
					_palisade(fine, f, run)
			for r: Rect2 in KNEE_EAST:
				for run: Array in _split(_beside(i, east, w.half + 3.2, 2.4, r, 0.8, 1.2), key):
					_knee(fine, run)
				for run: Array in _split(_beside(i, east, w.half + 4.4, 1.6, r, 0.8, 1.4), key):
					_hedge(fine, run, 0.75, 1.1, "#5d6b33")
		elif w.nm == "Maritime Close":
			var south := -1 if w.p[-1].x < w.p[0].x else 1
			for run: Array in _split(_beside(i, south, w.half + 2.6, 2.8, Rect2(-1182, -1176, 30, 22), 1.0, 1.2), key):
				_chain(fine, f, run)
	var path := _grill_path()
	if path >= 0:
		for run: Array in _split(_beside(path, -1, 1.5, 2.0, Rect2(-1076, -1156, 52, 40), 0.3, 0.9, true, [path]), key):
			_knee(fine, run, "#17191b", "#202325")
		for run: Array in _split(_beside(path, -1, 2.7, 1.6, Rect2(-1036, -1156, 12, 28), 0.7, 0.9, true, [path]), key):
			_hedge(fine, run, 0.85, 1.1, "#5d6b33")
	if key == "-2_-2":
		var run: Array = []
		for j in 8:
			var q := Vector2(-1158.3, -1170.4) + Vector2(0.357, 0.934) * j * 2.7
			if _clear(q, 0.5, Terrain.height(q.x, q.y), 0.9):
				run.append([q, 0.0, Vector2(0.357, 0.934)])
			else:
				break
		if run.size() > 1:
			_chain(fine, f, run)
	var root := Node3D.new()
	root.name = "SvTunnelWest_barriers"
	_solid(f, root)
	return root


# ---------------------------------------------------------------------------------------------- planting

## In the fan of ground, opening towards the road, from which a door and the sign over it are seen.
static func _before_door(q: Vector2) -> bool:
	for d: Array in DOORS:
		var o: float = (q - (d[0] as Vector2)).dot(d[1])
		if o > -2.0 and o < float(d[2]) and absf((q - (d[0] as Vector2)).cross(d[1])) < 14.0 + o:
			return true
	return false


static func _planting(key: String) -> Node3D:
	_materials()
	_load()
	var k: Batch = _street[key]
	var trees := [[], [], [], []]
	var add := func(kind: int, q: Vector2, tall: float, hex: String, y: float, foot := 1.4, sink := 0.0) -> bool:
		if not _here(q, key) or _before_door(q):
			return false
		var r := _rnd(q.x, q.y)
		var fat := 1.0 + 0.35 * _rnd(q.y)
		var s := tall / 8.0 * (0.8 + 0.4 * r)
		if sink > 1.0:      # no trunk to be seen: a bush, kept off a road by its whole width
			kind = 3
			sink = 0.0
			s = tall / 5.3 * (0.8 + 0.4 * r)
			foot = maxf(foot, 1.9 * s * fat)
		var wide := (2.0 if kind == 3 else 1.6) * s * fat
		if not _clear(q, maxf(0.5, wide) if kind == 3 else 1.5, y, foot) or _built(q, minf(wide, 2.0)):
			return false
		var g := Terrain.height(q.x, q.y)
		if absf(g - y) > 16.0:
			return false
		trees[kind].append([Transform3D(Basis(Vector3.UP, r * TAU).scaled(Vector3(s * fat, s, s * fat)), _v(q, g - 0.1 - sink * s)), _col(hex, 0.8 + 0.5 * _rnd(q.x + 3.0))])
		return true
	for i in _ways.size():
		var w := _ways[i]
		if not w.car or w.tunnel:
			continue
		var n := 0
		if _main(w) or w.nm == "Wulfere Way" or (w.t.get("highway", "") == "primary_link" and w.nm in ["Vanguard Way", "Berwick Way"]):
			for st: Array in _stations(i, 5.0):
				n += 1
				var c: Vector2 = st[0]
				var out := _side(st[1], -1)
				var hue: String = ["#6f8238", "#7d8a3a", "#93803a", "#5f7434"][n % 4]
				if w.nm == "Vanguard Way" and c.x > -1062.0:
					var cut := c.x > -640.0
					if c.x > -765.0 and c.x < WALLS_FROM:      # crowns hanging over the scrubby bank
						add.call(0, c + out * (w.half + 2.7 + _rnd(n, 8.0)), 4.5, hue, st[2], 1.6, 2.9)
					for z in 5:
						add.call(3, c + (st[1] as Vector2) * 2.5 * (z % 2) + out * (w.half + 4.4 + z * 2.6 + 1.6 * _rnd(n, z + 5)), 4.6 + 1.4 * _rnd(n, z + 40), ["#6f8238", "#7d8a3a", "#8a7a3a", "#5f7434", "#66793a"][(n * 3 + z) % 5], st[2], 1.6, 2.6)
						if z < 2 and ((n + z) % 2 == 0 or not cut):
							add.call(z, c + out * (w.half + (6.5 if cut else 7.5) + z * 5.5 + 2.5 * _rnd(n, z)), 7.5 + 2.0 * z, hue, st[2])
				elif w.nm == "Berwick Way" and c.y < -1300.0 and c.y > -1500.0 and out.x < 0.0 and n % 2 == 0:
					add.call(n / 2 % 2, c + out * (w.half + 17.0 + 7.0 * _rnd(n)), 8.0, hue, st[2])
				elif w.nm == "Berwick Way" and out.x > 0.0 and c.y > -1700.0 and c.y < -1360.0 and n % 3 == 0:
					add.call(0, c + out * (w.half + 11.0 + 6.0 * _rnd(n)), 6.5, hue, st[2])
			if w.nm == "Wulfere Way":
				var se := _side((w.p[-1] - w.p[0]).normalized(), -1).dot(Vector2(0.7, 0.7)) > 0.0
				for st: Array in _stations(i, 5.0):
					n += 1
					if not WULFERE.has_point(st[0]):
						continue
					var out := _side(st[1], -1)
					var hue: String = ["#5f7434", "#6f8238", "#566a30"][n % 3]
					if se:
						add.call(n % 2, (st[0] as Vector2) + out * (w.half + 9.0 + 3.0 * _rnd(n)), 9.0, hue, st[2])
					elif n % 2 == 0:
						add.call(n / 2 % 3, (st[0] as Vector2) + out * (w.half + 7.0 + 5.0 * _rnd(n)), 8.5, hue, st[2])
				for run: Array in _split(_beside(i, -1, w.half + (5.0 if se else 1.4), 2.2, WULFERE.grow_side(SIDE_LEFT, -44.0), 1.0 if se else 0.5, 1.4), key):
					if se:
						_hedge(k, run, 3.4, 4.2, "#42562c", true)
					else:
						for z in run.size() - 1:
							if _clear((run[z][0] as Vector2).lerp(run[z + 1][0], 0.5), 0.6, run[z][1], 1.2) and (run[z][0] as Vector2).distance_to(run[z + 1][0]) < 4.0:
								k.bar("tw_cope", _v(run[z][0], float(run[z][1]) + 0.3), _v(run[z + 1][0], float(run[z + 1][1]) + 0.3), 0.35, 0.8)
			# bramble in front of the trees
			if w.nm == "Vanguard Way":
				for run: Array in _split(_beside(i, -1, w.half + 5.2, 2.2, Rect2(-1062, -1330, 420, 130), 1.6, 1.6), key):
					_hedge(k, run, 1.5, 3.2, "#66733a", true)
			elif w.nm == "Berwick Way" and w.p[-1].y > w.p[0].y:
				for run: Array in _split(_beside(i, -1, w.half + 6.5, 2.2, Rect2(-1330, -1690, 220, 310), 1.6, 1.6), key):
					_hedge(k, run, 1.4, 2.6, "#56682f", true)
		elif w.nm == "Anthonys Way":
			var up := 1 if w.p[-1].y > w.p[0].y else -1
			var east := -1 * up
			var one: bool = w.t.get("oneway", "") == "yes"
			for st: Array in _stations(i, 7.5):
				n += 1
				var c: Vector2 = st[0]
				var y := c.y
				var W := c + _side(st[1], -east) * (w.half + 4.6)
				var E := c + _side(st[1], east) * (w.half + 4.6)
				if y > -1004.0 and y < -948.0:
					add.call(0, W, 11.0, "#6c7f36", st[2], 1.1)          # plane trees before the shops
				elif y > -836.0 and y < -776.0:
					add.call(0, E - _side(st[1], east) * 2.6, 10.5, "#74853a", st[2], 1.0)
				elif (y > -1112.0 and y < -1080.0) or (y > -930.0 and y < -905.0):
					add.call(2, W + _side(st[1], -east) * 1.0, 8.5, "#9aa04a", st[2], 1.1)      # birches
				if y > -735.0 and y < -600.0:
					for z in 8:      # an unbroken overgrown hedge on both sides
						add.call(3, c + (st[1] as Vector2) * 1.9 * (z / 2) + _side(st[1], (-east if z % 2 else east)) * (w.half + 5.2 + 1.4 * _rnd(n, z)), 4.4 + 1.6 * _rnd(n, z + 20), ["#6f7f3a", "#7d7a38", "#5f7434"][(n + z) % 3], st[2], 1.6, 2.7)
				if y > -735.0 and y < -600.0 and not one:
					add.call(n % 2, (W if n % 2 else E) + _side(st[1], -east if n % 2 else east) * 3.0, 8.0, "#66793a", st[2], 1.1)
		# the wooded bank between the estate road, the A289 and the petrol station
		if w.nm == "Anthonys Way" and w.p[0].distance_to(Vector2(-1098, -1200)) < 80.0:
			for run: Array in _split(_beside(i, 1, w.half + 7.0, 2.2, Rect2(-1100, -1240, 40, 110), 2.0, 1.6), key):
				_hedge(k, run, 1.6, 3.2, "#5f6e35", true)
		# bramble bank before the two modern units, and scrub round the north of the south roundabout
		if w.nm == "Terance Butler Avenue":
			var south := 1 if w.p[-1].x > w.p[0].x else -1
			for st: Array in _stations(i, 2.6):
				n += 1
				if Rect2(-1062, -1150, 90, 60).has_point(st[0]):
					for z in 2:
						add.call(0, st[0] + _side(st[1], south) * (w.half + 3.4 + z * 2.6 + _rnd(n, z)), 4.0, ["#6f7f3a", "#7d7a38", "#5f7434"][(n + z) % 3], st[2], 1.6, 2.9)
		elif w.t.get("junction", "") == "roundabout" and w.p[0].distance_to(Vector2(-906, -570)) < 34.0:
			for run: Array in _split(_beside(i, -1, w.half + 4.4, 2.0, Rect2(-945, -614, 60, 34), 0.9, 1.3), key):
				if run.size() < 6:      # not on the small islands between the arms
					continue
				for z in run.size() - 1:      # closeboard timber fence
					var a: Vector2 = run[z][0]
					var b: Vector2 = run[z + 1][0]
					var ga := Terrain.height(a.x, a.y)
					var gb := Terrain.height(b.x, b.y)
					k.quad("tw_timber", _v(a, ga - 0.2), _v(b, gb - 0.2), _v(b, gb + 1.8), _v(a, ga + 1.8), _v(-_side(run[z][2], -1), 0.0))
					k.bar("tw_timber", _v(a, ga + 1.82), _v(b, gb + 1.82), 0.1, 0.05)
			for st: Array in _stations(i, 2.8):
				n += 1
				if Rect2(-945, -614, 60, 34).has_point(st[0]):
					add.call(n % 4 / 3, st[0] + _side(st[1], -1) * (w.half + 8.4 + 1.5 * _rnd(n)), 6.5 if n % 4 < 3 else 9.0, ["#6f7f3a", "#7d7a38", "#5f7434"][n % 3], st[2], 1.6, 2.6 if n % 4 < 3 else 0.5)
		elif w.nm == "Enterprise Close" or w.nm == "Anthonys Way":
			if w.nm == "Enterprise Close":
				for st: Array in _stations(i, 11.0):
					add.call(0, st[0] + _side(st[1], -1 if w.p[-1].x < w.p[0].x else 1) * (w.half + 3.4), 9.0, "#6c7f36", st[2], 1.1)
			for run: Array in _split(_beside(i, 1 if w.p[-1].y > w.p[0].y else -1, w.half + 6.5, 1.8, Rect2(-1112, -1166, 40, 52), 1.0, 1.4), key):
				_hedge(k, run, 0.9, 1.1, "#566a30")
	if key == "-2_-2":
		for i in 620:
			var q := Vector2(-1091.0 + 75.0 * _rnd(i, 21.0), -1254.0 + 122.0 * _rnd(i, 22.0))
			if q.y > -1226.0 and q.x > -1070.0:
				continue
			if i % 5 < 3:
				add.call(0, q, 5.5, ["#6f7f3a", "#7d7a38", "#5f7434"][i % 3], 6.3, 1.8, 2.7)
				continue
			add.call(i % 3 % 2, q, 7.5, ["#6f8238", "#8a7d38", "#5f7434"][i % 3], 6.3, 1.6)
	var root := Node3D.new()
	root.name = "SvTunnelWest_planting"
	_islands(key, root, add)
	if key == "-1_-1":      # the copper-leaved tree at the west corner of the blue shed
		for o: Vector2 in [Vector2(-931, -861), Vector2(-932, -864), Vector2(-930, -867), Vector2(-928, -869)]:
			if add.call(0, o, 9.5, "#6e4638", Terrain.height(o.x, o.y), 1.2):
				break
	for mi: Node3D in _instances(trees, 800.0):
		root.add_child(mi)
	return root


## The two A289 roundabouts with their sloped collar of white blocks and black chevrons, and the tree-covered south one.
static func _islands(key: String, root: Node3D, add: Callable) -> void:
	var k := Batch.new()
	var f := PackedVector3Array()
	for e: Array in ISLANDS:
		if not _here(e[0], key):
			continue
		var isl := _island(e[0])
		var c: Vector2 = isl[0]
		var r: float = isl[1] - 0.15
		if r < 6.0 or r > 45.0:
			continue
		var y: float = isl[2]
		if e[1] != 2:
			var wide := 2.1
			# the mapped ring is not a true circle: the collar follows its inner edge
			var edge := _inner_edge(c, r, y)
			var R := func(a: float) -> float:
				var s := fposmod(a / TAU, 1.0) * edge.size()
				return lerpf(edge[int(s) % edge.size()], edge[(int(s) + 1) % edge.size()], s - floorf(s))
			var hs := PackedFloat32Array()
			for i in 72:
				hs.append(_road_y(c + Vector2.from_angle(TAU * i / 72.0) * (edge[i] + 1.5), y))
			var Y := func(a: float) -> float:
				var s := fposmod(a / TAU, 1.0) * 72.0
				return lerpf(hs[int(s) % 72], hs[(int(s) + 1) % 72], s - floorf(s))
			var P := func(i: int, o: float, up: float) -> Vector3:
				var a := TAU * i / 72.0
				return _v(c + Vector2.from_angle(a) * (float(edge[i % 72]) - o), float(hs[i % 72]) + up)
			var along := 0.0
			for i in 72:
				var q := [P.call(i, 0.0, 0.1), P.call(i + 1, 0.0, 0.1), P.call(i + 1, wide, 0.42), P.call(i, wide, 0.42)]
				var u := along + (q[0] as Vector3).distance_to(q[1])
				k.apron(q[0], q[1], q[2], q[3], along, u, wide)
				along = u
				f.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
				k.quad("tw_cope", P.call(i, -0.02, -0.3), P.call(i + 1, -0.02, -0.3), P.call(i + 1, -0.02, 0.1), P.call(i, -0.02, 0.1), _v(Vector2.from_angle(TAU * i / 72.0), 0.0))
			var inner := r - wide
			var rings := [[1.0, 0.42], [0.75, 0.85], [0.4, 1.2], [0.0, 1.35]]
			var m := 40
			var G := func(i: int, z: int) -> Vector3:
				var q := c + Vector2.from_angle(TAU * i / m) * (float(R.call(TAU * i / m)) - wide) * float(rings[z][0])
				return _v(q, maxf(lerpf(y, float(Y.call(TAU * i / m)), float(rings[z][0])) + float(rings[z][1]), Terrain.height(q.x, q.y) + 0.05 if z > 0 else -INF))
			for i in m:
				for z in 3:
					var q := [G.call(i, z), G.call(i + 1, z), G.call(i + 1, z + 1), G.call(i, z + 1)]
					k.quad("tw_grass", q[0], q[1], q[2], q[3], Vector3.UP)
					f.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
			for i in int(e[2]):
				var q := c + Vector2.from_angle(TAU * _rnd(i, 31.0)) * inner * 0.62 * sqrt(_rnd(i, 32.0))
				add.call(i % 2, q, 7.0 if e[1] == 0 else 9.0, ["#76863a", "#5f7434", "#8c8038"][i % 3], y)
			for i in 26 if e[1] == 0 else 40:      # scrub under the trees
				var q := c + Vector2.from_angle(TAU * _rnd(i, 35.0)) * inner * 0.7 * sqrt(_rnd(i, 36.0))
				add.call(3, q, 5.0 + 1.5 * _rnd(i, 37.0), ["#66733a", "#7d7a38", "#5f7434"][i % 3], y, 0.6, 2.6)
		else:
			for i in int(e[2]):
				var q := c + Vector2.from_angle(i * 2.4) * (r - 3.0) * sqrt((i + 0.5) / float(e[2]))
				add.call(i % 2, q, 9.0, ["#76863a", "#5f7434", "#6d8038"][i % 3], y)
		# chevron boards facing each arm
		for w in _ways:
			if not w.car or w.t.get("junction", "") == "roundabout" or w.tunnel:
				continue
			var end := w.p[-1]
			if absf(end.distance_to(c) - r) > 12.0 or w.p[0].distance_to(c) < end.distance_to(c):
				continue
			var n: Vector2 = (end - c).normalized()
			var q: Vector2 = c + n * (r - (3.0 if e[1] != 2 else 1.8))
			_chevron(k, q, maxf(_road_y(q, y) + (0.5 if e[1] != 2 else 0.0), Terrain.height(q.x, q.y)), n, 2 if e[1] == 2 else 4)
	if not f.is_empty():
		_solid(f, root)
	root.add_child(k.node("Islands", 600.0))


## Height of the nearest carriageway to q, or y where none is near.
static func _road_y(q: Vector2, y: float) -> float:
	var best := 12.0
	for e: Array in _near(q, 12.0):
		var w: Way = _ways[e[0]]
		if not w.car or w.tunnel:
			continue
		var z := Geometry2D.get_closest_point_to_segment(q, w.p[e[1]], w.p[e[1] + 1])
		if z.distance_to(q) < best:
			best = z.distance_to(q)
			y = lerpf(w.h[e[1]], w.h[e[1] + 1], w.p[e[1]].distance_to(z) / maxf(w.p[e[1]].distance_to(w.p[e[1] + 1]), 0.01))
	return y


## Distance from c to the inner edge of the ring road in 72 directions, evened out and never over the edge.
static func _inner_edge(c: Vector2, r: float, y: float) -> PackedFloat32Array:
	var raw := PackedFloat32Array()
	for i in 72:
		var d := Vector2.from_angle(TAU * i / 72.0)
		var o := r * 0.6
		while o < r + 5.0 and _clear(c + d * (o + 0.1), 0.02, y, 0.0):
			o += 0.1
		raw.append(o)
	var out := PackedFloat32Array()
	for i in 72:
		out.append(minf(raw[i], minf(raw[(i + 71) % 72], raw[(i + 1) % 72]) + 0.12))
	return out


## Board of chevrons pointing to the driver's left, a blue arrow roundel over it.
static func _chevron(k: Batch, q: Vector2, y: float, n: Vector2, count := 4) -> void:
	var u := Vector2(-n.y, n.x)
	var w := count * 0.63 + 0.08
	for s: float in [-0.35, 0.35]:
		k.box("tw_paint", _v(q + u * s * w, y - 0.4), u, 0.08, 1.5, 0.08, _col("#6f7579"))
	k.box("tw_paint", _v(q, y + 0.5), u, w, 0.7, 0.05, _col("#17191b"), true)
	for j in count:
		var m := _v(q + n * 0.04 + u * ((count - 1) * 0.315 - j * 0.63), y + 0.85)
		var hx := _v(u * 0.24, 0.0)
		for v: float in [-1.0, 1.0]:
			k.quad("tw_paint2", m + hx * 0.9, m + hx * 0.1, m - hx * 0.9 + Vector3.UP * 0.29 * v, m - hx * 0.1 + Vector3.UP * 0.29 * v, _v(n, 0.0), _col("#f2f2ee"))
	k.box("tw_paint", _v(q - n * 0.06, y + 1.0), u, 0.07, 1.5, 0.07, _col("#6f7579"))
	_disc(k, _v(q + n * 0.03, y + 2.1), n, 0.38, "#f2f2ee")
	_disc(k, _v(q + n * 0.045, y + 2.1), n, 0.35, "#1d57b0")
	k.quad("tw_paint2", _v(q + n * 0.06 - u * 0.24, y + 2.05), _v(q + n * 0.06 + u * 0.05, y + 2.05), _v(q + n * 0.06 + u * 0.05, y + 2.15), _v(q + n * 0.06 - u * 0.24, y + 2.15), _v(n, 0.0), _col("#f2f2ee"))
	k.tri("tw_paint2", _v(q + n * 0.06 + u * 0.05, y + 1.94), _v(q + n * 0.06 + u * 0.26, y + 2.1), _v(q + n * 0.06 + u * 0.05, y + 2.26), _v(n, 0.0), _col("#f2f2ee"))


static func _disc(k: Batch, at: Vector3, n: Vector2, r: float, hex: String) -> void:
	var u := Vector3(-n.y, 0.0, n.x)
	for j in 14:
		var a := TAU * j / 14.0
		var b := TAU * (j + 1) / 14.0
		k.tri("tw_paint2", at, at + u * cos(a) * r + Vector3.UP * sin(a) * r, at + u * cos(b) * r + Vector3.UP * sin(b) * r, _v(n, 0.0), _col(hex))


# ---------------------------------------------------------------------------------------------- lamps

## Every lamp: [foot, direction its arm points, height, arms].
static func _lamp_list(key: String) -> Array:
	_load()
	var out: Array = []
	for i in _ways.size():
		var w := _ways[i]
		if not w.car or w.tunnel or w.t.get("junction", "") == "roundabout":
			continue
		if _main(w):
			for st: Array in _stations(i, 34.0):
				var c: Vector2 = st[0]
				var nr := _side(st[1], -1)
				var wall := c.x > -760.0 and float(st[2]) - Terrain.height(c.x, c.y) < -0.6
				if not (w.nm in ["Vanguard Way", "Berwick Way"] or (w.nm == "Wulfere Way" and WULFERE.has_point(c))) or c.x > -492.0 or (c.y < -1800.0 and w.nm != "Wulfere Way"):
					continue
				var q := c + nr * (w.half + (1.9 if wall else 2.0))
				if _here(q, key) and _clear(q, 0.7, st[2], 1.0):
					out.append([_v(q, Terrain.height(q.x, q.y) if wall else float(st[2])), -nr, 6.0 if wall else 9.5, 1])
		elif w.nm == "Anthonys Way":
			var n := 0
			for st: Array in _stations(i, 32.0):
				n += 1
				var nr := _side(st[1], -1)
				var q: Vector2 = st[0] + nr * (w.half + 0.8)
				for at: Vector2 in SHELTERS:      # not in front of a shelter
					if q.distance_to(at) < 6.0:
						q += (st[1] as Vector2) * 8.0
				if n > 1 and _here(q, key) and _clear(q, 0.5, st[2], 0.7) and not _built(q, 1.0):
					out.append([_v(q, st[2]), -nr, 8.0, 1])
	for isl: Array in ISLANDS.slice(0, 2):       # tall columns round the two A289 roundabouts
		if not _here(isl[0], key):
			continue
		var e := _island(isl[0])
		for i in 9:
			var a := Vector2.from_angle(TAU * i / 9.0 + 0.2)
			for o: float in [14.0, 13.0, 12.0, 11.0, 10.0, 9.0]:
				var q: Vector2 = e[0] + a * (float(e[1]) + o)
				if _clear(q, 0.7, e[2], 1.0) and not _built(q, 1.0) and not _clear(q - a * 1.6, 0.7, e[2], 0.0):
					out.append([_v(q, _road_y(q, e[2])), -a, 10.0, 1])
					break
	var path := _grill_path()
	if path >= 0:       # the restaurant's car park
		var n := 0
		for st: Array in _stations(path, 21.0):
			n += 1
			var q: Vector2 = st[0] + _side(st[1], -1) * 2.3
			if n > 2 and _here(q, key) and _clear(q, 0.5, st[2], 0.9) and not _built(q, 1.0):
				out.append([_v(q, Terrain.height(q.x, q.y)), _side(st[1], -1), 6.0, 1])
	if key == "-1_-2":       # the twin columns in the middle just before the mouth
		var e := _mouths()
		if e.size() == 2 and not FACE_MEDIAN:
			var c: Vector2 = (e[0][0] + e[1][0]) * 0.5 + (e[0][1] as Vector2) * 17.0
			for s: float in [-0.35, 0.35]:
				out.append([_v(c + (e[0][1] as Vector2) * s * 3.0, float(e[0][2]) + _grade(e[0][0], e[0][1]) * 17.0), Vector2(0, signf(s)), 9.0, 1])
	return out


## Lamp heads for DayNight's pooled night lights, in the shape of tile_builder's own.
static func lamp_heads(key: String) -> Array:
	var out: Array = []
	if key in TILES:
		for l: Array in _lamp_list(key):
			out.append([(l[0] as Vector3) + _v((l[1] as Vector2) * 1.7, float(l[2]) - 0.12), l[1], 0.3, 0.3])
	if key == "-2_-2":      # under the canopy of the petrol station
		for x: float in [-1061.0, -1043.5, -1030.0]:
			var q := Vector2(x, -1219.2)
			out.append([_v(q, Terrain.height(q.x, q.y) + 5.1), Vector2(1, 0), 0.3, 0.3])
	return out


static func _lamps(key: String) -> Node3D:
	_materials()
	var k: Batch = _street[key]
	var g := _col("#5f666a")
	var b := _col("#1d2022")
	for l: Array in _lamp_list(key):
		var at: Vector3 = l[0]
		var d: Vector2 = l[1]
		var h: float = l[2]
		k.cone("tw_paint", at + Vector3.DOWN * 0.4, 0.11, 0.1, 1.8, 7, g, true)
		k.cone("tw_paint", at + Vector3.UP * 1.4, 0.075, 0.05, h - 1.4, 6, g)
		k.bar("tw_paint", at + Vector3.UP * (h - 0.05), at + _v(d * 0.7, h + 0.12), 0.06, 0.06, g)
		k.bar("tw_paint", at + _v(d * 0.7, h + 0.12), at + _v(d * 1.4, h), 0.06, 0.06, g)
		k.box("tw_paint", at + _v(d * 1.7, h - 0.05), d, 0.72, 0.13, 0.3, b)
		k.box("tw_lamp", at + _v(d * 1.7, h - 0.09), d, 0.55, 0.04, 0.22, Color.WHITE, true)
	return Node3D.new()


# ---------------------------------------------------------------------------------------------- signs and small things

static func _signs(key: String) -> Node3D:
	_materials()
	_load()
	var k: Batch = _street[key]
	var f := PackedVector3Array()
	var root := Node3D.new()
	root.name = "SvTunnelWest_signs"
	var white := "#f4f2ea"
	var yellow := "#f2d24a"
	var black := "#15181a"
	# boards beside a road, for its traffic: [road, near, extra metres out, side, width, height, foot, back, lines]
	for b: Array in [      # (a tenth entry: for the traffic going south, whichever way the road is mapped)
		["Vanguard Way", Vector2(-880, -1248), 2.4, -1, 4.2, 3.0, 1.9, GREEN, [["Strood  (A2)", 0.8, 0.3, white], ["Wainscott  A289", 0.56, 0.3, white], ["Grain  (A228)", 0.32, 0.3, yellow], ["Medway City Estate", 0.1, 0.2, white]]],
		["Vanguard Way", Vector2(-930, -1264), 2.4, -1, 3.6, 2.0, 1.8, GREEN, [["Medway Tunnel", 0.66, 0.32, white], ["Gillingham  A289", 0.28, 0.3, yellow]]],
		["Berwick Way", Vector2(-1165, -1441), 2.6, -1, 4.4, 3.0, 1.9, GREEN, [["Medway Tunnel", 0.78, 0.32, white], ["Gillingham  A289", 0.5, 0.3, yellow], ["Medway City Estate", 0.2, 0.26, white]]],
		["Berwick Way", Vector2(-1318, -1658), 2.4, -1, 3.6, 2.2, 1.8, GREEN, [["Grain  A228", 0.68, 0.32, yellow], ["(M2)  A289", 0.3, 0.32, white]]],
		["Anthonys Way", Vector2(-859, -676), 1.6, -1, 2.6, 1.7, 1.7, "#eceae4", [["Whitewall Road", 0.68, 0.24, black], ["Strood  (A2)", 0.28, 0.24, black]], true],
		["Anthonys Way", Vector2(-1093, -1145), 1.6, -1, 3.0, 2.3, 1.7, "#eceae4", [["Strood  (A2)", 0.78, 0.25, black], ["Medway Tunnel", 0.5, 0.25, black], ["Gillingham  A289", 0.22, 0.25, black]]],
	]:
		var r := _nearest(b[0], b[1], b.size() < 10)
		if r.is_empty():
			continue
		if b.size() > 9 and (r[1] as Vector2).y < 0.0:      # for the traffic going south
			r[1] = -(r[1] as Vector2)
		var q: Vector2 = r[0] + _side(r[1], b[3]) * (r[3] + b[2] + b[4] * 0.5)
		if _here(q, key) and _clear(q, 0.4, r[2], 0.9):
			_board(k, root, q, maxf(float(r[2]), Terrain.height(q.x, q.y)), -(r[1] as Vector2), b[4], b[5], b[6], b[7], b[8])
	for at: Vector2 in SHELTERS:
		var r := _nearest("Anthonys Way", at)
		if r.is_empty():
			continue
		var d: Vector2 = r[1] if (r[1] as Vector2).y < 0.0 else -(r[1] as Vector2)      # north: the west side is on its left
		var out := _side(d, -1)
		for o: float in [2.2, 2.8, 3.4, 4.0, 4.6, 5.2, 5.8, 6.4, 7.0]:
			var q: Vector2 = r[0] + out * (float(r[3]) + o)
			if _here(q, key) and _clear(q, 1.3, r[2], 1.5) and not _built(q, 1.0):
				_shelter(k, f, q, Terrain.height(q.x, q.y), d, -out)
				break
	if key == "-1_-1":
		_yard(k, f)
		# the red pillar box and three grey cabinets at the north end of the brick offices
		for i in 4:
			var q := Vector2(-989.0, -934.6) + Vector2(0.5, 0.866) * i * 1.7
			var y := Terrain.height(q.x, q.y)
			if not _clear(q, 0.6, y, 0.9) or _built(q, 0.5):
				continue
			if i == 0:
				k.cone("tw_paint", _v(q, y - 0.1), 0.24, 0.24, 1.5, 12, _col("#a3221c"), true)
				k.cone("tw_paint", _v(q, y + 1.4), 0.28, 0.2, 0.14, 12, _col("#a3221c"), true)
				k.box("tw_paint", _v(q + Vector2(0.8, -0.46) * 0.24, y + 1.12), Vector2(0.5, 0.866), 0.24, 0.05, 0.04, _col("#15171a"))
			else:
				k.box("tw_paint", _v(q, y - 0.1), Vector2(0.5, 0.866), [0.0, 1.2, 0.8, 1.1][i], [0.0, 1.45, 1.15, 1.6][i], 0.42, _col("#6b7175"))
			_post(f, q, y, 0.25, 1.3)
		_mast(k, f, Vector2(-901.5, -531.0))
	if key == "-2_-2":
		# the drive-through's tall sign (our own words and colours) and its umbrellas, the plain phone mast and its cabinet
		for p: Vector2 in [Vector2(-1029.5, -1127.5), Vector2(-1030.5, -1127), Vector2(-1031, -1126), Vector2(-1032, -1126), Vector2(-1031, -1129), Vector2(-1033, -1125)]:
			if not _clear(p, 0.4, 6.0, 1.0):
				continue
			var y := Terrain.height(p.x, p.y)
			var u := Vector2(0.829, 0.559)      # square to a driver coming along Terance Butler Avenue
			k.cone("tw_paint", _v(p, y - 0.4), 0.2, 0.17, 9.0, 8, _col("#1b1d1f"))
			k.box("tw_paint", _v(p, y + 8.6), u, 3.0, 2.0, 0.35, _col("#33584a"), true)
			k.box("tw_paint", _v(p, y + 7.2), u, 1.5, 1.2, 0.3, _col("#e9e3d2"), true)
			for s: float in [1.0, -1.0]:
				var n := Vector2(-u.y, u.x) * s
				root.add_child(_lettering(["GRILL", p.x + n.x * 0.2, 9.6, p.y + n.y * 0.2, n.x, n.y, 0.95, "#efe9da", 2.7, 0], y, 220.0))
			_post(f, p, y, 0.2, 7.0)
			break
		var shades := 0
		for i in 60:
			var p := Vector2(-1064.0 + (i % 12) * 2.6, -1141.0 + (i / 12) * 2.6)
			if shades == 2 or not _clear(p, 1.7, 6.0, 1.9) or _built(p, 1.6):
				continue
			var y := Terrain.height(p.x, p.y)
			k.cone("tw_paint", _v(p, y - 0.2), 0.03, 0.03, 2.6, 5, _col("#d8d8d4"))
			k.cone("tw_paint2", _v(p, y + 2.1), 1.5, 0.05, 0.55, 8, _col("#eeeeea"))
			k.box("tw_timber", _v(p + Vector2(0, 0.0), y + 0.68), Vector2(1, 0), 1.5, 0.07, 0.8)
			_post(f, p, y, 0.08, 2.0)
			shades += 1
		_crossing(k, f)
		var m := Vector2(-1131.0, -1222.0)
		if _clear(m, 1.0, 6.0, 1.4) and not _built(m, 1.0):
			var y := Terrain.height(m.x, m.y)
			k.cone("tw_paint", _v(m, y - 0.4), 0.2, 0.13, 13.0, 8, _col("#c4c8c8"))
			k.cone("tw_paint", _v(m, y + 12.4), 0.24, 0.24, 2.2, 8, _col("#cdd0d0"), true)
			k.box("tw_paint", _v(m + Vector2(1.6, 0), y - 0.1), Vector2(1, 0), 1.4, 1.5, 0.6, _col("#7d8583"))
			_post(f, m, y, 0.25, 6.0)
		# pallets and blue skips in the yard of the mustard warehouse
		for i in 16:
			var q2 := Vector2(-1057.0, -1043.5) + Vector2(-0.867, 0.499) * (i % 8) * 2.2 + Vector2(-0.499, -0.867) * (2.6 if i > 7 else 0.0)
			var y2 := Terrain.height(q2.x, q2.y)
			if not _clear(q2, 1.6, y2, 1.6) or _built(q2, 1.0):
				continue
			for z in 3 + i * 5 % 6:
				k.box("tw_paint", _v(q2, y2 + z * 0.3), Vector2(-0.867, 0.499), 1.2, 0.22, 1.0, _col(["#8a6b4a", "#7c4a33", "#97795a"][(i + z / 3) % 3]), true)
			_post(f, q2, y2, 0.5, 1.4)
		for i in 3:
			var q2 := Vector2(-1096.0, -1023.5) + Vector2(-0.867, 0.499) * i * 5.5
			var y2 := Terrain.height(q2.x, q2.y)
			if _clear(q2, 2.4, y2, 2.0) and not _built(q2, 1.4):
				k.box("tw_paint", _v(q2, y2 - 0.1), Vector2(-0.867, 0.499), 4.6, 2.2, 2.2, _col("#24549a"))
				_post(f, q2, y2, 1.1, 2.1)
	root.add_child(k.node("Street", 750.0, false))
	_street.erase(key)
	_solid(f, root)
	return root


## Traffic signals and guard rails where the shared path crosses the A289 and its slip road north of the roundabout.
static func _crossing(k: Batch, f: PackedVector3Array) -> void:
	for at: Vector2 in [Vector2(-1140.9, -1335.0), Vector2(-1129.4, -1335.6), Vector2(-1118.5, -1343.6)]:
		var best: Way = null
		var far := 4.0
		var c := Vector2.ZERO
		var d := Vector2.ZERO
		var h := 0.0
		for e: Array in _near(at, 6.0):
			var w: Way = _ways[e[0]]
			if not w.car or w.nm != "Berwick Way":
				continue
			var z := Geometry2D.get_closest_point_to_segment(at, w.p[e[1]], w.p[e[1] + 1])
			if z.distance_to(at) < far:
				far = z.distance_to(at)
				best = w
				c = z
				d = (w.p[e[1] + 1] - w.p[e[1]]).normalized()
				h = w.h[e[1]]
		if best == null:
			continue
		for s: int in [-1, 1]:
			var nr := _side(d, s)
			for back: float in [3.4, -3.4]:      # one before the crossing for the drivers, one after it
				var q := c - d * back + nr * (best.half + 0.75)
				if back < 0.0 and s == 1 or not _clear(q, 0.35, h, 1.1):
					continue
				_signal(k, f, q, h, -d)
			var run: Array = []
			for z in 6:
				var q := c - d * (5.0 + z * 1.9) + nr * (best.half + 0.6)
				if not _clear(q, 0.3, h, 1.4):
					break
				run.append([q, h, d])
			for z in run.size() - 1:      # grey guard rail
				var a: Vector2 = run[z][0]
				var b: Vector2 = run[z + 1][0]
				for y: float in [0.15, 1.0]:
					k.bar("tw_paint", _v(a, h + y), _v(b, h + y), 0.05, 0.05, _col("#8a8f90"))
				for x in 8:
					var p := a.lerp(b, x / 8.0)
					k.box("tw_paint", _v(p, h - (0.3 if x == 0 else -0.15)), d, 0.05 if x == 0 else 0.02, 1.32 if x == 0 else 0.85, 0.05 if x == 0 else 0.02, _col("#8a8f90"))
				_upright(f, a, b, h - 0.2, h - 0.2, h + 1.0, h + 1.0)


## Signal head on a post, n the way it faces.
static func _signal(k: Batch, f: PackedVector3Array, q: Vector2, y: float, n: Vector2) -> void:
	var u := Vector2(-n.y, n.x)
	k.cone("tw_paint", _v(q, y - 0.4), 0.06, 0.06, 3.9, 6, _col("#6d7376"), true)
	k.box("tw_paint", _v(q + n * 0.16, y + 2.45), u, 0.34, 1.0, 0.22, _col("#15171a"), true)
	k.box("tw_paint", _v(q + n * 0.12, y + 2.35), u, 0.62, 1.2, 0.03, _col("#1d2023"), true)
	for z: Array in [[3.25, "#3a0f0d"], [2.95, "#3d2a0c"]]:
		_disc(k, _v(q + n * 0.285, y + z[0]), n, 0.1, z[1])
	var g := _v(q + n * 0.285, y + 2.62)
	var U := _v(u, 0.0) * 0.1
	k.quad("tw_go", g - U + Vector3.DOWN * 0.1, g + U + Vector3.DOWN * 0.1, g + U + Vector3.UP * 0.1, g - U + Vector3.UP * 0.1, _v(n, 0.0))
	k.box("tw_paint", _v(q + n * 0.1, y + 1.0), u, 0.12, 0.22, 0.1, _col("#c9b23a"))
	_post(f, q, y, 0.1, 3.0)


static func _post(f: PackedVector3Array, c: Vector2, y: float, r: float, h: float) -> void:
	var q := [c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r, r), c + Vector2(-r, r)]
	for i in 4:
		_upright(f, q[i], q[(i + 1) % 4], y - 0.5, y - 0.5, y + h, y + h)


## Yellow steel frame, clear back and a barrel top. d along the road, n towards it.
static func _shelter(k: Batch, f: PackedVector3Array, q: Vector2, y: float, d: Vector2, n: Vector2) -> void:
	var c := _col("#e0b21c")
	for s: float in [-1.9, 0.0, 1.9]:
		for o: float in [-0.6, 0.6]:
			k.box("tw_paint", _v(q + d * s + n * o, y - 0.2), d, 0.08, 2.5, 0.08, c)
	for o: float in [-0.6, 0.6]:
		k.bar("tw_paint", _v(q - d * 1.95 + n * o, y + 2.3), _v(q + d * 1.95 + n * o, y + 2.3), 0.08, 0.1, c)
	for y2: float in [0.35, 1.25]:
		k.bar("tw_paint", _v(q - d * 1.9 - n * 0.6, y + y2), _v(q + d * 1.9 - n * 0.6, y + y2), 0.05, 0.05, c)
	k.quad("tw_rail_glass", _v(q - d * 1.9 - n * 0.6, y + 0.35), _v(q + d * 1.9 - n * 0.6, y + 0.35), _v(q + d * 1.9 - n * 0.6, y + 2.25), _v(q - d * 1.9 - n * 0.6, y + 2.25), _v(n, 0.0))
	for j in 6:
		var a := PI * j / 6.0
		var b := PI * (j + 1) / 6.0
		var p0 := _v(n * -cos(a) * 0.8, 2.32 + 0.38 * sin(a))
		var p1 := _v(n * -cos(b) * 0.8, 2.32 + 0.38 * sin(b))
		var A := _v(q - d * 2.05, y)
		var B := _v(q + d * 2.05, y)
		k.quad("tw_paint2", A + p0, B + p0, B + p1, A + p1, (p0 + p1 - Vector3.UP * 4.4).normalized(), c)
	k.box("tw_paint", _v(q - n * 0.35, y + 0.5), d, 2.6, 0.06, 0.28, _col("#a3261e"))
	_upright(f, q - d * 1.9 - n * 0.6, q + d * 1.9 - n * 0.6, y - 0.3, y - 0.3, y + 2.3, y + 2.3)


## Stacks of red bricks and grey blocks behind the fence on the east side.
static func _yard(k: Batch, f: PackedVector3Array) -> void:
	for i in 34:
		var q := Vector2(0.0, -838.0 + (i / 3) * 6.2)
		q.x = -904.0 + (q.y + 802.0) * 0.57 + 13.0 + (i % 3) * 4.4
		var y := Terrain.height(q.x, q.y)
		if not _clear(q, 2.6, y, 2.0) or _built(q, 1.8):
			continue
		var h := 1.1 * (1 + i * 7 % 3)
		var hex: String = ["#9b4b34", "#8f9190", "#a5563b", "#a9a49a", "#7c3f2e"][i % 5]
		k.box("tw_paint", _v(q, y - 0.2), Vector2(0.86, 0.5).normalized(), 2.6, h + 0.2, 1.9, _col(hex, 0.8 + 0.4 * _rnd(i)))
		for z in range(1, int(h / 1.1)):
			k.box("tw_paint", _v(q, y + z * 1.1 - 0.05), Vector2(0.86, 0.5).normalized(), 2.64, 0.08, 1.94, _col("#6b5a45"))
		_post(f, q, y, 1.0, h)


## Lattice camera mast with a spiked collar, and its green cabinet, on the lawn south of the roundabout.
static func _mast(k: Batch, f: PackedVector3Array, q: Vector2) -> void:
	var y := Terrain.height(q.x, q.y)
	if not _clear(q, 1.0, y, 1.3):
		return
	var g := _col("#8d9394")
	var c := [Vector2(-0.22, -0.13), Vector2(0.22, -0.13), Vector2(0.0, 0.25)]
	for i in 3:
		k.bar("tw_paint", _v(q + c[i], y - 0.3), _v(q + c[i], y + 8.0), 0.05, 0.05, g)
		for j in 13:
			k.bar("tw_paint", _v(q + c[i], y + j * 0.6), _v(q + c[(i + 1) % 3], y + (j + 1) * 0.6), 0.025, 0.025, g)
	for j in 10:
		var o := Vector2.from_angle(TAU * j / 10.0)
		k.bar("tw_paint", _v(q + o * 0.25, y + 3.0), _v(q + o * 0.75, y + 2.75), 0.03, 0.03, g)
	k.box("tw_paint", _v(q, y + 8.0), Vector2(1, 0), 0.7, 0.08, 0.7, g)
	k.cone("tw_paint", _v(q + Vector2(0.3, 0), y + 7.55), 0.12, 0.16, 0.35, 8, _col("#d8dad8"), true)
	k.box("tw_paint", _v(q + Vector2(1.7, 0.4), y - 0.1), Vector2(1, 0), 1.1, 1.4, 0.5, _col("#3d5a45"))
	_post(f, q, y, 0.3, 7.0)
