class_name LmSvHooKnights
## Knights Road, Hoo St Werburgh: a small set of house types, repeated, and the shop parade. Every mapped house of the
## road is in the table (tools/sv_hoo_table.txt, looked at from the street); with HOO_WIDE the same types also stand on
## the outlines of the same estate that have their size (tools/sv_hoo_bake.gd, RULE and STREETS). Nothing outside Hoo.
##
## Models: assets/models/sv_hoo_houses.glb, made by tools/blender/sv_hoo_houses.py (near and far version of each type,
## and the porches, pent roofs, garages and additions that vary them). Drawn as one mesh per 128 m block
## with shaders/sv_hoo_house.gdshader, which takes tile, brick, door and frame colours for each half from the vertices (_merge()).
## Also here: the small garages and sheds round these streets (19 of them only while lm_sv_hoo_fronts.gd, which has them too, is absent; the map gives them no
## height, so they came out as house towers), and the older terrace on Bell's Lane beside the junction.
## Front gardens, walls, hedges, drives and street furniture are not here.
##
## Joining: LandmarkSets.skipped() asks skipped(p0); LandmarkSets.factories() appends factories(key).

const Data := preload("res://scripts/lm_sv_hoo_knights_data.gd")
const MeshArrays := preload("res://scripts/mesh_arrays.gd")
const Seam = preload("res://scripts/lm_sv_hoo_seam.gd")        # the ground of a neighbour tile that is not built yet
## The same house types on the rest of the estate too, by outline size and roof (tools/sv_hoo_bake.gd), with front gardens by
## rule (lm_sv_hoo_wide_data.gd). WIDE = the streets that have them; HOO_WIDE = all that the rule knows. Off until the
## owner has judged the first street.
const HOO_WIDE := false
const WIDE: Array[String] = ["Miskin Road", "Wylie Road"]

## First points of the mapped outlines of Knights Road that these models replace. skipped() knows them and those of the
## rule, by tile, so the long list is not walked for every building of the map.
const SKIP: Array[Vector2] = [
	Vector2(2229.2, -3774.6), Vector2(2213.4, -3761.8), Vector2(2180.6, -3758.8), Vector2(2145.8, -3754.0), Vector2(2127.3, -3750.9), Vector2(2108.4, -3747.6),
	Vector2(2088.1, -3752.0), Vector2(2082.4, -3742.4), Vector2(2034.5, -3734.9), Vector2(2016.6, -3716.2), Vector2(2014.7, -3714.7), Vector2(1971.8, -3691.2),
	Vector2(1964.6, -3691.9), Vector2(1934.8, -3677.0), Vector2(1901.9, -3668.2), Vector2(1899.3, -3653.0), Vector2(1862.9, -3644.7), Vector2(1857.1, -3651.4),
	Vector2(1814.2, -3644.2), Vector2(1988.8, -3658.0), Vector2(1883.7, -3617.7), Vector2(1851.2, -3621.8), Vector2(1904.1, -3623.0), Vector2(1846.5, -3622.1),
	Vector2(1828.2, -3622.4), Vector2(1810.2, -3615.6), Vector2(1792.9, -3614.1), Vector2(1785.3, -3644.6), Vector2(1792.7, -3671.7), Vector2(2000.0, -3633.1),
	Vector2(2222.2, -3728.1), Vector2(2219.7, -3726.6), Vector2(2183.7, -3732.8), Vector2(2179.1, -3730.5), Vector2(2123.0, -3719.4), Vector2(2117.2, -3718.7),
	Vector2(2046.6, -3690.7), Vector2(2009.3, -3673.2), Vector2(1931.0, -3625.1), Vector2(1763.7, -3623.8), Vector2(1758.9, -3616.5), Vector2(1744.6, -3645.5),
	Vector2(1740.6, -3623.9), Vector2(1722.5, -3658.0), Vector2(1690.4, -3625.2), Vector2(1689.4, -3650.5), Vector2(1686.8, -3618.3), Vector2(1668.1, -3625.2),
	Vector2(1643.2, -3646.3), Vector2(1624.8, -3612.0), Vector2(1616.1, -3632.3), Vector2(1596.9, -3657.3), Vector2(1588.5, -3667.5), Vector2(1637.8, -3672.4),
	Vector2(1637.9, -3678.3), Vector2(1582.3, -3690.7), Vector2(1586.5, -3699.3), Vector2(1572.0, -3713.3), Vector2(1586.6, -3756.8), Vector2(1631.7, -3700.9),
	Vector2(1611.8, -3735.8), Vector2(1658.3, -3721.2), Vector2(1645.9, -3754.5), Vector2(1656.2, -3734.2), Vector2(1670.2, -3745.7), Vector2(1661.9, -3768.3),
	Vector2(1685.2, -3756.8), Vector2(1660.3, -3781.0), Vector2(1717.0, -3768.1), Vector2(1695.6, -3792.2), Vector2(1711.5, -3801.8), Vector2(1735.6, -3787.4),
	Vector2(1718.1, -3778.9), Vector2(1713.0, -3811.3), Vector2(1751.9, -3795.6), Vector2(1734.5, -3827.1), Vector2(1771.4, -3796.8), Vector2(1748.6, -3826.4),
	Vector2(1804.1, -3811.3), Vector2(1809.4, -3810.1), Vector2(1797.4, -3845.1), Vector2(1838.7, -3824.7), Vector2(1803.0, -3845.4), Vector2(1818.7, -3859.2),
	Vector2(1859.2, -3833.3), Vector2(1858.5, -3841.4), Vector2(1838.7, -3859.7), Vector2(1873.9, -3848.2), Vector2(1855.4, -3866.9), Vector2(1868.4, -3882.3),
	Vector2(1909.3, -3866.5), Vector2(1930.7, -3870.8), Vector2(1912.3, -3898.0), Vector2(1961.5, -3891.2), Vector2(1914.7, -3904.7), Vector2(1929.3, -3915.9),
	Vector2(1967.6, -3918.0), Vector2(1979.8, -3929.2), Vector2(1939.7, -3932.6), Vector2(1983.9, -3952.5), Vector2(1950.9, -3962.8), Vector2(1958.2, -3973.5),
	Vector2(1976.8, -3990.8), Vector2(1982.9, -4001.3), Vector2(2007.4, -3971.8), Vector2(2000.6, -3987.8), Vector2(1981.9, -4003.5), Vector2(1991.3, -4018.2),
	Vector2(2036.8, -4024.3), Vector2(1995.3, -4054.4), Vector2(2050.9, -4051.1), Vector2(2013.7, -4074.9), Vector2(2033.2, -4078.3), Vector2(2049.3, -4095.2),
	Vector2(2061.8, -4073.9), Vector2(2082.0, -4060.7),
]

## Two houses with a model of their own (assets/models/sv_hoo_special.glb, tools/blender/sv_hoo_special.py), more detailed than
## the types and measured one by one; place, size and colours still come from the table. First point of the outline -> model.
const SPECIAL := {Vector2i(19245, -37278): "sa", Vector2i(16248, -36120): "sb"}

const NEAR_M := 190.0
const FAR_M := 760.0
const CELL := 128.0
const MODEL := {"d": [13.6, 7.6], "d4": [27.4, 7.6], "a": [13.4, 8.0], "b": [12.8, 8.5], "b2": [18.4, 8.9], "c": [20.0, 7.0], "e": [12.2, 7.8], "f": [27.2, 8.8],
	"p": [43.4, 17.8], "g": [11.0, 8.4], "k": [9.6, 11.4], "j": [10.6, 7.4], "t": [14.7, 8.4], "t1": [9.0, 8.2], "tg": [5.5, 8.8],
	"dq": [13.6, 7.6], "d3": [21.8, 7.6], "k2": [12.1, 10.1], "v": [9.5, 8.0], "h": [15.4, 8.4], "sa": [27.2, 7.6], "sb": [15.4, 7.9]}
## Height of the walls for collision.
const TOP := {"p": 9.0, "k": 3.0, "j": 3.4, "k2": 3.2}
## Where porches go: type -> [left x, right x, shared x, its width, front line z for L and C, for R]
const PORCH := {"d": [-5.75, 5.75, 0.0, 3.0, 0.0, 0.0], "d4": [-12.65, 12.65, 0.0, 3.0, 0.0, 0.0], "a": [-0.72, 0.72, 0.0, 3.9, 0.0, 0.0], "b": [-1.1, 5.4, -1.1, 2.0, -0.95, -0.95],
	"b2": [-3.6, 3.15, -3.42, 1.35, -0.95, -0.95], "c": [-1.35, 0.35, -0.5, 3.2, 0.0, 0.0], "e": [-5.1, 5.1, 0.0, 2.0, 0.0, 0.0], "t": [-1.3, 1.3, 0.0, 4.0, 0.0, 0.0], "t1": [0.0, 0.0, 0.0, 2.0, 0.0, 0.0],
	"dq": [-5.75, 5.75, 0.0, 3.0, 0.0, 0.0], "d3": [-9.85, 9.85, 0.0, 3.0, 0.0, 0.0]}
## Chimneys that differ from house to house: type -> [their places, z, height of the foot]
const CHIM := {"a": [[-2.75, 2.75], -4.35, 6.75], "b": [[-2.3, 2.9], -5.3, 6.65], "b2": [[-4.4, 4.6], -5.6, 6.5], "c": [[3.8], -3.7, 6.0], "h": [[-3.6, 3.6], -5.1, 6.4], "f": [[-8.4, -2.9, 2.9, 8.4], -5.2, 6.3]}
## Front doors: type -> [x, how far behind the front line], for the steps up to them. A third number: the door is in the left (-1)
## or right (1) end wall, x metres back from the front (a model without a mirrored version).
const DOORS := {"d": [[-5.75, 0.0], [5.75, 0.0]], "dq": [[-5.75, 0.0], [5.75, 0.0]], "d3": [[-9.85, 0.0], [-2.6, 0.0], [9.85, 0.0]], "d4": [[-12.65, 0.0], [-5.8, 0.0], [5.8, 0.0], [12.65, 0.0]],
	"a": [[-0.72, 0.0], [0.72, 0.0]], "b": [[-1.05, 0.95]], "b2": [[-3.65, 0.95], [3.15, 0.95]], "c": [[-1.35, 0.0], [0.35, 0.0]], "e": [[-5.1, 0.0], [5.1, 0.0]],
	"f": [[-5.25, 0.9], [-0.75, 0.9], [0.75, 0.9], [5.25, 0.9]], "g": [[-0.3, -1.35]], "k": [[1.55, 0.0]], "k2": [[2.2, 0.0]], "t": [[-1.3, 0.0], [1.3, 0.0]], "t1": [[0.0, 0.0]], "tg": [[1.6, 0.0]],
	"v": [[-0.95, 0.0], [0.95, 0.0]], "h": [[-2.45, 0.95], [2.45, 0.95]],
	"sa": [[-11.95, 0.0], [-5.95, 0.0], [6.05, 0.0], [12.0, 0.0]], "sb": [[2.9, 0.0, -1.0], [5.05, 0.0, -1.0], [2.9, 0.0, 1.0], [5.05, 0.0, 1.0]]}
## The front slope for solar panels: height and depth of the eaves line, rise a metre, slope length
const SLOPE := {"sa": [5.0, -0.42, 0.6, 3.6], "d": [5.02, -0.5, 0.56, 3.6], "dq": [5.02, -0.5, 0.56, 3.6], "d4": [5.02, -0.5, 0.56, 3.6], "a": [5.08, 0.0, 0.6625, 4.5], "b": [5.08, -0.95, 0.7, 4.4], "b2": [5.08, -0.95, 0.64, 4.4], "c": [5.05, 0.0, 0.61, 3.9], "e": [5.05, 0.0, 0.52, 4.0], "f": [5.08, -0.9, 0.6, 4.4]}
const SIGNS := ["CONVENIENCE STORE", "HAIR STUDIO", "CHEMIST", "HOT FOOD", "FUNERAL DIRECTORS", "FOOD & WINE"]
const SIGN_COL := ["#1d2f6b", "#30343a", "#f2f2ee", "#3a2010", "#d9d2bd", "#f4ead0"]

static var _mesh := {}          # model -> [Mesh, its AABB]
static var _arr := {}           # model -> its arrays, kept: asking the mesh for them reads them back off the graphics card, and every worker and frame waits for that
static var _mat: ShaderMaterial
static var _skip := {}
static var _floors := {}        # front middle -> floor height
static var _lock := Mutex.new()        # skipped() is asked by several tile workers


## A house by the rule on a street that has not been switched on. (r[12] = its street, empty for the surveyed ones)
static func off(r: Array) -> bool:
	return r[12] != "" and not HOO_WIDE and r[12] not in WIDE


## True for a building whose first mapped point is p0 when a model here stands in its place.
static func skipped(p0: Vector2) -> bool:
	if p0.x < 1000.0 or p0.x > 3000.0 or p0.y < -5000.0 or p0.y > -3000.0:
		return false
	_lock.lock()
	if _skip.is_empty():
		var s := {}
		for k: String in Data.HOUSES:
			for r: Array in Data.HOUSES[k]:
				if not off(r):
					s[Vector2i(r[0], r[1])] = true
		_skip = s
	_lock.unlock()
	return _skip.has(Vector2i(roundi(p0.x * 10.0), roundi(p0.y * 10.0)))


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	return [_tile.bind(key)] if Data.HOUSES.has(key) else []


## Floor height of one house of the table, from the ground as it is drawn: that along its front, but no more than the
## footings reach over the lowest ground round it. Kept, so that the house and its front garden (lm_sv_hoo_fronts.gd)
## agree whichever is made first.
static func floor_y(r: Array) -> float:
	var id := Vector2(r[3], r[4])
	_lock.lock()
	var known: float = _floors.get(id, NAN)
	_lock.unlock()
	if not is_nan(known):
		return known
	var n := Vector2(r[5], r[6])
	var t := Vector2(n.y, -n.x)
	var hi := -INF
	var lo := INF
	for k in 5:
		var q := id + t * float(r[7]) * (k * 0.25 - 0.5) + n * 0.7
		var back := q - n * (float(r[8]) + 0.7)
		var g := Seam.ground(q.x, q.y)
		hi = maxf(hi, g)
		lo = minf(lo, minf(g, Seam.ground(back.x, back.y)))
	# (a front more than a hand under the ground would bury the doors: such a house gets a plinth below, see _tile())
	var y := maxf(minf(hi - 0.05, lo + 1.4), hi - 0.2)
	_lock.lock()
	_floors[id] = y
	_lock.unlock()
	return y


## The same for the house of the outline that starts at p0 (tenths of a metre); where two houses share an outline, the
## one nearest to by. NAN when there is none.
static func floor_of(p0: Vector2i, by: Vector2) -> float:
	var key := "%d_%d" % [floori(p0.x / 10000.0), floori(p0.y / 10000.0)]
	var best: Array = []
	for k: String in ([key] if Data.HOUSES.has(key) else []) + Data.HOUSES.keys():
		for r: Array in Data.HOUSES[k]:
			if r[0] == p0.x and r[1] == p0.y and (best.is_empty() or Vector2(r[3], r[4]).distance_to(by) < Vector2(best[3], best[4]).distance_to(by)):
				best = r
		if not best.is_empty():
			return floor_y(best)
	return NAN


static func _load() -> void:
	if not _mesh.is_empty():
		return
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/sv_hoo_house.gdshader")
	_mat.set_shader_parameter("brick_tex", load("res://assets/tex/Bricks097/col.jpg"))
	_mat.set_shader_parameter("brick_nrm", load("res://assets/tex/Bricks097/nrm.jpg"))
	_mat.set_shader_parameter("brick_mean", Color(Landmarks.TEX_MEAN["Bricks097"]))
	_mat.set_shader_parameter("stone_tex", load("res://assets/tex/castle_wall_slates/col.jpg"))
	_mat.set_shader_parameter("stone_mean", Color(Landmarks.TEX_MEAN["castle_wall_slates"]))
	var kinds := {"ch_brick_old": 0.0, "ch_tile": 1.0, "tint_hung": 2.0, "glass": 3.0, "tint_paint": 4.0}
	for file: String in ["sv_hoo_houses", "sv_hoo_special"]:
		_load_file(file, kinds)


static func _load_file(file: String, kinds: Dictionary) -> void:
	var ps: PackedScene = load("res://assets/models/%s.glb" % file)
	if ps == null:
		push_warning("LmSvHooKnights: %s.glb did not load" % file)
		return
	var inst := ps.instantiate()
	var at := -1
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		# one surface a model: the material key becomes UV.y
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var ix := PackedInt32Array()
		at += 1
		var got := MeshArrays.of(file, at, mi.mesh)
		for s in mi.mesh.get_surface_count():
			var a: Array = got[s]
			var src := mi.mesh.surface_get_material(s)
			var kind: float = 5.0 if mi.name.begins_with("tread") else kinds.get(src.resource_name if src else "", 4.0)
			var base := v.size()
			v.append_array(a[Mesh.ARRAY_VERTEX])
			n.append_array(a[Mesh.ARRAY_NORMAL])
			for q: Vector2 in a[Mesh.ARRAY_TEX_UV]:
				uv.append(Vector2(q.x, kind))
			for i: int in a[Mesh.ARRAY_INDEX]:
				ix.append(base + i)
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = ix
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, _mat)
		_mesh[String(mi.name)] = am
		_arr[String(mi.name)] = arr
		Landmarks.pace(400.0)
	inst.free()
	MeshArrays.done(file)


## Lanterns by the front doors that no street lamp lights (away: distance of a point to the nearest lamp), as lamp heads
## for DayNight: [place, axis, length, width, reach, strength].
static func door_lamps(key: String, away: Callable) -> Array:
	var out := []
	for r: Array in Data.HOUSES.get(key, []):
		var type: String = SPECIAL.get(Vector2i(r[0], r[1]), (r[2] as String).trim_suffix("_m"))
		var doors: Array = DOORS.get(type, [])
		if doors.is_empty() or off(r):
			continue
		var n := Vector2(r[5], r[6])
		var t := Vector2(n.y, -n.x)
		var m := Vector2(r[3], r[4])
		if away.call(m + n * 6.0) < 20.0:
			continue
		var seed := fposmod(r[0] * 0.137 + r[1] * 0.071, 1.0)
		var d: Array = doors[int(seed * 7.0) % doors.size()]
		var mir := -1.0 if (r[2] as String).ends_with("_m") else 1.0
		var x: float = d[0] * mir * float(r[7]) / (MODEL[type][0] if MODEL.has(type) else float(r[7]))
		var ahead := 0.14 - float(d[1])
		for op: String in (r[10] as String).get_slice(";", 8).split(" ", false):
			if op.substr(0, 1) in ["g", "b"] and not op.contains("=") and type != "g":
				ahead = 1.4 - float(d[1])           # a porch: its lantern is outside
		var p := m + t * x + n * ahead
		if d.size() > 2:
			p = m + t * float(d[2]) * (float(r[7]) * 0.5 + 0.14) - n * float(d[0])
		var hi := -INF
		for k in 5:
			var q := m + t * float(r[7]) * (k * 0.25 - 0.5) + n * 0.7
			hi = maxf(hi, Seam.ground(q.x, q.y))
		out.append([Vector3(p.x, hi + 2.3, p.y), t, 0.2, 0.16, 18.0, 0.9])
	return out


## The same under the canopy of the shop parade, x metres from its middle.
static func shop_lamp(x: float) -> Array:
	for r: Array in Data.HOUSES["1_-4"]:
		if r[2] == "p":
			var n := Vector2(r[5], r[6])
			var t := Vector2(n.y, -n.x)
			var m := Vector2(r[3], r[4])
			var p := m + t * x + n * 0.8
			# (close under the canopy, which is 3.1 m over the shop floor: lower it hung in front of the names)
			return [Vector3(p.x, floor_y(r) + 3.09, p.y), t, 1.2, 0.12, 16.0, 0.8]
	return [Vector3.ZERO, Vector2.RIGHT, 0.0, 0.0, 1.0, 0.0]


## [name, transform, custom, colour] added to the block it stands in.
static func _put(cells: Dictionary, nm: String, xf: Transform3D, cu: Color, co: Color) -> void:
	var c := Vector2i(floori(xf.origin.x / CELL), floori(xf.origin.z / CELL))
	if not cells.has(c):
		cells[c] = {}
	if not cells[c].has(nm):
		cells[c][nm] = []
	cells[c][nm].append([xf, cu, co])


static func _tile(key: String) -> Node3D:
	_load()
	var root := Node3D.new()
	root.name = "SvHooKnights_" + key
	var cells := {}
	var faces := PackedVector3Array()
	for r: Array in Data.HOUSES[key]:
		if off(r):
			continue
		if (r[10] as String).ends_with(";y") and ResourceLoader.exists("res://scripts/lm_sv_hoo_fronts.gd"):
			continue                # that script makes this garage
		var full: String = SPECIAL.get(Vector2i(r[0], r[1]), r[2])
		var type := full.trim_suffix("_m")
		var mir := -1.0 if full.ends_with("_m") else 1.0
		var size: Array = MODEL.get(type, [r[7], r[8]])
		var n := Vector2(r[5], r[6])
		var t := Vector2(n.y, -n.x)
		var o := Vector3(r[3], floor_y(r), r[4])
		var sx: float = r[7] / size[0]
		var sz: float = r[8] / size[1]
		var turn := Basis(Vector3(t.x, 0.0, t.y), Vector3.UP, Vector3(n.x, 0.0, n.y))
		var xf := Transform3D(turn * Basis.from_scale(Vector3(sx, 1.0, sz)), o)
		var lk := (r[10] as String).split(";")
		var rl := _pair(lk[0])
		var rr := _pair(lk[1])
		var seed := fposmod(r[0] * 0.137 + r[1] * 0.071, 1.0)
		var cu := Color(rl.x + 16.0 * rl.y, rr.x + 16.0 * rr.y, float(lk[2]) + 16.0 * float(lk[3]), seed)
		var opts := {}
		for op: String in lk[8].split(" ", false):
			if op.contains("="):
				opts[op.get_slice("=", 0)] = op.get_slice("=", 1)
		var co := Color(float(lk[4]) + 16.0 * float(lk[5]), float(lk[6]) + 16.0 * float(lk[7]), r[7], float(opts.get("sp", "0")) / sx)
		if type != "out":
			_put(cells, full, xf, cu, co)
			_plinth(cells, r, Transform3D(turn, o), cu, co)
		# the same look for a part wholly on one side
		var side := func(right: bool) -> Array:
			var a := rr if right else rl
			var k := 1 if right else 0
			var tl := a.x + 16.0 * a.y
			return [Color(tl, tl, float(lk[2 + k]) * 17.0, seed), Color(float(lk[4 + k]) * 17.0, float(lk[6 + k]) * 17.0, 1.0, 0.0)]
		for op: String in lk[8].split(" ", false):
			if not op.contains("="):
				_part(cells, type, op, mir, xf, size, side)
		var flat_at := Transform3D(turn, o)
		if CHIM.has(type):
			var places := PackedFloat32Array()
			if opts.has("ch"):
				for q: String in (opts.ch as String).split(",", false):
					places.append(float(q))
			else:
				for q: float in CHIM[type][0]:
					places.append(q * mir * sx)
			for q in places:
				var c2: Array = side.call(q > 0.0)
				_put(cells, "chim", flat_at.translated_local(Vector3(q, CHIM[type][2], CHIM[type][1] * sz)), c2[0], c2[1])
		if opts.has("r") and SLOPE.has(type):
			var sl: Array = SLOPE[type]
			var ang := atan(sl[2])
			for q: String in (opts.r as String).split(",", false):
				var c2: Array = side.call(float(q) > 0.0)
				_put(cells, "rlight", flat_at * Transform3D(Basis(Vector3.RIGHT, ang), Vector3(float(q), sl[0] + 1.7 * sin(ang) + 0.09, sl[1] - 1.7 * cos(ang))), c2[0], c2[1])
		_doors(cells, flat_at, type, mir, sx, lk[8], r[11], side)
		for a: Array in r[11]:
			_addition(cells, faces, a, flat_at, size[0] * sx * 0.5, side)
		if type == "out":
			continue
		if type == "p":
			_solid(faces, Transform3D(turn, o + turn * Vector3(-4.45, 0.0, 0.0)), 17.25, 7.9, 9.0)
			_solid(faces, Transform3D(turn, o + turn * Vector3(17.25, 0.0, 0.0)), 4.45, 17.7, 3.3)
			_signs(root, xf)
		else:
			_solid(faces, Transform3D(turn, o), r[7] * 0.5, r[8], TOP.get(type, 6.0))
	for c: Vector2i in cells:
		var mid := Vector3((c.x + 0.5) * CELL, 20.0, (c.y + 0.5) * CELL)
		var box := AABB()
		var first := true
		for nm: String in cells[c]:
			if not _mesh.has(nm):
				continue
			for it: Array in cells[c][nm]:
				var b: AABB = Transform3D(Basis(), -mid) * (it[0] as Transform3D) * (_mesh[nm] as Mesh).get_aabb()
				box = b if first else box.merge(b)
				first = false
		for kind: String in ["near", "far", "shade"]:
			var am := _merge(cells[c], mid, kind)
			if am == null:
				continue
			var mi := MeshInstance3D.new()
			mi.name = "%s_%d_%d" % [kind, c.x, c.y]
			mi.mesh = am
			mi.position = mid
			# one box for everything in the block, so near and far swap at the same distance
			mi.custom_aabb = box
			mi.visibility_range_begin = NEAR_M if kind == "far" else 0.0
			mi.visibility_range_end = FAR_M if kind == "far" else NEAR_M
			# the plain models throw the shadows
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if kind == "shade" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			Landmarks.pace(400.0)
	Landmarks.pace(cells.size() * 400.0)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	body.add_child(cs)
	root.add_child(body)
	return root


## All models of a block in one mesh. COLOR = left roof + 16 * left hung, right roof + 16 * right hung, left brick + 16 *
## right brick (of 255), seed; CUSTOM0 = left door + 16 * right door, left frames + 16 * right frames (of 255);
## UV2 = place on the model's front, x from where its right half begins, y from its floor.
static func _merge(parts: Dictionary, mid: Vector3, kind: String) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var co := PackedColorArray()
	var cu := PackedInt32Array()
	var ix := PackedInt32Array()
	for nm: String in parts:
		if not _mesh.has(nm):
			continue
		var mesh: ArrayMesh = _mesh[nm if kind == "near" else nm + "_far"]
		var arr: Array = _arr[nm if kind == "near" else nm + "_far"]
		var mv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var mix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var at := PackedVector2Array()
		for p in mv:
			at.append(Vector2(p.x, p.y))
		var c := mesh.get_aabb().get_center()
		for it: Array in parts[nm]:
			var xf: Transform3D = it[0]
			xf.origin -= mid
			var base := v.size()
			if kind == "shade":
				# a little inside the walls, or it would darken them
				if nm == "tread":
					continue
				var b := xf.basis * 0.985
				xf = Transform3D(b, xf * c - b * c)
			v.append_array(xf * mv)
			for i in mix:
				ix.append(base + i)
			if kind == "shade":
				continue
			n.append_array(Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * (arr[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			uv.append_array(arr[Mesh.ARRAY_TEX_UV])
			var cust: Color = it[1]
			var inst: Color = it[2]
			if nm == "tread" or absf(inst.a) > 0.0001:
				var tall := xf.basis.y.length() if nm == "tread" else 1.0
				for p in at:
					uv2.append(Vector2(p.x - inst.a, p.y * tall))
			else:
				uv2.append_array(at)
			var cs := PackedColorArray()
			cs.resize(mv.size())
			cs.fill(Color(cust.r / 255.0, cust.g / 255.0, cust.b / 255.0, cust.a))
			co.append_array(cs)
			var ds := PackedInt32Array()
			ds.resize(mv.size())
			ds.fill(clampi(roundi(inst.r), 0, 255) | (clampi(roundi(inst.g), 0, 255) << 8))
			cu.append_array(ds)
	if v.is_empty():
		return null
	var out := ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = ix
	if kind == "shade":
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var plain := StandardMaterial3D.new()
		out.surface_set_material(0, plain)
		return out
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = co
	a[Mesh.ARRAY_CUSTOM0] = cu.to_byte_array()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	out.surface_set_material(0, _mat)
	return out


## Brickwork under a house whose floor stands higher over the lowest ground at its walls than its own footings reach.
static func _plinth(cells: Dictionary, r: Array, at: Transform3D, cu: Color, co: Color) -> void:
	var lo := 0.0
	for k in 5:
		for b in 3:
			lo = minf(lo, _low(at, float(r[7]) * (k * 0.25 - 0.5), -float(r[8]) * b * 0.5))
	if lo > -1.4:
		return
	_put(cells, "tread", at * Transform3D(Basis.from_scale(Vector3(float(r[7]) - 0.1, 0.3 - 1.0 - lo, float(r[8]) - 0.1)), Vector3(0.0, -1.0, 0.05 - float(r[8]))), cu, co)


## The ground under a point given from the middle of a house front, in metres above its floor.
static func _low(at: Transform3D, x: float, z: float) -> float:
	var p := at * Vector3(x, 0.0, z)
	return Seam.ground(p.x, p.z) - at.origin.y


## Steps from a door sill down to the ground in front of it.
static func _steps(cells: Dictionary, at: Transform3D, x: float, z: float, lk: Array, wide := 1.15) -> void:
	var top := 0.1
	var z1 := z
	for i in 10:
		var deep := 0.8 if i == 0 else 0.3
		var g := _low(at, x, z1 + deep)
		if top < g + 0.05:
			return
		var tall := top - minf(g, _low(at, x, z1)) + 0.35
		_put(cells, "tread", at * Transform3D(Basis.from_scale(Vector3(wide, tall, deep)), Vector3(x, top, z1)), lk[0], lk[1])
		z1 += deep
		top -= 0.175


## Steps at the doors of the type itself, but for those an addition or a new face covers.
static func _doors(cells: Dictionary, at: Transform3D, type: String, mir: float, sx: float, ops: String, adds: Array, side: Callable) -> void:
	for d: Array in DOORS.get(type, []):
		if d.size() > 2:
			# in an end wall
			if type == "sb" and d[2] < 0.0:
				# the ground falls away along this end: one level path on a low brick base past both doors; the garden path (lm_sv_hoo_fronts.gd) climbs evenly to it
				if d == DOORS[type][0]:
					var half: float = MODEL[type][0] * sx * 0.5
					var lo := 0.0
					for i in 5:
						lo = minf(lo, minf(_low(at, -half - 1.25, -1.6 * i), _low(at, -half, -1.6 * i)))
					var l: Array = side.call(false)
					_put(cells, "tread", at * Transform3D(Basis.from_scale(Vector3(1.3, 0.1 - lo + 0.3, 6.6)), Vector3(-half - 0.65, 0.1, -6.4)), l[0], l[1])
				continue
			_steps(cells, at * Transform3D(Basis(Vector3.UP, float(d[2]) * PI * 0.5), Vector3(float(d[2]) * MODEL[type][0] * sx * 0.5, 0.0, 0.0)),
				float(d[0]) * float(d[2]), 0.0, side.call(d[2] > 0.0))
			continue
		var x: float = d[0] * mir * sx
		var z: float = -d[1]
		var covered := false
		for a: Array in adds:
			if (a[0] == "patch" or (a[0] as String).begins_with("annex")) and a[3] < 0.0 and x > a[1] and x < a[2]:
				covered = true
		if covered:
			continue
		for op in ops.split(" ", false):
			if op.substr(0, 1) in ["g", "b"] and type != "g" and not op.contains("="):
				var pp: Array = PORCH.get(type, [])
				if pp.is_empty():
					continue
				var px: float = 0.0 if op.substr(1, 1) == "C" else (pp[1] if (op.substr(1, 1) == "R") == (mir > 0.0) else pp[0]) * mir * sx
				if absf(px - x) < 1.6:
					z += 1.22 if op.begins_with("g") else 1.3
					break
		_steps(cells, at, x, z, side.call(x > 0.0))


## One entry of the additions: [kind, left, right, front, back, thing in its front, things given by hand].
static func _addition(cells: Dictionary, faces: PackedVector3Array, a: Array, house: Transform3D, half: float, side: Callable) -> void:
	var kind: String = a[0]
	var w: float = a[2] - a[1]
	var d: float = maxf(a[4] - a[3], 0.05)
	var mid: float = (a[1] + a[2]) * 0.5
	var at := house.translated_local(Vector3(mid, 0.0, -a[3]))
	var lk: Array = side.call(mid > 0.0)
	var cu: Color = lk[0]
	var co: Color = lk[1]
	var things: PackedStringArray = (a[6] as String).split(" ", false)
	var garage: bool = a[5] == 1
	for s in things:
		var v := float(s.substr(1))
		match s.substr(0, 1):
			"b": cu.b = v * 17.0
			"t":
				cu.r = v * 17.0
				cu.g = v * 17.0
			"f": co.g = v * 17.0
			"g": garage = true
	if kind in ["endL", "endR"]:
		var s := 1.0 if kind == "endR" else -1.0
		at = house * Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * half, 0.0, 0.0))
	elif garage and kind in ["annex_flat", "annex_hip", "annex_gab", "annex_gaf"]:
		# a garage floor lies at the ground in front of its door, not at the floor of the house
		at.origin.y += clampf(maxf(_low(at, 0.0, 0.4), maxf(_low(at, -w * 0.4, 0.4), _low(at, w * 0.4, 0.4))), -1.1, 0.6 if half > 0.0 else 3.0)
	if kind.begins_with("annex") or kind in ["patch", "upatch", "hpan", "hpanu"]:
		var nm := kind
		var right := mid > 0.0
		if kind in ["annex_dx", "annex_dxh", "annex_bend", "annex_side"] and not right:
			nm += "_m"
		_put(cells, nm, at * Transform3D(Basis.from_scale(Vector3(w, 1.0, 1.0 if kind in ["hpan", "hpanu"] else d))), cu, co)
		if kind in ["annex_flat", "annex_hip", "annex_two", "annex_lean", "annex_gab", "annex_gx", "annex_half", "annex_gaf", "annex_dx", "annex_dxh", "annex_side", "annex_fall"]:
			_solid(faces, at, w * 0.5, d, 5.2 if kind in ["annex_two", "annex_gx", "annex_half", "annex_dx", "annex_dxh"] else 3.0)
	var front := at.translated_local(Vector3(0.0, 0.0, 0.01))
	if a[5] == 1:
		_put(cells, "gdoor", front.translated_local(Vector3(0.0, 0.05, 0.0)), cu, Color(0.0, co.g, 1.0, 0.0))
	elif a[5] == 2:
		_put(cells, "win", front.translated_local(Vector3(0.0, 1.0, 0.0)), cu, co)
	if kind == "annex_two" and not (a[6] as String).contains("W"):
		_put(cells, "win", front.translated_local(Vector3(0.0, 3.55, 0.0)), cu, co)
	for s in things:
		var c := s.substr(1).split("/")
		var x := float(c[0]) - (0.0 if kind in ["endL", "endR"] else w * 0.5)
		if kind == "endL":
			x = -x                  # metres back from the front corner at either end
		var here := front.translated_local(Vector3(x, 0.0, 0.0))
		var wide := float(c[1]) if c.size() > 1 else 1.3
		match s.substr(0, 1):
			"g":
				var gw := float(c[2]) if c.size() > 2 else 2.2
				_put(cells, "gdoor", here * Transform3D(Basis.from_scale(Vector3(gw / 2.2, 1.0, 1.0)), Vector3(0.0, 0.05, 0.0)), cu, Color((float(c[1]) if c.size() > 1 else 0.0) * 17.0, co.g, 1.0, 0.0))
			"w":
				_put(cells, "win", here * Transform3D(Basis.from_scale(Vector3(wide / 1.3, 1.1, 1.0)), Vector3(0.0, 0.92, 0.0)), cu, co)
			"W":
				if kind in ["annex_dx", "annex_dxh"]:
					_put(cells, "hwin", here * Transform3D(Basis.from_scale(Vector3(wide / 1.3, 1.0, 1.0)), Vector3(0.0, 3.47, 0.0)), cu, co)
				else:
					_put(cells, "win", here * Transform3D(Basis.from_scale(Vector3(wide / 1.3, 1.1, 1.0)), Vector3(0.0, 3.5, 0.0)), cu, co)
			"D":
				_put(cells, "win", here * Transform3D(Basis.from_scale(Vector3(wide / 1.3, 1.0, 1.0)), Vector3(0.0, 3.2, -0.06 * d)), cu, co)
			"d":
				_put(cells, "pdoor", here, cu, Color(float(c[1]) * 17.0, co.g, 1.0, 0.0) if c.size() > 1 else co)
				if a[4] > a[3] + 0.03 and half > 0.0:
					_steps(cells, house, mid + x, -a[3], lk)
			"y":
				_put(cells, "bay", here * Transform3D(Basis.from_scale(Vector3(wide / 2.1, 1.0, 1.0))), cu, co)
			"h":
				_put(cells, "hood", here * Transform3D(Basis.from_scale(Vector3(wide * 0.5, 1.0, 1.0))), cu, co)
			"c":
				_put(cells, "canopy", here * Transform3D(Basis.from_scale(Vector3(wide / 2.2, 1.0, 0.7))), cu, co)
			"a":
				_put(cells, "awning", here * Transform3D(Basis.from_scale(Vector3(wide, 1.0, 1.0))), cu, co)
			"r":
				var ang := atan(0.72 / (d + 0.1))
				_put(cells, "rlight", at * Transform3D(Basis(Vector3.RIGHT, ang) * Basis.from_scale(Vector3(wide / 0.84, 1.0, 0.8)), Vector3(x, 2.79, -d * 0.52)), cu, co)
			"e":
				var out := signf(mid)
				_put(cells, "bay", at * Transform3D(Basis(Vector3.UP, out * PI * 0.5) * Basis.from_scale(Vector3(wide / 2.1, 1.0, 1.0)), Vector3(out * w * 0.5, 0.0, -float(c[0]))), cu, co)


## "3" or "0/9": roof tiles and what hangs on the upper walls.
static func _pair(s: String) -> Vector2:
	var p := s.split("/")
	return Vector2(float(p[0]), float(p[p.size() - 1]))


static func _part(cells: Dictionary, type: String, op: String, mir: float, xf: Transform3D, size: Array, side: Callable) -> void:
	var k := op.substr(0, 1)
	var at := op.substr(1, 1)
	var given := float(op.substr(2)) if op.length() > 2 else 0.0
	if k in ["f", "2"]:
		return
	var right := at == "R"
	var h: float = size[0] * 0.5
	if k == "u":
		# small upstairs window at the outer end of a hung front
		var su: Array = side.call(right)
		_put(cells, "hwin", xf * Transform3D(Basis.from_scale(Vector3(0.85, 1.0, 1.0)), Vector3(5.55 if right else -5.55, 3.47, 0.0)), su[0], su[1])
		return
	if type == "g" and k in ["g", "b"]:
		var sg: Array = side.call(true)
		_put(cells, "gporch_w" if k == "g" else "gporch_b", xf, sg[0], sg[1])
		return
	if k == "s":
		if not SLOPE.has(type):
			return
		var sl: Array = SLOPE[type]
		var ang := atan(sl[2])
		var hipped := type in ["d", "dq", "e"]
		var along: float = (0.42 if right else -0.42) * h * (0.72 if hipped else 1.0)
		var m: float = sl[3] * 0.5
		var pos := Vector3(along, sl[0] + m * sin(ang) + 0.1, sl[1] - m * cos(ang))
		var lk: Array = side.call(right)
		_put(cells, "solar", xf * Transform3D(Basis(Vector3.RIGHT, ang) * Basis.from_scale(Vector3(minf(4.6, h * (0.5 if hipped else 0.62)), 1.0, sl[3] * 0.62)), pos), lk[0], lk[1])
		return
	if not PORCH.has(type):
		return
	var pp: Array = PORCH[type]
	# L and R are as seen from the street; a mirrored model has its own left at the right
	var own_right := right if mir > 0.0 else not right
	var x: float = (pp[2] if at == "C" else pp[1] if own_right else pp[0]) * mir
	var z: float = pp[5] if own_right and at != "C" else pp[4]
	var wide: float = pp[3] if at == "C" else 1.9
	var lk: Array = side.call(x > 0.0)
	if k == "p":
		var x0 := -h
		var x1 := h
		if at == "L": x1 = 0.0
		if at == "R": x0 = 0.0
		if type == "b2":
			x0 = 2.0 if mir > 0.0 else -h
			x1 = h if mir > 0.0 else -2.0
		_put(cells, "pent", xf * Transform3D(Basis.from_scale(Vector3(x1 - x0, 1.0, 1.0)), Vector3((x0 + x1) * 0.5, 0.0, pp[4])), lk[0], lk[1])
		return
	var nm: String = {"h": "hood", "g": "glazed", "b": "brick", "c": "canopy", "q": "gabhood"}.get(k, "")
	if nm == "":
		return
	var sw := wide * 0.5
	if given > 0.0:
		sw = given * 0.5
	if type == "a" and k == "g" and at != "C":
		x *= 1.5                # two porches side by side
	if nm != "hood":
		sw = minf(sw, 1.45)
	_put(cells, nm, xf * Transform3D(Basis.from_scale(Vector3(sw, 1.0, 1.0)), Vector3(x, 0.0, z)), lk[0], lk[1])


## Four walls and a top, from the front line back.
static func _solid(faces: PackedVector3Array, at: Transform3D, hw: float, d: float, top: float) -> void:
	var p := [Vector3(-hw, -1.5, 0), Vector3(hw, -1.5, 0), Vector3(hw, -1.5, -d), Vector3(-hw, -1.5, -d)]
	var up := Vector3(0, top + 1.5, 0)
	for k in 4:
		var a: Vector3 = at * (p[k] as Vector3)
		var b: Vector3 = at * (p[(k + 1) % 4] as Vector3)
		faces.append_array(PackedVector3Array([a, b, b + up, a, b + up, a + up]))
	var q: Array = p.map(func(v: Vector3) -> Vector3: return at * v + up)
	faces.append_array(PackedVector3Array([q[0], q[1], q[2], q[0], q[2], q[3]]))


## Shop names: trade words only, in real text.
static func _signs(root: Node3D, xf: Transform3D) -> void:
	for i in SIGNS.size() + 1:
		var l := Label3D.new()
		l.text = SIGNS[i] if i < SIGNS.size() else "FISH & CHIPS"
		l.font_size = 48
		l.outline_size = 0
		l.pixel_size = minf(0.34 / 34.5, 4.6 / (l.text.length() * 32.0))
		l.modulate = Color(SIGN_COL[i] if i < SIGN_COL.size() else "#f4ead0") * Color(0.9, 0.9, 0.9)
		l.shaded = i == 4             # the closed shop has a dark sign at night, the others are lit from behind
		l.double_sided = false
		l.visibility_range_end = 140.0
		var x := -21.7 + 5.75 * (i + 0.5) if i < SIGNS.size() else 17.45
		l.transform = Transform3D(xf.basis.orthonormalized(), xf * Vector3(x, 2.82 if i < SIGNS.size() else 2.72, -0.1 if i < SIGNS.size() else 0.08))
		root.add_child(l)