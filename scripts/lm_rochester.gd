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
]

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
			out.append(func(): return _guildhall_ship())
			out.append(func(): return _royal_crown())
			out.append(func(): return _guildhall_front())
			out.append(func(): return _corn_exchange())
		"-2_0":
			out.append(func(): return _station())
			out.append(func(): return _six_poor_travellers())
			out.append(func(): return _college_gate())
			out.append(func(): return _st_nicholas())
			out.append(func(): return _restoration_house())
			out.append(func(): return _golden_lion())
			out.append(func(): return _baptist_church())
			out.append(func(): return _kings_head())
			out.append(func(): return _casino_rooms())
			out.append(func(): return _ye_arrow())
			out.append(func(): return _travelodge())
			out.append(func(): return _dickens_chalet())
		"-3_0":
			out.append(func(): return _st_margarets())
			out.append(func(): return _fort_clarence())
			out.append(func(): return _esplanade_wall())
		"-4_1":
			out.append(func(): return _st_matthews())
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


## The Six Poor Travellers' House (Watts Charity): pale stone front with three gables.
static func _six_poor_travellers() -> Node3D:
	var k := _front(Vector2(-1752.3, 150.6), Vector2(-1757.3, 143.0), Vector2(-1760.6, 149.5), 6.2)
	var L := 9.1
	var top := 9.0
	k.box(0, -0.4, 0.05, L, top + 0.4, 0.5, "portland", false)
	k.box(0, 3.15, 0.3, L, 0.16, 0.12, "caen", false)
	k.box(0, 5.9, 0.3, L, 0.16, 0.12, "caen", false)
	for i in 3:
		var u := (i - 1) * 3.0
		var gh := 2.9 if i == 1 else 2.1
		for h: float in [3.9, 6.5]:
			_win(k, u, h, 0.3, 1.5, 1.15, "caen")
			k.box(u, h, 0.4, 0.1, 1.15, 0.06, "caen", false)
		if i != 1:
			_win(k, u, 1.2, 0.3, 1.5, 1.3, "caen")
			k.box(u, 1.2, 0.4, 0.1, 1.3, 0.06, "caen", false)
		_gable(k, u, top - 0.05, 0.05, 3.03, gh, 0.5, "portland")
		_roof_v(k, u, top - 0.05, -1.7, 3.0, gh - 0.1, 3.4, "slate")
	k.box(0, 0, 0.3, 1.7, 2.6, 0.14, "caen", false)
	k.box(0, 0, 0.36, 1.15, 2.2, 0.1, "rx_door", false)
	k.box(0, top + 0.5, 0.33, 0.8, 0.8, 0.08, "caen", false)             # the charity's plaque
	for s: float in [-1.0, 1.0]:
		k.box(s * 1.5, top, -1.9, 0.9, 3.4, 0.7, "rx_rbrick", false)
	return Landmarks._batch(k, "Six Poor Travellers House")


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


## St Nicholas, the parish church beside the cathedral: flint and ragstone, tiled gables, a low
## battlemented north-west tower with a white cupola. +u is the west front on College Yard.
static func _st_nicholas() -> Node3D:
	var k := _kit(Vector2(-1844.37, 65.92), Vector2(-0.6436, -0.7654), 7.2)
	k.box(3.35, 0, 0, 22.7, 7.8, 20.8, "rag")
	k.box(-11.4, 0, -0.1, 6.8, 7.0, 14.0, "rag")
	k.roof(3.35, 7.8, 0.4, 23.1, 4.0, 10.2, "rx_tile")
	k.roof(3.35, 7.8, -7.55, 23.1, 2.3, 5.9, "rx_tile")
	k.roof(0.5, 7.8, 7.95, 17.0, 2.3, 5.1, "rx_tile")
	k.roof(-11.4, 7.0, -0.1, 7.2, 3.0, 14.4, "rx_tile")
	_gable_u(k, 14.78, 7.8, 0.4, 10.2, 4.0, 0.2, "rag")
	_gable_u(k, 14.78, 7.8, -7.55, 5.9, 2.3, 0.2, "rag")
	var tu := 11.9
	var tv := 7.6
	var th := 14.5
	k.box(tu, 0, tv, 5.6, th, 5.6, "rag")
	k.box(tu, th - 0.5, tv, 5.9, 0.3, 5.9, "caen", false)
	_crown(k, tu, tv, 2.45, th, "rag")
	k.box(tu, th, tv, 1.7, 1.6, 1.7, "rx_paint", false)
	k.cyl(tu, th + 1.6, tv, 0.05, 1.25, 1.2, "lead")
	k.cyl(tu, th + 2.8, tv, 0.03, 0.03, 1.4, "dark")
	_win_u(k, 14.7, 2.2, 0.4, 3.8, 4.4, "caen")
	_gable_u(k, 14.76, 6.6, 0.4, 3.8, 1.5, 0.12, "caen", 4)
	_win_u(k, 14.7, 2.2, -7.5, 2.6, 3.4, "caen")
	_gable_u(k, 14.76, 5.6, -7.5, 2.6, 1.1, 0.12, "caen", 4)
	k.box(tu + 2.83, 0, tv, 0.1, 2.5, 1.5, "rx_door", false)
	for s: float in [-1.0, 1.0]:
		k.box(tu + s * 2.83, 10.6, tv, 0.1, 1.9, 1.0, "dark", false)
		k.box(tu, 10.6, tv + s * 2.83, 1.0, 1.9, 0.1, "dark", false)
	for i in 4:
		_win(k, -4.6 + i * 5.0, 2.2, -10.4, 2.0, 3.6, "caen", -1.0)
	for i in 3:
		_win(k, -4.6 + i * 4.4, 2.2, 10.4, 2.0, 3.6, "caen")
	_win_u(k, -14.8, 2.0, -0.1, 3.0, 3.8, "caen", -1.0)
	return Landmarks._batch(k, "St Nicholas Church")


## Restoration House, Crow Lane: red-brick E-plan front. Tiled roofs, gabled wings, the shaped gable
## of the porch bay and tall stacks, added to the mapped block. +v faces Crow Lane.
static func _restoration_house() -> Node3D:
	var k := _kit(Vector2(-1777.11, 414.44), Vector2(-0.4704, 0.8825), 10.7)
	var top := 11.8
	k.roof(0, top, -4.4, 27.9, 3.2, 10.2, "rx_tile")
	_roof_v(k, -10.6, top, 0.0, 6.6, 3.0, 19.0, "rx_tile")
	_roof_v(k, 10.9, top, -0.95, 6.2, 3.0, 17.1, "rx_tile")
	k.box(-10.6, -0.4, 9.2, 6.3, top + 0.4, 0.6, "rx_gbrick", false)
	_gable(k, -10.6, top, 9.2, 6.3, 3.1, 0.6, "rx_gbrick")
	k.box(10.9, -0.4, 7.3, 5.9, top + 0.4, 0.6, "rx_gbrick", false)
	_gable(k, 10.9, top, 7.3, 5.9, 3.1, 0.6, "rx_gbrick")
	k.box(0.2, -0.4, 1.0, 15.5, top + 0.4, 0.6, "rx_gbrick", false)
	for h: float in [1.2, 4.7, 8.2]:
		_win(k, -10.6, h, 9.5, 1.6, 2.1, "rx_paint")
		_win(k, 10.9, h, 7.6, 1.6, 2.1, "rx_paint")
		for u: float in [-5.6, 3.2, 6.1]:
			_win(k, u, h, 1.3, 1.3, 2.0, "rx_paint")
	k.box(-1.35, -0.4, 2.2, 4.6, top + 1.6, 1.9, "rx_gbrick", false)       # porch bay
	k.box(-1.35, top + 1.0, 2.3, 5.0, 0.25, 2.2, "portland", false)
	_gable(k, -1.35, top + 1.2, 2.85, 4.6, 2.5, 0.6, "rx_gbrick", 5)
	_win(k, -1.35, 4.5, 3.15, 1.7, 2.6, "rx_paint")
	_win(k, -1.35, 8.5, 3.15, 1.7, 2.2, "rx_paint")
	k.box(-1.35, 0, 3.2, 1.5, 2.5, 0.1, "rx_door", false)
	for c: Vector2 in [Vector2(-10.6, -2.0), Vector2(10.9, -2.5), Vector2(-4.5, -6.5), Vector2(5.0, -6.5)]:
		k.box(c.x, top + 0.4, c.y, 1.3, 5.0, 1.3, "rx_gbrick", false)
		k.box(c.x, top + 5.4, c.y, 1.5, 0.2, 1.5, "portland", false)
	return Landmarks._batch(k, "Restoration House")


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


## Fort Clarence (1812): a brown-brick gun tower with round corner turrets and a stone corbel band
## under the battlements; now flats, with a glazed barrel roof.
static func _fort_clarence() -> Node3D:
	var k := _kit(Vector2(-2248.99, 932.62), Vector2(0.2833, -0.9590), 43.5)
	var H := 14.0
	k.box(3.2, 0, 0.2, 13.2, H, 18.0, "rx_bbrick")
	k.box(-6.3, 0, 0, 6.6, H, 13.0, "rx_bbrick")
	for c: Vector2 in [Vector2(9.4, -6.6), Vector2(9.6, 6.9), Vector2(-5.2, -8.9), Vector2(-5.5, 8.9)]:
		k.cyl(c.x, 0, c.y, 2.3, 2.5, 16.4, "rx_bbrick", 14)
		k.cyl(c.x, 12.2, c.y, 2.6, 2.6, 0.35, "portland", 14)
		k.cyl(c.x, 16.4, c.y, 2.45, 2.45, 0.3, "portland", 14)
	k.box(3.2, 12.1, 0.2, 13.7, 0.5, 18.5, "portland", false)
	k.merlons(-2.6, -8.3, 9.0, -8.3, H, "rx_bbrick")
	k.merlons(-2.6, 8.7, 9.0, 8.7, H, "rx_bbrick")
	k.merlons(9.3, -4.0, 9.3, 4.4, H, "rx_bbrick")
	k.merlons(-9.1, -5.5, -9.1, 5.5, H, "rx_bbrick")
	k.box(2.0, H, 0.2, 9.4, 0.4, 12.6, "lead", false)
	k.cyl(2.0, H - 8.2, 0.2, 4.2, 4.2, 12.0, "glass", 20)                   # barrel roof, lying along v
	_rot(k, Basis(Vector3.RIGHT, PI * 0.5))
	for h: float in [2.6, 6.0, 9.3]:
		for d: float in [-2.7, 0.0, 2.7]:
			if h > 3.0 or d != 0.0:
				_win_u(k, 9.8, h, 0.2 + d, 1.1, 1.9, "portland")
			_win(k, 3.4 + d, h, 9.2, 1.1, 1.9, "portland")
			_win(k, 3.4 + d, h, -8.8, 1.1, 1.9, "portland", -1.0)
	k.box(9.85, 0, 0.2, 0.1, 2.5, 1.4, "rx_blue", false)
	return Landmarks._batch(k, "Fort Clarence")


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

## The gilded ship weather vane on the Guildhall's cupola (the cupola itself is in landmarks.gd; its
## finial ends about 21.4 m above the kit base).
static func _guildhall_ship() -> Node3D:
	var k := _kit(Vector2(-1876.47, -99.35), Vector2(0.8554, -0.5180), 6.5)
	var h := 21.2
	k.box(0, h, 0, 1.5, 0.28, 0.36, "rx_gold", false)             # hull
	k.box(0.75, h + 0.2, 0, 0.35, 0.3, 0.3, "rx_gold", false)     # stern castle
	k.box(-0.95, h + 0.22, 0, 0.6, 0.05, 0.05, "rx_gold", false)  # bowsprit
	for i in 3:
		var u := (i - 1) * 0.48
		var mh := 1.5 if i == 1 else 1.2
		k.box(u, h + 0.28, 0, 0.05, mh, 0.05, "rx_gold", false)
		k.box(u, h + 0.5, 0, 0.04, 0.34, 0.5, "rx_gold", false)
		k.box(u, h + 0.95, 0, 0.04, 0.28, 0.4, "rx_gold", false)
	return Landmarks._batch(k, "Guildhall Weather Vane")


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

# ---------------------------------------------------------------------------------------- Eastgate House

## A bar in the v-height plane from (v0, h0) to (v1, h1), on a wall that runs along v.
static func _bar_v(k: Landmarks.Kit, u: float, v0: float, h0: float, v1: float, h1: float, th: float, wd: float, m: String) -> void:
	var dv := v1 - v0
	var dh := h1 - h0
	k.box(u, (h0 + h1) * 0.5 - th * 0.5, (v0 + v1) * 0.5, wd, th, sqrt(dv * dv + dh * dh), m, false)
	_rot(k, Basis(Vector3.RIGHT, -atan2(dh, dv)))


## Leaded mullioned window in a black timber frame, on a wall face at `v` looking towards +v (out = 1) or -v.
static func _lwin(k: Landmarks.Kit, u: float, h: float, v: float, w: float, ht: float, out := 1.0) -> void:
	k.box(u, h, v + out * 0.05, w, ht, 0.12, "eg_timber", false)
	k.box(u, h + 0.1, v + out * 0.1, w - 0.2, ht - 0.2, 0.06, "eg_lead", false)
	var n := maxi(1, int(round(w / 0.55)))
	for i in range(1, n):
		k.box(u - w * 0.5 + w * i / n, h + 0.1, v + out * 0.13, 0.07, ht - 0.2, 0.05, "eg_timber", false)
	if ht > 1.25:
		k.box(u, h + ht * 0.55, v + out * 0.13, w - 0.2, 0.07, 0.05, "eg_timber", false)


## The same on a wall face at `u`.
static func _lwin_u(k: Landmarks.Kit, u: float, h: float, v: float, w: float, ht: float, out := 1.0) -> void:
	k.box(u + out * 0.05, h, v, 0.12, ht, w, "eg_timber", false)
	k.box(u + out * 0.1, h + 0.1, v, 0.06, ht - 0.2, w - 0.2, "eg_lead", false)
	var n := maxi(1, int(round(w / 0.55)))
	for i in range(1, n):
		k.box(u + out * 0.13, h + 0.1, v - w * 0.5 + w * i / n, 0.05, ht - 0.2, 0.07, "eg_timber", false)
	if ht > 1.25:
		k.box(u + out * 0.13, h + ht * 0.55, v, 0.05, 0.07, w - 0.2, "eg_timber", false)


## A tall brick chimney stack with oversailing courses and a pair of pots.
static func _eg_stack(k: Landmarks.Kit, u: float, v: float, h0: float, h1: float, su := 1.2, sv := 1.2) -> void:
	k.box(u, h0, v, su, h1 - h0, sv, "eg_brick", false)
	k.box(u, h1 - 1.0, v, su + 0.16, 0.16, sv + 0.16, "eg_brick", false)
	k.box(u, h1 - 0.25, v, su + 0.2, 0.25, sv + 0.2, "eg_brick", false)
	for e: float in [-0.28, 0.28]:
		k.cyl(u + e * su / 1.2, h1, v, 0.15, 0.19, 0.65, "eg_pot", 8)


## One jettied timber-framed bay of the High Street front: brick ground floor with a long mullioned
## window, two overhanging storeys of black framing and white plaster each with an oriel, and a gable
## with bargeboards. Nothing below 5.5 m stands more than 0.8 m out from the wall.
static func _eg_bay(k: Landmarks.Kit, uc: float) -> void:
	var W := 4.5
	_lwin(k, uc, 1.35, 0.0, 3.7, 1.35)
	k.box(uc, 0.95, 0.1, 3.9, 0.14, 0.24, "caen", false)                       # stone sill
	# first floor
	k.box(uc, 3.0, 0.15, W, 0.32, 0.8, "eg_timber", false)                     # bressumer
	k.box(uc, 3.32, 0.1, W - 0.1, 2.5, 0.7, "eg_plaster", false)
	# second floor, jettied again
	k.box(uc, 5.82, 0.4, W, 0.3, 1.1, "eg_timber", false)
	k.box(uc, 6.12, 0.35, W - 0.1, 2.3, 1.0, "eg_plaster", false)
	k.box(uc, 8.42, 0.4, W + 0.1, 0.24, 1.2, "eg_timber", false)               # tie beam under the gable
	for e: float in [-1.0, 1.0]:
		k.box(uc + e * (W * 0.5 - 0.13), 3.32, 0.47, 0.24, 2.5, 0.08, "eg_timber", false)     # corner posts
		k.box(uc + e * (W * 0.5 - 0.13), 6.12, 0.87, 0.24, 2.3, 0.08, "eg_timber", false)
		k.box(uc + e * 1.5, 3.32, 0.47, 0.15, 2.5, 0.06, "eg_timber", false)                  # studs by the oriels
		k.box(uc + e * 1.25, 6.12, 0.87, 0.15, 2.3, 0.06, "eg_timber", false)
		_bar(k, uc + e * 2.05, 5.75, uc + e * 1.55, 3.4, 0.47, 0.15, 0.06, "eg_timber")       # braces
		_bar(k, uc + e * 2.05, 8.35, uc + e * 1.3, 6.2, 0.87, 0.15, 0.06, "eg_timber")
		k.box(uc + e * 1.85, 6.12, 0.36, 0.1, 2.3, 1.02, "eg_timber", false)                  # cheek framing
		_bar(k, uc + e * 2.45, 8.62, uc, 11.6, 1.03, 0.3, 0.1, "eg_timber")                   # bargeboards
		k.box(uc + e * 0.9, 2.7, 0.3, 0.16, 0.34, 0.5, "eg_timber", false)                    # jetty brackets
	# oriels: shallow on the first floor, deeper on the second
	k.box(uc, 3.95, 0.6, 2.8, 1.5, 0.3, "eg_timber", false)
	k.box(uc, 4.07, 0.76, 2.6, 1.26, 0.04, "eg_lead", false)
	k.box(uc, 3.83, 0.6, 3.0, 0.12, 0.4, "eg_timber", false)
	k.box(uc, 6.55, 1.05, 2.3, 1.35, 0.4, "eg_timber", false)
	k.box(uc, 6.67, 1.26, 2.1, 1.11, 0.04, "eg_lead", false)
	k.box(uc, 6.43, 1.05, 2.5, 0.12, 0.5, "eg_timber", false)
	k.box(uc, 7.9, 1.05, 2.5, 0.1, 0.5, "eg_timber", false)
	for i in range(-2, 3):
		k.box(uc + i * 0.52, 4.07, 0.78, 0.07, 1.26, 0.04, "eg_timber", false)
		if absi(i) < 2:
			k.box(uc + i * 0.52, 6.67, 1.28, 0.07, 1.11, 0.04, "eg_timber", false)
	k.box(uc, 4.75, 0.78, 2.6, 0.07, 0.04, "eg_timber", false)
	k.box(uc, 7.3, 1.28, 2.1, 0.07, 0.04, "eg_timber", false)
	# gable
	_roof_v(k, uc, 8.66, 0.85, 4.4, 2.8, 0.2, "eg_plaster")
	_lwin(k, uc, 9.15, 0.93, 1.0, 0.8)
	k.box(uc, 10.25, 0.96, 1.7, 0.14, 0.06, "eg_timber", false)
	_roof_v(k, uc, 8.66, -1.2, 4.9, 2.95, 4.5, "eg_tile")


## Eastgate House (1590-91), High Street: the whole house on its mapped outline, replacing the generic
## block. +u runs south along the High Street front, +v is out towards the street. Red brick ranges
## under tiled roofs; two jettied timber-framed gabled bays to the street; white rendered gables to the
## north; on the garden (south) side the chimney gable, the octagonal brick stair turret with its
## gabled cap, the three-storey glazed bay, the porch and a second bay; rubble stone and render behind.
static func eastgate_house() -> Node3D:
	_materials()
	var k := _kit(Vector2(-1656.83, 310.94), Vector2(0.475, 0.88), 5.35)
	var E := 6.6        # eaves of the brick ranges (the surveyed wall height is 6.8 m, the ridge 11.6 m)
	# the three ranges
	k.box(0, -0.6, -3.5, 14.1, E + 0.6, 7.0, "eg_brick")
	k.box(0.1, -0.6, -11.0, 14.3, E + 0.6, 8.0, "eg_brick")
	k.box(2.55, -0.6, -17.5, 10.1, E + 0.6, 5.0, "eg_brick")
	k.roof(0, E, -3.5, 14.5, 4.6, 7.5, "eg_tile")
	k.roof(0.1, E, -11.0, 14.7, 4.2, 8.4, "eg_tile")
	k.roof(2.55, E, -17.5, 10.5, 3.2, 5.4, "eg_tile")
	k.box(2.35, E, -1.7, 9.3, 2.06, 3.5, "eg_brick", false)                    # third storey behind the timber bays
	# High Street front
	k.box(0, -0.6, 0.06, 14.1, 1.1, 0.14, "caen", false)                       # stone plinth
	_eg_bay(k, 0.0)
	_eg_bay(k, 4.7)
	k.box(-4.7, 3.1, 0.04, 4.7, 0.16, 0.1, "eg_brick", false)                  # brick string on the north part
	_lwin(k, -4.7, 1.2, 0.0, 1.6, 1.5)
	_lwin(k, -4.7, 3.9, 0.0, 2.4, 1.5)
	k.box(-2.42, 0.5, 0.05, 0.16, E - 0.5, 0.12, "eg_timber", false)           # rainwater pipe
	# north side: brick below, white render and gables above
	k.roof(-7.0, E, -3.5, 0.2, 4.3, 6.9, "eg_plaster")
	k.roof(-7.0, E, -11.0, 0.2, 3.9, 7.7, "eg_plaster")
	k.roof(-2.45, E, -17.5, 0.2, 2.9, 4.7, "eg_plaster")
	k.box(-7.1, 3.3, -11.0, 0.12, E - 3.3, 8.0, "eg_plaster", false)
	k.box(-7.1, 5.4, -3.5, 0.12, E - 5.4, 7.0, "eg_plaster", false)
	k.box(-2.55, 3.3, -17.5, 0.12, E - 3.3, 5.0, "eg_plaster", false)
	for g: Array in [[-7.22, -3.5, 3.75, 4.6], [-7.22, -11.0, 4.2, 4.2], [-2.67, -17.5, 2.7, 3.2]]:
		for e: float in [-1.0, 1.0]:
			_bar_v(k, g[0], g[1] + e * g[2], E - 0.05, g[1], E + g[3], 0.28, 0.1, "eg_timber")
	_lwin_u(k, -7.05, 3.7, -3.5, 2.2, 1.4, -1.0)
	_lwin_u(k, -7.05, 1.0, -2.6, 1.5, 1.5, -1.0)
	_lwin_u(k, -7.12, 7.5, -3.5, 1.3, 1.0, -1.0)
	_lwin_u(k, -7.16, 4.1, -11.0, 2.4, 1.5, -1.0)
	_lwin_u(k, -7.05, 1.0, -9.6, 1.6, 1.4, -1.0)
	_lwin_u(k, -7.12, 7.4, -11.0, 1.3, 0.9, -1.0)
	_lwin_u(k, -2.61, 4.2, -17.5, 1.5, 1.2, -1.0)
	# back (east): a rendered gable on the middle range; rubble stone, a long window band and render on the rear range
	_roof_v(k, -4.75, E, -14.95, 4.3, 2.8, 0.2, "eg_plaster")
	_roof_v(k, -4.75, E, -13.0, 4.7, 3.0, 4.4, "eg_tile")
	for e: float in [-1.0, 1.0]:
		_bar(k, -4.75 + e * 2.35, E - 0.05, -4.75, E + 3.0, -15.17, 0.28, 0.1, "eg_timber")
	_lwin(k, -4.75, 3.9, -15.0, 1.8, 1.3, -1.0)
	_lwin(k, -4.75, 1.0, -15.0, 1.6, 1.4, -1.0)
	_lwin(k, -4.75, 7.2, -15.05, 1.1, 0.9, -1.0)
	k.box(2.55, -0.6, -20.06, 10.1, 3.2, 0.14, "rag", false)
	_lwin(k, 2.55, 2.6, -20.0, 8.2, 1.2, -1.0)
	k.box(2.55, 3.8, -20.06, 10.1, E - 3.8, 0.12, "eg_plaster", false)
	_lwin(k, 5.0, 4.6, -20.1, 1.7, 1.0, -1.0)
	# garden side: gable ends
	k.roof(7.05, E, -3.5, 0.3, 4.4, 7.1, "eg_brick")
	k.roof(7.2, E, -11.0, 0.3, 4.0, 8.0, "eg_brick")
	k.roof(7.55, E, -17.5, 0.2, 2.9, 4.7, "eg_plaster")
	for g: Array in [[7.42, -11.0, 4.2, 4.2], [7.72, -17.5, 2.7, 3.2]]:
		for e: float in [-1.0, 1.0]:
			_bar_v(k, g[0], g[1] + e * g[2], E - 0.05, g[1], E + g[3], 0.28, 0.1, "eg_timber")
	_lwin_u(k, 7.36, 7.5, -11.0, 1.4, 1.0)
	_lwin_u(k, 7.25, 5.1, -11.0, 1.7, 1.2)
	_lwin_u(k, 7.66, 7.3, -17.5, 1.2, 0.9)
	# chimney breast on the south gable, and the stacks
	k.box(7.1, -0.6, -1.1, 0.3, 9.2, 1.9, "eg_brick", false)
	k.box(7.26, 7.6, -1.1, 0.06, 1.0, 1.0, "caen", false)                      # stone panel on the stack
	_eg_stack(k, 6.5, -1.1, 6.0, 13.3, 1.3, 1.8)
	_eg_stack(k, 1.6, -7.2, 7.4, 13.4)
	_eg_stack(k, -1.3, -7.2, 7.4, 13.1)
	_eg_stack(k, 3.6, -14.0, 7.2, 12.6)
	# octagonal stair turret: four stages of brick with moulded strings, small arched lights, gabled cap
	var tu := 6.3
	var tv := -3.2
	k.cyl(tu, -0.6, tv, 1.75, 1.75, 10.9, "eg_brick", 8)
	_rot(k, Basis(Vector3.UP, PI / 8.0))
	for h: float in [2.55, 5.2, 7.85, 10.1]:
		k.cyl(tu, h, tv, 1.88, 1.88, 0.2, "eg_brick", 8)
		_rot(k, Basis(Vector3.UP, PI / 8.0))
	for h: float in [1.1, 3.5, 6.1, 8.6]:
		k.box(tu + 1.62, h, tv, 0.08, 0.95, 0.6, "eg_lead", false)
		k.box(tu + 1.6, h + 0.95, tv, 0.1, 0.16, 0.8, "eg_brick", false)
	k.cyl(tu, 10.3, tv, 1.8, 1.8, 1.2, "eg_brick", 8)
	_rot(k, Basis(Vector3.UP, PI / 8.0))
	for d: float in [-0.75, 0.0, 0.75]:
		k.box(tu + 1.68, 10.5, tv + d * 0.75, 0.08, 0.7, 0.42, "eg_lead", false)
	k.roof(tu, 11.5, tv, 3.9, 1.5, 3.9, "eg_tile")
	k.roof(tu + 1.7, 11.5, tv, 0.14, 1.3, 3.4, "eg_plaster")
	for e: float in [-1.0, 1.0]:
		_bar_v(k, tu + 1.86, tv + e * 1.95, 11.45, tv, 13.0, 0.24, 0.1, "eg_timber")
	# three-storey glazed bay beside the turret, under a tiled cap
	var bu := 6.4
	var bv := -7.25
	k.cyl(bu, -0.6, bv, 1.6, 1.6, 9.1, "eg_brick", 8)
	_rot(k, Basis(Vector3.UP, PI / 8.0))
	for h: float in [0.9, 3.75, 6.5]:
		k.cyl(bu, h, bv, 1.64, 1.64, 1.75, "eg_lead", 8)
		_rot(k, Basis(Vector3.UP, PI / 8.0))
		for hh: float in [h - 0.14, h + 0.85, h + 1.75]:
			k.cyl(bu, hh, bv, 1.7, 1.7, 0.14, "eg_timber", 8)
			_rot(k, Basis(Vector3.UP, PI / 8.0))
		for a: float in [-67.5, -22.5, 22.5, 67.5]:
			k.box(bu + 1.69 * cos(deg_to_rad(a)), h, bv + 1.69 * sin(deg_to_rad(a)), 0.16, 1.75, 0.16, "eg_timber", false)
			_rot(k, Basis(Vector3.UP, -deg_to_rad(a)))
		for a: float in [-45.0, 0.0, 45.0]:
			k.box(bu + 1.54 * cos(deg_to_rad(a)), h, bv + 1.54 * sin(deg_to_rad(a)), 0.06, 1.75, 0.07, "eg_timber", false)
			_rot(k, Basis(Vector3.UP, -deg_to_rad(a)))
	k.cyl(bu, 8.5, bv, 0.05, 1.95, 1.7, "eg_tile", 8)
	_rot(k, Basis(Vector3.UP, PI / 8.0))
	# porch: brick with a hipped tiled roof and a pedimented stone doorway
	k.box(8.05, -0.6, -11.0, 1.6, 4.2, 2.8, "eg_brick")
	k.cyl(8.05, 3.6, -11.0, 0.05, 2.0, 1.4, "eg_tile", 4)
	_rot(k, Basis(Vector3.UP, PI * 0.25))
	k.box(8.88, 0, -11.0, 0.12, 2.7, 1.8, "caen", false)
	k.box(8.93, 0, -11.0, 0.08, 2.2, 1.0, "dark", false)
	_gable_u(k, 8.9, 2.7, -11.0, 2.1, 0.6, 0.18, "caen")
	_lwin(k, 8.05, 1.2, -9.6, 1.0, 1.2)
	# second bay towards the back, with a lean-to tiled top
	k.box(8.0, -0.6, -15.9, 1.0, 6.6, 3.2, "eg_brick")
	_lwin_u(k, 8.5, 1.0, -15.9, 2.7, 1.4)
	_lwin_u(k, 8.5, 3.8, -15.9, 2.7, 1.4)
	_bar(k, 7.3, 6.75, 8.75, 5.95, -15.9, 0.14, 3.5, "eg_tile")
	# garden railings and gate along the High Street, south of the house
	for u: float in [7.4, 9.7, 11.3, 12.9]:
		k.box(u, 0, 0.1, 0.16, 2.3 if u > 9.0 and u < 12.0 else 1.9, 0.16, "rx_black", false)
	for h: float in [0.25, 1.6]:
		k.box(8.55, h, 0.1, 2.3, 0.06, 0.05, "rx_black", false)
		k.box(12.1, h, 0.1, 1.6, 0.06, 0.05, "rx_black", false)
		k.box(10.5, h, 0.1, 1.6, 0.06, 0.05, "rx_black", false)
	for i in 30:
		k.box(7.5 + i * 0.18, 0.2, 0.1, 0.035, 1.6, 0.035, "rx_black", false)
	_bar(k, 9.7, 2.3, 10.5, 3.0, 0.1, 0.07, 0.06, "rx_black")                  # overthrow
	_bar(k, 10.5, 3.0, 11.3, 2.3, 0.1, 0.07, 0.06, "rx_black")
	k.box(10.5, 3.0, 0.1, 0.4, 0.55, 0.4, "lamp", false)
	k.cyl(10.5, 3.55, 0.1, 0.03, 0.26, 0.22, "rx_black", 6)
	return Landmarks._batch(k, "Eastgate House")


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


## The Guildhall (1687): a new face on its recessed High Street front. An open colonnade of paired
## white Doric columns, dark red-brown brick above with four tall sashes and stone dressings, a white
## modillion cornice and a segmental pediment with a pale blue tympanum carrying the arms.
## The Corn Exchange (1706), north side of the High Street. Wikipedia (coordinates 51.3901 N 0.5038 E, which
## fall in the mapped block shared by OlÃ© and its narrow neighbour) and Street View by eye, Oct 2026: red brick
## with rusticated quoins, three bays; a central arched doorway between Doric pilasters under a swan-necked
## pediment; narrow round-headed windows either side; four tall square-headed windows above; a modillioned
## pediment with an oculus, a cupola with a bell and a vane; and the round white clock (1771) hung on an iron
## bracket over the street, centred above the door. Laid across the 12.5 m frontage of both mapped buildings.
static func _corn_exchange() -> Node3D:
	var k := _front(Vector2(-1836.9, -8.7), Vector2(-1829.6, 1.5), Vector2(-1842.0, -2.0), 6.0)
	var L := 12.5
	var top := 9.4
	k.box(0, -0.4, 0.16, L, top + 0.4, 0.32, "rx_rbrick", false)
	# rusticated quoins: alternate long and short stone blocks up each corner
	for e: float in [-1.0, 1.0]:
		for r in 13:
			var wide := 0.95 if r % 2 == 0 else 0.6
			k.box(e * (L * 0.5 - wide * 0.5), r * 0.72, 0.34, wide, 0.66, 0.06, "portland", false)
	k.box(0, 4.45, 0.36, L, 0.28, 0.1, "portland", false)                    # band between the floors
	# central doorway: arched opening, fanlight, Doric pilasters, frieze and swan-necked pediment
	k.box(0, 0, 0.33, 1.9, 2.9, 0.06, "rx_door", false)
	for i in 6:
		var a := PI * (i + 0.5) / 6.0
		k.box(cos(a) * 0.95, 2.9 + sin(a) * 0.95 - 0.12, 0.35, 0.55, 0.24, 0.08, "portland", false)
		_rot(k, Basis(Vector3.BACK, a - PI * 0.5))
	k.box(0, 2.95, 0.34, 1.5, 0.7, 0.04, "glass", false)                     # fanlight
	for e: float in [-1.0, 1.0]:
		k.box(e * 1.45, 0, 0.42, 0.42, 3.9, 0.22, "portland", false)          # pilasters
		_bar(k, e * 1.75, 4.55, e * 0.35, 5.25, 0.45, 0.24, 0.3, "portland")   # the two halves of the swan neck
		k.cyl(e * 0.38, 5.05, 0.5, 0.16, 0.16, 0.12, "portland", 8)
	k.box(0, 3.9, 0.44, 3.6, 0.5, 0.26, "portland", false)                    # frieze
	# ground floor: a narrow round-headed window in each outer bay
	for e: float in [-1.0, 1.0]:
		for u: float in [3.3, 4.6]:
			_win(k, e * u, 1.0, 0.32, 0.8, 2.4, "rx_paint")
			k.cyl(e * u, 3.32, 0.36, 0.4, 0.4, 0.06, "rx_paint", 10)
			_rot(k, Basis(Vector3.RIGHT, PI * 0.5))
	# first floor: four tall square-headed sashes with stone keystones
	for u: float in [-4.4, -1.6, 1.6, 4.4]:
		_win(k, u, 5.1, 0.32, 1.25, 3.0, "rx_paint")
		k.box(u, 5.55, 0.42, 1.0, 0.05, 0.04, "rx_paint", false)
		k.box(u, 8.1, 0.38, 0.36, 0.45, 0.1, "portland", false)
		k.box(u, 4.98, 0.4, 1.5, 0.12, 0.18, "portland", false)
	# cornice with modillions, and the pediment over the middle with its oculus
	k.box(0, top, 0.3, L + 0.3, 0.42, 0.7, "rx_paint", false)
	for i in 21:
		k.box((i - 10) * 0.6, top - 0.18, 0.55, 0.2, 0.18, 0.3, "rx_paint", false)
	for i in 8:
		var w := 7.2 * (1.0 - i / 8.0)
		k.box(0, top + 0.42 + i * 0.26, 0.2, w, 0.26, 0.3, "rx_rbrick", false)
	_bar(k, -3.75, top + 0.38, 0.0, top + 2.6, 0.32, 0.22, 0.5, "rx_paint")
	_bar(k, 3.75, top + 0.38, 0.0, top + 2.6, 0.32, 0.22, 0.5, "rx_paint")
	k.cyl(0, top + 1.2, 0.36, 0.42, 0.42, 0.05, "rx_paint", 12)
	_rot(k, Basis(Vector3.RIGHT, PI * 0.5))
	k.cyl(0, top + 1.2, 0.39, 0.3, 0.3, 0.05, "glass", 12)
	_rot(k, Basis(Vector3.RIGHT, PI * 0.5))
	# cupola with a bell, a lead cap and a vane, behind the pediment
	k.box(0, top + 0.4, -1.6, 1.6, 1.4, 1.6, "rx_paint", false)
	k.cyl(0, top + 1.8, -1.6, 0.62, 0.62, 1.2, "rx_paint", 8)
	k.cyl(0, top + 2.2, -1.6, 0.3, 0.3, 0.4, "rx_bronze", 8)
	k.cyl(0, top + 3.0, -1.6, 0.05, 0.72, 0.8, "lead", 8)
	k.cyl(0, top + 3.8, -1.6, 0.03, 0.03, 0.9, "rx_gold", 4)
	k.box(0.2, top + 4.4, -1.6, 0.8, 0.22, 0.03, "rx_gold", false)
	# the clock: a white dial in a gilded rim, faces up and down the street, on a scrolled iron bracket
	var cv := 2.3
	var ch := 7.9
	k.cyl(0, ch, cv, 1.02, 1.02, 0.36, "rx_black", 24)
	_rot(k, Basis(Vector3.BACK, PI * 0.5))
	k.cyl(0, ch, cv, 0.94, 0.94, 0.4, "rx_paint", 24)
	_rot(k, Basis(Vector3.BACK, PI * 0.5))
	for s: float in [-1.0, 1.0]:
		for hr in 12:
			var a := TAU * hr / 12.0
			k.box(s * 0.21, ch + cos(a) * 0.78 - 0.08, cv + sin(a) * 0.78, 0.02, 0.16, 0.05, "rx_black", false)
		k.box(s * 0.215, ch - 0.02, cv, 0.02, 0.6, 0.05, "rx_black", false)            # hands
		k.box(s * 0.215, ch, cv + 0.22, 0.02, 0.05, 0.45, "rx_black", false)
	k.box(0, ch + 1.02, cv * 0.5, 0.12, 0.12, cv + 0.6, "rx_black", false)                # bracket arm
	_bar(k, 0.0, ch + 1.6, 0.0, ch - 0.6, 0.2, 0.1, 0.1, "rx_black")
	k.box(0, ch + 1.0, 0.35, 0.5, 0.9, 0.12, "rx_black", false)                         # wall plate
	for i in 5:
		var t := i / 4.0
		k.box(0, ch + 1.14 + sin(t * PI) * 0.5, cv * t, 0.06, 0.06, cv / 4.0, "rx_black", false)   # scroll
	k.cyl(0, ch + 1.02, cv, 0.05, 0.1, 0.35, "rx_gold", 8)                              # finial
	k.cyl(0, ch - 1.4, cv, 0.12, 0.04, 0.4, "rx_gold", 8)
	return Landmarks._batch(k, "Corn Exchange")


static func _guildhall_front() -> Node3D:
	var k := _front(Vector2(-1887.1, -100.7), Vector2(-1879.6, -87.8), Vector2(-1890.0, -92.0), 6.8)
	var L := 14.9
	var top := 10.8
	k.box(0, -0.3, 0.06, L, 4.2, 0.12, "dark", false)                          # the shadowed walk behind the columns
	for u: float in [-6.95, -4.3, -3.7, -1.35, -0.75, 0.75, 1.35, 3.7, 4.3, 6.95]:
		k.cyl(u, 0.25, 0.42, 0.19, 0.23, 3.45, "rx_paint", 12)
		k.box(u, 0, 0.42, 0.56, 0.25, 0.56, "rx_paint", false)
		k.box(u, 3.7, 0.42, 0.56, 0.16, 0.56, "rx_paint", false)
	k.box(0, 3.86, 0.36, L, 0.7, 0.72, "rx_paint", false)                      # entablature
	k.box(0, 4.56, 0.22, L, top - 4.56, 0.45, "rx_gbrick", false)
	for e: float in [-1.0, 1.0]:
		k.box(e * (L * 0.5 - 0.3), 4.56, 0.26, 0.6, top - 4.56, 0.5, "portland", false)       # stone quoin strips
		for u: float in [2.2, 5.3]:
			_win(k, e * u, 5.5, 0.45, 1.45, 3.5, "rx_paint")
			k.box(e * u, 7.2, 0.55, 1.25, 0.07, 0.05, "rx_paint", false)
			k.box(e * u, 5.6, 0.55, 0.07, 3.3, 0.05, "rx_paint", false)
			k.box(e * u, 9.0, 0.5, 0.4, 0.55, 0.12, "portland", false)         # keystone
			k.box(e * u, 5.35, 0.5, 1.7, 0.15, 0.2, "portland", false)         # sill
	k.box(0, 6.0, 0.5, 0.9, 1.7, 0.12, "portland", false)                      # carved cartouche between the windows
	k.box(0, top, 0.4, L + 0.4, 0.5, 0.9, "rx_paint", false)                   # cornice
	for i in 25:
		k.box((i - 12) * 0.6, top - 0.22, 0.6, 0.22, 0.22, 0.4, "rx_paint", false)
	var R := 5.82
	var ch := top + 0.5 + 1.9 - R
	for i in 7:
		var y := top + 0.5 + i * 0.26
		var hw := sqrt(maxf(0.0, R * R - (y + 0.26 - ch) * (y + 0.26 - ch)))
		k.box(0, y, 0.3, hw * 2.0, 0.26, 0.3, "rx_sky", false)
	for j in 15:
		var a := -0.831 + 1.662 * j / 14.0
		k.box(R * sin(a), ch + R * cos(a) - 0.15, 0.42, 0.95, 0.3, 0.7, "rx_paint", false)
		_rot(k, Basis(Vector3.BACK, -a))
	k.box(0, top + 0.9, 0.5, 1.3, 1.1, 0.1, "rx_paint", false)                 # the royal arms
	k.box(0, top + 1.1, 0.56, 0.7, 0.7, 0.04, "rx_gold", false)
	return Landmarks._batch(k, "Guildhall Front")
