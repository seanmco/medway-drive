class_name LmRochB
## The middle of Rochester High Street (tile "-2_-1"), from the Esplanade end to George Lane: 17 mapped buildings
## redrawn in Blender on their own outlines (tools/blender/lm_roch_b.py, docs/ROCHESTER_REFS.md notes 04 to 07).
## Five models, each with a plain far version, all built in the game's own coordinates and placed at ORIGIN.
##
## SKIP and factories() are called from landmark_sets.gd.

## First point of each mapped outline these models replace.
const SKIP: Array[Vector2] = [
	Vector2(-1933.1, -136.1),   # B7
	Vector2(-1924.4, -126.3),   # B6
	Vector2(-1936.4, -115.8),   # B5
	Vector2(-1921.0, -122.4),   # B40 white gabled house
	Vector2(-1915.8, -120.4),   # B39 timbered gable
	Vector2(-1913.6, -116.8),   # B38 timbered gable
	Vector2(-1911.3, -113.2),   # B36 Royal Victoria and Bull Hotel
	Vector2(-1898.1, -93.0),    # B35
	Vector2(-1894.4, -87.6),    # B34
	Vector2(-1890.5, -81.8),    # B33
	Vector2(-1898.4, -69.3),    # B32
	Vector2(-1885.6, -73.7),    # B31
	Vector2(-1883.3, -69.3),    # B30
	Vector2(-1888.1, -50.5),    # B29 leaning timber house
	Vector2(-1885.3, -52.4),    # B28 white weatherboard house
	Vector2(-1900.9, -117.8),   # B11 stone front
	Vector2(-1868.0, -88.8),    # B42 yellow bookshop
	Vector2(-1879.1, -76.8),    # B12 columned front
	Vector2(-1872.3, -70.3),    # B13 pediment front
]

const ORIGIN := Vector3(-1895.0, 0.0, -90.0)
const NEAR := 170.0          # the detailed models are drawn this far, the plain ones beyond it
const FAR := 1800.0

## Model, node name, then for each building its wall collision: bottom, top and outline.
const MODELS := [
	["rb_gables", "High Street West End", [
		[6.2, 16.0, [-1936.4, -115.8, -1932.6, -111.8, -1921.0, -122.4, -1924.4, -126.3]],
		[6.0, 16.0, [-1924.4, -126.3, -1928.6, -131.0, -1940.8, -120.5, -1936.4, -115.8]],
		[6.0, 16.0, [-1933.1, -136.1, -1943.13, -126.24, -1944.22, -124.19, -1940.8, -120.5, -1928.6, -131.0]],
		[6.4, 14.0, [-1921.0, -122.4, -1918.4, -124.3, -1915.8, -120.4, -1925.6, -112.3, -1927.6, -114.6, -1930.9, -111.9, -1928.9, -109.5, -1932.1, -106.8, -1934.7, -110.2, -1932.6, -111.8]],
		[6.6, 14.0, [-1915.8, -120.4, -1913.6, -116.8, -1925.7, -106.9, -1926.0, -107.4, -1930.4, -104.4, -1932.1, -106.8, -1928.9, -109.5, -1925.6, -112.3]],
		[6.6, 14.0, [-1913.6, -116.8, -1911.3, -113.2, -1922.9, -104.4, -1926.5, -101.8, -1928.6, -104.1, -1925.7, -106.9]],
	]],
	# left open in the outlines: the hotel's carriage passage (the mapped yard road, 5.5 m wide, right through; the third
	# outline is the front range over it), the wine bar's lobby and the space behind the restaurant's column. The first
	# row's far corner and the last building's back corner keep off the Esplanade and the end of Parrs Head Mews.
	["rb_bull", "Royal Victoria and Bull Hotel", [
		[6.8, 18.5, [-1898.1, -93.0, -1922.3, -69.8, -1927.5, -75.9, -1916.2, -87.8, -1916.47, -88.06, -1909.98, -92.90, -1901.96, -98.90]],
		[6.8, 18.5, [-1911.3, -113.2, -1904.97, -103.51, -1912.99, -97.51, -1920.44, -91.94, -1920.8, -92.3, -1926.8, -89.2, -1933.8, -82.2, -1938.4, -87.3, -1920.8, -101.4, -1922.9, -104.4]],
		[12.5, 18.5, [-1904.97, -103.51, -1901.96, -98.90, -1909.98, -92.90, -1912.99, -97.51]],
	]],
	["rb_castle", "High Street Castle Side", [
		[6.8, 19.0, [-1898.1, -93.0, -1897.9, -92.71, -1899.06, -91.92, -1895.75, -87.1, -1894.6, -87.89, -1894.4, -87.6, -1905.2, -78.4, -1906.2, -77.3, -1907.1, -78.1, -1918.9, -66.3, -1922.3, -69.8]],
		[6.8, 20.0, [-1894.4, -87.6, -1890.5, -81.8, -1901.3, -72.3, -1902.6, -74.0, -1905.2, -78.4]],
		[6.8, 19.0, [-1890.5, -81.8, -1888.1, -77.7, -1898.4, -69.3, -1901.3, -72.3]],
		[6.8, 19.0, [-1898.4, -69.3, -1888.1, -77.7, -1885.6, -73.7, -1895.7, -66.2, -1904.7, -58.5, -1907.2, -61.5]],
		[6.8, 16.0, [-1885.6, -73.7, -1883.7, -70.3, -1883.3, -69.3, -1890.4, -64.3, -1893.1, -62.5, -1902.0, -55.0, -1904.7, -58.5, -1895.7, -66.2]],
		[6.8, 16.0, [-1883.3, -69.3, -1881.0, -65.5, -1890.8, -58.6, -1891.5, -59.8, -1893.1, -62.5, -1890.4, -64.3]],
		[6.8, 14.0, [-1888.1, -50.5, -1889.3, -52.0, -1887.3, -53.4, -1890.8, -58.6, -1881.0, -65.5, -1876.9, -58.3, -1885.3, -52.4]],
		[6.8, 17.0, [-1885.3, -52.4, -1884.6, -51.1, -1887.6, -49.0, -1885.4, -45.6, -1884.5, -46.2, -1874.3, -52.9, -1876.9, -58.3]],
	]],
	["rb_stone", "High Street Stone Front", [
		[5.4, 16.0, [-1900.9, -117.8, -1896.3, -110.1, -1880.6, -118.8, -1885.2, -127.2, -1888.5, -125.4]],
	]],
	["rb_guild", "High Street Guildhall Side", [
		[5.0, 16.0, [-1868.0, -88.8, -1838.7, -102.3, -1831.7, -99.7, -1864.4, -84.0, -1879.1, -76.8, -1882.1, -81.9]],
		[6.0, 16.0, [-1879.1, -76.8, -1878.77, -76.3, -1877.69, -77.02, -1873.45, -70.62, -1874.53, -69.9, -1874.2, -69.4, -1872.3, -70.3, -1854.2, -80.0, -1856.1, -83.6, -1862.0, -80.0, -1864.4, -84.0]],
		[5.6, 16.0, [-1872.3, -70.3, -1863.3, -55.7, -1859.6, -49.6, -1840.7, -61.3, -1841.9, -64.3, -1839.4, -65.75, -1849.5, -71.9, -1854.2, -80.0]],
	]],
]

## Photo surfaces: texture, repeats per metre and brightness. The models' vertex colours hold each part's own colour
## (tools/blender/rb_common.py SURF has the same brightness figures).
const PHOTO := {
	"rb_brick": ["Bricks097", 0.8, 1.3],
	"rb_stock": ["stock_brick_gemini", 0.8, 1.2],
	"rb_plaster": ["Plaster001", 0.5, 1.25],
	"rb_stone": ["Plaster001", 0.3, 1.25],
	"rb_tile": ["clay_roof_tiles_02", 0.5, 1.3],
	"rb_slate": ["slate_gemini", 0.45, 1.3],
	"rb_board": ["weatherboard_gemini", 0.5, 1.15],
}

## Free-standing columns that are solid: model -> [middle, size, turn]. Square to the front, so that no corner is on the path.
const POSTS := {"rb_guild": [[Vector3(-1877.42, 9.6, -74.92), Vector3(0.44, 3.6, 0.44), -0.986]]}

## Window glass. UV.x: whole part = the window's number, rest = place across it; UV.y runs down from the top.
## By day a dark room with a sky reflection and some net curtains; at night under half the upper windows are lit, and
## the shop windows glow over their displays.
const GLASS := "shader_type spatial;
global uniform float night;
uniform bool shop = false;
float h(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float id = floor(UV.x);
	vec2 g = vec2((fract(UV.x) - 0.02) / 0.96, 1.0 - UV.y);
	float r = h(id + 0.5);
	float r2 = h(id + 7.5);
	if (shop) {
		// two shelves of goods: a dark item of its own height and width in each place
		vec2 q = vec2(g.x * 11.0, g.y * 5.0);
		vec2 c = floor(q);
		vec2 f = fract(q);
		float lower = 1.0 - step(0.6, g.y);
		float item = step(f.y, 0.25 + 0.6 * h2(c + id)) * step(abs(f.x - 0.5), 0.2 + 0.25 * h2(c + id + 3.1)) * lower;
		float goods = lower * (1.0 - item);
		float shelf = step(0.94, f.y) * lower;
		vec3 inside = mix(vec3(0.020, 0.017, 0.014), vec3(0.17, 0.11, 0.06), item * 0.35 + shelf * 0.2);
		vec3 sky = mix(vec3(0.03, 0.04, 0.045), vec3(0.17, 0.21, 0.25), smoothstep(0.35, 1.0, g.y + 0.12 * r));
		ALBEDO = mix(inside, sky, 0.35 + 0.35 * g.y);
		float on = step(0.3, r2);
		EMISSION = (vec3(1.0, 0.60, 0.29) * (0.10 + 0.13 * goods - 0.05 * shelf + 0.16 * smoothstep(0.55, 1.0, g.y)) + inside) * night * mix(0.12, 1.0, on);
	} else {
		vec3 glass = mix(vec3(0.03, 0.036, 0.044), vec3(0.15, 0.18, 0.21), r * 0.6 + 0.4 * g.y);
		float net = step(0.55, r2) * smoothstep(0.2, 0.42, abs(g.x - 0.5));
		glass = mix(glass, vec3(0.40, 0.37, 0.31), net * 0.75);
		float blind = step(0.8, r) * step(0.62, g.y);
		glass = mix(glass, vec3(0.46, 0.43, 0.36), blind * 0.8);
		ALBEDO = glass;
		float on = step(0.58, h(id * 1.7 + 3.0));
		vec3 room = mix(vec3(1.0, 0.42, 0.13), vec3(1.0, 0.58, 0.27), step(0.45, r2));
		EMISSION = room * mix(0.28, 0.62, r) * (0.55 + 0.45 * g.y) * (1.0 - 0.6 * net) * on * night;
	}
	ROUGHNESS = 0.08;
	METALLIC = 0.1;
	SPECULAR = 0.7;
}
"

static var _mats := {}


## Nodes for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	var out: Array = []
	if key == "-2_-1":
		var kept := {}           # the far models' file, held until the last of these has been made
		for m: Array in MODELS:
			out.append(func(): return tile_m2_m1(m, kept))
	return out


## One of the five models of tile -2_-1, with its far version and its walls.
static func tile_m2_m1(entry: Array, kept := {}) -> Node3D:
	var root := Node3D.new()
	root.name = entry[1]
	var box := AABB()
	for far: bool in [false, true]:
		var file := "rb_far" if far else String(entry[0])
		var ps: PackedScene = kept.get(file)
		if ps == null:
			ps = load("res://assets/models/%s.glb" % file)
		if ps == null:
			continue
		if far:
			kept[file] = ps
		var inst := ps.instantiate()
		for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			if far and not String(mi.name).begins_with(String(entry[0])):
				continue
			var node := MeshInstance3D.new()
			node.name = "Far" if far else "Near"
			node.mesh = mi.mesh
			node.position = ORIGIN
			node.cast_shadow = mi.cast_shadow
			var cost := 0.0
			for s in mi.mesh.get_surface_count():
				var src := mi.mesh.surface_get_material(s)
				node.set_surface_override_material(s, _mat(src.resource_name if src else "rb_paint"))
				cost += Landmarks.PACE_SURFACE_US + Landmarks.PACE_VERTEX_US * (mi.mesh as ArrayMesh).surface_get_array_len(s)
			Landmarks.pace(cost)
			# both are switched by the distance to the middle of the same box
			if not far:
				box = mi.mesh.get_aabb().grow(0.5)
				node.visibility_range_end = NEAR
			else:
				node.visibility_range_begin = NEAR
				node.visibility_range_end = FAR
			node.custom_aabb = box
			root.add_child(node)
		inst.free()
	var faces := PackedVector3Array()
	for w: Array in entry[2]:
		var ring: Array = w[2]
		var n := ring.size() / 2
		for i in n:
			var j := (i + 1) % n
			var a0 := Vector3(ring[i * 2], w[0], ring[i * 2 + 1])
			var b0 := Vector3(ring[j * 2], w[0], ring[j * 2 + 1])
			var a1 := Vector3(a0.x, w[1], a0.z)
			var b1 := Vector3(b0.x, w[1], b0.z)
			faces.append_array([a0, b0, b1, a0, b1, a1])
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	body.add_child(cs)
	for p: Array in POSTS.get(entry[0], []):
		var post := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = p[1]
		post.shape = bx
		post.transform = Transform3D(Basis(Vector3.UP, p[2]), p[0])
		body.add_child(post)
	root.add_child(body)
	return root


static func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var out: Material
	if key == "rb_glass" or key == "rb_shop":
		if not _mats.has("glass_shader"):
			_mats["glass_shader"] = Shader.new()
			(_mats["glass_shader"] as Shader).code = GLASS
		var g := ShaderMaterial.new()
		g.shader = _mats["glass_shader"]
		g.set_shader_parameter("shop", key == "rb_shop")
		out = g
	else:
		var m: StandardMaterial3D
		if PHOTO.has(key):
			var p: Array = PHOTO[key]
			# the brightness goes in afterwards: Landmarks.pbr() keeps its materials by a colour that stops at 1
			m = Landmarks.pbr(p[0], p[1], Color.WHITE).duplicate()
			m.albedo_color = Color(p[2], p[2], p[2])
			if p[0] in LmRochA.SOFT:
				LmRochA.soft_brick(m, p[0])
		else:
			m = StandardMaterial3D.new()
			m.roughness = 0.6
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		out = m
	out.resource_name = key
	_mats[key] = out
	return out