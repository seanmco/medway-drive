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


