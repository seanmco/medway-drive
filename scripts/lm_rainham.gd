class_name LmRainham
## Hand-made landmarks for Rainham, Twydall, Wigmore, Hempstead Valley and the Hoo Peninsula.
## The factories run on a worker thread when a map tile is built: no scene-tree access in here.
## Plans come from the mapped footprints, eaves heights from the LIDAR tags; tower and spire heights are
## judged from photographs (the LIDAR ridge figure is not the top of a tower) and are approximate.

## First point of each mapped building footprint that a model here replaces (the generic building is left out).
const SKIP: Array[Vector2] = [
	Vector2(5507.0, 2987.8),     # St Margaret's, Rainham
	Vector2(3672.0, 1743.1),     # Holy Trinity, Twydall
	Vector2(2312.2, -3063.5),    # Hoo St Werburgh church
	Vector2(-2268.1, -7954.3),   # St Helen's, Cliffe
	Vector2(2063.4, -6468.1),    # St Margaret, High Halstow
	Vector2(12993.3, -7584.7),   # St James, Grain
	Vector2(7760.3, -8533.5),    # All Saints, Allhallows
	Vector2(6412.7, -6115.4),    # St Peter & St Paul, Stoke
	Vector2(3544.3, 6664.5),     # St Peter's, Bredhurst
	Vector2(5924.5, -4699.7),    # Amazon LCY8, Kingsnorth
	Vector2(3059.2, 5260.6),     # Hempstead Valley Shopping Centre (body rebuilt clear of the car-park aisles)
	Vector2(5643.7, 3108.4),     # Oasthouse Theatre, Stratford Lane
	Vector2(13975.5, -6807.7),   # Grain Tower
	Vector2(10221.2, -6557.2), Vector2(10141.1, -6618.8), Vector2(10283.8, -6635.7), Vector2(10201.8, -6697.3),   # LNG T304 T302 T303 T301
	Vector2(10459.2, -7017.6), Vector2(10675.7, -6992.0), Vector2(10532.3, -7133.6), Vector2(11102.2, -6950.8),   # LNG T351 T353 T352 T354
]


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	var out: Array = []
	_mats()
	match key:
		"5_2":
			out.append(func(): return _st_margarets())
			out.append(func(): return _rainham_station())
			out.append(func(): return _rainham_tesco())
			out.append(func(): return _cricketers())
		"5_3":
			out.append(func(): return _oast_theatre())
		"3_1":
			out.append(func(): return _twydall_church())
		"3_4":
			out.append(func(): return _wigmore_church())
		"2_5":
			out.append(func(): return _hempstead_valley())
		"3_6":
			out.append(func(): return _bredhurst_church())
		"4_4":
			out.append(func(): return _fascia("Co-op Parkwood", [Vector2(4524.8, 4599.0), Vector2(4490.9, 4595.2), Vector2(4490.4, 4599.8), Vector2(4474.3, 4598.0), Vector2(4470.9, 4627.0), Vector2(4486.7, 4628.8), Vector2(4488.8, 4610.6), Vector2(4509.9, 4613.0), Vector2(4509.6, 4615.3), Vector2(4505.9, 4614.8), Vector2(4503.7, 4634.0), Vector2(4504.9, 4634.1), Vector2(4504.7, 4635.9), Vector2(4506.7, 4636.1), Vector2(4505.9, 4642.9), Vector2(4519.6, 4644.4)], 92.5, 2.9, 0.8, "rn_coop"))
		"2_-4":
			out.append(func(): return _hoo_church())
			out.append(func(): return _five_bells())
			out.append(func(): return _fascia("Co-op Hoo", [Vector2(2266.0, -3306.1), Vector2(2267.5, -3285.0), Vector2(2276.1, -3285.5), Vector2(2275.6, -3291.6), Vector2(2283.9, -3292.2), Vector2(2282.7, -3310.2), Vector2(2273.0, -3309.5), Vector2(2273.1, -3306.5)], 12.8, 2.8, 0.8, "rn_coop"))
			out.append(func(): return _fascia("Spar Hoo", [Vector2(2344.3, -3296.4), Vector2(2371.9, -3299.0), Vector2(2373.2, -3285.3), Vector2(2345.6, -3282.7)], 11.3, 3.0, 0.8, "rn_red"))
		"5_-5":
			out.append(func(): return _amazon())
		"2_-7":
			out.append(func(): return _high_halstow_church())
		"-3_-8":
			out.append(func(): return _cliffe_church())
		"13_-8":
			out.append(func(): return _grain_church())
		"13_-7":
			out.append(func(): return _grain_tower())
		"7_-9":
			out.append(func(): return _allhallows_church())
		"6_-7":
			out.append(func(): return _stoke_church())
		"10_-7":
			out.append(func(): return _tank("LNG T301", Vector2(10207.5, -6666.0), 31.4, 3.0, 23.4, 31.4, false))
			out.append(func(): return _tank("LNG T302", Vector2(10146.4, -6587.7), 31.4, 2.9, 22.7, 30.7, false))
			out.append(func(): return _tank("LNG T303", Vector2(10289.1, -6605.0), 31.1, 2.9, 28.2, 36.2, false))
			out.append(func(): return _tank("LNG T304", Vector2(10227.2, -6525.8), 31.6, 2.8, 20.7, 28.7, false))
			out.append(func(): return _tank("LNG T351", Vector2(10429.4, -6981.4), 46.0, 3.0, 42.4, 49.4, true))
			out.append(func(): return _tank("LNG T353", Vector2(10627.5, -6992.1), 46.0, 2.9, 42.0, 49.8, true))
		"10_-8":
			out.append(func(): return _tank("LNG T352", Vector2(10522.6, -7088.7), 46.0, 2.9, 42.8, 49.9, true))
		"11_-7":
			out.append(func(): return _tank("LNG T354", Vector2(11060.1, -6936.9), 44.0, 3.1, 43.1, 49.6, true))
	return out


# ---------------------------------------------------------------- materials

static func _flat(key: String, col: String, rough := 0.85, metal := 0.0) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col)
	m.roughness = rough
	m.metallic = metal
	Landmarks._mats[key] = m


## A photo-textured material under one of this file's keys.
static func _tex(key: String, id: String, per_m: float, tint := Color.WHITE) -> void:
	Landmarks._mats[key] = Landmarks.pbr(id, per_m, tint)


## Own materials, registered under "rn_" keys in the shared cache so that Kit.box / Kit.cyl can use them.
## Every wall and roof surface is an explicit photo texture; glass, metal and paint stay flat (their keys
## avoid the words the automatic texture guess looks for).
static func _mats() -> void:
	if Landmarks._mats.has("rn_tile"):
		return
	# stone
	_tex("rn_rag", "castle_wall_slates", 0.33, Color(1.05, 1.03, 1.0))          # Kentish ragstone rubble, grey-brown
	_tex("rn_rag_pale", "castle_wall_slates", 0.33, Color(1.15, 1.22, 1.38))    # weathered pale grey ragstone (towers)
	_tex("rn_flint", "flint_gemini", 0.5, Color(1.25, 1.22, 1.15))              # flint rubble in pale mortar, weathered grey
	_tex("rn_flint_dark", "flint_gemini", 0.5)                                  # knapped black flint
	_tex("rn_dress", "large_sandstone_blocks_01", 0.6, Color(1.4, 1.36, 1.3))   # pale dressed stone: quoins, windows
	_tex("rn_granite", "large_sandstone_blocks_01", 0.5, Color(0.96, 1.07, 1.33))   # grey granite ashlar
	# brick
	_tex("rn_brick_old", "Bricks097", 0.6, Color(1.15, 0.9, 0.85))              # old red-brown brick
	_tex("rn_brick_brown", "Bricks097", 0.6, Color(0.9, 0.85, 0.82))            # dark brown brick (Hempstead Valley)
	_tex("rn_brick_red", "Bricks051", 0.6)                                      # clean modern red brick
	_tex("rn_brick_stock", "yellow_brick", 0.6, Color(1.1, 1.08, 1.0))          # yellow stock brick
	_tex("rn_brick_tw", "yellow_brick", 0.6, Color(0.92, 0.86, 0.78))           # brown-buff brick (Twydall, Wigmore)
	_tex("rn_brick_oast", "yellow_brick", 0.6, Color(0.74, 0.68, 0.62))         # sooty brown stock brick
	# roofs
	_tex("rn_tile", "clay_roof_tiles_02", 0.5, Color(1.0, 1.08, 1.35))          # red-brown Kent peg tiles
	_tex("rn_tile_brown", "clay_roof_tiles_02", 0.5, Color(0.85, 0.95, 1.25))   # weathered brown-red tiles
	_tex("rn_tile_dark", "clay_roof_tiles_02", 0.5, Color(0.68, 0.85, 1.2))     # dark brown tiles
	_tex("rn_tw_roof", "clay_roof_tiles_02", 0.5, Color(0.4, 0.62, 1.1))        # Holy Trinity Twydall: near-black tiles
	_tex("rn_shingle", "roof_slates_02", 0.6, Color(0.58, 0.52, 0.46))          # weathered oak shingles, dark brown-grey (Gemini, 20 Dec)
	_tex("rn_slate", "roof_slates_02", 0.4, Color(0.55, 0.58, 0.66))            # Welsh slate
	_tex("rn_board", "black_painted_planks", 0.5, Color(2.6, 2.1, 1.5))         # dark brown boarded bell turret
	# render, concrete, cladding
	_tex("rn_render", "Plaster001", 0.5, Color(1.08, 1.08, 1.07))               # white render
	_tex("rn_conc", "Concrete048", 0.4)                                         # weathered concrete
	_tex("rn_cream", "Concrete048", 0.3, Color(1.3, 1.28, 1.25))                # LNG tank: buff concrete
	_tex("rn_tankbase", "Concrete048", 0.3, Color(0.85, 0.72, 0.68))
	_tex("rn_dome", "Concrete048", 0.3, Color(1.2, 1.3, 1.42))                  # pale grey concrete dome
	_tex("rn_shed", "CorrugatedSteel005", 0.25, Color(1.2, 1.2, 1.2))           # pale grey wall panels
	_tex("rn_charcoal", "CorrugatedSteel005", 0.25, Color(0.4, 0.4, 0.42))      # dark grey wall panels
	# flat: paint, glass, plastic
	_flat("rn_tank_paint", "#e4e4de", 0.7)
	_flat("rn_glassg", "#6fa596", 0.3, 0.35)  # green-tinted patent glazing
	_flat("rn_vault", "#cdcbc0", 0.45)        # translucent barrel-vault sheeting
	_flat("rn_paint_w", "#efefea", 0.7)
	_flat("rn_black", "#1d1b19", 0.9)
	_flat("rn_blue", "#1e4f9e", 0.6)
	_flat("rn_coop", "#00a1cc", 0.6)
	_flat("rn_red", "#c8102e", 0.6)
	_flat("rn_green", "#2f7d46", 0.6)
	# Cliffe: bands of black flint and pale ragstone, 0.3 m each, multiplied over the rubble-stone photo
	var img := Image.create(4, 160, false, Image.FORMAT_RGB8)
	for y in 160:
		var c := Color(0.5, 0.52, 0.56) if (y >> 4) % 2 == 0 else Color.WHITE
		for x in 4:
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var bands := ImageTexture.create_from_image(img)
	var st := Landmarks.pbr("castle_wall_slates", 0.33, Color(1.3, 1.27, 1.2)).duplicate() as StandardMaterial3D
	if st.albedo_texture != null:
		st.detail_enabled = true
		st.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		st.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
		st.detail_albedo = bands
	else:
		st.albedo_texture = bands
		st.uv1_triplanar = true
		st.uv1_world_triplanar = true
		st.uv1_scale = Vector3(0.33, 0.33, 0.33)
	Landmarks._mats["rn_stripe"] = st

# ---------------------------------------------------------------- helpers

## A kit at a world origin with u along `ax` (v is then 90 degrees clockwise seen from above: east -> south).
static func _kit(c: Vector2, ax: Vector2, ground: float) -> Landmarks.Kit:
	var k := Landmarks.Kit.new()
	k.c = c
	k.ax = ax.normalized()
	k.ay = Vector2(-k.ax.y, k.ax.x)
	k.y0 = ground
	return k


static func _done(k: Landmarks.Kit, nm: String, far := 0.0) -> Node3D:
	var n := Landmarks._batch(k, nm)
	if far > 0.0:
		for ch in n.get_children():
			if ch is MeshInstance3D:
				ch.visibility_range_end = far
	return n


## Box by extents.
static func _bx(k: Landmarks.Kit, u0: float, u1: float, h0: float, h1: float, v0: float, v1: float, m: String, solid := false) -> void:
	k.box((u0 + u1) * 0.5, h0, (v0 + v1) * 0.5, u1 - u0, h1 - h0, v1 - v0, m, solid)


## Gable roof with the ridge along u / along v, with gable ends in the wall material `gm`.
static func _ru(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, h: float, rise: float, m: String, gm := "") -> void:
	k.roof((u0 + u1) * 0.5, h, (v0 + v1) * 0.5, u1 - u0 + 0.5, rise, v1 - v0 + 0.7, m)
	if gm != "":
		k.roof((u0 + u1) * 0.5, h - 0.02, (v0 + v1) * 0.5, u1 - u0 + 0.6, rise * (v1 - v0) / (v1 - v0 + 0.7), v1 - v0, gm)


static func _rv(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, h: float, rise: float, m: String, gm := "") -> void:
	k.roof((u0 + u1) * 0.5, h, (v0 + v1) * 0.5, v1 - v0 + 0.5, rise, u1 - u0 + 0.7, m)
	k.root.get_child(-1).basis = k.basis()
	if gm != "":
		k.roof((u0 + u1) * 0.5, h - 0.02, (v0 + v1) * 0.5, v1 - v0 + 0.6, rise * (u1 - u0) / (u1 - u0 + 0.7), u1 - u0, gm)
		k.root.get_child(-1).basis = k.basis()


## Hipped / pyramid roof on a rectangle; top > 0 leaves a flat top (fraction of the base).
static func _hip(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, h: float, rise: float, m: String, top := 0.0) -> void:
	k.cyl((u0 + u1) * 0.5, h, (v0 + v1) * 0.5, maxf(0.004, top * 0.7071), 0.7071, rise, m, 4)
	k.root.get_child(-1).basis = k.basis() * Basis.from_scale(Vector3(u1 - u0, 1.0, v1 - v0)) * Basis(Vector3.UP, PI * 0.25)


## Spire on a square (4) or octagonal (8) base of the given width.
static func _spire(k: Landmarks.Kit, u: float, h: float, v: float, side: float, rise: float, m: String, sides := 4) -> void:
	var r := side * 0.7071 if sides == 4 else side * 0.5412
	k.cyl(u, h, v, 0.03, r, rise, m, sides)
	k.root.get_child(-1).basis = k.basis() * Basis(Vector3.UP, PI / sides)


## A thin sloping slab from (va, ha) to (vb, hb), vb > va: lean-to roofs.
static func _slope(k: Landmarks.Kit, u0: float, u1: float, va: float, ha: float, vb: float, hb: float, m: String) -> void:
	var run := vb - va
	var drop := ha - hb
	k.box((u0 + u1) * 0.5, (ha + hb) * 0.5 - 0.12, (va + vb) * 0.5, u1 - u0, 0.24, sqrt(run * run + drop * drop) + 0.3, m, false)
	k.root.get_child(-1).basis = k.basis() * Basis(Vector3.RIGHT, atan2(drop, run))


## Solid cylinder (Kit.cyl has no collision).
static func _scyl(k: Landmarks.Kit, u: float, h: float, v: float, r: float, sh: float, m: String, sides := 24) -> void:
	k.cyl(u, h, v, r, r, sh, m, sides)
	var mi := k.root.get_child(-1) as MeshInstance3D
	var f := Landmarks.faces_of(mi.mesh)
	for i in f.size():
		k.shapes.append(mi.transform * f[i])


## Church range: solid walls from below ground to the eaves and a gable roof along u.
static func _hall(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, wall: float, rise: float, wm: String, rm: String) -> void:
	_bx(k, u0, u1, -1.2, wall, v0, v1, wm, true)
	if rise > 0.0:
		_ru(k, u0, u1, v0, v1, wall, rise, rm, wm)


## The same with the ridge along v (transepts, porches).
static func _hall_v(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, wall: float, rise: float, wm: String, rm: String) -> void:
	_bx(k, u0, u1, -1.2, wall, v0, v1, wm, true)
	_rv(k, u0, u1, v0, v1, wall, rise, rm, wm)


## Pointed windows with pale stone dressings along a wall at v, between u0 and u1.
static func _wins(k: Landmarks.Kit, u0: float, u1: float, v: float, h: float, n: int, wh: float) -> void:
	for i in n:
		var u := lerpf(u0, u1, (i + 0.5) / n)
		k.box(u, h - 0.15, v, 1.5, wh + 0.5, 0.16, "rn_dress", false)
		k.box(u, h, v, 1.05, wh, 0.24, "glass", false)
		k.box(u, h, v, 0.1, wh, 0.3, "rn_dress", false)


## The same on a wall at u (gable ends: east and west windows).
static func _win_end(k: Landmarks.Kit, u: float, v: float, h: float, w: float, wh: float) -> void:
	k.box(u, h - 0.15, v, 0.16, wh + 0.5, w + 0.5, "rn_dress", false)
	k.box(u, h, v, 0.24, wh, w, "glass", false)
	for j in [-0.25, 0.25]:
		k.box(u, h, v + w * j, 0.3, wh, 0.1, "rn_dress", false)


## Church tower: solid shaft, dressed-stone string courses, belfry openings with stone surrounds, optional
## ashlar quoins at the corners and (optionally) battlements.
static func _tower(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, H: float, m: String, battlements := true, quoin := false) -> void:
	var cu := (u0 + u1) * 0.5
	var cv := (v0 + v1) * 0.5
	_bx(k, u0, u1, -1.2, H, v0, v1, m, true)
	_bx(k, u0 - 0.2, u1 + 0.2, -1.2, 0.9, v0 - 0.2, v1 + 0.2, m)       # plinth
	for f in [0.42, 0.72]:
		k.box(cu, H * f, cv, u1 - u0 + 0.3, 0.25, v1 - v0 + 0.3, "rn_dress", false)
	k.box(cu, H - 0.3, cv, u1 - u0 + 0.35, 0.3, v1 - v0 + 0.35, "rn_dress", false)
	for s in [-1.0, 1.0]:
		var fv: float = cv + s * ((v1 - v0) * 0.5 + 0.03)
		var fu: float = cu + s * ((u1 - u0) * 0.5 + 0.03)
		k.box(cu, H * 0.78 - 0.2, fv, 1.7, H * 0.13 + 0.45, 0.1, "rn_dress", false)
		k.box(fu, H * 0.78 - 0.2, cv, 0.1, H * 0.13 + 0.45, 1.7, "rn_dress", false)
		k.box(cu, H * 0.78, fv, 1.2, H * 0.13, 0.16, "dark", false)
		k.box(fu, H * 0.78, cv, 0.16, H * 0.13, 1.2, "dark", false)
		k.box(cu, H * 0.78, fv, 0.12, H * 0.13, 0.2, "rn_dress", false)   # mullion
		k.box(fu, H * 0.78, cv, 0.2, H * 0.13, 0.12, "rn_dress", false)
	if quoin:
		for su in [u0, u1]:
			for sv in [v0, v1]:
				k.box(su, 0.9, sv, 0.6, H - 1.2, 0.6, "rn_dress", false)
	if battlements:
		k.merlons(u0 + 0.45, v0 + 0.45, u1 - 0.45, v0 + 0.45, H, m)
		k.merlons(u0 + 0.45, v1 - 0.45, u1 - 0.45, v1 - 0.45, H, m)
		k.merlons(u0 + 0.45, v0 + 0.45, u0 + 0.45, v1 - 0.45, H, m)
		k.merlons(u1 - 0.45, v0 + 0.45, u1 - 0.45, v1 - 0.45, H, m)


## Stepped buttress on a wall face at (u, v); (du, dv) is the outward unit direction (along u or along v).
## Visual only. The set-offs are capped in dressed stone.
static func _butt(k: Landmarks.Kit, u: float, v: float, du: float, dv: float, h: float, m: String, w := 0.9, d := 1.1) -> void:
	var d2 := d * 0.55
	for st in [[d, -1.0, h * 0.55], [d2, h * 0.55, h]]:
		var dep: float = st[0]
		var su := w if du == 0.0 else dep
		var sv := dep if du == 0.0 else w
		k.box(u + du * dep * 0.5, st[1], v + dv * dep * 0.5, su, st[2] - st[1], sv, m, false)
		k.box(u + du * dep * 0.5, st[2], v + dv * dep * 0.5, su + 0.1, 0.14, sv + 0.1, "rn_dress", false)


## Hipped roof with a ridge along u (the longer side), from world-space triangles.
static func _hip_ridge(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, h: float, rise: float, m: String) -> void:
	var e := 0.35
	var hw := (v1 - v0) * 0.5
	var vm := (v0 + v1) * 0.5
	var A := k.at(u0 - e, h, v0 - e)
	var B := k.at(u1 + e, h, v0 - e)
	var C := k.at(u1 + e, h, v1 + e)
	var D := k.at(u0 - e, h, v1 + e)
	var R0 := k.at(u0 + hw, h + rise, vm)
	var R1 := k.at(u1 - hw, h + rise, vm)
	_tris(k, [A, B, R1, A, R1, R0, C, D, R0, C, R0, R1, D, A, R0, B, C, R1], m)


## A free-standing wall between two world points, laid on the terrain in short lengths. Visual only.
static func _ground_wall(k: Landmarks.Kit, a: Vector2, b: Vector2, h: float, th: float, m: String, cope: String) -> void:
	var L := a.distance_to(b)
	var n := maxi(1, int(ceil(L / 5.0)))
	var d := (b - a) / n
	for i in n:
		var p := a + d * (i + 0.5)
		var g := Terrain.height(p.x, p.y) - k.y0
		for part in [[g - 0.8, h + 0.8, th, m], [g + h, 0.12, th + 0.12, cope]]:
			k.box(p.x, part[0], p.y, d.length() + 0.05, part[1], part[2], part[3], false)
			k.root.get_child(-1).basis = Basis(Vector3.UP, -atan2(d.y, d.x))

## A box along one wall of a mapped footprint (world-frame kit): fascias, render, timbering.
static func _edge(k: Landmarks.Kit, a: Vector2, b: Vector2, y: float, h: float, depth: float, m: String) -> void:
	var d := b - a
	var L := d.length()
	if L < 0.3:
		return
	var mid := (a + b) * 0.5
	k.box(mid.x, y, mid.y, L + depth, h, depth, m, false)
	k.root.get_child(-1).basis = Basis(Vector3.UP, -atan2(d.y, d.x))


static func _band(k: Landmarks.Kit, ring: Array, y: float, h: float, depth: float, m: String) -> void:
	for i in ring.size():
		_edge(k, ring[i], ring[(i + 1) % ring.size()], y, h, depth, m)


## A shop fascia: a brand-coloured band round the eaves of the mapped building (plain colour, no lettering).
static func _fascia(nm: String, ring: Array, ground: float, y: float, h: float, m: String) -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, ground)
	_band(k, ring, y, h, 0.3, m)
	_band(k, ring, y - 0.12, 0.12, 0.34, "rn_paint_w")
	return _done(k, nm)


## Double-sided triangles from world points (three per triangle).
static func _tris(k: Landmarks.Kit, pts: Array, m: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, pts.size(), 3):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var c: Vector3 = pts[i + 2]
		var n := (c - a).cross(b - a).normalized()
		for p in [a, b, c]:
			st.set_normal(n)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(p)
		for p in [a, c, b]:
			st.set_normal(-n)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(p)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Landmarks.mat(m)
	k.root.add_child(mi)


# ---------------------------------------------------------------- Rainham

## St Margaret's, Rainham High Street (A2): tall battlemented pale ragstone west tower with a stair turret
## rising above the parapet, flint-and-rubble nave and north aisle under two parallel brown-red tiled roofs
## ending in twin east gables with big traceried windows, stepped buttresses with stone set-offs, north and
## south porches, and the flint churchyard wall with a brick coping along the pavement of the A2.
static func _st_margarets() -> Node3D:
	var k := _kit(Vector2(5483.6, 2984.5), Vector2(0.990, 0.140), 40.9)
	var wm := "rn_flint"
	var rm := "rn_tile_brown"
	_hall(k, 0, 23.6, 0, 8.9, 6.0, 4.5, wm, rm)                          # north aisle
	_hall(k, 0, 23.6, 8.9, 18.4, 6.5, 5.0, wm, rm)                       # nave
	_hall(k, 23.6, 35.7, 1.4, 8.6, 5.5, 4.0, wm, rm)                     # north chapel
	_hall(k, 23.6, 35.7, 8.6, 15.7, 5.5, 4.2, wm, rm)                    # chancel
	_tower(k, -8.2, 0, 8.85, 18.4, 25.0, "rn_rag_pale")
	k.cyl(-0.9, -1, 17.5, 1.35, 1.35, 28.5, "rn_rag_pale", 8)            # stair turret
	k.cyl(-0.9, 27.5, 17.5, 1.55, 1.55, 0.5, "rn_dress", 8)
	k.cyl(-0.9, 28.0, 17.5, 1.45, 1.45, 0.7, "rn_rag_pale", 8)
	k.cyl(-4.1, 25, 13.6, 0.05, 0.07, 5.0, "lead")                       # flagstaff
	for b in [[-8.2, 9.7, -1.0, 0.0], [-8.2, 17.55, -1.0, 0.0], [-7.4, 8.85, 0.0, -1.0], [-7.4, 18.4, 0.0, 1.0]]:
		_butt(k, b[0], b[1], b[2], b[3], 15.0, "rn_rag_pale", 1.1, 1.5)   # tower angle buttresses
	k.box(-8.25, 0, 13.6, 0.12, 3.7, 2.5, "rn_dress", false)             # west door in a stone surround
	k.box(-8.3, 0, 13.6, 0.16, 3.2, 1.8, "dark", false)
	_win_end(k, -8.25, 13.6, 5.0, 2.2, 4.0)
	_wins(k, 1.5, 7.5, -0.02, 2.0, 1, 3.0)                               # north aisle, either side of the porch
	_wins(k, 14.0, 23.0, -0.02, 2.0, 2, 3.0)
	_wins(k, 24.5, 35.0, 1.38, 1.8, 2, 2.6)                              # north chapel
	_wins(k, 9.5, 22.5, 18.42, 2.0, 3, 3.2)
	_wins(k, 24.5, 35.0, 15.72, 1.8, 2, 2.6)
	_win_end(k, 35.75, 5.0, 1.9, 3.2, 4.4)                               # the two big east windows
	_win_end(k, 35.75, 12.1, 1.9, 3.4, 4.6)
	for u in [0.5, 7.8, 18.5, 23.3]:
		_butt(k, u, 0.0, 0.0, -1.0, 4.8, wm)
	for u in [29.6, 35.2]:
		_butt(k, u, 1.4, 0.0, -1.0, 4.4, wm)
	for u in [9.4, 13.9, 18.2, 22.8]:
		_butt(k, u, 18.4, 0.0, 1.0, 5.0, wm)
	for v in [1.9, 8.6, 15.2]:
		_butt(k, 35.7, v, 1.0, 0.0, 4.6, wm)                              # east end
	for g in [[5.0, 9.5], [12.15, 9.7]]:
		k.box(35.75, g[1] - 0.25, g[0], 0.4, 0.9, 0.4, "rn_dress", false)                        # east gable finials
	_hall_v(k, 9.0, 13.0, -3.4, 0, 2.8, 2.0, wm, rm)                     # north porch (towards the A2)
	k.box(11.0, 0, -3.45, 2.1, 2.7, 0.1, "rn_dress", false)
	k.box(11.0, 0, -3.5, 1.5, 2.4, 0.14, "dark", false)
	_hall_v(k, 3.6, 7.6, 18.4, 21.8, 2.8, 2.2, "rn_dress", rm)           # south porch
	k.box(5.6, 0, 21.85, 1.6, 2.4, 0.14, "dark", false)
	var root := _done(k, "St Margarets Church Rainham", 1500.0)
	# churchyard wall along the back of the A2 pavement, 8.6 m from the centre line, open at the church path
	var w := _kit(Vector2.ZERO, Vector2.RIGHT, 0.0)
	var a := Vector2(5472.3, 2970.9)
	var dir := Vector2(0.950, 0.312)
	_ground_wall(w, a, a + dir * 22.2, 1.15, 0.45, "rn_flint", "rn_brick_old")
	_ground_wall(w, a + dir * 25.8, a + dir * 59.6, 1.15, 0.45, "rn_flint", "rn_brick_old")
	for s in [22.2, 25.8]:
		var p: Vector2 = a + dir * s
		w.box(p.x, Terrain.height(p.x, p.y) - 0.8, p.y, 0.6, 2.4, 0.6, "rn_brick_old", false)   # gate piers
	root.add_child(_done(w, "St Margarets churchyard wall"))
	return root


## Rainham station: low yellow-brick building under a deep white fascia, with a pale barrel vault on white
## hoops over the booking hall, running parallel to the tracks and ending in an arched glazed entrance on the
## forecourt (south-east) side.
static func _rainham_station() -> Node3D:
	var ring := [Vector2(5645.9, 2600.4), Vector2(5642.1, 2604.9), Vector2(5644.2, 2606.7), Vector2(5635.9, 2616.4), Vector2(5651.2, 2629.1), Vector2(5656.0, 2623.4), Vector2(5654.4, 2622.1), Vector2(5657.1, 2618.9), Vector2(5655.6, 2617.5), Vector2(5660.0, 2612.2)]
	var w := _kit(Vector2.ZERO, Vector2.RIGHT, 28.6)
	_band(w, ring, 0.0, 0.45, 0.3, "rn_brick_old")                       # darker plinth course
	_band(w, ring, 0.45, 2.75, 0.24, "rn_brick_stock")
	_band(w, ring, 3.2, 0.85, 0.5, "rn_paint_w")                         # fascia
	_band(w, ring, 3.45, 0.3, 0.54, "rn_blue")                           # operator's blue sign strip
	var root := _done(w, "Rainham Station")
	var k := _kit(Vector2(5648.0, 2614.7), Vector2(0.767, 0.642), 28.6)
	k.cyl(0, 4.3 - 9.7, 0, 2.3, 2.3, 19.4, "rn_vault", 16)
	k.root.get_child(-1).basis = k.basis() * Basis(Vector3.BACK, PI * 0.5)
	for i in 8:
		k.cyl(-9.4 + i * 2.7, 4.22, 0, 2.38, 2.38, 0.16, "rn_paint_w", 16)
		k.root.get_child(-1).basis = k.basis() * Basis(Vector3.BACK, PI * 0.5)
	k.cyl(9.75, 4.25, 0, 2.3, 2.3, 0.12, "rn_glassg", 16)                # glazed arch end
	k.root.get_child(-1).basis = k.basis() * Basis(Vector3.BACK, PI * 0.5)
	k.box(9.8, 0.2, 0, 0.14, 4.2, 4.4, "rn_glassg", false)               # glazed entrance below the arch
	for j in [-2.3, -0.75, 0.75, 2.3]:
		k.box(9.86, 0, j, 0.2, 4.4, 0.14, "rn_paint_w", false)
	for hh in [2.5, 4.3]:
		k.box(9.86, hh, 0, 0.2, 0.14, 4.6, "rn_paint_w", false)
	k.box(9.92, 2.7, 0, 0.1, 0.55, 3.0, "rn_blue", false)                # station name board (blank)
	root.add_child(_done(k, "Rainham Station vault"))
	return root

## Tesco in the Rainham Shopping Centre precinct: red-brick store under a dark pitched roof; plain blue fascia.
static func _rainham_tesco() -> Node3D:
	var ring := PackedVector2Array([Vector2(5364.7, 2889.8), Vector2(5387.7, 2860.4), Vector2(5356.1, 2835.9), Vector2(5334.2, 2863.7)])
	var f := Landmarks.frame(ring)
	var k := _kit(f[0], f[1], 38.1)
	k.roof(0, 6.45, 0, float(f[3]) + 0.8, 2.6, float(f[4]) + 0.8, "rn_tile_dark")
	var w := _kit(Vector2.ZERO, Vector2.RIGHT, 38.1)
	var pts: Array = [ring[0], ring[1], ring[2], ring[3]]
	_band(w, pts, 0.0, 3.0, 0.2, "rn_brick_red")
	_band(w, pts, 3.0, 0.9, 0.3, "rn_blue")
	_band(w, pts, 3.9, 2.6, 0.2, "rn_brick_red")
	var root := _done(k, "Tesco Rainham")
	root.add_child(_done(w, "Tesco Rainham walls"))
	return root


## The Cricketers, High Street: mock-Tudor - black timbering on white render above a red-brick ground floor.
static func _cricketers() -> Node3D:
	var ring := [Vector2(5426.0, 2965.0), Vector2(5410.6, 2992.6), Vector2(5398.0, 2983.3), Vector2(5401.9, 2978.2), Vector2(5400.0, 2977.2), Vector2(5395.1, 2973.6), Vector2(5397.5, 2968.6), Vector2(5390.0, 2966.4), Vector2(5387.5, 2977.1), Vector2(5369.9, 2971.7), Vector2(5372.1, 2964.9), Vector2(5386.5, 2944.5), Vector2(5413.3, 2952.3), Vector2(5411.7, 2957.9)]
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 40.3)
	_band(k, ring, 0.0, 2.6, 0.2, "rn_brick_old")
	_band(k, ring, 2.6, 2.4, 0.24, "rn_render")
	_band(k, ring, 2.55, 0.16, 0.34, "rn_black")
	_band(k, ring, 4.85, 0.16, 0.34, "rn_black")
	for i in ring.size():
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % ring.size()]
		var d := b - a
		var n := maxi(1, int(d.length() / 1.25))
		for j in n + 1:
			var p := a + d * (float(j) / n)
			k.box(p.x, 2.6, p.y, 0.15, 2.3, 0.34, "rn_black", false)
			k.root.get_child(-1).basis = Basis(Vector3.UP, -atan2(d.y, d.x))
	return _done(k, "The Cricketers Rainham")


## The Oast House Theatre, Stratford Lane: a sooty stock-brick oast - a long two-storey stowage under a hipped
## slate roof with two square kilns on its east side, each under a steep dark tiled pyramid with a white cowl.
## Plan from the mapped footprint (the west wall is drawn 1.2 m in from the lane); kiln roof heights by eye.
static func _oast_theatre() -> Node3D:
	var k := _kit(Vector2(5656.9, 3075.5), Vector2(-0.372, 0.928), 37.7)
	var bm := "rn_brick_oast"
	_bx(k, 0, 35.4, -1.2, 6.4, -13.2, -1.6, bm, true)                    # stowage
	_hip_ridge(k, 0, 35.4, -13.2, -1.6, 6.4, 2.6, "rn_slate")
	_bx(k, 31.6, 37.7, -1.2, 4.6, -16.9, -5.4, bm, true)                 # south extension
	_hip(k, 31.3, 38.0, -17.2, -5.1, 4.6, 2.0, "rn_slate")
	k.box(17.7, 6.3, -7.4, 35.7, 0.14, 11.9, "rn_paint_w", false)        # white eaves board
	for kl in [[0.0, 7.4, -20.0], [24.5, 31.6, -20.3]]:                   # the two kilns
		var u0: float = kl[0]
		var u1: float = kl[1]
		var v0: float = kl[2]
		_bx(k, u0, u1, -1.2, 6.6, v0, -13.2, bm, true)
		_hip(k, u0 - 0.25, u1 + 0.25, v0 - 0.25, -12.95, 6.6, 5.6, "rn_tile_dark", 0.16)
		var cu := (u0 + u1) * 0.5
		var cv := (v0 - 13.2) * 0.5
		k.cyl(cu, 12.0, cv, 0.12, 0.62, 2.5, "rn_paint_w", 10)            # cowl
		k.box(cu, 13.6, cv - 0.75, 0.08, 0.5, 1.3, "rn_paint_w", false)   # its vane board
		for hh in [1.2, 4.0]:
			k.box(cu, hh, v0 - 0.03, 1.1, 1.4, 0.1, "rn_paint_w", false)
			k.box(cu, hh + 0.12, v0 - 0.06, 0.86, 1.16, 0.1, "glass", false)
	for i in 7:                                                           # white-framed windows on the lane side
		for hh in [1.1, 3.9]:
			k.box(3.0 + i * 4.9, hh, -1.57, 1.1, 1.4, 0.1, "rn_paint_w", false)
			k.box(3.0 + i * 4.9, hh + 0.12, -1.54, 0.86, 1.16, 0.1, "glass", false)
	k.box(17.6, 0, -1.55, 2.0, 2.3, 0.1, "dark", false)                   # entrance
	for i in 3:
		for hh in [1.1, 3.9]:
			k.box(11.0 + i * 4.6, hh, -13.23, 1.1, 1.4, 0.1, "rn_paint_w", false)   # east side, between the kilns
			k.box(11.0 + i * 4.6, hh + 0.12, -13.26, 0.86, 1.16, 0.1, "glass", false)
	return _done(k, "Oast House Theatre Rainham")

# ---------------------------------------------------------------- Twydall, Wigmore, Hempstead, Bredhurst

## Holy Trinity, Twydall Green (1964): a square brick box almost hidden under one huge dark roof whose ridge
## climbs from the back to a sharp prow over the entrance front, with a glazed slit down the gable.
static func _twydall_church() -> Node3D:
	var k := _kit(Vector2(3676.1, 1756.7), Vector2(0.894, 0.447), 53.9)
	_bx(k, -9.6, 9.6, -1.2, 3.0, -10.3, 10.3, "rn_brick_tw", true)
	_bx(k, 2.3, 8.5, -1.2, 3.0, 10.3, 24.0, "rn_brick_tw", true)      # link to the hall
	_bx(k, -16.5, -9.6, -1.2, 2.8, 1.0, 7.0, "rn_brick_tw", true)     # entrance block
	var A := k.at(-9.9, 2.9, 10.6)
	var B := k.at(-9.9, 2.9, -10.6)
	var C := k.at(9.9, 2.9, -10.6)
	var D := k.at(9.9, 2.9, 10.6)
	var F := k.at(-10.8, 13.5, 0)
	var R := k.at(9.9, 5.6, 0)
	_tris(k, [A, F, R, A, R, D, B, C, R, B, R, F, A, B, F, D, C, R], "rn_tw_roof")
	k.box(-10.45, 3.0, 0, 0.3, 9.6, 1.3, "rn_paint_w", false)               # glazed slit in the prow
	k.root.get_child(-1).basis = k.basis() * Basis(Vector3.BACK, 0.085)
	k.box(-10.6, 3.0, 0, 0.3, 9.0, 0.7, "glass", false)
	k.root.get_child(-1).basis = k.basis() * Basis(Vector3.BACK, 0.085)
	k.cyl(-10.8, 13.4, 0, 0.04, 0.06, 2.2, "lead")
	k.box(-10.8, 14.6, 0, 0.08, 0.08, 0.9, "lead", false)
	return _done(k, "Holy Trinity Twydall", 1300.0)


## St Matthew's, Wigmore: 1960s brown-brick church; a tall thin brick slab campanile with a cross stands on
## the small projection on the road (north) side of the mapped plan.
static func _wigmore_church() -> Node3D:
	var k := _kit(Vector2(3845.3, 4538.8), Vector2.RIGHT, 104.2)
	k.box(0, 0, 0, 4.4, 15.0, 1.3, "rn_brick_brown", false)
	k.box(0, 9.4, -0.72, 0.22, 4.0, 0.14, "rn_paint_w", false)
	k.box(0, 12.0, -0.72, 1.7, 0.22, 0.14, "rn_paint_w", false)
	return _done(k, "St Matthews Wigmore")


## Hempstead Valley Shopping Centre: brown tiled roofs over the malls with green-tinted glazed ridge lanterns,
## an octagonal glass dome at the crossing, a glazed spine to the south and the glazed gable over the car-park entrance.
static func _hempstead_valley() -> Node3D:
	# The mapped outline also covers the northern car park (parking aisles run through it), so the
	# generic block is skipped and the body is built here from rectangles that keep clear of every mapped
	# road. The site falls to the north: walls run from the low side up to one roof level set from the
	# ground at the south (car-park) entrance.
	var k := _kit(Vector2(2950, 5370), Vector2.RIGHT, 103.8)
	var hs := Terrain.height(2998.0, 5462.0) - 103.8        # ground at the south entrance, above the low side
	var top := maxf(11.0, hs + 7.5)
	var body := [
		[2852.0, 2902.0, 5309.0, 5398.0],    # west anchor store
		[2857.5, 2902.0, 5398.0, 5440.0],
		[2863.0, 2902.0, 5440.0, 5474.0],
		[2902.0, 2913.6, 5336.0, 5409.0],
		[2913.6, 3056.0, 5336.0, 5381.5],    # north mall
		[2913.6, 2926.0, 5381.5, 5395.5],
		[2926.0, 2998.0, 5381.5, 5420.0],
		[3034.0, 3056.0, 5381.5, 5393.0],
		[2944.0, 3005.0, 5412.0, 5435.0],
		[2924.0, 3014.0, 5435.0, 5456.0],    # south mall and entrance
		[2920.0, 2955.0, 5446.0, 5476.0],
		[2955.0, 2968.0, 5456.0, 5462.0],
		[3014.0, 3019.0, 5438.0, 5453.0],
	]
	for r in body:
		var x0: float = r[0] - 2950.0
		var x1: float = r[1] - 2950.0
		var z0: float = r[2] - 5370.0
		var z1: float = r[3] - 5370.0
		_bx(k, x0, x1, -3.0, top - 0.3, z0, z1, "rn_brick_brown", true)
		_bx(k, x0 - 0.3, x1 + 0.3, top - 0.3, top, z0 - 0.3, z1 + 0.3, "roof_grey")
		_bx(k, x0 - 0.2, x1 + 0.2, top - 1.6, top - 0.3, z0 - 0.2, z1 + 0.2, "rn_tile_dark")   # tiled mansard edge
	_ru(k, -49, 6, -11.5, -2.5, top, 4.0, "rn_glassg")                   # east-west lantern
	_rv(k, -49, -32, -20, 8, top, 4.5, "rn_glassg")                      # its wider west end
	for i in 9:
		k.box(-46 + i * 6.2, top, -7, 0.3, 4.1, 0.3, "rn_paint_w", false)
	k.cyl(18, top, 8, 7.6, 7.6, 1.2, "rn_paint_w", 8)                       # octagonal dome
	k.cyl(18, top + 1.2, 8, 0.4, 7.4, 5.0, "rn_glassg", 8)
	k.cyl(18, top + 6.2, 8, 0.05, 0.4, 1.6, "rn_paint_w", 8)
	_rv(k, 16.2, 19.8, 15, 79, top, 1.8, "rn_glassg")                    # glazed spine running south
	_rv(k, 41, 55, 73, 87, top, 5.5, "rn_glassg")                        # glazed gable over the south entrance
	for j in [-7.0, 0.0, 7.0]:
		k.box(48 + j, hs, 86.5, 0.35, top - hs + (5.5 if j == 0.0 else 0.0), 0.35, "rn_paint_w", false)
	k.box(48, hs + 4.4, 86.5, 18.0, 1.7, 0.3, "rn_paint_w", false)         # fascia sign band (blank)
	k.box(48, hs + 4.3, 86.55, 18.0, 0.14, 0.34, "rn_green", false)
	k.box(48, hs + 0.1, 86.2, 13.0, 4.0, 0.2, "glass", false)            # glazed doors
	_hip(k, 51, 105, -31, 10, top, 3.5, "rn_tile_dark", 0.5)             # brown tiled roofs
	_hip(k, -3, 53, 31, 64, top, 3.5, "rn_tile_dark", 0.4)
	_hip(k, -25, 38, 67, 85, top, 3.0, "rn_tile_dark", 0.5)
	_hip(k, -98, -48, -61, 28, top, 3.5, "rn_tile_dark", 0.55)           # west anchor store: hipped surround
	return _done(k, "Hempstead Valley Shopping Centre", 1400.0)


## St Peter's, Bredhurst: small flint church, steep red-tiled roof, stone bellcote on the west gable.
static func _bredhurst_church() -> Node3D:
	var k := _kit(Vector2(3521.8, 6649.4), Vector2(0.999, 0.043), 135.5)
	_hall(k, 0, 23.2, 0, 7.5, 5.0, 5.0, "rn_flint", "rn_tile")
	_hall_v(k, 14.2, 22.8, 7.5, 14.6, 4.0, 3.6, "rn_flint", "rn_tile")
	_bx(k, -0.1, 0.7, 9.3, 12.0, 3.0, 4.5, "rn_dress")
	k.box(0.3, 10.2, 3.75, 0.9, 0.9, 0.5, "dark", false)
	_rv(k, -0.2, 0.8, 2.9, 4.6, 12.0, 0.8, "rn_dress")
	_wins(k, 2.5, 13, -0.02, 1.8, 3, 2.4)
	_win_end(k, -0.05, 3.75, 2.0, 1.6, 3.4)
	_win_end(k, 23.25, 3.75, 2.0, 2.0, 3.4)
	return _done(k, "St Peters Bredhurst")


# ---------------------------------------------------------------- Hoo Peninsula

## Hoo St Werburgh: ragstone church with battlemented aisles, a west tower with corner stair turret and the
## tall slender shingled spire that marks Hoo from the whole estuary.
static func _hoo_church() -> Node3D:
	var k := _kit(Vector2(2319.8, -3043.9), Vector2(0.939, -0.344), 12.3)
	var th := 17.0
	_tower(k, 0, 6.6, -13.8, -7.2, th, "rn_rag_pale")
	k.cyl(-0.5, -1, -12.6, 1.4, 1.4, th + 3.0, "rn_rag_pale", 8)                 # stair turret
	_spire(k, 3.3, th, -10.5, 4.9, 19.5, "rn_shingle", 8)                # set back inside the parapet
	for bv in [-12.9, -8.1]:
		_butt(k, 0.0, bv, -1.0, 0.0, 10.0, "rn_rag_pale", 1.0, 1.3)
	for bv in [-12.0, -5.1]:
		_butt(k, 33.0, bv, 1.0, 0.0, 4.8, "rn_rag")                  # east end
	k.cyl(3.3, th + 19.4, -10.5, 0.04, 0.06, 1.6, "lead")
	_bx(k, 6.6, 22, -1.2, 9.4, -13.8, -7.2, "rn_rag", true)                 # nave with clerestory
	_ru(k, 6.6, 22, -13.8, -7.2, 9.4, 1.5, "lead", "rn_rag")
	for s in [-1.0, 1.0]:
		var vo: float = -10.5 + s * 10.5                                        # outer wall of each aisle
		var vi: float = -10.5 + s * 3.3
		_bx(k, 0, 22, -1.2, 5.6, minf(vo, vi), maxf(vo, vi), "rn_rag", true)
		k.merlons(0.5, vo - s * 0.45, 21.5, vo - s * 0.45, 5.6, "rn_rag")
		if s < 0:
			_slope(k, 6.6, 22, vo + 0.6, 5.7, vi, 7.0, "lead")
		else:
			_slope(k, 6.6, 22, vi, 7.0, vo - 0.6, 5.7, "lead")
		_wins(k, 2, 21, vo + s * 0.02, 1.6, 4, 2.6)
		_wins(k, 8, 21, vi + s * 0.02, 7.3, 4, 1.4)
	_hall(k, 22, 33, -12.5, -4.6, 6.0, 4.0, "rn_rag", "rn_tile")            # chancel
	_win_end(k, 33.05, -8.55, 2.2, 2.6, 3.6)
	_hall_v(k, 7.3, 13.1, 0, 4.4, 3.0, 2.0, "rn_rag", "rn_tile")            # south porch
	k.box(10.2, 0, 4.45, 1.5, 2.4, 0.14, "dark", false)
	_hall_v(k, 9.2, 15.4, -25, -21, 3.0, 2.0, "rn_rag", "rn_tile")          # north vestry
	k.box(-0.05, 0, -10.5, 0.16, 3.0, 1.7, "dark", false)                 # west door
	_win_end(k, -0.05, -10.5, 4.6, 2.0, 3.4)
	return _done(k, "Hoo St Werburgh Church", 4000.0)


## The Five Bells, Hoo: white-rendered two-storey pub with a black plinth.
static func _five_bells() -> Node3D:
	var ring := [Vector2(2316.0, -3362.1), Vector2(2321.2, -3351.2), Vector2(2338.4, -3359.2), Vector2(2336.7, -3362.9), Vector2(2335.8, -3362.4), Vector2(2332.3, -3369.7)]
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 13.2)
	_band(k, ring, 0.0, 0.7, 0.3, "rn_black")
	_band(k, ring, 0.7, 4.9, 0.24, "rn_render")
	_band(k, ring, 2.9, 0.14, 0.3, "rn_black")
	return _done(k, "The Five Bells Hoo")


## Amazon LCY8, Kingsnorth: a very large pale grey fulfilment shed with a dark base band, a lower dark
## office range across the north-west end and rows of dock doors down both long sides.
static func _amazon() -> Node3D:
	var c := Vector2(5923.85, -4830.1)
	var k := _kit(c, Vector2(0.520, 0.854), Terrain.height(c.x, c.y))
	var H := 20.0
	_bx(k, -90.5, 112.5, -1.5, H, -67.5, 67.5, "rn_shed", true)
	_bx(k, -112.5, -90.5, -1.5, 13.0, -67.5, 67.5, "rn_charcoal", true)
	k.box(-112.6, 3.0, 0, 0.2, 1.6, 120, "glass", false)                 # office glazing bands
	k.box(-112.6, 7.5, 0, 0.2, 1.6, 120, "glass", false)
	for s in [-1.0, 1.0]:
		k.box(11, 0, s * 67.6, 203, 5.0, 0.3, "rn_charcoal", false)
		k.box(11, H - 1.2, s * 67.6, 203, 1.2, 0.3, "rn_charcoal", false)
		for i in 30:
			k.box(-62 + i * 5.6, 1.2, s * 67.8, 3.0, 3.2, 0.2, "rn_paint_w", false)
	k.box(112.6, 0, 0, 0.3, 5.0, 135, "rn_charcoal", false)
	k.box(112.6, H - 1.2, 0, 0.3, 1.2, 135, "rn_charcoal", false)
	for i in 16:
		k.box(112.8, 1.2, -42 + i * 5.6, 0.2, 3.2, 3.0, "rn_paint_w", false)
	for i in 7:                                                          # rooftop plant
		k.box(-70 + i * 28, H, 0, 6, 1.6, 4, "steel", false)
	return _done(k, "Amazon LCY8", 3000.0)


## St Margaret, High Halstow: ragstone nave and aisles, short west tower finished in red brick under a pyramid cap.
static func _high_halstow_church() -> Node3D:
	var k := _kit(Vector2(2063.2, -6474.4), Vector2(0.965, -0.263), 59.3)
	_hall(k, 1.9, 19.8, 5, 11, 6.0, 3.0, "rn_flint", "rn_tile")
	_bx(k, 1.9, 21.7, -1.2, 3.5, 0, 5, "rn_flint", true)
	_slope(k, 1.9, 21.7, -0.3, 3.5, 5, 5.6, "rn_tile")
	_bx(k, 1.9, 19.8, -1.2, 3.5, 11, 15.9, "rn_flint", true)
	_slope(k, 1.9, 19.8, 11, 5.6, 16.2, 3.5, "rn_tile")
	_hall(k, 19.8, 25.1, 3.5, 9.5, 5.0, 2.8, "rn_flint", "rn_tile")
	_bx(k, -1.45, 3.4, -1.2, 6.5, 5.4, 10.6, "rn_flint", true)                # tower: stone below, brick above
	_bx(k, -1.45, 3.4, 6.5, 10.5, 5.4, 10.6, "rn_brick_old")
	for bv in [5.5, 10.5]:
		k.box(-1.7, -1.0, bv, 1.3, 9.5, 1.3, "rn_brick_old", false)             # red-brick corner buttresses
		k.box(-1.7, 8.5, bv, 1.4, 0.14, 1.4, "rn_dress", false)
	k.box(0.98, 6.4, 8.0, 5.1, 0.25, 5.45, "rn_dress", false)
	k.box(0.98, 10.3, 8.0, 5.2, 0.25, 5.55, "rn_dress", false)
	for s in [-1.0, 1.0]:
		k.box(0.98, 8.0, 8.0 + s * 2.63, 0.9, 1.6, 0.14, "dark", false)
	k.box(-1.48, 8.0, 8.0, 0.14, 1.6, 0.9, "dark", false)
	_hip(k, -1.75, 3.7, 5.1, 10.9, 10.5, 3.2, "rn_tile_dark")
	_hall_v(k, 3.4, 9.1, 15.9, 17.9, 2.6, 1.6, "rn_flint", "rn_tile")         # south porch
	_wins(k, 3, 19, -0.02, 1.2, 3, 1.8)
	_win_end(k, 25.15, 6.5, 1.8, 2.2, 3.0)
	return _done(k, "St Margaret High Halstow")


## St Helen's, Cliffe: the walls are banded in black flint and pale ragstone; battlemented west tower with a
## blue clock, battlemented aisles and two-storey south porch, transepts, red-tiled nave and chancel.
static func _cliffe_church() -> Node3D:
	var k := _kit(Vector2(-2250, -7958), Vector2.RIGHT, 14.9)
	var m := "rn_stripe"
	_tower(k, -23.4, -16.4, -3.8, 3.8, 20.0, "rn_flint_dark", true, true)   # flint tower, ashlar quoins
	_hip(k, -22.4, -17.4, -2.8, 2.8, 20.0, 2.0, "rn_tile_dark")           # low cap behind the battlements
	k.cyl(-16.9, -1, 4.7, 1.25, 1.25, 14.5, "rn_flint_dark", 8)            # stair turret with a stone cone
	k.cyl(-16.9, 13.5, 4.7, 0.05, 1.4, 2.4, "rn_rag_pale", 8)
	for bv in [-3.1, 3.1]:
		_butt(k, -23.4, bv, -1.0, 0.0, 11.0, "rn_flint_dark", 1.0, 1.3)
	_hall(k, -16.4, 3, -4.2, 4.1, 8.0, 3.4, m, "rn_tile_brown")
	_bx(k, -18, 3, -1.2, 5.6, -10.3, -4.2, m, true)                      # north aisle
	k.merlons(-17.5, -9.85, 2.5, -9.85, 5.6, m)
	_bx(k, -18, 3, -1.2, 5.6, 4.1, 8.7, m, true)                         # south aisle
	k.merlons(-17.5, 8.25, 2.5, 8.25, 5.6, m)
	_hall_v(k, 3, 10, -13, 11.2, 7.5, 3.5, m, "rn_tile_brown")                 # transepts
	_hall(k, 10, 25.6, -4.2, 4.1, 7.0, 3.5, m, "rn_tile_brown")          # chancel
	_bx(k, -10.6, -5.6, -1.2, 6.2, 8.7, 15.6, m, true)                   # two-storey south porch
	k.merlons(-10.2, 15.2, -6.0, 15.2, 6.2, m)
	k.box(-8.1, 0, 15.65, 1.7, 2.6, 0.14, "dark", false)
	for a in [[-19.9, 3.9, Vector3.RIGHT], [-23.5, 0.0, Vector3.BACK]]:  # clock faces: south and west
		k.cyl(a[0], 12.6, a[1], 1.15, 1.15, 0.2, "clock", 20)
		k.root.get_child(-1).basis = k.basis() * Basis(a[2], PI * 0.5)
	_wins(k, -16, 2, 8.72, 1.6, 4, 2.6)
	_wins(k, -16, 2, -10.32, 1.6, 4, 2.6)
	_wins(k, 11, 25, 4.12, 2.2, 3, 3.2)
	_win_end(k, 25.65, 0, 2.4, 3.0, 4.2)
	_win_end(k, -23.45, 0, 3.6, 2.0, 3.6)
	return _done(k, "St Helens Cliffe", 1500.0)


## St James, Grain: long low nave under one red-tiled roof with a squat battlemented west tower hardly
## higher than the ridge, and a south porch.
static func _grain_church() -> Node3D:
	var k := _kit(Vector2(12993.3, -7584.7), Vector2(0.977, 0.212), 12.3)
	_hall(k, 5.3, 33.6, -3.7, 4.9, 6.2, 3.5, "rn_flint", "rn_tile_dark")
	_tower(k, 0, 5.3, -0.4, 4.9, 10.6, "rn_rag_pale")
	for bu in [16.0, 20.0, 24.0, 28.0, 32.0]:
		k.box(bu, -1.0, 5.25, 0.8, 4.2, 0.7, "rn_brick_old", false)            # red-brick buttresses
		k.box(bu, 3.2, 5.25, 0.9, 0.14, 0.8, "rn_dress", false)
	_hall_v(k, 10.8, 14.3, 4.9, 9.0, 2.6, 1.6, "rn_flint", "rn_tile_dark")
	k.box(12.55, 0, 9.05, 1.3, 2.1, 0.14, "dark", false)
	_wins(k, 16, 32, 4.92, 1.8, 4, 2.6)
	_wins(k, 7, 32, -3.72, 1.8, 5, 2.6)
	_win_end(k, 33.65, 0.6, 2.0, 2.4, 3.4)
	return _done(k, "St James Grain")


## Grain Tower: the oval granite gun tower on the mudflats off Grain, with the concrete wartime works on
## top and the barrack block on stilts beside it.
static func _grain_tower() -> Node3D:
	var k := _kit(Vector2(13975.0, -6799.0), Vector2.RIGHT, -6.0)
	_scyl(k, 0, -1, 0, 10.0, 14.5, "rn_granite", 20)
	k.cyl(0, 13.5, 0, 10.3, 10.3, 0.6, "rn_conc", 20)
	k.box(-1, 14.1, 0, 11, 3.6, 8, "rn_conc", false)
	k.box(2, 17.7, 1, 4.5, 3.4, 4.5, "rn_conc", false)
	k.box(2, 21.1, 1, 5.2, 0.3, 5.2, "rn_conc", false)
	k.box(-1, 15.3, -4.05, 6.0, 1.0, 0.12, "dark", false)
	for su in [-1.0, 1.0]:
		for sv in [-1.0, 1.0]:
			k.box(-16.5 + su * 4.0, -1, -7.5 + sv * 4.8, 0.6, 10.5, 0.6, "rn_conc")
	k.box(-16.5, 9.2, -7.5, 9.6, 6.0, 11.2, "rn_brick_brown", false)
	k.box(-16.5, 15.2, -7.5, 10.0, 0.3, 11.6, "rn_conc", false)
	k.box(-10.5, 9.4, -4.5, 4.0, 0.3, 2.0, "rn_conc", false)             # bridge to the tower
	for j in 4:
		k.box(-21.35, 11.2, -11.4 + j * 2.6, 0.12, 1.4, 1.0, "dark", false)
	return _done(k, "Grain Tower", 2500.0)


## All Saints, Allhallows: no tower - a stone nave with lean-to aisles and a small weatherboarded bell turret
## with a pyramid cap riding the west end of the ridge.
static func _allhallows_church() -> Node3D:
	var k := _kit(Vector2(7760.3, -8533.5), Vector2(0.995, 0.103), 21.8)
	_hall(k, 0, 15, 3.3, 10.3, 7.0, 2.7, "rn_rag", "rn_slate")
	_bx(k, 0, 15, -1.2, 3.5, 0, 3.3, "rn_rag", true)
	_slope(k, 0, 15, -0.3, 3.5, 3.3, 5.4, "rn_slate")
	_bx(k, 0, 15.6, -1.2, 3.5, 10.3, 13.6, "rn_rag", true)
	_slope(k, 0, 15.6, 10.3, 5.4, 13.9, 3.5, "rn_slate")
	_hall(k, 15, 25, 3.0, 11.1, 5.0, 3.0, "rn_rag", "rn_tile")
	k.box(1.9, 8.6, 6.8, 2.3, 2.6, 2.3, "rn_board", false)
	for s in [-1.0, 1.0]:
		k.box(1.9, 9.5, 6.8 + s * 1.17, 0.8, 1.0, 0.1, "dark", false)
		k.box(1.9 + s * 1.17, 9.5, 6.8, 0.1, 1.0, 0.8, "dark", false)
	_spire(k, 1.9, 11.2, 6.8, 2.8, 2.4, "rn_shingle", 4)
	_wins(k, 8, 14, 13.62, 1.2, 2, 1.7)
	_wins(k, 2, 14, 10.32, 5.6, 3, 0.9)                                  # clerestory
	_hall_v(k, 2.6, 6.2, 13.6, 16.6, 2.4, 1.5, "rn_rag", "rn_slate")       # south porch
	k.box(4.4, 0, 16.65, 1.3, 2.1, 0.14, "dark", false)
	_wins(k, 2, 14, -0.02, 1.2, 3, 1.7)
	_win_end(k, 25.05, 7.05, 1.8, 2.2, 3.0)
	_win_end(k, -0.05, 6.8, 2.2, 1.8, 3.4)
	return _done(k, "All Saints Allhallows")


## St Peter & St Paul, Stoke: one great red-tiled roof sweeping low over nave and aisles, and a squat
## unfinished west tower with no battlements, barely as high as the ridge.
static func _stoke_church() -> Node3D:
	var k := _kit(Vector2(6417.1, -6119.3), Vector2(0.9975, -0.070), 16.4)
	_hall(k, 0, 18.5, 0, 17.2, 3.6, 5.2, "rn_rag", "rn_tile_brown")
	_hall(k, 18.5, 25.3, 3.5, 12.8, 4.0, 3.5, "rn_rag", "rn_tile_brown")
	_bx(k, -4.7, 0.2, -1.2, 9.4, 3.6, 11.0, "rn_rag", true)
	k.box(-2.25, 9.4, 7.3, 5.2, 0.25, 7.7, "rn_dress", false)
	for bv in [4.3, 10.3]:
		_butt(k, -4.7, bv, -1.0, 0.0, 6.5, "rn_rag", 1.1, 1.4)             # stepped west buttresses
	_hip(k, -4.6, 0.1, 3.7, 10.9, 9.65, 0.9, "rn_tile_dark")
	for s in [-1.0, 1.0]:
		k.box(-2.25, 6.6, 7.3 + s * 3.73, 0.9, 1.6, 0.14, "dark", false)
	k.box(-4.73, 6.6, 7.3, 0.14, 1.6, 0.9, "dark", false)
	k.box(-4.73, 0, 7.3, 0.14, 2.6, 1.5, "dark", false)
	_win_end(k, -4.75, 7.3, 3.2, 1.6, 2.4)
	_win_end(k, 25.35, 8.15, 1.6, 2.2, 3.0)
	_wins(k, 2, 17, 17.22, 1.0, 3, 1.8)
	return _done(k, "St Peter and St Paul Stoke")


## Isle of Grain LNG tank: a concrete drum under a shallow dome. The four big ones (T351-T354, about 92 m
## across and 50 m high) are buff concrete on a darker base; the four older ones are smaller and white.
static func _tank(nm: String, c: Vector2, r: float, ground: float, hw: float, hr: float, big: bool) -> Node3D:
	var k := _kit(c, Vector2.RIGHT, ground)
	var wall := "rn_cream" if big else "rn_tank_paint"
	_scyl(k, 0, -1.0, 0, r, hw + 1.0, wall, 32)
	var d := hr - hw
	k.cyl(0, hw, 0, r * 0.45, r * 0.985, d * 0.72, "rn_dome", 32)
	k.cyl(0, hw + d * 0.72, 0, 0.5, r * 0.45, d * 0.28, "rn_dome", 32)
	k.cyl(0, hw - 0.5, 0, r + 0.25, r + 0.25, 0.7, "rn_dome", 32)        # ring beam
	if big:
		k.cyl(0, 0, 0, r + 0.2, r + 0.2, 5.5, "rn_tankbase", 32)
		k.cyl(0, hr, 0, 3.0, 3.0, 2.2, "steel", 12)                       # pump platform on the crown
	k.box(r + 2.2, 0, 0, 3.6, hw + 2.5, 3.6, "steel", false)             # stair tower
	k.box(r * 0.5 + 1.1, hw + d * 0.6, 0, r, 0.3, 1.4, "steel", false)   # walkway to the crown
	return _done(k, nm, 6000.0)
