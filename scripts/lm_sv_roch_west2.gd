class_name LmSvRochWest2
## Rochester High Street, second quarter: from the barber's and the bookshop to the coffee house, College Yard and Chertsey's
## Gate, with the open space of the piers. Corrected against a Street View survey (Dec 2026; looked at only, nothing copied).
## Models: tools/blender/lm_sv_w2_upper.py (sx_castle, sx_guild, sx_upfar: the kit and materials of LmRochB) and
## lm_sv_w2_lower.py (the other sx_*.glb: the kit and materials of LmRochC). Inn, pub, lane and street names are the
## long-standing ones; every shop has a trade word or an invented name.
##
## HOW IT JOINS (after LmSvRochWest)
##   main.gd, _job(), straight after LmSvRochWest.apply(...):
##       LmSvRochWest2.apply(res, data if data is Array else [], key)
##   main.gd, where t.heads is set: add  + LmSvRochWest2.lamp_heads(key)
##   landmark_sets.gd: LmSvRochWest2.SKIP in the list of skipped(); in factories(), after LmSvRochWest's line:
##       out.append_array(LmSvRochWest2.factories(key))
##   lm_roch_b.gd: MODELS is empty (its last entry, rb_guild, is drawn here)
##   lm_roch_c.gd: factories() only calls _materials() and returns []; both lists in lamp_heads() are empty. The file stays: its
##       materials, outlines (RINGS) and paving (APRONS) are used here and by LmRochD
##   lm_sv_roch_west.gd factories(): without the "sw_castle" entry
##   and `--import` for the sx_*.glb files. sw_tree.glb comes with LmSvRochWest.

## First point of each mapped outline these models replace. All are in LmRochB.SKIP and LmRochC.SKIP as well.
const SKIP: Array[Vector2] = [
	Vector2(-1894.4, -87.6),    # barber (on the line between the two halves)
	Vector2(-1890.5, -81.8),    # blue curio shop
	Vector2(-1898.4, -69.3),    # pale pink shop
	Vector2(-1885.6, -73.7),    # grey office
	Vector2(-1883.3, -69.3),    # hairdresser
	Vector2(-1888.1, -50.5),    # timber house
	Vector2(-1885.3, -52.4),    # white weatherboard cafe
	Vector2(-1868.0, -88.8),    # bookshop (on the line between the two halves)
	Vector2(-1879.1, -76.8),    # columned front
	Vector2(-1872.3, -70.3),    # 1928 range
	Vector2(-1852.0, -34.9),    # corner pub, George Lane
	Vector2(-1846.1, -28.6),    # antiques; the stone cafe, navy front and red bay-window house have no outline of their own
	Vector2(-1841.6, -17.1),    # balcony house
	Vector2(-1839.7, -13.4),    # low restaurant
	Vector2(-1883.4, -45.0),    # No. 36
	Vector2(-1866.9, -38.2),    # florist, one storey
	Vector2(-1885.6, -26.1),    # carved bank
	Vector2(-1862.5, -30.7),    # painted arches
	Vector2(-1854.3, -19.2),    # weatherboards with the navy shop
	Vector2(-1851.9, -14.8),    # weatherboard gable, and the orange house beside it
	Vector2(-1837.5, 6.5),      # The Jolly Knight
	Vector2(-1848.3, 12.9),     # The King's Head
	Vector2(-1829.6, 1.5),      # cellar bar
	Vector2(-1824.8, 13.6),     # wine merchant
	Vector2(-1823.1, 16.4),     # fishmonger
	Vector2(-1814.8, 37.9),     # coffee house
	Vector2(-1826.0, 37.1),     # tea house (model unchanged)
	Vector2(-1830.5, 56.3),     # brick pair with curved gables
	Vector2(-1814.3, 60.6),     # drapers (model unchanged). LmSvRochEast lists the same point: its bank shares it
	Vector2(-1836.6, 44.2),     # College Yard, tall brown brick house (new here)
	Vector2(-1841.8, 48.0),     # its narrow end by the church tower (new here)
]
const TILES := {"-2_-1": ["sx_george", "sx_balcony", "sx_no36", "sx_boards"], "-2_0": ["sx_pubs", "sx_row", "sx_gate"]}

## Wall collision. The names point into LmRochC.RINGS: the mapped outlines, as before. New is only the ring that closes the recess
## of the old stone arch, now that the stone cafe stands on the street line like its neighbours.
const WALLS := {"sx_balcony": "bistro", "sx_no36": "castle", "sx_boards": "boards", "sx_pubs": "pubs", "sx_row": "row", "sx_gate": "gate"}
const GEORGE := [
	["George Lane corner", 5.5, 17.5, -1852.0, -34.9, -1857.2, -44.1, -1834.3, -58.6, -1829.1, -49.7],
	["Antiques", 5.5, 17.5, -1847.9, -27.5, -1852.0, -34.9, -1829.1, -49.7, -1824.5, -42.5],
	["Stone cafe and two fronts", 5.5, 17.5, -1847.9, -27.5, -1824.5, -42.5, -1822.3, -29.3, -1841.6, -17.1]]
## Bottom, top and outline of the upper buildings, as LmRochB and LmSvRochWest had them.
const CASTLE := [
	[6.8, 20.0, [-1894.4, -87.6, -1890.5, -81.8, -1901.3, -72.3, -1902.6, -74.0, -1905.2, -78.4]],
	[6.8, 19.0, [-1890.5, -81.8, -1888.1, -77.7, -1898.4, -69.3, -1901.3, -72.3]],
	[6.8, 19.0, [-1898.4, -69.3, -1888.1, -77.7, -1885.6, -73.7, -1895.7, -66.2, -1904.7, -58.5, -1907.2, -61.5]],
	[6.8, 16.0, [-1885.6, -73.7, -1883.7, -70.3, -1883.3, -69.3, -1890.4, -64.3, -1893.1, -62.5, -1902.0, -55.0, -1904.7, -58.5, -1895.7, -66.2]],
	[6.8, 16.0, [-1883.3, -69.3, -1881.0, -65.5, -1890.8, -58.6, -1891.5, -59.8, -1893.1, -62.5, -1890.4, -64.3]],
	[6.8, 14.0, [-1888.1, -50.5, -1889.3, -52.0, -1887.3, -53.4, -1890.8, -58.6, -1881.0, -65.5, -1876.9, -58.3, -1885.3, -52.4]],
	[6.8, 17.0, [-1885.3, -52.4, -1884.6, -51.1, -1887.6, -49.0, -1885.4, -45.6, -1884.5, -46.2, -1874.3, -52.9, -1876.9, -58.3]]]
const GUILD := [
	[5.0, 16.0, [-1868.0, -88.8, -1838.7, -102.3, -1831.7, -99.7, -1864.4, -84.0, -1879.1, -76.8, -1882.1, -81.9]],
	[6.0, 16.0, [-1879.1, -76.8, -1878.77, -76.3, -1877.69, -77.02, -1873.45, -70.62, -1874.53, -69.9, -1874.2, -69.4, -1872.3, -70.3, -1854.2, -80.0, -1856.1, -83.6, -1862.0, -80.0, -1864.4, -84.0]],
	[5.6, 16.0, [-1872.3, -70.3, -1863.3, -55.7, -1859.6, -49.6, -1840.7, -61.3, -1841.9, -64.3, -1838.1, -66.5, -1840.1, -70.0, -1843.0, -75.0, -1849.2, -71.4, -1854.2, -80.0]]]
const YARD := [
	[5.8, 16.0, [-1836.6, 44.2, -1841.8, 48.0, -1844.1, 50.1, -1838.9, 56.3, -1837.5, 55.2, -1836.3, 54.2, -1834.4, 57.7, -1831.8, 56.2, -1833.9, 52.3, -1832.9, 51.8, -1834.8, 48.5]]]
const COLUMN := [Vector3(-1877.47, 9.6, -74.88), Vector3(0.6, 3.6, 0.6)]      # the free-standing one of the columned front

## The open space: two rows of four piers (x, z) curving in to the way through, with a low wall between each pair.
const PIERS := {
	"-2_-1": [[-1850.6, -9.9], [-1849.35, -7.75], [-1848.85, -5.65], [-1849.2, -3.55]],
	"-2_0": [[-1843.8, 2.2], [-1845.4, 1.35], [-1847.2, 1.3], [-1849.1, 2.3]]}
## Pieces standing exactly at x, z and facing x, z, stretched along their length: the rows of LmRochD.PLACES "at". Those with a
## "free" distance after them stand only where walkers have that much room.
const PLACES := {
	"-2_-1": [
		["sw_tree", "at", -1851.3, -6.9, 1.0, 0.0, 1.42],
		["sw_tree", "at", -1851.3, -6.9, 0.2, 1.0, 1.34],
		["rs_cafe_set:#3f9a9a", "at", -1874.0, -54.6, 0.9, -0.43, 1.0, 0.5],
	],
	"-2_0": [
		["sw_tree", "at", -1846.6, 3.6, -0.4, 0.9, 1.45],
		["sw_tree", "at", -1846.6, 3.6, 1.0, 0.1, 1.36],
		["sw_tree", "at", -1860.8, 9.9, 0.3, 0.95, 1.05],        # behind the Jolly Knight, where the map has a tree
	]}
## Taken out of LmRochD's lists: its rough piers and low walls, and wall lanterns that hung across windows or signs the survey shows.
const DROP := {
	"-2_-1": {"rs_pier": [], "rs_lowwall": [],
		"rs_lantern_wall": [Vector2(-1866.3, -60.6), Vector2(-1861.4, -52.6), Vector2(-1888.1, -77.7), Vector2(-1883.5, -69.8), Vector2(-1874.9, -54.2), Vector2(-1882.9, -83.3)]},
	"-2_0": {"rs_pier": [], "rs_lowwall": []}}
## Pieces of LmRochD that stand at the kerb nearest to a point, changed for another at the same place: [piece, x, z, within, new
## piece]. The boards outside the corner pub and the gift shop said TEA ROOM; by the piers stands a finger post, not a lamp.
const SWAP := {
	"-2_-1": [["rs_board_tea", -1856.2, -40.8, 6.0, "rs_board_menu"], ["rs_board_tea", -1853.2, -18.8, 6.0, "rs_board_menu"]],
	"-2_0": [["rs_lantern_post", -1843.0, -1.6, 4.0, "sx_finger"]]}
## Arms of the finger post: [lettering, along, height, side].
const FINGERS := [["CASTLE", 0.52, 2.8, 1.0], ["CATHEDRAL", -0.52, 2.58, 1.0], ["CASTLE", 0.52, 2.8, -1.0], ["CATHEDRAL", -0.52, 2.58, -1.0]]
const PROP_RANGE := 420.0


static var _plan := {}
static var _lock := Mutex.new()


# ------------------------------------------------------------------------------------------------- worker thread

## After LmRochD.apply() and LmSvRochWest.apply(): takes the pieces of DROP out of LmRochD's plan and works out where mine stand.
static func apply(res: Dictionary, feats: Array, key: String) -> void:
	if not DROP.has(key):
		return
	LmRochD._lock.lock()
	var theirs: Dictionary = LmRochD._plan.get(key, {})
	LmRochD._lock.unlock()
	var dark := []
	var swapped := []
	if theirs.has("put"):
		var put: Dictionary = theirs.put
		for m: String in DROP[key]:
			var gone: Array = DROP[key][m]
			var keep := []
			if not gone.is_empty():
				for xf: Transform3D in put.get(m, []):
					var q := Vector2(xf.origin.x, xf.origin.z)
					if gone.all(func(p: Vector2) -> bool: return p.distance_to(q) > 0.6):
						keep.append(xf)
					else:
						dark.append(xf * Vector3(0, 0.75, 0.68))
			if keep.is_empty():
				put.erase(m)
			else:
				put[m] = keep
		for s: Array in SWAP[key]:
			var keep := []
			for xf: Transform3D in put.get(s[0], []):
				if Vector2(xf.origin.x, xf.origin.z).distance_to(Vector2(s[1], s[2])) > s[3]:
					keep.append(xf)
					continue
				if s[0] == "rs_lantern_post":
					dark.append(xf * Vector3(0, 3.95, 0))
				if String(s[4]).begins_with("sx_"):
					swapped.append([s[4], xf])
				else:
					put[s[4]] = put.get(s[4], []) + [xf]
			put[s[0]] = keep
			if keep.is_empty():
				put.erase(s[0])
	if res.has("heads") and not dark.is_empty():      # their light at night goes with them
		res.heads = (res.heads as Array).filter(func(h: Array) -> bool:
			return dark.all(func(c: Vector3) -> bool: return c.distance_to(h[0]) > 0.1))
	if key == "-2_0":                                 # LmRochD's one tree by the piers: two with real leaves stand there now
		var trees: PackedFloat32Array = res.trees
		for i in range(trees.size() - 5, -1, -5):
			if absf(trees[i] + 1847.7) < 0.05 and absf(trees[i + 1] - 3.1) < 0.05 or Vector2(trees[i], trees[i + 1]).distance_to(Vector2(-1860.8, 9.9)) < 0.5:
				trees = trees.slice(0, i) + trees.slice(i + 5)
		res.trees = trees
	var rings := LmRochD._rings(feats)
	var mine := {}
	for s: Array in swapped:
		LmRochD._add(mine, s[0], s[1])
	var left_out := []
	for row: Array in PLACES[key]:
		var xf = LmRochD._place(row, res, rings)
		if xf == null or row.size() > 7 and not LmRochD._free(res, rings, Vector2(row[2], row[3]), row[7]):
			left_out.append("%s %.1f %.1f" % [row[0], row[2], row[3]])
		else:
			if row[0] == "sw_tree":                     # _place() stretches along the length only: a tree grows all ways
				xf.basis = xf.basis * Basis.from_scale(Vector3(1, row[6], row[6]))
			LmRochD._add(mine, row[0], xf)
	var last := Vector2.INF
	var top := []
	for p: Array in PIERS[key]:
		var q := Vector2(p[0], p[1])
		if LmRochD._road(res, q)[0] < 0.45 or not LmRochD._free(res, rings, q, 0.5):
			left_out.append("pier %.1f %.1f" % [q.x, q.y])
			last = Vector2.INF
			continue
		top.append([q, LmRochD._top(res, q)])
	for i in top.size():
		var a: Vector2 = top[i][0]
		var b: Vector2 = top[mini(i + 1, top.size() - 1)][0] - (top[maxi(i - 1, 0)][0] as Vector2)
		LmRochD._add(mine, "sx_pier", Transform3D(Basis(Vector3.UP, atan2(-b.y, b.x)), Vector3(a.x, top[i][1], a.y)))
		if i > 0:
			var c: Vector2 = top[i - 1][0]
			var d := a - c
			var bs := Basis(Vector3.UP, atan2(-d.y, d.x)).scaled_local(Vector3((d.length() - 0.5) * 0.5, 1, 1))
			LmRochD._add(mine, "sx_pierwall", Transform3D(bs, Vector3((a.x + c.x) * 0.5, (float(top[i][1]) + float(top[i - 1][1])) * 0.5, (a.y + c.y) * 0.5)))
	_lock.lock()
	_plan[key] = {"put": mine, "left_out": left_out}
	_lock.unlock()


# ------------------------------------------------------------------------------------------------------- the nodes

## Nodes for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	if not TILES.has(key):
		return []
	LmRochA._materials()
	var out: Array = []
	for id: String in TILES[key]:
		out.append(_group.bind(id))
	if key == "-2_-1":
		var kept := {}
		out.append(_upper.bind("sx_castle", CASTLE, kept))
		out.append(_upper.bind("sx_guild", GUILD, kept))
	out.append(_street.bind(key))
	return out


## Lantern heads for DayNight's pooled night lights (the shape of tile_builder's `heads`), to be added to the tile's own.
static func lamp_heads(key: String) -> Array:
	return LmRochC.heads(DATA, TILES.get(key, []))


## A group of the lower street, near and far, with its lettering and walls.
static func _group(id: String) -> Node3D:
	var d: Dictionary = DATA[id]
	var root := LmRochA.pair(id, "Roch_" + id, d.origin, LmRochC.NEAR_M, LmRochC.FAR_M)
	for s: Array in d.signs:
		root.add_child(_lettering(s))
	var walls := []
	for r: Array in (GEORGE if id == "sx_george" else LmRochC.RINGS[WALLS[id]]):
		walls.append([r[1], r[2], r.slice(3)])
	if id == "sx_gate":
		walls.append_array(YARD)
	root.add_child(_walls(walls))
	return root


## A line of lettering as LmRochC._lettering(); a tenth value is the colour of a thin raised edge round the letters.
static func _lettering(s: Array) -> Label3D:
	var l := LmRochC._lettering(s)
	if s.size() > 9:
		l.outline_size = 7
		l.outline_modulate = Color(s[9])
	return l


## A model of the upper street with its far version (in sx_upfar.glb) and its walls, as LmRochB.tile_m2_m1().
static func _upper(file: String, walls: Array, kept: Dictionary) -> Node3D:
	var root := LmRochA.pair_in(file, "sx_upfar", LmRochB.ORIGIN, LmRochB.NEAR, LmRochB.FAR, kept)
	root.name = "Roch_" + file
	var body := _walls(walls)
	if file == "sx_guild":
		_box(body, Transform3D(Basis.IDENTITY, COLUMN[0]), COLUMN[1])
	root.add_child(body)
	return root


## Upright walls you cannot pass: [[bottom, top, [x, z, ...]], ...].
static func _walls(walls: Array) -> StaticBody3D:
	var faces := PackedVector3Array()
	for w: Array in walls:
		var ring: Array = w[2]
		var n := ring.size() / 2
		for i in n:
			var j := (i + 1) % n
			var a := Vector3(ring[i * 2], w[0], ring[i * 2 + 1])
			var b := Vector3(ring[j * 2], w[0], ring[j * 2 + 1])
			var up := Vector3(0, float(w[1]) - float(w[0]), 0)
			faces.append_array([a, b, b + up, a, b + up, a + up])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	var body := StaticBody3D.new()
	body.add_child(cs)
	return body


static func _box(body: StaticBody3D, xf: Transform3D, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size * Vector3(xf.basis.x.length(), 1, 1)
	cs.shape = bx
	cs.transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
	body.add_child(cs)


## The piers and low walls, the two trees and the tables.
static func _street(key: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Roch_sx_street"
	_lock.lock()
	var plan: Dictionary = _plan.get(key, {})
	_lock.unlock()
	if plan.is_empty():
		push_warning("LmSvRochWest2.apply() was not called for tile %s: no street parts there" % key)
		return root
	var body := StaticBody3D.new()
	for model: String in plan.put:
		var mine := model.begins_with("sx_")
		var mesh := LmRochD._model(model)
		if mesh == null:
			continue
		for xf: Transform3D in plan.put[model]:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.transform = xf
			mi.visibility_range_end = 900.0 if model == "sw_tree" else (PROP_RANGE if mine else 170.0)
			if not mine and model != "sw_tree":
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			if model == "sx_pier":
				_box(body, Transform3D(xf.basis, xf * Vector3(0, 1.4, 0)), Vector3(0.68, 3.0, 0.68))
			elif model == "sx_pierwall":
				_box(body, Transform3D(xf.basis, xf * Vector3(0, 0.4, 0)), Vector3(2.0, 0.95, 0.4))
			elif model == "sx_finger":
				_box(body, Transform3D(xf.basis, xf * Vector3(0, 1.4, 0)), Vector3(0.24, 3.0, 0.24))
				for f: Array in FINGERS:
					var at := xf * Vector3(f[1], f[2], 0.028 * f[3])
					var n := (xf.basis.z * float(f[3])).normalized()
					root.add_child(_lettering([f[0], at.x, at.y, at.z, n.x, n.z, 0.09, "#e8e6de", 0.78]))
	root.add_child(body)
	return root


# Written by tools/blender/lm_sv_w2_lower.py (lm_sv_w2_lower.json): group origins, lettering ([text, x, y, z, facing x, facing z,
# letter height, colour, widest, edge colour]) and lanterns ([x, y, z, facing x, facing z]).
const DATA := {
	"sx_george": {"origin": Vector2(-1845, -30), "signs": [
		["THE LANTERN", -1856.652, 11.09, -42.743, -0.868, 0.498, 0.32, "#d9b45c", 2.3],
		["VAULTS", -1855.011, 11.09, -39.88, -0.868, 0.498, 0.32, "#d9b45c", 2],
		["LANTERN VAULTS", -1855.42, 13.14, -38.544, -0.498, -0.868, 0.15, "#d8b45a", 0.86],
		["LANTERN VAULTS", -1855.376, 13.14, -38.466, 0.498, 0.868, 0.15, "#d8b45a", 0.86],
		["GEORGE LANE", -1855.754, 12.93, -45.087, -0.535, -0.845, 0.17, "#f0eee6", 1.4],
		["ANTIQUES & CURIOS", -1852.542, 10.79, -35.705, -0.868, 0.498, 0.36, "#e2bf5e", 5.85],
		["THE ROSE ROOMS", -1849.22, 11.75, -29.541, -0.868, 0.498, 0.36, "#c78c96", 4.6],
		["BOOKBINDER", -1846.05, 10.62, -24.384, -0.868, 0.498, 0.26, "#e2dccb", 3.18],
	], "lamps": [[-1857.6, 12.4, -43.29, -0.867, 0.497], [-1849.28, 9.43, -29.9, -0.867, 0.497], [-1847.37, 12.3, -25.35, -0.867, 0.497]]},
	"sx_balcony": {"origin": Vector2(-1838, -16), "signs": [
		["TEA ROOMS", -1843.96, 10.47, -20.741, -0.868, 0.498, 0.28, "#3c4a3a", 4.04],
		["GRILL ROOM", -1838.998, 10.17, -12.088, -0.868, 0.498, 0.3, "#8c3a2a", 4.17],
	], "lamps": [[-1838.04, 10.05, -9.78, -0.867, 0.497], [-1837.37, 10.05, -8.61, -0.867, 0.497]]},
	"sx_no36": {"origin": Vector2(-1870, -35), "signs": [
		["SWEETS & ICES", -1872.143, 11.545, -49.001, 0.889, -0.457, 0.34, "#b0468a", 7.66],
		["SWEETS", -1869.706, 11.38, -45.87, 0.457, 0.889, 0.16, "#b0468a", 0.69],
		["SWEETS", -1869.748, 11.38, -45.95, -0.457, -0.889, 0.16, "#b0468a", 0.69],
		["FLORIST", -1867.587, 10.92, -40.623, 0.839, -0.544, 0.4, "#e9e4da", 3.79],
		["GALLERY", -1859.166, 9.8, -26.422, 0.864, -0.503, 0.09, "#3a3a3a", 0.34],
	], "lamps": [[-1863.13, 10.2, -32.67, 0.863, -0.506], [-1865.45, 10.2, -36.62, 0.863, -0.506]]},
	"sx_boards": {"origin": Vector2(-1855, -15), "signs": [
		["CIDER HOUSE", -1854.501, 11.04, -21.688, 0.885, -0.465, 0.3, "#e9e2cc", 3.25],
		["GIFTS & CARDS", -1851.898, 10.72, -17.757, 0.87, -0.494, 0.28, "#e9e4d4", 3.8],
		["NOODLES & TEA", -1850.771, 10.27, -12.944, 0.875, -0.484, 0.12, "#e8e6dc", 1.5],
		["NOODLE BAR", -1850.122, 11.77, -13.846, 0.484, 0.875, 0.15, "#eadfb8", 0.82],
		["NOODLE BAR", -1850.165, 11.77, -13.925, -0.484, -0.875, 0.15, "#eadfb8", 0.82],
	], "lamps": [[-1849.2, 12.35, -11.67, 0.875, -0.484]]},
	"sx_pubs": {"origin": Vector2(-1842, 12), "signs": [
		["THE JOLLY KNIGHT", -1839.085, 10.32, 3.63, 0.855, -0.519, 0.36, "#cfa94c", 5.63],
		["JOLLY KNIGHT", -1839.776, 12.49, 0.738, 0.519, 0.855, 0.15, "#d8b45a", 0.82],
		["JOLLY KNIGHT", -1839.823, 12.49, 0.661, -0.519, -0.855, 0.15, "#d8b45a", 0.82],
		["FAMILY HOTEL", -1832.332, 10.32, 16.465, 0.896, -0.445, 0.36, "#e0b654", 4.6],
		["KING'S HEAD", -1834.115, 10.32, 12.872, 0.896, -0.445, 0.3, "#e0b654", 1.28],
		["COMMERCIAL HOTEL", -1835.899, 10.32, 9.278, 0.896, -0.445, 0.36, "#e0b654", 5.2],
		["KING'S", -1832.226, 13.73, 16.971, 0.896, -0.445, 0.5, "#2f3943", 3.4],
		["HEAD", -1834.232, 13.73, 12.929, 0.896, -0.445, 0.5, "#2f3943", 3.4],
		["HOTEL", -1836.282, 13.73, 8.798, 0.896, -0.445, 0.5, "#2f3943", 3.4],
		["KING'S HEAD", -1829.985, 12.455, 18.789, 0.445, 0.896, 0.2, "#d9b45c", 0.91],
		["KING'S HEAD", -1830.025, 12.455, 18.709, -0.445, -0.896, 0.2, "#d9b45c", 0.91],
		["HIGH STREET", -1831.533, 11.35, 18.413, 0.896, -0.445, 0.13, "#f0eee6", 1.02],
		["WINES & SPIRITS", -1835.172, 10.42, 21.547, 0.383, 0.924, 0.34, "#e0b654", 6.4],
		["KING'S HEAD", -1834.642, 12.005, 22.161, -0.924, 0.383, 0.12, "#d9b45c", 0.61],
		["KING'S HEAD", -1834.559, 12.005, 22.126, 0.924, -0.383, 0.12, "#d9b45c", 0.61],
		["K", -1843.153, 13.05, 24.754, 0.383, 0.924, 0.3, "#d8b25a", 0.6],
		["I", -1843.153, 12.65, 24.754, 0.383, 0.924, 0.3, "#d8b25a", 0.6],
		["N", -1843.153, 12.25, 24.754, 0.383, 0.924, 0.3, "#d8b25a", 0.6],
		["G", -1843.153, 11.85, 24.754, 0.383, 0.924, 0.3, "#d8b25a", 0.6],
		["S", -1843.153, 11.45, 24.754, 0.383, 0.924, 0.3, "#d8b25a", 0.6],
		["H", -1843.153, 10.65, 24.754, 0.383, 0.924, 0.3, "#d8b25a", 0.6],
		["E", -1843.153, 10.25, 24.754, 0.383, 0.924, 0.3, "#d8b25a", 0.6],
		["A", -1843.153, 9.85, 24.754, 0.383, 0.924, 0.3, "#d8b25a", 0.6],
		["D", -1843.153, 9.45, 24.754, 0.383, 0.924, 0.3, "#d8b25a", 0.6],
	], "lamps": [[-1836.56, 11.65, 6.59, 0.896, -0.444], [-1839.74, 10.75, 23.98, 0.383, 0.924]]},
	"sx_row": {"origin": Vector2(-1820, 15), "signs": [
		["CELLAR BAR", -1829.469, 10.1, 5.426, -0.871, 0.492, 0.23, "#e6e2d6", 3],
		["WINE MERCHANT", -1826.803, 10.4, 10.415, -0.869, 0.495, 0.36, "#dccf9c", 2.9],
		["WINES", -1828.014, 12.84, 9.612, -0.495, -0.869, 0.16, "#dccf9c", 0.61],
		["WINES", -1827.969, 12.84, 9.69, 0.495, 0.869, 0.16, "#dccf9c", 0.61],
		["OYSTERS", -1824.065, 10.1, 15.07, -0.855, 0.519, 0.3, "#c0604a", 1.73],
		["OYSTERS & CRAB", -1817.661, 10.1, 15.412, 0.495, 0.869, 0.3, "#c0604a", 4.38],
		["OYSTERS", -1824.059, 13.85, 16.409, -0.519, -0.855, 0.16, "#d9d2bf", 0.46],
		["OYSTERS", -1823.987, 13.85, 16.529, 0.519, 0.855, 0.16, "#d9d2bf", 0.46],
		["COFFEE HOUSE", -1816.621, 10.07, 34.51, -0.897, 0.442, 0.36, "#efe9da", 6.62],
		["COFFEE", -1816.792, 10.07, 30.038, -0.497, -0.868, 0.3, "#efe9da", 2.92],
	], "lamps": []},
	"sx_gate": {"origin": Vector2(-1828, 42), "signs": [
		["TEA HOUSE", -1824.531, 11.405, 36.843, 0.51, 0.86, 0.2, "#4a5a48", 0.82],
		["TEA HOUSE", -1824.577, 11.405, 36.765, -0.51, -0.86, 0.2, "#4a5a48", 0.82],
		["HOMEWARES", -1819.735, 10.02, 47.858, 0.885, -0.465, 0.27, "#33468a", 3.4],
		["DRAPERS", -1814.681, 9.92, 57.587, 0.883, -0.469, 0.3, "#dccb94", 4.77],
		["HABERDASHERY", -1817.281, 9.92, 52.687, 0.883, -0.469, 0.3, "#ead9a8", 4.77],
	], "lamps": [[-1828.96, 10.1, 31.03, 0.841, -0.541], [-1817.63, 11.6, 50.61, 0.883, -0.469], [-1841.39, 10.75, 47.33, -0.618, -0.786]]},
}
