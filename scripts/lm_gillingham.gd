class_name LmGillingham
## Hand-made landmarks for Gillingham. `build` runs on the main thread when a map tile is added.
## Footprints, axes and wall heights come from the mapped outlines and LIDAR values in data/tiles;
## shapes and colours follow photographs looked at by eye (nothing traced or copied).

## First point of each mapped building footprint that a model here replaces (the generic building is left out).
const SKIP: Array[Vector2] = [
	Vector2(2228.6, -46.4),   # St Mary Magdalene, Gillingham Green
	Vector2(986.7, 294.5),    # St Mark's Church, Canterbury Street / High Street
	Vector2(1223.5, 1690.0),  # St Augustine's, Rainham Road
	Vector2(1237.0, 1719.8),  # bus shelter outside St Augustine's (5 m2 outline that came out as a three-storey block)
	Vector2(906.8, 138.5),    # Gillingham Library, High Street (rebuilt here in brick and stone)
	Vector2(1555.6, 1590.4),  # former Municipal Buildings, Canterbury Street (rebuilt here in brown brick)
]

static var _mats := {}
static var _reg_done := false


## The real surfaces used in this file, registered once in the shared Landmarks table under "gl_" keys
## so that Kit.box / merlons can use them by name. Photo textures (assets/tex), world-triplanar.
## Glass, metal, paint, signs and cladding stay flat colours ("#rrggbb" through `_m`).
static func _reg() -> void:
	if _reg_done:
		return
	_reg_done = true
	var M: Dictionary = Landmarks._mats
	# stone
	M["gl_rag"] = Landmarks.pbr_like("castle_wall_slates", 0.33, Color("#85837b"))             # flint and ragstone rubble
	M["gl_rag_ashlar"] = Landmarks.pbr_like("large_sandstone_blocks_01", 0.5, Color("#9b9990")) # squared ragstone of the tower
	M["gl_dress"] = Landmarks.pbr_like("large_sandstone_blocks_01", 0.6, Color("#c7bfa9"))      # limestone dressings, bands
	M["gl_portland"] = Landmarks.pbr_like("large_sandstone_blocks_01", 0.6, Color("#d8d4c8"))   # Portland stone
	M["gl_portland_w"] = Landmarks.pbr_like("large_sandstone_blocks_01", 0.6, Color("#bcb5a3")) # the same, weathered (Will Adams memorial)
	# brick
	M["gl_stock_brown"] = Landmarks.pbr_like("yellow_brick", 0.6, Color("#94805e")) # St Mark's: brown-yellow stock brick
	M["gl_slate_moss"] = Landmarks.pbr_like("roof_slates_02", 0.4, Color("#6e6b5f")) # its weathered grey-brown roofs
	M["gl_brick_brown"] = Landmarks.pbr_like("Bricks097", 0.6, Color("#7d5140"))   # Municipal Buildings: brown brick
	M["gl_brick_wall"] = Landmarks.pbr_like("Bricks097", 0.6, Color("#9a5b46"))    # hospital wall: old red brick
	M["gl_brick_dark"] = Landmarks.pbr_like("Bricks097", 0.6, Color("#6f4234"))    # its coping
	M["gl_brick_lib"] = Landmarks.pbr_like("Bricks097", 0.6, Color("#7a4a3a"))     # Library: dark red-brown brick
	M["gl_stock"] = Landmarks.pbr_like("yellow_brick", 0.6, Color("#b49a62"))      # yellow London stock
	M["gl_rag_aug"] = Landmarks.pbr_like("castle_wall_slates", 0.33, Color("#8a8679"))  # St Augustine's: grey ragstone rubble
	# roofs
	M["gl_slate"] = Landmarks.pbr_like("roof_slates_02", 0.4, Color("#62656b"))
	M["gl_slate_green"] = Landmarks.pbr_like("roof_slates_02", 0.4, Color("#6c7468"))         # Municipal Buildings: grey-green slates
	M["gl_tile"] = Landmarks.pbr_like("clay_roof_tiles_02", 0.5, Color("#96492f"))
	# render and concrete
	M["gl_render"] = Landmarks.pbr_like("Plaster001", 0.5, Color("#efefec"))
	M["gl_conc"] = Landmarks.pbr("Concrete048", 0.4)
	M["gl_conc_dark"] = Landmarks.pbr_like("Concrete048", 0.4, Color("#77787a"))
	M["gl_conc_pale"] = Landmarks.pbr_like("Concrete048", 0.4, Color("#e6e5df"))
	M["gl_paving"] = Landmarks.pbr("PavingStones099", 0.5)


## A plain colour ("#rrggbb") from this file's own cache, or one of the shared Landmarks materials by key.
static func _m(col: String) -> StandardMaterial3D:
	_reg()
	if not col.begins_with("#"):
		return Landmarks.mat(col)
	if _mats.has(col):
		return _mats[col]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col)
	m.roughness = 0.85
	_mats[col] = m
	return m


static func _kit(c: Vector2, ax: Vector2, ground: float) -> Landmarks.Kit:
	_reg()
	var k := Landmarks.Kit.new()
	k.c = c
	k.ax = ax.normalized()
	k.ay = Vector2(-k.ax.y, k.ax.x)
	k.y0 = ground
	return k


## Box in local (along, up, across) metres; returns the mesh so it can be turned.
static func _b(k: Landmarks.Kit, u: float, h: float, v: float, su: float, sh: float, sv: float, col: String, solid := false) -> MeshInstance3D:
	k.box(u, h, v, su, sh, sv, "white", solid)
	var mi := k.root.get_child(-1) as MeshInstance3D
	mi.material_override = _m(col)
	return mi


static func _c(k: Landmarks.Kit, u: float, h: float, v: float, r_top: float, r_bot: float, sh: float, col: String, sides := 8) -> MeshInstance3D:
	k.cyl(u, h, v, r_top, r_bot, sh, "white", sides)
	var mi := k.root.get_child(-1) as MeshInstance3D
	mi.material_override = _m(col)
	return mi


## Pitched roof: ridge along u, or along v.
static func _gable(k: Landmarks.Kit, u: float, h: float, v: float, su: float, rise: float, sv: float, col: String, along_v := false) -> void:
	var mi := MeshInstance3D.new()
	var pm := PrismMesh.new()
	mi.mesh = pm
	mi.material_override = _m(col)
	if along_v:
		pm.size = Vector3(su, rise, sv)
		mi.transform = Transform3D(k.basis(), k.at(u, h + rise * 0.5, v))
	else:
		pm.size = Vector3(sv, rise, su)
		mi.transform = Transform3D(k.basis() * Basis(Vector3.UP, PI * 0.5), k.at(u, h + rise * 0.5, v))
	k.root.add_child(mi)


## Square pyramid, sides parallel to the kit axes.
static func _pyr(k: Landmarks.Kit, u: float, h: float, v: float, side: float, rise: float, col: String) -> void:
	var mi := _c(k, u, h, v, 0.0, side * 0.7071, rise, col, 4)
	mi.basis = k.basis() * Basis(Vector3.UP, PI * 0.25)


## A sloping slab (lean-to roof) of length su along u, from (v0, h0) to (v1, h1).
static func _slope(k: Landmarks.Kit, u: float, su: float, v0: float, h0: float, v1: float, h1: float, th: float, col: String) -> void:
	var run := v1 - v0
	var rise := h1 - h0
	var mi := _b(k, u, (h0 + h1) * 0.5 - th * 0.5, (v0 + v1) * 0.5, su, th, sqrt(run * run + rise * rise), col)
	mi.basis = k.basis() * Basis(Vector3.RIGHT, -atan2(rise, run))


## A coloured band round a mapped outline (closed ring as flat x, z map metres) between heights h0 and h1
## above the kit's ground. The kit must be the plain map-aligned one from `_flat`.
static func _band(k: Landmarks.Kit, ring: Array, h0: float, h1: float, col: String, th := 0.5, minlen := 5.0) -> void:
	var n := int(ring.size() / 2) - 1
	for i in n:
		var a := Vector2(ring[2 * i], ring[2 * i + 1])
		var b := Vector2(ring[2 * i + 2], ring[2 * i + 3])
		var d := b - a
		var L := d.length()
		if L < minlen:
			continue
		var mid := (a + b) * 0.5
		var mi := _b(k, mid.x, h0, mid.y, L + th, h1 - h0, th, col)
		mi.basis = Basis(Vector3.UP, -atan2(d.y, d.x))


static func _flat(ground: float) -> Landmarks.Kit:
	return _kit(Vector2.ZERO, Vector2.RIGHT, ground)


## A window on a wall that faces along v (thin in v): a stone surround with the pane standing proud of it.
static func _wv(k: Landmarks.Kit, u: float, h: float, v: float, w: float, hh: float, frame := "gl_dress", pane := "dark") -> void:
	_b(k, u, h - 0.2, v, w + 0.5, hh + 0.45, 0.1, frame)
	_b(k, u, h, v, w, hh, 0.18, pane)


## The same on a wall that faces along u (thin in u).
static func _wu(k: Landmarks.Kit, u: float, h: float, v: float, w: float, hh: float, frame := "gl_dress", pane := "dark") -> void:
	_b(k, u, h - 0.2, v, 0.1, hh + 0.45, w + 0.5, frame)
	_b(k, u, h, v, 0.18, hh, w, pane)


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	var out: Array = []
	if ME7_HOUSES.has(key):
		out.append(func(): return _me7_houses(key))
		out.append(func(): return _me7_wall(key))
		out.append(func(): return _york_terrace(key))
	if key == "0_0":
		out.append(func(): return _academy_fence())
	match key:
		"2_-1":
			out.append(func(): return _st_mary())
			out.append(func(): return _strand_pool())
		"0_0":
			out.append(func(): return _library())
		"0_-1":
			out.append(func(): return _floors("MidKent College Medway", MIDKENT, 26.0, 11.8, "#a85a40", "#8f9396", 0.0))
		"1_0":
			out.append(func(): return _st_mark())
			out.append(func(): return _high_street())
			out.append(func(): return _store("Aldi Gillingham", ALDI, 39.1, 8.3, 9.8, "#0b2a66", "#f08a1c"))
			out.append(func(): return _store("Iceland High Street", ICELAND_HS, 37.5, 5.8, 8.1, "#d3212d", ""))
		"1_1":
			out.append(func(): return _st_augustine())
			out.append(func(): return _municipal())
		"2_1":
			out.append(func(): return _will_adams())
		"1_-1":
			out.append(func(): return _store("Asda Pier Road", ASDA, 4.9, 6.4, 7.3, "#6fb51f", "#f2f2ee"))
			out.append(func(): return _floors("Victory Pier tower", VP_TOWER, 6.0, 24.2, "gl_render", "gl_render", 3.2))
			out.append(func(): return _floors("Victory Pier Boathouse", VP_BOATHOUSE, 4.5, 19.5, "gl_render", "gl_render", 3.2))
			out.append(func(): return _floors("Victory Pier block", VP_BLOCK, 5.0, 12.6, "gl_render", "gl_render", 3.2))
		"2_2":
			out.append(func(): return _store("B&Q Gillingham", BQ, 83.4, 8.0, 9.5, "#f26a1b", ""))
		"3_2":
			out.append(func(): return _store("Tesco Extra Courteney Road", TESCO, 70.6, 6.0, 8.6, "#f4f4f0", "#1c4f9e"))
			out.append(func(): return _store("Iceland Business Park", ICELAND_BP, 75.3, 6.6, 7.6, "#d3212d", ""))
	return out


# ---------------------------------------------------------------------------------------------
# Mapped outlines (map metres) of the stores that get a brand-colour fascia.

const ASDA := [1631.1, -852, 1599.9, -870.1, 1605.7, -880, 1606.5, -881.3, 1587.3, -892.5, 1586.5, -891.2, 1580.7, -881.2, 1557.8, -894.5, 1515.8, -823.3, 1558, -798.8, 1564.3, -809.6, 1568.9, -806.9, 1565.6, -801.3, 1571.7, -797.8, 1576.9, -794.8, 1580.2, -800.3, 1594.6, -791.9, 1617, -830, 1630.2, -822.4, 1632.4, -826.3, 1645.4, -818.7, 1649.5, -825.7, 1637.3, -832.8, 1637.8, -833.7, 1624.8, -841.3, 1631.1, -852]
const ALDI := [1473.6, 448.1, 1422.1, 432.1, 1416.9, 448.7, 1422, 450.3, 1419.7, 457.7, 1418, 463.1, 1459.5, 476, 1464.4, 477.5, 1473.6, 448.1]
const ICELAND_HS := [1245.1, 354.1, 1242.1, 353.2, 1229.7, 349.5, 1226.1, 361.5, 1217.2, 391.1, 1226.2, 393.8, 1224.8, 398.5, 1235.1, 401.5, 1237.3, 394.2, 1238.8, 389.4, 1234.9, 388.2, 1245.1, 354.1]
const BQ := [2997.7, 2330.6, 2810.9, 2282.6, 2809.7, 2287.3, 2769.6, 2277, 2755.7, 2330.3, 2770.5, 2334.1, 2763.9, 2359.2, 2788.1, 2365.4, 2789.6, 2359.7, 2943.7, 2399.3, 2956.2, 2351.3, 2990.1, 2360, 2997.7, 2330.6]
const TESCO := [3676.7, 2432.5, 3642.4, 2529.4, 3667.4, 2538.2, 3671.8, 2525.7, 3696.3, 2534.3, 3681.9, 2574.7, 3702, 2581.7, 3705.2, 2572.9, 3712.4, 2575.4, 3729.6, 2526.7, 3737.1, 2529.3, 3748.1, 2498.3, 3753, 2500, 3753.3, 2498.9, 3742.1, 2495, 3754.6, 2459.8, 3676.7, 2432.5]
const ICELAND_BP := [3212.2, 2297.9, 3192.9, 2338.4, 3246.1, 2364.6, 3266.2, 2323.8, 3212.2, 2297.9]


const VP_TOWER := [1806.9, -835, 1788, -803.1, 1815.6, -787.1, 1807.6, -773.5, 1803.1, -776.1, 1766.2, -797.6, 1793, -843.1, 1806.9, -835]
const VP_BOATHOUSE := [1708.1, -745.9, 1662.9, -772.5, 1649.1, -780.6, 1652.7, -786.6, 1662.7, -803.4, 1677, -794.9, 1672.2, -786.8, 1673.6, -785.9, 1685.9, -778.7, 1690.7, -775.9, 1702.3, -769.1, 1707.1, -777.2, 1721.6, -768.6, 1708.1, -745.9]
const VP_BLOCK := [1759.4, -692.3, 1730.4, -640.7, 1688.8, -663.7, 1698.4, -680.7, 1722.3, -667.5, 1732.2, -685.1, 1707.9, -698.6, 1717.5, -715.6, 1749.5, -697.9, 1759.4, -692.3]
const MIDKENT := [863.2, -389.6, 869.9, -394.3, 872.6, -391.4, 880.1, -395.3, 877.5, -399.2, 879.9, -401, 828.6, -473.6, 826.4, -472, 824, -475.2, 817.5, -469.3, 819.1, -466.8, 812.4, -461.9, 834.9, -429.3, 833.4, -428.2, 825, -438.4, 810.5, -429.3, 815.5, -419.1, 809.6, -415.9, 791.9, -449.2, 789.2, -448, 787.1, -451.6, 780.2, -446.4, 781.5, -443.9, 773.9, -439.8, 792.5, -404.4, 772.6, -395.5, 771.6, -398.4, 764.9, -395.6, 752.1, -430.1, 744.3, -427.3, 743.4, -430.2, 734.9, -428.2, 736.6, -424.4, 733.1, -423.1, 750.8, -376.6, 755.5, -363.9, 766.8, -333.2, 769.1, -334.1, 771.1, -329.9, 779.1, -334.1, 777.6, -337.4, 785, -340.4, 773.3, -373.7, 776.9, -375.1, 780.8, -364.8, 802.2, -373.9, 797.2, -384.3, 802.6, -386.9, 815.7, -362, 817.3, -363, 819.8, -358.3, 828.4, -364, 826.5, -367.6, 832.8, -371.4, 820.2, -396.7, 825.7, -399.4, 828.9, -393.4, 839.6, -400, 849.4, -406, 846.5, -410.2, 847.8, -410.7, 863.2, -389.6]
const CHARING := [1555.6, 1590.4, 1583.4, 1592.4, 1583.4, 1591.5, 1595, 1592.3, 1594.9, 1592.9, 1622.9, 1594.9, 1620.5, 1627.8, 1611.8, 1627.2, 1611.9, 1626.5, 1592.6, 1625.1, 1592.4, 1628.3, 1580.9, 1627.4, 1581.1, 1624.3, 1561.5, 1622.9, 1561.5, 1623.3, 1553.3, 1622.7, 1555.6, 1590.4]
const STRAND_POOL := [2317.2, -647.6, 2321.2, -649.8, 2324.9, -651.1, 2328.3, -651.6, 2337.4, -649.9, 2340.2, -651.4, 2343.4, -652.3, 2347.2, -652.2, 2351.2, -650.3, 2354.9, -646.9, 2356.7, -643.1, 2357.8, -638.2, 2357.1, -630.6, 2355.6, -617.5, 2354.4, -611.4, 2353.2, -606.5, 2351.4, -603, 2348.1, -599.8, 2343.7, -596.7, 2339.2, -594.7, 2334.4, -592.9, 2329.9, -592.1, 2324.9, -592.5, 2319.3, -593.7, 2314.4, -595.2, 2311.2, -597.2, 2308.3, -600.4, 2306.4, -603.8, 2305, -608.1, 2304.8, -613.9, 2305.3, -619, 2306.8, -625.7, 2308.5, -631.7, 2310.5, -637.3, 2312.6, -641.5, 2314.8, -645, 2317.2, -647.6]


## Decoration only: horizontal spandrel bands at each floor of the generic block, leaving its window
## rows showing between them, a parapet band, and (base > 0) a dark grey ground-floor band.
## Victory Pier: white render (plaster texture) over a dark grey masonry base.
## MidKent College: terracotta rainscreen cladding (flat colour).
static func _floors(nm: String, ring: Array, g: float, hw: float, col: String, cap: String, base: float) -> Node3D:
	var k := _flat(g)
	if base > 0.0:
		_band(k, ring, 0.0, base, "gl_conc_dark", 0.34, 3.0)
	var h := 3.3
	while h + 1.0 < hw - 0.6:
		_band(k, ring, h, h + 1.0, col, 0.3, 3.0)
		h += 3.1
	_band(k, ring, hw - 0.4, hw + 1.7, cap, 0.36, 3.0)
	return Landmarks._batch(k, nm)


## Former Municipal Buildings, Canterbury Street (opened 1937, now Charing House; replaces the generic
## block): neo-Georgian dark red-brown brick, two storeys of tall white sash windows in regular bays,
## Portland stone plinth, string course and cornice under a brick parapet, grey-green slate roofs. The
## long north front has a taller five-bay centre block standing forward with a columned stone doorcase,
## a balcony and a white clock cupola under a green copper dome; the west end, towards Canterbury
## Street, has a second stone doorcase with a balcony (image-search photographs of both, and an aerial).
## Plan is the mapped outline squared up (32.6 x 67.4 m with its centre projections), built solid as
## mapped: any inner court is not modelled. u runs south, v west.
static func _municipal() -> Node3D:
	var f := _kit(Vector2(1587.99, 1609.88), Vector2(-0.0728, 0.9973), 75.9)
	var q: Vector2 = f.c + f.ay * 34.5
	var hb := clampf(Terrain.height(q.x, q.y) - f.y0, 0.0, 3.0)
	var bk := "gl_brick_brown"
	var st := "gl_portland"
	var top := 8.7
	var storey := (top - hb) * 0.5
	var sc := hb + storey - 0.1          # string course
	var g0b := hb + 0.9
	var ghb := minf(storey - 1.5, 2.1)
	var f0b := hb + storey + 0.8
	var fhb := minf(top - 0.5 - f0b, 2.1)
	f.box(-1.0, -3.0, 0.0, 32.6, top + 3.0, 67.4, bk)
	f.box(0.0, -3.0, 0.05, 36.0, top + 3.0, 11.5, bk)
	for part: Array in [[-1.0, 0.0, 32.6, 67.4], [0.0, 0.05, 36.0, 11.5]]:
		_b(f, part[0], hb - 0.3, part[1], part[2] + 0.24, 0.75, part[3] + 0.24, st)
		_b(f, part[0], sc, part[1], part[2] + 0.3, 0.2, part[3] + 0.3, st)
		_b(f, part[0], top, part[1], part[2] + 0.7, 0.6, part[3] + 0.7, st)
		_b(f, part[0], top + 0.6, part[1], part[2], 0.6, part[3], bk)
		_b(f, part[0], top + 1.2, part[1], part[2] + 0.16, 0.08, part[3] + 0.16, st)
	_b(f, -1.0, top + 1.24, 0.0, 31.6, 0.06, 66.4, "#5d6065")
	# grey-green slate roofs over the four ranges, behind the parapet
	var sl := "gl_slate_green"
	_gable(f, -1.0, top + 1.2, 27.7, 31.4, 2.4, 11.6, sl)
	_gable(f, -1.0, top + 1.2, -27.7, 31.4, 2.4, 11.6, sl)
	_gable(f, -12.0, top + 1.2, 0.0, 10.2, 2.2, 66.0, sl, true)
	_gable(f, 10.0, top + 1.2, 0.0, 10.2, 2.2, 66.0, sl, true)
	# the main (north) front: a taller five-bay centre block standing forward, with its own cornice
	# and roof, the clock cupola with a green copper dome, and a stone columned doorcase with a balcony
	_b(f, -14.0, top + 0.6, 0.05, 8.0, 1.6, 11.5, bk)
	_b(f, -14.0, top + 2.2, 0.05, 8.6, 0.35, 12.1, st)
	_gable(f, -14.0, top + 2.55, 0.05, 8.0, 1.7, 11.5, sl, true)
	var cy := top + 3.7
	_b(f, -14.0, cy, 0.05, 1.9, 1.5, 1.9, "#e9e7df")
	var face := _c(f, -14.97, cy + 0.3, 0.05, 0.6, 0.6, 0.06, "#f4f2ea", 16)
	face.basis = f.basis() * Basis(Vector3.BACK, PI * 0.5)
	_b(f, -15.02, cy + 0.6, 0.05, 0.03, 0.42, 0.05, "dark")
	_b(f, -14.0, cy + 1.5, 0.05, 2.2, 0.12, 2.2, "#e9e7df")
	_c(f, -14.0, cy + 1.62, 0.05, 0.62, 0.62, 1.3, "#e9e7df", 8)
	_c(f, -14.0, cy + 2.92, 0.05, 0.12, 0.85, 0.85, "copper", 8)
	_c(f, -14.0, cy + 3.77, 0.05, 0.02, 0.04, 0.8, "dark", 6)
	_b(f, -18.2, hb, 0.05, 0.4, sc - hb, 3.4, st)
	_b(f, -18.43, hb, 0.05, 0.06, minf(2.6, sc - hb - 0.4), 1.6, "dark")
	for sv: float in [-1.35, 1.35]:
		_c(f, -18.95, hb, 0.05 + sv, 0.2, 0.22, sc - hb, st, 10)
	_b(f, -18.65, sc, 0.05, 1.5, 0.25, 3.9, st)
	_b(f, -19.37, sc + 0.25, 0.05, 0.05, 0.9, 3.9, "dark")
	_b(f, -19.5, hb - 0.3, 0.05, 1.8, 0.3, 5.2, st)
	for i in 5:
		var cv := 0.05 + (i - 2) * 2.25
		if i != 2:
			_wu(f, -18.02, g0b, cv, 1.1, ghb, "#eeeeea", "glass")
		_wu(f, -18.02, f0b, cv, 1.1, fhb + (0.5 if i == 2 else 0.0), "#eeeeea", "glass")
	# sash windows: white frames, two floors
	var g0 := hb + 0.9
	var gh := minf(storey - 1.5, 2.1)
	var f0 := hb + storey + 0.8
	var fh := minf(top - 0.5 - f0, 2.1)
	var white := "#eeeeea"
	for i in 9:
		var wu := -1.0 + (i - 4) * 3.4
		if i != 4:
			_wv(f, wu, g0, 33.72, 1.2, gh, white, "glass")
		_wv(f, wu, f0, 33.72, 1.2, fh, white, "glass")
		_wv(f, wu, g0, -33.72, 1.2, gh, white, "glass")
		_wv(f, wu, f0, -33.72, 1.2, fh, white, "glass")
	for j in 19:
		var wv := (j - 9) * 3.4
		var mid := absf(wv) < 6.0
		if not mid:
			_wu(f, -17.32, g0, wv, 1.2, gh, white, "glass")
			_wu(f, -17.32, f0, wv, 1.2, fh, white, "glass")
		var ss := 18.02 if mid else 15.32
		_wu(f, ss, g0, wv, 1.2, gh, white, "glass")
		_wu(f, ss, f0, wv, 1.2, fh, white, "glass")
	# stone doorcase with a balcony over it, centre of the west front
	_b(f, -1.0, hb, 33.85, 3.2, sc - hb, 0.3, st)
	_b(f, -1.0, hb, 34.02, 1.6, minf(2.6, sc - hb - 0.4), 0.06, "dark")
	_b(f, -1.0, sc, 34.2, 3.8, 0.2, 1.0, st)
	_b(f, -1.0, sc + 0.2, 34.66, 3.8, 0.9, 0.06, "dark")
	for su: float in [-1.9, 1.9]:
		_b(f, -1.0 + su, sc + 0.2, 34.2, 0.06, 0.9, 1.0, "dark")
	return Landmarks._batch(f, "Municipal Buildings")


## Gillingham Library, High Street (replaces the generic block). From photographs of the street front:
## two tall storeys of dark red-brown brick on a stone plinth, seven bays of white sash windows in
## broad stone surrounds, a stone doorcase with a curved pediment in the centre bay, a stone cornice
## and a brick parapet. Plan is the mapped outline squared up (26 x 20 m); the wall height is by eye
## (LIDAR gives 6.0 m to the eaves and 11.0 m to the ridge), and only the street front was seen: the
## other sides, which mostly stand against the neighbours, are plain brick. u runs towards the street.
static func _library() -> Node3D:
	var k := _kit(Vector2(890.13, 137.92), Vector2(0.7846, -0.6201), 35.8)
	var q: Vector2 = k.c + k.ax * 14.0
	var hb := clampf(Terrain.height(q.x, q.y) - k.y0, 0.0, 2.5)
	var bk := "gl_brick_lib"
	var st := "gl_portland"
	var fu := 12.9
	var top := 8.4
	k.box(-0.1, -2.0, 0.7, 26.0, top + 2.0, 20.2, bk)
	_b(k, -0.1, top + 0.4, 0.7, 26.0, 0.5, 20.2, bk)
	_b(k, -0.1, top + 0.9, 0.7, 26.2, 0.08, 20.4, st)
	_gable(k, -0.1, top + 0.9, 0.7, 23.6, 2.0, 17.6, "gl_slate")
	# stone plinth, band over the ground floor and cornice, on the street front and its returns
	_b(k, fu - 0.4, hb - 0.3, 0.7, 1.0, 1.1, 20.44, st)
	_b(k, fu - 0.4, top, 0.7, 1.3, 0.4, 20.8, st)
	var storey := (top - hb) * 0.5
	for i in 7:
		var wv := 0.7 + (i - 3) * 2.8
		for fl in 2:
			if fl == 0 and i == 3:
				continue
			var wy := hb + 1.3 + fl * storey
			var wh := minf(2.3, storey - 1.7) + (0.2 if fl == 0 else 0.0)
			_b(k, fu, wy - 0.3, wv, 0.14, wh + 0.75, 2.0, st)
			_b(k, fu + 0.02, wy, wv, 0.2, wh, 1.4, "#eeeeea")
			_b(k, fu + 0.04, wy + 0.08, wv, 0.22, wh - 0.16, 1.24, "glass")
			_b(k, fu + 0.06, wy + wh * 0.5 - 0.03, wv, 0.22, 0.06, 1.24, "#eeeeea")
	# doorcase with a curved pediment
	_b(k, fu + 0.05, hb, 0.7, 0.3, 4.3, 3.4, st)
	_b(k, fu + 0.22, hb, 0.7, 0.06, 2.8, 1.7, "#5b4027")
	_b(k, fu + 0.22, hb + 2.9, 0.7, 0.06, 0.7, 1.7, "dark")
	_b(k, fu + 0.15, hb + 4.3, 0.7, 0.5, 0.35, 3.9, st)
	_b(k, fu + 0.15, hb + 4.65, 0.7, 0.45, 0.3, 2.6, st)
	_b(k, fu + 0.15, hb + 4.95, 0.7, 0.4, 0.2, 1.3, st)
	return Landmarks._batch(k, "Gillingham Library")

## The Strand lido pool: a blue water surface on the mapped pool outline with a white kerb.
static func _strand_pool() -> Node3D:
	var pts := PackedVector2Array()
	var y := -INF
	for i in int(STRAND_POOL.size() / 2) - 1:
		var p := Vector2(STRAND_POOL[2 * i], STRAND_POOL[2 * i + 1])
		pts.append(p)
		y = maxf(y, Terrain.height(p.x, p.y))
	var k := _flat(y - 0.1)
	_band(k, STRAND_POOL, 0.0, 0.4, "gl_conc_pale", 1.6, 0.5)
	var root := Landmarks._batch(k, "Strand Lido Pool")
	var idx := Geometry2D.triangulate_polygon(pts)
	if idx.size() >= 3:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		for i in idx:
			st.add_vertex(Vector3(pts[i].x, y + 0.2, pts[i].y))
		var water := StandardMaterial3D.new()
		water.albedo_color = Color("#3fa9dc")
		water.roughness = 0.15
		water.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = water
		mi.visibility_range_end = 950
		root.add_child(mi)
	return root


## Decoration only: a brand-colour fascia round the top of the generic block (which stays, with its
## collision), and an optional thin stripe under it. g = LIDAR ground, hw / hr = wall and top heights.
static func _store(nm: String, ring: Array, g: float, hw: float, hr: float, col: String, stripe: String) -> Node3D:
	var k := _flat(g)
	var top := hw + minf(hr - hw, 3.0) * 0.5 + 0.2
	_band(k, ring, hw - 1.5, top, col)
	if stripe != "":
		_band(k, ring, hw - 1.95, hw - 1.5, stripe, 0.54)
	return Landmarks._batch(k, nm)


# ---------------------------------------------------------------------------------------------

## St Mary Magdalene, Gillingham Green (replaces the generic block). From the list description and
## photographs: a two-stage west tower of squared grey ragstone with angle buttresses, string courses,
## a battlemented parapet and a round stair turret at its south-east corner under a conical cap with a
## finial; a clock on the west face; battlemented aisles and a clerestoried nave of flint and rubble
## with limestone dressings under low lead roofs; a gabled south porch; chancel and two chapels at
## the east end under three red-tiled gables; a low battlemented vestry against the north chapel.
## u runs east along the mapped outline, v south. Heights are by eye (tower 20 m).
static func _st_mary() -> Node3D:
	var k := _kit(Vector2(2245.15, -39.14), Vector2(0.9792, 0.2030), 32.0)
	var rag := "gl_rag"
	var ash := "gl_rag_ashlar"
	var dr := "gl_dress"
	var tile := "gl_tile"
	# west tower: plan from the mapped west projection (9.5 m across)
	var th := 20.0
	k.box(-13.7, 0, 1.05, 8.0, th, 9.5, ash)
	k.merlons(-17.7, -3.7, -9.7, -3.7, th, ash)
	k.merlons(-17.7, 5.8, -9.7, 5.8, th, ash)
	k.merlons(-17.7, -3.7, -17.7, 5.8, th, ash)
	k.merlons(-9.7, -3.7, -9.7, 5.8, th, ash)
	_b(k, -13.7, 0, 1.05, 8.3, 0.9, 9.8, ash)
	_b(k, -13.7, 12.9, 1.05, 8.24, 0.3, 9.74, dr)
	_b(k, -13.7, th - 0.35, 1.05, 8.3, 0.35, 9.8, dr)
	for sv: float in [-1.0, 1.0]:
		var cv := 1.05 + sv * 4.75
		_b(k, -18.25, 0, cv - sv * 0.55, 1.1, 8.0, 1.0, ash)
		_b(k, -18.05, 8.0, cv - sv * 0.55, 0.7, 4.6, 1.0, ash)
		_b(k, -17.15, 0, cv + sv * 0.55, 1.0, 8.0, 1.1, ash)
		_b(k, -17.15, 8.0, cv + sv * 0.35, 1.0, 4.6, 0.7, ash)
	# stair turret
	_c(k, -10.2, 0, 5.3, 1.3, 1.4, th + 2.6, ash, 8)
	_c(k, -10.2, th + 2.4, 5.3, 1.5, 1.5, 0.3, dr, 8)
	_c(k, -10.2, th + 2.7, 5.3, 0.02, 1.55, 2.3, "lead", 8)
	_c(k, -10.2, th + 5.0, 5.3, 0.03, 0.05, 0.9, "dark", 6)
	# belfry lights, clock, west window and door
	for sd: float in [-1.0, 1.0]:
		_wu(k, -13.7 + sd * 4.0, 15.0, 1.05, 1.3, 2.4)
		_wv(k, -13.7, 15.0, 1.05 + sd * 4.75, 1.3, 2.4)
	# round clock dial high on the west face: dark, with a gilt rim and hands
	var rim := _c(k, -17.74, 10.25, 1.05, 1.05, 1.05, 0.1, "#b9a24e", 18)
	rim.basis = k.basis() * Basis(Vector3.BACK, PI * 0.5)
	var dial := _c(k, -17.78, 10.36, 1.05, 0.94, 0.94, 0.1, "#1c2027", 18)
	dial.basis = k.basis() * Basis(Vector3.BACK, PI * 0.5)
	_b(k, -17.85, 10.4, 1.05, 0.04, 0.7, 0.07, "#b9a24e")
	_b(k, -17.85, 10.38, 1.3, 0.04, 0.07, 0.5, "#b9a24e")
	_wu(k, -17.72, 0.2, 1.05, 1.8, 3.0)
	_wu(k, -17.72, 4.8, 1.05, 1.6, 3.0)
	# aisles the full width, and the nave rising above them with its clerestory
	k.box(-2.95, 0, 0.75, 13.5, 5.6, 18.1, rag)
	k.box(-2.95, 5.6, 0.75, 13.5, 2.8, 8.4, rag)
	_b(k, -2.95, 5.6, 0.75, 13.3, 0.12, 17.7, "lead")
	_gable(k, -2.95, 8.4, 0.75, 13.3, 0.9, 8.0, "lead")
	_b(k, -2.95, 5.35, 0.75, 13.5, 0.25, 18.3, dr)
	_b(k, -2.95, 8.15, 0.75, 13.5, 0.25, 8.6, dr)
	k.merlons(-9.7, -8.3, 3.8, -8.3, 5.6, rag)
	k.merlons(-9.7, 9.8, 3.8, 9.8, 5.6, rag)
	k.merlons(-9.7, -3.45, 3.8, -3.45, 8.4, rag)
	k.merlons(-9.7, 4.95, 3.8, 4.95, 8.4, rag)
	for i in 3:
		_wv(k, -7.2 + i * 4.2, 1.6, -8.3, 1.5, 2.4)
		if i != 1:
			_wv(k, -7.2 + i * 4.2, 1.6, 9.8, 1.5, 2.4)
	for i in 4:
		_wv(k, -8.0 + i * 3.4, 6.3, -3.45, 1.3, 1.1)
		_wv(k, -8.0 + i * 3.4, 6.3, 4.95, 1.3, 1.1)
	# south porch
	k.box(-3.0, 0, 11.2, 3.6, 3.0, 2.8, rag)
	_gable(k, -3.0, 3.0, 11.2, 3.6, 1.5, 2.8, rag, true)
	_gable(k, -3.0, 3.0, 11.1, 4.0, 1.7, 2.8, tile, true)
	_wv(k, -3.0, 0.1, 12.6, 1.4, 2.3)
	# chancel and chapels: stone gable ends standing just proud of the tiled roofs
	for part: Array in [[10.75, -0.15, 13.9, 6.7, 6.0, 4.2], [9.6, -6.65, 11.6, 6.3, 5.2, 3.6], [9.1, 6.5, 10.6, 6.6, 5.2, 3.6]]:
		k.box(part[0], 0, part[1], part[2], part[4], part[3], rag)
		_gable(k, part[0], part[4], part[1], part[2], part[5] * 0.94, part[3], rag)
		_gable(k, part[0], part[4], part[1], part[2] - 0.3, part[5], part[3] + 0.4, tile)
	_wu(k, 17.7, 2.0, -0.15, 3.0, 3.8)
	_wu(k, 15.4, 1.8, -6.65, 2.0, 2.8)
	_wu(k, 14.4, 1.8, 6.5, 2.0, 2.8)
	for sd: float in [-1.0, 1.0]:
		_b(k, 18.05, 0, -0.15 + sd * 3.0, 0.9, 4.6, 0.8, rag)
	for i in 2:
		_wv(k, 6.5 + i * 4.4, 1.6, 9.8, 1.3, 2.4)
	_b(k, 8.7, 0, 10.1, 0.8, 4.0, 0.7, rag)
	_b(k, 13.9, 0, -10.1, 0.8, 4.0, 0.7, rag)
	# vestry against the north chapel
	_b(k, 9.0, 0, -11.4, 6.0, 3.2, 3.2, rag)
	_b(k, 9.0, 3.2, -11.4, 5.8, 0.1, 3.0, "lead")
	k.merlons(6.0, -13.0, 12.0, -13.0, 3.2, rag)
	_wv(k, 9.0, 1.0, -13.0, 1.2, 1.4)
	return Landmarks._batch(k, "St Mary Magdalene")

## St Mark's, Canterbury Street (replaces the generic block). Brown-yellow stock brick with stone bands
## under weathered grey roofs (Commons photographs): a long tall nave with a
## clerestory of paired round-headed windows, lean-to slate aisles, and a round apse at the High Street
## end under a half-cone roof. No tower. u runs north-north-east towards the High Street, v east.
static func _st_mark() -> Node3D:
	var k := _kit(Vector2(1000.60, 293.88), Vector2(0.2988, -0.9543), 36.5)
	var brick := "gl_stock_brown"
	var stone := "gl_dress"
	var slate := "gl_slate_moss"
	_b(k, -3.7, 0, 0.9, 33.8, 10.0, 9.2, brick, true)
	_gable(k, -3.7, 10.0, 0.9, 34.0, 4.1, 10.0, slate)
	_gable(k, 13.25, 10.0, 0.9, 0.5, 4.25, 10.3, brick)
	_b(k, -3.7, 0, 7.75, 33.8, 4.6, 4.5, brick, true)
	_b(k, -3.2, 0, -5.95, 32.8, 4.6, 4.5, brick, true)
	_slope(k, -3.7, 34.2, 10.25, 4.5, 5.5, 7.4, 0.25, slate)
	_slope(k, -3.2, 33.2, -8.45, 4.5, -3.7, 7.4, 0.25, slate)
	# apse
	_b(k, 14.2, 0, 0.3, 6.0, 9.0, 7.0, brick, true)
	_c(k, 14.4, 0, 0.3, 5.9, 5.9, 9.0, brick, 14)
	_c(k, 14.4, 9.0, 0.3, 0.1, 6.2, 3.6, slate, 14)
	_c(k, 14.4, 12.6, 0.3, 0.03, 0.06, 1.2, "dark", 6)
	_c(k, 14.4, 6.4, 0.3, 5.96, 5.96, 0.3, stone, 14)
	_c(k, 14.4, 8.75, 0.3, 6.05, 6.05, 0.25, stone, 14)
	_c(k, 14.4, 0, 0.3, 6.0, 6.0, 0.9, brick, 14)
	# lancet windows round the apse (stone surround, dark pane), turned to face outwards
	for i in 6:
		var a := deg_to_rad(-75.0 + i * 30.0)
		var dir := Vector2(cos(a), sin(a))
		var fr := _b(k, 14.4 + dir.x * 5.78, 2.2, 0.3 + dir.y * 5.78, 0.3, 4.0, 1.3, stone)
		fr.basis = k.basis() * Basis(Vector3.UP, -a)
		var pn := _b(k, 14.4 + dir.x * 5.84, 2.5, 0.3 + dir.y * 5.84, 0.3, 3.4, 0.7, "dark")
		pn.basis = k.basis() * Basis(Vector3.UP, -a)
	# vestry on the west side and the south-east porch
	_b(k, 2.3, 0, -10.65, 14.0, 5.0, 4.9, brick, true)
	_b(k, 2.3, 5.0, -10.65, 14.3, 0.25, 5.2, slate)
	_b(k, -15.5, 0, 11.5, 6.2, 3.6, 3.0, brick, true)
	_gable(k, -15.5, 3.6, 11.5, 6.5, 1.6, 3.4, slate)
	# stone bands, clerestory pairs and aisle windows
	for sd: float in [-1.0, 1.0]:
		var nv := 0.9 + sd * 4.62
		_b(k, -3.7, 7.5, nv, 33.8, 0.2, 0.08, stone)
		for i in 8:
			var wu := -18.4 + i * 4.1
			for o: float in [-0.55, 0.55]:
				_b(k, wu + o, 7.9, nv + sd * 0.02, 0.6, 1.5, 0.1, "dark")
	for i in 8:
		var wu := -18.4 + i * 4.1
		_b(k, wu, 1.5, 10.02, 1.0, 2.2, 0.1, "dark")
		_b(k, wu + 2.05, 0, 10.2, 0.7, 4.0, 0.5, brick)
		if i < 7:
			_b(k, wu + 0.6, 1.5, -8.22, 1.0, 2.2, 0.1, "dark")
	_b(k, -3.7, 4.0, 10.02, 33.8, 0.18, 0.08, stone)
	# gable end away from the apse: one large traceried window in a stone surround, a small window in
	# the end of each aisle, a brick gable standing proud of the roof and corner buttresses
	_wu(k, -20.6, 3.0, 0.9, 3.6, 5.6, stone, "dark")
	for i in 4:
		_b(k, -20.71, 3.0, 0.9 + (i - 1.5) * 0.72, 0.06, 5.0 if i in [1, 2] else 4.2, 0.1, stone)
	_wu(k, -20.6, 1.2, 7.75, 1.0, 2.2, stone, "dark")
	_wu(k, -19.6, 1.2, -5.95, 1.0, 2.2, stone, "dark")
	_gable(k, -20.6, 10.0, 0.9, 0.5, 4.25, 10.3, brick)
	_b(k, -20.66, 9.9, 0.9, 0.12, 0.25, 9.4, stone)
	for sd: float in [-1.0, 1.0]:
		_b(k, -20.9, 0, 0.9 + sd * 4.3, 0.7, 8.0, 0.8, brick)
	return Landmarks._batch(k, "St Marks Church")


## St Augustine's, Rainham Road / Rock Avenue (Temple Moore, 1916; replaces the generic block). A long,
## tall church of grey ragstone rubble with stone dressings and no tower (image-search photographs):
## a west gable with a tall traceried window over a low gabled porch, stepped buttresses, a buttressed
## south wall with paired lancets high up, slate roofs, a wider double-gabled east part.
## u runs east along Rainham Road, v south towards it.
static func _st_augustine() -> Node3D:
	var k := _kit(Vector2(1241.35, 1705.88), Vector2(0.9721, 0.2345), 79.3)
	var brick := "gl_rag_aug"   # the walls are ragstone, not brick
	var slate := "gl_slate"
	_b(k, -8.3, 0, 3.5, 26.6, 8.2, 15.0, brick, true)
	_gable(k, -8.3, 8.2, 3.5, 27.0, 5.4, 15.6, slate)
	_b(k, 13.75, 0, 1.85, 17.5, 8.2, 17.5, brick, true)
	_gable(k, 13.75, 8.2, -2.5, 17.9, 4.6, 9.0, slate)
	_gable(k, 13.75, 8.2, 6.2, 17.9, 4.6, 9.0, slate)
	# brick gable ends standing just proud of the slates
	_gable(k, -21.7, 8.2, 3.5, 0.5, 5.6, 16.0, brick)
	_gable(k, 22.6, 8.2, -2.5, 0.5, 4.75, 9.3, brick)
	_gable(k, 22.6, 8.2, 6.2, 0.5, 4.75, 9.3, brick)
	_b(k, -18.8, 0, -7.6, 4.6, 5.0, 7.3, brick, true)
	_b(k, -18.8, 5.0, -7.6, 4.9, 0.25, 7.6, slate)
	_b(k, -23.3, 0, 6.2, 3.4, 3.6, 6.2, brick, true)
	_gable(k, -23.3, 3.6, 6.2, 3.4, 1.7, 6.2, brick)
	_gable(k, -23.15, 3.6, 6.2, 3.3, 1.8, 6.6, slate)
	_wu(k, -25.0, 0.1, 6.2, 1.6, 2.6)
	_b(k, 0.3, 8.2, 11.05, 44.6, 0.5, 0.3, "gl_dress")
	for i in 9:
		var bu := -21.2 + i * 5.4
		_b(k, bu, 0, 11.3, 0.8, 6.6, 0.9, brick)
		if i < 8:
			for o: float in [-0.6, 0.6]:
				_wv(k, bu + 2.7 + o, 4.4, 11.0, 0.55, 3.0)
	for i in 4:
		_b(k, -19.0 + i * 5.4, 4.4, -4.02, 0.7, 3.0, 0.1, "dark")
	# west gable: a tall traceried window in a stone surround, and stepped corner buttresses
	_wu(k, -21.6, 4.6, 3.5, 2.4, 5.0)
	for o: float in [-0.4, 0.4]:
		_b(k, -21.71, 4.6, 3.5 + o, 0.06, 4.4, 0.1, "gl_dress")
	for sd: float in [-1.0, 1.0]:
		_b(k, -22.0, 0, 3.5 + sd * 7.0, 0.9, 6.0, 1.0, brick)
		_b(k, -21.85, 6.0, 3.5 + sd * 7.0, 0.6, 2.2, 1.0, brick)
	# bus shelter on the Rainham Road pavement (its mapped outline is skipped)
	_b(k, 0.8, 2.3, 14.1, 4.4, 0.1, 1.3, "dark")
	_b(k, 0.8, 0.2, 13.55, 4.4, 2.1, 0.05, "glass")
	for su: float in [-2.1, 2.1]:
		_b(k, 0.8 + su, 0, 13.55, 0.08, 2.3, 0.08, "dark")
	return Landmarks._batch(k, "St Augustines Church")


## Gillingham station, Balmoral Road side (decoration on the generic red-brick block): the glazed
## single-storey entrance front under a flat white canopy fascia with a blue sign band. Kept flush,
## because the mapped building stands at the edge of the carriageway.
static func _station() -> Node3D:
	var k := _kit(Vector2(1377.81, 380.75), Vector2(-0.9429, 0.3331), 31.2)
	var q: Vector2 = k.c + k.ay * -13.0
	var hb := clampf(Terrain.height(q.x, q.y) - k.y0, 0.0, 8.0)
	# the generic block rises 8.7 m from the lowest (railway) side; leave it bare if the street is too high for the front to fit
	if hb > 4.4:
		return Landmarks._batch(k, "Gillingham Station")
	_b(k, -2.9, hb + 0.3, -12.06, 11.6, 3.0, 0.1, "glass")
	for i in 5:
		_b(k, -8.4 + i * 2.75, hb, -12.08, 0.18, 3.5, 0.14, "#e9e9e6")
	_b(k, -2.9, hb + 3.4, -12.1, 12.4, 0.7, 0.3, "#e9e9e6")
	_b(k, -2.9, hb + 3.5, -12.26, 6.0, 0.5, 0.04, "#1d3f8f")
	_b(k, 5.3, hb + 0.3, -8.9, 4.4, 3.0, 0.1, "glass")
	_b(k, 5.3, hb + 3.4, -8.95, 4.8, 0.7, 0.3, "#e9e9e6")
	return Landmarks._batch(k, "Gillingham Station")


## Will Adams Memorial and clock tower, Watling Street / Sovereign Boulevard (not a mapped building;
## placed on the mapped memorial point). Pale stone: a square pavilion base with corner piers on a
## round stepped plinth of red paving brick, dark plaques on the faces, and a square clock shaft with a
## round white dial on each face under a stepped, pointed cap. Sizes are by eye from photos.
static func _will_adams() -> Node3D:
	var c := Vector2(2196.6, 1970.6)
	var k := _kit(c, Vector2.RIGHT, Terrain.height(c.x, c.y) - 0.1)
	var st := "gl_portland_w"
	_c(k, 0, 0, 0, 3.6, 3.6, 0.3, "gl_brick_wall", 20)
	_c(k, 0, 0.3, 0, 3.0, 3.0, 0.3, "gl_brick_wall", 20)
	k.box(0, 0.6, 0, 3.8, 2.8, 3.8, st)
	for su: float in [-1.0, 1.0]:
		for sv: float in [-1.0, 1.0]:
			_b(k, su * 1.75, 0.6, sv * 1.75, 0.9, 3.2, 0.9, st)
		_b(k, su * 1.92, 1.3, 0, 0.06, 1.3, 1.5, "dark")
		_b(k, 0, 1.3, su * 1.92, 1.5, 1.3, 0.06, "dark")
	_b(k, 0, 3.4, 0, 4.1, 0.25, 4.1, st)
	_b(k, 0, 3.65, 0, 2.8, 0.6, 2.8, st)
	_b(k, 0, 4.25, 0, 1.8, 4.5, 1.8, st)
	for sd: float in [-1.0, 1.0]:
		# round clock dial near the top of each face: dark rim, white dial, two hands
		var r1 := _c(k, sd * 0.9, 7.7, 0, 0.62, 0.62, 0.08, "dark", 16)
		r1.basis = k.basis() * Basis(Vector3.BACK, PI * 0.5)
		var d1 := _c(k, sd * 0.93, 7.7, 0, 0.52, 0.52, 0.08, "#f1efe6", 16)
		d1.basis = k.basis() * Basis(Vector3.BACK, PI * 0.5)
		_b(k, sd * 0.98, 7.74, 0.0, 0.03, 0.4, 0.05, "dark")
		_b(k, sd * 0.98, 7.72, sd * 0.15, 0.03, 0.05, 0.3, "dark")
		var r2 := _c(k, 0, 7.7, sd * 0.9, 0.62, 0.62, 0.08, "dark", 16)
		r2.basis = k.basis() * Basis(Vector3.RIGHT, PI * 0.5)
		var d2 := _c(k, 0, 7.7, sd * 0.93, 0.52, 0.52, 0.08, "#f1efe6", 16)
		d2.basis = k.basis() * Basis(Vector3.RIGHT, PI * 0.5)
		_b(k, 0.0, 7.74, sd * 0.98, 0.05, 0.4, 0.03, "dark")
		_b(k, -sd * 0.15, 7.72, sd * 0.98, 0.3, 0.05, 0.03, "dark")
	_b(k, 0, 8.75, 0, 2.1, 0.3, 2.1, st)
	_b(k, 0, 9.05, 0, 1.4, 0.35, 1.4, st)
	_pyr(k, 0, 9.4, 0, 1.4, 0.55, st)
	return Landmarks._batch(k, "Will Adams Memorial")


# ---------------------------------------------------------------------------------------------
# York Avenue (ME7 5JG) and the streets round Medway Maritime Hospital and Brompton Academy.
# Seen in Street View, street by street: two-storey Victorian and Edwardian terraces, mostly painted
# render (cream, white, grey, buff) with some bare yellow stock brick (and red brick towards Byron Road
# and Rock Avenue); nearly every house has a single-storey bay window under a small tiled roof beside
# a recessed door, chimney stacks on the party walls and a low front wall. The hospital side of York
# Avenue and of Windmill Road is one long old red-brick wall about 2.4 m high; the Academy side of
# Marlborough Road is a green mesh fence with a hedge behind it.

## A light mesh builder for street dressing: no per-box nodes are made. Everything for one tile goes
## into one mesh with a surface per kind of material (flat paint plus one per photo texture actually
## used), so a tile of house fronts is at most SURF_TEX.size() draw calls instead of thousands of boxes.
## The colour given for a textured surface is the colour it should average to: it is stored per vertex
## as a tint of the photo.
const SURF_TEX := ["", "yellow_brick", "Bricks097", "Plaster001", "clay_roof_tiles_02", "large_sandstone_blocks_01", "roof_slates_02"]
const SURF_PER_M := [0.0, 0.6, 0.6, 0.5, 0.5, 0.6, 0.4]
const S_PAINT := 0
const S_STOCK := 1
const S_RED := 2
const S_RENDER := 3
const S_TILE := 4
const S_STONE := 5
const S_SLATE := 6


class Surf:
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()


class Quick:
	var surf: Array = []
	var mean: Array[Color] = []
	var s := 0

	func _init() -> void:
		for i in LmGillingham.SURF_TEX.size():
			surf.append(LmGillingham.Surf.new())
			mean.append(Color(String(Landmarks.TEX_MEAN.get(LmGillingham.SURF_TEX[i], "#888888"))))

	## Choose the surface the next pieces go on (one of the S_ constants).
	func on(i: int) -> void:
		s = i

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, cl: Color) -> void:
		var f: LmGillingham.Surf = surf[s]
		var t := LmGillingham._tint(s, cl, mean[s])
		f.v.append(a)
		f.v.append(b)
		f.v.append(c)
		f.v.append(a)
		f.v.append(c)
		f.v.append(d)
		for i in 6:
			f.nrm.append(n)
			f.col.append(t)

	## Upright panel on the map: centre p, unit direction ax, facing `out`, from height y up.
	func panel(p: Vector2, ax: Vector2, out: Vector2, y: float, wide: float, high: float, cl: Color) -> void:
		var h := ax * wide * 0.5
		var n := Vector3(out.x, 0, out.y)
		quad(Vector3(p.x - h.x, y, p.y - h.y), Vector3(p.x + h.x, y, p.y + h.y),
				Vector3(p.x + h.x, y + high, p.y + h.y), Vector3(p.x - h.x, y + high, p.y - h.y), n, cl)

	## Upright box: centre p, unit direction ax, bottom at y; top and four sides.
	func box(p: Vector2, ax: Vector2, y: float, along: float, high: float, deep: float, cl: Color) -> void:
		var ay := Vector2(-ax.y, ax.x)
		panel(p + ay * deep * 0.5, ax, ay, y, along, high, cl)
		panel(p - ay * deep * 0.5, ax, -ay, y, along, high, cl)
		panel(p + ax * along * 0.5, ay, ax, y, deep, high, cl)
		panel(p - ax * along * 0.5, ay, -ax, y, deep, high, cl)
		var hx := ax * along * 0.5
		var hz := ay * deep * 0.5
		var t := y + high
		quad(Vector3(p.x - hx.x - hz.x, t, p.y - hx.y - hz.y), Vector3(p.x + hx.x - hz.x, t, p.y + hx.y - hz.y),
				Vector3(p.x + hx.x + hz.x, t, p.y + hx.y + hz.y), Vector3(p.x - hx.x + hz.x, t, p.y - hx.y + hz.y), Vector3.UP, cl)

	func node(nm: String, far: float) -> Node3D:
		var root := Node3D.new()
		root.name = nm
		var am := ArrayMesh.new()
		for i in surf.size():
			var f: LmGillingham.Surf = surf[i]
			if f.v.is_empty():
				continue
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = f.v
			arr[Mesh.ARRAY_NORMAL] = f.nrm
			arr[Mesh.ARRAY_COLOR] = f.col
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(am.get_surface_count() - 1, LmGillingham._surf_mat(i))
		if am.get_surface_count() == 0:
			return root
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.visibility_range_end = far
		mi.visibility_range_end_margin = 30.0
		root.add_child(mi)
		return root


static var _paint_mat: StandardMaterial3D
static var _surf_mats := {}


static func _paint() -> StandardMaterial3D:
	if _paint_mat == null:
		_paint_mat = StandardMaterial3D.new()
		_paint_mat.vertex_color_use_as_albedo = true
		_paint_mat.vertex_color_is_srgb = true
		_paint_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint_mat.roughness = 0.9
	return _paint_mat


## Material of one Quick surface: the flat paint, or a photo texture (world-triplanar, as Landmarks.pbr)
## that takes its tint from the vertex colours. Vertex colours are stored in 8 bits, so they carry half
## the tint and the material's own colour doubles it back.
static func _surf_mat(i: int) -> StandardMaterial3D:
	if i == S_PAINT:
		return _paint()
	if _surf_mats.has(i):
		return _surf_mats[i]
	var id: String = SURF_TEX[i]
	var m := Landmarks.pbr(id, SURF_PER_M[i]).duplicate() as StandardMaterial3D
	m.albedo_color = Color(2.0, 2.0, 2.0) if m.albedo_texture != null else Color(String(Landmarks.TEX_MEAN.get(id, "#888888"))) * 2.0
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_surf_mats[i] = m
	return m


## Vertex colour that makes surface s average to the colour cl (see `_surf_mat`).
static func _tint(s: int, cl: Color, mean: Color) -> Color:
	if s == S_PAINT:
		return cl
	var t := Color(clampf(cl.r / maxf(mean.r, 0.05), 0.2, 2.0), clampf(cl.g / maxf(mean.g, 0.05), 0.2, 2.0), clampf(cl.b / maxf(mean.b, 0.05), 0.2, 2.0))
	t = t.lerp(Color.WHITE, 0.25)
	return Color(t.r * 0.5, t.g * 0.5, t.b * 0.5, 1.0)


## Which surface a house-front colour belongs on: bare yellow stock brick, bare red brick, or painted render.
static func _surf_of(hex: String) -> int:
	if hex in ["#b49a62", "#ab9058", "#bda36a"]:
		return S_STOCK
	if hex in ["#a2553f", "#9c4f3b"]:
		return S_RED
	return S_RENDER


static func _hash(x: float) -> float:
	return absf(fmod(sin(x * 12.9898) * 43758.5453, 1.0))


const ME7_RENDER := ["#e7e0cb", "#edece6", "#d9cba6", "#a3a5a8", "#b49a62", "#efe9da", "#c9b891", "#b49a62"]
const ME7_YELLOW := ["#b49a62", "#b49a62", "#ab9058", "#e7e0cb", "#edece6", "#b49a62", "#8f9196", "#bda36a"]
const ME7_RED := ["#a2553f", "#e7e0cb", "#a2553f", "#edece6", "#b49a62", "#d9cba6", "#9c4f3b", "#a3a5a8"]
const ME7_DOORS := ["#1d2f4f", "#5a1a1c", "#1f3a2a", "#151618", "#ecebe6", "#6b4a2e", "#3d4650"]


## House fronts for one tile, by rule from the mapped footprints. A wall up to 7 m long is one house;
## 7 to 11.5 m is taken as a gable end and left alone; longer walls are terraces cut into houses about
## 4.9 m wide. Each house: a painted or brick facing, a ground-floor bay with a tiled roof (shallower
## where the house stands on the pavement), a door in a white surround, two first-floor windows,
## a chimney stack on the party wall (terrace blocks only: single houses already have the game's)
## and a low front wall where there is a front garden. Nothing here is solid.
static func _me7_houses(key: String) -> Node3D:
	var q := Quick.new()
	var data: Array = ME7_HOUSES.get(key, [])
	for i in range(0, data.size() - 7, 8):
		_dress(q, Vector2(data[i], data[i + 1]), Vector2(data[i + 2], data[i + 3]), data[i + 4], data[i + 5], data[i + 6], int(data[i + 7]))
	return q.node("ME7 house fronts " + key, 330.0)


## One street wall a -> b (outside on the right), ground g, wall height hw, distance from the street centreline.
## Bare brick fronts go on the brick surfaces, painted ones on the render surface, bay roofs on clay
## tiles; glass, doors and painted joinery stay flat.
static func _dress(q: Quick, a: Vector2, b: Vector2, g: float, hw: float, dist: float, si: int) -> void:
	var glass := Color("#1e2733")
	var white := Color("#eeede8")
	var tile := Color("#8a4a36")
	var d := b - a
	var L := d.length()
	if L < 3.6 or (L > 7.0 and L < 11.5):
		return
	var n := 1 if L <= 7.0 else int(roundf(L / 4.9))
	var w := L / n
	var ax := d / L
	var out := Vector2(-ax.y, ax.x)
	var pal: Array = ME7_YELLOW if si in [0, 6, 10] else (ME7_RED if si in [11, 13] else ME7_RENDER)
	var top := g + hw
	var deep := 0.7 if dist >= 6.25 else (0.35 if dist >= 5.75 else 0.0)
	for j in n:
		var c := a + ax * (w * (j + 0.5))
		var h := _hash(a.x * 0.731 + a.y * 0.317 + j * 1.77)
		var ws: String = pal[int(h * 8.0) % 8]
		var wall := Color(ws)
		var wsf := _surf_of(ws)
		var f := c + out * 0.6
		var yb := clampf(Terrain.height(f.x, f.y), g - 0.4, g + 1.2)
		var sg := 1.0 if j % 2 == 0 else -1.0
		q.on(wsf)
		q.panel(c + out * 0.13, ax, out, yb - 0.4, w - 0.03, top - yb + 0.4, wall)
		# bay
		var bw := minf(2.3, w * 0.5)
		var bc := c - ax * (sg * w * 0.2)
		if deep > 0.0:
			if h < 0.6:
				q.on(S_RENDER)
				q.box(bc + out * (0.13 + deep * 0.5), ax, yb, bw, 2.75, deep, white)
			else:
				q.box(bc + out * (0.13 + deep * 0.5), ax, yb, bw, 2.75, deep, wall)
			q.on(S_TILE)
			q.box(bc + out * (0.13 + deep * 0.5), ax, yb + 2.75, bw + 0.3, 0.28, deep + 0.2, tile)
		q.on(S_PAINT)
		q.panel(bc + out * (0.15 + deep), ax, out, yb + 0.95, bw - 0.55, 1.45, glass)
		# door
		var dc := c + ax * (sg * w * 0.3)
		q.panel(dc + out * 0.15, ax, out, yb, 1.3, 2.4, white)
		q.panel(dc + out * 0.17, ax, out, yb + 0.1, 0.9, 2.0, Color(String(ME7_DOORS[int(h * 97.0) % 7])))
		# first floor
		if top - yb > 4.3:
			var y1 := minf(yb + 3.45, top - 1.75)
			q.panel(bc + out * 0.15, ax, out, y1 - 0.1, 1.5, 1.6, white)
			q.panel(bc + out * 0.17, ax, out, y1, 1.25, 1.35, glass)
			q.panel(dc + out * 0.15, ax, out, y1 - 0.1, 1.05, 1.6, white)
			q.panel(dc + out * 0.17, ax, out, y1, 0.8, 1.35, glass)
		if n > 1 and j > 0:
			# chimney stack on the party wall: the terrace's own brick
			q.on(S_STOCK if wsf == S_STOCK else S_RED)
			q.box(a + ax * (w * j) - out * 4.0, out, top - 0.3, 1.0, 3.2, 0.5, Color("#a58c5c") if wsf == S_STOCK else Color("#7a4a3a"))
		# front wall
		if dist >= 6.5:
			var gd := minf(dist - 5.6, 2.6)
			var wc := c - ax * (sg * 0.6) + out * gd
			var own := h > 0.5
			q.on(wsf if own else S_RENDER)
			q.box(wc, ax, minf(Terrain.height(wc.x, wc.y), yb + 0.3) - 0.2, w - 1.25, 0.95, 0.22, wall if own else Color("#b9b2a2"))
	q.on(S_PAINT)


# ---------------------------------------------------------------------------------------------
# Gillingham High Street: the paved precinct from Canterbury Street to the Balmoral Road end.
# The generic buildings there already carry a glazed shopfront and a name sign; what they lack is
# everything above it. Real street (Commons category "High Street, Gillingham, Kent" and its file
# descriptions; earlier Street View passes): two- and three-storey Victorian and Edwardian shop
# buildings, mostly yellow stock or red brick or painted render above the shops, sash windows with
# stone heads and sills, parapets and cornices; stone-fronted former banks (the Old Bank, the former
# Lloyds at 106-108), the ornate red-brick corner bank at the Canterbury Street end with its clock
# and copper-domed turret (image-search photographs; put on the mapped former bank), the 1922 former David
# Greig shop at 102-104 with a stone front and balustrade (now Card Factory), the Britannia and the
# Southern Belle pubs, the Conservative Club, and the long modern brick B&M block.

const HS_STOCK := ["#b49a62", "#a89060", "#bda36a"]
const HS_RED := ["#a2553f", "#96503c", "#8e4a3a"]
const HS_RENDER := ["#e7e0cb", "#edece6", "#d9cba6", "#c9cdd0", "#e3d3c0", "#dfe3dc"]


## Upper-storey fronts for every mapped wall facing the precinct. Nothing here is solid and nothing
## stands more than 0.5 m off its wall (pub signs 1.1 m, over the pavement, 3.4 m up).
static func _high_street() -> Node3D:
	var q := Quick.new()
	for i in range(0, HS_FRONTS.size() - 7, 8):
		_shop_front(q, Vector2(HS_FRONTS[i], HS_FRONTS[i + 1]), Vector2(HS_FRONTS[i + 2], HS_FRONTS[i + 3]), HS_FRONTS[i + 4], HS_FRONTS[i + 5], int(HS_FRONTS[i + 7]))
	return q.node("Gillingham High Street fronts", 420.0)


## One wall a -> b (outside on the right) above its shopfront. style: 0 by rule (brick or render by
## hash), 1 stone-fronted bank, 2 pub with a hanging sign, 3 modern brick block with strip windows,
## 4 red brick with stone bands (Conservative Club), 5 stone front with a balustrade, 6 pub, no sign,
## 7 the red-brick corner bank at the Canterbury Street end (white stone ground floor, stone bands,
## stepped gables, corner clock and copper-domed turret; placed on the mapped former bank there).
static func _shop_front(q: Quick, a: Vector2, b: Vector2, g: float, hw: float, style: int) -> void:
	var glass := Color("#1e2733")
	var white := Color("#eeede8")
	var stone := Color("#cfc8b6")
	var d := b - a
	var L := d.length()
	if L < 3.0:
		return
	var ax := d / L
	var out := Vector2(-ax.y, ax.x)
	var n := maxi(1, int(roundf(L / (6.5 if style == 3 else 5.6))))
	var w := L / n
	var top := g + hw
	for j in n:
		var c := a + ax * (w * (j + 0.5))
		var h := _hash(a.x * 0.531 + a.y * 0.713 + j * 2.31)
		var h2 := _hash(h * 91.7 + 0.37)
		var f := c + out * 0.6
		var yb := clampf(Terrain.height(f.x, f.y), g - 0.4, g + 1.35)
		var y0 := minf(yb + 3.55, top - 0.9)
		var sf := S_STOCK
		var wall := Color(String(HS_STOCK[int(h * 97.0) % 3]))
		var par := 0.3 + h2 * 0.45
		match style:
			1, 5:
				sf = S_STONE
				wall = stone
				par = 0.0 if style == 5 else 0.6
			2, 6:
				sf = S_RENDER
				wall = Color("#e9e2cf")
				par = 0.4
			3:
				sf = S_RED
				wall = Color("#8f5a45")
				par = 0.35
			4, 7:
				sf = S_RED
				wall = Color("#a2553f")
				par = 0.5
			_:
				if h >= 0.62:
					sf = S_RENDER
					wall = Color(String(HS_RENDER[int(h * 97.0) % 6]))
				elif h >= 0.4:
					sf = S_RED
					wall = Color(String(HS_RED[int(h * 97.0) % 3]))
		var stony := style in [1, 4, 5, 7]
		# facing and coping
		q.on(sf)
		q.panel(c + out * 0.13, ax, out, y0, w - 0.04, top + par - y0, wall)
		q.on(S_STONE)
		q.box(c + out * 0.03, ax, top + par, w, 0.12, 0.44, stone)
		if stony or h2 > 0.45:
			# cornice under the parapet
			q.box(c + out * 0.26, ax, top - 0.12, w, 0.24 if stony else 0.16, 0.3 if stony else 0.2, stone if sf != S_RENDER else wall)
		if style in [1, 5, 7]:
			# stone ground floor: piers at the ends of the unit and an entablature over the shop window
			var gcol := Color("#e4e0d4") if style == 7 else wall
			q.box(c + out * 0.25, ax, y0 - 0.3, w, 0.3, 0.3, gcol)
			for e: float in [-0.5, 0.5]:
				q.box(c + ax * (e * (w - 0.6)) + out * 0.23, ax, yb, 0.6, y0 - 0.3 - yb, 0.26, gcol)
		if style in [4, 7]:
			q.box(c + out * 0.16, ax, y0, w, 0.22, 0.1, stone)
			q.box(c + out * 0.16, ax, y0 + (top - y0) * 0.5 - 0.1, w, 0.2, 0.1, stone)
		if style == 7:
			# the corner bank: a stepped brick gable with stone cappings over each bay, and at the
			# street corner (the b end) a clock and a small turret under a green copper dome
			for gi in 3:
				var gw := w * (0.56 - gi * 0.17)
				q.on(S_RED)
				q.box(c + out * 0.03, ax, top + par + 0.12 + gi * 0.75, gw, 0.75, 0.4, wall)
				q.on(S_STONE)
				q.box(c + out * 0.03, ax, top + par + 0.87 + gi * 0.75, gw + 0.16, 0.1, 0.5, stone)
			if j == n - 1:
				var cp := b - ax * 1.2 - out * 0.9
				q.on(S_RED)
				q.box(cp, ax, top + par, 2.0, 1.5, 2.0, wall)
				q.on(S_PAINT)
				var cu := Color("#5aa58c")
				q.box(cp, ax, top + par + 1.5, 2.2, 0.5, 2.2, cu)
				q.box(cp, ax, top + par + 2.0, 1.7, 0.5, 1.7, cu)
				q.box(cp, ax, top + par + 2.5, 1.0, 0.45, 1.0, cu)
				q.box(cp, ax, top + par + 2.95, 0.12, 0.9, 0.12, cu)
				q.box(b - ax * 0.7 + out * 0.4, ax, yb + 5.0, 1.0, 1.0, 0.3, Color("#17181b"))
				q.panel(b - ax * 0.7 + out * 0.56, ax, out, yb + 5.1, 0.8, 0.8, Color("#f1efe6"))
				q.on(S_STONE)
		if style == 5:
			# balustrade
			q.box(c + out * 0.13, ax, top, w, 0.14, 0.3, stone)
			var nb := int(w / 0.45)
			for bi in nb:
				q.box(c + ax * ((bi + 0.5) / nb - 0.5) * w + out * 0.13, ax, top + 0.14, 0.16, 0.5, 0.16, stone)
			q.box(c + out * 0.13, ax, top + 0.64, w, 0.12, 0.3, stone)
		# upper windows
		var avail := top - y0
		var floors := clampi(int((avail - 0.3) / 2.8), 0, 3)
		if floors == 0 and avail >= 1.9:
			floors = 1
		for fl in floors:
			var fh := avail / floors
			var wh := minf(1.7, fh - 0.9)
			var wy := y0 + fl * fh + (fh - wh) * 0.45
			if style == 3:
				q.on(S_PAINT)
				q.panel(c + out * 0.15, ax, out, wy, w - 1.0, minf(wh, 1.3), white)
				q.panel(c + out * 0.17, ax, out, wy + 0.08, w - 1.16, minf(wh, 1.3) - 0.16, glass)
				for mi in 3:
					q.panel(c + ax * ((mi - 1) * (w - 1.16) * 0.25) + out * 0.19, ax, out, wy + 0.08, 0.07, minf(wh, 1.3) - 0.16, white)
				continue
			var nw := 2 if w >= 4.4 else 1
			if stony and w >= 6.6:
				nw = 3
			var ww := 1.05 if not stony else 1.2
			for wi in nw:
				var wc := c + ax * (((wi + 0.5) / nw - 0.5) * w)
				if stony or sf == S_RENDER:
					# moulded surround in stone (or painted render)
					q.on(S_STONE if stony else S_RENDER)
					q.box(wc + out * 0.16, ax, wy - 0.16, ww + 0.44, wh + 0.4, 0.08, stone if stony else white)
				else:
					# brick front: stone head and sill
					q.on(S_STONE)
					q.box(wc + out * 0.17, ax, wy + wh, ww + 0.36, 0.24, 0.1, stone)
					q.box(wc + out * 0.19, ax, wy - 0.12, ww + 0.3, 0.12, 0.14, stone)
				q.on(S_PAINT)
				q.panel(wc + out * 0.21, ax, out, wy, ww, wh, white)
				q.panel(wc + out * 0.22, ax, out, wy + 0.07, ww - 0.14, wh - 0.14, glass)
				q.panel(wc + out * 0.23, ax, out, wy + wh * 0.5 - 0.03, ww - 0.14, 0.06, white)
		if style in [2, 6]:
			# pub front: dark painted pilasters and fascia round the ground floor
			q.on(S_PAINT)
			var pubc := Color("#1f3a2a")
			q.box(c + out * 0.2, ax, y0 - 0.45, w, 0.45, 0.16, pubc)
			for e: float in [-0.5, 0.0, 0.5]:
				q.box(c + ax * (e * (w - 0.4)) + out * 0.2, ax, yb, 0.4, y0 - 0.45 - yb, 0.16, pubc)
			if style == 2 and j == 0:
				q.box(c + out * 0.68, out, yb + 4.35, 1.1, 0.06, 0.06, Color("#1a1a1a"))
				q.box(c + out * 0.8, out, yb + 3.45, 0.7, 0.85, 0.07, Color("#6b1f24"))
	q.on(S_PAINT)


## The north side of York Avenue between College Avenue and Frederick Road has no mapped buildings,
## though the street there is solid terraces (seen from 36 York Avenue, both ways). These blocks fill
## the empty stretch: four houses to a block, each block level on its own ground so the row steps
## with the street. Plan is by rule (4.9 m houses, front wall 7.3 m from the centreline, 8.5 m deep,
## walls 5.2 m and ridge 8.2 m like the mapped terraces of the next streets), not surveyed.
const ME7_YORK_NEW := [812.1, 949.8, 829.8, 958.3, 829.8, 958.3, 847.5, 966.8, 847.5, 966.8, 865.1, 975.3, 865.1, 975.3, 882.8, 983.9, 882.8, 983.9, 900.4, 992.4, 900.4, 992.4, 918.1, 1000.9, 918.1, 1000.9, 935.7, 1009.4, 935.7, 1009.4, 953.4, 1017.9, 953.4, 1017.9, 962.2, 1022.1]


static func _york_terrace(key: String) -> Array:
	var out: Array = []
	var q := Quick.new()
	for i in range(0, ME7_YORK_NEW.size() - 3, 4):
		var a := Vector2(ME7_YORK_NEW[i], ME7_YORK_NEW[i + 1])
		var b := Vector2(ME7_YORK_NEW[i + 2], ME7_YORK_NEW[i + 3])
		var mid := (a + b) * 0.5
		if _tile_of(mid.x, mid.y) != key:
			continue
		var d := b - a
		var L := d.length()
		var ax := d / L
		var back := Vector2(ax.y, -ax.x)
		var lo := minf(Terrain.height(a.x, a.y), minf(Terrain.height(b.x, b.y), Terrain.height(mid.x, mid.y)))
		var hi := maxf(Terrain.height(a.x, a.y), maxf(Terrain.height(b.x, b.y), Terrain.height(mid.x, mid.y)))
		var k := _kit(mid + back * 4.25, ax, lo - 0.4)
		var H := hi - lo + 5.6
		_b(k, 0, 0, 0, L, H, 8.5, "gl_stock", true)
		_gable(k, 0, H, 0, L - 0.2, 3.0, 8.9, "gl_slate")
		_gable(k, 0, H, 0, L, 2.86, 8.5, "gl_stock")
		out.append(Landmarks._batch(k, "York Avenue terrace %d" % i))
		_dress(q, a, b, hi, 5.2, 7.3, 0)
	out.append(q.node("York Avenue terrace fronts " + key, 330.0))
	return out


static func _tile_of(x: float, z: float) -> String:
	return "%d_%d" % [int(floor(x / 1000.0)), int(floor(z / 1000.0))]


## The hospital's boundary wall for one tile: old red brick, about 2.4 m, darker coping, a pier every
## few pieces. Solid. It stands 5.65 m from the street centreline, behind the 2.1 m pavement.
static func _me7_wall(key: String) -> Node3D:
	var k := _flat(0.0)
	var brick := "gl_brick_wall"
	var m := 0
	for i in range(0, ME7_WALL.size() - 3, 4):
		var a := Vector2(ME7_WALL[i], ME7_WALL[i + 1])
		var b := Vector2(ME7_WALL[i + 2], ME7_WALL[i + 3])
		var mid := (a + b) * 0.5
		if _tile_of(mid.x, mid.y) != key:
			continue
		var d := b - a
		var L := d.length()
		var ya := Terrain.height(a.x, a.y)
		var yb := Terrain.height(b.x, b.y)
		var lo := minf(ya, yb) - 0.4
		var hi := maxf(ya, yb) + 2.4
		var turn := Basis(Vector3.UP, -atan2(d.y, d.x))
		var before := k.shapes.size()
		var wall := _b(k, mid.x, lo, mid.y, L + 0.2, hi - lo, 0.34, brick, true)
		wall.basis = turn
		# the collision faces were taken before the turn: rebuild them for the turned box
		k.shapes.resize(before)
		var faces := (wall.mesh as BoxMesh).get_faces()
		for f in faces.size():
			k.shapes.append(wall.transform * faces[f])
		var cope := _b(k, mid.x, hi, mid.y, L + 0.24, 0.12, 0.46, "gl_brick_dark")
		cope.basis = turn
		if m % 3 == 0:
			var pier := _b(k, a.x, lo, a.y, 0.56, hi - lo + 0.2, 0.56, brick)
			pier.basis = turn
		m += 1
	return Landmarks._batch(k, "Hospital wall " + key)


static var _mesh_mat: StandardMaterial3D


## Brompton Academy's Marlborough Road boundary: dark green weld-mesh fence about 2 m high on posts,
## with the hedge that grows behind it. Not solid. The school buildings stand back behind trees and
## were not seen from the street, so they are left as the generic blocks.
static func _academy_fence() -> Node3D:
	if _mesh_mat == null:
		_mesh_mat = StandardMaterial3D.new()
		_mesh_mat.albedo_color = Color(0.13, 0.33, 0.2, 0.5)
		_mesh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mesh_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var k := _flat(0.0)
	for i in range(0, ME7_FENCE.size() - 3, 4):
		var a := Vector2(ME7_FENCE[i], ME7_FENCE[i + 1])
		var b := Vector2(ME7_FENCE[i + 2], ME7_FENCE[i + 3])
		var d := b - a
		var L := d.length()
		var mid := (a + b) * 0.5
		var y := minf(Terrain.height(a.x, a.y), Terrain.height(b.x, b.y)) - 0.1
		var turn := Basis(Vector3.UP, -atan2(d.y, d.x))
		var mesh := _b(k, mid.x, y, mid.y, L, 2.1, 0.03, "#215433")
		mesh.basis = turn
		mesh.material_override = _mesh_mat
		_b(k, a.x, y, a.y, 0.07, 2.2, 0.07, "#1c4a2c")
		var back := Vector2(d.y, -d.x) / L
		var hedge := _b(k, mid.x - back.x * 0.9, y, mid.y - back.y * 0.9, L, 1.7, 1.1, "#3f6a2c")
		hedge.basis = turn
	return Landmarks._batch(k, "Brompton Academy fence")


const ME7_STREETS := ["York Avenue", "May Road", "College Avenue", "Belmont Road", "Vicarage Road", "Stafford Street", "Marlborough Road", "Windmill Road", "Waterloo Road", "Wellington Road", "Shakespeare Road", "Rock Avenue", "Copenhagen Road", "Byron Road"]
## Street-facing wall of each mapped house near ME7 5JG, by tile: ax, az, bx, bz (outside on the right of a->b),
## LIDAR ground, wall height, distance from the street centreline, street index. Made from data/tiles.
const ME7_HOUSES := {
	"0_0": [893.6,889.4,887.6,901.3,58.8,4.7,4,3, 914.2,827,909.2,860.8,56.4,4.9,4.6,3, 917.6,812.8,916.8,817.2,55.9,6.5,5.2,3, 918.3,808.3,917.6,812.8,55.8,5.1,6.8,3, 919.1,803.9,918.3,808.3,55.7,5.6,5.2,3, 927,739.1,925.5,748.8,53.5,5.1,3.4,3, 930.2,725.5,933.6,737.4,52.6,4.9,7.4,3, 760.1,915,761.5,910.2,60.9,5.6,10.5,2, 761.5,910.2,762.8,905.5,60.7,6.1,10.7,2, 762.8,905.5,764.1,901.1,60.6,5.7,10.7,2, 764.1,901.1,765.2,896.3,60.5,5.8,10.4,2, 765.2,896.3,766.5,891.6,60.3,4.4,10.9,2, 766.5,891.6,767.7,887,60.2,5.7,10.6,2, 767.7,887,769,882.3,60.1,5.5,10.4,2, 769,882.3,770.3,877.2,59.9,4.8,11.1,2, 770.3,877.2,771.4,873,59.7,5.2,10.6,2, 771.4,873,772.5,868.8,59.5,5,10.7,2, 772.5,868.8,773.5,864.8,59.4,5.6,10.8,2, 773.5,864.8,774.6,860.8,59.2,5.8,10.6,2, 774.6,860.8,775.7,856.5,59.1,5.5,11.1,2, 776.5,920.9,775.5,925.3,61.1,5.6,7.2,2, 777.5,916.7,776.5,920.9,61,5.4,7,2, 775.7,856.5,778.1,847.4,58.8,5.6,11.3,2, 778.6,912.1,777.5,916.7,60.9,4.7,7.6,2, 779.5,908,778.6,912.1,60.8,5.7,6.5,2, 780.7,903.4,779.5,908,60.6,5.3,7.3,2, 781.7,899,780.7,903.4,60.5,5.2,6.5,2, 783.9,890.1,782.8,894.5,60.1,5.5,7.1,2, 786.2,881.1,785.1,885.6,59.7,5.5,6.9,2, 792.8,855.9,791.7,860.4,58.9,5.6,5.9,2, 794,851.4,792.8,855.9,58.7,4.7,5.7,2, 795.2,846.8,794,851.4,58.4,5,6.6,2, 796.4,842.3,795.2,846.8,58.3,5.6,5.9,2, 797.5,837.8,796.4,842.3,58.2,5.4,5.4,2, 799.8,828.5,797.5,837.1,57.9,4.3,5,2, 802.3,760.9,803.5,756.9,55.6,5,11.2,2, 806.6,747.7,808,742.9,55,5.3,10.8,2, 810.3,734.3,811.7,729.9,54.6,6,11.1,2, 811.7,729.9,813,725.4,54.6,5.3,10.6,2, 813,725.4,814.3,721.1,54.4,5.3,10.5,2, 814.3,721.1,815.5,716.6,54.3,4.6,11.1,2, 815.5,716.6,816.8,712.2,54.2,5.5,10.3,2, 816.8,712.2,818,708,54,5.9,10.6,2, 818,708,819.4,703.5,53.8,4.5,10.5,2, 818.8,766.1,815.4,777.1,55.5,5,6.7,2, 820.1,761.7,818.8,766.1,55.4,6.7,6.5,2, 819.2,786.3,818.5,790,56.4,4.4,12.3,2, 819.4,703.5,820.7,699.1,53.7,5.1,10.1,2, 822.6,752.9,821.3,757.3,55.1,4.5,6.2,2, 820.7,699.1,821.8,694.9,53.5,5.9,10.8,2, 823.9,748.4,822.6,752.9,54.9,4.7,7,2, 821.8,694.9,823.1,690.6,53.4,6,10.1,2, 825.2,744,823.9,748.4,54.8,4.7,6.7,2, 823.1,690.6,824.5,686.1,53.2,7.1,10.2,2, 824.5,686.1,825.7,682,52.9,6.3,10.3,2, 826.5,739.6,825.2,744,54.7,5.4,6.5,2, 827.8,735.2,826.5,739.6,54.6,4.2,7.7,2, 829.1,730.8,827.8,735.2,54.5,5.7,6.6,2, 827.7,681.4,829.5,676.3,52.6,6.9,8,2, 831.6,722,830.3,726.4,54.3,5,7.2,2, 829.5,676.3,831,671.8,52.7,4.1,7.8,2, 832.9,717.5,831.6,722,54.1,4,6.6,2, 831,671.8,832.4,667.2,52.4,5.8,8.6,2, 834.2,713.1,832.9,717.5,53.9,5,7.5,2, 832.4,667.2,833.9,662.9,52.4,5.6,8,2, 835.5,708.7,834.2,713.1,53.8,5,7,2, 833.9,662.9,835.2,659.1,52.2,5.5,8.7,2, 836.8,704.3,835.5,708.7,53.7,4.4,6.9,2, 835.2,659.1,836.8,654.6,52,6.3,8.3,2, 838.1,699.9,836.8,704.3,53.6,4.2,8,2, 839.4,695.5,838.1,699.9,53.4,4.2,7,2, 838.3,650.5,839.7,646.6,51.6,6.2,8.8,2, 839.7,646.6,841.2,642.5,51.3,6,8.2,2, 841.9,686.7,840.6,691.1,52.8,5.2,7.5,2, 841.2,642.5,842.8,638.2,50.9,5.5,9.2,2, 842.8,638.2,844.6,633.3,50.6,4.1,8.4,2, 865.1,618.6,861.9,629.1,49.2,4.9,7.3,2, 752.6,729.1,751,734.3,55.4,6.2,7.6,6, 753.8,724.8,752.6,729.1,55.2,6.5,6.9,6, 755,720.6,753.8,724.8,54.8,5.2,7.2,6, 756.4,715.9,755,720.6,54.7,5.7,7.7,6, 757.9,711.6,756.4,715.9,54.5,4.4,7.1,6, 759.2,707.1,757.9,711.6,54.3,4.4,7.6,6, 760.8,702.5,759.2,707.1,54.2,5.9,8,6, 762.3,697.5,760.8,702.5,54.1,5.9,7.6,6, 763.5,693.2,762.3,697.5,54,4.8,8,6, 764.9,688.6,763.5,693.2,53.7,6.4,8.4,6, 766.1,684.5,764.9,688.6,53.5,5.8,8.8,6, 766.5,679.4,766.4,683.3,53.3,5.8,8.9,6, 766.6,670.4,766.6,674.5,52.8,5.8,8,6, 766.6,674.5,766.5,679.4,53,4.2,7.9,6, 766.7,661.2,766.7,665.4,52.4,4.5,6.7,6, 766.7,665.4,766.6,670.4,52.5,6.2,6.5,6, 766.8,657,766.7,661.2,52.3,6,6.9,6, 766.9,652.4,766.8,657,52.2,6,6.5,6, 767,615.7,766.9,620.6,50.8,6.2,10.4,6, 766.9,620.6,767,625.1,50.8,6.1,9.3,6, 767,606.8,767,611.1,50.3,6.4,10.4,6, 767,611.1,767,615.7,50.5,5.5,10,6, 767,625.1,767,629.3,51,6.5,9.2,6, 767,629.3,767,634.3,51.1,6.7,9.1,6, 767,634.3,767,638.6,51.5,5.5,8.4,6, 767,638.6,767,643.4,51.6,7.2,8.7,6, 767,643.4,767,647.7,51.8,4.7,7.9,6, 767,647.7,766.9,652.4,51.8,6.1,7.1,6, 805.7,876,788.7,871.5,59.3,4,5.6,1, 836.1,890.3,832.5,888.8,59.3,4.9,7.1,1, 839.7,892.3,836.1,890.3,59.3,5.2,8.1,1, 843.3,894,839.7,892.3,59.4,5.6,7.3,1, 824.5,869.8,876.6,895.7,58.5,4.6,6.9,1, 799.8,600.6,794.5,600.5,49.9,4,8.3,5, 803.8,600.7,799.8,600.6,49.9,4.1,7.8,5, 795.9,586.7,801.8,586.8,49.4,6.2,6.6,5, 808.1,600.8,803.8,600.7,49.9,6.8,7.9,5, 812.2,600.8,808.1,600.8,49.8,4.2,8.6,5, 820.5,600.9,816.5,600.9,49.6,7.3,8.4,5, 815.7,588.7,822.5,588.5,48.9,5.8,4.8,5, 824,600.9,820.5,600.9,49.4,4.2,8.2,5, 828.6,601,824,600.9,49.4,5.3,8.3,5, 833,601,828.6,601,49.6,5.8,9,5, 842.2,602,837.5,601.1,49.7,5.2,8.9,5, 849.8,604.4,845.5,603.1,49.3,6.4,9.7,5, 854.7,605.9,849.8,604.4,49.2,4.1,7.9,5, 856.3,588,859.4,590.4,48.7,4.8,8.9,5, 859.4,590.4,862.3,592.7,48.8,5.2,8.6,5, 868.6,597.7,871.4,599.9,48.8,4.2,8.3,5, 978.3,633.8,982.4,635,48.6,5.9,8.2,5, 851.4,684.3,843.3,682,52.7,4.7,6.4,4, 847.5,674.1,851.6,675.6,51.7,5.2,5.7,4, 851.6,675.6,855.7,677,51.7,4.3,4.1,4, 855.7,677,859.7,678.4,51.6,5.7,6.3,4, 859.7,678.4,863.8,679.9,51.5,5.6,4.2,4, 863.8,679.9,867.8,681.3,51.5,5,6,4, 878.4,696.7,874.3,695.2,52.5,4.6,8.2,4, 871.9,682.8,876,684.2,51.5,4.4,5.3,4, 886.6,699.6,882.5,698.1,52.5,6.3,7.8,4, 880,685.6,884.1,687.1,51.5,4.7,4.8,4, 884.1,687.1,888.2,688.5,51.5,4.2,5.2,4, 894.9,702.5,890.7,701,52.5,5.7,7.4,4, 888.2,688.5,892.2,690,51.5,5.4,4.4,4, 892.2,690,896.3,691.4,51.6,4.9,5.8,4, 896.3,691.4,902.7,693.5,51.5,5.6,4.3,4, 937,703.2,945.6,703.7,51.1,4.5,5.9,4, 946.9,696,945.6,703.7,51.2,4.8,12.5,4, 948.6,704.5,952.6,705.3,51.2,5.7,7.1,4, 952.6,705.3,956.7,706,51.2,5.8,6.2,4, 956.7,706,960.4,706.7,51.1,5.2,6.3,4, 960.4,706.7,965.9,707.7,51.1,5.5,6.8,4, 965.9,707.7,969.6,708.4,51.1,5.2,6.5,4, 969.6,708.4,974.1,709.1,51.1,4.8,6,4, 974.1,709.1,978.1,709.7,51.1,5.3,6.7,4, 978.1,709.7,982,710.2,51.1,4.1,6.3,4, 702.3,896.5,710.8,899.3,59.6,5.8,6.4,0, 716.7,902.3,728.9,906.3,60.9,6.7,8.1,0, 750.4,917.2,758.4,921.2,61.1,4.6,7.8,0, 774.7,929.7,785.5,934.9,61.2,5,7.6,0, 808.1,944.8,811.7,946.6,61.2,5,8,0],
	"0_1": [928.7,1330.8,936,1334.7,70,6.2,5.8,13, 978.2,1346.7,982.2,1348,70.1,5.2,6.8,13, 982.2,1348,986.2,1349.2,70.2,5.3,7.6,13, 993.3,1367.8,989.2,1366.4,71,5,8.9,13, 986.2,1349.2,990.2,1350.5,70.3,4.7,7,13, 997.4,1369.1,993.3,1367.8,71,4.8,9.1,13, 990.2,1350.5,994.3,1351.9,70.3,4.5,7.4,13, 1001.4,1370.5,997.4,1369.1,71,5.1,9.1,13, 994,1353.1,998.1,1354.3,70.5,5.2,5.9,13, 895.1,1386.8,888.8,1392.3,69.6,5.5,6,7, 933.2,1322.6,931,1326.7,69.9,5.3,6.7,7, 935.4,1318.5,933.2,1322.6,69.8,5.4,6.1,7, 937.7,1314.5,935.4,1318.5,69.7,4.8,6.2,7, 939.9,1310.4,937.7,1314.5,69.6,4.9,6.7,7, 942.1,1306.3,939.9,1310.4,69.6,5.3,6.4,7, 944.4,1302.3,942.1,1306.3,69.5,5.8,6.1,7, 946.6,1298.2,944.4,1302.3,69.3,6.8,6.4,7, 949,1293.8,946.6,1298.2,69,6,6.7,7, 951.3,1290.1,949,1293.8,68.9,5.5,5.7,7, 953.6,1286.3,951.3,1290.1,68.8,5.7,6.4,7, 955.8,1282.6,953.6,1286.3,68.8,6.9,5.9,7, 958.3,1278,955.8,1282.6,68.7,4.8,5.5,7, 963,1270.7,960.7,1274.2,68.5,4.6,5.1,7, 965.4,1266.9,963,1270.7,68.4,4.7,5.6,7, 970.1,1259.6,967.8,1263.2,68,4.5,4.8,7, 972.5,1255.8,970.1,1259.6,67.9,5.1,5.3,7, 975,1252.1,972.5,1255.8,67.8,5.1,5.7,7, 984.6,1237.4,982.2,1241.1,67.3,4.8,5.8,7, 987.7,1208.6,1003.5,1178.6,65.3,4.8,6.7,7, 987.7,1231.9,984.7,1237.1,66.9,6.6,5.2,7, 898.4,1006.7,892.5,1003.7,62.4,6.2,8.8,0],
	"1_0": [1039.2,725.2,1034.8,723.8,50.8,4.6,10.3,12, 1043.6,726.5,1039.2,725.2,50.5,6.9,9.6,12, 1048,727.8,1043.6,726.5,50.5,6.7,9.7,12, 1052.4,729.2,1048,727.8,50.5,5.6,10,12, 1056.8,730.5,1052.4,729.2,50.5,8.2,9.6,12, 1061.1,731.8,1056.8,730.5,50.7,7.5,9.9,12, 1065.5,733.2,1061.1,731.8,50.9,5.9,9.9,12, 1069.9,734.5,1065.5,733.2,51.1,6.3,9.6,12, 1074.2,716.6,1082,719,50.2,6.8,9.1,12, 1078.7,737.2,1074.3,735.9,51.2,6.8,9.9,12, 1083.1,738.5,1078.7,737.2,51.2,7.5,9.7,12, 1087.5,739.9,1083.1,738.5,51.2,5.8,10.4,12, 1091.9,741.2,1087.5,739.9,51.2,6.2,9.7,12, 1096.6,742.7,1091.9,741.2,51.2,6.1,10.2,12, 1101.2,744.1,1096.6,742.7,51.3,7.3,10.7,12, 1105.8,745.4,1101.2,744.1,51.3,7.8,10.5,12, 1110.3,746.8,1105.8,745.4,51.4,7.1,11.2,12, 1118.6,749.4,1114.4,748.1,51.4,6.6,11.6,12, 1123.3,750.8,1118.6,749.4,51.3,6.7,12.3,12, 1119.4,728.4,1125.8,730,49.7,7.1,8.9,12, 1127.8,752.2,1123.3,750.8,51.1,6.1,12.2,12, 1132.3,753.6,1127.8,752.2,51.1,6.1,12.9,12, 1136.9,754.9,1132.3,753.6,51.1,6.4,13,12, 1131.1,731.9,1145,736,50.4,5.4,7.7,12, 1150.5,759.1,1146,757.7,51.1,6.6,13.9,12, 1155,760.5,1150.5,759.1,51,7,14,12, 1159.6,761.9,1155,760.5,50.9,7.2,14.6,12, 1164.1,763.2,1159.6,761.9,50.7,6.3,14.3,12, 1168.6,764.6,1164.1,763.2,50.6,5.7,14.5,12, 1173.2,766,1168.6,764.6,50.4,7.2,14.8,12, 1177.7,767.4,1173.2,766,50.1,7.6,14.7,12, 1182.3,768.8,1177.7,767.4,49.8,8.9,15.1,12, 1187.2,770.3,1182.3,768.8,49.9,8.2,15.2,12, 1191.7,771.6,1187.2,770.3,50.1,7.9,14.7,12, 1196.2,773,1191.7,771.6,50.6,6.9,14.5,12, 1168.7,740.4,1193.3,747.7,49.2,4.6,8.6,12, 1200.6,774.4,1196.2,773,50.8,5.5,14.6,12, 1205.1,775.7,1200.6,774.4,50.9,6.2,14.5,12, 1214,778.4,1209.5,777.1,50.7,6.8,14.1,12, 1218.4,779.8,1214,778.4,50.5,4,13.9,12, 1222.8,781.1,1218.4,779.8,50.5,7.2,13.2,12, 1196.9,748.8,1219.5,756.7,48.9,5,8.6,12, 1227.3,782.5,1222.8,781.1,50.6,4.9,12.6,12, 1231.7,783.9,1227.3,782.5,50.7,7.3,12.6,12, 1236.2,785.2,1231.7,783.9,50.6,6.8,11.6,12, 1240.6,786.6,1236.2,785.2,50.5,4.7,11.2,12, 1247.8,788.9,1242.6,787.4,50.5,7.2,10.6,12, 1251.9,790.2,1247.8,788.9,50.7,6,10.5,12, 1256.1,791.4,1251.9,790.2,50.8,6.8,9.4,12, 1260.2,792.7,1256.1,791.4,50.7,5.5,9.3,12, 989.3,950.3,998.8,958.6,57.5,4.9,7.5,1, 1041.6,822.5,1037.2,814.3,54,5.7,12.1,8, 1052.2,796.2,1056.3,797.5,53.1,7.5,10.9,8, 1056.3,797.5,1060.5,798.8,53.1,6.1,8.8,8, 1060.5,798.8,1064.6,800.1,53.1,7,8.3,8, 1064.6,800.1,1068.8,801.4,53.2,5.3,8,8, 1068.8,801.4,1073,802.7,53.3,7.8,8.8,8, 1073,802.7,1077.1,804,53.3,7.7,7.9,8, 1077.1,804,1081.3,805.3,53.3,5.9,8.8,8, 1081.3,805.3,1085.5,806.6,53.3,6.3,7.7,8, 1085.5,806.6,1089.6,807.9,53.2,7.2,8.3,8, 1092.2,823.9,1087.3,822.5,53.7,4.2,8.3,8, 1089.6,807.9,1093.8,809.2,53.2,6.8,7.8,8, 1097.1,825.3,1092.2,823.9,53.8,5.6,7.1,8, 1093.8,809.2,1097.9,810.4,53.2,6.4,7.9,8, 1097.9,810.4,1102.1,811.7,53.2,5.5,8.1,8, 1109.3,829.6,1104.1,828,53.7,5.3,7.8,8, 1102.1,811.7,1106.3,813,53.3,7.1,7.7,8, 1106.3,813,1110.4,814.3,53.3,7.5,8.4,8, 1114.8,830.9,1110.4,829.6,53.7,4.9,8.3,8, 1110.4,814.3,1114.6,815.6,53.4,5.8,7.4,8, 1119.3,832.3,1114.8,830.9,53.7,6.4,7.3,8, 1114.6,815.6,1118.7,816.9,53.4,7.6,8.6,8, 1123.7,833.6,1119.3,832.3,53.7,6,7.6,8, 1118.7,816.9,1122.9,818.2,53.4,5.9,7.4,8, 1128.1,835,1123.7,833.6,53.7,6.7,7.8,8, 1122.9,818.2,1127.1,819.5,53.3,7.5,8.1,8, 1132.5,836.3,1128.1,835,53.7,5.5,7.2,8, 1127.1,819.5,1131.2,820.8,53.2,7.3,7.5,8, 1137,837.6,1132.5,836.3,53.6,7.8,8.4,8, 1131.2,820.8,1135.4,822.1,53.2,5.5,7.7,8, 1141.4,839,1137,837.6,53.6,7.2,7.1,8, 1135.4,822.1,1139.6,823.4,53.2,7.1,7.8,8, 1145.8,840.3,1141.4,839,53.6,7.4,7.6,8, 1139.6,823.4,1143.7,824.7,53.3,7.5,7.4,8, 1150.2,841.7,1145.8,840.3,53.6,5.9,7.4,8, 1143.7,824.7,1147.9,826,53.3,5.7,8.2,8, 1154.6,843,1150.2,841.7,53.4,6.7,7.1,8, 1147.9,826,1152,827.3,53.3,7.7,7.3,8, 1159.1,844.3,1154.6,843,53.4,6.5,8,8, 1152,827.3,1156.2,828.6,53.3,6.7,8.5,8, 1163.5,845.7,1159.1,844.3,53.4,6.2,6.9,8, 1156.2,828.6,1160.4,829.8,53.2,7.6,7.4,8, 1167.9,847,1163.5,845.7,53.3,6.2,7.7,8, 1160.4,829.8,1164.5,831.1,53.1,7.6,8.1,8, 1172.3,848.4,1167.9,847,53.3,6.5,7.2,8, 1164.5,831.1,1168.7,832.4,53,5.9,7.5,8, 1176.8,849.7,1172.3,848.4,53.3,6.8,7.1,8, 1168.7,832.4,1172.8,833.7,52.8,7,7.7,8, 1181.2,851,1176.8,849.7,53.3,6.5,7.8,8, 1172.8,833.7,1177,835,52.7,5.6,7.8,8, 1177,835,1181.2,836.3,52.6,7.4,7.4,8, 1185.6,852.4,1181.2,851,53.3,6.5,6.8,8, 1181.2,836.3,1185.3,837.6,52.6,7.6,8.2,8, 1190,853.7,1185.6,852.4,53.3,5.4,7.8,8, 1185.3,837.6,1189.5,838.9,52.6,6.4,7.2,8, 1194.5,855.1,1190,853.7,53.3,5.6,7,8, 1189.5,838.9,1193.7,840.2,52.7,7.8,8.3,8, 1198.9,856.4,1194.5,855.1,53.2,5.8,7.1,8, 1193.7,840.2,1197.8,841.5,52.8,7.4,7.2,8, 1197.8,841.5,1202,842.8,52.8,7.1,7.8,8, 1204,858.2,1199.7,856.9,53.2,6.6,8.2,8, 1202,842.8,1206.1,844.1,52.6,5.9,7.4,8, 1208.3,859.5,1204,858.2,53.1,7.6,6.9,8, 1206.1,844.1,1210.3,845.4,52.5,5.1,7.5,8, 1210.3,845.4,1214.5,846.6,52.5,6.9,7.8,8, 1217,862.2,1212.7,860.8,53,5.3,7.1,8, 1214.5,846.6,1218.6,847.9,52.6,6.8,7.4,8, 1218.6,847.9,1222.8,849.2,52.6,7.2,8.3,8, 1222.8,849.2,1226.9,850.5,52.6,7.5,7.2,8, 1226.9,850.5,1231.1,851.8,52.6,6.1,8.3,8, 1237.1,999.5,1239.5,996,58,5.3,11.1,9, 1239.5,996,1241.8,992.5,58.1,5.8,10.5,9, 1241.8,992.5,1244.2,989,57.7,5.8,10.7,9, 1244.2,989,1246.6,985.5,57.4,5.3,10.7,9, 1246.6,985.5,1249,981.9,57.5,5.3,10.4,9, 1249,981.9,1251.4,978.4,57.4,5.4,10.6,9, 1251.4,978.4,1253.8,974.9,57.2,5.2,10.6,9, 1256.1,971.4,1258.5,967.9,56.9,5.6,10.7,9, 1258.5,967.9,1260.9,964.4,56.8,5.4,10.3,9, 1260.9,964.4,1263.3,960.9,56.7,5.6,10.3,9, 1263.3,960.9,1265.7,957.4,56.7,6.1,10.6,9, 1265.7,957.4,1268.1,953.9,56.4,7.5,10.1,9, 1265.9,982.7,1263.3,986.4,57.4,4.5,5.2,9, 1267.7,992.5,1265,996.8,57.9,4.9,11.2,9, 1268.1,953.9,1270.4,950.4,56.2,6.5,10.6,9, 1268.5,978.9,1265.9,982.7,57.4,4.1,4.2,9, 1270.4,950.4,1272.8,946.9,56.1,6.9,10.2,9, 1271.1,975.2,1268.5,978.9,57.4,4.3,5,9, 1272.8,946.9,1275.2,943.4,56,5.3,10,9, 1273.7,971.4,1271.1,975.2,57.2,5.2,5.5,9, 1278.9,963.9,1276.3,967.7,56.7,4.2,5.5,9, 1281.5,960.2,1278.9,963.9,56.6,5.1,5.3,9, 1284,956.4,1281.5,960.2,56.5,5.4,4.6,9, 1286.6,952.6,1284,956.4,56.3,5.1,5,9, 1290.7,935.7,1293.8,938.8,56.1,5.4,6.7,9, 1293.8,938.8,1296.8,941.8,56.2,6.7,7.8,9, 1115.6,1004.6,1118.7,1001.2,58.4,5.3,10,7, 1118.7,1001.2,1121.8,997.8,58.2,4.4,10.5,7],
	"1_1": [1005.5,1371.9,1001.4,1370.5,71,6,9.1,13, 998.1,1354.3,1002.3,1355.5,70.5,5,6,13, 1009.6,1373.3,1005.5,1371.9,71,5.4,9.5,13, 1002.3,1355.5,1006.4,1356.8,70.6,4.9,6.5,13, 1006.4,1356.8,1010.6,1358,70.6,4.7,5.9,13, 1010.6,1358,1014.8,1359.2,70.7,4,7.2,13, 1015,1358.6,1019.2,1359.9,70.7,5.1,6.5,13, 1019.2,1359.9,1023.4,1361.2,70.8,5.3,7.7,13, 1023.4,1361.2,1027.6,1362.5,70.7,4.6,6.6,13, 1027.6,1362.5,1031.8,1363.8,70.8,4.7,7.3,13, 1031.8,1363.8,1036,1365.1,70.8,5.4,6.9,13, 1036,1365.1,1040.2,1366.4,70.9,4.6,6.9,13, 1040.2,1366.4,1044.4,1367.7,70.9,4.8,7.3,13, 1044.4,1367.7,1048.6,1369,70.9,4.8,6.7,13, 1048.6,1369,1052.8,1370.3,70.8,4.8,7.9,13, 1138.3,1116.3,1138,1112.9,62.3,5.5,12.2,11, 1138.6,1121,1138.3,1116.3,62.4,5.4,12.3,11, 1138.9,1125.3,1138.6,1121,62.6,4.2,12.5,11, 1139.2,1129.2,1138.9,1125.3,62.8,5.3,12.4,11, 1139.5,1133.7,1139.2,1129.2,62.9,5.1,12.8,11, 1140.4,1150,1140,1145.1,63.5,4,13.3,11, 1140.7,1155.1,1140.4,1150,63.6,5.4,12.7,11, 1141,1160.2,1140.7,1155.1,63.7,4.1,12.9,11, 1141.3,1164.3,1141,1160.2,63.9,5.4,13,11, 1143.1,1193.7,1142.8,1188.6,64.8,4.6,13,11, 1143.5,1198.5,1143.1,1193.7,65,4.7,13.5,11, 1143.8,1203.3,1143.5,1198.5,65.1,5.5,13.1,11, 1144.1,1209.6,1143.8,1203.3,65.3,4.9,12.9,11, 1144.5,1215.6,1144.1,1209.6,65.5,5.6,12.9,11, 1145.2,1262.5,1145,1257.7,67.1,5.2,15,11, 1145.5,1267.7,1145.2,1262.5,67.1,6.6,15.3,11, 1145.4,1226.3,1145.2,1221.7,65.8,5.7,12.8,11, 1145.9,1273.4,1145.5,1267.7,67.2,5.4,15.5,11, 1146.2,1278.6,1145.9,1273.4,67.4,6.2,15.4,11, 1146.4,1282.9,1146.2,1278.6,67.5,6.4,15.2,11, 1146.9,1287.5,1146.4,1282.9,67.8,6.3,15.7,11, 1147.1,1291.2,1146.9,1287.5,68.3,5.6,15.1,11, 1147.3,1296.9,1147.1,1291.2,68.5,4.9,15.3,11, 1147.6,1302,1147.3,1296.9,68.6,5,15.5,11, 1147.9,1307.2,1147.6,1302,68.8,4.6,15.1,11, 1157.2,1073.1,1157.7,1081.1,60.7,4.3,10.9,11, 1160.1,1089.5,1160.5,1096.2,61.4,7.2,12.2,11, 1160.5,1096.2,1161.1,1105.3,61.5,8.6,12,11, 1161.3,1128.6,1161.6,1132.6,62.8,4.6,10.6,11, 1161.5,1110.5,1161.8,1115.2,62,4.8,11.6,11, 1161.6,1132.6,1162,1137.2,62.9,4.4,9.8,11, 1162.3,1124.1,1162.7,1128.4,62.7,5.4,11.1,11, 1163.1,1137.1,1163.5,1141.1,63.2,4.6,11.5,11, 1163.5,1141.1,1163.8,1145.3,63.2,4.3,11.1,11, 1163.8,1145.3,1164.2,1149.5,63.3,4.8,11.5,11, 1164.2,1149.5,1164.6,1154,63.4,5.3,11.4,11, 1164.6,1154,1165,1158.6,63.5,5,11.4,11, 1165,1173.6,1165.8,1178.5,64.4,4.2,10.8,11, 1165,1158.6,1165.4,1163.1,63.9,4.7,11.7,11, 1165.4,1163.1,1165.7,1167.1,64.1,4.8,11.5,11, 1165.7,1167.1,1166.1,1172.2,64.2,5.1,12.2,11, 1165.8,1178.5,1166.5,1182.7,64.6,4.9,11,11, 1170.2,1196.8,1171.8,1200.7,65,5.9,11.6,11, 1170.4,1261.6,1170.8,1273.7,67.4,5.8,10.1,11, 1171.1,1277.1,1171.3,1281.3,67.7,6.3,9.8,11, 1171.8,1200.7,1173.7,1205.3,65.2,6.5,9.9,11, 1173.7,1205.3,1175.5,1209.6,65.3,6,9.1,11, 1175.5,1209.6,1177.4,1214.2,65.7,6,8.6,11, 1177.4,1214.2,1179.1,1218.4,65.9,5,9.2,11, 1179.1,1218.4,1181.1,1222.9,66,4.9,8.6,11, 1060.2,1188.6,1060,1183.5,65.1,5.5,8.2,10, 1060.3,1192.8,1060.2,1188.6,65.3,5.4,8.4,10, 1060.5,1197.2,1060.3,1192.8,65.4,4.1,8,10, 1060.7,1201.6,1060.5,1197.2,65.5,5.6,8.9,10, 1060.7,1205.6,1060.7,1201.6,65.6,4.2,8.2,10, 1060.9,1209.8,1060.7,1205.6,65.8,4.5,8.6,10, 1061.1,1214,1060.9,1209.8,65.9,5.3,8.5,10, 1061.3,1218.3,1061.1,1214,66,5.1,8.4,10, 1061.5,1222.5,1061.3,1218.3,66.1,5.2,9,10, 1061.6,1168.3,1054.4,1163.3,64.3,6,16,10, 1061.6,1168.3,1064.1,1164.8,64.2,5.6,9.7,10, 1061.7,1226.5,1061.5,1222.5,66.3,5.9,8.3,10, 1062.9,1257.3,1062.8,1253.5,67.3,5.7,9,10, 1063.1,1261.1,1062.9,1257.3,67.4,5.5,9.5,10, 1063.3,1264.9,1063.1,1261.1,67.5,5.7,9,10, 1063.4,1268.7,1063.3,1264.9,67.7,5.4,9.5,10, 1063.6,1272.5,1063.4,1268.7,67.7,4.9,9.3,10, 1064.1,1164.8,1066.6,1161.2,64.1,6.9,9.6,10, 1064.8,1289.5,1064.6,1285.2,68.2,4.3,8.9,10, 1065,1293.7,1064.8,1289.5,68.4,4.6,9.7,10, 1065.2,1298,1065,1293.7,68.5,4.6,9,10, 1065.4,1302.1,1065.2,1298,68.7,5.2,9.6,10, 1065.6,1306.3,1065.4,1302.1,68.8,5,9.2,10, 1065.8,1249.6,1065.7,1245.8,67.2,5,5.7,10, 1062.8,1253.5,1065.8,1249.6,67.2,5.3,8.7,10, 1065.8,1310.6,1065.6,1306.3,69,5.1,9.5,10, 1066.3,1315.5,1066.1,1311.3,69.1,5.8,9.5,10, 1066.5,1319.8,1066.3,1315.5,69.3,5.7,9,10, 1066.6,1161.2,1069.2,1157.6,63.8,6,9.8,10, 1066.8,1324.1,1066.5,1319.8,69.5,4.5,9.9,10, 1067,1328.3,1066.8,1324.1,69.6,5.2,8.9,10, 1067.2,1332.6,1067,1328.3,69.7,5,9.8,10, 1069.2,1157.6,1071.7,1154,63.5,5.4,9.3,10, 1071.7,1154,1074.2,1150.5,63.2,6,10,10, 1074.2,1150.5,1076.7,1146.9,63.2,6.2,9.2,10, 1075.1,1177.8,1075.4,1187.8,64.6,4,7.5,10, 1075.4,1187.8,1075.5,1192.9,65,4.8,8,10, 1075.5,1192.9,1075.7,1196.8,65.2,4.7,7.2,10, 1075.7,1196.8,1075.8,1201.1,65.4,6.4,8,10, 1075.8,1201.1,1075.9,1204.9,65.7,5.2,7.1,10, 1075.9,1204.9,1076.1,1208.9,65.8,5.4,7.5,10, 1076.1,1208.9,1076.2,1213.4,65.9,5.7,7.3,10, 1076.2,1213.4,1076.3,1217.7,66.1,5.7,6.9,10, 1076.3,1217.7,1076.4,1222,66.2,5,7.7,10, 1076.4,1222,1076.5,1226.2,66.4,4.6,6.6,10, 1076.7,1146.9,1079.2,1143.3,63.2,5.9,10.1,10, 1077.6,1172.9,1075.1,1177.8,64.3,4.9,7.1,10, 1077.6,1252.7,1077.6,1256.3,67.2,6.2,6.1,10, 1077.6,1256.3,1077.8,1261.2,67.3,4.7,6.8,10, 1077.7,1308,1078,1312.3,69.1,4.9,2.9,10, 1077.8,1261.2,1077.9,1265.4,67.4,5.8,5.7,10, 1077.9,1265.4,1078.1,1269.5,67.6,5.5,7.1,10, 1078.1,1269.5,1078.2,1274.4,67.7,5.1,5.5,10, 1078.2,1274.4,1078.4,1278.5,67.8,4.3,6.1,10, 1078.4,1278.5,1078.5,1282.6,68,4.4,5.5,10, 1078.5,1282.6,1078.7,1286.7,68.2,4.7,5.7,10, 1078.8,1290.8,1079,1294.9,68.4,5.4,5.3,10, 1079.2,1143.3,1081.7,1139.8,63.3,5.3,9.1,10, 1079.1,1299.3,1079.3,1303.5,68.7,5.9,4.8,10, 1081.7,1139.8,1084.2,1136.2,63.2,5.8,9.5,10, 1082.6,1166.4,1079.7,1169.8,64.1,5,7.5,10, 1084.2,1136.2,1086.8,1132.6,63.1,6.1,9.4,10, 1085.3,1162.5,1082.6,1166.4,64,4.5,6.8,10, 1086.8,1132.6,1089.3,1129.1,62.9,5.9,9.1,10, 1089.3,1129.1,1091.8,1125.5,62.8,5.2,9.8,10, 1090.4,1155.2,1087.8,1159,63.7,5.4,6.9,10, 1092.7,1151.9,1090.4,1155.2,63.6,4.5,7.7,10, 1091.8,1125.5,1094.3,1121.9,62.6,5.7,9.1,10, 1094.3,1121.9,1096.8,1118.3,62.5,5.7,9.4,10, 1094.6,1149.2,1092.7,1151.9,63.6,4.2,6.9,10, 1103,1151.1,1096.4,1146.6,63.5,4.9,12.8,10, 1096.8,1118.3,1099.3,1114.8,62.2,5.9,9.7,10, 1098.6,1143.2,1096.4,1146.6,63.4,4.9,6.7,10, 1099.3,1114.8,1101.8,1111.2,62,5.3,9.3,10, 1100.6,1140.4,1098.6,1143.2,63.2,5.1,7.7,10, 1101.8,1111.2,1104.4,1107.6,61.9,5.3,9.6,10, 1103,1136.8,1100.6,1140.4,63,5.5,6.7,10, 1104.4,1107.6,1106.9,1104.1,61.9,6.5,9.7,10, 1105.8,1132.7,1103,1136.8,62.8,5.7,6.9,10, 1106.9,1104.1,1109.4,1100.5,61.8,6.7,9.4,10, 1109.4,1100.5,1111.9,1096.9,61.6,5.3,9.8,10, 1111.9,1096.9,1114.4,1093.4,61.5,5.3,9.8,10, 1114.4,1093.4,1116.9,1089.8,61.4,5.8,9.6,10, 1116.9,1089.8,1119.4,1086.2,61.2,4.7,9.6,10, 1119.4,1086.2,1122,1082.6,61.1,5.1,9.3,10, 1122,1082.6,1124.5,1079.1,60.9,5.1,8.9,10, 1124.5,1079.1,1127,1075.5,60.8,4.1,9.1,10, 1127,1075.5,1129.5,1071.9,60.6,6.8,9.2,10, 1129.5,1071.9,1134.5,1064.8,60.3,4.8,9.2,10, 1207.4,1067.1,1201.8,1073.2,60.4,5.1,3.1,9, 1215.6,1031,1218,1027.5,59,4.2,10.5,9, 1218,1027.5,1220.4,1024,58.8,4.1,10.8,9, 1220.4,1024,1222.8,1020.5,58.9,5.3,10.8,9, 1222.7,1049,1220,1053,59.9,5.2,5.7,9, 1222.8,1020.5,1225.2,1017,58.8,5.6,10.5,9, 1225.2,1017,1227.6,1013.5,58.6,5.6,11,9, 1225.3,1045,1222.7,1049,59.8,4.5,6.8,9, 1227.6,1013.5,1229.9,1010,58.5,5.9,10.6,9, 1228,1041,1225.3,1045,59.7,4.8,5.7,9, 1229.9,1010,1232.3,1006.5,58.4,7.3,10.7,9, 1232.3,1006.5,1234.7,1003,58.3,6.8,10.8,9, 1233.3,1033.1,1230.6,1037,59.4,4.9,6.2,9, 1236,1029.1,1233.3,1033.1,59.3,5,5.9,9, 1238.6,1025.1,1236,1029.1,59,4,5.2,9, 1241.3,1021.1,1238.6,1025.1,58.9,4.7,5.7,9, 1243.9,1017.1,1241.3,1021.1,58.7,4.9,6.2,9, 1246.6,1013.1,1243.9,1017.1,58.6,4.7,5.1,9, 1249.3,1009.1,1246.6,1013.1,58.4,5,5.8,9, 1265,996.8,1262.3,1001.1,57.9,5.7,11.6,9, 1000.2,1209.8,997.8,1214.4,66.3,5,5.8,7, 1002.3,1205.9,1000.2,1209.8,66.3,4.3,6.4,7, 1004.4,1202,1002.3,1205.9,66.3,4.9,5.7,7, 1008.6,1194.1,1006.5,1198,66,6.5,5.8,7, 1010.7,1190.2,1008.6,1194.1,65.7,5.5,5.9,7, 1012.8,1186.2,1010.7,1190.2,65.5,5.4,6.4,7, 1014.8,1182.3,1012.8,1186.2,65.4,5.3,5.4,7, 1016.9,1178.3,1014.8,1182.3,65.2,4.8,6.6,7, 1019,1174.4,1016.9,1178.3,64.9,6,5.5,7, 1021.1,1170.5,1019,1174.4,64.7,5.2,5.6,7, 1023.2,1166.5,1021.1,1170.5,64.7,4.3,6.3,7, 1025.3,1162.6,1023.2,1166.5,64.5,5.3,5.2,7, 1027.4,1158.6,1025.3,1162.6,64.3,6.1,6.3,7, 1029.5,1153.1,1027.4,1156.9,64,6.6,5.8,7, 1031.7,1149.3,1029.5,1153.1,63.9,6.1,4.5,7, 1033.8,1145.5,1031.7,1149.3,63.8,4.9,6.5,7, 1036,1141.7,1033.8,1145.5,63.7,4.3,4.7,7, 1038.1,1137.9,1036,1141.7,63.5,5.9,6.3,7, 1040.3,1134.1,1038.1,1137.9,63.3,6.5,5,7, 1042.4,1130.3,1040.3,1134.1,63.2,4.9,5.9,7, 1044.6,1126.5,1042.4,1130.3,63.1,4.8,5.6,7, 1046.7,1122.8,1044.6,1126.5,63,4.4,5.6,7, 1048.9,1119,1046.7,1122.8,62.9,5.5,6.1,7, 1051,1115.2,1048.9,1119,62.7,4.8,5.6,7, 1053.2,1111.4,1051,1115.2,62.6,4.9,6.8,7, 1055.3,1107.6,1053.2,1111.4,62.5,4.8,5.6,7, 1057.5,1103.8,1055.3,1107.6,62.3,4.8,7.3,7, 1059.6,1100,1057.5,1103.8,62.1,4.9,5.8,7, 1061.8,1096.2,1059.6,1100,61.9,6,6.9,7, 1065.4,1091.4,1063.1,1095.2,61.8,4.8,7.5,7, 1064.2,1063.5,1067,1059.1,60.9,5.8,9.9,7, 1067.5,1087.7,1065.4,1091.4,61.7,4.7,6,7, 1067,1059.1,1069.5,1055.9,60.8,5.2,10.3,7, 1069.5,1055.9,1072.2,1052.4,60.6,5.2,10.4,7, 1072.2,1052.4,1075.3,1048.9,60.5,6.4,11,7, 1075.3,1076.2,1072.5,1079.9,61.2,5.5,6.2,7, 1075.3,1048.9,1078.4,1045.5,60.4,5.8,10.7,7, 1077.6,1072.5,1075.3,1076.2,61,4.5,6.3,7, 1079.7,1069.4,1077.6,1072.5,60.9,4.9,6.3,7, 1078.4,1045.5,1081.5,1042.1,60.3,6.6,10.4,7, 1082.4,1065.1,1079.7,1069.4,60.8,5.8,6.3,7, 1081.5,1042.1,1084.6,1038.7,60.1,4.7,11,7, 1084.6,1038.7,1087.7,1035.3,59.9,5.1,10.2,7, 1085.4,1061.2,1082.4,1065.1,60.6,4.9,5.8,7, 1087.7,1035.3,1090.8,1031.9,59.6,5.1,10.2,7, 1088.4,1057.9,1085.4,1061.2,60.4,5.6,5.3,7, 1090.8,1031.9,1093.9,1028.5,59.5,5.6,10.3,7, 1091.4,1054.5,1088.4,1057.9,60.3,5.6,6.9,7, 1093.9,1028.5,1097,1025.1,59.4,5.2,9.8,7, 1094.3,1051.2,1091.4,1054.5,60.2,4.4,5.5,7, 1097,1025.1,1100.1,1021.7,59.3,5.2,10.2,7, 1097.3,1047.8,1094.3,1051.2,60.1,5,6,7, 1100.1,1021.7,1103.2,1018.3,59.2,4.2,9.7,7, 1100.3,1044.5,1097.3,1047.8,60,4.6,6.2,7, 1103.2,1018.3,1106.3,1014.9,59,4.9,9.5,7, 1103.2,1041.1,1100.3,1044.5,59.7,5.3,5.6,7, 1106.2,1037.8,1103.2,1041.1,59.5,4.4,7,7, 1106.3,1014.9,1109.4,1011.5,58.8,5.4,10,7, 1109.2,1034.4,1106.2,1037.8,59.2,6.5,5.7,7, 1109.4,1011.5,1112.5,1008,58.7,6.1,9.7,7, 1114.3,1029.8,1110.5,1033.9,58.6,4.9,6.4,7, 1112.5,1008,1115.6,1004.6,58.5,5,10.6,7, 997.8,1214.4,994.5,1220.5,66.4,6,6.4,7, 1046.4,1064.3,1059.4,1071,61.2,5.6,5,0, 1053.9,1063,1061.5,1067.4,61.1,5.7,9.3,0, 1069.7,1083.9,1067.5,1087.7,61.5,5.4,6.8,0, 1072.5,1079.9,1069.7,1083.9,61.3,5.1,5.8,0],
}
## Street-facing wall of each mapped building on the High Street precinct (tile 1_0): ax, az, bx, bz (outside on
## the right of a->b), LIDAR ground, wall height, distance from the precinct centreline, style (see _shop_front).
## Made from data/tiles: walls 3.6 m or longer, 3 to 15 m from the mapped pedestrian way and facing it.
const HS_FRONTS := [1219.7,331.3,1224.6,332.8,36.5,5,5.6,0, 1224.6,332.8,1229.9,334.4,36.6,5.8,5.4,0, 1229.9,334.4,1234.8,336,36.6,6,5.3,0, 1234.8,336,1260.2,343.6,35.3,7.9,4.9,3, 1260.2,343.6,1266.5,345.5,35.3,7.9,4.7,3, 1281.8,350,1287.9,351.8,37,6.5,6.4,0, 1298.7,355,1306.1,357.2,36.5,7.3,6.5,0, 1306.1,357.2,1309.6,358.3,36.9,5.2,6.4,0, 1309.6,358.3,1313.6,359.4,37,6.1,6.3,2, 1313.6,359.4,1317.6,360.6,37,6.1,6.2,6, 1317.6,360.6,1322.5,361.3,37.1,6.1,6.3,0, 1322.5,361.3,1326.7,362,37.1,7,6.6,0, 1326.7,362,1330.4,362.6,37.1,6.4,6.7,0, 1335.5,356.6,1343.6,358.5,36.9,5.8,14.9,2, 1251.8,356.1,1246.7,354.6,37.7,6,9.6,0, 1242.1,353.2,1229.7,349.5,37.5,5.8,9.3,0, 1229.7,349.5,1226.1,348.5,37.5,6.6,9.2,0, 1222.9,347.5,1214.7,345.1,37.5,7.2,9.1,0, 1202.2,320.3,1221.3,326.3,36.3,5,11.1,0, 1184.5,336.2,1180.3,335,37.5,6.2,8.8,0, 1180.3,335,1170.8,332.1,37.4,6.1,8.8,0, 1170.8,332.1,1164.9,330.3,37.4,5.5,8.6,0, 1164.9,330.3,1159.4,328.7,37.3,3.7,8.6,0, 1159.4,328.7,1146.3,324.8,37.2,3.9,8.6,1, 1146.3,324.8,1138.4,322.4,37.2,4.3,8.4,0, 1138.4,322.4,1129.9,319.9,37.2,8.7,8.3,0, 1069.3,300.4,1063.4,298.6,37.2,9.1,6.6,0, 1061.4,298,1057,296.7,37.2,8.6,6.6,0, 1057,296.7,1053.4,295.7,37.2,4.9,6.6,0, 1050.2,294.8,1044.5,293.1,37.2,3.2,6.7,0, 1044.5,293.1,1032.3,289.3,37.2,8.4,6.6,7, 1037.9,277.2,1050.3,281.2,36.5,5.7,6.6,0, 1063.1,285.2,1067.7,286.7,36.5,7.3,6.1,0, 1067.7,286.7,1071.5,287.8,36.4,5.1,6,0, 1071.5,287.8,1076,289.2,36.3,4.2,6,0, 1076,289.2,1079.9,290.4,36.4,4.4,6,0, 1079.9,290.4,1086.2,292.2,36.5,6.4,6,0, 1086.2,292.2,1089.9,293.3,35.8,4.3,6,0, 1089.9,293.3,1095.2,294.9,35.8,4.1,6,0, 1095.2,294.9,1101.4,296.6,35.4,6.7,6,0, 1101.4,296.6,1108.5,298.7,35.6,5.4,6,5, 1109,297,1116.6,299.2,35.9,4.5,7.8,1, 1116.6,299.2,1121.5,300.6,35.9,4,7.9,1, 1132.9,306.1,1143.8,309.3,35.7,5.9,5.7,0, 1146.9,310.1,1151.5,311.3,35.9,6.4,5.9,0, 1151.5,311.3,1163.9,315,35.4,8.8,5.9,0, 1163.9,315,1169.5,316.8,36.1,6.4,5.8,0, 1188.4,322.4,1194.5,324.2,36,6.8,5.5,4, 1169.5,316.8,1183.8,321,34.8,6.3,5.6,0, 1183.8,321,1187.8,322.2,34.8,6.3,5.6,0, 1094.8,308.9,1090.7,307.7,37.3,5.7,7.6,0, 1103.3,311.5,1094.8,308.9,37.3,5.7,7.7,0, 1090.7,307.7,1086.9,306.5,37.3,3.4,7.6,0, 1275.5,363.1,1267.8,360.9,37.5,5.7,9.2,0, 1300.7,370.7,1294.2,368.7,37.5,3.4,8,0, 1304.5,371.8,1300.7,370.7,37.5,4.4,8,0, 1308.9,373.2,1304.5,371.8,37.5,4.4,8.1,0, 1265.7,360.2,1251.8,356.1,37.6,6.2,9.7,0, 1056.8,283.3,1063.1,285.2,36.6,7.8,6.2,0, 1053.2,282.1,1056.8,283.3,36.6,7.8,6.3,0, 1077.5,303.8,1071.1,301.8,37.2,4.8,7.5,0, 1113.5,315.6,1107.7,313.8,37.3,3.3,8.8,0, 1214.7,345.1,1205.4,342.7,37.5,5.7,9.1,0, 1190.1,337.9,1184.5,336.2,37.5,5.5,8.9,0]
## Hospital boundary wall: straight pieces (x0, z0, x1, z1) 5.65 m right of the York Avenue and Windmill Road
## centrelines, with the pieces crossed by a mapped road or path, or inside a mapped building, left out.
const ME7_WALL := [701.8,909,708.3,912.1, 708.3,912.1,715.2,915.3, 715.2,915.3,722,918.6, 722,918.6,728.8,921.8, 728.8,921.8,735.7,925.1, 735.7,925.1,742.5,928.3, 742.5,928.3,749.3,931.6, 749.3,931.6,756.2,934.8, 756.2,934.8,762.9,938.1, 762.9,938.1,769.9,941.5, 769.9,941.5,776.8,944.8, 776.8,944.8,783.9,948.2, 783.9,948.2,790.9,951.5, 790.9,951.5,797.8,954.9, 797.8,954.9,804.7,958.3, 804.7,958.3,811.8,961.6, 811.8,961.6,818.8,965, 818.8,965,825.7,968.3, 825.7,968.3,832.6,971.7, 832.6,971.7,839.7,975, 839.7,975,846.6,978.4, 846.6,978.4,853.5,981.8, 853.5,981.8,860.6,985.1, 860.6,985.1,867.6,988.5, 867.6,988.5,874.5,991.8, 874.5,991.8,881.4,995.2, 881.4,995.2,888.5,998.6, 888.5,998.6,895.4,1001.9, 895.4,1001.9,902.3,1005.3, 902.3,1005.3,909.4,1008.6, 909.4,1008.6,916.4,1012, 916.4,1012,923.3,1015.3, 923.3,1015.3,930.2,1018.7, 930.2,1018.7,937.3,1022.1, 937.3,1022.1,944.3,1025.4, 944.3,1025.4,951.2,1028.8, 951.2,1028.8,958.1,1032.1, 958.1,1032.1,965.1,1035.5, 965.1,1035.5,971.8,1038.9, 971.8,1038.9,978.6,1042.2, 978.6,1042.2,985.2,1045.5, 985.2,1045.5,992,1049, 992,1049,998.8,1052.3, 998.8,1052.3,1005.4,1055.6, 1005.4,1055.6,1012.2,1059.1, 1012.2,1059.1,1019,1062.4, 1019,1062.4,1025.7,1065.7, 1025.7,1065.7,1031.9,1068.9, 1031.9,1068.9,1038.2,1071.9, 1038.2,1071.9,1044.4,1074.9, 1044.4,1074.9,1049.3,1077.5, 1049.3,1077.5,1054.3,1079.9, 1052.2,1089.6,1048.2,1096.9, 1048.2,1096.9,1044.5,1103.9, 1044.5,1103.9,1040.7,1110.9, 1040.7,1110.9,1037,1117.9, 1037,1117.9,1033.2,1124.9, 1033.2,1124.9,1029.5,1131.9, 1029.5,1131.9,1025.7,1138.9, 1025.7,1138.9,1022,1145.9, 1022,1145.9,1018.2,1152.9, 1018.2,1152.9,1014.7,1159.4, 1014.7,1159.4,1011.2,1165.9, 1011.2,1165.9,1007.7,1172.3, 1007.7,1172.3,1004.2,1178.8, 1004.2,1178.8,1000.7,1185.3, 1000.7,1185.3,997.1,1191.7, 997.1,1191.7,993.6,1198.2, 993.6,1198.2,990.2,1204.6, 990.2,1204.6,988.1,1207.8, 976.1,1231.2,973.2,1235.8, 973.2,1235.8,971,1239.6, 971,1239.6,967.4,1244.9, 967.4,1244.9,963.8,1250.4, 963.8,1250.4,960.1,1255.8, 960.1,1255.8,956.5,1261.3, 956.5,1261.3,952.8,1266.7, 952.8,1266.7,948.5,1273.5, 948.5,1273.5,944.3,1280.1, 944.3,1280.1,940.1,1286.8, 940.1,1286.8,936.6,1292.7, 936.6,1292.7,934,1297, 934,1297,932.5,1299.6, 932.5,1299.6,929.8,1304.7, 929.8,1304.7,927.1,1309.6, 927.1,1309.6,924.6,1314, 924.6,1314,922.1,1317.6, 922.1,1317.6,918.5,1324.3]
## Brompton Academy fence line along the west side of Marlborough Road, made the same way.
const ME7_FENCE := [747.9,538.3,748.2,546.2, 748.2,546.2,748.5,554, 748.5,554,748.8,562, 748.8,562,749.2,569.9, 749.2,569.9,749.5,577.6, 750.1,593.5,750.6,600.9, 750.6,600.9,751,608.1, 751,608.1,751.5,615.4, 751.5,615.4,752,622.7, 752,622.7,752.5,630, 752.5,630,752.9,637.2, 752.9,637.2,753.4,644.7, 753.4,644.7,754.2,650.9, 754.2,650.9,754.9,656.3, 754.9,656.3,754.7,661.2, 750.4,690.3,748.6,696.9, 748.6,696.9,746.7,703.7, 746.7,703.7,744.7,710.6, 744.7,710.6,742.8,717.6, 742.8,717.6,740.9,724.4, 740.9,724.4,739,731.2, 739,731.2,737,738.1, 737,738.1,735.1,745.1, 730.1,763.1,728.7,768.2, 728.7,768.2,727.2,773.3, 727.2,773.3,725.7,778.5, 725.7,778.5,724.2,783.6]
