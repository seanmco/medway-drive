class_name LmMaritime
## Hand-made landmarks for the Historic Dockyard, Chatham Maritime, the Universities at Medway and Brompton.
## `build` runs on the main thread when a map tile is added.
## Footprints and heights are the mapped outlines and LIDAR figures from the tile data; shapes and colours follow
## photographs (Wikimedia Commons / Geograph) and aerial views looked at by eye.

## First point of each mapped building footprint that a model here replaces (the generic building is left out).
const SKIP: Array[Vector2] = [
	Vector2(-242.1, -215.2),   # Main Gate
	Vector2(-168.1, -721.5),   # No. 3 Covered Slip
	Vector2(-201.2, -789.1),   # No. 4 and No. 5 Covered Slips (same first point)
	Vector2(-162.5, -862.4),   # No. 6 Covered Slip and the lean-to beside it (same first point)
	Vector2(-154.7, -876.6),   # No. 7 Covered Slip
	Vector2(-231.8, -408.8),   # Commissioner's House
	Vector2(-222.2, -300.2),   # Royal Dockyard Church
	Vector2(298.4, -1423.9),   # The Quays, west tower (Marina Point West)
	Vector2(369.0, -1398.5),   # The Quays, east tower (Marina Point East)
]

const FAR := 2600.0   # visibility range for tall things seen across the river

static var _made := false


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	var out: Array = []
	if key in ["-1_-1", "0_-2", "0_-1", "1_-1"]:
		_materials()
	match key:
		"-1_-1":
			out.append(func(): return _main_gate())
			out.append(func(): return _slip3())
			out.append(func(): return _iron_slips())
			out.append(func(): return _commissioners_house())
			out.append(func(): return _dockyard_church())
			out.append(func(): return _clocktower())
			out.append(func(): return _sail_loft())
			out.append(func(): return _gannet())
			out.append(func(): return _cavalier())
			out.append(func(): return _ocelot())
		"0_-2":
			out.append(func(): return _quay_tower(Vector2(310.2, -1418.8), 11.8, 5.7, 55.4, 21, 5.0, "The Quays West"))
			out.append(func(): return _quay_tower(Vector2(376.3, -1405.1), 11.4, 4.5, 48.4, 17, 2.4, "The Quays East"))
			out.append(func(): return _dockside())
			out.append(func(): return _ship_and_trades())
		"0_-1":
			out.append(func(): return _drill_hall())
			out.append(func(): return _re_museum())
			out.append(func(): return _crimean_arch())
		"1_-1":
			out.append(func(): return _asda())
	return out


# ---------------------------------------------------------------- helpers

## Own materials, registered beside the shared ones so Kit boxes can name them ("mt_" prefix).
static func _materials() -> void:
	if _made:
		return
	_made = true
	# Photo-textured building surfaces (CC0 sets in assets/tex), every one named here so that nothing in this
	# file depends on the automatic guess in Landmarks.textured(): [texture, repeats per metre, tint].
	var tex := {
		"mt_gate": ["Bricks097", 0.6, Color(1.15, 0.9, 0.84)],            # old red-brown brick of the 1722 gatehouse
		"mt_gate_dark": ["Bricks097", 0.6, Color(0.78, 0.6, 0.56)],       # blind recesses
		"mt_rubbed": ["Bricks051", 0.8, Color(0.95, 0.74, 0.68)],         # red rubbed-brick arches and window heads
		"mt_brick_red": ["Bricks097", 0.6, Color(1.25, 0.88, 0.8)],       # Commissioner's House, Ship & Trades
		"mt_brick_drill": ["Bricks051", 0.6, Color(0.97, 0.86, 0.82)],    # bright Edwardian red brick
		"mt_brick_buff": ["yellow_brick", 0.45, Color(1.12, 1.06, 0.95)], # yellow London stock (Dockyard Church)
		"mt_brick_stock": ["yellow_brick", 0.45, Color(1.0, 0.92, 0.8)],  # browner, weathered stock (Sail Loft, Clocktower)
		"mt_stone": ["large_sandstone_blocks_01", 0.6, Color(1.5, 1.5, 1.48)],     # Portland stone bands and dressings
		"mt_ashlar": ["large_sandstone_blocks_01", 0.5, Color(1.42, 1.38, 1.3)],   # pale ashlar of the Crimean Arch
		"mt_dockstone": ["large_sandstone_blocks_01", 0.45, Color(1.06, 1.12, 1.2)], # grey granite dock coping
		"mt_dockfloor": ["Concrete048", 0.4, Color(0.6, 0.6, 0.6)],
		"mt_slate": ["roof_slates_02", 0.4, Color(0.55, 0.58, 0.66)],     # Welsh slate
		"mt_board": ["black_painted_planks", 0.5, Color(5.2, 5.1, 4.6)],  # white-painted boarding (photo is black paint; tint worked out in linear light)
		"mt_deck": ["black_painted_planks", 0.7, Color(4.8, 4.05, 2.85)], # scrubbed deck planking
	}
	for key in tex:
		Landmarks._mats[key] = Landmarks.pbr(tex[key][0], tex[key][1], tex[key][2])
	# Paint, metal, glass and water stay flat (key names avoid every word the automatic pass looks for).
	var cols := {
		"mt_dockwater": ["#2c4648", 0.25, 0.2],
		"mt_maroon": ["#7a2f2a", 0.8, 0.0],
		"mt_paint": ["#eeeeea", 0.7, 0.0],        # white gloss paint: sashes, cupolas, hulls, balcony bands
		"mt_roofw": ["#e6e9ea", 0.5, 0.1],        # white sheet roof of the Dockside hall
		"mt_zinc": ["#8f979b", 0.5, 0.35],
		"mt_light": ["#dfe6e8", 0.3, 0.1],        # rooflights
		"mt_slipw": ["#c9cecd", 0.7, 0.1],        # pale corrugated iron
		"mt_slipglass": ["#7c9099", 0.3, 0.3],
		"mt_iron": ["#868d8b", 0.6, 0.4],
		"mt_hull_black": ["#17191c", 0.7, 0.0],
		"mt_hull_grey": ["#8b959c", 0.7, 0.1],
		"mt_buff": ["#c9a264", 0.8, 0.0],         # masts, yards and funnel
		"mt_gold": ["#d6b13f", 0.5, 0.4],
		"mt_arms_red": ["#b22a25", 0.7, 0.0],
		"mt_arms_blue": ["#27408f", 0.7, 0.0],
		"mt_tglass": ["#5d7c93", 0.25, 0.45],     # blue-grey tower glazing
		"mt_asda": ["#78b41e", 0.7, 0.0],
	}
	for key in cols:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(cols[key][0])
		m.roughness = cols[key][1]
		m.metallic = cols[key][2]
		Landmarks._mats[key] = m


static func _kit(c: Vector2, ax: Vector2, ground: float) -> Landmarks.Kit:
	var k := Landmarks.Kit.new()
	k.c = c
	k.ax = ax.normalized()
	k.ay = Vector2(-k.ax.y, k.ax.x)
	k.y0 = ground
	return k


## Kit laid on a mapped footprint: returns [kit, length, width].
static func _on_ring(pts: Array, ground: float) -> Array:
	var f := Landmarks.frame(PackedVector2Array(pts))
	var k := Landmarks.Kit.new()
	k.c = f[0]
	k.ax = f[1]
	k.ay = f[2]
	k.y0 = ground
	return [k, f[3], f[4]]


static func _done(k: Landmarks.Kit, name: String, far := false) -> Node3D:
	var n := Landmarks._batch(k, name)
	if far:
		for ch in n.get_children():
			if ch is MeshInstance3D:
				ch.visibility_range_end = FAR
	return n


## Highest ground along a line, so a long model never sinks into a bank.
static func _ground(c: Vector2, ax: Vector2, half: float) -> float:
	var g := Terrain.height(c.x, c.y)
	for s in [-0.8, -0.4, 0.4, 0.8]:
		var q: Vector2 = c + ax * (half * s)
		g = maxf(g, Terrain.height(q.x, q.y))
	return g


## Thin roof panel, su long, spanning (v0, h0) to (v1, h1) in cross-section.
static func _slope(k: Landmarks.Kit, u: float, su: float, v0: float, h0: float, v1: float, h1: float, th: float, m: String) -> void:
	var d := Vector2(v1 - v0, h1 - h0)
	k.box(u, (h0 + h1) * 0.5 - th * 0.5, (v0 + v1) * 0.5, su, th, d.length(), m, false)
	(k.root.get_child(-1) as MeshInstance3D).basis = k.basis() * Basis(Vector3.RIGHT, -d.angle())


## Small panel lying on such a slope at fraction t of the way up (rooflights).
static func _on_slope(k: Landmarks.Kit, u: float, su: float, v0: float, h0: float, v1: float, h1: float, t: float, w: float, m: String) -> void:
	var d := Vector2(v1 - v0, h1 - h0)
	var p := Vector2(v0, h0) + d * t
	k.box(u, p.y + 0.13, p.x, su, 0.14, w, m, false)
	(k.root.get_child(-1) as MeshInstance3D).basis = k.basis() * Basis(Vector3.RIGHT, -d.angle())


## Thin spar or stay in the u-h plane from (u0, h0) to (u1, h1).
static func _line(k: Landmarks.Kit, u0: float, h0: float, u1: float, h1: float, v: float, th: float, m: String) -> void:
	var d := Vector2(u1 - u0, h1 - h0)
	k.box((u0 + u1) * 0.5, (h0 + h1) * 0.5 - th * 0.5, v, d.length(), th, th, m, false)
	(k.root.get_child(-1) as MeshInstance3D).basis = k.basis() * Basis(Vector3.BACK, d.angle())


## Flat ornament on a wall. Walls facing +-v: a = position along u, b = the wall's v. With `end` (walls facing +-u):
## a = position along v, b = the wall's u. `off` is the distance out from the wall (signed), sa wide, sb deep.
static func _pb(k: Landmarks.Kit, a: float, h: float, b: float, off: float, sa: float, sh: float, sb: float, m: String, end := false) -> void:
	if end:
		k.box(b + off, h, a, sb, sh, sa, m, false)
	else:
		k.box(a, h, b + off, sa, sh, sb, m, false)


## Sash window: white painted frame, dark glass, meeting rail and centre bar, stone sill; `o` is the outward
## sign of the wall. `arched` adds a round head (upper church windows).
static func _win(k: Landmarks.Kit, a: float, h: float, b: float, o: float, w: float, ht: float, end := false, arched := false) -> void:
	_pb(k, a, h, b, o * 0.03, w, ht, 0.08, "mt_paint", end)
	_pb(k, a, h + 0.1, b, o * 0.07, w - 0.2, ht - 0.2, 0.06, "glass", end)
	_pb(k, a, h + ht * 0.5 - 0.03, b, o * 0.1, w - 0.2, 0.07, 0.04, "mt_paint", end)
	_pb(k, a, h + 0.1, b, o * 0.1, 0.05, ht - 0.2, 0.04, "mt_paint", end)
	_pb(k, a, h - 0.14, b, o * 0.08, w + 0.3, 0.14, 0.2, "mt_stone", end)
	if arched:
		var rot := Basis(Vector3.BACK, PI * 0.5) if end else Basis(Vector3.RIGHT, PI * 0.5)
		for d in [[w * 0.5, 0.03, "mt_paint"], [w * 0.5 - 0.1, 0.07, "glass"]]:
			var r: float = d[0]
			if end:
				k.cyl(b + o * d[1], h + ht - 0.04, a, r, r, 0.08, d[2], 16)
			else:
				k.cyl(a, h + ht - 0.04, b + o * d[1], r, r, 0.08, d[2], 16)
			(k.root.get_child(-1) as MeshInstance3D).basis = k.basis() * rot


## Stepped brick gable filling the end of a k.roof prism (which would otherwise show its roof material):
## at u = eu, base height h, `rise` high over a span `w`, in `n` courses, with a stone coping on each step.
static func _gable(k: Landmarks.Kit, eu: float, h: float, rise: float, w: float, m: String, n := 12, cope := true) -> void:
	for i in n:
		var ww := w * (1.0 - (i + 0.6) / n)
		k.box(eu, h + rise * i / n, 0, 0.3, rise / n + 0.02, ww, m, false)
		if cope:
			k.box(eu, h + rise * (i + 1) / n - 0.06, 0, 0.36, 0.08, ww + 0.1, "mt_stone", false)


## Ship's hull as a row of blocks: bow at +u, widths tapering to a point forward and a little aft.
static func _hull(k: Landmarks.Kit, L: float, B: float, h0: float, h1: float, m: String, bow := 0.34, stern := 0.12, t0 := 0.0, n := 16) -> void:
	for i in n:
		var t := (i + 0.5) / n
		if t < t0:
			continue
		var w := 1.0
		if t > 1.0 - bow:
			w = sqrt(maxf(0.0, (1.0 - t) / bow))
		elif t < stern:
			w = 0.55 + 0.45 * t / stern
		k.box((t - 0.5) * L, h0, 0, L / n + 0.02, h1 - h0, maxf(0.7, B * w), m, false)


# ---------------------------------------------------------------- Historic Dockyard

## Main Gate, 1720: two square brick towers with corner turrets, a lower link with the carriage arch
## and the painted royal arms over it. Maingate Road (4 m service road) runs through at u = 0.
## u runs along the Dock Road front (west to east), +v is outwards (south).
static func _main_gate() -> Node3D:
	var k := _kit(Vector2(-235.3, -196.0), Vector2(0.974, 0.225), Terrain.height(-235.3, -196.0) - 0.3)
	var B := "mt_gate"
	for u: float in [-8.25, 8.25]:
		k.box(u, 0, 0.5, 6.5, 13.0, 6.2, B)
		k.box(u, 0, 3.64, 6.6, 0.9, 0.12, "mt_stone", false)
		k.box(u, 3.9, 3.64, 6.6, 0.3, 0.12, "mt_stone", false)
		k.box(u, 12.55, 0.5, 6.72, 0.3, 6.42, "mt_stone", false)
		k.box(u, 12.85, 0.5, 6.6, 0.75, 6.3, B, false)
		# slim corner turrets with stone caps, small merlons between them
		for su: float in [-1.0, 1.0]:
			for sv: float in [-1.0, 1.0]:
				k.box(u + su * 2.75, 13.6, 0.5 + sv * 2.6, 1.0, 2.9, 1.0, B, false)
				k.box(u + su * 2.75, 16.5, 0.5 + sv * 2.6, 1.2, 0.2, 1.2, "mt_stone", false)
			for j in 3:
				k.box(u + (j - 1) * 1.3, 13.6, 0.5 + su * 2.85, 0.65, 0.6, 0.5, B, false)
				k.box(u + su * 3.0, 13.6, 0.5 + (j - 1) * 1.3, 0.5, 0.6, 0.65, B, false)
				k.box(u + (j - 1) * 1.3, 14.2, 0.5 + su * 2.85, 0.75, 0.1, 0.6, "mt_stone", false)
				k.box(u + su * 3.0, 14.2, 0.5 + (j - 1) * 1.3, 0.6, 0.1, 0.75, "mt_stone", false)
		for row in 3:
			# yard side: white sash windows; road side: blind recesses in darker brick under rubbed-brick heads
			for col in 2:
				var wu := u + (col - 0.5) * 2.6
				var rh := 1.2 if row < 2 else 1.0
				_win(k, wu, 3.4 + row * 3.1, -2.6, -1.0, 1.0, 1.7)
				k.box(wu, 4.9 + row * 2.6, 3.62, 1.0, rh, 0.08, "mt_gate_dark", false)
				k.box(wu, 4.9 + row * 2.6 + rh, 3.63, 1.3, 0.28, 0.08, "mt_rubbed", false)
				k.box(wu, 4.78 + row * 2.6, 3.66, 1.2, 0.12, 0.14, "mt_stone", false)
	# link: piers either side of the arch (opening 5.2 m for the 4 m road), wall over it clear of 5.6 m
	for su: float in [-1.0, 1.0]:
		k.box(su * 3.8, 0, 0.5, 2.4, 10.0, 6.2, B)
		k.box(su * 3.6, 10.6, 0.5, 0.9, 1.5, 0.9, B, false)
		# shoulders rounding the head of the arch, outside the carriageway
		k.box(su * 2.35, 4.7, 0.5, 0.5, 0.9, 6.2, B, false)
	k.box(0, 5.6, 0.5, 5.2, 4.4, 6.2, B, false)
	k.box(0, 10.0, 0.5, 10.0, 0.25, 6.4, "mt_stone", false)
	k.box(0, 10.25, 0.5, 10.0, 0.4, 6.2, B, false)
	for sv: float in [-1.0, 1.0]:
		var v := 0.5 + sv * 3.14
		k.box(0, 5.6, v, 5.8, 0.55, 0.12, "mt_rubbed", false)     # arch ring
		for su: float in [-1.0, 1.0]:
			k.box(su * 2.75, 4.7, v, 0.5, 0.9, 0.12, "mt_rubbed", false)
			k.box(su * 3.8, 3.9, v, 2.4, 0.3, 0.1, "mt_stone", false)   # impost band
		k.box(0, 6.15, v, 0.7, 0.5, 0.16, "mt_stone", false)         # keystone
	# royal arms over the arch, road side: framed white panel, gold supporters, quartered shield, crown, motto
	var a := 3.66
	k.box(0, 6.3, a, 4.6, 3.6, 0.1, "mt_gold", false)
	k.box(0, 6.45, a + 0.04, 4.3, 3.3, 0.08, "mt_paint", false)
	for su: float in [-1.0, 1.0]:
		k.box(su * 1.45, 6.9, a + 0.09, 0.9, 2.2, 0.08, "mt_gold", false)
		k.box(su * 1.45, 9.1, a + 0.09, 0.5, 0.45, 0.08, "mt_gold", false)
	k.box(0, 6.55, a + 0.09, 3.9, 0.3, 0.08, "mt_arms_blue", false)
	k.box(-0.35, 7.9, a + 0.1, 0.7, 0.8, 0.08, "mt_arms_red", false)
	k.box(0.35, 7.9, a + 0.1, 0.7, 0.8, 0.08, "mt_gold", false)
	k.box(-0.35, 7.1, a + 0.1, 0.7, 0.8, 0.08, "mt_arms_blue", false)
	k.box(0.35, 7.1, a + 0.1, 0.7, 0.8, 0.08, "mt_arms_red", false)
	k.box(0, 8.8, a + 0.1, 0.9, 0.6, 0.08, "mt_gold", false)
	k.box(0, 9.25, a + 0.11, 0.5, 0.3, 0.08, "mt_arms_red", false)
	# yard side: smaller arms
	k.box(0, 6.5, -2.66, 2.4, 2.6, 0.1, "mt_paint", false)
	k.box(0, 6.8, -2.72, 1.6, 1.9, 0.08, "mt_gold", false)
	k.box(0, 7.2, -2.76, 0.7, 0.9, 0.06, "mt_arms_red", false)
	# the two lower ranges running back into the yard: slate roofs, sashes towards the gate road
	k.box(-9.6, 0, -9.8, 5.6, 6.2, 14.4, B)
	k.box(-9.6, 6.2, -9.8, 5.9, 0.3, 14.7, "mt_slate", false)
	k.box(7.7, 0, -10.0, 5.8, 6.2, 14.8, B)
	k.box(7.7, 6.2, -10.0, 6.1, 0.3, 15.1, "mt_slate", false)
	for i in 4:
		for row in 2:
			_win(k, -15.2 + i * 3.4, 1.0 + row * 2.7, -6.8, 1.0, 0.95, 1.5, true)
			_win(k, -15.2 + i * 3.4, 1.0 + row * 2.7, 4.8, -1.0, 0.95, 1.5, true)
	# start of the perimeter wall to the west (visual only: its line is not mapped), with a stone coping
	k.box(-18.4, 0, 3.0, 12.0, 4.5, 0.7, B, false)
	k.box(-18.4, 4.5, 3.0, 12.0, 0.15, 0.9, "mt_stone", false)
	return _done(k, "Dockyard Main Gate")


## No. 3 Covered Slip, 1838: timber-framed, zinc-covered roof in two pitches with rows of rooflights,
## low white boarded walls and a rounded (apsidal) landward end.
## u runs from the river end (-u) to the apse (+u).
static func _slip3() -> Node3D:
	var k := _kit(Vector2(-205.3, -718.7), Vector2(0.8, 0.6), 1.3)
	var uc := 2.75
	var len := 70.5
	var hw := 21.1
	var eave := 3.5
	var kv := 12.5   # knee of the roof: half-width and height
	var kh := 12.8
	var ridge := 19.8
	for s: float in [-1.0, 1.0]:
		k.box(uc, 0, s * (hw - 0.25), len, eave + 0.1, 0.5, "mt_board")
		_slope(k, uc, len, s * (hw + 0.2), eave, s * kv, kh, 0.3, "mt_zinc")
		_slope(k, uc, len, s * (kv + 0.15), kh - 0.1, 0, ridge, 0.3, "mt_zinc")
		for j in 10:
			var u := uc - len * 0.5 + (j + 0.5) * len / 10.0
			for t: float in [0.28, 0.68]:
				_on_slope(k, u, 2.8, s * (hw + 0.2), eave, s * kv, kh, t, 1.5, "mt_light")
				_on_slope(k, u, 2.8, s * (kv + 0.15), kh - 0.1, 0, ridge, t - 0.06, 1.4, "mt_light")
	k.box(uc, ridge - 0.15, 0, len, 0.3, 0.7, "mt_zinc", false)
	# apse: two cone frusta over a round boarded wall, with blocks inside it for collision
	var au := uc + len * 0.5
	k.cyl(au, 0, 0, hw - 0.1, hw - 0.1, eave + 0.1, "mt_board", 20)
	k.cyl(au, eave, 0, kv + 0.1, hw + 0.2, kh - eave, "mt_zinc", 20)
	k.cyl(au, kh, 0, 0.4, kv + 0.1, ridge - kh, "mt_zinc", 20)
	k.box(au + 7.5, 0, 0, 15.0, 3.4, 28.0, "mt_board")
	for s: float in [-1.0, 1.0]:
		k.box(au + 4.0, 0, s * 16.75, 8.0, 3.4, 5.5, "mt_board")
	# river end: boarded gable following the roof line
	var ru := uc - len * 0.5
	k.box(ru + 0.1, 0, 0, 0.5, eave + 0.1, hw * 2.0, "mt_board")
	var steps := [[3.6, 6.6, 36.0], [6.6, 9.7, 30.6], [9.7, 12.8, 25.0], [12.8, 15.1, 16.6], [15.1, 17.5, 8.2]]
	for st in steps:
		k.box(ru + 0.2, st[0], 0, 0.3, st[1] - st[0], st[2], "mt_board", false)
	k.box(ru + 0.02, 5.0, 0, 0.1, 5.5, 12.0, "dark", false)
	return _done(k, "No 3 Covered Slip", true)


## One iron slip roof: a long gabled shed on columns, glazed gable ends, open at ground level.
static func _shed(k: Landmarks.Kit, L: float, W: float, eave: float, ridge: float, clad_neg: bool, clad_pos: bool) -> void:
	k.roof(0, eave, 0, L, ridge - eave, W, "mt_slipw")
	for s: float in [-1.0, 1.0]:
		_on_slope(k, 0, L * 0.92, s * W * 0.5, eave, 0, ridge, 0.5, 3.2, "mt_slipglass")
		# gable ends: glazed screen under the eaves line, mullions, a glazed panel in the gable
		var eu := s * (L * 0.5 - 0.1)
		k.box(eu, 6.0, 0, 0.2, eave - 6.0, W - 0.6, "mt_slipglass", false)
		k.box(eu + s * 0.06, eave - 0.7, 0, 0.2, 0.7, W, "mt_slipw", false)
		k.box(eu + s * 0.06, 6.0, 0, 0.2, 0.5, W, "mt_slipw", false)
		for i in 9:
			k.box(eu + s * 0.06, 6.0, (i - 4) * W / 9.0, 0.2, eave - 6.0, 0.35, "mt_slipw", false)
		k.box(eu + s * 0.12, eave + 0.3, 0, 0.2, (ridge - eave) * 0.5, W * 0.36, "mt_slipglass", false)
		# columns along the side; cladding and a window band above them on outer sides
		var n := int(L / 9.0) + 1
		for i in n:
			k.box(-L * 0.5 + 0.4 + i * (L - 0.8) / (n - 1), 0, s * (W * 0.5 - 0.35), 0.5, eave, 0.5, "mt_iron")
		if (s < 0.0 and clad_neg) or (s > 0.0 and clad_pos):
			k.box(0, 6.0, s * (W * 0.5 - 0.1), L, eave - 6.0, 0.2, "mt_slipw", false)
			k.box(0, 8.4, s * (W * 0.5 + 0.02), L * 0.96, 3.4, 0.1, "mt_slipglass", false)


## Nos. 4, 5 and 6 Covered Slips (1848, cast and wrought iron) as three equal gabled bays,
## No. 7 (1855) wider and taller, and the lean-to between 6 and 7.
static func _iron_slips() -> Node3D:
	var rings := [
		[Vector2(-201.2, -789.1), Vector2(-121.6, -744.5), Vector2(-143.0, -708.3), Vector2(-219.7, -755.9)],
		[Vector2(-201.2, -789.1), Vector2(-181.6, -823.5), Vector2(-102.0, -778.9), Vector2(-121.6, -744.5)],
		[Vector2(-162.5, -862.4), Vector2(-81.3, -818.5), Vector2(-102.0, -778.9), Vector2(-181.6, -823.5)],
		[Vector2(-154.7, -876.6), Vector2(-73.6, -832.7), Vector2(-50.6, -873.5), Vector2(-131.7, -917.4)],
		[Vector2(-162.5, -862.4), Vector2(-154.7, -876.6), Vector2(-73.6, -832.7), Vector2(-81.3, -818.5)],
	]
	var root := Node3D.new()
	root.name = "Covered Slips 4 to 7"
	for i in 4:
		var made := _on_ring(rings[i], 2.4 if i < 3 else 1.9)
		var k: Landmarks.Kit = made[0]
		var L: float = made[1]
		var W: float = made[2]
		var open := [false, false]
		for side in 2:
			var q: Vector2 = k.c + k.ay * ((W * 0.5 + 6.0) * (-1.0 if side == 0 else 1.0))
			for j in rings.size():
				if j != i and Geometry2D.is_point_in_polygon(q, PackedVector2Array(rings[j])):
					open[side] = true
		if i < 3:
			_shed(k, L, W, 14.5, 21.4, not open[0], not open[1])
		else:
			_shed(k, L, W, 16.5, 24.5, not open[0], not open[1])
		root.add_child(_done(k, "Covered Slip %d" % (i + 4), true))
	# lean-to: flat roof and end screens
	var lt := _on_ring(rings[4], 2.2)
	var kl: Landmarks.Kit = lt[0]
	var ll: float = lt[1]
	var lw: float = lt[2]
	kl.box(0, 10.9, 0, ll, 0.5, lw, "mt_slipw", false)
	for s: float in [-1.0, 1.0]:
		kl.box(s * (ll * 0.5 - 0.1), 6.0, 0, 0.2, 4.9, lw, "mt_slipglass", false)
	root.add_child(_done(kl, "Covered Slip lean-to"))
	return root


## Commissioner's House, 1704: three storeys of red brick with white stone bands, seven bays of sashes,
## a dark roof behind the cornice and tall chimney stacks at each end; white porch on the entrance front.
static func _commissioners_house() -> Node3D:
	var made := _on_ring([Vector2(-231.8, -408.8), Vector2(-220.4, -402.8), Vector2(-230.7, -383.6), Vector2(-242.1, -389.6)], 5.5 - 0.4)
	var k: Landmarks.Kit = made[0]
	var L: float = made[1]
	var W: float = made[2]
	var H := 11.7
	var front := 1.0 if k.ay.x < 0.0 else -1.0   # the entrance front looks west, towards the river
	k.box(0, 0, 0, L, H, W, "mt_brick_red")
	for h: float in [4.2, 7.8]:
		k.box(0, h, 0, L + 0.16, 0.28, W + 0.16, "mt_stone", false)
	k.box(0, H - 0.4, 0, L + 0.5, 0.45, W + 0.5, "mt_stone", false)
	k.box(0, 0, 0, L + 0.12, 0.7, W + 0.12, "mt_stone", false)          # stone plinth
	k.roof(0, H, 0, L - 1.0, 2.9, W + 0.3, "mt_slate")
	for s: float in [-1.0, 1.0]:
		_gable(k, s * (L * 0.5 - 0.62), H, 2.9, W + 0.3, "mt_brick_red", 10, false)
		k.box(s * (L * 0.5 - 0.9), H, 0, 1.3, 5.2, 2.8, "mt_brick_red", false)
		k.box(s * (L * 0.5 - 0.9), H + 5.2, 0, 1.5, 0.2, 3.0, "mt_stone", false)
		for j in 3:
			k.cyl(s * (L * 0.5 - 0.9), H + 5.4, (j - 1) * 0.85, 0.16, 0.2, 0.6, "mt_rubbed", 8)
		for i in 7:
			var u := (i - 3) * L / 7.6
			for row in 3:
				var wh := 1.4 if row == 2 else 1.8
				if i == 3 and row == 0 and s == front:
					continue   # the front door
				_win(k, u, 1.5 + row * 3.55, s * W * 0.5, s, 1.15, wh)
				k.box(u, 1.5 + row * 3.55 + wh, s * (W * 0.5 + 0.03), 1.4, 0.26, 0.06, "mt_rubbed", false)
		# end walls: two sashes a floor either side of the stack
		for row in 3:
			for sv: float in [-1.0, 1.0]:
				_win(k, sv * W * 0.3, 1.5 + row * 3.55, s * L * 0.5, s, 1.05, 1.4 if row == 2 else 1.8, true)
	# dormers on the entrance slope: white cheeks, glazed front, lead top
	for i in 5:
		var du := (i - 2) * L / 6.5
		k.box(du, H + 0.5, front * W * 0.36, 1.0, 1.1, 0.9, "mt_paint", false)
		k.box(du, H + 0.62, front * (W * 0.36 + 0.46), 0.74, 0.8, 0.04, "glass", false)
		k.box(du, H + 1.6, front * W * 0.36, 1.16, 0.08, 1.0, "lead", false)
	# porch: white painted, two columns, flat lead top, panelled door behind
	k.box(0, 2.75, front * (W * 0.5 + 1.1), 3.4, 0.4, 2.4, "mt_paint", false)
	k.box(0, 3.15, front * (W * 0.5 + 1.1), 3.5, 0.06, 2.5, "lead", false)
	for su: float in [-1.0, 1.0]:
		k.cyl(su * 1.4, 0, front * (W * 0.5 + 2.0), 0.16, 0.19, 2.75, "mt_paint", 10)
		k.box(su * 1.5, 0, front * (W * 0.5 + 0.12), 0.3, 2.75, 0.2, "mt_paint", false)
	k.box(0, 0, front * (W * 0.5 + 1.1), 3.4, 0.2, 2.4, "mt_stone", false)
	k.box(0, 0.2, front * (W * 0.5 + 0.05), 1.3, 2.3, 0.08, "dark", false)
	return _done(k, "Commissioners House")


## Royal Dockyard Church, 1808: a plain box of yellow stock brick, two tiers of windows,
## shallow slate roof with pedimented gables and a small white cupola.
static func _dockyard_church() -> Node3D:
	var made := _on_ring([Vector2(-222.2, -300.2), Vector2(-201.0, -292.0), Vector2(-210.5, -265.1), Vector2(-221.9, -268.7), Vector2(-232.6, -273.1)], 12.6 - 0.4)
	var k: Landmarks.Kit = made[0]
	var L: float = made[1]
	var W: float = made[2]
	var H := 12.8
	k.box(0, 0, 0, L, H, W, "mt_brick_buff")
	k.box(0, H - 0.35, 0, L + 0.5, 0.5, W + 0.5, "mt_stone", false)
	k.box(0, 6.2, 0, L + 0.14, 0.25, W + 0.14, "mt_stone", false)
	k.box(0, 0, 0, L + 0.14, 0.8, W + 0.14, "mt_stone", false)           # stone plinth
	k.roof(0, H + 0.15, 0, L + 0.4, 4.0, W + 0.5, "mt_slate")
	for s: float in [-1.0, 1.0]:
		# pedimented gable: brick tympanum with a stone raking cornice and a round window
		_gable(k, s * (L * 0.5 + 0.1), H + 0.15, 4.0, W + 0.5, "mt_brick_buff")
		k.cyl(s * (L * 0.5 + 0.27), H + 1.0, 0, 0.7, 0.7, 0.08, "mt_stone", 16)
		(k.root.get_child(-1) as MeshInstance3D).basis = k.basis() * Basis(Vector3.BACK, PI * 0.5)
		k.cyl(s * (L * 0.5 + 0.3), H + 1.0, 0, 0.52, 0.52, 0.08, "glass", 16)
		(k.root.get_child(-1) as MeshInstance3D).basis = k.basis() * Basis(Vector3.BACK, PI * 0.5)
		# side walls: six bays, short windows below the gallery and tall round-headed ones above
		for i in 6:
			var u := (i - 2.5) * L / 6.4
			_win(k, u, 1.8, s * W * 0.5, s, 1.3, 2.4)
			k.box(u, 4.2, s * (W * 0.5 + 0.03), 1.6, 0.3, 0.06, "mt_stone", false)
			_win(k, u, 7.2, s * W * 0.5, s, 1.3, 3.0, false, true)
		for i in 3:
			var v := (i - 1) * W / 3.6
			_win(k, v, 7.2, s * L * 0.5, s, 1.3, 3.0, true, true)
			if i != 1:
				_win(k, v, 1.8, s * L * 0.5, s, 1.3, 2.4, true)
		# doorway in the middle of each end: stone surround and cornice, dark double doors
		k.box(s * (L * 0.5 + 0.08), 0, 0, 0.16, 3.7, 2.6, "mt_stone", false)
		k.box(s * (L * 0.5 + 0.14), 3.7, 0, 0.5, 0.25, 3.1, "mt_stone", false)
		k.box(s * (L * 0.5 + 0.18), 0, 0, 0.08, 3.1, 1.7, "dark", false)
	# cupola over the end towards the Main Gate (which end carries it was not confirmed)
	var cu := -L * 0.5 + 3.0
	k.box(cu, H + 3.5, 0, 2.6, 1.7, 2.6, "mt_paint", false)
	k.cyl(cu, H + 5.2, 0, 1.05, 1.05, 2.4, "mt_paint", 8)
	k.cyl(cu, H + 7.6, 0, 0.15, 1.3, 1.3, "lead", 8)
	k.cyl(cu, H + 8.9, 0, 0.04, 0.04, 1.6, "dark", 4)
	return _done(k, "Royal Dockyard Church")


## Clocktower Building (1723): the white clock turret and cupola on the ridge of the mapped brick range.
static func _clocktower() -> Node3D:
	var made := _on_ring([Vector2(-159.7, -541.7), Vector2(-151.5, -536.4), Vector2(-182.2, -489.2), Vector2(-190.4, -494.5)], 4.6)
	var k: Landmarks.Kit = made[0]
	var L: float = made[1]
	var W: float = made[2]
	# brick facing over the generic block (LIDAR wall height 9.0 m): three storeys of sashes, stone eaves band
	var H := 9.0
	for s: float in [-1.0, 1.0]:
		k.box(0, -1.0, s * (W * 0.5 + 0.08), L + 0.3, H + 1.0, 0.12, "mt_brick_stock", false)
		k.box(s * (L * 0.5 + 0.08), -1.0, 0, 0.12, H + 1.0, W + 0.3, "mt_brick_stock", false)
		k.box(0, H - 0.25, s * (W * 0.5 + 0.12), L + 0.4, 0.25, 0.2, "mt_stone", false)
		for i in 12:
			for row in 3:
				_win(k, (i - 5.5) * L / 12.4, 1.0 + row * 2.8, s * (W * 0.5 + 0.14), s, 1.1, 1.6)
		for row in 3:
			for sv: float in [-1.0, 1.0]:
				_win(k, sv * W * 0.24, 1.0 + row * 2.8, s * (L * 0.5 + 0.14), s, 1.0, 1.6, true)
	# clock turret: white boarded stage with a dial on each face, lead ogee cap, vane
	k.box(0, 10.2, 0, 2.5, 3.2, 2.5, "mt_paint", false)
	for s: float in [-1.0, 1.0]:
		k.box(0, 11.5, s * 1.27, 1.4, 1.4, 0.06, "dark", false)
		k.box(s * 1.27, 11.5, 0, 0.06, 1.4, 1.4, "dark", false)
		k.cyl(0, 12.17, s * 1.31, 0.58, 0.58, 0.06, "mt_paint", 20)
		(k.root.get_child(-1) as MeshInstance3D).basis = k.basis() * Basis(Vector3.RIGHT, PI * 0.5)
		k.cyl(s * 1.31, 12.17, 0, 0.58, 0.58, 0.06, "mt_paint", 20)
		(k.root.get_child(-1) as MeshInstance3D).basis = k.basis() * Basis(Vector3.BACK, PI * 0.5)
		# hands
		k.box(0, 12.2, s * 1.35, 0.06, 0.45, 0.03, "dark", false)
		k.box(0.14, 12.17, s * 1.35, 0.3, 0.06, 0.03, "dark", false)
		k.box(s * 1.35, 12.2, 0, 0.03, 0.45, 0.06, "dark", false)
		k.box(s * 1.35, 12.17, 0.14, 0.03, 0.06, 0.3, "dark", false)
	k.box(0, 13.4, 0, 2.9, 0.2, 2.9, "mt_paint", false)
	k.cyl(0, 13.6, 0, 0.85, 0.85, 1.7, "mt_paint", 8)
	k.cyl(0, 15.3, 0, 0.1, 1.05, 1.1, "lead", 8)
	k.cyl(0, 16.4, 0, 0.04, 0.04, 1.5, "dark", 4)
	return _done(k, "Clocktower Building turret")


## Sail and Colour Loft (1723): long three-storey range of yellow-brown brick with white sashes under a slate
## roof. Facing panels, windows and the roof go over the generic block on the mapped footprint.
static func _sail_loft() -> Node3D:
	var made := _on_ring([Vector2(-150.3, -373.5), Vector2(-193.4, -301.8), Vector2(-179.6, -293.9), Vector2(-136.8, -365.2)], 13.7)
	var k: Landmarks.Kit = made[0]
	var L: float = made[1]
	var W: float = made[2]
	var H := 8.6
	for s: float in [-1.0, 1.0]:
		k.box(0, -1.0, s * (W * 0.5 + 0.08), L + 0.3, H + 1.0, 0.12, "mt_brick_stock", false)
		k.box(s * (L * 0.5 + 0.08), -1.0, 0, 0.12, H + 1.0, W + 0.3, "mt_brick_stock", false)
		_gable(k, s * (L * 0.5 - 1.0), H + 0.1, 3.2, W + 0.5, "mt_brick_stock", 10, false)
		for i in 14:
			for row in 3:
				_win(k, (i - 6.5) * L / 14.4, 0.9 + row * 2.75, s * (W * 0.5 + 0.14), s, 1.1, 1.6)
		for row in 3:
			for j in 2:
				_win(k, (j - 0.5) * W * 0.44, 0.9 + row * 2.75, s * (L * 0.5 + 0.14), s, 1.1, 1.6, true)
	k.box(0, H - 0.2, 0, L + 0.6, 0.3, W + 0.6, "mt_stone", false)
	k.roof(0, H + 0.1, 0, L - 2.0, 3.2, W + 0.5, "mt_slate")
	return _done(k, "Sail and Colour Loft")


## A dry dock suggested on flat ground (the docks are not in the map data and the terrain cannot be cut):
## stone coping round the hull, a stepped inner altar, and a dark floor (water where the ship floats).
static func _dock(k: Landmarks.Kit, uc: float, L: float, W: float, floor_m: String) -> void:
	var S := "mt_dockstone"
	k.box(uc, -0.6, 0, L, 0.68, W, floor_m, false)
	for s: float in [-1.0, 1.0]:
		k.box(uc, -0.6, s * (W * 0.5 + 0.7), L + 2.8, 1.5, 1.4, S, false)
		k.box(uc + s * (L * 0.5 + 0.7), -0.6, 0, 1.4, 1.5, W, S, false)
		k.box(uc, -0.6, s * (W * 0.5 - 0.6), L, 1.05, 1.2, S, false)
		k.box(uc + s * (L * 0.5 - 0.6), -0.6, 0, 1.2, 1.05, W - 2.4, S, false)
		for j in 6:
			k.box(uc + (j - 2.5) * L / 6.0, 0.9, s * (W * 0.5 + 0.9), 0.35, 0.5, 0.35, "mt_hull_black", false)


## Ship & Trades (former dockyard engineering shop): dark red brick under a slate roof, with the long
## grey lean-to canopy and sign band on the car-park (east) side. u runs south, -v is east.
static func _ship_and_trades() -> Node3D:
	var k := _kit(Vector2(438.5, -1355.7), Vector2(-0.234, 0.972), 4.4)
	var R := "mt_brick_red"
	k.box(0, 0, -7.82, 42.8, 6.4, 0.12, R, false)
	for s: float in [-1.0, 1.0]:
		k.box(s * 21.46, 0, 0, 0.12, 6.4, 15.5, R, false)
		_gable(k, s * 21.3, 6.4, 3.8, 15.9, R, 10, false)
		k.box(s * 20.4, 8.6, 0, 1.0, 2.6, 1.6, R, false)
	k.roof(0, 6.4, 0, 42.6, 3.8, 15.9, "mt_slate")
	k.box(0, 0, -7.9, 42.8, 0.6, 0.08, "mt_stone", false)
	for i in 9:
		_win(k, (i - 4) * 4.6, 3.9, -7.88, -1.0, 1.0, 1.6)
		k.box((i - 4) * 4.6, 5.5, -7.9, 1.3, 0.26, 0.06, "mt_rubbed", false)
	for s: float in [-1.0, 1.0]:
		for j in 3:
			_win(k, (j - 1) * 4.2, 3.0, s * 21.52, s, 1.1, 2.0, true)
	_slope(k, 0, 36.0, -7.9, 3.6, -12.2, 2.75, 0.15, "mt_zinc")
	for i in 8:
		k.box((i - 3.5) * 5.0, 0, -12.0, 0.15, 2.75, 0.15, "mt_iron", false)
	k.box(0, 2.0, -12.28, 15.0, 0.8, 0.08, "mt_maroon", false)
	return _done(k, "Ship and Trades")


## HMS Gannet (1878 sloop; hull 52 m by 11 m): white hull, three buff masts with yards, buff funnel, bowsprit.
## The dry docks are not in the map data; the ship is placed by eye beside No. 3 Slip, bow inland.
static func _gannet() -> Node3D:
	var c := Vector2(-204.5, -659.0)
	var ax := Vector2(0.75, 0.66)
	var k := _kit(c, ax, _ground(c, ax.normalized(), 26.0))
	_dock(k, 0.5, 63.0, 19.0, "mt_dockwater")
	_hull(k, 52.0, 10.6, 0.0, 1.2, "mt_hull_black")
	_hull(k, 52.0, 11.0, 1.2, 4.3, "mt_paint")
	_hull(k, 51.0, 10.0, 4.3, 4.42, "mt_deck")
	var D := 4.3
	var masts := [[13.0, 27.0], [-1.0, 29.0], [-15.0, 22.0]]
	for i in 3:
		var u: float = masts[i][0]
		var mh: float = masts[i][1]
		k.cyl(u, D, 0, 0.16, 0.38, mh, "mt_buff", 6)
		k.box(u, D + 8.6, 0, 1.5, 0.2, 3.0, "mt_hull_black", false)
		if i < 2:
			var yards := [[9.6, 17.0], [16.5, 13.0], [22.0, 9.0]]
			for y in yards:
				k.box(u, D + y[0], 0, 0.3, 0.3, y[1], "mt_buff", false)
		else:
			_line(k, u, D + 4.0, u - 8.5, D + 3.6, 0, 0.25, "mt_buff")
			_line(k, u, D + 12.0, u - 6.5, D + 15.5, 0, 0.22, "mt_buff")
	k.cyl(6.0, D, 0, 0.85, 0.9, 6.0, "mt_buff", 10)
	_line(k, 25.0, D + 0.6, 34.0, D + 3.2, 0, 0.36, "mt_buff")
	_line(k, 13.0, D + 26.0, 34.0, D + 3.2, 0, 0.08, "mt_hull_black")
	_line(k, -1.0, D + 28.0, 13.0, D + 9.0, 0, 0.08, "mt_hull_black")
	_line(k, -15.0, D + 21.0, -1.0, D + 9.0, 0, 0.08, "mt_hull_black")
	_line(k, -15.0, D + 21.0, -25.0, D + 0.6, 0, 0.08, "mt_hull_black")
	return _done(k, "HMS Gannet", true)


## HMS Cavalier (1944 destroyer; 110.6 m by 10.9 m): grey hull with raised forecastle, bridge, lattice mast,
## single funnel and gun mountings. Placed by eye north of the long dockside range; heading not confirmed.
static func _cavalier() -> Node3D:
	var c := Vector2(-243.0, -550.3)
	var ax := Vector2(0.951, 0.308)
	var k := _kit(c, ax, _ground(c, ax.normalized(), 55.0))
	var G := "mt_hull_grey"
	_dock(k, 0.0, 122.0, 22.0, "mt_dockwater")
	_hull(k, 110.6, 10.7, 0.0, 0.9, "mt_hull_black", 0.3, 0.1)
	_hull(k, 110.6, 10.9, 0.9, 3.4, G, 0.3, 0.1)
	_hull(k, 110.6, 10.9, 3.4, 5.2, G, 0.3, 0.1, 0.6)
	k.box(38.0, 5.2, 0, 3.6, 2.0, 3.6, G, false)
	k.box(41.6, 6.0, 0, 4.2, 0.3, 0.3, G, false)
	k.box(30.0, 5.2, 0, 7.0, 2.2, 6.0, G, false)
	k.box(31.0, 7.4, 0, 3.6, 2.0, 3.6, G, false)
	k.box(34.6, 8.2, 0, 4.2, 0.3, 0.3, G, false)
	k.box(22.0, 5.2, 0, 9.0, 7.0, 7.4, G, false)
	k.cyl(22.0, 12.2, 0, 1.2, 1.2, 1.5, G, 10)
	k.box(16.5, 9.0, 0, 0.9, 13.0, 0.9, G, false)
	k.box(16.5, 17.5, 0, 0.25, 0.25, 6.5, G, false)
	k.box(16.5, 22.0, 0, 0.4, 1.1, 3.2, G, false)
	k.box(4.0, 3.4, 0, 16.0, 2.0, 6.4, G, false)
	k.cyl(4.0, 5.4, 0, 1.5, 1.8, 6.5, G, 12)
	k.cyl(4.0, 11.9, 0, 1.52, 1.52, 0.5, "mt_hull_black", 12)
	k.box(-11.0, 3.4, 0, 8.0, 1.4, 3.2, G, false)
	k.box(-25.0, 3.4, 0, 12.0, 3.2, 6.2, G, false)
	k.box(-23.0, 6.6, 0, 0.5, 6.0, 0.5, G, false)
	k.box(-36.0, 3.4, 0, 6.0, 2.0, 5.0, G, false)
	k.box(-37.0, 5.4, 0, 3.6, 2.0, 3.6, G, false)
	k.box(-40.6, 6.2, 0, 4.2, 0.3, 0.3, G, false)
	return _done(k, "HMS Cavalier", true)


## HMS Ocelot (1962 Oberon-class submarine; 90 m by 8.1 m): black hull, tall fin, sonar dome on the bow.
## Placed by eye between Cavalier and Gannet.
static func _ocelot() -> Node3D:
	var c := Vector2(-240.0, -606.0)
	var ax := Vector2(0.951, 0.308)
	var k := _kit(c, ax, _ground(c, ax.normalized(), 45.0))
	var K := "mt_hull_black"
	_dock(k, 0.0, 100.0, 18.0, "mt_dockfloor")
	_hull(k, 90.0, 8.1, 0.0, 2.6, K, 0.22, 0.45)
	k.box(3.0, 2.6, 0, 66.0, 0.8, 3.0, K, false)
	k.box(8.0, 3.4, 0, 9.0, 5.2, 1.8, K, false)
	k.cyl(9.5, 8.6, 0, 0.12, 0.12, 3.0, "mt_iron", 6)
	k.cyl(7.0, 8.6, 0, 0.1, 0.1, 2.2, "mt_iron", 6)
	k.box(40.5, 2.6, 0, 2.6, 1.7, 2.0, K, false)
	k.box(-40.0, 2.6, 0, 0.3, 2.6, 5.0, K, false)
	return _done(k, "HMS Ocelot")


# ---------------------------------------------------------------- Chatham Maritime

## One of the two round residential towers at the marina mouth: blue-grey glazing with a white band at every floor.
static func _quay_tower(c: Vector2, r: float, g: float, H: float, floors: int, crown: float, name: String) -> Node3D:
	var k := _kit(c, Vector2.RIGHT, g - 0.4)
	k.box(0, 0, 0, r * 1.38, H, r * 1.38, "glass")
	k.cyl(0, 0, 0, r, r, H + 0.4, "mt_tglass", 28)
	for i in floors + 1:
		k.cyl(0, 0.2 + i * H / floors, 0, r + 0.12, r + 0.12, 0.4, "mt_paint", 28)
	k.cyl(0, H + 0.4, 0, r + 0.25, r + 0.25, 1.0, "mt_paint", 28)
	k.cyl(0, H + 0.4, 0, r * 0.55, r * 0.55, crown, "mt_slipw", 16)
	return _done(k, name, true)


## Dockside Outlet Centre (former boiler shop): the white barrel-vaulted hall at the west end with its
## glazed north gable, and the clock turret over that gable. u runs north along the hall.
static func _dockside() -> Node3D:
	var k := _kit(Vector2(264.0, -1222.0), Vector2(0.202, -0.980), 4.4)
	var base := 10.4
	var hw := 19.0
	var rise := 6.2
	for i in 10:
		var a0 := PI * i / 10.0
		var a1 := PI * (i + 1) / 10.0
		_slope(k, 0, 96.0, hw * cos(a0), base + rise * sin(a0), hw * cos(a1), base + rise * sin(a1), 0.3, "mt_roofw")
	for s: float in [-1.0, 1.0]:
		var eu := s * 48.1
		k.box(eu, base, 0, 0.25, 2.2, 34.0, "glass", false)
		k.box(eu, base + 2.2, 0, 0.25, 2.1, 26.0, "glass", false)
		k.box(eu, base + 4.3, 0, 0.25, 1.5, 15.0, "glass", false)
	k.box(48.3, 4.2, 0, 0.2, 6.2, 36.0, "glass", false)
	k.box(48.36, 9.9, 0, 0.25, 0.6, 37.0, "mt_paint", false)
	# clock turret: cream stage with a dial on each face, lead cap, lantern and finial
	var tu := 45.0
	var th := base + rise - 0.4
	k.box(tu, th, 0, 2.8, 5.6, 2.8, "mt_stone", false)
	k.box(tu, th + 5.6, 0, 3.3, 0.3, 3.3, "mt_stone", false)
	for s: float in [-1.0, 1.0]:
		k.box(tu + s * 1.42, th + 3.0, 0, 0.06, 2.0, 2.0, "dark", false)
		k.box(tu + s * 1.46, th + 3.15, 0, 0.06, 1.7, 1.7, "mt_paint", false)
		k.box(tu, th + 3.0, s * 1.42, 2.0, 2.0, 0.06, "dark", false)
		k.box(tu, th + 3.15, s * 1.46, 1.7, 1.7, 0.06, "mt_paint", false)
	k.cyl(tu, th + 5.9, 0, 0.7, 1.9, 1.6, "lead", 8)
	k.cyl(tu, th + 7.5, 0, 0.55, 0.55, 1.0, "mt_stone", 8)
	k.cyl(tu, th + 8.5, 0, 0.05, 0.7, 0.9, "lead", 8)
	k.cyl(tu, th + 9.4, 0, 0.04, 0.04, 1.6, "dark", 4)
	return _done(k, "Dockside clock turret and hall roof", true)


# ---------------------------------------------------------------- Universities at Medway, Brompton

## The Drill Hall Library (1902 naval drill shed, about 185 m long): red brick with white stone bands and
## arched windows, slate roof, and two towered entrances on the mapped turret side. u runs east.
static func _drill_hall() -> Node3D:
	var k := _kit(Vector2(675.7, -924.9), Vector2.RIGHT, 5.7)
	var R := "mt_brick_drill"
	var H := 6.1
	# facing panels over the generic walls: [u0, u1, v]
	var faces := [[-92.1, -44.7, -16.4], [-44.7, -32.5, -10.95], [-32.5, 32.5, -16.4], [32.4, 45.8, -10.95], [45.8, 92.6, -16.4], [-92.2, 92.5, 15.85]]
	for f in faces:
		var fu: float = (f[0] + f[1]) * 0.5
		var fl: float = f[1] - f[0]
		var fv: float = f[2]
		var o := -1.0 if fv < 0.0 else 1.0
		k.box(fu, 0, fv, fl, H, 0.12, R, false)
		k.box(fu, 0.8, fv + o * 0.06, fl, 0.25, 0.12, "mt_stone", false)
		k.box(fu, H - 0.5, fv + o * 0.06, fl, 0.3, 0.14, "mt_stone", false)
		var n := int(fl / 6.2)
		for i in n:
			var wu := fu - fl * 0.5 + (i + 0.5) * fl / n
			if fv > 0.0 and (absf(absf(wu) - 39.55) < 8.5):
				continue
			if fv > 0.0:
				k.box(wu, 1.5, fv + 0.07, 2.0, 3.2, 0.1, "mt_stone", false)
			k.box(wu, 1.75, fv + o * 0.11, 1.5, 2.7, 0.08, "glass", false)
	for s: float in [-1.0, 1.0]:
		k.box(s * 92.5, 0, -0.3, 0.12, H, 32.4, R, false)
		_gable(k, s * 92.45, H, 5.4, 32.6, R, 12, false)
	k.roof(0, H, -0.3, 184.8, 5.4, 32.6, "mt_slate")
	for s: float in [-1.0, 1.0]:
		_on_slope(k, 0, 170.0, s * 16.3 - 0.3, H, -0.3, H + 5.4, 0.62, 2.6, "mt_light")
	# the two entrances: a pair of square towers, a gable between them and an arched doorway
	for eu: float in [-39.55, 39.55]:
		for s: float in [-1.0, 1.0]:
			var tu := eu + s * 5.65
			k.box(tu, 0, 17.4, 3.0, 10.6, 3.0, R, false)
			for h: float in [3.0, 6.0, 9.0]:
				k.box(tu, h, 17.4, 3.14, 0.3, 3.14, "mt_stone", false)
			k.box(tu, 10.6, 17.4, 3.4, 0.4, 3.4, "mt_stone", false)
			k.box(tu, 6.9, 18.93, 0.9, 1.6, 0.06, "glass", false)
		k.box(eu, 0, 16.4, 8.3, 7.6, 1.2, R, false)
		k.box(eu, 7.6, 16.4, 8.6, 0.35, 1.5, "mt_stone", false)
		k.box(eu, 7.95, 16.4, 5.4, 0.9, 1.2, R, false)
		k.box(eu, 8.85, 16.4, 2.6, 0.8, 1.2, R, false)
		k.box(eu, 0, 17.04, 3.4, 4.2, 0.08, "mt_stone", false)
		k.box(eu, 0, 17.1, 2.6, 3.7, 0.08, "glass", false)
		k.box(eu, 5.0, 17.04, 2.4, 1.6, 0.08, "glass", false)
	return _done(k, "Drill Hall Library", true)


## Royal Engineers Museum (Ravelin Building, 1905): the east entrance front in red brick banded with white
## stone, two tall towers with white domes beside the centre and smaller domed turrets at the ends.
## u runs north along the front, +v is outwards (east); everything stays inside the mapped footprint.
static func _re_museum() -> Node3D:
	var k := _kit(Vector2(559.0, -241.85), Vector2(0.401, -0.915), 31.7)
	var R := "mt_brick_drill"
	var H := 9.9
	for s: float in [-1.0, 1.0]:
		k.box(s * 19.5, 0, -4.35, 16.6, H, 0.15, R, false)
		k.box(s * 11.35, 0, -2.1, 0.15, H, 4.6, R, false)
		for h: float in [3.1, 6.3, 9.5]:
			k.box(s * 19.5, h, -4.27, 16.6, 0.32, 0.14, "mt_stone", false)
		for i in 3:
			for row in 2:
				k.box(s * (14.5 + i * 4.2), 1.2 + row * 3.4, -4.25, 1.5, 1.7, 0.08, "glass", false)
		# tall tower beside the centre
		k.box(s * 9.0, 0, -2.1, 4.6, 17.5, 4.6, R, false)
		for j in 7:
			k.box(s * 9.0, 3.1 + j * 2.2, -2.1, 4.74, 0.3, 4.74, "mt_stone", false)
		k.box(s * 9.0, 17.5, -2.1, 5.0, 0.4, 5.0, "mt_stone", false)
		k.cyl(s * 9.0, 17.9, -2.1, 2.05, 2.05, 1.2, "mt_paint", 12)
		k.cyl(s * 9.0, 19.1, -2.1, 0.5, 2.1, 1.7, "mt_paint", 12)
		k.cyl(s * 9.0, 20.8, -2.1, 0.05, 0.05, 1.4, "dark", 4)
		k.box(s * 9.0, 11.6, 0.24, 1.3, 2.4, 0.06, "glass", false)
		# end turret
		k.box(s * 26.2, 0, -6.0, 3.0, 13.2, 3.0, R, false)
		for j in 4:
			k.box(s * 26.2, 3.1 + j * 3.2, -6.0, 3.14, 0.3, 3.14, "mt_stone", false)
		k.cyl(s * 26.2, 13.2, -6.0, 1.45, 1.45, 0.8, "mt_paint", 10)
		k.cyl(s * 26.2, 14.0, -6.0, 0.3, 1.5, 1.2, "mt_paint", 10)
	# centre between the towers: banded brick, glazed lunette over the doorway
	k.box(0, 0, 0.1, 13.5, H, 0.15, R, false)
	for h: float in [3.1, 6.3, 9.5]:
		k.box(0, h, 0.18, 13.5, 0.32, 0.14, "mt_stone", false)
	k.box(0, H, 0.1, 9.0, 2.2, 0.3, R, false)
	k.box(0, H + 2.2, 0.1, 9.4, 0.3, 0.5, "mt_stone", false)
	k.box(0, 6.7, 0.24, 7.0, 2.7, 0.08, "glass", false)
	k.box(0, 0, 0.24, 4.4, 3.0, 0.1, "mt_stone", false)
	k.box(0, 0, 0.3, 2.4, 2.6, 0.08, "dark", false)
	for s: float in [-1.0, 1.0]:
		k.box(s * 4.6, 1.2, 0.24, 1.4, 1.7, 0.08, "glass", false)
	return _done(k, "Royal Engineers Museum front", true)


## Crimean War Memorial Arch, Brompton Barracks (1861): pale stone triumphal arch, a tall centre opening and
## two small side ones, attic above. Not in the map data: placed by eye on the axis between the parade
## ground and the Kitchener memorial court; sizes are estimates. u runs along its width, footways pass through.
static func _crimean_arch() -> Node3D:
	var c := Vector2(262.1, -351.4)
	var k := _kit(c, Vector2(0.40, -0.916), Terrain.height(c.x, c.y) - 0.2)
	var S := "mt_ashlar"
	for s: float in [-1.0, 1.0]:
		k.box(s * 6.05, 0, 0, 1.5, 8.2, 4.2, S)
		k.box(s * 2.8, 0, 0, 1.2, 8.2, 4.2, S)
		# plinth and impost courses on the piers, cornice lines on both faces
		k.box(s * 6.05, 0, 0, 1.7, 0.9, 4.4, S, false)
		k.box(s * 2.8, 0, 0, 1.4, 0.9, 4.4, S, false)
		k.box(s * 4.35, 4.2, 0, 5.0, 0.22, 4.34, "mt_stone", false)
		k.box(0, 9.12, s * 2.42, 14.6, 0.2, 0.12, "mt_stone", false)
		k.box(0, 7.2, s * 2.14, 0.7, 1.0, 0.14, "mt_stone", false)      # keystone of the centre arch
		k.box(s * 4.35, 4.2, 0, 1.9, 4.0, 4.2, S, false)
		k.box(s * 4.35, 5.2, 2.12, 1.3, 1.6, 0.08, "mt_stone", false)
		k.box(s * 4.35, 5.2, -2.12, 1.3, 1.6, 0.08, "mt_stone", false)
	k.box(0, 7.5, 0, 4.4, 0.7, 4.2, S, false)
	k.box(0, 8.2, 0, 14.4, 1.1, 4.8, S, false)
	k.box(0, 9.3, 0, 12.6, 1.9, 4.0, S, false)
	k.box(0, 11.2, 0, 13.0, 0.3, 4.4, S, false)
	k.box(0, 11.5, 0, 5.2, 0.9, 3.0, S, false)
	return _done(k, "Crimean War Memorial Arch")


## Asda, Gillingham Pier: the green fascia band along the car-park front of the mapped store.
static func _asda() -> Node3D:
	var k := _kit(Vector2(1536.9, -811.05), Vector2(0.865, 0.502), 4.9)
	k.box(0, 4.7, 0.2, 48.6, 1.5, 0.15, "mt_asda", false)
	return _done(k, "Asda fascia")
