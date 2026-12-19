class_name LmStrood
## Hand-made landmarks for Strood, Frindsbury, Upnor, Cuxton and the Medway Valley Leisure Park.
## The factories run on a worker thread when a map tile is added (no scene-tree access here).
## Footprints, ground levels and eaves/ridge heights come from the map tiles (OSM outline + LIDAR);
## shapes, materials and colours follow photographs looked at by eye (Wikimedia Commons, aerial views).

## First point of each mapped building footprint that a model here replaces (the generic building is left out).
const SKIP: Array[Vector2] = [
	Vector2(-2538.9, -691.7),   # St Nicholas, Strood
	Vector2(-1653.2, -1156.2),  # All Saints, Frindsbury
	Vector2(-2823.8, 58.9),     # Temple Manor
	Vector2(-5238.3, 2054.9),   # St Michael and All Angels, Cuxton
	Vector2(-278.6, -1796.5),   # Tudor Rose, Upnor
	Vector2(-363.6, -1799.3),   # Kings Arms, Upnor
	Vector2(-3868.8, 1157.5),   # Cineworld, Medway Valley Leisure Park
	Vector2(-2146.6, -1206.5),  # English Martyrs, Frindsbury Road
]

## Photo-textured surfaces (CC0 sets in assets/tex): [texture, repeats per metre, tint r, g, b].
## Every building surface in this file is named here, so nothing depends on the guess in Landmarks.textured().
const TEX := {
	"rag": ["castle_wall_slates", 0.33, 1.05, 1.03, 1.0],          # Kentish ragstone rubble (Upnor, church towers)
	"rag_grey": ["castle_wall_slates", 0.33, 1.14, 1.18, 1.26],    # the paler, greyer ragstone of St Nicholas
	"rag_pale": ["castle_wall_slates", 0.33, 1.22, 1.2, 1.12],     # Temple Manor hall: pale rubble
	"flint": ["castle_wall_slates", 0.6, 0.9, 0.95, 1.05],         # knapped flint: the rubble photo, greyer and finer
	"flint_dark": ["castle_wall_slates", 0.7, 0.52, 0.55, 0.62],   # dark flint bands of St Nicholas tower
	"ashlar": ["large_sandstone_blocks_01", 0.6, 1.45, 1.43, 1.38], # dressed stone: quoins, surrounds, copings
	"brick_red": ["Bricks097", 0.6, 1.25, 0.88, 0.8],              # old red brick (Temple Manor, Upnor gatehouse)
	"brick_brown": ["Bricks097", 0.6, 0.98, 0.9, 0.84],            # brown brick (Kings Arms, sports centre, 1960s Strood)
	"brick_mod": ["Bricks051", 0.6, 1.0, 0.95, 0.92],              # clean modern red brick (station lift towers)
	"brick_stock": ["yellow_brick", 0.6, 1.0, 0.95, 0.85],         # yellow London stock
	"tile_red": ["clay_roof_tiles_02", 0.5, 0.95, 0.85, 0.85],     # red-brown clay tiles (Frindsbury)
	"tile_brown": ["clay_roof_tiles_02", 0.5, 0.72, 0.72, 0.8],    # old brown tiles (Temple Manor, Upnor pubs)
	"tile_dark": ["clay_roof_tiles_02", 0.5, 0.56, 0.62, 0.74],    # dark weathered tiles (Cuxton)
	"slate": ["roof_slates_02", 0.4, 0.55, 0.58, 0.66],            # Welsh slate
	"shingle": ["roof_slates_02", 0.5, 0.98, 1.04, 1.14],          # silver-grey oak shingles of Frindsbury spire
	"board": ["black_painted_planks", 0.5, 7.0, 6.8, 6.0],         # white-painted weatherboard (photo is black paint)
	"timber": ["black_painted_planks", 0.5, 3.4, 2.5, 1.7],        # brown stained timber
	"render": ["Plaster001", 0.5, 1.08, 1.06, 0.98],               # cream-white render
	"render_grey": ["Plaster001", 0.5, 0.84, 0.86, 0.86],          # pale grey painted render
	"block_buff": ["Concrete048", 0.4, 1.22, 1.14, 0.95],          # buff blockwork (Cineworld)
	"block_dark": ["Concrete048", 0.4, 0.46, 0.44, 0.44],          # its dark bands
	"conc": ["Concrete048", 0.4, 1.05, 1.05, 1.05],                # plain concrete: steps
	"clad_grey": ["CorrugatedSteel005", 0.4, 1.18, 1.2, 1.22],     # grey shed cladding
	"clad_pale": ["CorrugatedSteel005", 0.4, 1.42, 1.42, 1.4],     # off-white shed cladding
}

## Paint, metal, signs and doors stay flat: [colour, roughness, metallic]. The names avoid every word the
## automatic pass looks for (or contain one it leaves alone: sign, glass, metal, copper).
const COLS := {
	"paint": ["#eeeeea", 0.7, 0.0], "paint_grey": ["#b4b7b6", 0.75, 0.0], "fascia_pale": ["#e9e9e4", 0.7, 0.0],
	"sign_pale": ["#f1f1ee", 0.6, 0.0], "roof_pale": ["#dcdcd8", 0.5, 0.2], "door_oak": ["#9a6b3c", 0.6, 0.0],
	"spandrel": ["#8fa3b5", 0.5, 0.1], "copper_green": ["#8fc2ad", 0.55, 0.25], "metal_grey": ["#9a9fa3", 0.5, 0.4],
	"band_dark": ["#4a4640", 0.8, 0.0], "black": ["#161616", 0.6, 0.0], "navy": ["#1d2a44", 0.6, 0.0],
	"purple": ["#5b2a82", 0.6, 0.0], "sign_blue": ["#1f3f7a", 0.6, 0.0], "sign_red": ["#b3261e", 0.6, 0.0],
	"sign_tan": ["#b08a58", 0.7, 0.0], "sign_hub_blue": ["#2f6fb5", 0.5, 0.1], "sign_hub_green": ["#7fb539", 0.5, 0.1],
	"tesco_blue": ["#00539f", 0.6, 0.0], "tesco_red": ["#e1251b", 0.6, 0.0],
	"morr_green": ["#00643c", 0.6, 0.0], "morr_yellow": ["#ffd100", 0.6, 0.0], "glass_green": ["#5d8f87", 0.35, 0.3],
	"asda_green": ["#68a51c", 0.6, 0.0], "aldi_blue": ["#00205b", 0.6, 0.0], "aldi_cyan": ["#00b5e2", 0.6, 0.0],
	"aldi_orange": ["#f36f21", 0.6, 0.0], "argos_red": ["#d42114", 0.6, 0.0], "bm_orange": ["#f47b20", 0.6, 0.0],
	"bm_blue": ["#003b7a", 0.6, 0.0], "cine_red": ["#c8102e", 0.6, 0.0], "bowl_red": ["#b0171f", 0.6, 0.0],
}


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	var out: Array = []
	match key:
		"-3_-1":
			out = [func(): return _st_nicholas(), func(): return _tesco(), func(): return _morrisons(), func(): return _asda(), func(): return _aldi(), func(): return _retail_park(), func(): return _station(), func(): return _high_street(), func(): return _steam_packet()]
		"-3_-2":
			out = [func(): return _english_martyrs()]
		"-2_-2":
			out = [func(): return _all_saints()]
		"-3_0":
			out = [func(): return _temple_manor()]
		"-6_2":
			out = [func(): return _cuxton()]
		"-1_-2":
			out = [func(): return _tudor_rose(), func(): return _kings_arms(), func(): return _upnor_castle(), func(): return _upnor_fronts()]
		"-4_-1":
			out = [func(): return _leisure_centre()]
		"-4_1":
			out = [func(): return _cineworld(), func(): return _premier_inn()]
		"-4_0":
			out = [func(): return _bowl()]
	return out


# ---------------------------------------------------------------- helpers

## Material key for Kit.box: registers the material in the shared cache under an "ls_" prefix on first use.
static func m(name: String) -> String:
	var key := "ls_" + name
	if not Landmarks._mats.has(key):
		if TEX.has(name):
			var t: Array = TEX[name]
			Landmarks._mats[key] = Landmarks.pbr(t[0], t[1], Color(t[2], t[3], t[4]))
		else:
			var c: Array = COLS[name]
			var sm := StandardMaterial3D.new()
			sm.albedo_color = Color(String(c[0]))
			sm.roughness = c[1]
			sm.metallic = c[2]
			Landmarks._mats[key] = sm
	return key


static func _kit(c: Vector2, ax: Vector2, ground: float) -> Landmarks.Kit:
	var k := Landmarks.Kit.new()
	k.c = c
	k.ax = ax.normalized()
	k.ay = Vector2(-k.ax.y, k.ax.x)
	k.y0 = ground
	return k


## Box from local extents.
static func _blk(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, h0: float, h1: float, mat: String, solid := true) -> void:
	k.box((u0 + u1) * 0.5, h0, (v0 + v1) * 0.5, u1 - u0, h1 - h0, v1 - v0, mat, solid)


## Pitched roof over local extents, ridge along u (or along v).
static func _gable(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, h: float, rise: float, mat: String, along_v := false) -> void:
	if along_v:
		k.roof((u0 + u1) * 0.5, h, (v0 + v1) * 0.5, v1 - v0, rise, u1 - u0, mat)
		k.root.get_child(-1).basis = k.basis()
	else:
		k.roof((u0 + u1) * 0.5, h, (v0 + v1) * 0.5, u1 - u0, rise, v1 - v0, mat)


## The wall inside a gable: a slightly smaller prism of walling that shows 0.1 m proud at both gable ends,
## so the gable is stone or brick with the roof as its verge. Give it the roof's own extents.
static func _gwall(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, h: float, rise: float, mat: String, along_v := false) -> void:
	if along_v:
		var w := u1 - u0
		_gable(k, u0 + 0.4, u1 - 0.4, v0 - 0.1, v1 + 0.1, h, rise * (w - 0.8) / w, mat, true)
	else:
		var w2 := v1 - v0
		_gable(k, u0 - 0.1, u1 + 0.1, v0 + 0.4, v1 - 0.4, h, rise * (w2 - 0.8) / w2, mat)


## Hipped roof (a four-sided frustum) over local extents; top = size of the flat top as a fraction.
static func _hip(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, h: float, rise: float, mat: String, top := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = 0.70711
	cm.top_radius = 0.70711 * top
	cm.height = 1.0
	cm.radial_segments = 4
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = Landmarks.mat(mat)
	var b := k.basis() * Basis.from_scale(Vector3(u1 - u0, rise, v1 - v0)) * Basis(Vector3.UP, PI * 0.25)
	mi.transform = Transform3D(b, k.at((u0 + u1) * 0.5, h + rise * 0.5, (v0 + v1) * 0.5))
	k.root.add_child(mi)


## Sloping roof slab between v0 (height ha) and v1 (height hb), spanning u0..u1.
static func _lean(k: Landmarks.Kit, u0: float, u1: float, v0: float, ha: float, v1: float, hb: float, mat: String) -> void:
	var run := v1 - v0
	var drop := ha - hb
	k.box((u0 + u1) * 0.5, (ha + hb) * 0.5 - 0.1, (v0 + v1) * 0.5, u1 - u0, 0.2, sqrt(run * run + drop * drop) + 0.3, mat, false)
	k.root.get_child(-1).basis = k.basis() * Basis(Vector3.RIGHT, atan2(drop, run))


## Opening on a wall that runs along u (at v) or along v (at u = `at`).
static func _win(k: Landmarks.Kit, pos: float, h: float, w: float, ht: float, at: float, on_u_wall := false, mat := "dark") -> void:
	if on_u_wall:
		k.box(at, h, pos, 0.16, ht, w, mat, false)
	else:
		k.box(pos, h, at, w, ht, 0.16, mat, false)


## Disc (arch head, clock face) flat against a wall.
static func _disc(k: Landmarks.Kit, pos: float, hc: float, r: float, at: float, on_u_wall := false, mat := "dark") -> void:
	if on_u_wall:
		k.cyl(at, hc - 0.08, pos, r, r, 0.16, mat, 14)
		k.root.get_child(-1).basis = k.basis() * Basis(Vector3.BACK, PI * 0.5)
	else:
		k.cyl(pos, hc - 0.08, at, r, r, 0.16, mat, 14)
		k.root.get_child(-1).basis = k.basis() * Basis(Vector3.RIGHT, PI * 0.5)


## Round-headed window: opening plus arch head.
static func _arched(k: Landmarks.Kit, pos: float, h: float, w: float, ht: float, at: float, on_u_wall := false, mat := "dark") -> void:
	_win(k, pos, h, w, ht - w * 0.5, at, on_u_wall, mat)
	_disc(k, pos, h + ht - w * 0.5, w * 0.5, at, on_u_wall, mat)


## Window in a dressed surround. `at` is the wall plane, `out` (+1 / -1) the way the wall faces along
## the axis it stands on; the surround sits 0.1 m proud, the glazing just in front of it.
static func _swin(k: Landmarks.Kit, pos: float, h: float, w: float, ht: float, at: float, out: float, on_u_wall := false, arch := true, sur := "", pane := "glass") -> void:
	var s := m("ashlar") if sur == "" else sur
	var a0 := at + out * 0.02
	var a1 := at + out * 0.07
	if arch:
		_arched(k, pos, h - 0.18, w + 0.4, ht + 0.4, a0, on_u_wall, s)
		_arched(k, pos, h, w, ht, a1, on_u_wall, pane)
	else:
		_win(k, pos, h - 0.15, w + 0.36, ht + 0.3, a0, on_u_wall, s)
		_win(k, pos, h, w, ht, a1, on_u_wall, pane)


## Dressed corner: a strip of quoin stone wrapped round the corner at (u, v); su, sv point out of the building.
static func _quoin(k: Landmarks.Kit, u: float, v: float, su: float, sv: float, h0: float, h1: float, mat: String) -> void:
	_blk(k, minf(u - su * 0.55, u + su * 0.06), maxf(u - su * 0.55, u + su * 0.06), minf(v - sv * 0.55, v + sv * 0.06), maxf(v - sv * 0.55, v + sv * 0.06), h0, h1, mat, false)


## Point the kit at a wall: origin at the middle of a->b, u along the wall, +v out of the building.
## Returns [length, sign]: u = (t - 0.5) * length * sign for a fraction t measured from a.
static func _face(k: Landmarks.Kit, a: Vector2, b: Vector2, inside: Vector2) -> Array:
	var d := (b - a).normalized()
	var s := 1.0
	if Vector2(-d.y, d.x).dot(inside - a) > 0.0:
		d = -d
		s = -1.0
	k.c = (a + b) * 0.5
	k.ax = d
	k.ay = Vector2(-d.y, d.x)
	return [a.distance_to(b), s]


## Flat panel on the wall the kit faces (see _face); 0.14 m proud, never solid.
static func _panel(k: Landmarks.Kit, u: float, h: float, w: float, ht: float, mat: String, proud := 0.14) -> void:
	k.box(u, h, proud * 0.5, w, ht, proud, mat, false)


## Sash window on the wall the kit faces: white frame with the glass in front.
static func _sash(k: Landmarks.Kit, u: float, h: float, w: float, ht: float, proud := 0.12) -> void:
	_panel(k, u, h - 0.1, w + 0.2, ht + 0.2, m("paint"), proud)
	_panel(k, u, h, w, ht, "glass", proud + 0.04)
	_panel(k, u, h + ht * 0.5 - 0.03, w, 0.06, m("paint"), proud + 0.06)


static func _tower_top(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, h: float, mat: String) -> void:
	k.merlons(u0 + 0.4, v0 + 0.45, u1 - 0.4, v0 + 0.45, h, mat)
	k.merlons(u0 + 0.4, v1 - 0.45, u1 - 0.4, v1 - 0.45, h, mat)
	k.merlons(u0 + 0.45, v0 + 1.3, u0 + 0.45, v1 - 1.3, h, mat)
	k.merlons(u1 - 0.45, v0 + 1.3, u1 - 0.45, v1 - 1.3, h, mat)


## A free-standing wall from a to b that follows the ground, in 3 m pieces, with an optional coping.
## Visual only. Leaves the kit pointing along the wall.
static func _run(k: Landmarks.Kit, a: Vector2, b: Vector2, h: float, th: float, mat: String, cope := "") -> void:
	var L := a.distance_to(b)
	var n := maxi(1, roundi(L / 3.0))
	var d := (b - a) / L
	k.ax = d
	k.ay = Vector2(-d.y, d.x)
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		k.c = p
		var g := Terrain.height(p.x, p.y) - k.y0
		k.box(0.0, g - 0.4, 0.0, L / n + 0.02, h + 0.4, th, mat, false)
		if cope != "":
			k.box(0.0, g + h, 0.0, L / n + 0.02, 0.12, th + 0.14, cope, false)


## Square gate pier with a cap, standing on the ground at p. Visual only.
static func _pier(k: Landmarks.Kit, p: Vector2, h: float, mat: String) -> void:
	k.c = p
	var g := Terrain.height(p.x, p.y) - k.y0
	k.box(0.0, g - 0.4, 0.0, 0.75, h + 0.4, 0.75, mat, false)
	k.box(0.0, g + h, 0.0, 0.95, 0.18, 0.95, mat, false)
	k.box(0.0, g + h + 0.18, 0.0, 0.55, 0.22, 0.55, mat, false)


# ---------------------------------------------------------------- churches

## St Nicholas, Strood High Street: a square classical box of pale grey squared ragstone (rebuilt 1812) with
## dressed-stone quoins, plinth, cornice and parapet under a low hipped slate roof; round-headed windows in
## stone surrounds; a pedimented entrance bay with a big stone arch (fanlight over oak doors) and steps facing
## the High Street; and the older west tower in pale stone banded with dark flint, with battlements, triple
## belfry lancets and a white clock. The flint churchyard wall with stone gate piers runs along the pavement.
## u runs east, v south (towards the High Street). Tower height is judged from photos (about twice the walls).
static func _st_nicholas() -> Node3D:
	var k := _kit(Vector2(-2555.25, -681.17), Vector2(0.9785, 0.2062), 7.3)
	var W := 9.5
	var body := m("rag_grey")
	var ash := m("ashlar")
	var sl := m("slate")
	_blk(k, -11.0, 13.8, -13.7, 11.0, -0.6, W, body)
	_blk(k, -11.08, 13.88, -13.78, 11.08, -0.6, 0.55, ash, false)
	_blk(k, -11.3, 14.1, -14.0, 11.3, W - 0.4, W, ash, false)
	_blk(k, -11.05, 13.85, -13.75, 11.05, W, W + 0.7, body, false)
	_blk(k, -11.15, 13.95, -13.85, 11.15, W + 0.7, W + 0.85, ash, false)
	_hip(k, -10.6, 13.4, -13.3, 10.6, W + 0.3, 2.9, sl, 0.22)
	_quoin(k, -11.0, -13.7, -1.0, -1.0, 0.55, W - 0.4, ash)
	_quoin(k, 13.8, -13.7, 1.0, -1.0, 0.55, W - 0.4, ash)
	_quoin(k, 13.8, 11.0, 1.0, 1.0, 0.55, W - 0.4, ash)
	_quoin(k, -11.0, 11.0, -1.0, 1.0, 0.55, W - 0.4, ash)
	# east projection
	_blk(k, 13.8, 16.7, -2.1, 5.3, -0.6, 7.6, body)
	_blk(k, 13.8, 16.9, -2.3, 5.5, 7.6, 7.9, ash, false)
	_quoin(k, 16.7, -2.1, 1.0, -1.0, 0.0, 7.6, ash)
	_quoin(k, 16.7, 5.3, 1.0, 1.0, 0.0, 7.6, ash)
	# entrance bay with pediment
	_blk(k, -2.4, 4.8, 11.0, 13.7, -0.6, W, body)
	_blk(k, -2.6, 5.0, 11.0, 13.9, W - 0.4, W, ash, false)
	_gable(k, -2.8, 5.2, 10.0, 14.0, W, 1.7, ash, true)
	_gable(k, -1.7, 4.1, 10.0, 14.08, W + 0.2, 1.05, body, true)
	_quoin(k, -2.4, 13.7, -1.0, 1.0, 0.0, W - 0.4, ash)
	_quoin(k, 4.8, 13.7, 1.0, 1.0, 0.0, W - 0.4, ash)
	# the arch: stone ring and jambs, glazed fanlight, oak doors under a stone transom
	_blk(k, -1.15, 3.55, 13.7, 13.82, 0.0, 3.3, ash, false)
	_disc(k, 1.2, 3.3, 2.35, 13.74, false, ash)
	_win(k, 1.2, 0.0, 3.5, 3.3, 13.8)
	_disc(k, 1.2, 3.3, 1.75, 13.84, false, "glass")
	_blk(k, -0.3, 2.7, 13.8, 13.94, 0.0, 2.6, m("door_oak"), false)
	_blk(k, 1.17, 1.23, 13.9, 13.96, 0.0, 2.6, "dark", false)
	_blk(k, -0.55, 2.95, 13.8, 13.98, 2.6, 2.88, ash, false)
	for i in 4:
		_blk(k, -1.9, 4.3, 13.9, 14.45 + i * 0.36, -0.9, -0.17 * i, ash, false)
	# south front windows either side of the bay, tall round-headed over small square
	for u: float in [-6.7, 9.3]:
		_swin(k, u, 4.4, 1.5, 3.6, 11.0, 1.0)
		_swin(k, u, 1.3, 1.3, 1.5, 11.0, 1.0, false, false)
	# north side: five round-headed windows
	for i in 5:
		_swin(k, -8.0 + i * 4.7, 4.6, 1.5, 3.4, -13.7, -1.0)
	# roof vents
	for u: float in [-4.0, 6.8]:
		_blk(k, u - 0.5, u + 0.5, 7.4, 8.2, W + 0.9, W + 1.6, sl, false)
	# west tower: pale stone with dark flint bands
	var tu0 := -16.7
	var tu1 := -11.0
	var tv0 := 0.4
	var tv1 := 6.4
	var TH := 19.5
	_blk(k, tu0, tu1, tv0, tv1, -0.6, TH, body)
	for i in 9:
		_blk(k, tu0 - 0.04, tu1 + 0.04, tv0 - 0.04, tv1 + 0.04, 1.3 + i * 1.3, 1.72 + i * 1.3, m("flint_dark"), false)
	for i in 3:
		_blk(k, tu0 - 0.04, tu1 + 0.04, tv0 - 0.04, tv1 + 0.04, 15.0 + i * 1.3, 15.42 + i * 1.3, m("flint_dark"), false)
	_quoin(k, tu0, tv0, -1.0, -1.0, 0.0, TH - 0.4, ash)
	_quoin(k, tu0, tv1, -1.0, 1.0, 0.0, TH - 0.4, ash)
	_quoin(k, tu1, tv1, 1.0, 1.0, W + 0.85, TH - 0.4, ash)
	_quoin(k, tu1, tv0, 1.0, -1.0, W + 0.85, TH - 0.4, ash)
	_blk(k, tu0 - 0.12, tu1 + 0.12, tv0 - 0.12, tv1 + 0.12, 14.0, 14.25, ash, false)
	_blk(k, tu0 - 0.15, tu1 + 0.15, tv0 - 0.15, tv1 + 0.15, TH - 0.4, TH, ash, false)
	_tower_top(k, tu0, tu1, tv0, tv1, TH, body)
	var tcu := (tu0 + tu1) * 0.5
	var tcv := (tv0 + tv1) * 0.5
	for j: float in [-0.9, 0.0, 0.9]:
		_swin(k, tcu + j, 14.9, 0.55, 2.6, tv1, 1.0, false, true, "", "dark")
		_swin(k, tcu + j, 14.9, 0.55, 2.6, tv0, -1.0, false, true, "", "dark")
		_swin(k, tcv + j, 14.9, 0.55, 2.6, tu0, -1.0, true, true, "", "dark")
	_disc(k, tcu, 12.95, 1.05, tv1 + 0.06, false, ash)
	_disc(k, tcu, 12.95, 0.9, tv1 + 0.1, false, m("paint"))
	_disc(k, tcv, 12.95, 1.05, tu0 - 0.06, true, ash)
	_disc(k, tcv, 12.95, 0.9, tu0 - 0.1, true, m("paint"))
	_win(k, tcu, 12.95, 0.08, 0.7, tv1 + 0.19)
	_win(k, tcu + 0.2, 12.91, 0.45, 0.08, tv1 + 0.19)
	_win(k, tcv, 12.95, 0.08, 0.7, tu0 - 0.19, true)
	_win(k, tcv + 0.2, 12.91, 0.45, 0.08, tu0 - 0.19, true)
	_swin(k, tcu, 6.0, 0.7, 2.4, tv1, 1.0)
	_swin(k, tcv, 1.0, 1.1, 2.6, tu0, -1.0, true)
	# churchyard wall along the High Street pavement (the mapped churchyard edge), gate piers at the path
	var fl := m("flint")
	_run(k, Vector2(-2584.5, -664.0), Vector2(-2561.3, -659.0), 1.5, 0.45, fl, ash)
	_run(k, Vector2(-2557.7, -658.1), Vector2(-2550.0, -656.2), 1.5, 0.45, fl, ash)
	_run(k, Vector2(-2550.0, -656.2), Vector2(-2526.0, -657.2), 1.5, 0.45, fl, ash)
	_pier(k, Vector2(-2561.3, -659.0), 2.3, ash)
	_pier(k, Vector2(-2557.7, -658.1), 2.3, ash)
	return Landmarks._batch(k, "St Nicholas Strood")


## All Saints, Frindsbury, on the hill above the river: knapped flint with stone dressings, red-brown tiled
## nave and lower chancel with flint gables, a flat-roofed south aisle, and a buttressed west tower carrying
## a tall grey shingled spire (about as tall as the tower).
## u runs west, v north. Tower and spire heights are judged from photos against the LIDAR nave ridge.
static func _all_saints() -> Node3D:
	var k := _kit(Vector2(-1669.49, -1152.90), Vector2(-0.8839, -0.4677), 38.6)
	var fl := m("flint")
	var ash := m("ashlar")
	var tile := m("tile_red")
	# nave
	_blk(k, -9.0, 12.4, -4.6, 4.6, -0.6, 6.6, fl)
	_gable(k, -9.2, 12.4, -5.0, 5.0, 6.6, 3.7, tile)
	_gwall(k, -9.2, 12.4, -5.0, 5.0, 6.6, 3.7, fl)
	# chancel
	_blk(k, -19.1, -9.0, -4.4, 4.5, -0.6, 5.0, fl)
	_gable(k, -19.1, -9.0, -4.8, 4.9, 5.0, 3.3, tile)
	_gwall(k, -19.1, -9.0, -4.8, 4.9, 5.0, 3.3, fl)
	_blk(k, -19.32, -19.1, -0.25, 0.3, 8.2, 9.3, ash, false)
	_blk(k, -19.32, -19.1, -0.6, 0.65, 8.65, 8.9, ash, false)
	# north aisle under a lean-to
	_blk(k, -13.0, 12.4, 4.6, 10.5, -0.6, 4.3, fl)
	_lean(k, -13.2, 12.4, 4.5, 6.3, 10.8, 4.3, tile)
	for u: float in [-9.0, -3.0, 3.0, 9.0]:
		_swin(k, u, 1.2, 1.3, 2.2, 10.5, 1.0)
	# south aisle, flat leaded roof behind a stone-coped parapet
	_blk(k, -8.7, 8.2, -10.4, -4.6, -0.6, 4.7, fl)
	_blk(k, -8.9, 8.4, -10.6, -4.6, 4.7, 4.9, ash, false)
	_blk(k, -8.5, 8.0, -10.2, -4.6, 4.9, 4.98, "lead", false)
	for u: float in [-5.6, 0.0, 5.6]:
		_swin(k, u, 1.1, 1.6, 2.7, -10.4, -1.0)
	for u: float in [-8.7, -2.8, 2.8, 8.2]:
		_blk(k, u - 0.35, u + 0.35, -11.2, -10.4, -0.6, 3.6, fl, false)
		_blk(k, u - 0.4, u + 0.4, -11.25, -10.4, 3.6, 3.8, ash, false)
	for u: float in [-16.5, -12.5]:
		_swin(k, u, 1.6, 0.8, 2.4, -4.4, -1.0)
	# east end: three-light window in stone, round window in the gable
	_swin(k, 0.05, 1.7, 2.6, 3.4, -19.1, -1.0, true)
	for j: float in [-0.45, 0.45]:
		_win(k, 0.05 + j, 1.7, 0.1, 2.3, -19.28, true, ash)
	_disc(k, 0.05, 6.4, 0.75, -19.24, true, ash)
	_disc(k, 0.05, 6.4, 0.5, -19.3, true, "glass")
	_quoin(k, -19.1, -4.4, -1.0, -1.0, 0.0, 5.0, ash)
	_quoin(k, -19.1, 4.5, -1.0, 1.0, 0.0, 5.0, ash)
	# west tower and spire
	var tu0 := 12.4
	var tu1 := 19.0
	var tv0 := -2.7
	var tv1 := 4.3
	var TH := 13.5
	_blk(k, tu0, tu1, tv0, tv1, -0.6, TH, fl)
	_blk(k, tu0 - 0.1, tu1 + 0.1, tv0 - 0.1, tv1 + 0.1, 8.6, 8.85, ash, false)
	_blk(k, tu0 - 0.12, tu1 + 0.12, tv0 - 0.12, tv1 + 0.12, TH - 0.3, TH, ash, false)
	k.merlons(tu0 + 0.4, tv0 + 0.4, tu1 - 0.4, tv0 + 0.4, TH - 0.5, fl)
	k.merlons(tu0 + 0.4, tv1 - 0.4, tu1 - 0.4, tv1 - 0.4, TH - 0.5, fl)
	k.merlons(tu1 - 0.4, tv0 + 1.2, tu1 - 0.4, tv1 - 1.2, TH - 0.5, fl)
	k.merlons(tu0 + 0.4, tv0 + 1.2, tu0 + 0.4, tv1 - 1.2, TH - 0.5, fl)
	_quoin(k, tu1, tv0, 1.0, -1.0, 0.0, TH - 0.3, ash)
	_quoin(k, tu1, tv1, 1.0, 1.0, 0.0, TH - 0.3, ash)
	# stepped buttresses on the west corners
	for v: float in [tv0, tv1]:
		var sv := -1.0 if v == tv0 else 1.0
		_blk(k, tu1, tu1 + 1.3, v - 0.45, v + 0.45, -0.6, 4.2, fl, false)
		_blk(k, tu1, tu1 + 0.8, v - 0.45, v + 0.45, 4.2, 7.6, fl, false)
		_blk(k, tu1 - 0.9, tu1, minf(v, v + sv * 1.2), maxf(v, v + sv * 1.2), -0.6, 4.2, fl, false)
		_blk(k, tu1, tu1 + 1.35, v - 0.5, v + 0.5, 4.2, 4.4, ash, false)
	var cu := (tu0 + tu1) * 0.5
	var cv := (tv0 + tv1) * 0.5
	var sh := m("shingle")
	k.cyl(cu, TH, cv, 2.2, 3.25, 2.4, sh, 8)
	k.cyl(cu, TH + 2.4, cv, 0.08, 2.2, 10.4, sh, 8)
	k.cyl(cu, TH + 12.8, cv, 0.04, 0.05, 1.8, "lead")
	k.box(cu, TH + 14.2, cv, 0.7, 0.08, 0.08, "lead", false)
	for j: float in [-0.7, 0.7]:
		_swin(k, cu + j, 10.0, 0.6, 2.0, tv0, -1.0, false, true, "", "dark")
		_swin(k, cu + j, 10.0, 0.6, 2.0, tv1, 1.0, false, true, "", "dark")
		_swin(k, cv + j, 10.0, 0.6, 2.0, tu1, 1.0, true, true, "", "dark")
	_swin(k, cv, 0.0, 1.6, 2.8, tu1, 1.0, true, true, "", m("door_oak"))
	_swin(k, cv, 4.6, 1.4, 2.6, tu1, 1.0, true)
	return Landmarks._batch(k, "All Saints Frindsbury")


## St Michael and All Angels, Cuxton: small flint church on the hillside with stone dressings, a squat
## battlemented ragstone west tower, dark tiled nave and lower chancel with flint gables, lean-to aisle and
## a little gabled porch. u runs towards the chancel (south-east), v "south".
static func _cuxton() -> Node3D:
	var k := _kit(Vector2(-5227.82, 2057.38), Vector2(0.6635, 0.7482), 29.0)
	var fl := m("flint")
	var ash := m("ashlar")
	var rag := m("rag")
	var tile := m("tile_dark")
	_blk(k, -8.7, 4.0, -5.8, 0.9, -0.6, 5.0, fl)
	_gable(k, -8.7, 4.2, -6.1, 1.2, 5.0, 4.1, tile)
	_gwall(k, -8.7, 4.2, -6.1, 1.2, 5.0, 4.1, fl)
	_blk(k, -8.7, 3.8, 0.9, 6.2, -0.6, 3.0, fl)
	_lean(k, -8.8, 3.9, 0.8, 5.2, 6.5, 3.0, tile)
	_blk(k, 4.0, 12.1, -5.8, 0.5, -0.6, 4.2, fl)
	_gable(k, 4.0, 12.15, -6.1, 0.8, 4.2, 3.4, tile)
	_gwall(k, 4.0, 12.15, -6.1, 0.8, 4.2, 3.4, fl)
	_blk(k, 3.8, 10.3, 0.5, 8.2, -0.6, 3.6, fl)
	_gable(k, 3.6, 10.5, 0.5, 8.25, 3.6, 2.6, tile, true)
	_gwall(k, 3.6, 10.5, 0.5, 8.25, 3.6, 2.6, fl, true)
	_blk(k, -6.8, -2.1, -8.2, -5.8, -0.6, 2.8, fl)
	_gable(k, -7.0, -1.9, -8.25, -5.8, 2.8, 1.6, tile, true)
	_gwall(k, -7.0, -1.9, -8.25, -5.8, 2.8, 1.6, fl, true)
	_swin(k, -4.45, 0.0, 1.1, 2.1, -8.2, -1.0, false, true, "", m("door_oak"))
	var tu0 := -12.7
	var tu1 := -8.2
	var tv0 := -3.5
	var tv1 := 1.3
	_blk(k, tu0, tu1, tv0, tv1, -0.6, 12.0, rag)
	_blk(k, tu0 - 0.1, tu1 + 0.1, tv0 - 0.1, tv1 + 0.1, 11.7, 12.0, ash, false)
	_blk(k, tu0 - 0.08, tu1 + 0.08, tv0 - 0.08, tv1 + 0.08, 7.6, 7.8, ash, false)
	_tower_top(k, tu0, tu1, tv0, tv1, 12.0, rag)
	_quoin(k, tu0, tv0, -1.0, -1.0, 0.0, 11.7, ash)
	_quoin(k, tu0, tv1, -1.0, 1.0, 0.0, 11.7, ash)
	_quoin(k, tu1, tv0, 1.0, -1.0, 9.2, 11.7, ash)
	_quoin(k, tu1, tv1, 1.0, 1.0, 9.2, 11.7, ash)
	var cv := (tv0 + tv1) * 0.5
	var cu := (tu0 + tu1) * 0.5
	_swin(k, cv, 8.6, 0.7, 1.6, tu0, -1.0, true, true, "", "dark")
	_swin(k, cu, 8.6, 0.7, 1.6, tv1, 1.0, false, true, "", "dark")
	_swin(k, cu, 8.6, 0.7, 1.6, tv0, -1.0, false, true, "", "dark")
	_swin(k, cv, 3.2, 1.0, 2.2, tu0, -1.0, true)
	for u: float in [-5.5, -1.0]:
		_swin(k, u, 1.0, 1.4, 1.5, 6.2, 1.0, false, false)
	for u: float in [5.6, 8.5]:
		_swin(k, u, 1.0, 1.0, 1.7, 8.2, 1.0, false, false)
	for u: float in [6.0, 10.0]:
		_swin(k, u, 1.3, 0.7, 2.0, -5.8, -1.0)
	_swin(k, -2.6, 1.6, 2.0, 2.6, 12.1, 1.0, true)
	_quoin(k, 12.1, -5.8, 1.0, -1.0, 0.0, 4.2, ash)
	_quoin(k, 12.1, 0.5, 1.0, 1.0, 0.0, 4.2, ash)
	return Landmarks._batch(k, "St Michael Cuxton")


# ---------------------------------------------------------------- Temple Manor

## Temple Manor, Knight Road: the 13th-century Templars' hall of pale flint and ragstone rubble with stone
## lancets under a steep old brown-tiled roof, with 17th-century red brick additions at both ends (the taller
## gabled block on the west, a lower hipped one with a glazed white upper room on the east), a brick stack on
## the ridge, and a timber stair and tiled porch up to the first-floor hall on the lawn side.
## u runs west, v north.
static func _temple_manor() -> Node3D:
	var k := _kit(Vector2(-2813.70, 63.70), Vector2(-0.9999, -0.0148), 5.6)
	var brick := m("brick_red")
	var tile := m("tile_brown")
	var rag := m("rag_pale")
	# stone hall
	_blk(k, -6.2, 4.2, -4.3, 4.3, -0.6, 5.6, rag)
	_gable(k, -6.2, 4.2, -4.6, 4.6, 5.6, 3.6, tile)
	for u: float in [-4.6, -1.8]:
		_swin(k, u, 3.0, 0.45, 1.7, 4.3, 1.0)
		_swin(k, u, 3.0, 0.45, 1.7, -4.3, -1.0)
	_swin(k, 1.4, 3.0, 0.45, 1.7, -4.3, -1.0)
	for u: float in [-4.6, -1.8, 1.4]:
		_win(k, u, 0.5, 0.3, 0.9, -4.36)
	_swin(k, -3.0, 0.3, 1.2, 1.5, 4.3, 1.0, false, true, "", "dark")
	# west brick block, gables to north and south
	_blk(k, 4.2, 10.1, -4.75, 4.75, -0.6, 7.0, brick)
	_gable(k, 4.0, 10.3, -4.8, 4.8, 7.0, 2.9, tile, true)
	_gwall(k, 4.0, 10.3, -4.8, 4.8, 7.0, 2.9, brick, true)
	for v: float in [-4.75, 4.75]:
		var sv := signf(v)
		for lvl: float in [1.2, 3.9, 6.0]:
			_swin(k, 7.15, lvl, 1.9 if lvl < 5.0 else 1.2, 1.1, v, sv, false, false, m("paint"))
		_blk(k, 4.2, 10.1, minf(v, v + sv * 0.06), maxf(v, v + sv * 0.06), 3.1, 3.3, brick, false)
		_blk(k, 4.2, 10.1, minf(v, v + sv * 0.06), maxf(v, v + sv * 0.06), 5.5, 5.7, brick, false)
	for lvl: float in [1.2, 3.9]:
		_swin(k, 0.0, lvl, 1.9, 1.1, 10.1, 1.0, true, false, m("paint"))
	# east brick addition, lower, hipped, with the glazed upper room
	_blk(k, -10.1, -6.2, -4.0, 4.0, -0.6, 4.6, brick)
	_hip(k, -10.4, -5.9, -4.3, 4.3, 4.6, 2.6, tile, 0.12)
	_blk(k, -10.18, -6.2, -4.08, 4.08, 3.0, 4.3, m("paint"), false)
	_win(k, 0.0, 3.15, 6.6, 1.0, -10.2, true, "glass")
	_win(k, -8.2, 3.15, 3.0, 1.0, 4.1, false, "glass")
	_win(k, -8.2, 3.15, 3.0, 1.0, -4.1, false, "glass")
	_win(k, 0.0, 0.0, 1.0, 2.0, -10.16, true)
	# brick stack on the ridge where the hall meets the west block
	_blk(k, 3.4, 4.6, -0.6, 0.6, 7.0, 11.2, brick, false)
	_blk(k, 3.3, 4.7, -0.7, 0.7, 11.2, 11.4, brick, false)
	_blk(k, 3.6, 4.4, -0.4, 0.4, 11.4, 11.9, brick, false)
	# timber stair and porch to the first-floor door (north side)
	var tm := m("timber")
	_blk(k, 0.2, 2.6, 4.3, 6.3, 2.5, 2.7, tm, false)
	for u: float in [0.3, 2.5]:
		_blk(k, u - 0.08, u + 0.08, 6.14, 6.3, 0.0, 4.6, tm, false)
		_blk(k, u - 0.08, u + 0.08, 4.3, 4.46, 2.7, 4.6, tm, false)
	_blk(k, 0.2, 2.6, 6.2, 6.3, 3.5, 3.6, tm, false)
	_blk(k, 0.2, 2.6, 6.2, 6.3, 4.5, 4.62, tm, false)
	_gable(k, 0.0, 2.8, 4.3, 6.6, 4.6, 1.2, tile, true)
	_win(k, 1.4, 2.7, 1.0, 1.9, 4.36, false, m("door_oak"))
	for i in 6:
		_blk(k, 2.6 + i * 0.45, 3.05 + i * 0.45, 5.2, 6.3, 2.25 - i * 0.42, 2.45 - i * 0.42, tm, false)
	for i in 3:
		_blk(k, 2.9 + i * 0.9, 3.0 + i * 0.9, 6.22, 6.3, 2.2 - i * 0.84, 3.3 - i * 0.84, tm, false)
	_win(k, 1.4, 0.0, 1.5, 1.6, 4.36)
	return Landmarks._batch(k, "Temple Manor")


# ---------------------------------------------------------------- Upnor

## The Tudor Rose, Upnor High Street: white-rendered pub under an old brown tiled roof with white attic
## dormers and red brick stacks, and the single-storey eight-sided entrance bay painted pale grey with its
## tan lettered fascia band and lead flat, next to the castle wall. v faces the street.
static func _tudor_rose() -> Node3D:
	var k := _kit(Vector2(-270.00, -1796.53), Vector2(0.9661, 0.2580), 11.3)
	var cream := m("render")
	var tile := m("tile_brown")
	var grey := m("render_grey")
	_blk(k, -8.3, 8.3, -6.0, 2.1, -0.6, 5.6, cream)
	_gable(k, -8.35, 8.35, -6.3, 2.4, 5.6, 2.5, tile)
	_gwall(k, -8.35, 8.35, -6.3, 2.4, 5.6, 2.5, cream)
	_blk(k, -8.34, 8.34, 2.1, 2.16, -0.6, 0.5, m("black"), false)
	for u: float in [-4.6, 0.0, 4.6]:
		_blk(k, u - 0.65, u + 0.65, 0.3, 1.7, 5.7, 6.9, m("paint"), false)
		_win(k, u, 5.95, 0.8, 0.8, 1.76, false, "glass")
		_gable(k, u - 0.8, u + 0.8, 0.0, 1.9, 6.9, 0.6, tile, true)
	for u: float in [-6.2, -3.4, 3.2, 6.2]:
		_swin(k, u, 3.4, 1.0, 1.5, 2.1, 1.0, false, false, m("paint"))
		_swin(k, u, 0.9, 1.0, 1.6, 2.1, 1.0, false, false, m("paint"))
	for u: float in [-7.4, 7.4]:
		_blk(k, u - 0.45, u + 0.45, -2.4, -1.5, 6.8, 9.3, m("brick_red"), false)
		_blk(k, u - 0.52, u + 0.52, -2.47, -1.43, 9.3, 9.45, m("brick_red"), false)
	# eight-sided entrance bay
	_blk(k, -2.1, 1.3, 2.1, 5.2, -0.6, 3.0, grey)
	k.cyl(-0.4, 0.0, 3.0, 3.0, 3.0, 3.0, grey, 8)
	k.cyl(-0.4, 3.0, 3.0, 3.15, 3.15, 0.55, m("sign_tan"), 8)
	k.cyl(-0.4, 3.55, 3.0, 3.3, 3.3, 0.12, m("paint"), 8)
	k.cyl(-0.4, 3.67, 3.0, 0.9, 3.2, 0.8, "lead", 8)
	_win(k, -0.4, 0.0, 1.1, 2.2, 5.86)
	_win(k, -0.4, 2.25, 1.1, 0.45, 5.86, false, "glass")
	_win(k, -2.6, 1.0, 0.9, 1.4, 4.9, false, "glass")
	_win(k, 1.8, 1.0, 0.9, 1.4, 4.9, false, "glass")
	# hanging sign on the front wall
	_blk(k, 6.9, 7.0, 2.1, 3.2, 4.7, 4.8, "dark", false)
	_blk(k, 6.88, 7.02, 2.3, 3.1, 3.6, 4.7, m("sign_red"), false)
	return Landmarks._batch(k, "Tudor Rose")


## The Kings Arms, Upnor: two-storey brown brick pub with red brick bands and corners under hipped brown
## tiled roofs, the two front bays standing forward under their own hips, white-painted ground-floor
## window bands and central door, tall brick stacks, and the pub sign on a white post.
## v faces the High Street.
static func _kings_arms() -> Node3D:
	var k := _kit(Vector2(-353.00, -1804.40), Vector2(-0.9858, -0.1678), 14.3)
	var brick := m("brick_brown")
	var red := m("brick_red")
	var tile := m("tile_brown")
	var wh := m("paint")
	_blk(k, -9.6, 8.1, -6.8, 5.0, -0.6, 5.6, brick)
	_blk(k, 8.1, 9.6, -6.8, -1.0, -0.6, 5.6, brick)
	_hip(k, -9.9, 9.9, -7.1, 5.3, 5.6, 3.2, tile, 0.3)
	_blk(k, -9.64, 8.14, -6.84, 5.04, 2.95, 3.2, red, false)
	_blk(k, -9.66, 8.16, -6.86, 5.06, 5.35, 5.6, red, false)
	# the two front bays, standing 0.9 m forward under their own hipped roofs
	for b: Array in [[-9.4, -3.3], [1.9, 7.9]]:
		var u0: float = b[0]
		var u1: float = b[1]
		var uc := (u0 + u1) * 0.5
		_blk(k, u0, u1, 5.0, 5.9, -0.6, 5.6, brick)
		_hip(k, u0 - 0.3, u1 + 0.3, 2.4, 6.2, 5.6, 2.5, tile, 0.0)
		_blk(k, u0 - 0.03, u1 + 0.03, 5.0, 5.94, 2.95, 3.2, red, false)
		_quoin(k, u0, 5.9, -1.0, 1.0, 0.0, 5.6, red)
		_quoin(k, u1, 5.9, 1.0, 1.0, 0.0, 5.6, red)
		# white ground-floor window band, sashes above
		_blk(k, uc - 2.3, uc + 2.3, 5.9, 6.0, 0.7, 2.9, wh, false)
		for j: float in [-1.15, 1.15]:
			_win(k, uc + j, 1.0, 1.9, 1.6, 5.98, false, "glass")
		_swin(k, uc, 3.6, 2.2, 1.4, 5.9, 1.0, false, false, wh)
	_swin(k, -0.7, 3.6, 1.2, 1.4, 5.0, 1.0, false, false, wh)
	# central porch bay and door
	_blk(k, -2.2, 0.8, 5.0, 6.6, -0.6, 3.0, wh)
	_blk(k, -2.35, 0.95, 5.0, 6.75, 3.0, 3.2, "lead", false)
	_win(k, -0.7, 0.0, 1.2, 2.2, 6.62)
	for u: float in [-6.0, 4.5]:
		_blk(k, u - 0.5, u + 0.5, -2.2, -1.2, 7.4, 10.4, brick, false)
		_blk(k, u - 0.58, u + 0.58, -2.28, -1.12, 10.4, 10.6, red, false)
	# sign post rising above the porch
	k.cyl(-0.7, 3.2, 6.0, 0.07, 0.08, 4.6, wh)
	_blk(k, -1.3, -0.1, 5.95, 6.05, 6.4, 7.8, m("sign_blue"), false)
	return Landmarks._batch(k, "Kings Arms")


## A ring of battlements round a drum.
static func _ring(k: Landmarks.Kit, u: float, v: float, r: float, h: float, n: int, mat: String) -> void:
	for i in n:
		var a := TAU * (i + 0.5) / n
		k.box(u + cos(a) * (r - 0.4), h, v + sin(a) * (r - 0.4), 0.8, 1.0, 0.8, mat, false)


## Upnor Castle additions (the main block already exists in Landmarks._details): the gatehouse tower on the
## landward wall, ragstone below and red brick above with stone corners, its clock, top gun openings, stair
## turret, bell turret and the brick-walled bridge to the gate; the curtain wall with its brick coping and
## leaning timber palisade; the main block with round stair turrets on the river face; the round-fronted
## north and south towers; and the low water bastion with the timber palisade standing in the river.
## Visual only.
static func _upnor_castle() -> Node3D:
	var g := -1.4
	var gate := Vector2(-221.1, -1875.7)
	var k := _kit(gate, Vector2(-0.3264, 0.9452), g)   # u along the landward wall (southwards), +v landward
	var yard := maxf(Terrain.height(gate.x, gate.y), g + 3.0) - g
	var top := yard + 4.0
	var rag := m("rag")
	var br := m("brick_red")
	var ash := m("ashlar")
	var tim := m("timber")
	# curtain wall: brick coping and the palisade leaning out over the ditch
	_blk(k, -26.5, 26.5, -1.0, 0.0, yard - 1.0, top, rag, false)
	_blk(k, -26.6, 26.6, -1.1, 0.1, top, top + 0.25, br, false)
	for su: float in [-15.2, 15.2]:
		k.box(su, top + 0.5, 0.75, 22.0, 0.12, 1.7, tim, false)
		k.root.get_child(-1).basis = k.basis() * Basis(Vector3.RIGHT, -0.5)
	# gatehouse, well above the wall: ragstone to mid-height, red brick above
	var GH := yard + 13.0
	var GM := yard + 6.5
	_blk(k, -3.5, 3.5, -5.5, 1.2, yard - 1.0, GM, rag, false)
	_blk(k, -3.5, 3.5, -5.5, 1.2, GM, GH, br, false)
	_blk(k, -3.6, 3.6, -5.6, 1.3, GH - 0.3, GH, ash, false)
	_quoin(k, -3.5, 1.2, -1.0, 1.0, yard, GH - 0.3, ash)
	_quoin(k, 3.5, 1.2, 1.0, 1.0, yard, GH - 0.3, ash)
	_quoin(k, -3.5, -5.5, -1.0, -1.0, GM, GH - 0.3, ash)
	_quoin(k, 3.5, -5.5, 1.0, -1.0, GM, GH - 0.3, ash)
	for u: float in [-2.6, 2.6]:
		_blk(k, u - 0.65, u + 0.65, 1.2, 2.4, yard - 1.0, yard + 5.0, rag, false)
		_blk(k, u - 0.7, u + 0.7, 1.2, 2.45, yard + 5.0, yard + 5.2, ash, false)
	_arched(k, 0.0, yard - 0.1, 2.9, 3.9, 1.24, false, ash)
	_arched(k, 0.0, yard, 2.4, 3.4, 1.3)
	_blk(k, -1.1, 1.1, 1.3, 1.42, yard, yard + 2.3, tim, false)
	_disc(k, 0.0, yard + 9.6, 0.85, 1.24, false, ash)
	_disc(k, 0.0, yard + 9.6, 0.68, 1.28, false, m("paint"))
	_win(k, 0.0, yard + 9.6, 0.07, 0.5, 1.37)
	_win(k, 0.0, yard + 5.3, 0.6, 0.9, 1.26)
	for u: float in [-1.7, 1.7]:
		_swin(k, u, GH - 2.0, 1.0, 0.7, 1.2, 1.0, false, false, "", "dark")
		_swin(k, u, GH - 2.0, 1.0, 0.7, -5.5, -1.0, false, false, "", "dark")
	for v: float in [-3.6, -0.7]:
		_win(k, v, GH - 2.0, 1.0, 0.7, -3.56, true)
		_win(k, v, GH - 2.0, 1.0, 0.7, 3.56, true)
	# stair turret at a rear corner, taller than the tower
	_blk(k, 2.2, 4.6, -7.2, -4.8, yard - 1.0, GM, rag, false)
	_blk(k, 2.2, 4.6, -7.2, -4.8, GM, GH + 1.6, br, false)
	_blk(k, 2.1, 4.7, -7.3, -4.7, GH + 1.6, GH + 1.85, ash, false)
	# timber bell turret and flagstaff
	_blk(k, -0.8, 0.8, -3.0, -1.4, GH, GH + 2.0, m("paint"), false)
	_hip(k, -1.0, 1.0, -3.2, -1.2, GH + 2.0, 1.1, "lead")
	k.cyl(0.0, GH + 3.1, -2.2, 0.04, 0.05, 3.5, m("paint"))
	# brick parapets of the bridge across the ditch to the gate
	for u: float in [-2.1, 2.1]:
		_blk(k, u - 0.2, u + 0.2, 2.45, 11.0, yard - 1.2, yard + 0.9, br, false)
		_blk(k, u - 0.26, u + 0.26, 2.45, 11.0, yard + 0.9, yard + 1.0, ash, false)
	# river side: u runs south along the river front, +v landward
	var river := Vector2(-0.382, 0.924)
	# main block between the towers, the tallest mass after the gatehouse, with two round stair turrets
	k.c = Vector2(-201.6, -1868.85)
	k.ax = river
	k.ay = Vector2(-river.y, river.x)
	var MH := yard + 10.0
	_blk(k, -13.0, 13.0, -5.5, 5.5, 0.0, MH, rag, false)
	_blk(k, -13.15, 13.15, -5.65, 5.65, MH - 0.4, MH, ash, false)
	_blk(k, -12.3, 12.3, -4.8, 4.8, MH, MH + 0.1, "lead", false)
	_tower_top(k, -13.0, 13.0, -5.5, 5.5, MH, rag)
	for su: float in [-11.0, 11.0]:
		k.cyl(su, 0.0, -5.5, 2.0, 2.0, MH + 2.5, rag, 12)
		k.cyl(su, MH + 2.2, -5.5, 2.1, 2.1, 0.3, ash, 12)
		_ring(k, su, -5.5, 2.0, MH + 2.5, 6, rag)
	for i in 5:
		for h: float in [3.5, 6.5]:
			_swin(k, -7.0 + i * 3.5, yard + h, 1.0, 1.6, -5.5, -1.0, false, false)
			_swin(k, -7.0 + i * 3.5, yard + h, 1.0, 1.6, 5.5, 1.0, false, false)
	# north and south towers (river ends of the side walls), round to the river
	var TT := yard + 8.0
	for p: Vector2 in [Vector2(-187.5, -1889.5), Vector2(-205.5, -1844.0)]:
		k.c = p
		_blk(k, -3.0, 3.0, -3.5, 3.5, 0.0, TT, rag, false)
		k.cyl(0.0, 0.0, -3.5, 3.0, 3.0, TT, rag, 14)
		_blk(k, -3.1, 3.1, -3.5, 3.6, TT - 0.35, TT, ash, false)
		k.cyl(0.0, TT - 0.35, -3.5, 3.1, 3.1, 0.35, ash, 14)
		k.merlons(-2.6, 3.05, 2.6, 3.05, TT, rag)
		k.merlons(-2.55, -3.0, -2.55, 2.2, TT, rag)
		k.merlons(2.55, -3.0, 2.55, 2.2, TT, rag)
		for i in 5:
			var a := PI + PI * (i + 0.5) / 5.0
			k.box(cos(a) * 2.6, TT, -3.5 + sin(a) * 2.6, 0.8, 1.1, 0.8, rag, false)
		for h: float in [TT - 6.0, TT - 2.8]:
			_win(k, 0.0, h, 0.7, 1.3, -6.5)
			_win(k, 0.0, h, 0.8, 1.3, 3.56)
	# water bastion: low angled walls out to the point in the river, and the timber palisade in the water
	var apex := Vector2(-168.6, -1860.2)
	for a: Vector2 in [Vector2(-185.7, -1891.1), Vector2(-203.3, -1841.1)]:
		var f := _face(k, a, apex, Vector2(-190.0, -1865.0))
		var L: float = f[0]
		var s: float = f[1]
		_blk(k, -L * 0.5, L * 0.5, -1.2, 0.0, 0.0, 5.6, rag, false)
		_blk(k, -L * 0.5, L * 0.5, -1.3, 0.1, 5.6, 5.8, ash, false)
		k.merlons(-L * 0.5 + 0.5, -0.6, L * 0.5 - 0.5, -0.6, 5.8, rag)
		var n := int((L + 5.0) / 1.5)
		for i in n:
			var u := (-L * 0.5 + (i + 0.5) * 1.5) * s
			k.box(u, -1.0, 6.0, 0.28, 4.6, 0.2, tim, false)
		k.box(2.5 * s, 2.6, 6.0, L + 5.0, 0.22, 0.12, tim, false)
		k.box(2.5 * s, 1.2, 6.0, L + 5.0, 0.22, 0.12, tim, false)
	return Landmarks._batch(k, "Upnor Castle towers")


## Upnor High Street: the cobbled lane is lined with white weatherboarded and rendered cottages between
## yellow and brown brick ones. Thin facing panels on the street walls of the mapped terraces, house by
## house (weatherboard over a white-painted ground floor, cream render, or stock brick), each with
## white-framed sash windows and a painted door. Visual only; the mapped blocks stay as they are.
static func _upnor_fronts() -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 12.0)
	var faces := [
		[Vector2(-299.65, -1797.71), Vector2(-351.5, -1815.7), Vector2(-324.0, -1812.1), 13.3, 4.4],
		[Vector2(-311.3, -1795.5), Vector2(-339.8, -1804.65), Vector2(-327.3, -1795.0), 12.7, 4.9],
		[Vector2(-310.2, -1791.6), Vector2(-298.4, -1788.3), Vector2(-305.65, -1785.15), 12.0, 5.1],
	]
	var doors := [m("sign_blue"), m("black"), m("sign_red"), m("door_oak")]
	var hn := 0
	for fc: Array in faces:
		k.y0 = fc[3]
		var H: float = fc[4]
		var f := _face(k, fc[0], fc[1], fc[2])
		var L: float = f[0]
		var n := maxi(1, roundi(L / 5.2))
		var w := L / n
		for i in n:
			hn += 1
			var u := -L * 0.5 + (i + 0.5) * w
			match i % 3:
				0:
					_panel(k, u, 0.0, w - 0.12, 2.5, m("render"), 0.1)
					_panel(k, u, 2.5, w - 0.12, H - 2.5, m("board"), 0.12)
					for j in int((H - 2.5) / 0.4):
						_panel(k, u, 2.5 + j * 0.4, w - 0.12, 0.035, m("paint_grey"), 0.13)
				1:
					_panel(k, u, 0.0, w - 0.12, H, m("brick_stock") if hn % 2 == 0 else m("brick_brown"), 0.08)
				2:
					_panel(k, u, 0.0, w - 0.12, H, m("render"), 0.1)
			_panel(k, u, 0.0, w - 0.1, 0.35, m("black"), 0.15)
			for su: float in [-0.24, 0.24]:
				_sash(k, u + su * w, H - 2.0, 0.85, 1.25, 0.15)
			_sash(k, u - 0.22 * w, 0.9, 0.95, 1.3, 0.15)
			_panel(k, u + 0.24 * w, 0.0, 1.1, 2.15, m("paint"), 0.15)
			_panel(k, u + 0.24 * w, 0.0, 0.9, 2.0, doors[hn % 4], 0.19)
	return Landmarks._batch(k, "Upnor High Street fronts")


## Strood Sports Centre, Watling Street: a long low brown brick building; three parallel dark pitched roofs
## over the pool and halls at the Watling Street end, a pale flat-roofed middle, and the tall grey-clad
## sports hall at the south end (roof forms from the aerial view, hall height from LIDAR). u runs south,
## v west. Visual only, laid over the mapped block.
static func _leisure_centre() -> Node3D:
	var k := _kit(Vector2(-3215.75, -668.25), Vector2(-0.0716, 0.9974), 33.2)
	var brick := m("brick_brown")
	var sl := m("slate")
	_blk(k, -56.1, -20.8, -23.8, 2.3, 0.0, 6.4, brick, false)
	for i in 3:
		var v0 := -23.9 + i * 8.75
		_gable(k, -56.4, -20.6, v0, v0 + 8.75, 6.4, 2.4, sl)
		_gwall(k, -56.4, -20.6, v0, v0 + 8.75, 6.4, 2.4, brick)
	_blk(k, -20.9, 28.2, -22.5, 24.1, 0.0, 5.3, brick, false)
	_blk(k, -21.1, 28.2, -22.7, 24.3, 5.3, 5.7, m("roof_pale"), false)
	_blk(k, 28.1, 56.1, -18.0, 26.1, 0.0, 10.2, m("clad_grey"), false)
	_blk(k, 28.0, 56.2, -18.1, 26.2, 0.0, 3.0, brick, false)
	_gable(k, 28.0, 56.3, -18.3, 26.4, 10.2, 1.1, "roof_grey")
	# entrance and windows on the east (London Road) side
	_win(k, -38.0, 0.0, 5.0, 2.6, -23.86, false, "glass")
	for i in 6:
		_win(k, -52.0 + i * 5.5, 3.2, 3.2, 1.6, -23.86, false, "glass")
	return Landmarks._batch(k, "Strood Sports Centre")


# ---------------------------------------------------------------- Strood shops and station

## Tesco, Commercial Road: pale fascia along the road and car-park sides, a blue sign panel with a red
## stripe on each, and a glazed canopy over the entrance lobby. Brand colours only, no artwork.
static func _tesco() -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 3.6)
	var inside := Vector2(-2678.5, -571.5)
	var top := 6.8
	var pale := m("fascia_pale")
	var f := _face(k, Vector2(-2690.5, -534.3), Vector2(-2635.6, -571.9), inside)
	_panel(k, 0.0, top - 1.3, f[0], 1.4, pale)
	_panel(k, 0.0, top - 1.5, 12.0, 2.0, m("tesco_blue"), 0.22)
	_panel(k, 0.0, top - 1.75, 12.0, 0.3, m("tesco_red"), 0.24)
	f = _face(k, Vector2(-2717.9, -572.8), Vector2(-2703.8, -552.9), inside)
	_panel(k, 0.0, top - 1.3, f[0], 1.4, pale)
	# entrance lobby face
	f = _face(k, Vector2(-2702.1, -542.8), Vector2(-2697.0, -535.7), inside)
	_panel(k, 0.0, top - 1.3, f[0], 1.4, pale)
	_panel(k, 0.0, top - 1.5, 7.0, 2.0, m("tesco_blue"), 0.22)
	_panel(k, 0.0, top - 1.75, 7.0, 0.3, m("tesco_red"), 0.24)
	_panel(k, 0.0, 0.0, 6.0, 3.0, "glass", 0.1)
	k.box(0.0, 3.3, 1.3, 9.0, 0.2, 2.6, "glass", false)
	for u: float in [-4.2, 4.2]:
		k.cyl(u, 0.0, 2.4, 0.07, 0.07, 3.3, "steel")
	return Landmarks._batch(k, "Tesco Strood")


## Morrisons, Knight Road: the two glazed corner drums with flat caps and masts seen from the road and in
## aerial views, a glazed walkway canopy along the car-park front, green fascia and a yellow sign panel.
static func _morrisons() -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 4.4)
	var inside := Vector2(-2551.5, -332.7)
	var top := 8.15
	var gg := m("glass_green")
	var f := _face(k, Vector2(-2602.8, -334.6), Vector2(-2565.6, -375.5), inside)
	var L: float = f[0]
	_panel(k, 0.0, top - 1.3, L, 1.4, m("morr_green"))
	_panel(k, 0.0, top - 1.6, 10.0, 2.2, m("morr_yellow"), 0.22)
	k.box(0.0, 3.5, 1.6, L - 14.0, 0.22, 3.2, gg, false)
	for i in 6:
		k.cyl(-(L - 16.0) * 0.5 + i * (L - 16.0) / 5.0, 0.0, 3.0, 0.08, 0.08, 3.5, "steel")
	for d: Array in [[Vector2(-2607.5, -328.5), 6.7], [Vector2(-2557.0, -377.0), 7.2]]:
		k.c = d[0]
		k.ax = Vector2.RIGHT
		k.ay = Vector2.DOWN
		var r: float = d[1]
		k.cyl(0, 0.0, 0, r, r, 9.6, gg, 20)
		for h: float in [3.2, 6.4]:
			k.cyl(0, h, 0, r + 0.06, r + 0.06, 0.25, "steel", 20)
		k.cyl(0, 9.6, 0, r + 1.0, r + 1.0, 0.4, "roof_grey", 20)
		k.cyl(0, 10.0, 0, 0.07, 0.1, 5.0, "steel")
	return Landmarks._batch(k, "Morrisons Strood")


## Asda, Strood High Street: pale fascia and green sign panel on the street front.
static func _asda() -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 4.8)
	var f := _face(k, Vector2(-2518.9, -681.0), Vector2(-2460.5, -665.4), Vector2(-2485.6, -690.6))
	_panel(k, 0.0, 3.7, f[0], 1.1, m("fascia_pale"), 0.1)
	_panel(k, 0.0, 3.6, 9.0, 1.6, m("asda_green"), 0.14)
	return Landmarks._batch(k, "Asda Strood")


## Aldi, Friary Place: dark blue fascia on the two sides seen from the road and car park, with a square
## sign panel (blue with orange and light blue stripes) by the corner.
static func _aldi() -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 3.2)
	var inside := Vector2(-2350.1, -670.2)
	var a := Vector2(-2344.9, -642.1)
	var b := Vector2(-2321.4, -664.7)
	var c := Vector2(-2355.4, -698.5)
	for e: Array in [[b, a], [b, c]]:
		var f := _face(k, e[0], e[1], inside)
		var L: float = f[0]
		var s: float = f[1]
		_panel(k, 0.0, 4.3, L, 1.0, m("aldi_blue"), 0.1)
		var u := (0.12 - 0.5) * L * s
		_panel(k, u, 2.3, 2.6, 2.9, m("aldi_blue"), 0.12)
		_panel(k, u, 2.75, 2.2, 0.3, m("aldi_orange"), 0.14)
		_panel(k, u, 3.25, 2.2, 0.3, m("aldi_cyan"), 0.14)
	return Landmarks._batch(k, "Aldi Strood")


## Strood Retail Park, Commercial Road: the two pale clad sheds facing each other across the car park, each
## with a dark canopy line and a row of unit sign panels above it (plain brand colours; unit order approximate).
static func _retail_park() -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 4.0)
	var clad := m("clad_grey")
	var sp := m("sign_pale")
	# west shed (Matalan)
	var f := _face(k, Vector2(-2531.9, -459.2), Vector2(-2476.6, -516.9), Vector2(-2522.5, -505.5))
	var L: float = f[0]
	var s: float = f[1]
	_panel(k, 0.0, 5.6, L, 0.45, m("band_dark"), 0.3)
	_panel(k, 0.0, 6.05, L, 2.3, clad, 0.1)
	_panel(k, 0.0, 6.3, 16.0, 1.8, m("navy"), 0.16)
	_panel(k, (0.85 - 0.5) * L * s, 6.3, 9.0, 1.8, sp, 0.16)
	_panel(k, (0.15 - 0.5) * L * s, 6.3, 9.0, 1.8, sp, 0.16)
	# east terrace (Argos, B&M, M&S Foodhall and others)
	f = _face(k, Vector2(-2484.5, -404.8), Vector2(-2369.6, -521.7), Vector2(-2407.0, -449.0))
	L = f[0]
	s = f[1]
	_panel(k, 0.0, 5.6, L, 0.45, m("band_dark"), 0.3)
	_panel(k, 0.0, 6.05, L, 2.7, clad, 0.1)
	var units := [[0.09, sp, ""], [0.27, m("argos_red"), ""], [0.5, m("bm_orange"), m("bm_blue")], [0.74, m("black"), ""], [0.91, sp, ""]]
	for un: Array in units:
		var t: float = un[0]
		var u := (t - 0.5) * L * s
		_panel(k, u, 6.4, 13.0, 2.0, un[1], 0.16)
		if un[2] != "":
			_panel(k, u, 6.4, 13.0, 0.45, un[2], 0.18)
	for i in 9:
		_panel(k, (i / 8.0 - 0.5) * (L - 1.0), 0.0, 0.6, 8.75, m("clad_pale"), 0.12)
	return Landmarks._batch(k, "Strood Retail Park")


## Strood station footbridge: the two modern red brick lift towers with oversailing flat caps and the grey
## glazed bridge between them (the mapped lift and bridge blocks are kept; this dresses them). Visual only.
static func _station() -> Node3D:
	var k := _kit(Vector2(-2100.09, -694.54), Vector2(-0.7147, 0.6995), 5.9)
	var brick := m("brick_mod")
	var mg := m("metal_grey")
	_blk(k, -3.4, 3.4, -1.9, 1.9, 0.0, 9.0, brick, false)
	_blk(k, -4.1, 4.1, -2.6, 2.6, 9.0, 9.3, "roof_grey", false)
	_blk(k, -3.45, 3.45, -1.95, 1.95, 6.4, 8.2, "glass", false)
	k.c = Vector2(-2091.00, -684.95)
	k.ax = Vector2(0.7154, -0.6987)
	k.ay = Vector2(-k.ax.y, k.ax.x)
	_blk(k, -3.1, 3.1, -1.6, 1.6, 0.0, 9.0, brick, false)
	_blk(k, -3.8, 3.8, -2.3, 2.3, 9.0, 9.3, "roof_grey", false)
	_blk(k, -3.15, 3.15, -1.65, 1.65, 6.4, 8.2, "glass", false)
	k.c = Vector2(-2096.60, -688.50)
	k.ax = Vector2(-0.7021, -0.7121)
	k.ay = Vector2(-k.ax.y, k.ax.x)
	_blk(k, -5.0, 5.0, -1.6, 1.6, 5.6, 6.2, mg, false)
	_blk(k, -5.0, 5.0, -1.62, 1.62, 6.2, 8.0, "glass", false)
	_blk(k, -5.2, 5.2, -1.9, 1.9, 8.0, 8.25, mg, false)
	for i in 6:
		_blk(k, -5.0 + i * 2.0 - 0.06, -5.0 + i * 2.0 + 0.06, -1.66, 1.66, 6.2, 8.0, mg, false)
	return Landmarks._batch(k, "Strood station footbridge")


## Strood High Street centre: the 1960s parade on the north-west side (Iceland, Boots, Sports Direct) in brown
## brick with long bands of white-framed windows over blue-grey panels, shopfronts, fascias and a canopy; and
## the Community Hub and library front: dark brick beside a dark glazed wall with blue and green fins.
## Facing panels on the mapped blocks, brand colours only. Visual only.
static func _high_street() -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 3.8)
	var brick := m("brick_brown")
	var wh := m("paint")
	var pale := m("fascia_pale")
	# Iceland: shop, fascia, two window bands with a spandrel between
	var f := _face(k, Vector2(-2341.1, -556.7), Vector2(-2357.0, -572.7), Vector2(-2362.0, -556.0))
	var L: float = f[0]
	_panel(k, 0.0, 3.9, L, 3.5, brick, 0.06)
	_panel(k, 0.0, 0.25, L - 0.8, 2.6, "glass", 0.08)
	_panel(k, 0.0, 2.95, L, 0.95, pale, 0.2)
	_panel(k, 0.0, 3.02, 7.0, 0.8, m("sign_red"), 0.24)
	_panel(k, 0.0, 4.2, L - 1.4, 3.0, wh, 0.1)
	_panel(k, 0.0, 4.32, L - 1.6, 1.0, "glass", 0.13)
	_panel(k, 0.0, 5.4, L - 1.6, 0.75, m("spandrel"), 0.13)
	_panel(k, 0.0, 6.23, L - 1.6, 0.87, "glass", 0.13)
	var nm := int((L - 1.6) / 1.9)
	for i in nm + 1:
		_panel(k, -(L - 1.6) * 0.5 + i * (L - 1.6) / nm, 4.2, 0.09, 3.0, wh, 0.16)
	# Boots: canopy over the shopfront, navy fascia, one long window band in the brick above
	k.y0 = 3.7
	f = _face(k, Vector2(-2357.0, -572.7), Vector2(-2373.9, -589.7), Vector2(-2378.0, -570.0))
	L = f[0]
	_panel(k, 0.0, 3.9, L, 4.0, brick, 0.06)
	_panel(k, 0.0, 0.25, L - 0.8, 2.6, "glass", 0.08)
	k.box(0.0, 2.95, 0.5, L, 0.18, 1.0, pale, false)
	_panel(k, 0.0, 3.15, L, 0.8, pale, 0.12)
	_panel(k, 0.0, 3.17, 8.0, 0.76, m("navy"), 0.16)
	_panel(k, 0.0, 4.7, L - 2.0, 1.5, wh, 0.1)
	_panel(k, 0.0, 4.8, L - 2.2, 1.3, "glass", 0.13)
	nm = int((L - 2.2) / 1.9)
	for i in nm + 1:
		_panel(k, -(L - 2.2) * 0.5 + i * (L - 2.2) / nm, 4.7, 0.09, 1.5, wh, 0.16)
	# Sports Direct: lower shop, white fascia with red and blue panels
	f = _face(k, Vector2(-2373.9, -589.7), Vector2(-2392.1, -603.5), Vector2(-2395.0, -580.0))
	L = f[0]
	_panel(k, 0.0, 3.9, L, 1.0, brick, 0.06)
	_panel(k, 0.0, 0.25, L - 0.8, 2.6, "glass", 0.08)
	_panel(k, 0.0, 2.95, L, 1.05, m("sign_pale"), 0.2)
	_panel(k, -2.6, 3.1, 4.6, 0.75, m("sign_red"), 0.24)
	_panel(k, 2.6, 3.1, 4.6, 0.75, m("sign_blue"), 0.24)
	# Community Hub and library
	k.y0 = 4.5
	f = _face(k, Vector2(-2508.6, -639.4), Vector2(-2520.8, -638.2), Vector2(-2514.0, -625.0))
	L = f[0]
	var s: float = f[1]
	var H := 5.2
	var ub := (0.2 - 0.5) * L * s
	var ug := (0.7 - 0.5) * L * s
	_panel(k, ub, 0.0, 0.4 * L, H, brick, 0.08)
	_panel(k, ub, 0.0, 2.2, 2.4, "glass", 0.12)
	_panel(k, ub, 3.2, 3.2, 0.9, "glass", 0.12)
	_panel(k, ug, 0.0, 0.6 * L, H - 0.9, "glass", 0.08)
	_panel(k, ug, H - 0.9, 0.6 * L, 0.9, m("black"), 0.1)
	_panel(k, ug, H - 0.65, 4.6, 0.3, m("sign_pale"), 0.14)
	var fins := [m("sign_hub_blue"), m("sign_hub_green"), wh]
	for i in 9:
		_panel(k, ug + (i - 4) * 0.6 * L / 9.5, 2.3, 0.16, 1.9, fins[i % 3], 0.3)
	return Landmarks._batch(k, "Strood High Street centre")


## The Steam Packet, Station Road at Victoria Street: a yellow stock brick corner pub with a black-painted
## ground floor and fascia, white sash windows above and a hanging sign. Facing panels on the two street
## sides of the mapped block (its mansard is left to the mapped roof). Visual only.
static func _steam_packet() -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 3.0)
	var inside := Vector2(-2104.6, -737.4)
	var H := 5.8
	for e: Array in [[Vector2(-2101.6, -729.3), Vector2(-2096.6, -734.5)], [Vector2(-2096.6, -734.5), Vector2(-2107.5, -745.5)]]:
		var f := _face(k, e[0], e[1], inside)
		var L: float = f[0]
		var s: float = f[1]
		if L > 10.0:   # hanging sign near the Station Road corner
			k.box((0.1 - 0.5) * L * s, 4.4, 0.45, 0.08, 0.08, 0.9, "dark", false)
			k.box((0.1 - 0.5) * L * s, 3.3, 0.5, 0.1, 1.1, 0.75, m("sign_blue"), false)
		_panel(k, 0.0, 0.0, L, H, m("brick_stock"), 0.06)
		_panel(k, 0.0, 0.0, L, 3.05, m("black"), 0.1)
		_panel(k, 0.0, 2.55, L, 0.5, m("black"), 0.16)
		_panel(k, 0.0, 2.68, minf(L - 1.5, 5.0), 0.24, m("sign_pale"), 0.18)
		_panel(k, 0.0, H - 0.25, L, 0.25, m("paint"), 0.12)
		var n := maxi(2, roundi(L / 3.4))
		for i in n:
			var u := -L * 0.5 + (i + 0.5) * L / n
			_sash(k, u, 3.7, 1.0, 1.5, 0.1)
			_sash(k, u, 0.9, 1.3, 1.5, 0.14)
	return Landmarks._batch(k, "Steam Packet Strood")


## English Martyrs (RC), Frindsbury Road: a 1960s brown brick church under steep folded pale-green copper
## roofs that rise as a row of sharp gables towards the road, a row of tall round-headed windows in pale
## surrounds beside the oak entrance doors, and a wide flight of steps up from the road.
## u runs west-south-west (away from Frindsbury Road), v north. Walls on the mapped outline (simplified to
## two rectangles), heights from LIDAR (eaves 5.4 m, ridges 11.8 m).
static func _english_martyrs() -> Node3D:
	var k := _kit(Vector2(-2124.0, -1203.0), Vector2(-0.8096, -0.5871), 27.5)
	var brick := m("brick_brown")
	var cu := m("copper_green")
	var W := 5.4
	_blk(k, -17.8, 9.5, -11.7, 15.6, -0.6, W, brick)
	_blk(k, 9.5, 18.0, -11.0, 6.0, -0.6, W, brick)
	_blk(k, -17.9, 9.6, -11.8, 15.7, W, W + 0.25, m("conc"), false)
	_blk(k, 9.5, 18.1, -11.1, 6.1, W, W + 0.25, m("conc"), false)
	# folded copper roofs: three gables to the road, the middle one the tallest, each with its brick gable wall
	var bays := [[-11.7, -2.6, 4.6], [-2.6, 6.5, 6.4], [6.5, 15.6, 4.6]]
	for b: Array in bays:
		var v0: float = b[0]
		var v1: float = b[1]
		var rise: float = b[2]
		_gable(k, -18.3, 9.5, v0, v1, W + 0.25, rise, cu)
		_gable(k, -18.45, 9.6, v0 + 0.5, v1 - 0.5, W + 0.25, rise * (v1 - v0 - 1.0) / (v1 - v0) - 0.15, brick)
	_gable(k, 9.5, 18.0, -11.0, 6.0, W + 0.25, 3.2, cu)
	# road front: five tall round-headed windows, the entrance under a flat canopy, steps
	for i in 5:
		_swin(k, -10.2 + i * 1.9, 0.9, 1.0, 3.7, -17.8, -1.0, true, true, m("paint"))
	_blk(k, -19.4, -17.8, 0.4, 6.6, -0.6, 3.4, brick)
	_blk(k, -19.7, -17.8, 0.1, 6.9, 3.4, 3.7, m("conc"), false)
	_win(k, 3.5, 0.0, 2.6, 2.6, -19.44, true, m("door_oak"))
	_win(k, 3.5, 0.0, 0.06, 2.6, -19.5, true)
	_blk(k, -17.96, -17.8, 9.0, 11.2, 2.2, 3.6, m("sign_red"), false)
	for i in 5:
		_blk(k, -20.2 - i * 0.45, -17.8, -11.0, 9.0, -1.4, -0.16 * i, m("conc"), false)
	return Landmarks._batch(k, "English Martyrs Strood")


# ---------------------------------------------------------------- Medway Valley Leisure Park

static func _banded(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, H: float) -> void:
	_blk(k, u0, u1, v0, v1, -0.6, H, m("block_buff"))
	for h: float in [1.2, 4.3, 7.4]:
		_blk(k, u0 - 0.06, u1 + 0.06, v0 - 0.06, v1 + 0.06, h, h + 0.5, m("block_dark"), false)
	_blk(k, u0 - 0.3, u1 + 0.3, v0 - 0.3, v1 + 0.3, H - 0.2, H + 0.7, m("roof_pale"), false)


## Cineworld: the big buff blockwork box with dark horizontal bands and a pale roof edge, with the dark
## glazed foyer and sign panel on the bowed side. u, v follow the mapped outline; height from LIDAR.
static func _cineworld() -> Node3D:
	var k := _kit(Vector2(-3838.08, 1158.21), Vector2(-0.6, -0.8), 6.5)
	var H := 10.9
	_banded(k, -27.0, 19.0, -31.8, 32.0, H)
	_banded(k, -2.2, 19.4, -37.0, -31.8, H)
	_banded(k, -6.4, 17.4, 32.0, 37.2, H)
	_banded(k, 19.0, 23.6, -24.0, 27.0, H)
	_banded(k, 23.6, 29.8, -8.2, 11.5, H)
	# bowed foyer
	_blk(k, -29.8, -27.0, -10.0, 11.2, -0.6, H, m("black"))
	_blk(k, -30.1, -27.0, -10.3, 11.5, H - 0.2, H + 0.7, m("roof_pale"), false)
	_win(k, 0.6, 0.0, 16.0, 4.6, -29.86, true, "glass")
	_win(k, 0.6, 6.0, 14.0, 3.0, -29.88, true, m("black"))
	_win(k, 0.6, 5.4, 14.0, 0.45, -29.9, true, m("cine_red"))
	k.box(-31.2, 4.7, 0.6, 2.8, 0.25, 18.0, m("black"), false)
	return Landmarks._batch(k, "Cineworld Rochester")


## Premier Inn: a purple sign panel high on the car-park face of the mapped hotel block.
static func _premier_inn() -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 6.2)
	var f := _face(k, Vector2(-3702.6, 1035.1), Vector2(-3745.5, 1061.6), Vector2(-3716.9, 1058.2))
	_panel(k, 0.0, 7.6, 7.0, 3.8, m("purple"), 0.16)
	_panel(k, 0.0, 0.0, f[0], 0.5, m("band_dark"), 0.08)
	return Landmarks._batch(k, "Premier Inn Rochester")


## Hollywood Bowl: entrance on the cut-off corner facing the car park, with a red sign panel and canopy.
static func _bowl() -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 6.2)
	_face(k, Vector2(-3462.2, 940.0), Vector2(-3460.6, 930.4), Vector2(-3494.4, 929.5))
	_panel(k, 0.0, 5.6, 9.0, 2.6, m("bowl_red"), 0.2)
	_panel(k, 0.0, 0.0, 6.0, 3.0, "glass", 0.12)
	k.box(0.0, 3.3, 1.0, 9.0, 0.25, 2.0, m("black"), false)
	return Landmarks._batch(k, "Hollywood Bowl")
