class_name LmSvGrainCoast
## Isle of Grain outside the village: the beach end of the High Street with its chalk car park, the sea wall, the old
## shore battery under its mounds and the sheds at the end of Smithfield Road. Grain Tower stays with LmRainham.
## Models: tools/blender/lm_sv_grain_coast.py (positions from lm_sv_grain_coast.json). The factories run on a worker
## thread when a map tile is built: no scene-tree access in here.
##
## Seen: the beach end (Street View 2012, 2025, 2026), the sea wall and, from a distance, the battery (visitors' pictures
## 2021). NOT seen, plain versions on the mapped outlines: the sheds. The lengths between the wall's pictures are filled in.
##
## Joining: SKIP goes with the other lists in LandmarkSets.skipped, `factories(key)` with LandmarkSets.factories.

## The house at the beach end (`13_-8 #2` and `#71`) belongs to the village package, LmSvGrainVillage: join both together.
const SKIP: Array[Vector2] = [
	Vector2(13359.1, -6459.2),   # battery, south emplacement
	Vector2(13350.3, -6484.6),   # battery, north emplacement
	Vector2(13364.6, -6429.3),   # battery, small box on the bank
	Vector2(13360.0, -6824.5),   # shed, Smithfield Road
	Vector2(13364.6, -6856.7),   # low shed beside it
]

const P := "lm_sv_grain_coast_"
const NEAR_M := 150.0
const FAR_M := 1500.0

## Photo-textured surfaces: key -> [texture, repeats per metre, colour].
const TEX := {
	"brick": ["Bricks097", 0.7, "#6d4d3e"],
	"conc": ["Concrete048", 0.35, "#6b6860"], "conc_dk": ["Concrete048", 0.35, "#55534c"],
	"stone": ["Plaster001", 0.8, "#a89f88"], "timber": ["weatherboard_gemini", 0.7, "#43372d"],
	"clad": ["cladding_gemini", 0.35, "#a9b1aa"], "sheet": ["CorrugatedSteel005", 0.5, "#8b9190"],
	"chalk": ["Plaster001", 0.3, "#989384"], "slip": ["Concrete048", 0.22, "#7f7c72"],
	"grass": ["grass_bank_gemini", 0.35, "#69773f"], "rock": ["castle_wall_slates", 0.5, "#4a4a46"],
}

const TOWER := {"ch_greystone": "tower", "ch_conc": "tower_conc", "ch_conc_dk": "tower_conc", "ch_brick_old": "tower_brick", "#7a4a2e": "tower_brick"}

## The mapped car park at the beach.
const CAR_PARK := [13040.2, -7733.2, 13014.0, -7742.5, 13009.0, -7725.1, 12997.6, -7684.6, 13026.2, -7677.8, 13027.5, -7683.0, 13034.6, -7711.2, 13039.4, -7730.3]
## The mapped slipway: a ramp down the inland bank to the wall-top path.
const SLIPWAY := [13380.2, -6766.0, 13391.8, -6730.0, 13394.8, -6732.2, 13388.9, -6750.5, 13383.7, -6766.9, 13381.6, -6766.4]

## All surfaces of a model are one surface (tools/blender/lm_sv_grain_coast_merge.gd joins them at import), so that it costs one
## draw call, not one per material. The kind of surface is in the alpha of the vertex colour, in the order of KINDS in the merge
## script; each branch does what the separate material of that kind did.
const ALL := """render_mode diffuse_burley;
global uniform float night;
uniform sampler2D pic_brick : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm_brick : hint_roughness_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D pic_conc : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm_conc : hint_roughness_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D pic_stone : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm_stone : hint_roughness_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D pic_clad : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm_clad : hint_roughness_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D pic_sheet : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm_sheet : hint_roughness_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D pic_grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm_grass : hint_roughness_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D pic_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm_rock : hint_roughness_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rgh_brick : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D rgh_conc : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D rgh_stone : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D rgh_sheet : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D rgh_rock : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform vec3 tint[8];
uniform float per_m[8];
varying flat int kind;
varying vec3 weight;
varying vec3 at;
vec3 photo(int k, vec2 uv) {
	if (k == 0) return texture(pic_brick, uv).rgb;
	if (k == 1 || k == 2) return texture(pic_conc, uv).rgb;
	if (k == 3) return texture(pic_stone, uv).rgb;
	if (k == 4) return texture(pic_clad, uv).rgb;
	if (k == 5) return texture(pic_sheet, uv).rgb;
	if (k == 6) return texture(pic_grass, uv).rgb;
	return texture(pic_rock, uv).rgb;
}
vec3 bump(int k, vec2 uv) {
	if (k == 0) return texture(nrm_brick, uv).rgb;
	if (k == 1 || k == 2) return texture(nrm_conc, uv).rgb;
	if (k == 3) return texture(nrm_stone, uv).rgb;
	if (k == 4) return texture(nrm_clad, uv).rgb;
	if (k == 5) return texture(nrm_sheet, uv).rgb;
	if (k == 6) return texture(nrm_grass, uv).rgb;
	return texture(nrm_rock, uv).rgb;
}
float dull(int k, vec2 uv) {
	if (k == 4 || k == 6) return 1.0;
	if (k == 0) return texture(rgh_brick, uv).r;
	if (k == 1 || k == 2) return texture(rgh_conc, uv).r;
	if (k == 3) return texture(rgh_stone, uv).r;
	if (k == 5) return texture(rgh_sheet, uv).r;
	return texture(rgh_rock, uv).r;
}
void vertex() {
	kind = int(COLOR.a * 12.75 + 0.5);
	NORMAL = CUSTOM0.xyz;            // the exact one (the merge script says why)
	vec3 n = MODEL_NORMAL_MATRIX * NORMAL;
	TANGENT = vec3(0.0, 0.0, -1.0) * abs(n.x) + vec3(1.0, 0.0, 0.0) * abs(n.y) + vec3(1.0, 0.0, 0.0) * abs(n.z);
	TANGENT = inverse(MODEL_NORMAL_MATRIX) * normalize(TANGENT);
	BINORMAL = vec3(0.0, 1.0, 0.0) * abs(n.x) + vec3(0.0, 0.0, -1.0) * abs(n.y) + vec3(0.0, 1.0, 0.0) * abs(n.z);
	BINORMAL = inverse(MODEL_NORMAL_MATRIX) * normalize(BINORMAL);
	weight = pow(abs(n), vec3(14.0));
	weight /= dot(weight, vec3(1.0));
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * (kind < 8 ? per_m[kind] : 1.0) * vec3(1.0, -1.0, 1.0);
}
void fragment() {
	NORMAL_MAP_DEPTH = 0.0;
	if (kind < 8) {                  // the photo laid on from three sides, as Landmarks.pbr does
		vec2 side = at.zy * vec2(-1.0, 1.0);
		ALBEDO = tint[kind] * (photo(kind, at.xy) * weight.z + photo(kind, at.xz) * weight.y + photo(kind, side) * weight.x);
		NORMAL_MAP = bump(kind, at.xy) * weight.z + bump(kind, at.xz) * weight.y + bump(kind, side) * weight.x;
		NORMAL_MAP_DEPTH = 0.6;
		ROUGHNESS = dull(kind, at.xy) * weight.z + dull(kind, at.xz) * weight.y + dull(kind, side) * weight.x;
	} else if (kind == 8) {          // plain colour
		ALBEDO = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
		ROUGHNESS = 0.85;
	} else if (kind < 11) {          // panes: dark by day, some rooms lit after dark
		ALBEDO = vec3(0.022, 0.03, 0.042);
		METALLIC = 0.35;
		ROUGHNESS = 0.2;
		EMISSION = vec3(1.0, 0.7, 0.4) * night * (kind == 9 ? 0.0 : 0.55);
	} else {                         // lamp
		ALBEDO = vec3(0.85, 0.85, 0.8);
		ROUGHNESS = 0.3;
		EMISSION = vec3(1.0, 0.86, 0.62) * 3.0 * night;
	}
}
"""

static var _own := {}      # shader materials: the shared table holds standard ones only
static var _ready := false


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	var out: Array = []
	if key not in ["13_-8", "13_-7"]:
		return out
	for p: Array in PARTS:
		if p[1] == key:
			out.append(_part.bind(String(p[0])))
	if key == "13_-8":
		out.append(_beach)
	out.append(_shore.bind(key))
	return out


static func _materials() -> void:
	if _ready:
		return
	_ready = true
	for k: String in TEX:
		Landmarks._mats[P + k] = Landmarks.pbr_like(TEX[k][0], TEX[k][1], Color(TEX[k][2]))
	# Grain Tower: its own stone, concrete and brick, each brought down to a dark grey-brown
	Landmarks._mats[P + "tower"] = Landmarks.pbr("large_sandstone_blocks_01", 0.5, Color(0.51, 0.52, 0.57))
	Landmarks._mats[P + "tower_conc"] = Landmarks.pbr("Concrete048", 0.4, Color(0.53, 0.53, 0.52))
	Landmarks._mats[P + "tower_brick"] = Landmarks.pbr("Bricks097", 0.6, Color(0.56, 0.59, 0.65))
	for g: Array in [["glass", "0.0"], ["glass_lit", "0.55"]]:       # panes: dark by day, some rooms lit after dark
		_shader(g[0], "global uniform float night;\nvoid fragment() {\n\tALBEDO = vec3(0.022, 0.03, 0.042);\n\tMETALLIC = 0.35;\n\tROUGHNESS = 0.2;\n\tEMISSION = vec3(1.0, 0.7, 0.4) * night * %s;\n}\n" % g[1])
	# concrete of the sea wall: joints from UV (metres along, metres across; UV2 = joint spacing), tint in the mesh colour,
	# dark and weedy towards the water
	var sh := "uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;\nvarying float wy;\nvarying vec2 wx;\n"
	sh += "void vertex() {\n\twy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;\n\twx = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;\n}\n"
	sh += "float h2(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.85); }\nvoid fragment() {\n\tvec3 t = texture(tex, UV * 0.3).rgb;\n\tfloat g = dot(t, vec3(0.333)) / 0.42;\n"
	sh += "\tvec2 q = UV / UV2;\n\tq.x += 0.5 * mod(floor(q.y), 2.0);\n\tvec2 f = abs(fract(q) - 0.5);\n\tvec2 w = fwidth(q) + vec2(0.0001);\n\tvec2 e = smoothstep(vec2(0.5) - 0.022 / UV2 - w, vec2(0.5) - 0.01 / UV2, f);\n"
	sh += "\tfloat j = max(e.x, e.y) * clamp(1.3 - max(w.x, w.y) * 3.0, 0.0, 1.0);\n\tfloat shade = mix(0.86, 1.1, h2(floor(q)));\n\tvec3 c = COLOR.rgb * mix(1.0, g, 0.6) * mix(shade, 1.0, clamp(max(w.x, w.y) * 2.0, 0.0, 1.0)) * (1.0 - 0.45 * j);\n"
	sh += "\tfloat wet = 1.0 - smoothstep(1.5, 2.3, wy + (h2(floor(wx * 0.7)) - 0.5) * 0.25);\n\tALBEDO = mix(c, c * vec3(0.36, 0.38, 0.27), wet);\n\tROUGHNESS = mix(0.92, 0.55, wet);\n}\n"
	_shader("wall", sh)
	(_own[P + "wall"] as ShaderMaterial).set_shader_parameter("tex", load("res://assets/tex/Concrete048/col.jpg"))
	_shader("lamp", "global uniform float night;\nvoid fragment() {\n\tALBEDO = vec3(0.85, 0.85, 0.8);\n\tROUGHNESS = 0.3;\n\tEMISSION = vec3(1.0, 0.86, 0.62) * 3.0 * night;\n}\n")
	# the one material that stands for all of a model's
	_shader("all", ALL)
	var all: ShaderMaterial = _own[P + "all"]
	var tint := PackedVector3Array()
	var per := PackedFloat32Array()
	for k: String in ["brick", "conc", "conc_dk", "stone", "clad", "sheet", "grass", "rock"]:
		var one: StandardMaterial3D = Landmarks._mats[P + k]
		if k != "conc_dk":                            # the same photo as conc
			all.set_shader_parameter("pic_" + k, one.albedo_texture)
			all.set_shader_parameter("nrm_" + k, one.normal_texture)
			if one.roughness_texture != null:
				all.set_shader_parameter("rgh_" + k, one.roughness_texture)
		var lin := one.albedo_color.srgb_to_linear()
		tint.append(Vector3(lin.r, lin.g, lin.b))
		per.append(one.uv1_scale.x)
	all.set_shader_parameter("tint", tint)
	all.set_shader_parameter("per_m", per)


static func _shader(key: String, code: String) -> void:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\n" + code
	var m := ShaderMaterial.new()
	m.shader = sh
	_own[P + key] = m


## One model file under `root`, with this file's materials, drawn between `a` and `b` metres.
static func _model(root: Node3D, file: String, at: Vector3, ang: float, a: float, b: float) -> void:
	var n := LmChatham._blender(P + file + ".glb", file, at.x, at.y, at.z, [], 0.0)
	root.add_child(n)
	if n.get_child_count() == 0:
		return
	(n.get_child(0) as Node3D).rotation.y = ang
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			if src != null and _own.has(src.resource_name):
				mi.set_surface_override_material(s, _own[src.resource_name])
		mi.visibility_range_begin = a
		mi.visibility_range_end = b
		mi.visibility_range_begin_margin = 0.0
		mi.visibility_range_end_margin = 0.0


## The last two models put under `root` are the near and the far one of a thing: one box for both, so that they switch at one place.
static func _one_box(root: Node3D) -> void:
	var two: Array[MeshInstance3D] = []
	var box := AABB()
	for i in [-2, -1]:
		for mi: MeshInstance3D in root.get_child(i).find_children("*", "MeshInstance3D", true, false):
			box = mi.mesh.get_aabb() if two.is_empty() else box.merge(mi.mesh.get_aabb())
			two.append(mi)
	for mi in two:
		mi.custom_aabb = box.grow(0.5)


## Weathered dark grey-brown for Grain Tower, whose model is in pale stone and red brick (see JOINING.txt).
static func tower_tone(n: Node3D) -> Node3D:
	_materials()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			if src != null and TOWER.has(src.resource_name):
				mi.set_surface_override_material(s, Landmarks.mat(P + String(TOWER[src.resource_name])))
	return n


static func _body(faces: PackedVector3Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	body.add_child(cs)
	return body


static func _ring(faces: PackedVector3Array, r: Array, lo: float, hi: float) -> void:
	var n := r.size() / 2
	var ring := PackedVector2Array()
	for i in n:
		ring.append(Vector2(r[i * 2], r[i * 2 + 1]))
	for i in n:
		var a := ring[i]
		var b := ring[(i + 1) % n]
		var a0 := Vector3(a.x, lo, a.y)
		var b0 := Vector3(b.x, lo, b.y)
		var a1 := Vector3(a.x, hi, a.y)
		var b1 := Vector3(b.x, hi, b.y)
		faces.append_array([a0, b0, b1, a0, b1, a1])
	var t := Geometry2D.triangulate_polygon(ring)      # a lid, so that nothing can drop in from above
	for i in t:
		faces.append(Vector3(ring[i].x, hi, ring[i].y))


static func _part(id: String) -> Node3D:
	_materials()
	var root := Node3D.new()
	root.name = "GrainCoast_" + id
	var faces := PackedVector3Array()
	for p: Array in PARTS:
		if p[0] != id:
			continue
		_model(root, id, p[2], p[3], 0.0, NEAR_M)
		if (p[6] as Array).is_empty():       # the mounds: walked on as they are
			for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
				for v in mi.mesh.get_faces():
					faces.append(v + (p[2] as Vector3))
		else:
			_ring(faces, p[6], p[4], p[5])
		_model(root, id + "_far", p[2], p[3], NEAR_M, FAR_M)
		_one_box(root)
	root.add_child(_body(faces))
	return root


## Car park surface, stones, bollards, lamp, board, signs, bin, poles and wires.
static func _beach() -> Node3D:
	_materials()
	var root := Node3D.new()
	root.name = "GrainCoast_beach"
	_model(root, "beach", Vector3(13035.0, 0.0, -7715.0), 0.0, 0.0, 200.0)
	_model(root, "beach_far", Vector3(13035.0, 0.0, -7715.0), 0.0, 200.0, 700.0)
	_one_box(root)
	var k := Landmarks.Kit.new()
	var faces := _chalk(k)
	var chalk := Landmarks._batch(k, "Chalk")
	for g: Node in chalk.find_children("*", "GeometryInstance3D", true, false):       # it lies on the ground: its shadow is never seen
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(chalk)
	for b: Array in BLOCKS:
		var bs := Basis(Vector3.UP, b[3])
		var o := Vector3(b[0], b[1], b[2])
		var c := [Vector3(-b[4], 0, -b[5]) * 0.5, Vector3(b[4], 0, -b[5]) * 0.5, Vector3(b[4], 0, b[5]) * 0.5, Vector3(-b[4], 0, b[5]) * 0.5]
		var up := Vector3(0.0, b[6], 0.0)
		for i in 4:
			var p: Vector3 = o + bs * (c[i] as Vector3)
			var q: Vector3 = o + bs * (c[(i + 1) % 4] as Vector3)
			faces.append_array([p, q, q + up, p, q + up, p + up])
		var t: Array = c.map(func(v: Vector3) -> Vector3: return o + bs * v + up)
		faces.append_array([t[0], t[1], t[2], t[0], t[2], t[3]])
	root.add_child(_body(faces))
	return root


## Height of the chalk at a place, from the table, and never under the ground.
static func _chalk_y(x: float, z: float) -> float:
	var w: int = CHALK_AT[2]
	var fx := clampf(x - CHALK_AT[0], 0.0, w - 1.001)
	var fz := clampf(z - CHALK_AT[1], 0.0, CHALK.size() / w - 1.001)
	var a := int(fx)
	var b := int(fz)
	var k := b * w + a
	return maxf(LmSvGrainVillage.top(x, z) + 0.03, 9.0 + 0.01 * lerpf(lerpf(CHALK[k], CHALK[k + 1], fx - a), lerpf(CHALK[k + w], CHALK[k + w + 1], fx - a), fz - b))


## The car park's chalk, over the ground and the road surfaces drawn there, with an edge running down into the ground.
## Returns its faces: it is stood and driven on as drawn.
static func _chalk(k: Landmarks.Kit) -> PackedVector3Array:
	LmChatham._drape(k, CAR_PARK, 0.0, P + "chalk", 1.4)
	var part := k.root.get_child(k.root.get_child_count() - 1) as Landmarks.Part
	var a := part.arrays()
	var vs: PackedVector3Array = a[0]
	var ns: PackedVector3Array = a[1]
	for i in vs.size():
		vs[i].y = _chalk_y(vs[i].x, vs[i].z)
	part.free()
	var ring := PackedVector2Array()
	for i in range(0, CAR_PARK.size(), 2):
		ring.append(Vector2(CAR_PARK[i], CAR_PARK[i + 1]))
	var wide: PackedVector2Array = Geometry2D.offset_polygon(ring, 1.2, Geometry2D.JOIN_MITER)[0]
	var n := ring.size()
	var far := PackedVector2Array()      # the outer corner belonging to each inner one
	for p in ring:
		var best := wide[0]
		for q in wide:
			if q.distance_to(p) < best.distance_to(p):
				best = q
		far.append(best)
	for i in n:
		var j := (i + 1) % n
		var m := maxi(1, ceili(ring[i].distance_to(ring[j]) / 1.4))
		for s in m:
			var q: Array = []
			for e: Array in [[ring, s, 0.0], [ring, s + 1, 0.0], [far, s + 1, 0.4], [far, s, 0.4]]:
				var p: Vector2 = (e[0] as PackedVector2Array)[i].lerp((e[0] as PackedVector2Array)[j], float(e[1]) / m)
				var o: Vector2 = ring[i].lerp(ring[j], float(e[1]) / m)
				q.append(Vector3(p.x, _chalk_y(o.x, o.y) - float(e[2]), p.y))
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				var u: Vector3 = q[t[0]]
				var v: Vector3 = q[t[1]]
				var w: Vector3 = q[t[2]]
				vs.append_array([u, w, v] if (v - u).cross(w - u).y > 0.0 else [u, v, w])
				ns.append_array([Vector3.UP, Vector3.UP, Vector3.UP])
	var np := Landmarks.raw_part(vs, ns)
	np.material_override = Landmarks.mat(P + "chalk")
	k.root.add_child(np)
	return vs


## Sea wall pieces gathered into one mesh: every point carries a tint, metres along and across, and the joint spacing.
class Wall:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()

	## a, b on one side, d, c on the other: a -> b runs along the wall (s0 .. s1), a -> d across it (t0 .. t1).
	func quad(a: Vector3, b: Vector3, c_: Vector3, d: Vector3, s0: float, s1: float, t0: float, t1: float, col: Color, joint: Vector2, up: Vector3) -> void:
		var nn := (b - a).cross(d - a) + (d - c_).cross(b - c_)
		var flip := nn.dot(up) < 0.0      # Godot's front is clockwise
		nn = (-nn if flip else nn).normalized()
		var p := [a, b, c_, d]
		var q := [Vector2(s0, t0), Vector2(s1, t0), Vector2(s1, t1), Vector2(s0, t1)]
		for i in ([0, 1, 2, 0, 2, 3] if flip else [0, 2, 1, 0, 3, 2]):
			v.append(p[i])
			uv.append(q[i])
			n.append(nn)
			c.append(col)
			uv2.append(joint)

	func node(mat: Material) -> MeshInstance3D:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = mat
		mi.visibility_range_end = 2400.0       # from the middle of a tile's wall
		return mi


## The wall's four lengths: [flat top tint, slope tint, top joint, slope joint, parapet height]. 0 north: pinkish promenade with a
## solid parapet; 1 middle: plain path, square blocks; 2 by the causeway: slabs below a band of old brick and stone setts;
## 3 south: a chalk-white strip, then a brown-grey apron of slabs. Where one gives way to the next is not known.
const LENGTHS := [
	["#8b827a", "#6f6c63", Vector2(4.0, 9.0), Vector2(3.0, 2.2), 0.6],
	["#8f8b80", "#6b685f", Vector2(4.0, 9.0), Vector2(1.1, 1.1), 0.0],
	["#7f7b70", "#6b685f", Vector2(4.0, 9.0), Vector2(3.6, 1.9), 0.0],
	["#aaa697", "#645e53", Vector2(60.0, 60.0), Vector2(3.6, 2.4), 0.0],
]
const SETTS := "#4a4139"


## Sea wall, slipway, fingerposts and small things of the shore in one tile.
static func _shore(key: String) -> Node3D:
	_materials()
	var root := Node3D.new()
	root.name = "GrainCoast_shore"
	var tile := Vector2i(int(key.get_slice("_", 0)), int(key.get_slice("_", 1)))
	for f: Array in FINGERS:
		if Vector2i(floori(f[0] / 1000.0), floori(f[2] / 1000.0)) == tile:
			_model(root, "finger", Vector3(f[0], f[1], f[2]), f[3], 0.0, 200.0)
	var body := PackedVector3Array()
	for f: Array in FITTINGS:
		if floori(f[3] / 1000.0) != tile.y:
			continue
		var before := root.get_child_count()
		_model(root, f[0], Vector3(f[1], f[2], f[3]), f[4], 0.0, 260.0)
		if f[0] != "steps":
			var xf := Transform3D(Basis(Vector3.UP, f[4]), Vector3(f[1], f[2], f[3]))
			for mi: MeshInstance3D in root.get_child(before).find_children("*", "MeshInstance3D", true, false):
				for v in mi.mesh.get_faces():
					body.append(xf * v)
		if f[0] == "rocks":
			_model(root, "rocks_far", Vector3(f[1], f[2], f[3]), f[4], 260.0, 900.0)
			_one_box(root)
	# rows of [back x, z, edge x, z, edge height, foot x, z, length]
	var m := Wall.new()        # all of the tile's lengths in one mesh, one draw call
	for w: Array in WALL:
		var n := w.size() / 8
		for i in n - 1:
			var o := i * 8
			if floori(w[o + 3] / 1000.0) == tile.y:
				var a: Array = _points(w, o)
				var b: Array = _points(w, o + 8)
				var L: Array = LENGTHS[int(w[o + 7])]
				var top := Color(L[0]).srgb_to_linear()
				var low := Color(L[1]).srgb_to_linear()
				var s0 := i * 5.0
				var s1 := s0 + 5.0
				var out: Vector3 = ((a[2] - a[1]) as Vector3).normalized()
				m.quad(a[0], b[0], b[1], a[1], s0, s1, 0.0, 1.2, top, Vector2(4.0, 9.0), -out)
				m.quad(a[1], b[1], b[2], a[2], s0, s1, 0.4, 0.4 + (a[1] as Vector3).distance_to(a[2]), top, L[2], Vector3.UP)
				var deep := (a[2] as Vector3).distance_to(a[3])
				var from := 0.0
				if int(w[o + 7]) == 2:
					from = 0.26
					m.quad(a[2], b[2], (b[2] as Vector3).lerp(b[3], from), (a[2] as Vector3).lerp(a[3], from), s0, s1, 0.0, deep * from, Color(SETTS).srgb_to_linear(), Vector2(0.36, 0.2), Vector3.UP)
				m.quad((a[2] as Vector3).lerp(a[3], from), (b[2] as Vector3).lerp(b[3], from), b[3], a[3], s0, s1, deep * from, deep, low, L[3], Vector3.UP)
				if int(w[o + 7]) == 0 and i > 1 and i != 12 and i != 13:      # low kerb on the land side, open at the steps
					var kh := Vector3(0.0, 0.16, 0.0)
					var ka: Vector3 = a[1] + out * 0.22
					var kb: Vector3 = b[1] + out * 0.22
					m.quad(ka, kb, kb + kh, ka + kh, s0, s1, 0.0, 0.16, top, Vector2(4.0, 9.0), out)
					m.quad(a[1], b[1], b[1] + kh, a[1] + kh, s0, s1, 0.0, 0.16, top, Vector2(4.0, 9.0), -out)
					m.quad(a[1] + kh, b[1] + kh, kb + kh, ka + kh, s0, s1, 0.0, 0.22, top, Vector2(4.0, 9.0), Vector3.UP)
				if L[4] > 0.0 and i > 1:
					var h := Vector3(0.0, L[4], 0.0)
					var a2: Vector3 = a[2] - out * 0.3
					var b2: Vector3 = b[2] - out * 0.3
					m.quad(a2, b2, b2 + h, a2 + h, s0, s1, 0.0, L[4], top, Vector2(4.0, 9.0), -out)
					m.quad(a[2], b[2], b[2] + h, a[2] + h, s0, s1, 0.0, L[4], top, Vector2(4.0, 9.0), out)
					m.quad(a2 + h, b2 + h, b[2] + h, a[2] + h, s0, s1, 0.0, 0.3, top, Vector2(4.0, 9.0), Vector3.UP)
	if not m.v.is_empty():
		root.add_child(m.node(_own[P + "wall"]))
		body.append_array(m.v)
	if not body.is_empty():
		root.add_child(_body(body))
	if key == "13_-7":
		var k := Landmarks.Kit.new()
		LmChatham._drape(k, SLIPWAY, 0.1, P + "slip", 2.0)
		for q: Array in WHITE_POSTS:
			k.box(q[0], q[1] - 0.3, q[2], 0.11, 1.0, 0.11, P + "render", false)
		root.add_child(Landmarks._batch(k, "Slipway"))
	return root


static func _points(w: Array, o: int) -> Array:
	var y: float = w[o + 4]
	return [Vector3(w[o], y - 1.2, w[o + 1]), Vector3(w[o], y, w[o + 1]), Vector3(w[o + 2], y, w[o + 3]), Vector3(w[o + 5], -0.9, w[o + 6])]


# Written by the placing script from the map outlines and the LIDAR ground.
# [part, tile, position, angle, collision bottom, collision top, outline]
const PARTS := [
	["battery", "13_-7", Vector3(13357.0, 0.0, -6457.0), 0.0, 0.0, 0.0, []],      # collides with its own mesh
	["shed_a", "13_-7", Vector3(13360.00, 4.77, -6824.50), -0.0848, 3.6, 9.6, [13360.0, -6824.5, 13375.3, -6823.2, 13376.1, -6832.1, 13360.8, -6833.4]],
	["shed_b", "13_-7", Vector3(13364.60, 4.86, -6856.70), -1.8228, 3.9, 7.8, [13364.6, -6856.7, 13362.0, -6846.6, 13369.2, -6844.8, 13371.8, -6854.9]],
]
const BLOCKS := [       # solid boxes for the props of the beach model: x, y, z, angle, width, depth, height
	[13037.6, 9.83, -7735.0, 5.890, 1.45, 0.72, 0.92],
	[13034.37, 9.99, -7736.14, 5.978, 1.45, 0.72, 0.92],
	[13031.14, 10.22, -7737.29, 5.943, 1.45, 0.72, 0.92],
	[13027.91, 10.29, -7738.43, 6.013, 1.45, 0.72, 0.92],
	[13024.69, 10.33, -7739.57, 5.908, 1.45, 0.72, 0.92],
	[13021.46, 10.56, -7740.71, 5.960, 1.45, 0.72, 0.92],
	[13018.23, 10.68, -7741.86, 5.995, 1.45, 0.72, 0.92],
	[13015.0, 10.72, -7743.0, 5.873, 1.45, 0.72, 0.92],
	[13040.7, 9.78, -7733.8, 0.000, 0.2, 0.2, 0.8],
	[13042.0, 9.78, -7733.8, 0.000, 0.2, 0.2, 0.8],
	[13043.3, 9.78, -7733.8, 0.000, 0.2, 0.2, 0.8],
	[13046.0, 9.78, -7733.8, 0.000, 0.2, 0.2, 0.8],
	[13047.4, 9.78, -7733.8, 0.000, 0.2, 0.2, 0.8],
	[13036.6, 9.78, -7724.4, 1.920, 0.2, 0.2, 5],
	[13049.4, 9.63, -7738.9, 0.175, 1.0, 0.4, 0.9],
	[13041.0, 9.74, -7736.6, 2.793, 0.45, 0.45, 1.0],
	[13034.6, 9.84, -7726.6, 2.269, 1.6, 0.15, 1.9],
	[13038.7, 9.79, -7733.2, 1.571, 1.1, 0.12, 2.0],
	[13036.0, 9.79, -7720.5, 0.297, 0.28, 0.28, 8],
	[13028.4, 9.94, -7692.6, 0.271, 0.28, 0.28, 8],
	[13021.6, 10.28, -7667.4, 0.262, 0.28, 0.28, 8],
	[13012.6, 10.55, -7639.6, 0.489, 0.28, 0.28, 8],
	[13022.56, 10.15, -7682.05, 1.089, 0.16, 0.16, 2.6],
	[13025.44, 10.15, -7687.55, 1.089, 0.16, 0.16, 2.6],
]

const WALL := [
	[
		13184.1, -7719.6, 13185.5, -7722.8, 2.72, 13192.5, -7738.7, 0,
		13188.5, -7718.1, 13189.7, -7721.4, 3.44, 13195.4, -7737.9, 0,
		13193.2, -7717.2, 13194.2, -7720.5, 4.20, 13198.7, -7735.8, 0,
		13198.0, -7716.1, 13199.0, -7719.5, 4.30, 13202.8, -7732.7, 0,
		13203.0, -7714.1, 13204.2, -7717.4, 4.46, 13207.9, -7731.2, 0,
		13206.6, -7712.7, 13208.0, -7716.0, 4.66, 13212.6, -7731.6, 0,
		13210.4, -7711.2, 13211.9, -7714.4, 4.85, 13217.1, -7728.6, 0,
		13214.5, -7709.6, 13216.1, -7712.7, 5.03, 13223.3, -7726.5, 0,
		13219.9, -7708.6, 13221.9, -7711.5, 5.12, 13230.2, -7723.5, 0,
		13225.1, -7707.0, 13227.5, -7709.6, 5.31, 13238.2, -7720.8, 0,
		13227.6, -7702.0, 13230.4, -7704.1, 5.50, 13244.3, -7714.7, 0,
		13229.8, -7696.9, 13232.9, -7698.6, 5.61, 13250.7, -7708.6, 0,
		13231.8, -7692.0, 13235.0, -7693.4, 5.71, 13254.1, -7702.1, 0,
		13233.7, -7687.2, 13236.9, -7688.5, 5.68, 13256.3, -7696.6, 0,
		13235.5, -7682.5, 13238.7, -7683.8, 5.69, 13257.4, -7691.5, 0,
		13237.3, -7677.9, 13240.6, -7679.2, 5.70, 13259.1, -7686.9, 0,
		13239.3, -7673.3, 13242.5, -7674.6, 5.73, 13261.0, -7682.3, 0,
		13241.2, -7668.6, 13244.4, -7670.0, 5.71, 13261.9, -7677.3, 0,
		13243.1, -7664.0, 13246.3, -7665.4, 5.69, 13263.6, -7672.6, 0,
		13245.0, -7659.4, 13248.3, -7660.8, 5.66, 13265.8, -7668.1, 0,
		13247.0, -7654.8, 13250.2, -7656.2, 5.65, 13268.5, -7663.8, 0,
		13248.9, -7650.2, 13252.1, -7651.5, 5.59, 13270.4, -7659.2, 0,
		13250.8, -7645.6, 13254.1, -7646.9, 5.58, 13271.6, -7654.2, 0,
		13252.8, -7641.0, 13256.0, -7642.3, 5.59, 13273.3, -7649.4, 0,
		13254.7, -7636.3, 13257.9, -7637.6, 5.64, 13275.3, -7644.7, 0,
		13256.6, -7631.7, 13259.8, -7633.0, 5.62, 13277.9, -7640.3, 0,
		13258.4, -7627.0, 13261.6, -7628.3, 5.56, 13279.9, -7635.6, 0,
		13260.3, -7622.4, 13263.5, -7623.7, 5.55, 13282.2, -7631.1, 0,
		13262.1, -7617.7, 13265.4, -7619.0, 5.55, 13284.3, -7626.6, 0,
		13264.0, -7613.1, 13267.2, -7614.4, 5.56, 13286.2, -7622.0, 0,
		13265.9, -7608.5, 13269.1, -7609.8, 5.56, 13287.1, -7617.0, 0,
		13267.8, -7603.8, 13271.0, -7605.1, 5.56, 13288.9, -7612.3, 0,
		13269.7, -7599.2, 13272.9, -7600.5, 5.50, 13291.0, -7607.7, 0,
		13271.6, -7594.6, 13274.8, -7595.9, 5.48, 13293.5, -7603.4, 0,
		13273.5, -7590.0, 13276.8, -7591.3, 5.48, 13295.4, -7598.8, 0,
		13275.4, -7585.4, 13278.7, -7586.7, 5.49, 13296.7, -7594.0, 0,
		13277.3, -7580.7, 13280.6, -7582.1, 5.51, 13298.3, -7589.3, 0,
		13279.2, -7576.1, 13282.5, -7577.5, 5.55, 13300.3, -7584.7, 0,
		13281.1, -7571.5, 13284.3, -7572.8, 5.57, 13302.7, -7580.2, 0,
		13282.9, -7566.8, 13286.2, -7568.1, 5.57, 13304.8, -7575.5, 0,
		13284.9, -7562.2, 13288.1, -7563.4, 5.57, 13307.4, -7571.0, 0,
		13286.7, -7557.5, 13290.0, -7558.8, 5.57, 13309.6, -7566.3, 0,
		13288.6, -7552.8, 13291.9, -7554.1, 5.57, 13311.9, -7561.7, 0,
		13290.5, -7548.2, 13293.7, -7549.4, 5.57, 13314.2, -7557.2, 0,
		13292.3, -7543.6, 13295.6, -7544.8, 5.57, 13316.3, -7552.7, 0,
		13294.2, -7538.9, 13297.4, -7540.2, 5.57, 13318.7, -7548.4, 0,
		13296.0, -7534.3, 13299.3, -7535.6, 5.57, 13320.5, -7544.0, 0,
		13298.0, -7529.7, 13301.2, -7531.0, 5.56, 13321.8, -7539.2, 0,
		13299.9, -7525.1, 13303.2, -7526.4, 5.56, 13323.4, -7534.4, 0,
		13301.9, -7520.5, 13305.1, -7521.7, 5.57, 13325.3, -7529.5, 0,
		13303.8, -7515.8, 13307.1, -7517.0, 5.58, 13327.1, -7524.3, 0,
		13305.6, -7511.0, 13308.9, -7512.1, 5.56, 13329.1, -7518.9, 0,
		13306.6, -7505.9, 13310.0, -7506.9, 5.50, 13330.4, -7512.9, 0,
		13309.2, -7501.5, 13312.6, -7502.3, 5.49, 13333.1, -7507.4, 0,
		13309.9, -7496.3, 13313.4, -7497.0, 5.47, 13334.2, -7501.2, 0,
		13310.6, -7491.2, 13314.0, -7491.7, 5.42, 13335.0, -7495.2, 0,
		13311.2, -7486.1, 13314.6, -7486.5, 5.37, 13335.7, -7489.4, 0,
		13311.8, -7481.0, 13315.1, -7481.4, 5.36, 13335.7, -7483.9, 0,
		13312.5, -7476.0, 13315.6, -7476.4, 5.38, 13336.1, -7478.8, 1,
		13313.2, -7471.1, 13316.2, -7471.4, 5.42, 13337.2, -7473.8, 1,
		13313.8, -7466.1, 13316.8, -7466.4, 5.45, 13339.7, -7469.0, 1,
		13314.3, -7461.1, 13317.3, -7461.5, 5.48, 13340.2, -7464.0, 1,
		13314.9, -7456.1, 13317.9, -7456.5, 5.47, 13340.8, -7459.0, 1,
		13315.5, -7451.2, 13318.5, -7451.5, 5.45, 13340.8, -7454.0, 1,
		13316.0, -7446.2, 13319.0, -7446.5, 5.42, 13340.8, -7448.9, 1,
		13316.5, -7441.2, 13319.4, -7441.5, 5.42, 13340.6, -7443.8, 1,
		13316.9, -7436.2, 13319.9, -7436.5, 5.47, 13340.5, -7438.5, 1,
		13317.3, -7431.2, 13320.3, -7431.5, 5.55, 13340.4, -7433.4, 1,
		13317.7, -7426.2, 13320.6, -7426.5, 5.63, 13340.4, -7428.5, 1,
		13317.9, -7421.3, 13320.9, -7421.6, 5.67, 13340.6, -7423.8, 1,
		13317.2, -7416.8, 13320.2, -7417.2, 5.68, 13339.8, -7419.7, 1,
		13318.9, -7412.5, 13321.9, -7412.9, 5.66, 13341.5, -7415.8, 1,
		13319.3, -7407.6, 13322.3, -7408.1, 5.61, 13339.7, -7411.0, 1,
		13319.7, -7402.7, 13322.6, -7403.3, 5.59, 13337.8, -7406.2, 1,
		13320.2, -7397.8, 13323.2, -7398.4, 5.64, 13337.3, -7401.4, 1,
		13321.6, -7393.1, 13324.5, -7393.7, 5.56, 13338.5, -7397.0, 1,
		13323.3, -7388.4, 13326.2, -7389.1, 5.40, 13339.3, -7392.3, 1,
		13324.6, -7383.6, 13327.5, -7384.3, 5.31, 13340.4, -7387.4, 1,
		13325.6, -7378.7, 13328.5, -7379.3, 5.29, 13341.4, -7382.3, 1,
		13326.6, -7373.7, 13329.5, -7374.4, 5.22, 13342.4, -7377.2, 1,
		13327.7, -7368.8, 13330.7, -7369.4, 5.11, 13343.7, -7372.1, 1,
		13328.8, -7363.9, 13331.7, -7364.5, 5.07, 13345.6, -7367.2, 1,
		13329.8, -7358.9, 13332.7, -7359.5, 5.09, 13346.8, -7362.2, 1,
		13330.6, -7354.0, 13333.5, -7354.5, 5.17, 13347.7, -7357.2, 1,
		13331.5, -7349.0, 13334.4, -7349.6, 5.17, 13348.1, -7352.1, 1,
		13332.4, -7344.1, 13335.3, -7344.7, 5.08, 13349.2, -7347.2, 1,
		13333.3, -7339.2, 13336.2, -7339.8, 5.06, 13350.1, -7342.3, 1,
		13334.2, -7334.3, 13337.2, -7334.9, 5.11, 13350.5, -7337.4, 1,
		13335.1, -7329.4, 13338.1, -7330.0, 5.28, 13351.2, -7332.5, 1,
		13336.0, -7324.5, 13338.9, -7325.1, 5.32, 13352.2, -7327.6, 1,
		13336.9, -7319.6, 13339.9, -7320.2, 5.37, 13353.7, -7322.9, 1,
		13337.9, -7314.7, 13340.9, -7315.3, 5.27, 13354.7, -7318.0, 1,
		13338.9, -7309.8, 13341.8, -7310.4, 5.22, 13355.4, -7313.0, 1,
		13339.9, -7304.9, 13342.8, -7305.4, 5.12, 13355.9, -7307.9, 1,
		13340.8, -7299.9, 13343.8, -7300.5, 5.03, 13356.7, -7302.9, 1,
		13341.7, -7295.0, 13344.6, -7295.5, 4.95, 13357.6, -7297.9, 1,
		13342.5, -7290.1, 13345.4, -7290.6, 4.82, 13359.3, -7293.1, 1,
		13343.3, -7285.1, 13346.3, -7285.6, 4.74, 13360.2, -7288.1, 1,
		13344.2, -7280.2, 13347.2, -7280.7, 4.73, 13360.7, -7283.1, 1,
		13345.1, -7275.3, 13348.0, -7275.8, 4.80, 13361.1, -7278.1, 1,
		13346.0, -7270.4, 13348.9, -7270.9, 4.84, 13361.9, -7273.2, 1,
		13346.8, -7265.4, 13349.8, -7266.0, 4.87, 13362.5, -7268.2, 1,
		13347.7, -7260.5, 13350.6, -7261.0, 4.80, 13364.2, -7263.5, 1,
		13348.5, -7255.6, 13351.5, -7256.1, 4.79, 13365.1, -7258.6, 1,
		13349.4, -7250.7, 13352.4, -7251.2, 4.84, 13365.8, -7253.7, 1,
		13350.2, -7245.8, 13353.2, -7246.3, 4.98, 13366.8, -7248.8, 1,
		13351.1, -7240.8, 13354.0, -7241.4, 4.97, 13367.6, -7243.9, 1,
		13352.0, -7235.9, 13354.9, -7236.5, 4.98, 13367.7, -7238.9, 1,
		13353.0, -7231.0, 13355.9, -7231.6, 4.85, 13368.9, -7234.0, 1,
		13354.0, -7226.1, 13356.9, -7226.7, 4.80, 13369.9, -7229.1, 1,
		13354.8, -7221.2, 13357.8, -7221.7, 4.79, 13370.8, -7224.1, 1,
		13355.7, -7216.2, 13358.6, -7216.8, 4.84, 13371.4, -7219.2, 1,
		13356.6, -7211.3, 13359.5, -7211.9, 4.82, 13372.5, -7214.3, 1,
		13357.6, -7206.4, 13360.5, -7207.0, 4.74, 13374.1, -7209.5, 1,
		13358.5, -7201.5, 13361.5, -7202.1, 4.65, 13375.1, -7204.6, 1,
		13359.5, -7196.6, 13362.4, -7197.2, 4.65, 13376.0, -7199.7, 1,
		13360.3, -7191.7, 13363.3, -7192.2, 4.76, 13375.9, -7194.6, 1,
		13361.2, -7186.8, 13364.2, -7187.3, 4.79, 13376.5, -7189.6, 1,
		13362.1, -7181.8, 13365.0, -7182.4, 4.81, 13377.1, -7184.6, 1,
		13362.9, -7176.9, 13365.9, -7177.4, 4.76, 13378.9, -7179.8, 1,
		13363.8, -7172.0, 13366.8, -7172.5, 4.80, 13379.9, -7174.9, 1,
		13364.7, -7167.0, 13367.6, -7167.6, 4.89, 13381.5, -7170.1, 1,
		13365.4, -7162.1, 13368.4, -7162.6, 5.06, 13382.3, -7165.2, 1,
		13366.3, -7157.2, 13369.3, -7157.7, 5.09, 13383.1, -7160.2, 1,
		13367.2, -7152.3, 13370.1, -7152.8, 5.03, 13382.6, -7155.0, 1,
		13368.0, -7147.3, 13371.0, -7147.9, 4.93, 13383.7, -7150.1, 1,
		13369.0, -7142.4, 13371.9, -7142.9, 4.91, 13384.8, -7145.2, 1,
		13369.8, -7137.5, 13372.8, -7138.0, 4.94, 13386.4, -7140.4, 1,
		13370.7, -7132.5, 13373.7, -7133.1, 4.99, 13387.3, -7135.4, 1,
		13371.6, -7127.6, 13374.6, -7128.1, 4.94, 13387.3, -7130.3, 1,
		13372.6, -7122.7, 13375.5, -7123.2, 4.76, 13386.9, -7125.0, 1,
		13373.6, -7117.7, 13376.6, -7118.2, 4.57, 13387.4, -7119.8, 1,
		13374.7, -7112.8, 13377.7, -7113.2, 4.39, 13389.0, -7114.7, 1,
		13375.8, -7107.8, 13378.8, -7108.1, 4.24, 13390.1, -7109.4, 1,
		13376.4, -7102.7, 13379.4, -7103.0, 4.12, 13390.7, -7104.1, 1,
		13376.9, -7097.7, 13379.8, -7098.0, 3.99, 13391.1, -7098.9, 1,
		13377.3, -7092.7, 13380.3, -7093.0, 3.90, 13392.3, -7094.0, 1,
		13377.6, -7087.9, 13380.6, -7088.2, 3.84, 13395.2, -7089.8, 1,
		13377.9, -7083.1, 13380.9, -7083.5, 3.81, 13395.7, -7085.7, 1,
		13378.2, -7078.3, 13381.2, -7078.9, 3.80, 13395.9, -7081.7, 1,
		13379.6, -7073.6, 13382.5, -7074.3, 3.80, 13397.2, -7077.5, 1,
		13381.1, -7068.9, 13383.9, -7069.5, 3.82, 13397.8, -7072.6, 1,
		13382.6, -7064.1, 13385.4, -7064.6, 3.84, 13399.3, -7067.4, 1,
		13383.2, -7058.9, 13385.7, -7059.4, 3.85, 13400.5, -7061.8, 2,
		13383.6, -7053.8, 13386.1, -7054.1, 3.87, 13401.0, -7056.0, 2,
		13384.1, -7048.7, 13386.5, -7049.0, 3.89, 13401.1, -7050.5, 2,
		13384.6, -7043.7, 13387.0, -7043.9, 3.88, 13401.1, -7045.3, 2,
		13385.1, -7038.8, 13387.5, -7039.0, 3.89, 13401.4, -7040.4, 2,
		13385.8, -7033.8, 13388.2, -7034.1, 3.92, 13402.4, -7035.5, 2,
		13386.5, -7028.9, 13388.8, -7029.1, 3.97, 13404.3, -7030.8, 2,
		13387.1, -7023.9, 13389.5, -7024.2, 4.01, 13405.6, -7025.9, 2,
		13387.6, -7018.9, 13390.0, -7019.2, 4.02, 13406.1, -7021.0, 2,
		13388.1, -7014.0, 13390.5, -7014.2, 4.05, 13406.3, -7015.9, 2,
		13388.5, -7009.0, 13390.9, -7009.2, 4.08, 13406.1, -7010.9, 2,
		13388.9, -7004.0, 13391.3, -7004.2, 4.07, 13406.0, -7005.8, 2,
		13389.4, -6999.0, 13391.8, -6999.3, 4.08, 13406.2, -7000.7, 2,
		13390.1, -6994.0, 13392.5, -6994.3, 4.07, 13406.3, -6995.7, 2,
		13390.8, -6989.1, 13393.2, -6989.3, 4.05, 13407.3, -6990.7, 2,
		13391.5, -6984.1, 13393.9, -6984.3, 4.03, 13409.4, -6985.8, 2,
		13392.1, -6979.1, 13394.5, -6979.4, 4.02, 13410.6, -6980.9, 2,
		13392.6, -6974.2, 13395.0, -6974.4, 3.98, 13411.2, -6976.0, 2,
		13393.0, -6969.2, 13395.4, -6969.4, 3.97, 13411.2, -6971.1, 2,
		13393.4, -6964.2, 13395.7, -6964.5, 3.97, 13411.1, -6966.0, 2,
		13393.6, -6959.2, 13396.0, -6959.4, 3.96, 13411.0, -6960.9, 2,
		13394.0, -6954.1, 13396.4, -6954.3, 3.94, 13411.2, -6955.6, 2,
		13394.5, -6949.0, 13396.9, -6949.2, 3.91, 13411.7, -6950.1, 2,
		13395.0, -6943.9, 13397.4, -6944.0, 3.89, 13412.4, -6944.4, 2,
		13394.7, -6938.8, 13397.1, -6938.8, 3.88, 13412.1, -6938.8, 2,
		13394.5, -6933.7, 13396.9, -6933.6, 3.88, 13411.9, -6933.3, 2,
		13394.3, -6928.6, 13396.7, -6928.5, 3.88, 13411.3, -6928.0, 2,
		13394.0, -6923.6, 13396.4, -6923.5, 3.88, 13410.9, -6922.8, 2,
		13393.8, -6918.6, 13396.2, -6918.5, 3.88, 13410.9, -6917.8, 2,
		13393.6, -6913.6, 13396.0, -6913.5, 3.88, 13411.0, -6912.8, 2,
		13393.5, -6908.6, 13395.9, -6908.5, 3.87, 13410.8, -6907.8, 2,
		13393.4, -6903.6, 13395.8, -6903.5, 3.87, 13410.8, -6902.8, 2,
		13393.4, -6898.7, 13395.8, -6898.6, 3.86, 13410.9, -6898.0, 2,
		13393.3, -6893.7, 13395.7, -6893.7, 3.85, 13411.0, -6893.2, 2,
		13393.2, -6888.8, 13395.6, -6888.8, 3.84, 13410.9, -6888.6, 2,
		13393.2, -6883.9, 13395.6, -6883.9, 3.83, 13410.9, -6884.0, 2,
		13393.3, -6879.0, 13395.7, -6879.0, 3.83, 13411.0, -6879.4, 2,
		13393.4, -6874.1, 13395.8, -6874.1, 3.85, 13410.9, -6874.6, 2,
		13393.5, -6869.1, 13395.9, -6869.2, 3.86, 13410.9, -6869.7, 2,
		13393.5, -6864.1, 13395.9, -6864.2, 3.87, 13410.9, -6864.8, 2,
		13393.6, -6859.1, 13396.0, -6859.2, 3.87, 13410.8, -6859.8, 2,
		13393.7, -6854.1, 13396.0, -6854.2, 3.88, 13410.8, -6854.8, 2,
		13393.7, -6849.1, 13396.1, -6849.2, 3.88, 13410.8, -6849.8, 2,
		13393.9, -6844.1, 13396.3, -6844.2, 3.88, 13411.0, -6844.9, 2,
		13394.2, -6839.1, 13396.6, -6839.2, 3.88, 13411.2, -6839.9, 2,
		13394.4, -6834.1, 13396.8, -6834.2, 3.88, 13411.2, -6834.9, 2,
		13394.6, -6829.1, 13397.0, -6829.2, 3.88, 13410.9, -6829.9, 2,
		13394.8, -6824.1, 13397.2, -6824.3, 3.89, 13411.0, -6824.9, 2,
		13395.1, -6819.2, 13397.5, -6819.3, 3.86, 13411.3, -6819.9, 2,
		13395.5, -6814.2, 13397.9, -6814.3, 3.82, 13412.0, -6815.1, 2,
		13395.9, -6809.3, 13398.3, -6809.4, 3.80, 13412.3, -6810.3, 2,
		13396.3, -6804.3, 13398.7, -6804.5, 3.82, 13412.7, -6805.5, 2,
		13396.9, -6799.4, 13399.3, -6799.5, 3.86, 13412.4, -6800.5, 2,
		13397.8, -6794.4, 13400.1, -6794.5, 4.01, 13414.6, -6795.5, 2,
		13398.5, -6789.4, 13400.8, -6789.5, 3.86, 13420.6, -6790.5, 2,
		13398.3, -6784.3, 13400.7, -6784.4, 3.55, 13420.8, -6785.0, 2,
		13398.2, -6779.2, 13400.6, -6779.3, 3.22, 13421.0, -6779.7, 2,
		13398.1, -6774.2, 13400.5, -6774.2, 3.26, 13421.8, -6774.7, 2,
		13398.2, -6769.2, 13400.6, -6769.3, 3.66, 13421.9, -6769.8, 2,
		13398.2, -6764.3, 13400.6, -6764.3, 4.08, 13421.9, -6765.1, 2,
		13398.2, -6759.3, 13400.6, -6759.4, 4.32, 13417.7, -6760.1, 2,
		13398.2, -6754.3, 13400.6, -6754.4, 4.21, 13416.1, -6755.1, 2,
		13398.2, -6749.3, 13400.6, -6749.4, 4.20, 13415.6, -6750.1, 2,
		13398.3, -6744.3, 13400.7, -6744.4, 4.18, 13415.7, -6745.1, 2,
		13398.4, -6739.3, 13400.8, -6739.5, 4.18, 13415.5, -6740.2, 2,
		13398.5, -6734.3, 13400.9, -6734.5, 4.18, 13415.6, -6735.2, 2,
		13398.7, -6729.3, 13401.1, -6729.5, 4.19, 13415.6, -6730.2, 2,
		13399.0, -6724.4, 13401.3, -6724.5, 4.17, 13415.7, -6725.2, 2,
		13399.3, -6719.4, 13401.6, -6719.5, 4.14, 13415.8, -6720.2, 2,
		13399.6, -6714.4, 13402.0, -6714.5, 4.10, 13416.1, -6715.2, 2,
		13400.0, -6709.4, 13402.4, -6709.5, 4.07, 13416.8, -6710.3, 2,
		13400.6, -6704.4, 13403.0, -6704.5, 4.04, 13417.4, -6705.2, 2,
		13401.2, -6699.4, 13403.6, -6699.5, 4.04, 13417.4, -6700.2, 2,
		13401.8, -6694.4, 13404.2, -6694.5, 4.00, 13416.6, -6695.0, 2,
		13402.1, -6689.4, 13404.5, -6689.5, 3.95, 13416.0, -6689.9, 2,
		13402.3, -6684.4, 13404.7, -6684.5, 3.89, 13415.6, -6684.9, 2,
		13402.5, -6679.4, 13404.9, -6679.5, 3.85, 13415.5, -6679.9, 2,
		13402.6, -6674.4, 13405.0, -6674.5, 3.83, 13415.5, -6674.9, 2,
		13402.7, -6669.4, 13405.1, -6669.5, 3.83, 13415.4, -6670.0, 2,
		13402.9, -6664.5, 13405.3, -6664.6, 3.81, 13415.5, -6665.1, 2,
		13403.0, -6659.5, 13405.4, -6659.6, 3.79, 13415.6, -6660.1, 2,
		13403.0, -6654.5, 13405.4, -6654.6, 3.77, 13415.6, -6655.2, 2,
		13403.1, -6649.5, 13405.5, -6649.6, 3.77, 13415.7, -6650.2, 2,
		13403.3, -6644.5, 13405.7, -6644.7, 3.78, 13415.9, -6645.2, 2,
		13403.6, -6639.5, 13406.0, -6639.7, 3.76, 13416.2, -6640.3, 2,
		13403.8, -6634.5, 13406.2, -6634.7, 3.72, 13417.3, -6635.3, 2,
		13404.1, -6629.6, 13406.5, -6629.7, 3.70, 13419.7, -6630.6, 2,
		13404.4, -6624.6, 13406.8, -6624.8, 3.69, 13420.6, -6625.8, 2,
		13404.8, -6619.7, 13407.2, -6619.9, 3.68, 13421.0, -6621.0, 2,
		13405.5, -6614.8, 13407.8, -6615.0, 3.70, 13421.6, -6616.3, 2,
		13406.1, -6609.9, 13408.5, -6610.1, 3.76, 13422.2, -6611.6, 2,
		13406.7, -6604.9, 13409.1, -6605.2, 3.76, 13421.7, -6606.6, 2,
		13407.3, -6600.0, 13409.7, -6600.3, 3.76, 13421.2, -6601.6, 2,
		13407.8, -6595.0, 13410.2, -6595.3, 3.70, 13421.1, -6596.6, 2,
		13408.3, -6590.0, 13410.7, -6590.3, 3.68, 13421.1, -6591.6, 2,
		13408.7, -6585.1, 13411.1, -6585.3, 3.69, 13421.3, -6586.5, 2,
		13409.3, -6580.1, 13411.7, -6580.4, 3.67, 13422.0, -6581.6, 2,
		13409.9, -6575.1, 13412.3, -6575.4, 3.62, 13423.3, -6576.6, 2,
		13410.6, -6570.1, 13413.0, -6570.4, 3.59, 13425.5, -6571.8, 2,
		13411.3, -6565.2, 13413.6, -6565.4, 3.58, 13426.2, -6566.8, 2,
		13411.9, -6560.2, 13414.3, -6560.5, 3.56, 13426.2, -6561.7, 2,
		13412.4, -6555.2, 13414.7, -6555.5, 3.54, 13426.2, -6556.7, 2,
		13412.8, -6550.2, 13415.2, -6550.5, 3.50, 13426.2, -6551.6, 2,
		13413.2, -6545.2, 13415.6, -6545.5, 3.48, 13426.1, -6546.6, 2,
		13413.6, -6540.3, 13416.0, -6540.5, 3.49, 13426.3, -6541.6, 2,
		13414.1, -6535.3, 13416.5, -6535.5, 3.52, 13427.1, -6536.6, 2,
		13414.6, -6530.3, 13417.0, -6530.6, 3.56, 13428.6, -6531.8, 2,
		13415.3, -6525.4, 13417.6, -6525.6, 3.56, 13431.1, -6527.0, 2,
		13415.9, -6520.4, 13418.3, -6520.7, 3.58, 13432.0, -6522.1, 2,
		13416.5, -6515.4, 13418.9, -6515.7, 3.61, 13432.6, -6517.2, 2,
		13417.0, -6510.5, 13419.4, -6510.7, 3.62, 13431.5, -6512.1, 2,
		13417.5, -6505.5, 13419.9, -6505.8, 3.59, 13431.2, -6507.0, 2,
		13417.9, -6500.5, 13420.3, -6500.8, 3.58, 13431.1, -6501.9, 2,
		13418.4, -6495.5, 13420.8, -6495.8, 3.57, 13431.3, -6496.9, 2,
		13418.9, -6490.6, 13421.3, -6490.8, 3.59, 13432.0, -6492.0, 2,
		13419.5, -6485.6, 13421.9, -6485.9, 3.58, 13433.2, -6487.1, 2,
		13420.2, -6480.7, 13422.6, -6480.9, 3.59, 13435.5, -6482.3, 2,
		13421.0, -6475.7, 13423.4, -6476.0, 3.62, 13436.3, -6477.4, 2,
		13421.8, -6470.8, 13424.2, -6471.1, 3.64, 13436.4, -6472.4, 2,
		13422.4, -6465.8, 13424.8, -6466.1, 3.66, 13436.2, -6467.4, 2,
		13422.8, -6460.9, 13425.2, -6461.1, 3.64, 13436.1, -6462.4, 2,
		13423.2, -6455.9, 13425.6, -6456.2, 3.66, 13436.0, -6457.4, 2,
		13423.6, -6450.9, 13426.0, -6451.2, 3.65, 13436.2, -6452.4, 2,
		13424.0, -6445.9, 13426.4, -6446.2, 3.63, 13436.8, -6447.4, 3,
		13424.5, -6440.9, 13426.9, -6441.2, 3.60, 13438.1, -6442.5, 3,
		13425.1, -6436.0, 13427.5, -6436.2, 3.60, 13440.3, -6437.8, 3,
		13425.7, -6431.0, 13428.0, -6431.3, 3.63, 13440.9, -6432.8, 3,
		13426.3, -6426.0, 13428.7, -6426.3, 3.69, 13441.5, -6427.7, 3,
		13426.9, -6421.0, 13429.3, -6421.2, 3.70, 13441.5, -6422.4, 3,
		13427.5, -6416.0, 13429.9, -6416.2, 3.64, 13441.4, -6417.2, 3,
		13427.8, -6410.9, 13430.2, -6411.1, 3.61, 13441.1, -6411.9, 3,
		13428.0, -6405.9, 13430.4, -6406.0, 3.62, 13441.0, -6406.7, 3,
		13428.3, -6400.9, 13430.7, -6401.0, 3.66, 13441.2, -6401.6, 3,
		13428.6, -6395.9, 13431.0, -6396.0, 3.70, 13442.0, -6396.6, 3,
		13428.8, -6390.9, 13431.2, -6391.0, 3.74, 13443.5, -6391.7, 3,
		13429.1, -6385.9, 13431.5, -6386.0, 3.77, 13445.6, -6386.8, 3,
		13429.5, -6380.9, 13431.9, -6381.0, 3.78, 13446.0, -6381.8, 3,
		13430.0, -6375.9, 13432.4, -6376.0, 3.77, 13446.8, -6376.9, 3,
		13430.5, -6370.9, 13432.9, -6371.0, 3.76, 13447.3, -6371.8, 3,
		13431.0, -6365.8, 13433.4, -6365.9, 3.76, 13447.5, -6366.3, 3,
		13431.6, -6360.5, 13434.0, -6360.5, 3.06, 13447.2, -6360.2, 3,
		13432.0, -6355.0, 13434.4, -6354.7, 2.35, 13446.4, -6353.2, 3,
	],
	[
		13438.0, -6238.9, 13440.3, -6239.7, 2.73, 13450.2, -6243.1, 3,
		13438.2, -6233.1, 13440.5, -6233.5, 3.41, 13450.9, -6235.2, 3,
		13438.2, -6227.6, 13440.5, -6227.7, 4.07, 13450.6, -6228.3, 3,
		13438.1, -6222.3, 13440.5, -6222.3, 4.05, 13450.4, -6222.4, 3,
		13438.1, -6217.2, 13440.5, -6217.2, 4.06, 13450.4, -6217.2, 3,
		13438.1, -6212.2, 13440.5, -6212.2, 4.10, 13450.4, -6212.1, 3,
		13438.0, -6207.2, 13440.4, -6207.2, 4.12, 13450.3, -6207.1, 3,
		13437.9, -6202.2, 13440.3, -6202.2, 4.15, 13450.2, -6202.1, 3,
		13437.9, -6197.2, 13440.3, -6197.2, 4.17, 13450.2, -6197.1, 3,
		13437.8, -6192.2, 13440.2, -6192.2, 4.21, 13450.3, -6192.1, 3,
		13437.8, -6187.2, 13440.2, -6187.2, 4.26, 13451.2, -6187.1, 3,
		13437.8, -6182.2, 13440.2, -6182.2, 4.31, 13452.8, -6182.1, 3,
		13437.9, -6177.2, 13440.3, -6177.2, 4.37, 13455.3, -6177.1, 3,
		13438.0, -6172.2, 13440.4, -6172.2, 4.43, 13455.4, -6172.0, 3,
		13438.0, -6167.2, 13440.4, -6167.2, 4.49, 13455.4, -6167.0, 3,
		13438.0, -6162.2, 13440.4, -6162.2, 4.55, 13455.2, -6162.0, 3,
		13438.0, -6157.2, 13440.4, -6157.2, 4.58, 13455.2, -6157.0, 3,
		13437.9, -6152.2, 13440.3, -6152.2, 4.60, 13455.3, -6152.0, 3,
		13437.9, -6147.2, 13440.3, -6147.2, 4.62, 13455.3, -6147.0, 3,
		13437.8, -6142.2, 13440.2, -6142.2, 4.64, 13455.2, -6142.1, 3,
		13437.8, -6137.2, 13440.2, -6137.2, 4.67, 13455.2, -6137.0, 3,
		13437.8, -6132.2, 13440.2, -6132.2, 4.71, 13455.2, -6132.0, 3,
		13437.8, -6127.2, 13440.2, -6127.2, 4.73, 13455.0, -6127.0, 3,
		13437.8, -6122.2, 13440.2, -6122.1, 4.75, 13455.0, -6121.9, 3,
		13437.9, -6117.1, 13440.3, -6117.1, 4.77, 13455.0, -6116.8, 3,
		13437.8, -6112.1, 13440.2, -6112.1, 4.78, 13455.0, -6111.7, 3,
		13437.8, -6107.1, 13440.2, -6107.1, 4.79, 13455.2, -6106.7, 3,
		13437.7, -6102.1, 13440.1, -6102.0, 4.80, 13455.1, -6101.7, 3,
		13437.5, -6097.1, 13439.9, -6097.0, 4.82, 13455.2, -6096.6, 3,
		13437.3, -6092.1, 13439.7, -6092.0, 4.85, 13455.3, -6091.6, 3,
		13437.0, -6087.1, 13439.4, -6087.0, 4.88, 13455.3, -6086.6, 3,
		13436.7, -6082.1, 13439.1, -6082.0, 4.90, 13455.3, -6081.6, 3,
		13436.4, -6077.1, 13438.8, -6077.0, 4.92, 13455.4, -6076.5, 3,
		13436.0, -6072.1, 13438.4, -6072.0, 4.93, 13455.5, -6071.5, 3,
		13435.6, -6067.1, 13438.0, -6067.1, 4.96, 13455.4, -6066.5, 3,
		13435.3, -6062.1, 13437.7, -6062.1, 4.97, 13455.4, -6061.5, 3,
		13435.0, -6057.2, 13437.4, -6057.1, 4.98, 13455.1, -6056.6, 3,
		13434.8, -6052.2, 13437.2, -6052.1, 4.96, 13454.9, -6051.6, 3,
		13434.6, -6047.2, 13437.0, -6047.1, 4.94, 13452.4, -6046.7, 3,
		13434.5, -6042.2, 13436.9, -6042.1, 4.89, 13451.4, -6041.7, 3,
		13434.3, -6037.1, 13436.7, -6037.1, 4.87, 13451.1, -6036.6, 3,
		13434.2, -6032.1, 13436.6, -6032.0, 4.86, 13451.0, -6031.3, 3,
		13434.1, -6027.0, 13436.5, -6026.8, 4.88, 13451.0, -6025.7, 3,
		13434.0, -6021.8, 13436.4, -6021.6, 4.91, 13451.1, -6020.1, 3,
		13433.4, -6016.7, 13435.8, -6016.4, 4.97, 13450.8, -6014.4, 3,
		13432.6, -6011.6, 13435.0, -6011.3, 4.35, 13450.7, -6008.7, 3,
		13431.7, -6006.6, 13434.1, -6006.2, 3.63, 13449.7, -6003.3, 3,
	],
]

const FITTINGS := [["landsteps", 13233.66, 5.68, -7687.17, 1.966], ["platform", 13247.16, 5.69, -7665.73, 1.968], ["ramp", 13358.61, 4.84, -7216.79, 1.755], ["stumps", 13428.02, 1.00, -6501.61, 1.679], ["steps", 13399.30, 3.86, -6799.55, 1.643], ["rocks", 13448.41, 1.25, -6051.79, 1.543], ["rocks", 13446.02, 1.25, -6041.84, 1.543], ["rocks", 13445.59, 1.25, -6026.14, 1.499]]

const FINGERS := [[13047.6, 9.47, -7742.0, 0.873], [13226.2, 5.47, -7694.0, -1.134], [13333.0, 5.08, -7311.0, -1.396], [13366.5, 3.79, -6801.2, -0.524], [13421.3, 3.71, -6351.5, -1.484], [13390.4, 4.52, -6556.6, 0.175]]

## Height of the chalk in centimetres above 9 m, every metre from (12996, -7744), 47 to a row (work of tools: fitted ground and every road drawn there, eased to 16 percent).
const CHALK_AT := [12996.0, -7744.0, 47]
const CHALK := [
	-66, -51, -36, -21, -6, 9, 24, 38, 53, 66, 80, 94, 108, 121, 133, 144, 156, 166, 169, 166, 162, 157, 151, 143, 136, 128, 120, 110, 101, 91, 79, 67, 56, 46, 40, 35, 27, 21, 15, 7, -2, -12, -22, -32, -43, -54, -65,
	-61, -47, -31, -16, 0, 15, 30, 45, 60, 74, 88, 102, 116, 130, 143, 156, 166, 179, 185, 181, 175, 172, 163, 158, 149, 143, 133, 124, 113, 101, 89, 78, 67, 60, 56, 49, 41, 36, 29, 21, 11, 1, -9, -20, -32, -43, -52,
	-55, -40, -26, -11, 4, 19, 35, 50, 65, 81, 95, 110, 124, 137, 151, 166, 178, 187, 191, 189, 186, 184, 177, 171, 164, 155, 145, 136, 124, 112, 101, 89, 81, 75, 70, 63, 56, 50, 43, 33, 23, 13, 3, -9, -21, -30, -38,
	-49, -34, -19, -5, 10, 24, 39, 54, 70, 85, 101, 116, 131, 146, 160, 172, 187, 199, 199, 195, 192, 188, 184, 180, 176, 167, 159, 145, 134, 123, 112, 101, 96, 91, 85, 77, 71, 65, 56, 45, 36, 25, 13, 1, -8, -16, -25,
	-45, -29, -14, 1, 16, 31, 46, 60, 75, 90, 105, 120, 136, 151, 167, 182, 195, 202, 202, 198, 195, 191, 187, 183, 179, 174, 165, 156, 145, 134, 121, 117, 110, 106, 98, 91, 86, 78, 68, 58, 48, 36, 23, 14, 6, -3, -11,
	-41, -25, -10, 6, 21, 37, 52, 67, 82, 96, 110, 126, 140, 155, 169, 185, 201, 204, 202, 198, 195, 191, 188, 185, 181, 176, 168, 160, 151, 142, 134, 132, 125, 120, 113, 106, 100, 91, 81, 70, 58, 45, 37, 28, 19, 11, 2,
	-38, -22, -6, 9, 25, 41, 56, 72, 87, 102, 117, 132, 146, 161, 176, 190, 201, 204, 202, 198, 195, 192, 189, 186, 183, 178, 170, 162, 153, 144, 138, 137, 137, 133, 126, 122, 113, 103, 93, 81, 67, 59, 50, 42, 32, 25, 15,
	-35, -20, -4, 12, 28, 44, 59, 75, 91, 107, 122, 138, 153, 168, 181, 195, 206, 206, 202, 198, 195, 193, 190, 188, 185, 180, 172, 163, 154, 145, 139, 138, 137, 136, 135, 134, 125, 116, 103, 89, 81, 72, 64, 54, 47, 38, 27,
	-32, -16, -1, 15, 31, 46, 62, 77, 93, 109, 125, 141, 157, 173, 188, 203, 208, 206, 202, 198, 195, 193, 191, 189, 187, 182, 174, 164, 155, 145, 139, 139, 138, 137, 136, 135, 131, 122, 110, 102, 94, 85, 77, 68, 60, 50, 39,
	-29, -13, 2, 18, 33, 49, 65, 81, 97, 112, 128, 143, 158, 173, 189, 205, 208, 206, 202, 198, 195, 194, 192, 190, 188, 184, 174, 165, 156, 146, 140, 139, 138, 137, 136, 135, 135, 128, 122, 117, 106, 99, 88, 82, 72, 61, 51,
	-26, -11, 5, 21, 37, 53, 68, 84, 99, 115, 131, 147, 162, 178, 194, 206, 207, 205, 202, 198, 195, 194, 192, 191, 189, 185, 175, 166, 157, 147, 140, 139, 138, 137, 138, 143, 141, 138, 134, 127, 121, 110, 104, 95, 82, 74, 61,
	-25, -9, 7, 23, 39, 55, 71, 87, 103, 118, 134, 150, 165, 180, 194, 206, 206, 203, 200, 197, 195, 194, 193, 191, 190, 186, 176, 167, 158, 148, 140, 140, 139, 137, 146, 146, 141, 138, 134, 130, 126, 121, 116, 104, 89, 81, 65,
	-22, -6, 9, 25, 40, 56, 72, 88, 104, 120, 136, 152, 168, 184, 200, 203, 203, 201, 199, 197, 195, 194, 193, 192, 191, 187, 177, 168, 158, 148, 141, 140, 139, 139, 146, 146, 144, 143, 139, 130, 126, 121, 116, 108, 96, 80, 64,
	-18, -3, 13, 29, 44, 60, 75, 90, 105, 120, 136, 151, 166, 181, 197, 201, 201, 199, 198, 196, 195, 194, 193, 192, 192, 188, 178, 168, 158, 148, 141, 140, 139, 146, 151, 150, 149, 147, 141, 128, 125, 121, 114, 104, 92, 80, 64,
	-11, 3, 17, 32, 48, 63, 79, 95, 110, 126, 141, 156, 170, 186, 197, 198, 198, 197, 196, 196, 195, 194, 193, 193, 192, 189, 179, 169, 159, 149, 143, 142, 144, 156, 156, 155, 153, 152, 141, 127, 124, 120, 111, 99, 89, 74, 60,
	-3, 11, 25, 39, 52, 68, 83, 98, 113, 129, 145, 161, 176, 191, 197, 197, 196, 196, 196, 195, 195, 194, 193, 193, 192, 187, 178, 169, 160, 151, 147, 145, 154, 161, 161, 160, 158, 154, 143, 127, 118, 113, 108, 95, 86, 71, 55,
	3, 18, 32, 47, 61, 74, 88, 103, 118, 134, 149, 163, 177, 193, 196, 196, 196, 196, 196, 195, 195, 194, 193, 193, 191, 186, 178, 170, 162, 155, 150, 150, 161, 166, 166, 164, 162, 157, 141, 126, 110, 102, 97, 89, 80, 66, 52,
	9, 24, 39, 54, 68, 83, 96, 110, 124, 138, 153, 169, 184, 197, 197, 196, 196, 196, 195, 195, 195, 194, 193, 191, 189, 185, 178, 171, 169, 166, 163, 160, 172, 172, 170, 168, 167, 157, 141, 126, 110, 94, 84, 83, 72, 57, 45,
	15, 30, 45, 59, 74, 89, 104, 118, 132, 145, 159, 174, 187, 197, 197, 196, 196, 195, 195, 195, 195, 194, 192, 194, 192, 191, 189, 187, 185, 182, 179, 176, 176, 176, 174, 173, 169, 158, 142, 126, 110, 94, 84, 80, 67, 53, 37,
	20, 35, 50, 65, 80, 95, 110, 125, 140, 154, 167, 179, 194, 197, 196, 198, 197, 198, 198, 198, 198, 198, 198, 198, 197, 195, 193, 191, 189, 187, 184, 180, 179, 179, 179, 177, 171, 156, 141, 125, 109, 93, 84, 80, 64, 48, 32,
	24, 40, 55, 71, 86, 101, 116, 131, 145, 160, 175, 190, 201, 204, 204, 203, 201, 200, 198, 198, 198, 198, 198, 198, 197, 195, 193, 191, 189, 187, 183, 180, 179, 179, 179, 179, 171, 156, 141, 125, 109, 93, 84, 74, 60, 46, 30,
	26, 42, 58, 74, 90, 105, 121, 136, 152, 166, 180, 195, 206, 206, 204, 203, 201, 200, 198, 198, 198, 198, 198, 198, 197, 195, 193, 191, 189, 187, 183, 179, 179, 179, 179, 179, 166, 151, 136, 121, 106, 90, 84, 73, 57, 41, 25,
	28, 44, 60, 76, 92, 108, 124, 140, 155, 171, 187, 202, 207, 206, 205, 203, 201, 196, 195, 195, 194, 192, 190, 187, 185, 183, 181, 179, 177, 174, 179, 179, 179, 179, 179, 175, 159, 145, 130, 116, 100, 85, 81, 68, 54, 38, 23,
	30, 45, 60, 76, 92, 108, 124, 140, 155, 171, 187, 202, 207, 206, 201, 198, 195, 195, 195, 195, 194, 192, 189, 186, 183, 181, 179, 177, 176, 175, 179, 179, 179, 179, 179, 169, 156, 141, 125, 110, 95, 85, 81, 65, 49, 33, 18,
	36, 51, 66, 81, 96, 111, 125, 141, 157, 172, 188, 200, 200, 199, 197, 196, 196, 196, 196, 196, 194, 191, 188, 185, 182, 180, 179, 178, 177, 176, 179, 179, 179, 179, 175, 163, 148, 134, 120, 105, 90, 85, 74, 61, 47, 31, 16,
	41, 57, 72, 87, 101, 116, 131, 147, 161, 175, 189, 201, 201, 199, 198, 197, 197, 197, 197, 196, 193, 190, 187, 184, 181, 179, 178, 177, 177, 179, 179, 179, 179, 179, 174, 158, 143, 127, 113, 98, 86, 85, 74, 58, 42, 26, 11,
	47, 61, 76, 92, 107, 122, 137, 151, 166, 182, 197, 202, 201, 200, 199, 198, 198, 198, 197, 194, 192, 189, 186, 183, 180, 178, 177, 177, 176, 179, 179, 179, 179, 179, 166, 151, 138, 123, 108, 92, 86, 82, 69, 55, 39, 24, 8,
	55, 69, 83, 97, 112, 126, 142, 158, 173, 187, 199, 202, 202, 201, 200, 199, 199, 198, 196, 193, 190, 188, 185, 182, 179, 177, 177, 176, 179, 179, 179, 179, 179, 175, 159, 145, 130, 116, 102, 87, 86, 82, 66, 50, 34, 19, 4,
	61, 76, 90, 105, 119, 133, 147, 161, 176, 192, 203, 203, 202, 202, 201, 200, 199, 197, 194, 192, 189, 186, 184, 181, 178, 177, 176, 175, 179, 179, 179, 179, 179, 169, 156, 141, 125, 110, 95, 87, 86, 75, 62, 47, 32, 16, 1,
	67, 81, 96, 111, 126, 141, 154, 168, 183, 196, 205, 205, 204, 203, 203, 200, 198, 195, 193, 190, 188, 185, 183, 180, 177, 176, 175, 175, 179, 179, 179, 179, 175, 163, 148, 134, 120, 105, 90, 87, 86, 75, 59, 43, 27, 12, -3,
	74, 88, 103, 117, 132, 147, 162, 176, 189, 203, 207, 207, 206, 206, 204, 201, 199, 196, 194, 190, 186, 184, 181, 179, 177, 175, 174, 179, 179, 179, 179, 179, 174, 158, 143, 127, 113, 98, 87, 86, 82, 70, 55, 40, 25, 9, -7,
	82, 96, 110, 124, 139, 153, 166, 182, 198, 210, 210, 209, 209, 207, 205, 203, 200, 198, 194, 187, 183, 181, 180, 178, 176, 175, 174, 179, 179, 179, 179, 179, 167, 151, 138, 123, 108, 92, 86, 89, 86, 70, 54, 38, 22, 6, -10,
	88, 103, 118, 132, 146, 160, 174, 188, 200, 213, 213, 212, 210, 208, 206, 204, 201, 198, 191, 184, 180, 179, 178, 177, 176, 175, 174, 179, 179, 179, 179, 179, 166, 151, 135, 119, 103, 87, 85, 86, 79, 66, 51, 36, 20, 5, -11,
	93, 108, 123, 138, 153, 168, 181, 195, 210, 215, 215, 213, 211, 209, 207, 205, 201, 194, 188, 181, 177, 177, 176, 176, 176, 175, 175, 179, 179, 179, 179, 175, 159, 145, 130, 116, 100, 85, 89, 89, 78, 62, 46, 30, 16, 1, -14,
	99, 114, 129, 143, 158, 174, 189, 203, 214, 218, 217, 215, 213, 211, 208, 205, 198, 191, 184, 178, 175, 175, 175, 176, 176, 175, 179, 179, 179, 179, 179, 174, 158, 143, 127, 111, 95, 84, 86, 84, 73, 59, 44, 28, 13, -3, -19,
	106, 120, 135, 150, 165, 178, 192, 208, 220, 220, 219, 217, 215, 212, 208, 203, 197, 190, 183, 177, 174, 175, 175, 176, 176, 175, 179, 179, 179, 179, 179, 167, 151, 138, 123, 108, 92, 86, 89, 86, 70, 54, 38, 23, 8, -7, -22,
	112, 127, 142, 156, 170, 186, 200, 213, 222, 222, 221, 218, 216, 212, 208, 203, 197, 190, 184, 177, 175, 175, 175, 176, 176, 175, 179, 179, 179, 179, 175, 163, 148, 133, 118, 102, 87, 89, 89, 79, 66, 51, 36, 20, 5, -11, -27,
	116, 132, 147, 163, 178, 192, 205, 220, 224, 224, 222, 220, 216, 212, 208, 203, 197, 190, 184, 177, 175, 175, 175, 176, 176, 175, 179, 179, 179, 179, 175, 159, 143, 127, 113, 98, 85, 89, 89, 78, 62, 46, 30, 16, 1, -14, -30,
	120, 135, 150, 166, 182, 198, 213, 226, 226, 226, 224, 220, 216, 212, 208, 203, 197, 191, 184, 178, 175, 175, 175, 176, 176, 179, 179, 179, 179, 179, 169, 156, 141, 125, 110, 94, 85, 89, 84, 73, 59, 44, 28, 13, -3, -19, -35,
	125, 140, 156, 171, 186, 199, 215, 226, 226, 226, 224, 220, 216, 212, 208, 203, 197, 191, 184, 178, 175, 175, 175, 176, 176, 179, 179, 179, 179, 179, 167, 151, 135, 120, 105, 90, 86, 90, 86, 70, 54, 38, 23, 8, -7, -22, -38,
	130, 146, 161, 175, 191, 206, 221, 226, 226, 226, 224, 220, 216, 212, 208, 202, 196, 190, 184, 178, 175, 175, 176, 176, 176, 179, 179, 179, 179, 175, 163, 148, 133, 118, 102, 86, 92, 92, 80, 67, 52, 36, 21, 5, -11, -27, -42,
	134, 150, 166, 181, 196, 210, 223, 226, 226, 226, 224, 220, 216, 212, 206, 200, 194, 189, 183, 178, 175, 176, 176, 176, 175, 179, 179, 179, 179, 175, 159, 143, 127, 113, 98, 86, 92, 92, 81, 65, 49, 33, 17, 1, -14, -30, -45,
	138, 153, 168, 183, 199, 215, 226, 226, 226, 226, 224, 220, 216, 210, 203, 198, 193, 188, 183, 178, 176, 176, 176, 175, 179, 179, 179, 179, 179, 169, 156, 141, 125, 110, 94, 90, 94, 90, 76, 62, 47, 31, 16, 0, -16, -32, -48,
	142, 158, 173, 189, 204, 217, 226, 226, 226, 226, 224, 220, 214, 207, 201, 195, 191, 186, 182, 178, 176, 176, 175, 174, 179, 179, 179, 179, 179, 167, 151, 135, 120, 105, 90, 92, 95, 92, 76, 60, 44, 28, 12, -4, -19, -35, -50,
	146, 161, 175, 191, 207, 223, 226, 226, 226, 226, 224, 218, 211, 205, 198, 193, 189, 185, 181, 177, 176, 175, 174, 175, 179, 179, 179, 179, 175, 163, 148, 133, 118, 102, 89, 97, 97, 85, 72, 57, 42, 26, 10, -6, -21, -37, -53,
	150, 166, 181, 196, 210, 223, 226, 226, 226, 226, 223, 217, 210, 204, 197, 191, 187, 184, 180, 177, 175, 174, 173, 175, 179, 179, 179, 179, 174, 158, 143, 127, 113, 98, 93, 98, 97, 86, 70, 54, 38, 22, 6, -9, -24, -40, -56,
	156, 171, 186, 199, 215, 226, 226, 226, 226, 226, 223, 217, 210, 204, 194, 188, 185, 182, 179, 177, 175, 174, 173, 179, 179, 179, 179, 179, 167, 151, 138, 123, 108, 94, 96, 100, 96, 81, 67, 52, 36, 21, 5, -11, -27, -43, -59,
	159, 175, 191, 206, 221, 226, 226, 226, 226, 226, 223, 217, 210, 201, 192, 186, 183, 181, 179, 176, 174, 174, 174, 179, 179, 179, 179, 179, 166, 151, 135, 119, 103, 96, 102, 102, 98, 82, 66, 50, 34, 18, 2, -14, -29, -45, -61,
	163, 178, 193, 207, 223, 226, 226, 226, 226, 226, 223, 217, 208, 198, 189, 184, 182, 180, 178, 176, 174, 173, 175, 179, 179, 179, 179, 175, 159, 145, 130, 116, 100, 97, 105, 105, 92, 78, 64, 48, 33, 17, 1, -15, -31, -47, -63,
	168, 183, 199, 214, 226, 226, 226, 226, 226, 226, 223, 214, 205, 196, 187, 181, 180, 178, 177, 175, 174, 173, 178, 179, 179, 179, 179, 174, 158, 143, 127, 111, 100, 102, 107, 107, 95, 79, 63, 47, 31, 15, -1, -17, -33, -49, -65,
	173, 189, 204, 217, 226, 226, 226, 226, 226, 226, 223, 214, 205, 196, 187, 179, 177, 176, 175, 174, 173, 172, 178, 178, 179, 179, 179, 167, 151, 138, 123, 108, 103, 106, 110, 106, 91, 76, 61, 46, 30, 14, -2, -18, -33, -49, -65,
	175, 191, 207, 223, 226, 226, 226, 226, 226, 226, 223, 214, 205, 196, 184, 176, 175, 174, 173, 172, 171, 170, 177, 177, 177, 177, 174, 162, 148, 133, 117, 107, 106, 113, 113, 109, 93, 77, 61, 45, 29, 13, -3, -19, -35, -51, -67,
	181, 196, 210, 223, 226, 226, 226, 226, 226, 226, 223, 214, 205, 193, 181, 173, 172, 172, 171, 170, 169, 171, 175, 176, 176, 176, 172, 156, 140, 127, 112, 110, 107, 116, 116, 103, 89, 74, 59, 43, 27, 11, -4, -20, -36, -52, -68,
	187, 200, 215, 226, 226, 226, 226, 226, 226, 226, 223, 214, 202, 190, 178, 170, 170, 169, 169, 168, 168, 172, 174, 174, 175, 175, 166, 152, 138, 122, 114, 110, 113, 118, 116, 105, 89, 73, 57, 41, 25, 9, -7, -23, -39, -54, -70,
	192, 207, 222, 227, 227, 227, 227, 227, 227, 227, 223, 211, 199, 187, 175, 167, 167, 167, 167, 167, 166, 172, 172, 173, 173, 173, 161, 145, 130, 121, 114, 111, 116, 120, 116, 100, 86, 71, 55, 40, 24, 8, -8, -24, -40, -56, -72,
	198, 210, 225, 229, 229, 229, 229, 229, 229, 227, 223, 211, 199, 187, 175, 166, 166, 166, 166, 166, 167, 171, 171, 171, 172, 168, 156, 146, 137, 127, 118, 112, 121, 121, 117, 101, 85, 69, 53, 37, 21, 5, -11, -26, -42, -58, -73,
	204, 219, 232, 232, 232, 232, 232, 232, 229, 227, 223, 211, 199, 187, 175, 166, 166, 166, 166, 165, 166, 170, 170, 170, 170, 166, 163, 157, 150, 141, 129, 117, 123, 123, 111, 97, 83, 67, 52, 36, 20, 4, -12, -28, -44, -60, -75,
	212, 225, 234, 234, 234, 234, 234, 232, 229, 227, 223, 211, 199, 187, 175, 166, 166, 166, 165, 165, 165, 169, 169, 169, 169, 165, 163, 161, 158, 151, 140, 126, 124, 123, 112, 96, 80, 64, 48, 32, 17, 1, -14, -30, -46, -62, -77,
	215, 231, 236, 236, 236, 236, 234, 232, 229, 227, 223, 211, 199, 187, 175, 166, 166, 165, 165, 164, 163, 167, 168, 167, 165, 164, 162, 160, 158, 154, 146, 131, 125, 122, 107, 93, 77, 62, 46, 30, 15, -1, -17, -33, -49, -65, -80,
	217, 233, 236, 236, 237, 236, 234, 232, 229, 227, 223, 211, 199, 187, 175, 168, 168, 167, 167, 166, 163, 158, 162, 165, 165, 163, 161, 159, 157, 153, 143, 132, 126, 122, 106, 90, 74, 58, 42, 27, 12, -4, -20, -35, -51, -67, -83,
	214, 227, 235, 235, 236, 235, 233, 231, 228, 226, 221, 211, 200, 189, 179, 174, 173, 173, 172, 166, 161, 157, 153, 152, 157, 160, 160, 158, 155, 150, 140, 130, 127, 116, 103, 88, 72, 57, 41, 25, 9, -7, -23, -38, -54, -70, -86,
	204, 214, 223, 224, 228, 229, 229, 229, 227, 224, 219, 210, 201, 192, 184, 179, 179, 178, 172, 166, 161, 157, 152, 148, 143, 148, 152, 153, 153, 146, 137, 130, 127, 115, 99, 84, 68, 52, 37, 22, 6, -9, -25, -41, -56, -72, -88,
	192, 202, 207, 208, 213, 213, 216, 216, 218, 219, 213, 209, 200, 192, 187, 184, 184, 178, 172, 166, 161, 156, 152, 147, 141, 137, 137, 141, 141, 140, 134, 130, 126, 110, 94, 79, 64, 49, 34, 18, 2, -13, -29, -44, -60, -75, -91,
	179, 187, 192, 193, 198, 198, 201, 201, 203, 203, 200, 196, 189, 187, 181, 184, 184, 178, 172, 166, 160, 156, 151, 145, 140, 136, 133, 130, 128, 128, 132, 132, 125, 110, 94, 78, 62, 46, 31, 15, -1, -17, -32, -48, -64, -79, -95,
	166, 172, 176, 178, 182, 182, 185, 185, 188, 188, 185, 181, 175, 171, 168, 173, 172, 171, 166, 162, 160, 155, 149, 144, 141, 135, 132, 131, 129, 129, 133, 133, 121, 105, 89, 74, 59, 44, 28, 13, -3, -19, -35, -51, -67, -82, -98,
	152, 157, 160, 163, 166, 166, 169, 169, 172, 172, 169, 165, 161, 155, 154, 157, 156, 155, 152, 151, 148, 148, 143, 141, 141, 134, 133, 131, 129, 130, 135, 133, 120, 105, 89, 73, 57, 41, 25, 9, -7, -22, -38, -53, -69, -85, -101,
	137, 142, 144, 147, 150, 150, 153, 153, 156, 156, 154, 149, 146, 139, 139, 141, 140, 139, 137, 135, 132, 132, 128, 129, 129, 127, 128, 129, 129, 135, 135, 132, 116, 100, 85, 70, 54, 39, 23, 7, -8, -24, -40, -56, -72, -88, -104,
	122, 126, 128, 132, 134, 135, 137, 137, 140, 140, 138, 134, 130, 125, 123, 125, 124, 123, 121, 119, 117, 116, 113, 113, 113, 112, 112, 117, 119, 130, 132, 125, 112, 97, 82, 66, 50, 35, 19, 4, -12, -27, -43, -58, -74, -90, -106,
	107, 110, 112, 116, 118, 119, 121, 122, 124, 124, 122, 119, 115, 110, 108, 109, 108, 107, 106, 103, 101, 100, 98, 98, 98, 97, 97, 101, 108, 115, 116, 112, 103, 90, 76, 62, 47, 31, 16, 0, -15, -31, -47, -62, -78, -93, -109,
]

const WHITE_POSTS := [[13405.3, 3.49, -6562], [13405.3, 3.46, -6558], [13405.8, 3.42, -6554], [13406.2, 3.39, -6550], [13406.6, 3.39, -6546], [13407.0, 3.39, -6542], [13407.5, 3.39, -6538], [13407.5, 3.39, -6534], [13408.0, 3.41, -6530]]
