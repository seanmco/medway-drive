class_name LmStrood
## Hand-made landmarks for Strood, Frindsbury, Upnor, Cuxton and the Medway Valley Leisure Park.
## `build` runs on the main thread when a map tile is added.
## Footprints, ground levels and eaves/ridge heights come from the map tiles (OSM outline + LIDAR);
## shapes and colours follow photographs looked at by eye (Wikimedia Commons / Geograph, aerial views).

## First point of each mapped building footprint that a model here replaces (the generic building is left out).
const SKIP: Array[Vector2] = [
	Vector2(-2538.9, -691.7),   # St Nicholas, Strood
	Vector2(-1653.2, -1156.2),  # All Saints, Frindsbury
	Vector2(-2823.8, 58.9),     # Temple Manor
	Vector2(-5238.3, 2054.9),   # St Michael and All Angels, Cuxton
	Vector2(-278.6, -1796.5),   # Tudor Rose, Upnor
	Vector2(-363.6, -1799.3),   # Kings Arms, Upnor
	Vector2(-3868.8, 1157.5),   # Cineworld, Medway Valley Leisure Park
]

## Own colours, registered in the shared material cache under an "ls_" prefix so Kit.box can use them.
const COLS := {
	"tile_red": "#9c5238", "tile_brown": "#7c4b39", "tile_dark": "#5f4a41",
	"brick_red": "#8e4a38", "brick_dark": "#6e4b3a", "flint": "#807d77", "flint_dark": "#55534f",
	"cream": "#e9e1c8", "board": "#f1f0ea","timber": "#5a4630", "shingle": "#8d918c", "paint_grey": "#b4b7b6",
	"buff": "#cdb98a", "band_dark": "#4a4640", "roof_white": "#dcdcd8", "clad_grey": "#b9bcbf",
	"fascia_tan": "#b08a58", "sign_blue": "#1f3f7a", "sign_red": "#b3261e",
	"tesco_blue": "#00539f", "tesco_red": "#e1251b",
	"morr_green": "#00643c", "morr_yellow": "#ffd100", "glass_green": "#5d8f87",
	"asda_green": "#68a51c", "aldi_blue": "#00205b", "aldi_cyan": "#00b5e2", "aldi_orange": "#f36f21",
	"navy": "#1d2a44", "argos_red": "#d42114", "black": "#161616", "bm_orange": "#f47b20",
	"bm_blue": "#003b7a", "purple": "#5b2a82", "cine_red": "#c8102e", "bowl_red": "#b0171f",
}


## Nodes to add for one map tile ("i_j"); empty for tiles with nothing here.
static func factories(key: String) -> Array:
	var out: Array = []
	match key:
		"-3_-1":
			out = [func(): return _st_nicholas(), func(): return _tesco(), func(): return _morrisons(), func(): return _asda(), func(): return _aldi(), func(): return _retail_park(), func(): return _station()]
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

static func m(name: String) -> String:
	var key := "ls_" + name
	if not Landmarks._mats.has(key):
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(String(COLS[name]))
		sm.roughness = 0.85
		if name == "glass_green":
			sm.roughness = 0.35
			sm.metallic = 0.3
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


## Flat coloured panel on the wall the kit faces (see _face); 0.14 m proud, never solid.
static func _panel(k: Landmarks.Kit, u: float, h: float, w: float, ht: float, mat: String, proud := 0.14) -> void:
	k.box(u, h, proud * 0.5, w, ht, proud, mat, false)


static func _tower_top(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, h: float, mat: String) -> void:
	k.merlons(u0 + 0.4, v0 + 0.45, u1 - 0.4, v0 + 0.45, h, mat)
	k.merlons(u0 + 0.4, v1 - 0.45, u1 - 0.4, v1 - 0.45, h, mat)
	k.merlons(u0 + 0.45, v0 + 1.3, u0 + 0.45, v1 - 1.3, h, mat)
	k.merlons(u1 - 0.45, v0 + 1.3, u1 - 0.45, v1 - 1.3, h, mat)


# ---------------------------------------------------------------- churches

## St Nicholas, Strood High Street: a square classical box of grey rubble (rebuilt 1812) under a low hipped
## slate roof, a pedimented entrance bay with a big round-arched door facing the High Street, and the older
## west tower in bands of ragstone and flint with battlements, triple belfry lancets and a white clock.
## u runs east, v south (towards the High Street). Tower height is judged from photos (about twice the walls).
static func _st_nicholas() -> Node3D:
	var k := _kit(Vector2(-2555.25, -681.17), Vector2(0.9785, 0.2062), 7.3)
	var W := 9.5
	_blk(k, -11.0, 13.8, -13.7, 11.0, -0.6, W, "rag")
	_blk(k, -11.25, 14.05, -13.95, 11.25, W - 0.35, W + 0.1, "portland", false)
	_hip(k, -11.4, 14.2, -14.1, 11.4, W + 0.1, 2.9, "slate", 0.22)
	# east projection
	_blk(k, 13.8, 16.7, -2.1, 5.3, -0.6, 7.6, "rag")
	_blk(k, 13.8, 16.9, -2.3, 5.5, 7.6, 7.9, "portland", false)
	# entrance bay with pediment
	_blk(k, -2.4, 4.8, 11.0, 13.7, -0.6, W, "rag")
	_blk(k, -2.6, 5.0, 11.0, 13.9, W - 0.35, W + 0.1, "portland", false)
	_gable(k, -2.7, 5.1, 10.0, 14.0, W + 0.1, 1.7, "portland", true)
	_blk(k, -1.0, 3.4, 13.7, 13.82, 0.0, 3.3, "portland", false)
	_disc(k, 1.2, 3.3, 2.2, 13.74, false, "portland")
	_win(k, 1.2, 0.0, 3.2, 3.3, 13.8)
	_disc(k, 1.2, 3.3, 1.6, 13.84, false, "glass")
	_blk(k, -0.2, 2.6, 13.75, 13.9, 0.0, 2.5, m("timber"), false)
	# south front windows either side of the bay, tall arched over small square
	for u: float in [-6.7, 9.3]:
		_arched(k, u, 4.4, 1.5, 3.6, 11.03)
		_win(k, u, 1.3, 1.3, 1.5, 11.03)
	# north side: five arched windows
	for i in 5:
		_arched(k, -8.0 + i * 4.7, 4.6, 1.5, 3.4, -13.73)
	# west tower
	var tu0 := -16.7
	var tu1 := -11.0
	var tv0 := 0.4
	var tv1 := 6.4
	var TH := 19.5
	_blk(k, tu0, tu1, tv0, tv1, -0.6, TH, "rag")
	for i in 12:
		_blk(k, tu0 - 0.05, tu1 + 0.05, tv0 - 0.05, tv1 + 0.05, 1.2 + i * 1.5, 1.75 + i * 1.5, m("flint_dark"), false)
	_blk(k, tu0 - 0.15, tu1 + 0.15, tv0 - 0.15, tv1 + 0.15, TH - 0.4, TH, "portland", false)
	_tower_top(k, tu0, tu1, tv0, tv1, TH, "rag")
	var tcu := (tu0 + tu1) * 0.5
	var tcv := (tv0 + tv1) * 0.5
	for j: float in [-0.85, 0.0, 0.85]:
		_arched(k, tcu + j, 14.6, 0.55, 2.7, tv1 + 0.06)
		_arched(k, tcu + j, 14.6, 0.55, 2.7, tv0 - 0.06)
		_arched(k, tcv + j, 14.6, 0.55, 2.7, tu0 - 0.06, true)
	_disc(k, tcu, 12.2, 0.95, tv1 + 0.08, false, "white")
	_disc(k, tcv, 12.2, 0.95, tu0 - 0.08, true, "white")
	_win(k, tcu, 12.2, 0.08, 0.7, tv1 + 0.17)
	_win(k, tcv, 12.2, 0.08, 0.7, tu0 - 0.17, true)
	_arched(k, tcu, 6.0, 0.7, 2.4, tv1 + 0.06)
	return Landmarks._batch(k, "St Nicholas Strood")


## All Saints, Frindsbury, on the hill above the river: flint church with red tiled nave and lower chancel,
## a flat-roofed south aisle, and a west tower carrying a tall grey shingled spire (about as tall as the tower).
## u runs west, v north. Tower and spire heights are judged from photos against the LIDAR nave ridge.
static func _all_saints() -> Node3D:
	var k := _kit(Vector2(-1669.49, -1152.90), Vector2(-0.8839, -0.4677), 38.6)
	var fl := m("flint")
	var tile := m("tile_red")
	# nave
	_blk(k, -9.0, 12.4, -4.6, 4.6, -0.6, 6.6, fl)
	_gable(k, -9.2, 12.4, -5.0, 5.0, 6.6, 3.7, tile)
	# chancel
	_blk(k, -19.1, -9.0, -4.4, 4.5, -0.6, 5.0, fl)
	_gable(k, -19.4, -9.0, -4.8, 4.9, 5.0, 3.3, tile)
	# north aisle under a lean-to
	_blk(k, -13.0, 12.4, 4.6, 10.5, -0.6, 4.3, fl)
	_lean(k, -13.2, 12.4, 4.5, 6.3, 10.8, 4.3, "slate")
	# south aisle, flat leaded roof behind a parapet
	_blk(k, -8.7, 8.2, -10.4, -4.6, -0.6, 4.7, fl)
	_blk(k, -8.9, 8.4, -10.6, -4.6, 4.7, 4.9, "lead", false)
	for u: float in [-5.6, 0.0, 5.6]:
		_blk(k, u - 1.0, u + 1.0, -10.5, -10.42, 1.0, 3.7, "portland", false)
		_win(k, u, 1.2, 1.5, 2.3, -10.46)
	for u: float in [-16.5, -12.5]:
		_win(k, u, 1.6, 0.8, 2.4, -4.44)
	_blk(k, -19.2, -19.12, -1.6, 1.7, 1.6, 5.4, "portland", false)
	_win(k, 0.05, 1.9, 2.6, 3.2, -19.17, true)
	# west tower and spire
	var tu0 := 12.4
	var tu1 := 19.0
	var tv0 := -2.7
	var tv1 := 4.3
	var TH := 13.5
	_blk(k, tu0, tu1, tv0, tv1, -0.6, TH, "rag")
	_blk(k, tu0 - 0.12, tu1 + 0.12, tv0 - 0.12, tv1 + 0.12, TH - 0.3, TH, "portland", false)
	k.merlons(tu0 + 0.4, tv0 + 0.4, tu1 - 0.4, tv0 + 0.4, TH - 0.5, "rag")
	k.merlons(tu0 + 0.4, tv1 - 0.4, tu1 - 0.4, tv1 - 0.4, TH - 0.5, "rag")
	k.merlons(tu1 - 0.4, tv0 + 1.2, tu1 - 0.4, tv1 - 1.2, TH - 0.5, "rag")
	k.merlons(tu0 + 0.4, tv0 + 1.2, tu0 + 0.4, tv1 - 1.2, TH - 0.5, "rag")
	var cu := (tu0 + tu1) * 0.5
	var cv := (tv0 + tv1) * 0.5
	k.cyl(cu, TH, cv, 2.2, 3.25, 2.4, m("shingle"), 8)
	k.cyl(cu, TH + 2.4, cv, 0.08, 2.2, 10.4, m("shingle"), 8)
	k.cyl(cu, TH + 12.8, cv, 0.04, 0.05, 1.8, "lead")
	k.box(cu, TH + 14.2, cv, 0.7, 0.08, 0.08, "lead", false)
	for j: float in [-0.7, 0.7]:
		_win(k, cu + j, 10.0, 0.6, 2.0, tv0 - 0.06)
		_win(k, cu + j, 10.0, 0.6, 2.0, tv1 + 0.06)
		_win(k, cv + j, 10.0, 0.6, 2.0, tu1 + 0.06, true)
	_win(k, cv, 0.0, 1.6, 2.8, tu1 + 0.06, true)
	_win(k, cv, 4.4, 1.4, 2.6, tu1 + 0.06, true, "glass")
	return Landmarks._batch(k, "All Saints Frindsbury")


## St Michael and All Angels, Cuxton: small flint church on the hillside, squat battlemented west tower,
## dark tiled nave and lower chancel, lean-to aisle. u runs towards the chancel (south-east), v "south".
static func _cuxton() -> Node3D:
	var k := _kit(Vector2(-5227.82, 2057.38), Vector2(0.6635, 0.7482), 29.0)
	var fl := m("flint")
	var tile := m("tile_dark")
	_blk(k, -8.7, 4.0, -5.8, 0.9, -0.6, 5.0, fl)
	_gable(k, -8.7, 4.2, -6.1, 1.2, 5.0, 4.1, tile)
	_blk(k, -8.7, 3.8, 0.9, 6.2, -0.6, 3.0, fl)
	_lean(k, -8.8, 3.9, 0.8, 5.2, 6.5, 3.0, tile)
	_blk(k, 4.0, 12.1, -5.8, 0.5, -0.6, 4.2, fl)
	_gable(k, 4.0, 12.4, -6.1, 0.8, 4.2, 3.4, tile)
	_blk(k, 3.8, 10.3, 0.5, 8.2, -0.6, 3.6, fl)
	_gable(k, 3.6, 10.5, 0.5, 8.5, 3.6, 2.6, tile, true)
	_blk(k, -6.8, -2.1, -8.2, -5.8, -0.6, 2.8, fl)
	_gable(k, -7.0, -1.9, -8.5, -5.8, 2.8, 1.6, tile, true)
	var tu0 := -12.7
	var tu1 := -8.2
	var tv0 := -3.5
	var tv1 := 1.3
	_blk(k, tu0, tu1, tv0, tv1, -0.6, 12.0, "rag")
	_tower_top(k, tu0, tu1, tv0, tv1, 12.0, "rag")
	var cv := (tv0 + tv1) * 0.5
	var cu := (tu0 + tu1) * 0.5
	_win(k, cv, 8.6, 0.7, 1.6, tu0 - 0.06, true)
	_win(k, cu, 8.6, 0.7, 1.6, tv1 + 0.06)
	_win(k, cu, 8.6, 0.7, 1.6, tv0 - 0.06)
	_win(k, cv, 3.2, 1.0, 2.2, tu0 - 0.06, true, "glass")
	for u: float in [-5.5, -1.0]:
		_win(k, u, 1.0, 1.4, 1.5, 6.26, false, "glass")
	_win(k, -2.6, 1.6, 2.0, 2.6, 12.16, true, "glass")
	return Landmarks._batch(k, "St Michael Cuxton")


# ---------------------------------------------------------------- Temple Manor

## Temple Manor, Knight Road: the 13th-century Templars' hall of flint and ragstone under a steep old tiled
## roof, with 17th-century red brick additions at both ends (the taller gabled block on the west) and a
## timber stair and porch up to the first-floor hall on the lawn side. u runs west, v north.
static func _temple_manor() -> Node3D:
	var k := _kit(Vector2(-2813.70, 63.70), Vector2(-0.9999, -0.0148), 5.6)
	var brick := m("brick_red")
	var tile := m("tile_brown")
	# stone hall
	_blk(k, -6.2, 4.2, -4.3, 4.3, -0.6, 5.6, "rag")
	_gable(k, -6.2, 4.2, -4.6, 4.6, 5.6, 3.6, tile)
	for u: float in [-4.6, -1.8]:
		_win(k, u, 3.0, 0.45, 1.7, 4.36)
		_win(k, u, 3.0, 0.45, 1.7, -4.36)
	_win(k, 1.4, 3.0, 0.45, 1.7, -4.36)
	_win(k, -3.0, 0.3, 1.2, 1.5, 4.36)
	# west brick block, gables to north and south
	_blk(k, 4.2, 10.1, -4.75, 4.75, -0.6, 7.0, brick)
	_gable(k, 4.0, 10.3, -4.95, 4.95, 7.0, 2.9, tile, true)
	for v: float in [-4.8, 4.8]:
		_blk(k, 4.2, 10.1, v - 0.1, v + 0.1, 7.0, 8.2, brick, false)
		for lvl: float in [1.2, 3.9, 6.0]:
			_win(k, 7.15, lvl, 1.9 if lvl < 5.0 else 1.2, 1.1, v + signf(v) * 0.14, false, "glass")
	for lvl: float in [1.2, 3.9]:
		_win(k, 0.0, lvl, 1.9, 1.1, 10.16, true, "glass")
	# east brick addition, lower
	_blk(k, -10.1, -6.2, -4.0, 4.0, -0.6, 4.6, brick)
	_gable(k, -10.3, -6.2, -4.3, 4.3, 4.6, 2.6, tile)
	_win(k, 0.0, 2.4, 1.4, 1.1, -10.16, true, "glass")
	# chimney where hall meets the west block
	_blk(k, 3.4, 4.6, -0.6, 0.6, 7.0, 11.2, brick, false)
	_blk(k, 3.3, 4.7, -0.7, 0.7, 11.2, 11.4, brick, false)
	# timber stair and porch to the first-floor door (north side)
	var tm := m("timber")
	_blk(k, 0.2, 2.6, 4.3, 6.3, 2.5, 2.7, tm, false)
	for u: float in [0.3, 2.5]:
		_blk(k, u - 0.08, u + 0.08, 6.14, 6.3, 0.0, 4.6, tm, false)
	_blk(k, 0.2, 2.6, 6.2, 6.3, 3.5, 3.6, tm, false)
	_gable(k, 0.0, 2.8, 4.3, 6.6, 4.6, 1.2, tile, true)
	_win(k, 1.4, 2.7, 1.0, 1.9, 4.36)
	for i in 6:
		_blk(k, 2.6 + i * 0.45, 3.05 + i * 0.45, 5.2, 6.3, 2.25 - i * 0.42, 2.45 - i * 0.42, tm, false)
	_win(k, 1.4, 0.0, 1.5, 1.6, 4.36)
	return Landmarks._batch(k, "Temple Manor")


# ---------------------------------------------------------------- Upnor

## The Tudor Rose, Upnor High Street: cream-painted pub under a slate roof with attic dormers, and the
## single-storey canted entrance bay with its lettered fascia band, next to the castle wall. v faces the street.
static func _tudor_rose() -> Node3D:
	var k := _kit(Vector2(-270.00, -1796.53), Vector2(0.9661, 0.2580), 11.3)
	var cream := m("cream")
	_blk(k, -8.3, 8.3, -6.0, 2.1, -0.6, 5.6, cream)
	_gable(k, -8.45, 8.45, -6.3, 2.4, 5.6, 2.5, "slate")
	for u: float in [-4.6, 0.0, 4.6]:
		_blk(k, u - 0.65, u + 0.65, 0.3, 1.7, 5.7, 6.9, cream, false)
		_win(k, u, 5.95, 0.8, 0.8, 1.76, false, "glass")
		_gable(k, u - 0.8, u + 0.8, 0.0, 1.9, 6.9, 0.6, "slate", true)
	for u: float in [-6.2, -3.4, 3.2, 6.2]:
		_win(k, u, 3.4, 1.0, 1.5, 2.16, false, "glass")
		_win(k, u, 0.9, 1.0, 1.6, 2.16, false, "glass")
	for u: float in [-7.4, 7.4]:
		_blk(k, u - 0.45, u + 0.45, -2.4, -1.5, 6.8, 9.3, m("brick_red"), false)
	# canted entrance bay
	_blk(k, -2.1, 1.3, 2.1, 5.2, -0.6, 3.0, m("paint_grey"))
	k.cyl(-0.4, 0.0, 3.0, 3.0, 3.0, 3.0, m("paint_grey"), 8)
	k.cyl(-0.4, 3.0, 3.0, 3.15, 3.15, 0.55, m("fascia_tan"), 8)
	k.cyl(-0.4, 3.55, 3.0, 0.9, 3.3, 0.9, "lead", 8)
	_win(k, -0.4, 0.0, 1.1, 2.2, 5.86)
	_win(k, -2.6, 1.0, 0.9, 1.4, 4.9, false, "glass")
	_win(k, 1.8, 1.0, 0.9, 1.4, 4.9, false, "glass")
	# hanging sign on the front wall
	_blk(k, 6.9, 7.0, 2.1, 3.2, 4.7, 4.8, "dark", false)
	_blk(k, 6.88, 7.02, 2.3, 3.1, 3.6, 4.7, m("sign_red"), false)
	return Landmarks._batch(k, "Tudor Rose")


## The Kings Arms, Upnor: two-storey dark brick pub under hipped slate roofs, white-painted ground-floor
## window band and central door, brick stacks, and the pub sign on a white post. v faces the High Street.
static func _kings_arms() -> Node3D:
	var k := _kit(Vector2(-353.00, -1804.40), Vector2(-0.9858, -0.1678), 14.3)
	var brick := m("brick_dark")
	_blk(k, -9.6, 8.1, -6.8, 5.0, -0.6, 5.6, brick)
	_blk(k, 8.1, 9.6, -6.8, -1.0, -0.6, 5.6, brick)
	_hip(k, -9.9, 9.9, -7.1, 5.3, 5.6, 3.2, "slate", 0.3)
	# front: white ground-floor band with windows, first-floor sashes
	_blk(k, -9.4, 7.9, 5.0, 5.1, 0.7, 3.0, "white", false)
	for u: float in [-7.4, -4.6, 3.6, 6.2]:
		_win(k, u, 1.0, 1.9, 1.6, 5.08, false, "glass")
	for u: float in [-7.4, -4.6, -0.3, 3.6, 6.2]:
		_blk(k, u - 0.75, u + 0.75, 5.0, 5.06, 3.5, 5.1, "white", false)
		_win(k, u, 3.6, 1.2, 1.4, 5.03, false, "glass")
	# central porch bay and door
	_blk(k, -2.2, 1.6, 5.0, 6.6, -0.6, 3.0, "white")
	_blk(k, -2.35, 1.75, 5.0, 6.75, 3.0, 3.2, "lead", false)
	_win(k, -0.3, 0.0, 1.2, 2.2, 6.62)
	for u: float in [-6.0, 4.5]:
		_blk(k, u - 0.5, u + 0.5, -2.2, -1.2, 7.4, 10.2, brick, false)
	# sign post rising above the porch
	k.cyl(-0.3, 3.2, 6.0, 0.07, 0.08, 4.4, "white")
	_blk(k, -0.9, 0.3, 5.95, 6.05, 6.2, 7.6, m("sign_blue"), false)
	return Landmarks._batch(k, "Kings Arms")


## Upnor Castle additions (the main block already exists in Landmarks._details): the gatehouse tower on the
## landward wall with its bell turret and clock, the battlemented curtain wall, and the north and south
## towers at the river ends of the side walls. Visual only.
static func _upnor_castle() -> Node3D:
	var g := -1.4
	var gate := Vector2(-221.1, -1875.7)
	var k := _kit(gate, Vector2(-0.3264, 0.9452), g)   # u along the landward wall (southwards), +v landward
	var yard := maxf(Terrain.height(gate.x, gate.y), g + 3.0) - g
	var top := yard + 4.0
	# curtain wall with battlements
	_blk(k, -26.5, 26.5, -1.0, 0.0, yard - 1.0, top, "rag", false)
	k.merlons(-26.0, -0.5, -4.0, -0.5, top, "rag")
	k.merlons(4.0, -0.5, 26.0, -0.5, top, "rag")
	# gatehouse, well above the wall
	var GH := yard + 13.0
	_blk(k, -3.5, 3.5, -5.5, 1.2, yard - 1.0, GH, "rag", false)
	_blk(k, -3.65, 3.65, -5.65, 1.35, GH - 0.4, GH, "portland", false)
	_tower_top(k, -3.5, 3.5, -5.5, 1.2, GH, "rag")
	_arched(k, 0.0, yard, 2.4, 3.4, 1.26)
	_disc(k, 0.0, yard + 10.2, 0.9, 1.28, false, "white")
	for h: float in [5.0, 7.6]:
		_win(k, 0.0, yard + h, 0.9, 1.4, 1.26)
	_blk(k, -0.8, 0.8, -3.0, -1.4, GH, GH + 2.0, "portland", false)
	_hip(k, -1.0, 1.0, -3.2, -1.2, GH + 2.0, 1.1, "lead")
	k.cyl(0.0, GH + 3.1, -2.2, 0.04, 0.05, 3.5, "white")
	# river side: u runs south along the river front, +v landward
	var river := Vector2(-0.382, 0.924)
	# main block between the towers, the tallest mass after the gatehouse, with two stair turrets
	k.c = Vector2(-201.6, -1868.85)
	k.ax = river
	k.ay = Vector2(-river.y, river.x)
	var MH := yard + 10.0
	_blk(k, -13.0, 13.0, -5.5, 5.5, 0.0, MH, "rag", false)
	_blk(k, -13.15, 13.15, -5.65, 5.65, MH - 0.4, MH, "portland", false)
	_tower_top(k, -13.0, 13.0, -5.5, 5.5, MH, "rag")
	for su: float in [-11.0, 11.0]:
		_blk(k, su - 1.6, su + 1.6, -7.0, -4.0, 0.0, MH + 2.5, "rag", false)
		_tower_top(k, su - 1.6, su + 1.6, -7.0, -4.0, MH + 2.5, "rag")
	for i in 5:
		for h: float in [3.5, 6.5]:
			_win(k, -7.0 + i * 3.5, yard + h, 1.0, 1.6, -5.58)
			_win(k, -7.0 + i * 3.5, yard + h, 1.0, 1.6, 5.58)
	# north and south towers (river ends of the side walls)
	var TT := yard + 8.0
	for p: Vector2 in [Vector2(-187.5, -1889.5), Vector2(-205.5, -1844.0)]:
		k.c = p
		_blk(k, -3.0, 3.0, -3.5, 3.5, 0.0, TT, "rag", false)
		_tower_top(k, -3.0, 3.0, -3.5, 3.5, TT, "rag")
		for h: float in [TT - 6.0, TT - 2.8]:
			_win(k, 0.0, h, 0.8, 1.3, -3.56)
	# water bastion: low angled walls out to the point in the river
	var apex := Vector2(-168.6, -1860.2)
	for a: Vector2 in [Vector2(-185.7, -1891.1), Vector2(-203.3, -1841.1)]:
		var f := _face(k, a, apex, Vector2(-190.0, -1865.0))
		var L: float = f[0]
		_blk(k, -L * 0.5, L * 0.5, -1.2, 0.0, 0.0, 5.6, "rag", false)
		k.merlons(-L * 0.5 + 0.5, -0.6, L * 0.5 - 0.5, -0.6, 5.6, "rag")
	return Landmarks._batch(k, "Upnor Castle towers")


## Upnor High Street: the cobbled lane is lined with white weatherboarded and painted cottages between
## brick ones. Thin facing panels on the street walls of the mapped terraces, house by house, each with
## sash windows and a door. Visual only; the mapped blocks stay as they are.
static func _upnor_fronts() -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 12.0)
	var faces := [
		[Vector2(-299.65, -1797.71), Vector2(-351.5, -1815.7), Vector2(-324.0, -1812.1), 13.3, 4.4],
		[Vector2(-311.3, -1795.5), Vector2(-339.8, -1804.65), Vector2(-327.3, -1795.0), 12.7, 4.9],
		[Vector2(-310.2, -1791.6), Vector2(-298.4, -1788.3), Vector2(-305.65, -1785.15), 12.0, 5.1],
	]
	var doors := [m("sign_blue"), m("black"), m("sign_red"), m("timber")]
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
			if i % 3 == 1:
				continue   # a brick house, left as mapped
			var u := -L * 0.5 + (i + 0.5) * w
			_panel(k, u, 0.0, w - 0.12, H, m("board") if i % 3 == 0 else m("cream"), 0.1)
			if i % 3 == 0:
				for j in int(H / 0.5):
					_panel(k, u, 0.45 + j * 0.5, w - 0.12, 0.04, m("paint_grey"), 0.11)
			for su: float in [-0.24, 0.24]:
				_panel(k, u + su * w, H - 2.0, 0.85, 1.25, "glass", 0.14)
			_panel(k, u - 0.22 * w, 0.9, 0.95, 1.3, "glass", 0.14)
			_panel(k, u + 0.24 * w, 0.0, 0.9, 2.0, doors[hn % 4], 0.14)
	return Landmarks._batch(k, "Upnor High Street fronts")


## Strood Sports Centre, Watling Street: a long low brown brick building; three parallel dark pitched roofs
## over the pool and halls at the Watling Street end, a pale flat-roofed middle, and the tall grey sports
## hall at the south end (roof forms from the aerial view, hall height from LIDAR). u runs south, v west.
## Visual only, laid over the mapped block.
static func _leisure_centre() -> Node3D:
	var k := _kit(Vector2(-3215.75, -668.25), Vector2(-0.0716, 0.9974), 33.2)
	var brick := m("brick_dark")
	_blk(k, -56.1, -20.8, -23.8, 2.3, 0.0, 6.4, brick, false)
	for i in 3:
		var v0 := -23.9 + i * 8.75
		_gable(k, -56.4, -20.6, v0, v0 + 8.75, 6.4, 2.4, "slate")
	_blk(k, -20.9, 28.2, -22.5, 24.1, 0.0, 5.3, brick, false)
	_blk(k, -21.1, 28.2, -22.7, 24.3, 5.3, 5.7, m("roof_white"), false)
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
	var f := _face(k, Vector2(-2690.5, -534.3), Vector2(-2635.6, -571.9), inside)
	_panel(k, 0.0, top - 1.3, f[0], 1.4, "white")
	_panel(k, 0.0, top - 1.5, 12.0, 2.0, m("tesco_blue"), 0.22)
	_panel(k, 0.0, top - 1.75, 12.0, 0.3, m("tesco_red"), 0.24)
	f = _face(k, Vector2(-2717.9, -572.8), Vector2(-2703.8, -552.9), inside)
	_panel(k, 0.0, top - 1.3, f[0], 1.4, "white")
	# entrance lobby face
	f = _face(k, Vector2(-2702.1, -542.8), Vector2(-2697.0, -535.7), inside)
	_panel(k, 0.0, top - 1.3, f[0], 1.4, "white")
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


## Asda, Strood High Street: green fascia and sign panel on the street front.
static func _asda() -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 4.8)
	var f := _face(k, Vector2(-2518.9, -681.0), Vector2(-2460.5, -665.4), Vector2(-2485.6, -690.6))
	_panel(k, 0.0, 3.7, f[0], 1.1, "white", 0.1)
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


## Strood Retail Park, Commercial Road: the two pale sheds facing each other across the car park, each with
## a dark canopy line and a row of unit sign panels above it (plain brand colours; unit order approximate).
static func _retail_park() -> Node3D:
	var k := _kit(Vector2.ZERO, Vector2.RIGHT, 4.0)
	# west shed (Matalan)
	var f := _face(k, Vector2(-2531.9, -459.2), Vector2(-2476.6, -516.9), Vector2(-2522.5, -505.5))
	var L: float = f[0]
	var s: float = f[1]
	_panel(k, 0.0, 5.6, L, 0.45, m("band_dark"), 0.3)
	_panel(k, 0.0, 6.05, L, 2.3, m("clad_grey"), 0.1)
	_panel(k, 0.0, 6.3, 16.0, 1.8, m("navy"), 0.16)
	_panel(k, (0.85 - 0.5) * L * s, 6.3, 9.0, 1.8, "white", 0.16)
	_panel(k, (0.15 - 0.5) * L * s, 6.3, 9.0, 1.8, "white", 0.16)
	# east terrace (Argos, B&M, M&S Foodhall and others)
	f = _face(k, Vector2(-2484.5, -404.8), Vector2(-2369.6, -521.7), Vector2(-2407.0, -449.0))
	L = f[0]
	s = f[1]
	_panel(k, 0.0, 5.6, L, 0.45, m("band_dark"), 0.3)
	_panel(k, 0.0, 6.05, L, 2.7, m("clad_grey"), 0.1)
	var units := [[0.09, "white", ""], [0.27, m("argos_red"), ""], [0.5, m("bm_orange"), m("bm_blue")], [0.74, m("black"), ""], [0.91, "white", ""]]
	for un: Array in units:
		var t: float = un[0]
		var u := (t - 0.5) * L * s
		_panel(k, u, 6.4, 13.0, 2.0, un[1], 0.16)
		if un[2] != "":
			_panel(k, u, 6.4, 13.0, 0.45, un[2], 0.18)
	for i in 9:
		_panel(k, (i / 8.0 - 0.5) * (L - 1.0), 0.0, 0.6, 8.75, "white", 0.12)
	return Landmarks._batch(k, "Strood Retail Park")


## Strood station footbridge: the two red brick lift towers with oversailing flat caps and the grey glazed
## bridge between them (the mapped lift and bridge blocks are kept; this dresses them). Visual only.
static func _station() -> Node3D:
	var k := _kit(Vector2(-2100.09, -694.54), Vector2(-0.7147, 0.6995), 5.9)
	var brick := m("brick_red")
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
	_blk(k, -5.0, 5.0, -1.6, 1.6, 5.6, 6.2, m("clad_grey"), false)
	_blk(k, -5.0, 5.0, -1.62, 1.62, 6.2, 8.0, "glass", false)
	_blk(k, -5.2, 5.2, -1.9, 1.9, 8.0, 8.25, m("clad_grey"), false)
	for i in 6:
		_blk(k, -5.0 + i * 2.0 - 0.06, -5.0 + i * 2.0 + 0.06, -1.66, 1.66, 6.2, 8.0, m("clad_grey"), false)
	return Landmarks._batch(k, "Strood station footbridge")


# ---------------------------------------------------------------- Medway Valley Leisure Park

static func _banded(k: Landmarks.Kit, u0: float, u1: float, v0: float, v1: float, H: float) -> void:
	_blk(k, u0, u1, v0, v1, -0.6, H, m("buff"))
	for h: float in [1.2, 4.3, 7.4]:
		_blk(k, u0 - 0.06, u1 + 0.06, v0 - 0.06, v1 + 0.06, h, h + 0.5, m("band_dark"), false)
	_blk(k, u0 - 0.3, u1 + 0.3, v0 - 0.3, v1 + 0.3, H - 0.2, H + 0.7, m("roof_white"), false)


## Cineworld: the big buff blockwork box with dark horizontal bands and a white roof edge, with the dark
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
	_blk(k, -30.1, -27.0, -10.3, 11.5, H - 0.2, H + 0.7, m("roof_white"), false)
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
