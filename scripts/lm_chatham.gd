class_name LmChatham
## Hand-made landmarks for Chatham town centre and south. `build` runs on the main thread when a map tile is added.
## Shapes follow photographs looked at by eye (Wikimedia Commons / Geograph); sizes come from the mapped
## footprints and the LIDAR heights in the tile data.

## First point of each mapped building footprint that a model here replaces (the generic building is left out).
const SKIP: Array[Vector2] = [
	Vector2(-281.7, 513.1),    # Former Town Hall (Brook Theatre)
	Vector2(-518.2, 873.2),    # St John's Church, Railway Street
	Vector2(-440.8, 293.7),    # The Command House
	Vector2(-727.0, 672.7),    # Anchorage House
	Vector2(-623.8, 1151.4),   # St Michael's RC church
	Vector2(-409.6, 579.6),    # Chatham Waterfront bus station: oval canopy
	Vector2(-394.2, 553.5),    # ... second oval canopy
	Vector2(-408.0, 592.5),    # ... small round shelter
	Vector2(-395.1, 522.1),    # ... long curved shelter
	Vector2(-615.8, 1061.6),   # Chatham railway station street building
]

const STONE := "ch_ashlar"
const BRICK := "ch_brick_old"

static var _mc := {}

## Real surfaces (photo textures in assets/tex): key -> [texture id, repeats per metre, colour].
## The colour is the flat colour the surface should average out to (Landmarks.pbr_like); a 4th element
## `true` means the colour is a straight multiplier instead (the plank photo is near-black paint).
const TEX := {
	# Brook Theatre: warm buff ashlar, paler dressings, coarser grey-buff rusticated ground storey
	"ch_ashlar": ["large_sandstone_blocks_01", 0.6, "#cdbd98"],
	"ch_ashlar_lt": ["large_sandstone_blocks_01", 0.75, "#e2d6b8"],
	"ch_ashlar_base": ["large_sandstone_blocks_01", 0.4, "#a39a84"],
	# St John's: grey Kentish rag rubble with grey stone dressings and pedimented end
	"ch_rag": ["castle_wall_slates", 0.33, "#857f72"],
	"ch_greystone": ["large_sandstone_blocks_01", 0.5, "#b4b1a6"],
	# brickwork
	"ch_brick_old": ["Bricks097", 0.6, "#7e4636"],       # Command House, Mountbatten tower, Luton arches
	"ch_brick_red": ["Bricks051", 0.6, "#a3472f"],       # Pentagon, Thomas Waghorn
	"ch_brick_brown": ["Bricks097", 0.6, "#5e4034"],     # Gun Wharf: dark purple-brown
	"ch_brick_anch": ["Bricks051", 0.6, "#7d4638"],      # Anchorage House
	"ch_terracotta": ["Bricks051", 0.7, "#b4563c"],      # Theatre Royal front
	"ch_stock": ["yellow_brick", 0.6, "#b29a66"],        # station, Central Theatre hall
	"ch_stock_dk": ["yellow_brick", 0.6, "#9c8656"],     # St Michael's: weathered stocks
	"ch_stock_lt": ["yellow_brick", 0.6, "#c8b684"],     # Old Brook pumping station: pale gault-like
	# roofs
	"ch_slate": ["roof_slates_02", 0.4, "#585c64"],
	"ch_tile": ["clay_roof_tiles_02", 0.5, "#7a4a36"],   # Command House: old brown-red clay tiles
	# render, concrete, paving, dressings
	"ch_render": ["Plaster001", 0.5, "#ecebe4"],
	"ch_cream": ["large_sandstone_blocks_01", 0.8, "#e8dfc6"],
	"ch_conc": ["Concrete048", 0.4, "#b9b5aa"],
	"ch_conc_dk": ["Concrete048", 0.4, "#8f8f8a"],
	"ch_paving": ["PavingStones099", 0.5, "#9a9a92"],
	# timber
	"ch_deck": ["black_painted_planks", 0.5, Color(3.6, 3.0, 2.3), true],
	"ch_pile": ["black_painted_planks", 0.5, Color(1.9, 1.6, 1.3), true],
	"ch_soffit": ["black_painted_planks", 0.5, Color(6.0, 4.5, 2.7), true],
}


## Material: "#rrggbb" makes (and keeps) a plain colour of this file's own (paint, signs, metal, frames);
## a TEX key is a photo-textured surface, registered once in Landmarks._mats; anything else is Landmarks.mat.
static func _m(key: String) -> StandardMaterial3D:
	if not key.begins_with("#"):
		if TEX.has(key):
			if not Landmarks._mats.has(key):
				var t: Array = TEX[key]
				if t.size() > 3 and t[3]:
					Landmarks._mats[key] = Landmarks.pbr(t[0], t[1], t[2])
				else:
					Landmarks._mats[key] = Landmarks.pbr_like(t[0], t[1], Color(String(t[2])))
			return Landmarks._mats[key]
		return Landmarks.mat(key)
	if _mc.has(key):
		return _mc[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(key)
	m.roughness = 0.85
	_mc[key] = m
	return m


static func _kit(cx: float, cz: float, axx: float, axz: float, y0: float) -> Landmarks.Kit:
	var k := Landmarks.Kit.new()
	k.c = Vector2(cx, cz)
	k.ax = Vector2(axx, axz).normalized()
	k.ay = Vector2(-k.ax.y, k.ax.x)
	k.y0 = y0
	return k


static func _last(k: Landmarks.Kit) -> MeshInstance3D:
	return k.root.get_child(-1) as MeshInstance3D


static func _box(k: Landmarks.Kit, u: float, h: float, v: float, su: float, sh: float, sv: float, m: String, solid := false) -> void:
	k.box(u, h, v, su, sh, sv, "white", solid)
	_last(k).material_override = _m(m)


static func _cyl(k: Landmarks.Kit, u: float, h: float, v: float, rt: float, rb: float, sh: float, m: String, sides := 8) -> void:
	k.cyl(u, h, v, rt, rb, sh, "white", sides)
	_last(k).material_override = _m(m)


## A disc standing on edge: axis along u (along_u) or along v.
static func _disc(k: Landmarks.Kit, u: float, h: float, v: float, r: float, th: float, m: String, along_u: bool, sides := 20) -> void:
	_cyl(k, u, h - th * 0.5, v, r, r, th, m, sides)
	_last(k).basis = k.basis() * (Basis(Vector3.BACK, PI * 0.5) if along_u else Basis(Vector3.RIGHT, PI * 0.5))


## Pitched roof, ridge along u.
static func _roof(k: Landmarks.Kit, u: float, h: float, v: float, su: float, rise: float, sv: float, m: String) -> void:
	k.roof(u, h, v, su, rise, sv, "white")
	_last(k).material_override = _m(m)


## A gable (triangle) facing along v: `width` along u, `depth` along v.
static func _gable(k: Landmarks.Kit, u: float, h: float, v: float, width: float, rise: float, depth: float, m: String) -> void:
	k.roof(u, h, v, depth, rise, width, "white")
	_last(k).material_override = _m(m)
	_last(k).basis = k.basis()


## Hipped roof (a four-sided frustum) over a su x sv rectangle; top = fraction of the base left flat.
static func _hip(k: Landmarks.Kit, u: float, h: float, v: float, su: float, rise: float, sv: float, m: String, top := 0.0) -> void:
	_cyl(k, u, h, v, 0.7071 * top, 0.7071, rise, m, 4)
	_last(k).basis = k.basis() * Basis.from_scale(Vector3(su, 1.0, sv)) * Basis(Vector3.UP, PI * 0.25)


## An elliptical slab (rx along u, rz along v), rim tapering from rb (bottom) to rt (top) as fractions.
static func _oval(k: Landmarks.Kit, u: float, h: float, v: float, rx: float, rz: float, rt: float, rb: float, sh: float, m: String) -> void:
	_cyl(k, u, h, v, rt, rb, sh, m, 28)
	_last(k).basis = k.basis() * Basis.from_scale(Vector3(rx, 1.0, rz))


## A thin panel on a wall face: along u when `au`, else along v. w wide, hh high, d proud.
static func _pan(k: Landmarks.Kit, u: float, v: float, au: bool, w: float, h0: float, hh: float, m: String, d := 0.12) -> void:
	if au:
		_box(k, u, h0, v, w, hh, d, m)
	else:
		_box(k, u, h0, v, d, hh, w, m)


## A box laid along the world segment a-b, pushed `off` to the left of a->b, from height y up by h.
static func _seg(k: Landmarks.Kit, a: Vector2, b: Vector2, off: float, y: float, h: float, thick: float, m: String) -> void:
	var d := b - a
	var L := d.length()
	if L < 0.05:
		return
	d /= L
	var n := Vector2(d.y, -d.x)
	var mid := (a + b) * 0.5 + n * off
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(L, h, thick)
	mi.mesh = bm
	mi.material_override = _m(m)
	mi.transform = Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(-d.y, 0, d.x)), Vector3(mid.x, y + h * 0.5, mid.y))
	k.root.add_child(mi)


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	var out: Array = []
	match key:
		"-1_0":
			out.append(func(): return _town_hall())
			out.append(func(): return _st_johns())
			out.append(func(): return _bus_station())
			out.append(func(): return _command_house())
			out.append(func(): return _anchorage())
			out.append(func(): return _mountbatten())
			out.append(func(): return _theatre_royal())
			out.append(func(): return _sun_pier())
			out.append(func(): return _central_theatre())
			out.append(func(): return _reclad("Pentagon Centre brickwork", [-396.7, 696.9, -381.3, 672.0, -376.2, 663.7, -375.2, 656.2, -360.4, 636.8, -338.4, 636.0, -319.8, 626.6, -281.3, 613.6, -257.9, 654.1, -237.8, 689.0, -232.8, 697.8, -226.0, 708.8, -210.5, 740.2, -216.0, 742.6, -209.8, 752.9, -193.7, 779.1, -178.4, 796.6, -147.9, 831.4, -158.7, 841.2, -171.6, 852.9, -190.7, 831.7, -205.9, 814.9, -215.9, 804.2, -233.8, 819.4, -239.8, 813.3, -263.7, 823.3, -257.7, 829.1, -277.2, 848.2, -295.5, 829.6, -296.4, 822.8, -293.1, 805.3, -303.9, 799.0, -313.2, 793.4, -320.0, 790.8, -325.4, 787.6, -322.2, 781.4, -328.8, 777.2, -323.2, 767.2, -320.6, 761.6, -322.2, 755.2, -335.0, 751.1, -347.6, 743.7, -366.9, 726.4, -378.9, 714.1, -384.7, 708.2, -395.3, 698.3], 7.9, 17.2, "ch_brick_red", [[7.4, 0.6, "ch_conc"], [12.3, 0.4, "ch_conc"], [16.9, 0.55, "ch_conc"]], []))
			out.append(func(): return _reclad("Gun Wharf brickwork", [-407.5, 46.7, -392.3, 51.0, -394.3, 58.1, -359.0, 68.1, -373.2, 117.8, -386.5, 114.1, -388.8, 122.4, -374.0, 126.6, -375.8, 132.7, -390.6, 128.5, -396.3, 148.5, -389.6, 150.4, -391.7, 158.0, -398.1, 156.2, -400.4, 164.5, -431.4, 155.7, -434.9, 154.7, -436.7, 161.1, -458.2, 155.0, -446.1, 112.9, -439.9, 114.6, -435.0, 97.5, -427.9, 72.6, -422.0, 74.3, -418.0, 60.4, -411.9, 62.1], 8.9, 14.0, "ch_brick_brown", [[13.9, 2.8, "lead"], [10.6, 1.2, "glass"]], []))
			out.append(func(): return _reclad("Chatham Library render", [-420.5, 394.2, -433.6, 398.5, -419.7, 439.7, -406.6, 435.3, -412.7, 417.2], 4.0, 12.3, "ch_render", [[4.0, 0.7, "ch_conc_dk"]], [[5.5, 1.7, 3.2, 1.2], [8.9, 1.6, 3.2, 1.2]]))
			# The Thomas Waghorn (the former post office, Railway Street): pale stone ground storey, red brick above
			out.append(func(): return _reclad("Thomas Waghorn facing", [-460.9, 792.0, -463.1, 790.1, -468.6, 786.3, -470.1, 788.4, -475.1, 785.1, -474.5, 784.2, -474.9, 782.9, -481.3, 778.3, -499.0, 804.0, -495.5, 806.3, -479.4, 816.6, -476.6, 816.9, -475.3, 814.9, -469.3, 805.2, -468.1, 803.4], 5.2, 14.9, "ch_brick_red", [[10.5, 0.3, "ch_ashlar_lt"], [14.5, 0.45, "ch_ashlar_lt"]], [[7.4, 2.2, 3.6, 2.2], [11.3, 2.2, 3.6, 2.3]], [10.6, "ch_ashlar_lt"]))
			out.append(func(): return _waghorn_gables())
			# Old Brook Pumping Station (museum): pale yellow brick with stone plinth, band and cornice
			out.append(func(): return _reclad("Old Brook Pumping Station brickwork", [-178.3, 868.8, -173.6, 865.2, -174.9, 863.5, -171.7, 861.1, -173.3, 859.1, -165.9, 853.4, -164.5, 855.3, -162.0, 853.3, -153.7, 864.1, -158.0, 867.3, -159.2, 865.7, -162.1, 868.0, -160.9, 869.6, -165.0, 872.7, -166.6, 870.7, -167.8, 871.6, -169.2, 869.8, -172.2, 872.1, -173.5, 870.4, -175.7, 872.1], 3.2, 9.1, "ch_stock_lt", [[3.2, 0.9, "ch_greystone"], [6.4, 0.35, "ch_cream"], [8.7, 0.45, "ch_cream"]], []))
			out.append(func(): return _fascia("B&M Bargains Chatham", [-575.0, 592.5, -559.9, 635.7, -595.1, 647.9, -610.3, 604.7], 4.5 + 7.7, 1.5, "#f47b20", "#1f4fa3"))
			out.append(func(): return _fascia("Halfords Chatham", [-128.4, 854.7, -148.2, 868.1, -123.5, 904.0, -115.5, 898.6, -103.7, 890.6], 4.1 + 7.85, 1.3, "#ee7d11", "#1c1c1c"))
			out.append(func(): return _fascia("Iceland Chatham", [-97.0, 1000.5, -84.8, 979.6, -74.7, 962.3, -91.3, 952.7, -97.7, 956.2, -116.9, 989.0], 4.0 + 8.5, 1.2, "#d6202a", "#f2f2f2"))
			out.append(func(): return _fascia("McDonalds Chatham", [-207.9, 864.8, -220.7, 877.2, -234.1, 890.2, -229.3, 895.0, -217.8, 883.9, -203.2, 869.7], 4.0 + 7.4, 0.9, "#2f4f3a", "#f4c21f"))
			out.append(func(): return _fascia("TK Maxx Chatham", [-406.8, 767.6, -416.4, 780.3, -426.0, 793.0, -421.7, 796.3, -431.8, 809.7, -421.2, 817.6, -424.6, 822.0, -415.4, 828.8, -408.4, 819.6, -394.7, 801.5, -381.4, 784.0], 4.6 + 8.5, 1.1, "#c8102e", ""))
		"-1_1":
			out.append(func(): return _station())
			out.append(func(): return _st_michaels())
		"0_1":
			out.append(func(): return _luton_arches())
		"-2_4":
			out.append(func(): return _fascia("Asda Chatham", [-1472.0, 4925.3, -1472.5, 4932.5, -1490.9, 4931.2, -1491.5, 4939.5, -1493.7, 4939.3, -1495.0, 4959.4, -1507.0, 4958.6, -1507.3, 4962.7, -1502.6, 4963.0, -1503.6, 4978.3, -1496.1, 4978.8, -1498.6, 5015.7, -1416.9, 5021.2, -1411.7, 4945.0, -1441.2, 4943.0, -1440.1, 4927.4], 128.4 + 10.9, 1.6, "#78be20", "#f4f4f0"))
			out.append(func(): return _fascia("Aldi Horsted", [-1538.4, 4039.7, -1541.7, 4106.3, -1517.0, 4107.5, -1513.7, 4041.5, -1512.6, 4019.2, -1525.9, 4018.5, -1526.1, 4023.9, -1537.5, 4023.3], 117.5 + 7.0, 1.3, "#0c2a66", "#f08a1c"))
			out.append(func(): return _fascia("Home Bargains Horsted", [-1538.4, 4039.7, -1545.5, 4039.3, -1544.9, 4027.1, -1556.8, 4026.5, -1557.4, 4038.9, -1568.2, 4038.4, -1571.5, 4104.8, -1541.7, 4106.3], 117.6 + 8.35, 1.4, "#d2232a", "#1d4f9e"))
			out.append(func(): return _fascia("Currys Horsted", [-1555.5, 4355.4, -1557.7, 4402.3, -1547.2, 4402.8, -1549.8, 4457.1, -1623.0, 4453.6, -1620.3, 4398.4, -1599.8, 4399.4, -1597.6, 4353.4], 121.9 + 7.95, 1.5, "#4c12a1", ""))
			out.append(func(): return _fascia("B&M Horsted", [-1556.6, 4325.9, -1612.0, 4323.4, -1609.1, 4258.9, -1553.7, 4261.4], 121.3 + 7.55, 1.5, "#f47b20", "#1f4fa3"))
		"0_3":
			out.append(func(): return _fascia("Morrisons Princes Park", [366.0, 3950.9, 368.7, 3931.4, 361.0, 3931.6, 359.7, 3940.9, 349.6, 3939.4, 348.0, 3948.9, 333.1, 3946.8, 325.7, 4002.3, 322.2, 4006.0, 314.2, 4047.8, 331.5, 4050.2, 330.8, 4056.3, 349.5, 4059.1, 350.0, 4053.0, 354.7, 4041.5, 363.7, 4039.9, 366.3, 4019.7, 362.5, 4019.2, 371.7, 3951.6], 57.4 + 6.1, 1.2, "#f6c81e", "#0a6b3a"))
	return out


## Brand-colour fascia band (and a thinner stripe under it) round the top of a mapped shed. No collision.
static func _fascia(nm: String, pts: Array, top: float, band: float, col: String, stripe: String) -> Node3D:
	var k := _kit(0, 0, 1, 0, 0)
	var ring := PackedVector2Array()
	for i in range(0, pts.size(), 2):
		ring.append(Vector2(pts[i], pts[i + 1]))
	var n := ring.size()
	for i in n:
		var a := ring[i]
		var b := ring[(i + 1) % n]
		if a.distance_to(b) < 3.0:
			continue
		var d := (b - a).normalized()
		var left := Vector2(d.y, -d.x)
		var off := 0.2
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + left * 0.4, ring):
			off = -0.2
		_seg(k, a - d * 0.2, b + d * 0.2, off, top - band, band + 0.25, 0.3, col)
		if stripe != "":
			_seg(k, a - d * 0.2, b + d * 0.2, off, top - band - 0.45, 0.4, 0.26, stripe)
	return Landmarks._batch(k, nm)


## Chatham Town Hall of 1900, now the Brook Theatre: three storeys of pale stone on a rusticated grey base,
## balustraded parapet, and the square clock tower with an octagonal lantern and green copper dome.
static func _town_hall() -> Node3D:
	var k := _kit(-287.2, 535.4, -0.517, -0.856, 5.2 - 0.3)
	var H := 11.8
	_box(k, -5.65, 0, 0, 21.3, H, 32.6, STONE, true)
	_box(k, 10.65, 0, 4.65, 11.3, H, 23.3, STONE, true)
	_box(k, 7.0, 0, -10.0, 4.0, H, 6.0, STONE, true)
	_hip(k, -5.65, H, 0, 18.5, 4.6, 29.8, "ch_slate", 0.4)
	_hip(k, 10.65, H, 4.65, 9.0, 3.4, 20.5, "ch_slate", 0.4)
	# street fronts: The Brook (v = -16.3, west) and Whiffen's Avenue (u = -16.3, south)
	var W := -16.3
	_pan(k, -5.65, W - 0.1, true, 21.5, 0, 2.4, "ch_ashlar_base", 0.22)
	_pan(k, W - 0.1, 0, false, 32.8, 0, 2.4, "ch_ashlar_base", 0.22)
	for hh in [4.3, 7.9]:
		_pan(k, -5.65, W - 0.12, true, 21.6, hh, 0.3, "ch_ashlar_lt", 0.3)
		_pan(k, W - 0.12, 0, false, 32.9, hh, 0.3, "ch_ashlar_lt", 0.3)
	_pan(k, -5.65, W - 0.25, true, 22.0, H - 0.75, 0.55, "ch_ashlar_lt", 0.6)
	_pan(k, W - 0.25, 0, false, 33.2, H - 0.75, 0.55, "ch_ashlar_lt", 0.6)
	var bays := []
	for i in 5:
		bays.append([-14.6 + i * 2.95, W - 0.07, true])
	for i in 10:
		bays.append([W - 0.07, -14.5 + i * 3.22, false])
	for b in bays:
		var bu: float = b[0]
		var bv: float = b[1]
		var au: bool = b[2]
		_pan(k, bu, bv, au, 1.25, 2.7, 1.5, "glass")
		_pan(k, bu, bv, au, 1.35, 4.9, 2.5, "glass")
		_disc(k, bu, 7.4, bv, 0.675, 0.12, "glass", not au, 12)
		_pan(k, bu, bv, au, 1.2, 8.6, 1.9, "glass")
		# pilaster between bays
		if au:
			_pan(k, bu + 1.47, bv - 0.05, true, 0.5, 2.4, H - 3.1, "ch_ashlar_lt", 0.2)
		else:
			_pan(k, bu - 0.05, bv + 1.61, false, 0.5, 2.4, H - 3.1, "ch_ashlar_lt", 0.2)
	# balustrade on the two street fronts
	_pan(k, -8.8, W + 0.1, true, 15.0, H + 0.95, 0.2, "ch_ashlar_lt", 0.4)
	_pan(k, W + 0.1, 0, false, 32.6, H + 0.95, 0.2, "ch_ashlar_lt", 0.4)
	for i in 17:
		_box(k, -16.0 + i * 0.9, H, W + 0.1, 0.2, 0.95, 0.2, "ch_ashlar_lt")
	for i in 36:
		_box(k, W + 0.1, H, -15.9 + i * 0.9, 0.2, 0.95, 0.2, "ch_ashlar_lt")
	# plain parapet on the other sides
	_box(k, -5.65, H, 16.15, 21.3, 0.9, 0.3, STONE)
	_box(k, 10.65, H, 16.15, 11.3, 0.9, 0.3, STONE)
	_box(k, 16.15, H, 4.65, 0.3, 0.9, 23.3, STONE)
	# channelled joints of the rusticated ground storey
	for hh in [0.8, 1.6]:
		_pan(k, -5.65, W - 0.22, true, 21.5, hh, 0.06, "#6f6a5c", 0.05)
		_pan(k, W - 0.22, 0, false, 32.8, hh, 0.06, "#6f6a5c", 0.05)
	# attic block and gable over the middle of The Brook front, small stone-capped turrets at the street corners
	_box(k, -8.8, H, W + 0.15, 5.2, 1.7, 0.6, "ch_ashlar_lt")
	_gable(k, -8.8, H + 1.7, W + 0.15, 5.8, 1.5, 0.6, "ch_ashlar_lt")
	_pan(k, -8.8, W - 0.2, true, 1.3, H + 0.35, 1.0, "glass", 0.08)
	for cv in [W + 0.75, 15.5]:
		_cyl(k, -15.55, H, cv, 0.75, 0.8, 2.1, "ch_ashlar_lt", 8)
		_cyl(k, -15.55, H + 2.1, cv, 0.95, 0.95, 0.25, "ch_ashlar_lt", 8)
		_cyl(k, -15.55, H + 2.35, cv, 0.12, 0.8, 0.9, "ch_ashlar", 8)
	# entrance on the corner of the west front
	_pan(k, -13.0, W - 0.3, true, 2.6, 0, 3.6, "ch_ashlar_lt", 0.5)
	_pan(k, -13.0, W - 0.52, true, 1.5, 0, 2.7, "#a3202c", 0.1)
	# clock tower at the north end of the west front
	var tu := 1.8
	var tv := -13.3
	_box(k, tu, 0, tv, 6.4, 24.0, 6.4, STONE, true)
	for hh in [H - 0.6, 17.2, 23.5]:
		_box(k, tu, hh, tv, 7.3, 0.5, 7.3, "ch_ashlar_lt")
	for s in [-1.0, 1.0]:
		# clock faces and belfry louvres on all four sides
		_disc(k, tu, 20.4, tv + s * 3.26, 1.45, 0.14, "#2c2a28", false, 24)
		_disc(k, tu, 20.4, tv + s * 3.33, 1.25, 0.1, "#f1ead2", false, 24)
		_box(k, tu, 20.4, tv + s * 3.4, 0.09, 0.95, 0.05, "dark")
		_box(k, tu + 0.3, 20.35, tv + s * 3.4, 0.6, 0.09, 0.05, "dark")
		_disc(k, tu + s * 3.26, 20.4, tv, 1.45, 0.14, "#2c2a28", true, 24)
		_disc(k, tu + s * 3.33, 20.4, tv, 1.25, 0.1, "#f1ead2", true, 24)
		_box(k, tu + s * 3.4, 20.4, tv, 0.05, 0.95, 0.09, "dark")
		_box(k, tu + s * 3.4, 20.35, tv + 0.3, 0.05, 0.09, 0.6, "dark")
		_pan(k, tu, tv + s * 3.22, true, 1.3, 13.0, 3.0, "glass", 0.1)
		_pan(k, tu + s * 3.22, tv, false, 1.3, 13.0, 3.0, "glass", 0.1)
		for t in [-1.0, 1.0]:
			# corner piers and urns round the lantern
			_box(k, tu + s * 2.75, 24.0, tv + t * 2.75, 0.9, 1.5, 0.9, "ch_ashlar_lt")
			_cyl(k, tu + s * 2.75, 25.5, tv + t * 2.75, 0.12, 0.38, 0.8, "ch_ashlar_lt", 8)
	_box(k, tu, 24.0, tv, 6.0, 0.8, 6.0, STONE)
	_cyl(k, tu, 24.8, tv, 2.25, 2.35, 4.4, STONE, 8)
	for i in 8:
		var a := TAU * i / 8.0
		_cyl(k, tu + cos(a) * 2.45, 24.8, tv + sin(a) * 2.45, 0.2, 0.22, 4.0, "ch_ashlar_lt", 8)
		var a2 := TAU * (i + 0.5) / 8.0
		_box(k, tu + cos(a2) * 1.9, 25.6, tv + sin(a2) * 1.9, 0.9, 2.4, 0.9, "dark")
		_last(k).basis = k.basis() * Basis(Vector3.UP, -a2)
	_cyl(k, tu, 28.8, tv, 2.85, 2.85, 0.45, "ch_ashlar_lt", 8)
	_cyl(k, tu, 29.25, tv, 2.0, 2.5, 1.0, "copper", 12)
	_cyl(k, tu, 30.25, tv, 1.15, 2.0, 0.9, "copper", 12)
	_cyl(k, tu, 31.15, tv, 0.25, 1.15, 0.6, "copper", 12)
	_cyl(k, tu, 31.75, tv, 0.06, 0.1, 1.6, "dark", 6)
	_cyl(k, tu, 32.6, tv, 0.22, 0.22, 0.3, "dark", 8)
	return Landmarks._batch(k, "Brook Theatre")


## St John the Divine, Railway Street (1821): a plain Greek-revival box of grey ragstone with pale stone
## corner piers and cornice, round-headed upper windows, a pedimented north end with one great arched
## window, and a small square bell turret at the south end.
static func _st_johns() -> Node3D:
	var k := _kit(-520.8, 856.3, -0.521, 0.853, 9.9 - 0.3)
	var H := 12.6
	_box(k, 1.2, 0, 0, 36.6, H, 22.4, "ch_rag", true)
	_box(k, -18.4, 0, 0, 2.6, H, 18.4, "ch_greystone", true)
	_roof(k, 0.6, H, 0, 38.0, 2.7, 23.2, "ch_slate")
	_roof(k, -19.85, H, 0, 0.5, 2.75, 19.4, "ch_greystone")
	# cornice and corner piers
	for s in [-1.0, 1.0]:
		_box(k, 1.2, H - 0.7, s * 11.3, 37.2, 0.7, 0.5, "ch_greystone")
		_box(k, 1.2, 5.3, s * 11.25, 36.8, 0.3, 0.3, "ch_greystone")
		for e in [-17.0, 19.4]:
			_box(k, e, 0, s * 10.6, 1.7, H, 1.7, "ch_greystone")
		# side windows: square below, round-headed above
		for i in 7:
			var u := -12.6 + i * 4.5
			# pale stone surrounds behind the glass
			_pan(k, u, s * 11.21, true, 1.9, 2.1, 2.1, "ch_greystone", 0.08)
			_pan(k, u, s * 11.21, true, 2.0, 6.2, 3.5, "ch_greystone", 0.08)
			_disc(k, u, 9.7, s * 11.21, 1.0, 0.08, "ch_greystone", false, 12)
			_pan(k, u, s * 11.25, true, 1.4, 2.3, 1.7, "dark", 0.1)
			_pan(k, u, s * 11.25, true, 1.5, 6.4, 3.3, "glass", 0.1)
			_disc(k, u, 9.7, s * 11.25, 0.75, 0.1, "glass", false, 12)
	_box(k, 19.55, H - 0.7, 0, 0.5, 0.7, 22.9, "ch_greystone")
	# north (pedimented) end: giant piers and the great arched window
	for v in [-8.4, -3.6, 3.6, 8.4]:
		_box(k, -19.75, 0, v, 0.4, H, 1.5, "ch_greystone")
	_box(k, -19.8, H - 0.8, 0, 0.5, 0.8, 19.0, "ch_greystone")
	_pan(k, -19.74, 0, false, 4.2, 3.4, 4.4, "glass", 0.12)
	_disc(k, -19.74, 7.8, 0, 2.1, 0.12, "glass", true, 20)
	_pan(k, -19.8, 0, false, 0.22, 3.4, 6.4, "ch_greystone", 0.1)
	_pan(k, -19.8, 0, false, 4.2, 7.7, 0.2, "ch_greystone", 0.1)
	_box(k, -20.6, 0, 0, 1.6, 1.0, 9.0, "ch_conc")
	# east porch on Railway Street
	_box(k, -3.6, 0, -12.2, 4.4, 3.4, 1.9, "ch_greystone")
	_box(k, -3.6, 0, -13.2, 1.6, 2.6, 0.1, "dark")
	for su in [-1.9, 1.9]:
		_cyl(k, -3.6 + su, 0, -13.0, 0.22, 0.26, 3.0, "ch_greystone", 10)
	# bell turret at the south end
	_box(k, 16.2, H, 0, 3.8, 5.4, 3.8, "ch_greystone")
	_box(k, 16.2, H + 5.4, 0, 4.5, 0.45, 4.5, "ch_greystone")
	_hip(k, 16.2, H + 5.85, 0, 4.2, 0.7, 4.2, "lead")
	for s in [-1.0, 1.0]:
		_pan(k, 16.2, s * 1.92, true, 1.2, H + 1.5, 2.2, "dark", 0.08)
		_disc(k, 16.2, H + 3.7, s * 1.92, 0.6, 0.08, "dark", false, 12)
		_pan(k, 16.2 + s * 1.92, 0, false, 1.2, H + 1.5, 2.2, "dark", 0.08)
		_disc(k, 16.2 + s * 1.92, H + 3.7, 0, 0.6, 0.08, "dark", true, 12)
	return Landmarks._batch(k, "St Johns Church Chatham")


## One bus-station canopy: a dark-rimmed lens on branching grey columns, timber soffit, planted roof.
static func _canopy(k: Landmarks.Kit, u: float, v: float, rx: float, rz: float, under: float, cols: Array) -> void:
	_oval(k, u, under, v, rx, rz, 1.0, 0.8, 0.85, "#4f5356")
	_oval(k, u, under - 0.04, v, rx, rz, 0.8, 0.8, 0.06, "ch_soffit")
	_oval(k, u, under + 0.85, v, rx, rz, 0.97, 1.0, 0.1, "#3c4043")
	_oval(k, u, under + 0.95, v, rx, rz, 0.8, 0.82, 0.08, "#6f7a45")
	for c in cols:
		var cu: float = u + c[0]
		var cv: float = v + c[1]
		_cyl(k, cu, 0, cv, 0.3, 0.36, under * 0.55, "#c4c8cb", 10)
		for s in [-1.0, 1.0]:
			var L := under * 0.62
			_box(k, cu + s * 0.9, under * 0.5 + 0.1, cv, 0.3, L, 0.36, "#c4c8cb")
			_last(k).basis = k.basis() * Basis(Vector3.BACK, -s * 0.62)


## Chatham Waterfront bus station (2011): two big oval canopies, a small round one, and the long
## low curved shelter on the river side. Nothing here is solid: Globe Lane runs between the canopies.
static func _bus_station() -> Node3D:
	var k := _kit(-400.0, 560.0, 1, 0, 4.6 - 0.1)
	_canopy(k, -0.4, 16.6, 9.6, 13.5, 5.9, [[0.0, -7.0], [0.0, 0.0], [0.0, 7.0]])
	_canopy(k, 17.0, -16.5, 12.3, 11.3, 5.9, [[-5.5, 0.0], [5.5, 0.0]])
	# small round shelter
	_oval(k, -6.8, 3.0, 36.5, 4.6, 5.0, 1.0, 0.85, 0.4, "#4f5356")
	_cyl(k, -6.8, 0, 36.5, 0.22, 0.26, 3.0, "#c4c8cb", 10)
	# long curved shelter: roof slabs on posts with a glazed back screen
	var line := [Vector2(-396, 522.5), Vector2(-406, 532), Vector2(-414.5, 545), Vector2(-421, 558), Vector2(-425.5, 572), Vector2(-428, 588)]
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		_seg(k, a, b, 0.0, k.y0 + 3.2, 0.3, 5.2, "#4f5356")
		_seg(k, a, b, 0.0, k.y0 + 3.16, 0.05, 4.6, "ch_soffit")
		_seg(k, a, b, 2.2, k.y0 + 0.9, 1.6, 0.06, "glass")
		for t in [0.2, 0.8]:
			var q: Vector2 = a.lerp(b, t)
			_cyl(k, q.x - k.c.x, 0, q.y - k.c.y, 0.14, 0.14, 3.2, "#c4c8cb", 8)
	return Landmarks._batch(k, "Chatham Waterfront Bus Station")


## The Command House (1719, the Ordnance storekeeper's house): red brick, a tall hipped centre block with
## white sashes and steps up to a white doorcase, lower wings either side. The front faces the river (-v).
static func _command_house() -> Node3D:
	var k := _kit(-434.9, 308.4, -0.447, -0.894, 4.3 - 0.3)
	var roofc := "ch_tile"
	_box(k, 0, 0, -4.2, 14.0, 9.8, 10.8, BRICK, true)
	# steep tiled roof between brick end gables (pale copings) that carry the chimney stacks
	_roof(k, 0, 9.8, -4.2, 13.6, 4.2, 11.2, roofc)
	for s in [-1.0, 1.0]:
		_roof(k, s * 6.85, 9.8, -4.2, 0.35, 4.35, 10.9, BRICK)
		_roof(k, s * 7.05, 9.95, -4.2, 0.12, 4.4, 11.2, "ch_greystone")
	_box(k, 0, 9.5, -4.2, 14.5, 0.35, 11.3, "#eee9dc")
	_box(k, 11.45, 0, -4.2, 8.9, 6.2, 10.8, BRICK, true)
	_hip(k, 11.45, 6.2, -4.2, 9.3, 2.6, 11.2, roofc, 0.3)
	_box(k, -11.45, 0, 0, 8.9, 5.6, 19.2, BRICK, true)
	_hip(k, -11.45, 5.6, 0, 9.3, 2.8, 19.6, roofc, 0.3)
	for s in [-1.0, 1.0]:
		_box(k, s * 6.2, 9.8, -4.2, 1.1, 5.7, 2.2, BRICK)
		_box(k, s * 6.2, 15.5, -4.2, 1.3, 0.25, 2.4, "ch_greystone")
	var F := -9.6
	for i in 5:
		var u := -5.2 + i * 2.6
		for hh in [3.0, 6.1]:
			if i == 2 and hh < 4.0:
				continue
			_pan(k, u, F - 0.04, true, 1.3, hh, 2.0, "#f2efe6", 0.1)
			_pan(k, u, F - 0.09, true, 1.05, hh + 0.12, 1.76, "glass", 0.06)
		_pan(k, u, F - 0.04, true, 1.2, 0.5, 1.1, "glass", 0.08)
	# doorcase and steps
	_pan(k, 0, F - 0.1, true, 2.2, 1.6, 3.5, "#f2efe6", 0.25)
	_pan(k, 0, F - 0.25, true, 1.1, 1.6, 2.4, "#2a2f2c", 0.06)
	_box(k, 0, 0, F - 1.6, 2.6, 1.6, 3.0, "ch_greystone")
	_pan(k, 0, F - 0.05, true, 9.0, 8.55, 0.5, "#d9c9a0", 0.08)
	for s in [-1.0, 1.0]:
		for j in 2:
			var u2: float = s * (9.6 + j * 3.4)
			var top := 6.2 if s > 0 else 5.6
			_pan(k, u2, F - 0.04, true, 1.5, 1.0, 1.9, "#f2efe6", 0.1)
			_pan(k, u2, F - 0.09, true, 1.25, 1.12, 1.66, "glass", 0.06)
			if top > 6.0:
				_pan(k, u2, F - 0.04, true, 1.5, 3.7, 1.9, "#f2efe6", 0.1)
				_pan(k, u2, F - 0.09, true, 1.25, 3.82, 1.66, "glass", 0.06)
	# hanging pub sign on a post in front
	_cyl(k, 9.0, 0, F - 5.0, 0.08, 0.1, 4.2, "dark", 8)
	_box(k, 9.0, 3.0, F - 5.6, 0.1, 1.1, 0.9, "#1f3a2c")
	_box(k, 9.0, 4.1, F - 5.45, 0.08, 0.08, 1.1, "dark")
	return Landmarks._batch(k, "The Command House")


## Anchorage House: an eleven-storey 1970s slab by Sun Pier, alternating bands of red-brown brick and
## white-framed ribbon windows between pale concrete piers. (The LIDAR height for it is wrong, 8 m.)
static func _anchorage() -> Node3D:
	var k := _kit(-723.7, 659.0, 0.962, -0.271, 4.8 - 0.3)
	var FL := 3.05
	var H := 11 * FL + 0.6
	# collision kept 1.2 m inside the east face: a service road ends right against the mapped outline
	_box(k, -2.25, 0, 0, 11.3, H - 0.2, 24.1, "ch_brick_anch", true)
	_box(k, -1.65, 0, 0, 12.5, H, 24.3, "ch_brick_anch")
	_box(k, 0, 0, 1.2, 19.2, H + 1.2, 7.6, "ch_brick_anch", true)
	_box(k, 0, H + 1.2, 1.2, 19.5, 0.4, 7.9, "ch_conc")
	for s in [-1.0, 1.0]:
		for v in [-2.6, 5.0]:
			_box(k, s * 9.6, 0, v, 0.4, H + 1.2, 0.4, "ch_conc")
	_box(k, -1.4, H, -6.5, 6.0, 2.4, 5.0, "ch_conc_dk")
	for i in 11:
		var hh := 0.3 + i * FL + 1.0
		for s in [-1.0, 1.0]:
			var fu: float = -1.65 + s * 6.31
			_pan(k, fu, -7.55, false, 8.5, hh, 1.55, "#c9d3d8", 0.12)
			_pan(k, fu, 8.7, false, 6.6, hh, 1.55, "#c9d3d8", 0.12)
			_pan(k, -1.65, s * 12.2, true, 11.2, hh, 1.55, "#c9d3d8", 0.12)
			_pan(k, s * 9.62, 1.2, false, 6.6, hh, 1.55, "#c9d3d8", 0.12)
	# concrete piers on the long faces
	for s in [-1.0, 1.0]:
		for v in [-12.0, -7.6, 5.2, 9.0, 12.0]:
			_box(k, -1.65 + s * 6.35, 0, v, 0.3, H, 0.35, "ch_conc")
	_box(k, -1.65, H, 0, 12.8, 0.5, 24.6, "ch_conc")
	return Landmarks._batch(k, "Anchorage House")


## Mountbatten House: adds the red-brown brick lift-and-stair tower at the north-east end of the slab and
## the brick podium storeys (Landmarks already puts the pale floor bands on the slab).
static func _mountbatten() -> Node3D:
	var k := _kit(-369.4, 667.4, 0.516, -0.857, 3.8 - 0.3)
	_box(k, 33.6, 0, 1.0, 7.6, 50.5, 19.8, BRICK)
	_box(k, 33.6, 50.5, 1.0, 5.0, 1.6, 12.0, "ch_brick_old")
	for s in [-1.0, 1.0]:
		var fv := 7.5 if s > 0 else -8.1
		_box(k, -3.2, 0, fv, 66.0, 9.0, 0.3, BRICK)
		_box(k, -3.2, 9.0, fv, 66.2, 0.5, 0.5, "ch_conc")
		for i in 16:
			_box(k, -34.0 + i * 4.1, 2.6, fv + s * 0.12, 1.2, 4.8, 0.12, "glass")
	return Landmarks._batch(k, "Mountbatten House tower")


## The former Theatre Royal's High Street front (1899): terracotta-red with cream dressings, an arcaded
## first-floor loggia over two awninged doorways, a central pediment and two little domed turrets.
static func _theatre_royal() -> Node3D:
	var k := _kit(-564.0, 714.3, 0.258, -0.966, 7.7 - 0.3)
	var F := 12.45
	var red := "ch_terracotta"
	var cream := "ch_cream"
	var vc := -0.85
	_box(k, F + 0.15, 0, vc, 0.3, 11.6, 9.3, red)
	for v in [-5.2, vc, 3.5]:
		_box(k, F + 0.42, 0, v, 0.3, 1.1, 1.1, "#1b1b1d")
		_box(k, F + 0.4, 1.1, v, 0.25, 2.9, 1.0, red)
	for v in [-3.05, 1.35]:
		_box(k, F + 0.34, 0, v, 0.1, 3.0, 2.5, "#3a1f2a")
		_box(k, F + 0.9, 3.0, v, 1.1, 0.9, 2.9, "#5b50b4")
		_last(k).basis = k.basis() * Basis(Vector3.BACK, -0.35)
	_box(k, F + 0.45, 4.1, vc, 0.5, 0.4, 9.7, cream)
	# loggia: four arches, columns and balustrade
	_box(k, F + 0.5, 4.5, vc, 0.25, 0.75, 9.3, cream)
	for i in 4:
		var v2 := -4.3 + i * 2.3
		_box(k, F + 0.33, 5.25, v2, 0.1, 1.9, 1.6, "dark")
		_disc(k, F + 0.33, 7.15, v2, 0.8, 0.1, "dark", true, 14)
	for i in 5:
		_cyl(k, F + 0.45, 5.25, -5.45 + i * 2.3, 0.14, 0.16, 2.0, cream, 8)
		_box(k, F + 0.45, 7.2, -5.45 + i * 2.3, 0.4, 0.25, 0.5, cream)
	_box(k, F + 0.5, 8.1, vc, 0.6, 0.45, 9.8, cream)
	_box(k, F + 0.35, 8.55, vc, 0.2, 1.6, 4.4, cream)
	_box(k, F + 0.5, 10.15, vc, 0.6, 0.35, 9.8, cream)
	_box(k, F + 0.3, 10.5, vc, 0.4, 1.3, 4.2, cream)
	_roof(k, F + 0.3, 11.8, vc, 0.5, 1.1, 4.8, cream)
	for v in [-5.0, 3.3]:
		_cyl(k, F + 0.1, 10.5, v, 0.5, 0.55, 1.5, cream, 8)
		_cyl(k, F + 0.1, 12.0, v, 0.08, 0.6, 0.8, cream, 8)
	return Landmarks._batch(k, "Theatre Royal front")


## Sun Pier: a timber deck on dark piles with pale blue lattice railings, running out from Medway Street
## to a wider pier head. The deck is solid so it can be driven or walked on.
static func _sun_pier() -> Node3D:
	var shore := Vector2(-647, 609)
	var k := _kit(-658.0, 579.0, -0.344, -0.939, 0.0)
	k.y0 = maxf(Terrain.height(shore.x, shore.y), Terrain.water_level + 2.0) - 0.25
	var blue := "#6aa5d8"
	var pile := "ch_pile"
	_box(k, 0, 0, 0, 64.0, 0.35, 4.6, "ch_deck", true)
	_box(k, 37.0, 0, 3.0, 10.0, 0.35, 14.0, "ch_deck", true)
	for s in [-1.0, 1.0]:
		_box(k, -1.0, 1.35, s * 2.2, 62.0, 0.1, 0.1, blue)
		_box(k, -1.0, 0.85, s * 2.2, 62.0, 0.07, 0.07, blue)
		_box(k, -1.0, 0.4, s * 2.2, 62.0, 0.07, 0.07, blue)
		for i in 26:
			_box(k, -31.5 + i * 2.44, 0.35, s * 2.2, 0.1, 1.05, 0.1, blue)
		for i in 11:
			_box(k, -27.0 + i * 6.0, -7.0, s * 1.9, 0.35, 7.0, 0.35, pile)
	for i in 11:
		_box(k, -27.0 + i * 6.0, -0.4, 0, 0.3, 0.4, 4.4, pile)
	# pier head rails and piles
	for e in [[42.0, 3.0, 0.1, 14.0], [37.0, 10.0, 10.0, 0.1], [37.0, -4.0, 10.0, 0.1]]:
		_box(k, e[0], 1.35, e[1], e[2], 0.1, e[3], blue)
		_box(k, e[0], 0.85, e[1], e[2], 0.07, e[3], blue)
	for pu in [33.0, 41.0]:
		for pv in [-3.5, 3.0, 9.5]:
			_box(k, pu, -7.0, pv, 0.4, 7.0, 0.4, pile)
			_box(k, pu, 0.35, pv, 0.1, 1.05, 0.1, blue)
	for lu in [-20.0, 5.0, 30.0]:
		_cyl(k, lu, 0.35, -2.1, 0.05, 0.07, 5.0, "#d9dde0", 6)
		_box(k, lu, 5.3, -1.8, 0.2, 0.12, 0.7, "#d9dde0")
	return Landmarks._batch(k, "Sun Pier")


## Chatham station street building on its deck over the cutting (the generic block is not drawn there):
## single-storey yellow brick with round-headed openings, slate roof, the white valanced canopy with its
## blue name strip on the forecourt (Railway Street) side, and a brick chimney. Nothing here is solid:
## the taxi loop and the service tunnel both run within a metre or two of the outline.
static func _station() -> Node3D:
	var k := _kit(-611.2, 1065.5, -0.511, 0.859, 0.0)
	var D := 21.0             # forecourt level, just under the mapped bridge decks (21.1-21.5)
	var brick := "ch_stock"
	_box(k, 0, D - 0.5, 2.5, 44.0, 0.5, 25.0, "ch_conc")
	_box(k, 0, D, -2.0, 43.6, 4.4, 15.8, brick)
	_box(k, -17.4, D, 7.9, 8.8, 4.4, 4.0, brick)
	_hip(k, 0, D + 4.4, -2.0, 44.4, 3.0, 16.6, "ch_slate", 0.5)
	_hip(k, -17.4, D + 4.4, 7.6, 9.4, 1.8, 5.0, "ch_slate", 0.4)
	_box(k, 2.0, D + 5.0, -2.0, 0.9, 3.6, 0.9, brick)
	_box(k, -12.0, D + 5.0, -2.0, 0.9, 3.4, 0.9, brick)
	# iron cresting round the flat top of the roof
	for s in [-1.0, 1.0]:
		_box(k, 0, D + 7.4, -2.0 + s * 4.1, 22.2, 0.45, 0.05, "#3a3d40")
		_box(k, s * 11.05, D + 7.4, -2.0, 0.05, 0.45, 8.2, "#3a3d40")
	var T := D + 3.2
	var uc := 4.1
	var L := 34.0
	for i in 9:
		var u := -11.2 + i * 3.9
		if i == 2 or i == 6:
			_pan(k, u, 5.95, true, 1.6, D, 2.5, "dark", 0.1)
			k.roof(u, T + 0.75, 7.0, 1.6, 1.0, 3.2, "white")
			_last(k).material_override = _m("#f4f4f0")
			_last(k).basis = k.basis()
		else:
			_pan(k, u, 5.95, true, 1.3, D + 0.9, 1.6, "glass", 0.1)
			_disc(k, u, D + 2.5, 5.95, 0.65, 0.1, "glass", false, 12)
	for s in [-1.0, 1.0]:
		for i in 4:
			_pan(k, s * 21.85, -7.0 + i * 3.4, false, 1.3, D + 0.9, 2.0, "glass", 0.1)
	_box(k, uc, T - 0.2, 6.7, L, 0.2, 1.7, "#e9e9e4")
	_box(k, uc, T - 0.15, 7.55, L, 0.95, 0.12, "#f4f4f0")
	_box(k, uc, T - 0.6, 7.55, L, 0.45, 0.06, "#d5d5cf")
	_box(k, uc, T + 0.12, 7.63, 11.0, 0.5, 0.05, "#2f3f9c")
	for i in 8:
		_box(k, uc - 15.5 + i * 4.43, T - 0.75, 6.75, 0.1, 0.1, 1.5, "#5c6a66")
		_last(k).basis = k.basis() * Basis(Vector3.RIGHT, 0.5)
	return Landmarks._batch(k, "Chatham Station")


## The Central Theatre: the big slate roof over the yellow-brick hall at the west end of the mapped block
## (the generic block is flat-topped; LIDAR gives a 14.9 m ridge).
static func _central_theatre() -> Node3D:
	var k := _kit(-375.0, 832.2, 0.658, -0.753, 4.5 - 0.3)
	_box(k, -26.0, 8.3, 0, 24.6, 1.2, 25.4, "ch_stock")
	_hip(k, -26.0, 9.5, 0, 25.4, 5.6, 26.2, "ch_slate", 0.3)
	# High Street entrance at the far (north-east) end of the mapped passage, 7.8 m wide: white-rendered
	# lower part with the big arched doorway, and the cream turret-like upper stage between two piers
	# with a dark recessed balcony, an arched window and a small pyramid cap. Visual only.
	var fu := 38.6
	var fv := -9.15
	_box(k, fu + 0.15, 0, fv, 0.3, 6.6, 7.8, "ch_render")
	_pan(k, fu + 0.33, fv, false, 3.4, 0, 3.0, "dark", 0.1)
	_disc(k, fu + 0.33, 3.0, fv, 1.7, 0.1, "dark", true, 16)
	_pan(k, fu + 0.36, fv, false, 3.0, 0, 2.5, "glass", 0.08)
	_pan(k, fu + 0.38, fv, false, 4.6, 5.0, 0.7, "#c9c2b0", 0.08)
	_box(k, fu - 1.2, 6.6, fv, 3.0, 5.2, 5.4, "ch_cream")
	for s in [-1.0, 1.0]:
		_box(k, fu - 0.1, 6.6, fv + s * 2.75, 0.8, 6.4, 0.8, "ch_cream")
		_cyl(k, fu - 0.1, 13.0, fv + s * 2.75, 0.1, 0.5, 0.7, "ch_cream", 4)
	_pan(k, fu + 0.32, fv, false, 3.6, 6.9, 1.7, "dark", 0.08)
	_pan(k, fu + 0.34, fv, false, 4.7, 8.7, 0.3, "ch_cream", 0.12)
	_pan(k, fu + 0.32, fv, false, 2.8, 9.2, 0.9, "glass", 0.08)
	_disc(k, fu + 0.32, 10.1, fv, 1.4, 0.08, "glass", true, 14)
	_pan(k, fu + 0.34, fv, false, 5.8, 11.6, 0.3, "ch_cream", 0.2)
	_hip(k, fu - 1.2, 11.8, fv, 3.2, 1.9, 4.6, "ch_slate")
	return Landmarks._batch(k, "Central Theatre roof")


## The Thomas Waghorn's Railway Street front: three brick gables with stone copings standing on the
## wall head (the real ones are shaped Dutch gables; plain triangles here). Visual only, absolute heights.
static func _waghorn_gables() -> Node3D:
	var k := _kit(-468.75, 804.45, -0.533, 0.846, 0.0)
	for u in [-9.5, 0.0, 9.5]:
		_gable(k, u, 14.9, 0.3, 6.0, 3.6, 0.3, "ch_ashlar_lt")
		_gable(k, u, 14.9, 0.15, 5.4, 3.25, 0.5, "ch_brick_red")
		_pan(k, u, -0.12, true, 1.5, 15.3, 1.2, "glass", 0.06)
		_box(k, u, 18.4, 0.2, 0.45, 0.6, 0.45, "ch_ashlar_lt")
	return Landmarks._batch(k, "Thomas Waghorn gables")


## Thin facing panels round a mapped outline between heights y0 and y1 (absolute), with horizontal bands
## [y, h, material] and rows of windows [y, h, pitch, width]. No collision; the generic block stays inside.
static func _reclad(nm: String, pts: Array, y0: float, y1: float, col: String, bands: Array, wins: Array, base := []) -> Node3D:
	var k := _kit(0, 0, 1, 0, 0)
	var ring := PackedVector2Array()
	for i in range(0, pts.size(), 2):
		ring.append(Vector2(pts[i], pts[i + 1]))
	var n := ring.size()
	for i in n:
		var a := ring[i]
		var b := ring[(i + 1) % n]
		var L := a.distance_to(b)
		if L < 1.5:
			continue
		var d := (b - a) / L
		var left := Vector2(d.y, -d.x)
		var sgn := 1.0
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + left * 0.4, ring):
			sgn = -1.0
		if base.is_empty():
			_seg(k, a - d * 0.15, b + d * 0.15, sgn * 0.14, y0, y1 - y0, 0.26, col)
		else:
			# a different ground storey: [top height, material]
			var yb: float = base[0]
			_seg(k, a - d * 0.15, b + d * 0.15, sgn * 0.14, y0, yb - y0, 0.26, base[1])
			_seg(k, a - d * 0.15, b + d * 0.15, sgn * 0.14, yb, y1 - yb, 0.26, col)
		for bd in bands:
			_seg(k, a - d * 0.25, b + d * 0.25, sgn * 0.22, bd[0], bd[1], 0.3, bd[2])
		for w in wins:
			var pitch: float = w[2]
			var cnt := int(L / pitch)
			for j in cnt:
				var c := a + d * (L * (j + 0.5) / cnt)
				_seg(k, c - d * (w[3] * 0.5), c + d * (w[3] * 0.5), sgn * 0.26, w[0], w[1], 0.1, "glass")
	return Landmarks._batch(k, nm)

## St Michael the Archangel RC church (1863): yellow stock brick under one big steep slate roof, brick
## buttresses down the sides, a rose window in the west gable, lower chancel; no tower.
static func _st_michaels() -> Node3D:
	var k := _kit(-605.2, 1162.2, 0.997, 0.075, 21.7 - 0.3)
	var brick := "ch_stock_dk"
	var H := 7.6
	_box(k, -5.45, 0, 0, 27.9, H, 18.8, brick, true)
	_roof(k, -5.45, H, 0, 27.3, 7.4, 19.6, "ch_slate")
	for e in [-19.25, 8.35]:
		_roof(k, e, H, 0, 0.5, 7.5, 19.0, brick)
	_box(k, 13.9, 0, 1.95, 10.9, 6.0, 9.3, brick, true)
	_roof(k, 13.6, 6.0, 1.95, 10.6, 4.6, 9.9, "ch_slate")
	_roof(k, 19.2, 6.0, 1.95, 0.5, 4.65, 9.4, brick)
	for s in [-1.0, 1.0]:
		for i in 6:
			var u := -17.4 + i * 4.8
			_box(k, u, 0, s * 9.9, 0.8, 5.4, 1.1, brick)
			_box(k, u, 5.4, s * 9.75, 0.8, 1.2, 0.6, "ch_stock_dk")
			if i < 5:
				_pan(k, u + 2.4, s * 9.42, true, 0.9, 3.4, 2.2, "glass", 0.08)
				_disc(k, u + 2.4, 5.6, s * 9.42, 0.45, 0.08, "glass", false, 10)
		_box(k, -19.6, 0, s * 8.6, 1.0, 9.0, 1.4, brick)
	# west gable: rose window, stone bands, door and gable cross
	_disc(k, -19.55, 9.2, 0, 2.0, 0.14, "ch_ashlar", true, 20)
	_disc(k, -19.6, 9.2, 0, 1.6, 0.14, "glass", true, 20)
	_pan(k, -19.5, 0, false, 18.0, 6.2, 0.3, "ch_ashlar", 0.12)
	_pan(k, -19.55, 0, false, 2.2, 0, 3.3, "ch_ashlar", 0.2)
	_pan(k, -19.7, 0, false, 1.5, 0, 2.7, "#4a3426", 0.08)
	_box(k, -19.25, H + 7.4, 0, 0.14, 1.5, 0.14, "ch_ashlar")
	_box(k, -19.25, H + 8.3, 0, 0.14, 0.14, 0.8, "ch_ashlar")
	# ridge cresting and two small ridge vents
	_box(k, -5.45, H + 7.3, 0, 27.0, 0.25, 0.08, "#44474c")
	for u in [-10.0, 0.0]:
		_cyl(k, u, H + 7.3, 0, 0.1, 0.3, 0.9, "lead", 6)
	return Landmarks._batch(k, "St Michaels Chatham")


## Luton Arches: the railway over the Chatham Hill / Luton Road junction. Adds the maroon plate parapets
## along both sides of the deck and the green iron girder face of the main span. Visual only, deck level.
static func _luton_arches() -> Node3D:
	var k := _kit(0, 0, 1, 0, 0)
	var a := Vector2(340.5, 1231.5)
	var b := Vector2(287.5, 1269.5)
	var ea := 22.2
	var eb := 19.7
	var n := 8
	for i in n:
		var p := a.lerp(b, float(i) / n)
		var q := a.lerp(b, float(i + 1) / n)
		var e := lerpf(ea, eb, (i + 0.5) / n)
		var mid := i >= 2 and i <= 5
		for off in [-5.1, 5.1]:
			_seg(k, p, q, off, e + 0.05, 1.45, 0.22, "#7a2a2e")
			_seg(k, p, q, off * 1.01, e + 1.5, 0.12, 0.4, "#5c1f22")
			_seg(k, p, q, off, e - 1.25, 1.3, 0.3, "#3f7a55" if mid else "ch_brick_old")
			if mid:
				for t in [0.25, 0.75]:
					var s: Vector2 = p.lerp(q, t)
					var d := (q - p).normalized()
					_seg(k, s - d * 0.12, s + d * 0.12, off * 1.04, e - 1.25, 1.3, 0.14, "#2f5f42")
	return Landmarks._batch(k, "Luton Arches")
