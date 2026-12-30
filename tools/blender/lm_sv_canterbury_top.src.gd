class_name LmSvCanterburyTop
## Canterbury Street, Gillingham, from s 1180 (metres up from the High Street) to the Watling Street corner, both sides: every mapped house
## built on its outline from shared house types (tools/blender/lm_sv_canterbury_top_types.py and its table
## lm_sv_canterbury_top.py, which also writes the tables below). Eighteen groups, each with a plain far version, and one
## mesh of footways where the map gives the street none. Lettering is real text here; shop names are invented or trade words.
##
## Joining: SKIP goes into LandmarkSets.skipped, `factories(key)` into LandmarkSets.factories. Nothing old is replaced.

const PRE := "lm_sv_canterbury_top_"
const NEAR_M := 150.0      # from the middle of a group; beyond this the far version stands in
const FAR_M := 1200.0

## Photo-textured surfaces: key -> [texture, repeats per metre]. The mesh colour is the average colour of the wall.
const TEX := {"render": ["Plaster001", 0.5], "brick": ["Bricks097", 0.7], "stock": ["yellow_brick", 0.6], "slate": ["slate_gemini", 0.45],
	"tile": ["clay_roof_tiles_02", 0.5], "board": ["weatherboard_gemini", 0.6], "stone": ["large_sandstone_blocks_01", 0.6],
	"conc": ["Concrete048", 0.4], "asphalt": ["Concrete048", 0.5]}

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
uniform sampler2D nrm_render : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_brick : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_stock : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_slate : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_tile : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_board : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_stone : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_conc : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint[9];
uniform float per_m[9];
varying flat int kind;
varying vec3 weight;
varying vec3 at;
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
vec3 bump(int k, vec2 uv) {
	if (k == 0) return texture(nrm_render, uv).rgb;
	if (k == 1) return texture(nrm_brick, uv).rgb;
	if (k == 2) return texture(nrm_stock, uv).rgb;
	if (k == 3) return texture(nrm_slate, uv).rgb;
	if (k == 4) return texture(nrm_tile, uv).rgb;
	if (k == 5) return texture(nrm_board, uv).rgb;
	if (k == 6) return texture(nrm_stone, uv).rgb;
	return texture(nrm_conc, uv).rgb;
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
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * (kind < 9 ? per_m[kind] : 1.0) * vec3(1.0, -1.0, 1.0);
}
void fragment() {
	NORMAL_MAP_DEPTH = 0.0;
	if (kind < 9) {                  // the photo laid on from three sides, as Landmarks.pbr does
		vec2 side = at.zy * vec2(-1.0, 1.0);
		ALBEDO = tint[kind] * COLOR.rgb * (photo(kind, at.xy) * weight.z + photo(kind, at.xz) * weight.y + photo(kind, side) * weight.x);
		NORMAL_MAP = bump(kind, at.xy) * weight.z + bump(kind, at.xz) * weight.y + bump(kind, side) * weight.x;
		NORMAL_MAP_DEPTH = 0.6;
		ROUGHNESS = 0.92;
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
	if (kind < 10) {
		float f = 2.0 * lh * lh * ROUGHNESS - 0.5;
		d *= (1.0 + f * fresnel(nv)) * (1.0 + f * fresnel(nl));
	}
	DIFFUSE_LIGHT += LIGHT_COLOR * d * ATTENUATION;
	float s = 0.5;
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
		# the photo divided by its own average, times the colour in the mesh
		# (own half-size copies with mipmaps: the shared photos are imported without, and brick then swirls at a distance)
		var m := Landmarks.pbr(TEX[k][0], TEX[k][1]).duplicate() as StandardMaterial3D
		var own := "res://assets/tex/lm_sv_canterbury_top/%s_" % ("conc" if k == "asphalt" else k)
		if ResourceLoader.exists(own + "col.jpg"):
			m.albedo_texture = load(own + "col.jpg")
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			m.roughness_texture = null
			m.roughness = 0.92
			m.normal_enabled = ResourceLoader.exists(own + "nrm.jpg")
			m.normal_texture = load(own + "nrm.jpg") if m.normal_enabled else null
		var mean := Color(Landmarks.TEX_MEAN.get(TEX[k][0], "#888888"))
		if m.albedo_texture != null:
			m.albedo_color = Color(1.0 / maxf(mean.r, 0.1), 1.0 / maxf(mean.g, 0.1), 1.0 / maxf(mean.b, 0.1))
		else:
			m.albedo_color = Color.WHITE
		m.vertex_color_use_as_albedo = true
		Landmarks._mats[PRE + k] = m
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
	var tint := PackedVector3Array()
	var per := PackedFloat32Array()
	for k: String in ["render", "brick", "stock", "slate", "tile", "board", "stone", "conc", "asphalt"]:
		var one: StandardMaterial3D = Landmarks._mats[PRE + k]
		if k != "asphalt":                            # the same photo as conc
			all.set_shader_parameter("pic_" + k, one.albedo_texture)
			all.set_shader_parameter("nrm_" + k, one.normal_texture)
		var lin := one.albedo_color.srgb_to_linear()
		tint.append(Vector3(lin.r, lin.g, lin.b))
		per.append(TEX[k][1])
	all.set_shader_parameter("tint", tint)
	all.set_shader_parameter("per_m", per)


static func _group(id: String) -> Node3D:
	_materials()
	var d: Dictionary = DATA[id]
	var root := Node3D.new()
	root.name = "SvCanterburyTop_" + id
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
	l.visibility_range_end = 110.0
	l.transform = Transform3D(Basis.looking_at(-Vector3(s[4], 0.0, s[5]), Vector3.UP), Vector3(s[1], s[2], s[3]))
	return l


