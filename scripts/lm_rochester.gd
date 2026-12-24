class_name LmRochester
## Hand-made landmarks for Rochester. `build` runs on the main thread when a map tile is added.
## Positions and plan sizes come from the mapped footprints, heights from the LIDAR figures in the tile
## data and published dimensions (Rochester Old Bridge: arches of 140, 170 and 140 ft); shapes and colours
## were checked by eye against photographs.

## First point of each mapped building footprint that a model here replaces (the generic building is left out).
const SKIP: Array[Vector2] = [
	Vector2(-1617.7, 54.7),     # Rochester station
	Vector2(-1833.0, 41.6),     # College Gate (Chertsey's Gate)
	Vector2(-1861.8, 61.4),     # St Nicholas
	Vector2(-2103.6, 554.5),    # St Margaret's
	Vector2(-2258.5, 933.4),    # Fort Clarence
	Vector2(-2988.3, 1797.9),   # St Matthew's, Borstal
	Vector2(-1656.8, 302.7),    # Eastgate House
	Vector2(-1659.5, 295.5),    # Charles Dickens' Chalet
	Vector2(-1778.9, 398.0),    # Restoration House
	Vector2(-1870.1, -92.5),    # Rochester Guildhall (Guildhall Museum)
	Vector2(-1832.8, -4.4),     # Corn Exchange (Ole Rochester outline)
	Vector2(-1817.4, -20.6),    # Corn Exchange (narrow neighbour outline)
	Vector2(-1744.5, 134.7),    # Six Poor Travellers' House
	# village churches drawn with the Blender parish_church model (docs/ASSETS_ROCHESTER.md)
	Vector2(-235.6, -7225.1),   # St James's, Cooling
	Vector2(-5733.9, 4590.3),   # St John the Baptist, Halling
	Vector2(-6987.4, -2552.9),  # Shorne parish church
	Vector2(-7640.4, -4045.3),  # St Mary the Virgin
	Vector2(7602.8, 4658.0),    # St Michael and All Angels
	# Old High Street dip, Star Hill to Chatham: Blender models hs_*.glb (tools/blender/hs_models.py)
	Vector2(-1307.5, 671.6),    # The Nags Head, 292 High Street (scenery only)
	Vector2(-1338.6, 636.2),    # warehouse range above the retaining wall: five mapped outlines
	Vector2(-1333.3, 629.7),
	Vector2(-1334.5, 639.5),
	Vector2(-1325.8, 646.3),    # (two of the outlines start here)
	Vector2(-1316.6, 643.0),    # painted-sign corner building opposite the pub
	Vector2(-1282.7, 646.6),    # Leech Court flats
]

## Old High Street dip models: game origin of each glb (built in absolute heights, placed at y 0, no rotation),
## the mapped outline its wall collision follows, and the collision's bottom and top.
const HS_MODELS := [
	["hs_retaining_wall.glb", "High Street retaining wall", -1330.0, 620.0, 0.2, 7.8,
		[-1353.66, 602.87, -1350.56, 605.11, -1347.76, 607.97, -1344.90, 610.86, -1342.04, 613.66, -1338.34, 616.74,
		 -1334.61, 619.41, -1330.87, 622.07, -1327.05, 624.75, -1323.31, 627.31, -1319.57, 629.97, -1316.37, 632.44,
		 -1315.59, 633.09, -1316.01, 633.59, -1319.02, 631.17, -1322.75, 628.50, -1326.47, 625.93, -1330.32, 623.27,
		 -1334.05, 620.60, -1337.78, 617.94, -1341.78, 614.83, -1344.64, 612.03, -1347.53, 609.14, -1350.33, 606.28,
		 -1353.17, 604.04, -1354.04, 603.39]],
	["hs_warehouse.glb", "High Street warehouse range", -1329.0, 637.0, 4.6, 16.9,
		[-1337.3, 626.4, -1316.6, 643.0, -1321.4, 649.6, -1342.8, 632.8]],
	["hs_instruments.glb", "Instruments sign building", -1316.8, 647.8, 3.1, 15.0,
		[-1316.6, 643.0, -1316.4, 642.5, -1311.9, 646.3, -1312.9, 647.6, -1317.2, 653.1, -1321.7, 650.0, -1321.4, 649.6]],
	["hs_nags_head.glb", "The Nags Head", -1299.5, 665.0, 3.3, 13.5,
		[-1307.5, 671.6, -1302.2, 663.3, -1300.4, 660.6, -1296.9, 655.2, -1291.1, 659.0, -1294.3, 664.6, -1295.4, 666.5,
		 -1295.7, 667.2, -1298.5, 677.6, -1302.1, 675.0, -1300.5, 671.0, -1302.4, 670.0, -1304.8, 673.6]],
	["hs_flats.glb", "Leech Court flats", -1290.0, 630.0, 2.0, 15.25,
		[-1282.7, 646.6, -1284.3, 645.4, -1288.2, 642.5, -1299.8, 633.6, -1307.9, 627.8, -1305.8, 624.9, -1304.9, 623.9,
		 -1303.4, 621.6, -1295.3, 627.4, -1289.3, 631.6, -1283.2, 623.0, -1293.1, 608.4, -1288.3, 607.1, -1279.4, 618.2,
		 -1270.1, 629.9, -1272.0, 632.4, -1280.4, 643.7]],
]

## The railway bridge over the High Street at St Margaret's Banks: glb origin, and its six riveted columns at the
## kerb edges (x, z, ground), 3.6 m either side of the road's centre line, so both lanes stay clear.
const HS_BRIDGE := Vector2(-1226.95, 683.1)
const HS_BRIDGE_COLS: Array[Vector3] = [
	Vector3(-1235.67, 675.05, 5.89), Vector3(-1230.6, 685.42, 6.25), Vector3(-1229.44, 678.0, 6.15),
	Vector3(-1224.56, 687.99, 6.52), Vector3(-1223.33, 680.72, 6.3), Vector3(-1218.67, 690.24, 6.33)]
const HS_BRIDGE_SPRING := 11.0      # top of the columns: 4.75 m (15'6") over the road at the kerbs

## Centre line of the Old Bridge carriageway (westbound A2): x, deck height, z.
const OLD_BRIDGE: Array[Vector3] = [
	Vector3(-1969.4, 9.7, -186.6), Vector3(-1985.2, 10.9, -202.3), Vector3(-2001.1, 11.4, -218.0),
	Vector3(-2016.9, 11.8, -233.8), Vector3(-2033.3, 11.7, -249.9), Vector3(-2050.0, 10.9, -266.4),
	Vector3(-2066.8, 10.1, -282.8), Vector3(-2077.9, 9.6, -293.7), Vector3(-2092.2, 8.8, -308.9),
	Vector3(-2106.6, 8.1, -324.1)]

static var _mats_done := false


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	var out: Array = []
	if key in ["-3_-1", "-2_-1", "-2_0", "-3_0", "-4_1"]:
		_materials()
	match key:
		"-3_-1":
			out.append(func(): return _old_bridge())
			out.append(func(): return _new_bridge())
			out.append(func(): return _rail_bridge())
		"-2_-1":
			out.append(func(): return _victoria_bull())
			out.append(func(): return _register_office())
			out.append(func(): return _royal_crown())
			out.append(func(): return LmChatham._blender("rochester_guildhall.glb", "Rochester Guildhall", -1880.0, 6.8, -100.0,
				[-1870.1, -92.5, -1868.0, -88.8, -1882.1, -81.9, -1884.0, -85.2, -1879.6, -87.8, -1887.1, -100.7,
				 -1890.5, -99.1, -1893.7, -104.6, -1871.9, -117.8, -1868.3, -112.6, -1871.7, -110.4, -1870.0, -108.2,
				 -1868.1, -109.4, -1859.3, -95.1, -1860.5, -94.4, -1862.2, -97.2],
				18.1))
			out.append(func(): return LmChatham._blender("corn_exchange.glb", "Corn Exchange", -1820.0, 6.0, -10.0,
				[-1836.9, -8.7, -1829.6, 1.5, -1817.4, -5.7, -1805.5, -11.9, -1802.2, -13.8, -1806.0, -20.4,
				 -1808.5, -19.3, -1810.5, -22.2, -1816.2, -18.5, -1817.4, -20.6],
				15.85))
		"-2_0":
			out.append(func(): return _station())
			out.append(func(): return LmChatham._blender("six_poor_travellers.glb", "Six Poor Travellers House", -1754.8, 6.2, 146.8,
				[-1744.5, 134.7, -1742.2, 139.0, -1743.0, 139.9, -1740.8, 142.6, -1744.3, 145.0,
				 -1752.3, 150.6, -1757.3, 143.0, -1756.8, 142.7], 15.3))
			out.append(func(): return _college_gate())
			out.append(func(): return _st_nicholas())
			out.append(func(): return LmChatham._blender("restoration_house.glb", "Restoration House", -1777.11, 10.7, 414.44,
				[-1778.9, 398.0, -1762.4, 406.7, -1775.3, 430.9, -1790.1, 423.1, -1787.4, 418.0, -1784.7, 419.4,
				 -1783.2, 416.6, -1780.5, 418.0, -1779.8, 416.7, -1777.5, 417.9, -1776.3, 415.8, -1778.4, 414.7,
				 -1776.4, 410.9, -1774.0, 412.2, -1773.1, 410.5, -1775.4, 409.3, -1774.4, 407.3, -1781.8, 403.4],
				24.7))
			out.append(func(): return _golden_lion())
			out.append(func(): return _baptist_church())
			out.append(func(): return _kings_head())
			out.append(func(): return _casino_rooms())
			out.append(func(): return _ye_arrow())
			out.append(func(): return _travelodge())
			out.append(func(): return _dickens_chalet())
			for hm: Array in HS_MODELS:
				out.append(func(): return LmChatham._blender(hm[0], hm[1], hm[2], 0.0, hm[3], hm[6], hm[5], hm[4]))
			out.append(func(): return _hs_bridge())
			out.append(func(): return _castle_curtain())
		"-3_0":
			out.append(func(): return _st_margarets())
			out.append(func(): return LmChatham._blender("fort_clarence.glb", "Fort Clarence", -2248.99, 43.5, 932.62,
				[-2258.5, 933.4, -2259.5, 933.7, -2260.4, 934.7, -2260.6, 936.2, -2254.2, 941.9, -2252.5, 942.9,
				 -2250.6, 943.3, -2242.5, 942.3, -2241.0, 941.6, -2240.4, 940.1, -2241.1, 938.7, -2237.2, 925.5,
				 -2239.2, 924.2, -2241.2, 924.1, -2242.5, 925.2, -2250.5, 923.0, -2251.1, 921.1, -2252.6, 920.4,
				 -2253.6, 920.4, -2254.8, 921.4], 60.3))
			out.append(func(): return _esplanade_wall())
		"-4_1":
			out.append(func(): return _st_matthews())
	for ch: Array in PARISH_CHURCHES:
		if ch[0] == key:
			out.append(func(): return _parish_church(ch))
	return out


# ---------------------------------------------------------------------------------------------- helpers

static func _m(key: String, col: String, rough := 0.85, metal := 0.0) -> void:
	if Landmarks._mats.has(key):
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col)
	m.roughness = rough
	m.metallic = metal
	Landmarks._mats[key] = m


## This file's own materials, kept in the shared cache under an "rx_" prefix so the Kit can use them.
static func _materials() -> void:
	if _mats_done:
		return
	_mats_done = true
	# paint, metal, glass and signs stay flat colours
	_m("rx_sage", "#b7c2a4", 0.6)       # Old Bridge arches (painted steel)
	_m("rx_bgreen", "#2f5646", 0.6)     # lattice ironwork
	_m("rx_bronze", "#2a2622", 0.5, 0.4)
	_m("rx_black", "#1b1b1d", 0.6)
	_m("rx_red", "#b0282c", 0.6)
	_m("rx_gold", "#c9a227", 0.5, 0.3)
	_m("rx_wline", "#1c1712")
	_m("rx_green", "#1f4a36", 0.6)
	_m("rx_grey", "#3c4044", 0.6)
	_m("rx_glassb", "#55707e", 0.25, 0.4)
	_m("rx_door", "#5b3a22")
	_m("rx_blue", "#4f86a8", 0.6)
	_m("rx_navy", "#2b3550", 0.6)
	_m("rx_sky", "#a9c4d6", 0.7)        # Guildhall pediment: pale blue painted tympanum
	_m("rx_paint", "#ecebe4", 0.7)      # white gloss paint: sashes, columns, cornices
	_m("rx_shutter", "#b9d3da", 0.7)    # the chalet's pale blue shutters
	_m("eg_pot", "#a85c3e", 0.9)        # terracotta chimney pots
	_m("eg_lead", "#20262b", 0.3, 0.35) # leaded lights
	# photo textures (repeats per metre), tinted to the colour seen on the real building
	_p("rx_stone", "large_sandstone_blocks_01", 0.5, "#beb7a6")   # bridge piers and river wall: pale dressed stone
	_p("rx_dress", "large_sandstone_blocks_01", 0.6, "#a59a80")   # weathered ashlar dressings on the castle keep
	_p("rx_stock", "yellow_brick", 0.6, "#a48b5c")                # yellow-brown London stock brick
	_p("rx_buff", "yellow_brick", 0.6, "#c8b07c")                 # paler buff brick
	_p("rx_rbrick", "Bricks097", 0.6, "#8f4b39")                  # old red brick
	_p("rx_gbrick", "Bricks097", 0.6, "#7a4334")                  # Guildhall and Restoration House: dark red-brown brick
	_p("rx_bbrick", "Bricks097", 0.6, "#7b5a46")                  # brown brick (Fort Clarence, bridge piers)
	_p("rx_dbrick", "Bricks097", 0.6, "#5c4c46")                  # dark brown modern brick
	_p("rx_cream", "Plaster001", 0.5, "#e7dcc0")                  # cream-painted stucco
	_p("rx_render", "Plaster001", 0.5, "#f1efe8")                 # white render
	_p("rx_tile", "clay_roof_tiles_02", 0.5, "#8a4c38")           # clay roof tile
	_p("rx_conc", "Concrete048", 0.4, "#a8a59c")
	_p("eg_brick", "Bricks097", 0.6, "#a8573c")                   # Eastgate House: orange-red Tudor brick
	_p("eg_tile", "clay_roof_tiles_02", 0.5, "#80583e")           # its weathered brown peg tiles
	_p("eg_plaster", "Plaster001", 0.5, "#f3f0e8")                # white plaster panels and rendered gables
	# the plank photo is near-black, so lighter boards need a strong tint
	Landmarks._mats["eg_timber"] = Landmarks.pbr("black_painted_planks", 0.5, Color(1.25, 1.2, 1.15))    # black-painted oak
	Landmarks._mats["rx_wboard"] = Landmarks.pbr("black_painted_planks", 0.5, Color(2.6, 2.2, 1.9))      # dark brown weatherboard
	Landmarks._mats["rx_wwhite"] = Landmarks.pbr("black_painted_planks", 0.5, Color(7.0, 7.0, 6.6))      # white weatherboard
	Landmarks._mats["rx_chalet"] = Landmarks.pbr("black_painted_planks", 0.5, Color(6.2, 4.3, 2.0))      # the chalet's ochre boards


## A photo-textured material under `key`, tinted so its average is `col`.
static func _p(key: String, id: String, per_m: float, col: String) -> void:
	Landmarks._mats[key] = Landmarks.pbr_like(id, per_m, Color(col))

static func _kit(c: Vector2, ax: Vector2, y0: float) -> Landmarks.Kit:
	var k := Landmarks.Kit.new()
	k.c = c
	k.ax = ax.normalized()
	k.ay = Vector2(-k.ax.y, k.ax.x)
	k.y0 = y0
	return k


## A kit laid on one wall: u runs along it from a to b (0 in the middle), v points out towards `street`.
static func _front(a: Vector2, b: Vector2, street: Vector2, y0: float) -> Landmarks.Kit:
	var k := _kit((a + b) * 0.5, b - a, y0)
	if (street - k.c).dot(k.ay) < 0.0:
		k.ax = -k.ax
		k.ay = -k.ay
	return k


static func _rot(k: Landmarks.Kit, b: Basis) -> void:
	var mi := k.root.get_child(-1) as MeshInstance3D
	mi.basis = k.basis() * b


## A straight bar in the u-height plane from (u0, h0) to (u1, h1).
static func _bar(k: Landmarks.Kit, u0: float, h0: float, u1: float, h1: float, v: float, th: float, wd: float, m: String) -> void:
	var du := u1 - u0
	var dh := h1 - h0
	k.box((u0 + u1) * 0.5, (h0 + h1) * 0.5 - th * 0.5, v, sqrt(du * du + dh * dh), th, wd, m, false)
	_rot(k, Basis(Vector3.BACK, atan2(dh, du)))


## Window on a wall whose face is at `v` and looks towards +v (out = 1) or -v (out = -1).
static func _win(k: Landmarks.Kit, u: float, h: float, v: float, w: float, ht: float, frame: String, out := 1.0) -> void:
	k.box(u, h, v + out * 0.04, w, ht, 0.1, frame, false)
	k.box(u, h + 0.12, v + out * 0.08, w - 0.24, ht - 0.24, 0.08, "glass", false)


## The same on a wall whose face is at `u`.
static func _win_u(k: Landmarks.Kit, u: float, h: float, v: float, w: float, ht: float, frame: String, out := 1.0) -> void:
	k.box(u + out * 0.04, h, v, 0.1, ht, w, frame, false)
	k.box(u + out * 0.08, h + 0.12, v, 0.08, ht - 0.24, w - 0.24, "glass", false)


## A flat triangular gable wall (a thin prism), on a wall that runs along u.
static func _gable(k: Landmarks.Kit, u: float, h: float, v: float, base: float, ht: float, th: float, m: String, _steps := 6) -> void:
	_roof_v(k, u, h, v, base, ht, th, m)


## The same on a wall that runs along v.
static func _gable_u(k: Landmarks.Kit, u: float, h: float, v: float, base: float, ht: float, th: float, m: String, _steps := 6) -> void:
	k.roof(u, h, v, th, ht, base, m)


## Pitched roof with its ridge along v: `wide` across u, `length` along v.
static func _roof_v(k: Landmarks.Kit, u: float, h: float, v: float, wide: float, rise: float, length: float, m: String) -> void:
	k.roof(u, h, v, length, rise, wide, m)
	_rot(k, Basis())


## Battlements round a square tower top.
static func _crown(k: Landmarks.Kit, u: float, v: float, half: float, h: float, m: String) -> void:
	k.merlons(u - half, v - half, u + half, v - half, h, m)
	k.merlons(u - half, v + half, u + half, v + half, h, m)
	k.merlons(u - half, v - half, u - half, v + half, h, m)
	k.merlons(u + half, v - half, u + half, v + half, h, m)


## Point `t` metres along a centre line of (x, height, z) points.
static func _along(path: Array[Vector3], t: float) -> Vector3:
	var d := 0.0
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		var L := Vector2(b.x - a.x, b.z - a.z).length()
		if t <= d + L or i == path.size() - 2:
			return a.lerp(b, clampf((t - d) / L, 0.0, 1.0))
		d += L
	return path[path.size() - 1]


## A map point (x, height, z) in a kit's (along, up, across) metres.
static func _loc(k: Landmarks.Kit, p: Vector3) -> Vector3:
	var q := Vector2(p.x, p.z) - k.c
	return Vector3(q.dot(k.ax), p.y - k.y0, q.dot(k.ay))


# ------------------------------------------------------------------------------------- Rochester Bridge

static func _bridge_kit() -> Landmarks.Kit:
	# u runs from the Rochester bank to Strood, +v is downstream; heights are absolute
	return _kit(Vector2.ZERO, Vector2(-137.2, -137.5), 0.0)


## One span of the Old Bridge: a bowstring truss either side of the carriageway, tied across the crown.
static func _bow(k: Landmarks.Kit, t0: float, t1: float, rise: float) -> void:
	var n := 12
	for s: float in [-1.0, 1.0]:
		var pu := 0.0
		var ptop := 0.0
		var pdeck := 0.0
		for i in n + 1:
			var f := float(i) / n
			var p := _loc(k, _along(OLD_BRIDGE, lerpf(t0, t1, f)))
			var v := p.z + s * 4.6
			var top := p.y + 0.9 + rise * 4.0 * f * (1.0 - f)
			if i > 0:
				_bar(k, pu, ptop, p.x, top, v, 0.75, 0.6, "rx_sage")
				_bar(k, pu, pdeck + 0.9, p.x, p.y + 0.9, v, 0.5, 0.5, "rx_sage")
				if i > 1 and i < n:
					if i <= n / 2:
						_bar(k, pu, pdeck + 1.0, p.x, top - 0.4, v, 0.16, 0.16, "rx_bgreen")
					else:
						_bar(k, pu, ptop - 0.4, p.x, p.y + 1.0, v, 0.16, 0.16, "rx_bgreen")
			if i > 0 and i < n:
				k.box(p.x, p.y + 0.9, v, 0.24, top - p.y - 1.2, 0.3, "rx_bgreen", false)
				if s > 0.0 and top - p.y > 6.3:
					k.box(p.x, top - 0.3, p.z, 0.3, 0.3, 9.2, "rx_sage", false)
			pu = p.x
			ptop = top
			pdeck = p.y


static func _bridge_pier(k: Landmarks.Kit, t: float) -> void:
	var p := _loc(k, _along(OLD_BRIDGE, t))
	k.box(p.x, -3.0, p.z, 6.0, p.y + 1.7, 15.0, "rx_stone", false)
	for s: float in [-1.0, 1.0]:
		k.box(p.x, -3.0, p.z + s * 7.5, 4.2, p.y + 0.2, 4.2, "rx_stone", false)   # cutwater
		_rot(k, Basis(Vector3.UP, PI * 0.25))
		k.box(p.x, p.y, p.z + s * 4.6, 6.8, 2.4, 1.2, "rx_stone", false)            # between the arches
		k.box(p.x, p.y + 2.4, p.z + s * 4.6, 7.2, 0.3, 1.5, "rx_stone", false)
		k.box(p.x, p.y - 1.3, p.z + s * 6.7, 6.4, 2.7, 1.3, "rx_stone", false)


## A bridge end: lion on a pedestal at the roadside and a stone portal over the footway. `face` is the
## way the lions look (away from the river): -1 at Rochester, +1 at Strood.
static func _bridge_end(k: Landmarks.Kit, t: float, face: float) -> void:
	var p := _loc(k, _along(OLD_BRIDGE, t))
	for s: float in [-1.0, 1.0]:
		var v := p.z + s * 7.7
		k.box(p.x, p.y - 4.0, v, 4.4, 6.2, 2.8, "rx_stone", false)
		k.box(p.x, p.y + 2.2, v, 4.7, 0.25, 3.1, "rx_stone", false)
		k.box(p.x, p.y + 2.45, v, 2.7, 0.95, 1.0, "rx_bronze", false)                   # body
		k.box(p.x + face * 1.3, p.y + 2.45, v, 0.9, 1.75, 1.15, "rx_bronze", false)     # chest and mane
		k.box(p.x + face * 1.75, p.y + 3.55, v, 0.75, 0.75, 0.8, "rx_bronze", false)    # head
		k.box(p.x + face * 2.0, p.y + 2.45, v, 1.0, 0.35, 1.0, "rx_bronze", false)      # paws
		var pu := p.x - face * 4.4
		var pv := p.z + s * 5.4
		for a: float in [-1.5, 1.5]:
			for b: float in [-1.0, 1.0]:
				k.box(pu + a, p.y, pv + b, 0.75, 4.3, 0.75, "rx_stone", false)
			k.box(pu + a * 1.36, p.y + 4.45, pv, 0.08, 0.65, 0.8, "rx_red", false)      # arms on the lintel
			k.box(pu + a * 1.38, p.y + 4.6, pv, 0.08, 0.35, 0.4, "rx_gold", false)
		k.box(pu, p.y + 4.3, pv, 4.0, 0.9, 3.0, "rx_stone", false)
		k.roof(pu, p.y + 5.2, pv, 4.3, 0.9, 3.3, "rx_stone")


## The Old Bridge (1856, rebuilt 1914): three steel bowstring spans of 43, 52 and 43 m, the former
## Ship's Passage at the Strood end, stone piers, and the lions and portals at each end. Ornament only:
## the road deck, its parapets and their collision are the ordinary road.
static func _old_bridge() -> Node3D:
	var k := _bridge_kit()
	_bow(k, 10.0, 53.0, 6.6)
	_bow(k, 60.0, 112.0, 8.0)
	_bow(k, 119.0, 162.0, 6.6)
	for t: float in [56.5, 115.5, 165.5]:
		_bridge_pier(k, t)
	# Ship's Passage: a plain girder span
	var a := _loc(k, _along(OLD_BRIDGE, 169.0))
	var b := _loc(k, _along(OLD_BRIDGE, 182.0))
	for s: float in [-1.0, 1.0]:
		_bar(k, a.x, a.y + 1.3, b.x, b.y + 1.3, a.z + s * 4.6, 1.3, 0.5, "rx_sage")
	_bridge_end(k, 3.0, -1.0)
	_bridge_end(k, 189.4, 1.0)
	return Landmarks._batch(k, "Rochester Bridge")


# New Bridge. Centre the Trust's 154/181/154 ft spans on the river
# opening, with shorter landward extensions to the mapped deck ends.
const NEW_AXIS:=Vector2(-137.3,-138.0)
const NEW_START:=Vector2(-1957.0,-199.4)
const NEW_PROFILE: Array[Vector3]=[
	Vector3(-1957,10.1,-199.4),Vector3(-1973.9,11.1,-216),
	Vector3(-1994.7,11.8,-237.3),Vector3(-2015.3,12,-258.3),
	Vector3(-2034.9,11.7,-278.1),Vector3(-2055.3,10.7,-298.7),
	Vector3(-2077.4,9.3,-320.6),Vector3(-2094.3,8.3,-337.4)]

static func _new_bridge() -> Node3D:
	var k:=_kit(NEW_START,NEW_AXIS,0.0)
	var centre:=86.0
	var half_span:=181.0*0.3048*0.5
	for side:float in [-1.0,1.0]:
		for station:float in [centre+side*half_span,centre+side*(half_span+154.0*0.3048)]:
			var q:=_along(NEW_PROFILE,station)
			var lateral:=(Vector2(q.x,q.z)-NEW_START).dot(k.ay)
			k.box(station,-3,lateral,5.1,5.3,10.6,"rx_bbrick",false)
			k.box(station,2.3,lateral,3.8,q.y-4.5,8.9,"rx_stone",false)
			k.box(station,q.y-2.2,lateral,4.9,0.9,9.4,"rx_stone",false)
		for i in range(1,NEW_PROFILE.size()):
			var a:=_loc(k,NEW_PROFILE[i-1])
			var b:=_loc(k,NEW_PROFILE[i])
			var v:=(a.z+b.z)*0.5+side*3.92
			_bar(k,a.x,a.y-0.75,b.x,b.y-0.75,v,1.05,0.14,"rx_grey")
			_bar(k,a.x,a.y-0.19,b.x,b.y-0.19,v,0.16,0.26,"rx_stone")
	return Landmarks._batch(k,"New Bridge")

## The railway bridge just downstream: dark green lattice girders on brick piers.
static func _rail_bridge() -> Node3D:
	var k := _bridge_kit()
	var start := Vector2(-1969.4, -186.6)
	var u0 := start.dot(k.ax) + 3.0
	var vc := start.dot(k.ay) + 34.8        # between the two tracks
	var n := 24
	var bay := 186.0 / n
	for s: float in [-1.0, 1.0]:
		var v := vc + s * 5.6
		k.box(u0 + 93.0, 15.0, v, 186.0, 0.5, 0.7, "rx_bgreen", false)
		k.box(u0 + 93.0, 10.3, v, 186.0, 0.6, 0.7, "rx_bgreen", false)
		for i in n + 1:
			k.box(u0 + i * bay, 10.3, v, 0.35, 5.2, 0.8, "rx_sage", false)
		for i in n * 2:
			var x0 := u0 + i * bay * 0.5
			_bar(k, x0, 10.9, x0 + bay * 0.5, 15.0, v, 0.2, 0.15, "rx_bgreen")
			_bar(k, x0, 15.0, x0 + bay * 0.5, 10.9, v, 0.2, 0.15, "rx_bgreen")
	for t: float in [0.0, 56.5, 115.5, 165.5, 192.0]:
		var u := start.dot(k.ax) + t
		k.box(u, -3.0, vc, 3.4, 13.2, 9.6, "rx_bbrick", false)
		for s: float in [-1.0, 1.0]:
			k.box(u, -3.0, vc + s * 5.6, 3.6, 19.0, 2.8, "rx_bbrick", false)
			k.box(u, 16.0, vc + s * 5.6, 4.0, 0.5, 3.2, "slate", false)
	return Landmarks._batch(k, "Rochester Railway Bridge")


# ------------------------------------------------------------------------------------------ High Street

## Royal Victoria & Bull Hotel: a new face on the High Street wall of the mapped block. Black-painted
## ground floor, yellow-brown brick above, white sashes, red lettering and the carriage arch.
static func _victoria_bull() -> Node3D:
	var k := _front(Vector2(-1911.3, -113.2), Vector2(-1898.1, -93.0), Vector2(-1899.5, -103.4), 8.3)
	var L := 24.1
	var top := 10.8
	var arch := 1.5
	k.box(0, -0.4, 0.05, L, 3.9, 0.5, "rx_black", false)
	k.box(0, 3.5, 0.05, L, top - 3.5, 0.5, "rx_stock", false)
	k.box(0, 3.4, 0.2, L + 0.2, 0.22, 0.5, "rx_cream", false)
	k.box(0, top - 0.15, 0.15, L + 0.3, 0.35, 0.8, "portland", false)
	for i in 9:
		var u := (i - 4) * 2.62
		_win(k, u, 4.2, 0.3, 1.15, 1.95, "rx_paint")
		_win(k, u, 7.6, 0.3, 1.15, 1.6, "rx_paint")
		if absf(u - arch) > 2.6:
			_win(k, u, 0.7, 0.3, 1.25, 2.1, "rx_paint")
	k.box(0, 6.62, 0.33, 17.5, 0.36, 0.06, "rx_red", false)      # the hotel's name: one slim red lettering band
	k.box(arch, 0, 0.32, 3.4, 3.4, 0.1, "dark", false)                  # carriage arch
	for s: float in [-1.0, 1.0]:
		k.cyl(arch + s * 1.95, 0, 1.25, 0.19, 0.22, 3.4, "rx_cream")
		k.box(arch + s * 1.95, 0, 0.45, 0.5, 3.4, 0.3, "rx_cream", false)
	k.box(arch, 3.4, 0.95, 4.7, 0.4, 1.4, "rx_cream", false)
	k.box(arch, 3.8, 1.3, 1.6, 1.25, 0.3, "rx_red", false)              # royal arms over the porch
	k.box(arch, 4.05, 1.47, 1.0, 0.75, 0.06, "rx_gold", false)
	return Landmarks._batch(k, "Royal Victoria and Bull Hotel")


## Medway Register Office (the Corn Exchange's Northgate side): a tall buff-brick Italianate block
## with three round-headed upper windows.
static func _register_office() -> Node3D:
	var k := _front(Vector2(-1773.6, -9.2), Vector2(-1794.3, 2.6), Vector2(-1777.9, -2.0), 5.1)
	var H := 13.6
	k.box(0, -0.4, 0.05, 23.8, 8.5, 0.5, "rx_buff", false)
	k.box(0, -0.4, -5.0, 15.0, H + 0.4, 10.6, "rx_buff", false)
	k.box(0, H, -5.0, 15.5, 0.45, 11.1, "portland", false)
	k.box(0, H + 0.45, -5.0, 15.0, 0.7, 10.6, "rx_buff", false)
	k.box(0, 0, 0.36, 15.2, 0.9, 0.2, "portland", false)
	k.box(0, 3.6, 0.36, 15.2, 0.3, 0.2, "portland", false)
	k.box(0, 7.4, 0.36, 15.2, 0.3, 0.2, "portland", false)
	for i in 3:
		var u := (i - 1) * 4.2
		_win(k, u, 8.3, 0.3, 1.9, 3.3, "portland")
		k.cyl(u, 11.6 - 0.05, 0.36, 0.95, 0.95, 0.1, "portland", 16)       # round head
		_rot(k, Basis(Vector3.RIGHT, PI * 0.5))
		k.cyl(u, 11.6 - 0.04, 0.4, 0.75, 0.75, 0.08, "glass", 16)
		_rot(k, Basis(Vector3.RIGHT, PI * 0.5))
		_win(k, u, 4.3, 0.3, 1.6, 2.5, "portland")
		if i != 1:
			_win(k, u, 1.1, 0.3, 1.6, 2.0, "portland")
	k.box(0, 0, 0.36, 2.6, 3.0, 0.24, "portland", false)                 # doorcase
	k.box(0, 0, 0.5, 1.5, 2.5, 0.1, "rx_door", false)
	k.roof(0, 3.0, 0.45, 3.0, 0.7, 0.5, "portland")
	return Landmarks._batch(k, "Medway Register Office")


## College Gate (Chertsey's Gate): stone gateway with a weatherboarded house over it. The lane runs
## through along u, so nothing here is solid.
static func _college_gate() -> Node3D:
	var k := _kit(Vector2(-1832.23, 35.93), Vector2(-0.8412, 0.5408), 6.5)
	for s: float in [-1.0, 1.0]:
		k.box(0, 0, s * 3.15, 9.2, 4.4, 2.4, "rag", false)
		for e: float in [-1.0, 1.0]:
			k.box(e * 4.45, 0, s * 1.85, 0.5, 3.0, 0.35, "caen", false)        # arch jambs
			k.box(e * 4.45, 2.9, s * 1.35, 0.5, 0.7, 1.0, "caen", false)       # shoulders of the pointed arch
			k.box(e * 4.45, 3.5, s * 0.6, 0.5, 0.5, 1.3, "caen", false)
	k.box(0, 3.9, 0, 9.2, 0.5, 3.9, "rag", false)
	k.box(0, 4.4, 0, 9.7, 2.8, 9.2, "rx_wboard", false)
	k.roof(0, 7.2, 0, 10.0, 3.3, 9.6, "rx_tile")
	for e: float in [-1.0, 1.0]:
		_gable_u(k, e * 4.95, 7.2, 0, 9.0, 3.1, 0.14, "rx_wboard")
		for s: float in [-1.0, 1.0]:
			_win_u(k, e * 4.85, 5.0, s * 2.3, 1.1, 1.3, "rx_paint", e)
		_win_u(k, e * 5.02, 7.7, 0, 0.9, 1.0, "rx_paint", e)
		for j in 8:      # board lines
			k.box(e * 4.87, 4.55 + j * 0.34, 0, 0.06, 0.05, 9.2, "rx_wline", false)
			k.box(e * 5.04, 7.3 + j * 0.34, 0, 0.06, 0.05, 9.0 * (1.0 - (0.12 + j * 0.34) / 3.1), "rx_wline", false)
			k.box(0, 4.55 + j * 0.34, e * 4.62, 9.7, 0.05, 0.06, "rx_wline", false)
	return Landmarks._batch(k, "College Gate")


## St Nicholas, the parish church beside the cathedral: the Blender model (docs/gemini/landmarks/st_nicholas_rochester.md).
static func _st_nicholas() -> Node3D:
	return LmChatham._blender("st_nicholas_rochester.glb", "St Nicholas Church", -1844.37, 7.2, 65.92, [-1861.8, 61.4, -1845.9, 47.9, -1838.9, 56.3, -1831.4, 65.5, -1834.1, 67.7, -1831.2, 70.8, -1829.7, 72.6, -1840.3, 81.8, -1844.7, 76.9, -1847.0, 79.0], 19.0)


## The Golden Lion: cream ground floor under a black fascia with gilt lettering, red brick above,
## and a hanging sign.
static func _golden_lion() -> Node3D:
	var k := _front(Vector2(-1607.1, 387.1), Vector2(-1611.8, 379.8), Vector2(-1613.9, 385.1), 4.7)
	var L := 8.7
	var top := 9.0
	k.box(0, -0.4, 0.05, L, 3.9, 0.5, "rx_cream", false)
	k.box(0, 3.5, 0.05, L, top - 3.5, 0.5, "rx_rbrick", false)
	k.box(0, 2.75, 0.12, L + 0.1, 0.75, 0.6, "rx_black", false)
	k.box(0, top - 0.15, 0.15, L + 0.2, 0.3, 0.7, "portland", false)
	for j in 13:
		if j != 3 and j != 10:
			k.box((j - 6.0) * 0.5, 2.95, 0.44, 0.34, 0.36, 0.04, "rx_gold", false)
	for u: float in [-2.9, 0.0, 2.9]:
		k.box(u, 0.3, 0.32, 2.3, 2.3, 0.08, "rx_black", false)
		k.box(u, 0.5, 0.36, 2.0, 1.9, 0.06, "glass", false)
	for s: float in [-1.0, 1.0]:
		k.box(s * (L * 0.5 - 0.2), -0.4, 0.34, 0.4, 3.2, 0.12, "rx_black", false)
	for i in 4:
		var u := (i - 1.5) * 2.05
		_win(k, u, 4.2, 0.3, 1.1, 1.8, "rx_paint")
		_win(k, u, 6.8, 0.3, 1.1, 1.6, "rx_paint")
	k.box(-3.7, 5.95, 0.95, 0.08, 0.08, 1.3, "rx_black", false)           # hanging sign
	k.box(-3.7, 4.8, 1.1, 0.1, 1.1, 0.85, "rx_black", false)
	k.box(-3.7, 5.05, 1.1, 0.14, 0.6, 0.5, "rx_gold", false)
	return Landmarks._batch(k, "The Golden Lion")


## The King's Head Hotel, corner of High Street and Boley Hill: the mapped block is already cream
## with a grey roof; this adds the black pub front, the name high on both walls and a hanging sign.
static func _kings_head() -> Array:
	var out: Array = []
	var faces := [
		[Vector2(-1837.5, 6.5), Vector2(-1831.0, 19.6), Vector2(-1833.2, 7.7)],       # High Street
		[Vector2(-1831.0, 19.6), Vector2(-1848.6, 26.9), Vector2(-1838.1, 29.1)]]     # Boley Hill
	for f: Array in faces:
		var a: Vector2 = f[0]
		var b: Vector2 = f[1]
		var k := _front(a, b, f[2], 6.9)
		var L := a.distance_to(b)
		k.box(0, -0.4, 0.05, L, 3.7, 0.5, "rx_black", false)
		k.box(0, 3.3, 0.12, L + 0.1, 0.12, 0.62, "rx_gold", false)
		var n := int(L / 3.2)
		for i in n:
			k.box((i - (n - 1) * 0.5) * 3.2, 0.6, 0.32, 2.1, 1.9, 0.06, "glass", false)
		for j in 10:
			if j != 5:
				k.box((j - 4.5) * 0.75, 6.0, 0.3, 0.45, 0.55, 0.06, "rx_black", false)
		k.box(L * 0.5 - 1.0, 5.6, 0.9, 0.08, 0.08, 1.2, "rx_black", false)
		k.box(L * 0.5 - 1.0, 4.5, 1.05, 0.1, 1.05, 0.8, "rx_red", false)
		out.append(Landmarks._batch(k, "Kings Head Hotel"))
	return out


## Rochester Baptist Church, Crow Lane: red-brick gabled front banded in stone, a large traceried
## window over twin doors, and a slated turret either side.
static func _baptist_church() -> Node3D:
	var k := _front(Vector2(-1718.2, 319.4), Vector2(-1710.8, 310.7), Vector2(-1714.3, 321.1), 5.8)
	var L := 11.4
	var top := 9.2
	k.box(0, -0.4, 0.05, L, top + 0.4, 0.5, "rx_rbrick", false)
	_gable(k, 0, top, 0.05, 8.2, 3.6, 0.5, "rx_rbrick")
	for i in 3:
		k.box(0, top + 0.7 + i * 0.9, 0.3, 8.2 * (1.0 - (0.85 + i * 0.9) / 3.6), 0.22, 0.08, "rx_cream", false)
	for h: float in [3.3, 6.2, top - 0.2]:
		k.box(0, h, 0.3, L, 0.22, 0.08, "rx_cream", false)
	_win(k, 0, 4.2, 0.34, 3.4, 3.6, "rx_cream")
	_gable(k, 0, 7.8, 0.38, 3.4, 1.3, 0.1, "rx_cream", 4)
	for s: float in [-1.0, 1.0]:
		k.box(s * 1.25, 0, 0.34, 1.9, 3.1, 0.12, "rx_cream", false)
		k.box(s * 1.25, 0, 0.4, 1.3, 2.6, 0.08, "dark", false)
		k.box(s * 4.85, -0.4, 0.2, 1.7, 11.4, 1.7, "rx_rbrick", false)
		k.box(s * 4.85, 10.8, 0.2, 1.9, 0.25, 1.9, "rx_cream", false)
		k.cyl(s * 4.85, 11.0, 0.2, 0.05, 1.3, 2.8, "slate", 4)
		_rot(k, Basis(Vector3.UP, PI * 0.25))
		_win(k, s * 4.85, 4.4, 1.05, 0.7, 1.8, "rx_cream")
	return Landmarks._batch(k, "Rochester Baptist Church")


## The Casino Rooms, corner of Corporation Street and Blue Boar Lane: single-storey red brick with
## stone dressings; a columned stone porch on the splayed corner under a shaped gable with a round
## emblem, and shaped gables along both streets.
static func _casino_rooms() -> Array:
	var k := _kit(Vector2(-1624.95, 249.06), Vector2(0.8589, -0.5121), 4.5)
	var H := 7.2
	for v: float in [-4.0, 8.0]:                       # Corporation Street side
		_gable_u(k, 20.9, H, v, 6.2, 2.6, 0.5, "rx_rbrick", 4)
		k.box(20.9, H + 2.6, v, 0.6, 0.3, 1.2, "portland", false)
		k.box(20.95, H - 0.3, v, 0.6, 0.3, 6.6, "portland", false)
	for g: Vector2 in [Vector2(11.0, -13.9), Vector2(2.0, -12.95)]:   # Blue Boar Lane side
		_gable(k, g.x, H, g.y, 6.2, 2.6, 0.5, "rx_rbrick", 4)
		k.box(g.x, H + 2.6, g.y, 1.2, 0.3, 0.6, "portland", false)
		k.box(g.x, H - 0.3, g.y - 0.05, 6.6, 0.3, 0.6, "portland", false)
	var c := _front(Vector2(-1611.9, 229.0), Vector2(-1616.9, 227.4), Vector2(-1612.6, 222.5), 4.5)
	c.box(0, -0.3, 0.6, 5.0, 5.3, 1.6, "portland", false)
	c.box(0, 0, 1.42, 1.8, 2.9, 0.06, "dark", false)
	for u: float in [-2.1, -0.95, 0.95, 2.1]:
		c.cyl(u, 0, 1.7, 0.2, 0.23, 4.4, "portland")
	c.box(0, 4.4, 1.3, 5.3, 0.7, 1.3, "portland", false)
	c.box(0, 5.0, 0.5, 5.2, 1.6, 1.0, "portland", false)
	c.box(0, 6.6, 0.5, 3.8, 1.3, 1.0, "portland", false)
	c.box(0, 7.9, 0.5, 2.2, 0.9, 1.0, "portland", false)
	c.cyl(0, 6.85, 1.02, 1.0, 1.0, 0.1, "rx_navy", 20)
	_rot(c, Basis(Vector3.RIGHT, PI * 0.5))
	return [Landmarks._batch(k, "Casino Rooms"), Landmarks._batch(c, "Casino Rooms Porch")]


# ------------------------------------------------------------------------------------- Rochester station

## Rochester station (2015): a glazed two-storey hall in dark grey framing under a flat roof that
## oversails the forecourt (-v) and the Corporation Street end (-u).
static func _station() -> Node3D:
	var k := _kit(Vector2(-1640.09, 57.78), Vector2(0.9039, -0.4277), 4.6)
	var L := 43.1
	var W := 14.2
	k.box(0, 0, 0, L, 0.6, W, "rx_grey")
	k.box(0, 0.6, 0, L - 0.5, 7.1, W - 0.5, "rx_glassb")
	k.box(0, 3.9, 0, L - 0.3, 0.3, W - 0.3, "rx_grey", false)
	k.box(0, 7.3, 0, L - 0.3, 0.4, W - 0.3, "rx_grey", false)
	for i in 11:
		for s: float in [-1.0, 1.0]:
			k.box((i - 5) * 4.2, 0.6, s * (W * 0.5 - 0.2), 0.22, 7.1, 0.22, "rx_grey", false)
	for j in 4:
		for s: float in [-1.0, 1.0]:
			k.box(s * (L * 0.5 - 0.2), 0.6, (j - 1.5) * 4.2, 0.22, 7.1, 0.22, "rx_grey", false)
	k.box(-1.5, 7.7, -2.5, L + 5.0, 0.6, W + 7.0, "rx_grey", false)        # oversailing roof
	k.box(-1.5, 7.6, -2.5, L + 4.4, 0.12, W + 6.4, "rx_paint", false)         # soffit
	for i in 5:
		k.cyl((i - 2) * 10.0 - 1.5, 0, -12.3, 0.16, 0.16, 7.6, "steel")
	# station name on the fascia, as plain blocks: a red square and a white strip
	k.box(-3.4, 7.72, -13.14, 1.0, 0.56, 0.08, "rx_red", false)
	k.box(0.6, 7.82, -13.14, 5.6, 0.36, 0.08, "rx_paint", false)
	k.box(-25.54, 7.72, -3.4, 0.08, 0.56, 1.0, "rx_red", false)
	k.box(-25.54, 7.82, 0.6, 0.08, 0.36, 5.6, "rx_paint", false)
	k.box(0, 0.6, -W * 0.5 + 0.2, 9.0, 2.8, 0.2, "rx_grey", false)         # entrance doors
	k.box(0, 3.4, -W * 0.5 - 0.6, 10.0, 0.2, 1.6, "rx_grey", false)
	return Landmarks._batch(k, "Rochester Station")


# -------------------------------------------------------------------------- St Margaret's and Fort Clarence

## St Margaret's: a grey ragstone battlemented west tower in front of a plain stock-brick Georgian
## body with two tiers of windows and a slate roof. +u is east.
static func _st_margarets() -> Node3D:
	var k := _kit(Vector2(-2119.35, 560.12), Vector2(0.9785, 0.2064), 32.4)
	k.box(2.15, 0, 0, 24.3, 8.6, 23.2, "rx_stock")
	k.box(2.15, 8.3, 0, 24.7, 0.35, 23.6, "portland", false)
	k.roof(2.15, 8.6, 0, 24.7, 3.4, 23.6, "slate")
	for i in 5:
		var u := 2.15 + (i - 2) * 4.5
		for s: float in [-1.0, 1.0]:
			_win(k, u, 1.4, s * 11.6, 1.2, 1.7, "rx_paint", s)
			_win(k, u, 4.4, s * 11.6, 1.3, 2.7, "rx_paint", s)
			k.box(u, 7.1, s * 11.66, 0.9, 0.35, 0.1, "rx_paint", false)       # round head
	for v: float in [-6.5, 0.0, 6.5]:
		_win_u(k, 14.3, 3.4, v, 1.5, 3.4, "rx_paint")
	var tu := -11.2
	var tv := -1.55
	var th := 19.0
	k.box(tu, 0, tv, 6.2, th, 6.2, "rag")
	for h: float in [6.2, 12.4, th - 0.5]:
		k.box(tu, h, tv, 6.45, 0.3, 6.45, "caen", false)
	_crown(k, tu, tv, 2.75, th, "rag")
	k.box(tu - 2.6, 0, tv + 2.6, 1.8, th + 1.4, 1.8, "rag", false)           # stair turret
	k.box(tu - 3.13, 0, tv, 0.1, 2.6, 1.6, "rx_door", false)
	_win_u(k, tu - 3.1, 4.2, tv, 1.5, 3.0, "caen", -1.0)
	for s: float in [-1.0, 1.0]:
		k.box(tu + s * 3.13, 14.2, tv, 0.1, 2.3, 1.1, "dark", false)
		k.box(tu, 14.2, tv + s * 3.13, 1.1, 2.3, 0.1, "dark", false)
	return Landmarks._batch(k, "St Margarets Church")


## St Matthew's, Borstal: a small ragstone Gothic church, steep roof, lancets and a bellcote on the
## west gable (-u).
static func _st_matthews() -> Node3D:
	var k := _kit(Vector2(-3004.0, 1803.65), Vector2(0.7651, -0.6439), 43.0)
	k.box(0, 0, 0, 31.4, 6.9, 11.4, "rag")
	k.roof(0, 6.9, 0, 31.9, 3.9, 12.0, "rx_tile")
	for e: float in [-1.0, 1.0]:
		_gable_u(k, e * 15.8, 6.9, 0, 11.4, 3.9, 0.3, "rag", 8)
	k.box(-15.6, 10.5, 0, 0.9, 2.5, 2.1, "rag", false)                       # bellcote
	for s: float in [-1.0, 1.0]:
		k.box(-15.6, 11.1, s * 0.5, 0.96, 1.2, 0.5, "dark", false)
	k.roof(-15.6, 13.0, 0, 1.1, 0.9, 2.4, "rag")
	for i in 5:
		for s: float in [-1.0, 1.0]:
			_win(k, (i - 2) * 5.6, 1.8, s * 5.7, 0.9, 2.9, "caen", s)
	for d: float in [-1.5, 0.0, 1.5]:
		_win_u(k, -15.7, 2.6, d, 0.9, 3.6 if d == 0.0 else 2.8, "caen", -1.0)
	_win_u(k, 15.7, 2.6, 0, 2.6, 3.6, "caen")
	return Landmarks._batch(k, "St Matthews Church")


# ------------------------------------------------------------------------------------------ second pass

## The Royal Crown, at the Rochester end of the bridge: yellow stock brick over a dark pub front,
## white sashes, a slate mansard with dormers and tall stacks. +u faces the Esplanade, +v Corporation Street.
static func _royal_crown() -> Node3D:
	var k := _kit(Vector2(-1947.71, -143.35), Vector2(-0.6238, -0.7816), 7.2)
	var H := 8.5
	k.box(-1.25, 3.2, 7.05, 13.4, H - 3.2, 0.5, "rx_stock", false)
	k.box(-1.25, -0.4, 7.05, 13.4, 3.6, 0.5, "rx_black", false)
	k.box(8.8, 3.2, -1.75, 0.5, H - 3.2, 10.6, "rx_stock", false)
	k.box(8.8, -0.4, -1.75, 0.5, 3.6, 10.6, "rx_black", false)
	for i in 5:
		var u := -1.25 + (i - 2) * 2.6
		_win(k, u, 3.9, 7.3, 1.1, 1.8, "rx_paint")
		_win(k, u, 6.3, 7.3, 1.1, 1.5, "rx_paint")
		k.box(u, 0.5, 7.33, 1.7, 2.0, 0.06, "glass", false)
	for i in 4:
		var v := -1.75 + (i - 1.5) * 2.6
		_win_u(k, 9.05, 3.9, v, 1.1, 1.8, "rx_paint")
		_win_u(k, 9.05, 6.3, v, 1.1, 1.5, "rx_paint")
		k.box(9.08, 0.5, v, 0.06, 2.0, 1.7, "glass", false)
	k.box(0, H - 0.1, 0, 18.2, 0.3, 14.5, "portland", false)
	k.box(0, H + 0.2, 0, 16.6, 2.4, 12.9, "slate", false)             # mansard
	for i in 4:
		k.box(-1.25 + (i - 1.5) * 3.0, H + 0.5, 6.5, 1.2, 1.5, 0.5, "rx_paint", false)
		k.box(-1.25 + (i - 1.5) * 3.0, H + 0.7, 6.78, 0.8, 1.0, 0.06, "glass", false)
	for i in 3:
		k.box(8.35, H + 0.5, -1.75 + (i - 1) * 3.2, 0.5, 1.5, 1.2, "rx_paint", false)
		k.box(8.63, H + 0.7, -1.75 + (i - 1) * 3.2, 0.06, 1.0, 0.8, "glass", false)
	for c: Vector2 in [Vector2(-6.5, -4.5), Vector2(0.0, 0.0), Vector2(6.0, 4.0)]:
		k.box(c.x, H + 2.0, c.y, 1.6, 3.4, 0.8, "rx_stock", false)
	k.box(9.8, 5.2, 4.8, 1.2, 0.08, 0.08, "rx_black", false)          # hanging sign
	k.box(9.95, 4.1, 4.8, 0.8, 1.05, 0.1, "rx_navy", false)
	return Landmarks._batch(k, "The Royal Crown")


## Ye Arrow, Boley Hill: the mapped block is already white; this adds the green fascia boards and
## window surrounds, the timber door under a small porch and the hanging sign.
static func _ye_arrow() -> Node3D:
	var k := _front(Vector2(-1848.6, 26.9), Vector2(-1856.3, 30.5), Vector2(-1854.8, 34.0), 7.1)
	k.box(0, -0.4, 0.05, 8.5, 6.1, 0.5, "rx_paint", false)
	k.box(0, -0.4, 0.2, 8.5, 0.8, 0.3, "rx_black", false)
	k.box(0.6, 3.05, 0.34, 3.6, 0.6, 0.1, "rx_green", false)
	k.box(0.6, 3.22, 0.4, 2.4, 0.26, 0.04, "rx_cream", false)
	for u: float in [-2.8, 0.6, 3.2]:
		_win(k, u, 3.9, 0.3, 1.2, 1.4, "rx_green")
		if u != 0.6:
			_win(k, u, 0.9, 0.3, 1.2, 1.5, "rx_green")
	k.box(0.6, 0, 0.36, 1.3, 2.3, 0.1, "rx_door", false)
	k.box(0.6, 2.4, 0.7, 2.0, 0.14, 0.9, "rx_green", false)
	k.box(-3.9, 4.6, 0.9, 0.08, 0.08, 1.2, "rx_black", false)
	k.box(-3.9, 3.6, 1.05, 0.1, 0.95, 0.75, "rx_green", false)
	return Landmarks._batch(k, "Ye Arrow")


## Travelodge at Rochester Riverside: a five-storey dark brown brick L-shaped block with a regular grid of
## dark windows and a small blue sign at the top corner. A skin round the mapped block.
static func _travelodge() -> Node3D:
	var k := _kit(Vector2(-1559.62, 50.71), Vector2(0.4113, 0.9115), 6.4)
	var H := 16.5
	k.box(0, -0.4, -8.55, 42.1, H + 0.4, 14.9, "rx_dbrick", false)
	k.box(-14.7, -0.4, 7.2, 12.7, H + 0.4, 17.4, "rx_dbrick", false)
	k.box(0, H, -8.55, 42.3, 0.25, 15.1, "rx_grey", false)
	k.box(-14.7, H, 7.2, 12.9, 0.25, 17.6, "rx_grey", false)
	for r in 5:
		var h := 1.0 + r * 3.1
		for i in 12:
			var u := (i - 5.5) * 3.4
			k.box(u, h, -16.02, 1.5, 1.9, 0.06, "glass", false)
			if u > -8.0:
				k.box(u, h, -1.08, 1.5, 1.9, 0.06, "glass", false)
		for j in 9:
			var v := -13.6 + j * 3.4
			k.box(-21.07, h, v, 0.06, 1.9, 1.5, "glass", false)
		for j in 4:
			k.box(21.07, h, -13.6 + j * 3.4, 0.06, 1.9, 1.5, "glass", false)
	k.box(17.5, H - 1.9, -16.06, 4.0, 0.9, 0.08, "rx_blue", false)
	k.box(21.11, H - 1.9, -13.0, 0.08, 0.9, 4.0, "rx_blue", false)
	return Landmarks._batch(k, "Travelodge Rochester")


## The low stone river wall along the edge of the Esplanade gardens below the castle (the river side
## of the two mapped garden outlines).
static func _esplanade_wall() -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 0.0)
	var runs := [
		[Vector2(-2075.7, -30.7), Vector2(-2083.7, -19.8), Vector2(-2136.5, 47.8), Vector2(-2152.2, 68.2)],
		[Vector2(-2173.9, 93.2), Vector2(-2188.3, 112.4), Vector2(-2199.1, 126.1), Vector2(-2207.3, 142.8),
			Vector2(-2214.4, 148.9), Vector2(-2221.0, 156.8), Vector2(-2234.2, 173.8), Vector2(-2260.7, 203.4),
			Vector2(-2279.3, 223.1), Vector2(-2287.4, 237.2), Vector2(-2301.6, 251.8), Vector2(-2334.2, 284.9)]]
	for run: Array in runs:
		for i in run.size() - 1:
			var a: Vector2 = run[i]
			var b: Vector2 = run[i + 1]
			var d := b - a
			var L := d.length()
			var mid := (a + b) * 0.5
			var y := maxf(Terrain.height(a.x, a.y), Terrain.height(b.x, b.y))
			var turn := Basis(Vector3.UP, -atan2(d.y, d.x))
			k.box(mid.x, y - 0.6, mid.y, L, 1.0, 0.5, "rx_stone", false)      # plinth
			_rot(k, turn)
			k.box(mid.x, y + 0.4, mid.y, L, 0.5, 0.22, "caen", false)         # pierced panel
			_rot(k, turn)
			k.box(mid.x, y + 0.9, mid.y, L, 0.16, 0.45, "rx_stone", false)    # coping
			_rot(k, turn)
			var n := maxi(1, int(L / 6.0))
			for j in n:
				var p := a.lerp(b, float(j) / n)
				k.box(p.x, y - 0.6, p.y, 0.6, 1.85, 0.6, "rx_stone", false)
				_rot(k, turn)
	return Landmarks._batch(k, "Esplanade River Wall")

# ---------------------------------------------------------------------------------------- Rochester Castle

## Rochester Castle's curtain wall: the OSM "Rochester Castle" outline (tile -2_0), which traces both faces of
## the surviving masonry, in decimetres. TileBuilder._curtain builds the plain wall from the same
## outline. _castle_curtain dresses it in Kentish ragstone (the keep's "rag" photo texture) a few centimetres
## proud of the plain faces, puts a crenellated parapet on the outer face, and carries the wall's collision (the
## plain wall is in the tile's "detail" mesh, which has none): one shape for the wall, one for the parapet, both the
## very triangles you see. The wall walk stays at the height TileBuilder._curtain gives it; curtain_walk_y() says
## what that is, and the four climbs (climb.gd), the Lady's route (ghosts.gd) and mission 8's dead-drop "behind the
## third merlon from the river" stand on it. The parapet is open (no merlon, no breast)
## for 1.2 m either side of each climb, so the climber goes over through an embrasure.
const CASTLE_RING: Array[int] = [
	-19251, 377, -19225, 385, -19222, 375, -19184, 386, -19156, 313, -19194, 300, -19211, 285, -19194, 241, -19171, 153, -19141, 42,
	-19151, 38, -19223, 282, -19263, 371, -19336, 455, -19364, 483, -19382, 502, -19423, 532, -19432, 521, -19521, 597, -19512, 608,
	-19827, 885, -19831, 899, -19820, 915, -19820, 930, -19830, 945, -19844, 951, -19858, 949, -19871, 940, -19877, 921, -19873, 908,
	-19880, 897, -19975, 828, -19997, 821, -20235, 653, -20278, 600, -20320, 526, -20359, 443, -20367, 324, -20367, 284, -20364, 279,
	-20362, 235, -20359, 232, -20358, 180, -20356, 120, -20354, 77, -20350, 51, -20347, 33, -20344, 19, -20342, 10, -20337, -8,
	-20319, -67, -20296, -139, -20277, -194, -20299, -202, -20213, -442, -20177, -548, -20136, -668, -20118, -720, -20116, -728, -20095, -722,
	-20093, -727, -20082, -753, -20079, -761, -20077, -765, -20076, -771, -20073, -782, -20077, -783, -20076, -790, -20076, -793, -20075, -796,
	-20074, -798, -20072, -799, -20071, -801, -20070, -804, -20085, -832, -20054, -847, -20051, -849, -20049, -850, -20048, -852, -20047, -857,
	-20047, -865, -20046, -868, -20046, -871, -20045, -877, -20044, -887, -20043, -890, -20041, -893, -20039, -895, -20037, -897, -20034, -898,
	-20031, -900, -20028, -903, -20026, -904, -20024, -906, -20021, -908, -20017, -909, -20010, -911, -19992, -914, -19988, -914, -19985, -913,
	-19978, -910, -19966, -902, -19962, -898, -19959, -895, -19958, -891, -19956, -883, -19955, -882, -19954, -881, -19952, -880, -19950, -880,
	-19949, -878, -19948, -877, -19947, -874, -19945, -865, -19945, -862, -19945, -860, -19944, -857, -19943, -855, -19942, -854, -19940, -852,
	-19939, -850, -19938, -848, -19937, -847, -19934, -844, -19932, -842, -19931, -840, -19930, -838, -19930, -835, -19928, -814, -19927, -812,
	-19926, -810, -19924, -807, -19919, -801, -19901, -784, -19875, -808, -19901, -834, -19907, -842, -19912, -849, -19915, -854, -19919, -860,
	-19921, -865, -19924, -870, -19926, -876, -19928, -882, -19931, -895, -19933, -904, -19936, -915, -19939, -930, -19941, -934, -19942, -936,
	-19944, -937, -19947, -937, -20008, -929, -20073, -919, -20096, -888, -20103, -879, -20107, -874, -20109, -871, -20111, -869, -20112, -866,
	-20113, -864, -20114, -859, -20115, -855, -20115, -849, -20115, -844, -20115, -834, -20116, -805, -20117, -782, -20117, -776, -20118, -770,
	-20118, -764, -20119, -756, -20121, -747, -20122, -739, -20125, -728, -20128, -718, -20129, -712, -20226, -433, -20343, -104, -20336, -101,
	-20317, -95, -20332, -48, -20343, -14, -20349, 4, -20351, 15, -20353, 28, -20358, 57, -20361, 78, -20363, 105, -20366, 145,
	-20370, 192, -20377, 341, -20403, 340, -20399, 383, -20397, 427, -20408, 434, -20400, 452, -20382, 488, -20379, 493, -20377, 496,
	-20375, 501, -20348, 549, -20345, 572, -20325, 593, -20299, 619, -20267, 645, -20242, 665, -20212, 687, -20195, 699, -19999, 835,
	-19982, 840, -19890, 907, -19893, 923, -19888, 941, -19878, 958, -19863, 968, -19841, 969, -19824, 963, -19810, 949, -19804, 932,
	-19805, 913, -19816, 894, -19503, 619, -19493, 630, -19478, 618, -19466, 631, -19407, 581, -19422, 564, -19406, 551, -19364, 517,
	-19353, 505,
]
const CASTLE_MID := Vector2(-1998.8, -23.5)   # middle of the bailey (climb.gd CASTLE_C)
## Outer face points of the four climbable sections (climb.gd CASTLE_WALLS), where the parapet stays open.
const CASTLE_CLIMBS: Array[Vector2] = [Vector2(-1930.2, 44.1), Vector2(-1970.0, 80.1), Vector2(-2022.6, -43.3), Vector2(-2012.2, -73.9)]
const CURTAIN_SKIN := 0.05    # the dressed faces stand this far off the plain ones
const CURTAIN_LIFT := 0.03    # the dressed wall walk lies this far over the plain one
const CURTAIN_BREAST := 1.0   # parapet above the wall walk, to the embrasure sills
const MERLON_H := 0.95
const MERLON_L := 1.5
const CRENEL_L := 0.8
const CLIMB_GAP := 1.2
const PARAPET_THICK := 4.5    # a wall up to this thick has a parapet on its outer face
const BASTION_THICK := 8.0    # and so has the long face of a tower or bastion up to this deep
const Layers = preload("res://scripts/layers.gd")


## Top of the plain curtain wall at a ring point (TileBuilder._curtain's formula).
static func _curtain_top(p: Vector2) -> float:
	return Terrain.height(p.x, p.y) + 3.5 + sin(p.x * 0.3 + p.y * 0.22) * 0.55 + TileBuilder.hs(p.x + p.y) * 0.4


## The outline in metres, to the last bit as TileBuilder._pts makes it (each coordinate times 0.1 before it is
## rounded into the vector). Scaling the vector instead moves points by a tenth of a millimetre, which is enough
## for Geometry2D.triangulate_polygon to cut the tilted top differently from the plain wall: the two tops then
## cross, up to 13 cm apart, and the plain one shows through.
static func _castle_ring() -> PackedVector2Array:
	var ring := PackedVector2Array()
	for i in range(0, CASTLE_RING.size() - 1, 2):
		ring.append(Vector2(float(CASTLE_RING[i]) * 0.1, float(CASTLE_RING[i + 1]) * 0.1))
	return ring


static var _walk_lock := Mutex.new()
static var _walk_made := false
static var _walk_ring := PackedVector2Array()
static var _walk_top := PackedFloat32Array()
static var _walk_tris := PackedInt32Array()
static var _walk_box := Rect2()
static var _landings: Array = []     # [middle of the outer edge, along, inward, depth, height] (_make_landings)

## Height of the curtain's wall walk at (x, z) as built (the ring triangulated between its corner heights, which
## is what TileBuilder._curtain's top and the collision follow, plus CURTAIN_LIFT, or the stone landing at a climb);
## NAN off the wall. Climb tops and mission markers on the wall should use this rather than the formula at their own
## point: on the steep river side the two differ by up to 2 m.
static func curtain_walk_y(x: float, z: float) -> float:
	_walk_ready()
	var p := Vector2(x, z)
	if not _walk_box.has_point(p):
		return NAN
	for l: Array in _landings:
		var r: Vector2 = p - (l[0] as Vector2)
		var back := r.dot(l[2])
		if absf(r.dot(l[1])) <= CLIMB_GAP and back >= 0.0 and back <= float(l[3]):
			return l[4]
	return _walk_raw(p)


## p moved onto the wall walk: straight up or down if it is over the wall, or sideways to the nearest part of the
## walk (0.35 m in from its edge) if that is within `reach`. p itself if the wall is not there or its walk is more
## than 3.5 m above or below. `inset`: a point on the wall but nearer than this to its edge is moved in to it, out of
## the parapet (0 leaves it, which is cheaper).
static func curtain_snap(p: Vector3, reach := 1.5, inset := 0.35) -> Vector3:
	_walk_ready()
	var q := Vector2(p.x, p.z)
	if not _walk_box.grow(reach).has_point(q):
		return p
	var y := curtain_walk_y(q.x, q.y)
	if is_nan(y):
		var best := reach
		var n := _walk_ring.size()
		for i in n:
			var c := Geometry2D.get_closest_point_to_segment(q, _walk_ring[i], _walk_ring[(i + 1) % n])
			var d := c.distance_to(q)
			if d >= best or d < 0.001:
				continue
			var s := c + (c - q) / d * 0.35
			var sy := curtain_walk_y(s.x, s.y)
			if not is_nan(sy):
				best = d
				y = sy
				p = Vector3(s.x, p.y, s.y)
	elif inset > 0.0:
		var near := inset
		var n := _walk_ring.size()
		for i in n:
			var c := Geometry2D.get_closest_point_to_segment(q, _walk_ring[i], _walk_ring[(i + 1) % n])
			var d := c.distance_to(q)
			if d >= near or d < 0.001:
				continue
			var s := c + (q - c) / d * inset
			var sy := curtain_walk_y(s.x, s.y)
			if not is_nan(sy):
				near = d
				y = sy
				p = Vector3(s.x, p.y, s.y)
	return Vector3(p.x, y, p.z) if not is_nan(y) and absf(y - p.y) < 3.5 else p


static func _walk_ready() -> void:
	if _walk_made:
		return
	# the model worker and the main thread may both ask first: one makes it, the other waits (it never changes after)
	_walk_lock.lock()
	if not _walk_made:
		_walk_make()
		_walk_made = true
	_walk_lock.unlock()


static func _walk_make() -> void:
	var ring := _castle_ring()
	var top := PackedFloat32Array()
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		top.append(_curtain_top(p))
		box = box.expand(p)
	var tris := Geometry2D.triangulate_polygon(ring)
	var lands := _make_landings(ring, top, tris)
	_walk_top = top
	_walk_tris = tris
	_walk_box = box.grow(0.2)
	_landings = lands
	_walk_ring = ring


static func _walk_raw(p: Vector2) -> float:
	var y := _walk_at(p, _walk_ring, _walk_top, _walk_tris)
	# a point exactly on the seam of two triangles counts as inside neither: ask again a millimetre away
	return y if not is_nan(y) else _walk_at(p + Vector2(0.001, 0.0006), _walk_ring, _walk_top, _walk_tris)


static func _walk_at(p: Vector2, ring: PackedVector2Array, top: PackedFloat32Array, tris: PackedInt32Array) -> float:
	for k in range(0, tris.size(), 3):
		var a := ring[tris[k]]
		var b := ring[tris[k + 1]]
		var c := ring[tris[k + 2]]
		if not Geometry2D.point_is_inside_triangle(p, a, b, c):
			continue
		var den := (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
		if absf(den) < 1e-9:
			continue
		var wa := ((b.y - c.y) * (p.x - c.x) + (c.x - b.x) * (p.y - c.y)) / den
		var wb := ((c.y - a.y) * (p.x - c.x) + (a.x - c.x) * (p.y - c.y)) / den
		return wa * top[tris[k]] + wb * top[tris[k + 1]] + (1.0 - wa - wb) * top[tris[k + 2]] + CURTAIN_LIFT
	return NAN


## Where the wall walk at a climb is a ridge too steep to stand on (castle_west: 3.4 m up in 0.6 m), a level stone
## landing fills the open embrasure, no higher than the ridge it covers.
static func _make_landings(ring: PackedVector2Array, top: PackedFloat32Array, tris: PackedInt32Array) -> Array:
	var out: Array = []
	var n := ring.size()
	for c in CASTLE_CLIMBS:
		var at := Vector2.INF
		var along := Vector2.RIGHT
		for i in n:
			var j := (i + 1) % n
			if ring[i].distance_to(ring[j]) < CLIMB_GAP * 2.0:
				continue
			var q := Geometry2D.get_closest_point_to_segment(c, ring[i], ring[j])
			if q.distance_to(c) < at.distance_to(c):
				at = q
				along = (ring[j] - ring[i]).normalized()
		var inward := Vector2(-along.y, along.x)
		if not Geometry2D.is_point_in_polygon(at + inward * 0.1, ring):
			inward = -inward
		var lo := INF
		var hi := -INF
		var depth := 0.0
		for s: float in [-CLIMB_GAP, -CLIMB_GAP * 0.5, 0.0, CLIMB_GAP * 0.5, CLIMB_GAP]:
			for k in range(1, 100):
				var d := 0.05 * k
				var y := _walk_at(at + along * s + inward * d, ring, top, tris)
				if is_nan(y):
					break
				lo = minf(lo, y)
				hi = maxf(hi, y)
				depth = maxf(depth, d)
		if depth > 0.3 and (hi - lo) / depth > 1.5:
			out.append([at, along, inward, depth + 0.05, hi + 0.02])
	return out

## One triangle into [vertices, normals] (plain Arrays, appended in place), wound so its front faces along n
## (Godot: clockwise seen from the front).
static func _ctri(acc: Array, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	var vs: Array = acc[0]
	var ns: Array = acc[1]
	if (b - a).cross(c - a).dot(n) > 0.0:
		vs.append_array([a, c, b])
	else:
		vs.append_array([a, b, c])
	ns.append_array([n, n, n])


static func _cquad(acc: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_ctri(acc, a, b, c, n)
	_ctri(acc, a, c, d, n)


## A sloping slab standing on a wall walk: outer face from p0 to p1 (bottoms y0, y1), `th` thick towards `inward`,
## h0 high at p0 and h1 at p1. No underside (it sits on the walk); the end faces only where asked for.
static func _cslab(acc: Array, p0: Vector2, p1: Vector2, y0: float, y1: float, h0: float, h1: float, inward: Vector2, th: float,
		cap0 := true, cap1 := true) -> void:
	var i0 := p0 + inward * th
	var i1 := p1 + inward * th
	var o0 := Vector3(p0.x, y0, p0.y)
	var o1 := Vector3(p1.x, y1, p1.y)
	var n0 := Vector3(i0.x, y0, i0.y)
	var n1 := Vector3(i1.x, y1, i1.y)
	var up0 := Vector3(0, h0, 0)
	var up1 := Vector3(0, h1, 0)
	var nin := Vector3(inward.x, 0, inward.y)
	var along := (p1 - p0).normalized()
	var nal := Vector3(along.x, 0, along.y)
	_cquad(acc, o0, o1, o1 + up1, o0 + up0, -nin)
	_cquad(acc, n0, n1, n1 + up1, n0 + up0, nin)
	_cquad(acc, o0 + up0, o1 + up1, n1 + up1, n0 + up0, Vector3.UP)
	if cap0:
		_cquad(acc, o0, n0, n0 + up0, o0 + up0, -nal)
	if cap1:
		_cquad(acc, o1, n1, n1 + up1, o1 + up1, nal)


static func _castle_curtain() -> Node3D:
	var ring := _castle_ring()
	var n := ring.size()
	var top := PackedFloat32Array()
	for p in ring:
		top.append(_curtain_top(p))
	# outward normal of every edge (ring[i] to ring[i + 1]); the ring's turn is read once off its longest edge
	var longest := 0
	for i in n:
		if ring[i].distance_squared_to(ring[(i + 1) % n]) > ring[longest].distance_squared_to(ring[(longest + 1) % n]):
			longest = i
	var dl := ring[(longest + 1) % n] - ring[longest]
	var sgn := -1.0 if Geometry2D.is_point_in_polygon((ring[longest] + ring[(longest + 1) % n]) * 0.5 + Vector2(dl.y, -dl.x).normalized() * 0.1, ring) else 1.0
	var nrm := PackedVector2Array()
	for i in n:
		var d := ring[(i + 1) % n] - ring[i]
		nrm.append(Vector2(d.y, -d.x).normalized() * sgn if d.length() > 0.001 else Vector2.ZERO)
	# the dressed outline: every corner pushed out along its mitre
	var off := PackedVector2Array()
	for i in n:
		var m := nrm[i - 1] + nrm[i]
		if m.length() < 0.01:
			m = nrm[i] if nrm[i] != Vector2.ZERO else nrm[i - 1]
		m = m.normalized()
		off.append(ring[i] + m * CURTAIN_SKIN / maxf(m.dot(nrm[i] if nrm[i] != Vector2.ZERO else m), 0.4))
	var wall := [[], []]
	# faces, from the walk to well below the ground (as deep as the plain wall's, 7.5 m)
	for i in n:
		if nrm[i] == Vector2.ZERO:
			continue
		var j := (i + 1) % n
		var a := Vector3(off[i].x, top[i] + CURTAIN_LIFT, off[i].y)
		var b := Vector3(off[j].x, top[j] + CURTAIN_LIFT, off[j].y)
		_cquad(wall, a, b, b + Vector3.DOWN * 7.8, a + Vector3.DOWN * 7.8, Vector3(nrm[i].x, 0, nrm[i].y))
	# the wall walk: straight over the plain one (the same corners, CURTAIN_LIFT higher), so it covers it however
	# steeply the top tilts between a low outer face and a high inner one (the river side); each triangle carries its
	# own normal, so a steep one is textured from the side and not smeared. A rim joins it to the dressed faces.
	var tris := Geometry2D.triangulate_polygon(ring)
	for k in range(0, tris.size(), 3):
		var wa := Vector3(ring[tris[k]].x, top[tris[k]] + CURTAIN_LIFT, ring[tris[k]].y)
		var wb := Vector3(ring[tris[k + 1]].x, top[tris[k + 1]] + CURTAIN_LIFT, ring[tris[k + 1]].y)
		var wc := Vector3(ring[tris[k + 2]].x, top[tris[k + 2]] + CURTAIN_LIFT, ring[tris[k + 2]].y)
		var wn := (wb - wa).cross(wc - wa)
		if wn.length() < 1e-6:
			continue
		wn = wn.normalized()
		_ctri(wall, wa, wb, wc, wn if wn.y > 0.0 else -wn)
	for i in n:
		if nrm[i] == Vector2.ZERO:
			continue
		var j := (i + 1) % n
		_cquad(wall, Vector3(ring[i].x, top[i] + CURTAIN_LIFT, ring[i].y), Vector3(ring[j].x, top[j] + CURTAIN_LIFT, ring[j].y),
			Vector3(off[j].x, top[j] + CURTAIN_LIFT, off[j].y), Vector3(off[i].x, top[i] + CURTAIN_LIFT, off[i].y), Vector3.UP)
	# outer faces: facing away from the bailey, with the wall's other face 0.8-4.5 m behind (not a broken end), or up
	# to 8 m behind a face of 2 m or more (the bastion beside the Lady's walk, the corner towers)
	var thick := PackedFloat32Array()
	thick.resize(n)
	var deep := PackedByteArray()   # faces left out only because nothing is near enough behind them
	deep.resize(n)
	for i in n:
		thick[i] = 0.0
		var d := ring[(i + 1) % n] - ring[i]
		if nrm[i] == Vector2.ZERO or d.length() < 0.15:
			continue
		var mid := ring[i] + d * 0.5
		if nrm[i].dot(mid - CASTLE_MID) <= 0.0:
			continue
		var from := mid - nrm[i] * 0.02
		var to := mid - nrm[i] * BASTION_THICK
		var best := INF
		for j in n:
			if j == i or nrm[j].dot(nrm[i]) > -0.5:
				continue
			var a := ring[j]
			var b := ring[(j + 1) % n]
			if a.distance_squared_to(mid) > 64.0 and b.distance_squared_to(mid) > 64.0 and a.distance_squared_to(b) < 64.0:
				continue
			var hit = Geometry2D.segment_intersects_segment(from, to, a, b)
			if hit != null:
				best = minf(best, mid.distance_to(hit))
		if best >= 0.8 and best <= (BASTION_THICK if d.length() >= 2.0 else PARAPET_THICK):
			thick[i] = best
		elif best > PARAPET_THICK:
			deep[i] = 1
	# the short returns of a bastion, between two faces that have a parapet
	for i in n:
		var pv := thick[i - 1]
		var nx := thick[(i + 1) % n]
		if thick[i] == 0.0 and pv > 0.0 and nx > 0.0 and ring[i].distance_to(ring[(i + 1) % n]) < 2.5 and nrm[i] != Vector2.ZERO \
				and (deep[i] == 1 or maxf(pv, nx) > PARAPET_THICK):
			thick[i] = minf(pv, nx)
	# runs of consecutive outer edges, each walked as one line so the merlons keep their rhythm round bends
	var runs: Array = []
	var cur: Array = []
	for i in n:
		if thick[i] > 0.0:
			cur.append(i)
		elif not cur.is_empty():
			runs.append(cur)
			cur = []
	if not cur.is_empty():
		if not runs.is_empty() and thick[0] > 0.0 and runs[0][0] == 0:
			runs[0] = cur + runs[0]
		else:
			runs.append(cur)
	var par := [[], []]
	var gaps := 0
	for run: Array in runs:
		var s0 := PackedFloat32Array()   # where each edge starts along the run
		var total := 0.0
		for e: int in run:
			s0.append(total)
			total += off[e].distance_to(off[(e + 1) % n])
		if total < 1.0:
			continue
		# embrasures left open at the climbs
		var shut: Array = []
		for c in CASTLE_CLIMBS:
			for k in run.size():
				var e: int = run[k]
				var a := off[e]
				var b := off[(e + 1) % n]
				var q := Geometry2D.get_closest_point_to_segment(c, a, b)
				if q.distance_to(c) < 2.0:
					var s := s0[k] + a.distance_to(q)
					shut.append(Vector2(s - CLIMB_GAP, s + CLIMB_GAP))
					gaps += 1
					break
		# breast: the whole run but the embrasures at the climbs
		var open := [Vector2(0.0, total)]
		for g: Vector2 in shut:
			var next := []
			for iv: Vector2 in open:
				if g.y <= iv.x or g.x >= iv.y:
					next.append(iv)
					continue
				if g.x > iv.x:
					next.append(Vector2(iv.x, g.x))
				if g.y < iv.y:
					next.append(Vector2(g.y, iv.y))
			open = next
		for iv: Vector2 in open:
			_curtain_piece(par, run, s0, off, top, nrm, thick, iv.x, iv.y, CURTAIN_LIFT, CURTAIN_BREAST)
		# merlons, centred on the run
		var pitch := MERLON_L + CRENEL_L
		var count := int((total + CRENEL_L) / pitch)
		var start := (total - (count * pitch - CRENEL_L)) * 0.5
		for m in count:
			var a := start + m * pitch
			var b := a + MERLON_L
			var clear := true
			for g: Vector2 in shut:
				if b > g.x and a < g.y:
					clear = false
			if clear:
				_curtain_piece(par, run, s0, off, top, nrm, thick, a, b, CURTAIN_LIFT + CURTAIN_BREAST, MERLON_H, true)
	# the level landing in the open embrasure where the walk is too steep to stand on
	_walk_ready()
	for l: Array in _landings:
		var inw: Vector2 = l[2]
		var p0: Vector2 = (l[0] as Vector2) - (l[1] as Vector2) * CLIMB_GAP - inw * CURTAIN_SKIN
		var p1: Vector2 = (l[0] as Vector2) + (l[1] as Vector2) * CLIMB_GAP - inw * CURTAIN_SKIN
		var y0 := _walk_raw(p0 + inw * (CURTAIN_SKIN + 0.01))
		var y1 := _walk_raw(p1 + inw * (CURTAIN_SKIN + 0.01))
		_cslab(par, p0, p1, y0, y1, float(l[4]) - y0, float(l[4]) - y1, inw, float(l[3]) + CURTAIN_SKIN * 2.0 + 0.01)
	var root := Node3D.new()
	root.name = "Rochester Castle Curtain Wall"
	var body := StaticBody3D.new()
	body.name = "CurtainBody"
	body.collision_layer = Layers.WORLD
	body.collision_mask = Layers.STATIC_MASK
	root.add_child(body)
	var rag: Material = Landmarks.mat("rag")
	for acc: Array in [wall, par]:
		if (acc[0] as Array).is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(acc[0])
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(acc[1])
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = rag
		mi.visibility_range_end = 1800.0
		mi.visibility_range_end_margin = 70.0
		root.add_child(mi)
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(arrays[Mesh.ARRAY_VERTEX])
		cs.shape = sh
		body.add_child(cs)
	root.set_meta("climb_gaps", gaps)
	root.set_meta("runs", runs.size())
	return root


## How far the wall walk's inner edge stands over its outer edge at an outer-face point p (edge normal nr, wall
## thickness th there). TileBuilder._curtain gives every corner its own ground height, so where the wall holds
## back the bailey (the river side) the top tilts up towards the inside by up to 4 m. The parapet is raised by
## this much, so its breast is CURTAIN_BREAST over the highest part of the walk behind it and the merlons never
## stand lower than the walk.
static func _curtain_rise(p: Vector2, nr: Vector2, th: float, outer_top: float) -> float:
	var best := 0.0
	_walk_ready()
	if th > PARAPET_THICK:
		th = 2.0                   # a bastion: only the walk just behind the parapet counts
	for back: float in [th - 0.1, th * 0.5]:
		var q := p - nr * (CURTAIN_SKIN + back)
		var wy := _walk_raw(q)
		if not is_nan(wy):
			best = maxf(best, wy - CURTAIN_LIFT - outer_top)
	return minf(best, 4.5)


## The stretch [a, b] metres along a run of outer edges, as slabs `h` high standing `y` over the wall walk (and over
## its inner edge where that is the higher: _curtain_rise; `raise_base` lifts the slabs' feet by it, as for the
## merlons, otherwise their tops, as for the breast), as thick as a third of the wall (0.3-0.55 m), set back from
## the dressed outer face. Cut every 2 m at most so the top follows the walk.
static func _curtain_piece(acc: Array, run: Array, s0: PackedFloat32Array, off: PackedVector2Array, top: PackedFloat32Array,
		nrm: PackedVector2Array, thick: PackedFloat32Array, a: float, b: float, y: float, h: float, raise_base := false) -> void:
	var n := off.size()
	for k in run.size():
		var e: int = run[k]
		var f := (e + 1) % n
		var L := off[e].distance_to(off[f])
		if L < 0.001:
			continue
		var lo := maxf(a, s0[k])
		var hi := minf(b, s0[k] + L)
		if hi - lo < 0.02:
			continue
		var along := (off[f] - off[e]) / L
		var th := clampf(thick[e] * 0.3, 0.3, 0.55)
		var cuts := maxi(1, ceili((hi - lo) / 2.0))
		var pt := PackedVector2Array()
		var py := PackedFloat32Array()
		var pr := PackedFloat32Array()
		for c in cuts + 1:
			var t := (lerpf(lo, hi, float(c) / cuts) - s0[k]) / L
			var q := off[e].lerp(off[f], t)
			var ty := lerpf(top[e], top[f], t)
			pt.append(q)
			py.append(ty)
			pr.append(_curtain_rise(q, nrm[e], thick[e], ty))
		# a hair longer than the edge so neighbouring slabs close round a bend
		pt[0] -= along * (0.04 if lo > a else 0.0)
		pt[cuts] += along * (0.04 if hi < b else 0.0)
		for c in cuts:
			var b0 := py[c] + y + (pr[c] if raise_base else 0.0)
			var b1 := py[c + 1] + y + (pr[c + 1] if raise_base else 0.0)
			_cslab(acc, pt[c], pt[c + 1], b0, b1, h + (0.0 if raise_base else pr[c]), h + (0.0 if raise_base else pr[c + 1]),
				-nrm[e], th, c == 0, c == cuts - 1)

# ---------------------------------------------------------------------------------------- Eastgate House

## A bar in the v-height plane from (v0, h0) to (v1, h1), on a wall that runs along v.
static func _bar_v(k: Landmarks.Kit, u: float, v0: float, h0: float, v1: float, h1: float, th: float, wd: float, m: String) -> void:
	var dv := v1 - v0
	var dh := h1 - h0
	k.box(u, (h0 + h1) * 0.5 - th * 0.5, (v0 + v1) * 0.5, wd, th, sqrt(dv * dv + dh * dh), m, false)
	_rot(k, Basis(Vector3.RIGHT, -atan2(dh, dv)))


## Eastgate House (1590-91), High Street: the Blender model on its mapped outline (docs/gemini/landmarks/eastgate_house.md),
## including the garden railings and gate. Called from Landmarks.eastgate().
static func eastgate_house() -> Node3D:
	return LmChatham._blender("eastgate_house.glb", "Eastgate House", -1656.83, 5.35, 310.94,
		[-1656.8, 302.7, -1658.8, 303.9, -1660.2, 304.7, -1653.5, 317.1, -1653.2, 317.0, -1652.2, 316.5,
		 -1650.8, 316.7, -1649.4, 315.9, -1649.1, 314.9, -1648.2, 314.5, -1647.4, 314.8, -1645.8, 314.0,
		 -1645.8, 313.3, -1644.9, 312.8, -1644.3, 314.1, -1641.7, 312.9, -1642.4, 311.6, -1640.7, 310.7,
		 -1639.6, 311.2, -1638.1, 310.5, -1637.9, 309.2, -1636.0, 308.4, -1640.3, 299.3, -1645.0, 301.5,
		 -1647.0, 297.7], 16.85)


## Charles Dickens' Swiss chalet in the garden behind Eastgate House: two storeys of ochre boards,
## pale blue shutters, a white fretted balcony round the upper floor and deep white bargeboards under
## a shallow roof. +u is the gable front.
static func _dickens_chalet() -> Node3D:
	var k := _kit(Vector2(-1654.5, 296.25), Vector2(0.892, -0.452), 5.9)
	var L := 8.1
	var W := 5.7
	var H := 5.3
	k.box(0, -0.4, 0, L, H + 0.4, W, "rx_chalet")
	k.roof(0, H, 0, L + 2.0, 1.5, W + 2.2, "slate")
	k.roof(L * 0.5 - 0.05, H, 0, 0.12, 1.3, W - 0.2, "rx_chalet")
	k.box(L * 0.5 + 0.5, 2.6, 0, 1.0, 0.12, W + 1.6, "rx_paint", false)          # balcony
	k.box(0, 2.6, W * 0.5 + 0.4, L, 0.12, 0.8, "rx_paint", false)
	k.box(L * 0.5 + 0.97, 2.72, 0, 0.06, 0.85, W + 1.6, "rx_paint", false)
	k.box(0.5, 2.72, W * 0.5 + 0.77, L + 1.0, 0.85, 0.06, "rx_paint", false)
	for e: float in [-1.0, 1.0]:
		_bar_v(k, L * 0.5 + 1.0, e * (W * 0.5 + 1.1), H - 0.05, 0.0, H + 1.5, 0.3, 0.08, "rx_paint")
		k.box(L * 0.5 + 0.03, 0.2, e * 1.5, 0.08, 2.0, 0.9, "rx_shutter", false)
		k.box(L * 0.5 + 0.03, 3.0, e * 1.9, 0.08, 1.7, 0.8, "rx_shutter", false)
		k.box(L * 0.5 + 0.9, -0.4, e * (W * 0.5 + 0.7), 0.14, 3.0, 0.14, "rx_chalet", false)
	k.box(L * 0.5 + 0.03, 3.0, 0, 0.08, 1.9, 1.3, "rx_shutter", false)
	k.box(L * 0.5 + 0.03, 0.2, 0, 0.08, 2.1, 1.1, "rx_shutter", false)
	for i in 3:
		k.box((i - 1) * 2.4, 3.1, W * 0.5 + 0.03, 0.8, 1.5, 0.08, "rx_shutter", false)
	return Landmarks._batch(k, "Charles Dickens Chalet")


## Village churches with no hand-made landmark, drawn with the Blender parish_church model (34.84 m long, west
## tower at -x): [tile key, name, centre x, centre z, long dimension of the footprint, axis degrees, ground].
const PARISH_CHURCHES := [
	["-1_-8", "St James's, Cooling", -251.5, -7217.0, 34.0, -7.6, 11.5],
	["-6_4", "St John the Baptist, Halling", -5750.4, 4590.3, 33.1, -12.9, 9.4],
	["-7_-3", "Shorne parish church", -6971.8, -2541.5, 37.1, 22.6, 73.0],
	["-8_-5", "St Mary the Virgin", -7657.5, -4039.5, 34.2, 0.4, 34.2],
	["7_4", "St Michael and All Angels", 7616.4, 4658.9, 29.2, 0.7, 55.6],
]


static func _parish_church(ch: Array) -> Node3D:
	var x: float = ch[2]
	var z: float = ch[3]
	var g: float = ch[6]
	var s := clampf(float(ch[4]) / 34.84, 0.8, 1.15)
	var yaw := -deg_to_rad(float(ch[5]))
	# collision: the model's own plan (34.84 x 13.6 m, scaled), turned onto the footprint's axis
	var ax := Vector2(cos(yaw), -sin(yaw))
	var side := Vector2(-ax.y, ax.x)
	var hl := 17.42 * s
	var hw := 6.8 * s
	var foot: Array = []
	for c: Vector2 in [Vector2(-hl, -hw), Vector2(hl, -hw), Vector2(hl, hw), Vector2(-hl, hw)]:
		var p := Vector2(x, z) + ax * c.x + side * c.y
		foot.append_array([p.x, p.y])
	var root: Node3D = LmChatham._blender("parish_church.glb", String(ch[1]), x, g, z, foot, g + 7.0)
	if root.get_child_count() > 0:
		var inst := root.get_child(0) as Node3D
		inst.rotation.y = yaw
		inst.scale = Vector3.ONE * s
	return root

## The pale green riveted railway bridge over the High Street at St Margaret's Banks (Blender model over the
## generated decks of the two tracks): collision only round its six kerb-edge columns.
static func _hs_bridge() -> Node3D:
	var root: Node3D = LmChatham._blender("hs_rail_bridge.glb", "High Street railway bridge", HS_BRIDGE.x, 0.0, HS_BRIDGE.y, [], 0.0)
	var body := StaticBody3D.new()
	for c: Vector3 in HS_BRIDGE_COLS:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.76, HS_BRIDGE_SPRING - c.z + 0.4, 0.76)
		cs.shape = sh
		cs.position = Vector3(c.x, (HS_BRIDGE_SPRING + c.z - 0.4) * 0.5, c.y)
		body.add_child(cs)
	root.add_child(body)
	return root