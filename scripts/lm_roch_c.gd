class_name LmRochC
## Rochester High Street from George Lane to College Yard, rebuilt from the owner's street pictures 08 to 12
## (docs/ROCHESTER_REFS.md). The models are made by tools/blender/rc_east.py on the mapped outlines, in eight groups;
## each has a plain far version. Lettering is real text here, so the models carry no pictures. Pub names and the lane's
## name are the long-standing ones; every shop has an invented name or a trade word.
##
## SKIP, factories() and lamp_heads() are called from landmark_sets.gd and main.gd.

## First points of the mapped outlines these models replace. (-1851.9, -14.8) is shared by two of them, both here.
const SKIP: Array[Vector2] = [
	Vector2(-1852.0, -34.9),    # corner pub, George Lane
	Vector2(-1846.1, -28.6),    # antiques
	Vector2(-1883.4, -45.0),    # No. 36
	Vector2(-1866.9, -38.2),    # florist, one storey
	Vector2(-1885.6, -26.1),    # carved stone and brick front
	Vector2(-1862.5, -30.7),    # painted arches
	Vector2(-1854.3, -19.2),    # cream weatherboard
	Vector2(-1851.9, -14.8),    # white weatherboard, and the brown brick house beside it
	Vector2(-1841.6, -17.1),    # low cream restaurant, two outlines
	Vector2(-1839.7, -13.4),
	Vector2(-1837.5, 6.5),      # The Jolly Knight
	Vector2(-1848.3, 12.9),     # The King's Head
	Vector2(-1829.6, 1.5),      # cellar bar
	Vector2(-1824.8, 13.6),     # wine merchant
	Vector2(-1823.1, 16.4),     # fishmonger
	Vector2(-1814.8, 37.9),     # coffee house, corner of Northgate
	Vector2(-1826.0, 37.1),     # small gabled timber house
	Vector2(-1830.5, 56.3),     # low shop
	Vector2(-1814.3, 60.6),     # drapers, and the stone bank beside it
]

const NEAR_M := 170.0      # beyond this the far version stands in
const FAR_M := 1400.0

## Wall collision: [name, bottom, top, x, z, x, z, ...], the same outlines the generic buildings had. The gate has none, as
## before: people walk through it.
const RINGS := {
	"george": [
		["George Lane corner", 5.5, 21.0, -1852.0, -34.9, -1857.2, -44.1, -1834.3, -58.6, -1829.1, -49.7],
		["Antiques", 5.5, 21.0, -1846.1, -28.6, -1847.9, -27.5, -1852.0, -34.9, -1829.1, -49.7, -1824.5, -42.5],
		["Stone arch and two fronts", 5.5, 19.0, -1846.19, -28.54, -1844.27, -25.38, -1845.51, -24.63, -1841.13, -17.39, -1822.3, -29.3, -1824.5, -42.5]],
	"castle": [
		["No 36", 6.0, 21.0, -1883.4, -45.0, -1884.5, -46.2, -1874.3, -52.9, -1869.7, -43.7, -1868.9, -42.4, -1877.7, -37.3, -1878.5, -38.6, -1880.5, -42.2, -1881.5, -41.6],
		["Florist", 6.0, 11.5, -1866.9, -38.2, -1866.5, -38.7, -1868.9, -42.4, -1877.7, -37.3, -1879.6, -36.3, -1882.1, -34.8, -1879.2, -29.6, -1877.5, -30.5, -1870.5, -34.5, -1871.2, -35.6],
		["Carved front", 6.0, 20.0, -1885.6, -26.1, -1879.2, -29.6, -1877.5, -30.5, -1870.5, -34.5, -1871.2, -35.6, -1866.9, -38.2, -1862.5, -30.7, -1872.0, -24.6, -1871.3, -23.4, -1882.4, -17.0, -1885.1, -15.6, -1886.8, -19.2, -1883.1, -21.4],
		["Painted arches", 6.0, 20.0, -1862.5, -30.7, -1861.9, -31.0, -1858.0, -24.3, -1868.0, -18.0, -1872.9, -15.1, -1874.4, -16.9, -1880.3, -13.3, -1882.4, -17.0, -1871.3, -23.4, -1872.0, -24.6]],
	"boards": [
		["Cream weatherboard", 6.0, 17.5, -1854.3, -19.2, -1864.8, -12.2, -1865.9, -11.6, -1868.1, -15.6, -1856.5, -23.1, -1856.1, -23.4, -1854.0, -19.4],
		["White weatherboard", 6.0, 17.5, -1851.9, -14.8, -1862.8, -8.2, -1864.8, -12.2, -1854.3, -19.2, -1854.0, -19.4, -1853.6, -19.7, -1851.1, -15.3],
		["Boot repairs", 6.0, 18.5, -1851.9, -14.8, -1850.0, -11.3, -1849.8, -11.0, -1860.0, -3.5, -1862.8, -8.2]],
	"bistro": [
		["Grill room", 5.5, 13.5, -1841.6, -17.1, -1839.7, -13.4, -1839.2, -12.4, -1836.9, -8.7, -1817.4, -20.6, -1815.0, -22.2, -1817.2, -25.5, -1817.9, -26.6, -1820.2, -25.2, -1822.3, -29.3, -1827.0, -26.3, -1840.1, -18.1]],
	"pubs": [
		["The Jolly Knight", 5.8, 18.0, -1837.5, 6.5, -1840.9, 0.9, -1851.7, 7.3, -1849.9, 10.3, -1855.7, 13.7, -1857.2, 11.3, -1869.3, 18.4, -1865.7, 24.4, -1864.9, 24.0, -1860.5, 21.4, -1855.6, 18.5, -1853.6, 17.3, -1847.8, 13.9, -1848.3, 12.9],
		["The Kings Head", 5.8, 18.0, -1848.3, 12.9, -1837.5, 6.5, -1831.0, 19.6, -1848.6, 26.9, -1851.7, 20.6, -1853.6, 17.3, -1847.8, 13.9]],
	"row": [
		["Cellar bar", 5.0, 17.0, -1829.6, 1.5, -1831.1, 2.5, -1828.5, 7.1, -1821.8, 3.2, -1820.1, 2.2, -1818.8, 2.3, -1808.7, -3.1, -1811.0, -6.4, -1816.2, -3.7, -1817.4, -5.7],
		["Wine merchant", 5.0, 18.0, -1824.8, 13.6, -1828.5, 7.1, -1821.8, 3.2, -1818.1, 9.6],
		["Fishmonger", 5.0, 18.0, -1823.1, 16.4, -1824.8, 13.6, -1818.1, 9.6, -1804.9, 1.9, -1803.1, 5.4, -1801.9, 4.9, -1801.4, 6.0, -1820.9, 17.1],
		["Coffee house", 5.0, 18.0, -1814.8, 37.9, -1818.2, 31.0, -1799.0, 20.0, -1795.3, 26.6]],
	"gate": [
		["Tea house", 5.8, 16.0, -1826.0, 37.1, -1822.8, 42.5, -1834.8, 48.5, -1836.6, 44.2, -1833.0, 41.6],
		["Low shop", 5.8, 16.0, -1830.5, 56.3, -1818.7, 50.3, -1822.8, 42.5, -1834.8, 48.5, -1832.9, 51.8],
		["Drapers", 5.8, 18.0, -1814.3, 60.6, -1813.5, 60.1, -1815.3, 56.7, -1817.0, 53.5, -1818.7, 50.3, -1830.5, 56.3, -1833.3, 57.7, -1831.7, 60.6, -1831.3, 62.1, -1828.6, 60.9, -1827.7, 62.7, -1826.1, 66.1, -1824.0, 65.1]],
	# the bank is a group of its own, so that it can be left out when a newer model of the street draws it
	"bank": [
		["Stone bank", 5.0, 14.0, -1814.3, 60.6, -1810.6, 67.7, -1818.3, 71.7, -1819.12, 72.11, -1820.39, 70.25, -1825.41, 73.66, -1826.9, 71.2, -1829.7, 72.6, -1831.2, 70.8, -1823.1, 66.9, -1824.0, 65.1]],
}

## Photo-textured surfaces of the gate only: key -> [texture, repeats per metre, colour], as LmChatham.TEX. All the others are
## in scripts/roch_look.gd.
const TEX := {
	"rc_ashlar": ["large_sandstone_blocks_01", 0.75, "#8a7f69"], "rc_rubble": ["castle_wall_slates", 0.5, "#8a7b61"],
	"rc_flint": ["flint_gemini", 0.8, "#6e6556"],
}

## Street fronts (x, z, x, z) to be paved from the wall to the kerb: the ground builder paves up to the buildings it draws
## itself, and leaves bare earth in front of a landmark's. lm_roch_d.gd lays the slabs, with those of the other parts.
const APRONS := {
	"george": [[-1857.2, -44.1, -1852.0, -34.9], [-1852.0, -34.9, -1847.9, -27.5], [-1847.9, -27.5, -1841.6, -17.1], [-1834.3, -58.6, -1857.2, -44.1]],
	"castle": [[-1868.9, -42.4, -1874.3, -52.9], [-1866.5, -38.7, -1868.9, -42.4], [-1862.5, -30.7, -1866.9, -38.2], [-1858.0, -24.3, -1861.9, -31.0]],
	"boards": [[-1854.0, -19.4, -1856.1, -23.4], [-1851.1, -15.3, -1853.6, -19.7], [-1849.8, -11.0, -1851.9, -14.8]],
	"bistro": [[-1841.6, -17.1, -1836.9, -8.7]],
	"pubs": [[-1848.6, 26.9, -1831.0, 19.6]],      # the High Street kerb runs close under both fronts
	"row": [[-1831.1, 2.5, -1828.5, 7.1], [-1828.5, 7.1, -1824.8, 13.6], [-1824.8, 13.6, -1823.1, 16.4], [-1823.1, 16.4, -1820.9, 17.1], [-1820.9, 17.1, -1801.4, 6.0],
		[-1799.0, 20.0, -1818.2, 31.0], [-1818.2, 31.0, -1814.8, 37.9]],
	"gate": [[-1822.8, 42.5, -1826.0, 37.1], [-1818.7, 50.3, -1822.8, 42.5], [-1813.5, 60.1, -1818.7, 50.3]],
	"bank": [[-1810.6, 67.7, -1814.3, 60.6]],
}

static var _glaze: ShaderMaterial
static var _ready := false


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	if key in ["-2_-1", "-2_0"]:
		_materials()
	match key:
		"-2_-1": return tile_m2_m1()
		"-2_0": return tile_m2_0()
	return []


static func tile_m2_m1() -> Array:
	return [_group.bind("george"), _group.bind("castle"), _group.bind("boards"), _group.bind("bistro")]


static func tile_m2_0() -> Array:
	return [_group.bind("pubs"), _group.bind("row"), _group.bind("gate"), _group.bind("bank")]


## Lantern heads for DayNight's pooled night lights (the shape of tile_builder's `heads`): add them to the tile's own list.
static func lamp_heads(key: String) -> Array:
	var out: Array = []
	for id: String in {"-2_-1": ["george", "castle", "boards", "bistro"], "-2_0": ["pubs", "row", "gate", "bank"]}.get(key, []):
		for l: Array in DATA[id].lamps:
			out.append([Vector3(l[0], l[1], l[2]), Vector2(-l[4], l[3]), 0.2, 0.2])
	return out + LmRochD.lights(key)


static func _materials() -> void:
	if _ready:
		return
	_ready = true
	LmRochA._materials()      # the photos and the paint, glass, rooms and lamps (scripts/roch_look.gd)
	for id: String in TEX:
		Landmarks._mats[id] = Landmarks.pbr_like(TEX[id][0], TEX[id][1], Color(TEX[id][2]))
	var cl := StandardMaterial3D.new()                # shop window glass
	cl.albedo_color = Color(0.5, 0.58, 0.62, 0.16)
	cl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cl.roughness = 0.08
	cl.metallic_specular = 0.7
	Landmarks._mats["rc_clear"] = cl	# brown-red glazed wall tiles, 0.22 x 0.15 m, laid in brick bond along whichever way the wall runs
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nvarying vec3 wp;\nvarying vec3 wn;\nfloat h2(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.85); }\nvoid vertex() {\n\twp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;\n\twn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);\n}\nvoid fragment() {\n\tvec2 t = normalize(vec2(-wn.z, wn.x) + vec2(0.0001));\n\tvec2 q = vec2(dot(wp.xz, t) / 0.22, wp.y / 0.15);\n\tq.x += 0.5 * mod(floor(q.y), 2.0);\n\tvec2 f = fract(q);\n\tvec2 w = fwidth(q) + vec2(0.0001);\n\tvec2 e = smoothstep(vec2(0.025), vec2(0.025) + w * 1.5, min(f, 1.0 - f));\n\tfloat g = mix(0.75, min(e.x, e.y), clamp(1.5 - max(w.x, w.y) * 3.0, 0.0, 1.0));\n\tfloat r = h2(floor(q));\n\tvec3 c = mix(vec3(0.045, 0.012, 0.01), vec3(0.15, 0.038, 0.022), r);\n\tALBEDO = mix(vec3(0.016, 0.011, 0.01), c, g);\n\tROUGHNESS = mix(0.7, 0.1 + 0.12 * r, g);\n\tSPECULAR = 0.6;\n}\n"
	_glaze = ShaderMaterial.new()
	_glaze.shader = sh


static func _group(id: String) -> Node3D:
	_materials()
	var d: Dictionary = DATA[id]
	var root := Node3D.new()
	root.name = "RochC_" + id
	var o: Vector2 = d.origin
	var box := AABB()
	var parts: Array[MeshInstance3D] = []
	for far in [false, true]:
		var n := LmRochA.blender("rc_%s%s.glb" % [id, "_far" if far else ""], "far" if far else "near", o.x, 0.0, o.y, [], 0.0)
		root.add_child(n)
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var src := mi.mesh.surface_get_material(s)
				if src != null and src.resource_name == "rc_glaze":
					mi.set_surface_override_material(s, _glaze)
			mi.visibility_range_begin = NEAR_M if far else 0.0
			mi.visibility_range_end = FAR_M if far else NEAR_M
			mi.visibility_range_begin_margin = 0.0
			mi.visibility_range_end_margin = 0.0
			box = mi.mesh.get_aabb() if parts.is_empty() else box.merge(mi.mesh.get_aabb())
			parts.append(mi)
	# near and far are switched by the distance to the middle of the same box, else neither is drawn for a few centimetres
	for mi in parts:
		mi.custom_aabb = box.grow(0.5)
	for s: Array in d.signs:
		root.add_child(_lettering(s))
	var faces := PackedVector3Array()
	for r: Array in RINGS[id]:
		var n := (r.size() - 3) / 2
		for i in n:
			var a := Vector2(r[3 + i * 2], r[4 + i * 2])
			var j := (i + 1) % n
			var b := Vector2(r[3 + j * 2], r[4 + j * 2])
			var a0 := Vector3(a.x, r[1], a.y)
			var b0 := Vector3(b.x, r[1], b.y)
			var a1 := Vector3(a.x, r[2], a.y)
			var b1 := Vector3(b.x, r[2], b.y)
			faces.append_array([a0, b0, b1, a0, b1, a1])
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	body.add_child(cs)
	root.add_child(body)
	return root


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
	l.visibility_range_end = 85.0       # the largest letters are about two pixels high there
	l.transform = Transform3D(Basis.looking_at(-Vector3(s[4], 0.0, s[5]), Vector3.UP), Vector3(s[1], s[2], s[3]))
	return l


# Written by tools/blender/rc_east.py (rc_east.json): group origins, lettering and lanterns ([x, y, z, facing x, facing z]).
const DATA := {
	"george": {"origin": Vector2(-1845.0, -35.0), "signs": [
		["THE LANTERN VAULTS", -1854.718, 11.16, -39.434, -0.8706, 0.4921, 0.34, "#d9b45c", 9.09],
		["LANTERN VAULTS", -1855.245, 12.89, -38.365, -0.4921, -0.8706, 0.15, "#d8b45a", 0.86],
		["LANTERN VAULTS", -1855.201, 12.89, -38.286, 0.4921, 0.8706, 0.15, "#d8b45a", 0.86],
		["THE LANTERN VAULTS", -1855.329, 11.06, -45.444, -0.535, -0.8449, 0.3, "#d9b45c", 3.96],
		["GEORGE LANE", -1855.078, 12.93, -45.515, -0.535, -0.8449, 0.17, "#f0eee6", 1.4],
		["ANTIQUES & CURIOS", -1850.068, 10.82, -31.135, -0.8747, 0.4846, 0.3, "#e6cf86", 7.28],
		["BOOKBINDER", -1844.67, 10.62, -22.968, -0.8553, 0.5181, 0.26, "#e2dccb", 3.18],
		["TEA ROOMS", -1842.478, 10.57, -19.35, -0.8553, 0.5181, 0.28, "#3c4a3a", 4.09],
	], "lamps": [[-1853.58, 12.4, -36.27, -0.871, 0.492], [-1846.02, 12.2, -23.91, -0.855, 0.518]]},
	"castle": {"origin": Vector2(-1870.0, -35.0), "signs": [
		["36", -1869.351, 11.21, -43.911, 0.8893, -0.4573, 0.34, "#c9b27a", 1.0],
		["SWEETS & ICES", -1872.189, 11.545, -49.09, 0.8893, -0.4573, 0.34, "#b0468a", 7.49],
		["SWEETS", -1869.935, 11.38, -46.315, 0.4573, 0.8893, 0.16, "#b0468a", 0.69],
		["SWEETS", -1869.976, 11.38, -46.395, -0.4573, -0.8893, 0.16, "#b0468a", 0.69],
		["FLORIST", -1867.587, 10.92, -40.623, 0.839, -0.5442, 0.4, "#e9e4da", 3.79],
		["GALLERY", -1859.178, 10.1, -26.443, 0.8642, -0.5031, 0.09, "#3a3a3a", 0.36],
	], "lamps": [[-1866.21, 11.65, -38.2, 0.863, -0.506]]},
	"boards": {"origin": Vector2(-1855.0, -15.0), "signs": [
		["CIDER HOUSE", -1854.474, 10.98, -21.702, 0.8854, -0.4648, 0.27, "#e9e2cc", 3.16],
		["GIFTS & CARDS", -1851.924, 10.69, -17.742, 0.8695, -0.494, 0.25, "#efece2", 3.8],
		["BOOT REPAIRS", -1850.732, 10.32, -12.965, 0.8752, -0.4837, 0.24, "#e2cf9a", 3.73],
	], "lamps": [[-1850.19, 12.15, -13.26, 0.875, -0.484]]},
	"bistro": {"origin": Vector2(-1838.0, -14.0), "signs": [
		["GRILL ROOM", -1839.899, 10.16, -13.783, -0.8727, 0.4883, 0.3, "#8c3a2a", 6.41],
	], "lamps": [[-1838.45, 10.3, -10.55, -0.873, 0.488], [-1837.46, 9.85, -8.79, -0.873, 0.488]]},
	"pubs": {"origin": Vector2(-1842.0, 12.0), "signs": [
		["THE JOLLY KNIGHT", -1839.085, 10.32, 3.63, 0.8548, -0.519, 0.32, "#cfa94c", 5.63],
		["JOLLY KNIGHT", -1839.776, 12.49, 0.738, 0.519, 0.8548, 0.15, "#d8b45a", 0.82],
		["JOLLY KNIGHT", -1839.823, 12.49, 0.661, -0.519, -0.8548, 0.15, "#d8b45a", 0.82],
		["FAMILY HOTEL", -1832.039, 10.31, 17.101, 0.8958, -0.4445, 0.36, "#e0b654", 3.4],
		["KING'S HEAD", -1833.438, 10.31, 13.888, 0.8958, -0.4445, 0.36, "#e0b654", 1.35],
		["COMMERCIAL HOTEL", -1835.639, 10.31, 9.845, 0.8958, -0.4445, 0.36, "#e0b654", 5.6],
		["KING'S HEAD HOTEL", -1834.205, 14.02, 13.028, 0.8958, -0.4445, 0.62, "#a78f52", 11.7],
		["KING'S HEAD", -1831.198, 11.98, 16.4, 0.4445, 0.8958, 0.22, "#d9b45c", 0.99],
		["KING'S HEAD", -1831.238, 11.98, 16.319, -0.4445, -0.8958, 0.22, "#d9b45c", 0.99],
		["KING'S HEAD HOTEL", -1833.61, 10.41, 20.877, 0.3831, 0.9237, 0.36, "#e0b654", 5],
	], "lamps": [[-1836.56, 11.65, 6.59, 0.896, -0.444]]},
	"row": {"origin": Vector2(-1820.0, 15.0), "signs": [
		["TAPAS", -1828.751, 9.3, 6.778, -0.8706, 0.4921, 0.11, "#d8d4c8", 0.45],
		["CELLAR BAR", -1829.961, 10.13, 4.556, -0.8706, 0.4921, 0.23, "#e6e2d6", 3],
		["WINE MERCHANT", -1826.785, 10.04, 10.427, -0.8691, 0.4947, 0.33, "#dccf9c", 3],
		["WINES", -1828.383, 12.98, 9.822, -0.4947, -0.8691, 0.17, "#d8c48a", 0.65],
		["WINES", -1828.339, 12.98, 9.9, 0.4947, 0.8691, 0.17, "#d8c48a", 0.65],
		["FISHMONGER", -1824.065, 9.92, 15.07, -0.8548, 0.519, 0.26, "#d8c890", 2.82],
		["FRESH FISH DAILY", -1817.661, 9.92, 15.412, 0.4947, 0.8691, 0.26, "#d8c890", 6.28],
		["COFFEE HOUSE", -1816.621, 9.97, 34.51, -0.897, 0.442, 0.34, "#e4d2a0", 6.62],
		["COFFEE", -1816.792, 9.97, 30.038, -0.4971, -0.8677, 0.3, "#e4d2a0", 2.92],
	], "lamps": [[-1825.24, 11.45, 14.33, -0.855, 0.519], [-1817.22, 11.45, 34.8, -0.897, 0.442]]},
	"gate": {"origin": Vector2(-1828.0, 42.0), "signs": [
		["TEA HOUSE", -1824.531, 11.405, 36.843, 0.5098, 0.8603, 0.2, "#4a5a48", 0.82],
		["TEA HOUSE", -1824.577, 11.405, 36.765, -0.5098, -0.8603, 0.2, "#4a5a48", 0.82],
		["HOMEWARES", -1820.631, 10.01, 46.337, 0.8852, -0.4653, 0.32, "#5a6a78", 7.58],
		["DRAPERS", -1814.681, 9.92, 57.587, 0.8833, -0.4687, 0.3, "#dccb94", 4.77],
		["HABERDASHERY", -1817.281, 9.92, 52.687, 0.8833, -0.4687, 0.3, "#ead9a8", 4.77],
	], "lamps": [[-1828.96, 10.4, 31.03, 0.841, -0.541], [-1817.63, 11.6, 50.61, 0.883, -0.469]]},
	"bank": {"origin": Vector2(-1818.0, 67.0), "signs": [
		["MENSWEAR", -1811.069, 10.74, 66.422, 0.8868, -0.4621, 0.24, "#e6e4dc", 1.4],
		["MENSWEAR", -1813.521, 10.74, 61.716, 0.8868, -0.4621, 0.24, "#e6e4dc", 1.4],
	], "lamps": []},
}
