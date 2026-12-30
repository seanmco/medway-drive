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


## First points of the mapped outlines these models replace.
const SKIP: Array[Vector2] = [
	Vector2(1383.3, 1384.1),    # s 1171 E
	Vector2(1384.9, 1385.2),    # s 1213 E
	Vector2(1387.0, 1388.3),    # s 1217 E
	Vector2(1390.2, 1391.7),    # s 1222 E
	Vector2(1393.3, 1395.0),    # s 1226 E
	Vector2(1396.5, 1398.4),    # s 1231 E
	Vector2(1399.7, 1401.8),    # s 1236 E
	Vector2(1402.8, 1405.2),    # s 1242 E
	Vector2(1409.1, 1411.9),    # s 1249 E
	Vector2(1412.3, 1415.3),    # s 1254 E
	Vector2(1415.4, 1418.6),    # s 1258 E
	Vector2(1418.6, 1422.0),    # s 1263 E
	Vector2(1421.8, 1425.4),    # s 1268 E
	Vector2(1424.9, 1428.8),    # s 1272 E
	Vector2(1434.0, 1427.0),    # s 1276 E
	Vector2(1429.9, 1436.0),    # s 1281 E
	Vector2(1432.6, 1439.8),    # s 1285 E
	Vector2(1435.2, 1443.6),    # s 1290 E
	Vector2(1437.9, 1447.5),    # s 1294 E
	Vector2(1446.1, 1447.6),    # s 1300 E
	Vector2(1444.3, 1457.6),    # s 1307 E
	Vector2(1448.0, 1463.3),    # s 1314 E
	Vector2(1451.6, 1469.0),    # s 1321 E
	Vector2(1485.5, 1471.0),    # s 1341 E
	Vector2(1512.5, 1539.3),    # s 1417 E
	Vector2(1527.9, 1559.6),    # s 1436 E
	Vector2(1547.9, 1629.4),    # s 1501 E
	Vector2(1539.4, 1633.0),    # s 1505 E
	Vector2(1539.1, 1637.4),    # s 1509 E
	Vector2(1538.7, 1641.7),    # s 1513 E
	Vector2(1538.4, 1645.9),    # s 1518 E
	Vector2(1538.0, 1650.3),    # s 1523 E
	Vector2(1542.4, 1672.5),    # s 1540 E
	Vector2(1551.3, 1674.4),    # s 1544 E
	Vector2(1550.7, 1674.5),    # s 1549 E
	Vector2(1545.1, 1680.8),    # s 1553 E
	Vector2(1546.5, 1685.0),    # s 1558 E
	Vector2(1547.9, 1689.1),    # s 1562 E
	Vector2(1549.3, 1693.2),    # s 1566 E
	Vector2(1550.7, 1697.4),    # s 1571 E
	Vector2(1552.1, 1701.5),    # s 1575 E
	Vector2(1553.4, 1705.6),    # s 1579 E
	Vector2(1554.8, 1709.8),    # s 1584 E
	Vector2(1556.2, 1713.9),    # s 1588 E
	Vector2(1557.6, 1718.1),    # s 1593 E
	Vector2(1559.0, 1722.2),    # s 1597 E
	Vector2(1560.4, 1726.3),    # s 1601 E
	Vector2(1561.6, 1730.3),    # s 1605 E
	Vector2(1562.9, 1734.3),    # s 1610 E
	Vector2(1564.2, 1738.6),    # s 1614 E
	Vector2(1565.7, 1742.8),    # s 1619 E
	Vector2(1567.0, 1746.8),    # s 1624 E
	Vector2(1568.5, 1751.0),    # s 1632 E
	Vector2(1589.3, 1763.8),    # s 1652 E
	Vector2(1586.3, 1771.9),    # s 1656 E
	Vector2(1589.0, 1775.2),    # s 1660 E
	Vector2(1591.8, 1778.4),    # s 1665 E
	Vector2(1599.5, 1777.5),    # s 1670 E
	Vector2(1617.8, 1761.1),    # s 1695 E
	Vector2(1637.7, 1816.7),    # s 1719 E
	Vector2(1625.7, 1825.6),    # s 1724 E
	Vector2(1365.1, 1388.1),    # s 1197 W
	Vector2(1368.5, 1391.2),    # s 1201 W
	Vector2(1371.9, 1394.4),    # s 1206 W
	Vector2(1375.2, 1397.5),    # s 1211 W
	Vector2(1378.7, 1400.4),    # s 1216 W
	Vector2(1382.5, 1403.6),    # s 1220 W
	Vector2(1385.7, 1406.6),    # s 1225 W
	Vector2(1389.4, 1410.2),    # s 1229 W
	Vector2(1392.8, 1413.5),    # s 1239 W
	Vector2(1395.9, 1417.0),    # s 1244 W
	Vector2(1399.0, 1420.4),    # s 1249 W
	Vector2(1402.0, 1423.8),    # s 1253 W
	Vector2(1405.0, 1427.4),    # s 1258 W
	Vector2(1407.8, 1430.8),    # s 1262 W
	Vector2(1410.7, 1434.4),    # s 1267 W
	Vector2(1413.7, 1438.1),    # s 1272 W
	Vector2(1423.5, 1452.4),    # s 1291 W
	Vector2(1426.1, 1456.2),    # s 1295 W
	Vector2(1428.7, 1459.8),    # s 1300 W
	Vector2(1431.4, 1463.8),    # s 1304 W
	Vector2(1433.9, 1467.5),    # s 1309 W
	Vector2(1436.5, 1471.3),    # s 1313 W
	Vector2(1439.1, 1475.1),    # s 1318 W
	Vector2(1441.7, 1478.9),    # s 1322 W
	Vector2(1444.2, 1482.6),    # s 1327 W
	Vector2(1446.8, 1486.4),    # s 1332 W
	Vector2(1449.4, 1490.2),    # s 1336 W
	Vector2(1452.0, 1494.0),    # s 1341 W
	Vector2(1454.6, 1497.8),    # s 1345 W
	Vector2(1457.2, 1501.5),    # s 1350 W
	Vector2(1459.8, 1505.3),    # s 1354 W
	Vector2(1462.4, 1509.1),    # s 1359 W
	Vector2(1465.0, 1512.9),    # s 1363 W
	Vector2(1467.6, 1516.6),    # s 1368 W
	Vector2(1470.2, 1520.4),    # s 1373 W
	Vector2(1472.8, 1524.2),    # s 1377 W
	Vector2(1475.3, 1528.0),    # s 1382 W
	Vector2(1477.9, 1531.8),    # s 1386 W
	Vector2(1480.5, 1535.5),    # s 1391 W
	Vector2(1483.1, 1539.3),    # s 1396 W
	Vector2(1485.7, 1543.1),    # s 1400 W
	Vector2(1488.3, 1546.9),    # s 1405 W
	Vector2(1478.5, 1564.1),    # s 1410 W
	Vector2(1487.1, 1563.8),    # s 1415 W
	Vector2(1483.2, 1569.8),    # s 1422 W
	Vector2(1490.6, 1572.9),    # s 1427 W
	Vector2(1486.7, 1579.3),    # s 1432 W
	Vector2(1493.8, 1581.5),    # s 1436 W
	Vector2(1488.6, 1589.5),    # s 1442 W
	Vector2(1497.7, 1590.6),    # s 1447 W
	Vector2(1501.1, 1600.5),    # s 1454 W
	Vector2(1512.3, 1607.9),    # s 1478 W
	Vector2(1517.6, 1624.5),    # s 1493 W
	Vector2(1518.8, 1630.8),    # s 1499 W
	Vector2(1520.0, 1637.0),    # s 1507 W
	Vector2(1514.1, 1648.1),    # s 1514 W
	Vector2(1523.0, 1650.7),    # s 1519 W
	Vector2(1524.1, 1655.0),    # s 1523 W
	Vector2(1525.1, 1659.4),    # s 1527 W
	Vector2(1531.8, 1674.0),    # s 1543 W
	Vector2(1533.1, 1678.6),    # s 1548 W
	Vector2(1534.4, 1683.2),    # s 1553 W
	Vector2(1535.7, 1687.8),    # s 1557 W
	Vector2(1537.0, 1692.3),    # s 1562 W
	Vector2(1538.5, 1696.8),    # s 1567 W
	Vector2(1540.5, 1704.0),    # s 1578 W
	Vector2(1543.3, 1746.1),    # s 1605 W
	Vector2(1558.0, 1751.4),    # bus shelter, rebuilt as a shelter
	Vector2(1622.1, 1817.8),    # sliver of the Watling Street corner that lies on the carriageway
]

# Written by tools/blender/lm_sv_canterbury_top.py: origin, tile, lettering, outlines and walls for collision.
const DATA := {
	"e1": {"origin": Vector2(1380, 1360), "tile": "1_1",
		"signs": [
			["CLINIC", 1363.036, 73.065, 1363.29, -0.7188, 0.6952, 0.26, "#f0f0ec", 2.6],
			["NEWS", 1368.846, 72.932, 1369.363, -0.7188, 0.6952, 0.27, "#efece2", 4.14],
			["BARBER", 1372.25, 72.932, 1372.882, -0.7188, 0.6952, 0.27, "#efece2", 4.13],
			["FOOD STORE", 1380.36, 72.924, 1381.269, -0.7188, 0.6952, 0.27, "#39424a", 7.02],
		],
		"rings": [
			[68.58, 76.71, 1367.28, 1367.53, 1345.1, 1344.6, 1357.5, 1330.2, 1362.0, 1333.9, 1364.5, 1330.8, 1384.73, 1348.49],
			[68.63, 78.21, 1370.62, 1370.99, 1367.28, 1367.53, 1384.73, 1348.49, 1385.2, 1348.9, 1373.6, 1361.2, 1375.1, 1362.7, 1379.3, 1358.5, 1380.69, 1360.01],
			[69.21, 78.21, 1374.02, 1374.51, 1370.68, 1371.05, 1380.88, 1360.21, 1384.15, 1363.74],
			[68.91, 78.27, 1377.32, 1377.91, 1373.97, 1374.46, 1383.99, 1363.57, 1384.2, 1363.8, 1380.3, 1368.2, 1381.9, 1370.0, 1385.8, 1365.8, 1384.9, 1365.0, 1391.8, 1358.9, 1393.45, 1360.38],
			[68.97, 78.37, 1383.3, 1384.1, 1377.63, 1378.24, 1394.98, 1361.8, 1399.1, 1366.5, 1396.9, 1369.4, 1387.4, 1377.8, 1388.6, 1379.1],
		],
		"walls": [
			[68.57, 71.15, 1366.91, 1370.79, 1367.02, 1370.89, 1367.12, 1370.78, 1367.01, 1370.67, 1366.91, 1370.79],
			[68.67, 71.25, 1369.15, 1372.87, 1369.26, 1372.97, 1369.36, 1372.86, 1369.25, 1372.76, 1369.15, 1372.87],
			[68.67, 71.25, 1371.34, 1374.92, 1371.45, 1375.03, 1371.55, 1374.92, 1371.44, 1374.81, 1371.34, 1374.92],
			[68.69, 71.27, 1373.49, 1376.94, 1373.6, 1377.04, 1373.7, 1376.93, 1373.59, 1376.83, 1373.49, 1376.94],
			[68.76, 71.34, 1377.87, 1381.04, 1377.98, 1381.14, 1378.08, 1381.03, 1377.98, 1380.93, 1377.87, 1381.04],
			[68.81, 71.39, 1380.98, 1384.03, 1381.09, 1384.14, 1381.2, 1384.04, 1381.09, 1383.93, 1380.98, 1384.03],
		],
	},
	"e2": {"origin": Vector2(1405, 1397), "tile": "1_1",
		"signs": [
			["CHEMIST", 1406.138, 73.495, 1408.378, -0.7285, 0.685, 0.27, "#f4f4f0", 7.91],
		],
		"rings": [
			[69.35, 77.92, 1384.9, 1385.2, 1387.0, 1388.3, 1397.3, 1378.8, 1394.8, 1375.9, 1390.3, 1380.1],
			[69.38, 78.5, 1387.0, 1388.3, 1390.2, 1391.7, 1396.0, 1386.2, 1395.1, 1385.2, 1399.5, 1381.1, 1397.3, 1378.8],
			[69.47, 78.6, 1390.2, 1391.7, 1393.3, 1395.0, 1403.6, 1385.5, 1401.4, 1383.2, 1397.0, 1387.2, 1396.0, 1386.2],
			[69.58, 78.12, 1393.3, 1395.0, 1396.5, 1398.4, 1402.4, 1393.0, 1401.6, 1392.1, 1406.0, 1388.0, 1403.6, 1385.5],
			[69.62, 78.5, 1396.5, 1398.4, 1399.7, 1401.8, 1410.0, 1392.2, 1407.9, 1389.8, 1403.3, 1394.0, 1402.4, 1393.0],
			[69.66, 78.4, 1403.09, 1404.93, 1408.7, 1399.7, 1407.7, 1398.7, 1412.2, 1394.6, 1410.0, 1392.2, 1399.99, 1401.53],
			[69.63, 78.9, 1409.4, 1411.63, 1415.0, 1406.5, 1414.1, 1405.5, 1418.6, 1401.4, 1414.0, 1396.5, 1409.6, 1400.7, 1408.7, 1399.7, 1403.09, 1404.93],
			[69.74, 78.7, 1412.54, 1415.07, 1422.8, 1405.4, 1420.4, 1403.0, 1415.8, 1407.4, 1415.0, 1406.5, 1409.34, 1411.68],
			[69.82, 78.46, 1412.3, 1415.3, 1415.4, 1418.6, 1421.3, 1413.2, 1420.0, 1411.8, 1424.8, 1407.6, 1422.8, 1405.4],
		],
	},
	"e3": {"origin": Vector2(1438, 1437), "tile": "1_1",
		"rings": [
			[69.95, 78.52, 1415.4, 1418.6, 1418.6, 1422.0, 1429.1, 1412.3, 1426.6, 1409.7, 1422.0, 1414.0, 1421.3, 1413.2],
			[70.03, 78.8, 1418.6, 1422.0, 1421.8, 1425.4, 1427.6, 1420.0, 1426.6, 1418.8, 1431.2, 1414.6, 1429.1, 1412.3],
			[70.05, 78.9, 1421.8, 1425.4, 1424.9, 1428.8, 1434.9, 1419.7, 1432.7, 1417.3, 1428.5, 1420.9, 1427.6, 1420.0],
			[69.9, 79.1, 1427.67, 1431.82, 1434.0, 1427.0, 1432.9, 1425.6, 1436.8, 1421.9, 1434.9, 1419.7, 1425.25, 1428.48],
			[69.91, 78.9, 1434.0, 1427.0, 1428.02, 1431.55, 1430.64, 1435.49, 1442.1, 1427.6, 1439.9, 1424.4, 1434.6, 1428.0],
			[69.93, 78.71, 1433.4, 1439.26, 1439.4, 1435.2, 1438.2, 1433.5, 1443.5, 1430.0, 1442.1, 1427.6, 1430.7, 1435.45],
			[70.04, 78.79, 1435.99, 1443.07, 1447.2, 1435.5, 1445.3, 1432.7, 1440.1, 1436.3, 1439.4, 1435.2, 1433.39, 1439.27],
			[70.18, 79.1, 1438.6, 1447.02, 1444.7, 1442.9, 1443.7, 1441.6, 1449.0, 1438.0, 1447.2, 1435.5, 1435.9, 1443.12],
			[70.21, 78.99, 1441.16, 1450.93, 1446.1, 1447.6, 1452.3, 1443.4, 1450.2, 1440.3, 1445.2, 1443.7, 1444.7, 1442.9, 1438.46, 1447.12],
			[70.68, 79.8, 1446.1, 1447.6, 1441.22, 1450.89, 1444.93, 1457.21, 1450.2, 1454.0],
			[70.79, 79.7, 1448.62, 1462.9, 1453.8, 1459.6, 1450.2, 1454.0, 1444.93, 1457.21],
			[70.93, 80.0, 1452.19, 1468.62, 1457.4, 1465.3, 1453.8, 1459.6, 1448.59, 1462.92],
			[70.93, 79.6, 1457.59, 1474.0, 1463.2, 1473.4, 1457.4, 1465.3, 1452.2, 1468.61],
		],
		"walls": [
			[70.33, 72.78, 1451.4, 1469.46, 1455.28, 1473.34, 1455.38, 1473.24, 1451.5, 1469.36, 1451.4, 1469.46],
			[70.33, 72.78, 1456.12, 1474.18, 1456.77, 1474.83, 1456.86, 1474.73, 1456.22, 1474.08, 1456.12, 1474.18],
		],
	},
	"e4": {"origin": Vector2(1479, 1490), "tile": "1_1",
		"signs": [
			["CAR PARTS", 1462.476, 75.678, 1482.659, -0.819, 0.5737, 0.3, "#f0f0ec", 8.49],
			["MEETING HALL", 1479.855, 76.064, 1507.313, -0.819, 0.5737, 0.22, "#f0f0ec", 2.9],
		],
		"rings": [
			[70.76, 79.5, 1485.5, 1471.0, 1463.2, 1473.4, 1456.7, 1474.1, 1475.66, 1501.17, 1480.88, 1497.75, 1478.0, 1493.0, 1481.0, 1490.8, 1477.5, 1484.8, 1476.3, 1477.6, 1486.2, 1477.0],
			[71.83, 78.93, 1475.39, 1500.79, 1478.26, 1504.89, 1483.04, 1501.3, 1480.43, 1497.01],
			[72.06, 80.0, 1478.44, 1505.13, 1482.48, 1510.9, 1487.31, 1513.83, 1488.8, 1513.4, 1487.1, 1503.1, 1484.5, 1503.7, 1483.33, 1501.77],
		],
	},
	"e5": {"origin": Vector2(1523, 1555), "tile": "1_1",
		"rings": [
			[73.66, 80.96, 1512.5, 1539.3, 1521.4, 1535.0, 1527.7, 1547.7, 1518.8, 1552.1],
			[74.18, 80.18, 1527.9, 1559.6, 1531.5, 1567.7, 1522.4, 1571.7, 1518.8, 1563.6],
		],
		"walls": [
			[72.73, 74.21, 1508.6, 1524.0, 1510.8, 1530.0],
			[72.96, 74.6, 1510.8, 1530.0, 1512.6, 1535.0],
			[71.69, 74.99, 1509.59, 1527.04, 1508.49, 1524.04],
			[71.8, 75.1, 1510.69, 1530.04, 1509.59, 1527.04],
			[71.94, 75.24, 1511.59, 1532.54, 1510.69, 1530.04],
			[72.13, 75.43, 1512.49, 1535.04, 1511.59, 1532.54],
		],
	},
	"e6": {"origin": Vector2(1546, 1642), "tile": "1_1",
		"signs": [
			["FISHING TACKLE", 1541.502, 80.307, 1652.868, -0.9978, -0.0665, 0.27, "#efece2", 3.89],
		],
		"rings": [
			[75.87, 85.3, 1547.9, 1629.4, 1539.8, 1628.7, 1539.4, 1633.0, 1554.4, 1634.4, 1554.6, 1631.4, 1547.8, 1630.8],
			[76.01, 84.9, 1539.4, 1633.0, 1539.1, 1637.4, 1547.2, 1638.1, 1547.3, 1636.6, 1554.0, 1637.2, 1554.4, 1634.4],
			[76.16, 85.3, 1539.1, 1637.4, 1538.7, 1641.7, 1552.6, 1643.0, 1552.8, 1640.1, 1547.0, 1639.6, 1547.2, 1638.1],
			[76.39, 85.9, 1539.49, 1646.0, 1546.4, 1646.6, 1546.5, 1645.3, 1552.2, 1645.8, 1552.6, 1643.0, 1539.79, 1641.8],
			[76.55, 86.35, 1540.45, 1650.51, 1552.1, 1651.5, 1552.4, 1648.5, 1546.3, 1648.0, 1546.4, 1646.6, 1540.85, 1646.11],
			[76.58, 85.5, 1541.5, 1655.13, 1545.7, 1655.5, 1545.8, 1653.8, 1552.0, 1654.2, 1552.1, 1651.5, 1541.8, 1650.62],
		],
		"walls": [
			[74.87, 76.45, 1527.45, 1586.89, 1529.89, 1594.25],
			[75.15, 76.67, 1529.89, 1594.25, 1531.57, 1601.29],
			[75.37, 76.87, 1531.57, 1601.29, 1533.09, 1608.36],
			[75.65, 77.08, 1533.66, 1611.31, 1534.96, 1617.56],
			[75.27, 77.72, 1536.6, 1628.42, 1536.32, 1631.34, 1536.46, 1631.35, 1536.74, 1628.43, 1536.6, 1628.42],
			[75.41, 77.86, 1537.34, 1634.25, 1537.13, 1637.25, 1537.27, 1637.26, 1537.48, 1634.26, 1537.34, 1634.25],
			[75.56, 78.01, 1537.91, 1637.31, 1537.64, 1640.22, 1537.78, 1640.24, 1538.05, 1637.32, 1537.91, 1637.31],
			[75.79, 78.24, 1538.74, 1643.08, 1538.54, 1645.91, 1538.68, 1645.92, 1538.88, 1643.09, 1538.74, 1643.08],
			[75.95, 78.3, 1539.89, 1646.05, 1539.62, 1649.04, 1539.76, 1649.05, 1540.03, 1646.06, 1539.89, 1646.05],
		],
	},
	"e7": {"origin": Vector2(1555, 1687), "tile": "1_1",
		"signs": [
			["REPAIRS", 1548.185, 80.631, 1665.976, -0.0549, -0.9985, 0.26, "#e6e6e0", 2.88],
		],
		"rings": [
			[77.12, 85.62, 1546.19, 1671.37, 1556.2, 1668.4, 1555.4, 1665.8, 1546.3, 1666.3, 1544.99, 1666.68],
			[77.34, 85.64, 1551.3, 1674.4, 1550.7, 1674.5, 1547.39, 1675.48, 1546.19, 1671.38, 1556.2, 1668.4, 1557.0, 1671.0, 1550.8, 1672.8],
			[77.46, 86.1, 1550.7, 1674.5, 1547.38, 1675.48, 1548.84, 1679.55, 1552.0, 1678.5, 1560.4, 1675.8, 1559.6, 1673.2, 1551.2, 1676.0],
			[77.63, 86.6, 1549.98, 1683.84, 1553.4, 1682.7, 1553.0, 1681.3, 1559.4, 1679.2, 1558.5, 1676.4, 1552.0, 1678.5, 1548.58, 1679.64],
			[77.71, 86.3, 1551.28, 1687.97, 1554.8, 1686.8, 1561.3, 1684.7, 1560.4, 1682.1, 1553.9, 1684.2, 1553.4, 1682.7, 1549.88, 1683.87],
			[77.86, 86.5, 1552.62, 1692.14, 1556.2, 1691.0, 1555.7, 1689.6, 1562.0, 1687.5, 1561.1, 1684.7, 1554.8, 1686.8, 1551.2, 1688.0],
			[77.95, 86.4, 1553.85, 1696.35, 1557.6, 1695.1, 1564.0, 1693.0, 1563.1, 1690.2, 1556.6, 1692.3, 1556.2, 1691.0, 1552.46, 1692.19],
			[78.07, 86.37, 1555.14, 1700.49, 1559.0, 1699.2, 1558.6, 1698.3, 1565.1, 1696.1, 1564.0, 1692.9, 1557.6, 1695.1, 1553.74, 1696.39],
			[78.21, 86.51, 1556.33, 1704.66, 1560.3, 1703.4, 1566.5, 1701.4, 1565.6, 1698.8, 1559.5, 1700.8, 1559.0, 1699.2, 1555.02, 1700.53],
			[78.29, 86.59, 1557.72, 1708.83, 1561.7, 1707.5, 1561.2, 1705.9, 1567.0, 1703.8, 1566.2, 1701.4, 1560.3, 1703.4, 1556.33, 1704.66],
		],
		"walls": [
			[76.74, 79.04, 1546.92, 1673.81, 1546.97, 1673.93, 1547.05, 1674.03, 1547.16, 1674.1, 1547.28, 1674.15, 1547.41, 1674.17, 1547.54, 1674.15],
		],
	},
	"e8": {"origin": Vector2(1569, 1730), "tile": "1_1",
		"rings": [
			[78.4, 86.7, 1559.05, 1712.95, 1563.1, 1711.6, 1569.1, 1709.6, 1568.1, 1706.7, 1562.2, 1708.8, 1561.7, 1707.5, 1557.65, 1708.85],
			[78.52, 87.0, 1560.32, 1717.19, 1564.5, 1715.8, 1564.0, 1714.2, 1570.1, 1712.2, 1569.2, 1709.6, 1563.1, 1711.6, 1558.92, 1712.99],
			[78.63, 87.2, 1561.67, 1721.31, 1565.9, 1719.9, 1571.6, 1718.1, 1570.5, 1714.8, 1564.8, 1716.6, 1564.5, 1715.8, 1560.27, 1717.21],
			[78.75, 87.8, 1563.05, 1725.46, 1567.3, 1724.1, 1566.7, 1722.3, 1572.3, 1720.6, 1571.5, 1718.2, 1565.9, 1719.9, 1561.64, 1721.32],
			[78.82, 87.3, 1564.18, 1729.3, 1574.2, 1725.4, 1573.2, 1722.5, 1567.4, 1725.1, 1567.3, 1724.1, 1563.03, 1725.46],
			[78.9, 87.3, 1565.55, 1733.38, 1569.8, 1731.9, 1569.3, 1730.5, 1575.1, 1728.0, 1574.2, 1725.4, 1564.21, 1729.28],
			[79.01, 87.31, 1566.94, 1737.44, 1577.0, 1733.2, 1576.1, 1730.6, 1570.1, 1733.0, 1569.8, 1731.9, 1565.7, 1733.33],
			[79.08, 87.9, 1566.93, 1737.45, 1577.0, 1733.2, 1578.0, 1736.2, 1572.3, 1738.5, 1572.9, 1740.1, 1568.47, 1741.76],
			[79.18, 88.0, 1569.95, 1745.64, 1577.7, 1742.6, 1580.3, 1741.6, 1579.1, 1738.4, 1573.0, 1741.0, 1572.9, 1740.1, 1568.66, 1741.69],
			[79.27, 87.8, 1571.89, 1749.65, 1576.3, 1747.9, 1575.6, 1746.5, 1578.7, 1745.2, 1577.7, 1742.6, 1570.4, 1745.47],
			[79.52, 87.92, 1577.75, 1758.15, 1581.3, 1755.0, 1579.0, 1752.3, 1582.2, 1750.5, 1581.2, 1747.0, 1576.3, 1748.6, 1576.3, 1747.9, 1571.97, 1749.62],
		],
		"walls": [
			[79.0, 81.58, 1577.32, 1759.88, 1577.41, 1759.99, 1577.53, 1759.9, 1577.43, 1759.78, 1577.32, 1759.88],
			[78.88, 81.46, 1578.22, 1760.95, 1578.31, 1761.07, 1578.43, 1760.97, 1578.33, 1760.86, 1578.22, 1760.95],
		],
	},
	"e9": {"origin": Vector2(1599, 1775), "tile": "1_1",
		"signs": [
			["TYRES  MOT", 1596.254, 84.347, 1784.12, -0.7557, 0.6549, 0.42, "#1f2022", 4.95],
			["TYRES  EXHAUSTS  MOT", 1612.526, 85.098, 1792.112, -0.9547, -0.2975, 0.5, "#1f2022", 8.57],
			["TYRES  MOT", 1613.327, 85.098, 1800.984, -0.7746, 0.6325, 0.5, "#1f2022", 6.76],
		],
		"rings": [
			[79.62, 88.42, 1589.3, 1763.8, 1583.9, 1768.36, 1586.7, 1771.57, 1596.5, 1763.4, 1594.7, 1761.3, 1590.3, 1765.0],
			[79.73, 88.3, 1586.3, 1771.9, 1589.0, 1775.2, 1594.8, 1770.3, 1594.0, 1769.3, 1598.4, 1765.6, 1596.5, 1763.4],
			[79.86, 88.76, 1589.0, 1775.2, 1591.8, 1778.4, 1601.3, 1770.4, 1599.5, 1768.2, 1595.7, 1771.4, 1594.8, 1770.3],
			[79.9, 88.2, 1591.8, 1778.4, 1594.5, 1781.7, 1599.5, 1777.5, 1600.3, 1776.8, 1599.5, 1775.9, 1603.3, 1772.7, 1601.3, 1770.4],
			[80.15, 86.35, 1599.5, 1777.5, 1594.5, 1781.7, 1598.4, 1786.2, 1602.2, 1783.0, 1601.2, 1781.8, 1602.3, 1780.8],
			[80.19, 85.68, 1617.8, 1761.1, 1606.2, 1772.1, 1603.1, 1783.6, 1614.6, 1786.7, 1611.16, 1797.74, 1616.07, 1803.76, 1627.8, 1766.7],
		],
	},
	"e10": {"origin": Vector2(1630, 1824), "tile": "1_1",
		"signs": [
			["OFFICES", 1628.094, 84.967, 1817.81, -0.9526, -0.3044, 0.3, "#f0f0ec", 6.41],
			["HAIR", 1629.966, 84.717, 1826.183, -0.8196, 0.573, 0.27, "#efece2", 9.17],
		],
		"rings": [
			[80.9, 89.99, 1637.7, 1816.7, 1629.5, 1814.0, 1627.6, 1819.9, 1627.03, 1821.72, 1628.98, 1824.52, 1634.6, 1826.3],
			[81.05, 89.39, 1628.98, 1824.52, 1634.6, 1826.3, 1633.15, 1830.47],
		],
	},
	"w1": {"origin": Vector2(1374, 1408), "tile": "1_1",
		"rings": [
			[69.37, 78.5, 1361.25, 1385.48, 1356.1, 1391.0, 1357.0, 1391.9, 1352.5, 1396.7, 1354.9, 1398.9, 1364.65, 1388.58],
			[69.41, 78.7, 1368.5, 1391.2, 1365.1, 1388.1, 1354.9, 1399.1, 1357.1, 1401.1, 1361.6, 1396.1, 1362.8, 1397.2],
			[69.43, 78.6, 1371.9, 1394.4, 1368.5, 1391.2, 1362.8, 1397.2, 1363.7, 1398.0, 1359.4, 1402.7, 1361.9, 1405.0],
			[69.46, 78.9, 1375.2, 1397.5, 1371.9, 1394.4, 1359.4, 1407.5, 1361.5, 1409.4, 1368.3, 1402.3, 1369.6, 1403.5],
			[69.51, 79.0, 1378.7, 1400.4, 1375.2, 1397.5, 1369.6, 1403.5, 1370.3, 1404.1, 1366.0, 1409.1, 1368.6, 1411.4],
			[69.53, 78.5, 1382.5, 1403.6, 1378.7, 1400.4, 1368.6, 1411.4, 1370.7, 1413.4, 1375.2, 1408.5, 1376.5, 1409.7],
			[69.55, 78.9, 1385.7, 1406.6, 1382.5, 1403.6, 1376.5, 1409.7, 1377.3, 1410.4, 1372.2, 1415.7, 1374.3, 1417.7],
			[69.61, 79.2, 1389.4, 1410.2, 1385.7, 1406.6, 1374.3, 1417.7, 1376.3, 1419.5, 1380.8, 1415.1, 1382.1, 1416.5],
			[69.7, 78.7, 1389.4, 1410.2, 1392.8, 1413.5, 1380.6, 1424.0, 1378.3, 1421.2, 1382.8, 1417.2, 1382.1, 1416.5],
			[69.76, 79.56, 1392.8, 1413.5, 1395.9, 1417.0, 1388.4, 1423.5, 1387.2, 1422.1, 1372.4, 1435.9, 1370.1, 1433.3],
			[69.81, 79.6, 1395.9, 1417.0, 1399.0, 1420.4, 1387.2, 1430.7, 1384.7, 1427.9, 1389.0, 1424.1, 1388.4, 1423.5],
		],
		"walls": [
			[68.77, 71.32, 1364.63, 1386.49, 1362.3, 1384.36, 1362.2, 1384.47, 1364.53, 1386.59, 1364.63, 1386.49],
			[68.81, 71.69, 1369.44, 1388.05, 1367.11, 1385.92, 1367.02, 1386.03, 1369.35, 1388.16, 1369.44, 1388.05],
			[68.83, 71.71, 1373.9, 1392.25, 1371.56, 1390.05, 1371.46, 1390.15, 1373.8, 1392.35, 1373.9, 1392.25],
			[68.86, 71.31, 1376.07, 1394.65, 1373.75, 1392.46, 1373.65, 1392.57, 1375.97, 1394.75, 1376.07, 1394.65],
			[68.91, 71.36, 1380.13, 1398.64, 1377.66, 1396.6, 1377.57, 1396.71, 1380.04, 1398.75, 1380.13, 1398.64],
			[68.93, 71.38, 1383.56, 1402.31, 1383.34, 1402.13, 1383.25, 1402.24, 1383.47, 1402.42, 1383.56, 1402.31],
			[68.93, 71.38, 1382.43, 1401.36, 1379.79, 1399.14, 1379.7, 1399.24, 1382.34, 1401.47, 1382.43, 1401.36],
			[68.95, 71.4, 1386.56, 1405.65, 1384.39, 1403.61, 1384.29, 1403.71, 1386.47, 1405.75, 1386.56, 1405.65],
			[69.01, 71.46, 1390.18, 1409.37, 1389.95, 1409.15, 1389.86, 1409.25, 1390.08, 1409.47, 1390.18, 1409.37],
			[69.01, 71.46, 1389.1, 1408.32, 1386.51, 1405.8, 1386.41, 1405.9, 1389.0, 1408.42, 1389.1, 1408.32],
			[69.1, 71.55, 1393.51, 1412.74, 1391.16, 1410.46, 1391.07, 1410.56, 1393.41, 1412.84, 1393.51, 1412.74],
			[69.16, 71.61, 1395.73, 1415.23, 1393.6, 1412.82, 1393.49, 1412.91, 1395.63, 1415.32, 1395.73, 1415.23],
			[69.21, 71.66, 1399.81, 1419.63, 1397.68, 1417.3, 1397.58, 1417.4, 1399.71, 1419.73, 1399.81, 1419.63],
		],
	},
	"w2": {"origin": Vector2(1402, 1436), "tile": "1_1",
		"rings": [
			[69.86, 79.4, 1399.0, 1420.4, 1402.0, 1423.8, 1394.5, 1430.3, 1392.8, 1428.4, 1388.4, 1432.3, 1387.1, 1430.8],
			[69.91, 79.1, 1402.0, 1423.8, 1405.0, 1427.4, 1393.9, 1436.5, 1391.7, 1433.8, 1395.1, 1431.0, 1394.5, 1430.3],
			[69.98, 79.4, 1405.0, 1427.4, 1407.8, 1430.8, 1400.2, 1437.1, 1399.2, 1435.9, 1395.9, 1438.6, 1394.1, 1436.4],
			[70.0, 79.0, 1407.8, 1430.8, 1410.7, 1434.4, 1399.8, 1443.1, 1397.4, 1440.0, 1400.5, 1437.6, 1400.2, 1437.1],
			[70.11, 80.31, 1410.7, 1434.4, 1413.7, 1438.1, 1406.0, 1444.4, 1404.3, 1442.3, 1402.8, 1443.5, 1401.5, 1441.9],
			[70.26, 80.26, 1413.7, 1438.1, 1416.6, 1441.7, 1408.9, 1448.0, 1403.9, 1452.1, 1401.5, 1449.2, 1406.5, 1445.0, 1406.0, 1444.4],
		],
		"walls": [
			[69.26, 71.71, 1401.94, 1421.97, 1399.89, 1419.64, 1399.78, 1419.74, 1401.84, 1422.06, 1401.94, 1421.97],
			[69.31, 71.76, 1406.0, 1426.54, 1403.94, 1424.06, 1403.83, 1424.15, 1405.9, 1426.63, 1406.0, 1426.54],
			[69.38, 71.93, 1408.1, 1428.76, 1406.19, 1426.44, 1406.08, 1426.53, 1407.99, 1428.85, 1408.1, 1428.76],
			[69.4, 71.85, 1412.06, 1433.28, 1410.07, 1430.8, 1409.96, 1430.89, 1411.96, 1433.36, 1412.06, 1433.28],
			[69.51, 72.39, 1414.36, 1435.7, 1412.28, 1433.14, 1412.18, 1433.23, 1414.25, 1435.79, 1414.36, 1435.7],
			[69.66, 72.11, 1418.37, 1440.25, 1416.25, 1437.61, 1416.14, 1437.7, 1418.26, 1440.34, 1418.37, 1440.25],
		],
	},
	"w3": {"origin": Vector2(1429, 1476), "tile": "1_1",
		"signs": [
			["UPHOLSTERY", 1424.653, 74.14, 1454.395, 0.8253, -0.5647, 0.27, "#efece2", 3.96],
		],
		"rings": [
			[70.42, 79.6, 1425.83, 1456.38, 1417.6, 1461.8, 1416.9, 1460.8, 1413.0, 1463.5, 1411.7, 1461.6, 1411.1, 1460.7, 1423.23, 1452.58],
			[70.53, 79.7, 1426.1, 1456.2, 1428.7, 1459.8, 1415.9, 1468.5, 1414.4, 1466.3, 1418.6, 1463.4, 1417.6, 1461.8],
			[70.65, 80.4, 1428.7, 1459.8, 1431.4, 1463.8, 1422.7, 1469.4, 1422.1, 1468.4, 1417.9, 1471.1, 1416.0, 1468.1],
			[70.74, 80.4, 1431.4, 1463.8, 1433.9, 1467.5, 1420.8, 1476.3, 1419.1, 1473.9, 1423.6, 1470.7, 1422.7, 1469.4],
			[70.79, 80.79, 1433.9, 1467.5, 1436.5, 1471.3, 1427.9, 1477.0, 1427.3, 1476.0, 1422.7, 1479.2, 1420.7, 1476.4],
			[70.82, 80.0, 1436.5, 1471.3, 1439.1, 1475.1, 1430.5, 1480.7, 1427.3, 1482.9, 1425.5, 1480.2, 1428.7, 1478.1, 1427.9, 1477.0],
			[70.98, 80.78, 1439.1, 1475.1, 1441.7, 1478.9, 1429.3, 1487.1, 1427.5, 1484.4, 1431.3, 1481.8, 1430.5, 1480.7],
			[71.07, 80.5, 1441.7, 1478.9, 1444.2, 1482.6, 1435.7, 1488.3, 1435.1, 1487.5, 1431.6, 1489.9, 1429.6, 1486.9],
			[71.16, 80.5, 1444.2, 1482.6, 1446.8, 1486.4, 1434.4, 1494.7, 1432.6, 1492.1, 1436.5, 1489.5, 1435.7, 1488.3],
			[71.24, 80.5, 1446.8, 1486.4, 1449.4, 1490.2, 1440.9, 1495.8, 1440.3, 1494.9, 1436.5, 1497.6, 1435.6, 1496.2, 1434.5, 1494.7],
		],
		"walls": [
			[69.93, 72.53, 1430.91, 1458.18, 1429.14, 1455.72, 1429.03, 1455.8, 1430.8, 1458.26, 1430.91, 1458.18],
			[70.05, 72.65, 1433.52, 1462.35, 1433.37, 1462.14, 1433.26, 1462.22, 1433.4, 1462.43, 1433.52, 1462.35],
			[70.05, 72.65, 1432.71, 1461.15, 1430.84, 1458.38, 1430.72, 1458.46, 1432.59, 1461.23, 1432.71, 1461.15],
			[70.14, 72.74, 1435.96, 1466.08, 1434.25, 1463.56, 1434.14, 1463.64, 1435.84, 1466.16, 1435.96, 1466.08],
			[70.19, 72.79, 1437.62, 1468.81, 1435.84, 1466.2, 1435.72, 1466.28, 1437.51, 1468.89, 1437.62, 1468.81],
			[70.22, 72.67, 1440.88, 1473.85, 1439.1, 1471.25, 1438.98, 1471.33, 1440.77, 1473.93, 1440.88, 1473.85],
			[70.38, 72.93, 1442.59, 1476.57, 1440.8, 1473.96, 1440.69, 1474.04, 1442.47, 1476.65, 1442.59, 1476.57],
			[70.47, 73.07, 1445.86, 1481.45, 1444.15, 1478.93, 1444.04, 1479.01, 1445.74, 1481.53, 1445.86, 1481.45],
			[70.56, 73.16, 1447.64, 1484.1, 1445.85, 1481.49, 1445.74, 1481.57, 1447.52, 1484.18, 1447.64, 1484.1],
			[70.64, 73.24, 1450.98, 1489.09, 1449.2, 1486.48, 1449.08, 1486.56, 1450.87, 1489.17, 1450.98, 1489.09],
		],
	},
	"w4": {"origin": Vector2(1457, 1516), "tile": "1_1",
		"signs": [
			["PHARMACY", 1469.02, 75.741, 1518.418, 0.8253, -0.5647, 0.27, "#2f7d4a", 3.96],
		],
		"rings": [
			[71.37, 80.6, 1449.4, 1490.2, 1452.0, 1494.0, 1439.4, 1502.2, 1437.7, 1499.6, 1441.7, 1497.0, 1440.9, 1495.8],
			[71.41, 81.0, 1452.0, 1494.0, 1454.6, 1497.8, 1446.1, 1503.4, 1445.1, 1502.0, 1441.4, 1504.6, 1439.7, 1502.2],
			[71.49, 80.9, 1454.6, 1497.8, 1457.2, 1501.5, 1445.0, 1509.8, 1443.1, 1507.0, 1446.8, 1504.4, 1446.1, 1503.4],
			[71.61, 81.2, 1457.2, 1501.5, 1459.8, 1505.3, 1451.3, 1511.0, 1450.4, 1509.7, 1446.4, 1512.3, 1444.7, 1509.8],
			[71.72, 81.5, 1459.8, 1505.3, 1462.4, 1509.1, 1449.8, 1517.5, 1448.0, 1514.7, 1452.0, 1512.0, 1451.3, 1511.0],
			[71.82, 81.6, 1462.4, 1509.1, 1465.0, 1512.9, 1456.4, 1518.5, 1455.8, 1517.6, 1451.8, 1520.2, 1449.9, 1517.4],
			[71.91, 81.4, 1465.0, 1512.9, 1467.6, 1516.6, 1455.3, 1524.8, 1453.6, 1522.4, 1457.4, 1519.9, 1456.4, 1518.5],
			[72.02, 81.1, 1467.6, 1516.6, 1470.2, 1520.4, 1461.6, 1526.1, 1460.8, 1524.9, 1457.0, 1527.6, 1455.2, 1524.9],
			[72.11, 81.6, 1470.2, 1520.4, 1472.8, 1524.2, 1458.5, 1533.6, 1456.9, 1531.2, 1462.6, 1527.5, 1461.6, 1526.1],
			[72.19, 81.7, 1472.8, 1524.2, 1475.3, 1528.0, 1466.8, 1533.6, 1466.1, 1532.6, 1460.7, 1536.5, 1458.8, 1533.7],
			[72.33, 81.6, 1475.3, 1528.0, 1477.9, 1531.8, 1463.7, 1541.3, 1462.0, 1538.8, 1467.7, 1535.0, 1466.8, 1533.6],
		],
		"walls": [
			[70.77, 73.37, 1452.73, 1491.78, 1450.94, 1489.17, 1450.83, 1489.25, 1452.61, 1491.85, 1452.73, 1491.78],
			[70.81, 73.41, 1456.05, 1496.78, 1454.26, 1494.18, 1454.15, 1494.26, 1455.93, 1496.86, 1456.05, 1496.78],
			[70.89, 73.49, 1457.78, 1499.37, 1456.0, 1496.84, 1455.89, 1496.92, 1457.66, 1499.45, 1457.78, 1499.37],
			[71.12, 73.72, 1462.95, 1507.0, 1461.16, 1504.39, 1461.04, 1504.47, 1462.83, 1507.08, 1462.95, 1507.0],
			[71.22, 73.82, 1466.43, 1511.89, 1464.65, 1509.29, 1464.53, 1509.37, 1466.32, 1511.97, 1466.43, 1511.89],
			[71.31, 73.86, 1468.37, 1514.34, 1466.59, 1511.8, 1466.48, 1511.88, 1468.26, 1514.42, 1468.37, 1514.34],
			[71.51, 73.96, 1473.89, 1523.43, 1472.1, 1520.82, 1471.99, 1520.9, 1473.77, 1523.51, 1473.89, 1523.43],
			[71.59, 74.04, 1475.52, 1526.16, 1473.81, 1523.56, 1473.69, 1523.64, 1475.41, 1526.24, 1475.52, 1526.16],
			[71.73, 74.18, 1479.44, 1530.72, 1477.66, 1528.11, 1477.54, 1528.19, 1479.33, 1530.8, 1479.44, 1530.72],
		],
	},
	"w5": {"origin": Vector2(1485, 1562), "tile": "1_1",
		"rings": [
			[72.43, 81.9, 1477.9, 1531.8, 1480.5, 1535.5, 1472.0, 1541.2, 1471.3, 1540.2, 1465.8, 1544.0, 1463.9, 1541.2],
			[72.66, 82.2, 1480.5, 1535.5, 1483.1, 1539.3, 1469.4, 1548.6, 1467.4, 1545.9, 1472.7, 1542.2, 1472.0, 1541.2],
			[72.81, 82.1, 1483.1, 1539.3, 1485.7, 1543.1, 1477.2, 1548.7, 1476.3, 1547.4, 1470.9, 1551.1, 1469.2, 1548.6],
			[72.96, 81.8, 1485.7, 1543.1, 1488.3, 1546.9, 1474.0, 1556.5, 1472.0, 1553.6, 1477.8, 1549.6, 1477.2, 1548.7],
			[73.12, 82.4, 1488.3, 1546.9, 1490.9, 1551.1, 1482.4, 1556.3, 1481.5, 1555.0, 1475.6, 1558.9, 1473.9, 1556.3],
			[73.32, 82.2, 1478.5, 1564.1, 1478.1, 1563.5, 1476.6, 1561.1, 1483.2, 1557.1, 1482.4, 1556.3, 1490.9, 1551.1, 1493.2, 1555.9],
			[73.53, 83.1, 1487.1, 1563.8, 1486.4, 1562.6, 1479.9, 1566.1, 1479.0, 1563.8, 1493.2, 1555.9, 1495.2, 1559.7],
			[73.69, 82.8, 1483.2, 1569.8, 1482.2, 1567.3, 1487.6, 1565.1, 1487.1, 1563.8, 1495.2, 1559.7, 1497.4, 1564.5],
			[73.88, 83.3, 1490.6, 1572.9, 1490.0, 1571.2, 1483.3, 1573.5, 1482.1, 1570.2, 1497.4, 1564.5, 1499.4, 1569.5],
			[74.01, 83.5, 1486.7, 1579.3, 1485.4, 1576.3, 1491.1, 1574.4, 1490.6, 1572.9, 1499.4, 1569.5, 1501.0, 1573.8],
			[74.16, 83.6, 1493.8, 1581.5, 1493.4, 1580.4, 1488.0, 1582.5, 1486.7, 1579.3, 1501.0, 1573.8, 1502.6, 1578.0],
			[74.26, 83.8, 1488.6, 1589.5, 1487.3, 1586.5, 1494.6, 1583.4, 1493.8, 1581.5, 1502.6, 1578.0, 1504.7, 1582.8],
			[74.43, 83.4, 1497.7, 1590.6, 1492.3, 1592.8, 1490.6, 1588.5, 1504.7, 1582.8, 1506.5, 1587.1],
		],
		"walls": [
			[71.83, 74.38, 1481.51, 1533.07, 1479.73, 1530.54, 1479.61, 1530.62, 1481.39, 1533.15, 1481.51, 1533.07],
			[72.06, 74.51, 1484.9, 1538.05, 1483.11, 1535.44, 1483.0, 1535.52, 1484.78, 1538.13, 1484.9, 1538.05],
			[72.21, 74.66, 1486.73, 1540.67, 1484.95, 1538.06, 1484.83, 1538.14, 1486.62, 1540.75, 1486.73, 1540.67],
			[72.36, 74.81, 1490.03, 1545.69, 1488.25, 1543.08, 1488.13, 1543.16, 1489.92, 1545.77, 1490.03, 1545.69],
			[72.52, 74.97, 1492.61, 1550.02, 1492.47, 1549.78, 1492.35, 1549.86, 1492.5, 1550.09, 1492.61, 1550.02],
			[72.52, 74.97, 1491.84, 1548.77, 1490.04, 1545.85, 1489.92, 1545.92, 1491.72, 1548.84, 1491.84, 1548.77],
			[72.72, 75.17, 1495.55, 1554.75, 1493.93, 1551.37, 1493.81, 1551.43, 1495.43, 1554.81, 1495.55, 1554.75],
			[72.72, 75.17, 1493.42, 1550.3, 1493.27, 1549.99, 1493.15, 1550.05, 1493.29, 1550.36, 1493.42, 1550.3],
			[72.93, 75.38, 1497.18, 1557.11, 1495.82, 1554.54, 1495.7, 1554.61, 1497.05, 1557.18, 1497.18, 1557.11],
			[73.09, 75.54, 1499.77, 1563.39, 1498.23, 1560.01, 1498.1, 1560.07, 1499.65, 1563.45, 1499.77, 1563.39],
			[73.09, 75.54, 1497.73, 1558.93, 1497.59, 1558.63, 1497.46, 1558.69, 1497.6, 1558.99, 1497.73, 1558.93],
			[73.28, 75.73, 1501.93, 1568.47, 1501.8, 1568.14, 1501.67, 1568.19, 1501.8, 1568.52, 1501.93, 1568.47],
			[73.28, 75.73, 1501.36, 1567.03, 1499.95, 1563.5, 1499.82, 1563.55, 1501.23, 1567.08, 1501.36, 1567.03],
			[73.41, 75.86, 1503.79, 1572.74, 1502.7, 1569.79, 1502.56, 1569.84, 1503.66, 1572.79, 1503.79, 1572.74],
			[73.56, 76.01, 1505.15, 1575.53, 1504.05, 1572.66, 1503.92, 1572.71, 1505.01, 1575.58, 1505.15, 1575.53],
			[73.66, 76.11, 1507.7, 1581.46, 1506.23, 1578.09, 1506.1, 1578.15, 1507.57, 1581.52, 1507.7, 1581.46],
			[73.66, 76.11, 1505.75, 1577.0, 1505.62, 1576.7, 1505.49, 1576.76, 1505.62, 1577.06, 1505.75, 1577.0],
			[73.83, 76.28, 1508.87, 1584.55, 1507.63, 1581.59, 1507.5, 1581.65, 1508.74, 1584.61, 1508.87, 1584.55],
			[72.76, 75.41, 1499.26, 1557.56, 1498.12, 1555.91],
			[72.79, 75.44, 1499.35, 1558.53, 1498.97, 1557.76],
			[72.86, 75.51, 1500.15, 1560.37, 1499.35, 1558.53],
			[72.95, 75.6, 1501.03, 1562.33, 1500.15, 1560.37],
			[73.04, 75.69, 1501.87, 1564.15, 1501.03, 1562.33],
			[73.1, 75.75, 1502.67, 1565.92, 1501.87, 1564.15],
			[73.14, 75.79, 1503.49, 1567.76, 1502.67, 1565.92],
			[73.16, 75.81, 1504.35, 1569.57, 1503.53, 1567.74],
			[73.22, 75.87, 1505.12, 1571.43, 1504.31, 1569.59],
			[73.32, 75.97, 1505.94, 1573.26, 1505.12, 1571.43],
			[73.4, 76.05, 1506.76, 1575.1, 1505.94, 1573.26],
			[73.47, 76.12, 1508.27, 1578.79, 1507.66, 1577.26],
			[73.5, 76.15, 1508.9, 1580.37, 1508.27, 1578.79],
		],
	},
	"w6": {"origin": Vector2(1512, 1637), "tile": "1_1",
		"signs": [
			["CONVENIENCE STORE", 1507.846, 78.428, 1592.264, 0.9439, -0.3304, 0.27, "#f4f4f0", 9.1],
			["SURGERY", 1515.71, 79.238, 1622.724, 0.9732, -0.23, 0.2, "#f0f0ec", 2.2],
		],
		"rings": [
			[74.75, 83.95, 1501.1, 1600.5, 1509.46, 1597.31, 1505.96, 1587.31, 1497.7, 1590.6],
			[75.45, 85.05, 1512.3, 1607.9, 1514.7, 1618.8, 1514.75, 1619.01, 1507.88, 1620.66, 1507.8, 1620.3, 1504.1, 1621.2, 1503.8, 1620.1, 1500.9, 1620.8, 1498.7, 1610.9],
			[75.61, 79.81, 1514.67, 1618.66, 1514.7, 1618.8, 1516.0, 1624.3, 1509.1, 1625.8, 1507.8, 1620.3, 1504.1, 1621.2, 1504.0, 1620.85],
			[75.68, 85.3, 1517.6, 1624.5, 1518.8, 1630.8, 1511.4, 1632.2, 1511.1, 1630.4, 1501.1, 1632.3, 1500.3, 1628.1],
			[75.9, 85.4, 1518.8, 1630.8, 1520.0, 1637.0, 1512.6, 1638.4, 1504.4, 1640.0, 1503.4, 1635.3, 1511.7, 1633.7, 1511.4, 1632.2],
			[76.17, 85.97, 1520.0, 1637.0, 1521.7, 1645.5, 1516.9, 1646.4, 1516.5, 1644.2, 1513.9, 1644.7, 1512.6, 1638.4],
			[76.39, 85.2, 1514.1, 1648.1, 1521.9, 1646.3, 1523.0, 1650.7, 1509.5, 1653.9, 1508.8, 1650.8, 1514.4, 1649.5],
			[76.53, 85.03, 1523.0, 1650.7, 1524.1, 1655.0, 1516.3, 1656.9, 1515.9, 1655.5, 1510.3, 1656.9, 1509.5, 1653.9],
			[76.69, 85.6, 1524.1, 1655.0, 1525.1, 1659.4, 1511.7, 1662.6, 1511.0, 1659.7, 1516.6, 1658.4, 1516.3, 1656.9],
			[77.3, 85.8, 1525.1, 1659.4, 1526.2, 1663.8, 1518.4, 1665.6, 1518.1, 1664.5, 1510.4, 1666.4, 1509.6, 1663.1, 1511.7, 1662.6],
		],
		"walls": [
			[74.85, 77.2, 1518.44, 1618.19, 1517.39, 1613.45, 1517.26, 1613.48, 1518.3, 1618.22, 1518.44, 1618.19],
			[74.85, 77.2, 1517.04, 1611.85, 1516.0, 1607.11, 1515.86, 1607.14, 1516.9, 1611.88, 1517.04, 1611.85],
			[75.08, 77.53, 1520.79, 1630.4, 1519.93, 1625.84, 1519.79, 1625.86, 1520.66, 1630.43, 1520.79, 1630.4],
			[75.08, 77.53, 1519.7, 1624.67, 1519.6, 1624.14, 1519.46, 1624.17, 1519.57, 1624.7, 1519.7, 1624.67],
			[75.3, 78.18, 1522.14, 1636.57, 1522.04, 1636.05, 1521.9, 1636.08, 1522.0, 1636.59, 1522.14, 1636.57],
			[75.3, 78.18, 1521.81, 1634.88, 1520.95, 1630.4, 1520.81, 1630.43, 1521.68, 1634.91, 1521.81, 1634.88],
			[75.57, 78.45, 1523.95, 1645.03, 1522.68, 1638.66, 1522.54, 1638.69, 1523.81, 1645.06, 1523.95, 1645.03],
			[75.57, 78.45, 1522.44, 1637.5, 1522.26, 1636.57, 1522.12, 1636.6, 1522.31, 1637.52, 1522.44, 1637.5],
			[75.79, 78.24, 1525.25, 1650.12, 1524.5, 1647.1, 1524.36, 1647.14, 1525.12, 1650.15, 1525.25, 1650.12],
			[75.93, 78.38, 1525.9, 1653.1, 1525.15, 1650.17, 1525.02, 1650.2, 1525.77, 1653.13, 1525.9, 1653.1],
			[76.09, 78.44, 1527.22, 1658.9, 1526.51, 1655.76, 1526.37, 1655.79, 1527.09, 1658.93, 1527.22, 1658.9],
			[76.7, 79.35, 1528.45, 1663.22, 1528.38, 1662.93, 1528.25, 1662.97, 1528.32, 1663.25, 1528.45, 1663.22],
			[76.7, 79.35, 1528.09, 1661.78, 1527.36, 1658.85, 1527.23, 1658.89, 1527.96, 1661.81, 1528.09, 1661.78],
		],
	},
	"w7": {"origin": Vector2(1529, 1692), "tile": "1_1",
		"signs": [
			["BARBER", 1532.59, 81.196, 1676.261, 0.9623, -0.272, 0.27, "#efece2", 4.11],
			["SOCIAL CLUB", 1541.323, 82.185, 1706.339, 0.9548, -0.2974, 0.24, "#f0f0ec", 2.3],
		],
		"rings": [
			[77.47, 85.7, 1531.8, 1674.0, 1533.1, 1678.6, 1519.7, 1682.4, 1518.7, 1679.2, 1521.0, 1678.6, 1520.6, 1677.2],
			[77.57, 85.87, 1533.1, 1678.6, 1534.4, 1683.2, 1527.1, 1685.2, 1526.7, 1683.7, 1520.4, 1685.4, 1519.7, 1682.4],
			[77.65, 86.0, 1534.4, 1683.2, 1535.7, 1687.8, 1528.5, 1689.8, 1522.3, 1691.6, 1521.7, 1689.3, 1527.8, 1687.5, 1527.1, 1685.2],
			[77.76, 86.6, 1535.7, 1687.8, 1537.0, 1692.3, 1529.7, 1694.4, 1529.2, 1692.6, 1523.0, 1694.2, 1522.3, 1691.6, 1528.5, 1689.8],
			[77.9, 86.6, 1537.0, 1692.3, 1538.5, 1696.8, 1525.2, 1700.7, 1524.3, 1697.7, 1530.2, 1696.0, 1529.7, 1694.4],
			[77.97, 87.2, 1538.5, 1696.8, 1539.8, 1701.6, 1532.4, 1703.5, 1531.9, 1701.6, 1526.0, 1703.2, 1525.2, 1700.7],
			[78.38, 84.98, 1540.5, 1704.0, 1517.4, 1711.2, 1521.2, 1723.4, 1544.3, 1716.2],
		],
	},
	"w8": {"origin": Vector2(1549, 1759), "tile": "1_1",
		"rings": [
			[79.78, 90.39, 1543.3, 1746.1, 1540.3, 1737.3, 1525.3, 1742.4, 1521.6, 1756.2, 1514.6, 1754.3, 1519.2, 1737.1, 1540.7, 1729.9, 1542.2, 1729.9, 1544.0, 1730.3, 1545.3, 1731.1, 1546.5, 1732.4, 1550.3, 1743.7, 1550.0, 1743.8, 1555.2, 1759.3, 1556.5, 1758.9, 1558.8, 1765.6, 1566.4, 1774.6, 1565.8, 1775.1, 1567.6, 1777.3, 1569.1, 1776.1, 1575.3, 1783.5, 1570.0, 1788.0, 1561.9, 1778.4, 1560.7, 1779.3, 1555.7, 1773.3, 1552.5, 1776.0, 1551.4, 1780.0, 1541.7, 1777.5, 1543.7, 1770.1, 1546.2, 1770.7, 1546.4, 1769.8, 1538.9, 1747.6],
		],
		"walls": [
			[80.2, 82.33, 1576.35, 1785.92, 1577.93, 1787.86],
			[80.23, 82.41, 1577.93, 1787.86, 1579.51, 1789.79],
			[80.35, 82.49, 1580.28, 1790.73, 1581.38, 1792.16],
			[80.39, 82.94, 1581.38, 1792.16, 1583.28, 1794.48],
			[80.44, 82.99, 1583.28, 1794.48, 1585.29, 1796.93],
			[80.49, 83.04, 1585.29, 1796.93, 1587.25, 1799.85],
			[80.54, 83.19, 1587.25, 1799.85, 1587.28, 1802.82],
			[80.69, 83.29, 1587.28, 1802.82, 1587.5, 1805.74],
			[80.79, 83.42, 1587.5, 1805.74, 1589.27, 1813.45],
			[78.08, 80.66, 1546.21, 1723.81, 1546.17, 1723.67, 1546.02, 1723.72, 1546.07, 1723.86, 1546.21, 1723.81],
			[77.91, 80.49, 1546.78, 1725.52, 1546.73, 1725.38, 1546.59, 1725.43, 1546.64, 1725.57, 1546.78, 1725.52],
			[78.37, 81.02, 1551.13, 1743.48, 1547.33, 1732.04],
			[78.41, 81.06, 1553.4, 1749.83, 1552.11, 1746.32],
			[78.61, 81.26, 1557.88, 1759.1, 1554.68, 1752.93],
			[78.9, 81.55, 1565.69, 1770.25, 1558.83, 1760.77],
			[79.03, 81.68, 1571.85, 1778.01, 1566.69, 1771.37],
		],
	},
	"foot": {"origin": Vector2(1500, 1560), "tile": "1_1",
	},
}
