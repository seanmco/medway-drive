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
	_m("rx_sage", "#b7c2a4", 0.6)       # Old Bridge arches
	_m("rx_bgreen", "#2f5646", 0.6)     # lattice ironwork
	_m("rx_stone", "#beb7a6", 0.9)      # bridge masonry
	_m("rx_bronze", "#2a2622", 0.5, 0.4)
	_m("rx_stock", "#a48b5c")           # yellow-brown stock brick
	_m("rx_buff", "#c8b07c")
	_m("rx_rbrick", "#8f4b39")
	_m("rx_bbrick", "#7b5a46")
	_m("rx_black", "#1b1b1d", 0.6)
	_m("rx_cream", "#e7dcc0")
	_m("rx_red", "#b0282c", 0.6)
	_m("rx_gold", "#c9a227", 0.5, 0.3)
	_m("rx_tile", "#8a4c38")            # clay roof tile
	_m("rx_wboard", "#5b4d43")          # weatherboard
	_m("rx_wline", "#33291f")
	_m("rx_green", "#1f4a36", 0.6)
	_m("rx_dbrick", "#5c4c46")
	_m("rx_grey", "#3c4044", 0.6)
	_m("rx_glassb", "#55707e", 0.25, 0.4)
	_m("rx_door", "#5b3a22")
	_m("rx_blue", "#4f86a8", 0.6)
	_m("rx_navy", "#2b3550", 0.6)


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
		_win(k, u, 4.2, 0.3, 1.15, 1.95, "white")
		_win(k, u, 7.6, 0.3, 1.15, 1.6, "white")
		if absf(u - arch) > 2.6:
			_win(k, u, 0.7, 0.3, 1.25, 2.1, "white")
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
			_win_u(k, e * 4.85, 5.0, s * 2.3, 1.1, 1.3, "white", e)
		_win_u(k, e * 5.02, 7.7, 0, 0.9, 1.0, "white", e)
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
	k.box(tu, th, tv, 1.7, 1.6, 1.7, "white", false)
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
	k.box(-10.6, -0.4, 9.2, 6.3, top + 0.4, 0.6, "rx_rbrick", false)
	_gable(k, -10.6, top, 9.2, 6.3, 3.1, 0.6, "rx_rbrick")
	k.box(10.9, -0.4, 7.3, 5.9, top + 0.4, 0.6, "rx_rbrick", false)
	_gable(k, 10.9, top, 7.3, 5.9, 3.1, 0.6, "rx_rbrick")
	k.box(0.2, -0.4, 1.0, 15.5, top + 0.4, 0.6, "rx_rbrick", false)
	for h: float in [1.2, 4.7, 8.2]:
		_win(k, -10.6, h, 9.5, 1.6, 2.1, "white")
		_win(k, 10.9, h, 7.6, 1.6, 2.1, "white")
		for u: float in [-5.6, 3.2, 6.1]:
			_win(k, u, h, 1.3, 1.3, 2.0, "white")
	k.box(-1.35, -0.4, 2.2, 4.6, top + 1.6, 1.9, "rx_rbrick", false)       # porch bay
	k.box(-1.35, top + 1.0, 2.3, 5.0, 0.25, 2.2, "portland", false)
	_gable(k, -1.35, top + 1.2, 2.85, 4.6, 2.5, 0.6, "rx_rbrick", 5)
	_win(k, -1.35, 4.5, 3.15, 1.7, 2.6, "white")
	_win(k, -1.35, 8.5, 3.15, 1.7, 2.2, "white")
	k.box(-1.35, 0, 3.2, 1.5, 2.5, 0.1, "rx_door", false)
	for c: Vector2 in [Vector2(-10.6, -2.0), Vector2(10.9, -2.5), Vector2(-4.5, -6.5), Vector2(5.0, -6.5)]:
		k.box(c.x, top + 0.4, c.y, 1.3, 5.0, 1.3, "rx_rbrick", false)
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
		_win(k, u, 4.2, 0.3, 1.1, 1.8, "white")
		_win(k, u, 6.8, 0.3, 1.1, 1.6, "white")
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
	k.box(-1.5, 7.6, -2.5, L + 4.4, 0.12, W + 6.4, "white", false)         # soffit
	for i in 5:
		k.cyl((i - 2) * 10.0 - 1.5, 0, -12.3, 0.16, 0.16, 7.6, "steel")
	# station name on the fascia, as plain blocks: a red square and a white strip
	k.box(-3.4, 7.72, -13.14, 1.0, 0.56, 0.08, "rx_red", false)
	k.box(0.6, 7.82, -13.14, 5.6, 0.36, 0.08, "white", false)
	k.box(-25.54, 7.72, -3.4, 0.08, 0.56, 1.0, "rx_red", false)
	k.box(-25.54, 7.82, 0.6, 0.08, 0.36, 5.6, "white", false)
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
			_win(k, u, 1.4, s * 11.6, 1.2, 1.7, "white", s)
			_win(k, u, 4.4, s * 11.6, 1.3, 2.7, "white", s)
			k.box(u, 7.1, s * 11.66, 0.9, 0.35, 0.1, "white", false)       # round head
	for v: float in [-6.5, 0.0, 6.5]:
		_win_u(k, 14.3, 3.4, v, 1.5, 3.4, "white")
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
		_win(k, u, 3.9, 7.3, 1.1, 1.8, "white")
		_win(k, u, 6.3, 7.3, 1.1, 1.5, "white")
		k.box(u, 0.5, 7.33, 1.7, 2.0, 0.06, "glass", false)
	for i in 4:
		var v := -1.75 + (i - 1.5) * 2.6
		_win_u(k, 9.05, 3.9, v, 1.1, 1.8, "white")
		_win_u(k, 9.05, 6.3, v, 1.1, 1.5, "white")
		k.box(9.08, 0.5, v, 0.06, 2.0, 1.7, "glass", false)
	k.box(0, H - 0.1, 0, 18.2, 0.3, 14.5, "portland", false)
	k.box(0, H + 0.2, 0, 16.6, 2.4, 12.9, "slate", false)             # mansard
	for i in 4:
		k.box(-1.25 + (i - 1.5) * 3.0, H + 0.5, 6.5, 1.2, 1.5, 0.5, "white", false)
		k.box(-1.25 + (i - 1.5) * 3.0, H + 0.7, 6.78, 0.8, 1.0, 0.06, "glass", false)
	for i in 3:
		k.box(8.35, H + 0.5, -1.75 + (i - 1) * 3.2, 0.5, 1.5, 1.2, "white", false)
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
	k.box(0, -0.4, 0.05, 8.5, 6.1, 0.5, "white", false)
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
