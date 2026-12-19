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
]

static var _mats := {}


## A plain colour ("#rrggbb") from this file's own cache, or one of the shared Landmarks materials by key.
static func _m(col: String) -> StandardMaterial3D:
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


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	var out: Array = []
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
			out.append(func(): return _store("Aldi Gillingham", ALDI, 39.1, 8.3, 9.8, "#0b2a66", "#f08a1c"))
			out.append(func(): return _store("Iceland High Street", ICELAND_HS, 37.5, 5.8, 8.1, "#d3212d", ""))
		"1_1":
			out.append(func(): return _st_augustine())
			out.append(func(): return _municipal())
		"2_1":
			out.append(func(): return _will_adams())
		"1_-1":
			out.append(func(): return _store("Asda Pier Road", ASDA, 4.9, 6.4, 7.3, "#6fb51f", "#f2f2ee"))
			out.append(func(): return _floors("Victory Pier tower", VP_TOWER, 6.0, 24.2, "#efefec", "#efefec", 3.2))
			out.append(func(): return _floors("Victory Pier Boathouse", VP_BOATHOUSE, 4.5, 19.5, "#efefec", "#efefec", 3.2))
			out.append(func(): return _floors("Victory Pier block", VP_BLOCK, 5.0, 12.6, "#efefec", "#efefec", 3.2))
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
## Victory Pier: white render over a grey base. MidKent College: terracotta cladding.
static func _floors(nm: String, ring: Array, g: float, hw: float, col: String, cap: String, base: float) -> Node3D:
	var k := _flat(g)
	if base > 0.0:
		_band(k, ring, 0.0, base, "#77787a", 0.34, 3.0)
	var h := 3.3
	while h + 1.0 < hw - 0.6:
		_band(k, ring, h, h + 1.0, col, 0.3, 3.0)
		h += 3.1
	_band(k, ring, hw - 0.4, hw + 1.7, cap, 0.36, 3.0)
	return Landmarks._batch(k, nm)


## Former Municipal Buildings, Canterbury Street (now Charing House; decoration on the generic block):
## neo-Georgian brown brick, two storeys, stone string course and cornice, a slate roof over the west
## front and a stone doorcase with a balcony at its centre. Only the west front was seen.
static func _municipal() -> Node3D:
	var k := _flat(75.9)
	_band(k, CHARING, 8.7, 9.3, "portland", 0.6, 3.0)
	_band(k, CHARING, 3.9, 4.1, "portland", 0.34, 3.0)
	var f := _kit(Vector2(1587.99, 1609.88), Vector2(-0.0728, 0.9973), 75.9)
	f.root.free()
	f.root = k.root
	var q: Vector2 = f.c + f.ay * 34.5
	var hb := clampf(Terrain.height(q.x, q.y) - f.y0, 0.0, 3.0)
	_gable(f, -0.9, 9.2, 27.7, 31.6, 2.4, 11.6, "#5d6065")
	_b(f, -0.9, hb, 33.85, 3.2, 3.9 - hb, 0.3, "portland")
	_b(f, -0.9, hb, 34.02, 1.6, 2.6, 0.06, "dark")
	_b(f, -0.9, 3.9, 34.2, 3.8, 0.2, 1.0, "portland")
	_b(f, -0.9, 4.1, 34.66, 3.8, 0.9, 0.06, "dark")
	return Landmarks._batch(k, "Municipal Buildings")


## Gillingham Library, High Street (decoration on the generic red-brick block): stone plinth, stone
## doorcase with a curved pediment at the centre of the street front, stone cornice band.
static func _library() -> Node3D:
	var k := _kit(Vector2(890.13, 137.92), Vector2(0.7846, -0.6201), 35.8)
	var q: Vector2 = k.c + k.ax * 14.0
	var hb := clampf(Terrain.height(q.x, q.y) - k.y0, 0.0, 2.5)
	var fu := 13.0
	_b(k, fu, hb, 0.8, 0.2, 0.9, 20.0, "portland")
	_b(k, fu, 5.5, 0.8, 0.3, 0.5, 20.2, "portland")
	_b(k, fu + 0.05, hb, 0.8, 0.3, 4.3, 3.4, "portland")
	_b(k, fu + 0.22, hb, 0.8, 0.06, 2.8, 1.7, "#5b4027")
	_b(k, fu + 0.22, hb + 2.9, 0.8, 0.06, 0.7, 1.7, "dark")
	_b(k, fu + 0.15, hb + 4.3, 0.8, 0.5, 0.35, 3.9, "portland")
	_b(k, fu + 0.15, hb + 4.65, 0.8, 0.45, 0.3, 2.6, "portland")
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
	_band(k, STRAND_POOL, 0.0, 0.4, "#f0f0ec", 1.6, 0.5)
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

## St Mary Magdalene, Gillingham Green (replaces the generic block). Grey ragstone and flint; tall
## battlemented west tower with a higher stair turret at its south-east corner and a clock on the west
## face; battlemented nave and aisles under low lead roofs; chancel and two chapels at the east end
## under three red-tiled gables. u runs east along the mapped outline, v south.
static func _st_mary() -> Node3D:
	var k := _kit(Vector2(2245.15, -39.14), Vector2(0.9792, 0.2030), 32.0)
	var tile := "#9a4b36"
	# west tower: plan from the mapped west projection (9.5 m across); 20 m high is by eye from photos
	var th := 20.0
	k.box(-13.7, 0, 1.05, 8.0, th, 9.5, "rag")
	k.merlons(-17.7, -3.7, -9.7, -3.7, th, "rag")
	k.merlons(-17.7, 5.8, -9.7, 5.8, th, "rag")
	k.merlons(-17.7, -3.7, -17.7, 5.8, th, "rag")
	k.merlons(-9.7, -3.7, -9.7, 5.8, th, "rag")
	_b(k, -13.7, 13.2, 1.05, 8.2, 0.25, 9.7, "rag")
	_c(k, -10.2, 0, 5.3, 1.3, 1.4, th + 2.6, "rag", 8)
	_c(k, -10.2, th + 2.6, 5.3, 1.5, 1.5, 0.5, "rag", 8)
	for sd: float in [-1.0, 1.0]:
		_b(k, -13.7 + sd * 4.02, 15.0, 1.05, 0.1, 2.6, 1.1, "dark")
		_b(k, -13.7, 15.0, 1.05 + sd * 4.77, 1.1, 2.6, 0.1, "dark")
	_b(k, -17.76, 10.2, 1.05, 0.1, 1.8, 1.8, "clock")
	_b(k, -17.82, 10.95, 1.05, 0.06, 0.3, 0.3, "portland")
	_b(k, -17.76, 0.2, 1.05, 0.12, 3.0, 1.8, "dark")
	_b(k, -17.76, 4.6, 1.05, 0.1, 3.2, 1.6, "dark")
	# nave and aisles
	k.box(-2.95, 0, 0.75, 13.5, 7.2, 18.1, "rag")
	_b(k, -2.95, 7.2, 0.75, 13.3, 0.15, 17.9, "lead")
	_gable(k, -2.95, 7.35, 0.75, 13.3, 1.1, 6.4, "lead")
	k.merlons(-9.7, -8.3, 3.8, -8.3, 7.2, "rag")
	k.merlons(-9.7, 9.8, 3.8, 9.8, 7.2, "rag")
	for i in 3:
		for sd: float in [-1.0, 1.0]:
			_b(k, -7.2 + i * 4.2, 2.0, 0.75 + sd * 9.07, 1.3, 2.6, 0.1, "dark")
	_b(k, -1.0, 0.2, 9.86, 1.3, 2.3, 0.1, "dark")
	# chancel and chapels
	k.box(10.75, 0, -0.15, 13.9, 6.0, 6.7, "rag")
	_gable(k, 10.75, 6.0, -0.15, 14.3, 4.2, 7.1, tile)
	k.box(9.6, 0, -6.65, 11.6, 5.2, 6.3, "rag")
	_gable(k, 9.6, 5.2, -6.65, 12.0, 3.6, 6.7, tile)
	k.box(9.1, 0, 6.5, 10.6, 5.2, 6.6, "rag")
	_gable(k, 9.1, 5.2, 6.5, 11.0, 3.6, 7.0, tile)
	_b(k, 17.76, 2.2, -0.15, 0.1, 3.4, 2.6, "dark")
	_b(k, 15.46, 2.0, -6.65, 0.1, 2.6, 1.8, "dark")
	_b(k, 14.46, 2.0, 6.5, 0.1, 2.6, 1.8, "dark")
	for i in 2:
		_b(k, 6.5 + i * 4.4, 1.8, 9.86, 1.2, 2.4, 0.1, "dark")
		_b(k, 6.5 + i * 4.4, 1.8, -9.86, 1.2, 2.4, 0.1, "dark")
	return Landmarks._batch(k, "St Mary Magdalene")


## St Mark's, Canterbury Street (replaces the generic block). Red-brown brick: a long tall nave with a
## clerestory of paired round-headed windows, lean-to slate aisles, and a round apse at the High Street
## end under a half-cone roof. No tower. u runs north-north-east towards the High Street, v east.
static func _st_mark() -> Node3D:
	var k := _kit(Vector2(1000.60, 293.88), Vector2(0.2988, -0.9543), 36.5)
	var brick := "#93523d"
	var stone := "#cdc4ae"
	var slate := "#7a756b"
	_b(k, -3.7, 0, 0.9, 33.8, 10.0, 9.2, brick, true)
	_gable(k, -3.7, 10.0, 0.9, 34.4, 4.1, 10.0, slate)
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
	_b(k, -20.62, 3.0, 0.9, 0.1, 4.6, 3.6, "dark")
	return Landmarks._batch(k, "St Marks Church")


## St Augustine's, Rainham Road (replaces the generic block). A long, tall, plain brick church with no
## tower: buttressed south wall with paired lancets high up, slate roofs, a wider double-gabled east
## part. u runs east along Rainham Road, v south towards it. Brick colour is from a blurred view.
static func _st_augustine() -> Node3D:
	var k := _kit(Vector2(1241.35, 1705.88), Vector2(0.9721, 0.2345), 79.3)
	var brick := "#9a8a74"
	var slate := "#6f7378"
	_b(k, -8.3, 0, 3.5, 26.6, 8.2, 15.0, brick, true)
	_gable(k, -8.3, 8.2, 3.5, 27.0, 5.4, 15.6, slate)
	_b(k, 13.75, 0, 1.85, 17.5, 8.2, 17.5, brick, true)
	_gable(k, 13.75, 8.2, -2.5, 17.9, 4.6, 9.0, slate)
	_gable(k, 13.75, 8.2, 6.2, 17.9, 4.6, 9.0, slate)
	_b(k, -18.8, 0, -7.6, 4.6, 5.0, 7.3, brick, true)
	_b(k, -18.8, 5.0, -7.6, 4.9, 0.25, 7.6, slate)
	_b(k, -23.3, 0, 6.2, 3.4, 3.6, 6.2, brick, true)
	_b(k, -23.3, 3.6, 6.2, 3.7, 0.25, 6.5, slate)
	_b(k, 0.3, 8.2, 11.05, 44.6, 0.5, 0.3, "#b9ae9c")
	for i in 9:
		var bu := -21.2 + i * 5.4
		_b(k, bu, 0, 11.3, 0.8, 6.6, 0.9, brick)
		if i < 8:
			for o: float in [-0.6, 0.6]:
				_b(k, bu + 2.7 + o, 4.4, 11.02, 0.6, 3.0, 0.1, "dark")
	for i in 4:
		_b(k, -19.0 + i * 5.4, 4.4, -4.02, 0.7, 3.0, 0.1, "dark")
	_b(k, -21.62, 3.0, 3.5, 0.1, 4.6, 3.4, "dark")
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
## round stepped plinth, and a square clock shaft with a stepped cap. Sizes are by eye from photos.
static func _will_adams() -> Node3D:
	var c := Vector2(2196.6, 1970.6)
	var k := _kit(c, Vector2.RIGHT, Terrain.height(c.x, c.y) - 0.1)
	var st := "portland"
	_c(k, 0, 0, 0, 3.6, 3.6, 0.3, st, 20)
	_c(k, 0, 0.3, 0, 3.0, 3.0, 0.3, st, 20)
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
		_b(k, sd * 0.92, 7.2, 0, 0.06, 1.1, 1.1, "dark")
		_b(k, 0, 7.2, sd * 0.92, 1.1, 1.1, 0.06, "dark")
	_b(k, 0, 8.75, 0, 2.1, 0.3, 2.1, st)
	_b(k, 0, 9.05, 0, 1.4, 0.35, 1.4, st)
	return Landmarks._batch(k, "Will Adams Memorial")
