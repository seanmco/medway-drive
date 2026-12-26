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
	Vector2(-570.7, 984.3),    # The Alexandra (Blender model)
	Vector2(-634.3, 893.5),    # Wickes, New Cut
	Vector2(-524.8, 886.8),    # Old fire station (Tap 'n' Tin), Blender model
	Vector2(-572.5, 724.9),    # Theatre Royal (Blender model)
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
	"ch_alex_render": ["Plaster001", 0.5, "#f0d49a"],     # The Alexandra: cream painted render
	"ch_alex_trim": ["Plaster001", 0.6, "#f1e7cc"],
	"ch_lawn": ["grass_bank_gemini", 0.35, "#5a7d3a"],   # mown grass (Gemini texture)
	"ch_bridge_brick": ["brick_bridge_gemini", 0.45, "#7a4a38"],
	"ch_stock_g": ["stock_brick_gemini", 0.8, "#b8a273"],  # yellow stock brick (Gemini texture)
	"ch_shed_blue": ["CorrugatedSteel005", 0.5, "#2c4f8c"],
	"ch_sheet_lt": ["CorrugatedSteel005", 0.5, "#c9ccce"],   # pale grey profiled cladding
	"ch_clad_lt": ["cladding_gemini", 0.35, "#c9ccce"],      # the same with its ribs showing (Kessling's front)
	"ch_timber": ["weatherboard_gemini", 0.5, "#5c4a3a"],    # dark stained timber boarding
	"ch_pebble": ["Plaster001", 0.4, "#ddd6c4"],             # roughcast / pebbledash render
	# Old High Street dip, Star Hill to Chatham (Blender models hs_*.glb, placed by lm_rochester.gd)
	"hs_brick_dark": ["brick_bridge_gemini", 0.45, "#4e3b33"],   # soot-dark retaining wall and abutments
	"hs_stock": ["stock_brick_gemini", 0.8, "#bfa676"],          # yellow stock brick warehouses
	"hs_board": ["weatherboard_gemini", 0.6, "#e9e8e2"],         # white painted weatherboarding (the pub)
	"hs_slate": ["slate_gemini", 0.45, "#4f545c"],
	"hs_render": ["Plaster001", 0.5, "#ebe7dc"],                 # pale render of the modern flats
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
	var mi := Landmarks.box_part(Vector3(L, h, thick))
	mi.material_override = _m(m)
	mi.transform = Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(-d.y, 0, d.x)), Vector3(mid.x, y + h * 0.5, mid.y))
	k.root.add_child(mi)


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	var out: Array = []
	match key:
		"-1_0":
			out.append(func(): return _blender("chatham_town_hall.glb", "Brook Theatre", -287.2, 4.9, 535.4,
					[-281.7, 513.1, -289.8, 517.9, -303.5, 535.7, -303.8, 539.4, -292.8, 557.5, -276.7, 548.0, -264.9, 540.9],
					17.85))
			out.append(func(): return _blender("st_john_divine.glb", "St Johns Church Chatham", -520.8, 9.6, 856.3,
					[-521.6, 878.3, -511.1, 861.2, -509.6, 862.1, -507.2, 858.2, -508.7, 857.2, -502.9, 847.8, -504.7, 846.7, -503.1, 844.0, -518.4, 834.7, -520.0, 837.3, -521.8, 836.2, -540.5, 866.8],
					24.9))
			out.append(func(): return _bus_station())
			out.append(func(): return _blender("command_house.glb", "The Command House", -434.9, 4.0, 308.4,
					[-440.8, 293.7, -430.9, 313.7, -428.0, 311.9, -420.6, 315.9, -419.5, 317.6, -436.4, 326.9, -450.6, 298.5],
					15.7))
			out.append(func(): return _anchorage())
			out.append(func(): return _mountbatten())
			out.append(func(): return _blender("theatre_royal_chatham.glb", "Theatre Royal", -564.0, 7.4, 714.3,
					[-572.5, 724.9, -566.1, 701.1, -557.1, 703.5, -559.3, 714.0, -561.2, 720.1, -560.0, 720.4, -561.9, 727.7],
					22.0))
			out.append(func(): return _sun_pier())
			out.append(func(): return _central_theatre())
			out.append(func(): return _reclad("Pentagon Centre brickwork", [-396.7, 696.9, -381.3, 672.0, -376.2, 663.7, -375.2, 656.2, -360.4, 636.8, -338.4, 636.0, -319.8, 626.6, -281.3, 613.6, -257.9, 654.1, -237.8, 689.0, -232.8, 697.8, -226.0, 708.8, -210.5, 740.2, -216.0, 742.6, -209.8, 752.9, -193.7, 779.1, -178.4, 796.6, -147.9, 831.4, -158.7, 841.2, -171.6, 852.9, -190.7, 831.7, -205.9, 814.9, -215.9, 804.2, -233.8, 819.4, -239.8, 813.3, -263.7, 823.3, -257.7, 829.1, -277.2, 848.2, -295.5, 829.6, -296.4, 822.8, -293.1, 805.3, -303.9, 799.0, -313.2, 793.4, -320.0, 790.8, -325.4, 787.6, -322.2, 781.4, -328.8, 777.2, -323.2, 767.2, -320.6, 761.6, -322.2, 755.2, -335.0, 751.1, -347.6, 743.7, -366.9, 726.4, -378.9, 714.1, -384.7, 708.2, -395.3, 698.3], 7.9, 17.2, "ch_brick_red", [[7.4, 0.6, "ch_conc"], [12.3, 0.4, "ch_conc"], [16.9, 0.55, "ch_conc"]], []))
			out.append(func(): return _reclad("Gun Wharf brickwork", [-407.5, 46.7, -392.3, 51.0, -394.3, 58.1, -359.0, 68.1, -373.2, 117.8, -386.5, 114.1, -388.8, 122.4, -374.0, 126.6, -375.8, 132.7, -390.6, 128.5, -396.3, 148.5, -389.6, 150.4, -391.7, 158.0, -398.1, 156.2, -400.4, 164.5, -431.4, 155.7, -434.9, 154.7, -436.7, 161.1, -458.2, 155.0, -446.1, 112.9, -439.9, 114.6, -435.0, 97.5, -427.9, 72.6, -422.0, 74.3, -418.0, 60.4, -411.9, 62.1], 8.9, 14.0, "ch_brick_brown", [[13.9, 2.8, "lead"], [10.6, 1.2, "glass"]], []))
			out.append(func(): return _reclad("Chatham Library render", [-420.5, 394.2, -433.6, 398.5, -419.7, 439.7, -406.6, 435.3, -412.7, 417.2], 4.0, 12.3, "ch_render", [[4.0, 0.7, "ch_conc_dk"]], [[5.5, 1.7, 3.2, 1.2], [8.9, 1.6, 3.2, 1.2]]))
			# The Thomas Waghorn (the former post office, Railway Street): pale stone ground storey, red brick above
			out.append(func(): return _reclad("Thomas Waghorn facing", [-460.9, 792.0, -463.1, 790.1, -468.6, 786.3, -470.1, 788.4, -475.1, 785.1, -474.5, 784.2, -474.9, 782.9, -481.3, 778.3, -499.0, 804.0, -495.5, 806.3, -479.4, 816.6, -476.6, 816.9, -475.3, 814.9, -469.3, 805.2, -468.1, 803.4], 5.2, 14.9, "ch_brick_red", [[10.5, 0.3, "ch_ashlar_lt"], [14.5, 0.45, "ch_ashlar_lt"]], [[7.4, 2.2, 3.6, 2.2], [11.3, 2.2, 3.6, 2.3]], [10.6, "ch_ashlar_lt"]))
			out.append(func(): return _waghorn_gables())
			out.append(func(): return _waghorn_statue())
			out.append(func(): return _alexandra())
			out.append(func(): return _waghorn_island())
			out.append(func(): return _wickes())
			out.append(func(): return _old_fire_station())
			# Old Brook Pumping Station (museum): pale yellow brick with stone plinth, band and cornice
			out.append(func(): return _reclad("Old Brook Pumping Station brickwork", [-178.3, 868.8, -173.6, 865.2, -174.9, 863.5, -171.7, 861.1, -173.3, 859.1, -165.9, 853.4, -164.5, 855.3, -162.0, 853.3, -153.7, 864.1, -158.0, 867.3, -159.2, 865.7, -162.1, 868.0, -160.9, 869.6, -165.0, 872.7, -166.6, 870.7, -167.8, 871.6, -169.2, 869.8, -172.2, 872.1, -173.5, 870.4, -175.7, 872.1], 3.2, 9.1, "ch_stock_lt", [[3.2, 0.9, "ch_greystone"], [6.4, 0.35, "ch_cream"], [8.7, 0.45, "ch_cream"]], []))
			out.append(func(): return _fascia("B&M Bargains Chatham", [-575.0, 592.5, -559.9, 635.7, -595.1, 647.9, -610.3, 604.7], 4.5 + 7.7, 1.5, "#f47b20", "#1f4fa3"))
			out.append(func(): return _fascia("Halfords Chatham", [-128.4, 854.7, -148.2, 868.1, -123.5, 904.0, -115.5, 898.6, -103.7, 890.6], 4.1 + 7.85, 1.3, "#ee7d11", "#1c1c1c"))
			out.append(func(): return _fascia("Iceland Chatham", [-97.0, 1000.5, -84.8, 979.6, -74.7, 962.3, -91.3, 952.7, -97.7, 956.2, -116.9, 989.0], 4.0 + 8.5, 1.2, "#d6202a", "#f2f2f2"))
			out.append(func(): return _fascia("McDonalds Chatham", [-207.9, 864.8, -220.7, 877.2, -234.1, 890.2, -229.3, 895.0, -217.8, 883.9, -203.2, 869.7], 4.0 + 7.4, 0.9, "#2f4f3a", "#f4c21f"))
			out.append(func(): return _fascia("TK Maxx Chatham", [-406.8, 767.6, -416.4, 780.3, -426.0, 793.0, -421.7, 796.3, -431.8, 809.7, -421.2, 817.6, -424.6, 822.0, -415.4, 828.8, -408.4, 819.6, -394.7, 801.5, -381.4, 784.0], 4.6 + 8.5, 1.1, "#c8102e", ""))
		"-1_1":
			out.append(func(): return _chatham_station())
			# walls of the model go 1.6 m below Y0 (the ground falls to 21.7 on the north side), so the collision does too
			out.append(func(): return _blender("st_michael_chatham.glb", "St Michaels Chatham", -605.2, 22.7, 1162.2,
					[-623.8, 1151.4, -624.4, 1159.0, -625.7, 1158.9, -625.9, 1162.4, -624.6, 1162.5, -625.2, 1170.1, -597.2, 1172.2, -597.0, 1169.4, -586.5, 1170.2, -585.7, 1161.0, -596.7, 1160.1, -596.2, 1153.5],
					37.7, 21.1))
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


## Sun Pier: a timber deck on dark piles with pale blue lattice railings, running out from Medway Street
## to a wider pier head. The deck is solid so it can be driven or walked on.
static func _sun_pier() -> Node3D:
	var shore := Vector2(-647, 609)
	var k := _kit(-658.0, 579.0, -0.344, -0.939, 0.0)
	k.y0 = maxf(Terrain.ground(shore.x, shore.y), Terrain.water_level + 2.0) - 0.25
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


## Thomas Waghorn's statue (1888) on the north-west side of New Road, where it meets Railway Street and
## Gibraltar Hill: a bronze figure in a coat, holding a map and pointing north, on a square battered limestone
## plinth (Historic England list entry 1268213, grid reference TQ 75618 67714). A story meeting point.
static func _waghorn_statue() -> Node3D:
	# the middle of the mapped paved circle (the listing's grid reference falls 2.8 m west of it)
	var x := STATUE_C.x
	var z := STATUE_C.y
	var k := _kit(x, z, 0.0, -1.0, Terrain.ground(x, z) + 0.12)   # u points north, v east (the way he faces)
	var br := "#4b4838"
	var dk := "#3a3a2e"
	# plinth: step, base, a die that narrows as it rises, cornice and cap
	_box(k, 0, 0.0, 0, 3.4, 0.35, 3.4, "ch_greystone", true)
	_box(k, 0, 0.35, 0, 2.7, 0.4, 2.7, "ch_ashlar_lt", true)
	_box(k, 0, 0.75, 0, 2.15, 1.0, 2.15, "ch_ashlar_lt", true)
	_box(k, 0, 1.75, 0, 1.95, 1.0, 1.95, "ch_ashlar_lt", true)
	_box(k, 0, 2.75, 0, 2.35, 0.3, 2.35, "ch_ashlar_lt", true)
	_box(k, 0, 3.05, 0, 1.7, 0.4, 1.7, "ch_ashlar_lt", true)
	# the inscribed bronze panel on each face
	for sgn in [-1.0, 1.0]:
		_box(k, 0, 1.45, sgn * 1.0, 1.2, 0.7, 0.06, dk)
		_box(k, sgn * 1.0, 1.45, 0, 0.06, 0.7, 1.2, dk)
	# the figure, a little over life size
	_box(k, 0, 3.45, 0, 1.1, 0.15, 1.1, br)
	_cyl(k, 0.15, 3.6, 0.0, 0.12, 0.14, 0.85, br, 8)
	_cyl(k, -0.15, 3.6, 0.0, 0.12, 0.14, 0.85, br, 8)
	_cyl(k, 0, 4.1, 0, 0.3, 0.44, 1.1, br, 10)          # frock coat skirt
	_cyl(k, 0, 5.2, 0, 0.3, 0.31, 0.55, br, 10)         # chest and shoulders
	_cyl(k, 0, 5.75, 0, 0.07, 0.08, 0.1, br, 8)         # neck
	_cyl(k, 0, 5.85, 0, 0.13, 0.15, 0.27, br, 10)       # head
	# right arm raised, pointing north along the overland route
	_box(k, 0.6, 5.55, 0.08, 0.85, 0.13, 0.13, br)
	_box(k, 0.36, 5.38, 0.06, 0.14, 0.3, 0.14, br)
	# left arm down, holding the rolled map against the coat
	_box(k, -0.36, 4.95, 0.12, 0.14, 0.55, 0.14, br)
	_box(k, -0.3, 4.75, 0.3, 0.12, 0.12, 0.55, dk)
	return Landmarks._batch(k, "Thomas Waghorn statue")

## Game material for each surface of a Blender model, by the material name it was exported with.
const BLENDER_MATS := {
	"alex_render": "ch_alex_render", "alex_band": "#141616", "alex_trim": "ch_alex_trim", "alex_glass": "glass",
	"alex_frame": "#e9e9e4", "alex_fascia": "#0d0d0d", "alex_gold": "#c49a3a", "alex_slate": "ch_slate",
	"alex_pot": "ch_terracotta",
	# per-house tint parts until the tint shader takes them (doors, garden walls, bins)
	"tint_door": "#24508f", "tint_wall": "ch_stock_g", "tint_bin": "#2a2d30",
	"#1b2228": "glass", "#1e2a33": "glass",
}


## A Blender model (assets/models/*.glb) placed at (x, y, z), its materials swapped for the game's own
## world-projected textures, with wall collision round the mapped footprint from y up to `top`.
static func _blender(file: String, nm: String, x: float, y: float, z: float, foot: Array, top: float, y_lo := NAN) -> Node3D:
	var root := Node3D.new()
	root.name = nm
	var path := "res://assets/models/%s" % file
	var known := ResourceLoader.has_cached(path)
	var ps: PackedScene = load(path)
	if ps == null:
		return root
	var cost := 0.0
	var inst := ps.instantiate()
	inst.position = Vector3(x, y, z)
	root.add_child(inst)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		for s in m3.mesh.get_surface_count():
			if not known:
				cost += Landmarks.PACE_SURFACE_US + Landmarks.PACE_VERTEX_US * (m3.mesh as ArrayMesh).surface_get_array_len(s)
			var src := m3.mesh.surface_get_material(s)
			# Blender material names are game material keys ("ch_*" textures, "#rrggbb" colours, Landmarks
			# names such as "glass"); a few legacy names are mapped through BLENDER_MATS.
			var nm0: String = src.resource_name if src else ""
			var key: String = BLENDER_MATS.get(nm0, nm0)
			if key != "":
				m3.set_surface_override_material(s, _m(key))
		m3.visibility_range_end = 1800
		m3.visibility_range_end_margin = 70
	Landmarks.pace(cost)
	var faces := PackedVector3Array()
	var n := foot.size() / 2
	var yb := y if is_nan(y_lo) else y_lo
	for i in n:
		var a := Vector2(foot[i * 2], foot[i * 2 + 1])
		var b := Vector2(foot[(i + 1) % n * 2], foot[(i + 1) % n * 2 + 1])
		var a0 := Vector3(a.x, yb, a.y)
		var b0 := Vector3(b.x, yb, b.y)
		var a1 := Vector3(a.x, top, a.y)
		var b1 := Vector3(b.x, top, b.y)
		faces.append_array([a0, b0, b1, a0, b1, a1])
	if faces.is_empty():
		return root       # before the body is made: one that is never added to the tree is never freed
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	body.add_child(cs)
	root.add_child(body)
	return root


## One mesh laid over the ground on a mapped outline: triangulated, split into pieces no longer than
## `step` metres, each point `lift` above the LIDAR ground (so it follows the slope without poking through).
static func _drape(k: Landmarks.Kit, pts: Array, lift: float, m: String, step := 1.5) -> void:
	var ring := PackedVector2Array()
	for i in range(0, pts.size(), 2):
		ring.append(Vector2(pts[i], pts[i + 1]))
	var idx := Geometry2D.triangulate_polygon(ring)
	if idx.is_empty():
		return
	var vs := PackedVector3Array()
	var work: Array = []
	for t in range(0, idx.size(), 3):
		work.append([ring[idx[t]], ring[idx[t + 1]], ring[idx[t + 2]]])
	while not work.is_empty():
		var tri: Array = work.pop_back()
		var a: Vector2 = tri[0]
		var b: Vector2 = tri[1]
		var c: Vector2 = tri[2]
		var lab := a.distance_to(b)
		var lbc := b.distance_to(c)
		var lca := c.distance_to(a)
		var big := maxf(lab, maxf(lbc, lca))
		if big > step:
			if big == lab:
				var mm := (a + b) * 0.5
				work.append([a, mm, c]); work.append([mm, b, c])
			elif big == lbc:
				var mm := (b + c) * 0.5
				work.append([a, b, mm]); work.append([a, mm, c])
			else:
				var mm := (c + a) * 0.5
				work.append([a, b, mm]); work.append([mm, b, c])
			continue
		var pa := Vector3(a.x, Terrain.ground(a.x, a.y) + lift, a.y)
		var pb := Vector3(b.x, Terrain.ground(b.x, b.y) + lift, b.y)
		var pc := Vector3(c.x, Terrain.ground(c.x, c.y) + lift, c.y)
		# Godot draws clockwise faces seen from the front: face up
		if (pb - pa).cross(pc - pa).y > 0.0:
			vs.append_array([pa, pc, pb])
		else:
			vs.append_array([pa, pb, pc])
	var ns := PackedVector3Array()
	ns.resize(vs.size())
	ns.fill(Vector3.UP)
	var mi := Landmarks.raw_part(vs, ns)
	mi.material_override = _m(m)
	k.root.add_child(mi)


## Waghorn's island (Railway Street / New Road / Gibraltar Hill): the mapped lawn on its mound, the paved
## circle the statue stands in, the two flower beds with low shrubs, and a brick retaining wall with a stone
## coping wherever the lawn stands above the road beside it (the north and west sides). Replaces the
## jagged painted ground there.
const ISLAND := [-541.5, 959.5, -542.2, 959.3, -543.9, 958.7, -544.6, 958.4, -546.7, 957.5, -548.2, 956.9, -546.9, 954.4, -544.4, 949.4, -542.3, 945.3, -541.5, 943.9, -540.7, 942.7, -540.3, 942.0, -535.3, 945.2, -535.1, 945.4, -534.9, 945.7, -534.7, 946.0, -533.6, 948.7, -531.1, 957.2, -530.4, 959.6, -529.6, 961.5, -528.9, 963.3, -528.8, 963.6, -528.7, 964.0, -528.4, 964.6, -528.1, 966.0, -528.6, 966.3, -532.0, 969.8, -535.4, 973.5, -539.7, 978.0, -542.2, 980.3, -545.0, 983.0, -546.2, 984.1, -546.6, 984.4, -546.9, 984.6, -547.6, 984.8, -548.3, 984.7, -548.6, 984.6, -549.0, 984.3, -549.2, 984.2, -549.6, 983.8, -549.8, 983.6, -549.9, 983.3, -550.2, 982.5, -550.5, 981.2, -550.9, 979.0, -551.6, 974.6, -551.7, 972.7, -551.7, 972.4, -551.1, 969.0, -550.0, 962.7, -549.7, 961.5, -549.5, 960.6, -541.6, 961.1]
const STATUE_C := Vector2(-537.5, 960.6)   # middle of the mapped paved circle
const STATUE_R := 4.1

static var _shrub: SphereMesh = null      # the island's shrubs, one mesh for all

static func _waghorn_island() -> Node3D:
	var k := _kit(0, 0, 1, 0, 0)
	_drape(k, ISLAND, 0.07, "ch_lawn")
	_drape(k, [-544.1, 975.6, -543.8, 976.9, -545.0, 977.3, -546.7, 976.3, -547.4, 975.3, -547.6, 973.4, -547.2, 972.0, -546.4, 971.1, -545.2, 970.5, -545.2, 969.7, -546.2, 966.9, -545.7, 965.8, -543.8, 965.4, -541.8, 968.7, -540.8, 969.0, -537.9, 968.9, -537.8, 969.8, -538.3, 971.3, -539.6, 972.5, -541.1, 972.4, -542.9, 973.9], 0.1, "#3b2f24")
	_drape(k, [-538.2, 952.4, -538.0, 950.2, -538.5, 949.3, -539.9, 948.5, -540.8, 948.8, -542.2, 950.8, -542.3, 952.3, -541.5, 954.2, -540.3, 955.7, -538.8, 955.8, -538.1, 954.3], 0.1, "#3b2f24")
	# low shrubs in the beds
	for c in [Vector2(-544.5, 968.5), Vector2(-542.5, 970.8), Vector2(-545.6, 974.2), Vector2(-540.2, 970.4), Vector2(-540.2, 951.2), Vector2(-539.6, 953.9)]:
		var g := Terrain.ground(c.x, c.y)
		if _shrub == null:
			_shrub = SphereMesh.new()
			_shrub.radius = 0.75
			_shrub.height = 0.9
			_shrub.radial_segments = 8
			_shrub.rings = 4
		var mi := Landmarks.mesh_part(_shrub)
		mi.material_override = _m("#3e6430")
		mi.position = Vector3(c.x, g + 0.35, c.y)
		k.root.add_child(mi)
	# the paved circle: a level stone platform round the plinth, with a kerb
	var top := Terrain.ground(STATUE_C.x, STATUE_C.y) + 0.12
	var low := INF
	for i in 12:
		var q := STATUE_C + Vector2.from_angle(TAU * i / 12.0) * STATUE_R
		low = minf(low, Terrain.ground(q.x, q.y))
	var pk := _kit(STATUE_C.x, STATUE_C.y, 1, 0, 0)
	_cyl(pk, 0, low - 0.3, 0, STATUE_R, STATUE_R, top - low + 0.3, "ch_greystone", 24)
	_cyl(pk, 0, top, 0, STATUE_R - 0.25, STATUE_R - 0.25, 0.03, "ch_paving", 24)
	for ch in pk.root.get_children():
		pk.root.remove_child(ch)
		k.root.add_child(ch)
	pk.root.free()
	# retaining wall where the lawn edge stands above the road outside it
	var n := ISLAND.size() / 2
	for i in n:
		var a := Vector2(ISLAND[i * 2], ISLAND[i * 2 + 1])
		var b := Vector2(ISLAND[(i + 1) % n * 2], ISLAND[(i + 1) % n * 2 + 1])
		var L := a.distance_to(b)
		if L < 0.3 or (a.distance_to(STATUE_C) < STATUE_R + 0.6 and b.distance_to(STATUE_C) < STATUE_R + 0.6):
			continue
		var d := (b - a) / L
		var out := Vector2(-d.y, d.x)
		var mid := (a + b) * 0.5
		if Geometry2D.is_point_in_polygon(mid + out * 0.5, _ring(ISLAND)):
			out = -out
		var gin := Terrain.ground(mid.x - out.x * 0.6, mid.y - out.y * 0.6)
		var gout := Terrain.ground(mid.x + out.x * 1.5, mid.y + out.y * 1.5)
		if gin - gout < 0.35:
			continue
		var y0 := gout - 0.4
		var y1 := gin + 0.35
		_seg(k, a - d * 0.05, b + d * 0.05, 0.15 * (1.0 if out.dot(Vector2(d.y, -d.x)) > 0 else -1.0), y0, y1 - y0, 0.3, "ch_bridge_brick")
		_seg(k, a - d * 0.08, b + d * 0.08, 0.15 * (1.0 if out.dot(Vector2(d.y, -d.x)) > 0 else -1.0), y1, 0.1, 0.42, "ch_greystone")
	return Landmarks._batch(k, "Waghorn island")


## A flat level polygon (roofs, platforms), facing up.
static func _flat(k: Landmarks.Kit, pts: Array, y: float, m: String) -> void:
	var ring := _ring(pts)
	var idx := Geometry2D.triangulate_polygon(ring)
	var vs := PackedVector3Array()
	for t in range(0, idx.size(), 3):
		var pa := Vector3(ring[idx[t]].x, y, ring[idx[t]].y)
		var pb := Vector3(ring[idx[t + 1]].x, y, ring[idx[t + 1]].y)
		var pc := Vector3(ring[idx[t + 2]].x, y, ring[idx[t + 2]].y)
		if (pb - pa).cross(pc - pa).y > 0.0:
			vs.append_array([pa, pc, pb])
		else:
			vs.append_array([pa, pb, pc])
	var ns := PackedVector3Array()
	ns.resize(vs.size())
	ns.fill(Vector3.UP)
	var mi := Landmarks.raw_part(vs, ns)
	mi.material_override = _m(m)
	k.root.add_child(mi)


## Solid walls round a footprint from y0 to y1 (one-sided collision faces, seen from both sides).
static func _solid_ring(k: Landmarks.Kit, pts: Array, y0: float, y1: float) -> void:
	var r := _ring(pts)
	for i in r.size():
		var a := r[i]
		var b := r[(i + 1) % r.size()]
		k.shapes.append_array([Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y),
			Vector3(a.x, y0, a.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)])


## A shop sign on the face a-b: a coloured board with a border and white lettering, `w` wide, standing `proud`
## metres out from the wall line (clear of cladding laid outside the line).
static func _sign(k: Landmarks.Kit, a: Vector2, b: Vector2, y: float, w: float, h: float, board: String, text: String, ring: PackedVector2Array, proud := 0.08) -> void:
	var d := (b - a).normalized()
	var n := Vector2(d.y, -d.x)
	var mid := (a + b) * 0.5
	if Geometry2D.is_point_in_polygon(mid + n * 0.5, ring):
		n = -n
	d = Vector2(n.y, -n.x)     # right-handed board basis, so the lettering is not mirrored
	_seg(k, mid - d * (w * 0.5 + 0.12) + n * (proud - 0.06), mid + d * (w * 0.5 + 0.12) + n * (proud - 0.06), 0.0, y - 0.12, h + 0.24, 0.1, "#f2f2f2")
	var c := mid + n * proud
	var mi := Landmarks.box_part(Vector3(w, h, 0.12))
	mi.material_override = _m(board)
	mi.transform = Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(n.x, 0, n.y)), Vector3(c.x, y + h * 0.5, c.y))
	k.root.add_child(mi)
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 160
	lb.pixel_size = h * 0.0042
	lb.outline_size = 0
	lb.modulate = Color(1, 1, 1)
	lb.double_sided = false
	lb.transform = Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(n.x, 0, n.y)), Vector3(c.x + n.x * 0.08, y + h * 0.5, c.y + n.y * 0.08))
	lb.visibility_range_end = 400.0
	k.root.add_child(lb)


## Wickes, New Cut: a big portal-frame shed, pale grey profiled cladding on a red brick base, a shallow grey
## roof behind a deep brand-blue fascia band, a glazed entrance with a canopy on the south-east front (where the
## car-park aisles end), and blue sign panels with the plain word WICKES in white (no logo) over the entrance, on the
## New Cut (north-east) front and on the south-west end. It was drawn as a three-storey block of flats.
const WICKES := [-634.3, 893.5, -668.3, 936.0, -665.1, 938.6, -638.1, 958.5, -623.9, 939.8, -618.7, 943.6, -604.5, 923.8, -608.6, 920.2, -604.4, 914.9]
const WICKES_BLUE := "#0d4f9c"

static func _wickes() -> Node3D:
	var k := _kit(0, 0, 1, 0, 0)
	var ring := _ring(WICKES)
	var g := INF
	for q in ring:
		g = minf(g, Terrain.height(q.x, q.y))
	var y0 := g - 0.4
	var eave := g + 8.2
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var d := (b - a).normalized()
		var off := 0.15
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + Vector2(d.y, -d.x) * 0.4, ring):
			off = -0.15
		_seg(k, a - d * 0.15, b + d * 0.15, off, y0, g + 1.6 - y0, 0.3, "ch_bridge_brick")
		_seg(k, a - d * 0.15, b + d * 0.15, off, g + 1.6, eave - g - 1.6, 0.3, "ch_sheet_lt")
		# the fascia band round the top, with a pale capping
		_seg(k, a - d * 0.25, b + d * 0.25, off * 1.6, eave - 1.3, 1.3, 0.2, WICKES_BLUE)
		_seg(k, a - d * 0.3, b + d * 0.3, off * 1.6, eave, 0.18, 0.34, "#d9dbdd")
		# vertical cladding joints every 6 m (the portal frame bays)
		var L := a.distance_to(b)
		for j in range(1, int(L / 6.0)):
			var p := a + d * (L * j / int(L / 6.0))
			_seg(k, p - d * 0.08, p + d * 0.08, off * 2.1, g + 1.6, eave - g - 2.9, 0.06, "#a9adb0")
	_flat(k, WICKES, eave - 0.6, "#6b6e72")
	_solid_ring(k, WICKES, y0, eave)
	# car-park front (ring[5]-ring[6], facing south-east): glazed entrance, canopy on posts, big sign
	var ea := ring[5]
	var eb := ring[6]
	var ed := (eb - ea).normalized()
	var em := ea.lerp(eb, 0.5)
	var ge := Terrain.ground(em.x, em.y)
	var eo := Vector2(-ed.y, ed.x)
	if Geometry2D.is_point_in_polygon(em + eo * 0.5, ring):
		eo = -eo
	_seg(k, em - ed * 6.0 + eo * 0.32, em + ed * 6.0 + eo * 0.32, 0.0, ge - 0.1, 3.5, 0.1, "glass")
	for t in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		var p: Vector2 = em + ed * t + eo * 0.38
		_seg(k, p - ed * 0.07, p + ed * 0.07, 0.0, ge - 0.1, 3.5, 0.1, "#3a3d40")
	_seg(k, em - ed * 7.5 + eo * 2.0, em + ed * 7.5 + eo * 2.0, 0.0, ge + 3.6, 0.35, 3.6, WICKES_BLUE)
	for t in [-7.0, 7.0]:
		var p: Vector2 = em + ed * t + eo * 3.5
		_seg(k, p - ed * 0.1, p + ed * 0.1, 0.0, ge - 0.3, 3.9, 0.2, "#c9ccce")
	_sign(k, em - ed * 1.0, em + ed * 1.0, eave - 3.4, 12.0, 2.0, WICKES_BLUE, "WICKES", ring, 0.5)
	# New Cut front and the south-west end
	_sign(k, ring[8], ring[0], eave - 3.4, 14.0, 2.0, WICKES_BLUE, "WICKES", ring, 0.5)
	_sign(k, ring[2], ring[3], eave - 3.4, 11.0, 1.8, WICKES_BLUE, "WICKES", ring, 0.5)
	return Landmarks._batch(k, "Wickes Chatham")


static func _ring(pts: Array) -> PackedVector2Array:
	var r := PackedVector2Array()
	for i in range(0, pts.size(), 2):
		r.append(Vector2(pts[i], pts[i + 1]))
	return r


## The Alexandra (Railway Street / Maidstone Road), across New Road from the Waghorn statue: four storeys of
## cream painted render with black string courses, a black fascia lettered THE ALEXANDRA, moulded window
## surrounds, a balustraded parapet and a rendered gable over the corner front. Modelled in Blender
## (tools/blender/alexandra.py) on the mapped footprint. Floor at 18.3, the ground at the north corner; the
## street climbs 2.3 m to the south, so the walls run down to 16.5 and the ground-floor windows follow the slope.
const ALEX_FOOT := [-570.7, 984.3, -568.2, 983.5, -562.5, 987.1, -562.7, 1008.7, -565.5, 1007.0, -579.4, 998.6]
const ALEX_Y := 18.3

static func _alexandra() -> Node3D:
	var n := _blender("alexandra.glb", "The Alexandra", -568.0, ALEX_Y, 995.0, ALEX_FOOT, ALEX_Y + 15.6, ALEX_Y - 1.8)
	# fascia lettering (gold on black, the fascia is 3.55-4.4 m up and 0.12 m proud) on the corner front and
	# the two street fronts; 0.22 m out, clear of the black pilasters (flush with the fascia since 2.0.0) and
	# the fascia's capping, so nothing stands in front of a letter seen from along the street
	var ring := _ring(ALEX_FOOT)
	for e in [[1, 2, 0.0105], [2, 3, 0.012], [5, 0, 0.012]]:
		var a: Vector2 = ring[e[0]]
		var b: Vector2 = ring[e[1]]
		var mid := (a + b) * 0.5
		var d := (b - a).normalized()
		var out := Vector2(d.y, -d.x)
		if Geometry2D.is_point_in_polygon(mid + out * 0.5, ring):
			out = -out
		d = Vector2(out.y, -out.x)     # keeps the label's basis right-handed, so the text reads left to right
		var l := Label3D.new()
		l.text = "THE ALEXANDRA"
		l.font_size = 64
		l.pixel_size = e[2]
		l.outline_size = 0
		l.modulate = Color("#d8b25a")
		l.double_sided = false
		l.visibility_range_end = 350.0
		l.transform = Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(out.x, 0, out.y)),
			Vector3(mid.x + out.x * 0.22, ALEX_Y + 4.4 - 0.43, mid.y + out.y * 0.22))
		n.add_child(l)
	return n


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

## Lettering on a Blender sign board (a `sign_*` node): Label3D on the node's +Z face, `z` = half the board
## thickness + 0.01; `back` adds the same text on the -Z face (hanging signs).
static func _sign_text(root: Node, node_name: String, text: String, z: float, font := 64, col := Color("#f2efe6"), back := false) -> void:
	var s := root.find_child(node_name, true, false) as Node3D
	if s == null:
		return
	for side in ([1.0, -1.0] if back else [1.0]):
		var l := Label3D.new()
		l.text = text
		l.font_size = font
		l.pixel_size = 0.01
		l.outline_size = 6
		l.modulate = col
		l.double_sided = false
		l.visibility_range_end = 350.0
		l.position = Vector3(0, 0, z * side)
		if side < 0.0:
			l.rotation.y = PI
		s.add_child(l)


## The story parking spot outside the old fire station (Railway Street, kerb on the left): position and yaw
## (car forward is -Z of a node turned by this yaw; the car faces game direction (0.532, -0.847)).
const FIRE_STATION_PARKING := Vector3(-530.53, 12.87, 902.17)
const FIRE_STATION_PARKING_YAW := -0.561


## The old Chatham fire station on Railway Street (Blender model, docs/ASSETS_CHATHAM.md). Stands at 13.2 (the
## LIDAR ground at the middle door is 12.87); collision from 11.2, below the north face's ground.
static func _old_fire_station() -> Node3D:
	var n := _blender("old_fire_station.glb", "Old Fire Station", -544.0, 13.2, 896.0,
		[-524.8, 886.8, -541.9, 914.0, -544.5, 912.9, -563.3, 900.3, -553.4, 884.8, -545.3, 889.5, -538.5, 878.4], 27.0, 11.2)
	_sign_text(n, "sign_tapntin", "TAP 'N' TIN", 0.06, 72)
	_sign_text(n, "sign_gurkha", "GURKHA FIRE", 0.06, 56)
	_fire_station_lamps(n)
	return n


## Two black swan-neck lanterns on the pilasters either side of the middle appliance bay, 4 m up. Their glass
## glows at night (the global `night`); TileBuilder lists the same points as lamp heads, so the pooled lamp
## lights of DayNight light the front and the pavement there like any street lamp.
const FIRE_STATION_LAMPS := [Vector3(-534.92, 17.12, 904.14), Vector3(-530.66, 17.12, 897.37)]
const FIRE_STATION_FRONT := Vector2(0.8466, 0.5322)   # outward facing of the Railway Street front

static var _lantern_mat: ShaderMaterial

static func _fire_station_lamps(root: Node3D) -> void:
	if _lantern_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nglobal uniform float night;\nvoid fragment() {\n\tALBEDO = vec3(0.8, 0.76, 0.64);\n\tROUGHNESS = 0.15;\n\tEMISSION = vec3(1.0, 0.7, 0.38) * 2.6 * night;\n}\n"
		_lantern_mat = ShaderMaterial.new()
		_lantern_mat.shader = sh
	var n := FIRE_STATION_FRONT
	var d := Vector2(-n.y, n.x)
	var basis := Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(n.x, 0, n.y))
	var black := _m("#16181a")
	for lp: Vector3 in FIRE_STATION_LAMPS:
		# [centre: along, up, out from the lantern; size; material]
		for part in [[Vector3(0, 0.5, -0.6), Vector3(0.14, 0.55, 0.05), black],   # wall plate on the pilaster
				[Vector3(0, 0.74, -0.31), Vector3(0.05, 0.05, 0.6), black],          # arm
				[Vector3(0, 0.71, 0), Vector3(0.04, 0.08, 0.04), black],             # drop to the lantern
				[Vector3(0, 0.63, 0), Vector3(0.36, 0.08, 0.36), black],             # cap
				[Vector3(0, 0.4, 0), Vector3(0.26, 0.38, 0.26), _lantern_mat],      # glass
				[Vector3(0, 0.18, 0), Vector3(0.2, 0.06, 0.2), black]]:              # base
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = part[1]
			mi.mesh = bm
			mi.material_override = part[2]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 400.0
			var o: Vector3 = part[0]
			mi.transform = Transform3D(basis, lp + basis.x * o.x + Vector3.UP * o.y + basis.z * o.z)
			root.add_child(mi)


## Chatham station street building on its deck over the cutting (Blender model with the deck slab).
static func _chatham_station() -> Node3D:
	var n := _blender("chatham_station.glb", "Chatham Station", -611.2, 21.0, 1065.5,
		[-615.8, 1061.6, -627.1, 1080.6, -615.1, 1088.5, -612.3, 1084.0, -600.4, 1065.6, -591.7, 1052.1, -608.3, 1041.8, -612.3, 1048.0, -613.0, 1049.1, -608.8, 1051.6, -614.3, 1060.4], 29.0)
	_sign_text(n, "sign_station", "CHATHAM", 0.05, 56, Color.WHITE)
	return n