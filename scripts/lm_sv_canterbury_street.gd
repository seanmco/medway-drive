class_name LmSvCanterburyStreet
## Canterbury Street, Gillingham, from the High Street end (after the corner bank) to s 590, both sides: every mapped house
## built on its outline from shared house types (tools/blender/lm_sv_canterbury_street_types.py and its table
## lm_sv_canterbury_street.py, which also writes the tables below). Fourteen groups, each with a plain far version, and one
## mesh of footways where the map gives the street none. Lettering is real text here; shop names are invented or trade words.
##
## Joining: SKIP goes into LandmarkSets.skipped, `factories(key)` into LandmarkSets.factories. Rows of LmGillingham.ME7_HOUSES that dress the
## replaced houses must go too (see the manifest).

const PRE := "lm_sv_canterbury_street_"
const NEAR_M := 150.0      # from the middle of a group; beyond this the far version stands in
const FAR_M := 1200.0

## Photo-textured surfaces: key -> [texture, repeats per metre]. The mesh colour is the average colour of the wall.
const TEX := {"render": ["Plaster001", 0.5, 0.5], "brick": ["Bricks097", 0.7, 0.45], "stock": ["yellow_brick", 0.6, 0.55], "slate": ["slate_gemini", 0.45, 0.8],
	"tile": ["clay_roof_tiles_02", 0.5, 0.7], "board": ["weatherboard_gemini", 0.6, 1.0], "stone": ["large_sandstone_blocks_01", 0.6, 0.6],
	"conc": ["Concrete048", 0.4, 0.6], "asphalt": ["Concrete048", 0.5, 0.5]}

const SURFACE := """uniform sampler2D pic : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 mean = vec3(1.0);
uniform float per_m = 0.5;
uniform float strength = 0.5;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 t = abs(wn.y) > 0.98 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), wn));
	vec3 b = cross(wn, t);
	vec3 c = texture(pic, vec2(dot(wp, t), -dot(wp, b)) * per_m).rgb / mean;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	// painted walls show less of the pattern than bare brick, and it fades with distance (it repeats, which shows as ripples)
	float pale = smoothstep(0.35, 0.75, dot(COLOR.rgb, vec3(0.3, 0.59, 0.11)));
	ALBEDO = COLOR.rgb * mix(vec3(1.0), mix(vec3(g), c, 0.35), strength * (1.0 - 0.85 * pale) * (1.0 - 0.75 * smoothstep(12.0, 70.0, length(VERTEX))));
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
"""

## All opaque surfaces of a model are one surface (tools/blender/lm_sv_canterbury_merge.gd joins them at import), so that a group costs one
## draw call, not one per material. The kind of surface is in the alpha of the vertex colour; each branch does what the
## separate material of that kind does. The order is that of KINDS in the merge script.
const ALL := """global uniform float night;
uniform sampler2D pic_render : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pic_brick : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pic_stock : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pic_slate : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pic_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pic_board : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pic_stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D pic_conc : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 mean[9];
uniform float per_m[9];
uniform float strength[9];
varying flat int kind;
varying vec3 wp;
varying vec3 wn;
vec3 photo(int k, vec2 uv) {
	if (k == 0) return texture(pic_render, uv).rgb;
	if (k == 1) return texture(pic_brick, uv).rgb;
	if (k == 2) return texture(pic_stock, uv).rgb;
	if (k == 3) return texture(pic_slate, uv).rgb;
	if (k == 4) return texture(pic_tile, uv).rgb;
	if (k == 5) return texture(pic_board, uv).rgb;
	if (k == 6) return texture(pic_stone, uv).rgb;
	return texture(pic_conc, uv).rgb;
}
void vertex() {
	kind = int(COLOR.a * 12.75 + 0.5);
	NORMAL = CUSTOM0.xyz;            // the exact one (the merge script says why)
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	if (kind < 9) {
		vec3 t = abs(wn.y) > 0.98 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), wn));
		vec3 b = cross(wn, t);
		vec3 c = photo(kind, vec2(dot(wp, t), -dot(wp, b)) * per_m[kind]) / mean[kind];
		float g = dot(c, vec3(0.3, 0.59, 0.11));
		float pale = smoothstep(0.35, 0.75, dot(COLOR.rgb, vec3(0.3, 0.59, 0.11)));
		ALBEDO = COLOR.rgb * mix(vec3(1.0), mix(vec3(g), c, 0.35), strength[kind] * (1.0 - 0.85 * pale) * (1.0 - 0.75 * smoothstep(12.0, 70.0, length(VERTEX))));
		ROUGHNESS = 0.92;
		SPECULAR = 0.25;
	} else if (kind == 9) {          // paint
		ALBEDO = COLOR.rgb;
		ROUGHNESS = 0.62;
	} else if (kind == 10) {         // window panes
		ALBEDO = vec3(0.022, 0.03, 0.042);
		METALLIC = 0.35;
		ROUGHNESS = 0.2;
		EMISSION = COLOR.rgb * night * 0.6;
	} else {                         // behind the shop windows
		ALBEDO = COLOR.rgb;
		ROUGHNESS = 0.9;
		EMISSION = COLOR.rgb * (vec3(0.05) + vec3(1.0, 0.72, 0.42) * night * 0.5);
	}
}
// The engine's own light sums, written out because the kinds need two sorts of diffuse light in one shader: the standard
// material uses Burley's, the part's own shaders the plain one. Highlights are the usual GGX for both.
float fresnel(float u) {
	float m = 1.0 - u;
	return m * m * m * m * m;
}
void light() {
	vec3 h = normalize(VIEW + LIGHT);
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float nv = max(dot(NORMAL, VIEW), 0.0001);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float lh = clamp(dot(LIGHT, h), 0.0, 1.0);
	float d = nl / PI;
	if (kind == 9) {
		float f = 2.0 * lh * lh * ROUGHNESS - 0.5;
		d *= (1.0 + f * fresnel(nv)) * (1.0 + f * fresnel(nl));
	}
	DIFFUSE_LIGHT += LIGHT_COLOR * d * ATTENUATION;
	float s = kind < 9 ? 0.25 : 0.5;
	vec3 f0 = mix(vec3(0.16 * s * s), ALBEDO, METALLIC);
	float r = ROUGHNESS * ROUGHNESS;
	float k = r / (1.0 - nh * nh + nh * r * nh * r);
	float g = 0.5 / mix(2.0 * nl * nv, nl + nv, r);
	vec3 f = f0 + (clamp(dot(f0, vec3(16.5)), METALLIC, 1.0) - f0) * fresnel(lh);
	SPECULAR_LIGHT += nl * (k * k / PI) * g * f * LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT;
}
"""

static var _own := {}      # materials that are shaders, so they cannot live in the shared table of standard ones
static var _ready := false


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	var out: Array = []
	for id: String in DATA:
		if DATA[id].tile == key:
			out.append(_group.bind(id))
	if key == "1_0":
		out.append(_robson)
	return out


## Robson (Landmarks.robson) stands on the pavement in front of GFC. Only his place is here (GfcShop.robson_place()); his looks and
## habits are scripts/robson.gd, which main.gd runs once its "robson" is set.
static func _robson() -> Node3D:
	var r := Landmarks.robson()
	r.transform = GfcShop.robson_place()
	for g in r.find_children("*", "MeshInstance3D", true, false):
		(g as MeshInstance3D).visibility_range_end = 400.0
	r.tree_entered.connect(func() -> void:
		var up := r.get_parent()
		while up != null and not "robson" in up:
			up = up.get_parent()
		if up != null:
			up.set("robson", r))
	return r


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
	for k: String in TEX:
		# the photo divided by its own average (so only its pattern is left, at part strength) times the mesh colour; laid
		# along the wall or up the roof slope, whichever way the house stands
		var t: Array = TEX[k]
		var path := "res://assets/tex/%s/col.jpg" % t[0]
		var mean := Color(Landmarks.TEX_MEAN.get(t[0], "#888888")).srgb_to_linear()
		_shader(k, SURFACE)
		var m: ShaderMaterial = _own[PRE + k]
		m.set_shader_parameter("pic", Landmarks._tex(path) if ResourceLoader.exists(path) else null)
		m.set_shader_parameter("mean", Vector3(mean.r, mean.g, mean.b))
		m.set_shader_parameter("per_m", t[1])
		m.set_shader_parameter("strength", t[2])
	var p := StandardMaterial3D.new()                 # every flat paint colour, one material: the colour is in the mesh
	p.vertex_color_use_as_albedo = true
	p.roughness = 0.62
	Landmarks._mats[PRE + "paint"] = p
	var cl := StandardMaterial3D.new()                # shop window glass
	cl.albedo_color = Color(0.5, 0.58, 0.62, 0.16)
	cl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cl.roughness = 0.08
	cl.metallic_specular = 0.7
	Landmarks._mats[PRE + "clear"] = cl
	# window panes: dark by day; at night the rooms marked in the mesh colour are lit
	_shader("glass", "global uniform float night;\nvoid fragment() {\n\tALBEDO = vec3(0.022, 0.03, 0.042);\n\tMETALLIC = 0.35;\n\tROUGHNESS = 0.2;\n\tEMISSION = COLOR.rgb * night * 0.6;\n}\n")
	# what stands behind the shop windows, lit after dark
	_shader("inside", "global uniform float night;\nvoid fragment() {\n\tALBEDO = COLOR.rgb;\n\tROUGHNESS = 0.9;\n\tEMISSION = COLOR.rgb * (vec3(0.05) + vec3(1.0, 0.72, 0.42) * night * 0.5);\n}\n")
	# the one material that stands for all the opaque ones
	_shader("all", ALL)
	var all: ShaderMaterial = _own[PRE + "all"]
	var mean_of := PackedVector3Array()
	var per := PackedFloat32Array()
	var strong := PackedFloat32Array()
	for k: String in ["render", "brick", "stock", "slate", "tile", "board", "stone", "conc", "asphalt"]:
		var one: ShaderMaterial = _own[PRE + k]
		if k != "asphalt":                            # the same photo as conc
			all.set_shader_parameter("pic_" + k, one.get_shader_parameter("pic"))
		mean_of.append(one.get_shader_parameter("mean"))
		per.append(TEX[k][1])
		strong.append(TEX[k][2])
	all.set_shader_parameter("mean", mean_of)
	all.set_shader_parameter("per_m", per)
	all.set_shader_parameter("strength", strong)


static func _group(id: String) -> Node3D:
	_materials()
	var d: Dictionary = DATA[id]
	var root := Node3D.new()
	root.name = "SvCanterbury_" + id
	var o: Vector2 = d.origin
	for far: bool in [false] if id == "foot" else [false, true]:
		var n := LmChatham._blender("%s%s%s.glb" % [PRE, id, "_far" if far else ""], "far" if far else "near", o.x, 0.0, o.y, [], 0.0)
		root.add_child(n)
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var src := mi.mesh.surface_get_material(s)
				if src != null and _own.has(src.resource_name):
					mi.set_surface_override_material(s, _own[src.resource_name])
			if id == "foot":
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = 700.0
				continue
			mi.visibility_range_begin = NEAR_M if far else 0.0
			mi.visibility_range_end = FAR_M if far else NEAR_M
			mi.visibility_range_begin_margin = 0.0
			mi.visibility_range_end_margin = 0.0
	if id == "e5":                    # GFC's sign, front and counter (scripts/gfc_shop.gd), shown and hidden with the near model
		var shop := GfcShop.mesh_node(o)
		shop.visibility_range_end = NEAR_M
		root.add_child(shop)
		root.add_child(GfcShop.light())
	var pair := root.find_children("*", "MeshInstance3D", true, false)
	if id != "foot" and not pair.is_empty():   # one box for both, as the distance is measured to its middle: so the one ends exactly where the other begins
		var box := (pair[0] as MeshInstance3D).get_aabb()
		for mi: MeshInstance3D in pair:
			box = box.merge(mi.get_aabb())
		for mi: MeshInstance3D in pair:
			mi.custom_aabb = box
	for s: Array in d.get("signs", []):
		root.add_child(_lettering(s))
	var faces := PackedVector3Array()
	if id == "foot":          # the pavement is walked on: its own triangles are the collision shape
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var t := Transform3D()
			var up: Node = mi
			while up != root:
				t = (up as Node3D).transform * t
				up = up.get_parent()
			for v in mi.mesh.get_faces():
				faces.append(t * v)
		for e: Array in FOOT_ENDS:      # where the pavement stops: a slope into the ground (solid only, not drawn), or it is a step too high to walk up
			var a := Vector3(e[0] + o.x, e[1], e[2] + o.y)
			var b := Vector3(e[3] + o.x, e[4], e[5] + o.y)
			var out := Vector3(e[6], 0.0, e[7]) * 1.5
			var a2 := a + out
			var b2 := b + out
			a2.y = minf(a.y - 0.5, Terrain.height(a2.x, a2.z) - 0.4)
			b2.y = minf(b.y - 0.5, Terrain.height(b2.x, b2.z) - 0.4)
			faces.append_array(PackedVector3Array([a, b, b2, a, b2, a2]))
	# [bottom, top, x, z, x, z, ...]: the mapped outlines, closed; then the free-standing walls, open
	for r: Array in d.get("rings", []):
		_curtain(faces, r, true)
	for r: Array in d.get("walls", []):
		_curtain(faces, r, false)
	if id == "e5":
		faces.append_array(GfcShop.solids())
	if faces.is_empty():
		return root
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	body.add_child(cs)
	root.add_child(body)
	return root


## Ends of the pavement mesh: two corners (from the model's origin) and the way out (x, z).
const FOOT_ENDS := [
	[29.19, 37.69, -134.74, 30.13, 37.75, -134.45, 0.29, -0.96],
	[31.08, 37.69, -134.15, 30.13, 37.75, -134.45, 0.3, -0.95],
	[5.84, 40.39, -49.5, 5.01, 40.31, -49.73, -0.27, 0.96],
	[6.67, 40.41, -49.26, 5.84, 40.39, -49.5, -0.28, 0.96],
	[1.67, 40.69, -38.18, 5.23, 40.69, -37.14, 0.28, -0.96],
	[8.8, 40.69, -36.1, 5.23, 40.69, -37.14, 0.28, -0.96],
	[2.93, 40.83, -33.79, 8.27, 40.76, -34.27, 0.09, 1.0],
	[-7.78, 42.69, 25.66, -6.79, 42.78, 25.66, -0.0, 1.0],
	[-6.79, 42.78, 25.66, -5.8, 42.8, 25.66, -0.0, 1.0],
	[-6.11, 43.11, 36.01, -6.82, 43.11, 36.09, -0.11, -0.99],
	[-6.11, 43.11, 36.01, -5.4, 43.11, 35.93, -0.11, -0.99],
	[1.21, 44.65, 95.5, 2.2, 44.69, 95.38, 0.12, 0.99],
	[3.18, 44.69, 95.25, 2.2, 44.69, 95.38, 0.13, 0.99],
	[3.01, 44.91, 101.21, 2.01, 44.91, 101.36, -0.15, -0.99],
	[4.01, 44.91, 101.06, 3.01, 44.91, 101.21, -0.15, -0.99],
	[22.57, 47.82, 198.24, 19.46, 47.79, 196.54, 0.48, -0.88],
	[19.41, 47.94, 202.86, 18.55, 47.89, 202.99, 0.15, 0.99],
	[20.26, 47.92, 202.73, 19.41, 47.94, 202.86, 0.15, 0.99],
	[12.79, 38.55, -109.42, 11.31, 38.67, -109.85, 0.28, -0.96],
	[11.31, 38.67, -109.85, 9.83, 38.7, -110.28, 0.28, -0.96],
	[-9.22, 40.42, -55.09, -6.45, 40.38, -56.28, -0.39, -0.92],
	[-12.54, 40.74, -49.74, -10.75, 40.55, -51.26, -0.65, -0.76],
	[-9.55, 40.98, -36.75, -8.07, 40.86, -36.32, -0.28, 0.96],
	[-14.82, 41.11, -40.29, -11.03, 40.99, -37.18, -0.63, 0.77],
	[-9.55, 40.98, -36.75, -11.03, 40.99, -37.18, -0.28, 0.96],
	[-9.16, 41.02, -32.41, -10.65, 41.17, -32.81, 0.26, -0.97],
	[-12.13, 41.14, -33.22, -10.65, 41.17, -32.81, 0.27, -0.96],
	[-3.39, 45.61, 126.47, -5.48, 45.82, 126.8, 0.16, 0.99],
	[-7.57, 45.9, 127.13, -5.48, 45.82, 126.8, 0.16, 0.99],
	[-3.16, 45.94, 138.13, -1.64, 45.9, 137.88, -0.16, -0.99],
	[-3.16, 45.94, 138.13, -4.68, 45.92, 138.39, -0.17, -0.99],
	[-4.68, 45.92, 138.39, -8.45, 45.97, 141.01, -0.57, -0.82],
	[2.3, 47.05, 178.84, -0.48, 47.08, 177.24, -0.5, 0.87],
	[4.3, 47.62, 190.23, -0.02, 48.12, 188.98, -0.28, 0.96],
	[9.63, 48.33, 213.03, 11.15, 48.23, 212.78, 0.16, 0.99],
	[9.63, 48.33, 213.03, 8.11, 48.35, 213.28, 0.16, 0.99],
	[13.61, 49.84, 262.42, 15.82, 49.8, 262.21, -0.09, -1.0],
	[11.41, 49.83, 262.63, 13.61, 49.84, 262.42, -0.1, -1.0],
	[16.76, 50.53, 283.13, 14.45, 50.68, 283.07, -0.03, 1.0],
	[12.13, 50.72, 283.0, 14.45, 50.68, 283.07, -0.03, 1.0],
	[62.24, 53.85, 389.19, 60.36, 53.99, 390.12, -0.44, -0.9],
	[64.13, 53.72, 388.26, 62.24, 53.85, 389.19, -0.44, -0.9],
	[66.01, 53.6, 387.34, 64.13, 53.72, 388.26, -0.44, -0.9],
	[69.31, 54.45, 408.0, 71.2, 54.39, 407.07, 0.44, 0.9],
	[73.08, 54.3, 406.15, 71.2, 54.39, 407.07, 0.44, 0.9],
	[73.08, 54.3, 406.15, 74.97, 54.21, 405.22, 0.44, 0.9],
	[13.46, 49.33, 251.46, 12.56, 49.31, 251.48, -0.02, -1.0],
	[12.56, 49.31, 251.48, 11.66, 49.29, 251.5, -0.02, -1.0],
	[10.76, 49.28, 251.52, 11.66, 49.29, 251.5, -0.02, -1.0],
	[13.89, 49.66, 261.59, 12.99, 49.67, 261.63, 0.04, 1.0],
	[12.99, 49.67, 261.63, 12.09, 49.67, 261.67, 0.04, 1.0],
	[11.2, 49.67, 261.71, 12.09, 49.67, 261.67, 0.04, 1.0],
]


static func _curtain(faces: PackedVector3Array, r: Array, closed: bool) -> void:
	var n := (r.size() - 2) / 2
	for i in (n if closed else n - 1):
		var j := (i + 1) % n
		var a0 := Vector3(r[2 + i * 2], r[0], r[3 + i * 2])
		var b0 := Vector3(r[2 + j * 2], r[0], r[3 + j * 2])
		var a1 := Vector3(a0.x, r[1], a0.z)
		var b1 := Vector3(b0.x, r[1], b0.z)
		faces.append_array([a0, b0, b1, a0, b1, a1])
	if not closed and n == 5 and r[2] == r[10] and r[3] == r[11]:      # a wall drawn all round: its top
		var c := range(4).map(func(i: int) -> Vector3: return Vector3(r[2 + i * 2], r[1], r[3 + i * 2]))
		faces.append_array([c[0], c[1], c[2], c[0], c[2], c[3]])


## One line of lettering: [text, x, y, z, facing x, facing z, letter height (m), colour, widest it may be (m)].
static func _lettering(s: Array) -> Label3D:
	var l := Label3D.new()
	l.text = s[0]
	l.font_size = 48
	l.outline_size = 0
	l.pixel_size = float(s[6]) / 34.5                       # capitals are about 34 px high at this size
	var wide := float(String(s[0]).length()) * 32.0
	if float(s[8]) > 0.0:
		l.pixel_size = minf(l.pixel_size, float(s[8]) / wide)
	l.modulate = Color(s[7])
	l.shaded = true
	l.double_sided = false
	l.visibility_range_end = 110.0
	l.transform = Transform3D(Basis.looking_at(-Vector3(s[4], 0.0, s[5]), Vector3.UP), Vector3(s[1], s[2], s[3]))
	return l


## First points of the mapped outlines these models replace (four points stand for two outlines each).
const SKIP: Array[Vector2] = [
	Vector2(1030.7, 297.7),    # s 23 E
	Vector2(1028.1, 305.9),    # s 34 E
	Vector2(1025.1, 316.9),    # s 41 E
	Vector2(1023.7, 321.4),    # s 46 E
	Vector2(1022.2, 325.9),    # s 50 E
	Vector2(1021.1, 329.5),    # s 54 E
	Vector2(1011.9, 356.2),    # s 78 E
	Vector2(1010.7, 360.0),    # s 84 E
	Vector2(1008.2, 367.9),    # s 90 E
	Vector2(1006.8, 372.3),    # s 95 E
	Vector2(1005.8, 375.5),    # s 99 E
	Vector2(1004.2, 380.3),    # s 103 E
	Vector2(1006.5, 414.8),    # s 130 E
	Vector2(997.0, 416.8),    # s 141 E
	Vector2(995.6, 423.2),    # s 153 E
	Vector2(994.7, 429.3),    # s 159 E
	Vector2(994.4, 434.8),    # s 164 E
	Vector2(1006.8, 443.7),    # s 168 E
	Vector2(1006.5, 448.0),    # s 172 E
	Vector2(1006.7, 450.6),    # s 175 E
	Vector2(993.4, 449.5),    # s 179 E
	Vector2(994.9, 469.8),    # s 195 E
	Vector2(1011.6, 469.1),    # s 201 E
	Vector2(995.6, 474.7),    # s 206 E
	Vector2(996.3, 480.3),    # s 211 E
	Vector2(996.8, 484.4),    # s 215 E
	Vector2(997.4, 489.1),    # s 220 E
	Vector2(1006.7, 492.7),    # s 225 E
	Vector2(1015.8, 498.2),    # s 230 E
	Vector2(999.4, 503.6),    # s 235 E
	Vector2(1001.0, 513.8),    # s 240 E
	Vector2(1020.7, 520.2),    # s 247 E
	Vector2(1005.2, 540.4),    # s 262 E
	Vector2(1005.8, 544.3),    # s 271 E
	Vector2(1006.5, 549.6),    # s 276 E
	Vector2(1007.2, 554.4),    # s 281 E
	Vector2(1007.6, 557.3),    # s 285 E
	Vector2(1007.1, 562.2),    # s 289 E
	Vector2(1007.9, 566.9),    # s 294 E
	Vector2(1016.4, 570.4),    # s 299 E
	Vector2(1010.5, 580.1),    # s 316 E
	Vector2(1017.2, 632.7),    # s 364 E
	Vector2(1023.7, 640.2),    # s 378 E
	Vector2(1051.7, 659.8),    # s 405 E
	Vector2(1030.4, 722.5),    # s 453 E
	Vector2(1043.0, 771.0),    # s 504 E
	Vector2(1052.2, 796.2),    # s 533 E
	Vector2(1056.3, 797.5),    # s 536 E
	Vector2(1060.5, 798.8),    # s 539 E
	Vector2(1064.6, 800.1),    # s 542 E
	Vector2(1068.8, 801.4),    # s 545 E
	Vector2(1002.8, 342.4),    # s 65 W
	Vector2(1001.7, 347.0),    # s 72 W
	Vector2(1000.5, 351.3),    # s 76 W
	Vector2(999.6, 355.0),    # s 80 W
	Vector2(998.6, 358.6),    # s 84 W
	Vector2(996.0, 366.8),    # s 93 W
	Vector2(994.7, 371.0),    # s 97 W
	Vector2(985.4, 372.4),    # s 101 W
	Vector2(976.0, 382.0),    # s 106 W
	Vector2(986.7, 402.6),    # s 129 W
	Vector2(971.7, 402.7),    # s 133 W
	Vector2(972.5, 408.0),    # s 137 W
	Vector2(971.0, 407.7),    # s 142 W
	Vector2(980.9, 436.6),    # s 161 W
	Vector2(980.4, 440.6),    # s 167 W
	Vector2(965.8, 438.6),    # s 170 W
	Vector2(984.0, 415.3),    # s 151 W
	Vector2(980.3, 448.6),    # s 174 W
	Vector2(980.4, 452.8),    # s 179 W
	Vector2(968.0, 456.9),    # s 182 W
	Vector2(967.1, 461.1),    # s 186 W
	Vector2(966.6, 466.4),    # s 190 W
	Vector2(982.8, 479.4),    # s 199 W
	Vector2(983.3, 483.4),    # s 208 W
	Vector2(983.9, 488.2),    # s 212 W
	Vector2(985.0, 487.9),    # s 224 W
	Vector2(978.3, 506.8),    # s 235 W
	Vector2(987.9, 510.2),    # s 240 W
	Vector2(988.4, 515.2),    # s 244 W
	Vector2(988.8, 519.3),    # s 248 W
	Vector2(989.2, 523.2),    # s 253 W
	Vector2(989.6, 528.6),    # s 258 W
	Vector2(990.1, 532.6),    # s 262 W
	Vector2(990.6, 537.6),    # s 267 W
	Vector2(991.0, 542.6),    # s 272 W
	Vector2(991.5, 546.6),    # s 276 W
	Vector2(991.8, 550.4),    # s 281 W
	Vector2(987.3, 569.1),    # s 303 W
	Vector2(994.8, 581.7),    # s 315 W
	Vector2(997.2, 593.8),    # s 323 W
	Vector2(997.8, 596.8),    # s 326 W
	Vector2(998.5, 600.3),    # s 329 W
	Vector2(999.1, 603.4),    # s 333 W
	Vector2(1001.2, 609.3),    # s 338 W
	Vector2(992.1, 652.6),    # s 382 W
	Vector2(1001.9, 656.2),    # s 394 W
	Vector2(1009.7, 669.5),    # s 400 W
	Vector2(1010.1, 673.6),    # s 407 W
	Vector2(1010.8, 681.9),    # s 414 W
	Vector2(1011.5, 691.3),    # s 418 W
	Vector2(1011.6, 701.0),    # s 428 W
	Vector2(1000.2, 703.1),    # s 437 W
	Vector2(1031.8, 798.3),    # s 519 W
	Vector2(1031.2, 803.4),    # s 539 W
	Vector2(1037.2, 814.3),    # s 549 W
	Vector2(989.2, 750.2),    # s 485 W
	Vector2(1012.3, 842.0),    # s 577 W
	Vector2(1026.9, 309.7),    # part of a neighbour, or cut away
	Vector2(1009.4, 364.2),    # part of a neighbour, or cut away
	Vector2(1048.0, 794.9),    # part of a neighbour, or cut away
	Vector2(1019.6, 640.9),    # part of a neighbour, or cut away
]

# Written by tools/blender/lm_sv_canterbury_street.py: origin, tile, lettering, outlines and walls for collision.
const DATA := {
	"e1": {"origin": Vector2(1031, 322), "tile": "1_0",
		"signs": [
			["OFFICES TO LET", 1029.271, 41.233, 301.759, -0.9532, -0.3022, 0.3, "#39424a", 5.5],
			["SHOE REPAIRS", 1026.172, 40.893, 311.6, -0.9569, -0.2905, 0.27, "#2c3034", 6.58],
			["COMMUNITY ROOMS", 1024.261, 41.119, 319.108, -0.9549, -0.2971, 0.27, "#3b4148", 4.05],
			["NAILS", 1022.813, 41.274, 323.604, -0.9487, -0.3162, 0.27, "#efece2", 4.08],
			["REPAIRS", 1021.511, 41.434, 327.658, -0.9564, -0.2922, 0.27, "#8c2a28", 3.24],
			["GENERAL STORE", 1020.362, 41.545, 331.357, -0.9536, -0.3011, 0.27, "#8c2a28", 3.43],
		],
		"rings": [
			[36.88, 46.88, 1030.7, 297.7, 1028.1, 305.9, 1037.6, 308.8, 1040.2, 300.6],
			[37.17, 44.07, 1025.2, 315.3, 1026.9, 309.7, 1028.1, 305.9, 1037.6, 308.8, 1048.6, 312.2, 1047.4, 316.0, 1035.6, 318.5],
			[37.39, 45.49, 1025.1, 316.9, 1023.7, 321.4, 1035.9, 325.3, 1037.0, 325.7, 1041.9, 327.2, 1043.4, 322.7, 1026.4, 317.3, 1025.9, 317.2],
			[37.55, 45.55, 1023.7, 321.4, 1022.2, 325.9, 1034.5, 329.8, 1035.9, 325.3],
			[37.71, 45.71, 1022.2, 325.9, 1021.1, 329.5, 1033.5, 333.5, 1037.0, 334.6, 1038.1, 331.0, 1034.5, 329.8],
			[37.82, 45.82, 1021.1, 329.5, 1019.9, 333.3, 1021.9, 334.0, 1027.3, 335.7, 1027.8, 334.2, 1032.8, 335.8, 1033.5, 333.5],
		],
		"walls": [
			[38.19, 41.74, 1020.1, 334.43, 1015.08, 352.23],
			[37.48, 40.33, 1017.7, 342.22, 1017.4, 343.28, 1017.8, 343.39, 1018.1, 342.33, 1017.7, 342.22],
		],
	},
	"e2": {"origin": Vector2(1016, 377), "tile": "1_0",
		"signs": [
			["ADVICE CENTRE", 1013.645, 42.316, 354.668, -0.9648, -0.2631, 0.27, "#8c2a28", 3.43],
			["RECORDS", 1012.015, 42.557, 360.622, -0.9646, -0.2638, 0.27, "#efece2", 7.2],
			["BARBER", 1010.38, 42.714, 366.541, -0.9625, -0.2713, 0.27, "#efece2", 3.36],
			["GRILL HOUSE", 1006.941, 43.053, 378.503, -0.9565, -0.2919, 0.27, "#efece2", 4.36],
		],
		"rings": [
			[38.59, 46.39, 1014.31, 352.78, 1033.7, 358.9, 1033.1, 361.0, 1034.8, 361.5, 1034.3, 363.2, 1025.1, 360.3, 1015.4, 357.3, 1013.26, 356.63],
			[38.83, 46.63, 1013.26, 356.62, 1025.1, 360.3, 1024.4, 362.6, 1019.9, 367.4, 1011.05, 364.7],
			[38.99, 46.99, 1011.05, 364.7, 1019.9, 367.4, 1019.0, 370.2, 1015.5, 369.1, 1015.2, 370.1, 1009.99, 368.46],
			[39.13, 47.53, 1009.99, 368.46, 1015.2, 370.1, 1014.6, 372.0, 1020.8, 373.9, 1020.0, 376.5, 1008.74, 372.92],
			[39.24, 47.64, 1008.73, 372.92, 1020.0, 376.5, 1019.4, 378.4, 1013.4, 376.5, 1013.0, 377.7, 1007.82, 376.12],
			[39.33, 47.03, 1007.82, 376.12, 1013.0, 377.7, 1027.6, 382.3, 1026.0, 387.1, 1006.34, 380.97],
			[40.37, 50.82, 1006.5, 414.8, 1010.1, 415.8, 1011.7, 416.2, 1017.3, 395.5, 1008.8, 393.2, 1007.6, 397.4, 1002.7, 396.1, 998.2, 412.6, 1003.2, 413.9],
		],
	},
	"e3": {"origin": Vector2(1003, 434), "tile": "1_0",
		"signs": [
			["FISH BAR", 996.158, 44.377, 419.97, -0.9769, -0.2137, 0.27, "#6e2f2a", 5.63],
		],
		"rings": [
			[40.54, 50.9, 997.0, 416.8, 998.2, 412.6, 1003.2, 413.9, 1006.5, 414.8, 1010.1, 415.8, 1009.7, 417.1, 1011.8, 417.7, 1011.0, 420.5],
			[40.65, 50.2, 997.0, 416.8, 1011.0, 420.5, 1013.8, 421.2, 1012.8, 425.4, 1004.2, 423.2, 1003.6, 425.3, 995.6, 423.2],
			[40.83, 50.5, 995.6, 423.2, 994.7, 429.3, 1006.8, 430.4, 1007.2, 426.1, 1003.6, 425.3],
			[41.13, 50.8, 994.7, 429.3, 994.4, 434.8, 1009.9, 435.6, 1010.2, 433.8, 1008.6, 433.6, 1008.8, 430.5, 1006.8, 430.4],
			[41.23, 50.7, 994.4, 434.8, 994.2, 439.5, 1002.7, 440.2, 1002.8, 438.1, 1008.3, 438.4, 1008.4, 437.1, 1009.7, 437.2, 1009.9, 435.6],
			[41.26, 50.6, 1006.8, 443.7, 1007.2, 440.6, 1002.7, 440.2, 994.2, 439.5, 993.9, 442.5],
			[41.4, 50.4, 1006.5, 448.0, 1006.8, 443.7, 993.9, 442.5, 993.6, 446.8],
			[41.51, 50.4, 1006.7, 450.6, 1007.0, 448.0, 1006.5, 448.0, 993.6, 446.8, 993.4, 449.5],
			[41.65, 50.7, 993.4, 449.5, 993.1, 454.4, 1007.4, 455.7, 1007.7, 452.8, 1006.5, 452.7, 1006.7, 450.6],
		],
		"walls": [
			[41.05, 43.4, 993.1, 449.5, 992.8, 454.36, 993.1, 454.38, 993.4, 449.52, 993.1, 449.5],
			[40.47, 43.05, 993.65, 434.45, 993.64, 434.6, 993.79, 434.61, 993.8, 434.46, 993.65, 434.45],
			[40.56, 43.14, 993.23, 440.43, 993.22, 440.58, 993.37, 440.59, 993.38, 440.44, 993.23, 440.43],
			[40.77, 43.35, 992.88, 446.36, 992.87, 446.51, 993.02, 446.52, 993.03, 446.37, 992.88, 446.36],
			[40.94, 43.52, 992.53, 452.37, 992.52, 452.52, 992.67, 452.53, 992.68, 452.38, 992.53, 452.37],
		],
	},
	"e4": {"origin": Vector2(1007, 492), "tile": "1_0",
		"signs": [
			["CHICKEN & PIZZA", 1001.557, 47.317, 518.422, -0.9886, 0.1504, 0.27, "#efece2", 8.0],
		],
		"rings": [
			[42.24, 51.0, 994.9, 469.8, 994.2, 464.8, 1004.4, 463.8, 1011.2, 464.2, 1011.1, 467.4, 1005.0, 467.3, 1005.2, 468.6],
			[42.35, 51.5, 1011.6, 469.1, 1011.4, 471.7, 1007.1, 471.7, 1006.3, 471.7, 1006.6, 473.4, 1003.9, 473.7, 995.6, 474.7, 994.9, 469.8, 1005.2, 468.6],
			[42.47, 52.2, 995.6, 474.7, 996.3, 480.3, 1012.7, 478.3, 1012.4, 476.1, 1011.5, 476.2, 1011.4, 474.8, 1004.2, 475.7, 1003.9, 473.7],
			[42.58, 51.3, 996.3, 480.3, 996.8, 484.4, 1005.3, 483.4, 1005.0, 481.6, 1013.0, 480.6, 1012.7, 478.3],
			[42.68, 52.0, 996.8, 484.4, 997.4, 489.1, 1012.5, 487.2, 1012.2, 484.4, 1005.5, 485.3, 1005.3, 483.4],
			[42.74, 51.4, 997.4, 489.1, 998.0, 493.7, 1006.7, 492.7, 1006.5, 491.5, 1015.6, 490.2, 1015.2, 486.9, 1012.5, 487.2],
			[42.99, 52.99, 1006.7, 492.7, 1006.9, 494.1, 1015.8, 494.0, 1015.8, 498.2, 1006.4, 498.1, 998.8, 499.1, 998.0, 493.7],
			[43.13, 53.13, 1015.8, 498.2, 1015.6, 502.8, 1007.3, 502.6, 999.4, 503.6, 998.8, 499.1, 1006.4, 498.1],
			[43.21, 52.7, 999.4, 503.6, 1000.2, 508.6, 1008.9, 507.4, 1015.3, 507.6, 1015.6, 502.8, 1007.3, 502.6],
			[43.31, 52.9, 1001.0, 513.8, 1000.2, 508.6, 1008.9, 507.4, 1009.1, 509.6, 1017.3, 510.4, 1017.4, 513.6, 1009.1, 512.7],
			[43.59, 52.7, 1020.7, 520.2, 1020.1, 523.4, 1011.9, 521.9, 1002.4, 523.0, 1001.0, 513.8, 1009.1, 512.7, 1017.4, 513.6, 1017.8, 513.6, 1018.0, 516.9, 1010.8, 516.4, 1011.4, 518.6, 1019.9, 520.1],
		],
	},
	"e5": {"origin": Vector2(1015, 554), "tile": "1_0",
		"signs": [
			["SPICE HOUSE", 1003.947, 47.738, 532.799, -0.9896, 0.1441, 0.27, "#efece2", 4.65],
			["FRAMES", 1005.357, 47.995, 542.372, -0.9884, 0.1521, 0.27, "#efece2", 3.39],
			["GROCER", 1006.006, 48.072, 546.969, -0.9914, 0.1309, 0.27, "#3b5a44", 4.6],
			["UPHOLSTERY", 1007.206, 48.475, 559.73, -0.9948, -0.1015, 0.27, "#efece2", 4.24],
			["JOINERY", 1007.357, 48.644, 564.575, -0.9858, 0.1678, 0.27, "#efece2", 4.1],
		],
		"rings": [
			[44.01, 52.31, 1004.48, 535.46, 1003.7, 530.1, 1008.7, 529.4, 1016.5, 531.2, 1016.86, 533.65],
			[44.17, 52.47, 1005.2, 540.4, 1004.48, 535.46, 1016.86, 533.65, 1017.6, 538.7, 1014.1, 539.2, 1011.6, 539.5],
			[44.27, 52.3, 1005.8, 544.3, 1005.2, 540.4, 1011.6, 539.5, 1014.1, 539.2, 1014.4, 540.9, 1019.2, 540.2, 1019.6, 542.2],
			[44.35, 52.2, 1006.5, 549.6, 1005.8, 544.3, 1019.6, 542.2, 1027.3, 540.9, 1033.4, 539.9, 1034.4, 543.7, 1034.8, 545.2, 1022.0, 547.3, 1015.3, 548.3, 1013.0, 548.6],
			[44.5, 53.1, 1007.2, 554.4, 1006.5, 549.6, 1013.0, 548.6, 1015.3, 548.3, 1022.0, 547.3, 1022.7, 551.9, 1022.2, 552.0, 1013.6, 553.4],
			[44.61, 53.3, 1007.6, 557.3, 1007.2, 554.4, 1013.6, 553.4, 1022.2, 552.0, 1022.6, 554.8, 1014.1, 556.2],
			[44.75, 53.4, 1007.1, 562.2, 1007.6, 557.3, 1014.1, 556.2, 1022.6, 554.8, 1022.9, 556.6, 1029.0, 555.6, 1029.5, 558.5, 1014.9, 560.9],
			[44.92, 53.9, 1007.9, 566.9, 1007.1, 562.2, 1014.9, 560.9, 1015.1, 562.3, 1022.3, 561.1, 1022.9, 564.5, 1015.7, 565.7],
			[45.07, 54.4, 1016.4, 570.4, 1008.6, 571.6, 1007.9, 566.9, 1015.7, 565.7, 1015.9, 567.1, 1022.7, 566.1, 1023.2, 569.4],
			[45.26, 53.86, 1016.4, 570.4, 1008.6, 571.6, 1009.59, 571.44, 1011.49, 579.94, 1010.5, 580.1, 1018.1, 578.5],
			[45.59, 53.89, 1010.5, 580.1, 1012.4, 591.6, 1020.0, 586.6, 1018.1, 578.5],
		],
		"walls": [
			[45.96, 49.23, 1014.92, 593.0, 1019.67, 620.57],
		],
	},
	"e6": {"origin": Vector2(1032, 659), "tile": "1_0",
		"signs": [
			["PET SUPPLIES", 1024.923, 52.078, 673.703, -0.9958, 0.0914, 0.27, "#efece2", 10.19],
		],
		"rings": [
			[46.93, 54.63, 1020.63, 636.71, 1034.8, 623.7, 1031.6, 620.3, 1019.68, 630.57],
			[47.44, 51.74, 1023.7, 640.2, 1025.7, 652.1, 1022.87, 652.59, 1021.49, 641.99],
			[48.35, 56.65, 1051.7, 659.8, 1025.61, 679.6, 1024.76, 670.34, 1024.52, 667.48, 1045.3, 651.5],
			[49.08, 60.38, 1038.6, 692.6, 1038.0, 699.6, 1050.0, 697.3, 1050.8, 689.6],
		],
		"walls": [
			[49.46, 50.93, 1033.6, 702.0, 1036.6, 706.6],
			[49.73, 51.08, 1036.6, 706.6, 1055.0, 711.9],
			[49.28, 51.93, 1025.56, 724.84, 1025.53, 726.82],
			[49.34, 51.99, 1025.53, 726.82, 1025.5, 728.82],
			[49.4, 52.05, 1025.5, 728.82, 1025.47, 730.82],
			[49.46, 52.11, 1025.47, 730.82, 1025.45, 732.76],
			[49.54, 52.19, 1025.45, 732.76, 1025.45, 734.76],
			[49.62, 52.27, 1025.45, 734.76, 1025.45, 736.76],
		],
	},
	"e7": {"origin": Vector2(1056, 790), "tile": "1_0",
		"signs": [
			["GREENGROCER", 1032.009, 55.519, 762.546, -0.9089, 0.4171, 0.27, "#39424a", 6.95],
			["LAUNDRY", 1035.525, 55.519, 770.209, -0.9089, 0.4171, 0.27, "#39424a", 6.95],
			["TYRES & PARTS", 1039.042, 55.519, 777.872, -0.9089, 0.4171, 0.27, "#39424a", 6.95],
			["FORECOURT PARKING", 1062.521, 56.331, 820.727, -0.8972, 0.4417, 0.2, "#f0f0ec", 2.3],
		],
		"rings": [
			[49.62, 59.02, 1030.4, 722.5, 1034.8, 723.8, 1032.4, 731.7, 1028.0, 730.3],
			[51.79, 60.09, 1043.0, 771.0, 1046.6, 778.9, 1040.88, 781.53, 1030.33, 758.54, 1031.8, 757.9, 1050.7, 763.4, 1048.3, 770.8, 1042.1, 768.9],
			[52.32, 61.32, 1044.98, 789.85, 1046.1, 786.3, 1050.3, 787.6, 1054.4, 788.9, 1052.2, 796.2, 1047.46, 794.73],
			[52.39, 61.39, 1056.3, 797.5, 1052.2, 796.2, 1054.4, 788.9, 1058.6, 790.2],
			[52.44, 61.44, 1060.5, 798.8, 1056.3, 797.5, 1058.6, 790.2, 1062.8, 791.5],
			[52.47, 61.47, 1064.6, 800.1, 1060.5, 798.8, 1062.8, 791.5, 1066.9, 792.8],
			[52.5, 61.5, 1068.8, 801.4, 1064.6, 800.1, 1066.9, 792.8, 1071.1, 794.1],
			[53.29, 57.94, 1068.35, 822.31, 1074.66, 834.82, 1080.94, 831.72, 1074.63, 819.22],
			[53.59, 61.99, 1069.63, 837.96, 1072.63, 844.06, 1079.27, 840.79, 1076.27, 834.69],
		],
		"walls": [
			[50.35, 53.51, 1028.6, 730.6, 1027.4, 740.2],
			[53.16, 54.52, 1059.84, 817.03, 1063.16, 823.76],
			[52.14, 54.31, 1041.91, 782.06, 1043.58, 785.47],
			[51.72, 54.17, 1047.02, 796.16, 1050.43, 797.22, 1050.47, 797.09, 1047.06, 796.03, 1047.02, 796.16],
			[51.79, 54.24, 1051.77, 797.64, 1054.62, 798.54, 1054.67, 798.41, 1051.81, 797.5, 1051.77, 797.64],
			[51.84, 54.29, 1055.88, 798.94, 1058.82, 799.85, 1058.86, 799.72, 1055.92, 798.81, 1055.88, 798.94],
			[51.87, 54.32, 1060.07, 800.24, 1062.92, 801.14, 1062.97, 801.01, 1060.11, 800.1, 1060.07, 800.24],
			[51.9, 54.35, 1064.18, 801.54, 1067.12, 802.45, 1067.16, 802.32, 1064.22, 801.41, 1064.18, 801.54],
		],
	},
	"w1": {"origin": Vector2(987, 356), "tile": "0_0",
		"signs": [
			["CLOTHING", 1002.392, 42.13, 344.731, 0.9726, 0.2326, 0.27, "#3b4148", 4.07],
			["HOT FOOD", 1001.24, 42.255, 349.187, 0.9632, 0.2688, 0.27, "#efece2", 3.84],
			["SWEETS", 1000.192, 42.389, 353.182, 0.9717, 0.2364, 0.27, "#efece2", 3.28],
			["DINER", 999.24, 42.518, 356.837, 0.9635, 0.2676, 0.27, "#efece2", 3.21],
			["BUTCHER", 998.09, 42.641, 361.036, 0.9652, 0.2614, 0.27, "#efece2", 4.28],
			["BAR", 996.785, 42.804, 365.152, 0.9341, 0.3571, 0.27, "#f0ece0", 3.13],
			["BEAUTY", 995.489, 42.927, 368.942, 0.9553, 0.2957, 0.27, "#d1a94c", 3.78],
			["DENTURES", 994.086, 43.091, 373.149, 0.9417, 0.3363, 0.27, "#efece2", 3.84],
		],
		"rings": [
			[38.24, 48.64, 1002.8, 342.4, 1005.8, 334.8, 973.4, 322.2, 970.4, 329.9, 995.3, 339.5],
			[38.4, 46.5, 1001.7, 347.0, 1002.8, 342.4, 995.3, 339.5, 994.0, 344.0],
			[38.53, 48.38, 1000.5, 351.3, 1001.7, 347.0, 994.0, 344.0, 977.9, 337.6, 976.4, 341.4],
			[38.66, 48.51, 999.6, 355.0, 1000.5, 351.3, 976.4, 341.4, 975.0, 345.4, 983.7, 348.9],
			[38.79, 48.64, 998.6, 358.6, 999.6, 355.0, 983.7, 348.9, 975.0, 345.4, 966.1, 341.9, 964.6, 345.9, 981.8, 352.5],
			[38.92, 48.57, 998.6, 358.6, 997.3, 363.4, 989.0, 360.4, 978.4, 356.6, 979.6, 353.5, 981.2, 354.1, 981.8, 352.5],
			[39.08, 48.53, 996.0, 366.8, 997.3, 363.4, 989.0, 360.4, 978.4, 356.6, 977.9, 356.5, 976.6, 359.9, 982.1, 361.9],
			[39.2, 46.8, 994.7, 371.0, 996.0, 366.8, 982.1, 361.9, 980.6, 365.9],
			[39.37, 46.97, 985.4, 372.4, 980.2, 370.5, 979.1, 370.1, 980.6, 365.9, 994.7, 371.0, 993.2, 375.2, 991.1, 374.5],
			[39.5, 44.6, 976.0, 382.0, 980.2, 370.5, 985.4, 372.4, 991.1, 374.5, 989.1, 379.7, 980.2, 383.5],
		],
		"walls": [
			[38.65, 41.23, 995.51, 374.91, 995.55, 374.77, 995.41, 374.72, 995.37, 374.87, 995.51, 374.91],
			[38.7, 41.28, 995.01, 376.54, 995.06, 376.39, 994.91, 376.35, 994.87, 376.49, 995.01, 376.54],
			[38.74, 41.32, 994.5, 378.28, 994.54, 378.14, 994.4, 378.09, 994.36, 378.24, 994.5, 378.28],
			[38.78, 41.36, 994.04, 379.91, 994.08, 379.77, 993.93, 379.73, 993.89, 379.87, 994.04, 379.91],
			[38.84, 41.42, 993.57, 381.55, 993.61, 381.41, 993.47, 381.36, 993.42, 381.51, 993.57, 381.55],
			[38.9, 41.48, 993.11, 383.15, 993.15, 383.01, 993.0, 382.96, 992.96, 383.11, 993.11, 383.15],
			[38.96, 41.54, 992.63, 384.78, 992.67, 384.64, 992.53, 384.6, 992.49, 384.74, 992.63, 384.78],
			[39.02, 41.6, 992.15, 386.41, 992.2, 386.27, 992.05, 386.23, 992.01, 386.37, 992.15, 386.41],
			[39.07, 41.65, 991.68, 388.05, 991.72, 387.9, 991.58, 387.86, 991.53, 388.0, 991.68, 388.05],
		],
	},
	"w2": {"origin": Vector2(972, 419), "tile": "0_0",
		"signs": [
			["KITCHEN", 987.144, 43.727, 400.416, 0.9908, 0.1351, 0.27, "#efece2", 3.82],
			["CARPETS", 981.444, 44.892, 432.663, 0.9949, 0.1008, 0.27, "#efece2", 6.83],
			["GAMES", 980.794, 44.99, 438.618, 0.9923, 0.124, 0.27, "#efece2", 3.47],
			["ACCOUNTS", 982.818, 44.371, 422.196, 0.989, 0.1478, 0.27, "#efece2", 3.78],
			["LETTINGS", 982.168, 44.539, 426.546, 0.989, 0.1478, 0.27, "#efece2", 3.78],
		],
		"rings": [
			[40.2, 48.2, 986.7, 402.6, 987.3, 398.2, 970.2, 391.1, 968.5, 395.6, 968.2, 396.2, 972.9, 398.2, 976.1, 399.5, 978.5, 400.3],
			[40.35, 49.1, 971.7, 402.7, 972.4, 400.4, 975.5, 401.4, 976.1, 399.5, 978.5, 400.3, 986.7, 402.6, 986.0, 406.7, 977.5, 404.5],
			[40.49, 49.2, 972.5, 408.0, 972.9, 406.8, 969.3, 405.8, 970.3, 402.2, 971.7, 402.7, 977.5, 404.5, 986.0, 406.7, 985.0, 411.5, 981.1, 410.4],
			[40.58, 49.8, 971.0, 407.7, 970.0, 411.7, 972.6, 412.4, 984.0, 415.3, 985.0, 411.5, 981.1, 410.4, 972.5, 408.0],
			[41.17, 49.77, 980.9, 436.6, 981.7, 428.7, 962.4, 424.2, 962.2, 424.7, 954.6, 422.8, 954.0, 427.1, 953.5, 430.4, 960.7, 432.2, 960.6, 432.6, 970.4, 435.0],
			[41.27, 50.1, 980.4, 440.6, 980.9, 436.6, 970.4, 435.0, 960.6, 432.6, 959.7, 432.4, 959.4, 433.3, 953.2, 432.5, 953.0, 435.4, 952.9, 436.3, 965.8, 438.6, 973.2, 439.9],
			[41.4, 50.1, 965.8, 438.6, 973.2, 439.9, 980.4, 440.6, 980.2, 444.4, 972.3, 443.8, 972.2, 442.9, 967.9, 442.2, 968.0, 441.8, 965.3, 441.1],
			[40.57, 49.07, 984.0, 415.3, 983.0, 420.0, 981.7, 428.7, 962.4, 424.2, 956.7, 422.7, 957.9, 417.8, 971.0, 421.4, 971.9, 418.8, 974.7, 419.3, 975.2, 416.3, 971.9, 415.4, 972.6, 412.4],
		],
		"walls": [
			[39.75, 42.73, 987.05, 405.43, 987.51, 402.76, 986.7, 402.62, 986.24, 405.29, 987.05, 405.43],
			[39.89, 42.87, 985.8, 411.64, 985.88, 411.29, 985.08, 411.12, 985.0, 411.48, 985.8, 411.64],
			[39.89, 42.87, 986.12, 410.12, 986.79, 406.88, 986.0, 406.72, 985.32, 409.96, 986.12, 410.12],
			[39.98, 42.66, 985.41, 414.36, 986.08, 411.8, 985.94, 411.77, 985.27, 414.33, 985.41, 414.36],
			[40.8, 43.05, 982.07, 443.06, 982.2, 440.71, 982.06, 440.71, 981.94, 443.06, 982.07, 443.06],
			[39.47, 42.05, 990.01, 399.7, 990.05, 399.55, 989.9, 399.52, 989.87, 399.66, 990.01, 399.7],
			[39.93, 42.51, 986.58, 417.64, 986.6, 417.5, 986.45, 417.47, 986.43, 417.62, 986.58, 417.64],
		],
	},
	"w3": {"origin": Vector2(974, 477), "tile": "0_0",
		"signs": [
			["KEBAB HOUSE", 980.795, 45.567, 459.047, 0.9997, -0.0244, 0.27, "#efece2", 3.53],
			["LOCKSMITH", 981.045, 45.759, 463.738, 0.9972, -0.0753, 0.27, "#a8401c", 4.57],
			["FOOD & WINE", 982.094, 46.119, 472.88, 0.9916, -0.1297, 0.27, "#efece2", 11.28],
			["HAIR STUDIO", 983.744, 46.357, 485.782, 0.9923, -0.124, 0.27, "#efece2", 4.16],
			["HOT FOOD", 987.744, 46.938, 507.98, 0.9908, -0.1351, 0.27, "#efece2", 3.82],
		],
		"rings": [
			[41.51, 50.1, 980.3, 448.6, 980.2, 444.4, 972.3, 443.8, 972.2, 444.7, 965.9, 444.1, 965.3, 447.4, 966.1, 447.5, 973.1, 448.6],
			[41.66, 50.2, 980.4, 452.8, 980.3, 448.6, 973.1, 448.6, 966.1, 447.5, 965.8, 450.4, 972.5, 451.3, 972.3, 452.9, 976.0, 452.9],
			[41.77, 50.5, 968.0, 456.9, 968.1, 453.7, 972.2, 454.2, 972.3, 452.9, 976.0, 452.9, 980.4, 452.8, 980.6, 457.0, 972.3, 457.2],
			[41.84, 50.2, 967.1, 461.1, 967.1, 456.8, 968.0, 456.9, 972.3, 457.2, 980.6, 457.0, 980.7, 461.1, 972.6, 461.4],
			[42.03, 50.9, 966.6, 466.4, 966.6, 463.7, 966.8, 461.1, 967.1, 461.1, 972.6, 461.4, 980.7, 461.1, 981.1, 466.4, 975.9, 466.6, 973.1, 466.7, 969.6, 466.5],
			[42.39, 50.9, 982.8, 479.4, 981.1, 466.4, 975.9, 466.6, 973.1, 466.7, 969.6, 466.5, 966.6, 466.4, 964.2, 466.2, 964.4, 470.7, 968.9, 470.6, 969.0, 472.9, 964.4, 472.9, 963.6, 477.7, 971.4, 478.3, 971.6, 479.1, 975.5, 479.0, 975.7, 480.3],
			[42.52, 51.2, 983.3, 483.4, 982.8, 479.4, 975.7, 480.3, 974.5, 480.5, 974.6, 481.8, 971.2, 482.3, 971.4, 484.4, 972.7, 484.7],
			[42.63, 51.4, 983.9, 488.2, 983.3, 483.4, 972.7, 484.7, 973.1, 488.0, 975.5, 487.7, 975.7, 489.2],
			[43.11, 53.01, 985.0, 487.9, 987.3, 505.8, 978.3, 506.8, 977.7, 506.9, 977.6, 505.9, 975.1, 506.1, 974.6, 502.2, 977.2, 501.9, 976.5, 496.0, 973.7, 496.3, 973.1, 491.4, 975.9, 491.1, 975.7, 489.2, 983.9, 488.2],
			[43.21, 51.9, 978.3, 506.8, 977.7, 506.9, 975.5, 507.0, 975.1, 507.0, 974.7, 507.0, 974.9, 508.8, 972.9, 508.9, 969.6, 508.4, 969.6, 507.5, 959.8, 505.8, 959.9, 507.2, 960.1, 508.6, 966.7, 509.9, 973.0, 511.1, 973.7, 511.2, 975.8, 511.7, 987.9, 510.2, 987.3, 505.8],
		],
		"walls": [
			[40.91, 43.16, 981.9, 447.29, 981.83, 444.38, 981.69, 444.38, 981.76, 447.3, 981.9, 447.29],
			[41.06, 43.21, 981.65, 451.33, 981.59, 448.59, 981.45, 448.59, 981.51, 451.34, 981.65, 451.33],
			[41.17, 43.42, 981.53, 455.52, 981.4, 452.77, 981.26, 452.78, 981.39, 455.52, 981.53, 455.52],
			[41.92, 44.35, 984.41, 481.85, 984.09, 479.26, 983.95, 479.28, 984.27, 481.87, 984.41, 481.85],
		],
	},
	"w4": {"origin": Vector2(982, 534), "tile": "0_0",
		"signs": [
			["BAKERY", 991.795, 48.065, 548.489, 0.9969, -0.0787, 0.27, "#efece2", 3.28],
		],
		"rings": [
			[43.34, 51.9, 987.9, 510.2, 988.4, 515.2, 979.6, 516.0, 979.4, 514.7, 976.1, 514.8, 973.2, 514.2, 973.7, 511.2, 975.8, 511.7],
			[43.51, 52.1, 988.4, 515.2, 988.8, 519.3, 976.6, 520.4, 976.4, 518.0, 979.8, 517.7, 979.6, 516.0],
			[43.62, 52.2, 988.8, 519.3, 989.2, 523.2, 980.6, 524.1, 977.3, 524.3, 976.6, 520.4],
			[43.8, 52.2, 989.2, 523.2, 989.6, 528.6, 975.4, 530.1, 974.9, 526.8, 980.8, 526.2, 980.6, 524.1],
			[43.9, 52.4, 989.6, 528.6, 990.1, 532.6, 981.8, 533.5, 981.7, 532.3, 975.7, 532.9, 975.4, 530.1],
			[44.02, 52.7, 990.1, 532.6, 990.6, 537.6, 979.0, 538.8, 976.2, 539.1, 975.8, 535.7, 982.0, 535.1, 981.8, 533.5],
			[44.13, 53.0, 990.6, 537.6, 991.0, 542.6, 983.0, 543.5, 982.7, 541.7, 979.4, 542.1, 979.0, 538.8],
			[44.28, 53.4, 991.0, 542.6, 991.5, 546.6, 980.4, 547.9, 976.9, 547.2, 976.3, 547.1, 976.0, 544.5, 979.3, 544.1, 979.4, 545.0, 983.1, 544.6, 983.0, 543.5],
			[44.34, 53.5, 991.5, 546.6, 991.8, 550.4, 984.5, 551.2, 980.9, 551.5, 977.9, 551.7, 975.5, 550.6, 976.9, 547.2, 980.4, 547.9],
			[44.75, 53.55, 991.8, 550.4, 992.8, 558.1, 985.0, 554.9, 978.8, 552.3, 984.6, 551.8, 984.5, 551.2],
		],
		"walls": [
			[42.91, 45.16, 989.4, 517.82, 989.14, 515.15, 988.4, 515.22, 988.66, 517.89, 989.4, 517.82],
			[43.02, 45.27, 989.91, 521.74, 989.65, 519.23, 988.8, 519.32, 989.06, 521.83, 989.91, 521.74],
			[43.2, 45.45, 990.65, 528.5, 990.61, 528.04, 990.47, 528.05, 990.51, 528.51, 990.65, 528.5],
			[43.2, 45.45, 990.52, 526.85, 990.25, 523.14, 990.11, 523.15, 990.38, 526.86, 990.52, 526.85],
			[43.3, 45.55, 991.13, 531.06, 990.81, 528.47, 990.67, 528.49, 990.99, 531.08, 991.13, 531.06],
			[43.42, 45.77, 991.95, 537.45, 991.91, 537.06, 991.77, 537.07, 991.81, 537.46, 991.95, 537.45],
			[43.42, 45.77, 991.79, 535.87, 991.45, 532.49, 991.31, 532.5, 991.65, 535.89, 991.79, 535.87],
			[43.53, 46.21, 992.61, 542.45, 992.58, 542.06, 992.44, 542.08, 992.47, 542.46, 992.61, 542.45],
			[43.53, 46.21, 992.48, 540.88, 992.21, 537.49, 992.07, 537.5, 992.34, 540.89, 992.48, 540.88],
			[43.68, 45.93, 993.08, 544.99, 992.75, 542.4, 992.62, 542.42, 992.94, 545.01, 993.08, 544.99],
		],
	},
	"w5": {"origin": Vector2(989, 600), "tile": "0_0",
		"signs": [
			["THE WOODLAND TAVERN", 993.912, 49.393, 576.522, 0.9817, -0.1906, 0.28, "#d8c08a", 6],
			["OFF LICENCE & TAKEAWAY", 996.142, 49.309, 587.722, 0.9809, -0.1946, 0.27, "#efece2", 10.61],
			["TAILOR", 997.642, 49.393, 595.272, 0.9806, -0.1961, 0.27, "#3b4148", 2.63],
			["FLORIST", 998.292, 49.482, 598.521, 0.9806, -0.1961, 0.27, "#efece2", 3.07],
			["HOT FOOD", 998.942, 49.519, 601.822, 0.9818, -0.19, 0.27, "#efece2", 2.72],
			["HAIR", 999.693, 49.748, 605.975, 0.9854, -0.1705, 0.27, "#3b4148", 4.54],
			["DINING ROOMS", 1002.363, 50.246, 614.377, 0.9806, -0.1961, 0.27, "#efece2", 4.22],
		],
		"rings": [
			[45.13, 53.83, 987.3, 569.1, 992.8, 571.4, 994.8, 581.7, 977.7, 585.1, 976.9, 580.4, 982.4, 579.4, 981.6, 575.4, 983.1, 575.1, 982.7, 572.7],
			[45.58, 54.2, 994.8, 581.7, 997.2, 593.8, 980.8, 597.0, 979.8, 592.1, 986.0, 590.9, 985.6, 589.0, 978.8, 590.4, 977.7, 585.1],
			[45.67, 54.6, 997.2, 593.8, 997.8, 596.8, 984.3, 599.5, 981.4, 600.0, 980.8, 597.0],
			[45.76, 54.7, 997.8, 596.8, 998.5, 600.3, 985.9, 602.7, 985.0, 602.9, 984.3, 599.5],
			[45.79, 54.7, 998.5, 600.3, 999.1, 603.4, 986.5, 605.8, 985.9, 602.7],
			[46.02, 54.6, 999.1, 603.4, 1000.0, 608.6, 988.3, 610.7, 988.0, 608.9, 978.5, 610.6, 977.9, 607.3, 986.5, 605.8],
			[46.18, 54.58, 1001.2, 609.3, 988.0, 611.8, 988.58, 614.63, 1001.74, 612.0],
			[46.52, 56.02, 988.58, 614.63, 989.3, 618.1, 990.1, 618.0, 990.6, 620.1, 989.5, 620.3, 990.2, 623.5, 990.6, 623.4, 991.3, 626.6, 1001.6, 617.7, 1002.7, 616.8, 1001.74, 612.0],
		],
		"walls": [
			[47.1, 49.57, 1004.18, 626.2, 1005.38, 633.09],
			[47.13, 49.78, 1004.76, 634.21, 1006.65, 646.06],
			[44.31, 46.89, 996.46, 569.29, 996.44, 569.14, 996.29, 569.17, 996.31, 569.31, 996.46, 569.29],
			[44.38, 46.96, 996.93, 571.95, 996.9, 571.81, 996.75, 571.83, 996.78, 571.98, 996.93, 571.95],
			[44.42, 47.0, 997.4, 574.51, 997.38, 574.36, 997.23, 574.39, 997.26, 574.54, 997.4, 574.51],
			[44.47, 47.05, 997.85, 576.93, 997.83, 576.78, 997.68, 576.8, 997.71, 576.95, 997.85, 576.93],
			[44.55, 47.13, 998.28, 579.49, 998.25, 579.34, 998.1, 579.37, 998.13, 579.52, 998.28, 579.49],
			[44.63, 47.21, 998.7, 582.06, 998.67, 581.91, 998.53, 581.93, 998.55, 582.08, 998.7, 582.06],
			[45.02, 47.6, 1003.06, 596.54, 1003.04, 596.39, 1002.89, 596.42, 1002.91, 596.57, 1003.06, 596.54],
			[45.22, 47.8, 1004.05, 602.5, 1004.03, 602.35, 1003.88, 602.38, 1003.9, 602.52, 1004.05, 602.5],
			[45.52, 48.1, 1005.65, 611.42, 1005.63, 611.27, 1005.48, 611.3, 1005.51, 611.45, 1005.65, 611.42],
			[45.69, 48.27, 1006.66, 617.25, 1006.64, 617.1, 1006.49, 617.13, 1006.51, 617.28, 1006.66, 617.25],
			[45.87, 48.72, 1005.16, 624.77, 1004.98, 623.68, 1004.56, 623.75, 1004.74, 624.84, 1005.16, 624.77],
		],
	},
	"w6": {"origin": Vector2(1002, 683), "tile": "1_0",
		"signs": [
			["WORKSHOP", 997.14, 51.341, 653.911, 0.2785, -0.9604, 0.27, "#efece2", 8.95],
			["CAR SPARES", 1010.794, 51.676, 664.927, 0.9987, -0.0515, 0.27, "#30456e", 8.37],
			["CAR SPARES", 1005.394, 51.676, 657.035, 0.2822, -0.9594, 0.27, "#30456e", 6.02],
			["MINICABS", 1011.845, 52.821, 699.157, 0.9985, 0.054, 0.27, "#efece2", 3.19],
			["CONVENIENCE", 1012.145, 53.379, 707.196, 0.9979, -0.0644, 0.27, "#f4f4f0", 10.7],
		],
		"rings": [
			[47.62, 52.02, 992.1, 652.6, 1002.1, 655.5, 1001.9, 656.2, 1000.5, 660.7, 993.6, 658.6, 990.6, 657.7],
			[47.95, 56.35, 1001.9, 656.2, 1008.7, 658.2, 1010.4, 660.1, 1010.9, 669.8, 1009.7, 669.5, 999.9, 666.6, 1000.2, 665.7, 997.5, 665.0, 998.1, 662.9, 992.8, 661.3, 993.6, 658.6, 1000.5, 660.7],
			[48.1, 57.1, 1009.7, 669.5, 1010.1, 673.6, 1000.8, 674.7, 1000.0, 667.4, 999.9, 666.6],
			[48.36, 56.6, 1010.1, 673.6, 1010.8, 681.9, 998.2, 678.2, 994.7, 677.2, 995.3, 675.2, 997.6, 675.9, 998.2, 674.0, 1000.8, 674.7],
			[48.59, 56.9, 1010.8, 681.9, 1011.2, 687.0, 1004.9, 685.0, 1001.8, 684.2, 1002.2, 682.3, 997.6, 681.0, 998.2, 678.2],
			[48.74, 58.6, 1011.5, 691.3, 1011.2, 687.0, 1004.9, 685.0, 1001.8, 684.2, 998.1, 683.3, 996.9, 687.4, 998.8, 687.8, 999.8, 688.0],
			[48.93, 58.93, 1011.5, 691.3, 1011.8, 697.3, 1002.5, 696.1, 1002.3, 692.8, 999.6, 692.3, 999.2, 695.2, 986.2, 693.0, 986.9, 686.1, 996.9, 687.4, 998.8, 687.8, 999.8, 688.0],
			[49.1, 58.3, 1011.6, 701.0, 1011.8, 697.3, 1002.5, 696.1, 1002.5, 697.7, 999.5, 697.6, 999.3, 700.6],
			[49.65, 58.65, 1000.2, 703.1, 1000.0, 704.8, 992.7, 703.9, 992.1, 708.0, 991.5, 711.7, 1000.0, 712.9, 1011.4, 714.1, 1012.4, 713.4, 1011.6, 701.0, 999.3, 700.6, 999.7, 703.1],
		],
		"walls": [
			[47.5, 49.75, 1011.95, 671.99, 1011.69, 669.32, 1011.55, 669.33, 1011.81, 672.01, 1011.95, 671.99],
			[47.08, 49.66, 1011.42, 662.73, 1011.4, 662.58, 1011.25, 662.6, 1011.27, 662.75, 1011.42, 662.73],
			[47.44, 50.02, 1012.46, 672.55, 1012.45, 672.4, 1012.3, 672.41, 1012.31, 672.56, 1012.46, 672.55],
			[47.8, 50.38, 1013.19, 682.04, 1013.19, 681.89, 1013.04, 681.89, 1013.04, 682.04, 1013.19, 682.04],
			[48.45, 51.03, 1014.32, 700.3, 1014.31, 700.15, 1014.16, 700.16, 1014.17, 700.31, 1014.32, 700.3],
			[48.6, 51.18, 1014.42, 705.94, 1014.42, 705.79, 1014.27, 705.8, 1014.27, 705.95, 1014.42, 705.94],
		],
	},
	"w7": {"origin": Vector2(1023, 809), "tile": "1_0",
		"signs": [
			["MEDICAL CENTRE", 1012.59, 55.619, 757.745, 0.9986, -0.0534, 0.26, "#26468c", 4.4],
		],
		"rings": [
			[52.01, 62.31, 1031.8, 798.3, 1032.1, 797.4, 1031.2, 795.9, 1029.4, 795.3, 1027.8, 792.6, 1028.4, 792.2, 1026.9, 789.7, 1025.7, 789.4, 1017.6, 793.7, 1018.3, 795.2, 1011.1, 799.0, 1014.9, 806.1, 1022.2, 802.3, 1022.6, 803.1],
			[52.62, 62.52, 1033.15, 807.1, 1035.1, 810.8, 1016.3, 820.9, 1014.27, 817.05],
			[52.59, 62.49, 1031.2, 803.4, 1033.15, 807.1, 1014.27, 817.05, 1012.4, 813.5],
			[53.58, 63.48, 1037.2, 814.3, 1041.6, 822.5, 1026.3, 830.7, 1021.9, 822.4],
			[51.6, 60.4, 989.2, 750.2, 989.4, 767.8, 1013.0, 767.1, 1012.0, 748.4],
			[54.32, 59.02, 1012.3, 842.0, 1030.2, 831.4, 1051.1, 866.0, 1030.8, 878.0, 1020.7, 861.2, 1023.0, 859.8],
		],
		"walls": [
			[50.43, 53.22, 1011.87, 727.23, 1012.21, 731.63],
			[50.72, 53.41, 1012.21, 731.63, 1012.12, 741.48],
			[50.91, 53.74, 1012.12, 741.48, 1013.7, 753.67],
			[51.24, 53.98, 1013.7, 753.67, 1017.15, 764.61],
			[51.48, 54.25, 1017.15, 764.61, 1021.39, 773.93],
			[51.75, 54.47, 1021.39, 773.93, 1025.38, 783.1],
			[51.97, 54.68, 1025.38, 783.1, 1027.33, 787.71],
			[52.23, 53.59, 1029.35, 788.24, 1031.02, 791.65],
			[52.35, 53.78, 1032.61, 794.87, 1034.65, 798.88],
			[53.63, 56.58, 1045.67, 824.01, 1060.14, 853.11],
			[52.98, 55.33, 1044.23, 821.06, 1042.63, 818.08, 1042.51, 818.15, 1044.11, 821.13, 1044.23, 821.06],
			[52.98, 55.33, 1041.45, 815.88, 1039.85, 812.9, 1039.73, 812.97, 1041.33, 815.95, 1041.45, 815.88],
		],
	},
	"foot": {"origin": Vector2(1000, 430), "tile": "1_0",
	},
}
