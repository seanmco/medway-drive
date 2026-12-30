class_name LmSvCanterburyMid
## Canterbury Street, Gillingham, s 590 to 1180 of the survey (from below Frederick Road to the school), both sides: every mapped house
## built on its outline from shared house types (tools/blender/lm_sv_canterbury_mid_types.py and its table
## lm_sv_canterbury_mid.py, which also writes the tables below). Seventeen groups, each with a plain far version, and one
## mesh of footways where the map gives the street none. Lettering is real text here; shop names are invented or trade words.
##
## Joining: SKIP goes into LandmarkSets.skipped, `factories(key)` into LandmarkSets.factories. Two rows of LmGillingham.ME7_HOUSES that
## dress replaced houses must go (JOINING.txt).
## Houses the survey saw but the map lacks stand on assumed outlines; lm_sv_canterbury_mid_trees.py takes the false trees off them.

const PRE := "lm_sv_canterbury_mid_"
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
	return out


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
	root.name = "SvCanterburyMid_" + id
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
			if far:                                     # no shadows from so far off: saves draw calls
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_begin = NEAR_M if far else 0.0
			mi.visibility_range_end = FAR_M if far else NEAR_M
			mi.visibility_range_begin_margin = 0.0
			mi.visibility_range_end_margin = 0.0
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
	# [bottom, top, x, z, x, z, ...]: the mapped outlines, closed; then the free-standing walls, open
	for r: Array in d.get("rings", []):
		_curtain(faces, r, true)
	for r: Array in d.get("walls", []):
		_curtain(faces, r, false)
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
	l.visibility_range_end = 80.0
	l.transform = Transform3D(Basis.looking_at(-Vector3(s[4], 0.0, s[5]), Vector3.UP), Vector3(s[1], s[2], s[3]))
	return l


