class_name LmRochD
## Rochester High Street and the bridge junction: the street parts the whole street shares (part D of the Rochester
## work, Dec 2026). Triangular bunting, lamp posts and wall lanterns, bollards, board signs, planters, the telephone
## box and railings by the Guildhall, the paved open space west of the Jolly Knight, junction columns and signs.
## Models: assets/models/rs_*.glb (tools/blender/rochester_street.py) plus pillar_box, bus_shelter, bench and
## litter_bin. No building is made or needed here.
##
## HOW IT JOINS (three lines)
##   main.gd, _job(), straight before `_prebuild(key, res)` (after SpeedHumps and the walk graph, which it reads):
##       LmRochD.apply(res, data if data is Array else [], key)
##   landmark_sets.gd, factories():
##       out.append_array(LmRochD.factories(key))
##   and `--import` for the rs_*.glb files.
##
## apply() runs on the tile's worker thread between TileBuilder.build() and _prebuild(), as SpeedHumps does. It takes
## tile_builder's own flags, wall lanterns, bollards, bins and benches of this one street out of res.detail and keeps
## their places, so nothing doubles and tile_builder.gd needs no change. The groups are known by their exact colours and order;
## if tile_builder ever draws them differently they are simply left as they are (see `stats`).
## A wall lantern stands only where tile_builder drew one, that is on its own generic fronts: a footprint put in SKIP
## loses it, and the building that replaces it asks for one in WALL_LANTERNS.
##
## Everything kerb-side is placed from the finished road in `res`, never by fixed height or road width, so it follows
## changes to the ground. Nothing at the kerb has collision (tile_builder's rule); the solid pieces are in SOLID.
##
## The paving (strips along the fronts, open spaces) is ground: its triangles join res.ground.faces, so what is seen is
## what is stood and driven on, with a short slope down wherever it ends above the ground beside it (_ramps()).
## Heights come from Terrain.ground() where the game has it (the ground as drawn), else from Terrain.height().

const Layers = preload("res://scripts/layers.gd")

const KEYS := ["-2_-1", "-2_0"]
const A := Vector2(-1908, -148)          # the street's line, as TileBuilder._roch_hs
const B := Vector2(-1570, 448)
const REACH := 66.0
const EAST_END := Rect2(-1560, 440, 270, 220)      # Star Hill and St Margaret's Banks, whose kerbs are in SLABS
const PAVE_TOP := 0.11                   # pavement surface over the road's own height (TileBuilder.verge)
const PAVE_W := 2.08
const CALM := Rect2(-1935, -160, 135, 222)   # the stretch in the owner's pictures: no benches on the pavement there
const BOLLARD_GAP := 7.9
const HEAD_GAP := 14.0                   # night lights: one wall lantern in this many metres joins the lamp pool
const OWN_GAP := 7.5                     # and of those the pictures ask for (WALL_LANTERNS)
const FLAGS := ["#24407f", "#e9e6da", "#d98a2b", "#b8303a", "#2f7a52", "#2f62ab", "#e3bd3f"]

## Placed by hand. "kerb": [model, "kerb", x, z, metres from the road's edge, turn] is moved on to the kerb of the nearest
## road on the side where (x, z) lies; turn 0 faces the road, 90 looks along the street.
## "at": [model, "at", x, z, facing x, facing z, stretch along its length] stands exactly there.
const PLACES := {
	"-2_-1": [
		# lamp posts (pictures 04, 05, 06, 07, 08)
		["rs_lantern_post", "kerb", -1909.0, -131.5, 0.42, 0],
		["rs_lantern_post", "kerb", -1904.6, -119.6, 0.42, 0],
		["rs_lantern_post", "kerb", -1883.6, -86.0, 0.42, 0],      # east of the Guildhall's front: the ghost tour's cameras look at it
		["rs_lantern_post", "kerb", -1872.6, -52.4, 0.42, 0],
		["rs_flower_bowl", "kerb", -1872.6, -52.4, 0.42, 0],
		["rs_lantern_post", "kerb", -1858.6, -29.0, 0.42, 0],
		["rs_flower_bowl", "kerb", -1858.6, -29.0, 0.42, 0],
		# west end: square planters before the maroon and pink shops
		["rs_planter_box", "at", -1924.9, -130.2, 0.745, -0.667, 1.0],
		["rs_planter_box", "at", -1924.2, -129.4, 0.745, -0.667, 1.0],
		["rs_planter_box", "at", -1921.2, -125.7, 0.745, -0.667, 1.0],
		# stone front: clipped bushes either side of the door
		["rs_topiary", "at", -1899.54, -114.72, -0.858, 0.513, 1.0],
		["rs_topiary", "at", -1898.37, -112.75, -0.858, 0.513, 1.0],
		# beside the Guildhall wing, clear of Bull Lane's footpath: railings with the gate open, telephone box
		["rs_railings", "at", -1889.5, -109.9, 0.5, 0.866, 1.0],
		["rs_phone_box", "at", -1894.2, -109.1, -0.904, 0.427, 1.0],
		["pillar_box", "kerb", -1861.4, -50.8, 0.45, 0],
		# board signs
		["rs_board_tea", "kerb", -1910.9, -115.6, 0.36, 90],
		["rs_board_menu", "kerb", -1909.7, -111.6, 0.4, 90],
		["rs_board_pale", "kerb", -1908.5, -109.4, 0.4, 90],
		["rs_board_menu", "kerb", -1907.2, -107.0, 0.4, 90],
		["rs_board_menu", "kerb", -1898.4, -111.0, 0.42, 90],
		["rs_board_books", "kerb", -1885.6, -87.6, 0.42, 90],
		["rs_board_menu", "kerb", -1870.4, -66.8, 0.42, 90],
		["rs_board_pale", "kerb", -1876.3, -56.6, 0.42, 90],
		["rs_board_tea", "kerb", -1856.2, -40.8, 0.42, 90],
		["rs_board_menu", "kerb", -1866.6, -41.4, 0.42, 90],
		["rs_board_pale", "kerb", -1861.6, -33.4, 0.42, 90],
		["rs_board_tea", "kerb", -1853.2, -18.8, 0.42, 90],
		# cafe tables where there is room behind the walkers: the recess past the red-brick front (the pavement itself is
		# too narrow for them in the game)
		["rs_cafe_set:#3c5078", "at", -1855.6, -47.2, -0.6, -0.8, 1.0],
		["rs_cafe_set:#2f6b66", "at", -1853.6, -48.8, -0.6, -0.8, 1.0],
		# open space west of the Jolly Knight, north side of the path
		["rs_pier", "at", -1851.3, -9.0, 0.86, -0.5, 1.0],
		["rs_lowwall", "at", -1850.55, -7.7, 0.866, -0.5, 1.09],
		["rs_pier", "at", -1849.8, -6.4, 0.86, -0.5, 1.0],
		["rs_lowwall", "at", -1849.05, -5.15, 0.86, -0.51, 1.03],
		["rs_pier", "at", -1848.3, -3.9, 0.86, -0.5, 1.0],
		["bench", "at", -1853.4, -6.0, 0.6, 0.8, 1.0],
		["bench", "at", -1856.0, -4.2, 0.6, 0.8, 1.0],
		# bridge junction and Corporation Street
		["rs_column2", "at", -1924.4, -162.0, 0.55, -0.83, 1.0],
		["rs_column1", "kerb", -1924.5, -180.5, 0.5, 0],
		["rs_column1", "kerb", -1904.0, -164.0, 0.5, 0],
		["rs_column1", "kerb", -1876.0, -150.5, 0.5, 0],
		["rs_column1", "kerb", -1847.0, -139.5, 0.5, 0],
		["rs_column1", "at", -1888.1, -127.0, 0.46, -0.89, 1.0],
		["rs_column1", "kerb", -1820.0, -124.5, 0.5, 0],
		["rs_column1", "kerb", -1802.0, -84.0, 0.5, 0],
		["rs_column1", "kerb", -1862.0, -117.5, 0.5, 0],
		["rs_column1", "kerb", -1836.0, -103.5, 0.5, 0],
		["rs_column1", "kerb", -1946.5, -160.0, 0.6, 0],         # the bridge end, by the Crown
		["rs_column1", "kerb", -1929.0, -146.0, 0.6, 0],
		# (no bus shelter: between the kerb and the railway wall there is the footway and nothing more)
		["rs_keepleft", "at", -1940.8, -175.6, -0.64, -0.77, 1.0],
		["rs_keepleft", "at", -1932.9, -166.6, -0.86, -0.51, 1.0],
		["rs_keepleft", "at", -1894.6, -146.4, -0.86, -0.51, 1.0],
		["rs_sign_historic", "at", -1884.3, -141.0, -0.87, -0.49, 1.0],
		["rs_lamp_cream", "at", -1964.0, -169.8, 0.64, -0.77, 1.0],
		["bench", "at", -1942.0, -148.4, 0.78, -0.62, 1.0],
		["bench", "at", -1939.6, -145.3, 0.78, -0.62, 1.0],
	],
	"-2_0": [
		["rs_lantern_post", "kerb", -1825.4, 13.9, 0.42, 0],
		["rs_lantern_post", "kerb", -1843.0, -1.6, 0.42, 0],
		# open space, south side of the path
		["rs_pier", "at", -1846.3, 0.55, 0.55, 0.83, 1.0],
		["rs_lowwall", "at", -1847.8, 1.55, 0.555, 0.832, 1.34],
		["rs_pier", "at", -1849.3, 2.55, 0.55, 0.83, 1.0],
		["rs_lowwall", "at", -1850.8, 3.55, 0.555, 0.832, 1.34],
		["rs_pier", "at", -1852.3, 4.55, 0.55, 0.83, 1.0],
		["rs_board_menu", "kerb", -1825.6, 38.6, 0.42, 90],
		# street lighting: the Star Hill junction, and the river side of the street under St Margaret's Banks
		["rs_column1", "kerb", -1549.5, 462.5, 0.5, 0],
		["rs_column1", "kerb", -1553.5, 480, 0.5, 0],
		["rs_column1", "kerb", -1515, 470, 0.5, 0],
		["rs_column1", "kerb", -1536.5, 477.5, 0.5, 0],
		["rs_column1", "kerb", -1503, 485, 0.5, 0],
		["rs_column1", "kerb", -1476, 498, 0.5, 0],
		["rs_column1", "kerb", -1452, 515.5, 0.5, 0],
		["rs_column1", "kerb", -1427, 533.5, 0.5, 0],
		["rs_column1", "kerb", -1402, 552.5, 0.5, 0],
		["rs_column1", "kerb", -1377, 572.5, 0.5, 0],
		["rs_column1", "kerb", -1328, 612.5, 0.5, 0],
		["rs_column1", "kerb", -1300, 634.5, 0.5, 0],
		["rs_column1", "kerb", -1272, 653, 0.5, 0],
		["rs_column1", "kerb", -1222, 679, 0.5, 0],
		["rs_column1", "kerb", -1190, 690, 0.5, 0],
		["rs_lantern_post", "kerb", -1695, 262, 0.5, 0],
	]}

## Wall lanterns asked for by the pictures: x, z on the wall face, the way it faces, height over the pavement. They hang on
## the mapped fronts, where part B keeps a wall.
const WALL_LANTERNS := {
	"-2_-1": [
		[-1874.7, -70.2, -0.834, 0.552, 4.4],       # B12, east end
		[-1866.3, -60.6, -0.851, 0.525, 4.2],       # B13
		[-1882.9, -83.3, -0.867, 0.498, 3.9],       # B42 / Guildhall wing corner
		[-1861.4, -52.6, -0.851, 0.525, 4.2],       # B13, east end
		[-1892.1, -101.85, -0.8645, 0.5026, 3.3],   # Guildhall wing
		[-1928.6, -131.0, 0.745, -0.667, 4.1],      # between the first shops
		[-1924.4, -126.3, 0.745, -0.667, 4.1],
		[-1905.71, -104.65, 0.837, -0.547, 3.2],    # the hotel's cream front, between its windows
		[-1900.64, -96.88, 0.837, -0.547, 3.2],
		[-1888.1, -77.7, 0.857, -0.515, 4.2],       # B33 / B32
		[-1883.5, -69.8, 0.857, -0.515, 4.2],       # B31 / B30
		[-1874.9, -54.2, 0.89, -0.456, 4.2],        # B28
		# the side streets
		[-1884.0, -110.47, -0.518, -0.855, 3.2],    # Bull Lane, on the Guildhall wing
		[-1875.5, -115.62, -0.518, -0.855, 3.2],
		[-1838.9, -55.69, -0.535, -0.845, 3.4],     # George Lane, on the Lantern Vaults' side
		[-1848.5, -49.61, -0.535, -0.845, 3.4],
		[-1864.2, -20.4, 0.533, 0.846, 3.2],        # Two Post Alley, on the painted arches' side
		[-1856.5, -6.07, 0.592, 0.806, 3.4],        # open space, on the boot repairer's side wall
	], "-2_0": [
		[-1808.0, 9.75, 0.495, 0.869, 3.4],         # Northgate, both sides
		[-1804.5, 23.15, -0.497, -0.868, 3.4],
	]}

## Street trees added to the tile's own (x, z, seed, height): the game's tree models, near and far.
const TREES := {"-2_-1": [[-1922.6, -132.2, 0.42, 8.0], [-1928.4, -134.4, 0.61, 8.0]], "-2_0": [[-1847.7, 3.1, 0.35, 10.5]]}

## Ground laid with worn stone slabs instead of the bare ground colour: rough outlines, cut back from every road and
## building of the finished tile. The open space west of the Jolly Knight, the forecourt of the first shops at the
## west end, and the recess past the red-brick front.
const SLABS := {"-2_-1": [
	[-1846.5, -12.5, -1839.0, 0.4, -1841.3, 1.5, -1851.4, 7.2, -1856.5, 9.0, -1862.0, 6.5, -1865.0, 1.0, -1860.3, -3.4],
	[-1934.0, -141.0, -1921.0, -141.0, -1911.0, -121.0, -1914.0, -116.0, -1922.7, -122.4, -1932.0, -133.0],
	[-1862.0, -50.0, -1857.0, -43.0, -1849.0, -47.0, -1853.0, -53.0]],
	"-2_0": [
	[-1846.5, -12.5, -1839.0, 0.4, -1841.3, 1.5, -1851.4, 7.2, -1856.5, 9.0, -1862.0, 6.5, -1865.0, 1.0, -1860.3, -3.4],        # the open space again: each tile lays its own part
	# Star Hill: the traffic island at the foot of Star Hill
	[-1541.0, 466.0, -1521.0, 476.0, -1521.0, 465.0, -1527.0, 452.0, -1535.0, 457.0]]}

## Fronts of parts A and B (x, z, x, z) paved from the wall to the kerb, with LmRochC.APRONS (see _strips()).
const FRONTS := {"-2_-1": [
	[-1921.0, -122.4, -1918.4, -124.3], [-1918.4, -124.3, -1915.8, -120.4], [-1915.8, -120.4, -1913.6, -116.8], [-1913.6, -116.8, -1911.3, -113.2],
	[-1911.3, -113.2, -1904.1, -102.2], [-1902.2, -99.3, -1898.1, -93.0], [-1898.1, -93.0, -1894.4, -87.6], [-1894.4, -87.6, -1890.5, -81.8],
	[-1890.5, -81.8, -1888.1, -77.7], [-1888.1, -77.7, -1885.6, -73.7], [-1885.6, -73.7, -1883.3, -69.3], [-1883.3, -69.3, -1881.0, -65.5],
	[-1881.0, -65.5, -1876.9, -58.3], [-1876.9, -58.3, -1874.3, -52.9],
	[-1908.2, -130.4, -1900.9, -117.8], [-1900.9, -117.8, -1896.3, -110.1], [-1893.7, -104.6, -1890.5, -99.1],
	[-1884.0, -85.2, -1882.1, -81.9], [-1882.1, -81.9, -1879.1, -76.8], [-1879.1, -76.8, -1874.2, -69.4], [-1872.3, -70.3, -1863.3, -55.7], [-1863.3, -55.7, -1859.6, -49.6]]}
const STRIP_W := 3.2
const STRIP_IN := 0.16                  # ... and ends so far from the road, under the kerbstones (TileBuilder._kerbstones)

## Pieces with collision: boxes [centre along, up, out; size]. None stands on a kerb line; the clipped bushes by the stone front
## and the sign on Corporation Street's island reach into a footway, so they are as the lamp posts are, without.
const SOLID := {
	"rs_phone_box": [[Vector3(0, 1.2, 0), Vector3(0.94, 2.4, 0.94)]],
	"rs_planter_box": [[Vector3(0, 0.4, 0), Vector3(0.95, 0.8, 0.95)]],
	"rs_pier": [[Vector3(0, 1.4, 0), Vector3(0.84, 2.8, 0.84)]],
	"rs_lowwall": [[Vector3(0, 0.35, 0), Vector3(2.0, 0.8, 0.44)]],
	"rs_railings": [[Vector3(-1.87, 1.0, 0), Vector3(1.26, 2.0, 0.1)], [Vector3(1.87, 1.0, 0), Vector3(1.26, 2.0, 0.1)],
		[Vector3(-1.2, 1.0, -0.58), Vector3(0.1, 2.0, 1.1)], [Vector3(1.2, 1.0, -0.58), Vector3(0.1, 2.0, 1.1)]],
	"rs_balustrade": [[Vector3(0, 0.5, 0), Vector3(3.3, 1.1, 0.5)]],
	"bus_shelter": [[Vector3(0, 1.2, -1.35), Vector3(3.2, 2.4, 0.08)]],
}
const RANGE := {"rs_bollard": 170.0, "rs_lantern_post": 420.0, "rs_lantern_wall": 260.0, "rs_column1": 700.0, "rs_column2": 700.0,
	"rs_lamp_cream": 600.0, "rs_sign_historic": 500.0, "rs_phone_box": 420.0, "rs_pier": 420.0, "rs_lowwall": 420.0,
	"rs_railings": 260.0, "rs_balustrade": 420.0, "bus_shelter": 300.0, "rs_flower_bowl": 260.0}
const SHADOW := ["rs_lantern_post", "rs_phone_box", "rs_pier", "rs_lowwall", "rs_railings", "rs_topiary", "rs_planter_box", "rs_olive",
	"rs_sign_historic", "bus_shelter", "rs_column1", "rs_column2", "rs_lamp_cream", "rs_balustrade", "pillar_box"]
## Height of the light in each lantern, for the night glow and DayNight's lamp pool.
const LAMP_AT := {"rs_lantern_post": Vector3(0, 3.95, 0), "rs_column1": Vector3(0, 8.9, 1.0), "rs_lamp_cream": Vector3(0, 4.8, 0)}

## Where a tall column throws its light, for DayNight's lamp pool (which lights 21 m round a point): two points under each
## arm, nearer the ground than the head, so that the road is lit and not only the air over it.
const THROW := {"rs_column1": [Vector3(-7, 5.4, 3.0), Vector3(7, 5.4, 3.0)],
	"rs_column2": [Vector3(-5, 5.4, 4.5), Vector3(5, 5.4, 4.5), Vector3(-5, 5.4, -4.5), Vector3(5, 5.4, -4.5)],
	"rs_lamp_cream": [Vector3(0, 4.4, 1.5)]}
const JUNCTIONS := {"-2_-1": [Vector2(-1953, -188), Vector2(-1939, -174), Vector2(-1927, -160), Vector2(-1916, -146), Vector2(-1940, -152)],
	"-2_0": [Vector2(-1534, 474), Vector2(-1522, 463), Vector2(-1549, 482), Vector2(-1593, 412), Vector2(-1352, 596)]}
const ROAD_TOP := 0.036                  # a road's surface over its own height (TileBuilder.LAYER_Y)
const SLAB_LIFT := 0.11                  # the open spaces' slabs over the ground

static var _ground_fn := _find_ground()
static var _plan := {}                   # tile key -> what apply() worked out, for factories()
static var _lock := Mutex.new()
static var _mesh := {}                   # model (with its colour) -> Mesh with the game's materials
static var _pane_mat: StandardMaterial3D
static var _flag_mat: StandardMaterial3D
static var _slab_mat: ShaderMaterial
static var stats := {}                   # tile key -> counts, for the test


# ------------------------------------------------------------------------------------------ the tile's data

## Worker thread. Takes the generic pieces out of `res` and works out where everything stands.
static func apply(res: Dictionary, feats: Array, key: String) -> void:
	if key == ESP_KEY:
		_esplanade_wall(res)
	if key not in KEYS:
		return
	var t0 := Time.get_ticks_usec()
	var st := {"flags": 0, "lanterns": 0, "bollards": 0, "bins": 0, "benches": 0, "left_out": []}
	var found := _take(res, st)
	if key == "-2_0":
		_grey_kerbs(res, key)
	st["bricked"] = _one_brick(res)
	if key == "-2_0":
		_grey_disc(res)
		st["scraps"] = _no_scraps(res)
	var rings := _rings(feats)
	var tile_res := res
	st["cars_out"] = _park(res, rings)
	if key == "-2_-1":
		st["islet"] = _islet(res)
	res = _with_ends(res, key)           # from here on only read, but for the lists inside it
	res["close_by"] = CloseBy.new(res, rings)
	var lights := []                     # as `res.heads`, but light only: see lights()
	var out := {}                        # model -> Array[Transform3D]
	var spots := PackedVector2Array()    # kerb pieces, so that no bollard stands in one
	for row: Array in PLACES.get(key, []) + LmSvRochEast2.PLACES.get(key, []):
		var xf = _place(row, res, rings)
		if xf == null:
			(st.left_out as Array).append("%s %.1f %.1f" % [row[0], row[2], row[3]])
			continue
		_add(out, row[0], xf)
		spots.append(Vector2(xf.origin.x, xf.origin.z))
		var nm := String(row[0]).get_slice(":", 0)
		if LAMP_AT.has(nm):
			_head(res, xf * (LAMP_AT[nm] as Vector3), xf.basis.x)
		elif nm == "rs_column2":
			for s: float in [-1.0, 1.0]:
				_head(res, xf * Vector3(0, 8.9, s), xf.basis.x)
		for at: Vector3 in THROW.get(nm, []):
			lights.append([xf * at, Vector2(xf.basis.x.x, xf.basis.x.z), 0.0, 0.0])
	# the wide middle of the junctions, out of the columns' reach: the light of the traffic on the tarmac
	for q: Vector2 in JUNCTIONS.get(key, []):
		lights.append([Vector3(q.x, _top(res, q) + 5.4, q.y), Vector2(1, 0), 0.0, 0.0])
	# wall lanterns: the pictures' own, then tile_builder's places not already taken
	var walls: Array = []
	for w: Array in WALL_LANTERNS.get(key, []):
		var q := Vector2(w[0], w[1])
		var o := Vector2(w[2], w[3]).normalized()
		walls.append([Vector3(q.x, _top(res, q + o * 1.0) + float(w[4]), q.y), o])
	var own := walls.size()
	for w: Array in found.lanterns:
		var near := false
		for i in own:
			near = near or (walls[i][0] as Vector3).distance_to(w[0]) < 5.0
		if not near:
			walls.append(w)
	var lit := PackedVector2Array()
	for wi in walls.size():
		var w: Array = walls[wi]
		var o: Vector2 = w[1]
		var xf := Transform3D(Basis(Vector3.UP, atan2(o.x, o.y)), w[0])
		_add(out, "rs_lantern_wall", xf)
		var c := xf * Vector3(0, 0.75, 0.68)
		var clear := true
		for l in lit:
			clear = clear and l.distance_to(Vector2(c.x, c.z)) > (OWN_GAP if wi < own else HEAD_GAP)
		if clear and (wi < own or TileBuilder._road_dist(res.grid, res.segs, Vector2(c.x, c.z)) < 9.0):
			lit.append(Vector2(c.x, c.z))
			_head(res, c, xf.basis.x)
	# bollards: tile_builder has one every 4.2 m on both sides, the street about one in two
	var last := {}
	for b: Vector3 in found.bollards:
		var q := Vector2(b.x, b.z)
		var side := _road(res, q)[2] as float
		if last.has(side) and (last[side] as Vector2).distance_to(q) < BOLLARD_GAP:
			continue
		var busy := false
		for s in spots:
			busy = busy or s.distance_to(q) < 1.5
		if busy or not _free(res, rings, q, 0.4, 0.36):
			continue
		last[side] = q
		_add(out, "rs_bollard", Transform3D(Basis.IDENTITY, Vector3(q.x, b.y + PAVE_TOP, q.y)))
	for x: Transform3D in found.bins:
		x.origin += Vector3(0, PAVE_TOP, 0) + x.basis.z * 0.08
		if _free(res, rings, Vector2(x.origin.x, x.origin.z), 0.42):
			_add(out, "litter_bin", x)
	for x: Transform3D in found.benches:
		var q := Vector2(x.origin.x, x.origin.z)
		q += ((_road(res, q)[3] as Vector2) - q).normalized() * 0.08
		if not CALM.has_point(q) and _free(res, rings, q, 0.4):
			x.origin = Vector3(q.x, x.origin.y + PAVE_TOP, q.y)
			_add(out, "bench", x)
	var trees: PackedFloat32Array = res.trees
	for t: Array in TREES.get(key, []):
		if not _inside(rings, Vector2(t[0], t[1])):
			trees.append_array(PackedFloat32Array([t[0], t[1], t[2], _ground(t[0], t[1]), t[3]]))
	tile_res.trees = trees
	var flags := []
	for s: Array in found.strings:
		flags.append(_string_ends(s[0], s[1], rings, flags.size()))
	var slabs := _slabs(key, res, rings)
	st["paths_cut"] = _clear_paths(tile_res, res, rings)
	var laid := _laid(tile_res)
	var drawn := _drawn_ground(tile_res)
	var strips := _strips(key, res, rings, laid)
	st["slabs"] = slabs.size()
	st["strips"] = strips.size() / 3
	var paving := strips.duplicate()
	for ring: PackedVector2Array in slabs:
		paving.append_array(_slab_faces(res, ring, laid, drawn))
	for i in range(paving.size() - 3, -1, -3):          # a corner cut over a bend of the road
		var m := (paving[i] + paving[i + 1] + paving[i + 2]) / 3.0
		if _road(res, Vector2(m.x, m.z))[0] < 0.0:
			for k in 3:
				paving.remove_at(i)
	var ramps := _ramps(key, res, rings, paving)
	paving.append_array(ramps[0])
	st["ramps"] = [(ramps[0] as PackedVector3Array).size() / 3, (ramps[1] as PackedVector3Array).size() / 3]
	var ground: Dictionary = tile_res.ground
	if ground.has("faces"):
		var faces: PackedVector3Array = ground.faces
		faces.append_array(paving)
		faces.append_array(ramps[1])
		ground.faces = faces
	st["placed"] = {}
	for m in out:
		st.placed[m] = (out[m] as Array).size()
	st["ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	_lock.lock()
	_plan[key] = {"put": out, "flags": flags, "slabs": slabs, "strips": strips, "paving": paving, "lights": lights}
	stats[key] = st
	_lock.unlock()


## Side roads are drawn at the same height as the brick street and lie over it in grey patches, their white lines too: what
## lies inside the street's own width gets the street's brick, and the lines go, but for those at its two ends.
## Returns how many triangles were painted.
static func _one_brick(res: Dictionary) -> int:
	var S := TileBuilder.SEG
	var ways := {}                       # road -> its points
	for o in range(0, res.segs.size(), S):
		var r: Array = res.roads[int(res.segs[o + 4])]
		var a := Vector2(res.segs[o], res.segs[o + 1])
		if r[0] != "High Street" or r[2] == "primary" or a.x > -1540.0 or a.x < -1950.0:
			continue
		var ri := int(res.segs[o + 4])
		if not ways.has(ri):
			ways[ri] = PackedVector2Array([a])
		ways[ri].append(Vector2(res.segs[o + 2], res.segs[o + 3]))
	var rings := []
	for ri: int in ways:
		for ring in Geometry2D.offset_polyline(ways[ri], float(res.roads[ri][3]) * 0.5, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT):
			var box := Rect2(ring[0], Vector2.ZERO)
			for q in ring:
				box = box.expand(q)
			rings.append([box, ring])
	var brick := TileBuilder.lin("#7b5b4f")              # as TileBuilder paints the street
	brick.a = 0.6
	var layer: Array = res.layers[TileBuilder.L_MINOR]
	var v: PackedVector3Array = layer[0]
	var c: PackedColorArray = layer[1]
	var nv := PackedVector3Array()
	var nc := PackedColorArray()
	var done := 0
	for i in range(0, v.size() - 2, 3):
		var tri := PackedVector2Array([Vector2(v[i].x, v[i].z), Vector2(v[i + 1].x, v[i + 1].z), Vector2(v[i + 2].x, v[i + 2].z)])
		var tb := Rect2(tri[0], Vector2.ZERO).expand(tri[1]).expand(tri[2])
		var out: Array[PackedVector2Array] = [tri]
		var ins: Array[PackedVector2Array] = []
		if not c[i].is_equal_approx(brick):
			for h: Array in rings:
				if not (h[0] as Rect2).intersects(tb):
					continue
				var next: Array[PackedVector2Array] = []
				for p in out:
					var part := Geometry2D.intersect_polygons(p, h[1])
					if part.is_empty():
						next.append(p)
						continue
					ins.append_array(part)
					next.append_array(Geometry2D.clip_polygons(p, h[1]))
				out = next
		var n := (v[i + 1] - v[i]).cross(v[i + 2] - v[i])
		if ins.is_empty() or absf(n.y) < 0.0001:
			for k in 3:
				nv.append(v[i + k])
				nc.append(c[i + k])
			continue
		done += 1
		for part in [[out, c[i]], [ins, brick]]:
			for p: PackedVector2Array in part[0]:
				var idx := Geometry2D.triangulate_polygon(p)
				for t in range(0, idx.size(), 3):
					var w := []
					for k in 3:
						var q := p[idx[t + k]]
						w.append(Vector3(q.x, v[i].y - (n.x * (q.x - v[i].x) + n.z * (q.y - v[i].z)) / n.y, q.y))
						nc.append(part[1])
					_face_up(nv, w[0], w[1], w[2])
	if done > 0:
		layer[0] = nv
		layer[1] = nc
	layer = res.layers[TileBuilder.L_MARK]
	v = layer[0]
	c = layer[1]
	nv = PackedVector3Array()
	nc = PackedColorArray()
	for i in range(0, v.size() - 2, 3):
		var m := (v[i] + v[i + 1] + v[i + 2]) / 3.0
		var q := Vector2(m.x, m.z)
		var on := false
		if q.distance_to(Vector2(-1544.7, 465.8)) > 16.0 and q.distance_to(Vector2(-1910.0, -118.0)) > 26.0:
			for h: Array in rings:
				on = on or ((h[0] as Rect2).has_point(q) and Geometry2D.is_point_in_polygon(q, h[1]))
		if not on:
			for k in 3:
				nv.append(v[i + k])
				nc.append(c[i + k])
	if nv.size() < v.size():
		layer[0] = nv
		layer[1] = nc
	return done

## Lights for DayNight's pool that have no glowing plate of their own (LmRochC.lamp_heads() hands them on with its own).
static func lights(key: String) -> Array:
	_lock.lock()
	var out: Array = (_plan.get(key, {}) as Dictionary).get("lights", [])
	_lock.unlock()
	return out


static func _find_ground() -> Callable:
	var s := load("res://scripts/terrain.gd") as Script
	for m: Dictionary in s.get_script_method_list():
		if m.name == "ground":
			return Callable(s, "ground")
	return Callable()


## Which roads can be the nearest to a point, and which buildings can hold it, worked out once for each 4 m square: apply()
## asks several ten thousand times. In `res` (_with_ends()'s copy) as "close_by".
class CloseBy:
	const SIDE := 4.0
	const REACH := 2.85                  # from the middle of a square to its corners, and a little
	var segs: PackedFloat32Array
	var grid: Dictionary
	var roads: Array
	var rings: Array
	var boxes: Array[Rect2] = []
	var _segs := {}
	var _rings := {}

	func _init(res: Dictionary, r: Array) -> void:
		segs = res.segs
		grid = res.grid
		roads = res.roads
		rings = r
		for ring: PackedVector2Array in rings:
			var box := Rect2(ring[0], Vector2.ZERO)
			for q in ring:
				box = box.expand(q)
			boxes.append(box.grow(REACH))

	func segs_at(q: Vector2) -> PackedInt32Array:
		var c := Vector2i(floori(q.x / SIDE), floori(q.y / SIDE))
		var got = _segs.get(c)
		if got != null:
			return got
		var m := (Vector2(c) + Vector2(0.5, 0.5)) * SIDE
		var ids := LmRochD._round(grid, segs, m)
		var far := PackedFloat64Array()
		var most := INF
		for si in ids:
			var o := si * TileBuilder.SEG
			var e := Geometry2D.get_closest_point_to_segment(m, Vector2(segs[o], segs[o + 1]), Vector2(segs[o + 2], segs[o + 3]))
			var d := m.distance_to(e) - float(roads[int(segs[o + 4])][3]) * 0.5
			far.append(d)
			most = minf(most, d)
		var out := PackedInt32Array()
		for i in ids.size():
			if far[i] <= most + 2.0 * REACH:
				out.append(ids[i])
		_segs[c] = out
		return out

	func inside(q: Vector2) -> bool:
		var c := Vector2i(floori(q.x / SIDE), floori(q.y / SIDE))
		var got = _rings.get(c)
		if got == null:
			got = []
			var m := (Vector2(c) + Vector2(0.5, 0.5)) * SIDE
			for i in boxes.size():
				if boxes[i].has_point(m):
					got.append(rings[i])
			_rings[c] = got
		for r: PackedVector2Array in got:
			if Geometry2D.is_point_in_polygon(q, r):
				return true
		return false


## Height of the ground as drawn where the game knows it, else the survey's.
static func _ground(x: float, z: float) -> float:
	return _ground_fn.call(x, z) if _ground_fn.is_valid() else Terrain.height(x, z)


## `res` with every carriageway (not the paths, which do end there) that stops short of the tile's edge carried on over it: the rest of that road belongs to the next
## tile, and without it the paving would run out over the carriageway there.
static func _with_ends(res: Dictionary, key: String) -> Dictionary:
	var S := TileBuilder.SEG
	var segs: PackedFloat32Array = (res.segs as PackedFloat32Array).duplicate()
	var ij := key.split("_")
	var tile := Rect2(int(ij[0]) * Terrain.TILE, int(ij[1]) * Terrain.TILE, Terrain.TILE, Terrain.TILE)
	var ends := {}
	for o in range(0, segs.size(), S):
		for e in [0, 2]:
			var k := Vector2i(roundi(segs[o + e] * 10.0), roundi(segs[o + e + 1] * 10.0))
			ends[k] = ends.get(k, 0) + 1
	var grid: Dictionary = (res.grid as Dictionary).duplicate()
	for o in range(0, (res.segs as PackedFloat32Array).size(), S):
		if float(res.roads[int(segs[o + 4])][3]) < 4.0:
			continue
		for e in [0, 2]:
			var a := Vector2(segs[o + e], segs[o + e + 1])
			if ends[Vector2i(roundi(a.x * 10.0), roundi(a.y * 10.0))] > 1 or not _near(Vector3(a.x, 0, a.y)):
				continue
			var from := Vector2(segs[o + 2 - e], segs[o + 3 - e])
			var b := a + (a - from).normalized() * 25.0
			if not tile.has_point(a) or tile.has_point(b):
				continue
			var h := segs[o + 5 + e / 2]
			var si := segs.size() / S
			segs.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, segs[o + 4], h, h]))
			for cx in range(floori(minf(a.x, b.x) / 40.0), floori(maxf(a.x, b.x) / 40.0) + 1):
				for cz in range(floori(minf(a.y, b.y) / 40.0), floori(maxf(a.y, b.y) / 40.0) + 1):
					var c = grid.get(Vector2i(cx, cz), [])
					c = c.duplicate()
					c.append(si)
					grid[Vector2i(cx, cz)] = c
	var out := res.duplicate()
	out.segs = segs
	out.grid = grid
	return out


## Clear of roads, walls and the walkers' lines (`gap` metres from the middle of the piece).
static func _free(res: Dictionary, rings: Array, q: Vector2, gap: float, wall := 0.2) -> bool:
	if _road(res, q)[0] < 0.1:
		return false
	for r: PackedVector2Array in rings:
		if Geometry2D.is_point_in_polygon(q, r):
			return false
		for i in r.size():
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, r[i], r[(i + 1) % r.size()])) < wall:
				return false
	var wg = res.get("walk")
	if wg != null:
		for cx in range(-1, 2):
			for cz in range(-1, 2):
				for i in wg.cell_at(q.x + cx * 20.0, q.y + cz * 20.0):
					var a := Vector2(wg.pos[i].x, wg.pos[i].z)
					for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
						var b := Vector2(wg.pos[wg.adj[k]].x, wg.pos[wg.adj[k]].z)
						if q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) < gap:
							return false
	return true


static func _add(out: Dictionary, model: String, xf: Transform3D) -> void:
	if not out.has(model):
		out[model] = []
	out[model].append(xf)


static func _head(res: Dictionary, at: Vector3, along: Vector3) -> void:
	if res.has("heads"):
		(res.heads as Array).append([at, Vector2(along.x, along.z).normalized(), 0.16, 0.16])


## The Esplanade under the castle: between two lengths of brick retaining wall the bank of the path above came out as an
## upright face of grass 3.5 m high. It is made brick, as the wall either side of it. Gives how many triangles.
const ESP_KEY := "-3_-1"
const ESP_A := Vector2(-2038.0, -9.0)    # the foot of that wall
const ESP_B := Vector2(-2024.4, -46.1)

static func _esplanade_wall(res: Dictionary) -> int:
	var v: PackedVector3Array = res.earth[0]
	var n: PackedVector3Array = res.earth[1]
	var c: PackedColorArray = res.earth[2]
	var kept := [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	var brick := TileBuilder.lin("#8a5a46")
	var moved := 0
	for i in range(0, v.size() - 2, 3):
		var wall := absf(n[i].y) < 0.3 and maxf(v[i].y, maxf(v[i + 1].y, v[i + 2].y)) > 6.5
		for k in 3:
			var q := Vector2(v[i + k].x, v[i + k].z)
			wall = wall and q.distance_to(Geometry2D.get_closest_point_to_segment(q, ESP_A, ESP_B)) < 1.5
		if wall:
			moved += 1
		for k in 3:
			if wall:
				res.conc[0].append(v[i + k])
				res.conc[1].append(n[i + k])
				res.conc[2].append(brick)
			else:
				kept[0].append(v[i + k])
				kept[1].append(n[i + k])
				kept[2].append(c[i + k])
	res.earth = kept
	return moved


## Building outlines near the street.
static func _rings(feats: Array) -> Array:
	var out := []
	for f: Dictionary in feats:
		var p: Array = f["p"]
		if p.size() < 8 or not (f["t"] as Dictionary).has("building"):
			continue
		var q := Vector2(float(p[0]) * 0.1, float(p[1]) * 0.1)
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q, A, B)) > REACH + 20.0:
			continue
		out.append(TileBuilder._pts(p))
	return out


## Takes out the parked cars that stand in a building near the street: tile_builder's parking rule does not see the
## buildings that have a model of their own. Gives how many.
static func _park(res: Dictionary, rings: Array) -> int:
	var pk: PackedFloat32Array = res.get("parked", PackedFloat32Array())
	var left := PackedFloat32Array()
	for o in range(0, pk.size() - 5, 6):
		if not _car_in(rings, Vector2(pk[o], pk[o + 2]), pk[o + 3]) and not LmSvBanks.in_way(Vector2(pk[o], pk[o + 2])):
			left.append_array(pk.slice(o, o + 6))
	res.parked = left
	return (pk.size() - left.size()) / 6


## The grass islet in the junction at the bridge end: its rim kept the height of the road before that is eased down to the
## lower one beside it, and stood up to half a metre over the tarmac, where a car hung on it. Nothing of it is left higher than the
## tarmac next to it. Seen and solid ground alike. Gives how many corners came down.
const ISLET := Rect2(-1942.4, -178.6, 4.4, 4.7)

static func _islet(res: Dictionary) -> int:
	var road := _islet_road(res)
	var g: Dictionary = res.ground
	if road.is_empty() or not g.has("near") or not g.has("faces"):
		return 0
	var seen: PackedVector3Array = g.near[0]
	var solid: PackedVector3Array = g.faces
	var n := [0]
	g.near[0] = _down_to(seen, road, n)
	g.faces = _down_to(solid, road, n)
	return n[0]


## `list` with every point in the islet that stands over the tarmac by it brought down; n[0] counts them.
static func _down_to(list: PackedVector3Array, road: Array, n: Array) -> PackedVector3Array:
	for i in list.size():
		var p := list[i]
		if ISLET.has_point(Vector2(p.x, p.z)):
			var y := _tarmac_by(road, Vector2(p.x, p.z)) + 0.03
			if p.y > y + 0.001:
				list[i] = Vector3(p.x, y, p.z)
				n[0] += 1
	return list


## The tarmac round the islet, as triangles.
static func _islet_road(res: Dictionary) -> Array:
	var road := []
	for li: int in [TileBuilder.L_MINOR, TileBuilder.L_MAJOR]:
		var v: PackedVector3Array = res.layers[li][0]
		for i in range(0, v.size() - 2, 3):
			var lo := v[i].min(v[i + 1]).min(v[i + 2])
			var hi := v[i].max(v[i + 1]).max(v[i + 2])
			if ISLET.grow(1.0).intersects(Rect2(lo.x, lo.z, hi.x - lo.x, hi.z - lo.z)):
				road.append([v[i], v[i + 1], v[i + 2]])
	return road


## Height of the solid ground in the islet at `q`, or of the tarmac by it where there is none.
static func _islet_top(res: Dictionary, q: Vector2) -> float:
	var v: PackedVector3Array = (res.ground as Dictionary).get("faces", PackedVector3Array())
	var best := -INF
	for i in range(0, v.size() - 2, 3):
		if absf(v[i].x - q.x) > 12.0 or absf(v[i].z - q.y) > 12.0:
			continue
		var hit = Geometry3D.ray_intersects_triangle(Vector3(q.x, 500.0, q.y), Vector3.DOWN, v[i], v[i + 1], v[i + 2])
		if hit != null:
			best = maxf(best, hit.y)
	return best if best > -INF else _tarmac_by(_islet_road(res), q) + 0.03

## Height of the tarmac at `q`, or at its nearest point.
static func _tarmac_by(road: Array, q: Vector2) -> float:
	var best := INF
	var y := INF
	for t: Array in road:
		for k in 3:
			var a := Vector2(t[k].x, t[k].z)
			var b := Vector2(t[(k + 1) % 3].x, t[(k + 1) % 3].z)
			var c := Geometry2D.get_closest_point_to_segment(q, a, b)
			var d := c.distance_to(q)
			if d < best:
				best = d
				y = lerpf(t[k].y, t[(k + 1) % 3].y, a.distance_to(c) / maxf(a.distance_to(b), 1e-4))
	return y


## True if the outline of a car (4.4 by 1.9 m) at `q` with heading `ang` reaches into a building.
static func _car_in(rings: Array, q: Vector2, ang: float) -> bool:
	var f := Vector2(sin(ang), cos(ang))
	var s := f.orthogonal()
	for along: float in [-2.2, -1.1, 0.0, 1.1, 2.2]:
		for out: float in [-0.95, 0.0, 0.95]:
			if _inside(rings, q + f * along + s * out):
				return true
	return false


## Paving from the walls of the new fronts to the kerb, as one list of triangles: the ground builder leaves bare gravel
## or grass there. It follows the pavement's own height, or the ground's where that is higher, and reaches a metre under
## the wall line, so that shop doorways have a floor.
static func _strips(key: String, res: Dictionary, rings: Array, laid: TriangleMesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	var fronts: Array = (FRONTS.get(key, []) as Array).duplicate()
	for id: String in {"-2_-1": ["george", "castle", "boards", "bistro"], "-2_0": ["pubs", "row", "gate", "bank"]}[key]:
		fronts.append_array(LmRochC.APRONS[id])
	fronts.append_array(LmSvRochEast2.APRONS.get(key, []))
	var last := []
	var end := Vector2.INF
	for f: Array in fronts:
		var a := Vector2(f[0], f[1])
		if a.distance_to(end) > 0.1:         # else the next front of a row: its paving joins on
			last = []
		end = Vector2(f[2], f[3])
		var b := Vector2(f[2], f[3])
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x)
		var mid := (a + b) * 0.5
		if _road(res, mid - n)[0] < _road(res, mid + n)[0]:
			n = -n
		var count := maxi(1, ceili(a.distance_to(b)))
		for i in count + 1:
			var p := a.lerp(b, float(i) / count)
			var row := []
			if _road(res, p)[0] > 0.3:
				var w := 0.1
				while w < STRIP_W:
					var q := p + n * (w + 0.1)
					if _road(res, q)[0] < STRIP_IN:
						var far := 0.1       # just there, not to the nearest 0.1 m: the edge waved
						for k in 6:
							far -= 0.1 / (2 << k) * (1.0 if _road(res, p + n * (w + far))[0] < STRIP_IN else -1.0)
						w += clampf(far, 0.0, 0.1)
						break
					if w > 0.3 and _in(res, rings, q):
						break
					w += 0.1
				for o: float in [-1.0, 0.0, w * 0.5, w]:
					var q := p + n * o
					var g := p + n * maxf(o, 0.0)
					row.append(Vector3(q.x, _over(laid, g, maxf(_top(res, g), _ground(g.x, g.y) + 0.07) + 0.02), q.y))
			if not last.is_empty() and not row.is_empty():
				for k in 3:
					for t: Array in [[last[k], last[k + 1], row[k + 1]], [last[k], row[k + 1], row[k]]]:
						if absf(((t[1] as Vector3) - t[0]).cross((t[2] as Vector3) - t[0]).y) < 0.001:
							continue
						# Godot draws clockwise faces seen from the front: face up
						if ((t[1] as Vector3) - t[0]).cross((t[2] as Vector3) - t[0]).y > 0.0:
							out.append_array([t[0], t[2], t[1]])
						else:
							out.append_array(t)
			last = row
	return out


## What the ground builder has laid flat here (pavements, paths, their collision and the ground's), to put the paving over.
static func _laid(res: Dictionary) -> TriangleMesh:
	var f := PackedVector3Array()
	var lists := [res.col, (res.ground as Dictionary).get("faces", PackedVector3Array())]
	for l in res.layers:
		lists.append(l[0])
	for l: PackedVector3Array in lists:
		for i in range(0, l.size() - 2, 3):
			var p := l[i]
			# (first the box round everything _near() takes)
			if p.x > -1979.0 and p.x < -1499.0 and p.z > -219.0 and p.z < 519.0 and _near(p):
				f.append(p)
				f.append(l[i + 1])
				f.append(l[i + 2])
	var out := TriangleMesh.new()
	out.create_from_faces(f)
	return out


## The paving's height y at q, or just over whatever is laid there up to 0.3 m higher.
static func _over(laid: TriangleMesh, q: Vector2, y: float) -> float:
	var hit := laid.intersect_segment(Vector3(q.x, y + 0.3, q.y), Vector3(q.x, y - 0.01, q.y))
	return y if hit.is_empty() else (hit.position as Vector3).y + 0.01


## Where _slab_faces() looks for the ground in a triangle, as parts of its three corners.
const PROBES: Array[Vector3] = [Vector3(1, 1, 1) / 3.0, Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0.5, 0.5, 0), Vector3(0, 0.5, 0.5), Vector3(0.5, 0, 0.5), Vector3(0.6, 0.2, 0.2), Vector3(0.2, 0.6, 0.2), Vector3(0.2, 0.2, 0.6)]


## One of _slabs()' outlines as triangles laid over the ground, none longer than 1.2 m, facing up.
static func _slab_faces(res: Dictionary, ring: PackedVector2Array, laid: TriangleMesh, drawn: TriangleMesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	var idx := Geometry2D.triangulate_polygon(ring)
	var work := []
	for t in range(0, idx.size(), 3):
		work.append([ring[idx[t]], ring[idx[t + 1]], ring[idx[t + 2]]])
	var tops := {}
	var flat := []
	while not work.is_empty():
		var t: Array = work.pop_back()
		var long := 0
		for k in 3:
			if (t[k] as Vector2).distance_to(t[(k + 1) % 3]) > (t[long] as Vector2).distance_to(t[(long + 1) % 3]):
				long = k
		var a: Vector2 = t[long]
		var b: Vector2 = t[(long + 1) % 3]
		var c: Vector2 = t[(long + 2) % 3]
		if a.distance_to(b) > 1.2:
			work.append([a, (a + b) * 0.5, c])
			work.append([(a + b) * 0.5, b, c])
			continue
		for q: Vector2 in [a, b, c]:
			if not tops.has(q):
				var r := _road(res, q)
				tops[q] = _over(laid, q, maxf(_ground(q.x, q.y) + SLAB_LIFT, r[1] + PAVE_TOP if r[0] < PAVE_W else -INF))
		flat.append([a, b, c])
	# the ground as it is drawn rises between those corners in places: lift the corners until none of it shows
	if drawn != null:
		var before := tops.duplicate()
		for pass_i in 8:
			var low := false
			for t: Array in flat:
				for w: Vector3 in PROBES:
					var q: Vector2 = t[0] * w.x + t[1] * w.y + t[2] * w.z
					var y: float = tops[t[0]] * w.x + tops[t[1]] * w.y + tops[t[2]] * w.z
					var hit := drawn.intersect_segment(Vector3(q.x, y + 0.3, q.y), Vector3(q.x, y - 0.01, q.y))
					if not hit.is_empty():
						var up := (hit.position as Vector3).y + 0.01 - y
						if up > 0.0005:         # most at the corner it is nearest to
							low = true
							for k in 3:
								tops[t[k]] += up * w[k] / w.length_squared()
			if not low:
				break
		# and their neighbours with them, at no more than 1 in 3, so that no lump stands up
		var lifts := []
		for q: Vector2 in tops:
			if tops[q] - before[q] > 0.0:
				lifts.append([q, tops[q] - before[q]])
		for q: Vector2 in tops:
			for l: Array in lifts:
				tops[q] = maxf(tops[q], before[q] + l[1] - q.distance_to(l[0]) / 3.0)
	for t: Array in flat:
		_face_up(out, Vector3(t[0].x, tops[t[0]], t[0].y), Vector3(t[1].x, tops[t[1]], t[1].y), Vector3(t[2].x, tops[t[2]], t[2].y))
	return out


## The ground as it is drawn close by, where slabs lie on it (it follows the paths more closely than the ground stood on);
## null if there is none.
static func _drawn_ground(res: Dictionary) -> TriangleMesh:
	var near: Array = (res.ground as Dictionary).get("near", [])
	if near.size() < 4:
		return null
	var v: PackedVector3Array = near[0]
	var ix: PackedInt32Array = near[3]
	var f := PackedVector3Array()
	for i in range(0, ix.size() - 2, 3):
		var p := v[ix[i]]
		if (p.x > -1979.0 and p.x < -1499.0 and p.z > -219.0 and p.z < 519.0 and _near(p)) or EAST_END.has_point(Vector2(p.x, p.z)):
			f.append(p)
			f.append(v[ix[i + 1]])
			f.append(v[ix[i + 2]])
	if f.is_empty():
		return null
	var out := TriangleMesh.new()
	out.create_from_faces(f)
	return out


## Cuts the mapped paths out of the slabs that now lie over them, those of the next tile too: a path is drawn by one tile right
## across the edge. Only what is drawn goes; the walkers' lines stay. Returns how many triangles were cut.
static func _clear_paths(tile_res: Dictionary, res: Dictionary, rings: Array) -> int:
	var holes := []
	for key: String in KEYS:
		for ring: PackedVector2Array in _slabs(key, res, rings):
			var box := Rect2(ring[0], Vector2.ZERO)
			for q in ring:
				box = box.expand(q)
			holes.append([box, ring])
	var layer: Array = tile_res.layers[TileBuilder.L_FOOT]
	var v: PackedVector3Array = layer[0]
	var c: PackedColorArray = layer[1]
	var nv := PackedVector3Array()
	var nc := PackedColorArray()
	var cut := 0
	if holes.is_empty():
		return 0
	var round_all: Rect2 = holes[0][0]
	for h: Array in holes:
		round_all = round_all.merge(h[0])
	var x0 := round_all.position.x
	var x1 := round_all.end.x
	var z0 := round_all.position.y
	var z1 := round_all.end.y
	var from := 0                        # what is left whole is taken over in runs
	for i in range(0, v.size() - 2, 3):
		var p0 := v[i]
		var p1 := v[i + 1]
		var p2 := v[i + 2]
		if maxf(p0.x, maxf(p1.x, p2.x)) < x0 or minf(p0.x, minf(p1.x, p2.x)) > x1 or maxf(p0.z, maxf(p1.z, p2.z)) < z0 or minf(p0.z, minf(p1.z, p2.z)) > z1:
			continue
		var tri := PackedVector2Array([Vector2(p0.x, p0.z), Vector2(p1.x, p1.z), Vector2(p2.x, p2.z)])
		var left: Array[PackedVector2Array] = [tri]
		var hit := false
		for h: Array in holes:
			if not (h[0] as Rect2).intersects(Rect2(tri[0], Vector2.ZERO).expand(tri[1]).expand(tri[2])) or Geometry2D.intersect_polygons(tri, h[1]).is_empty():
				continue
			hit = true
			var next: Array[PackedVector2Array] = []
			for p in left:
				next.append_array(Geometry2D.clip_polygons(p, h[1]))
			left = next
		if not hit:
			continue
		nv.append_array(v.slice(from, i))
		nc.append_array(c.slice(from, i))
		from = i + 3
		cut += 1
		var n := (v[i + 1] - v[i]).cross(v[i + 2] - v[i])
		if absf(n.y) < 0.0001:
			continue
		for p in left:
			var idx := Geometry2D.triangulate_polygon(p)
			for t in range(0, idx.size(), 3):
				var w := []
				for k in 3:
					var q := p[idx[t + k]]
					w.append(Vector3(q.x, v[i].y - (n.x * (q.x - v[i].x) + n.z * (q.y - v[i].z)) / n.y, q.y))
					nc.append(c[i])
				_face_up(nv, w[0], w[1], w[2])
	if cut > 0:
		nv.append_array(v.slice(from))
		nc.append_array(c.slice(from))
		layer[0] = nv
		layer[1] = nc
	return cut


## Godot draws clockwise faces seen from the front: face up.
static func _face_up(out: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	if (b - a).cross(c - a).y > 0.0:
		out.append_array([a, c, b])
	else:
		out.append_array([a, b, c])


## Slopes from the open edges of the paving down to what lies beside it, so that neither a walker nor a wheel meets a
## step there: [those over the ground, drawn as paving too; those over the kerb, which has its own stone drawn].
static func _ramps(key: String, res: Dictionary, rings: Array, paving: PackedVector3Array) -> Array:
	var edges := {}                      # edge -> [a, b, the triangle's third point], once only
	var id := func(v: Vector3) -> Vector3i: return Vector3i((v * 100.0).round())
	for i in range(0, paving.size(), 3):
		for k in 3:
			var a := paving[i + k]
			var b := paving[i + (k + 1) % 3]
			var ia: Vector3i = id.call(a)
			var ib: Vector3i = id.call(b)
			if ia == ib:
				continue
			var e := [ia, ib] if ia < ib else [ib, ia]
			if edges.has(e):
				edges[e] = null
			else:
				edges[e] = [a, b, paving[i + (k + 2) % 3]]
	var ground := (res.ground as Dictionary).get("faces", PackedVector3Array()) as PackedVector3Array
	var seen := PackedVector3Array()
	var kerb := PackedVector3Array()
	var ways := {}                       # corner -> [the corner, ways out of the paving there]
	for e in edges:
		if edges[e] == null:
			continue
		var a: Vector3 = edges[e][0]
		var b: Vector3 = edges[e][1]
		var o := Vector2(b.z - a.z, a.x - b.x).normalized()
		if o.dot(Vector2(edges[e][2].x - a.x, edges[e][2].z - a.z)) > 0.0:
			o = -o
		var mid := Vector2(a.x + b.x, a.z + b.z) * 0.5
		if o == Vector2.ZERO or _on_edge(key, Vector2(a.x, a.z)) and _on_edge(key, Vector2(b.x, b.z)) or _in(res, rings, mid + o * 0.05) and _in(res, rings, mid + o * 0.25):
			continue
		var fa := _ramp_foot(key, res, ground, a, o)
		var fb := _ramp_foot(key, res, ground, b, o)
		_ramp_face(res, seen, kerb, a, b, fb)
		_ramp_face(res, seen, kerb, a, fb, fa)
		for v: Vector3 in [a, b]:
			var way: Array = ways.get_or_add(id.call(v), [v, []])
			way[1].append(o)
			way.append(Vector2(v.x, v.z) - mid)
	# round the corners that stand out
	for k in ways:
		var v: Vector3 = ways[k][0]
		var os: Array = ways[k][1]
		if os.size() == 1:                # the paving goes on into a building: a slope sideways too
			var on: Vector2 = (ways[k][2] as Vector2).normalized()
			if not _in(res, rings, Vector2(v.x, v.z) + (on + os[0]) * 0.6):
				os.append(on)
		os.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.angle() < y.angle())
		for w in os.size():
			var turn := fposmod((os[w] as Vector2).angle_to(os[(w + 1) % os.size()]), TAU)
			if os.size() < 2 or turn < 0.05 or turn > PI * 0.95:
				continue
			var n := maxi(1, ceili(turn / 0.8))
			for i in n:
				var p := _ramp_foot(key, res, ground, v, (os[w] as Vector2).rotated(turn * i / n))
				var q := _ramp_foot(key, res, ground, v, (os[w] as Vector2).rotated(turn * (i + 1) / n))
				_ramp_face(res, seen, kerb, v, p, q)
	# none that lies wholly over the paving, where two strips meet at different heights
	var whole := TriangleMesh.new()
	whole.create_from_faces(paving + seen)
	var free := PackedVector3Array()
	for i in range(0, kerb.size(), 3):
		var m := (kerb[i] + kerb[i + 1] + kerb[i + 2]) / 3.0
		var bare := false
		for q: Vector3 in [m, (kerb[i] + kerb[i + 1]) * 0.45 + m * 0.1, (kerb[i + 1] + kerb[i + 2]) * 0.45 + m * 0.1, (kerb[i + 2] + kerb[i]) * 0.45 + m * 0.1]:
			bare = bare or whole.intersect_segment(q + Vector3(0, 0.5, 0), q - Vector3(0, 0.12, 0)).is_empty()
		if bare:
			for k in 3:
				free.append(kerb[i + k])
	return [seen, free]


## A slope's triangle: over the kerb or the road if any of it is (then not drawn), else over the ground.
static func _ramp_face(res: Dictionary, seen: PackedVector3Array, kerb: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	var m := (a + b + c) / 3.0
	for p: Vector3 in [b, c, m]:
		if _road(res, Vector2(p.x, p.z))[0] < 0.0:
			_face_up(kerb, a, b, c)
			return
	_face_up(seen, a, b, c)


## Where a slope from the paving's edge at v, going out along n, meets the road or the ground.
static func _ramp_foot(key: String, res: Dictionary, ground: PackedVector3Array, v: Vector3, n: Vector2) -> Vector3:
	var q := Vector2(v.x, v.z) + n * 0.28
	var r := _road(res, q)
	if r[0] >= 0.0:
		q = Vector2(v.x, v.z) + n * clampf((v.y - _solid_ground(key, ground, q)) / 0.25, 0.28, 1.8)
		r = _road(res, q)
	var y: float = r[1] + ROAD_TOP if r[0] < 0.0 else _solid_ground(key, ground, q) - 0.01
	return Vector3(q.x, minf(y, v.y), q.y)

## Height of the tile's collision ground at q: its 5 m grid comes first in ground.faces (Terrain.collision_from()).
static func _solid_ground(key: String, faces: PackedVector3Array, q: Vector2) -> float:
	var ij := key.split("_")
	var m := Terrain.n - 1
	var f := (q - Vector2(int(ij[0]), int(ij[1])) * Terrain.TILE) / Terrain.res
	if f.x < 0.0 or f.y < 0.0 or f.x >= m or f.y >= m or faces.size() < m * m * 6:
		return _ground(q.x, q.y) - 0.1
	var o := (int(f.y) * m + int(f.x)) * 6
	var tx := f.x - int(f.x)
	var tz := f.y - int(f.y)
	if tx + tz <= 1.0:
		return faces[o].y + tx * (faces[o + 1].y - faces[o].y) + tz * (faces[o + 2].y - faces[o].y)
	return faces[o + 4].y + (1.0 - tx) * (faces[o + 5].y - faces[o + 4].y) + (1.0 - tz) * (faces[o + 3].y - faces[o + 4].y)


## SLABS without the parts under roads and buildings.
static func _slabs(key: String, res: Dictionary, rings: Array) -> Array:
	var out := []
	var segs: PackedFloat32Array = res.segs
	for flat: Array in SLABS.get(key, []):
		var whole := PackedVector2Array()
		for i in range(0, flat.size(), 2):
			whole.append(Vector2(flat[i], flat[i + 1]))
		var mid := whole[0]
		var cuts := []
		for r: PackedVector2Array in rings:
			if r[0].distance_to(mid) < 60.0:
				cuts.append(r)
		for o in range(0, segs.size(), TileBuilder.SEG):
			var a := Vector2(segs[o], segs[o + 1])
			var b := Vector2(segs[o + 2], segs[o + 3])
			if a.distance_to(b) > 0.01 and Geometry2D.get_closest_point_to_segment(mid, a, b).distance_to(mid) < 45.0:
				var u := (b - a).normalized()
				var n := Vector2(-u.y, u.x) * (float(res.roads[int(segs[o + 4])][3]) * 0.5 + (-0.02 if EAST_END.has_point(mid) else 0.12))
				u *= 0.3
				cuts.append(PackedVector2Array([a - u + n, b + u + n, b + u - n, a - u - n]))
		var left := Geometry2D.intersect_polygons(whole, _tile_ring(key))
		for c: PackedVector2Array in cuts:
			var next: Array[PackedVector2Array] = []
			for p: PackedVector2Array in left:
				for q: PackedVector2Array in Geometry2D.clip_polygons(p, c):
					if not Geometry2D.is_polygon_clockwise(q) and absf(TileBuilder.area(q)) > 0.5:
						next.append(q)
			left = next
		# clipping along shared walls leaves spikes of no width, which cannot be cut into triangles: 3 cm in takes them off
		for p: PackedVector2Array in left:
			for q: PackedVector2Array in Geometry2D.offset_polygon(p, -0.03):
				if not Geometry2D.is_polygon_clockwise(q) and not Geometry2D.triangulate_polygon(q).is_empty():
					out.append(q)
	return out


## The tile's square, and 3 cm over: _slabs() takes that off again.
static func _tile_ring(key: String) -> PackedVector2Array:
	var ij := key.split("_")
	var a := Vector2(int(ij[0]), int(ij[1])) * Terrain.TILE - Vector2(0.03, 0.03)
	var b := a + Vector2(1, 1) * (Terrain.TILE + 0.06)
	return PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)])


## On the tile's edge: the next tile's paving goes on there.
static func _on_edge(key: String, q: Vector2) -> bool:
	var ij := key.split("_")
	var f := (q - Vector2(int(ij[0]), int(ij[1])) * Terrain.TILE)
	return minf(minf(f.x, f.y), minf(Terrain.TILE - f.x, Terrain.TILE - f.y)) < 0.01 and minf(f.x, f.y) > -0.01


static func _inside(rings: Array, q: Vector2) -> bool:
	for r: PackedVector2Array in rings:
		if Geometry2D.is_point_in_polygon(q, r):
			return true
	return false


## _inside() for the buildings that res["close_by"] knows.
static func _in(res: Dictionary, rings: Array, q: Vector2) -> bool:
	var by: CloseBy = res.get("close_by")
	return by.inside(q) if by != null else _inside(rings, q)


## The road pieces in the 40 m squares round q, each once, none without length.
static func _round(grid: Dictionary, segs: PackedFloat32Array, q: Vector2) -> PackedInt32Array:
	var cx := floori(q.x / 40.0)
	var cz := floori(q.y / 40.0)
	var seen := {}
	var out := PackedInt32Array()
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for si in grid.get(Vector2i(cx + dx, cz + dz), []):
				if seen.has(si):
					continue
				seen[si] = true
				var o := int(si) * TileBuilder.SEG
				if Vector2(segs[o], segs[o + 1]).distance_to(Vector2(segs[o + 2], segs[o + 3])) >= 0.01:
					out.append(si)
	return out


## The nearest road: [distance beyond its edge, height there, side (+1 / -1), nearest point, unit direction].
static func _road(res: Dictionary, q: Vector2) -> Array:
	var segs: PackedFloat32Array = res.segs
	var by: CloseBy = res.get("close_by")
	var roads: Array = res.roads
	var best := INF
	var at := -1
	var on := q
	for si in (by.segs_at(q) if by != null else _round(res.grid, segs, q)):
		var o := si * TileBuilder.SEG
		var c := Geometry2D.get_closest_point_to_segment(q, Vector2(segs[o], segs[o + 1]), Vector2(segs[o + 2], segs[o + 3]))
		var d := q.distance_to(c) - float(roads[int(segs[o + 4])][3]) * 0.5
		if d < best:
			best = d
			at = o
			on = c
	if at < 0:
		return [INF, Terrain.height(q.x, q.y), 1.0, q, Vector2.RIGHT, 0]
	var a := Vector2(segs[at], segs[at + 1])
	var b := Vector2(segs[at + 2], segs[at + 3])
	var L := a.distance_to(b)
	var u := (b - a) / L
	var side := signf(u.cross(q - on))
	# the same side has the same sign whichever way the road was drawn (street runs toward +z)
	if u.y < 0.0:
		side = -side
		u = -u
	return [best, lerpf(segs[at + 5], segs[at + 6], on.distance_to(a) / L), side, on, u, int(segs[at + 4])]


## Height of the paving at q: the pavement beside the road, or the ground.
static func _top(res: Dictionary, q: Vector2) -> float:
	if ISLET.has_point(q):               # (the road's own height is not the tarmac's there)
		return _islet_top(res, q)
	var r := _road(res, q)
	if r[0] < 0.0:
		return r[1] + 0.03
	if r[0] < PAVE_W:
		return r[1] + PAVE_TOP
	return _ground(q.x, q.y) + 0.1


## Where a row of PLACES stands, or null if the map no longer leaves room there.
static func _place(row: Array, res: Dictionary, rings: Array) -> Variant:
	var q := Vector2(row[2], row[3])
	var f := Vector2.RIGHT
	var stretch := 1.0
	if row[1] == "kerb":
		var r := _road(res, q)
		if r[0] > 8.0:
			return null
		var u: Vector2 = r[4]
		var n: Vector2 = (q - (r[3] as Vector2)).normalized()
		q = (r[3] as Vector2) + n * (float(res.roads[r[5]][3]) * 0.5 + float(row[4]))
		f = (-n).rotated(deg_to_rad(float(row[5])))
		if u == Vector2.ZERO:
			return null
	else:
		f = Vector2(row[4], row[5]).normalized()
		stretch = row[6]
	if _road(res, q)[0] < 0.2 or _inside(rings, q):
		return null
	var y := _top(res, q)
	if String(row[0]).begins_with("rs_flower_bowl"):
		y += 2.62
	return Transform3D(Basis(Vector3.UP, atan2(f.x, f.y)) * Basis.from_scale(Vector3(stretch, 1, 1)), Vector3(q.x, y, q.y))


## tile_builder's own flags, lanterns, bollards, bins and benches on this street: out of res.detail, their places returned.
static func _take(res: Dictionary, st: Dictionary) -> Dictionary:
	var found := {"strings": [], "lanterns": [], "bollards": [], "bins": [], "benches": []}
	var v: PackedVector3Array = res.detail[0]
	var n: PackedVector3Array = res.detail[1]
	var c: PackedColorArray = res.detail[2]
	var cord := TileBuilder.lin("#2a2a2a")
	var iron := TileBuilder.lin("#283137")
	var band := TileBuilder.lin("#b3a790")
	var black := TileBuilder.lin("#1c1d1f")
	var gilt := TileBuilder.lin("#b8944e")
	var wood := TileBuilder.lin("#7a5a3c")
	var lk := TileBuilder.lin("#1b1c1e")
	var glass := TileBuilder.lin("#eedfc2")
	var kinds := {cord: 0, iron: 1, black: 2, lk: 3}
	var cuts := []                       # [first vertex, how many], in order
	var i := 0
	var size := v.size()
	while i < size:
		var kind: int = kinds.get(c[i], -1)
		if kind < 0 or not _near(v[i]):
			i += 3
			continue
		var took := 0
		match kind:
			0:
				if i + 36 <= size and c[i + 35] == cord:
					var k := i + 36
					while k + 36 <= size and _thin(v, n, k) and k < i + 36 * 40:
						k += 36
					if k - i > 36 * 8:
						took = k - i
						var m := _mid(v, i)
						found.strings.append([m, Vector2(-n[i].x, -n[i].z).normalized()])
						st.flags += 1
			1:
				if i + 72 <= size and c[i + 35] == iron and c[i + 36] == band and c[i + 71] == band:
					took = 72
					var lo := INF
					for k in 36:
						lo = minf(lo, v[i + k].y)
					var m := _mid(v, i)
					found.bollards.append(Vector3(m.x, lo + 0.2, m.z))
					st.bollards += 1
			2:
				if i + 108 <= size and c[i + 36] == gilt and c[i + 72] == black and c[i + 107] == black:
					took = 108
					var m := _mid(v, i)
					found.bins.append(Transform3D(_facing_road(res, m), Vector3(m.x, m.y - 0.475, m.z)))
					st.bins += 1
				elif i + 144 <= size and c[i + 36] == black and c[i + 72] == wood and c[i + 108] == wood and c[i + 143] == wood:
					took = 144
					var seat := _mid(v, i + 72)
					var back := _mid(v, i + 108)
					var f := Vector2(seat.x - back.x, seat.z - back.z).normalized()
					found.benches.append(Transform3D(Basis(Vector3.UP, atan2(f.x, f.y)), Vector3(seat.x, seat.y - 0.48, seat.z)))
					st.benches += 1
			3:
				if i + 288 <= size and c[i + 180] == glass and c[i + 215] == glass and c[i + 216] == lk and c[i + 287] == lk:
					took = 288
					var plate := _mid(v, i)
					var g := _mid(v, i + 180)
					var o := Vector2(g.x - plate.x, g.z - plate.z).normalized()
					# the bracket's foot on the wall; the old lantern's middle becomes the new one's
					found.lanterns.append([Vector3(plate.x - o.x * 0.08, g.y - 0.75, plate.z - o.y * 0.08), o])
					st.lanterns += 1
		if took > 0:
			cuts.append([i, took])
			i += took
		else:
			i += 3
	if not cuts.is_empty():
		for part in 3:
			var src = res.detail[part]
			var dst = src.slice(0, cuts[0][0])
			for k in cuts.size():
				var from: int = cuts[k][0] + cuts[k][1]
				var to: int = cuts[k + 1][0] if k + 1 < cuts.size() else size
				dst.append_array(src.slice(from, to))
			res.detail[part] = dst
	return found


static func _near(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	return q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q, A, B)) < 70.0 * 70.0


## Middle of the block that starts at vertex i.
static func _mid(v: PackedVector3Array, i: int) -> Vector3:
	var m := Vector3.ZERO
	for k in 36:
		m += v[i + k]
	return m / 36.0


## A flag of tile_builder's strings: a block 0.26 x 0.3 m and 2 cm thick.
static func _thin(v: PackedVector3Array, n: PackedVector3Array, i: int) -> bool:
	var m := _mid(v, i)
	var a := 0.0
	var b := 0.0
	var up := 0.0
	for k in range(0, 36):
		a = maxf(a, absf((v[i + k] - m).dot(n[i])))
		b = maxf(b, absf((v[i + k] - m).dot(n[i + 24])))
		up = maxf(up, absf(v[i + k].y - m.y))
	return absf(a - 0.13) < 0.01 and absf(b - 0.01) < 0.005 and absf(up - 0.15) < 0.01


static func _facing_road(res: Dictionary, m: Vector3) -> Basis:
	var q := Vector2(m.x, m.z)
	var f: Vector2 = ((_road(res, q)[3] as Vector2) - q).normalized()
	return Basis(Vector3.UP, atan2(f.x, f.y))


## The two ends of a string of flags: on the first wall each way, a little askew as the real ones are, or as far out as the
## old string reached where there is no wall.
static func _string_ends(m: Vector3, across: Vector2, rings: Array, i: int) -> Array:
	var along := Vector2(-across.y, across.x)
	var c := Vector2(m.x, m.z)
	var ends := []
	for s: float in [-1.0, 1.0]:
		var d := (across * s + along * (0.16 if i % 2 == 0 else -0.16) * s).normalized()
		var reach := 13.0
		for r: PackedVector2Array in rings:
			for k in r.size() - 1:
				var hit = Geometry2D.segment_intersects_segment(c + d * 2.0, c + d * reach, r[k], r[k + 1])
				if hit != null:
					reach = c.distance_to(hit)
		var L := reach + 0.05 if reach < 13.0 else 5.75
		var e := c + d * L
		ends.append(Vector3(e.x, m.y + (0.25 if (i + int(s > 0.0)) % 2 == 0 else -0.1), e.y))
	return ends


# --------------------------------------------------------------------------------------------- the nodes

## Entries for LandmarkSets.factories(): one entry function per tile.
static func factories(key: String) -> Array:
	match key:
		"-2_-1":
			return [_west_and_middle]
		"-2_0":
			return [_east]
	return []


## Bridge junction, and the High Street as far as the Corn Exchange.
static func _west_and_middle() -> Node3D:
	return _build("-2_-1")


## From the Corn Exchange to the end of the High Street.
static func _east() -> Node3D:
	return _build("-2_0")


static func _build(key: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Rochester street parts"
	_lock.lock()
	var plan: Dictionary = _plan.get(key, {})
	_lock.unlock()
	if plan.is_empty():
		push_warning("LmRochD.apply() was not called for tile %s: no street parts there" % key)
		return root
	var put: Dictionary = plan.put
	var body: StaticBody3D = null
	for model: String in put:
		var mesh := _model(model)
		if mesh == null:
			continue
		var nm := model.get_slice(":", 0)
		var blocks := {}
		for xf: Transform3D in put[model]:
			var bk := Vector2i(floori(xf.origin.x / 250.0), floori(xf.origin.z / 250.0))
			if not blocks.has(bk):
				blocks[bk] = []
			blocks[bk].append(xf)
			for s: Array in SOLID.get(nm, []):
				if body == null:
					body = StaticBody3D.new()
					body.collision_layer = Layers.WORLD
				var cs := CollisionShape3D.new()
				var bx := BoxShape3D.new()
				bx.size = (s[1] as Vector3) * Vector3(xf.basis.x.length(), 1, 1)
				cs.shape = bx
				cs.transform = Transform3D(xf.basis.orthonormalized(), xf * (s[0] as Vector3))
				body.add_child(cs)
		for bk: Vector2i in blocks:
			var list: Array = blocks[bk]
			var mid := Vector3.ZERO
			for xf: Transform3D in list:
				mid += xf.origin
			mid /= list.size()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = list.size()
			for i in list.size():
				var xf: Transform3D = list[i]
				xf.origin -= mid
				mm.set_instance_transform(i, xf)
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = mid
			# a range is measured to the middle of the group: allow for how far its members spread
			mi.visibility_range_end = float(RANGE.get(nm, 180.0)) + mm.get_aabb().size.length() * 0.5
			mi.visibility_range_end_margin = 20.0
			if nm not in SHADOW:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
	if body != null:
		root.add_child(body)
	if not (plan.paving as PackedVector3Array).is_empty():
		var up := PackedVector3Array()
		up.resize((plan.paving as PackedVector3Array).size())
		up.fill(Vector3.UP)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = plan.paving
		arr[Mesh.ARRAY_NORMAL] = up
		var laid := MeshInstance3D.new()
		laid.mesh = ArrayMesh.new()
		(laid.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		laid.name = "Paving"
		laid.material_override = _flagstones()
		laid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		laid.visibility_range_end = 500.0
		root.add_child(laid)
	for part in _bunting(plan.flags):
		root.add_child(part)
	return root


## The mesh of a model with the game's own materials ("name" or "name:#colour of its chairs"), made once.
static func _model(model: String) -> Mesh:
	if _mesh.has(model):
		return _mesh[model]
	var path := "res://assets/models/%s.glb" % model.get_slice(":", 0)
	if not ResourceLoader.exists(path):
		push_warning("missing model " + path)
		_mesh[model] = null
		return null
	var known := ResourceLoader.has_cached(path)
	var inst := (load(path) as PackedScene).instantiate()
	var mesh := (inst.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate() as ArrayMesh
	inst.free()
	var cost := 0.0
	for s in mesh.get_surface_count():
		var src := mesh.surface_get_material(s)
		mesh.surface_set_material(s, _material(src.resource_name if src else "", model.get_slice(":", 1) if ":" in model else "#2b2d30"))
		if not known:
			cost += Landmarks.PACE_SURFACE_US + Landmarks.PACE_VERTEX_US * mesh.surface_get_array_len(s)
	Landmarks.pace(cost)
	_mesh[model] = mesh
	return mesh


static func _material(key: String, tint: String) -> Material:
	match key:
		"roch":                          # paint and lamps of the rs_* models (scripts/roch_look.gd)
			LmRochA._materials()
			return LmRochA._plain
		"glass":
			# see-through panes of the telephone box and the bus shelter
			if _pane_mat == null:
				_pane_mat = StandardMaterial3D.new()
				_pane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				_pane_mat.albedo_color = Color(0.45, 0.52, 0.55, 0.38)
				_pane_mat.roughness = 0.1
			return _pane_mat
		"tint_chair":
			return LmChatham._m(tint)
		"glow_advert":
			return LmChatham._m("#dfe6ea")
	return LmChatham._m(String(LmChatham.BLENDER_MATS.get(key, key)))


## Worn stone slabs, 0.9 x 0.6 m in broken courses, laid square to the street. Drawn from the position, so there is no
## texture to shimmer; the joints fade out where they are finer than a pixel.
static func _flagstones() -> ShaderMaterial:
	if _slab_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
varying vec3 wp;
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 d = normalize(vec2(338.0, 596.0));
	vec2 p = vec2(dot(wp.xz - vec2(-1850.0, 0.0), d), dot(wp.xz - vec2(-1850.0, 0.0), vec2(-d.y, d.x))) / vec2(0.9, 0.6);
	p.x += h2(vec2(floor(p.y), 3.0));
	vec2 id = floor(p);
	vec2 e = min(fract(p), 1.0 - fract(p)) * vec2(0.9, 0.6);
	float px = max(length(fwidth(wp.xz)), 0.0005);
	float joint = (1.0 - smoothstep(0.008, 0.012 + px, min(e.x, e.y))) * clamp(0.03 / px, 0.0, 1.0);
	float tone = 0.84 + 0.3 * h2(id);
	vec3 c = mix(vec3(0.225, 0.205, 0.175), vec3(0.20, 0.20, 0.195), h2(id + 7.0)) * tone;
	ALBEDO = mix(c, vec3(0.075, 0.07, 0.06), joint * 0.8);
	ROUGHNESS = 0.92;
}
"""
		_slab_mat = ShaderMaterial.new()
		_slab_mat.shader = sh
	return _slab_mat

## All the strings of a tile, one mesh per 250 m of street: a sagging cord and small triangular pennants.
static func _bunting(flags: Array) -> Array:
	var out := []
	var blocks := {}
	for i in flags.size():
		var k := floori((flags[i][0] as Vector3).z / 250.0)
		if not blocks.has(k):
			blocks[k] = []
		blocks[k].append(i)
	for bk in blocks:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var mid := Vector3.ZERO
		for i: int in blocks[bk]:
			mid += (flags[i][0] as Vector3 + flags[i][1] as Vector3) * 0.5 / (blocks[bk] as Array).size()
		for i: int in blocks[bk]:
			_string(flags[i][0] - mid, flags[i][1] - mid, i, v, n, c)
		if _flag_mat == null:
			_flag_mat = StandardMaterial3D.new()
			_flag_mat.vertex_color_use_as_albedo = true
			_flag_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_flag_mat.roughness = 0.9
			# thin cloth: lit through from behind
			_flag_mat.backlight_enabled = true
			_flag_mat.backlight = Color(0.35, 0.35, 0.35)
		var mi := MeshInstance3D.new()
		mi.name = "Bunting"
		mi.mesh = TileBuilder.array_mesh(v, n, c, PackedVector2Array(), _flag_mat)
		mi.position = mid
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 380.0
		mi.visibility_range_end_margin = 30.0
		out.append(mi)
	return out


static func _string(a: Vector3, b: Vector3, seed_i: int, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray) -> void:
	var L := a.distance_to(b)
	var u := (b - a) / L
	var side := Vector3(-u.z, 0, u.x).normalized()
	var sag := L * 0.075
	var at := func(t: float) -> Vector3: return a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
	var cord := TileBuilder.lin("#4a4842")
	var steps := 10
	for i in steps:
		var p: Vector3 = at.call(float(i) / steps)
		var q: Vector3 = at.call(float(i + 1) / steps)
		for w: Vector3 in [Vector3.UP * 0.009, side * 0.009]:
			v.append_array([p - w, q - w, q + w, p - w, q + w, p + w])
			for k in 6:
				n.append(side)
				c.append(cord)
	var count := int(L / 0.42)
	for i in count:
		var t := (i + 0.5) / count
		var p: Vector3 = at.call(t)
		# each pennant hangs a little differently, as in a light wind
		var r := fposmod(sin((i + seed_i * 17) * 12.9898) * 43758.5453, 1.0)
		var hang := (Vector3.DOWN + side * (r - 0.35) * 0.55).normalized()
		var nn := u.cross(hang).normalized()
		var col := TileBuilder.lin(FLAGS[(i + seed_i * 3) % FLAGS.size()])
		v.append_array([p - u * 0.125, p + u * 0.125, p + hang * 0.34])
		for k in 3:
			n.append(nn)
			c.append(col)


## Along Star Hill and St Margaret's Banks the map has no land use, so the hand's breadth of ground that shows between the
## carriageway and the paving was drawn as grass: the land map is given the paving's grey there.
const KERB_LINE := [Vector2(-1552, 474), Vector2(-1530, 476), Vector2(-1520.2, 478.7), Vector2(-1501.2, 489.6), Vector2(-1484.7, 498.8),
	Vector2(-1471.7, 507.0), Vector2(-1457.7, 517.8), Vector2(-1441.6, 529.1), Vector2(-1419.8, 545.2), Vector2(-1377, 578),
	Vector2(-1328, 618), Vector2(-1300, 640)]
const KERB_M := 7.5
## The same at corners whose paving is not mapped [middle, radius]: Nags Head Lane, the foot of the Banks' wall by it, the open
## corner by the arcade near the Eagle Tavern.
const GREY_SPOTS := [[Vector2(-1307, 649), 9.0], [Vector2(-1317, 636), 6.0], [Vector2(-1736, 206), 11.0]]
## Bank faces (TileBuilder's verges) that lie on the tarmac of the Star Hill junction in green scraps: [centre, radius].
const SCRAPS := [[Vector2(-1552.5, 503.0), 22.0]]
const DISC := Vector2(-1543.1, 487.3)            # where a round end of brick paving lies on that tarmac, on its own

static func _grey_kerbs(res: Dictionary, key: String) -> void:
	var img: Image = (res.get("ground", {}) as Dictionary).get("land")
	if img == null:
		return
	var ij := key.split("_")
	var o := Vector2(int(ij[0]), int(ij[1])) * Terrain.TILE
	var cell := Terrain.TILE / img.get_width()
	for i in KERB_LINE.size() - 1:
		var a: Vector2 = KERB_LINE[i]
		var b: Vector2 = KERB_LINE[i + 1]
		var lo := (a.min(b) - Vector2(KERB_M, KERB_M) - o) / cell
		var hi := (a.max(b) + Vector2(KERB_M, KERB_M) - o) / cell
		for y in range(maxi(int(lo.y), 0), mini(int(hi.y) + 1, img.get_height())):
			for x in range(maxi(int(lo.x), 0), mini(int(hi.x) + 1, img.get_width())):
				var q := o + Vector2(x + 0.5, y + 0.5) * cell
				if Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) < KERB_M:
					img.set_pixel(x, y, Color("#97938a"))
	for s: Array in GREY_SPOTS:
		var at: Vector2 = s[0]
		var c0 := Vector2i((at - o) / cell)
		var rc := int(s[1] / cell) + 1
		for y in range(c0.y - rc, c0.y + rc + 1):
			for x in range(c0.x - rc, c0.x + rc + 1):
				if Rect2i(Vector2i.ZERO, img.get_size()).has_point(Vector2i(x, y)) and (o + Vector2(x + 0.5, y + 0.5) * cell).distance_to(at) < s[1]:
					img.set_pixel(x, y, Color("#97938a"))
	img.generate_mipmaps()


static func _no_scraps(res: Dictionary) -> int:
	var gone := 0
	for name: String in ["earth", "conc", "back"]:
		if not res.get(name) is Array or (res[name] as Array).is_empty() or not res[name][0] is PackedVector3Array:
			continue
		var set: Array = res[name]
		var v: PackedVector3Array = set[0]
		var keep := PackedInt32Array()
		for i in range(0, v.size() - 2, 3):
			var mid := (v[i] + v[i + 1] + v[i + 2]) / 3.0
			var q := Vector2(mid.x, mid.z)
			var out := false
			for s: Array in SCRAPS:
				if q.distance_to(s[0]) < s[1]:
					var r := _road(res, q)
					out = out or r[0] < 0.3 and absf(mid.y - r[1]) < 1.0
			if out:
				gone += 1
			else:
				keep.append_array([i, i + 1, i + 2])
		if keep.size() == v.size() - v.size() % 3:
			continue
		for a in set.size():
			if typeof(set[a]) < TYPE_PACKED_BYTE_ARRAY or set[a].size() != v.size():
				continue
			var n = set[a].duplicate()
			n.resize(keep.size())
			for i in keep.size():
				n[i] = set[a][keep[i]]
			set[a] = n
	return gone


static func _grey_disc(res: Dictionary) -> void:
	var v: PackedVector3Array = res.layers[TileBuilder.L_MINOR][0]
	var c: PackedColorArray = res.layers[TileBuilder.L_MINOR][1]
	for i in c.size():
		if c[i].a < 0.9 and Vector2(v[i].x, v[i].z).distance_to(DISC) < 6.0:
			c[i] = Color(0.0395, 0.0437, 0.0482, 1.0)
	res.layers[TileBuilder.L_MINOR][1] = c
