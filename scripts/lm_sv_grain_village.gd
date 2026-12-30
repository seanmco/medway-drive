class_name LmSvGrainVillage
## The village of Grain: High Street and Chapel Road, both sides, with the pub, the flint terrace, the food shop, the
## village store, the fire station and the school, on their mapped footprints; and the High Street's fences, poles and the
## white pyramids round the green. St James's church stays in LmRainham.
##
## Models: tools/blender/lm_sv_grain_village.py. House types are shared: a house here is a type, a place, a small scale to
## fit its footprint, a wall and a roof. What was seen in the street and what is only a plain guess is in the survey notes
## (docs of the package); shop names are invented or trade words.
##
## Joining: add LmSvGrainVillage.SKIP to LandmarkSets.skipped and LmSvGrainVillage.factories(key) to LandmarkSets.factories.
## The factories run on a worker thread: no scene-tree access in here.
## DATA and SKIP are written by a script from the map tiles; do not edit them by hand.

## First point of each mapped footprint that a model here replaces.
const SKIP: Array[Vector2] = [
	Vector2(12608.5, -7293.7),   # 12_-8 #2 Chapel Road: semi_c
	Vector2(12821.0, -7467.8),   # 12_-8 #7 High Street: panel10c
	Vector2(12840.4, -7485.0),   # 12_-8 #25 High Street: house_25+wing+wingd
	Vector2(12849.6, -7486.7),   # 12_-8 #26 High Street: house_26
	Vector2(13006.2, -7535.6),   # 12_-8 #27 High Street: school
	Vector2(12994.5, -7552.6),   # 12_-8 #28 High Street: det_h+wing0+wing
	Vector2(12638.9, -7358.0),   # 12_-8 #29 High Street: food shop
	Vector2(12615.7, -7331.5),   # 12_-8 #31 High Street: panel13
	Vector2(12671.2, -7365.0),   # 12_-8 #35 High Street: garage x4
	Vector2(12676.4, -7358.6),   # 12_-8 #36 High Street: panel13
	Vector2(12686.2, -7359.0),   # 12_-8 #37 High Street: porch_pair
	Vector2(12705.2, -7380.7),   # 12_-8 #38 High Street: porch_pair
	Vector2(12712.7, -7374.7),   # 12_-8 #43 High Street: flint terrace
	Vector2(12766.4, -7412.9),   # 12_-8 #45 High Street: pub_store
	Vector2(12741.4, -7407.3),   # 12_-8 #57 High Street: The Hogarth Inn
	Vector2(12771.2, -7437.8),   # 12_-8 #60 High Street: garage x2
	Vector2(12774.7, -7422.5),   # 12_-8 #61 High Street: panel10b
	Vector2(12785.5, -7427.9),   # 12_-8 #62 High Street: garage x2
	Vector2(12901.8, -7150.4),   # 12_-8 #88 Chapel Road: garage x2
	Vector2(12898.1, -7145.5),   # 12_-8 #94 Chapel Road: bung_g
	Vector2(12952.4, -7088.8),   # 12_-8 #108 Chapel Road: shed
	Vector2(12923.1, -7122.7),   # 12_-8 #115 Chapel Road: cottage_pair
	Vector2(12905.7, -7140.9),   # 12_-8 #118 Chapel Road: bung_h+wing
	Vector2(12937.2, -7110.7),   # 12_-8 #125 Chapel Road: terrace_four
	Vector2(12956.4, -7101.2),   # 12_-8 #129 Chapel Road: shed
	Vector2(12949.9, -7102.9),   # 12_-8 #135 Chapel Road: wing_pair+wing+wing
	Vector2(12887.3, -7163.1),   # 12_-8 #137 Chapel Road: bung_w+wing
	Vector2(12905.9, -7147.6),   # 12_-8 #139 Chapel Road: shed
	Vector2(12797.0, -7399.4),   # 12_-8 #145 High Street: house_145+wing+wing
	Vector2(12704.7, -7281.3),   # 12_-8 #147 Chapel Road: semi_c
	Vector2(12772.2, -7372.7),   # 12_-8 #148 High Street: house_148+wing
	Vector2(12791.0, -7381.2),   # 12_-8 #149 High Street: shed
	Vector2(12657.5, -7317.2),   # 12_-8 #151 High Street: shed
	Vector2(12817.4, -7414.8),   # 12_-8 #154 High Street: house_154+wing+wing+wing0
	Vector2(12674.1, -7297.5),   # 12_-8 #156 Chapel Road: shed
	Vector2(12680.7, -7309.2),   # 12_-8 #157 High Street: shed
	Vector2(12770.1, -7371.3),   # 12_-8 #162 High Street: pair_af+porch
	Vector2(12755.4, -7271.4),   # 12_-8 #164 Chapel Road: chapel
	Vector2(12693.7, -7293.4),   # 12_-8 #165 Chapel Road: shed
	Vector2(12821.0, -7387.0),   # 12_-8 #167 High Street: garage x2
	Vector2(12625.2, -7288.3),   # 12_-8 #168 Chapel Road: semi_c+wingd
	Vector2(12684.4, -7277.9),   # 12_-8 #169 Chapel Road: semi_cb+wing
	Vector2(12667.7, -7292.1),   # 12_-8 #171 Chapel Road: semi_c
	Vector2(12648.7, -7295.9),   # 12_-8 #173 Chapel Road: semi_c
	Vector2(12778.3, -7285.3),   # 12_-8 #188 Chapel Road: garage x4
	Vector2(12786.4, -7269.9),   # 12_-8 #197 Chapel Road: shed
	Vector2(12827.4, -7213.1),   # 12_-8 #199 Chapel Road: mansard x2+wing+wing+wing
	Vector2(12828.5, -7214.3),   # 12_-8 #201 Chapel Road: mansard+mansard turned+wing+wing
	Vector2(12800.0, -7235.0),   # 12_-8 #202 Chapel Road: mansard
	Vector2(12780.4, -7247.3),   # 12_-8 #203 Chapel Road: mansard+wing
	Vector2(12600.8, -7250.0),   # 12_-8 #207 Chapel Road: shed
	Vector2(12694.9, -7251.2),   # 12_-8 #209 Chapel Road: shed
	Vector2(12697.3, -7244.8),   # 12_-8 #212 Chapel Road: mansard+wing+wing0
	Vector2(12636.6, -7244.7),   # 12_-8 #214 Chapel Road: shed
	Vector2(12644.0, -7261.6),   # 12_-8 #215 Chapel Road: mansard+wing0
	Vector2(12618.4, -7265.5),   # 12_-8 #216 Chapel Road: pair10+wing
	Vector2(12690.9, -7244.8),   # 12_-8 #217 Chapel Road: shed
	Vector2(12623.5, -7263.7),   # 12_-8 #220 Chapel Road: pair_a+wing0
	Vector2(12660.2, -7253.3),   # 12_-8 #221 Chapel Road: mansard x2+wing0
	Vector2(12607.8, -7256.9),   # 12_-8 #222 Chapel Road: garage x3
	Vector2(12717.7, -7235.7),   # 12_-8 #224 Chapel Road: shed
	Vector2(12582.0, -7273.5),   # 12_-8 #225 Chapel Road: fire station
	Vector2(12671.3, -7222.8),   # 12_-8 #230 Chapel Road: shed
	Vector2(12665.3, -7225.1),   # 12_-8 #232 Chapel Road: shed
	Vector2(12860.6, -7534.3),   # 12_-8 #254 High Street: bung_g2+wing
	Vector2(12878.5, -7527.8),   # 12_-8 #274 High Street: house_274+pair10+wing0
	Vector2(12863.3, -7506.6),   # 12_-8 #275 High Street: panel10s+wing+wing0
	Vector2(12853.6, -7531.5),   # 12_-8 #276 High Street: semi_c
	Vector2(12904.9, -7519.9),   # 12_-8 #277 High Street: garage x3
	Vector2(12862.5, -7550.0),   # 12_-8 #280 High Street: shed
	Vector2(12579.5, -7322.1),   # 12_-8 #286 High Street: panel10+wing+wingd
	Vector2(12808.7, -7186.8),   # 12_-8 #350 Chapel Road: village store
	Vector2(12799.7, -7193.4),   # 12_-8 #353 Chapel Road: bung_g2
	Vector2(12778.5, -7199.0),   # 12_-8 #357 Chapel Road: mansard+wing
	Vector2(12917.3, -7065.4),   # 12_-8 #380 Chapel Road: semi_c
	Vector2(12975.2, -7042.3),   # 12_-8 #391 Chapel Road: garage x6
	Vector2(12833.9, -7498.2),   # 12_-8 #432 High Street: shed
	Vector2(12982.8, -7542.6),   # 12_-8 #435 High Street: garage x2
	Vector2(12797.6, -7376.6),   # 12_-8 #445 High Street: garage x3
	Vector2(12647.6, -7315.9),   # 12_-8 #453 High Street: shed
	Vector2(12629.8, -7340.2),   # 12_-8 #454 High Street: bung_h
	Vector2(13074.4, -7702.7),   # 13_-8 #0 High Street: pair10
	Vector2(13067.6, -7695.2),   # 13_-8 #1 High Street: pair10+wing
	Vector2(13044.8, -7728.5),   # 13_-8 #2 High Street: beach_house
	Vector2(13039.3, -7701.7),   # 13_-8 #3 High Street: bung_w+wing
	Vector2(13041.8, -7659.5),   # 13_-8 #5 High Street: blue_house+wing
	Vector2(13049.6, -7680.0),   # 13_-8 #6 High Street: tile_hung+wing
	Vector2(13008.6, -7540.6),   # 13_-8 #7 High Street: bung_g
	Vector2(13072.8, -7026.2),   # 13_-8 #11 Chapel Road: pair10+wing0
	Vector2(13063.9, -7037.4),   # 13_-8 #13 Chapel Road: gable_end
	Vector2(13039.5, -7033.0),   # 13_-8 #15 Chapel Road: gable_front
	Vector2(13030.9, -7057.8),   # 13_-8 #16 Chapel Road: timber_gable+wing
	Vector2(12994.2, -7088.8),   # 13_-8 #20 Chapel Road: panel13 x2+wing0
	Vector2(13021.2, -7103.3),   # 13_-8 #22 Chapel Road: garage x4
	Vector2(13073.8, -7118.9),   # 13_-8 #53 Chapel Road: bung_g2
	Vector2(13025.6, -7648.5),   # 13_-8 #70 High Street: garage x3
	Vector2(13054.9, -7722.0),   # 13_-8 #71 High Street: garage x4
	Vector2(13027.4, -7069.2),   # 13_-8 #73 Chapel Road: garage x2
	Vector2(12986.9, -6938.4),   # 12_-7 #4 Chapel Road: shed
	Vector2(12973.1, -6922.7),   # 12_-7 #5 Chapel Road: pair10+wing0
	Vector2(12968.2, -6914.0),   # 12_-7 #6 Chapel Road: bung_g
	Vector2(12981.3, -6931.9),   # 12_-7 #7 Chapel Road: two_gables+wing0
	Vector2(12992.2, -6982.6),   # 12_-7 #10 Chapel Road: semi_c
	Vector2(12959.0, -6944.9),   # 12_-7 #13 Chapel Road: pair10
	Vector2(12970.9, -6877.2),   # 12_-7 #76 Chapel Road: garage x3
	Vector2(13047.0, -6974.8),   # 13_-7 #5 Chapel Road: pair10f+wing+wing+wingd
	Vector2(13043.0, -6976.1),   # 13_-7 #8 Chapel Road: gable_front+wing+wing0+wing
	Vector2(13066.9, -7006.4),   # 13_-7 #9 Chapel Road: pair10+gable_front+wing+wing
	Vector2(13006.3, -6947.1),   # 13_-7 #11 Chapel Road: gable_centre
	Vector2(13029.7, -6968.7),   # 13_-7 #12 Chapel Road: bung_end x2
	Vector2(12999.8, -6928.1),   # 13_-7 #13 Chapel Road: garage x3
	Vector2(12999.0, -6936.2),   # 13_-7 #14 Chapel Road: shed
	Vector2(13022.2, -6988.2),   # 13_-7 #15 Chapel Road: clay_cottage
	Vector2(13015.5, -6954.7),   # 13_-7 #16 Chapel Road: panel10
	Vector2(13033.0, -6985.1),   # 13_-7 #40 Chapel Road: clay_cottage
	Vector2(13038.5, -6993.0),   # 13_-7 #41 Chapel Road: clay_cottage
	Vector2(13013.1, -6925.3),   # 13_-7 #51 Chapel Road: garage x2
]

const PRE := "lm_sv_grain_village_"
const CELL := 80.0          # houses are grouped in squares of this size; a whole square changes to its far models at once
const SHADE_M := 210.0      # their shadows are thrown out to here
const SWAP := 170.0         # from the middle of the square
const FAR := 1800.0
const THIN := 0.055         # trim faces narrower than this (the sides of bars and frames) go as soon as they are less than half a pixel wide
const THIN_SHADE := 0.085   # the same for what throws the shadows
const SPLIT := 6000          # corners of a shadow mesh above which it is laid in quarters
const POLES := 480.0        # 420 m and the reach of a square
const PROPS := 280.0        # fences, hedges, poles and paving stand alone from SWAP to here

const WALLS := ["ch_render", "ch_pebble", "cream", "yellow", "buff", "redbrown", "red", "ch_brick_red", "ch_brick_old", "flint", "blue", "greygreen"]
const ROOFS := ["tile_brown", "tile_grey", "tile_red", "ch_tile", "ch_slate"]

## Materials of this village (key without its prefix): photo texture, repeats per metre, average colour wanted.
const MATS := {
	"cream": ["Plaster001", 0.5, "#d9d0b4"],
	"blue": ["Plaster001", 0.5, "#2f6fb8"],
	"greygreen": ["Plaster001", 0.5, "#8f9b8c"],
	"yellow": ["stock_brick_gemini", 0.78, "#94805c"],
	"buff": ["stock_brick_gemini", 0.78, "#a08c6a"],
	"redbrown": ["Bricks097", 0.6, "#75503f"],
	"red": ["Bricks051", 0.6, "#96543f"],
	"flint": ["flint_gemini", 0.8, "#b0aea7"],
	"tile_brown": ["clay_roof_tiles_02", 0.5, "#5a4539"],
	"tile_grey": ["clay_roof_tiles_02", 0.5, "#5e5852"],
	"tile_red": ["clay_roof_tiles_02", 0.5, "#74483a"],
	"path": ["Concrete048", 0.5, "#a09c94"],
	"drive": ["Concrete048", 0.3, "#615d59"],
	"block": ["PavingStones099", 0.9, "#7d6a62"],
}
## Average colour of each photo, taken in linear light.
const MEAN := {
	"Bricks097": "#8a725b",
	"Bricks051": "#a87364",
	"stock_brick_gemini": "#b09c77",
	"Plaster001": "#d7d3d0",
	"flint_gemini": "#827e7a",
	"clay_roof_tiles_02": "#97532e",
	"roof_slates_02": "#948979",
	"PavingStones099": "#8a8a84",
	"Concrete048": "#a29887",
}

## Lettering on the single models: text, place on the model, turn, height of the capitals, colour, widest.
const SIGNS := {
	"pub": [["THE HOGARTH INN", Vector3(-1.6, 2.89, 9.375), 0.0, 0.2, "#e9dfc4", 7.0], ["HOGARTH INN", Vector3(-9.475, 3.75, 3.4), -PI / 2.0, 0.2, "#e9dfc4", 1.9]],
	"food_shop": [["FOOD STORE", Vector3(3.2, 3.11, 11.675), 0.0, 0.42, "#f4f4ee", 9.0]],
	"store": [["FISH AND CHIPS", Vector3(8.14, 2.68, 7.875), 0.0, 0.26, "#efe9d8", 4.4],
		["CAFE", Vector3(2.81, 2.68, 7.875), 0.0, 0.26, "#e4dfe8", 4.4],
		["MOTOR REPAIRS", Vector3(-2.51, 2.68, 7.875), 0.0, 0.26, "#e0843a", 4.4],
		["VILLAGE STORE", Vector3(-7.84, 2.68, 7.875), 0.0, 0.26, "#f4f4ee", 4.4]],
	"fire_station": [["FIRE STATION", Vector3(4.05, 3.93, 7.175), 0.0, 0.24, "#f1eee6", 4.4]],
	"post_sign": [["HOGARTH INN", Vector3(0.0, 1.6, 0.045), 0.0, 0.15, "#e9dfc4", 1.25], ["HOGARTH INN", Vector3(0.0, 1.6, -0.045), PI, 0.15, "#e9dfc4", 1.25]],
}
const CASTERS := ["board_fence", "hedge", "screen", "pole"]      # the small things that throw a shadow and are still drawn beyond SWAP

const UP6 := Vector3(0.0, 6.0, 0.0)      # the middle of a square, above the ground at its centre
const DEEP := Vector3(0.0, 0.3, 0.0)

static var _meshes := {}
static var _far: ShaderMaterial          # the same for the far houses
static var _all: ShaderMaterial          # every opaque surface of the village: see ALL
static var _kinds := {}                  # material key -> its number in the shader

static var _wire: StandardMaterial3D


static func factories(key: String) -> Array:
	if not DATA.has(key):
		return []
	var cells := {}
	var d: Dictionary = DATA[key]
	for part: String in d:
		for e: Array in d[part]:
			var i := 1 if e[0] is String else 0
			var c := Vector2i(floori(float(e[i]) / CELL), floori(float(e[i + 1]) / CELL))
			if not cells.has(c):
				cells[c] = {}
			if not cells[c].has(part):
				cells[c][part] = []
			cells[c][part].append(e)
	var out := [_afar.bind(cells)]
	for c: Vector2i in cells:
		out.append(_cell.bind(c, cells[c]))
	return out


static func _mid(c: Vector2i) -> Vector3:
	var m := Vector2(c.x + 0.5, c.y + 0.5) * CELL
	return Vector3(m.x, Terrain.height(m.x, m.y), m.y)


## What is seen of the tile's squares from far off, and their shadows once they are plain ones. Squares are joined by twos and fours: a
## joined mesh (the same triangles) takes over as soon as none of its squares can be near enough for the detailed models.
static func _afar(cells: Dictionary) -> Node3D:
	_materials()
	var root := Node3D.new()
	root.name = "Grain village afar"
	var lots := {}                                        # square -> [middle, lot, places of the squares in it, node]
	for c: Vector2i in cells:
		var d: Dictionary = cells[c]
		var mid := _mid(c)
		var far := _lot()
		for e: Array in d.get("models", []):
			_house(e, mid, far, true)
		var tag := " %d %d" % [c.x, c.y]
		if not far[4].is_empty():
			var f := _show(root, "houses far" + tag, far, mid, SWAP, FAR)
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f.mesh.surface_set_material(0, _far)
			lots[c] = [mid, far, [mid], f]
	for step in 2:
		var up := {}
		for c: Vector2i in lots:
			var g := Vector2i(floori(c.x / 2.0), floori(c.y / 2.0))
			if not up.has(g):
				up[g] = []
			up[g].append(lots[c])
		lots = {}
		for g: Vector2i in up:
			if up[g].size() == 1:
				lots[g] = up[g][0]
				continue
			var mid: Vector3 = up[g][0][0]
			var lot := _lot()
			var all := []
			for l: Array in up[g]:
				_add(lot, l[1], (l[0] as Vector3) - mid)
				all.append_array(l[2])
			var f := _show(root, "houses far joined %d %d %d" % [step, g.x, g.y], lot, mid, 0.0, 0.0)
			f.custom_aabb = AABB()                              # its own box
			var centre := mid + f.mesh.get_aabb().get_center()
			var reach := 0.0
			for m: Vector3 in all:
				reach = maxf(reach, centre.distance_to(m + UP6))
			f.visibility_range_begin = SWAP + reach + 1.0
			f.visibility_range_end = FAR + reach
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f.mesh.surface_set_material(0, _far)
			for l: Array in up[g]:
				(l[3] as Node3D).visibility_parent = NodePath("../" + String(f.name))
			lots[g] = [mid, lot, all, f]
	# a parent must come before its children, as it is looked up when they enter the scene
	for n in root.get_children().filter(func(x): return String(x.name).begins_with("houses far joined")):
		root.move_child(n, 0)
	return root


## One square as it is near by: one mesh for all that is seen, and one for the shadow of the houses and fences.
static func _cell(c: Vector2i, d: Dictionary) -> Node3D:
	_materials()
	var root := Node3D.new()
	root.name = "Grain village %d %d" % [c.x, c.y]
	var mid := _mid(c)
	var lot := _lot()
	var shade := []
	for i in 4:
		shade.append([PackedVector3Array(), PackedVector3Array()])
	for e: Array in d.get("models", []):
		_house(e, mid, lot, false)
		var at := _place(e)
		var cast := _caster(e[0])
		for i in 2:
			shade[_quarter(at.origin - mid)][i].append_array(Transform3D(at.basis, at.origin - mid) * (cast[i] as PackedVector3Array))
		for s: Array in SIGNS.get(e[0], []):
			_label(root, at, s)
	_props(lot, d, mid, "", true)
	for e: Array in _placed(d, mid, "", true):            # fences, hedges and poles
		for p: Array in _parts(e[0]):
			var v: PackedVector3Array = (e[1] as Transform3D) * (p[1] as PackedVector3Array)
			var into: Array = shade[_quarter((e[1] as Transform3D).origin)]
			for i: int in p[4]:
				into[0].append(v[i])
			for i: int in p[5]:
				into[1].append(v[i])
	_shades(root, "houses shadow", shade, mid, UP6, SHADE_M)
	_props(lot, d, mid, "", false)
	_solids(root, d.get("boxes", []), d.get("fences", []))
	for e: Array in d.get("points", []):
		var at := Transform3D(Basis(Vector3.UP, e[3]), Vector3(e[1], ground(e[1], e[2]), e[2]))
		for s: Array in SIGNS.get(e[0], []):
			_label(root, at, s)
	var low := _lot()
	_paving(root, d.get("paves", []), low, mid)
	_add(lot, low, Vector3.ZERO)
	_props(low, d, mid, "_far", true)
	if not low[4].is_empty():
		_show(root, "props far", low, mid, SWAP, PROPS)
	var tall := _lot()                                     # the poles go on, as they always did: 420 m from any of them
	_props(tall, {"points": d.get("points", []).filter(func(q): return q[0] == "pole")}, mid, "_far", true)
	if not tall[4].is_empty():
		_show(root, "poles far", tall, mid, PROPS, POLES)
	_lines(root, d.get("wires", []), d.get("chains", []))
	for e: Array in d.get("plates", []):
		var at := Transform3D(Basis(Vector3.UP, e[3]), Vector3(e[1], ground(e[1], e[2]), e[2]))
		_piece(lot, "plate", Transform3D(at.basis, at.origin - mid))
		_label(root, at, [e[0], Vector3(0.0, 0.57, 0.03), 0.0, 0.13, "#1b1b1b", 1.4])
	if not lot[4].is_empty():
		var n := _show(root, "houses", lot, mid, 0.0, SWAP)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


static func _place(e: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, e[4]) * Basis.from_scale(Vector3(e[5], e[6], e[7])), Vector3(e[1], _floor(e), e[2]))


## A lot: places, normals, colours, [kind of surface, number of the house], corners.
static func _lot() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedInt32Array(), PackedInt32Array()]


## One building goes into its square's lot: the near model, or the plain far one, whose walls and roof have the photo's average colour.
static func _house(e: Array, mid: Vector3, lot: Array, far: bool) -> void:
	var at := _place(e)
	var wall: String = WALLS[e[8]]
	var roof: String = ROOFS[e[9]]
	var local := Transform3D(at.basis, at.origin - mid)
	var v := sin(floorf(float(e[1]) * 2.0) * 0.129898 + floorf(float(e[2]) * 2.0) * 0.78233) * 43758.5453
	var number := v - floorf(v)                       # chooses the door's colour and the lit windows
	for p: Array in _parts(String(e[0]) + ("_far" if far else "")):
		var k: String = wall if p[0] == "wall" else roof if p[0] == "roof" else p[0]
		if far and k != "trim":
			_put(lot, "trim", p, local, local.basis.inverse().transposed(), number, _far_colour(k))
		else:
			_put(lot, k, p, local, local.basis.inverse().transposed(), number)


static func _put(lot: Array, kind: String, p: Array, at: Transform3D, turn: Basis, number: float, plain := Color.WHITE, whole := false) -> void:
	var count: int = p[1].size()
	var first: int = lot[0].size()
	lot[0].append_array(at * (p[1] as PackedVector3Array))
	lot[1].append_array(Transform3D(turn, Vector3.ZERO) * (p[2] as PackedVector3Array))
	if kind == "trim" and p[0] == "trim":
		lot[2].append_array(p[3])
	else:
		var c := PackedColorArray()
		c.resize(count)
		c.fill(plain)
		lot[2].append_array(c)
	var u := PackedVector2Array()
	u.resize(count)
	u.fill(Vector2(_kinds[kind], number))
	lot[3].append_array(u)
	_corners(lot, p[4], first)
	_corners(lot, p[5], first, 4 if whole else 5)


static func _corners(lot: Array, src: PackedInt32Array, first: int, to := 4) -> void:
	var idx := src.duplicate()
	for i in idx.size():
		idx[i] += first
	lot[to].append_array(idx)


static func _add(lot: Array, more: Array, by: Vector3) -> void:
	var first: int = lot[0].size()
	lot[0].append_array(Transform3D(Basis.IDENTITY, by) * (more[0] as PackedVector3Array))
	for k in [1, 2, 3]:
		lot[k].append_array(more[k])
	_corners(lot, more[4], first)
	_corners(lot, more[5], first, 5)


## The surfaces of a model as plain arrays, read once: key, places, normals, colours, corners.
static func _parts(nm: String) -> Array:
	if _meshes.has(nm):
		return _meshes[nm]
	var out := []
	if nm == "garden_wall_y":                               # the same wall in the yellow brick of the house behind it
		for p: Array in _parts("garden_wall"):
			var q := p.duplicate()
			if q[0] == "redbrown":
				q[0] = "yellow"
			out.append(q)
		_meshes[nm] = out
		return out
	var ps: PackedScene = load("res://assets/models/%s%s.glb" % [PRE, nm])
	if ps != null:
		var inst := ps.instantiate()
		var found := inst.find_children("*", "MeshInstance3D", true, false)
		if not found.is_empty():
			var mesh := (found[0] as MeshInstance3D).mesh
			for s in mesh.get_surface_count():
				var arr := mesh.surface_get_arrays(s)
				var m := mesh.surface_get_material(s)
				var k: String = m.resource_name.trim_prefix(PRE) if m != null else ""
				if k == "wall" and nm == "garden_wall":
					k = "redbrown"
				var c: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
				var idx := [arr[Mesh.ARRAY_INDEX], PackedInt32Array()]
				if k == "trim" and not nm.ends_with("_far"):
					idx = _split(arr[Mesh.ARRAY_VERTEX], idx[0])
				out.append([k, arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL], c, idx[0], idx[1]])
				Landmarks.pace(Landmarks.PACE_SURFACE_US + Landmarks.PACE_VERTEX_US * arr[Mesh.ARRAY_VERTEX].size())
		inst.free()
	_meshes[nm] = out
	return out


## A lot as one mesh with one surface, so that it costs one draw call. All meshes of a square have the same middle, from which the
## distances are measured: so they change together.
static func _show(root: Node3D, nm: String, lot: Array, mid: Vector3, begin: float, end: float) -> MeshInstance3D:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = lot[0]
	arr[Mesh.ARRAY_NORMAL] = lot[1]
	arr[Mesh.ARRAY_COLOR] = lot[2]
	arr[Mesh.ARRAY_TEX_UV] = lot[3]
	arr[Mesh.ARRAY_INDEX] = lot[4]
	if not lot[5].is_empty():                              # all corners; without the thin faces where these are too small to see
		arr[Mesh.ARRAY_INDEX] = lot[4] + lot[5]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {} if lot[5].is_empty() else {THIN * 2.0: lot[4]})
	mesh.surface_set_material(0, _all)
	Landmarks.pace(Landmarks.PACE_SURFACE_US + Landmarks.PACE_VERTEX_US * lot[0].size())
	var box := mesh.get_aabb()
	var half := (box.position - UP6).abs().max((box.end - UP6).abs())
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.position = mid
	mi.custom_aabb = AABB(UP6 - half, half * 2.0)
	mi.visibility_range_begin = begin
	mi.visibility_range_end = end
	root.add_child(mi)
	return mi


## What throws the shadow of a model, as bare triangles: [all that counts, the thin faces of the trim]. For a window (sunk in the wall,
## 5 cm of relief, on dark glass) there is one plain rectangle.
static func _caster(nm: String) -> Array:
	var k := "caster " + nm
	if _meshes.has(k):
		return _meshes[k]
	var out := PackedVector3Array()
	var thin := PackedVector3Array()
	for p: Array in _parts(nm):
		var v: PackedVector3Array = p[1]
		var n: PackedVector3Array = p[2]
		var c: PackedColorArray = p[3]
		var idx: PackedInt32Array = p[4] + p[5]
		var turned := []                                  # for each way the windows look: [normal, corners seen along it, basis]
		var panes := {}                                   # [way, plane in cm, number of the window] -> [box, area]
		if p[0] == "trim":
			for i in range(0, idx.size(), 3):
				var a := idx[i]
				if c[a].a >= 0.38 or absf(n[a].y) > 0.9:
					continue
				var way := -1
				for j in turned.size():
					if n[a].dot(turned[j][0]) > 0.9999:
						way = j
				if way < 0:
					way = turned.size()
					var side := Vector3.UP.cross(n[a]).normalized()
					var bas := Basis(side, n[a].cross(side), n[a]).orthonormalized()
					turned.append([n[a], Transform3D(bas.transposed(), Vector3.ZERO) * v, bas])
				var w: PackedVector3Array = turned[way][1]
				var key := [way, roundi(w[a].z * 100.0), roundi(c[a].r * 255.0)]
				var b := AABB(w[a], Vector3.ZERO).expand(w[idx[i + 1]]).expand(w[idx[i + 2]])
				var area := (w[idx[i + 1]] - w[a]).cross(w[idx[i + 2]] - w[a]).length() * 0.5
				if panes.has(key):
					b = b.merge(panes[key][0])
					area += panes[key][1]
				panes[key] = [b, area]
		var rooms := {}                                   # [way, plane] -> [[box round the frame, box of all of it, pane, its middle, half its size without the frame], ...]
		for key: Array in panes:
			var b: AABB = panes[key][0]
			if absf(b.size.x * b.size.y - panes[key][1]) > 0.02 * panes[key][1]:
				continue                                  # not one plain rectangle
			var at := [key[0], key[1]]
			if not rooms.has(at):
				rooms[at] = []
			rooms[at].append([b.grow(0.07), b, b, b.get_center(), b.size * 0.5 - Vector3(0.065, 0.065, 0.0)])
		for i in range(0, idx.size(), 3):
			var gone := false
			for at: Array in rooms:
				var w: PackedVector3Array = turned[at[0]][1]
				var d: float = at[1] * 0.01
				var t0 := w[idx[i]]
				var t1 := w[idx[i + 1]]
				var t2 := w[idx[i + 2]]
				if absf(t0.z - d) > 0.06 or absf(t1.z - d) > 0.06 or absf(t2.z - d) > 0.06:
					continue
				for r: Array in rooms[at]:
					if r[0].has_point(t0) and r[0].has_point(t1) and r[0].has_point(t2):
						r[1] = r[1].expand(t0).expand(t1).expand(t2)
						gone = true
						break
				if gone:
					break
			if not gone:
				if p[0] == "trim" and _width(v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]) < THIN_SHADE:
					thin.append_array([v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]])
				else:
					out.append_array([v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]])
		for at: Array in rooms:
			var bas: Basis = turned[at[0]][2]
			for r: Array in rooms[at]:
				var over := Vector3(0.15, 0.15, 0.0)              # reaching behind the wall, for the light that comes in aslant
				var lo: Vector3 = r[1].position - over
				var hi: Vector3 = r[1].end + over
				var z: float = r[2].position.z
				var q := [bas * Vector3(lo.x, lo.y, z), bas * Vector3(lo.x, hi.y, z), bas * Vector3(hi.x, hi.y, z), bas * Vector3(hi.x, lo.y, z)]
				out.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])      # facing out
	_meshes[k] = [out, thin]
	return _meshes[k]


## The height of a triangle over its longest side.
static func _width(a: Vector3, b: Vector3, c: Vector3) -> float:
	return (b - a).cross(c - a).length() / maxf(maxf(a.distance_to(b), b.distance_to(c)), maxf(c.distance_to(a), 0.0001))


## The corners of a model's trim without and with only the thin faces.
static func _split(v: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var keep := PackedInt32Array()
	var thin := PackedInt32Array()
	for i in range(0, idx.size(), 3):
		if _width(v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]) < THIN:
			thin.append_array([idx[i], idx[i + 1], idx[i + 2]])
		else:
			keep.append_array([idx[i], idx[i + 1], idx[i + 2]])
	return [keep, thin]


## The shadow of a whole square: places only. A large one is laid in quarters (4 lots by quarter(), as [all that counts, thin faces]), so that
## each is drawn only into the rings of the shadow it reaches, and without the thin faces as soon as it is far enough itself.
static func _shades(root: Node3D, nm: String, lots: Array, mid: Vector3, c: Vector3, end: float) -> void:
	var count := 0
	for l: Array in lots:
		count += l[0].size() + l[1].size()
	if count > SPLIT:
		for i in 4:
			_shade(root, nm + " ABCD"[i + 1], lots[i][0], lots[i][1], mid, Vector3.INF, end)
		return
	for i in range(1, 4):
		lots[0][0].append_array(lots[i][0])
		lots[0][1].append_array(lots[i][1])
	_shade(root, nm, lots[0][0], lots[0][1], mid, c, end)


static func _quarter(at: Vector3) -> int:
	return (1 if at.x > 0.0 else 0) + (2 if at.z > 0.0 else 0)


## One mesh of it. Without c its own middle counts for the distance.
static func _shade(root: Node3D, nm: String, v: PackedVector3Array, thin: PackedVector3Array, mid: Vector3, c: Vector3, end: float) -> void:
	if v.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v + thin
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array(range(v.size() + thin.size()))
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {} if thin.is_empty() else {THIN_SHADE: PackedInt32Array(range(v.size()))})
	Landmarks.pace(Landmarks.PACE_SURFACE_US + Landmarks.PACE_VERTEX_US * (v.size() + thin.size()))
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.position = mid
	if c != Vector3.INF:
		var box := mesh.get_aabb()
		var half := (box.position - c).abs().max((box.end - c).abs())
		mi.custom_aabb = AABB(c - half, half * 2.0)
	mi.visibility_range_end = end
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	root.add_child(mi)


## Height of a building's floor: the mapped ground, lifted where the drawn ground at its front stands higher.
static func _floor(e: Array) -> float:
	var n := Basis(Vector3.UP, e[4]).z * 4.5
	var y := (ground(e[1], e[2]) + ground(e[1] + n.x, e[2] + n.z)) * 0.5 + 0.03
	return maxf(y, e[3]) if absf(y - float(e[3])) < 1.0 else y      # survey height, unless the land itself has been changed


## The ground as it is drawn and stood on, with the surfaces of roads and footways.
static func ground(x: float, z: float) -> float:
	return Terrain.ground(x, z)


## The highest ground a hand and a half round a place: paving laid at it is not pierced between its corners.
static func top(x: float, z: float) -> float:
	return maxf(ground(x, z), maxf(maxf(ground(x + 0.4, z), ground(x - 0.4, z)), maxf(ground(x, z + 0.4), ground(x, z - 0.4))))


## Solid walls: one box per part of a building, up to its eaves, and the tall fences.
static func _solids(root: Node3D, boxes: Array, fences: Array) -> void:
	var all := []
	for b: Array in boxes:
		var up := _floor(["", b[0], b[1], float(b[5]) + 0.6, b[2]]) - float(b[5]) - 0.6
		all.append([b[0], b[1], b[2], b[3], b[4], b[5] + up, b[6] + up])
	for f: Array in fences:
		var g := ground(f[0], f[1])
		all.append([f[0], f[1], f[2], f[3], f[4], g - 0.4, g + float(f[5])])
	if all.is_empty():
		return
	var faces := PackedVector3Array()
	for b: Array in all:
		var u := Basis(Vector3.UP, b[2]).x * float(b[3]) * 0.5
		var v := Basis(Vector3.UP, b[2]).z * float(b[4]) * 0.5
		var m := Vector3(b[0], 0.0, b[1])
		var p := [m - u + v, m + u + v, m + u - v, m - u - v]
		var lo := Vector3.UP * float(b[5])
		var hi := Vector3.UP * float(b[6])
		for i in 4:
			var q: Vector3 = p[i]
			var r: Vector3 = p[(i + 1) % 4]
			faces.append_array([q + lo, r + lo, r + hi, q + lo, r + hi, q + hi])
		faces.append_array([p[0] + hi, p[1] + hi, p[2] + hi, p[0] + hi, p[2] + hi, p[3] + hi])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	var body := StaticBody3D.new()
	body.add_child(cs)
	root.add_child(body)


## Garden walls, hedges and fences (a 2.4 m piece stretched between two points on the ground), poles, benches and the like:
## those that cast a shadow, or the others. `ver` "_far" takes the plain versions.
static func _props(lot: Array, d: Dictionary, mid: Vector3, ver: String, casters: bool) -> void:
	for e: Array in _placed(d, mid, ver, casters):
		_piece(lot, e[0], e[1])


static func _placed(d: Dictionary, mid: Vector3, ver: String, casters: bool) -> Array:
	var out := []
	for e: Array in d.get("props", []):
		if (e[0] in CASTERS) != casters:
			continue
		var a := Vector3(e[1], ground(e[1], e[2]), e[2])
		var b := Vector3(e[3], ground(e[3], e[4]), e[4])
		var x := (b - a) / 2.4
		var flat := Vector3(x.x, 0.0, x.z).normalized()
		out.append([e[0] + (ver if e[0] != "screen" else ""), Transform3D(Basis(x, Vector3.UP, flat.cross(Vector3.UP)), (a + b) * 0.5 - mid)])
	for e: Array in d.get("points", []):
		if (e[0] in CASTERS) == casters:
			out.append([e[0] + ver, Transform3D(Basis(Vector3.UP, e[3]), Vector3(e[1], ground(e[1], e[2]), e[2]) - mid)])
	return out


static func _piece(lot: Array, nm: String, at: Transform3D) -> void:
	for p: Array in _parts(nm):
		_put(lot, p[0], p, at, at.basis, 0.0, Color.WHITE, true)


## Garden paths, drives and forecourts: strips laid over the ground from the house to the back of the pavement.
static func _paving(root: Node3D, paves: Array, lot: Array, mid: Vector3) -> void:
	var vs := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var feet := PackedVector3Array()                      # the same strips as solid ground, their edges sloped to be walked and driven over
	for e: Array in paves:
		var a := Vector2(e[0], e[1])
		var b := Vector2(e[2], e[3])
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x) * float(e[4]) * 0.5
		var n := maxi(1, ceili(a.distance_to(b) / 0.8))
		var w := maxi(1, ceili(float(e[4]) / 1.1))
		var grid := []
		for i in n + 1:
			var row := []
			for j in w + 1:
				var q := a.lerp(b, float(i) / n) + side * (float(j) / w * 2.0 - 1.0)
				row.append(Vector3(q.x, top(q.x, q.y) + 0.08, q.y))
			grid.append(row)
		var v: PackedVector3Array = vs[int(e[5])]
		for i in n:
			for j in w:
				v.append_array([grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j], grid[i + 1][j + 1], grid[i][j + 1]])
		for r: Array in [grid.map(func(x): return x[0]), grid.map(func(x): return x[w])]:      # edges down into the grass
			for i in n:
				v.append_array([r[i], r[i + 1], r[i + 1] - DEEP, r[i], r[i + 1] - DEEP, r[i] - DEEP])
		vs[int(e[5])] = v
		var rim := []                                     # the grid with a sloping rim of half a metre all round
		var ahead := Vector3(dir.x, 0.0, dir.y) * 0.5
		var out := Vector3(-dir.y, 0.0, dir.x) * 0.5
		for i in n + 3:
			var row := []
			for j in w + 3:
				var q: Vector3 = grid[clampi(i - 1, 0, n)][clampi(j - 1, 0, w)]
				if i == 0 or j == 0 or i == n + 2 or j == w + 2:
					q += ahead * (-1.0 if i == 0 else 1.0 if i == n + 2 else 0.0) + out * (-1.0 if j == 0 else 1.0 if j == w + 2 else 0.0)
					q.y = ground(q.x, q.z) - 0.02
				row.append(q)
			rim.append(row)
		for i in n + 2:
			for j in w + 2:
				feet.append_array([rim[i][j], rim[i + 1][j], rim[i + 1][j + 1], rim[i][j], rim[i + 1][j + 1], rim[i][j + 1]])
	if not feet.is_empty():
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(feet)
		var cs := CollisionShape3D.new()
		cs.shape = sh
		var body := StaticBody3D.new()
		body.name = "paving solid"
		body.add_child(cs)
		root.add_child(body)
	for k in 3:
		if not vs[k].is_empty():
			var n := PackedVector3Array()
			n.resize(vs[k].size())
			n.fill(Vector3.UP)
			_put(lot, ["path", "drive", "block"][k], ["", _skyward(vs[k]), n, null, PackedInt32Array(range(n.size())), PackedInt32Array()], Transform3D(Basis.IDENTITY, -mid), Basis.IDENTITY, 0.0)


## Overhead wires from pole to pole and the chain between the pyramids, as thin crossed ribbons.
static func _lines(root: Node3D, wires: Array, chains: Array) -> void:
	var v := PackedVector3Array()
	for e: Array in wires:
		var a := Vector3(e[0], ground(e[0], e[1]) + 7.68, e[1])
		var b := Vector3(e[2], ground(e[2], e[3]) + 7.68, e[3])
		var s := (b - a).cross(Vector3.UP).normalized()
		for o: float in [-0.48, 0.48]:
			_ribbon(v, a + s * o, b + s * o, 0.55, 0.012, 10)
	_soup(root, "wires", v, _wire, 260.0)
	v = PackedVector3Array()
	for e: Array in chains:
		_ribbon(v, Vector3(e[0], ground(e[0], e[1]) + 0.43, e[1]), Vector3(e[2], ground(e[2], e[3]) + 0.43, e[3]), 0.14, 0.018, 6)
	_soup(root, "chain", v, _mat("ch_render"), 120.0)


static func _ribbon(v: PackedVector3Array, a: Vector3, b: Vector3, sag: float, half: float, n: int) -> void:
	var side := (b - a).cross(Vector3.UP).normalized() * half
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var p := a.lerp(b, t0) - Vector3.UP * sag * 4.0 * t0 * (1.0 - t0)
		var q := a.lerp(b, t1) - Vector3.UP * sag * 4.0 * t1 * (1.0 - t1)
		for o: Vector3 in [side, Vector3.UP * half]:
			v.append_array([p - o, q - o, q + o, p - o, q + o, p + o])


## Triangles turned to face the sky, whichever way the strip runs.
static func _skyward(v: PackedVector3Array) -> PackedVector3Array:
	for i in range(0, v.size(), 3):
		if (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).y > 0.0:
			var t := v[i + 1]
			v[i + 1] = v[i + 2]
			v[i + 2] = t
	return v


static func _soup(root: Node3D, nm: String, v: PackedVector3Array, mat: Material, end: float) -> void:
	if v.is_empty():
		return
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = end
	root.add_child(mi)
	Landmarks.pace(Landmarks.PACE_SURFACE_US + Landmarks.PACE_VERTEX_US * v.size())


static func _label(root: Node3D, at: Transform3D, s: Array) -> void:
	var l := Label3D.new()
	l.text = s[0]
	l.font_size = 48
	l.outline_size = 0
	l.pixel_size = minf(float(s[3]) / 34.5, float(s[5]) / (float(String(s[0]).length()) * 32.0))
	l.modulate = Color(s[4])
	l.shaded = true
	l.double_sided = false
	l.visibility_range_end = 120.0
	l.transform = Transform3D(at.basis.orthonormalized(), at.origin) * Transform3D(Basis(Vector3.UP, s[2]), s[1])
	root.add_child(l)


static func _mat(k: String) -> Material:
	return Landmarks._mats[PRE + k] if MATS.has(k) else LmChatham._m(k)


## The wall or roof of a far model: the average colour of the near one's photo.
static func _far_colour(key: String) -> Color:
	var k := "far " + key
	var m := _mat(key) as StandardMaterial3D
	if not _meshes.has(k):
		var mean := Color.WHITE
		if m.albedo_texture != null:
			var id := m.albedo_texture.resource_path.get_base_dir().get_file()
			mean = Color(MEAN.get(id, Landmarks.TEX_MEAN.get(id, "#888888"))).srgb_to_linear()
		var t := m.albedo_color.srgb_to_linear()
		_meshes[k] = Color(minf(mean.r * t.r, 1.0), minf(mean.g * t.g, 1.0), minf(mean.b * t.b, 1.0)).linear_to_srgb()
	return _meshes[k]


static func _materials() -> void:
	if _all != null:
		return
	for k: String in MATS:
		var want := Color(MATS[k][2]).srgb_to_linear()
		var mean := Color(MEAN[MATS[k][0]]).srgb_to_linear()
		var m := Landmarks.pbr(MATS[k][0], MATS[k][1], Color(want.r / mean.r, want.g / mean.g, want.b / mean.b).linear_to_srgb()).duplicate() as StandardMaterial3D
		m.normal_scale = 0.4
		Landmarks._mats[PRE + k] = m
	_wire = StandardMaterial3D.new()
	_wire.albedo_color = Color("#1d1e20")
	_wire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wire.cull_mode = BaseMaterial3D.CULL_DISABLED
	# the one material for everything: each photo surface is a row of numbers in it, taken from the material it stands for
	var keys := WALLS + ROOFS + ["path", "drive", "block"]
	var pics := []
	var tint := PackedVector3Array()
	var plain := PackedVector3Array()
	var soft := PackedFloat32Array()
	var how := PackedVector3Array()                     # repeats per metre, depth of the relief, which photo
	var pick := ["", "", ""]
	var head := ""
	var sh := ShaderMaterial.new()
	sh.shader = Shader.new()
	for k: String in keys:
		var m := _mat(k) as StandardMaterial3D
		var at := pics.find(m.albedo_texture)
		if at < 0:
			at = pics.size()
			pics.append(m.albedo_texture)
			head += "uniform sampler2D pic%d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;\nuniform sampler2D nrm%d : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;\nuniform sampler2D rgh%d : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;\n" % [at, at, at]
			for i in 3:
				pick[i] += "	if (k == %d) return texture(%s%d, uv).%s;\n" % [at, ["pic", "nrm", "rgh"][i], at, ["rgb", "rgb", "r"][i] if m.roughness_texture != null or i < 2 else "r * 0.0 + 1.0"]
			sh.set_shader_parameter("pic%d" % at, m.albedo_texture)
			sh.set_shader_parameter("nrm%d" % at, m.normal_texture)
			sh.set_shader_parameter("rgh%d" % at, m.roughness_texture if m.roughness_texture != null else m.albedo_texture)
		var c := m.albedo_color.srgb_to_linear()
		_kinds[k] = tint.size()
		tint.append(Vector3(c.r, c.g, c.b))
		var pm := Color(Landmarks.TEX_MEAN.get(m.albedo_texture.resource_path.get_base_dir().get_file(), "#808080")).srgb_to_linear()
		plain.append(Vector3(pm.r, pm.g, pm.b))
		soft.append(1.0 if m.albedo_texture.resource_path.to_lower().contains("brick") else 0.0)
		how.append(Vector3(m.uv1_scale.x, m.normal_scale, at))
	_kinds["trim"] = tint.size()
	sh.shader.code = ALL.replace("#PHOTOS#", head + "vec3 photo(int k, vec2 uv) {\n%s	return vec3(1.0);\n}\nvec3 bump(int k, vec2 uv) {\n%s	return vec3(0.5);\n}\nfloat dull(int k, vec2 uv) {\n%s	return 1.0;\n}" % pick).replace("#N#", str(tint.size())).replace("#PAINT#", PAINT)
	sh.set_shader_parameter("tint", tint)
	sh.set_shader_parameter("how", how)
	sh.set_shader_parameter("plain", plain)
	sh.set_shader_parameter("soft", soft)
	_all = sh
	# the photo surfaces were StandardMaterial3D, which scatters light after Burley; the plain far houses were not
	_far = sh.duplicate()
	_far.shader = Shader.new()
	_far.shader.code = sh.shader.code
	sh.shader.code = sh.shader.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode diffuse_burley;")


## All opaque surfaces of the village in one shader, so that a square is one draw call. The first number of UV is the kind of surface:
## below N a photo laid on from three sides, exactly as Landmarks.pbr does it, from N on what is painted or glazed.
const ALL := "shader_type spatial;
global uniform float night;
#PHOTOS#
uniform vec3 tint[#N#];
uniform vec3 how[#N#];
uniform vec3 plain[#N#];      // the mean of the photo
uniform float soft[#N#];      // 1 for brick
varying flat int kind;
varying flat float house;
varying vec3 weight;
varying vec3 at;
float h1(float n) { return fract(sin(n) * 43758.5453); }
void vertex() {
	kind = int(UV.x + 0.5);
	house = UV.y;           // given to every building by _put()
	vec3 n = MODEL_NORMAL_MATRIX * NORMAL;
	TANGENT = vec3(0.0, 0.0, -1.0) * abs(n.x) + vec3(1.0, 0.0, 0.0) * abs(n.y) + vec3(1.0, 0.0, 0.0) * abs(n.z);
	TANGENT = inverse(MODEL_NORMAL_MATRIX) * normalize(TANGENT);
	BINORMAL = vec3(0.0, 1.0, 0.0) * abs(n.x) + vec3(0.0, 0.0, -1.0) * abs(n.y) + vec3(0.0, 1.0, 0.0) * abs(n.z);
	BINORMAL = inverse(MODEL_NORMAL_MATRIX) * normalize(BINORMAL);
	weight = pow(abs(n), vec3(14.0));
	weight /= dot(weight, vec3(1.0));
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz * (kind < #N# ? how[kind].x : 1.0) * vec3(1.0, -1.0, 1.0);
}
void fragment() {
	NORMAL_MAP_DEPTH = 0.0;
	if (kind < #N#) {
		int k = int(how[kind].z + 0.5);
		vec2 side = at.zy * vec2(-1.0, 1.0);
		// the photos have no smaller versions: courses finer than the picture's dots would show as bands, so they fade out before that
		vec3 dots = fwidth(at);
		float fine = 1.0 - smoothstep(0.02, 0.07, max(dots.x, max(dots.y, dots.z))) * soft[kind];
		ALBEDO = tint[kind] * mix(plain[kind], photo(k, at.xy) * weight.z + photo(k, at.xz) * weight.y + photo(k, side) * weight.x, fine);
		NORMAL_MAP = bump(k, at.xy) * weight.z + bump(k, at.xz) * weight.y + bump(k, side) * weight.x;
		NORMAL_MAP_DEPTH = how[kind].y * fine;
		ROUGHNESS = dull(k, at.xy) * weight.z + dull(k, at.xz) * weight.y + dull(k, side) * weight.x;
	} else {
#PAINT#
	}
}
"


## Everything painted or glazed. The corner colour's alpha says what it is: 1 paint, 0.75 lamp glass, 0.5 front door (a
## colour per house), 0.25 window glass, whose red is a number per window; a bit under half are lit after dark.
const PAINT := "
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float a = COLOR.a;
	ROUGHNESS = 0.75;
	SPECULAR = 0.3;
	if (a < 0.38) {
		float r = h1(floor(COLOR.r * 255.0 + 0.5) * 1.37 + house * 91.7);
		float tone = h1(r * 57.0 + 2.3);
		vec3 room = mix(vec3(1.0, 0.40, 0.11), vec3(1.0, 0.56, 0.24), step(0.42, tone));
		room = mix(room, vec3(0.22, 0.32, 0.72), step(0.93, tone));
		c = mix(vec3(0.012, 0.016, 0.021), vec3(0.06, 0.075, 0.09), h1(r * 13.0) * 0.6);
		ROUGHNESS = 0.08;
		SPECULAR = 0.8;
		METALLIC = 0.15;
		EMISSION = room * mix(0.25, 0.6, fract(tone * 7.0)) * step(0.56, r) * night;
	} else if (a < 0.62) {
		float d = floor(house * 7.0);
		c = d < 1.0 ? vec3(0.012, 0.028, 0.078) : d < 2.0 ? vec3(0.10, 0.010, 0.012) : d < 3.0 ? vec3(0.013, 0.042, 0.023)
			: d < 4.0 ? vec3(0.008, 0.009, 0.010) : d < 6.0 ? vec3(0.72, 0.72, 0.69) : vec3(0.10, 0.045, 0.02);
		ROUGHNESS = 0.45;
	} else if (a < 0.88) {
		c = vec3(0.7);
		EMISSION = vec3(1.0, 0.78, 0.5) * 3.0 * night;
	}
	ALBEDO = c;"

## Places, written by the package's script from the map tiles.
## models: type, x, z, ground, turn, scale x y z, wall, roof. boxes: x, z, turn, width, depth, bottom, top.
## fences: x, z, turn, length, thickness, height. props: kind, x, z, x, z. paves: x, z, x, z, width, kind, five lifts. points: kind, x, z, turn.
const DATA := {
	"12_-8": {
		"models": [
			["semi_c", 12616.01, -7296.08, 12.2, -0.196, 0.841, 1.043, 1.041, 0, 1], ["panel10c", 12827.26, -7469.17, 12.4, 0.8124, 1.02, 1.039, 0.923, 5, 0], ["house_25", 12838.87, -7478.04, 12.4, 0.7188, 1.0, 1.013, 1.0, 3, 0], ["wing", 12833.57, -7480.31, 12.4, 0.7188, 1.75, 1.0, 0.633, 3, 0],
			["wingd", 12840.09, -7471.87, 12.4, 0.7188, 1.275, 1.0, 0.8, 3, 0], ["house_26", 12849.81, -7479.88, 12.4, -0.8709, 1.0, 0.939, 1.0, 3, 0], ["school", 12972.76, -7516.04, 11.5, -2.5232, 1.0, 1.0, 1.0, 4, 1], ["det_h", 12995.62, -7547.58, 11.6, -2.2337, 0.844, 0.92, 1.351, 0, 0],
			["wing0", 12991.76, -7545.07, 11.6, -2.2337, 0.55, 1.0, 1.567, 0, 0], ["food_shop", 12649.69, -7349.94, 12.6, 0.1989, 1.0, 1.0, 1.0, 5, 0], ["panel13", 12620.27, -7336.84, 12.3, 0.245, 0.885, 0.992, 1.051, 3, 0], ["garage", 12662.0, -7360.58, 12.6, 0.2111, 0.942, 1.0, 0.96, 1, 0],
			["garage", 12664.76, -7361.17, 12.6, 0.2111, 0.942, 1.0, 0.96, 1, 0], ["garage", 12667.52, -7361.76, 12.6, 0.2111, 0.942, 1.0, 0.96, 1, 0], ["garage", 12670.29, -7362.35, 12.6, 0.2111, 0.942, 1.0, 0.96, 1, 0], ["panel13", 12671.13, -7352.23, 12.5, 0.1834, 0.969, 1.1, 1.359, 4, 1],
			["porch_pair", 12689.96, -7365.63, 12.6, 0.439, 1.0, 1.012, 0.989, 6, 2], ["porch_pair", 12701.86, -7373.87, 12.7, 0.4673, 0.976, 1.0, 1.022, 6, 2], ["flint", 12718.52, -7383.57, 12.7, 0.5269, 1.0, 1.0, 1.0, 6, 2], ["pub_store", 12759.96, -7409.41, 12.2, 0.1049, 1.0, 1.041, 1.0, 3, 0],
			["pub", 12739.32, -7394.72, 12.0, 0.6741, 1.0, 1.0, 1.0, 0, 0], ["garage", 12769.16, -7433.02, 12.4, 1.7056, 0.983, 1.0, 1.08, 1, 0], ["garage", 12768.77, -7435.94, 12.4, 1.7056, 0.983, 1.0, 1.08, 1, 0], ["panel10b", 12781.47, -7423.48, 12.2, 0.8055, 1.02, 1.039, 1.077, 6, 0],
			["garage", 12788.05, -7427.36, 12.3, 0.8276, 0.817, 1.0, 0.9, 1, 2], ["garage", 12789.71, -7429.16, 12.3, 0.8276, 0.817, 1.0, 0.9, 1, 2], ["garage", 12902.67, -7147.96, 12.2, -2.2731, 0.833, 1.0, 0.92, 1, 1], ["garage", 12901.06, -7146.05, 12.2, -2.2731, 0.833, 1.0, 0.92, 1, 1],
			["bung_g", 12891.27, -7146.44, 12.3, -0.7296, 1.036, 0.92, 0.934, 5, 0], ["shed", 12953.08, -7086.06, 11.3, -1.8063, 1.0, 1.0, 0.694, 5, 0], ["cottage_pair", 12915.23, -7123.81, 11.6, -0.721, 1.0, 0.969, 1.0, 0, 1], ["bung_h", 12906.15, -7133.91, 11.9, -2.2839, 0.807, 0.92, 0.99, 0, 1],
			["wing", 12910.25, -7137.5, 11.9, -2.2839, 0.925, 1.0, 0.933, 0, 1], ["terrace_four", 12928.59, -7112.21, 11.2, -0.7278, 1.0, 1.0, 1.0, 3, 1], ["shed", 12953.77, -7100.77, 11.4, -0.2645, 0.98, 1.0, 0.611, 5, 3], ["wing_pair", 12940.69, -7102.36, 11.3, -0.7414, 1.0, 1.0, 0.964, 3, 0],
			["wing", 12947.1, -7103.74, 11.3, -0.7414, 1.275, 1.0, 0.867, 3, 0], ["wing", 12941.14, -7108.86, 11.3, -0.7414, 1.15, 1.0, 0.7, 3, 0], ["bung_w", 12877.08, -7162.94, 12.1, -0.7278, 1.123, 0.977, 0.962, 5, 0], ["wing", 12883.77, -7164.21, 12.1, -0.7278, 1.675, 1.0, 1.033, 5, 0],
			["shed", 12907.98, -7147.38, 12.2, -0.6837, 0.7, 1.0, 0.667, 4, 1], ["house_145", 12794.13, -7391.21, 12.3, -2.365, 1.0, 1.0, 1.013, 2, 0], ["wing", 12794.98, -7383.99, 12.3, -2.365, 1.85, 1.0, 1.3, 2, 0], ["wing", 12800.52, -7398.68, 12.3, -2.365, 0.825, 1.0, 1.967, 2, 0],
			["semi_c", 12710.65, -7276.53, 12.4, -0.1988, 0.829, 0.957, 0.946, 0, 1], ["house_148", 12781.37, -7374.84, 12.5, -2.4048, 1.0, 1.0, 1.197, 5, 0], ["wing", 12789.56, -7374.44, 12.5, -2.4048, 1.225, 1.0, 0.833, 5, 0], ["shed", 12792.46, -7377.78, 12.5, 2.3358, 1.38, 1.0, 0.722, 1, 2],
			["shed", 12658.19, -7313.45, 12.3, -1.8019, 1.4, 1.0, 0.861, 4, 2], ["house_154", 12815.03, -7406.77, 12.1, -2.3095, 1.0, 0.938, 1.014, 0, 0], ["wing", 12820.1, -7403.57, 12.1, -2.3095, 1.4, 1.0, 1.5, 0, 0], ["wing", 12813.74, -7398.21, 12.1, -2.3095, 1.975, 1.0, 0.767, 0, 0],
			["wing0", 12810.08, -7399.85, 12.1, -2.3095, 0.45, 1.0, 1.767, 0, 0], ["shed", 12675.8, -7295.83, 12.4, -0.1732, 0.8, 1.0, 0.75, 5, 0], ["shed", 12682.53, -7306.85, 12.3, 2.8864, 0.96, 1.0, 1.0, 5, 0], ["pair_af", 12770.13, -7362.53, 12.6, -2.2819, 1.031, 1.064, 1.218, 3, 0],
			["chapel", 12754.5, -7262.32, 12.3, 1.0064, 1.0, 1.0, 1.0, 5, 4], ["shed", 12695.11, -7291.56, 12.5, -0.2709, 0.74, 1.0, 0.778, 4, 1], ["garage", 12822.69, -7382.55, 12.4, 2.4062, 0.95, 1.0, 0.86, 5, 4], ["garage", 12820.57, -7384.46, 12.4, 2.4062, 0.95, 1.0, 0.86, 5, 4],
			["semi_c", 12636.09, -7293.17, 12.3, -0.2147, 1.171, 0.929, 1.378, 0, 1], ["wingd", 12627.9, -7288.71, 12.3, -0.2147, 1.275, 1.0, 0.667, 0, 1], ["semi_cb", 12691.95, -7280.03, 12.4, -0.1932, 0.854, 0.92, 0.973, 0, 1], ["wing", 12700.62, -7280.32, 12.4, -0.1932, 0.725, 1.0, 2.5, 0, 1],
			["semi_c", 12673.78, -7287.28, 12.4, -0.2101, 0.848, 0.957, 0.932, 0, 1], ["semi_c", 12656.02, -7290.64, 12.3, -0.201, 1.006, 0.943, 1.0, 0, 1], ["garage", 12777.31, -7281.93, 12.5, -0.6733, 0.883, 1.0, 1.3, 4, 1], ["garage", 12779.39, -7280.27, 12.5, -0.6733, 0.883, 1.0, 1.3, 4, 1],
			["garage", 12781.46, -7278.62, 12.5, -0.6733, 0.883, 1.0, 1.3, 4, 1], ["garage", 12783.53, -7276.97, 12.5, -0.6733, 0.883, 1.0, 1.3, 4, 1], ["shed", 12785.68, -7267.19, 12.5, -2.2219, 1.04, 1.0, 0.583, 1, 0], ["mansard", 12803.01, -7225.8, 12.2, -0.6649, 0.981, 1.03, 0.961, 6, 0],
			["mansard", 12815.37, -7216.11, 12.2, -0.6649, 0.981, 1.03, 0.961, 6, 0], ["wing", 12804.27, -7231.61, 12.2, -0.6649, 2.625, 1.0, 1.133, 6, 0], ["wing", 12816.78, -7221.23, 12.2, -0.6649, 1.5, 1.0, 0.833, 6, 0], ["wing", 12824.04, -7211.61, 12.2, -0.6649, 0.875, 1.0, 1.3, 6, 0],
			["mansard", 12830.63, -7202.32, 12.2, -0.6435, 1.113, 1.076, 0.947, 6, 0], ["mansard", 12832.89, -7197.25, 12.2, 0.9273, 0.787, 1.0, 1.066, 6, 0], ["wing", 12840.41, -7203.11, 12.2, -0.6435, 0.775, 1.0, 1.933, 6, 0], ["wing", 12828.31, -7211.56, 12.2, -0.6435, 0.75, 1.0, 1.6, 6, 0],
			["mansard", 12788.25, -7236.14, 12.3, -0.6923, 0.931, 0.985, 0.974, 6, 0], ["mansard", 12772.72, -7249.19, 12.3, -0.6956, 0.881, 1.045, 0.921, 6, 0], ["wing", 12773.02, -7255.32, 12.3, -0.6956, 1.625, 1.0, 0.933, 6, 0], ["shed", 12603.7, -7248.06, 12.6, 2.9381, 1.28, 1.0, 0.75, 5, 0],
			["shed", 12695.39, -7248.38, 12.4, -1.8252, 1.04, 1.0, 0.667, 1, 0], ["mansard", 12707.08, -7244.01, 12.4, 2.822, 0.863, 1.045, 0.895, 5, 0], ["wing", 12714.4, -7237.48, 12.4, 2.822, 0.85, 1.0, 1.733, 5, 0], ["wing0", 12697.61, -7242.14, 12.4, 2.822, 0.55, 1.0, 1.633, 5, 0],
			["shed", 12637.66, -7241.22, 12.5, 1.3704, 1.3, 1.0, 0.972, 4, 1], ["mansard", 12650.61, -7256.4, 12.3, 2.9455, 0.944, 1.03, 1.0, 5, 0], ["wing0", 12658.54, -7250.64, 12.3, 2.9455, 0.525, 1.0, 1.8, 5, 0], ["pair10", 12611.67, -7262.73, 12.3, 2.9426, 1.144, 0.92, 0.731, 5, 0],
			["wing", 12603.8, -7261.91, 12.3, 2.9426, 0.7, 1.0, 2.4, 5, 0], ["shed", 12691.39, -7242.22, 12.4, -1.8462, 0.96, 1.0, 0.667, 5, 3], ["pair_a", 12629.35, -7258.73, 12.4, 2.9344, 1.055, 0.92, 0.949, 5, 0], ["wing0", 12637.04, -7256.2, 12.4, 2.9344, 0.65, 1.0, 1.867, 5, 0],
			["mansard", 12683.09, -7248.39, 12.3, 2.9286, 0.903, 1.1, 0.934, 5, 0], ["mansard", 12668.97, -7251.44, 12.3, 2.9286, 0.903, 1.1, 0.934, 5, 0], ["wing0", 12660.38, -7250.18, 12.3, 2.9286, 0.45, 1.0, 2.0, 5, 0], ["garage", 12615.05, -7253.57, 12.5, 2.9889, 1.022, 1.0, 0.88, 1, 0],
			["garage", 12612.02, -7254.04, 12.5, 2.9889, 1.022, 1.0, 0.88, 1, 0], ["garage", 12608.99, -7254.51, 12.5, 2.9889, 1.022, 1.0, 0.88, 1, 0], ["shed", 12719.1, -7233.81, 12.3, 1.5153, 0.72, 1.0, 0.833, 1, 1], ["fire_station", 12587.66, -7265.14, 12.6, 2.9524, 1.0, 1.0, 1.0, 3, 0],
			["shed", 12673.51, -7220.42, 12.5, 2.9702, 1.06, 1.0, 1.056, 5, 0], ["shed", 12667.28, -7223.15, 12.5, 2.7828, 1.0, 1.0, 0.639, 5, 0], ["bung_g2", 12850.26, -7539.13, 11.8, -0.2744, 0.933, 1.1, 0.816, 6, 4], ["wing", 12857.97, -7532.76, 11.8, -0.2744, 1.075, 1.0, 1.433, 6, 4],
			["house_274", 12885.71, -7523.19, 12.1, 1.4337, 1.014, 0.986, 1.0, 6, 2], ["pair10", 12892.68, -7514.75, 12.1, 1.4337, 0.731, 0.979, 0.962, 6, 2], ["wing0", 12888.41, -7527.71, 12.1, 1.4337, 0.625, 1.0, 1.033, 6, 2], ["panel10s", 12865.08, -7500.04, 12.3, 0.6365, 0.922, 1.085, 1.333, 4, 0],
			["wing", 12869.57, -7505.66, 12.3, 0.6365, 1.125, 1.0, 2.233, 4, 0], ["wing0", 12861.56, -7495.14, 12.3, 0.6365, 0.525, 1.0, 2.167, 4, 0], ["semi_c", 12858.0, -7524.86, 12.3, -0.2828, 0.744, 1.1, 1.392, 5, 0], ["garage", 12900.8, -7514.6, 12.0, 0.6023, 0.856, 1.0, 0.82, 8, 2],
			["garage", 12902.91, -7516.05, 12.0, 0.6023, 0.856, 1.0, 0.82, 8, 2], ["garage", 12905.03, -7517.51, 12.0, 0.6023, 0.856, 1.0, 0.82, 8, 2], ["shed", 12863.34, -7547.34, 11.2, 1.2954, 0.96, 1.0, 0.861, 5, 0], ["panel10", 12576.89, -7318.07, 12.5, 0.3625, 0.755, 0.92, 0.744, 4, 0],
			["wing", 12572.12, -7315.57, 12.5, 0.3625, 0.75, 1.0, 1.3, 4, 0], ["wingd", 12576.6, -7313.47, 12.5, 0.3625, 0.875, 1.0, 0.867, 4, 0], ["store", 12811.96, -7174.15, 12.3, 2.4228, 1.0, 1.0, 1.0, 5, 0], ["bung_g2", 12795.9, -7185.61, 12.3, -2.2969, 1.113, 0.92, 0.618, 0, 0],
			["mansard", 12783.44, -7192.82, 12.2, 2.7386, 0.869, 1.045, 0.987, 5, 0], ["wing", 12778.14, -7189.32, 12.2, 2.7386, 1.375, 1.0, 1.033, 5, 0], ["semi_c", 12924.29, -7068.57, 11.5, -2.2903, 0.848, 1.1, 0.851, 8, 0], ["garage", 12972.25, -7041.28, 11.1, 2.3729, 0.944, 1.0, 1.12, 5, 0],
			["garage", 12970.21, -7043.25, 11.1, 2.3729, 0.944, 1.0, 1.12, 5, 0], ["garage", 12968.18, -7045.22, 11.1, 2.3729, 0.944, 1.0, 1.12, 5, 0], ["garage", 12966.14, -7047.19, 11.1, 2.3729, 0.944, 1.0, 1.12, 5, 0], ["garage", 12964.1, -7049.16, 11.1, 2.3729, 0.944, 1.0, 1.12, 5, 0],
			["garage", 12962.07, -7051.13, 11.1, 2.3729, 0.944, 1.0, 1.12, 5, 0], ["shed", 12831.34, -7500.35, 12.6, 1.8113, 1.08, 1.0, 1.083, 1, 2], ["garage", 12987.18, -7544.02, 11.7, -2.2219, 0.85, 1.0, 1.04, 4, 2], ["garage", 12985.63, -7541.99, 11.7, -2.2219, 0.85, 1.0, 1.04, 4, 2],
			["garage", 12803.74, -7373.15, 12.4, 2.4079, 0.911, 1.0, 0.62, 1, 2], ["garage", 12801.71, -7374.98, 12.4, 2.4079, 0.911, 1.0, 0.62, 1, 2], ["garage", 12799.68, -7376.81, 12.4, 2.4079, 0.911, 1.0, 0.62, 1, 2], ["shed", 12649.01, -7311.75, 12.3, -1.7866, 1.5, 1.0, 1.25, 0, 1],
			["bung_h", 12635.07, -7336.11, 12.4, 0.1994, 0.989, 0.96, 1.01, 5, 0],
		],
		"boxes": [
			[12616.01, -7296.08, -0.196, 13.8, 7.7, 11.6, 17.1], [12827.26, -7469.17, 0.8124, 10.4, 7.2, 11.8, 17.28], [12838.87, -7478.04, 0.7188, 11.6, 8.5, 11.8, 17.16], [12833.57, -7480.31, 0.7188, 7.0, 1.9, 11.8, 15.0],
			[12840.09, -7471.87, 0.7188, 5.1, 2.4, 11.8, 15.0], [12849.81, -7479.88, -0.8709, 10.7, 6.5, 11.8, 15.4], [12977.53, -7504.33, -2.5232, 34.4, 13.4, 10.9, 14.8], [12948.41, -7505.76, -2.5232, 35.2, 7.5, 10.9, 14.7],
			[12938.06, -7506.5, -2.5232, 19.2, 5.7, 10.9, 14.5], [12950.61, -7518.62, -2.5232, 8.3, 10.9, 10.9, 14.6], [12964.48, -7507.93, -2.5232, 17.7, 7.6, 10.9, 14.5], [12992.24, -7517.99, -2.5232, 5.4, 6.2, 10.9, 14.4],
			[12995.62, -7547.58, -2.2337, 6.5, 7.7, 11.0, 15.92], [12991.76, -7545.07, -2.2337, 2.2, 4.7, 11.0, 14.2], [12654.1, -7344.27, 0.1989, 19.2, 10.15, 12.0, 16.5], [12650.53, -7352.22, 0.1989, 9.25, 6.85, 12.0, 15.8],
			[12642.3, -7355.59, 0.1989, 5.55, 6, 12.0, 15.5], [12620.27, -7336.84, 0.245, 11.5, 8.2, 11.7, 16.96], [12666.14, -7361.46, 0.2111, 11.3, 4.8, 12.0, 15.0], [12671.13, -7352.23, 0.1834, 12.6, 10.6, 11.9, 17.67],
			[12689.96, -7365.63, 0.439, 12.4, 8.9, 12.0, 17.36], [12701.86, -7373.87, 0.4673, 12.1, 9.2, 12.1, 17.4], [12718.35, -7383.88, 0.5269, 19.0, 8.8, 12.1, 17.8], [12714.51, -7376.15, 0.5269, 4.6, 0.7, 12.1, 17.8],
			[12726.96, -7383.39, 0.5269, 4.6, 0.7, 12.1, 17.8], [12759.96, -7409.41, 0.1049, 13.2, 5.6, 11.6, 14.91], [12741.75, -7389.68, 0.6741, 16.3, 7.7, 11.4, 17.0], [12748.77, -7395.23, 0.6741, 1.6, 5.8, 11.4, 14.2],
			[12741.3, -7383.92, 0.6741, 5.9, 0.75, 11.4, 14.5], [12747.39, -7388.79, 0.6741, 2.5, 0.75, 11.4, 14.5], [12735.12, -7384.2, 0.6741, 0.9, 3.4, 11.4, 17.0], [12741.11, -7400.5, 0.6741, 3.2, 10.0, 11.4, 14.7],
			[12739.4, -7394.14, 0.6741, 7.4, 2.2, 11.4, 14.7], [12768.97, -7434.48, 1.7056, 5.9, 5.4, 11.8, 14.8], [12781.47, -7423.48, 0.8055, 10.4, 8.4, 11.6, 17.08], [12788.88, -7428.26, 0.8276, 4.9, 4.5, 11.7, 14.7],
			[12901.86, -7147.0, -2.2731, 5.0, 4.6, 11.6, 14.6], [12891.27, -7146.44, -0.7296, 11.4, 7.1, 11.7, 14.69], [12953.08, -7086.06, -1.8063, 5.0, 2.5, 10.7, 13.7], [12915.23, -7123.81, -0.721, 13.2, 8.7, 11.0, 16.15],
			[12906.15, -7133.91, -2.2839, 7.1, 9.9, 11.3, 14.29], [12910.25, -7137.5, -2.2839, 3.7, 2.8, 11.3, 14.5], [12928.59, -7112.21, -0.7278, 14.6, 9.2, 10.6, 15.9], [12953.77, -7100.77, -0.2645, 4.9, 2.2, 10.8, 13.8],
			[12940.69, -7102.36, -0.7414, 12.7, 8.1, 10.7, 16.0], [12947.1, -7103.74, -0.7414, 5.1, 2.6, 10.7, 13.9], [12941.14, -7108.86, -0.7414, 4.6, 2.1, 10.7, 13.9], [12877.08, -7162.94, -0.7278, 14.6, 7.7, 11.5, 14.64],
			[12883.77, -7164.21, -0.7278, 6.7, 3.1, 11.5, 14.7], [12907.98, -7147.38, -0.6837, 3.5, 2.4, 11.6, 14.6], [12794.13, -7391.21, -2.365, 16.3, 7.6, 11.7, 17.0], [12794.98, -7383.99, -2.365, 7.4, 3.9, 11.7, 14.9],
			[12800.52, -7398.68, -2.365, 3.3, 5.9, 11.7, 14.9], [12710.65, -7276.53, -0.1988, 13.6, 7.0, 11.8, 16.9], [12781.37, -7374.84, -2.4048, 16.3, 9.1, 11.9, 17.2], [12789.56, -7374.44, -2.4048, 4.9, 2.5, 11.9, 15.1],
			[12792.46, -7377.78, 2.3358, 6.9, 2.6, 11.9, 14.9], [12658.19, -7313.45, -1.8019, 7.0, 3.1, 11.7, 14.7], [12815.03, -7406.77, -2.3095, 15.1, 7.3, 11.5, 16.51], [12820.1, -7403.57, -2.3095, 5.6, 4.5, 11.5, 14.7],
			[12813.74, -7398.21, -2.3095, 7.9, 2.3, 11.5, 14.7], [12810.08, -7399.85, -2.3095, 1.8, 5.3, 11.5, 14.7], [12675.8, -7295.83, -0.1732, 4.0, 2.7, 11.8, 14.8], [12682.53, -7306.85, 2.8864, 4.8, 3.6, 11.7, 14.7],
			[12770.13, -7362.53, -2.2819, 13.2, 9.5, 12.0, 17.6], [12765.3, -7366.42, -2.2819, 5.0, 2.9, 12.0, 15.2], [12754.5, -7262.32, 1.0064, 16.4, 8.2, 11.7, 15.7], [12695.11, -7291.56, -0.2709, 3.7, 2.8, 11.9, 14.9],
			[12821.63, -7383.51, 2.4062, 5.7, 4.3, 11.8, 14.8], [12636.09, -7293.17, -0.2147, 19.2, 10.2, 11.7, 16.67], [12627.9, -7288.71, -0.2147, 5.1, 2.0, 11.7, 14.9], [12691.95, -7280.03, -0.1932, 14.0, 7.2, 11.8, 16.72],
			[12700.62, -7280.32, -0.1932, 2.9, 7.5, 11.8, 15.0], [12673.78, -7287.28, -0.2101, 13.9, 6.9, 11.8, 16.9], [12656.02, -7290.64, -0.201, 16.5, 7.4, 11.7, 16.73], [12780.42, -7279.45, -0.6733, 10.6, 6.5, 11.9, 14.9],
			[12785.68, -7267.19, -2.2219, 5.2, 2.1, 11.9, 14.9], [12809.19, -7220.96, -0.6649, 31.4, 7.3, 11.6, 17.04], [12804.27, -7231.61, -0.6649, 10.5, 3.4, 11.6, 14.8], [12816.78, -7221.23, -0.6649, 6.0, 2.5, 11.6, 14.8],
			[12824.04, -7211.61, -0.6649, 3.5, 3.9, 11.6, 14.8], [12830.63, -7202.32, -0.6435, 17.8, 7.2, 11.6, 17.26], [12832.89, -7197.25, -0.6435, 8.1, 12.6, 11.6, 16.9], [12840.41, -7203.11, -0.6435, 3.1, 5.8, 11.6, 14.8],
			[12828.31, -7211.56, -0.6435, 3.0, 4.8, 11.6, 14.8], [12788.25, -7236.14, -0.6923, 14.9, 7.4, 11.7, 16.93], [12772.72, -7249.19, -0.6956, 14.1, 7.0, 11.7, 17.21], [12773.02, -7255.32, -0.6956, 6.5, 2.8, 11.7, 14.9],
			[12603.7, -7248.06, 2.9381, 6.4, 2.7, 12.0, 15.0], [12695.39, -7248.38, -1.8252, 5.2, 2.4, 11.8, 14.8], [12707.08, -7244.01, 2.822, 13.8, 6.8, 11.8, 17.31], [12714.4, -7237.48, 2.822, 3.4, 5.2, 11.8, 15.0],
			[12697.61, -7242.14, 2.822, 2.2, 4.9, 11.8, 15.0], [12637.66, -7241.22, 1.3704, 6.5, 3.5, 11.9, 14.9], [12650.61, -7256.4, 2.9455, 15.1, 7.6, 11.7, 17.14], [12658.54, -7250.64, 2.9455, 2.1, 5.4, 11.7, 14.9],
			[12611.67, -7262.73, 2.9426, 11.9, 5.7, 11.7, 16.62], [12603.8, -7261.91, 2.9426, 2.8, 7.2, 11.7, 14.9], [12691.39, -7242.22, -1.8462, 4.8, 2.4, 11.8, 14.8], [12629.35, -7258.73, 2.9344, 13.5, 7.4, 11.8, 16.72],
			[12637.04, -7256.2, 2.9344, 2.6, 5.6, 11.8, 15.0], [12676.03, -7249.92, 2.9286, 28.9, 7.1, 11.7, 17.47], [12660.38, -7250.18, 2.9286, 1.8, 6.0, 11.7, 14.9], [12612.02, -7254.04, 2.9889, 9.2, 4.4, 11.9, 14.9],
			[12719.1, -7233.81, 1.5153, 3.6, 3.0, 11.7, 14.7], [12591.31, -7264.49, 2.9524, 9.4, 9.9, 12.0, 15.55], [12583.68, -7265.85, 2.9524, 6.1, 14.3, 12.0, 16.8], [12590.54, -7256.24, 2.9524, 2.4, 2.4, 12.0, 15.6],
			[12673.51, -7220.42, 2.9702, 5.3, 3.8, 11.9, 14.9], [12667.28, -7223.15, 2.7828, 5.0, 2.3, 11.9, 14.9], [12850.26, -7539.13, -0.2744, 14.0, 6.2, 11.2, 14.66], [12857.97, -7532.76, -0.2744, 4.3, 4.3, 11.2, 14.4],
			[12885.71, -7523.19, 1.4337, 7.2, 15.6, 11.5, 15.26], [12892.68, -7514.75, 1.4337, 7.6, 7.5, 11.5, 16.7], [12888.41, -7527.71, 1.4337, 2.5, 3.1, 11.5, 14.7], [12865.08, -7500.04, 0.6365, 9.4, 10.4, 11.7, 17.4],
			[12869.57, -7505.66, 0.6365, 4.5, 6.7, 11.7, 14.9], [12861.56, -7495.14, 0.6365, 2.1, 6.5, 11.7, 14.9], [12858.0, -7524.86, -0.2828, 12.2, 10.3, 11.7, 17.47], [12902.91, -7516.05, 0.6023, 7.7, 4.1, 11.4, 14.4],
			[12863.34, -7547.34, 1.2954, 4.8, 3.1, 10.6, 13.6], [12576.89, -7318.07, 0.3625, 7.7, 5.8, 11.9, 16.82], [12572.12, -7315.57, 0.3625, 3.0, 3.9, 11.9, 15.1], [12576.6, -7313.47, 0.3625, 3.5, 2.6, 11.9, 15.1],
			[12812.9, -7175.45, 2.4228, 21.3, 11.4, 11.7, 15.25], [12803.68, -7175.09, 2.4228, 7.9, 1.3, 11.7, 14.9], [12795.9, -7185.61, -2.2969, 16.7, 4.7, 11.7, 14.69], [12783.44, -7192.82, 2.7386, 13.9, 7.5, 11.6, 17.11],
			[12778.14, -7189.32, 2.7386, 5.5, 3.1, 11.6, 14.8], [12924.29, -7068.57, -2.2903, 13.9, 6.3, 10.9, 16.67], [12967.16, -7046.21, 2.3729, 17.0, 5.6, 10.5, 13.5], [12831.34, -7500.35, 1.8113, 5.4, 3.9, 12.0, 15.0],
			[12986.41, -7543.01, -2.2219, 5.1, 5.2, 11.1, 14.1], [12801.71, -7374.98, 2.4079, 8.2, 3.1, 11.8, 14.8], [12649.01, -7311.75, -1.7866, 7.5, 4.5, 11.7, 14.7], [12635.07, -7336.11, 0.1994, 8.7, 10.1, 11.8, 14.9],
		],
		"fences": [
			[12615.9, -7308.37, 0.33, 2.8, 0.14, 1.8], [12618.38, -7309.21, 0.3282, 2.42, 0.14, 1.8], [12620.66, -7309.97, 0.3176, 2.4, 0.14, 1.8], [12622.94, -7310.72, 0.3176, 2.4, 0.14, 1.8],
			[12625.22, -7311.47, 0.3176, 2.4, 0.14, 1.8], [12627.58, -7312.27, 0.3293, 2.58, 0.14, 1.8], [12629.94, -7313.07, 0.3299, 2.4, 0.14, 1.8], [12632.39, -7313.91, 0.3299, 2.8, 0.14, 1.8],
			[12634.94, -7314.79, 0.3381, 2.58, 0.14, 1.8], [12637.48, -7315.69, 0.3386, 2.8, 0.14, 1.8], [12640.04, -7316.59, 0.3369, 2.63, 0.14, 1.8], [12642.61, -7317.47, 0.326, 2.8, 0.14, 1.8],
			[12645.26, -7318.37, 0.326, 2.8, 0.14, 1.8], [12647.9, -7319.27, 0.3316, 2.79, 0.14, 1.8], [12650.54, -7320.19, 0.3385, 2.8, 0.14, 1.8], [12653.0, -7321.05, 0.3385, 2.4, 0.14, 1.8],
			[12655.39, -7321.89, 0.3337, 2.67, 0.14, 1.8], [12657.97, -7322.78, 0.3303, 2.8, 0.14, 1.8], [12660.62, -7323.69, 0.3303, 2.8, 0.14, 1.8], [12663.2, -7324.58, 0.3379, 2.66, 0.14, 1.8],
			[12665.78, -7325.49, 0.3386, 2.8, 0.14, 1.8], [12668.34, -7326.39, 0.3369, 2.63, 0.14, 1.8], [12670.91, -7327.27, 0.326, 2.8, 0.14, 1.8], [12673.56, -7328.17, 0.326, 2.8, 0.14, 1.8],
			[12676.2, -7329.07, 0.3316, 2.79, 0.14, 1.8], [12678.84, -7329.99, 0.3386, 2.8, 0.14, 1.8], [12681.3, -7330.85, 0.3386, 2.4, 0.14, 1.8], [12684.17, -7332.03, 0.4214, 3.82, 0.14, 1.8],
			[12686.98, -7333.38, 0.486, 2.4, 0.14, 1.8], [12689.31, -7334.61, 0.4892, 2.88, 0.14, 1.8], [12691.63, -7335.86, 0.497, 2.4, 0.14, 1.8], [12693.92, -7337.1, 0.497, 2.8, 0.14, 1.8],
			[12696.28, -7338.36, 0.4818, 2.56, 0.14, 1.8], [12698.66, -7339.6, 0.4768, 2.8, 0.14, 1.8], [12701.19, -7340.91, 0.4829, 2.9, 0.14, 1.8], [12703.71, -7342.26, 0.497, 2.8, 0.14, 1.8],
			[12706.17, -7343.59, 0.497, 2.8, 0.14, 1.8], [12708.59, -7344.91, 0.497, 2.71, 0.14, 1.8], [12710.84, -7346.12, 0.497, 2.4, 0.14, 1.8], [12713.02, -7347.3, 0.4913, 2.56, 0.14, 1.8],
			[12715.22, -7348.45, 0.4768, 2.4, 0.14, 1.8], [12717.53, -7349.65, 0.4768, 2.8, 0.14, 1.8], [12917.67, -7507.57, 0.5751, 2.8, 0.1, 2.0], [12919.88, -7509.01, 0.5773, 2.47, 0.1, 2.0],
			[12921.92, -7510.34, 0.5796, 2.4, 0.1, 2.0], [12924.09, -7511.76, 0.5796, 2.8, 0.1, 2.0], [12926.33, -7513.22, 0.5753, 2.54, 0.1, 2.0], [12932.75, -7517.36, 0.5667, 2.4, 0.1, 2.0],
			[12934.95, -7518.76, 0.5667, 2.8, 0.1, 2.0], [12937.52, -7520.65, 0.6852, 3.6, 0.1, 2.0], [12939.83, -7522.57, 0.7119, 2.4, 0.1, 2.0], [12941.77, -7524.25, 0.7119, 2.74, 0.1, 2.0],
			[12943.71, -7525.93, 0.7118, 2.4, 0.1, 2.0], [12945.68, -7527.63, 0.7118, 2.8, 0.1, 2.0], [12947.78, -7529.43, 0.7119, 2.74, 0.1, 2.0], [12949.72, -7531.11, 0.7119, 2.4, 0.1, 2.0],
			[12955.89, -7536.82, 0.7746, 2.4, 0.1, 2.0], [12957.71, -7538.63, 0.7878, 2.74, 0.1, 2.0], [12959.52, -7540.46, 0.7962, 2.4, 0.1, 2.0], [12961.2, -7542.18, 0.7969, 2.41, 0.1, 2.0],
			[12962.9, -7543.88, 0.7746, 2.4, 0.1, 2.0], [12964.76, -7545.7, 0.7746, 2.8, 0.1, 2.0], [12967.04, -7548.16, 0.861, 3.92, 0.1, 2.0], [12969.01, -7550.63, 0.9555, 2.4, 0.1, 2.0],
			[12970.4, -7552.59, 0.9555, 2.4, 0.1, 2.0],
		],
		"props": [
			["picket", 12609.52, -7287.69, 12611.71, -7287.25], ["picket", 12611.71, -7287.25, 12614.16, -7286.76], ["picket", 12614.16, -7286.76, 12616.61, -7286.28], ["picket", 12616.61, -7286.28, 12618.81, -7285.84],
			["picket", 12830.97, -7460.23, 12831.43, -7460.42], ["picket", 12831.43, -7460.42, 12833.17, -7461.97], ["picket", 12833.17, -7461.97, 12834.91, -7463.52], ["picket", 12834.91, -7463.52, 12836.65, -7465.06],
			["picket", 12836.65, -7465.06, 12836.97, -7465.4], ["garden_wall_y", 12839.66, -7467.43, 12841.71, -7468.97], ["garden_wall_y", 12841.71, -7468.97, 12843.64, -7470.65], ["garden_wall_y", 12844.77, -7471.38, 12845.7, -7472.19],
			["garden_wall_y", 12845.7, -7472.19, 12847.76, -7473.72], ["picket", 12618.72, -7324.75, 12619.32, -7324.9], ["picket", 12619.32, -7324.9, 12621.74, -7325.71], ["picket", 12621.74, -7325.71, 12624.16, -7326.52],
			["picket", 12624.16, -7326.52, 12626.57, -7327.33], ["picket", 12626.57, -7327.33, 12627.13, -7327.68], ["garden_wall_y", 12668.38, -7341.81, 12670.57, -7342.62], ["garden_wall_y", 12670.57, -7342.62, 12672.76, -7343.43],
			["garden_wall_y", 12672.76, -7343.43, 12674.95, -7344.24], ["garden_wall_y", 12674.95, -7344.24, 12677.17, -7344.86], ["picket", 12787.0, -7412.71, 12787.31, -7413.04], ["picket", 12787.31, -7413.04, 12788.92, -7414.71],
			["picket", 12788.92, -7414.71, 12790.38, -7416.53], ["picket", 12790.38, -7416.53, 12791.99, -7418.2], ["picket", 12791.99, -7418.2, 12792.31, -7418.53], ["garden_wall", 12880.44, -7143.78, 12882.32, -7142.1],
			["garden_wall", 12882.32, -7142.1, 12884.2, -7140.42], ["garden_wall", 12885.28, -7139.45, 12886.08, -7138.74], ["garden_wall", 12886.08, -7138.74, 12887.96, -7137.06], ["garden_wall", 12887.96, -7137.06, 12889.58, -7135.61],
			["hedge", 12904.28, -7122.25, 12906.08, -7120.67], ["hedge", 12906.08, -7120.67, 12907.75, -7118.93], ["hedge", 12911.35, -7115.76, 12913.16, -7114.18], ["hedge", 12913.16, -7114.18, 12914.83, -7112.45],
			["garden_wall", 12928.74, -7099.61, 12930.45, -7098.04], ["garden_wall", 12930.45, -7098.04, 12932.16, -7096.48], ["garden_wall", 12932.16, -7096.48, 12932.83, -7095.86], ["garden_wall", 12935.03, -7094.12, 12935.71, -7093.5],
			["garden_wall", 12935.71, -7093.5, 12937.42, -7091.93], ["garden_wall", 12937.42, -7091.93, 12938.87, -7090.6], ["hedge", 12863.66, -7159.23, 12865.09, -7157.96], ["hedge", 12865.09, -7157.96, 12866.77, -7156.46],
			["hedge", 12866.77, -7156.46, 12867.3, -7155.98], ["hedge", 12868.32, -7154.81, 12870.01, -7153.3], ["hedge", 12870.01, -7153.3, 12871.69, -7151.8], ["hedge", 12871.69, -7151.8, 12873.25, -7150.15],
			["hedge", 12873.25, -7150.15, 12874.93, -7148.65], ["picket", 12704.04, -7267.31, 12706.23, -7267.07], ["picket", 12706.23, -7267.07, 12708.65, -7266.58], ["picket", 12708.65, -7266.58, 12711.07, -7266.1],
			["picket", 12711.07, -7266.1, 12713.25, -7265.86], ["hedge", 12782.07, -7387.09, 12780.08, -7385.56], ["hedge", 12780.08, -7385.56, 12777.96, -7384.17], ["hedge", 12777.96, -7384.17, 12776.27, -7382.91],
			["hedge", 12775.18, -7382.19, 12773.86, -7381.26], ["hedge", 12773.86, -7381.26, 12771.74, -7379.88], ["hedge", 12771.74, -7379.88, 12769.62, -7378.49], ["hedge", 12769.62, -7378.49, 12767.76, -7377.34],
			["garden_wall_y", 12765.35, -7375.68, 12763.56, -7374.52], ["garden_wall_y", 12763.56, -7374.52, 12761.54, -7373.09], ["garden_wall_y", 12761.54, -7373.09, 12760.89, -7372.64], ["garden_wall_y", 12758.0, -7370.82, 12757.35, -7370.37],
			["garden_wall_y", 12757.35, -7370.37, 12755.33, -7368.94], ["garden_wall_y", 12755.33, -7368.94, 12753.0, -7367.78], ["garden_wall", 12627.07, -7283.93, 12628.77, -7283.56], ["garden_wall", 12628.77, -7283.56, 12631.26, -7283.01],
			["garden_wall", 12631.26, -7283.01, 12633.75, -7282.47], ["garden_wall", 12633.75, -7282.47, 12636.25, -7281.93], ["garden_wall", 12636.25, -7281.93, 12638.74, -7281.38], ["garden_wall", 12638.74, -7281.38, 12640.44, -7281.01],
			["garden_wall", 12685.34, -7271.29, 12687.57, -7270.85], ["garden_wall", 12687.57, -7270.85, 12690.06, -7270.36], ["garden_wall", 12690.06, -7270.36, 12692.55, -7269.88], ["garden_wall", 12692.55, -7269.88, 12694.75, -7269.24],
			["picket", 12666.38, -7275.46, 12668.59, -7274.99], ["picket", 12668.59, -7274.99, 12671.05, -7274.47], ["picket", 12671.05, -7274.47, 12673.51, -7273.94], ["picket", 12673.51, -7273.94, 12675.72, -7273.47],
			["garden_wall", 12790.01, -7222.91, 12791.72, -7221.31], ["garden_wall", 12791.72, -7221.31, 12793.55, -7219.87], ["garden_wall", 12793.55, -7219.87, 12794.33, -7219.27], ["garden_wall", 12795.38, -7218.44, 12797.22, -7217.0],
			["garden_wall", 12797.22, -7217.0, 12797.72, -7216.6], ["garden_wall", 12798.75, -7215.8, 12799.05, -7215.56], ["garden_wall", 12799.05, -7215.56, 12800.88, -7214.13], ["garden_wall", 12800.88, -7214.13, 12802.59, -7212.53],
			["garden_wall", 12802.59, -7212.53, 12804.42, -7211.1], ["garden_wall", 12804.42, -7211.1, 12806.26, -7209.66], ["garden_wall", 12806.26, -7209.66, 12806.56, -7209.42], ["garden_wall", 12807.58, -7208.62, 12808.09, -7208.22],
			["garden_wall", 12808.09, -7208.22, 12809.92, -7206.79], ["garden_wall", 12810.98, -7205.96, 12811.75, -7205.35], ["garden_wall", 12811.75, -7205.35, 12813.59, -7203.91], ["garden_wall", 12813.59, -7203.91, 12815.02, -7202.54],
			["garden_wall", 12817.76, -7200.41, 12819.38, -7199.19], ["garden_wall", 12819.38, -7199.19, 12821.16, -7197.61], ["garden_wall", 12821.16, -7197.61, 12822.48, -7196.62], ["garden_wall", 12823.52, -7195.84, 12824.84, -7194.6],
			["garden_wall", 12824.84, -7194.6, 12826.28, -7193.52], ["garden_wall", 12827.32, -7192.74, 12828.64, -7191.75], ["garden_wall", 12828.64, -7191.75, 12830.42, -7190.16], ["garden_wall", 12830.42, -7190.16, 12832.2, -7188.58],
			["garden_wall", 12776.35, -7233.85, 12777.85, -7232.61], ["garden_wall", 12777.85, -7232.61, 12779.62, -7231.14], ["garden_wall", 12779.62, -7231.14, 12780.2, -7230.66], ["garden_wall", 12784.48, -7227.37, 12785.06, -7226.89],
			["garden_wall", 12785.06, -7226.89, 12786.83, -7225.42], ["garden_wall", 12786.83, -7225.42, 12788.6, -7223.95], ["garden_wall", 12763.71, -7246.35, 12765.12, -7244.13], ["garden_wall", 12768.58, -7240.2, 12770.51, -7238.59],
			["garden_wall", 12770.51, -7238.59, 12772.2, -7237.18], ["garden_wall", 12717.78, -7253.59, 12715.68, -7254.07], ["garden_wall", 12715.68, -7254.07, 12713.29, -7254.65], ["garden_wall", 12708.26, -7255.69, 12705.81, -7256.08],
			["garden_wall", 12705.81, -7256.08, 12703.31, -7256.48], ["garden_wall", 12660.72, -7265.45, 12658.48, -7266.1], ["garden_wall", 12658.48, -7266.1, 12656.19, -7266.55], ["garden_wall", 12656.19, -7266.55, 12655.44, -7266.7],
			["garden_wall", 12650.09, -7267.77, 12649.34, -7267.92], ["garden_wall", 12649.34, -7267.92, 12647.1, -7268.57], ["garden_wall", 12647.1, -7268.57, 12645.16, -7268.95], ["hedge", 12620.68, -7274.27, 12618.11, -7274.79],
			["hedge", 12618.11, -7274.79, 12615.96, -7275.22], ["hedge", 12612.55, -7275.91, 12610.4, -7276.34], ["hedge", 12610.4, -7276.34, 12608.22, -7276.99], ["garden_wall", 12638.9, -7270.16, 12636.89, -7270.79],
			["garden_wall", 12636.89, -7270.79, 12634.49, -7271.29], ["garden_wall", 12634.49, -7271.29, 12633.71, -7271.46], ["garden_wall", 12630.48, -7272.14, 12629.7, -7272.3], ["garden_wall", 12629.7, -7272.3, 12627.3, -7272.8],
			["garden_wall", 12627.3, -7272.8, 12624.9, -7273.31], ["garden_wall", 12693.28, -7258.46, 12691.01, -7258.95], ["garden_wall", 12691.01, -7258.95, 12688.75, -7259.44], ["garden_wall", 12688.75, -7259.44, 12688.21, -7259.56],
			["garden_wall", 12686.94, -7259.84, 12686.49, -7259.93], ["garden_wall", 12686.49, -7259.93, 12684.32, -7260.4], ["garden_wall", 12683.05, -7260.68, 12681.96, -7260.91], ["garden_wall", 12681.96, -7260.91, 12679.7, -7261.4],
			["garden_wall", 12679.7, -7261.4, 12677.44, -7261.89], ["garden_wall", 12677.44, -7261.89, 12675.17, -7262.38], ["garden_wall", 12675.17, -7262.38, 12674.08, -7262.62], ["garden_wall", 12672.81, -7262.89, 12670.65, -7263.36],
			["garden_wall", 12670.65, -7263.36, 12670.2, -7263.46], ["garden_wall", 12668.93, -7263.73, 12668.38, -7263.85], ["garden_wall", 12668.38, -7263.85, 12666.12, -7264.34], ["garden_wall", 12666.12, -7264.34, 12664.2, -7264.75],
			["hedge", 12837.07, -7519.01, 12839.33, -7518.99], ["hedge", 12839.33, -7518.99, 12840.54, -7518.86], ["hedge", 12841.88, -7518.69, 12844.48, -7518.58], ["hedge", 12844.48, -7518.58, 12847.03, -7518.28],
			["hedge", 12911.51, -7521.04, 12914.62, -7523.08], ["hedge", 12868.6, -7489.4, 12869.28, -7489.9], ["hedge", 12869.28, -7489.9, 12871.41, -7491.48], ["hedge", 12871.41, -7491.48, 12873.54, -7493.05],
			["hedge", 12873.54, -7493.05, 12874.22, -7493.56], ["picket", 12581.68, -7297.7, 12581.95, -7298.44], ["picket", 12581.95, -7298.44, 12583.25, -7301.29], ["picket", 12583.25, -7301.29, 12584.7, -7303.76],
			["picket", 12584.7, -7303.76, 12584.97, -7304.51], ["garden_wall", 12796.03, -7203.98, 12794.27, -7205.38], ["garden_wall", 12794.27, -7205.38, 12792.23, -7206.9], ["garden_wall", 12791.19, -7207.78, 12790.19, -7208.64],
			["garden_wall", 12790.19, -7208.64, 12789.18, -7209.5], ["garden_wall", 12788.07, -7210.2, 12786.11, -7211.9], ["garden_wall", 12786.11, -7211.9, 12784.11, -7213.63], ["board_fence", 12614.58, -7307.91, 12617.23, -7308.82],
			["board_fence", 12617.23, -7308.82, 12619.52, -7309.6], ["board_fence", 12619.52, -7309.6, 12621.8, -7310.35], ["board_fence", 12621.8, -7310.35, 12624.08, -7311.1], ["board_fence", 12624.08, -7311.1, 12626.36, -7311.85],
			["board_fence", 12626.36, -7311.85, 12628.8, -7312.68], ["board_fence", 12628.8, -7312.68, 12631.07, -7313.46], ["board_fence", 12631.07, -7313.46, 12633.72, -7314.37], ["board_fence", 12633.72, -7314.37, 12636.16, -7315.22],
			["board_fence", 12636.16, -7315.22, 12638.8, -7316.15], ["board_fence", 12638.8, -7316.15, 12641.28, -7317.02], ["board_fence", 12641.28, -7317.02, 12643.93, -7317.92], ["board_fence", 12643.93, -7317.92, 12646.59, -7318.82],
			["board_fence", 12646.59, -7318.82, 12649.22, -7319.72], ["board_fence", 12649.22, -7319.72, 12651.86, -7320.65], ["board_fence", 12651.86, -7320.65, 12654.13, -7321.45], ["board_fence", 12654.13, -7321.45, 12656.65, -7322.32],
			["board_fence", 12656.65, -7322.32, 12659.29, -7323.23], ["board_fence", 12659.29, -7323.23, 12661.94, -7324.14], ["board_fence", 12661.94, -7324.14, 12664.46, -7325.02], ["board_fence", 12664.46, -7325.02, 12667.1, -7325.95],
			["board_fence", 12667.1, -7325.95, 12669.58, -7326.82], ["board_fence", 12669.58, -7326.82, 12672.23, -7327.72], ["board_fence", 12672.23, -7327.72, 12674.89, -7328.62], ["board_fence", 12674.89, -7328.62, 12677.52, -7329.52],
			["board_fence", 12677.52, -7329.52, 12680.16, -7330.45], ["board_fence", 12680.16, -7330.45, 12682.43, -7331.25], ["board_fence", 12682.43, -7331.25, 12685.92, -7332.82], ["board_fence", 12685.92, -7332.82, 12688.04, -7333.94],
			["board_fence", 12688.04, -7333.94, 12690.58, -7335.29], ["board_fence", 12690.58, -7335.29, 12692.69, -7336.43], ["board_fence", 12692.69, -7336.43, 12695.15, -7337.77], ["board_fence", 12695.15, -7337.77, 12697.42, -7338.95],
			["board_fence", 12697.42, -7338.95, 12699.91, -7340.24], ["board_fence", 12699.91, -7340.24, 12702.48, -7341.59], ["board_fence", 12702.48, -7341.59, 12704.94, -7342.92], ["board_fence", 12704.94, -7342.92, 12707.4, -7344.26],
			["board_fence", 12707.4, -7344.26, 12709.78, -7345.55], ["board_fence", 12709.78, -7345.55, 12711.89, -7346.7], ["board_fence", 12711.89, -7346.7, 12714.15, -7347.9], ["board_fence", 12714.15, -7347.9, 12716.29, -7349.01],
			["board_fence", 12716.29, -7349.01, 12718.77, -7350.29], ["rail_fence", 12896.8, -7394.36, 12898.91, -7392.94], ["rail_fence", 12898.91, -7392.94, 12900.9, -7391.6], ["rail_fence", 12900.9, -7391.6, 12902.9, -7390.26],
			["rail_fence", 12902.9, -7390.26, 12904.95, -7388.87], ["rail_fence", 12904.95, -7388.87, 12907.26, -7387.28], ["rail_fence", 12907.26, -7387.28, 12909.57, -7385.7], ["rail_fence", 12909.57, -7385.7, 12911.78, -7384.19],
			["rail_fence", 12911.78, -7384.19, 12913.77, -7382.85], ["rail_fence", 12913.77, -7382.85, 12916.09, -7381.29], ["rail_fence", 12916.09, -7381.29, 12918.21, -7379.87], ["rail_fence", 12918.21, -7379.87, 12920.2, -7378.53],
			["rail_fence", 12920.2, -7378.53, 12922.19, -7377.19], ["rail_fence", 12922.19, -7377.19, 12924.2, -7375.81], ["rail_fence", 12924.2, -7375.81, 12926.49, -7374.2], ["rail_fence", 12926.49, -7374.2, 12928.79, -7372.6],
			["rail_fence", 12928.79, -7372.6, 12930.97, -7371.12], ["rail_fence", 12930.97, -7371.12, 12933.3, -7369.56], ["rail_fence", 12933.3, -7369.56, 12935.41, -7368.14], ["rail_fence", 12935.41, -7368.14, 12937.74, -7366.58],
			["rail_fence", 12937.74, -7366.58, 12939.73, -7365.24], ["rail_fence", 12939.73, -7365.24, 12941.84, -7363.82], ["rail_fence", 12941.84, -7363.82, 12943.84, -7362.48], ["rail_fence", 12943.84, -7362.48, 12945.83, -7361.14],
			["rail_fence", 12945.83, -7361.14, 12947.94, -7359.72], ["screen", 12916.49, -7506.81, 12918.84, -7508.33], ["screen", 12918.84, -7508.33, 12920.91, -7509.68], ["screen", 12920.91, -7509.68, 12922.92, -7511.0],
			["screen", 12922.92, -7511.0, 12925.26, -7512.53], ["screen", 12925.26, -7512.53, 12927.39, -7513.91], ["screen", 12931.74, -7516.72, 12933.76, -7518.01], ["screen", 12933.76, -7518.01, 12936.13, -7519.51],
			["screen", 12936.13, -7519.51, 12938.92, -7521.79], ["screen", 12938.92, -7521.79, 12940.73, -7523.36], ["screen", 12940.73, -7523.36, 12942.8, -7525.14], ["screen", 12942.8, -7525.14, 12944.62, -7526.71],
			["screen", 12944.62, -7526.71, 12946.74, -7528.54], ["screen", 12946.74, -7528.54, 12948.81, -7530.33], ["screen", 12948.81, -7530.33, 12950.63, -7531.9], ["screen", 12955.03, -7535.98, 12956.75, -7537.66],
			["screen", 12956.75, -7537.66, 12958.68, -7539.6], ["screen", 12958.68, -7539.6, 12960.36, -7541.31], ["screen", 12960.36, -7541.31, 12962.05, -7543.04], ["screen", 12962.05, -7543.04, 12963.76, -7544.72],
			["screen", 12963.76, -7544.72, 12965.76, -7546.68], ["screen", 12965.76, -7546.68, 12968.32, -7549.65], ["screen", 12968.32, -7549.65, 12969.7, -7551.61], ["screen", 12969.7, -7551.61, 12971.09, -7553.57],
			["garden_wall_y", 12741.0, -7377.89, 12743.25, -7378.91], ["garden_wall_y", 12743.25, -7378.91, 12745.37, -7380.1], ["garden_wall_y", 12745.37, -7380.1, 12747.62, -7381.13], ["garden_wall_y", 12750.22, -7382.69, 12752.22, -7384.03],
			["garden_wall_y", 12752.22, -7384.03, 12754.22, -7385.37], ["garden_wall_y", 12753.33, -7384.87, 12754.75, -7385.82], ["garden_wall_y", 12754.75, -7385.82, 12756.41, -7386.94], ["garden_wall_y", 12756.41, -7386.94, 12758.07, -7388.05],
			["garden_wall_y", 12758.07, -7388.05, 12759.73, -7389.17], ["garden_wall_y", 12759.73, -7389.17, 12761.15, -7390.12], ["garden_wall_y", 12761.15, -7390.12, 12762.81, -7391.24], ["garden_wall_y", 12762.81, -7391.24, 12764.14, -7392.13],
			["garden_wall_y", 12770.06, -7396.19, 12771.51, -7397.19],
		],
		"paves": [
			[12609.92, -7293.06, 12608.85, -7287.67, 1.05, 0, 0.18, 0.18, 0.18, 0.22, 0.22], [12620.49, -7290.96, 12619.41, -7285.57, 1.05, 0, 0.26, 0.28, 0.25, 0.2, 0.19], [12623.69, -7290.33, 12622.58, -7284.74, 2.8, 2, 0.28, 0.27, 0.21, 0.16, 0.15], [12826.93, -7463.16, 12830.63, -7459.65, 1.05, 0, 0.07, 0.09, 0.06, 0.03, 0.01],
			[12833.24, -7469.82, 12837.67, -7465.63, 1.05, 0, 0.06, 0.07, 0.04, 0.01, 0], [12841.42, -7474.22, 12844.38, -7470.84, 1.05, 0, 0.03, 0.05, 0.06, 0.04, 0.03], [12993.55, -7551.67, 12977.71, -7564.04, 1.05, 0, 0, 0, 0, 0.05, 0.03], [12995.43, -7554.07, 12979.59, -7566.44, 2.8, 2, 0, 0, 0, 0.06, 0.05],
			[12647.45, -7337.6, 12648.16, -7334.12, 3.6, 1, 0.05, 0.04, 0.03, 0.01, 0], [12650.52, -7338.22, 12651.15, -7335.13, 3.6, 1, 0.06, 0.06, 0.05, 0.03, 0.02], [12653.6, -7338.84, 12654.14, -7336.14, 3.6, 1, 0.08, 0.07, 0.06, 0.05, 0.04], [12656.67, -7339.46, 12657.13, -7337.15, 3.6, 1, 0.08, 0.07, 0.06, 0.05, 0.04],
			[12659.74, -7340.08, 12660.13, -7338.17, 3.6, 1, 0.03, 0.02, 0.02, 0.01, 0.02], [12662.81, -7340.7, 12663.08, -7339.37, 3.6, 1, 0.04, 0.04, 0.04, 0.04, 0.05], [12616.4, -7331.34, 12618.12, -7324.45, 1.05, 0, 0.04, 0.06, 0.05, 0.03, 0], [12626.27, -7333.8, 12627.8, -7327.69, 1.05, 0, 0.06, 0.11, 0.12, 0.1, 0.05],
			[12628.61, -7334.39, 12630.24, -7327.89, 2.8, 1, 0.06, 0.09, 0.08, 0.08, 0.03], [12666.67, -7345.71, 12667.45, -7341.48, 1.05, 0, 0.08, 0.09, 0.08, 0.07, 0.06], [12677.63, -7347.74, 12678.12, -7345.09, 1.05, 0, 0.01, 0.02, 0.04, 0.05, 0.07], [12687.73, -7359.34, 12691.17, -7352.0, 1.05, 0, 0.04, 0.08, 0.12, 0.12, 0.09],
			[12696.23, -7363.33, 12699.51, -7356.36, 1.05, 0, 0.01, 0.04, 0.07, 0.05, 0.04], [12684.78, -7357.95, 12688.23, -7350.62, 2.8, 1, 0.1, 0.11, 0.12, 0.13, 0.12], [12699.98, -7367.42, 12704.26, -7358.94, 1.05, 0, 0, 0, 0.05, 0.05, 0.02], [12708.17, -7371.56, 12712.35, -7363.25, 1.05, 0, 0, 0, 0.08, 0.1, 0.04],
			[12711.03, -7373.0, 12715.13, -7364.88, 2.8, 2, 0, 0.04, 0.1, 0.09, 0.03], [12714.77, -7375.72, 12719.74, -7367.16, 5.3, 2, 0, 0.05, 0.1, 0.1, 0.05], [12718.91, -7378.13, 12724.09, -7369.23, 5.3, 2, 0, 0, 0.05, 0.08, 0.03], [12723.06, -7380.55, 12728.34, -7371.47, 5.3, 2, 0, 0.01, 0.04, 0.08, 0.07],
			[12727.21, -7382.96, 12732.69, -7373.54, 5.3, 2, 0, 0, 0.05, 0.1, 0.06], [12751.98, -7405.45, 12754.1, -7385.26, 2.8, 1, 0.02, 0.12, 0.15, 0.19, 0.14], [12739.35, -7382.52, 12742.56, -7378.49, 3.22, 1, 0.07, 0.09, 0.1, 0.09, 0.08], [12741.85, -7384.51, 12745.56, -7379.87, 3.22, 1, 0.05, 0.09, 0.08, 0.04, 0.03],
			[12744.35, -7386.51, 12748.43, -7381.39, 3.22, 1, 0.06, 0.08, 0.09, 0.08, 0.09], [12746.85, -7388.51, 12751.18, -7383.08, 3.22, 1, 0.07, 0.09, 0.11, 0.11, 0.1], [12749.35, -7390.51, 12753.81, -7384.92, 3.22, 1, 0.1, 0.13, 0.16, 0.15, 0.12], [12781.53, -7417.06, 12786.65, -7412.14, 1.05, 0, 0.07, 0.12, 0.13, 0.09, 0],
			[12787.89, -7423.67, 12792.87, -7418.89, 1.05, 0, 0, 0.04, 0.1, 0.08, 0.04], [12779.9, -7415.35, 12785.02, -7410.43, 2.8, 1, 0.09, 0.11, 0.12, 0.08, 0], [12888.37, -7143.87, 12884.7, -7139.77, 1.05, 0, 0, 0, 0.03, 0.12, 0.14], [12894.26, -7138.6, 12890.59, -7134.5, 2.8, 1, 0, 0.03, 0.09, 0.14, 0.15],
			[12910.88, -7121.44, 12908.18, -7118.36, 1.05, 0, 0.06, 0.08, 0.11, 0.2, 0.2], [12913.44, -7119.19, 12910.73, -7116.11, 1.05, 0, 0, 0.01, 0.04, 0.12, 0.15], [12922.6, -7110.98, 12919.74, -7107.77, 1.05, 0, 0.12, 0.13, 0.12, 0.2, 0.21], [12928.05, -7106.13, 12925.06, -7102.77, 1.05, 0, 0.17, 0.17, 0.15, 0.2, 0.2],
			[12937.2, -7099.66, 12933.21, -7095.31, 1.05, 0, 0.13, 0.14, 0.14, 0.17, 0.18], [12938.3, -7098.65, 12934.45, -7094.44, 1.05, 0, 0.08, 0.09, 0.1, 0.13, 0.14], [12943.72, -7093.68, 12940.01, -7089.63, 2.8, 1, 0.08, 0.1, 0.12, 0.16, 0.17], [12872.81, -7161.19, 12867.56, -7155.29, 1.05, 0, 0.06, 0.09, 0.11, 0.1, 0.13],
			[12867.56, -7165.86, 12862.44, -7160.11, 2.8, 1, 0.06, 0.08, 0.08, 0.16, 0.22], [12791.25, -7394.13, 12790.2, -7395.2, 1.05, 0, 0.05, 0.04, 0.03, 0.02, 0], [12704.7, -7273.86, 12703.38, -7267.29, 1.05, 0, 0.1, 0.14, 0.18, 0.21, 0.22], [12715.1, -7271.76, 12713.86, -7265.58, 1.05, 0, 0.12, 0.16, 0.14, 0.15, 0.18],
			[12701.52, -7274.5, 12700.2, -7267.93, 2.8, 1, 0.15, 0.16, 0.18, 0.21, 0.22], [12778.85, -7379.1, 12775.56, -7382.73, 1.05, 0, 0.1, 0.1, 0.08, 0.05, 0.03], [12770.78, -7371.78, 12766.41, -7376.6, 2.8, 1, 0.03, 0.08, 0.09, 0.08, 0.05], [12812.32, -7409.65, 12807.36, -7414.16, 1.05, 0, 0.07, 0.11, 0.09, 0.03, 0.03],
			[12805.85, -7402.55, 12800.9, -7407.06, 2.8, 2, 0.04, 0.1, 0.09, 0.04, 0.01], [12766.94, -7366.57, 12760.2, -7372.37, 1.05, 0, 0.01, 0.06, 0.09, 0.09, 0.08], [12765.66, -7365.08, 12758.46, -7371.28, 1.05, 0, 0.01, 0.04, 0.07, 0.1, 0.1], [12771.75, -7372.15, 12766.52, -7376.65, 2.8, 1, 0.02, 0.07, 0.1, 0.08, 0.06],
			[12627.62, -7289.49, 12626.4, -7283.92, 1.05, 0, 0.24, 0.21, 0.16, 0.16, 0.19], [12642.26, -7286.3, 12641.04, -7280.73, 1.05, 0, 0.23, 0.27, 0.25, 0.24, 0.24], [12646.03, -7285.47, 12644.81, -7279.91, 2.8, 1, 0.23, 0.23, 0.19, 0.16, 0.15], [12685.84, -7277.25, 12684.67, -7271.26, 1.05, 0, 0.21, 0.27, 0.28, 0.27, 0.28],
			[12696.56, -7275.15, 12695.35, -7268.97, 1.05, 0, 0.24, 0.22, 0.17, 0.14, 0.16], [12699.79, -7274.52, 12698.58, -7268.34, 2.8, 1, 0.17, 0.16, 0.17, 0.21, 0.22], [12667.69, -7284.74, 12665.71, -7275.45, 1.05, 0, 0.08, 0.2, 0.28, 0.26, 0.24], [12678.3, -7282.48, 12676.32, -7273.19, 1.05, 0, 0.14, 0.21, 0.2, 0.19, 0.22],
			[12664.49, -7285.43, 12662.51, -7276.14, 2.8, 1, 0.08, 0.18, 0.28, 0.26, 0.25], [12648.91, -7288.0, 12647.17, -7279.48, 1.05, 0, 0.14, 0.25, 0.23, 0.12, 0.13], [12661.53, -7285.43, 12659.75, -7276.71, 1.05, 0, 0.12, 0.15, 0.19, 0.21, 0.23], [12665.02, -7284.72, 12663.24, -7276.0, 2.8, 1, 0.1, 0.21, 0.28, 0.26, 0.26],
			[12798.88, -7224.02, 12794.74, -7218.75, 1.05, 0, 0.01, 0.05, 0.09, 0.14, 0.16], [12802.28, -7221.36, 12798.14, -7216.08, 1.05, 0, 0.13, 0.16, 0.17, 0.17, 0.2], [12811.23, -7214.34, 12806.98, -7208.9, 1.05, 0, 0.08, 0.13, 0.15, 0.18, 0.2], [12814.63, -7211.67, 12810.38, -7206.24, 1.05, 0, 0.07, 0.12, 0.15, 0.19, 0.22],
			[12820.49, -7207.08, 12816.11, -7201.49, 2.8, 1, 0.14, 0.18, 0.18, 0.21, 0.22], [12826.33, -7200.67, 12822.91, -7196.11, 1.05, 0, 0.16, 0.18, 0.16, 0.19, 0.21], [12830.25, -7197.73, 12826.71, -7193.01, 1.05, 0, 0.11, 0.14, 0.16, 0.2, 0.21], [12819.77, -7205.59, 12816.47, -7201.19, 2.8, 1, 0.18, 0.18, 0.18, 0.22, 0.22],
			[12784.12, -7234.36, 12780.61, -7230.13, 1.05, 0, 0.05, 0.08, 0.12, 0.2, 0.22], [12787.27, -7231.75, 12783.89, -7227.67, 1.05, 0, 0.11, 0.15, 0.18, 0.21, 0.22], [12778.61, -7238.93, 12775.1, -7234.7, 2.8, 2, 0.03, 0.07, 0.11, 0.16, 0.17], [12768.79, -7247.51, 12765.27, -7243.29, 1.05, 0, 0.11, 0.1, 0.09, 0.08, 0.1],
			[12771.77, -7245.03, 12767.99, -7240.5, 1.05, 0, 0.13, 0.13, 0.12, 0.13, 0.15], [12777.04, -7240.63, 12773.26, -7236.1, 2.8, 2, 0.06, 0.08, 0.09, 0.19, 0.24], [12710.04, -7246.93, 12712.72, -7255.0, 1.05, 0, 0.15, 0.25, 0.24, 0.18, 0.19], [12706.44, -7248.12, 12708.92, -7255.62, 1.05, 0, 0.16, 0.21, 0.16, 0.09, 0.14],
			[12716.46, -7244.81, 12719.31, -7253.45, 2.8, 1, 0.04, 0.12, 0.18, 0.18, 0.17], [12653.45, -7260.01, 12654.83, -7266.98, 1.05, 0, 0.19, 0.19, 0.19, 0.2, 0.22], [12649.38, -7260.82, 12650.76, -7267.79, 1.05, 0, 0.12, 0.15, 0.19, 0.19, 0.22], [12642.29, -7262.23, 12643.71, -7269.39, 2.8, 2, 0.16, 0.25, 0.27, 0.23, 0.25],
			[12613.35, -7265.6, 12615.35, -7275.5, 1.05, 0, 0.09, 0.22, 0.26, 0.2, 0.14], [12611.22, -7266.03, 12613.22, -7275.93, 1.05, 0, 0.1, 0.19, 0.21, 0.14, 0.19], [12604.74, -7267.34, 12606.78, -7277.43, 2.8, 2, 0.06, 0.09, 0.14, 0.19, 0.22], [12631.15, -7262.44, 12633.11, -7271.74, 1.05, 0, 0.09, 0.14, 0.13, 0.16, 0.21],
			[12629.19, -7262.85, 12631.14, -7272.15, 1.05, 0, 0.1, 0.14, 0.16, 0.19, 0.22], [12638.49, -7260.9, 12640.4, -7270.0, 2.8, 1, 0.09, 0.18, 0.23, 0.18, 0.18], [12685.85, -7251.73, 12687.6, -7259.85, 1.05, 0, 0.14, 0.24, 0.26, 0.24, 0.22], [12681.96, -7252.57, 12683.72, -7260.69, 1.05, 0, 0.17, 0.24, 0.22, 0.14, 0.15],
			[12671.72, -7254.79, 12673.48, -7262.9, 1.05, 0, 0.09, 0.14, 0.21, 0.24, 0.26], [12667.84, -7255.63, 12669.6, -7263.74, 1.05, 0, 0.11, 0.2, 0.26, 0.26, 0.26], [12661.01, -7257.11, 12662.77, -7265.22, 2.8, 2, 0.17, 0.26, 0.24, 0.18, 0.15], [12586.64, -7272.71, 12588.44, -7282.14, 3.6, 1, 0.08, 0.1, 0.08, 0.04, 0.15],
			[12583.45, -7273.33, 12585.25, -7282.76, 3.6, 1, 0.08, 0.1, 0.09, 0.05, 0.04], [12846.24, -7536.73, 12841.12, -7518.54, 1.05, 0, 0.01, 0, 0.1, 0.12, 0.12], [12852.44, -7534.99, 12847.7, -7518.14, 1.05, 0, 0, 0.02, 0.14, 0.11, 0.07], [12840.92, -7538.23, 12835.53, -7519.08, 2.8, 2, 0.07, 0.07, 0.11, 0.15, 0.11],
			[12894.47, -7527.38, 12916.76, -7524.3, 2.8, 1, 0, 0, 0.06, 0.11, 0.11], [12865.02, -7493.16, 12868.17, -7488.89, 1.05, 0, 0.05, 0.09, 0.09, 0.06, 0.03], [12871.68, -7498.09, 12874.84, -7493.82, 1.05, 0, 0.08, 0.09, 0.06, 0.03, 0], [12863.16, -7491.79, 12866.31, -7487.53, 2.8, 2, 0.06, 0.08, 0.09, 0.07, 0.04],
			[12574.85, -7313.87, 12581.41, -7296.58, 1.05, 0, 0.16, 0.23, 0.21, 0.13, 0.06], [12581.2, -7316.28, 12585.49, -7304.97, 1.05, 0, 0.13, 0.15, 0.16, 0.15, 0.02], [12823.37, -7174.07, 12827.29, -7178.54, 3.54, 1, 0.14, 0.18, 0.17, 0.21, 0.22], [12820.73, -7176.38, 12824.64, -7180.86, 3.54, 1, 0.06, 0.11, 0.15, 0.18, 0.2],
			[12818.08, -7178.7, 12822.0, -7183.18, 3.54, 1, 0.11, 0.16, 0.17, 0.21, 0.22], [12815.43, -7181.01, 12819.22, -7185.34, 3.54, 1, 0.06, 0.1, 0.14, 0.18, 0.2], [12812.79, -7183.33, 12816.57, -7187.66, 3.54, 1, 0.11, 0.15, 0.18, 0.22, 0.22], [12810.14, -7185.64, 12813.79, -7189.82, 3.54, 1, 0.07, 0.11, 0.15, 0.22, 0.22],
			[12786.79, -7195.8, 12791.77, -7207.48, 1.05, 0, 0, 0, 0.08, 0.17, 0.22], [12783.27, -7197.29, 12788.72, -7210.08, 1.05, 0, 0, 0.01, 0.06, 0.12, 0.22], [12793.03, -7193.13, 12797.31, -7203.16, 2.8, 1, 0, 0.06, 0.15, 0.19, 0.21], [12994.52, -7078.16, 12993.75, -7062.68, 1.05, 0, 0.01, 0.01, 0, 0.08, 0.22],
			[12620.23, -7324.1, 12621.75, -7324.6, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12620.52, -7323.21, 12622.04, -7323.71, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04], [12621.75, -7324.6, 12623.27, -7325.11, 1.72, 1, 0.04, 0.04, 0.05, 0.05, 0.05], [12622.04, -7323.71, 12623.58, -7324.23, 0.16, 0, 0.04, 0.04, 0.04, 0.05, 0.05],
			[12623.27, -7325.11, 12625.17, -7325.76, 1.72, 1, 0.06, 0.06, 0.07, 0.08, 0.08], [12623.58, -7324.23, 12625.47, -7324.88, 0.16, 0, 0.06, 0.06, 0.07, 0.08, 0.08], [12625.17, -7325.76, 12626.68, -7326.28, 1.72, 1, 0.08, 0.09, 0.09, 0.1, 0.1], [12625.47, -7324.88, 12626.98, -7325.4, 0.16, 0, 0.08, 0.09, 0.09, 0.1, 0.1],
			[12626.68, -7326.28, 12628.19, -7326.8, 1.72, 1, 0.1, 0.11, 0.11, 0.12, 0.12], [12626.98, -7325.4, 12628.5, -7325.92, 0.16, 0, 0.1, 0.11, 0.11, 0.12, 0.12], [12628.19, -7326.8, 12629.77, -7327.34, 1.72, 1, 0.12, 0.13, 0.13, 0.14, 0.13], [12628.5, -7325.92, 12630.08, -7326.46, 0.16, 0, 0.12, 0.13, 0.13, 0.14, 0.13],
			[12629.77, -7327.34, 12631.65, -7328.0, 1.72, 1, 0.13, 0.13, 0.12, 0.11, 0.11], [12630.08, -7326.46, 12631.96, -7327.13, 0.16, 0, 0.13, 0.13, 0.12, 0.11, 0.11], [12631.65, -7328.0, 12633.54, -7328.67, 1.72, 1, 0.11, 0.1, 0.09, 0.09, 0.08], [12631.96, -7327.13, 12633.85, -7327.79, 0.16, 0, 0.11, 0.1, 0.1, 0.09, 0.08],
			[12633.54, -7328.67, 12635.43, -7329.33, 1.72, 1, 0.08, 0.08, 0.07, 0.06, 0.06], [12633.85, -7327.79, 12635.74, -7328.46, 0.16, 0, 0.08, 0.08, 0.07, 0.06, 0.06], [12635.43, -7329.33, 12637.32, -7329.99, 1.72, 1, 0.05, 0.05, 0.04, 0.04, 0.04], [12635.74, -7328.46, 12637.62, -7329.11, 0.16, 0, 0.05, 0.05, 0.04, 0.04, 0.04],
			[12637.32, -7329.99, 12638.84, -7330.5, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12637.62, -7329.11, 12639.13, -7329.62, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04], [12638.84, -7330.5, 12640.35, -7331.01, 1.72, 1, 0.04, 0.04, 0.05, 0.05, 0.04], [12639.13, -7329.62, 12640.65, -7330.13, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04],
			[12640.35, -7331.01, 12641.87, -7331.52, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12640.65, -7330.13, 12642.17, -7330.64, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04], [12641.87, -7331.52, 12643.38, -7332.04, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12642.17, -7330.64, 12643.68, -7331.16, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04],
			[12643.38, -7332.04, 12645.1, -7332.64, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12643.68, -7331.16, 12645.41, -7331.76, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04], [12645.1, -7332.64, 12646.61, -7333.17, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12645.41, -7331.76, 12646.92, -7332.29, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04],
			[12646.61, -7333.17, 12648.5, -7333.83, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12646.92, -7332.29, 12648.8, -7332.96, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04], [12648.5, -7333.83, 12650.38, -7334.5, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12648.8, -7332.96, 12650.69, -7333.62, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04],
			[12650.38, -7334.5, 12652.25, -7335.14, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12650.69, -7333.62, 12652.55, -7334.26, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04], [12652.25, -7335.14, 12653.77, -7335.66, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12652.55, -7334.26, 12654.07, -7334.78, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04],
			[12653.77, -7335.66, 12655.28, -7336.18, 1.72, 1, 0.04, 0.05, 0.05, 0.05, 0.05], [12654.07, -7334.78, 12655.58, -7335.3, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04], [12655.28, -7336.18, 12656.79, -7336.7, 1.72, 1, 0.05, 0.04, 0.04, 0.04, 0.04], [12655.58, -7335.3, 12657.09, -7335.82, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04],
			[12656.79, -7336.7, 12658.45, -7337.27, 1.72, 1, 0.04, 0.04, 0.04, 0.05, 0.05], [12657.09, -7335.82, 12658.75, -7336.39, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.05], [12658.45, -7337.27, 12660.33, -7337.94, 1.72, 1, 0.05, 0.06, 0.06, 0.07, 0.08], [12658.75, -7336.39, 12660.64, -7337.06, 0.16, 0, 0.05, 0.06, 0.06, 0.07, 0.07],
			[12660.33, -7337.94, 12662.22, -7338.6, 1.72, 1, 0.08, 0.08, 0.09, 0.1, 0.1], [12660.64, -7337.06, 12662.53, -7337.72, 0.16, 0, 0.08, 0.08, 0.09, 0.1, 0.1], [12662.22, -7338.6, 12663.73, -7339.13, 1.72, 1, 0.1, 0.11, 0.11, 0.12, 0.12], [12662.53, -7337.72, 12664.04, -7338.25, 0.16, 0, 0.1, 0.11, 0.11, 0.12, 0.12],
			[12663.73, -7339.13, 12665.62, -7339.79, 1.72, 1, 0.13, 0.13, 0.14, 0.14, 0.14], [12664.04, -7338.25, 12665.92, -7338.91, 0.16, 0, 0.13, 0.13, 0.14, 0.14, 0.14], [12665.62, -7339.79, 12667.51, -7340.43, 1.72, 1, 0.14, 0.14, 0.14, 0.14, 0.14], [12665.92, -7338.91, 12667.81, -7339.55, 0.16, 0, 0.14, 0.14, 0.14, 0.14, 0.14],
			[12667.51, -7340.43, 12669.03, -7340.94, 1.72, 1, 0.14, 0.14, 0.14, 0.14, 0.14], [12667.81, -7339.55, 12669.33, -7340.06, 0.16, 0, 0.14, 0.14, 0.14, 0.14, 0.14], [12669.03, -7340.94, 12670.93, -7341.58, 1.72, 1, 0.14, 0.14, 0.14, 0.13, 0.12], [12669.33, -7340.06, 12671.22, -7340.7, 0.16, 0, 0.14, 0.14, 0.14, 0.13, 0.13],
			[12670.93, -7341.58, 12672.65, -7342.17, 1.72, 1, 0.12, 0.12, 0.12, 0.11, 0.11], [12671.22, -7340.7, 12672.95, -7341.3, 0.16, 0, 0.12, 0.12, 0.12, 0.12, 0.11], [12672.65, -7342.17, 12674.53, -7342.84, 1.72, 1, 0.11, 0.11, 0.11, 0.1, 0.1], [12672.95, -7341.3, 12674.84, -7341.96, 0.16, 0, 0.11, 0.11, 0.11, 0.1, 0.1],
			[12674.53, -7342.84, 12676.42, -7343.5, 1.72, 1, 0.1, 0.1, 0.11, 0.11, 0.12], [12674.84, -7341.96, 12676.73, -7342.62, 0.16, 0, 0.1, 0.11, 0.11, 0.12, 0.12], [12676.42, -7343.5, 12677.93, -7344.03, 1.72, 1, 0.12, 0.12, 0.13, 0.13, 0.14], [12676.73, -7342.62, 12678.24, -7343.16, 0.16, 0, 0.12, 0.13, 0.13, 0.14, 0.14],
			[12677.93, -7344.03, 12678.88, -7344.42, 1.72, 1, 0.14, 0.14, 0.14, 0.14, 0.14], [12678.24, -7343.16, 12679.32, -7343.6, 0.16, 0, 0.14, 0.14, 0.14, 0.14, 0.14], [12678.88, -7344.42, 12680.3, -7345.17, 1.72, 1, 0.14, 0.14, 0.14, 0.14, 0.14], [12679.32, -7343.6, 12680.73, -7344.35, 0.16, 0, 0.14, 0.14, 0.14, 0.14, 0.14],
			[12680.3, -7345.17, 12681.71, -7345.92, 1.72, 1, 0.14, 0.14, 0.14, 0.14, 0.14], [12680.73, -7344.35, 12682.15, -7345.1, 0.16, 0, 0.14, 0.14, 0.14, 0.14, 0.14], [12687.63, -7349.11, 12689.42, -7350.08, 1.72, 1, 0.14, 0.14, 0.14, 0.14, 0.14], [12688.08, -7348.29, 12689.85, -7349.25, 0.16, 0, 0.14, 0.14, 0.14, 0.14, 0.14],
			[12689.42, -7350.08, 12690.84, -7350.81, 1.72, 1, 0.14, 0.14, 0.14, 0.14, 0.14], [12689.85, -7349.25, 12691.27, -7349.98, 0.16, 0, 0.14, 0.14, 0.14, 0.14, 0.14], [12690.84, -7350.81, 12692.27, -7351.54, 1.72, 1, 0.14, 0.13, 0.13, 0.13, 0.12], [12691.27, -7349.98, 12692.69, -7350.72, 0.16, 0, 0.14, 0.14, 0.13, 0.13, 0.13],
			[12692.27, -7351.54, 12693.69, -7352.28, 1.72, 1, 0.12, 0.12, 0.12, 0.11, 0.11], [12692.69, -7350.72, 12694.11, -7351.45, 0.16, 0, 0.12, 0.12, 0.12, 0.11, 0.11], [12693.69, -7352.28, 12695.32, -7353.12, 1.72, 1, 0.11, 0.1, 0.1, 0.1, 0.1], [12694.11, -7351.45, 12695.76, -7352.3, 0.16, 0, 0.11, 0.11, 0.1, 0.11, 0.11],
			[12695.32, -7353.12, 12697.07, -7354.07, 1.72, 1, 0.11, 0.1, 0.1, 0.1, 0.09], [12695.76, -7352.3, 12697.52, -7353.25, 0.16, 0, 0.11, 0.11, 0.1, 0.1, 0.1], [12697.07, -7354.07, 12698.83, -7355.03, 1.72, 1, 0.09, 0.09, 0.09, 0.08, 0.08], [12697.52, -7353.25, 12699.27, -7354.21, 0.16, 0, 0.1, 0.09, 0.09, 0.09, 0.08],
			[12698.83, -7355.03, 12700.59, -7355.98, 1.72, 1, 0.08, 0.07, 0.07, 0.06, 0.05], [12699.27, -7354.21, 12701.03, -7355.16, 0.16, 0, 0.08, 0.07, 0.07, 0.06, 0.05], [12700.59, -7355.98, 12702.27, -7356.89, 1.72, 1, 0.05, 0.04, 0.04, 0.04, 0.04], [12701.03, -7355.16, 12702.71, -7356.07, 0.16, 0, 0.05, 0.04, 0.04, 0.04, 0.04],
			[12702.27, -7356.89, 12703.68, -7357.65, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12702.71, -7356.07, 12704.12, -7356.84, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04], [12703.68, -7357.65, 12705.43, -7358.61, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12704.12, -7356.84, 12705.88, -7357.79, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04],
			[12705.43, -7358.61, 12707.22, -7359.58, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12705.88, -7357.79, 12707.65, -7358.75, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04], [12707.22, -7359.58, 12708.64, -7360.31, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12707.65, -7358.75, 12709.07, -7359.48, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04],
			[12708.64, -7360.31, 12710.07, -7361.04, 1.72, 1, 0.04, 0.04, 0.05, 0.05, 0.05], [12709.07, -7359.48, 12710.49, -7360.22, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04], [12710.07, -7361.04, 12711.49, -7361.78, 1.72, 1, 0.05, 0.04, 0.04, 0.04, 0.04], [12710.49, -7360.22, 12711.91, -7360.95, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04],
			[12711.49, -7361.78, 12713.12, -7362.62, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12711.91, -7360.95, 12713.56, -7361.8, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04], [12713.12, -7362.62, 12714.52, -7363.38, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12713.56, -7361.8, 12714.97, -7362.56, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04],
			[12714.52, -7363.38, 12715.93, -7364.14, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12714.97, -7362.56, 12716.37, -7363.33, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04], [12715.93, -7364.14, 12717.33, -7364.91, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12716.37, -7363.33, 12717.78, -7364.09, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04],
			[12717.33, -7364.91, 12719.27, -7365.95, 1.72, 1, 0.04, 0, 0.01, 0.01, 0.01], [12717.78, -7364.09, 12719.67, -7365.11, 0.16, 0, 0.04, 0, 0, 0, 0], [12719.27, -7365.95, 12720.71, -7366.64, 1.72, 1, 0.01, 0.01, 0.02, 0.02, 0.02], [12719.67, -7365.11, 12721.11, -7365.81, 0.16, 0, 0, 0, 0, 0, 0],
			[12720.71, -7366.64, 12722.51, -7367.51, 1.72, 1, 0.01, 0.04, 0.04, 0.04, 0.04], [12721.11, -7365.81, 12722.91, -7366.68, 0.16, 0, 0, 0.04, 0.04, 0.04, 0.04], [12722.51, -7367.51, 12724.31, -7368.38, 1.72, 1, 0.04, 0.04, 0.04, 0.04, 0.04], [12722.91, -7366.68, 12724.71, -7367.55, 0.16, 0, 0.04, 0.04, 0.04, 0.04, 0.04],
			[12724.31, -7368.38, 12725.95, -7369.18, 1.72, 1, 0.04, 0.04, 0.04, 0.05, 0.05], [12724.71, -7367.55, 12726.36, -7368.35, 0.16, 0, 0.04, 0.04, 0.04, 0.05, 0.05], [12725.95, -7369.18, 12727.39, -7369.89, 1.72, 1, 0.05, 0.06, 0.06, 0.07, 0.07], [12726.36, -7368.35, 12727.8, -7369.05, 0.16, 0, 0.05, 0.06, 0.06, 0.07, 0.07],
			[12727.39, -7369.89, 12729.18, -7370.77, 1.72, 1, 0.08, 0.09, 0.09, 0.1, 0.11], [12727.8, -7369.05, 12729.59, -7369.94, 0.16, 0, 0.08, 0.08, 0.09, 0.1, 0.1], [12729.18, -7370.77, 12730.62, -7371.48, 1.72, 1, 0.11, 0.11, 0.12, 0.11, 0.11], [12729.59, -7369.94, 12731.03, -7370.64, 0.16, 0, 0.11, 0.11, 0.11, 0.12, 0.12],
			[12730.62, -7371.48, 12732.17, -7372.25, 1.72, 1, 0.12, 0.12, 0.12, 0.11, 0.11], [12731.03, -7370.64, 12732.58, -7371.42, 0.16, 0, 0.12, 0.12, 0.12, 0.12, 0.11], [12732.17, -7372.25, 12733.6, -7372.96, 1.72, 1, 0.11, 0.11, 0.1, 0.1, 0.1], [12732.58, -7371.42, 12734.01, -7372.13, 0.16, 0, 0.11, 0.11, 0.1, 0.1, 0.1],
			[12733.6, -7372.96, 12735.03, -7373.68, 1.72, 1, 0.09, 0.09, 0.09, 0.09, 0.09], [12734.01, -7372.13, 12735.45, -7372.85, 0.16, 0, 0.1, 0.09, 0.09, 0.09, 0.09], [12735.03, -7373.68, 12736.82, -7374.57, 1.72, 1, 0.09, 0.09, 0.1, 0.1, 0.11], [12735.45, -7372.85, 12737.23, -7373.74, 0.16, 0, 0.09, 0.1, 0.1, 0.11, 0.11],
			[12736.82, -7374.57, 12738.57, -7375.44, 1.72, 1, 0.11, 0.11, 0.12, 0.12, 0.12], [12737.23, -7373.74, 12738.98, -7374.6, 0.16, 0, 0.11, 0.12, 0.12, 0.12, 0.13], [12738.57, -7375.44, 12740.0, -7376.14, 1.72, 1, 0.12, 0.13, 0.13, 0.14, 0.14], [12738.98, -7374.6, 12740.41, -7375.31, 0.16, 0, 0.13, 0.13, 0.14, 0.14, 0.13],
			[12740.0, -7376.14, 12741.8, -7377.02, 1.72, 1, 0.13, 0.13, 0.12, 0.12, 0.11], [12740.41, -7375.31, 12742.21, -7376.19, 0.16, 0, 0.13, 0.13, 0.13, 0.12, 0.12], [12741.8, -7377.02, 12743.43, -7377.82, 1.72, 1, 0.11, 0.11, 0.11, 0.1, 0.1], [12742.21, -7376.19, 12743.83, -7376.98, 0.16, 0, 0.11, 0.11, 0.11, 0.1, 0.1],
			[12743.43, -7377.82, 12744.87, -7378.52, 1.72, 1, 0.1, 0.09, 0.09, 0.09, 0.09], [12743.83, -7376.98, 12745.27, -7377.68, 0.16, 0, 0.1, 0.1, 0.09, 0.09, 0.09], [12744.87, -7378.52, 12746.31, -7379.21, 1.72, 1, 0.09, 0.09, 0.1, 0.1, 0.1], [12745.27, -7377.68, 12746.71, -7378.38, 0.16, 0, 0.09, 0.1, 0.1, 0.1, 0.11],
			[12746.31, -7379.21, 12748.11, -7380.08, 1.72, 1, 0.1, 0.11, 0.11, 0.12, 0.12], [12746.71, -7378.38, 12748.51, -7379.25, 0.16, 0, 0.11, 0.11, 0.12, 0.12, 0.12], [12748.11, -7380.08, 12748.99, -7380.57, 1.72, 1, 0.12, 0.12, 0.13, 0.13, 0.13], [12748.51, -7379.25, 12749.51, -7379.8, 0.16, 0, 0.13, 0.13, 0.13, 0.13, 0.13],
			[12748.99, -7380.57, 12750.65, -7381.68, 1.72, 1, 0.13, 0.14, 0.14, 0.14, 0.14], [12749.51, -7379.8, 12751.17, -7380.91, 0.16, 0, 0.13, 0.14, 0.14, 0.14, 0.14], [12750.65, -7381.68, 12752.31, -7382.8, 1.72, 1, 0.14, 0.14, 0.14, 0.14, 0.14], [12751.17, -7380.91, 12752.83, -7382.03, 0.16, 0, 0.14, 0.14, 0.14, 0.14, 0.14],
			[12752.31, -7382.8, 12753.64, -7383.69, 1.72, 1, 0.14, 0.14, 0.14, 0.14, 0.14], [12752.83, -7382.03, 12754.16, -7382.92, 0.16, 0, 0.14, 0.14, 0.14, 0.14, 0.14], [12753.64, -7383.69, 12755.06, -7384.64, 1.72, 1, 0.14, 0.14, 0.14, 0.14, 0.14], [12754.16, -7382.92, 12755.58, -7383.87, 0.16, 0, 0.14, 0.14, 0.14, 0.14, 0.14],
			[12755.06, -7384.64, 12756.72, -7385.76, 1.72, 1, 0.14, 0.14, 0.14, 0.14, 0.14], [12755.58, -7383.87, 12757.24, -7384.99, 0.16, 0, 0.14, 0.14, 0.14, 0.14, 0.14], [12756.72, -7385.76, 12758.38, -7386.88, 1.72, 1, 0.14, 0.13, 0.13, 0.12, 0.12], [12757.24, -7384.99, 12758.9, -7386.1, 0.16, 0, 0.14, 0.14, 0.13, 0.12, 0.12],
			[12754.1, -7394.9, 12772.6, -7404.7, 12.0, 1, 0.15, 0.14, 0.17, 0.09, 0.1], [12756.5, -7388.2, 12763.6, -7391.9, 2.0, 1, 0.12, 0.08, 0, 0.02, 0.08],
		],
		"points": [
			["marker", 12643.36, -7319.62, 0.0], ["marker", 12658.71, -7324.93, 0.0], ["marker", 12673.93, -7330.19, 0.0], ["marker", 12689.72, -7336.87, 0.0],
			["marker", 12704.08, -7344.51, 0.0], ["marker", 12718.3, -7352.07, 0.0], ["pole", 12620.35, -7310.92, 1.8884], ["pole", 12651.91, -7321.73, 1.9093],
			["pole", 12684.04, -7332.95, 2.0568], ["pole", 12713.34, -7348.61, 2.0476], ["pole", 12747.93, -7381.42, 2.1624], ["pole", 12782.77, -7408.48, 2.4066],
			["pyramid", 12899.45, -7406.92, 0.9791], ["pyramid", 12901.77, -7405.35, 0.9791], ["pyramid", 12904.1, -7403.79, 0.9791], ["pyramid", 12906.55, -7402.15, 0.979],
			["pyramid", 12908.87, -7400.58, 0.979], ["pyramid", 12911.2, -7399.02, 0.979], ["pyramid", 12913.68, -7397.31, 0.9678], ["pyramid", 12915.99, -7395.72, 0.9678],
			["pyramid", 12918.08, -7394.29, 0.9791], ["pyramid", 12920.41, -7392.73, 0.9791], ["pyramid", 12922.73, -7391.17, 0.9791], ["pyramid", 12925.18, -7389.52, 0.979],
			["pyramid", 12927.5, -7387.96, 0.979], ["pyramid", 12930.04, -7386.25, 0.96], ["pyramid", 12932.33, -7384.64, 0.96], ["pyramid", 12934.63, -7383.03, 0.96],
			["pyramid", 12936.95, -7381.45, 0.9791], ["pyramid", 12939.27, -7379.88, 0.9791], ["pyramid", 12941.59, -7378.32, 0.9791], ["pyramid", 12944.04, -7376.68, 0.979],
			["pyramid", 12967.34, -7550.34, 2.5263], ["pyramid", 12968.95, -7552.63, 2.5263], ["pyramid", 12970.57, -7554.92, 2.5263], ["pyramid", 12972.15, -7557.2, 2.5379],
			["pyramid", 12973.74, -7559.5, 2.5379], ["pyramid", 12975.18, -7561.57, 2.5179], ["pyramid", 12976.82, -7563.84, 2.5179], ["pyramid", 12978.45, -7566.12, 2.5179],
			["pyramid", 12980.02, -7568.37, 2.5379], ["pyramid", 12981.61, -7570.67, 2.5379], ["pillar_box", 12826.66, -7172.72, 2.4228], ["bench", 12741.78, -7381.07, 0.6741],
			["bench", 12744.13, -7382.94, 0.6741], ["bench", 12748.03, -7386.06, 0.6741], ["bench", 12750.53, -7388.06, 0.6741], ["post_sign", 12753.28, -7391.03, 0.6741],
		],
		"wires": [
			[12620.35, -7310.92, 12651.91, -7321.73], [12651.91, -7321.73, 12684.04, -7332.95], [12684.04, -7332.95, 12713.34, -7348.61], [12713.34, -7348.61, 12747.93, -7381.42],
			[12747.93, -7381.42, 12782.77, -7408.48],
		],
		"chains": [
			[12899.45, -7406.92, 12901.77, -7405.35], [12901.77, -7405.35, 12904.1, -7403.79], [12904.1, -7403.79, 12906.55, -7402.15], [12906.55, -7402.15, 12908.87, -7400.58],
			[12908.87, -7400.58, 12911.2, -7399.02], [12911.2, -7399.02, 12913.68, -7397.31], [12913.68, -7397.31, 12915.99, -7395.72], [12915.99, -7395.72, 12918.08, -7394.29],
			[12918.08, -7394.29, 12920.41, -7392.73], [12920.41, -7392.73, 12922.73, -7391.17], [12922.73, -7391.17, 12925.18, -7389.52], [12925.18, -7389.52, 12927.5, -7387.96],
			[12927.5, -7387.96, 12930.04, -7386.25], [12930.04, -7386.25, 12932.33, -7384.64], [12932.33, -7384.64, 12934.63, -7383.03], [12934.63, -7383.03, 12936.95, -7381.45],
			[12936.95, -7381.45, 12939.27, -7379.88], [12939.27, -7379.88, 12941.59, -7378.32], [12941.59, -7378.32, 12944.04, -7376.68],
		],
		"plates": [
			["DOGGETTS ROW", 12731.9, -7357.0, -2.6847], ["HIGH STREET", 12605.45, -7320.85, 0.33], ["CHAPEL ROAD", 12738.2, -7259.6, -0.3462], ["CHAPEL ROAD", 12851.3, -7171.5, -0.7557],
		],
	},
	"13_-8": {
		"models": [
			["wing", 13000.22, -7549.89, 11.6, -2.2337, 0.7, 1.0, 1.1, 0, 0], ["pair10", 13075.05, -7696.43, 9.6, -2.2876, 0.827, 0.92, 1.179, 0, 2], ["pair10", 13068.46, -7689.1, 9.6, -2.2724, 0.788, 0.92, 1.179, 0, 0], ["wing", 13065.35, -7684.4, 9.6, -2.2724, 0.75, 1.0, 1.567, 0, 0],
			["beach_house", 13050.86, -7720.78, 9.4, -1.8314, 1.0, 1.0, 1.0, 0, 0], ["bung_w", 13043.83, -7694.41, 9.3, -1.7825, 0.954, 0.955, 0.694, 5, 0], ["wing", 13047.58, -7690.34, 9.3, -1.7825, 1.45, 1.0, 1.167, 5, 0], ["blue_house", 13035.98, -7662.95, 10.2, 2.8943, 1.0, 0.932, 1.0, 10, 1],
			["wing", 13041.28, -7662.9, 10.2, 2.8943, 0.7, 1.0, 2.1, 10, 1], ["tile_hung", 13042.4, -7675.36, 9.7, 2.9282, 1.008, 0.92, 1.356, 5, 0], ["wing", 13050.06, -7673.19, 9.7, 2.9282, 0.95, 1.0, 1.533, 5, 0], ["bung_g", 13014.51, -7539.34, 12.0, -0.9012, 0.827, 1.0, 1.013, 6, 0],
			["pair10", 13066.88, -7024.02, 9.9, -2.2889, 1.077, 0.92, 0.782, 5, 0], ["wing0", 13070.14, -7030.26, 9.9, -2.2889, 0.625, 1.0, 0.933, 5, 0], ["gable_end", 13064.5, -7031.79, 10.1, -2.2948, 0.994, 0.92, 1.0, 5, 0], ["gable_front", 13042.67, -7027.2, 10.4, 1.2702, 1.15, 0.92, 0.864, 6, 0],
			["timber_gable", 13033.33, -7051.82, 10.8, 2.542, 1.0, 0.92, 1.0, 0, 0], ["wing", 13033.14, -7046.14, 10.8, 2.542, 1.6, 1.0, 1.1, 0, 0], ["panel13", 13001.26, -7082.83, 11.3, -0.0497, 1.131, 1.023, 1.205, 5, 0], ["panel13", 13015.94, -7082.1, 11.3, -0.0497, 1.131, 1.023, 1.205, 5, 0],
			["wing0", 13021.55, -7074.01, 11.3, -0.0497, 0.675, 1.0, 2.067, 5, 0], ["garage", 13023.07, -7093.63, 11.5, 1.5158, 0.908, 1.0, 0.96, 5, 0], ["garage", 13023.22, -7096.35, 11.5, 1.5158, 0.908, 1.0, 0.96, 5, 0], ["garage", 13023.37, -7099.07, 11.5, 1.5158, 0.908, 1.0, 0.96, 5, 0],
			["garage", 13023.52, -7101.79, 11.5, 1.5158, 0.908, 1.0, 0.96, 5, 0], ["bung_g2", 13080.5, -7113.11, 11.0, -0.1597, 1.007, 0.92, 1.224, 0, 1], ["garage", 13029.86, -7649.94, 10.3, -0.2934, 0.844, 1.0, 1.04, 0, 0], ["garage", 13032.28, -7649.21, 10.3, -0.2934, 0.844, 1.0, 1.04, 0, 0],
			["garage", 13034.71, -7648.48, 10.3, -0.2934, 0.844, 1.0, 1.04, 0, 0], ["garage", 13057.25, -7722.78, 9.5, -0.6541, 0.942, 1.0, 0.84, 5, 0], ["garage", 13059.49, -7721.06, 9.5, -0.6541, 0.942, 1.0, 0.84, 5, 0], ["garage", 13061.73, -7719.34, 9.5, -0.6541, 0.942, 1.0, 0.84, 5, 0],
			["garage", 13063.97, -7717.62, 9.5, -0.6541, 0.942, 1.0, 0.84, 5, 0], ["garage", 13029.1, -7071.12, 11.0, -0.1419, 0.95, 1.0, 0.88, 1, 0], ["garage", 13031.92, -7070.72, 11.0, -0.1419, 0.95, 1.0, 0.88, 1, 0], ["pair10", 13060.08, -7004.01, 9.6, -2.2764, 1.221, 0.92, 1.013, 0, 3],
		],
		"boxes": [
			[13002.55, -7524.28, -2.5232, 18.7, 14.3, 10.9, 14.7], [13000.22, -7549.89, -2.2337, 2.8, 3.3, 11.0, 14.2], [13075.05, -7696.43, -2.2876, 8.6, 9.2, 9.0, 13.92], [13068.46, -7689.1, -2.2724, 8.2, 9.2, 9.0, 13.92],
			[13065.35, -7684.4, -2.2724, 3.0, 4.7, 9.0, 12.2], [13050.34, -7718.85, -1.8314, 9.0, 5.6, 8.8, 14.0], [13052.02, -7725.13, -1.8314, 4.0, 5.6, 8.8, 12.2], [13043.83, -7694.41, -1.7825, 12.4, 5.55, 8.7, 11.78],
			[13047.58, -7690.34, -1.7825, 5.8, 3.5, 8.7, 11.9], [13035.98, -7662.95, 2.8943, 7.5, 8.8, 9.6, 14.58], [13041.28, -7662.9, 2.8943, 2.8, 6.3, 9.6, 12.8], [13042.4, -7675.36, 2.9282, 12.1, 12.2, 9.1, 14.02],
			[13050.06, -7673.19, 2.9282, 3.8, 4.6, 9.1, 12.3], [13014.51, -7539.34, -0.9012, 9.1, 7.7, 11.4, 14.6], [13066.88, -7024.02, -2.2889, 11.2, 6.1, 9.3, 14.22], [13070.14, -7030.26, -2.2889, 2.5, 2.8, 9.3, 12.5],
			[13064.5, -7031.79, -2.2948, 8.75, 6.0, 9.5, 14.42], [13042.67, -7027.2, 1.2702, 9.2, 9.5, 9.8, 14.72], [13033.33, -7051.82, 2.542, 9.5, 6.3, 10.2, 15.12], [13033.14, -7046.14, 2.542, 6.4, 3.3, 10.2, 13.4],
			[13008.6, -7082.46, -0.0497, 29.4, 9.4, 10.7, 16.11], [13021.55, -7074.01, -0.0497, 2.7, 6.2, 10.7, 13.9], [13023.3, -7097.71, 1.5158, 10.9, 4.8, 10.9, 13.9], [13080.5, -7113.11, -0.1597, 15.1, 9.3, 10.4, 13.39],
			[13032.28, -7649.21, -0.2934, 7.6, 5.2, 9.7, 12.7], [13060.61, -7720.2, -0.6541, 11.3, 4.2, 8.9, 11.9], [13030.51, -7070.92, -0.1419, 5.7, 4.4, 10.4, 13.4], [13060.08, -7004.01, -2.2764, 12.7, 7.9, 9.0, 13.92],
		],
		"fences": [
		],
		"props": [
			["picket", 13061.3, -7700.84, 13059.4, -7699.83], ["picket", 13059.4, -7699.83, 13058.33, -7699.49], ["hedge", 13043.89, -7058.41, 13041.3, -7058.73], ["hedge", 13041.3, -7058.73, 13037.62, -7058.09],
		],
		"paves": [
			[13071.87, -7700.24, 13067.27, -7704.25, 1.05, 0, 0.07, 0.07, 0.05, 0.01, 0.01], [13070.84, -7699.06, 13065.94, -7703.33, 1.05, 0, 0.07, 0.08, 0.05, 0.04, 0.08], [13067.38, -7695.09, 13060.82, -7700.8, 2.8, 1, 0.07, 0.09, 0.06, 0.05, 0.11], [13065.2, -7692.83, 13057.18, -7699.61, 1.05, 0, 0.07, 0.09, 0.09, 0.11, 0.11],
			[13064.24, -7691.69, 13054.69, -7699.76, 1.05, 0, 0.05, 0.09, 0.09, 0.07, 0.06], [13068.5, -7696.73, 13062.62, -7701.7, 2.8, 1, 0.08, 0.09, 0.04, 0.07, 0.08], [13066.09, -7038.57, 13061.67, -7042.48, 2.8, 1, 0.18, 0.18, 0.21, 0.22, 0.22], [13046.68, -7023.07, 13048.3, -7022.56, 1.05, 0, 0.13, 0.14, 0.16, 0.18, 0.18],
			[13034.5, -7055.2, 13036.25, -7057.76, 1.05, 0, 0.13, 0.18, 0.22, 0.22, 0.2], [13040.65, -7051.0, 13045.44, -7058.02, 2.8, 2, 0.01, 0.05, 0.07, 0.17, 0.24], [13007.51, -7077.51, 13006.74, -7062.03, 1.05, 0, 0, 0, 0, 0.18, 0.22], [13009.2, -7077.43, 13008.45, -7062.35, 1.05, 0, 0, 0, 0, 0.18, 0.22],
			[13022.19, -7076.78, 13021.6, -7064.9, 1.05, 0, 0.07, 0.07, 0.09, 0.12, 0.13], [13024.78, -7076.65, 13024.22, -7065.37, 2.8, 2, 0.17, 0.21, 0.25, 0.22, 0.15], [13057.6, -7007.65, 13056.46, -7008.63, 1.05, 0, 0.17, 0.18, 0.19, 0.2, 0.2], [13062.1, -7012.94, 13058.22, -7016.24, 2.8, 2, 0.21, 0.17, 0.17, 0.21, 0.21],
		],
		"points": [
		],
		"wires": [
		],
		"chains": [
		],
		"plates": [
		],
	},
	"12_-7": {
		"models": [
			["shed", 12988.1, -6935.35, 8.4, -0.7378, 1.16, 1.0, 0.806, 4, 1], ["pair10", 12973.96, -6916.24, 8.2, -2.0989, 0.99, 1.035, 0.782, 1, 1], ["wing0", 12969.86, -6911.51, 8.2, -2.0989, 0.5, 1.0, 1.267, 1, 1], ["bung_g", 12965.53, -6912.28, 8.3, 1.124, 0.482, 1.064, 0.434, 0, 3],
			["two_gables", 12981.08, -6926.28, 8.2, -2.1066, 1.0, 1.014, 0.757, 5, 4], ["wing0", 12984.61, -6931.16, 8.2, -2.1066, 0.5, 1.0, 1.4, 5, 4], ["semi_c", 12985.58, -6974.69, 10.1, 0.4319, 1.14, 1.071, 1.176, 4, 3], ["pair10", 12964.74, -6942.13, 9.1, 1.8925, 0.865, 0.95, 1.179, 2, 1],
			["garage", 12968.53, -6878.71, 8.2, 1.6407, 1.111, 1.0, 0.9, 1, 1], ["garage", 12968.3, -6882.03, 8.2, 1.6407, 1.111, 1.0, 0.9, 1, 1], ["garage", 12968.06, -6885.36, 8.2, 1.6407, 1.111, 1.0, 0.9, 1, 1],
		],
		"boxes": [
			[12988.1, -6935.35, -0.7378, 5.8, 2.9, 7.8, 10.8], [12973.96, -6916.24, -2.0989, 10.3, 6.1, 7.6, 13.06], [12969.86, -6911.51, -2.0989, 2.0, 3.8, 7.6, 10.8], [12965.53, -6912.28, 1.124, 5.3, 3.3, 7.7, 11.07],
			[12981.08, -6926.28, -2.1066, 10.0, 5.3, 7.6, 12.97], [12984.61, -6931.16, -2.1066, 2.0, 4.2, 7.6, 10.8], [12985.58, -6974.69, 0.4319, 18.7, 8.7, 9.5, 15.13], [12964.74, -6942.13, 1.8925, 9.0, 9.2, 8.5, 13.56],
			[12968.3, -6882.03, 1.6407, 10.0, 4.5, 7.6, 10.6],
		],
		"fences": [
		],
		"props": [
			["garden_wall", 12987.58, -6954.47, 12989.1, -6955.17], ["garden_wall", 12989.1, -6955.17, 12991.27, -6956.39], ["garden_wall", 12991.27, -6956.39, 12993.53, -6957.43], ["garden_wall", 12993.53, -6957.43, 12995.71, -6958.65],
			["garden_wall", 12995.71, -6958.65, 12997.88, -6959.88], ["garden_wall", 12997.88, -6959.88, 12999.4, -6960.58], ["garden_wall", 12999.16, -6948.2, 12997.61, -6947.32], ["garden_wall", 12997.61, -6947.32, 12995.52, -6946.2],
			["garden_wall", 12995.52, -6946.2, 12993.68, -6945.32],
		],
		"paves": [
			[12980.9, -6967.41, 12987.13, -6953.88, 1.05, 0, 0, 0, 0, 0.06, 0.14], [12994.15, -6973.52, 12999.97, -6960.89, 1.05, 0, 0.1, 0.04, 0, 0, 0.19], [12977.44, -6965.82, 12982.84, -6954.1, 2.8, 1, 0, 0, 0.02, 0.17, 0.21], [12969.65, -6942.9, 12976.77, -6945.27, 1.05, 0, 0, 0, 0, 0.2, 0.25],
			[12969.13, -6944.46, 12975.11, -6946.45, 1.05, 0, 0, 0, 0, 0.25, 0.25], [12997.28, -6939.19, 12992.2, -6944.71, 2.8, 1, 0.22, 0.33, 0.29, 0.16, 0.23],
		],
		"points": [
		],
		"wires": [
		],
		"chains": [
		],
		"plates": [
		],
	},
	"13_-7": {
		"models": [
			["pair10f", 13054.26, -6980.85, 9.4, -2.2922, 0.933, 0.92, 1.141, 2, 1], ["wing", 13051.64, -6973.7, 9.4, -2.2922, 1.125, 1.0, 2.8, 2, 1], ["wing", 13056.8, -6987.14, 9.4, -2.2922, 0.775, 1.0, 2.733, 2, 1], ["wingd", 13051.44, -6987.33, 9.4, -2.2922, 0.875, 1.0, 1.3, 2, 1],
			["gable_front", 13044.82, -6968.16, 9.1, 2.4016, 0.9, 0.92, 1.045, 5, 0], ["wing", 13050.55, -6966.58, 9.1, 2.4016, 0.85, 1.0, 2.1, 5, 0], ["wing0", 13042.75, -6973.09, 9.1, 2.4016, 0.625, 1.0, 1.6, 5, 0], ["wing", 13045.56, -6961.19, 9.1, 2.4016, 0.825, 1.0, 0.733, 5, 0],
			["gable_front", 13058.03, -6993.74, 9.6, -2.2764, 0.7, 0.92, 0.755, 0, 3], ["wing", 13063.0, -6999.42, 9.6, -2.2764, 2.375, 1.0, 0.833, 0, 3], ["wing", 13062.88, -6995.19, 9.6, -2.2764, 0.725, 1.0, 0.933, 0, 3], ["gable_centre", 13005.34, -6940.63, 8.6, -2.3973, 0.99, 0.95, 1.051, 6, 0],
			["bung_end", 13031.44, -6961.58, 8.8, -2.225, 0.982, 0.933, 0.515, 11, 0], ["bung_end", 13026.36, -6954.96, 8.8, -2.225, 0.982, 0.933, 0.515, 11, 0], ["garage", 13000.0, -6925.97, 8.0, -0.7638, 1.078, 1.0, 0.56, 1, 1], ["garage", 13002.33, -6923.74, 8.0, -0.7638, 1.078, 1.0, 0.56, 1, 1],
			["garage", 13004.67, -6921.5, 8.0, -0.7638, 1.078, 1.0, 0.56, 1, 1], ["shed", 13000.38, -6933.21, 8.4, 2.415, 1.2, 1.0, 0.75, 4, 1], ["clay_cottage", 13021.01, -6980.32, 9.8, 0.9809, 0.967, 0.926, 1.03, 6, 3], ["panel10", 13014.75, -6948.3, 8.8, -2.3775, 0.98, 1.008, 1.051, 5, 0],
			["clay_cottage", 13024.92, -6986.92, 9.8, -0.5987, 1.033, 1.019, 0.924, 6, 3], ["clay_cottage", 13030.35, -6994.35, 9.9, 2.5462, 1.0, 0.981, 1.045, 6, 3], ["garage", 13017.52, -6924.57, 8.0, 2.4393, 0.833, 1.0, 0.92, 1, 1], ["garage", 13015.62, -6926.18, 8.0, 2.4393, 0.833, 1.0, 0.92, 1, 1],
		],
		"boxes": [
			[13054.26, -6980.85, -2.2922, 9.7, 8.9, 8.8, 13.72], [13051.64, -6973.7, -2.2922, 4.5, 8.4, 8.8, 12.0], [13056.8, -6987.14, -2.2922, 3.1, 8.2, 8.8, 12.0], [13051.44, -6987.33, -2.2922, 3.5, 3.9, 8.8, 12.0],
			[13044.82, -6968.16, 2.4016, 7.2, 11.5, 8.5, 13.42], [13050.55, -6966.58, 2.4016, 3.4, 6.3, 8.5, 11.7], [13042.75, -6973.09, 2.4016, 2.5, 4.8, 8.5, 11.7], [13045.56, -6961.19, 2.4016, 3.3, 2.2, 8.5, 11.7],
			[13058.03, -6993.74, -2.2764, 5.6, 8.3, 9.0, 13.92], [13063.0, -6999.42, -2.2764, 9.5, 2.5, 9.0, 12.2], [13062.88, -6995.19, -2.2764, 2.9, 2.8, 9.0, 12.2], [13005.34, -6940.63, -2.3973, 10.3, 8.2, 8.0, 13.06],
			[13028.9, -6958.27, -2.225, 16.7, 6.7, 8.2, 11.23], [13002.33, -6923.74, -0.7638, 9.7, 2.8, 7.4, 10.4], [13000.38, -6933.21, 2.415, 6.0, 2.7, 7.8, 10.8], [13021.01, -6980.32, 0.9809, 14.5, 6.8, 9.2, 12.02],
			[13014.75, -6948.3, -2.3775, 10.0, 8.2, 8.2, 13.54], [13024.92, -6986.92, -0.5987, 15.5, 6.1, 9.2, 12.25], [13030.35, -6994.35, 2.5462, 15.0, 6.9, 9.3, 12.25], [13016.57, -6925.37, 2.4393, 5.0, 4.6, 7.4, 10.4],
		],
		"fences": [
		],
		"props": [
			["garden_wall", 13003.91, -6950.67, 13001.81, -6949.55], ["garden_wall", 13001.81, -6949.55, 13000.39, -6948.79], ["picket", 13023.36, -6960.91, 13020.85, -6959.61], ["picket", 13020.85, -6959.61, 13018.34, -6958.31],
			["picket", 13018.34, -6958.31, 13015.83, -6957.01], ["hedge", 13026.26, -6975.49, 13028.32, -6976.77], ["hedge", 13028.32, -6976.77, 13030.4, -6978.08], ["hedge", 13012.64, -6955.35, 13010.61, -6954.24],
			["hedge", 13010.61, -6954.24, 13008.58, -6953.12], ["hedge", 13008.58, -6953.12, 13006.55, -6952.0], ["hedge", 13006.55, -6952.0, 13006.12, -6951.87],
		],
		"paves": [
			[13051.28, -6984.65, 13048.05, -6987.49, 1.05, 0, 0.19, 0.2, 0.19, 0.23, 0.22], [13050.11, -6983.32, 13047.48, -6985.63, 1.05, 0, 0.18, 0.18, 0.22, 0.27, 0.27], [13003.27, -6944.71, 12999.68, -6948.6, 1.05, 0, 0.31, 0.23, 0.11, 0.05, 0.01], [13023.12, -6976.81, 13025.69, -6975.09, 1.05, 0, 0.15, 0.14, 0.15, 0.15, 0.15],
			[13014.89, -6954.53, 13013.58, -6955.9, 1.05, 0, 0.21, 0.2, 0.22, 0.22, 0.22], [13008.52, -6948.42, 13005.41, -6951.67, 1.05, 0, 0.3, 0.28, 0.23, 0.2, 0.2],
		],
		"points": [
		],
		"wires": [
		],
		"chains": [
		],
		"plates": [
		],
	},
}
