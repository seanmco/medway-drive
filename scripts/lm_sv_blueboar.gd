class_name LmSvBlueBoar
## Blue Boar Lane Car Park, Rochester, with the length of the medieval city wall that stands behind it and the Casino Rooms
## across the lane, after Street View (looked at only; Nov 2022, Oct 2024 and Oct 2026).
##
## Everything is set out in the car park's own frame: s metres across the aisles (towards Corporation Street) and t metres
## along them (towards the bridge), from ORIGIN: see st(). apply() runs on the tile's worker thread straight after
## LmRochD.apply(): it lays the tarmac over whatever the tile has there, adds the parked cars, the trees and the lamps to
## the tile's own lists and keeps the finished pieces for factories(). Surfaces go into the tile's ground collision, so
## cars and people stand on them. All of it has one material (shaders/blueboar.gdshader).
##
## Joins: LandmarkSets.skipped() += SKIP, LandmarkSets.factories() += factories(key), main.gd _job() calls apply().

const Layers = preload("res://scripts/layers.gd")
const KEY := "-2_0"
const SKIP: Array[Vector2] = [Vector2(-1600.5, 251.3)]        # the Casino Rooms: the generic block had two storeys
const ORIGIN := Vector2(-1665.3, 192.1)
const S := Vector2(0.799, 0.602)
const T := Vector2(0.602, -0.799)
const BAY := 2.45
const KERB := 0.09                 # islands stand this far over the tarmac

# materials (shader kinds)
const TAR := 1
const LINE := 2
const PAVE := 3
const METAL := 4
const CURB := 5
const RAG := 6
const GRASS := 7
const SLATE := 8
const BRICK := 9
const STONE := 10
const SIGN := 11

## The tarmac's outline, s and t.
const FLOOR := [-8.2, -32.0, -5.6, -39.8, 11.3, -40.0, 23.4, -40.0, 23.4, -36.8, 33.0, -36.9, 33.4, -38.2, 36.6, -41.5, 40.0, -39.0, 40.8, -36.0, 40.6, -31.2,
	35.4, -30.6, 35.4, -26.4, 39.4, -26.4, 39.4, -15.8, 46.2, -15.8, 48.0, -12.6, 50.2, -6.3, 49.6, -4.6, 43.7, -4.6, 43.7, 12.7,
	39.4, 13.7, 34.0, 14.4, 34.0, 19.4, 20.9, 19.4, 20.8, 26.4, 7.0, 33.7, 2.5, 37.4, -9.5, 43.5, -13.6, 45.5, -15.0, 43.0,
	-18.3, 42.4, -19.6, 47.8, -32.8, 44.9, -33.0, 35.6, -23.9, 32.5, -22.1, 35.8, -15.4, 38.0, -12.7, 37.4, -9.5, 35.8,
	-4.8, 33.3, -3.2, 31.5, -1.8, 27.2, -1.9, 23.6, -2.6, 21.3, -8.2, 20.5]

## Raised islands inside a kerb: [what is on top, s, t, s, t ...].
const ISLANDS := [
	[GRASS, -8.1, -33.0, -12.3, -30.0, -12.4, 18.0, -10.6, 22.6, -3.0, 24.0, -2.2, 22.6, -3.0, 20.9, -8.1, 20.3],      # the verge under the wall
	[GRASS, 20.9, 19.3, 34.1, 19.3, 34.1, 14.8, 34.9, 14.0, 39.4, 13.5, 43.6, 12.6, 44.4, 13.4, 44.0, 17.5, 36.5, 21.6, 20.9, 21.4],
	[CURB, 43.6, -4.8, 43.95, -4.8, 43.95, 12.6, 43.6, 12.6],
	[PAVE, 34.0, -5.0, 34.6, -4.3, 45.8, -4.3, 46.4, -5.4, 45.6, -6.6, 39.5, -6.3, 34.6, -5.8],                     # each side of the way out
	[PAVE, 34.3, -10.2, 34.9, -9.4, 39.0, -9.7, 43.6, -9.9, 44.2, -11.0, 43.2, -12.5, 38.0, -12.0, 34.9, -11.1],
	[PAVE, 35.2, -15.7, 45.7, -15.7, 45.1, -18.0, 43.6, -23.0, 41.7, -28.4, 40.4, -31.1, 36.0, -30.5, 35.3, -29.9, 35.3, -23.8, 39.2, -23.8, 39.2, -26.4, 40.6, -25.9, 42.0, -21.6, 43.0, -17.2, 35.2, -17.2],
	[GRASS, 39.3, -26.3, 40.5, -25.8, 41.9, -21.6, 42.9, -17.3, 39.3, -17.3],
	[PAVE, 23.5, -41.5, 23.5, -36.9, 26.4, -35.6, 33.6, -36.6, 36.3, -38.7, 36.9, -41.2, 36.0, -42.3],
	[PAVE, 58.9, 7.0, 57.1, 1.1, 55.7, -4.9, 54.4, -11.0, 52.2, -17.2, 49.9, -23.6, 46.8, -32.2, 52.3, -32.0, 55.3, -25.3, 52.6, -24.7, 60.2, 0.9, 64.9, 2.8, 62.5, 6.2]]   # the pavement of the Casino Rooms

## Rows of bays: s, t of the first corner on the aisle; along; from the aisle to the back; how many; depth; crosses between
## two rows that meet back to back.
const ROWS := [
	[-2.7, -28.9, 0.0, 1.0, -1.0, 0.0, 20, 5.3, false],
	[2.9, -28.0, 0.0, 1.0, 1.0, 0.0, 16, 4.6, true],
	[12.1, -28.0, 0.0, 1.0, -1.0, 0.0, 16, 4.6, false],
	[17.8, -28.6, 0.0, 1.0, 1.0, 0.0, 14, 4.8, true],
	[27.4, -28.6, 0.0, 1.0, -1.0, 0.0, 14, 4.8, false],
	[38.6, -4.3, 0.0, 1.0, 1.0, 0.0, 6, 4.9, false],
	[21.2, 14.5, 1.0, 0.0, 0.0, 1.0, 5, 4.7, false],
	[6.1, 28.75, 0.885, -0.467, 0.467, 0.885, 5, 4.8, false],
	[-2.5, -35.2, 1.0, 0.0, 0.0, -1.0, 10, 4.7, false],
	[34.7, -23.6, 0.0, 1.0, 1.0, 0.0, 3, 4.5, false]]
const FULL := 0.68                 # share of the bays taken

## x, z, measured or judged height. The rule-made trees of the car park (tops found by LIDAR) give way to these.
const TREES := [[-1682.1, 189.9, 9.5], [-1676.2, 186.4, 11.0], [-1668.6, 177.7, 9.0], [-1661.7, 169.0, 8.5], [-1691.0, 199.8, 8.5],
	[-1624.4, 217.2, 15.0], [-1622.2, 202.6, 11.5], [-1650.4, 233.9, 13.5], [-1680.6, 249.0, 11.5], [-1674.6, 243.6, 9.5], [-1691.0, 233.6, 9.0]]

## Lamp columns: x, z, height, colour, s and t of the way the lantern looks.
const LAMPS := [[-1638.5, 224.7, 8.0, "#5a6b66", -1.0, 0.0], [-1628.7, 202.0, 8.0, "#3f4a4c", -1.0, -0.3], [-1627.1, 214.2, 8.0, "#4d5a5c", -1.0, 0.0],
	[-1652.3, 230.5, 8.0, "#4d5a5c", -1.0, 0.2], [-1666.4, 178.7, 6.5, "#191b1d", 1.0, 0.0], [-1678.9, 193.6, 6.5, "#191b1d", 1.0, 0.0],
	[-1643.4, 200.6, 7.0, "#3f4a4c", 0.0, 1.0], [-1676.6, 219.6, 7.0, "#3f4a4c", 0.0, -1.0]]

## The city wall's middle line and the height of its top over the car park; the round bastion at its end.
const WALL := [[-1703.2, 209.2], [-1662.6, 167.4]]
const WALL_T := 1.7
const BASTION := Vector2(-1660.2, 161.2)
const BASTION_R := 4.7
const RETURN := [[-1665.4, 156.4], [-1672.6, 145.2]]

const CASINO: PackedVector2Array = [Vector2(-1600.5, 251.3), Vector2(-1611.9, 229.0), Vector2(-1616.9, 227.4), Vector2(-1638.2, 243.3),
	Vector2(-1636.5, 245.5), Vector2(-1648.2, 252.0), Vector2(-1635.3, 272.1), Vector2(-1603.1, 252.9)]

static var _plan := {}
static var _lock := Mutex.new()
static var _mat: ShaderMaterial


static func st(s: float, t: float) -> Vector2:
	return ORIGIN + S * s + T * t


static func lin(c: String, kind: int) -> Color:
	var l := Color(c).srgb_to_linear()
	return Color(l.r, l.g, l.b, kind / 20.0)


static func hs(x: float) -> float:
	return fposmod(sin(x * 12.9898) * 43758.5453, 1.0)


## Triangles to stand on or bump into. (A packed array in a dictionary is copied by s: appending to it is lost.)
class Faces:
	var v := PackedVector3Array()

	func add(more: PackedVector3Array) -> void:
		v.append_array(more)


## Triangles of one mesh.
class Bag:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()

	## the face looks towards `out`, whichever way round a, b, c are given
	func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, out: Vector3) -> void:
		var m := (d - a).cross(b - a)
		if m.length_squared() < 1e-10:
			return
		m = m.normalized()
		if m.dot(out) < 0.0:
			m = -m
			v.append_array([a, d, b])
		else:
			v.append_array([a, b, d])
		n.append_array([m, m, m])
		c.append_array([col, col, col])

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, out: Vector3) -> void:
		tri(a, b, d, col, out)
		tri(a, d, e, col, out)

	## foot = middle of the underside; x along `ax`, z across it
	func box(foot: Vector3, ax: Vector2, size: Vector3, col: Color, top := Color(0, 0, 0, 0)) -> void:
		var x := Vector3(ax.x, 0, ax.y).normalized()
		var z := Vector3(-x.z, 0, x.x)
		var y := Vector3.UP * size.y
		var hx := x * size.x * 0.5
		var hz := z * size.z * 0.5
		quad(foot - hx + hz, foot + hx + hz, foot + hx + hz + y, foot - hx + hz + y, col, z)
		quad(foot - hx - hz, foot + hx - hz, foot + hx - hz + y, foot - hx - hz + y, col, -z)
		quad(foot + hx - hz, foot + hx + hz, foot + hx + hz + y, foot + hx - hz + y, col, x)
		quad(foot - hx - hz, foot - hx + hz, foot - hx + hz + y, foot - hx - hz + y, col, -x)
		quad(foot - hx - hz + y, foot + hx - hz + y, foot + hx + hz + y, foot - hx + hz + y, col if top.a == 0.0 else top, Vector3.UP)

	func cyl(foot: Vector3, r0: float, r1: float, h: float, sides: int, col: Color, lid := true) -> void:
		var up := Vector3.UP * h
		for i in sides:
			var a := TAU * i / sides
			var b := TAU * (i + 1) / sides
			var p := Vector3(cos(a), 0, sin(a))
			var q := Vector3(cos(b), 0, sin(b))
			quad(foot + p * r0, foot + q * r0, foot + q * r1 + up, foot + p * r1 + up, col, p + q)
			if lid:
				tri(foot + p * r1 + up, foot + q * r1 + up, foot + up, col, Vector3.UP)

	## words 2 cm in front of `at`, looking along `out`, `high` metres tall
	func words(text: String, at: Vector3, out: Vector3, high: float, col: Color) -> void:
		var tm := TextMesh.new()
		tm.text = text
		tm.font_size = 32
		tm.pixel_size = high / 32.0
		tm.depth = 0.0
		tm.curve_step = 3.0
		var arr := tm.get_mesh_arrays()
		if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
			return
		var x := Vector3.UP.cross(out).normalized()
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		var count: int = vs.size() if idx == null else (idx as PackedInt32Array).size()
		for i in range(0, count - 2, 3):
			var w := []
			for k in 3:
				var p: Vector3 = vs[i + k] if idx == null else vs[idx[i + k]]
				w.append(at + out * 0.02 + x * p.x + Vector3.UP * p.y)
			tri(w[0], w[1], w[2], col, out)

	func mesh_node(name: String, end: float, shadow: bool) -> MeshInstance3D:
		var mid := AABB(v[0], Vector3.ZERO)
		for p in v:
			mid = mid.expand(p)
		var o := mid.get_center()
		var rel := PackedVector3Array()
		rel.resize(v.size())
		for i in v.size():
			rel[i] = v[i] - o
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = rel
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, LmSvBlueBoar._material())
		var mi := MeshInstance3D.new()
		mi.name = name
		mi.mesh = am
		mi.position = o
		mi.visibility_range_end = end
		mi.visibility_range_end_margin = 20.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi


static func _material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/blueboar.gdshader")
		for e: Array in [["rag", "castle_wall_slates"], ["brick", "Bricks097"], ["slate", "slate_gemini"], ["grass", "grass_bank_gemini"], ["conc", "Concrete048"]]:
			_mat.set_shader_parameter(e[0] + "_tex", load("res://assets/tex/%s/col.jpg" % e[1]))
			if Landmarks.TEX_MEAN.has(e[1]):
				_mat.set_shader_parameter(e[0] + "_mean", Color(Landmarks.TEX_MEAN[e[1]]))
	return _mat


# ------------------------------------------------------------------------------------------------ surfaces

## What the tile already has on the ground round here, to lay things on.
static func _laid(res: Dictionary) -> TriangleMesh:
	var f := PackedVector3Array()
	var lists := [(res.ground as Dictionary).get("faces", PackedVector3Array())]
	for li in [TileBuilder.L_MINOR, TileBuilder.L_MAJOR, TileBuilder.L_PAVE, TileBuilder.L_FOOT]:
		lists.append(res.layers[li][0])
	var box := Rect2(-1760, 120, 200, 190)
	for l: PackedVector3Array in lists:
		for i in range(0, l.size() - 2, 3):
			if box.has_point(Vector2(l[i].x, l[i].z)):
				f.append_array([l[i], l[i + 1], l[i + 2]])
	var near: Array = (res.ground as Dictionary).get("near", [])
	if near.size() > 3:
		var v: PackedVector3Array = near[0]
		var idx: PackedInt32Array = near[3]
		for i in range(0, idx.size() - 2, 3):
			if box.has_point(Vector2(v[idx[i]].x, v[idx[i]].z)):
				f.append_array([v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]])
	if f.is_empty():
		return null
	var out := TriangleMesh.new()
	out.create_from_faces(f)
	return out


static func _top(m: TriangleMesh, q: Vector2, none := NAN) -> float:
	if m != null:
		var hit := m.intersect_segment(Vector3(q.x, 30.0, q.y), Vector3(q.x, -10.0, q.y))
		if not hit.is_empty():
			return (hit.position as Vector3).y
	return none


## Height to stand things at: our own surfaces first, then the tile's.
static func _y(g: Dictionary, q: Vector2) -> float:
	for m in [g.top, g.laid]:
		var y := _top(m, q)
		if not is_nan(y):
			return y
	return Terrain.ground(q.x, q.y)


## An outline cut into triangles no longer than `step`, both sides of every cut at the same corner.
static func _cut(ring: PackedVector2Array, step: float) -> Array:
	var out := []
	var idx := Geometry2D.triangulate_polygon(ring)
	if idx.is_empty():
		push_error("Blue Boar: outline cannot be cut")
	var work := []
	for t in range(0, idx.size(), 3):
		work.append([ring[idx[t]], ring[idx[t + 1]], ring[idx[t + 2]]])
	while not work.is_empty():
		var t: Array = work.pop_back()
		var long := 0
		for k in 3:
			if (t[k] as Vector2).distance_squared_to(t[(k + 1) % 3]) > (t[long] as Vector2).distance_squared_to(t[(long + 1) % 3]):
				long = k
		var a: Vector2 = t[long]
		var b: Vector2 = t[(long + 1) % 3]
		var c: Vector2 = t[(long + 2) % 3]
		if a.distance_to(b) > step:
			work.append([a, (a + b) * 0.5, c])
			work.append([(a + b) * 0.5, b, c])
		else:
			out.append(t)
	return out


## Fills the hollows between what lies underneath (old footways, kerbs), so that the new surface is even; its edge stays.
static func _level(tris: Array, h: Dictionary) -> void:
	var near := {}
	var used := {}
	for t: Array in tris:
		for k in 3:
			var a: Vector2 = t[k]
			var b: Vector2 = t[(k + 1) % 3]
			for e: Array in [[a, b], [b, a]]:
				if not near.has(e[0]):
					near[e[0]] = {}
				near[e[0]][e[1]] = true
			var id := [a, b] if a < b else [b, a]
			used[id] = int(used.get(id, 0)) + 1
	var edge := {}
	for id: Array in used:
		if used[id] == 1:
			edge[id[0]] = true
			edge[id[1]] = true
	var first := h.duplicate()
	for pass_i in 30:
		var was := h.duplicate()
		for q: Vector2 in near:
			if edge.has(q):
				continue
			var sum := 0.0
			for o: Vector2 in near[q]:
				sum += was[o]
			h[q] = clampf(sum / (near[q] as Dictionary).size(), was[q], first[q] + 0.12)


static func _ring(a: Array, from := 0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(from, a.size() - 1, 2):
		out.append(st(a[i], a[i + 1]))
	return out


## A line painted on the tarmac, in pieces that follow it. a, b in s and t.
static func _paint(g: Dictionary, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var bag: Bag = g.flat
	var n := maxi(1, ceili(a.distance_to(b) / 0.7))
	var side := (b - a).normalized().orthogonal() * w * 0.5
	var last := []
	for i in n + 1:
		var m := a.lerp(b, float(i) / n)
		var row := []
		for e: Vector2 in [m - side, m + side]:
			var q := st(e.x, e.y)
			row.append(Vector3(q.x, _y(g, q) + 0.012, q.y))
		if i > 0:
			bag.quad(last[0], last[1], row[1], row[0], col, Vector3.UP)
		last = row


static func _island(g: Dictionary, row: Array) -> void:
	var bag: Bag = g.flat
	var solid := PackedVector3Array()
	var kerb := lin("#8d8a83", CURB)
	var tone := {GRASS: lin("#6c8147", GRASS), PAVE: lin("#8f8a80", PAVE), CURB: kerb}[row[0]] as Color
	var ring := _ring(row, 1)
	var hs_ := {}
	var h := func(q: Vector2) -> float:
		if not hs_.has(q):
			hs_[q] = _y(g, q)
		return hs_[q]
	var cut := _cut(ring, 1.2)
	for t: Array in cut:
		for q: Vector2 in t:
			h.call(q)
	_level(cut, hs_)
	var lid := PackedVector3Array()
	# the kerb's upright face, and a slope in its place to drive up
	var n := ring.size()
	for i in n:
		var pts := [ring[i], ring[(i + 1) % n]]
		var k := 0
		while k < pts.size() - 1:
			if (pts[k] as Vector2).distance_to(pts[k + 1]) > 1.2:
				pts.insert(k + 1, ((pts[k] as Vector2) + pts[k + 1]) * 0.5)
			else:
				k += 1
		var out := (ring[(i + 1) % n] - ring[i]).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((ring[i] + ring[(i + 1) % n]) * 0.5 + out * 0.03, ring):
			out = -out
		for j in pts.size() - 1:
			var a: Vector2 = pts[j]
			var b: Vector2 = pts[j + 1]
			var ya: float = h.call(a)
			var yb: float = h.call(b)
			var o3 := Vector3(out.x, 0, out.y)
			var a3 := Vector3(a.x, ya, a.y)
			var b3 := Vector3(b.x, yb, b.y)
			bag.quad(a3 - Vector3.UP * 0.12, b3 - Vector3.UP * 0.12, b3 + Vector3.UP * KERB, a3 + Vector3.UP * KERB, kerb, o3)
			var lo := a3 + o3 * 0.3 - Vector3.UP * 0.02
			var lo2 := b3 + o3 * 0.3 - Vector3.UP * 0.02
			LmRochD._face_up(solid, a3 + Vector3.UP * KERB, b3 + Vector3.UP * KERB, lo2)
			LmRochD._face_up(solid, a3 + Vector3.UP * KERB, lo2, lo)
	for t: Array in cut:
		var w := []
		for q: Vector2 in t:
			w.append(Vector3(q.x, float(h.call(q)) + KERB, q.y))
		bag.tri(w[0], w[1], w[2], kerb, Vector3.UP)
		LmRochD._face_up(lid, w[0], w[1], w[2])
	solid.append_array(lid)
	var isle := TriangleMesh.new()
	isle.create_from_faces(lid)
	(g.isles as Array).append(isle)
	if row[0] != CURB:
		for inner: PackedVector2Array in Geometry2D.offset_polygon(ring, -0.14):
			for t: Array in _cut(inner, 1.2):
				var w := []
				for q: Vector2 in t:
					w.append(Vector3(q.x, _top(isle, q, _y(g, q) + KERB) + (0.03 if row[0] == GRASS else 0.014), q.y))
				bag.tri(w[0], w[1], w[2], tone, Vector3.UP)
	(g.solid as Faces).add(solid)


# ------------------------------------------------------------------------------------------------ the tile's data

static func apply(res: Dictionary, key: String) -> void:
	if key != KEY:
		return
	var t0 := Time.get_ticks_usec()
	var laid := _laid(res)
	var g := {"laid": laid, "isles": [], "top": null, "flat": Bag.new(), "big": Bag.new(), "small": Bag.new(), "solid": Faces.new(), "hard": Faces.new()}
	var tar := lin("#4a4a4b", TAR)
	# the tarmac: just over the highest thing the tile has there
	var tops := {}
	var floor_faces := PackedVector3Array()
	var cut := _cut(_ring(FLOOR), 1.3)
	for t: Array in cut:
		for q: Vector2 in t:
			if not tops.has(q):
				var y := -INF
				for d: Vector2 in [Vector2.ZERO, Vector2(0.3, 0), Vector2(-0.3, 0), Vector2(0, 0.3), Vector2(0, -0.3)]:
					y = maxf(y, _top(laid, q + d, Terrain.ground(q.x, q.y)))
				tops[q] = y + 0.02
	_level(cut, tops)
	for pass_i in 4:                          # and nothing of the tile's comes through between the corners
		for t: Array in cut:
			for w: Vector3 in [Vector3(1, 1, 1) / 3.0, Vector3(0.5, 0.5, 0), Vector3(0, 0.5, 0.5), Vector3(0.5, 0, 0.5)]:
				var q: Vector2 = t[0] * w.x + t[1] * w.y + t[2] * w.z
				var up: float = _top(laid, q, -INF) + 0.016 - (tops[t[0]] * w.x + tops[t[1]] * w.y + tops[t[2]] * w.z)
				if up > 0.0005:
					for k in 3:
						tops[t[k]] += up * w[k] / w.length_squared()
	for t: Array in cut:
		var w := []
		for q: Vector2 in t:
			w.append(Vector3(q.x, tops[q], q.y))
		(g.flat as Bag).tri(w[0], w[1], w[2], tar, Vector3.UP)
		LmRochD._face_up(floor_faces, w[0], w[1], w[2])
	var top := TriangleMesh.new()
	top.create_from_faces(floor_faces)
	g.top = top
	(g.solid as Faces).add(floor_faces)
	_markings(g)
	for row: Array in ISLANDS:
		_island(g, row)
	var cars := _cars(g, res)
	_trees(g, res)
	_wall(g)
	_furniture(g, res)
	_casino(g)
	var feet := _walkers(g, res)
	var ground: Dictionary = res.ground
	if ground.has("faces"):
		var faces: PackedVector3Array = ground.faces
		faces.append_array(g.solid.v)
		ground.faces = faces
	_lock.lock()
	_plan = g
	_lock.unlock()
	if "--autotest" in OS.get_cmdline_user_args():
		print("BLUEBOAR %d walkers' heights, %d cars, flat %d big %d small %d ground %d walls %d triangles, %d ms" % [feet, cars, g.flat.v.size() / 3, g.big.v.size() / 3, g.small.v.size() / 3, g.solid.v.size() / 3, g.hard.v.size() / 3, (Time.get_ticks_usec() - t0) / 1000])


## The walkers' lines were measured before the new surfaces were laid: lift them onto these. Returns how many heights.
static func _walkers(g: Dictionary, res: Dictionary) -> int:
	var wg: Object = res.get("walk")
	if wg == null:
		return 0
	var pos: PackedVector3Array = wg.pos
	var prof: PackedFloat32Array = wg.prof
	var box := Rect2(-1712, 135, 125, 135)
	var n := 0
	for i in pos.size():
		if not box.has_point(Vector2(pos[i].x, pos[i].z)):
			continue
		for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
			var o: int = wg.adj_prof[k]
			var steps: int = wg.adj_pn[k]
			if o < 0 or steps <= 0:
				continue
			for s in steps + 1:
				var q := pos[i].lerp(pos[wg.adj[k]], float(s) / steps)
				var y := _over(g, Vector2(q.x, q.z), prof[o + s])
				n += 1 if y > prof[o + s] else 0
				prof[o + s] = y
	for i in pos.size():
		if box.has_point(Vector2(pos[i].x, pos[i].z)):
			pos[i].y = _over(g, Vector2(pos[i].x, pos[i].z), pos[i].y)
	wg.pos = pos
	wg.prof = prof
	return n


static func _over(g: Dictionary, q: Vector2, y: float) -> float:
	for m: TriangleMesh in g.isles:
		y = maxf(y, _top(m, q, y))
	return maxf(y, _top(g.top, q, y))


static func _markings(g: Dictionary) -> void:
	var white := lin("#d9d8d2", LINE)
	var yellow := lin("#c9a23a", LINE)
	var red := lin("#a8433a", LINE)
	for r: Array in ROWS:
		var o := Vector2(r[0], r[1])
		var a := Vector2(r[2], r[3])
		var d := Vector2(r[4], r[5])
		var n: int = r[6]
		var x := 0.0
		while x < n * BAY - 0.1:            # long dashes along the aisle
			_paint(g, o + a * x, o + a * minf(x + 0.95, n * BAY), 0.1, white)
			x += 1.2
		for i in n + 1:
			var p := o + a * (i * BAY)
			_paint(g, p, p + d * 0.95, 0.1, white)
			var back := p + d * float(r[7])
			if r[8]:
				_paint(g, back - d * 0.45, back + d * 0.45, 0.1, white)
				_paint(g, back - a * 0.35, back + a * 0.35, 0.1, white)
			else:
				_paint(g, back - d * 0.6, back - d * 0.05, 0.1, white)
	# the permit bays' red line
	_paint(g, Vector2(27.56, -28.6), Vector2(27.56, -4.1), 0.1, red)
	# hatched ends of the double rows
	for e: Array in [[2.9, 12.1, 11.3, 12.6], [17.8, 27.4, 5.8, 7.1], [2.9, 12.1, -29.4, -28.1], [17.8, 27.4, -29.9, -28.7]]:
		var x: float = e[0]
		_paint(g, Vector2(e[0], e[2]), Vector2(e[1], e[2]), 0.09, yellow)
		_paint(g, Vector2(e[0], e[3]), Vector2(e[1], e[3]), 0.09, yellow)
		while x < float(e[1]) - 0.9:
			_paint(g, Vector2(x, e[2]), Vector2(x + 1.0, e[3]), 0.09, yellow)
			x += 1.35
	# double yellow lines at the way in and the way out
	for l: Array in [[34.8, -6.1, 45.4, -6.9], [35.0, -12.35, 43.0, -12.8], [35.3, -15.4, 45.6, -15.4], [35.2, -30.85, 40.2, -31.45], [26.6, -35.3, 33.6, -36.25]]:
		var a := Vector2(l[0], l[1])
		var b := Vector2(l[2], l[3])
		_paint(g, a, b, 0.08, yellow)
		var off := (b - a).normalized().orthogonal() * 0.2
		if (a + off).y > a.y == (l[1] > -7.0 or l[1] == -15.4 or l[1] < -35.0) and l[1] != -35.3:
			off = -off
		if l[1] == -35.3:
			off = Vector2(0, 0.2)
		elif l[1] == -15.4:
			off = Vector2(0, 0.2)
		_paint(g, a + off, b + off, 0.08, yellow)
	# give way where the way out meets the lane, stop bar at the way in
	for i in 5:
		for k in 2:
			_paint(g, Vector2(46.5 + k * 0.4, -15.2 + i * 0.6), Vector2(46.55 + k * 0.4, -14.85 + i * 0.6), 0.2, white)
			_paint(g, Vector2(47.0 + k * 0.4, -9.3 + i * 0.6), Vector2(47.05 + k * 0.4, -8.95 + i * 0.6), 0.2, white)
	for i in 3:                               # the raised cushions' yellow marks
		_paint(g, Vector2(33.4, -35.6 + i * 1.6), Vector2(33.4, -34.8 + i * 1.6), 0.35, yellow)
	# arrows: up the first aisle, down the third, out, in
	for e: Array in [[0.1, -22.0, 0, 1], [0.1, -4.0, 0, 1], [0.1, 14.0, 0, 1], [31.0, 2.0, 0, -1], [31.0, -20.0, 0, 1], [38.6, -14.0, 1, 0], [38.6, -7.9, 1, 0], [30.5, -33.0, -1, 0], [10.0, -32.4, -1, 0], [21.0, 10.4, 1, 0]]:
		var o := Vector2(e[0], e[1])
		var d := Vector2(e[2], e[3])
		var w := d.orthogonal()
		_paint(g, o - d * 1.3, o + d * 0.4, 0.16, white)
		var bag: Bag = g.flat
		var tri := []
		for p: Vector2 in [o + d * 1.4, o + d * 0.35 + w * 0.42, o + d * 0.35 - w * 0.42]:
			var q := st(p.x, p.y)
			tri.append(Vector3(q.x, _y(g, q) + 0.012, q.y))
		bag.tri(tri[0], tri[1], tri[2], white, Vector3.UP)


## Real parked cars, as at the kerbs of the streets: the player can take them.
static func _cars(g: Dictionary, res: Dictionary) -> int:
	var pk: PackedFloat32Array = res.get("parked", PackedFloat32Array())
	var count := 0
	for ri in ROWS.size():
		var r: Array = ROWS[ri]
		for i in int(r[6]):
			var sd := ri * 37.0 + i * 1.71 + 0.3
			if hs(sd) > FULL:
				continue
			var a := Vector2(r[2], r[3])
			var d := Vector2(r[4], r[5])
			var p := Vector2(r[0], r[1]) + a * ((i + 0.5) * BAY + (hs(sd + 5.0) - 0.5) * 0.25) + d * (float(r[7]) * 0.5 + 0.1 + (hs(sd + 9.0) - 0.5) * 0.35)
			var at := st(p.x, p.y)
			var o := st(0, 0)
			var dir := (st(d.x, d.y) - o).normalized().rotated((hs(sd + 13.0) - 0.5) * 0.07)
			if hs(sd + 17.0) < 0.4:
				dir = -dir
			var y0 := _y(g, at - dir * 1.3)
			var y1 := _y(g, at + dir * 1.3)
			pk.append_array(PackedFloat32Array([at.x, (y0 + y1) * 0.5 + 0.005, at.y, atan2(dir.x, dir.y), (y1 - y0) / 2.6, hs(sd + 21.0) * 0.399]))
			count += 1
	res.parked = pk
	return count


static func _trees(g: Dictionary, res: Dictionary) -> void:
	var out := PackedFloat32Array()
	var tr: PackedFloat32Array = res.trees
	for i in range(0, tr.size() - 4, 5):
		var d := Vector2(tr[i], tr[i + 1]) - ORIGIN
		var s := d.dot(S)
		var t := d.dot(T)
		if s > -21.0 and s < 50.0 and t > -58.0 and t < 48.0 and not Geometry2D.is_point_in_polygon(Vector2(tr[i], tr[i + 1]), CASINO) and not (s > 0.0 and t < -70.0):
			continue
		out.append_array(tr.slice(i, i + 5))
	for i in TREES.size():
		var e: Array = TREES[i]
		out.append_array(PackedFloat32Array([e[0], e[1], 0.25 + 0.5 * hs(i * 3.3 + 1.0), _y(g, Vector2(e[0], e[1])), e[2]]))
	res.trees = out


# ------------------------------------------------------------------------------------------------ the city wall

static func _wall(g: Dictionary) -> void:
	var bag: Bag = g.big
	var rag := lin("#8c8576", RAG)
	var cap := lin("#6f6a5c", RAG)
	var dark := lin("#17150f", METAL)
	var base := _y(g, st(-8.5, 0.0))
	for line: Array in [[Vector2(WALL[0][0], WALL[0][1]), Vector2(WALL[1][0], WALL[1][1]), 0.0], [Vector2(RETURN[0][0], RETURN[0][1]), Vector2(RETURN[1][0], RETURN[1][1]), 90.0]]:
		var a: Vector2 = line[0]
		var b: Vector2 = line[1]
		var ax := (b - a).normalized()
		var out := Vector2(-ax.y, ax.x)
		if out.dot(S) < 0.0:
			out = -out
		var len := a.distance_to(b)
		var n := roundi(len / 1.5)
		for i in n:
			var p := a + ax * (len * i / n)
			var q := a + ax * (len * (i + 1) / n)
			var u: float = float(line[2]) + len * (i + 0.5) / n
			# battlements over the older two thirds, a broken top nearer the bastion
			var h := 7.0 + 0.35 * sin(u * 0.21) + 0.25 * hs(float(i) + float(line[2]))
			if u < 40.0:
				h = 7.7 if i % 4 < 2 else 6.75
			var y1 := base + h
			var y0 := minf(_y(g, p + out * 0.9), _y(g, q + out * 0.9)) - 1.0
			var lean := 0.18                      # thicker at the foot
			for side: float in [1.0, -1.0]:
				var o := out * side
				var lo := o * (WALL_T * 0.5 + lean)
				var hi := o * WALL_T * 0.5
				var pts := [Vector3(p.x + lo.x, y0, p.y + lo.y), Vector3(q.x + lo.x, y0, q.y + lo.y), Vector3(q.x + hi.x, y1, q.y + hi.y), Vector3(p.x + hi.x, y1, p.y + hi.y)]
				bag.quad(pts[0], pts[1], pts[2], pts[3], rag, Vector3(o.x, 0, o.y))
				(g.hard as Faces).add([pts[0], pts[1], pts[2], pts[0], pts[2], pts[3]])
			var w := out * WALL_T * 0.5
			bag.quad(Vector3(p.x - w.x, y1, p.y - w.y), Vector3(q.x - w.x, y1, q.y - w.y), Vector3(q.x + w.x, y1, q.y + w.y), Vector3(p.x + w.x, y1, p.y + w.y), cap, Vector3.UP)
			# the ends of the merlons, and of the wall
			for e: Array in [[p, -ax], [q, ax]]:
				var m: Vector2 = e[0]
				var low := y0 if (i == 0 and m == p) or (i == n - 1 and m == q) else base + 6.4
				if y1 - low > 0.3:
					bag.quad(Vector3(m.x - w.x, low, m.y - w.y), Vector3(m.x + w.x, low, m.y + w.y), Vector3(m.x + w.x, y1, m.y + w.y), Vector3(m.x - w.x, y1, m.y - w.y), rag, Vector3(e[1].x, 0, e[1].y))
			if i % 9 == 5:                      # a small square opening
				var m := (p + q) * 0.5 + out * (WALL_T * 0.5 + 0.07)
				bag.box(Vector3(m.x, base + 3.9, m.y), ax, Vector3(0.45, 0.6, 0.12), dark)
	var sides := 18
	var foot := _y(g, BASTION + Vector2(BASTION_R + 0.6, 0.0)) - 1.0
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var pa := Vector2(cos(a), sin(a))
		var pb := Vector2(cos(b), sin(b))
		var h := 6.7 + 0.5 * hs(i * 2.7)
		var y1 := base + h
		var lo := BASTION_R + 0.3
		var v0 := Vector3(BASTION.x + pa.x * lo, foot, BASTION.y + pa.y * lo)
		var v1 := Vector3(BASTION.x + pb.x * lo, foot, BASTION.y + pb.y * lo)
		var v2 := Vector3(BASTION.x + pb.x * BASTION_R, y1, BASTION.y + pb.y * BASTION_R)
		var v3 := Vector3(BASTION.x + pa.x * BASTION_R, y1, BASTION.y + pa.y * BASTION_R)
		var o := Vector3(pa.x + pb.x, 0, pa.y + pb.y)
		bag.quad(v0, v1, v2, v3, rag, o)
		(g.hard as Faces).add([v0, v1, v2, v0, v2, v3])
		var i2 := Vector3(BASTION.x + pb.x * (BASTION_R - 1.2), y1, BASTION.y + pb.y * (BASTION_R - 1.2))
		var i3 := Vector3(BASTION.x + pa.x * (BASTION_R - 1.2), y1, BASTION.y + pa.y * (BASTION_R - 1.2))
		bag.quad(v3, v2, i2, i3, cap, Vector3.UP)
		bag.quad(i3, i2, i2 - Vector3.UP * 1.3, i3 - Vector3.UP * 1.3, rag, -o)
		bag.tri(i3 - Vector3.UP * 0.9, i2 - Vector3.UP * 0.9, Vector3(BASTION.x, base + 6.0, BASTION.y), lin("#5f6a3c", GRASS), Vector3.UP)
	for a: float in [-0.35, 0.75]:               # its two openings
		var d := Vector2(cos(a), sin(a))
		var m := BASTION + d * (BASTION_R + 0.09)
		bag.box(Vector3(m.x, base + 4.3, m.y), d.orthogonal(), Vector3(0.5, 0.8, 0.14), dark)


# ------------------------------------------------------------------------------------------------ posts, signs, machines

static func _post(g: Dictionary, bag: Bag, q: Vector2, size: Vector3) -> void:
	var y := _y(g, q)
	(g.posts as Array).append([Vector3(q.x, y + size.y * 0.5, q.y), size])


static func _furniture(g: Dictionary, res: Dictionary) -> void:
	var bag: Bag = g.small
	g["posts"] = []
	var isle := func(q: Vector2) -> float:          # on top of an island where there is one
		for m: TriangleMesh in g.isles:
			var y := _top(m, q)
			if not is_nan(y):
				return y
		return _y(g, q)
	# lamp columns: in the mesh that is seen from afar
	var heads: Array = res.heads
	for l: Array in LAMPS:
		var q := Vector2(l[0], l[1])
		var y: float = isle.call(q)
		var hgt: float = l[2]
		var col := lin(l[3], METAL)
		var d := (S * float(l[4]) + T * float(l[5])).normalized()
		var big: Bag = g.big
		big.cyl(Vector3(q.x, y - 0.2, q.y), 0.095, 0.085, 1.4, 8, col)
		big.cyl(Vector3(q.x, y + 1.1, q.y), 0.065, 0.045, hgt - 1.1, 7, col, false)
		var c := q + d * 0.22
		big.box(Vector3(c.x, y + hgt - 0.05, c.y), d, Vector3(0.62, 0.17, 0.42), lin("#23262a", METAL))
		heads.append([Vector3(c.x, y + hgt - 0.08, c.y), d, 0.5, 0.34, 34.0, 2.6])
		_post(g, bag, q, Vector3(0.2, 3.0, 0.2))
	res.heads = heads
	# black bollards with a pale band, along the lane and at the way in
	var black := lin("#1c1d1f", METAL)
	var band := lin("#c9c6bb", METAL)
	for e: Array in [[40.0, -30.2], [41.35, -27.9], [42.15, -25.5], [42.9, -23.1], [43.6, -20.8], [44.3, -18.4], [44.9, -16.4],
			[35.75, -30.0], [36.6, -26.8], [38.3, -27.2], [25.2, -37.2], [28.9, -36.9], [32.6, -37.2], [36.3, -10.2], [41.6, -14.2 - 1.9]]:
		var q := st(e[0], e[1])
		var y: float = isle.call(q)
		bag.cyl(Vector3(q.x, y - 0.1, q.y), 0.085, 0.07, 1.0, 8, black)
		bag.cyl(Vector3(q.x, y + 0.72, q.y), 0.078, 0.078, 0.07, 8, band, false)
		bag.cyl(Vector3(q.x, y + 0.9, q.y), 0.085, 0.03, 0.08, 8, black)
		_post(g, bag, q, Vector3(0.16, 1.0, 0.16))
	for e: Array in [[40.0, -5.4], [40.4, -10.0]]:      # brown wooden ones at the way out
		var q := st(e[0], e[1])
		bag.box(Vector3(q.x, float(isle.call(q)) - 0.1, q.y), S, Vector3(0.2, 1.15, 0.2), lin("#4f3f32", METAL))
		_post(g, bag, q, Vector3(0.2, 1.1, 0.2))
	var white := lin("#e6e6e2", METAL)
	var lit := lin("#f2f2ee", SIGN)
	var blue := lin("#1f3f8f", SIGN)
	var yellow := lin("#e0b52c", SIGN)
	var grey := lin("#7c8285", METAL)
	var ink := lin("#15171a", METAL)
	# a board on two posts: s, t, looks towards (ds, dt), width, height of its foot, height of the board, colour, words
	var boards := [
		[38.9, -27.1, 0.45, -0.9, 0.95, 0.75, 1.5, blue, [["PAY STATION", 0.12, 1.28, yellow], ["PAY HERE BEFORE", 0.09, 0.95, lit], ["YOU LEAVE", 0.09, 0.8, lit], ["24 HOURS", 0.12, 0.45, lit]]],
		[36.0, 14.1, -0.6, -0.8, 0.9, 0.9, 1.2, blue, [["CAR PARK", 0.15, 0.95, lit], ["TARIFF", 0.15, 0.65, yellow], ["PAY AND DISPLAY", 0.075, 0.35, lit]]],
		[43.78, 10.9, 1.0, 0.0, 1.75, 1.75, 0.55, lit, [["P  CAR PARK", 0.2, 0.36, blue], ["SHORT STAY", 0.15, 0.13, ink]]],
		[43.78, 7.6, 1.0, 0.0, 2.3, 0.55, 0.32, black, [["BLUE BOAR LANE", 0.17, 0.16, band]]],
		[35.4, -10.35, -1.0, 0.0, 0.62, 0.95, 0.42, blue, [["OUT", 0.27, 0.21, lit]]],
		[24.6, -36.9, 0.6, 0.8, 0.6, 1.5, 0.42, lit, [["NO EXIT", 0.12, 0.2, lin("#a4252b", METAL)]]],
		[32.4, -26.2, -0.3, -0.95, 0.6, 1.6, 0.4, lit, [["MOTOR CYCLES", 0.07, 0.26, ink], ["ONLY", 0.09, 0.11, ink]]],
		[23.6, -30.5, -0.1, -1.0, 0.55, 0.9, 0.55, yellow, [["ONE WAY", 0.1, 0.28, ink]]],
		[-8.9, 8.0, 1.0, 0.0, 0.6, 1.4, 0.8, blue, [["P", 0.4, 0.45, lit], ["MAX 4 HRS", 0.08, 0.13, lit]]],
		[-8.9, -20.0, 1.0, 0.0, 0.6, 1.4, 0.8, blue, [["P", 0.4, 0.45, lit], ["MAX 4 HRS", 0.08, 0.13, lit]]]]
	for b: Array in boards:
		var q := st(b[0], b[1])
		var y: float = isle.call(q)
		var d := (S * float(b[2]) + T * float(b[3])).normalized()
		var ax := d.orthogonal()
		var o := Vector3(d.x, 0, d.y)
		var wide: float = b[4]
		for k: float in ([0.0] if wide < 0.8 else [-0.42, 0.42]):
			var p := q + ax * wide * k - d * 0.05
			bag.cyl(Vector3(p.x, y - 0.1, p.y), 0.035, 0.035, float(b[5]) + float(b[6]) + 0.1, 6, grey)
		bag.box(Vector3(q.x, y + float(b[5]), q.y), ax, Vector3(wide, b[6], 0.05), b[7])
		for w: Array in b[8]:
			bag.words(w[0], Vector3(q.x, y + float(b[5]) + float(w[2]), q.y) + o * 0.025, o, w[1], w[3])
	# pay machines: the white one by the way in, the black one at the other end
	for e: Array in [[38.3, -27.8, 0.5, -0.85, white, 1.85], [34.7, 14.6, -0.5, -0.85, ink, 1.7]]:
		var q := st(e[0], e[1])
		var y: float = isle.call(q)
		var d := (S * float(e[2]) + T * float(e[3])).normalized()
		var o := Vector3(d.x, 0, d.y)
		bag.box(Vector3(q.x, y, q.y), d.orthogonal(), Vector3(0.52, e[5], 0.42), e[4])
		var f := q + d * 0.21
		bag.box(Vector3(f.x, y + float(e[5]) - 0.55, f.y), d.orthogonal(), Vector3(0.34, 0.26, 0.03), lin("#4d6a78", SIGN))
		bag.box(Vector3(f.x, y + 0.95, f.y), d.orthogonal(), Vector3(0.3, 0.16, 0.03), grey)
		bag.box(Vector3(f.x, y + 0.6, f.y), d.orthogonal(), Vector3(0.22, 0.13, 0.04), lin("#0c0d0e", METAL))
		bag.words("PAY", Vector3(f.x, y + float(e[5]) - 0.17, f.y) + o * 0.005, o, 0.13, blue if e[4] == white else lit)
		_post(g, bag, q, Vector3(0.52, 1.8, 0.45))
	# electricity cabinet and bins
	var cab := st(40.1, -25.2)
	bag.box(Vector3(cab.x, isle.call(cab), cab.y), T, Vector3(1.1, 1.15, 0.5), lin("#8a9093", METAL))
	_post(g, bag, cab, Vector3(1.0, 1.2, 1.0))
	for e: Array in [[40.6, -23.9], [37.6, -11.0], [36.9, -16.5], [-8.9, -10.0], [22.6, 20.0]]:
		var q := st(e[0], e[1])
		var y: float = isle.call(q)
		bag.cyl(Vector3(q.x, y, q.y), 0.24, 0.27, 0.92, 10, black)
		bag.cyl(Vector3(q.x, y + 0.92, q.y), 0.29, 0.2, 0.14, 10, lin("#2f3337", METAL))
		_post(g, bag, q, Vector3(0.5, 1.0, 0.5))
	# white camera column, and the low timber rail along the grass by Corporation Street
	var cq := st(41.6, -16.4)
	var cy: float = isle.call(cq)
	bag.cyl(Vector3(cq.x, cy - 0.1, cq.y), 0.075, 0.06, 4.2, 8, white)
	bag.box(Vector3(cq.x, cy + 4.05, cq.y), S, Vector3(0.45, 0.16, 0.16), white)
	var wood := lin("#5a4c3e", METAL)
	for r: Array in [[45.0, -3.0, 45.0, 3.6], [45.0, 9.0, 45.0, 12.0], [21.5, 20.8, 33.5, 20.9]]:
		var a := st(r[0], r[1])
		var b := st(r[2], r[3])
		var n := ceili(a.distance_to(b) / 2.0)
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			var y: float = isle.call(p)
			bag.box(Vector3(p.x, y - 0.1, p.y), b - a, Vector3(0.12, 0.65, 0.12), wood)
			if i < n:
				var q := a.lerp(b, float(i + 1) / n)
				var y2: float = isle.call(q)
				var side := (b - a).normalized().orthogonal() * 0.05
				var s3 := Vector3(side.x, 0, side.y)
				var p0 := Vector3(p.x, y + 0.38, p.y)
				var p1 := Vector3(q.x, y2 + 0.38, q.y)
				var up := Vector3.UP * 0.13
				bag.quad(p0 + s3, p1 + s3, p1 + s3 + up, p0 + s3 + up, wood, s3)
				bag.quad(p0 - s3, p1 - s3, p1 - s3 + up, p0 - s3 + up, wood, -s3)
				bag.quad(p0 - s3 + up, p1 - s3 + up, p1 + s3 + up, p0 + s3 + up, wood, Vector3.UP)


# ------------------------------------------------------------------------------------------------ the Casino Rooms

## One tall storey of red brick with stone dressings and shaped gables under a big slate roof; a stone porch on the corner.
static func _casino(g: Dictionary) -> void:
	var bag: Bag = g.big
	var brick := lin("#94503c", BRICK)
	var stone := lin("#b9ad96", STONE)
	var slate := lin("#62666b", SLATE)
	var black := lin("#141517", METAL)
	var base := INF
	var mid := Vector2.ZERO
	for q in CASINO:
		base = minf(base, _y(g, q))
		mid += q / CASINO.size()
	var hi := _y(g, Vector2(-1614.0, 224.5))         # the pavement by the porch, from which heights were judged
	var eave := hi + 5.2
	for i in CASINO.size():
		var a := CASINO[i]
		var b := CASINO[(i + 1) % CASINO.size()]
		var o := _out(a, b)
		var o3 := Vector3(o.x, 0, o.y)
		bag.quad(Vector3(a.x, base - 1.0, a.y), Vector3(b.x, base - 1.0, b.y), Vector3(b.x, eave, b.y), Vector3(a.x, eave, a.y), brick, o3)
		(g.hard as Faces).add([Vector3(a.x, base - 1.0, a.y), Vector3(b.x, base - 1.0, b.y), Vector3(b.x, eave, b.y), Vector3(a.x, base - 1.0, a.y), Vector3(b.x, eave, b.y), Vector3(a.x, eave, a.y)])
		if a.distance_to(b) < 3.0:
			continue
		# plinth, string course and coping
		var m := (a + b) * 0.5
		var long := a.distance_to(b)
		for band: Array in [[base - 1.0, hi + 0.95 - base + 1.0, 0.07], [hi + 3.95, 0.32, 0.1], [eave - 0.02, 0.17, 0.16]]:
			bag.box(Vector3(m.x, band[0], m.y), b - a, Vector3(long + 0.1, band[1], float(band[2]) * 2.0), stone)
	# roof: hipped, its ridge along the lane
	var c: PackedVector2Array = [Vector2(-1614.6, 228.4), Vector2(-1647.2, 252.1), Vector2(-1635.4, 271.0), Vector2(-1601.9, 251.2)]
	var r0 := (c[0] + c[3]) * 0.5
	var r1 := (c[1] + c[2]) * 0.5
	var ax := (r1 - r0).normalized()
	r0 += ax * 5.5
	r1 -= ax * 10.0
	var ey := eave + 0.05
	var ry := hi + 10.9
	var k := []
	for q: Vector2 in c:
		k.append(Vector3(q.x, ey, q.y))
	var e0 := Vector3(r0.x, ry, r0.y)
	var e1 := Vector3(r1.x, ry, r1.y)
	bag.quad(k[0], k[1], e1, e0, slate, Vector3.UP)
	bag.quad(k[2], k[3], e0, e1, slate, Vector3.UP)
	bag.tri(k[3], k[0], e0, slate, Vector3.UP)
	bag.tri(k[1], k[2], e1, slate, Vector3.UP)
	(g.hard as Faces).add([k[0], k[1], e1, k[0], e1, e0, k[2], k[3], e0, k[2], e0, e1, k[3], k[0], e0, k[1], k[2], e1])
	# flat strip behind the parapets
	for t: PackedInt32Array in [PackedInt32Array()]:
		var idx := Geometry2D.triangulate_polygon(CASINO)
		for i in range(0, idx.size(), 3):
			var w := []
			for j in 3:
				w.append(Vector3(CASINO[idx[i + j]].x, eave - 0.03, CASINO[idx[i + j]].y))
			bag.tri(w[0], w[1], w[2], slate, Vector3.UP)
	bag.box((e0 + e1) * 0.5 - Vector3.UP * 0.06, ax, Vector3(r0.distance_to(r1), 0.16, 0.3), slate)
	# ridge ventilators and the cupola
	for f: float in [0.12, 0.38, 0.88]:
		var p := e0.lerp(e1, f)
		bag.cyl(p - Vector3.UP * 0.1, 0.28, 0.24, 0.75, 8, lin("#6d7f86", METAL))
		bag.cyl(p + Vector3.UP * 0.65, 0.36, 0.03, 0.45, 8, lin("#6d7f86", METAL))
	var cu := e0.lerp(e1, 0.64)
	bag.box(cu - Vector3.UP * 0.2, ax, Vector3(1.1, 0.7, 1.1), stone)
	bag.cyl(cu + Vector3.UP * 0.5, 0.42, 0.42, 0.8, 8, stone)
	bag.cyl(cu + Vector3.UP * 1.3, 0.6, 0.1, 0.6, 10, lin("#8a9b98", METAL))
	bag.cyl(cu + Vector3.UP * 1.9, 0.03, 0.03, 0.8, 5, black)
	# fronts: [from, to, gables, doors, posters, oval window]
	var lane := [CASINO[2], CASINO[3], [6.2, 18.6], [[16.6, 1.3], [19.3, 2.2]], [4.1, 6.2, 8.3, 11.8, 13.8], 1.9]
	var rear := [CASINO[4], CASINO[5], [], [[5.6, 2.7], [10.6, 2.7]], [], -1.0]
	var corp := [CASINO[1], CASINO[0], [9.0, 20.5], [[13.8, 1.4]], [4.6, 7.4, 10.6, 17.6, 20.5], 2.0]
	for f: Array in [lane, rear, corp]:
		var a: Vector2 = f[0]
		var b: Vector2 = f[1]
		var d := (b - a).normalized()
		var o := _out(a, b)
		var o3 := Vector3(o.x, 0, o.y)
		var at := func(u: float, y: float, off: float) -> Vector3:
			var q := a + d * u + o * off
			return Vector3(q.x, y, q.y)
		for u: float in f[2]:
			_gable(bag, at.call(u, eave + 0.1, 0.0), d, o3, brick, stone)
		if f == lane:
			_disc(bag, at.call(18.6, eave + 0.95, 0.32), d, o3, 0.75, lin("#c9ccce", METAL))
			_disc(bag, at.call(18.6, eave + 0.95, 0.34), d, o3, 0.62, lin("#23262b", METAL))
			bag.box(at.call(18.6, hi + 3.15, 0.14), d, Vector3(5.4, 0.55, 0.12), black)
		for e: Array in f[3]:
			bag.box(at.call(e[0], hi - 0.6, 0.02), d, Vector3(float(e[1]) + 0.3, 3.45, 0.14), stone)
			bag.box(at.call(e[0], hi - 0.6, 0.06), d, Vector3(e[1], 3.25, 0.14), black)
			bag.box(at.call(e[0], hi - 0.6, 0.14), d, Vector3(0.03, 3.2, 0.02), lin("#4a4d50", METAL))
		for i in (f[4] as Array).size():
			var u: float = f[4][i]
			bag.box(at.call(u, hi + 1.2, 0.02), d, Vector3(1.45, 0.16, 0.3), stone)
			bag.box(at.call(u, hi + 1.36, 0.02), d, Vector3(1.25, 1.75, 0.12), black)
			var tone: String = ["#3d4c5e", "#5c3a44", "#77694a", "#435a52", "#4a4256"][i % 5]
			bag.box(at.call(u, hi + 1.55, 0.05), d, Vector3(0.95, 1.35, 0.1), lin(tone, METAL))
		if float(f[5]) > 0.0:
			_disc(bag, at.call(f[5], hi + 2.35, 0.08), d, o3, 0.85, stone)
			_disc(bag, at.call(f[5], hi + 2.35, 0.11), d, o3, 0.42, black)
		var u := 0.4
		while u < a.distance_to(b):                   # stone keys over the plinth line, and downpipes
			bag.box(at.call(u, hi + 0.5, 0.09), d, Vector3(0.6, 0.45, 0.1), stone)
			u += 3.1
		for p: float in [0.31, 0.72]:
			bag.box(at.call(a.distance_to(b) * p, hi - 0.4, 0.16), d, Vector3(0.1, 5.3, 0.1), black)
	# the porch on the corner: steps, four columns, a curved pediment with a round badge, urns
	var pa := CASINO[1]
	var pb := CASINO[2]
	var pd := (pb - pa).normalized()
	var po := _out(pa, pb)
	var p3 := Vector3(po.x, 0, po.y)
	var pm := (pa + pb) * 0.5
	var pp := func(u: float, y: float, off: float) -> Vector3:
		var q := pm + pd * u + po * off
		return Vector3(q.x, y, q.y)
	bag.box(pp.call(0.0, base - 0.8, 0.35), pd, Vector3(5.9, hi + 5.4 - base + 0.8, 0.9), stone)
	for i in 3:
		bag.box(pp.call(0.0, hi - 0.5, 1.2), pd, Vector3(3.6 - i * 0.35, 0.62 + i * 0.12, 1.9 - i * 0.35), stone)
	bag.box(pp.call(0.0, hi + 0.3, 0.62), pd, Vector3(2.5, 2.9, 0.4), black)
	bag.box(pp.call(0.0, hi + 0.35, 0.8), pd, Vector3(1.2, 2.3, 0.1), lin("#3c4f86", METAL))
	for u: float in [-2.3, -1.3, 1.3, 2.3]:
		bag.cyl(pp.call(u, hi - 0.1, 1.05), 0.26, 0.21, 3.9, 10, stone)
	bag.box(pp.call(0.0, hi + 3.75, 0.85), pd, Vector3(5.7, 0.95, 1.1), stone)
	bag.box(pp.call(0.0, hi + 4.7, 0.95), pd, Vector3(6.0, 0.18, 1.4), stone)
	var fan := []
	for i in 13:
		var a := PI * i / 12.0
		fan.append(Vector2(cos(a) * 1.95, 0.35 + sin(a) * 1.75))
	_plate(bag, pp.call(0.0, hi + 4.85, 1.0), pd, p3, [Vector2(1.95, 0.0)] + fan + [Vector2(-1.95, 0.0)], 0.6, stone, stone)
	_disc(bag, pp.call(0.0, hi + 5.95, 1.03), pd, p3, 0.95, lin("#c9ccce", METAL))
	_disc(bag, pp.call(0.0, hi + 5.95, 1.05), pd, p3, 0.8, lin("#3f5f7d", METAL))
	for u: float in [-2.6, 2.6]:
		bag.box(pp.call(u, hi + 4.85, 0.8), pd, Vector3(0.7, 0.9, 0.7), stone)
		bag.cyl(pp.call(u, hi + 5.75, 0.8), 0.14, 0.34, 0.45, 8, stone)
		bag.cyl(pp.call(u, hi + 6.2, 0.8), 0.32, 0.05, 0.55, 8, stone)


static func _out(a: Vector2, b: Vector2) -> Vector2:
	var o := (b - a).orthogonal().normalized()
	return -o if Geometry2D.is_point_in_polygon((a + b) * 0.5 + o * 0.2, CASINO) else o


static func _disc(bag: Bag, at: Vector3, d: Vector2, out: Vector3, r: float, col: Color) -> void:
	var x := Vector3(d.x, 0, d.y)
	for i in 16:
		var a := TAU * i / 16.0
		var b := TAU * (i + 1) / 16.0
		bag.tri(at, at + (x * cos(a) + Vector3.UP * sin(a)) * r, at + (x * cos(b) + Vector3.UP * sin(b)) * r, col, out)


## A flat outline (across, up) standing at `at`, `deep` thick, with the edge in another colour.
static func _plate(bag: Bag, at: Vector3, d: Vector2, out: Vector3, pts: Array, deep: float, face: Color, edge: Color) -> void:
	var x := Vector3(d.x, 0, d.y)
	var ring := PackedVector2Array(pts)
	var idx := Geometry2D.triangulate_polygon(ring)
	var w := func(p: Vector2, back: float) -> Vector3:
		return at + x * p.x + Vector3.UP * p.y - out * back
	for i in range(0, idx.size(), 3):
		bag.tri(w.call(ring[idx[i]], 0.0), w.call(ring[idx[i + 1]], 0.0), w.call(ring[idx[i + 2]], 0.0), face, out)
		bag.tri(w.call(ring[idx[i]], deep), w.call(ring[idx[i + 1]], deep), w.call(ring[idx[i + 2]], deep), face, -out)
	var mid := Vector2.ZERO
	for p in ring:
		mid += p / ring.size()
	for i in ring.size():
		var p := ring[i]
		var q := ring[(i + 1) % ring.size()]
		var m := (p + q) * 0.5 - mid
		bag.quad(w.call(p, 0.0), w.call(q, 0.0), w.call(q, deep), w.call(p, deep), edge, x * m.x + Vector3.UP * m.y)


## A shaped gable: brick inside a stone edge.
static func _gable(bag: Bag, at: Vector3, d: Vector2, out: Vector3, brick: Color, stone: Color) -> void:
	var half := [Vector2(2.7, 0.0), Vector2(2.7, 0.35), Vector2(2.25, 0.5), Vector2(2.0, 0.95), Vector2(1.55, 1.3), Vector2(1.2, 1.35), Vector2(1.15, 1.95),
		Vector2(0.95, 2.35), Vector2(0.55, 2.6)]
	for pass_i in 2:
		var g := 1.0 if pass_i == 0 else 0.88
		var pts := []
		for p: Vector2 in half:
			pts.append(Vector2(p.x * g, p.y * g))
		for i in range(half.size() - 1, -1, -1):
			pts.append(Vector2(-half[i].x * g, half[i].y * g))
		if pass_i == 0:
			_plate(bag, at + out * 0.1, d, out, pts, 0.45, stone, stone)
		else:
			_plate(bag, at + out * 0.14, d, out, pts, 0.1, brick, stone)


# ------------------------------------------------------------------------------------------------ nodes

static func factories(key: String) -> Array:
	return [_nodes] if key == KEY else []


static func _nodes() -> Array:
	_lock.lock()
	var g := _plan
	_lock.unlock()
	if g.is_empty():
		push_warning("LmSvBlueBoar.apply() was not called")
		return []
	var out := [(g.flat as Bag).mesh_node("Blue Boar car park", 700.0, false), (g.big as Bag).mesh_node("City wall and Casino Rooms", 2600.0, true),
		(g.small as Bag).mesh_node("Car park signs and posts", 190.0, false)]
	var body := StaticBody3D.new()
	body.name = "Blue Boar solid"
	body.collision_layer = Layers.WORLD
	body.collision_mask = Layers.STATIC_MASK
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(g.hard.v)
	cs.shape = sh
	body.add_child(cs)
	for p: Array in g.posts:
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = p[1]
		c.shape = b
		c.position = p[0]
		body.add_child(c)
	out.append(body)
	return out
