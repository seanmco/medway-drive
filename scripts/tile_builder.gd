class_name TileBuilder
extends RefCounted
## Turns one tile of OpenStreetMap features into mesh arrays.
## Runs on worker threads, so nothing here may touch the scene tree.

enum { L_LAND, L_WATER, L_RAIL, L_PAVE, L_FOOT, L_MINOR, L_MAJOR, L_MARK }
## Height of each flat layer above the ground, so they stack without flicker.
const HouseKit = preload("res://scripts/house_kit.gd")
const TileBake = preload("res://scripts/tile_bake.gd")   # answers worked out beforehand (tools/ld_bake.gd)
const LAYER_Y: Array[float] = [0.010, 0.020, 0.024, 0.028, 0.032, 0.036, 0.042, 0.048]

## highway type: [width m, colour, is major road]
const ROAD := {
	"motorway": [15.0, "#2e3134", true], "motorway_link": [7.5, "#34373a", true],
	"trunk": [14.0, "#303336", true], "trunk_link": [7.0, "#34373a", true],
	"primary": [11.0, "#323538", true], "primary_link": [7.0, "#36393c", true],
	"secondary": [10.0, "#34373a", true], "secondary_link": [6.5, "#36393c", true],
	"tertiary": [8.5, "#36393c", false], "tertiary_link": [6.0, "#36393c", false],
	"unclassified": [6.5, "#383b3e", false], "residential": [6.5, "#383b3e", false],
	"living_street": [5.5, "#404246", false], "road": [6.0, "#383b3e", false],
	"service": [4.0, "#424447", false], "track": [3.2, "#7d6e52", false],
	"pedestrian": [5.0, "#a8a399", false], "busway": [6.0, "#383b3e", false],
	"kartway": [8.0, "#303234", false],      # the kart circuit (Duckmore Park): see _kartway(); no traffic, no pavement, no lamps
}
## road surfaces that are not asphalt
const SURFACE := {"paving_stones": "#837870", "sett": "#6e6760", "bricks": "#8a5548", "cobblestone": "#6f675e",
	"unhewn_cobblestone": "#6f675e", "concrete": "#8f8f8c", "concrete:plates": "#8f8f8c", "gravel": "#9b8f78",
	"compacted": "#8f8470", "fine_gravel": "#a39780", "dirt": "#7a6a52", "grass": "#6f8f4c", "ground": "#7a6a52"}
const FOOT := {"footway": 1.8, "path": 1.6, "cycleway": 2.0, "bridleway": 1.8, "steps": 1.6}
const LAND := {
	"grass": "#7c9e57", "meadow": "#84a35c", "village_green": "#7c9e57", "recreation_ground": "#76a253",
	"park": "#71a050", "garden": "#76a054", "grassland": "#86a35a", "common": "#82a058",
	"forest": "#466f33", "wood": "#466f33", "farmland": "#9aab63", "farmyard": "#9c9478",
	"residential": "#7f9866", "industrial": "#9e9b94", "commercial": "#a29e96", "retail": "#a39d94",
	"cemetery": "#749560", "allotments": "#879d56", "orchard": "#82a054", "vineyard": "#889f5a",
	"pitch": "#579a49", "golf_course": "#70a953", "playground": "#b0a181", "scrub": "#75884c",
	"heath": "#848252", "wetland": "#6f8a6b", "mud": "#7d7462", "beach": "#d2c7a0", "sand": "#d2c7a0",
	"nature_reserve": "#7e9c58", "construction": "#a08f74", "brownfield": "#9a917b", "landfill": "#928867",
	"quarry": "#a89e88", "railway": "#958f85", "military": "#8b8c74", "plant_nursery": "#7c9e57",
	"greenhouse_horticulture": "#b3bab2", "religious": "#7a985c", "education": "#8aa06e", "parking": "#5d5f61",
}
## trees per square metre for areas that get trees
const TREES := {"forest": 1.0 / 110.0, "wood": 1.0 / 110.0, "park": 1.0 / 450.0, "orchard": 1.0 / 90.0,
	"cemetery": 1.0 / 500.0, "residential": 1.0 / 700.0, "scrub": 1.0 / 280.0, "nature_reserve": 1.0 / 380.0,
	"garden": 1.0 / 380.0, "recreation_ground": 1.0 / 2500.0, "grass": 1.0 / 2000.0}
const BUILD_H := {"house": 7.0, "detached": 7.5, "semidetached_house": 7.5, "terrace": 8.0, "bungalow": 4.5,
	"garage": 2.8, "garages": 2.8, "shed": 2.5, "hut": 3.0, "roof": 4.0, "carport": 2.6, "apartments": 13.0,
	"flats": 13.0, "commercial": 10.0, "retail": 7.0, "office": 14.0, "industrial": 8.0, "warehouse": 9.0,
	"church": 15.0, "cathedral": 28.0, "castle": 22.0, "school": 8.0, "hospital": 14.0, "university": 14.0,
	"hotel": 16.0, "civic": 10.0, "public": 10.0, "train_station": 8.0, "barn": 7.0, "farm_auxiliary": 6.0,
	"greenhouse": 3.0, "static_caravan": 3.0, "houseboat": 3.0, "service": 4.0, "kiosk": 3.0}
## brick, then the render, pebbledash and painted fronts seen all over Medway
const BRICK := ["#8d4f3a", "#7e4533", "#985d44", "#a46f55", "#7c4e3e", "#c2b296", "#d4cbb9", "#ddd8cc", "#a19c93", "#b3ab9c",
	"#e6e2d6", "#cfc6b0", "#bdb5a5", "#e8e0c8"]
const SHED := ["#b2b6b9", "#9aa0a6", "#beb9b0", "#87929c", "#a99f8f"]
const ROOF := ["#3f4045", "#4f423e", "#6e3d2f", "#37393e", "#57504b"]

static func lin(h: String) -> Color:
	return Color(h).srgb_to_linear()

static func hs(n: float) -> float:
	var v := sin(n * 12.9898 + 78.233) * 43758.5453
	return v - floor(v)


## Height of a road's own profile `along` metres from its point i (negative: back towards the start),
## following the line's rises and falls; past either end it carries on at the end stretch's slope.
static func prof(p: PackedVector2Array, hts: PackedFloat32Array, i: int, along: float) -> float:
	var n := p.size()
	if n < 2 or hts.size() != n:
		return hts[i] if i < hts.size() else 0.0
	var j := i
	var left := absf(along)
	var step := 1 if along >= 0.0 else -1
	while true:
		var k := j + step
		if k < 0 or k >= n:
			# past the end: keep the slope of the last stretch
			var m := j - step
			var L0 := p[j].distance_to(p[m])
			if L0 < 0.01:
				return hts[j]
			return hts[j] + (hts[j] - hts[m]) / L0 * minf(left, 12.0)
		var L := p[j].distance_to(p[k])
		if left <= L:
			return hts[j] if L < 0.01 else lerpf(hts[j], hts[k], left / L)
		left -= L
		j = k
	return hts[i]


## Direction of a line at point i (average of the stretches either side).
static func line_dir(p: PackedVector2Array, i: int) -> Vector2:
	var d := p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]
	return d.normalized() if d.length() > 0.001 else Vector2.RIGHT


class Flat:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var y := 0.0
	var own := PackedInt32Array()   # per triangle: id of the road it belongs to, -1 for none
	var owner := -1

	func _init(h: float) -> void:
		y = h

	func tri(ax: float, az: float, bx: float, bz: float, cx: float, cz: float, col: Color, ha := 0.0, hb := 0.0, hc := 0.0) -> void:
		# Godot's front faces wind clockwise: keep every face pointing up.
		if (cz - az) * (bx - ax) - (cx - ax) * (bz - az) > 0.0:
			v.append(Vector3(ax, y + ha, az)); v.append(Vector3(bx, y + hb, bz)); v.append(Vector3(cx, y + hc, cz))
		else:
			v.append(Vector3(ax, y + ha, az)); v.append(Vector3(cx, y + hc, cz)); v.append(Vector3(bx, y + hb, bz))
		c.append(col); c.append(col); c.append(col)
		own.append(owner)

	func quad(a: Vector2, b: Vector2, d: Vector2, e: Vector2, col: Color, ha := 0.0, hb := 0.0, hd := 0.0, he := 0.0) -> void:
		tri(a.x, a.y, b.x, b.y, d.x, d.y, col, ha, hb, hd)
		tri(a.x, a.y, d.x, d.y, e.x, e.y, col, ha, hd, he)

	func disc(o: Vector2, r: float, col: Color, n: int, h := 0.0) -> void:
		for k in n:
			var a0 := TAU * k / n
			var a1 := TAU * (k + 1) / n
			tri(o.x, o.y, o.x + cos(a0) * r, o.y + sin(a0) * r, o.x + cos(a1) * r, o.y + sin(a1) * r, col, h, h, h)

	# Miter both sides at the same centreline vertex. A full-width
	# pavement under the asphalt can break through on a changing grade.
	# The pavement stands `rise` above the road, with a sloping kerbstone face that starts `inset` inside the road's edge.
	func verge(p:PackedVector2Array,width:float,ht:PackedFloat32Array,col:Color,kerb:=Color(-1,0,0),rise:=0.0,outer_only:=false,inset:=0.08) -> void:
		var last:=Vector2.ZERO
		for j in p.size():
			var d:=(p[mini(j+1,p.size()-1)]-p[maxi(j-1,0)]).normalized()
			var nrm:=Vector2(-d.y,d.x)
			if j>0:
				for side in [-1.0,1.0]:
					if outer_only and side>0: continue
					var x:Vector2=last*side
					var y1:Vector2=nrm*side
					var h:=width*0.5-inset
					var back:=width*0.5-0.08+2.08
					if rise<=0.0:
						quad(p[j-1]+x*h,p[j-1]+x*back,p[j]+y1*back,p[j]+y1*h,col,ht[j-1],ht[j-1],ht[j],ht[j])
						continue
					var k:=h+0.14
					quad(p[j-1]+x*h,p[j-1]+x*k,p[j]+y1*k,p[j]+y1*h,kerb,ht[j-1],ht[j-1]+rise,ht[j]+rise,ht[j])
					quad(p[j-1]+x*k,p[j-1]+x*back,p[j]+y1*back,p[j]+y1*k,col,ht[j-1]+rise,ht[j-1]+rise,ht[j]+rise,ht[j]+rise)
			last=nrm

	## hts: optional height of each point (bridges, ramps, tunnels)
	## wedges (with no joints): one triangle outside each bend, from the point to the two square ends beside it,
	## so a curved footway's outer edge is not a row of notches (2.0.1)
	func ribbon(p: PackedVector2Array, w: float, col: Color, joints: bool, hts := PackedFloat32Array(), wedges := false) -> void:
		var h := w * 0.5
		var has := hts.size() == p.size()
		if wedges and not joints:
			# (a closed ring has a bend where its last point meets its first, too)
			var np := p.size()
			var ring := np > 3 and p[0].distance_to(p[np - 1]) < 0.01
			for i in range(0 if ring else 1, np - 1):
				var d0 := p[i] - (p[i - 1] if i > 0 else p[np - 2])
				var d1 := p[i + 1] - p[i]
				if d0.length() < 0.01 or d1.length() < 0.01:
					continue
				d0 = d0.normalized()
				d1 = d1.normalized()
				var cr := d0.cross(d1)
				if absf(cr) < 0.02 or d0.dot(d1) < -0.2:
					continue   # straight on, or doubling back
				var sgn := -h if cr > 0.0 else h
				var hv := hts[i] if has else 0.0
				tri(p[i].x, p[i].y, p[i].x - d0.y * sgn, p[i].y + d0.x * sgn, p[i].x - d1.y * sgn, p[i].y + d1.x * sgn, col, hv, hv, hv)
		for i in p.size() - 1:
			var a := p[i]
			var b := p[i + 1]
			var d := b - a
			var L := d.length()
			if L < 0.01:
				continue
			var nrm := Vector2(-d.y, d.x) / L * h
			var ha := hts[i] if has else 0.0
			var hb := hts[i + 1] if has else 0.0
			quad(a + nrm, a - nrm, b - nrm, b + nrm, col, ha, ha, hb, hb)
		if joints:
			# Round joints. Any point within half a width of the centre line lies square to a stretch (its quad covers
			# it), in the wedge outside a bend, or round an end. So a bend gets a fan over its wedge, from one square end
			# to the next at the point's own height, whatever its angle (2.0.1: bends under 6 degrees had none, and an
			# eight-sided disc aligned to the map left notches at the kerb on the others: open slivers across the
			# carriageway, through which the sky showed, as the ground is not drawn under tarmac), and an end half a disc.
			var last := Vector2.ZERO
			for i in p.size():
				var d1 := Vector2.ZERO
				if i < p.size() - 1:
					d1 = p[i + 1] - p[i]
					if d1.length() < 0.01:
						continue
					d1 = d1.normalized()
				var hv := hts[i] if has else 0.0
				if last == Vector2.ZERO or d1 == Vector2.ZERO:
					# an end: from one side round to the other, following the line's own rise past it
					var out := -d1 if last == Vector2.ZERO else last
					if out == Vector2.ZERO:
						continue
					var seg := 8 if w > 9.0 else 6
					var a0 := Vector2(-out.y, out.x) * h
					for k in seg:
						var a1 := Vector2(-out.y, out.x).rotated(-PI * (k + 1) / seg) * h
						tri(p[i].x, p[i].y, p[i].x + a0.x, p[i].y + a0.y, p[i].x + a1.x, p[i].y + a1.y, col, hv, hv, hv)
						a0 = a1
					if d1 != Vector2.ZERO:
						last = d1
					continue
				var ang := last.angle_to(d1)
				if absf(ang) * h > 0.004:
					var side := -1.0 if ang > 0.0 else 1.0
					var a0 := Vector2(-last.y, last.x) * h * side
					var seg := ceili(absf(ang) / 0.25)
					for k in seg:
						var a1 := (Vector2(-d1.y, d1.x) * h * side) if k == seg - 1 else (Vector2(-last.y, last.x) * h * side).rotated(ang * (k + 1) / seg)
						tri(p[i].x, p[i].y, p[i].x + a0.x, p[i].y + a0.y, p[i].x + a1.x, p[i].y + a1.y, col, hv, hv, hv)
						a0 = a1
				last = d1
	func dashes(p: PackedVector2Array, off: float, w: float, dash: float, gap: float, col: Color, hts := PackedFloat32Array()) -> void:
		var period := dash + gap
		var h := w * 0.5
		var phase := 0.0
		var has := hts.size() == p.size()
		for i in p.size() - 1:
			var a := p[i]
			var d := p[i + 1] - a
			var L := d.length()
			if L < 0.01:
				continue
			var ha := hts[i] if has else 0.0
			var hb := hts[i + 1] if has else 0.0
			var u := d / L
			var nrm := Vector2(-u.y, u.x)
			var s := 0.0
			var guard := 0
			while s < L and guard < 4000:
				guard += 1
				var pos := fmod(phase + s, period)
				if pos < dash:
					var ln := minf(dash - pos, L - s)
					var p0 := a + u * s + nrm * off
					var p1 := p0 + u * ln
					var h0 := lerpf(ha, hb, s / L)
					var h1 := lerpf(ha, hb, (s + ln) / L)
					quad(p0 + nrm * h, p0 - nrm * h, p1 - nrm * h, p1 + nrm * h, col, h0, h0, h1, h1)
					s += maxf(ln, 0.001)
				else:
					s += period - pos
			phase = fmod(phase + L, period)
	func poly(ring: PackedVector2Array, col: Color, h := 0.0) -> void:
		var idx := Geometry2D.triangulate_polygon(ring)
		for i in range(0, idx.size(), 3):
			var a := ring[idx[i]]
			var b := ring[idx[i + 1]]
			var d := ring[idx[i + 2]]
			tri(a.x, a.y, b.x, b.y, d.x, d.y, col, h, h, h)


## A road or footway at ground level as the ground must meet it: its centre line and heights, the carriageway's
## half width and surface lift, and on each side the outer edge (the back of the pavement, or the carriageway edge
## where there is none) and the lift of the surface between the kerb and that edge.
class VergeLine:
	var p: PackedVector2Array
	var h: PackedFloat32Array
	var half := 0.0
	var outer := Vector2.ZERO     # x: side -1, y: side +1 (side +1 is along (-d.y, d.x) of the line's direction d)
	var y_in := 0.0
	var y_out := 0.0
	var masked := false           # the ground is not drawn under its carriageway (TileBuilder._asphalt_mask)
	var foot := false
	var name := ""
	var of := Vector2i.ZERO      # the tile whose own road or path it is (set by _verge_lines_near)

	static func make(pp: PackedVector2Array, hh: PackedFloat32Array, hf: float, o_l: float, o_r: float, yi: float, yo: float, m: bool, f: bool, nm: String) -> VergeLine:
		var l := VergeLine.new()
		l.p = pp
		l.h = hh.duplicate() if hh.size() == pp.size() else PackedFloat32Array()
		if l.h.is_empty():
			for q in pp:
				l.h.append(Terrain.height(q.x, q.y))
		l.half = hf
		l.outer = Vector2(o_l, o_r)
		l.y_in = yi
		l.y_out = yo
		l.masked = m
		l.foot = f
		l.name = nm
		return l

	## What Works.structure() builds along each stretch: 0 nothing (the ground must meet it), 1 an embankment,
	## 2 a cutting. Same rule as structure(), on the same raw ground heights.
	## Worked out once. A line shared between tiles (_bx_tile) has them from when it was made, before any other
	## thread can see it.
	var _kk := PackedInt32Array()
	func kinds() -> PackedInt32Array:
		if not _kk.is_empty():
			return _kk
		var out := PackedInt32Array()
		for i in p.size() - 1:
			var ra := h[i] - Terrain.height(p[i].x, p[i].y)
			var rb := h[i + 1] - Terrain.height(p[i + 1].x, p[i + 1].y)
			var hi := maxf(ra, rb)
			var lo := minf(ra, rb)
			out.append(1 if hi > 0.6 and lo > -0.3 else (2 if lo < -0.6 else 0))
		_kk = out
		return out


class Solid:
	# Decorative geometry shares a single vertex-colour surface, without
	# adding colliders at the kerb or on the sides of buildings.
	## street lamp heads: [position under the lantern, the lantern's facing axis] for the night glow and lights
	var heads := []
	func block(at:Vector2,across:Vector2,base:float,w:float,h:float,depth:float,col:Color) -> void:
		var o:=Vector3(at.x,base+h*0.5,at.y)
		var axes: Array[Vector3]=[Vector3(across.x,0,across.y)*w*0.5,Vector3.UP*h*0.5,Vector3(-across.y,0,across.x)*depth*0.5]
		for i in 3:
			var u:=axes[(i+1)%3]
			var v0:=axes[(i+2)%3]
			for side in [-1.0,1.0]:
				var a:Vector3=axes[i]*side
				var mid:=o+a
				tri(mid-u-v0,mid+u-v0,mid+u+v0,a.normalized(),col)
				tri(mid-u-v0,mid+u+v0,mid-u+v0,a.normalized(),col)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()

	func tri(a: Vector3, b: Vector3, d: Vector3, nn: Vector3, col: Color) -> void:
		if (d - a).cross(b - a).dot(nn) >= 0.0:
			v.append(a); v.append(b); v.append(d)
		else:
			v.append(a); v.append(d); v.append(b)
		n.append(nn); n.append(nn); n.append(nn)
		c.append(col); c.append(col); c.append(col)

	func tri_uv(a: Vector3, b: Vector3, d: Vector3, ua: Vector2, ub: Vector2, ud: Vector2, nn: Vector3, col: Color) -> void:
		if (d - a).cross(b - a).dot(nn) >= 0.0:
			v.append(a); v.append(b); v.append(d)
			uv.append(ua); uv.append(ub); uv.append(ud)
		else:
			v.append(a); v.append(d); v.append(b)
			uv.append(ua); uv.append(ud); uv.append(ub)
		n.append(nn); n.append(nn); n.append(nn)
		c.append(col); c.append(col); c.append(col)


## Main thread only: wrap triangle arrays in a mesh.
static func array_mesh(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, uv: PackedVector2Array, mat: Material) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	if not uv.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if mat:
		m.surface_set_material(0, mat)
	return m


## Bridges, embankments, cuttings and tunnels along a road or railway.
## Heights are absolute (metres above Ordnance Datum); the ground comes from the LIDAR terrain.
class Works:
	var bake: TileBake = null
	var conc := Solid.new()    # concrete and steel
	var earth := Solid.new()   # grassy embankment slopes
	var tube := Solid.new()    # tunnel lining
	var tube_floor := PackedFloat32Array()      # per triangle of it: the height of the tunnel's road there
	var glow := Solid.new()    # tunnel light strips
	var colli := Solid.new()   # extra collision faces (road surfaces, decks, parapets, walls)
	var cuts := PackedFloat32Array()    # open cuttings, ax az bx bz radius: the ground is cut away here
	var cut_h := PackedFloat32Array()   # the heights of the road or track at both ends of each
	var tubes := PackedFloat32Array()   # tunnels, ax az bx bz half ha hb
	var feet := []                      # [a, b, foot at a, foot at b, normal] of every retaining wall face that stands on the ground
	var back := Solid.new()             # what closes the open edge of the ground round a cutting (close_cuts)
	var tar := Flat.new(0.0)               # a second sheet just under the tarmac where roads meet (_tar_under)
	var with_tar := false               # fit_flat() is at the road layers: fill it
	var below := PackedFloat32Array()   # cuttings and tunnels: the car ignores the ground here
	var lamps := PackedVector3Array()
	const TOP := 5.6                    # tunnel ceiling height above the road
	var ceil_h := TOP                   # the same for the way being built: a low arch has its own (tag _c)
	var concrete := TileBuilder.lin("#a09d95")
	var dark := TileBuilder.lin("#77746d")
	var wall_col := TileBuilder.lin("#8a5a46")   # brick retaining wall where an embankment meets a lower road
	var grass := TileBuilder.lin("#6f8f4c")
	var steel := TileBuilder.lin("#a9adb1")
	var lining := TileBuilder.lin("#c9c6bb")
	var roof := TileBuilder.lin("#3c3e41")

	static func V(p: Vector2, h: float) -> Vector3:
		return Vector3(p.x, h, p.y)

	static func G(p: Vector2) -> float:
		return Terrain.height(p.x, p.y)

	var owner_car := false              # set while adding the faces of a road cars drive on
	var owner_id := 0
	var colli_car := PackedInt32Array()  # per collision triangle: road id + 1 if it is a car road's own driving surface, else 0
	var car_segs := PackedFloat32Array()   # ax az bx bz ha hb half id: lanes that must stay clear
	var car_grid := {}                     # 20 m cells -> segment indices
	var walk_own := {}                     # owner ids of streets for walkers (highway=pedestrian)
	var track_own := {}                    # owner ids of tracks
	var soft_own := {}                     # owner ids whose lanes leave a walkers' street whole: other walkers' streets, service roads, block paving
	# the same lanes precomputed for the hot lookups (in_lane, merged_height), SP floats each:
	# ax az dx dz 1/len² ha hb half id hmin hmax
	const SP := 11
	var sp := PackedFloat32Array()
	## and, for the loops over a cands() list, with what those would work out again for every point (doubles: the same results):
	## ax az dx dz 1/len² ha hb-ha half hmin-3 hmax+3 hmin+.04 hmax+.04 half² (half+BLEND)² hmin-.02 (half-.4)² hmin+.12 hmax+3.2 (half-.55)²
	const SR := 19
	var sr := PackedFloat64Array()
	# every lane including neighbours' roads further out: only for cutting buildings back, never for fitting surfaces
	var cut_segs := PackedFloat32Array()
	var cut_grid := {}
	var pier_q := []
	const BLEND := 3.0   # metres over which a road surface eases down to meet a lower crossing road

	## Height for a point of road `owner`'s driving surface where it overlaps another, lower road: the same as
	## that road inside its carriageway, easing back to its own height over BLEND metres outside it.
	## True if a building footprint overlaps a car road's carriageway at street level (not a road far
	## above it on a bridge or below it in a tunnel).
	func blocks_lane(ring: PackedVector2Array) -> bool:
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for q in ring:
			lo = lo.min(q)
			hi = hi.max(q)
		var g := Terrain.height((lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5)
		var seen := {}
		for cx in range(floori(lo.x / 20.0), floori(hi.x / 20.0) + 1):
			for cz in range(floori(lo.y / 20.0), floori(hi.y / 20.0) + 1):
				var k := Vector2i(cx, cz)
				if not cut_grid.has(k):
					continue
				for si in cut_grid[k]:
					if seen.has(si):
						continue
					seen[si] = true
					var o: int = si * 8
					var a := Vector2(cut_segs[o], cut_segs[o + 1])
					var b := Vector2(cut_segs[o + 2], cut_segs[o + 3])
					var y := (cut_segs[o + 4] + cut_segs[o + 5]) * 0.5
					# is the road at ground level where it is? (on a hillside the building's own ground level says nothing)
					var gm := (a + b) * 0.5
					if absf(y - Terrain.height(gm.x, gm.y)) > 3.0:
						continue
					var clear := cut_segs[o + 6] - 0.4   # a wall may overhang the kerb a little
					if clear <= 0.5:
						continue
					if Geometry2D.is_point_in_polygon(a, ring) or Geometry2D.is_point_in_polygon(b, ring) or Geometry2D.is_point_in_polygon((a + b) * 0.5, ring):
						return true
					var n := ring.size()
					for i in n:
						var c := ring[i]
						var d := ring[(i + 1) % n]
						var cp: PackedVector2Array = Geometry2D.get_closest_points_between_segments(a, b, c, d)
						if cp[0].distance_to(cp[1]) < clear:
							return true
		return false

	## The parts of a building footprint that are left once every car lane crossing it at ground level
	## is cut out with a little room to spare: a road that runs into a mall or shed gets an opening,
	## and the walls either side stay solid.
	func lane_cut(ring: PackedVector2Array) -> Array:
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for q in ring:
			lo = lo.min(q)
			hi = hi.max(q)
		var g := Terrain.height((lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5)
		var pieces: Array = [ring]
		var rects: Array = []
		var seen := {}
		for cx in range(floori(lo.x / 20.0), floori(hi.x / 20.0) + 1):
			for cz in range(floori(lo.y / 20.0), floori(hi.y / 20.0) + 1):
				var k := Vector2i(cx, cz)
				if not cut_grid.has(k):
					continue
				for si in cut_grid[k]:
					if seen.has(si):
						continue
					seen[si] = true
					var o: int = si * 8
					var a := Vector2(cut_segs[o], cut_segs[o + 1])
					var b := Vector2(cut_segs[o + 2], cut_segs[o + 3])
					var gm := (a + b) * 0.5
					if absf((cut_segs[o + 4] + cut_segs[o + 5]) * 0.5 - Terrain.height(gm.x, gm.y)) > 3.0 or a.distance_to(b) < 0.05:
						continue
					var half := cut_segs[o + 6] + 0.7
					var u := (b - a).normalized()
					var nrm := Vector2(-u.y, u.x) * half
					var rect := PackedVector2Array([a - u * half + nrm, b + u * half + nrm, b + u * half - nrm, a - u * half - nrm])
					if Geometry2D.is_polygon_clockwise(rect):
						rect.reverse()
					rects.append(rect)
		# Cut the road stretches out working inwards from the outline. A stretch wholly inside what is left would
		# only punch a hole (which a footprint cannot hold), so it waits until a neighbouring cut reaches it.
		var progress := true
		while progress and not rects.is_empty():
			progress = false
			var waiting: Array = []
			for rect in rects:
				var next: Array = []
				var holed := false
				for piece in pieces:
					var shape: PackedVector2Array = piece
					if Geometry2D.is_polygon_clockwise(shape):
						shape.reverse()
					var res := Geometry2D.clip_polygons(shape, rect)
					var hole := false
					for part in res:
						if Geometry2D.is_polygon_clockwise(part):
							hole = true
					if hole:
						holed = true
						next.append(shape)
					else:
						next.append_array(res)
				pieces = next
				if holed:
					waiting.append(rect)
				else:
					progress = true
			rects = waiting
		var out: Array = []
		for piece in pieces:
			var ar := absf(TileBuilder.area(piece))
			var per := 0.0
			for i in piece.size():
				per += piece[i].distance_to(piece[(i + 1) % piece.size()])
			# keep a piece only if it is a plausible building: not tiny, and not a thin strip left along a road
			var wid := 2.0 * ar / maxf(per, 0.01)       # about the width of a long thin piece
			var lng := per * 0.5 - wid
			# and by shape: a bent or ragged sliver (4πA/P² near 0) is a leftover however wide its widest part
			var compact := 4.0 * PI * ar / maxf(per * per, 0.01)
			# (the Pentagon in Chatham: the same three pieces as before the road heights of update 1, not its inside filled in)
			if compact < (0.145 if ring[0].distance_squared_to(Vector2(-396.7, 696.9)) < 0.1 else 0.08) or (compact < 0.15 and wid < 5.0):
				continue
			if ar > 14.0 and wid > 1.6 and not (wid < 3.5 and lng > 6.0 * wid):
				out.append(piece)
		return out

	## The lanes (other than `owner`'s) that could matter anywhere over a small triangle: their reach box plus
	## `pad` overlaps its outline and their heights come within 3.5 m of its own. The hot lookups then test
	## only these, and a triangle with none needs no testing at all. Same answers as the per-point cell lookup.
	func cands(a: Vector3, b: Vector3, c: Vector3, dy: float, owner: int, pad: float) -> PackedInt32Array:
		var out := PackedInt32Array()
		var lx := minf(a.x, minf(b.x, c.x))
		var hx := maxf(a.x, maxf(b.x, c.x))
		var lz := minf(a.z, minf(b.z, c.z))
		var hz := maxf(a.z, maxf(b.z, c.z))
		var ly := minf(a.y, minf(b.y, c.y)) + dy
		var hy := maxf(a.y, maxf(b.y, c.y)) + dy
		var fo := float(owner)
		for gx in range(floori(lx / 20.0), floori(hx / 20.0) + 1):
			for gz in range(floori(lz / 20.0), floori(hz / 20.0) + 1):
				var cell = car_grid.get(Vector2i(gx, gz))
				if cell == null:
					continue
				for si in cell:
					var o: int = si * SP
					if sp[o + 8] == fo or sp[o + 10] + 3.5 < ly or sp[o + 9] - 3.5 > hy:
						continue
					var r := sp[o + 7] + pad
					var ax := sp[o]
					var az := sp[o + 1]
					var bx := ax + sp[o + 2]
					var bz := az + sp[o + 3]
					if minf(ax, bx) - r > hx or maxf(ax, bx) + r < lx or minf(az, bz) - r > hz or maxf(az, bz) + r < lz:
						continue
					if not out.has(si):
						out.append(si)
		return out

	## Slip roads that climb away right beside a main road. Eased down to it until it was 2.5 m lower, and there no longer, the slip
	## had a wall of tarmac across its lane. Here it is let go bit by bit instead: from 0.1 m of difference to 1 m, all of it.
	const SLIPS: Array[Rect2] = [Rect2(-1295.0, 8343.0, 33.0, 37.0)]      # Chatham Road beside the A229

	## The height to ease a surface at height y down to at x, z, where the lower road there is at h.
	static func slip_height(x: float, z: float, h: float, y: float) -> float:
		for r in SLIPS:
			if r.has_point(Vector2(x, z)):
				return lerpf(h, y, smoothstep(0.1, 1.0, y - h))
		return h

	## Over a cands() list (which leaves the asking road's own lanes out).
	func merged_height(x: float, z: float, y: float, cl: PackedInt32Array) -> float:
		var best := y
		for si in cl:
			var o := si * SR
			# quick reject on height: every point of this stretch is above y, or far below it
			if sr[o + 10] >= y - 0.01 or sr[o + 11] < y - 2.5:
				continue
			var px := x - sr[o]
			var pz := z - sr[o + 1]
			var dx := sr[o + 2]
			var dz := sr[o + 3]
			var t := (px * dx + pz * dz) * sr[o + 4]
			if t < 0.0:
				t = 0.0
			elif t > 1.0:
				t = 1.0
			px -= dx * t
			pz -= dz * t
			var r2 := px * px + pz * pz
			if r2 > sr[o + 13]:
				continue
			var h := sr[o + 5] + sr[o + 6] * t + 0.04
			if h >= y - 0.01 or h < y - 2.5:
				continue
			h = slip_height(x, z, h, y)
			if r2 > sr[o + 12]:
				h = lerpf(h, y, smoothstep(0.0, 1.0, (sqrt(r2) - sr[o + 7]) / BLEND))
			if h < best:
				best = h
		return best

	## True if a point at x, z lies in a lane of the cands() list cl within 3 m of the height y0 (with cut), or if merged_height() at the
	## height y there is less than lim (which is below y).
	func _meets(x: float, z: float, y0: float, y: float, lim: float, cut: bool, cl: PackedInt32Array) -> bool:
		for si in cl:
			var o := si * SR
			var lane := cut and y0 > sr[o + 8] and y0 < sr[o + 9]
			var lower := sr[o + 10] < y - 0.01 and sr[o + 11] >= y - 2.5
			if not (lane or lower):
				continue
			var px := x - sr[o]
			var pz := z - sr[o + 1]
			var dx := sr[o + 2]
			var dz := sr[o + 3]
			var t := (px * dx + pz * dz) * sr[o + 4]
			if t < 0.0:
				t = 0.0
			elif t > 1.0:
				t = 1.0
			px -= dx * t
			pz -= dz * t
			var r2 := px * px + pz * pz
			if r2 > sr[o + 13]:
				continue
			var h := sr[o + 5] + sr[o + 6] * t
			if lane and r2 <= sr[o + 12] and y0 > h - 3.0 and y0 < h + 3.0:
				return true
			if lower:
				h += 0.04
				if h >= y - 0.01 or h < y - 2.5:
					continue
				h = slip_height(x, z, h, y)
				if r2 > sr[o + 12]:
					h = lerpf(h, y, smoothstep(0.0, 1.0, (sqrt(r2) - sr[o + 7]) / BLEND))
				if h < lim:
					return true
		return false

	## The lanes of the cands() list `list` that cands() finds for a triangle inside that list's own.
	func _cands_in(list: PackedInt32Array, a: Vector3, b: Vector3, c: Vector3, dy: float, pad: float) -> PackedInt32Array:
		var out := PackedInt32Array()
		var lx := minf(a.x, minf(b.x, c.x)) - pad
		var hx := maxf(a.x, maxf(b.x, c.x)) + pad
		var lz := minf(a.z, minf(b.z, c.z)) - pad
		var hz := maxf(a.z, maxf(b.z, c.z)) + pad
		var ly := minf(a.y, minf(b.y, c.y)) + dy - 3.5
		var hy := maxf(a.y, maxf(b.y, c.y)) + dy + 3.5
		for si in list:
			var o := si * SP
			if sp[o + 10] < ly or sp[o + 9] > hy:
				continue
			var r := sp[o + 7]
			var u := sp[o]
			var w := u + sp[o + 2]
			if (u > hx + r and w > hx + r) or (u < lx - r and w < lx - r):
				continue
			u = sp[o + 1]
			w = u + sp[o + 3]
			if (u > hz + r and w > hz + r) or (u < lz - r and w < lz - r):
				continue
			out.append(si)
		return out

	## Re-emit a driving-surface triangle in small pieces, each corner eased to meet lower crossing roads.
	## Split only where the eased surface bends: a piece whose edge midpoints and centre lie within 1 cm of
	## the flat plane through its corners is kept whole. Corner heights (ha, hb, hc) come from the parent.
	func merge_tri(a: Vector3, b: Vector3, c: Vector3, owner: int, out: PackedVector3Array, cl: PackedInt32Array) -> void:
		_merge(a, b, c, merged_height(a.x, a.z, a.y, cl), merged_height(b.x, b.z, b.y, cl), merged_height(c.x, c.z, c.y, cl), out, 0, cl)

	func _merge(a: Vector3, b: Vector3, c: Vector3, ha: float, hb: float, hc: float, out: PackedVector3Array, depth: int, cl: PackedInt32Array) -> void:
		if depth < 6 and maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) > 1.6:
			var ab := (a + b) * 0.5
			var bc := (b + c) * 0.5
			var ca := (c + a) * 0.5
			var m := (a + b + c) / 3.0
			var hab := merged_height(ab.x, ab.z, ab.y, cl)
			var hbc := merged_height(bc.x, bc.z, bc.y, cl)
			var hca := merged_height(ca.x, ca.z, ca.y, cl)
			if absf(hab - (ha + hb) * 0.5) > 0.01 or absf(hbc - (hb + hc) * 0.5) > 0.01 or absf(hca - (hc + ha) * 0.5) > 0.01 \
					or absf(merged_height(m.x, m.z, m.y, cl) - (ha + hb + hc) / 3.0) > 0.01:
				_merge(a, ab, ca, ha, hab, hca, out, depth + 1, cl)
				_merge(ab, b, bc, hab, hb, hbc, out, depth + 1, cl)
				_merge(ca, bc, c, hca, hbc, hc, out, depth + 1, cl)
				_merge(ab, bc, ca, hab, hbc, hca, out, depth + 1, cl)
				return
		out.append(Vector3(a.x, ha, a.z)); out.append(Vector3(b.x, hb, b.z)); out.append(Vector3(c.x, hc, c.z))

	## Fit a flat layer (pavement, footway, road surface, markings) to the roads around it: where a piece
	## lies over another road it is eased down to that road's level, and with `cut` (pavements, footways)
	## the part inside another road's carriageway is taken away, so no pavement shows on the tarmac.
	func fit_flat(fl: Flat, cut: bool) -> void:
		if car_segs.is_empty() or fl.v.is_empty():
			return
		var ov := PackedVector3Array()
		var oc := PackedColorArray()
		for ti in fl.v.size() / 3:
			var owner: int = fl.own[ti] if ti < fl.own.size() else -1
			if walk_own.has(owner):
				_fit_walk(fl.v[ti * 3], fl.v[ti * 3 + 1], fl.v[ti * 3 + 2], fl.c[ti * 3], owner, fl.y, ov, oc)
				continue
			var n0 := ov.size()
			_fit(fl.v[ti * 3], fl.v[ti * 3 + 1], fl.v[ti * 3 + 2], fl.c[ti * 3], owner, cut, fl.y, ov, oc, 0)
			if track_own.has(owner):
				_under_tarmac(ov, n0, owner, fl.y)
		fl.v = ov
		fl.c = oc

	## A walkers' street runs on to the middle of the road it meets, in the same layer as that road, and its
	## paving came up through the tarmac in shards (the Old High Street by the railway bridge, 2.0.1). Where it lies
	## in a tarmac road's lane it is cut away like a pavement; elsewhere it is only eased to the roads around it.
	func _fit_walk(a: Vector3, b: Vector3, c: Vector3, col: Color, owner: int, ly: float, ov: PackedVector3Array, oc: PackedColorArray, depth := 0) -> void:
		var all := cands(a, b, c, -ly, owner, BLEND)
		var hard := PackedInt32Array()
		for si in all:
			if not soft_own.has(int(sp[si * SP + 8])):
				hard.append(si)
		if hard.is_empty():
			_fit(a, b, c, col, owner, false, ly, ov, oc, 0)
			return
		if depth < 5 and maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) > 8.0:
			var ab := (a + b) * 0.5
			var bc := (b + c) * 0.5
			var ca := (c + a) * 0.5
			_fit_walk(a, ab, ca, col, owner, ly, ov, oc, depth + 1)
			_fit_walk(ab, b, bc, col, owner, ly, ov, oc, depth + 1)
			_fit_walk(ca, bc, c, col, owner, ly, ov, oc, depth + 1)
			_fit_walk(ab, bc, ca, col, owner, ly, ov, oc, depth + 1)
			return
		# cut first, with only the tarmac roads in the list, then ease the pieces that are left
		var cv := PackedVector3Array()
		var cc := PackedColorArray()
		_fit_fine(a, b, c, _samp(a, owner, true, ly, hard), _samp(b, owner, true, ly, hard), _samp(c, owner, true, ly, hard), col, owner, true, ly, cv, cc, 0, hard)
		for k in range(0, cv.size(), 3):
			_fit(cv[k], cv[k + 1], cv[k + 2], col, owner, false, ly, ov, oc, 0)

	## from: a cands() list of a triangle round this one, where there is one.
	func _fit(a: Vector3, b: Vector3, c: Vector3, col: Color, owner: int, cut: bool, ly: float, ov: PackedVector3Array, oc: PackedColorArray, depth: int, from = null) -> void:
		# only the few other roads that can reach this triangle are tested; with none it stays as it is
		var cl := cands(a, b, c, -ly, owner, BLEND) if from == null else _cands_in(from, a, b, c, -ly, BLEND)
		if cl.is_empty():
			_halved(a, b, c, col, ov, oc, depth)
			return
		if depth < 4 and maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) > 8.0:
			var ab := (a + b) * 0.5
			var bc := (b + c) * 0.5
			var ca := (c + a) * 0.5
			_fit(a, ab, ca, col, owner, cut, ly, ov, oc, depth + 1, cl)
			_fit(ab, b, bc, col, owner, cut, ly, ov, oc, depth + 1, cl)
			_fit(ca, bc, c, col, owner, cut, ly, ov, oc, depth + 1, cl)
			_fit(ab, bc, ca, col, owner, cut, ly, ov, oc, depth + 1, cl)
			return
		var touched := _met(a, ly, cut, cl) or _met(b, ly, cut, cl) or _met(c, ly, cut, cl) or _met((a + b + c) / 3.0, ly, cut, cl) \
			or _met((a + b) * 0.5, ly, cut, cl) or _met((b + c) * 0.5, ly, cut, cl) or _met((c + a) * 0.5, ly, cut, cl)
		if with_tar:
			_tar_under(a, b, c, col, owner, ly, cl, touched)
		if not touched:
			ov.append(a); ov.append(b); ov.append(c)
			oc.append(col); oc.append(col); oc.append(col)
			return
		_fit_fine(a, b, c, _samp(a, owner, cut, ly, cl), _samp(b, owner, cut, ly, cl), _samp(c, owner, cut, ly, cl), col, owner, cut, ly, ov, oc, 0, cl)

	func _met(p: Vector3, ly: float, cut: bool, cl: PackedInt32Array) -> bool:
		var y0 := p.y - ly
		return _meets(p.x, p.z, y0, y0 + 0.04, y0 + 0.035, cut, cl)

	## A triangle no other road reaches, in the same pieces as _fit() makes.
	func _halved(a: Vector3, b: Vector3, c: Vector3, col: Color, ov: PackedVector3Array, oc: PackedColorArray, depth: int) -> void:
		if depth < 4 and maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) > 8.0:
			var ab := (a + b) * 0.5
			var bc := (b + c) * 0.5
			var ca := (c + a) * 0.5
			_halved(a, ab, ca, col, ov, oc, depth + 1)
			_halved(ab, b, bc, col, ov, oc, depth + 1)
			_halved(ca, bc, c, col, ov, oc, depth + 1)
			_halved(ab, bc, ca, col, ov, oc, depth + 1)
			return
		ov.append(a); ov.append(b); ov.append(c)
		oc.append(col); oc.append(col); oc.append(col)

	## The pieces of a track (ov from n0 on) that lie wholly in a tarmac road's lane, at its level, go 4 cm down: the round
	## end of the track showed on the tarmac as brown wedges. (Cutting them away instead opened gaps.)
	func _under_tarmac(ov: PackedVector3Array, n0: int, owner: int, ly: float) -> void:
		for k in range(n0, ov.size(), 3):
			var hard := PackedInt32Array()
			for si in cands(ov[k], ov[k + 1], ov[k + 2], -ly, owner, 0.0):
				if not soft_own.has(int(sp[si * SP + 8])):
					hard.append(si)
			if hard.is_empty():
				continue
			var all_in := true
			for q in 3:
				if not in_lane(Vector2(ov[k + q].x, ov[k + q].z), ov[k + q].y - ly, 0.08, 0.08, 0.0, owner, hard):
					all_in = false
					break
			if all_in:
				for q in 3:
					ov[k + q].y -= 0.04

	## Where roads meet, the pieces of their surfaces are eased to each other to within 2 cm, and no ground is drawn under
	## tarmac: from eye level the sky showed through those steps as thin pale lines across the road. A sheet of tarmac 8 cm
	## under each piece there closes them.
	func _tar_under(a: Vector3, b: Vector3, c: Vector3, col: Color, owner: int, ly: float, cl, eased: bool) -> void:
		const DOWN := 0.08
		if not eased:
			tar.v.append(a + Vector3.DOWN * DOWN); tar.v.append(b + Vector3.DOWN * DOWN); tar.v.append(c + Vector3.DOWN * DOWN)
			tar.c.append(col); tar.c.append(col); tar.c.append(col)
			return
		var y := [_samp(a, owner, false, ly, cl).x, _samp(b, owner, false, ly, cl).x, _samp(c, owner, false, ly, cl).x]
		var sag := 0.0      # how far the eased piece hangs under the plane through its corners
		for w: Vector3 in [Vector3(0.5, 0.5, 0), Vector3(0, 0.5, 0.5), Vector3(0.5, 0, 0.5), Vector3(0.34, 0.33, 0.33)]:
			sag = maxf(sag, y[0] * w.x + y[1] * w.y + y[2] * w.z - _samp(a * w.x + b * w.y + c * w.z, owner, false, ly, cl).x)
		tar.v.append(Vector3(a.x, y[0] - sag - DOWN, a.z)); tar.v.append(Vector3(b.x, y[1] - sag - DOWN, b.z)); tar.v.append(Vector3(c.x, y[2] - sag - DOWN, c.z))
		tar.c.append(col); tar.c.append(col); tar.c.append(col)

	## One point of a layer: x is its fitted height, y is 1 when it lies inside another road's lane.
	func _samp(v: Vector3, owner: int, cut: bool, ly: float, cl: PackedInt32Array) -> Vector2:
		var y0: float = v.y - ly
		return Vector2(merged_height(v.x, v.z, y0 + 0.04, cl) - 0.04 + ly, 1.0 if cut and _in_lanes(v.x, v.z, y0, cl) else 0.0)

	## in_lane() within 3 m of the height y, over a cands() list (which leaves the asking road's own lanes out).
	func _in_lanes(x: float, z: float, y: float, cl: PackedInt32Array) -> bool:
		for si in cl:
			var o := si * SR
			if y <= sr[o + 8] or y >= sr[o + 9]:
				continue
			var px := x - sr[o]
			var pz := z - sr[o + 1]
			var dx := sr[o + 2]
			var dz := sr[o + 3]
			var t := (px * dx + pz * dz) * sr[o + 4]
			if t < 0.0:
				t = 0.0
			elif t > 1.0:
				t = 1.0
			px -= dx * t
			pz -= dz * t
			if px * px + pz * pz > sr[o + 12]:
				continue
			var h := sr[o + 5] + sr[o + 6] * t
			if y > h - 3.0 and y < h + 3.0:
				return true
		return false

	## Corners arrive already sampled (ra, rb, rc), so each step samples only its edge midpoints and centre.
	func _fit_fine(a: Vector3, b: Vector3, c: Vector3, ra: Vector2, rb: Vector2, rc: Vector2, col: Color, owner: int, cut: bool, ly: float, ov: PackedVector3Array, oc: PackedColorArray, depth: int, cl: PackedInt32Array) -> void:
		_ff_col = col
		_ff_cut = cut
		_ff_ly = ly
		_ff_cl = cl
		_ff_ov = ov
		_ff_oc = oc
		_fit_piece(a, b, c, ra, rb, rc, depth)

	# what is the same for all the pieces of a triangle: its colour, the layer's height, the lanes near, where the pieces go
	var _ff_col := Color()
	var _ff_cut := false
	var _ff_ly := 0.0
	var _ff_cl := PackedInt32Array()
	var _ff_ov := PackedVector3Array()
	var _ff_oc := PackedColorArray()

	func _fit_piece(a: Vector3, b: Vector3, c: Vector3, ra: Vector2, rb: Vector2, rc: Vector2, depth: int) -> void:
		if depth < 5 and maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) > 1.2:
			var ab := (a + b) * 0.5
			var bc := (b + c) * 0.5
			var ca := (c + a) * 0.5
			# split only where it matters: a triangle wholly inside another road's lane goes, and one wholly
			# clear of lanes whose fitted heights are a flat plane stays whole
			var rab := Vector2.ZERO
			var rbc := Vector2.ZERO
			var rca := Vector2.ZERO
			var rm := Vector2.ZERO
			var ly := _ff_ly
			var cut := _ff_cut
			var cl := _ff_cl
			for q in 4:
				# (_samp() of the four points, written out: this is asked half a million times a tile)
				var v := ab if q == 0 else (bc if q == 1 else (ca if q == 2 else (a + b + c) / 3.0))
				var x := v.x
				var z := v.z
				var y0 := v.y - ly
				var y := y0 + 0.04
				var best := y
				var ins := 0.0
				for si in cl:
					var o := si * SR
					var lane := cut and ins == 0.0 and y0 > sr[o + 8] and y0 < sr[o + 9]
					var lower := sr[o + 10] < y - 0.01 and sr[o + 11] >= y - 2.5
					if not (lane or lower):
						continue
					var px := x - sr[o]
					var pz := z - sr[o + 1]
					var dx := sr[o + 2]
					var dz := sr[o + 3]
					var t := (px * dx + pz * dz) * sr[o + 4]
					if t < 0.0:
						t = 0.0
					elif t > 1.0:
						t = 1.0
					px -= dx * t
					pz -= dz * t
					var r2 := px * px + pz * pz
					if r2 > sr[o + 13]:
						continue
					var h := sr[o + 5] + sr[o + 6] * t
					if lane and r2 <= sr[o + 12] and y0 > h - 3.0 and y0 < h + 3.0:
						ins = 1.0
					if lower:
						h += 0.04
						if h >= y - 0.01 or h < y - 2.5:
							continue
						if r2 > sr[o + 12]:
							h = lerpf(h, y, smoothstep(0.0, 1.0, (sqrt(r2) - sr[o + 7]) / BLEND))
						if h < best:
							best = h
				if q == 0:
					rab = Vector2(best - 0.04 + ly, ins)
				elif q == 1:
					rbc = Vector2(best - 0.04 + ly, ins)
				elif q == 2:
					rca = Vector2(best - 0.04 + ly, ins)
				else:
					rm = Vector2(best - 0.04 + ly, ins)
			var inside := int(ra.y + rb.y + rc.y + rab.y + rbc.y + rca.y + rm.y)
			if inside == 7:
				return
			if inside != 0 or absf(rab.x - (ra.x + rb.x) * 0.5) >= 0.02 or absf(rbc.x - (rb.x + rc.x) * 0.5) >= 0.02 \
					or absf(rca.x - (rc.x + ra.x) * 0.5) >= 0.02 or absf(rm.x - (ra.x + rb.x + rc.x) / 3.0) >= 0.02:
				_fit_piece(a, ab, ca, ra, rab, rca, depth + 1)
				_fit_piece(ab, b, bc, rab, rb, rbc, depth + 1)
				_fit_piece(ca, bc, c, rca, rbc, rc, depth + 1)
				_fit_piece(ab, bc, ca, rab, rbc, rca, depth + 1)
				return
		elif _ff_cut:
			# a piece with one or two corners in another road's lane is cut along the lane's edge (2.0.1: it
			# used to stay or go whole by its centre, which left pavements and footways with a saw-tooth edge
			# of 1 m triangles at every junction, and odd triangles of pavement out on the tarmac)
			var n_in := int(ra.y + rb.y + rc.y)
			if n_in == 1 or n_in == 2:
				_fit_clip([a, b, c], [ra, rb, rc], n_in == 1, _ff_col, -1, _ff_ly, _ff_ov, _ff_oc, _ff_cl)
				return
			var m := (a + b + c) / 3.0
			if _in_lanes(m.x, m.z, m.y - _ff_ly, _ff_cl):
				return
		_ff_ov.append(Vector3(a.x, ra.x, a.z)); _ff_ov.append(Vector3(b.x, rb.x, b.z)); _ff_ov.append(Vector3(c.x, rc.x, c.z))
		_ff_oc.append(_ff_col); _ff_oc.append(_ff_col); _ff_oc.append(_ff_col)

	## The part of a small triangle (corners p, sampled r) outside other roads' lanes. odd_in: one corner lies in
	## a lane (the rest is kept, as two triangles); otherwise two do (the third corner's tip is kept).
	func _fit_clip(p: Array, r: Array, odd_in: bool, col: Color, owner: int, ly: float, ov: PackedVector3Array, oc: PackedColorArray, cl) -> void:
		var k := 0
		for i in 3:
			if ((r[i] as Vector2).y > 0.5) == odd_in:
				k = i
		var p0: Vector3 = p[k]
		var p1: Vector3 = p[(k + 1) % 3]
		var p2: Vector3 = p[(k + 2) % 3]
		var x1 := _lane_edge(p0, p1, odd_in, owner, ly, cl)
		var x2 := _lane_edge(p0, p2, odd_in, owner, ly, cl)
		x1.y = _samp(x1, owner, false, ly, cl).x
		x2.y = _samp(x2, owner, false, ly, cl).x
		var q0 := Vector3(p0.x, (r[k] as Vector2).x, p0.z)
		var q1 := Vector3(p1.x, (r[(k + 1) % 3] as Vector2).x, p1.z)
		var q2 := Vector3(p2.x, (r[(k + 2) % 3] as Vector2).x, p2.z)
		var tris: Array = [x1, q1, q2, x1, q2, x2] if odd_in else [q0, x1, x2]
		for t in range(0, tris.size(), 3):
			var ta: Vector3 = tris[t]
			var tb: Vector3 = tris[t + 1]
			var tc: Vector3 = tris[t + 2]
			if (tb - ta).cross(tc - ta).length_squared() < 1e-8:
				continue
			ov.append(ta); ov.append(tb); ov.append(tc)
			oc.append(col); oc.append(col); oc.append(col)

	## Where the edge from pa to pb crosses a lane's edge (one end is in a lane, a_in says which), closed in on from
	## the outside: the point returned lies just clear of the lane.
	func _lane_edge(pa: Vector3, pb: Vector3, a_in: bool, owner: int, ly: float, cl: PackedInt32Array) -> Vector3:
		var t_out := 1.0 if a_in else 0.0
		var t_in := 0.0 if a_in else 1.0
		for it in 5:
			var tm := (t_out + t_in) * 0.5
			var m := pa.lerp(pb, tm)
			if _in_lanes(m.x, m.z, m.y - ly, cl):
				t_in = tm
			else:
				t_out = tm
		return pa.lerp(pb, t_out)

	func overlaps_lower(a: Vector3, b: Vector3, c: Vector3, cl: PackedInt32Array) -> bool:
		for k in 7:
			var v := a if k == 0 else (b if k == 1 else (c if k == 2 else ((a + b + c) / 3.0 if k == 3 else ((a + b) * 0.5 if k == 4 else ((b + c) * 0.5 if k == 5 else (c + a) * 0.5)))))
			if _meets(v.x, v.z, 0.0, v.y, v.y - 0.005, false, cl):
				return true
		return false

	func ctri(a: Vector3, b: Vector3, c: Vector3) -> void:
		# physics: skip slivers, a zero-area face gives the wheel rays a NaN normal
		if (b - a).cross(c - a).length_squared() > 1e-4:
			colli.v.append(a); colli.v.append(b); colli.v.append(c)
			colli_car.append(owner_id + 1 if owner_car else 0)

	## Lanes of a road cars use: nothing else may stand in them.
	func add_car_line(p: PackedVector2Array, hts: PackedFloat32Array, half: float, far := false) -> void:
		for i in p.size() - 1:
			_add_cut(p[i], p[i + 1], hts[i], hts[i + 1], half)
			if far:
				continue
			var si := car_segs.size() / 8
			car_segs.append_array(PackedFloat32Array([p[i].x, p[i].y, p[i + 1].x, p[i + 1].y, hts[i], hts[i + 1], half, owner_id]))
			var sd := p[i + 1] - p[i]
			var l2 := sd.length_squared()
			sp.append_array(PackedFloat32Array([p[i].x, p[i].y, sd.x, sd.y, 0.0 if l2 < 1e-4 else 1.0 / l2, hts[i], hts[i + 1], half, owner_id,
				minf(hts[i], hts[i + 1]), maxf(hts[i], hts[i + 1])]))
			var o := si * SP
			var hf := sp[o + 7]
			sr.append_array(PackedFloat64Array([sp[o], sp[o + 1], sp[o + 2], sp[o + 3], sp[o + 4], sp[o + 5], sp[o + 6] - sp[o + 5], hf,
				sp[o + 9] - 3.0, sp[o + 10] + 3.0, sp[o + 9] + 0.04, sp[o + 10] + 0.04, hf * hf, (hf + BLEND) * (hf + BLEND),
				sp[o + 9] - 0.02, (hf - 0.4) * (hf - 0.4) if hf > 0.4 else -1.0, sp[o + 9] + 0.12, sp[o + 10] + 3.2, (hf - 0.55) * (hf - 0.55) if hf >= 0.55 else -1.0]))
			var reach := half + BLEND
			var x0 := floori((minf(p[i].x, p[i + 1].x) - reach) / 20.0)
			var x1 := floori((maxf(p[i].x, p[i + 1].x) + reach) / 20.0)
			var z0 := floori((minf(p[i].y, p[i + 1].y) - reach) / 20.0)
			var z1 := floori((maxf(p[i].y, p[i + 1].y) + reach) / 20.0)
			for gx in range(x0, x1 + 1):
				for gz in range(z0, z1 + 1):
					var k := Vector2i(gx, gz)
					if not car_grid.has(k):
						car_grid[k] = PackedInt32Array()
					car_grid[k].append(si)

	func _add_cut(a: Vector2, b: Vector2, ha: float, hb: float, half: float) -> void:
		var si := cut_segs.size() / 8
		cut_segs.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, ha, hb, half, owner_id]))
		for gx in range(floori((minf(a.x, b.x) - half) / 20.0), floori((maxf(a.x, b.x) + half) / 20.0) + 1):
			for gz in range(floori((minf(a.y, b.y) - half) / 20.0), floori((maxf(a.y, b.y) + half) / 20.0) + 1):
				var k := Vector2i(gx, gz)
				if not cut_grid.has(k):
					cut_grid[k] = PackedInt32Array()
				cut_grid[k].append(si)

	## True when point q (height y) is inside a car lane, between `below` under and `above` over the road surface.
	func in_lane(q: Vector2, y: float, below: float, above: float, margin: float, ignore := -1, list = null) -> bool:
		var cell = list if list != null else car_grid.get(Vector2i(floori(q.x / 20.0), floori(q.y / 20.0)))
		if cell == null:
			return false
		var fi := float(ignore)
		for si in cell:
			var o: int = si * SP
			if sp[o + 8] == fi:
				continue
			# quick reject on height: y is outside the band for every point of this stretch
			if y <= sp[o + 9] - below or y >= sp[o + 10] + above:
				continue
			var reach := sp[o + 7] - margin
			if reach < 0.0:
				continue
			var px := q.x - sp[o]
			var pz := q.y - sp[o + 1]
			var dx := sp[o + 2]
			var dz := sp[o + 3]
			var t := clampf((px * dx + pz * dz) * sp[o + 4], 0.0, 1.0)
			var ex := px - dx * t
			var ez := pz - dz * t
			if ex * ex + ez * ez > reach * reach:
				continue
			var h := lerpf(sp[o + 5], sp[o + 6], t)
			if y > h - below and y < h + above:
				return true
		return false

	## After all roads: build the bridge legs that don't land in a road, and take away the collision of
	## anything else (walls, parapets, rails, footbridge decks, other bores) that stands in a car lane.
	func finish() -> void:
		for pq in pier_q:
			var c: Vector2 = pq[0]
			var top: float = pq[1]
			var u: Vector2 = pq[2]
			var nr: Vector2 = pq[3]
			var half: float = pq[4]
			var blocked := false
			for s in [Vector2.ZERO, nr * half * 0.6, -nr * half * 0.6, u * 1.1, -u * 1.1]:
				var q: Vector2 = c + s
				# a lane under this bridge, anywhere between the ground and just below the deck
				if in_lane(q, top - 2.0, 0.0, top - 2.0 - G(q) + 6.0, -1.5):
					blocked = true
					break
			if not blocked and not LmBridges.skip_pier(c):
				_pier(c, top, u, nr, half)
		if car_segs.is_empty():
			return
		var keep := PackedVector3Array()
		var faces := colli.v
		var n := faces.size() / 3
		for i in n:
			var a := faces[i * 3]
			var b := faces[i * 3 + 1]
			var c := faces[i * 3 + 2]
			var nrm := (b - a).cross(c - a).normalized()
			var owner := colli_car[i] - 1 if i < colli_car.size() else -1
			var car_floor := owner >= 0 and absf(nrm.y) > 0.7
			var drop := false
			# only the roads that can reach this face are tested; with none it is kept as it is
			var cl := cands(a, b, c, 0.0, owner if car_floor else -1, BLEND if car_floor else 0.0)
			if cl.is_empty():
				keep.append(a); keep.append(b); keep.append(c)
				continue
			if car_floor:
				# where this road's surface lies over a lower crossing road (a level street across a hill),
				# ease it down to meet that road so it leaves no ledge
				if overlaps_lower(a, b, c, cl):
					merge_tri(a, b, c, owner, keep, cl)
					continue
			else:
				# sample the face: corners, edge midpoints, centre and a few inner points
				drop = _in_way(a, b, c, cl)
			if not drop:
				keep.append(a); keep.append(b); keep.append(c)
		colli.v = keep
		# and the same for what is drawn: embankment grass, verges, retaining walls, abutments and footbridge
		# parapets of one way that stand on another road's carriageway (where a raised or sunken road meets a
		# junction, or a footway mapped along a bridge lies over the road deck) are cut away there
		for s: Array in [[conc, "conc"], [earth, "earth"], [back, "back"]]:
			if bake != null:
				bake.clear(self, s[0], s[1])
			else:
				_clear_lanes(s[0])
		# a tunnel's lining gives way where a slip road runs into the bore (its collision is gone above)
		_clear_lanes(tube, tube_floor)

	## Drop the parts of a structure surface that stand on or poke up through a car road's carriageway (its
	## own road's too, on the inside of a bend): anything over the road surface (from just under it, as coplanar
	## grass would fight it) on a face that starts less than 3 m over the road, so a wall standing in the road
	## goes from its foot to its top while a deck or parapet passing well over the road stays. Faces touching a
	## lane are split down to about half a metre, so a slope or wall keeps everything that stands clear of it.
	## floors (a tunnel's lining): the height of the tunnel's own road at each triangle. A road that passes over the tunnel does not
	## run through it, though its tarmac may lie level with the ceiling.
	func _clear_lanes(s: Solid, floors := PackedFloat32Array()) -> void:
		if car_segs.is_empty() or s.v.is_empty():
			return
		var ov := PackedVector3Array()
		var on := PackedVector3Array()
		var oc := PackedColorArray()
		var v := s.v
		var n := s.n
		var col := s.c
		for i in range(0, v.size(), 3):
			var a := v[i]
			var b := v[i + 1]
			var c := v[i + 2]
			var base := minf(a.y, minf(b.y, c.y))
			# (only those whose carriageway, 0.4 m in from its edge, comes near it)
			var cl := cands(a, b, c, 0.0, -1, -0.35)
			if not floors.is_empty():
				var through := PackedInt32Array()
				for si in cl:
					if sp[si * SP + 9] < floors[i / 3] + 4.0: through.append(si)
				cl = through
			if cl.is_empty():
				ov.append(a); ov.append(b); ov.append(c)
				on.append(n[i]); on.append(n[i]); on.append(n[i])
				oc.append(col[i]); oc.append(col[i]); oc.append(col[i])
				continue
			var n0 := ov.size()
			_clear_tri(a, b, c, _on_lane(a, base, cl), _on_lane(b, base, cl), _on_lane(c, base, cl), base, cl, ov, 0)
			for k in range(n0, ov.size(), 3):
				on.append(n[i]); on.append(n[i]); on.append(n[i])
				oc.append(col[i]); oc.append(col[i]); oc.append(col[i])
		s.v = ov
		s.n = on
		s.c = oc

	## True if p lies over a car lane (0.4 m in from its edge), no lower than 2 cm under the road surface,
	## on a face whose foot `base` is less than 3 m over that surface.
	func _on_lane(p: Vector3, base: float, cl: PackedInt32Array) -> bool:
		for si in cl:
			var o := si * SR
			if p.y <= sr[o + 14] or base >= sr[o + 9]:
				continue
			var px := p.x - sr[o]
			var pz := p.z - sr[o + 1]
			var dx := sr[o + 2]
			var dz := sr[o + 3]
			var t := (px * dx + pz * dz) * sr[o + 4]
			if t < 0.0:
				t = 0.0
			elif t > 1.0:
				t = 1.0
			px -= dx * t
			pz -= dz * t
			if px * px + pz * pz > sr[o + 15]:
				continue
			var h := sr[o + 5] + sr[o + 6] * t
			if p.y > h - 0.02 and base < h + 3.0:
				return true
		return false

	## True if some lane's carriageway (0.4 m in from its edge) crosses the face's outline in plan, at a height
	## where it would count (the face reaches above the surface and starts less than 3 m over it).
	## `inset`: how much further in from that edge the outline must reach to count.
	func _touches(a: Vector3, b: Vector3, c: Vector3, base: float, cl: PackedInt32Array, inset := 0.0) -> bool:
		var top := maxf(a.y, maxf(b.y, c.y))
		var tri := PackedVector2Array()
		var lx := minf(a.x, minf(b.x, c.x)) - 0.01
		var hx := maxf(a.x, maxf(b.x, c.x)) + 0.01
		var lz := minf(a.z, minf(b.z, c.z)) - 0.01
		var hz := maxf(a.z, maxf(b.z, c.z)) + 0.01
		for si in cl:
			var o: int = si * SP
			if top <= sp[o + 9] - 0.02 or base >= sp[o + 10] + 3.0:
				continue
			var reach := sp[o + 7] - 0.4 - inset
			if reach <= 0.0:
				continue
			# (most pass well clear)
			var u := sp[o]
			var w := u + sp[o + 2]
			if (u > hx + reach and w > hx + reach) or (u < lx - reach and w < lx - reach):
				continue
			u = sp[o + 1]
			w = u + sp[o + 3]
			if (u > hz + reach and w > hz + reach) or (u < lz - reach and w < lz - reach):
				continue
			if tri.is_empty():
				tri = PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])
			var p0 := Vector2(sp[o], sp[o + 1])
			var p1 := p0 + Vector2(sp[o + 2], sp[o + 3])
			if Geometry2D.is_point_in_polygon(p0, tri) or Geometry2D.is_point_in_polygon(p1, tri):
				return true
			for k in 3:
				var cp := Geometry2D.get_closest_points_between_segments(p0, p1, tri[k], tri[(k + 1) % 3])
				if cp[0].distance_squared_to(cp[1]) < reach * reach:
					return true
		return false

	## Appends what is kept of the face to `out`; true when all of it was kept (then it goes in as one face,
	## not as the pieces it was split into to look closer).
	## la, lb, lc: _on_lane() of the corners.
	func _clear_tri(a: Vector3, b: Vector3, c: Vector3, la: bool, lb: bool, lc: bool, base: float, cl: PackedInt32Array, out: PackedVector3Array, depth: int) -> bool:
		var longest := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
		var small := longest < 0.8 or depth >= 7
		# a small piece touching the road at all goes (one under the surface is hidden by it anyway)
		if small and (la or lb or lc):
			return false
		var ab := (a + b) * 0.5
		var bc := (b + c) * 0.5
		var ca := (c + a) * 0.5
		var lab := _on_lane(ab, base, cl)
		if small and lab:
			return false
		var lbc := _on_lane(bc, base, cl)
		if small and lbc:
			return false
		var lca := _on_lane(ca, base, cl)
		if small and lca:
			return false
		if la == lb and lb == lc and lc == lab and lab == lbc and lbc == lca and _on_lane((a + b + c) / 3.0, base, cl) == la:
			# all of it, or none that was looked at. A lane can pass between the sample points of a big face: look closer
			# before keeping it whole. A smaller one (a wall whose foot corner is under the road and whose top is clear of
			# it) is looked at only where the lane reaches well into it
			if la:
				return false
			if small or not _touches(a, b, c, base, cl, 0.0 if longest >= 2.5 else 0.35):
				out.append(a); out.append(b); out.append(c)
				return true
		elif small:
			return false
		var n0 := out.size()
		var whole := _clear_tri(a, ab, ca, la, lab, lca, base, cl, out, depth + 1)
		whole = _clear_tri(ab, b, bc, lab, lb, lbc, base, cl, out, depth + 1) and whole
		whole = _clear_tri(ca, bc, c, lca, lbc, lc, base, cl, out, depth + 1) and whole
		whole = _clear_tri(ab, bc, ca, lab, lbc, lca, base, cl, out, depth + 1) and whole
		if whole:
			# nothing of it went: keep the face as it was
			out.resize(n0)
			out.append(a); out.append(b); out.append(c)
		return whole

	## True if a lane of cl takes in a point of a face that stands in it: 12 cm to 3.2 m over the road, 0.55 m in from its edge.
	const FACE: Array[Vector3] = [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0.5, 0.5, 0), Vector3(0, 0.5, 0.5), Vector3(0.5, 0, 0.5),
		Vector3(0.34, 0.33, 0.33), Vector3(0.7, 0.15, 0.15), Vector3(0.15, 0.7, 0.15), Vector3(0.15, 0.15, 0.7)]
	func _in_way(a: Vector3, b: Vector3, c: Vector3, cl: PackedInt32Array) -> bool:
		for w in FACE:
			var q := a * w.x + b * w.y + c * w.z
			var y := q.y
			for si in cl:
				var o := si * SR
				if y <= sr[o + 16] or y >= sr[o + 17]:
					continue
				var px := q.x - sr[o]
				var pz := q.z - sr[o + 1]
				var dx := sr[o + 2]
				var dz := sr[o + 3]
				var t := (px * dx + pz * dz) * sr[o + 4]
				if t < 0.0:
					t = 0.0
				elif t > 1.0:
					t = 1.0
				px -= dx * t
				pz -= dz * t
				if px * px + pz * pz > sr[o + 18]:
					continue
				var h := sr[o + 5] + sr[o + 6] * t
				if y > h + 0.12 and y < h + 3.2:
					return true
		return false
	func quad(s: Solid, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nn: Vector3, col: Color, solid := false) -> void:
		s.tri(a, b, c, nn, col)
		s.tri(a, c, d, nn, col)
		if solid:
			ctri(a, b, c)
			ctri(a, c, d)

	## the driving surface, for physics: the car rides on the road itself, not the terrain under it
	## lv (way tag _lv, only the Medway Tunnel's slip roads): past the road's ends the round pad falls with the slope but does not
	## rise. There it stood across the lane of the next, level stretch as a step of 0.3 m.
	func road_collision(p: PackedVector2Array, hts: PackedFloat32Array, w: float, lv := false) -> void:
		var h := w * 0.5
		for i in p.size() - 1:
			var a := p[i]
			var b := p[i + 1]
			var d := b - a
			if d.length() < 0.01:
				continue
			var nr := Vector2(-d.y, d.x).normalized() * h
			ctri(V(a + nr, hts[i] + 0.04), V(b + nr, hts[i + 1] + 0.04), V(b - nr, hts[i + 1] + 0.04))
			ctri(V(a + nr, hts[i] + 0.04), V(b - nr, hts[i + 1] + 0.04), V(a - nr, hts[i] + 0.04))
		# round pads fill the gaps at bends. Each follows the road's own rises and falls: a flat or simply
		# tilted pad sticks out past a short hump and stands up as a ledge that stops the car dead
		for i in p.size():
			if i > 0 and i < p.size() - 1 and (p[i] - p[i - 1]).normalized().dot((p[i + 1] - p[i]).normalized()) > 0.9995:
				continue   # straight on: the two stretches already meet
			var dir := TileBuilder.line_dir(p, i)
			for k in 12:
				var a0 := TAU * k / 12.0
				var a1 := TAU * (k + 1) / 12.0
				var o0 := Vector2(cos(a0), sin(a0)) * h
				var o1 := Vector2(cos(a1), sin(a1)) * h
				var y0 := TileBuilder.prof(p, hts, i, o0.dot(dir))
				var y1 := TileBuilder.prof(p, hts, i, o1.dot(dir))
				if lv and (i == 0 or i == p.size() - 1):
					var out := -1.0 if i == 0 else 1.0
					if o0.dot(dir) * out > 0.0: y0 = minf(y0, hts[i])
					if o1.dot(dir) * out > 0.0: y1 = minf(y1, hts[i])
				ctri(V(p[i], hts[i] + 0.04), V(p[i] + o0, y0 + 0.04), V(p[i] + o1, y1 + 0.04))

	var ways := PackedFloat32Array()    # ax az bx bz ha hb half: every road, path and railway of the tile, decks and tunnels too
	var has_pave := false               # the road about to be passed to structure() has pavements

	func structure(p: PackedVector2Array, hts: PackedFloat32Array, w: float, bridge: bool, tunnel: bool, ps: bool, pe: bool) -> void:
		for i in p.size() - 1:
			ways.append_array(PackedFloat32Array([p[i].x, p[i].y, p[i + 1].x, p[i + 1].y, hts[i], hts[i + 1], w * 0.5 - (WayBelow.PAVE_IN if has_pave else 0.0)]))
		var half := w * 0.5
		var dist := 0.0
		var next_pier := 14.0
		var next_lamp := 8.0
		var gr := PackedFloat32Array()
		for q in p:
			gr.append(G(q))
		for i in p.size() - 1:
			var a := p[i]
			var b := p[i + 1]
			var d := b - a
			var L := d.length()
			if L < 0.01:
				continue
			var u := d / L
			var nr := Vector2(-u.y, u.x)
			var ha := hts[i]
			var hb := hts[i + 1]
			var ra := ha - gr[i]
			var rb := hb - gr[i + 1]
			var hi := maxf(ra, rb)
			var lo := minf(ra, rb)
			if bridge and hi > 1.0:
				_deck(a, b, ha, hb, nr, half)
				while next_pier < dist + L:
					var t := (next_pier - dist) / L
					var c := a + d * t
					var top := lerpf(ha, hb, t)
					if top - G(c) > 3.0:
						pier_q.append([c, top, u, nr, half])
					next_pier += 34.0
			elif not bridge and not tunnel and hi > 0.6 and lo > -0.3:
				# built once every road is known (flush_banks), so a slope that would run down onto a lower
				# road can stand as a retaining wall instead
				bank_q.append([a, b, ha, hb, nr, half, owner_id])
			elif lo < -0.6:
				if tunnel and hi < -3.0:
					_tube(a, b, ha, hb, nr, half)
					while next_lamp < dist + L:
						var t := (next_lamp - dist) / L
						var q := a + d * t
						lamps.append(Vector3(q.x, lerpf(ha, hb, t) + ceil_h - 0.5, q.y))
						next_lamp += 42.0
				else:
					# also after every road is known, so walls under a bridge can rise to meet its deck
					cut_q.append([a, b, ha, hb, nr, half, owner_id])
			dist += L
		if tunnel and p.size() >= 2:
			if ps and hts[0] - gr[0] < -0.3:
				_portal(p[0], (p[0] - p[1]).normalized(), hts[0], half)
			if pe and hts[hts.size() - 1] - gr[gr.size() - 1] < -0.3:
				var n := p.size()
				_portal(p[n - 1], (p[n - 1] - p[n - 2]).normalized(), hts[n - 1], half)

	func _deck(a: Vector2, b: Vector2, ha: float, hb: float, nr: Vector2, half: float) -> void:
		decks.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, ha, hb, half]))
		for s in [-1.0, 1.0]:
			var o: Vector2 = nr * s * half
			var oi: Vector2 = nr * s * (half - 0.35)
			var n3 := Vector3(nr.x * s, 0.0, nr.y * s)
			quad(conc, V(a + o, ha - 1.3), V(b + o, hb - 1.3), V(b + o, hb + 1.1), V(a + o, ha + 1.1), n3, concrete, true)
			quad(conc, V(a + o, ha + 1.1), V(b + o, hb + 1.1), V(b + oi, hb + 1.1), V(a + oi, ha + 1.1), Vector3.UP, concrete)
			quad(conc, V(a + oi, ha), V(b + oi, hb), V(b + oi, hb + 1.1), V(a + oi, ha + 1.1), -n3, concrete, true)
		var o2 := nr * half
		quad(conc, V(a + o2, ha - 1.3), V(b + o2, hb - 1.3), V(b - o2, hb - 1.3), V(a - o2, ha - 1.3), Vector3.DOWN, dark)

	func _pier(c: Vector2, h: float, u: Vector2, nr: Vector2, half: float) -> void:
		var across := maxf(half * 0.6, 1.0)
		var along := 1.1
		var bottom := G(c) - 4.0
		var top := h - 1.3
		var corners := [c + nr * across + u * along, c - nr * across + u * along, c - nr * across - u * along, c + nr * across - u * along]
		var normals := [Vector3(u.x, 0, u.y), Vector3(-nr.x, 0, -nr.y), Vector3(-u.x, 0, -u.y), Vector3(nr.x, 0, nr.y)]
		for k in 4:
			var p0: Vector2 = corners[k]
			var p1: Vector2 = corners[(k + 1) % 4]
			quad(conc, V(p0, bottom), V(p1, bottom), V(p1, top), V(p0, top), normals[k], concrete, true)

	## Footprints of embankment slopes over 0.8 m high, so houses they would bury can be trimmed back.
	var banks: Array = []
	var bank_grid := {}

	func _note_bank(q: PackedVector2Array) -> void:
		if Geometry2D.is_polygon_clockwise(q):
			q.reverse()
		var lo := q[0]
		var hi := q[0]
		for p in q:
			lo = lo.min(p)
			hi = hi.max(p)
		var bi := banks.size()
		banks.append(q)
		for cx in range(floori(lo.x / 20.0), floori(hi.x / 20.0) + 1):
			for cz in range(floori(lo.y / 20.0), floori(hi.y / 20.0) + 1):
				var k := Vector2i(cx, cz)
				if not bank_grid.has(k):
					bank_grid[k] = PackedInt32Array()
				bank_grid[k].append(bi)

	## A footprint with the embankment slopes cut out of it: [ring] when none reaches it, [] when nothing
	## worth keeping is left. A slope that would only punch a hole in the middle leaves the piece whole.
	func bank_cut(ring: PackedVector2Array) -> Array:
		if banks.is_empty():
			return [ring]
		var lo := ring[0]
		var hi := ring[0]
		for p in ring:
			lo = lo.min(p)
			hi = hi.max(p)
		var near := {}
		for cx in range(floori(lo.x / 20.0), floori(hi.x / 20.0) + 1):
			for cz in range(floori(lo.y / 20.0), floori(hi.y / 20.0) + 1):
				for bi in bank_grid.get(Vector2i(cx, cz), PackedInt32Array()):
					near[bi] = true
		if near.is_empty():
			return [ring]
		var pieces: Array = [ring]
		var cut := false
		for bi in near:
			var q: PackedVector2Array = banks[bi]
			var next: Array = []
			for piece in pieces:
				var shape: PackedVector2Array = piece
				if Geometry2D.is_polygon_clockwise(shape):
					shape.reverse()
				if Geometry2D.intersect_polygons(shape, q).is_empty():
					next.append(shape)
					continue
				var res := Geometry2D.clip_polygons(shape, q)
				var hole := false
				for part in res:
					if Geometry2D.is_polygon_clockwise(part):
						hole = true
				if hole:
					next.append(shape)
				else:
					cut = true
					next.append_array(res)
			pieces = next
		if not cut:
			return [ring]
		var out: Array = []
		for piece in pieces:
			var ar := absf(TileBuilder.area(piece))
			var per := 0.0
			for i in piece.size():
				per += piece[i].distance_to(piece[(i + 1) % piece.size()])
			var wid := 2.0 * ar / maxf(per, 0.01)
			if ar > 14.0 and wid > 1.6 and 4.0 * PI * ar / maxf(per * per, 0.01) > 0.15:
				out.append(piece)
		return out

	var bank_q: Array = []   # [a, b, ha, hb, nr, half, owner] embankment stretches waiting for flush_banks()

	var cut_q: Array = []    # the same for cutting walls
	var decks := PackedFloat32Array()   # ax az bx bz ha hb half of every deck built

	func flush_banks() -> void:
		var keep := owner_id
		for q in bank_q:
			owner_id = q[6]
			_bank(q[0], q[1], q[2], q[3], q[4], q[5])
		for q in cut_q:
			owner_id = q[6]
			var a: Vector2 = q[0]
			var b: Vector2 = q[1]
			# in pieces of a metre or so near a deck, so the abutment rises square rather than in a long slant
			var pieces := 1
			if decks.size() > 0 and (_deck_over(a, q[2]) > -INF or _deck_over(b, q[3]) > -INF or _deck_over((a + b) * 0.5, (q[2] + q[3]) * 0.5) > -INF \
					or _deck_over(a.lerp(b, 0.25), lerpf(q[2], q[3], 0.25)) > -INF or _deck_over(a.lerp(b, 0.75), lerpf(q[2], q[3], 0.75)) > -INF):
				pieces = clampi(ceili(a.distance_to(b) / 1.0), 1, 40)
			for k in pieces:
				var t0 := float(k) / pieces
				var t1 := float(k + 1) / pieces
				_cut(a.lerp(b, t0), a.lerp(b, t1), lerpf(q[2], q[3], t0), lerpf(q[2], q[3], t1), q[4], q[5])
		owner_id = keep
		bank_q.clear()
		cut_q.clear()

	## Underside of a deck over point q, if one passes 3 to 14 m above height y within its width and 4 m
	## beyond; otherwise -INF. Cutting walls there are the bridge's abutments and rise to meet it.
	func _deck_over(q: Vector2, y: float) -> float:
		var best := -INF
		for i in range(0, decks.size(), 7):
			var a := Vector2(decks[i], decks[i + 1])
			var b := Vector2(decks[i + 2], decks[i + 3])
			var d := b - a
			var l2 := d.length_squared()
			var t := 0.0 if l2 < 1e-6 else clampf((q - a).dot(d) / l2, 0.0, 1.0)
			if q.distance_to(a + d * t) > decks[i + 6] + 4.0:
				continue
			var under := lerpf(decks[i + 4], decks[i + 5], t) - 1.3
			if under > y + 3.0 and under < y + 14.0:
				best = maxf(best, under)
		return best

	## True if the ground a slope from (a, b) out to (a2, b2) would cover holds another road's lane more than
	## 1.5 m below the top: there the embankment stands as a wall (a bridge approach beside the road under it).
	func _onto_lower(a: Vector2, b: Vector2, a2: Vector2, b2: Vector2, top: float) -> bool:
		for w in [Vector2(0.5, 0.5), Vector2(0.5, 1.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(0.15, 0.6), Vector2(0.85, 0.6)]:
			var q: Vector2 = a.lerp(b, w.x).lerp(a2.lerp(b2, w.x), w.y)
			var cell = car_grid.get(Vector2i(floori(q.x / 20.0), floori(q.y / 20.0)))
			if cell == null:
				continue
			var fo := float(owner_id)
			for si in cell:
				var o: int = si * SP
				if sp[o + 8] == fo or sp[o + 9] > top - 1.5 or sp[o + 10] < top - 14.0:
					continue
				var t := clampf(((q.x - sp[o]) * sp[o + 2] + (q.y - sp[o + 1]) * sp[o + 3]) * sp[o + 4], 0.0, 1.0)
				var ex := q.x - sp[o] - sp[o + 2] * t
				var ez := q.y - sp[o + 1] - sp[o + 3] * t
				var reach := sp[o + 7] + 1.0
				if ex * ex + ez * ez < reach * reach and lerpf(sp[o + 5], sp[o + 6], t) < top - 1.5:
					return true
		return false

	## collision of a wall from (a, y0a) - (b, y0b) up to (y1a, y1b), in pieces about a metre long
	func _wall_solid(a: Vector2, b: Vector2, y0a: float, y0b: float, y1a: float, y1b: float) -> void:
		var n := clampi(ceili(a.distance_to(b)), 1, 40)
		for k in n:
			var s := float(k) / n
			var e := float(k + 1) / n
			var p := a.lerp(b, s)
			var q := a.lerp(b, e)
			ctri(V(p, lerpf(y0a, y0b, s)), V(q, lerpf(y0a, y0b, e)), V(q, lerpf(y1a, y1b, e)))
			ctri(V(p, lerpf(y0a, y0b, s)), V(q, lerpf(y1a, y1b, e)), V(p, lerpf(y1a, y1b, s)))

	## embankment: grass verge, slopes down to the real ground either side, guard rails when high
	func _bank(a: Vector2, b: Vector2, ha: float, hb: float, nr: Vector2, half: float) -> void:
		for s in [-1.0, 1.0]:
			var e: Vector2 = nr * s * (half + 0.5)
			var o: Vector2 = nr * s * half
			var ra := maxf(ha - G(a + e), 0.0)
			var rb := maxf(hb - G(b + e), 0.0)
			var ea: Vector2 = nr * s * (half + 0.5 + ra * 1.6)
			var eb: Vector2 = nr * s * (half + 0.5 + rb * 1.6)
			var slope := Vector3(nr.x * s, 1.6, nr.y * s).normalized()
			quad(earth, V(a + o, ha), V(b + o, hb), V(b + e, hb), V(a + e, ha), Vector3.UP, grass)
			if maxf(ra, rb) > 1.2 and _onto_lower(a + e, b + e, a + ea, b + eb, maxf(ha, hb)):
				# retaining wall straight down to the lower ground, with a coping along the top
				var n_out := Vector3(nr.x * s, 0.0, nr.y * s)
				var w2: Vector2 = nr * s * (half + 0.85)
				var ga := minf(G(a + w2), ha) - 0.6
				var gb := minf(G(b + w2), hb) - 0.6
				quad(conc, V(a + w2, ga), V(b + w2, gb), V(b + w2, hb + 0.9), V(a + w2, ha + 0.9), n_out, wall_col)
				_wall_solid(a + w2, b + w2, ga, gb, ha + 0.9, hb + 0.9)
				feet.append([a + w2, b + w2, ga, gb, n_out])
				quad(conc, V(a + e, ha + 0.9), V(b + e, hb + 0.9), V(b + w2, hb + 0.9), V(a + w2, ha + 0.9), Vector3.UP, concrete)
				quad(conc, V(a + e, ha), V(b + e, hb), V(b + e, hb + 0.9), V(a + e, ha + 0.9), -n_out, wall_col)
				_wall_solid(a + e, b + e, ha, hb, ha + 0.9, hb + 0.9)
				continue
			if maxf(ra, rb) > 0.8:
				_note_bank(PackedVector2Array([a + o, b + o, b + eb, a + ea]))
			quad(earth, V(a + e, ha), V(b + e, hb), V(b + eb, minf(G(b + eb), hb) - 0.3), V(a + ea, minf(G(a + ea), ha) - 0.3), slope, grass)
			feet.append([a + ea, b + eb, minf(G(a + ea), ha) - 0.3, minf(G(b + eb), hb) - 0.3, Vector3(nr.x * s, 0.0, nr.y * s), true])
			if maxf(ra, rb) > 1.2:
				var g: Vector2 = nr * s * (half + 0.3)
				var n3 := Vector3(nr.x * s, 0.0, nr.y * s)
				quad(conc, V(a + g, ha + 0.45), V(b + g, hb + 0.45), V(b + g, hb + 0.8), V(a + g, ha + 0.8), -n3, steel)
				quad(conc, V(a + g, ha + 0.45), V(b + g, hb + 0.45), V(b + g, hb + 0.8), V(a + g, ha + 0.8), n3, steel)
				ctri(V(a + g, ha), V(b + g, hb), V(b + g, hb + 0.9))
				ctri(V(a + g, ha), V(b + g, hb + 0.9), V(a + g, ha + 0.9))

	## open cutting: retaining walls from the road up to just above the ground either side
	func _cut(a: Vector2, b: Vector2, ha: float, hb: float, nr: Vector2, half: float) -> void:
		for s in [-1.0, 1.0]:
			var o: Vector2 = nr * s * half
			var e: Vector2 = nr * s * (half + 0.8)
			var e2: Vector2 = nr * s * (half + 1.1)
			var ta := maxf(maxf(G(a + e2), ha) + 0.9, _deck_over(a + e, ha))
			var tb := maxf(maxf(G(b + e2), hb) + 0.9, _deck_over(b + e, hb))
			var n_in := Vector3(-nr.x * s, 0.0, -nr.y * s)
			# a wall whose foot stands in another road's carriageway (where a side road joins) is left out
			var foot: Vector2 = (a + b) * 0.5 + nr * s * (half + 0.95)
			if in_lane(foot, (ha + hb) * 0.5 + 0.3, 1.0, 2.5, 0.2, owner_id) or in_lane(a + e, ha + 0.3, 1.0, 2.5, 0.2, owner_id) \
					or in_lane(b + e, hb + 0.3, 1.0, 2.5, 0.2, owner_id):
				quad(conc, V(a + o, ha + 0.03), V(b + o, hb + 0.03), V(b + e, hb + 0.03), V(a + e, ha + 0.03), Vector3.UP, dark, true)
				continue
			quad(conc, V(a + e, ha), V(b + e, hb), V(b + e, tb), V(a + e, ta), n_in, concrete, true)
			quad(conc, V(a + e, ta), V(b + e, tb), V(b + e2, tb), V(a + e2, ta), Vector3.UP, concrete)
			quad(conc, V(a + e2, ta - 1.4), V(b + e2, tb - 1.4), V(b + e2, tb), V(a + e2, ta), -n_in, concrete, true)
			quad(conc, V(a + o, ha + 0.03), V(b + o, hb + 0.03), V(b + e, hb + 0.03), V(a + e, ha + 0.03), Vector3.UP, dark, true)
			feet.append([a + e2, b + e2, ta - 1.4, tb - 1.4, -n_in])
		cuts.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, half + 1.15]))
		cut_h.append_array(PackedFloat32Array([ha, hb]))
		below.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, half + 1.0]))

	## The ground is cut away in a round-ended band along every open cutting, wider than the road. Where a retaining wall
	## is left out (a side road joins there) or a round end reaches past the walls, the ground's cut edge stood open and the
	## sky showed under it. So the band has a floor just under the road, and along its outline a bank face from that floor
	## up to the ground as drawn: behind the walls where there are any. Nothing is drawn across another road, path or
	## tunnel that runs through there, and _clear_lanes() keeps the lanes clear.
	## And the walls' feet, set on the survey, come down to the ground as drawn where that lies lower.
	var _all := PackedFloat32Array()     # every cut-away band near here and the 10 m cells they are in, for _in_band()
	var _bands := {}
	func close_cuts(dg: Drawn) -> void:
		var lines := dg.index.lines
		# every cut-away band near here, the next tiles' too: ax az bx bz radius
		var all := cuts.duplicate()
		var own := cuts.size() / 5
		var tracks := TileBuilder._rail_lines(dg.i, dg.j)
		for li in lines.size() + tracks.size():
			var l: VergeLine = lines[li] if li < lines.size() else tracks[li - lines.size()]
			var kk := l.kinds()
			var r := (maxf(l.half, maxf(l.outer.x, l.outer.y)) if li < lines.size() else 2.3) + 1.15      # (as structure() has them)
			for s in kk.size():
				if kk[s] == 2:
					all.append_array(PackedFloat32Array([l.p[s].x, l.p[s].y, l.p[s + 1].x, l.p[s + 1].y, r]))
		var bands := {}
		for q in all.size() / 5:
			var o := q * 5
			var r := all[o + 4]
			for cx in range(floori((minf(all[o], all[o + 2]) - r) / 10.0), floori((maxf(all[o], all[o + 2]) + r) / 10.0) + 1):
				for cz in range(floori((minf(all[o + 1], all[o + 3]) - r) / 10.0), floori((maxf(all[o + 1], all[o + 3]) + r) / 10.0) + 1):
					var c := Vector2i(cx, cz)
					if not bands.has(c):
						bands[c] = PackedInt32Array()
					bands[c].append(o)
		_all = all
		_bands = bands
		_foot_lines = lines
		for q in own:
			var o := q * 5
			var a := Vector2(cuts[o], cuts[o + 1])
			var b := Vector2(cuts[o + 2], cuts[o + 3])
			var L := a.distance_to(b)
			if L < 0.01:
				continue
			var r := cuts[o + 4] + 0.02
			var u := (b - a) / L
			var nr := Vector2(-u.y, u.x) * r
			var ring := PackedVector2Array()
			var along := PackedFloat32Array()      # how far from a to b each point of the outline lies
			var n := maxi(1, ceili(L))
			for k in n + 1:
				ring.append(a.lerp(b, float(k) / n) + nr)
				along.append(float(k) / n)
			for k in range(1, 12):
				ring.append(b + nr.rotated(-PI * k / 12.0))
				along.append(1.0)
			for k in n + 1:
				ring.append(b.lerp(a, float(k) / n) - nr)
				along.append(1.0 - float(k) / n)
			for k in range(1, 12):
				ring.append(a - nr.rotated(-PI * k / 12.0))
				along.append(0.0)
			var m := ring.size()
			for k in m:
				var p0 := ring[k]
				var p1 := ring[(k + 1) % m]
				var t0 := along[k]
				var t1 := along[(k + 1) % m]
				var in0 := _in_band(all, bands, o, p0)
				var in1 := _in_band(all, bands, o, p1)
				if in0 and in1:
					continue
				if in0 or in1:
					# only as far as the other band's edge
					var lo := 0.0
					var hi := 1.0
					for it in 6:
						var mid := (lo + hi) * 0.5
						if _in_band(all, bands, o, p0.lerp(p1, mid)) == in0:
							lo = mid
						else:
							hi = mid
					if in0:
						p0 = p0.lerp(p1, hi)
						t0 = lerpf(t0, t1, hi)
					else:
						p1 = p0.lerp(p1, lo)
						t1 = lerpf(t0, t1, lo)
				if p0.distance_to(p1) < 0.03:
					continue
				var e0 := lerpf(cut_h[q * 2], cut_h[q * 2 + 1], t0) - 0.12
				var e1 := lerpf(cut_h[q * 2], cut_h[q * 2 + 1], t1) - 0.12
				var f0 := _floor_at(dg, p0, e0 + 0.12)
				var f1 := _floor_at(dg, p1, e1 + 0.12)
				var g0 := dg.edge_height(p0)
				var g1 := dg.edge_height(p1)
				var pm := (p0 + p1) * 0.5
				var c0 := a.lerp(b, t0)
				var c1 := a.lerp(b, t1)
				# the floor: from the road's edge out to the face (a step outwards from the middle, the road covers the rest),
				# not over a lower road
				var i0 := c0.lerp(p0, 0.6)
				var i1 := c1.lerp(p1, 0.6)
				if not _runs_through(lines, dg.index, (i0 + i1 + p0 + p1) * 0.25, minf(f0, f1) - 8.0, minf(f0, f1) - 0.1):
					var j0 := _floor_at(dg, i0, lerpf(cut_h[q * 2], cut_h[q * 2 + 1], t0))
					var j1 := _floor_at(dg, i1, lerpf(cut_h[q * 2], cut_h[q * 2 + 1], t1))
					# (in steps where it slopes: a straight piece stood out of the dip in the tarmac above it)
					var steps := 4 if absf(j0 - f0) + absf(j1 - f1) > 0.1 else 1
					for w in range(1, steps + 1):
						var w0 := i0.lerp(p0, float(w - 1) / steps)
						var w1 := i1.lerp(p1, float(w - 1) / steps)
						var v0 := i0.lerp(p0, float(w) / steps)
						var v1 := i1.lerp(p1, float(w) / steps)
						var k0 := f0 if w == steps else _floor_at(dg, v0, lerpf(cut_h[q * 2], cut_h[q * 2 + 1], t0))
						var k1 := f1 if w == steps else _floor_at(dg, v1, lerpf(cut_h[q * 2], cut_h[q * 2 + 1], t1))
						back.tri(V(w0, j0), V(w1, j1), V(v1, k1), Vector3.UP, grass)
						back.tri(V(w0, j0), V(v1, k1), V(v0, k0), Vector3.UP, grass)
						j0 = k0
						j1 = k1
				var u0 := dg.grid_height(p0)      # (under a strip that runs out there, too)
				var u1 := dg.grid_height(p1)
				if minf(u0 - e0, u1 - e1) < -0.1:
					# the ground beside it lies lower than the road in the band (it comes out on a slope there): a face the
					# other way, from the floor down to the ground
					if not _runs_through(lines, dg.index, pm, minf(u0, u1) - 0.4, maxf(f0, f1) - 0.4, dg):
						var out := pm - (a.lerp(b, t0) + a.lerp(b, t1)) * 0.5
						var n_out := Vector3(out.x, 0.0, out.y).normalized()
						var d0 := minf(u0 - 0.2, f0)
						var d1 := minf(u1 - 0.2, f1)
						back.tri(V(p0, d0), V(p1, d1), V(p1, f1), n_out, grass)
						back.tri(V(p0, d0), V(p1, f1), V(p0, f0), n_out, grass)
				if maxf(g0 - f0, g1 - f1) < 0.04:
					continue
				# (where other paving covers the lowered floor, the face would stand up through it)
				if minf(f0 - e0, f1 - e1) < -0.05 and _runs_through(lines, dg.index, pm, minf(f0, f1) - 0.3, maxf(g0, g1) + 0.3):
					continue
				if _runs_through(lines, dg.index, pm, minf(f0, f1) - 0.4, maxf(g0, g1) - 0.35, dg):
					continue
				var n_in := (c0 + c1) * 0.5 - pm
				var n3 := Vector3(n_in.x, 0.0, n_in.y).normalized()
				# (the Leigh Road underpass: under the road and its pavement the face ends below the kerb, or it shows through as strips of grass)
				if pm.distance_to(Vector2(-1882.7, -2389.9)) < 7.0:
					g0 -= 0.16 if _under_paving(lines, dg.index, p0, g0) else 0.0
					g1 -= 0.16 if _under_paving(lines, dg.index, p1, g1) else 0.0
				g0 = maxf(g0, f0)
				g1 = maxf(g1, f1)
				back.tri(V(p0, f0), V(p1, f1), V(p1, g1), n3, grass)
				back.tri(V(p0, f0), V(p1, g1), V(p0, g0), n3, grass)
		for e: Array in feet:
			var a: Vector2 = e[0]
			var b: Vector2 = e[1]
			var n := maxi(1, ceili(a.distance_to(b) / 2.5))
			for k in n:
				var p0 := a.lerp(b, float(k) / n)
				var p1 := a.lerp(b, float(k + 1) / n)
				var y0 := lerpf(e[2], e[3], float(k) / n)
				var y1 := lerpf(e[2], e[3], float(k + 1) / n)
				var g0 := minf(dg.grid_height(p0) - 0.2, y0)
				var g1 := minf(dg.grid_height(p1) - 0.2, y1)
				if y0 - g0 < 0.05 and y1 - g1 < 0.05:
					continue
				if _in_band(all, bands, -1, (p0 + p1) * 0.5 + Vector2(e[4].x, e[4].z) * 0.1) or _runs_through(lines, dg.index, (p0 + p1) * 0.5, -INF, INF):
					continue
				if e.size() > 5:
					back.tri(V(p0, g0), V(p1, g1), V(p1, y1), e[4], grass)      # the slope's foot
					back.tri(V(p0, g0), V(p1, y1), V(p0, y0), e[4], grass)
					continue
				quad(conc, V(p0, g0), V(p1, g1), V(p1, y1), V(p0, y0), e[4], wall_col, true)

	## Where the ground is ignored (below: cuttings and tunnels, the next tiles' cuttings too) a footway had nothing solid of
	## its own, and the player fell through it. There the drawn footway is solid itself, but not in a car lane.
	func foot_floor(foot: PackedVector3Array, faces := PackedVector3Array(), dg: Drawn = null, blocks: Array = []) -> void:
		var before := colli.v.size()
		var all := _all.duplicate()
		all.append_array(below)
		if all.is_empty():
			return
		var cells := {}      # 10 m cells -> first numbers in all
		for o in range(0, all.size(), 5):
			var r := all[o + 4]
			for cx in range(floori((minf(all[o], all[o + 2]) - r) / 10.0), floori((maxf(all[o], all[o + 2]) + r) / 10.0) + 1):
				for cz in range(floori((minf(all[o + 1], all[o + 3]) - r) / 10.0), floori((maxf(all[o + 1], all[o + 3]) + r) / 10.0) + 1):
					var c := Vector2i(cx, cz)
					if not cells.has(c):
						cells[c] = PackedInt32Array()
					cells[c].append(o)
		for k in range(0, foot.size() - 2, 3):
			var a := foot[k]
			var b := foot[k + 1]
			var c := foot[k + 2]
			var near := PackedInt32Array()
			for cx in range(floori(minf(a.x, minf(b.x, c.x)) / 10.0), floori(maxf(a.x, maxf(b.x, c.x)) / 10.0) + 1):
				for cz in range(floori(minf(a.z, minf(b.z, c.z)) / 10.0), floori(maxf(a.z, maxf(b.z, c.z)) / 10.0) + 1):
					near.append_array(cells.get(Vector2i(cx, cz), PackedInt32Array()))
			if not near.is_empty():
				_foot_piece(a, b, c, all, near, 0)
		_foot_subways()
		_foot_blocks = blocks
		_foot_all = all
		_foot_cells = cells
		_foot_index = dg.index if dg != null else null
		_foot_tile = Rect2(dg.i * Terrain.TILE, dg.j * Terrain.TILE, Terrain.TILE, Terrain.TILE) if dg != null else Rect2(-1e6, -1e6, 2e6, 2e6)
		_foot_lay(faces, before)
		if dg != null and not rim.is_empty():
			_foot_mound(foot, faces, dg, all, cells, before)
		_foot_layers(before)
		roofs = null
		lids = null

	## Under a road or slab that a path runs into, its floor rose until the walker hung between the two and could not get out
	## again (his capsule is 1.38 m tall and hangs 0.4 m over his feet: player.gd). So nothing of the floor or the mound is laid
	## where a standing player has not this much room.
	const FOOT_ROOM := 1.9         # (he is 1.78 tall)
	const FOOT_STEP := 0.4         # what is not higher than this over it he steps onto
	const FOOT_SHUT := 1.2         # under a slab this low nobody gets in
	var next_lanes := 0            # the first so many lanes in cut_segs are the next tiles' roads: solid over there, not in colli
	var roofs: FootBins = null     # all that is solid here, but the ground
	var lids: FootBins = null      # the ground: solid outside the bands
	var laid := PackedVector3Array()       # the floor's pieces, before that is looked at
	var _foot_blocks := []         # the buildings' solid
	var _foot_all := PackedFloat32Array()
	var _foot_cells := {}
	var _foot_lines := []          # every road and path at ground level, the next tiles' too
	var _foot_index: VergeIndex = null
	var _foot_tile := Rect2()
	const FOOT_EDGE := 15.0        # so far in from the tile's edge the next tile's roads can reach
	func _foot_solid(before: int) -> PackedVector3Array:
		var solid := colli.v.slice(0, before)
		for b: PackedVector3Array in _foot_blocks:
			solid.append_array(b)
		return solid

	## The squares of FootBins that triangles lie in.
	static func _foot_squares(v: PackedVector3Array) -> Dictionary:
		var want := {}
		for k in range(0, v.size() - 2, 3):
			var a := v[k]
			var b := v[k + 1]
			var c := v[k + 2]
			for cx in range(floori(minf(a.x, minf(b.x, c.x)) / FootBins.FAR), floori(maxf(a.x, maxf(b.x, c.x)) / FootBins.FAR) + 1):
				for cz in range(floori(minf(a.z, minf(b.z, c.z)) / FootBins.FAR), floori(maxf(a.z, maxf(b.z, c.z)) / FootBins.FAR) + 1):
					want[Vector2i(cx, cz)] = true
		return want

	func _foot_lay(faces: PackedVector3Array, before: int) -> void:
		if laid.is_empty():
			return
		# (once for the mound, too, which starts from the rim)
		var want := {}
		var r := ceili((FOOT_FAR + 6.0) / FootBins.FAR)
		for q in rim:
			var at := Vector2i(floori(q.x / FootBins.FAR), floori(q.z / FootBins.FAR))
			if not want.has(at):
				want[at] = true
		for at: Vector2i in want.keys():
			for cx in range(-r, r + 1):
				for cz in range(-r, r + 1):
					want[at + Vector2i(cx, cz)] = true
		if not want.is_empty():
			lids = FootBins.new(faces, 0, want, 0.02)
		want.merge(_foot_squares(laid))
		roofs = FootBins.new(_foot_solid(before), 0, want, 0.02)
		for k in range(0, laid.size(), 3):
			_foot_tri(laid[k], laid[k + 1], laid[k + 2])
		laid.clear()
	## Floors that lie over one another (two paths): the lower one is not laid where the upper leaves it too little room.
	func _foot_layers(before: int) -> void:
		var made := colli.v.slice(before)
		if made.is_empty():
			return
		roofs = FootBins.new(made, 0, _foot_squares(made), 0.02)
		lids = null
		next_lanes = 0
		colli.v.resize(before)
		colli_car.resize(before / 3)
		for k in range(0, made.size(), 3):
			_foot_tri(made[k], made[k + 1], made[k + 2])

	## The room over a floor at q: up to the lowest solid thing over it that is no step, or INF. up, lid: only these triangles of
	## roofs and lids are looked at.
	func _foot_room(q: Vector3, up = null, lid = null, next := true) -> float:
		var top := roofs.over(q.x, q.z, q.y + FOOT_STEP, up)
		var p := Vector2(q.x, q.z)
		if next and not _foot_tile.grow(-FOOT_EDGE).has_point(p):
			top = minf(top, _foot_next(p, q.y))
			for si: int in cut_grid.get(Vector2i(floori(q.x / 20.0), floori(q.z / 20.0)), []):
				if si >= next_lanes:
					break
				var o := si * 8
				var a := Vector2(cut_segs[o], cut_segs[o + 1])
				var d := Vector2(cut_segs[o + 2], cut_segs[o + 3]) - a
				var t := clampf((p - a).dot(d) / maxf(d.length_squared(), 1e-4), 0.0, 1.0)
				var h := lerpf(cut_segs[o + 4], cut_segs[o + 5], t) + 0.04
				if h > q.y + FOOT_STEP and h < top and p.distance_to(a + d * t) <= cut_segs[o + 6]:
					top = h
		if lids != null and top - q.y >= FOOT_ROOM and (lid == null or not lid.is_empty()):
			var h := lids.over(q.x, q.z, q.y + FOOT_STEP, lid)
			if h - q.y < FOOT_ROOM and not _foot_open(p):
				top = h
		return top - q.y

	## The surface of a next tile's road or pavement that lies over y at p, or INF.
	func _foot_next(p: Vector2, y: float) -> float:
		var out := INF
		if _foot_index == null or next_lanes == 0:
			return out
		var cell: PackedInt32Array = _foot_index.grid.get(Vector2i(floori(p.x / VergeIndex.CELL), floori(p.y / VergeIndex.CELL)), PackedInt32Array())
		for k in range(0, cell.size(), 2):
			var l: VergeLine = _foot_lines[cell[k]]
			if l.foot or l.of == Vector2i((_foot_tile.position / Terrain.TILE).round()):
				continue
			var s := cell[k + 1]
			var a := l.p[s]
			var d := l.p[s + 1] - a
			var t := clampf((p - a).dot(d) / maxf(d.length_squared(), 1e-6), 0.0, 1.0)
			var off := p.distance_to(a + d * t)
			if off <= maxf(l.half, l.outer.y if d.cross(p - a) > 0.0 else l.outer.x):
				var h := lerpf(l.h[s], l.h[s + 1], t) + (l.y_in if off <= l.half else l.y_out)
				if h > y + FOOT_STEP and h < out:
					out = h
		return out

	## True where the ground is not solid to him: in a band of below. (the next tiles' are known only as cuts)
	func _foot_open(p: Vector2) -> bool:
		if not _foot_tile.grow(-FOOT_EDGE).has_point(p):
			return _in_band(_foot_all, _foot_cells, -1, p)
		for o: int in _foot_cells.get(Vector2i(floori(p.x / 10.0), floori(p.y / 10.0)), PackedInt32Array()):
			if o >= _foot_all.size() - below.size():
				var a := Vector2(_foot_all[o], _foot_all[o + 1])
				var b := Vector2(_foot_all[o + 2], _foot_all[o + 3])
				if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < _foot_all[o + 4]:
					return true
		return false

	## Lays a triangle of floor, without its parts that have too little room (looked at every quarter of a metre).
	func _foot_tri(a: Vector3, b: Vector3, c: Vector3) -> void:
		var up := roofs.above(a, b, c)
		var lid := lids.above(a, b, c) if lids != null else PackedInt32Array()
		var next := false
		if next_lanes > 0:
			var inner := _foot_tile.grow(-FOOT_EDGE)
			for q: Vector3 in [a, b, c]:
				next = next or not inner.has_point(Vector2(q.x, q.z))
		if up.is_empty() and lid.is_empty() and not next:
			ctri(a, b, c)
		else:
			_foot_part(a, b, c, up, lid, next)

	func _foot_part(a: Vector3, b: Vector3, c: Vector3, up: PackedInt32Array, lid: PackedInt32Array, next: bool) -> void:
		var long := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
		var n := maxi(1, ceili(long / 0.25))
		var small := long <= 0.3 or (b - a).cross(c - a).length_squared() <= 4e-4
		var room := _foot_room((a + b + c) / 3.0, up, lid, next)
		var some := room < FOOT_ROOM      # (low somewhere, and free somewhere: no need to look further)
		var free := not some
		var tight := some and room > FOOT_SHUT
		for i in n + 1:
			for j in n + 1 - i:
				if some and free and not small:
					break
				room = _foot_room(a + (b - a) * (float(i) / n) + (c - a) * (float(j) / n), up, lid, next)
				some = some or room < FOOT_ROOM
				free = free or room >= FOOT_ROOM
				tight = tight or (room < FOOT_ROOM and room > FOOT_SHUT)
		# (before the edge of a slab that shuts him out the floor stays whole: a gap there would be a step more to climb)
		if not some or (small and free and not tight):
			ctri(a, b, c)
		elif free and not small:
			# (halved across its longest side: many are long and thin)
			if a.distance_to(b) < long:
				if b.distance_to(c) == long:
					var p := a
					a = b
					b = c
					c = p
				else:
					var p := a
					a = c
					c = b
					b = p
			var m := (a + b) * 0.5
			_foot_part(a, m, c, up, lid, next)
			_foot_part(m, b, c, up, lid, next)
	## The parts of a footway's triangle that lie in one of the bands near (all: ax az bx bz radius), to about a metre.
	func _foot_piece(a: Vector3, b: Vector3, c: Vector3, all: PackedFloat32Array, near: PackedInt32Array, depth: int) -> void:
		var t := PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])
		var touch := PackedInt32Array()
		var whole := false
		for o in near:
			var u := Vector2(all[o], all[o + 1])
			var v := Vector2(all[o + 2], all[o + 3])
			var r := all[o + 4]
			var n := 0
			for q in t:
				if Geometry2D.get_closest_point_to_segment(q, u, v).distance_squared_to(q) < r * r:
					n += 1
			if n == 3:
				whole = true
				break
			if n == 0 and not Geometry2D.is_point_in_polygon(u, t):
				for k in 3:
					var cp := Geometry2D.get_closest_points_between_segments(u, v, t[k], t[(k + 1) % 3])
					if cp[0].distance_squared_to(cp[1]) < r * r:
						n = 1
						break
				if n == 0:
					continue
			touch.append(o)
		if not whole and touch.is_empty():
			return
		var split := depth < 6 and maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) > 1.0
		var cl := cands(a, b, c, 0.0, -1, 0.0) if whole or not split else PackedInt32Array()
		var m := (a + b + c) / 3.0
		if (whole or not split) and (cl.is_empty() or not (_in_way(a, b, c, cl) or in_lane(Vector2(m.x, m.z), m.y, -0.12, 3.2, 0.1, -1, cl))):
			laid.append_array(PackedVector3Array([a, b, c]))
			if not whole:
				rim.append_array(PackedVector3Array([a, b, c]))
		elif split:
			var ab := (a + b) * 0.5
			var bc := (b + c) * 0.5
			var ca := (c + a) * 0.5
			var next := near if whole else touch
			_foot_piece(a, ab, ca, all, next, depth + 1)
			_foot_piece(ab, b, bc, all, next, depth + 1)
			_foot_piece(ca, bc, c, all, next, depth + 1)
			_foot_piece(ab, bc, ca, all, next, depth + 1)

	## Where a subway runs under a road its path is not drawn (a road cuts the paths in it away), so foot_floor() found nothing
	## there, but the walker is in its band and fell. Its floor is laid at the subway's own height. (cuts narrower than any
	## road's are footways')
	func _foot_subways() -> void:
		for q in cuts.size() / 5:
			var o := q * 5
			var half := cuts[o + 4] - 1.15
			if half > 1.1:
				continue
			var a := Vector2(cuts[o], cuts[o + 1])
			var d := Vector2(cuts[o + 2], cuts[o + 3]) - a
			var L := d.length()
			var n := maxi(1, ceili(L))
			var nr := Vector2(-d.y, d.x) / maxf(L, 0.01) * half
			var on := d / maxf(L, 0.01) * 0.2      # (they overlap: no gap at a bend)
			var up := TileBuilder.LAYER_Y[TileBuilder.L_FOOT]
			for k in n:
				var u := a + d * (float(k) / n) - on
				var v := a + d * (float(k + 1) / n) + on
				var yu := lerpf(cut_h[q * 2], cut_h[q * 2 + 1], float(k) / n) + up
				var yv := lerpf(cut_h[q * 2], cut_h[q * 2 + 1], float(k + 1) / n) + up
				# (a road at least half a metre over it)
				if not in_lane((u + v) * 0.5, (yu + yv) * 0.5, 8.0, -0.5, -half):
					continue
				for t: Array in [[V(u + nr, yu), V(v + nr, yv), V(v - nr, yv)], [V(u + nr, yu), V(v - nr, yv), V(u - nr, yu)]]:
					var cl := cands(t[0], t[1], t[2], 0.0, -1, 0.0)
					var m: Vector3 = (t[0] + t[1] + t[2]) / 3.0
					if cl.is_empty() or not (_in_way(t[0], t[1], t[2], cl) or in_lane(Vector2(m.x, m.z), m.y, -0.12, 3.2, 0.1, -1, cl)):
						laid.append_array(PackedVector3Array([t[0], t[1], t[2]]))

	## The floor ends where its band does. Where the drawn path stands clear of the solid ground there, one walked sunk in the
	## path and met the floor's end from the side. So from there the drawn path stays solid until it and the ground meet (FOOT_FAR
	## at most), as the top of a mound that runs down to the ground on every side: it has no edge that stops a walker or a
	## car. It comes down before a carriageway or a lower path, too. rim: corners of the floor's last pieces.
	const FOOT_S := 0.5            # its squares, metres
	const FOOT_SLOPE := 0.7        # its way down along the path (a walker climbs 1.03)
	const FOOT_SIDE := 0.9         # its sides, much as the drawn verge there
	const FOOT_STEEP := 1.6
	const FOOT_GAP := 0.15
	const FOOT_HIGH := 4.0         # a path this far over the ground is a bridge: no mound under that
	const FOOT_HEAD := 2.5         # its sides are not solid further over the ground than this
	const FOOT_FAR := 30.0
	var rim := PackedVector3Array()
	var rails := PackedVector3Array()      # the drawn railways
	func _foot_mound(foot: PackedVector3Array, faces: PackedVector3Array, dg: Drawn, all: PackedFloat32Array, bands: Dictionary, before: int) -> void:
		var start := PackedVector3Array()
		var want := {}
		for q in rim:
			var p := Vector2(q.x, q.z)
			if q.y - dg.grid_height(p) > FOOT_GAP and not _in_band(all, bands, -1, p):
				start.append(q)
				for cx in range(floori((q.x - FOOT_FAR - 6.0) / FootBins.FAR), floori((q.x + FOOT_FAR + 6.0) / FootBins.FAR) + 1):
					for cz in range(floori((q.z - FOOT_FAR - 6.0) / FootBins.FAR), floori((q.z + FOOT_FAR + 6.0) / FootBins.FAR) + 1):
						want[Vector2i(cx, cz)] = true
		rim.clear()
		if start.is_empty():
			return
		var paths := FootBins.new(foot, 0, want)
		var built := FootBins.new(colli.v.slice(0, before), 0, want)
		# (the ground's own grid and the cells laid again are known without looking: the strips come after them)
		var strips := FootBins.new(faces, mini(faces.size(), (Terrain.n - 1) * (Terrain.n - 1) * 6 + dg.relaid.size() * 600), want)
		var tracks := FootBins.new(rails, 0, want)
		var top := {}          # point of the grid -> the drawn path's height there
		var far := {}
		var f := {}            # the mound's
		var g := {}            # the solid ground's
		var cap := {}
		var held := {}         # points in a band
		var todo: Array[Vector2i] = []
		for q in start:
			for e in 4:
				var v := Vector2i(floori(q.x / FOOT_S) + (e & 1), floori(q.z / FOOT_S) + (e >> 1))
				if top.has(v):
					continue
				var y := paths.near(v.x * FOOT_S, v.y * FOOT_S, q.y)
				if is_nan(y):
					continue
				var up := y - _foot_ground(dg, built, strips, v, y)
				if up <= FOOT_GAP or up > FOOT_HIGH:
					continue
				top[v] = y
				far[v] = 0.0
				todo.append(v)
		var k := 0
		while k < todo.size():
			var v := todo[k]
			k += 1
			var y: float = top[v]
			var q := Vector2(v) * FOOT_S
			f[v] = y
			if _in_band(all, bands, -1, q):
				held[v] = true
				continue
			g[v] = _foot_ground(dg, built, strips, v, y)
			var lane := _foot_lane(q, y)
			if not is_nan(lane):
				cap[v] = lane
				continue
			# (another path or a railway crosses under it)
			var low := maxf(paths.under(q.x, q.y, y - 0.42, -INF), tracks.under(q.x, q.y, y - 0.42, -INF))
			if low > g[v] - 0.3:
				cap[v] = maxf(low, g[v])
				continue
			if y - g[v] <= FOOT_GAP:
				continue
			# (it comes down before it has too little room; where a slab lies lower still it runs up to its edge)
			var room := _foot_room(V(q, y))
			if room < FOOT_ROOM and room > FOOT_SHUT:
				cap[v] = g[v]
				continue
			if far[v] > FOOT_FAR or y - g[v] > FOOT_HIGH:
				cap[v] = g[v]
				continue
			for e in 9:
				var w := v + Vector2i(e % 3 - 1, e / 3 - 1)
				if top.has(w):
					continue
				var yw := paths.near(w.x * FOOT_S, w.y * FOOT_S, y)
				if not is_nan(yw):
					top[w] = yw
					far[w] = far[v] + FOOT_S * Vector2(w - v).length()
					todo.append(w)
		# down from it on every side
		k = 0
		while k < todo.size():
			var v := todo[k]
			k += 1
			if held.has(v):
				continue
			for e in 9:
				var w := v + Vector2i(e % 3 - 1, e / 3 - 1)
				if top.has(w) or held.has(w):
					continue
				var y: float = f[v] - FOOT_SIDE * FOOT_S * Vector2(w - v).length()
				if f.get(w, -INF) >= y:
					continue
				var q := Vector2(w) * FOOT_S
				if not f.has(w):
					if _in_band(all, bands, -1, q):
						held[w] = true
						continue
				f[w] = y
				g[w] = _foot_ground(dg, built, strips, w, y)
				if y <= g[w]:
					continue
				var low := _foot_lane(q, y)
				if is_nan(low):
					# (built: pavements)
					low = maxf(paths.under(q.x, q.y, y - 0.3, -INF), built.under(q.x, q.y, y - 0.3, -INF))
					if low < g[w] - 0.5:
						low = NAN
				if is_nan(low):
					low = tracks.under(q.x, q.y, y + 0.3)
					if low < g[w] - 0.3:
						low = NAN
				# (where the ground falls away beside it the slope would run on ever higher over that)
				if is_nan(low):
					var room := _foot_room(V(q, y))
					if y - g[w] > FOOT_HEAD or (room < FOOT_ROOM and room > FOOT_SHUT):
						low = g[w]
				if is_nan(low):
					todo.append(w)
				else:
					cap[w] = maxf(low, g[w])
		# and down before what it may not cover: gently along the path, as a steep bank beside it
		for along: bool in [false, true]:
			var down: Array[Vector2i] = []
			for v: Vector2i in cap:
				if top.has(v) == along:
					f[v] = minf(f[v], cap[v])
					down.append(v)
			k = 0
			while k < down.size():
				var v := down[k]
				k += 1
				for e in 9:
					var w := v + Vector2i(e % 3 - 1, e / 3 - 1)
					if held.has(w) or not f.has(w) or (not along and top.has(w)):
						continue
					var y: float = f[v] + (FOOT_SLOPE if along else FOOT_STEEP) * FOOT_S * Vector2(w - v).length()
					if f[w] > y + 0.001:
						f[w] = y
						down.append(w)
		for v: Vector2i in f:
			for e in 4:
				# (each square once: from its first corner that is there)
				var c := v - Vector2i(e & 1, e >> 1)
				var first := true
				for d in e:
					if f.has(c + Vector2i(d & 1, d >> 1)):
						first = false
				if first:
					_foot_square(c, f, g)

	func _foot_square(c: Vector2i, f: Dictionary, g: Dictionary) -> void:
		var at: Array[Vector2i] = []
		for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			if f.has(c + d):
				at.append(c + d)
		for t in range(1, at.size() - 1):
			var three: Array[Vector2i] = [at[0], at[t], at[t + 1]]
			var p: Array[Vector3] = []
			var clear := false
			for v in three:
				p.append(V(Vector2(v) * FOOT_S, f[v]))
				if g.has(v) and f[v] > g[v] + 0.01:
					clear = true
			if not clear:
				continue
			if not _in_way(p[0], p[1], p[2], cands(p[0], p[1], p[2], 0.0, -1, 0.0)):
				p.append((p[0] + p[1] + p[2]) / 3.0)
				for q in p:
					if in_lane(Vector2(q.x, q.z), q.y, -0.05, 3.3, 0.0):
						clear = false
				if clear:
					_foot_tri(p[0], p[1], p[2])

	## The solid ground at a point of the mound's grid, or what is built there, if it lies under y or a little over it.
	func _foot_ground(dg: Drawn, built: FootBins, strips: FootBins, v: Vector2i, y: float) -> float:
		var q := Vector2(v) * FOOT_S
		var best := dg.grid_height(q)
		var fx := (q.x - dg.i * Terrain.TILE) / Terrain.res
		var fz := (q.y - dg.j * Terrain.TILE) / Terrain.res
		var cell = dg.relaid.get(floori(fz) * Terrain.n + floori(fx)) if fx >= 0.0 and fx < Terrain.n - 1 else null
		if cell != null:
			best = (cell as PackedFloat32Array)[mini(roundi((fz - floorf(fz)) * 10.0), 10) * 11 + mini(roundi((fx - floorf(fx)) * 10.0), 10)]
		return maxf(best, maxf(built.under(q.x, q.y, y + 0.3, -INF), strips.under(q.x, q.y, y + 0.3, -INF)))

	## The surface of the carriageway at q (0.8 m beside it, too) that a floor at y would lie on or hang over, or NAN.
	func _foot_lane(q: Vector2, y: float) -> float:
		var out := NAN
		for si: int in car_grid.get(Vector2i(floori(q.x / 20.0), floori(q.y / 20.0)), PackedInt32Array()):
			var o := si * SP
			var a := Vector2(sp[o], sp[o + 1])
			var d := Vector2(sp[o + 2], sp[o + 3])
			var t := clampf((q - a).dot(d) * sp[o + 4], 0.0, 1.0)
			if q.distance_to(a + d * t) > sp[o + 7] + 0.8:
				continue
			var h := lerpf(sp[o + 5], sp[o + 6], t) - 0.1      # (a little under its tarmac)
			if h < y + 0.5 and h > y - 6.0 and not h < out:
				out = h
		return out

	## Triangles by the places they lie in, for asking their heights at a point. Only those in the squares of want (FAR metres).
	class FootBins:
		const FAR := 16.0
		const CELL := 2.0
		var v: PackedVector3Array
		var flat := 0.4      # steeper ones are walls, and not looked at
		var far := {}
		var close := {}

		func _init(src: PackedVector3Array, from: int, want: Dictionary, wall := 0.4) -> void:
			flat = wall
			v = src
			var lo := Vector2(INF, INF)
			var hi := -lo
			for c: Vector2i in want:
				lo = lo.min(Vector2(c) * FAR)
				hi = hi.max(Vector2(c + Vector2i.ONE) * FAR)
				far[c] = PackedInt32Array()
			for k in range(from, v.size() - 2, 3):
				var a := v[k]
				# (nearly all lie elsewhere; no triangle is longer than 200 m)
				if a.x < lo.x - 200.0 or a.x > hi.x + 200.0 or a.z < lo.y - 200.0 or a.z > hi.y + 200.0:
					continue
				var b := v[k + 1]
				var c := v[k + 2]
				var x1 := maxf(a.x, maxf(b.x, c.x))
				var z1 := maxf(a.z, maxf(b.z, c.z))
				var x0 := minf(a.x, minf(b.x, c.x))
				var z0 := minf(a.z, minf(b.z, c.z))
				if x1 < lo.x or x0 > hi.x or z1 < lo.y or z0 > hi.y:
					continue
				for cx in range(floori((x0 - 0.4) / FAR), floori((x1 + 0.4) / FAR) + 1):
					for cz in range(floori((z0 - 0.4) / FAR), floori((z1 + 0.4) / FAR) + 1):
						var at := Vector2i(cx, cz)
						if far.has(at):
							far[at].append(k)

		func _here(x: float, z: float) -> PackedInt32Array:
			var at := Vector2i(floori(x / CELL), floori(z / CELL))
			if close.has(at):
				return close[at]
			var out := PackedInt32Array()
			var lo := Vector2(at) * CELL - Vector2(0.4, 0.4)
			var hi := lo + Vector2(CELL + 0.8, CELL + 0.8)
			for k: int in far.get(Vector2i(floori(x / FAR), floori(z / FAR)), PackedInt32Array()):
				var a := v[k]
				var b := v[k + 1]
				var c := v[k + 2]
				if maxf(a.x, maxf(b.x, c.x)) < lo.x or minf(a.x, minf(b.x, c.x)) > hi.x or maxf(a.z, maxf(b.z, c.z)) < lo.y or minf(a.z, minf(b.z, c.z)) > hi.y:
					continue
				if absf((b - a).cross(c - a).normalized().y) > flat:      # (no walls)
					out.append(k)
			close[at] = out
			return out

		## The height at x, z of triangle k, or NAN if they lie further than wide from it.
		func _height(k: int, x: float, z: float, wide: float) -> float:
			var a := v[k]
			var b := v[k + 1] - a
			var c := v[k + 2] - a
			var d := b.x * c.z - c.x * b.z
			if absf(d) < 1e-5:
				return NAN
			var px := x - a.x
			var pz := z - a.z
			var s := (px * c.z - c.x * pz) / d
			var t := (b.x * pz - px * b.z) / d
			if s < -0.001 or t < -0.001 or s + t > 1.001:
				if wide <= 0.0:
					return NAN
				var q := Vector2(px, pz)
				var b2 := Vector2(b.x, b.z)
				var c2 := Vector2(c.x, c.z)
				var best := INF
				for e: Array in [[Vector2.ZERO, b2], [b2, c2], [c2, Vector2.ZERO]]:
					best = minf(best, Geometry2D.get_closest_point_to_segment(q, e[0], e[1]).distance_squared_to(q))
				if best > wide * wide:
					return NAN
			return a.y + s * b.y + t * c.y

		## The height nearest to y, within half a metre of it, there or up to 0.35 m beside.
		func near(x: float, z: float, y: float) -> float:
			var out := NAN
			var off := 0.5
			for k in _here(x, z):
				var h := _height(k, x, z, 0.35)
				if absf(h - y) < off:
					off = absf(h - y)
					out = h
			return out

		## The least height over y (of the triangles in some, if given), or INF.
		func over(x: float, z: float, y: float, some = null) -> float:
			var out := INF
			for k: int in (some if some != null else _here(x, z)):
				var h := _height(k, x, z, 0.0)
				if h > y and h < out:
					out = h
			return out

		## The triangles that may lie too low over a triangle of floor.
		func above(a: Vector3, b: Vector3, c: Vector3) -> PackedInt32Array:
			var out := PackedInt32Array()
			var lo := a.min(b).min(c)
			var hi := a.max(b).max(c)
			# (what only touches its outline does not count)
			lo += Vector3(0.005, 0.0, 0.005)
			hi -= Vector3(0.005, 0.0, 0.005)
			for cx in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
				for cz in range(floori(lo.z / CELL), floori(hi.z / CELL) + 1):
					for k in _here((cx + 0.5) * CELL, (cz + 0.5) * CELL):
						var p := v[k]
						var q := v[k + 1]
						var r := v[k + 2]
						if maxf(p.y, maxf(q.y, r.y)) <= lo.y + FOOT_STEP or minf(p.y, minf(q.y, r.y)) >= hi.y + FOOT_ROOM:
							continue
						if maxf(p.x, maxf(q.x, r.x)) < lo.x or minf(p.x, minf(q.x, r.x)) > hi.x or maxf(p.z, maxf(q.z, r.z)) < lo.z or minf(p.z, minf(q.z, r.z)) > hi.z:
							continue
						if not out.has(k):
							out.append(k)
			return out
		## The greatest height not over y, or none.
		func under(x: float, z: float, y: float, none := NAN) -> float:
			var out := none
			for k in _here(x, z):
				var h := _height(k, x, z, 0.0)
				if h <= y and not h < out:
					out = h
			return out

	## The floor of a cut-away band at q, 12 cm under its road (at height y there) and under any lower road, path or pavement there.
	func _floor_at(dg: Drawn, q: Vector2, y: float) -> float:
		var best := y
		var cell: PackedInt32Array = dg.index.grid.get(Vector2i(floori(q.x / VergeIndex.CELL), floori(q.y / VergeIndex.CELL)), PackedInt32Array())
		for k in range(0, cell.size(), 2):
			var l: VergeLine = dg.index.lines[cell[k]]
			var s := cell[k + 1]
			var a := l.p[s]
			var d := l.p[s + 1] - a
			var t := clampf((q - a).dot(d) / maxf(d.length_squared(), 1e-6), 0.0, 1.0)
			var off := q.distance_to(a + d * t)
			var top := lerpf(l.h[s], l.h[s + 1], t) + (l.y_in if off <= l.half else l.y_out)
			if top < best and top > y - 2.5 and off < maxf(l.half, l.outer.y if d.cross(q - a) > 0.0 else l.outer.x):
				best = top
		# (twice: first down to the lane it lies on, then from there as the tarmac of that lane is eased)
		return _eased(q, minf(_eased(q, y, 0.0), _eased(q, best, 0.0)), 0.0) - 0.12

	## The ground is not drawn under tarmac (road_mask): where the grid stands over the road along its edge, and no
	## strip leads up to it, its cut edge hung over an open slot. A bank face from the road up to it closes that.
	func close_edges(dg: Drawn, road_mask: Array) -> void:
		var tile := Rect2(dg.i * Terrain.TILE, dg.j * Terrain.TILE, Terrain.TILE, Terrain.TILE)
		for line: Array in road_mask:
			var p: PackedVector2Array = line[0]
			var hts: PackedFloat32Array = line[2]
			if hts.size() != p.size():
				continue
			var R := float(line[1]) * 0.5 - 0.02
			for s in p.size() - 1:
				var a := p[s]
				var b := p[s + 1]
				var L := a.distance_to(b)
				if L < 0.05 or not Rect2(a, Vector2.ZERO).expand(b).grow(R).intersects(tile):
					continue
				var nr := Vector2(-(b - a).y, (b - a).x) / L
				var n := maxi(1, ceili(L / 1.5))
				for side: float in [-1.0, 1.0]:
					var e := nr * R * side
					for k in n:
						_edge_face(dg, tile, a.lerp(b, float(k) / n), a.lerp(b, float(k + 1) / n), e, e, lerpf(hts[s], hts[s + 1], float(k) / n), lerpf(hts[s], hts[s + 1], float(k + 1) / n))
				# the round end of the line, and the wedge outside a bend
				if s == 0:
					_edge_arc(dg, tile, a, nr * R, PI, hts[0])
				if s == p.size() - 2:
					_edge_arc(dg, tile, b, -nr * R, PI, hts[s + 1])
				else:
					var turn := (b - a).angle_to(p[s + 2] - b)
					if absf(turn) > 0.03:
						_edge_arc(dg, tile, b, nr * (-R if turn > 0.0 else R), turn, hts[s + 1])
		_pave_sides(dg, tile)

	## The outer side of a pavement that stands clear above the ground beside it, behind its strip (which is left out where
	## another road's pavement is near): or one looks in under the slabs. None where it stands high enough to walk under, or
	## over another way or its pavement: it hung there as a curtain of grass.
	func _pave_sides(dg: Drawn, tile: Rect2) -> void:
		for l: VergeLine in dg.index.lines:
			var kk := l.kinds()
			for s in l.p.size() - 1:
				var a := l.p[s]
				var b := l.p[s + 1]
				var L := a.distance_to(b)
				if kk[s] == 2 or L < 0.05 or not Rect2(a, Vector2.ZERO).expand(b).grow(6.0).intersects(tile):
					continue
				var nr := Vector2(-(b - a).y, (b - a).x) / L
				var n := maxi(1, ceili(L / 1.5))
				for side in 2:
					var w := l.outer.x if side == 0 else l.outer.y
					if w < l.half + 0.3:
						continue
					var u := -nr if side == 0 else nr
					for k in n:
						var q0 := a.lerp(b, float(k) / n) + u * w
						var q1 := a.lerp(b, float(k + 1) / n) + u * w
						var y0 := _eased(q0, lerpf(l.h[s], l.h[s + 1], float(k) / n) + l.y_out - 0.01, 0.3)
						var y1 := _eased(q1, lerpf(l.h[s], l.h[s + 1], float(k + 1) / n) + l.y_out - 0.01, 0.3)
						var at := (q0 + q1) * 0.5 + u * 0.15
						var g0 := dg.grid_height(q0)
						var g1 := dg.grid_height(q1)
						if minf(g0 - y0, g1 - y1) > -0.4 or minf(g0 - y0, g1 - y1) < -1.8 or not tile.has_point(at) or _in_band(_all, _bands, -1, at):
							continue
						if _runs_through(dg.index.lines, dg.index, at, minf(g0, g1) - 1.0, maxf(y0, y1) + 0.5):
							continue
						var n3 := Vector3(u.x, 0.0, u.y)
						back.tri(V(q0, minf(g0, y0) - 0.1), V(q1, minf(g1, y1) - 0.1), V(q1, y1), n3, grass)
						back.tri(V(q0, minf(g0, y0) - 0.1), V(q1, y1), V(q0, y0), n3, grass)

	## The height y of a surface's edge at q after it is eased down to a lower road there, as merged_height() does; a road less
	## than less_by under it is its own.
	func _eased(q: Vector2, y: float, less_by: float) -> float:
		var best := y
		var cell = car_grid.get(Vector2i(floori(q.x / 20.0), floori(q.y / 20.0)))
		if cell == null:
			return y
		for si: int in cell:
			# (most are the road's own lanes, or too far above or below: known without looking where q lies)
			if sr[si * SR + 10] - 1e-6 >= y - less_by or sr[si * SR + 11] + 1e-6 < y - 2.5:
				continue
			var o := si * SP
			var d := Vector2(sp[o + 2], sp[o + 3])
			var r := q - Vector2(sp[o], sp[o + 1])
			var t := clampf(r.dot(d) * sp[o + 4], 0.0, 1.0)
			var off := (r - d * t).length()
			var h := lerpf(sp[o + 5], sp[o + 6], t) + 0.04
			if off < sp[o + 7] + BLEND and h < y - less_by and h >= y - 2.5:
				best = minf(best, lerpf(slip_height(q.x, q.y, h, y), y, smoothstep(0.0, 1.0, maxf(0.0, off - sp[o + 7]) / BLEND)))
		return best

	## close_edges() round a point q of a line: from the edge at q + e through the angle turn.
	func _edge_arc(dg: Drawn, tile: Rect2, q: Vector2, e: Vector2, turn: float, y: float) -> void:
		var n := maxi(1, ceili(absf(turn) / 0.35))
		for k in n:
			_edge_face(dg, tile, q, q, e.rotated(turn * k / n), e.rotated(turn * (k + 1) / n), y, y, true)

	## One piece of the bank face along a road's edge, from q0 + e0 to q1 + e1 (q on its centre line, at heights y0, y1).
	func _edge_face(dg: Drawn, tile: Rect2, q0: Vector2, q1: Vector2, e0: Vector2, e1: Vector2, y0: float, y1: float, at_end := false) -> void:
		if bake == null:
			_edge_face_0(dg, tile, q0, q1, e0, e1, y0, y1, at_end)
		elif bake.rec:
			var n0 := back.v.size()
			_edge_face_0(dg, tile, q0, q1, e0, e1, y0, y1, at_end)
			bake.note_edge(back.v.size() > n0)
		elif not bake.no_edge():
			_edge_face_0(dg, tile, q0, q1, e0, e1, y0, y1, at_end)

	func _edge_face_0(dg: Drawn, tile: Rect2, q0: Vector2, q1: Vector2, e0: Vector2, e1: Vector2, y0: float, y1: float, at_end := false) -> void:
		var g0 := dg.grid_height(q0 + e0)
		var g1 := dg.grid_height(q1 + e1)
		if maxf(g0 - y0, g1 - y1) < 0.04:
			# the ground a little under the road's edge, and no strip beside it (there is none round a road's end): the edge of the road itself, or
			# one looks in under the tarmac through the gap
			if minf(g0 - y0, g1 - y1) < 0.03:
				var out := (e0 + e1).normalized()
				var at := (q0 + q1 + e0 + e1) * 0.5 + out * 0.1
				var t0 := _eased(q0 + e0, y0 + 0.04, 0.05)      # (as the tarmac is drawn)
				var t1 := _eased(q1 + e1, y1 + 0.04, 0.05)
				var y := (t0 + t1) * 0.5
				# (none where another road's tarmac goes on, with the ground close under it: it stood up through that as a thin curved line of grass)
				if tile.has_point(at) and (at_end or dg.edge_height(at) < y - 0.02) and maxf(t0 - minf(g0, y0), t1 - minf(g1, y1)) > 0.0 \
						and not (minf(g0 - y0, g1 - y1) > -0.35 and in_lane(q0 + e0 + out * 0.1, y0, 0.3, 0.35, 0.0) and in_lane(q1 + e1 + out * 0.1, y1, 0.3, 0.35, 0.0)):
					var o3 := Vector3(out.x, 0.0, out.y)
					back.tri(V(q0 + e0, minf(g0, y0) - 0.1), V(q1 + e1, minf(g1, y1) - 0.1), V(q1 + e1, t1), o3, grass)
					back.tri(V(q0 + e0, minf(g0, y0) - 0.1), V(q1 + e1, t1), V(q0 + e0, t0), o3, grass)
			return
		var e := (e0 + e1) * 0.5
		var u := e.normalized()
		var pm := (q0 + q1) * 0.5 + e
		# (inside a cut-away band no ground is drawn: nothing to close)
		if not tile.has_point(pm) or _in_band(_all, _bands, -1, pm + u * 0.15) or _runs_through(dg.index.lines, dg.index, pm + u * 0.15, minf(y0, y1) - 1.0, maxf(g0, g1) + (0.6 if maxf(g0 - y0, g1 - y1) < 0.3 else 0.0), dg) \
				or in_lane(pm + u * 0.15, minf(y0, y1), 2.45, 0.0, 0.05):      # (a higher road there: its tarmac is eased down to this one)
			return
		var n3 := Vector3(-u.x, 0.0, -u.y)
		back.tri(V(q0 + e0, y0 - 0.05), V(q1 + e1, y1 - 0.05), V(q1 + e1, maxf(g1, y1)), n3, grass)
		back.tri(V(q0 + e0, y0 - 0.05), V(q1 + e1, maxf(g1, y1)), V(q0 + e0, maxf(g0, y0)), n3, grass)
		# and a lip out under the ground: the mask is drawn in half-metre squares and can reach that much further
		var o0 := e0 + e0.normalized() * 0.45
		var o1 := e1 + e1.normalized() * 0.45
		var l0 := dg.grid_height(q0 + o0) - 0.02
		var l1 := dg.grid_height(q1 + o1) - 0.02
		if minf(l0 - y0, l1 - y1) > 0.02 and not _runs_through(dg.index.lines, dg.index, pm + u * 0.3, minf(l0, l1) - 1.0, maxf(l0, l1) + 0.6) \
				and not in_lane(pm + u * 0.3, minf(l0, l1), 2.5, 0.6, 0.05):      # (a higher road whose tarmac is eased down to here)
			back.tri(V(q0 + e0, maxf(g0, y0) - 0.02), V(q1 + e1, maxf(g1, y1) - 0.02), V(q1 + o1, l1), Vector3.UP, grass)
			back.tri(V(q0 + e0, maxf(g0, y0) - 0.02), V(q1 + o1, l1), V(q0 + o0, l0), Vector3.UP, grass)

	## True if q lies inside another of the bands (all: ax az bx bz radius; cells: 10 m cells -> first numbers) than the one at own.
	static func _in_band(all: PackedFloat32Array, cells: Dictionary, own: int, q: Vector2) -> bool:
		for o: int in cells.get(Vector2i(floori(q.x / 10.0), floori(q.y / 10.0)), PackedInt32Array()):
			if o == own:
				continue
			var a := Vector2(all[o], all[o + 1])
			var b := Vector2(all[o + 2], all[o + 3])
			if Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) < all[o + 4] - 0.01:
				return true
		return false

	## True if the paving of a road (its pavement too, but no path) lies at q within a hand of the height y.
	func _under_paving(lines: Array, index: VergeIndex, q: Vector2, y: float) -> bool:
		var cell: PackedInt32Array = index.grid.get(Vector2i(floori(q.x / VergeIndex.CELL), floori(q.y / VergeIndex.CELL)), PackedInt32Array())
		for k in range(0, cell.size(), 2):
			var l: VergeLine = lines[cell[k]]
			if l.foot:
				continue
			var s := cell[k + 1]
			var a := l.p[s]
			var d := l.p[s + 1] - a
			var t := clampf((q - a).dot(d) / maxf(d.length_squared(), 1e-6), 0.0, 1.0)
			var off := q.distance_to(a + d * t)
			if off < maxf(l.half, l.outer.y if d.cross(q - a) > 0.0 else l.outer.x) - 0.05 and absf(lerpf(l.h[s], l.h[s + 1], t) + (l.y_out if off > l.half else l.y_in) - y) < 0.1:
				return true
		return false

	## True if a road or path (its pavement too) or a tunnel passes q between the heights lo and hi. dg: a path
	## or pavement the ground as drawn lies over does not count (it is under the grass there, not open).
	func _runs_through(lines: Array, index: VergeIndex, q: Vector2, lo: float, hi: float, dg: Drawn = null) -> bool:
		var cell: PackedInt32Array = index.grid.get(Vector2i(floori(q.x / VergeIndex.CELL), floori(q.y / VergeIndex.CELL)), PackedInt32Array())
		for k in range(0, cell.size(), 2):
			var l: VergeLine = lines[cell[k]]
			var s := cell[k + 1]
			var a := l.p[s]
			var d := l.p[s + 1] - a
			var t := clampf((q - a).dot(d) / maxf(d.length_squared(), 1e-6), 0.0, 1.0)
			var wide := maxf(l.half, l.outer.y if d.cross(q - a) > 0.0 else l.outer.x)
			var y := lerpf(l.h[s], l.h[s + 1], t)
			var off := q.distance_to(a + d * t)
			if y > lo and y < hi and off < wide - 0.05:
				if dg != null and not (l.masked and off < l.half - 0.05) and dg.grid_height(q) > y + (l.y_out if off > l.half else l.y_in) + 0.1:
					continue
				return true
		for o in range(0, tubes.size(), 7):
			var a := Vector2(tubes[o], tubes[o + 1])
			var d := Vector2(tubes[o + 2], tubes[o + 3]) - a
			var t := clampf((q - a).dot(d) / maxf(d.length_squared(), 1e-6), 0.0, 1.0)
			var y := lerpf(tubes[o + 5], tubes[o + 6], t)
			if y + TOP > lo and y < hi and q.distance_to(a + d * t) < tubes[o + 4] + 0.1:
				return true
		return false

	func _tube(a: Vector2, b: Vector2, ha: float, hb: float, nr: Vector2, half: float) -> void:
		var hw := half + 0.9
		for s in [-1.0, 1.0]:
			var e: Vector2 = nr * s * hw
			var o: Vector2 = nr * s * half
			var n_in := Vector3(-nr.x * s, 0.0, -nr.y * s)
			quad(tube, V(a + e, ha), V(b + e, hb), V(b + e, hb + ceil_h), V(a + e, ha + ceil_h), n_in, lining, true)
			# raised service walkway along each wall
			quad(tube, V(a + o, ha + 0.25), V(b + o, hb + 0.25), V(b + e, hb + 0.25), V(a + e, ha + 0.25), Vector3.UP, dark, true)
			quad(tube, V(a + o, ha), V(b + o, hb), V(b + o, hb + 0.25), V(a + o, ha + 0.25), n_in, dark, true)
			# light strip
			var l0: Vector2 = nr * s * (half * 0.55)
			var l1: Vector2 = nr * s * (half * 0.55 + 0.3)
			quad(glow, V(a + l0, ha + ceil_h - 0.03), V(b + l0, hb + ceil_h - 0.03), V(b + l1, hb + ceil_h - 0.03), V(a + l1, ha + ceil_h - 0.03), Vector3.DOWN, Color.WHITE)
		var c := nr * hw
		quad(tube, V(a + c, ha + ceil_h), V(b + c, hb + ceil_h), V(b - c, hb + ceil_h), V(a - c, ha + ceil_h), Vector3.DOWN, roof, true)
		while tube_floor.size() < tube.v.size() / 3: tube_floor.append(minf(ha, hb))
		below.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, hw + 0.5]))
		tubes.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, hw, ha, hb]))

	## headwall over a tunnel mouth, facing out along `out`
	func _portal(c: Vector2, out: Vector2, h: float, half: float) -> void:
		var nr := Vector2(-out.y, out.x) * (half + 1.5)
		var n3 := Vector3(out.x, 0.0, out.y)
		var top := maxf(G(c) + 1.2, h + ceil_h)
		quad(conc, V(c + nr, h + ceil_h), V(c - nr, h + ceil_h), V(c - nr, top), V(c + nr, top), n3, concrete, true)
		quad(conc, V(c + nr, h + ceil_h), V(c - nr, h + ceil_h), V(c - nr, top), V(c + nr, top), -n3, concrete)
		quad(conc, V(c + nr, h + ceil_h - 0.6), V(c - nr, h + ceil_h - 0.6), V(c - nr, h + ceil_h), V(c + nr, h + ceil_h), n3, dark)


static func _pts(a: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(a.size() >> 1)
	for i in out.size():
		out[i] = Vector2(float(a[i * 2]) * 0.1, float(a[i * 2 + 1]) * 0.1)
	return out

static func area(r: PackedVector2Array) -> float:
	var s := 0.0
	var n := r.size()
	for i in n:
		var p := r[i]
		var q := r[(i + 1) % n]
		s += p.x * q.y - q.x * p.y
	return s * 0.5

static func _grid_add(grid: Dictionary, x0: float, z0: float, x1: float, z1: float, item) -> void:
	for cx in range(floori(x0 / 40.0), floori(x1 / 40.0) + 1):
		for cz in range(floori(z0 / 40.0), floori(z1 / 40.0) + 1):
			var k := Vector2i(cx, cz)
			if not grid.has(k):
				grid[k] = []
			grid[k].append(item)

## Road segments are stored 7 floats each: ax, az, bx, bz, road index, height at a, height at b.
const SEG := 7

static func seg_dist(segs: PackedFloat32Array, i: int, p: Vector2) -> float:
	var a := Vector2(segs[i * SEG], segs[i * SEG + 1])
	var b := Vector2(segs[i * SEG + 2], segs[i * SEG + 3])
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


# Project steep outliers onto a grade envelope anchored at the junctions.
static func ease_grade(p:PackedVector2Array, h:PackedFloat32Array) -> void:
	if p.size()<3 or p.size()!=h.size(): return
	var length := 0.0
	var peak := 0.0
	for j in range(1,p.size()):
		var d := p[j].distance_to(p[j-1])
		length += d
		peak = maxf(peak,absf(h[j]-h[j-1])/maxf(d,0.01))
	if peak<0.24 or length<1: return
	var limit := maxf(0.19,absf(h[-1]-h[0])/length+0.01)
	var left := length
	for j in range(1,p.size()-1):
		var d := p[j].distance_to(p[j-1])
		left -= d
		var lo := maxf(h[j-1]-limit*d,h[-1]-limit*left)
		var hi := minf(h[j-1]+limit*d,h[-1]+limit*left)
		h[j] = clampf(h[j],lo,hi)

static func _curtain(points:PackedVector2Array,mesh:Solid) -> void:
	# This OSM polygon traces both faces of the remaining masonry.
	var ring:=points.slice(0,points.size()-1)
	var top:=PackedVector3Array()
	for p in ring:
		var h:=Terrain.height(p.x,p.y)
		top.append(Vector3(p.x,h+3.5+sin(p.x*0.3+p.y*0.22)*0.55+hs(p.x+p.y)*0.4,p.y))
	for j in ring.size():
		var a:=top[j-1]
		var b:=top[j]
		if a.distance_to(b)<0.01: continue
		var normal:=(b-a).cross(Vector3.UP).normalized()
		var stone:=lin("#9d9079")*(0.82+0.21*hs(a.x))
		var bottom:=Vector3.DOWN*7.5
		for side in [normal,-normal]:
			mesh.tri(a,b,a+bottom,side,stone)
			mesh.tri(b,b+bottom,a+bottom,side,stone)
	var indices:=Geometry2D.triangulate_polygon(ring)
	for i in range(0,indices.size(),3):
		mesh.tri(top[indices[i]],top[indices[i+1]],top[indices[i+2]],Vector3.UP,lin("#b4ab98"))

# ------------------------------------------------------------------------------------------ bridge heights
# The mapped heights are survey heights of the ground, which are wrong where a bridge is: a railway deck
# dips to the street it crosses, a road bridge lies level with the tracks under it. Before a tile is built,
# _bx_solve() raises every bridge that is too low over a road or railway it crosses, in a smooth hump that
# fades out along the roads or tracks joined to it. A tile is built on its own, so the pass reads the roads
# and railways of this tile and of the eight around it from the map files and uses nothing else (no state
# of the tile being built): a way comes out the same whichever tile asks.

## railway=* values that are not track
const BX_PLAIN := ["platform", "platform_edge", "station", "proposed", "construction", "turntable", "signal_box"]
const BX_LIVE := ["rail", "narrow_gauge", "light_rail", "tram", "preserved"]
## streets under railway bridges that are signed low: 3.6 m headroom instead of BX_CLEAR
const BX_LOW := ["Berengrave Lane", "Scott Avenue", "Eastcourt Lane", "Pump Lane"]
const BX_CLEAR := 5.0         # headroom from the lower road or track to the underside of the deck
const BX_MAX_RAISE := 7.0     # a bridge that would need more than this has bad heights under it: leave it
const BX_REACH := 330.0       # no hump reaches further than this along a road or track
const BX_CELL := 100.0
static var _bx_cache := {}    # tile key -> [ways, 100 m cells -> way indices, bridge way indices, lo, hi]
static var _bx_flag := {}     # tile key -> the tile file has a way tagged bridge
static var _bx_mutex := Mutex.new()

## One road, railway or footway as the map has it. Never changed once made: tiles being built on other
## threads read the same ones.
class BWay:
	var fi := -1                      # index of the feature in its tile
	var cls := 0                      # 0 car road, 1 railway, 2 footway
	var n := 0
	var px := PackedFloat32Array()    # x, z of each point in decimetres, as in the tile file
	var e := PackedFloat32Array()     # mapped heights in decimetres; empty: read the terrain
	var bridge := false
	var tunnel := false
	var fixed := false                # heights set by hand in build(): never changed, never passed through
	var live := false                 # a railway that is in use
	var fast := false                 # motorway or trunk road: gentler ramps
	var layer := 0
	var half := 0.0
	var name := ""
	var lo := Vector2.ZERO
	var hi := Vector2.ZERO

	## id of point i on the map's decimetre grid: ways that share one are joined there
	func node(i: int) -> int:
		return (int(px[i * 2]) + 1048576) * 2097152 + int(px[i * 2 + 1]) + 1048576


## A way being worked on in one bridge pass.
class BLive:
	var w: BWay
	var id := 0
	var tile := 0                     # which of the nine tiles it is from (4: the tile being built)
	var indexed := false
	var p := PackedVector2Array()
	var b := PackedFloat32Array()     # heights as build() would have them without the pass
	var h := PackedFloat32Array()     # heights being worked on
	var ch := PackedFloat32Array()    # metres along the way

	func at(seg: int, t: float) -> float:
		return lerpf(h[seg], h[seg + 1], t)

	## Height without the pass at distance d along the way (clamped to its ends).
	func base_at(d: float) -> float:
		if d <= 0.0:
			return b[0]
		for i in range(1, ch.size()):
			if ch[i] >= d:
				return lerpf(b[i - 1], b[i], (d - ch[i - 1]) / maxf(ch[i] - ch[i - 1], 0.001))
		return b[b.size() - 1]

	## Steepest grade of the way, without the pass, over the stretches running up to `span` metres either
	## side of the point t along segment seg.
	func base_slope(seg: int, t: float, span: float) -> float:
		var d := lerpf(ch[seg], ch[seg + 1], t)
		var hc := base_at(d)
		var worst := 0.0
		for s in [span * 0.5, span]:
			for sd in [-1.0, 1.0]:
				var e := clampf(d + sd * s, 0.0, ch[ch.size() - 1])
				if absf(e - d) > 5.0:
					worst = maxf(worst, absf(base_at(e) - hc) / absf(e - d))
		return worst


## Bridge way `l` passing over way `ol`.
class BCross:
	var l: BLive
	var seg := 0
	var tt := 0.0
	var ol: BLive
	var oseg := 0
	var uu := 0.0
	var x := Vector2.ZERO
	var dir := Vector2.ZERO
	var need := 0.0                   # wanted height of the deck surface above the lower way
	var flat := 0.0                   # metres either side of the crossing that stay at the full height
	var pin := false                  # signed headroom: the deck ends exactly there
	var ho := 0.0
	var hb := 0.0
	var top := 0.0
	var a := 0.0
	var ramp := 0.0


class BSolve:
	var recs: Array = []              # the nine tiles' records, see _bx_tile()
	var lives: Array[BLive] = []
	var by := {}
	var nodes := {}                   # node id -> vertices (way << 12 | point) of the ways made ready by gather()
	var done := {}

	func live(t: int, wi: int) -> BLive:
		var k := t * 100000 + wi
		if by.has(k):
			return by[k]
		var rec: Array = recs[t]
		var ways: Array = rec[0]
		var w: BWay = ways[wi]
		var l := BLive.new()
		l.w = w
		l.id = lives.size()
		l.tile = t
		var n := w.n
		l.p.resize(n)
		l.b.resize(n)
		l.ch.resize(n)
		var has_e := w.e.size() == n
		for i in n:
			var q := Vector2(w.px[i * 2] * 0.1, w.px[i * 2 + 1] * 0.1)
			l.p[i] = q
			l.b[i] = w.e[i] * 0.1 if has_e else Terrain.height(q.x, q.y)
			l.ch[i] = 0.0 if i == 0 else l.ch[i - 1] + q.distance_to(l.p[i - 1])
		if w.cls == 0:
			TileBuilder.ease_grade(l.p, l.b)
		l.h = l.b.duplicate()
		lives.append(l)
		by[k] = l
		return l

	## Make the ways of one kind around a box ready to be walked along by spread(): car roads (0) with the
	## footways that join them, or railways (1). Each 100 m cell is gone through once.
	func gather(lo: Vector2, hi: Vector2, cls: int) -> void:
		for cx in range(floori(lo.x / TileBuilder.BX_CELL), floori(hi.x / TileBuilder.BX_CELL) + 1):
			for cz in range(floori(lo.y / TileBuilder.BX_CELL), floori(hi.y / TileBuilder.BX_CELL) + 1):
				var dk := Vector3i(cx, cz, cls)
				if done.has(dk):
					continue
				done[dk] = true
				var ck := Vector2i(cx, cz)
				for t in recs.size():
					var rec: Array = recs[t]
					var grid: Dictionary = rec[1]
					if not grid.has(ck):
						continue
					var ways: Array = rec[0]
					var cell: PackedInt32Array = grid[ck]
					for wi in cell:
						var w: BWay = ways[wi]
						if w.fixed or (w.cls != cls and (w.cls != 2 or cls == 1)):
							continue
						var l := live(t, wi)
						if l.indexed:
							continue
						l.indexed = true
						for i in w.n:
							var nk := w.node(i)
							if not nodes.has(nk):
								nodes[nk] = PackedInt32Array()
							nodes[nk].append((l.id << 12) | i)

	## Every place where bridge way `l` passes over a car road or a railway in use.
	func crossings(l: BLive, out: Array[BCross]) -> void:
		var w := l.w
		var seen := {}
		for cx in range(floori(w.lo.x / TileBuilder.BX_CELL), floori(w.hi.x / TileBuilder.BX_CELL) + 1):
			for cz in range(floori(w.lo.y / TileBuilder.BX_CELL), floori(w.hi.y / TileBuilder.BX_CELL) + 1):
				var ck := Vector2i(cx, cz)
				for t in recs.size():
					var rec: Array = recs[t]
					var grid: Dictionary = rec[1]
					if not grid.has(ck):
						continue
					var ways: Array = rec[0]
					var cell: PackedInt32Array = grid[ck]
					for wi in cell:
						var o: BWay = ways[wi]
						if o == w or o.cls == 2 or o.fixed or (o.cls == 1 and not o.live):
							continue
						if o.hi.x < w.lo.x or o.lo.x > w.hi.x or o.hi.y < w.lo.y or o.lo.y > w.hi.y:
							continue
						# the upper one is the way with the higher layer, else the one that is a bridge
						if (o.bridge and w.layer <= o.layer) or (not o.bridge and not o.tunnel and o.layer > w.layer):
							continue
						var k := t * 100000 + wi
						if seen.has(k):
							continue
						seen[k] = true
						_cross(l, live(t, wi), out)

	func _cross(l: BLive, ol: BLive, out: Array[BCross]) -> void:
		var w := l.w
		var o := ol.w
		for s in o.n - 1:
			var c := ol.p[s]
			var d := ol.p[s + 1]
			if maxf(c.x, d.x) < w.lo.x or minf(c.x, d.x) > w.hi.x or maxf(c.y, d.y) < w.lo.y or minf(c.y, d.y) > w.hi.y:
				continue
			var r2 := d - c
			for i in w.n - 1:
				var a := l.p[i]
				var r1 := l.p[i + 1] - a
				if r1.length_squared() < 1e-6:
					continue
				var den := r1.x * r2.y - r1.y * r2.x
				if absf(den) < 1e-9:
					continue
				var tt := ((c.x - a.x) * r2.y - (c.y - a.y) * r2.x) / den
				var uu := ((c.x - a.x) * r1.y - (c.y - a.y) * r1.x) / den
				if tt < 0.0 or tt > 1.0 or uu < 0.0 or uu > 1.0:
					continue
				# joined here: a junction, not a crossing
				var k0 := w.node(i)
				var k1 := w.node(i + 1)
				var o0 := o.node(s)
				var o1 := o.node(s + 1)
				if k0 == o0 or k0 == o1 or k1 == o0 or k1 == o1:
					continue
				var x := a + r1 * tt
				# a road mapped as a tunnel counts when it is an underpass at ground level
				if o.tunnel and absf(lerpf(ol.b[s], ol.b[s + 1], uu) - Terrain.height(x.x, x.y)) > 1.5:
					continue
				var bc := BCross.new()
				bc.l = l
				bc.seg = i
				bc.tt = tt
				bc.ol = ol
				bc.oseg = s
				bc.uu = uu
				bc.x = x
				bc.dir = r1.normalized()
				var clear := TileBuilder.BX_CLEAR
				if w.cls == 1 and o.cls == 0:
					if o.name in TileBuilder.BX_LOW:
						clear = 3.6
					if o.name == "Bryant Road" and absf(x.x + 2638.0) < 60.0 and absf(x.y + 753.0) < 60.0:
						clear = 2.8   # signed 2.8 m: the deck ends exactly there
						bc.pin = true
				# the generated deck is 1.3 m deep under a railway, about 1 m under a road
				bc.need = clear + (1.3 if w.cls == 1 else 1.0)
				bc.flat = maxf(o.half + 3.0, r1.length() + 0.5)
				out.append(bc)

	## Distance along the joined-up ways from a crossing, out to `reach` metres: vertex (way << 12 | point)
	## -> metres. A road passes a hump on to roads and to the footways that join it, a railway to railways;
	## along a footway it dies away five times as fast.
	func spread(c: BCross, reach: float) -> Dictionary:
		var dist := {}
		var open := {}
		var first := c.l
		var span := first.ch[c.seg + 1] - first.ch[c.seg]
		open[(first.id << 12) | c.seg] = c.tt * span
		open[(first.id << 12) | (c.seg + 1)] = (1.0 - c.tt) * span
		var oc := first.w.cls
		while not open.is_empty():
			var v := -1
			var dv := INF
			for u: int in open:
				var du: float = open[u]
				if du < dv:
					dv = du
					v = u
			open.erase(v)
			dist[v] = dv
			var cur := lives[v >> 12]
			var i := v & 4095
			var w := cur.w
			var cost := 5.0 if w.cls == 2 and oc != 2 else 1.0
			if i > 0:
				_relax(open, dist, v - 1, dv + (cur.ch[i] - cur.ch[i - 1]) * cost, reach)
			if i < w.n - 1:
				_relax(open, dist, v + 1, dv + (cur.ch[i + 1] - cur.ch[i]) * cost, reach)
			var nk := w.node(i)
			if not nodes.has(nk):
				continue
			var joined: PackedInt32Array = nodes[nk]
			for u in joined:
				if u == v:
					continue
				var o := lives[u >> 12].w
				if w.cls == 2:
					if o.cls != 2:
						continue
				elif o.cls != oc and (o.cls != 2 or oc == 1):
					continue
				_relax(open, dist, u, dv, reach)
		return dist

	func _relax(open: Dictionary, dist: Dictionary, u: int, du: float, reach: float) -> void:
		if du > reach or dist.has(u):
			return
		if not open.has(u) or du < float(open[u]):
			open[u] = du


static func _bx_way(f, fi: int, key: String) -> BWay:
	if not (f is Dictionary) or not f.has("t") or not f.has("p"):
		return null
	var t: Dictionary = f["t"]
	if t.has("_trees") or (t.has("building") and not t.has("highway")):
		return null
	var w := BWay.new()
	if t.has("highway"):
		var hw: String = t["highway"]
		if t.get("area", "") == "yes":
			return null
		if ROAD.has(hw):
			var st: Array = ROAD[hw]
			var rw: float = st[0]
			var lanes := int(t.get("lanes", "0"))
			if lanes > 0 and st[2]:
				rw = maxf(rw * 0.7, lanes * 3.4 + 1.0)
			var svc: String = t.get("service", "")
			if hw == "service" and (svc == "parking_aisle" or svc == "driveway"):
				rw = 3.2
			w.half = rw * 0.5
			w.fast = hw.begins_with("motorway") or hw.begins_with("trunk")
		elif FOOT.has(hw):
			w.cls = 2
			w.half = float(FOOT[hw]) * 0.5
		else:
			return null
	elif t.has("waterway"):
		return null
	elif t.has("railway"):
		var rv: String = t["railway"]
		if rv in BX_PLAIN:
			return null
		w.cls = 1
		w.half = 2.3
		w.live = rv in BX_LIVE
	else:
		return null
	var a: Array = f["p"]
	var n := a.size() >> 1
	if n < 2 or n >= 4096:
		return null
	w.fi = fi
	w.n = n
	w.px = PackedFloat32Array(a)
	if f.has("e") and (f["e"] as Array).size() == n:
		var ea: Array = f["e"]
		w.e = PackedFloat32Array(ea)
	var lx := INF
	var lz := INF
	var hx := -INF
	var hz := -INF
	for i in n:
		var x := w.px[i * 2]
		var z := w.px[i * 2 + 1]
		lx = minf(lx, x)
		hx = maxf(hx, x)
		lz = minf(lz, z)
		hz = maxf(hz, z)
	w.lo = Vector2(lx * 0.1, lz * 0.1)
	w.hi = Vector2(hx * 0.1, hz * 0.1)
	w.bridge = t.get("bridge", "no") != "no"
	w.tunnel = t.get("tunnel", "no") != "no" and t.get("tunnel", "") != "building_passage"
	w.name = str(t.get("name", ""))
	w.fixed = w.name == "Medway Tunnel" and t.get("tunnel", "") == "yes"
	if key == "-1_0":
		# the New Road viaduct and the footways on to it have their heights set by hand in build()
		var first := Vector2(w.px[0], w.px[1]) * 0.1
		var last := Vector2(w.px[n * 2 - 2], w.px[n * 2 - 1]) * 0.1
		if w.name == "New Road Avenue" or (t.get("highway", "") == "footway" and not w.bridge \
				and (first.distance_to(Vector2(-543.0, 916.2)) < 0.25 or last.distance_to(Vector2(-529.3, 925.6)) < 0.25)):
			w.fixed = true
	var ls := str(t.get("layer", ""))
	w.layer = int(ls) if ls.is_valid_int() else (1 if w.bridge else (-1 if w.tunnel else 0))
	return w


## The roads, railways and footways of one tile: [ways, 100 m cells -> way indices, indices of the road and
## railway bridges, lo, hi, indices of the footbridges, the ground-level roads and footways within VG_NEAR of the
## tile's edge as [feature, VergeLine without the bridge pass, lo, hi]]. Read once and kept (the tiles around ask again);
## nothing in it is changed after.
static func _bx_tile(key: String, feats = null) -> Array:
	_bx_mutex.lock()
	var got = _bx_cache.get(key)
	_bx_mutex.unlock()
	if got != null:
		return got
	if feats == null:
		var path := "res://data/tiles/t_%s.json" % key
		if FileAccess.file_exists(path):
			feats = JSON.parse_string(FileAccess.get_file_as_string(path))
	var list: Array = []
	if feats is Array:
		list = feats
	var ways: Array = []
	var grid := {}
	var bridges := PackedInt32Array()
	var foot := PackedInt32Array()
	var rim: Array = []
	var inner := Rect2()
	var kij := key.split("_")
	if kij.size() == 2 and kij[0].is_valid_int():
		inner = Rect2(int(kij[0]) * 1000.0, int(kij[1]) * 1000.0, 1000.0, 1000.0).grow(-VG_NEAR)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for fi in list.size():
		var w := _bx_way(list[fi], fi, key)
		if w == null:
			continue
		var wi := ways.size()
		ways.append(w)
		if w.bridge and not w.tunnel and not w.fixed:
			if w.cls == 2:
				foot.append(wi)
			else:
				bridges.append(wi)
		lo = lo.min(w.lo)
		hi = hi.max(w.hi)
		if w.cls != 1 and not w.bridge and not w.tunnel and not (inner.has_point(w.lo) and inner.has_point(w.hi)):
			var line := _verge_read(list[fi], key)
			line.of = Vector2i(int(kij[0]), int(kij[1]))
			rim.append([fi, line, w.lo, w.hi])
		for cx in range(floori(w.lo.x / BX_CELL), floori(w.hi.x / BX_CELL) + 1):
			for cz in range(floori(w.lo.y / BX_CELL), floori(w.hi.y / BX_CELL) + 1):
				var ck := Vector2i(cx, cz)
				if not grid.has(ck):
					grid[ck] = PackedInt32Array()
				grid[ck].append(wi)
	var rec: Array = [ways, grid, bridges, lo, hi, foot, rim]
	_bx_mutex.lock()
	if _bx_cache.size() >= 64:
		_bx_cache.erase(_bx_cache.keys()[0])   # the oldest
	_bx_cache[key] = rec
	_bx_flag[key] = not bridges.is_empty()
	_bx_mutex.unlock()
	return rec


## Whether the tile may hold a bridge, found without reading it in full.
static func _bx_has_bridge(key: String) -> bool:
	_bx_mutex.lock()
	var got = _bx_flag.get(key)
	_bx_mutex.unlock()
	if got != null:
		return got
	var path := "res://data/tiles/t_%s.json" % key
	var has := FileAccess.file_exists(path) and FileAccess.get_file_as_string(path).contains("\"bridge\":")
	_bx_mutex.lock()
	if not _bx_flag.has(key):
		_bx_flag[key] = has
	_bx_mutex.unlock()
	return has


static func _bx_root(par: PackedInt32Array, x: int) -> int:
	while par[x] != x:
		x = par[x]
	return x


## The bridge pass for tile `key` (feats: its own features). Returns
##   fix:  feature index -> new heights, for the ways of this tile whose heights change
##   seam: Vector4i(ax, az, bx, bz in decimetres) -> Vector2(ha, hb) for changed car roads of the tiles
##         around (their lanes near this tile are loaded from lanes_<key>.bin, baked with the old heights)
##   near: Vector2i(which of the nine tiles, feature index) -> new heights, for changed roads and footways of the
##         tiles around (the ground near the edge is fitted to them as well, _verge_lines_near)
## The rules:
##   - a way tagged bridge that passes over a car road or a railway in use with less than BX_CLEAR (5 m)
##     from the lower surface to the underside of its deck is raised there to give that. Signed low
##     bridges get their signed headroom instead: 3.6 m over the BX_LOW streets, exactly 2.8 m over Bryant
##     Road in Strood. The parallel tracks of one railway bridge all take the same height.
##   - first the deck is brought up to the straight line between its own two ends (the survey dips under
##     it); what is still missing is added as a hump: level across the crossing, then fading out along the
##     bridge and on along the roads or tracks joined to it, over a length that adds no more than 4.5 % to a
##     road's gradient (3.5 % on motorways and trunk roads) and 2.2 % to a railway's, where 300 m allow it.
##     Nothing is raised above the height wanted at the crossing, so an embankment that is already high
##     enough stays as it is.
##   - twice over, since a track raised over a street may now be too close under the next line above it.
## How steeply the ground climbs or falls on the approaches to a crossing, read from the terrain along the
## bridge's direction, beyond the deck on each side (the ground right under the deck may be a cutting).
static func _bx_side_slope(c: BCross) -> float:
	if not Terrain.available() or c.dir.length_squared() < 0.5:
		return 0.0
	var worst := 0.0
	var s1 := c.flat + 12.0
	for sd in [-1.0, 1.0]:
		var p1: Vector2 = c.x + c.dir * sd * s1
		var h1 := Terrain.height(p1.x, p1.y)
		for s2 in [s1 + 40.0, s1 + 80.0]:
			var p2: Vector2 = c.x + c.dir * sd * s2
			worst = maxf(worst, absf(Terrain.height(p2.x, p2.y) - h1) / (s2 - s1))
	return worst


static func _bx_solve(key: String, feats: Array) -> Dictionary:
	var out := {"fix": {}, "seam": {}, "near": {}}
	var parts := key.split("_")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return out
	var ti := int(parts[0])
	var tj := int(parts[1])
	var home := _bx_tile(key, feats)
	var any := not (home[2] as PackedInt32Array).is_empty()
	for di in range(-1, 2):
		for dj in range(-1, 2):
			if not any and (di != 0 or dj != 0) and _bx_has_bridge("%d_%d" % [ti + di, tj + dj]):
				any = true
	if not any:
		return out
	var sv := BSolve.new()
	for di in range(-1, 2):
		for dj in range(-1, 2):
			sv.recs.append(home if di == 0 and dj == 0 else _bx_tile("%d_%d" % [ti + di, tj + dj]))
	# what this tile draws: its own ways, and the lanes of the tiles around within 45 m of it
	var own_lo: Vector2 = (home[3] as Vector2).min(Vector2(ti * 1000.0 - 50.0, tj * 1000.0 - 50.0))
	var own_hi: Vector2 = (home[4] as Vector2).max(Vector2(ti * 1000.0 + 1050.0, tj * 1000.0 + 1050.0))
	var cs: Array[BCross] = []
	var far := 2.0 * BX_REACH + 100.0
	for t in sv.recs.size():
		var rec: Array = sv.recs[t]
		var ways: Array = rec[0]
		var bridges: PackedInt32Array = rec[2]
		for wi in bridges:
			var w: BWay = ways[wi]
			# too far away to matter here, even by way of a second bridge between
			if w.hi.x < own_lo.x - far or w.lo.x > own_hi.x + far or w.hi.y < own_lo.y - far or w.lo.y > own_hi.y + far:
				continue
			sv.crossings(sv.live(t, wi), cs)
	if cs.is_empty():
		return out
	var pins: Array[BCross] = []
	for pass_i in 2:
		# decks that dip between their own ends
		var low := {}
		for c in cs:
			c.ho = c.ol.at(c.oseg, c.uu)
			if c.l.at(c.seg, c.tt) < c.ho + c.need - 0.02:
				low[c.l.id] = c.l
		for id in low:
			var l: BLive = low[id]
			var n := l.w.n
			var length := l.ch[n - 1]
			if length < 0.5:
				continue
			for i in range(1, n - 1):
				l.h[i] = maxf(l.h[i], lerpf(l.h[0], l.h[n - 1], l.ch[i] / length))
		for c in cs:
			c.hb = c.l.at(c.seg, c.tt)
		# the tracks side by side on one railway bridge are taken together
		var par := PackedInt32Array()
		par.resize(cs.size())
		for i in cs.size():
			par[i] = i
		var cells := {}
		for i in cs.size():
			var c := cs[i]
			if c.l.w.cls != 1:
				continue
			var g := Vector2i(floori(c.x.x / 14.0), floori(c.x.y / 14.0))
			for gx in range(g.x - 1, g.x + 2):
				for gz in range(g.y - 1, g.y + 2):
					var gk := Vector2i(gx, gz)
					if not cells.has(gk):
						continue
					var cell: PackedInt32Array = cells[gk]
					for j in cell:
						var o := cs[j]
						if o.l == c.l or o.x.distance_to(c.x) > 14.0 or absf(o.hb - c.hb) > 2.0 or absf(o.dir.dot(c.dir)) < 0.9:
							continue
						par[_bx_root(par, i)] = _bx_root(par, j)
			if not cells.has(g):
				cells[g] = PackedInt32Array()
			cells[g].append(i)
		var groups := {}
		for i in cs.size():
			var r := _bx_root(par, i)
			if not groups.has(r):
				groups[r] = []
			groups[r].append(cs[i])
		var bumps: Array[BCross] = []
		for r in groups:
			var g: Array = groups[r]
			var need := INF
			var under := -INF
			var highest := -INF
			var pin := false
			for c: BCross in g:
				need = minf(need, c.need)
				under = maxf(under, c.ho)
				highest = maxf(highest, c.hb)
				pin = pin or c.pin
			var target := under + need
			var is_low := false
			for c: BCross in g:
				if c.hb < target - 0.02:
					is_low = true
			if not is_low and not (pin and pass_i == 0):
				continue
			var first: BCross = g[0]
			if not pin and first.l.w.cls == 1:
				target = maxf(target, highest)   # level with the highest track of the bridge
			for c: BCross in g:
				c.top = target
				c.a = target - c.hb
				if pin and pass_i == 0:
					c.pin = true
					pins.append(c)
				if c.a < 0.05 or c.a > BX_MAX_RAISE:
					continue
				var w := c.l.w
				if w.cls == 1:
					c.ramp = clampf(1.5 * c.a / 0.022, 60.0, 300.0)
				else:
					# the hump's slope adds to the hill the road is already on: keep the sum near 8.5 %
					var gr := clampf(0.085 - maxf(c.l.base_slope(c.seg, c.tt, c.flat + 120.0), _bx_side_slope(c)), 0.015, 0.035 if w.fast else 0.045)
					c.ramp = clampf(1.5 * c.a / gr, 30.0, maxf(30.0, BX_REACH - c.flat - 20.0))
				# a hump out of reach of this tile is left out, unless it may lift what a nearer bridge crosses
				var m := c.flat + c.ramp + (BX_REACH + 20.0 if pass_i == 0 or not pins.is_empty() else 90.0)
				if c.x.x < own_lo.x - m or c.x.x > own_hi.x + m or c.x.y < own_lo.y - m or c.x.y > own_hi.y + m:
					continue
				bumps.append(c)
		var pos := {}
		for c in bumps:
			var reach := c.flat + c.ramp
			sv.gather(c.x - Vector2(reach, reach), c.x + Vector2(reach, reach), c.l.w.cls)
			var dist := sv.spread(c, reach)
			for v: int in dist:
				var o := sv.lives[v >> 12]
				var d: float = dist[v]
				var val := minf(c.a * (1.0 - smoothstep(0.0, 1.0, (d - c.flat) / c.ramp)), maxf(0.0, c.top - o.h[v & 4095]))
				if val >= 0.005 and val > float(pos.get(v, 0.0)):
					pos[v] = val
		for v: int in pos:
			var o := sv.lives[v >> 12]
			o.h[v & 4095] += float(pos[v])
	# a footbridge over a road or track that was raised goes up by as much, with the paths that lead on to it
	# (footbridges that were low before are left as they were)
	var fb: Array[BCross] = []
	for t in sv.recs.size():
		var rec: Array = sv.recs[t]
		var ways: Array = rec[0]
		var foot: PackedInt32Array = rec[5]
		for wi in foot:
			var w: BWay = ways[wi]
			if w.hi.x < own_lo.x - 80.0 or w.lo.x > own_hi.x + 80.0 or w.hi.y < own_lo.y - 80.0 or w.lo.y > own_hi.y + 80.0:
				continue
			sv.crossings(sv.live(t, wi), fb)
	var up := {}
	for c in fb:
		var lift := c.ol.at(c.oseg, c.uu) - lerpf(c.ol.b[c.oseg], c.ol.b[c.oseg + 1], c.uu)
		if lift < 0.1:
			continue
		c.a = lift
		c.top = c.l.at(c.seg, c.tt) + lift
		c.ramp = clampf(1.5 * lift / 0.12, 15.0, 60.0)
		var reach := c.flat + c.ramp
		sv.gather(c.x - Vector2(reach, reach), c.x + Vector2(reach, reach), 2)
		var dist := sv.spread(c, reach)
		for v: int in dist:
			var o := sv.lives[v >> 12]
			var d: float = dist[v]
			var val := minf(c.a * (1.0 - smoothstep(0.0, 1.0, (d - c.flat) / c.ramp)), maxf(0.0, c.top - o.h[v & 4095]))
			if val >= 0.005 and val > float(up.get(v, 0.0)):
				up[v] = val
	for v: int in up:
		var o := sv.lives[v >> 12]
		o.h[v & 4095] += float(up[v])
	# signed low bridges: measured again after the humps, and brought down to the sign if they stand higher
	var neg := {}
	for c in pins:
		var a2 := c.top - c.l.at(c.seg, c.tt)
		if a2 > -0.03:
			continue
		var ramp := clampf(1.5 * -a2 / 0.022, 60.0, 300.0)
		var reach := c.flat + ramp
		sv.gather(c.x - Vector2(reach, reach), c.x + Vector2(reach, reach), c.l.w.cls)
		var dist := sv.spread(c, reach)
		for v: int in dist:
			var o := sv.lives[v >> 12]
			var d: float = dist[v]
			var val := maxf(a2 * (1.0 - smoothstep(0.0, 1.0, (d - c.flat) / ramp)), minf(0.0, c.top - o.h[v & 4095]))
			if val <= -0.005 and val < float(neg.get(v, 0.0)):
				neg[v] = val
	for v: int in neg:
		var o := sv.lives[v >> 12]
		o.h[v & 4095] += float(neg[v])
	# approaches: where a hump spread onto a road that already climbs, the two slopes add up. Ease each
	# such stretch of a raised road so it climbs no more than 8.5 %, or 1 % more than it did: lift its low
	# end, or else bring its high end down towards the ground (never on a bridge, never below the ground,
	# never a way's ends, which other ways share).
	for l in sv.lives:
		if l.w.cls != 0 or l.w.fixed or l.w.tunnel or l.h.size() < 3:
			continue
		var raised := false
		for i in l.h.size():
			if l.h[i] - l.b[i] > 0.02:
				raised = true
				break
		if not raised:
			continue
		var n := l.h.size()
		for sweep in 24:
			var moved := false
			for k in n - 1:
				var s := k if sweep % 2 == 0 else n - 2 - k
				var d := l.ch[s + 1] - l.ch[s]
				if d < 0.01:
					continue
				var lim := maxf(0.085, absf(l.b[s + 1] - l.b[s]) / d + 0.01)
				var diff := l.h[s + 1] - l.h[s]
				var over := absf(diff) - lim * d
				if over <= 0.005:
					continue
				var lo := s if diff > 0.0 else s + 1
				var hi := s + 1 if diff > 0.0 else s
				if lo > 0 and lo < n - 1:
					l.h[lo] += over
					moved = true
				elif hi > 0 and hi < n - 1 and not l.w.bridge and l.h[hi] - over >= l.b[hi] - 0.01:
					l.h[hi] -= over
					moved = true
			if not moved:
				break
	var fix: Dictionary = out["fix"]
	var seam: Dictionary = out["seam"]
	for l in sv.lives:
		var w := l.w
		var changed := false
		for i in w.n:
			if absf(l.h[i] - l.b[i]) > 0.02:
				changed = true
				break
		if not changed:
			continue
		if l.tile != 4 and w.cls != 1:
			out["near"][Vector2i(l.tile, w.fi)] = l.h
		if l.tile == 4:
			fix[w.fi] = l.h
		elif w.cls == 0 and not w.tunnel:
			for i in w.n - 1:
				seam[Vector4i(int(w.px[i * 2]), int(w.px[i * 2 + 1]), int(w.px[i * 2 + 2]), int(w.px[i * 2 + 3]))] = Vector2(l.h[i], l.h[i + 1])
	return out


## Hand corrections to surveyed heights where the bare-earth survey followed a lower level.
## Shared with tools/conform_terrain.gd, which fits the ground to the same heights.
static func survey_fix(key: String, t: Dictionary, p: PackedVector2Array, hts: PackedFloat32Array, is_bridge: bool) -> void:
	if key != "-1_0" or hts.size() != p.size():
		return
	# Interpolate the elevated A2 approach between its measured ends.
	# The ground survey follows the lower level near the approach.
	if p[0].distance_to(Vector2(-629.6,866.3))<0.25 and t.get("name","")=="New Road Avenue" and p[-1].distance_to(Vector2(-545.7,921.2))<0.25:
		for j in p.size():
			hts[j]=lerpf(19.6,21.6,p[j].distance_to(p[0])/p[-1].distance_to(p[0]))
	if t.get("highway","")=="footway" and not is_bridge:
		if p[0].distance_to(Vector2(-543,916.2))<0.25:
			for j in p.size():
				var d:=p[j].distance_to(p[0])
				if d>106: break
				hts[j]=lerpf(21.6,hts[j],smoothstep(69,106,d))
		if p[-1].distance_to(Vector2(-529.3,925.6))<0.25:
			for j in range(p.size()-1,-1,-1):
				var d:=p[j].distance_to(p[-1])
				if d>34: break
				hts[j]=lerpf(21.6,hts[j],smoothstep(0,34,d))


## Width of a car road's carriageway, as build() draws it.
static func road_width(t: Dictionary, is_bridge: bool) -> float:
	var hw: String = t.get("highway", "")
	var st: Array = ROAD[hw]
	var w: float = st[0]
	var lanes := int(t.get("lanes", "0"))
	if lanes > 0 and st[2]:
		w = maxf(w * 0.7, lanes * 3.4 + 1.0)
	var svc: String = t.get("service", "")
	if hw == "service" and (svc == "parking_aisle" or svc == "driveway"):
		w = 3.2
	if hw == "kartway" and t.has("_w"):
		w = float(t["_w"]) * 0.1
	if t.get("ref","")=="A2" and t.get("name","") in ["New Road","New Road Avenue"] and not is_bridge:
		w = 4.6 if lanes==1 else (10.5 if lanes==3 else 7.8)
	return w


## The kart circuit (2.8.0): the tile's ways with highway=kartway, made by hand from the mapped lines (smoothed, heights in
## centimetres). Tags: _w width in decimetres, _a and _b how many points at its ends belong to the next tile (this tile draws
## them as well, so that no seam lies on the track), _p painted bars. The lap comes first, then the pit lane, then the rest.
## Not laid as roads are: a kart has 3 cm under it and no springs to speak of. Each way is one band, mitred at every point,
## without the round pads of Works.road_collision(), which stand up in a tight bend on a slope. And where two ways meet, the
## later one takes the very height of the earlier one there and goes over to its own within EASE metres, up or down.
class KartWays:
	const EASE := 4.0
	const CELL := 12.0
	var owner := -1
	var ways: Array = []         # [points, heights, half width, sides, tags]
	                             # and, as drawn, with its ends carried on: [.., points, heights, sides]
	var ends: Array = []         # of every way: [from, direction, how far] of each end that is carried on into the way it meets
	var cells := {}              # square -> [way, stretch] of every stretch within EASE of it, way by way

	## The nearest place of way k to q: [distance, height there], or [INF, 0] beyond its half width and EASE.
	func _near(k: int, q: Vector2) -> Vector2:
		var p: PackedVector2Array = ways[k][0]
		var h: PackedFloat32Array = ways[k][1]
		var best := INF
		var y := 0.0
		for c: Vector2i in cells.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), []):
			if c.x != k:
				continue
			var a := p[c.y]
			var ab := p[c.y + 1] - a
			var u := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			var d := q.distance_squared_to(a + ab * u)
			if d < best:
				best = d
				y = lerpf(h[c.y], h[c.y + 1], u)
		return Vector2(sqrt(best), y)

	## The height at q of the surface of way k, whose own height there is y: eased to the ways before it.
	func height(k: int, q: Vector2, y: float) -> float:
		var most := 0.0
		var sum := 0.0
		var by := 0.0
		for i in k:
			var n := _near(i, q)
			var w := 1.0 - smoothstep(0.0, 1.0, (n.x - float(ways[i][2])) / EASE)
			if w > 0.0:
				most = maxf(most, w)
				sum += w * w
				by += w * w * height(i, q, n.y)
		return lerpf(y, by / sum, most) if sum > 0.0 else y

	## How far q lies in from the edge of way i, as it is drawn (negative: outside).
	func inside(i: int, q: Vector2) -> float:
		var half := float(ways[i][2])
		var best := maxf(half - _near(i, q).x, -20.0)
		for e: Array in ends[i]:
			var r: Vector2 = q - e[0]
			var u := r.dot(e[1])
			if u > 0.0:
				best = maxf(best, minf(half - absf(r.cross(e[1])), e[2] - u))
		return best

	## How far way k has to go on from its end q in direction d until both its edges have run into a way before it (0: it meets
	## none). The ground is cut away in a half circle round the end (_asphalt_mask), and a way that comes in at a slant did not
	## fill that on its longer side: one saw through the map there.
	func _on(k: int, q: Vector2, d: Vector2) -> float:
		var half := float(ways[k][2])
		if not over(k, q, -half, true):
			return 0.0
		var side := Vector2(-d.y, d.x) * half
		var got := [false, false]
		for m in 25:
			for s in 2:
				got[s] = got[s] or over(k, q + d * m * 0.2 + side * (s * 2.0 - 1.0), 0.1, true)
			if got[0] and got[1]:
				return m * 0.2
		return half

	## Grass that was stood up round the ends and corners of the ways: where it reaches under what is tarmac now (the car park's
	## road as well, where the way in begins), it is taken down below that. Its top edge showed as tufts.
	func tidy(works: Works) -> void:
		if ways.is_empty():
			return
		var v := works.back.v
		for i in v.size():
			var q := Vector2(v[i].x, v[i].z)
			var close := false
			for k in ways.size():
				var d := inside(k, q)
				close = close or d > -1.5
				if d > 0.02:
					v[i].y = minf(v[i].y, height(k, q, _near(k, q).y))
			if not close:
				continue
			for si: int in works.car_grid.get(Vector2i(floori(q.x / 20.0), floori(q.y / 20.0)), []):
				var o := si * Works.SP
				if int(works.sp[o + 8]) == owner:
					continue
				var a := Vector2(works.sp[o], works.sp[o + 1])
				var ab := Vector2(works.sp[o + 2], works.sp[o + 3])
				var u := clampf((q - a).dot(ab) * works.sp[o + 4], 0.0, 1.0)
				var y := lerpf(works.sp[o + 5], works.sp[o + 6], u)
				if q.distance_to(a + ab * u) < works.sp[o + 7] - 0.02 and absf(y - v[i].y) < 0.5:
					v[i].y = minf(v[i].y, y)
		works.back.v = v

	## Both edges of the carried-on ends of the way laid last, as lines 2.5 m wide (it draws none narrower rightly) for the picture that cuts the ground away
	## (_asphalt_mask knows only the half circle round the end: a blade of grass came through beside it).
	func corners() -> Array:
		var k := ways.size() - 1
		var out := []
		for e: Array in ends[k]:
			for s: float in [-1.0, 1.0]:
				var a: Vector2 = e[0] + Vector2(-e[1].y, e[1].x) * s * (float(ways[k][2]) - 1.25)
				var b: Vector2 = a + e[1] * e[2]
				var hts: PackedFloat32Array = ways[k][1]
				var y := hts[0] if e[0] == ways[k][0][0] else hts[-1]
				out.append([PackedVector2Array([a, b]), 2.5, PackedFloat32Array([height(k, a, y), height(k, b, y)])])
		return out

	## Draws the part of a piece of way k that lies on no way before it. It goes 2 cm in under the edge of that one and 1 cm
	## lower: two sheets at one height flickered there, and showed as jagged pieces where they differ in colour.
	func _cut(k: int, a: Vector3, b: Vector3, c: Vector3, col: Color, fl: Flat, split := true) -> void:
		var v := [a, b, c]
		var ins := []
		var close := false
		for q: Vector3 in v:
			var most := -20.0
			for i in k:
				most = maxf(most, inside(i, Vector2(q.x, q.z)) - 0.02)
			ins.append(most)
			close = close or absf(most) < 0.5
		if split and close:
			var ab := (a + b) * 0.5
			var bc := (b + c) * 0.5
			var ca := (c + a) * 0.5
			for f: Array in [[a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca]]:
				_cut(k, f[0], f[1], f[2], col, fl, false)
			return
		var out := PackedVector3Array()
		for i in 3:
			var j := (i + 1) % 3
			if ins[i] <= 0.0:
				out.append(v[i] + Vector3.DOWN * (0.01 if ins[i] > -0.02 else 0.0))
			if (ins[i] <= 0.0) != (ins[j] <= 0.0):
				var o: Vector3 = v[i] if ins[i] <= 0.0 else v[j]
				var n: Vector3 = v[j] if ins[i] <= 0.0 else v[i]
				for s in 9:
					var m := (o + n) * 0.5
					if over(k, Vector2(m.x, m.z), 0.02, true):
						n = m
					else:
						o = m
				out.append(o + Vector3.DOWN * 0.01)
		for i in range(2, out.size()):
			fl.tri(out[0].x, out[0].z, out[i - 1].x, out[i - 1].z, out[i].x, out[i].z, col, out[0].y, out[i - 1].y, out[i].y)

	## Whether q lies on another way than k, at least margin in from its edge; before: only the ways before k.
	func over(k: int, q: Vector2, margin: float, before := false) -> bool:
		for i in (k if before else ways.size()):
			if i != k and inside(i, q) > margin:
				return true
		return false

	func lay(t: Dictionary, p: PackedVector2Array, hts: PackedFloat32Array, half: float, fl: Flat, works: Works) -> void:
		var n := p.size()
		var side := PackedVector2Array()
		for i in n:
			var d0 := (p[i] - p[i - 1]).normalized() if i > 0 else (p[1] - p[0]).normalized()
			var d1 := (p[i + 1] - p[i]).normalized() if i < n - 1 else d0
			var d := (d0 + d1).normalized()
			side.append(Vector2(-d.y, d.x) / maxf(d.dot(d0), 0.7))
		var k := ways.size()
		ways.append([p, hts, half, side, t])
		ends.append([])
		var line := [p, hts]
		p = p.duplicate()
		hts = hts.duplicate()
		side = side.duplicate()
		for e in 2:
			if int(t.get("_b" if e else "_a", "0")) > 0:      # (its real end is drawn by the next tile)
				continue
			var i := p.size() - 1 if e else 0
			var j := i - 1 if e else 1
			var d := (p[i] - p[j]).normalized()
			var u := _on(k, p[i], d)
			if u > 0.0:
				ends[k].append([p[i], d, u])
				var y := hts[i] + (hts[i] - hts[j]) / maxf(p[i].distance_to(p[j]), 0.1) * u
				var at := p.size() if e else 0
				p.insert(at, p[i] + d * u)
				hts.insert(at, y)
				side.insert(at, side[i])
		ways[k].append_array([p, hts, side])
		n = p.size()
		var col := TileBuilder.lin(ROAD["kartway" if half > 2.2 else "service"][1])      # (the way in: as the road it comes from)
		var green := TileBuilder.lin("#2c3227")      # (works.grass comes out far paler than the ground here and showed as patches at the mouths; this was matched in pictures)
		var keep := works.owner_id
		works.owner_id = owner
		works.owner_car = true
		fl.owner = owner
		for i in n - 1:
			var mid := (p[i] + p[i + 1]) * 0.5
			var close := false
			for j in k:
				close = close or _near(j, mid).x < float(ways[j][2]) + EASE + half + p[i].distance_to(p[i + 1])
			var nu := ceili(p[i].distance_to(p[i + 1]) / 0.8) if close else 1
			var nv := ceili(half * 2.0 / 0.8) if close else 1
			var at := PackedVector3Array()
			var on := PackedByteArray()
			for a in nu + 1:
				var u := float(a) / nu
				for c in nv + 1:
					var o := (1.0 - 2.0 * c / nv) * half
					var q := (p[i] + side[i] * o).lerp(p[i + 1] + side[i + 1] * o, u)
					var y := lerpf(hts[i], hts[i + 1], u)
					at.append(Vector3(q.x, height(k, q, y) if close else y, q.y))
					on.append(int(close and over(k, q, 0.4, true)))
			for a in nu:
				for c in nv:
					var o := a * (nv + 1) + c
					for f: Array in [[o, o + 1, o + nv + 2], [o, o + nv + 2, o + nv + 1]]:
						var v0 := at[f[0]]
						var v1 := at[f[1]]
						var v2 := at[f[2]]
						if close:
							_cut(k, v0, v1, v2, col, fl)
						else:
							fl.tri(v0.x, v0.z, v1.x, v1.z, v2.x, v2.z, col, v0.y, v1.y, v2.y)
						if on[f[0]] + on[f[1]] + on[f[2]] == 3:
							continue      # wholly on a way that is there already
						works.ctri(v0 + Vector3.UP * 0.04, v1 + Vector3.UP * 0.04, v2 + Vector3.UP * 0.04)
			# grass from the edge down into the ground: where a way is eased to another, the ground beside it is not quite at its height
			for s: float in [-1.0, 1.0]:
				for a in nu:
					var c0 := at[a * (nv + 1) + (nv if s < 0.0 else 0)]
					var c1 := at[(a + 1) * (nv + 1) + (nv if s < 0.0 else 0)]
					if close and over(k, Vector2(c0.x + c1.x, c0.z + c1.z) * 0.5, 0.3, true):
						continue
					var o0 := side[i].lerp(side[i + 1], float(a) / nu) * s
					var o1 := side[i].lerp(side[i + 1], float(a + 1) / nu) * s
					# (first the thickness of the tarmac itself: the grass is cut away close to it)
					fl.quad(Vector2(c0.x, c0.z), Vector2(c1.x, c1.z), Vector2(c1.x, c1.z) + o1 * 0.05, Vector2(c0.x, c0.z) + o0 * 0.05, col, c0.y, c1.y, c1.y - 0.3, c0.y - 0.3)
					var was := [c0, c1]
					for go: Array in [[0.2, 0.05], [0.75, 0.4]]:      # (just under the strip of grass that lies along it, and showing only where that has a gap)
						var now := [c0 + Vector3(o0.x * go[0], -go[1], o0.y * go[0]), c1 + Vector3(o1.x * go[0], -go[1], o1.y * go[0])]
						works.back.tri(was[0], was[1], now[1], Vector3.UP, green)
						works.back.tri(was[0], now[1], now[0], Vector3.UP, green)
						was = now
		p = line[0]
		hts = line[1]
		n = p.size()
		works.add_car_line(p, hts, half)
		works.owner_car = false
		works.structure(p, hts, half * 2.0, false, false, false, false)
		works.owner_id = keep
		fl.owner = -1
		var reach := half + EASE * 2.0 + 3.0
		for i in n - 1:
			for cx in range(floori((minf(p[i].x, p[i + 1].x) - reach) / CELL), floori((maxf(p[i].x, p[i + 1].x) + reach) / CELL) + 1):
				for cz in range(floori((minf(p[i].y, p[i + 1].y) - reach) / CELL), floori((maxf(p[i].y, p[i + 1].y) + reach) / CELL) + 1):
					var ck := Vector2i(cx, cz)
					if not cells.has(ck):
						cells[ck] = []
					cells[ck].append(Vector2i(k, i))

	## The white lines along both edges (not over another way, so that the mouths are open), and what is painted on the lap:
	## _p, bars "x,z,x,z,width;..." in decimetres.
	func lines(mk: Flat, white: Color) -> void:
		mk.owner = owner
		for k in ways.size():
			var p: PackedVector2Array = ways[k][5]
			var hts: PackedFloat32Array = ways[k][6]
			var half: float = ways[k][2]
			var side: PackedVector2Array = ways[k][7]
			# (the way in from the road has none; what this tile draws of the next one's share has them there: this tile does not know the mouths there)
			for i in (range(int(ways[k][4].get("_a", "0")), p.size() - 1 - int(ways[k][4].get("_b", "0"))) if half > 2.2 else []):
				var parts := ceili(p[i].distance_to(p[i + 1]) / 0.6)
				for s: float in [-1.0, 1.0]:
					for m in parts:
						var c := []
						for f in 2:
							var u := float(m + f) / parts
							for o: float in [half - 0.26, half - 0.14]:
								var q := (p[i] + side[i] * o * s).lerp(p[i + 1] + side[i + 1] * o * s, u)
								c.append(Vector3(q.x, height(k, q, lerpf(hts[i], hts[i + 1], u)), q.y))
						if not over(k, Vector2(c[0].x + c[3].x, c[0].z + c[3].z) * 0.5, 0.2):
							mk.quad(Vector2(c[0].x, c[0].z), Vector2(c[1].x, c[1].z), Vector2(c[3].x, c[3].z), Vector2(c[2].x, c[2].z), white, c[0].y, c[1].y, c[3].y, c[2].y)
			for bar in String(ways[k][4].get("_p", "")).split(";", false):
				var v := bar.split_floats(",")
				var a := Vector2(v[0], v[1]) * 0.1
				var b := Vector2(v[2], v[3]) * 0.1
				var across := (b - a).normalized()
				var w := Vector2(-across.y, across.x) * v[4] * 0.05
				mk.quad(a - w, a + w, b + w, b - w, white, _near(k, a - w).y, _near(k, a + w).y, _near(k, b + w).y, _near(k, b - w).y)
		mk.owner = -1


## The road or footway t as the ground must meet it. hts: its final heights. Used by build() for the tile's own ways
## and by _verge_read() for those of the tiles around, so both sides of a seam fit the same surfaces.
static func _verge_line(t: Dictionary, p: PackedVector2Array, hts: PackedFloat32Array, key: String) -> VergeLine:
	var hw: String = t["highway"]
	if hw == "kartway":      # (without the points that lie in the next tile: that tile fits the ground to them)
		var from := int(t.get("_a", "0"))
		var to := p.size() - int(t.get("_b", "0"))
		var kh := road_width(t, false) * 0.5
		return VergeLine.make(p.slice(from, to), hts.slice(from, to), kh, kh, kh, LAYER_Y[L_MINOR], LAYER_Y[L_MINOR], true, false, t.get("name", hw))
	if not ROAD.has(hw):
		return VergeLine.make(p, hts, FOOT[hw] * 0.5, FOOT[hw] * 0.5, FOOT[hw] * 0.5, LAYER_Y[L_FOOT], LAYER_Y[L_FOOT], false, true, t.get("name", hw))
	var st: Array = ROAD[hw]
	var w := road_width(t, false)
	var a2: bool = t.get("ref", "") == "A2" and t.get("name", "") in ["New Road", "New Road Avenue"]
	var sw: String = t.get("sidewalk", "")
	var has_pave: bool = hw in ["residential", "living_street", "tertiary", "secondary", "primary", "unclassified"] and sw != "no" and sw != "none" \
			and (hw == "residential" or hw == "living_street" or sw != "" or a2)
	var oneway: bool = t.get("oneway", "") == "yes" or t.get("junction", "") == "roundabout" or hw == "motorway"
	var portal_road: bool = t.get("name", "") == "Pier Road" and t.get("ref", "") == "A289" and key == "0_-2"
	var ly: float = LAYER_Y[L_MAJOR if st[2] else L_MINOR]
	var o_l := w * 0.5 + (2.0 if has_pave else 0.0)
	var o_r := w * 0.5 + (2.0 if has_pave and not (a2 and oneway) else 0.0)
	var masked: bool = a2 or portal_road or not SURFACE.has(t.get("surface", ""))
	return VergeLine.make(p, hts, w * 0.5, o_l, o_r, ly, 0.1 + LAYER_Y[L_PAVE] if has_pave else ly, masked, false, t.get("name", hw))


## The same from a tile file's feature, with its heights as build() would have them without the bridge pass.
static func _verge_read(f: Dictionary, key: String) -> VergeLine:
	var t: Dictionary = f["t"]
	var p := _pts(f["p"])
	var hts := PackedFloat32Array()
	if f.has("e") and (f["e"] as Array).size() == p.size():
		for e in f["e"]:
			hts.append(float(e) * 0.1)
	else:
		for q in p:
			hts.append(Terrain.height(q.x, q.y))
	survey_fix(key, t, p, hts, false)
	if ROAD.has(t["highway"]):
		ease_grade(p, hts)
	var l := _verge_line(t, p, hts, key)
	var ij := key.split("_")
	if Terrain.tile(int(ij[0]), int(ij[1])).is_empty():
		# no survey there: the road would count as standing on a bank down to sea level, tens of metres wide
		l._kk.resize(p.size() - 1)
	l.kinds()
	return l


## feats: [{t: tags, p: [x*10, z*10, ...], e: [height*10, ...]}, ...]; key "i_j" also builds the ground.
static func build(feats: Array, key := "") -> Dictionary:
	var flats: Array[Flat] = []
	for y in LAYER_Y:
		flats.append(Flat.new(y))
	var walls := Solid.new()
	var roofs := Solid.new()
	var segs := PackedFloat32Array()
	var roads := []
	var grid := {}     # Vector2i -> [segment index]
	var bgrid := {}    # Vector2i -> [building ring], for keeping trees off buildings
	var lands := []
	var detail:=Solid.new()
	var walks: Array=[]
	var road_mask:=[]
	var verge_lines: Array = []   # VergeLine of every road and footway at ground level: the ground is stitched to them
	var edge := Flat.new(flats[L_MARK].y)   # kerb and edge lines: cut where another road crosses them
	var karts := KartWays.new()
	var dress: Array = []                   # [points, heights, width, road index, owner, lit] for give-way lines and lamps
	var kerb := lin("#b4afa4")
	var works := Works.new()
	# bridges too low over what they cross: better heights for them and for the ways that lead up to them,
	# worked out once here so that everything below (surface, collision, lanes, navigation, dressing) agrees
	var tm := {}
	var tl := Time.get_ticks_msec()
	var bx := _bx_solve(key, feats)
	tm["bridge pass"] = Time.get_ticks_msec() - tl
	tl = Time.get_ticks_msec()
	var bx_fix: Dictionary = bx["fix"]
	var bx_seam: Dictionary = bx["seam"]
	var seam := "res://data/terrain/lanes_%s.bin" % key
	var tile_rect := Rect2()
	var kij := key.split("_")
	if kij.size() == 2 and kij[0].is_valid_int():
		tile_rect = Rect2(int(kij[0]) * 1000.0, int(kij[1]) * 1000.0, 1000.0, 1000.0)
	if FileAccess.file_exists(seam):
		var extra := FileAccess.get_file_as_bytes(seam).to_float32_array()
		for j in range(0,extra.size(),7):
			var eh := Vector2(extra[j+4],extra[j+5])
			if not bx_seam.is_empty():
				# a neighbour's road that the bridge pass raised: its lane is baked with the old heights
				var sk := Vector4i(roundi(extra[j]*10.0),roundi(extra[j+1]*10.0),roundi(extra[j+2]*10.0),roundi(extra[j+3]*10.0))
				if bx_seam.has(sk):
					eh = bx_seam[sk]
			# only a neighbour's road within 45 m of this tile takes part in fitting surfaces; further out it only cuts buildings back
			var mid:=Vector2(extra[j]+extra[j+2],extra[j+1]+extra[j+3])*0.5
			var far:=not tile_rect.grow(45.0).has_point(mid)
			works.add_car_line(PackedVector2Array([Vector2(extra[j],extra[j+1]),Vector2(extra[j+2],extra[j+3])]),PackedFloat32Array([eh.x,eh.y]),extra[j+6],far)
			# a neighbour's road at ground level whose tarmac reaches over the seam: this tile's ground is not drawn
			# under it either, or it stands up through the road as grass where the ground is above the road
			var reach:=Rect2(Vector2(minf(extra[j],extra[j+2]),minf(extra[j+1],extra[j+3])),Vector2(absf(extra[j+2]-extra[j]),absf(extra[j+3]-extra[j+1]))).grow(extra[j+6]+1.0)
			if not far and reach.intersects(tile_rect) and absf((eh.x+eh.y)*0.5-Terrain.height(mid.x,mid.y))<2.5:
				road_mask.append([PackedVector2Array([Vector2(extra[j],extra[j+1]),Vector2(extra[j+2],extra[j+3])]),extra[j+6]*2.0,PackedFloat32Array([eh.x,eh.y])])
	works.next_lanes = works.cut_segs.size() / 8
	var white := lin("#e6e3d8")
	var yellow := lin("#d9ad25")
	var pave := lin("#958e83")
	pave.a=0.25
	var water := lin("#3a6a8a")
	var rail := lin("#5f574f")
	var steel := lin("#9a9a9a")
	var foot := lin("#b9b3a7")

	var named_shops := []
	var landmarks := []
	var lidar_trees := PackedFloat32Array()
	var pending_buildings := []   # built after the roads, so any that stand in a driving lane can be left out
	var fi := -1                  # index of the feature in the tile, as the bridge pass counts them
	for f in feats:
		fi += 1
		var t: Dictionary = f["t"]
		if t.has("_trees"):
			# measured tree tops: x, z, ground, height (decimetres)
			var tr: Array = f["tr"]
			for k in range(0, tr.size() - 3, 4):
				var x := float(tr[k]) * 0.1
				var z := float(tr[k + 1]) * 0.1
				lidar_trees.append_array(PackedFloat32Array([x, z, hs(x * 0.37 + z), float(tr[k + 2]) * 0.1, float(tr[k + 3]) * 0.1]))
			continue
		var p := _pts(f["p"])
		if p.size() < 2:
			continue
		if t.has("building") and not t.has("highway"):
			if t.get("name","")=="Rochester Castle" and p.size()>100:
				_curtain(p,detail)
				continue
			if t.get("name","")=="Keep" and p[0].distance_to(Vector2(-1985,68))<40:
				landmarks.append(["Rochester Castle",p,float(t["_g"])*0.1])
				continue
			if t.get("name", "") in Landmarks.NAMES:
				landmarks.append([t["name"], p, float(t.get("_g", "0")) * 0.1])
				continue
			# Priestfield is mapped as one block over pitch and stands; the hand-made stadium replaces it
			if t["building"] == "stadium" and p[0].distance_to(Vector2(2084.0, 555.7)) < 5.0:
				continue
			if LandmarkSets.skipped(p[0]):
				continue
			var nm: String = t.get("name","")
			var site: String = Landmarks.SITES.get(nm,"")
			if nm=="Warhammer" and p[0].distance_to(Vector2(-369,667))<100 and float(t.get("_hw","0"))>350: site="Mountbatten House"
			if nm.contains("Covered Slipway"): site=nm
			if site!="":
				t=t.duplicate()
				t["_site"]=site
				t["roof:shape"]="flat"
				t["building:colour"]="#995d47" if site in ["The Victorian Ropery","Guildhall Museum","Fort Amherst","Medway Maritime Hospital"] else ("#958570" if site=="Upnor Castle" else "#b6b5ae")
				var sign := t.duplicate()
				sign["name"]=site
				named_shops.append([p,sign])
			pending_buildings.append([p, t])
			if site=="" and nm not in ["Eastgate House","The Six Poor Travellers\u0027 House","Restoration House"] and t.has("name") and (t.has("shop") or t.has("_shop") or t.get("amenity", "") in ["fast_food", "restaurant", "cafe", "pub", "bank", "pharmacy"]):
				named_shops.append([p, t])
			continue
		var hts := PackedFloat32Array()
		if f.has("e") and (f["e"] as Array).size() == p.size():
			for e in f["e"]:
				hts.append(float(e) * 0.1)
		elif t.has("highway") or t.has("railway") or t.has("waterway"):
			for q in p:
				hts.append(Terrain.height(q.x, q.y))
		# The two A289 bores are split into OSM ways with independent depth
		# estimates. Keep the measured outer portals and interpolate through
		# the submerged section, so both tiles use identical seam elevations.
		if t.get("name","") == "Medway Tunnel" and t.get("tunnel","") == "yes" and hts.size() == p.size():
			var east := p[-1].x > p[0].x
			for j in p.size():
				var x := p[j].x
				var l := -483.4 if east else -484.6
				var r := 237.1 if east else 235.8
				var a := -9.4 if east else -9.9
				var b := -10.5 if east else -11.1
				hts[j] = lerpf(a,b,smoothstep(l,r,x)) - 1.8*sin(PI*clampf((x-l)/(r-l),0,1))
			t = t.duplicate()
			if minf(p[0].x,p[-1].x)>-480: t.erase("_ps" if east else "_pe")
			if maxf(p[0].x,p[-1].x)<230: t.erase("_pe" if east else "_ps")
		var raised := true
		var is_bridge: bool = t.get("bridge", "no") != "no"
		var is_tunnel: bool = t.get("tunnel", "no") != "no" and t.get("tunnel", "") != "building_passage"
		# Survey way 1415 follows the north edge of deck 918. Bare-earth
		# heights incorrectly dropped this walk into Railway Street below.
		if key=="-1_0" and t.get("name","")=="New Road Avenue" and t.get("highway","")=="footway" and is_bridge and p[0].distance_to(Vector2(-529.3,925.6))<1:
			hts.fill(21.6)
		survey_fix(key, t, p, hts, is_bridge)
		# heights from the bridge pass, where it changed this way. Railways and footways take them here;
		# a car road takes them after ease_grade(), which the pass has already allowed for.
		var lift = bx_fix.get(fi)
		if lift != null and (lift as PackedFloat32Array).size() != hts.size():
			lift = null
		if lift != null and not (t.has("highway") and ROAD.has(t["highway"])):
			hts = lift
		if t.has("highway"):
			var hw: String = t["highway"]
			if t.get("area", "") == "yes":
				var ac: String = ROAD[hw][1] if ROAD.has(hw) else "#a8a399"
				lands.append([p, lin(ac), 1, "", ""])
				continue
			if hw == "kartway":
				var kw := road_width(t, false)
				if karts.ways.is_empty():      # (one owner for all of them: they are fitted to each other here, not by Works)
					works.owner_id += 1
					karts.owner = works.owner_id
				karts.lay(t, p, hts, kw * 0.5, flats[L_MINOR], works)
				road_mask.append_array(karts.corners())
				road_mask.append([p, kw, hts])
				verge_lines.append(_verge_line(t, p, hts, key))
				roads.append([t.get("name", ""), "", hw, kw, 1 if t.get("oneway", "") == "yes" else 0, 1, false])
				for i in p.size() - 1:
					_grid_add(grid, minf(p[i].x, p[i + 1].x), minf(p[i].y, p[i + 1].y), maxf(p[i].x, p[i + 1].x), maxf(p[i].y, p[i + 1].y), segs.size() / SEG)
					segs.append_array(PackedFloat32Array([p[i].x, p[i].y, p[i + 1].x, p[i + 1].y, roads.size() - 1, hts[i], hts[i + 1]]))
				continue
			if not ROAD.has(hw):
				if FOOT.has(hw):
					var fw: float = float(t["_w"]) * 0.1 if t.has("_w") else float(FOOT[hw])      # (a footbridge may be wider)
					flats[L_FOOT].ribbon(p, fw, foot, false, hts, true)
					if not is_bridge and not is_tunnel:
						verge_lines.append(_verge_line(t, p, hts, key))
					# a footway belongs to no car road: its decks, slopes and walls give way to every carriageway
					var keep_id := works.owner_id
					works.owner_id = -1
					works.structure(p, hts, fw, is_bridge, false, false, false)
					works.owner_id = keep_id
					if is_bridge:
						works.road_collision(p, hts, fw)
				continue
			ease_grade(p,hts)
			if lift != null:
				hts = lift
			var st: Array = ROAD[hw]
			works.owner_id += 1
			if hw == "track" and not is_bridge and not is_tunnel:
				works.track_own[works.owner_id] = true
			if hw == "pedestrian" and not is_bridge and not is_tunnel:
				works.walk_own[works.owner_id] = true
			if hw in ["pedestrian", "service", "track", "busway"] or SURFACE.has(t.get("surface", "")):
				works.soft_own[works.owner_id] = true
			for li in [L_PAVE, L_MINOR, L_MAJOR, L_MARK]:
				flats[li].owner = works.owner_id
			var w: float = st[0]
			var lanes := int(t.get("lanes", "0"))
			if lanes > 0 and st[2]:
				w = maxf(w * 0.7, lanes * 3.4 + 1.0)
			var svc: String = t.get("service", "")
			if hw == "service" and (svc == "parking_aisle" or svc == "driveway"):
				w = 3.2
			var oneway: bool = t.get("oneway", "") == "yes" or t.get("junction", "") == "roundabout" or hw == "motorway"
			var a2:bool=t.get("ref","")=="A2" and t.get("name","") in ["New Road","New Road Avenue"]
			if a2 and not is_bridge:
				w=4.6 if lanes==1 else (10.5 if lanes==3 else 7.8)
			var portal_road:bool=t.get("name","")=="Pier Road" and t.get("ref","")=="A289" and key=="0_-2"
			# the ground is not drawn under any tarmac at ground level, so grass on a side slope never covers the road
			if not is_bridge and not is_tunnel and (a2 or portal_road or not SURFACE.has(t.get("surface", ""))): road_mask.append([p,w,hts])
			if portal_road:
				# The approach is a continuous cutting. Keep the terrain collider
				# off between individual wall sections, including the crown at x=405.
				for j in range(1,p.size()):
					if minf(p[j-1].x,p[j].x)<520:
						works.below.append_array(PackedFloat32Array([p[j-1].x,p[j-1].y,p[j].x,p[j].y,w*0.5+0.65]))
			var sw: String = t.get("sidewalk", "")
			var deck_w := w
			var has_pave := false
			edge.owner = works.owner_id
			if hw in ["residential", "living_street", "tertiary", "secondary", "primary", "unclassified"] and sw != "no" and sw != "none" \
					and (hw == "residential" or hw == "living_street" or sw != "" or (a2 and not is_bridge)):
				# (in the old high streets under _kerbstones(), not in front of them)
				flats[L_PAVE].verge(p,w,hts,pave,kerb,0.1,a2 and oneway,0.0 if _has_kerbstones(t,p) else 0.08)
				deck_w = w + 4.0
				has_pave = true
			var old_town:bool=t.get("name","")=="High Street" and p[0].x < -1540 and p[0].x > -1950 and t.get("surface","")=="paving_stones"
			var luton:bool=t.get("name","")=="Luton High Street"
			if _has_kerbstones(t,p):
				walks.append([p,hts,w,luton,roads.size()])
			var rc := lin(st[1])
			var surf: String = t.get("surface", "")
			if SURFACE.has(surf):
				rc = lin(SURFACE[surf])
				if surf in ["paving_stones","sett","bricks","cobblestone"]: rc.a=0.6
			if old_town:
				rc=lin("#7b5b4f")   # warm red-brown block paving (Street View, Oct 2026)
				rc.a=0.6
			flats[L_MAJOR if st[2] else L_MINOR].ribbon(p, w, rc, true, hts)
			if not is_bridge and not is_tunnel:
				verge_lines.append(_verge_line(t, p, hts, key))
			if raised:
				works.owner_car = true
				works.add_car_line(p, hts, w * 0.5)
				works.road_collision(p, hts, deck_w, t.has("_lv"))
				works.owner_car = false
				works.has_pave = has_pave
				works.ceil_h = float(t["_c"]) * 0.1 if t.has("_c") else Works.TOP
				works.structure(p, hts, deck_w, is_bridge, is_tunnel, t.has("_ps"), t.has("_pe"))
				works.has_pave = false
			if luton:
				for side in [-1,1]:
					flats[L_MARK].dashes(p,side*(w/2-0.24),0.1,1000,0,yellow,hts)
			if not old_town and hw != "track" and hw != "pedestrian" and hw != "service" and w >= 5.5:
				var n := lanes if lanes > 0 else 2
				if not oneway:
					flats[L_MARK].dashes(p, 0.0, 0.14, 3.0, 6.0, white, hts)
				else:
					for k in range(1, n):
						flats[L_MARK].dashes(p, -w / 2.0 + k * w / n, 0.14, 3.0, 6.0, white, hts)
				var plain: bool = not is_bridge and not is_tunnel and not luton and not old_town
				if hw in ["primary", "secondary", "tertiary"] and plain and has_pave:
					# town main roads: double yellow lines at each kerb
					for side in [-1, 1]:
						if a2 and oneway and side>0: continue
						edge.dashes(p, side * (w / 2.0 - 0.22), 0.08, 1000.0, 0.0, yellow, hts)
						edge.dashes(p, side * (w / 2.0 - 0.40), 0.08, 1000.0, 0.0, yellow, hts)
				elif st[2]:
					edge.dashes(p, w / 2.0 - 0.45, 0.15, 1000.0, 0.0, white, hts)
					edge.dashes(p, -w / 2.0 + 0.45, 0.15, 1000.0, 0.0, yellow if oneway else white, hts)
			if hw not in ["service", "track", "pedestrian", "busway"]:
				var lit: bool = has_pave and not is_bridge and not is_tunnel and not luton and not old_town
				dress.append([p, hts, w, roads.size(), works.owner_id, lit, lit and hw == "residential" and w >= 6.4 and not oneway])
			for li in [L_PAVE, L_MINOR, L_MAJOR, L_MARK]:
				flats[li].owner = -1
			edge.owner = -1
			var ri := roads.size()
			# [name, ref, type, width, oneway (1 along the points, -1 against, 0 both ways), lanes, roundabout]
			var ow := -1 if t.get("oneway", "") == "-1" else (1 if oneway else 0)
			var rb: bool = t.get("junction", "") in ["roundabout", "circular"]
			roads.append([t.get("name", ""), t.get("ref", ""), hw, w, ow, lanes if lanes > 0 else (2 if ow == 0 else 1), rb])
			for i in p.size() - 1:
				var a := p[i]
				var b := p[i + 1]
				var si := segs.size() / SEG
				segs.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, ri, hts[i] if raised else 0.0, hts[i + 1] if raised else 0.0]))
				_grid_add(grid, minf(a.x, b.x), minf(a.y, b.y), maxf(a.x, b.x), maxf(a.y, b.y), si)
			continue
		if t.has("waterway"):
			var ww: String = t["waterway"]
			if ww == "riverbank" or ww == "dock":
				lands.append([p, water, 2, "water", t.get("_wl", "sea")])
			else:
				var wwid := {"river": 22.0, "canal": 12.0, "stream": 3.0}
				var lifted := PackedFloat32Array()
				for k in hts.size():
					lifted.append(maxf(hts[k], Terrain.water_level) if ww == "river" or ww == "canal" else hts[k])
				flats[L_WATER].ribbon(p, wwid.get(ww, 4.0), water, true, lifted)
			continue
		if t.has("railway"):
			if t.get("tunnel", "no") == "no":
				flats[L_RAIL].ribbon(p, 3.6, rail, true, hts)
				flats[L_MARK].dashes(p, 0.72, 0.1, 1000.0, 0.0, steel, hts)
				flats[L_MARK].dashes(p, -0.72, 0.1, 1000.0, 0.0, steel, hts)
				if raised:
					var keep_id := works.owner_id
					works.owner_id = -1
					works.structure(p, hts, 4.6, is_bridge, false, false, false)
					works.owner_id = keep_id
			continue
		var kind := ""
		if t.get("natural", "") == "water" or t.get("landuse", "") in ["reservoir", "basin"]:
			kind = "water"
		elif t.has("leisure"):
			kind = t["leisure"]
		elif t.has("landuse"):
			kind = t["landuse"]
		elif t.has("natural"):
			kind = t["natural"]
		elif t.get("amenity", "") == "parking":
			kind = "parking"
		if kind == "water":
			lands.append([p, water, 2, "water", t.get("_wl", "sea")])
		elif LAND.has(kind):
			lands.append([p, lin(LAND[kind]), 0, kind, ""])

	# pavements and footways never lie on another road's tarmac; surfaces meet crossing roads at their level
	tm["features"] = Time.get_ticks_msec() - tl
	tl = Time.get_ticks_msec()
	# the ground as it will be drawn, so that what stands on it can be placed on it
	var dg: Drawn = null
	if tile_rect.has_area() and Terrain.available():
		dg = Drawn.make(int(kij[0]), int(kij[1]), verge_lines, bx["near"])
		if dg != null:
			dg.index.find_low(works.sp)
		Terrain.set_drawn(int(kij[0]), int(kij[1]), dg)
		if dg != null:
			works.bake = dg.index.bake
	tm["fit ground"] = Time.get_ticks_msec() - tl
	tl = Time.get_ticks_msec()
	for fl_i in [[L_PAVE, true, "pavements"], [L_FOOT, true, "footways"], [L_MINOR, false, "minor roads"], [L_MAJOR, false, "major roads"]]:
		var n0: int = flats[fl_i[0]].v.size() / 3
		works.with_tar = fl_i[0] == L_MINOR or fl_i[0] == L_MAJOR
		works.fit_flat(flats[fl_i[0]], fl_i[1])
		works.with_tar = false
		tm["fit " + fl_i[2]] = "%d ms, %d to %d triangles" % [Time.get_ticks_msec() - tl, n0, flats[fl_i[0]].v.size() / 3]
		tl = Time.get_ticks_msec()
	karts.lines(flats[L_MARK], white)
	var parked := PackedFloat32Array()   # x, y, z, heading, slope, random: one car parked at the kerb
	var parkcol := Solid.new()
	_dress(dress, flats[L_MARK], detail, grid, segs, roads, bgrid, white, parked, parkcol)
	tm["dress"] = Time.get_ticks_msec() - tl
	tl = Time.get_ticks_msec()
	var nm0: int = flats[L_MARK].v.size() / 3
	works.fit_flat(flats[L_MARK], false)
	tm["fit markings"] = "%d ms, %d triangles" % [Time.get_ticks_msec() - tl, nm0]
	tl = Time.get_ticks_msec()
	works.fit_flat(edge, true)
	flats[L_MARK].v.append_array(edge.v)
	flats[L_MARK].c.append_array(edge.c)
	tm["fit and dress"] = Time.get_ticks_msec() - tl
	tl = Time.get_ticks_msec()
	works.flush_banks()
	if dg != null:
		works.close_cuts(dg)
		works.close_edges(dg, road_mask)
		karts.tidy(works)
	var dropped := 0
	var gwalls := Solid.new()
	var groofs := Solid.new()
	# distance rings: each building's wall and roof triangles are noted by 250 m block and size, so the
	# tile can be drawn as blocks the camera culls one by one, with small buildings dropped further off
	var bspans := PackedInt32Array()   # bucket, wall start, wall end, roof start, roof end (vertex indices)
	var banked := 0
	# house kit (1.9.0): Blender house models on generic house / terrace / semi footprints (scripts/house_kit.gd)
	var hk_in: Array = []               # footprints offered to the house kit
	var hk_map := PackedInt32Array()    # hk_in index -> pending_buildings index
	# only when the game has loaded the models (main.gd calls HouseKit.warm()); headless tools keep the boxes
	for pbi in (pending_buildings.size() if HouseKit._warm else 0):
		var pbx: Array = pending_buildings[pbi]
		var pring: PackedVector2Array = pbx[0]
		if String(pbx[1].get("building", "")) not in HouseKit.TAGS or pring.size() < 4:
			continue
		if works.blocks_lane(pring) or _roch_hs(pring[0]) or _strood_hs(pring[0]) or pring[0].distance_to(Vector2(1190, 2220)) < 157.0:
			continue
		var popen := pring.slice(0, pring.size() - 1)
		var pkept: Array = works.bank_cut(popen)
		if pkept.size() != 1 or pkept[0] != popen:
			continue
		hk_in.append(pbx)
		hk_map.append(pbi)
	var houses: Dictionary = HouseKit.plan({"segs": segs, "grid": grid, "roads": roads}, hk_in) if not hk_in.is_empty() else {}
	var hk_skip := {}
	if not houses.is_empty():
		for hi in (houses["replaced"] as PackedInt32Array):
			hk_skip[hk_map[hi]] = true
		for gring: PackedVector2Array in houses["gardens"]:
			var gbb := Rect2(gring[0], Vector2.ZERO)
			for gq in gring:
				gbb = gbb.expand(gq)
			_grid_add(bgrid, gbb.position.x, gbb.position.y, gbb.end.x, gbb.end.y, gring)
	var below := WayBelow.new(works, dg)
	for pbi in pending_buildings.size():
		var pb: Array = pending_buildings[pbi]
		if hk_skip.has(pbi):
			# drawn by the house kit: no box, but keep trees, garden fronts and parked cars off it
			var hring: PackedVector2Array = (pb[0] as PackedVector2Array).slice(0, (pb[0] as PackedVector2Array).size() - 1)
			var hbb := Rect2(hring[0], Vector2.ZERO)
			for hq in hring:
				hbb = hbb.expand(hq)
			_grid_add(bgrid, hbb.position.x, hbb.position.y, hbb.end.x, hbb.end.y, hring)
			continue
		var w0 := walls.v.size()
		var r0 := roofs.v.size()
		if works.blocks_lane(pb[0]):
			# a building a road runs into is cut back from the road and keeps solid walls either side
			var whole: PackedVector2Array = pb[0].slice(0, pb[0].size() - 1)
			var parts: Array = works.lane_cut(whole) if absf(area(whole)) > 60.0 else []
			if not parts.is_empty():
				for part in parts:
					for kept in works.bank_cut(part):
						var closed: PackedVector2Array = kept
						closed.append(closed[0])
						_building(closed, pb[1], walls, roofs, bgrid, detail, grid, segs, dg, below)
				_span(bspans, pb[0], walls, roofs, w0, r0)
				continue
			dropped += 1
			for si in range(named_shops.size() - 1, -1, -1):
				if named_shops[si][0] == pb[0]:
					named_shops.remove_at(si)
			continue
		# a raised approach's embankment slope covers part of it: keep only what stands clear
		var open: PackedVector2Array = pb[0].slice(0, pb[0].size() - 1)
		var kept: Array = works.bank_cut(open) if not pb[1].has("_site") else [open]
		if kept.size() != 1 or kept[0] != open:
			banked += 1
			for part in kept:
				var closed: PackedVector2Array = part
				closed.append(closed[0])
				_building(closed, pb[1], walls, roofs, bgrid, detail, grid, segs, dg, below)
			_span(bspans, pb[0], walls, roofs, w0, r0)
			continue
		_building(pb[0], pb[1], walls, roofs, bgrid,detail, grid, segs, dg, below)
		_span(bspans, pb[0], walls, roofs, w0, r0)
		if pb[1].has("_site"):
			var wall := float(pb[1].get("_hw","0"))*0.1
			var rise := maxf(0.0,float(pb[1].get("_hr","0"))*0.1-wall)
			landmarks.append([pb[1]._site,pb[0],float(pb[1].get("_g","0"))*0.1,wall+minf(rise,3)*0.5,rise])
	_dress(dress, flats[L_MARK], detail, grid, segs, roads, bgrid, white, parked, parkcol, true, dg)
	_forecourts(pending_buildings, detail, grid, segs, roads, bgrid, pave, dg)
	_strood_crossings(feats, detail, segs, roads, dg)
	if dropped > 0 and OS.is_debug_build() and "--verbose" in OS.get_cmdline_user_args():
		print("tile %s: %d buildings left out of driving lanes, %d trimmed back from embankments" % [key, dropped, banked])
	tm["banked"] = banked
	tm["buildings"] = Time.get_ticks_msec() - tl
	tl = Time.get_ticks_msec()
	# areas: biggest first so smaller ones (parks inside housing) draw on top
	for l in lands:
		var ring: PackedVector2Array = l[0]
		ring = ring.slice(0, ring.size() - 1)
		l[0] = ring
		l.append(absf(area(ring)))
	lands.sort_custom(func(a, b): return a[2] < b[2] if a[2] != b[2] else a[5] > b[5])
	# Canopy peaks can lie over the road even when the real trunk is on
	# the verge. Do not turn those returns into trunks inside a live lane.
	var trees:=PackedFloat32Array()
	for j in range(0,lidar_trees.size(),5):
		var at:=Vector2(lidar_trees[j],lidar_trees[j+1])
		if not works.in_lane(at,lidar_trees[j+3],2.5,2.5,-0.25) and (dg == null or not works.in_lane(at, dg.height(at.x, at.y), 2.5, 2.5, -0.25)):
			trees.append_array(lidar_trees.slice(j,j+5))
			if dg != null:
				# on the ground as drawn (the measured spot height can lie metres off a 5 m grid beside a bank or a wall:
				# one tree in five stood in the air or up to its crown in the ground), its top where it was measured
				var gd := dg.height(at.x, at.y)
				if trees[-1] > 0.0:
					trees[-1] = maxf(trees[-1] + clampf(trees[-2] - gd, -3.0, 3.0), 2.0)
				trees[-2] = gd
	# where the LIDAR saw no trees (or there is no LIDAR), plant some by land use
	var budget := 3500 if lidar_trees.is_empty() else 0
	for l in lands:
		var ring: PackedVector2Array = l[0]
		if ring.size() < 3:
			continue
		# the ground texture shows land cover; only lakes above the tidal level are drawn as water here
		if l[3] == "water" and l[4] != "sea":
			flats[L_WATER].poly(ring, l[1], float(l[4]) * 0.1 - LAYER_Y[L_WATER])
		var dens: float = TREES.get(l[3], 0.0)
		if dens <= 0.0 or budget <= 0:
			continue
		var want := mini(mini(int(l[5] * dens), 900), budget)
		var bb := Rect2(ring[0], Vector2.ZERO)
		for q in ring:
			bb = bb.expand(q)
		var sd: float = l[5] * 0.37 + bb.position.x
		var got := 0
		var tries := 0
		while got < want and tries < want * 4:
			tries += 1
			var q := bb.position + Vector2(hs(sd), hs(sd + 1.0)) * bb.size
			sd += 2.0
			if not Geometry2D.is_point_in_polygon(q, ring):
				continue
			if _in_building(bgrid, q) or _near_road(grid, segs, roads, q):
				continue
			trees.append_array(PackedFloat32Array([q.x, q.y, hs(sd), _gh(dg, q.x, q.y), 0.0]))
			sd += 1.0
			got += 1
			budget -= 1

	# Strood High Street: young street trees in pits along the footway, about 14 m apart (Street View, Sept 2026)
	var street_trees := PackedVector2Array()
	for k in range(0, trees.size(), 5):
		if _strood_hs(Vector2(trees[k], trees[k + 1])):
			street_trees.append(Vector2(trees[k], trees[k + 1]))
	for o in range(0, segs.size(), SEG):
		var ri := int(segs[o + 4])
		if ri >= roads.size() or roads[ri][2] != "primary":
			continue
		var sa := Vector2(segs[o], segs[o + 1])
		var sb := Vector2(segs[o + 2], segs[o + 3])
		# the shops start west of the station junction; the bridge approach has no street trees
		if not (_strood_hs(sa) and _strood_hs(sb)) or sa.x > -2230.0 or sa.distance_to(sb) < 3.0:
			continue
		var ax := (sb - sa).normalized()
		var nrm := Vector2(-ax.y, ax.x)
		var off: float = float(roads[ri][3]) * 0.5 + 1.25
		for side: float in [-1.0, 1.0]:
			var q: Vector2 = (sa + sb) * 0.5 + nrm * side * off
			var near := false
			for st in street_trees:
				if st.distance_to(q) < 13.0:
					near = true
					break
			var gq := _gh(dg, q.x, q.y)
			if near or _in_building(bgrid, q) or _kerb_dist(grid, segs, roads, q) < 0.9 or works.in_lane(q, gq, 2.5, 2.5, -0.25):
				continue
			street_trees.append(q)
			trees.append_array(PackedFloat32Array([q.x, q.y, hs(q.x * 0.7 + q.y), gq, 6.0 + hs(q.y * 0.3) * 1.5]))
	# Chatham and Gillingham pedestrian High Streets: trees, benches, bins and tall single-head lamp columns
	# down the middle of the paving, staggered either side of a clear strip (Street View, 2018 and Aug 2026)
	var kp := key.split("_")
	var tox := float(kp[0]) * 1000.0 if kp.size() == 2 else -1e9
	var toz := float(kp[1]) * 1000.0 if kp.size() == 2 else -1e9
	for zi in range(5, PAVED_CENTRES.size()):
		var za: Vector2 = PAVED_CENTRES[zi][0]
		var zb: Vector2 = PAVED_CENTRES[zi][1]
		var zl := za.distance_to(zb)
		var zax := (zb - za) / zl
		var znr := Vector2(-zax.y, zax.x)
		var step := 6.0
		var n := int(zl / step)
		for s in range(1, n):
			var c := za + zax * (s * step)
			if c.x < tox or c.x >= tox + 1000.0 or c.y < toz or c.y >= toz + 1000.0:
				continue
			var slot := (s + zi * 3) % 5
			var side := 1.0 if (s + zi) % 2 == 0 else -1.0
			var q := c + znr * side * 3.2
			if _in_building(bgrid, q):
				continue
			var gh := _gh(dg, q.x, q.y)
			if slot == 0:
				trees.append_array(PackedFloat32Array([q.x, q.y, hs(q.x * 0.7 + q.y), gh, 6.5 + hs(q.y * 0.3) * 1.5]))
			elif slot == 1:
				for leg: float in [-0.75, 0.75]:
					detail.block(q + zax * leg, zax, gh, 0.08, 0.45, 0.55, lin("#2b2d30"))
				detail.block(q, zax, gh + 0.45, 1.8, 0.06, 0.5, lin("#6e5338"))
				detail.block(q + znr * side * 0.22, zax, gh + 0.55, 1.8, 0.4, 0.05, lin("#6e5338"))
			elif slot == 2:
				detail.block(q, zax, gh, 0.55, 1.0, 0.55, lin("#26292c"))
				detail.block(q, zax, gh + 1.0, 0.6, 0.06, 0.6, lin("#3c4044"))
			elif slot == 3:
				# lamp column: tall grey pole, short outreach and a flat lantern head
				detail.block(q, zax, gh, 0.22, 0.6, 0.22, lin("#5d6267"))
				detail.block(q, zax, gh + 0.6, 0.14, 7.4, 0.14, lin("#6b7075"))
				var hd := q - znr * side * 0.55
				detail.block((hd + q) * 0.5, znr, gh + 7.9, 0.75, 0.08, 0.08, lin("#6b7075"))
				detail.block(hd, zax, gh + 7.78, 0.7, 0.16, 0.42, lin("#4a4f54"))
				detail.block(hd, zax, gh + 7.72, 0.6, 0.06, 0.34, lin("#f1ecdc"))
				detail.heads.append([Vector3(hd.x, gh + 7.71, hd.y), zax, 0.56, 0.3])
	# lanterns on landmark fronts (the old fire station, lm_chatham.gd) count as lamp heads, so the night lights
	# of DayNight reach them as they do the street lamps
	for lp: Vector3 in LmChatham.FIRE_STATION_LAMPS:
		if tile_rect.has_point(Vector2(lp.x, lp.z)):
			var fd := Vector2(-LmChatham.FIRE_STATION_FRONT.y, LmChatham.FIRE_STATION_FRONT.x)
			detail.heads.append([lp, fd, 0.18, 0.18])
	tm["land and trees"] = Time.get_ticks_msec() - tl
	tl = Time.get_ticks_msec()
	var layers := []
	works.finish()
	tm["finish"] = Time.get_ticks_msec() - tl
	tl = Time.get_ticks_msec()
	for k in walks.size(): _kerbstones(detail,walks,k,grid,segs,roads)
	for walk in walks: _street(detail,walk,grid,segs,roads,bgrid,dg)
	var signs := _signs(named_shops, grid, segs, dg)
	flats[L_MINOR].v.append_array(works.tar.v)
	flats[L_MINOR].c.append_array(works.tar.c)
	for fl in flats:
		layers.append([fl.v, fl.c])
	var ground := {}
	var ij := key.split("_")
	if ij.size() == 2 and ij[0].is_valid_int() and Terrain.available():
		ground = _ground(int(ij[0]), int(ij[1]), verge_lines, dg, bx["near"], flats[L_FOOT].v, works.colli.v)
		tm["ground"] = Time.get_ticks_msec() - tl
		tl = Time.get_ticks_msec()
		if not ground.is_empty():
			_settle(dg.h, int(ij[0]), int(ij[1]), works.earth.v)
			_faces_down(dg, works.back.v)
			works.earth.v.append_array(works.back.v)
			works.earth.n.append_array(works.back.n)
			works.earth.c.append_array(works.back.c)
		if not ground.is_empty() and not (road_mask.is_empty() and (ground["paved"] as PackedInt32Array).is_empty()):
			ground["asphalt"]=_asphalt_mask(road_mask,Vector2(int(ij[0]),int(ij[1]))*1000.0,ground["paved"])
			var how := func() -> void:
				_show_under(ground["asphalt"],road_mask,dg,works.sp)
				_hide_over(ground["asphalt"],works,dg)
			if works.bake != null:
				works.bake.show_under(ground["asphalt"], road_mask, dg, works.sp, how)
			else:
				how.call()
	tm["asphalt mask"] = Time.get_ticks_msec() - tl
	if works.bake != null:
		works.bake.done(dg.index)
	works.rails = flats[L_RAIL].v
	var blocks := [walls.v, roofs.v]
	if houses.get("col") is Array:
		blocks.append_array(houses["col"])
	elif houses.has("col"):
		blocks.append(houses["col"])
	tl = Time.get_ticks_msec()
	# (last: the ground was fitted and checked without it)
	if works.bake != null:
		works.bake.foot_floor(works, flats[L_FOOT].v, ground.get("faces", PackedVector3Array()), dg, blocks)
	else:
		works.foot_floor(flats[L_FOOT].v, ground.get("faces", PackedVector3Array()), dg, blocks)
	tm["foot floor"] = Time.get_ticks_msec() - tl
	return {"build_ms": tm, "detail":[detail.v,detail.n,detail.c],"ground": ground,"layers": layers, "walls": [walls.v, walls.n, walls.c, walls.uv], "roofs": [roofs.v, roofs.n, roofs.c], "bspans": bspans,
		"trees": trees, "segs": segs, "roads": roads, "grid": grid, "signs": signs, "landmarks": landmarks,
		"conc": [works.conc.v, works.conc.n, works.conc.c], "earth": [works.earth.v, works.earth.n, works.earth.c],
		"tube": [works.tube.v, works.tube.n, works.tube.c], "glow": [works.glow.v, works.glow.n, works.glow.c],
		"gwalls": [gwalls.v, gwalls.n, gwalls.c, gwalls.uv], "groofs": [groofs.v, groofs.n, groofs.c], "parked": parked, "parkcol": parkcol.v, "col": works.colli.v, "cuts": works.cuts, "below": works.below, "tubes": works.tubes, "lamps": works.lamps, "heads": detail.heads, "houses": houses,
		"verge": verge_lines}


## The feet of embankment slopes were set on the survey: where the fitted ground lies lower they come down to it, so no
## slope ends above the grass.
static func _settle(h: PackedFloat32Array, i: int, j: int, earth: PackedVector3Array) -> void:
	var rect := Rect2(i * Terrain.TILE, j * Terrain.TILE, Terrain.TILE, Terrain.TILE)

	for k in earth.size():
		var p := earth[k]
		if not rect.has_point(Vector2(p.x, p.z)):
			continue
		var y := Terrain.mesh_height(h, i, j, p.x, p.z) - 0.3
		if p.y > y and p.y < Terrain.height(p.x, p.z) - 0.2:
			earth[k] = Vector3(p.x, y, p.z)


static func _in_building(bgrid: Dictionary, q: Vector2) -> bool:
	var k := Vector2i(floori(q.x / 40.0), floori(q.y / 40.0))
	if not bgrid.has(k):
		return false
	for r in bgrid[k]:
		if Geometry2D.is_point_in_polygon(q, r):
			return true
	return false

static func _near_road(grid: Dictionary, segs: PackedFloat32Array, roads: Array, q: Vector2) -> bool:
	var k := Vector2i(floori(q.x / 40.0), floori(q.y / 40.0))
	if not grid.has(k):
		return false
	for si in grid[k]:
		var w: float = roads[int(segs[si * SEG + 4])][3]
		if seg_dist(segs, si, q) < w * 0.5 + 3.5:
			return true
	return false


## Notes the triangles one building added (by vertex index) under its bucket: the 250 m block its
## footprint centre falls in (0-15 within the tile, by x then z), plus 16 when it is small (under 45 m²
## and under 6 m tall), so sheds and garages can be dropped sooner than houses.
static func _span(spans: PackedInt32Array, ring: PackedVector2Array, walls: Solid, roofs: Solid, w0: int, r0: int) -> void:
	if walls.v.size() == w0 and roofs.v.size() == r0:
		return
	var c := Vector2.ZERO
	var n := maxi(ring.size() - 1, 1)
	for i in n:
		c += ring[i]
	c /= float(n)
	var bx := clampi(floori(posmod(c.x, 1000.0) / 250.0), 0, 3)
	var bz := clampi(floori(posmod(c.y, 1000.0) / 250.0), 0, 3)
	var top := 0.0
	for i in range(w0, walls.v.size()):
		top = maxf(top, walls.v[i].y)
	var low := INF
	for i in range(w0, walls.v.size()):
		low = minf(low, walls.v[i].y)
	var small := absf(area(ring.slice(0, n))) < 45.0 and (top - low) < 6.0
	spans.append_array(PackedInt32Array([bx + bz * 4 + (16 if small else 0), w0, walls.v.size(), r0, roofs.v.size()]))


## Pitched roof over a roughly rectangular footprint, ridge along its longest side, walls from
## y0 up to H, ridge rh above that. hip: slope the ends too.
## Returns false when the shape is too irregular, so the caller falls back to a flat roof.
static func _gable(ring: PackedVector2Array, A: float, H: float, rh: float, hip: bool, wc: Color, rc: Color, walls: Solid, roofs: Solid) -> bool:
	var n := ring.size()
	var e := Vector2.RIGHT
	var bl := 0.0
	for i in n:
		var d := ring[(i + 1) % n] - ring[i]
		if d.length() > bl:
			bl = d.length()
			e = d
	var ax := e.normalized()
	var ay := Vector2(-ax.y, ax.x)
	var u0 := INF
	var u1 := -INF
	var v0 := INF
	var v1 := -INF
	for q in ring:
		u0 = minf(u0, q.dot(ax)); u1 = maxf(u1, q.dot(ax))
		v0 = minf(v0, q.dot(ay)); v1 = maxf(v1, q.dot(ay))
	var w := v1 - v0
	if w < 3.0 or absf(A) / ((u1 - u0) * w) < 0.8:
		return false
	if rh <= 0.0:
		rh = minf(w * 0.38, 4.2)
	rh = clampf(rh, 0.8, w * 0.75)
	var vm := (v0 + v1) * 0.5
	var inset := minf(w * 0.5, (u1 - u0) * 0.45) if hip else 0.0
	var P := func(u: float, v: float, h: float) -> Vector3:
		var q := ax * u + ay * v
		return Vector3(q.x, h, q.y)
	var c00: Vector3 = P.call(u0, v0, H)
	var c10: Vector3 = P.call(u1, v0, H)
	var c11: Vector3 = P.call(u1, v1, H)
	var c01: Vector3 = P.call(u0, v1, H)
	var r0: Vector3 = P.call(u0 + inset, vm, H + rh)
	var r1: Vector3 = P.call(u1 - inset, vm, H + rh)
	for side in [[c00, c10], [c01, c11]]:
		var a: Vector3 = side[0]
		var b: Vector3 = side[1]
		var nn := (b - a).cross(r0 - a).normalized()
		if nn.y < 0.0:
			nn = -nn
		roofs.tri(a, b, r1, nn, rc)
		roofs.tri(a, r1, r0, nn, rc)
	if hip:
		for end in [[c00, c01, r0], [c10, c11, r1]]:
			var nn: Vector3 = (end[1] - end[0]).cross(end[2] - end[0]).normalized()
			if nn.y < 0.0:
				nn = -nn
			roofs.tri(end[0], end[1], end[2], nn, rc)
	else:
		# gable ends are wall, with UVs parked on plain brick (no windows)
		var plain := Vector2(0.05, 0.05)
		var ga := Vector3(-ax.x, 0.0, -ax.y)
		walls.tri_uv(c00, c01, r0, plain, plain, plain, ga, wc)
		walls.tri_uv(c10, c11, r1, plain, plain, plain, -ga, wc)
	return true


const NAMED := {"brick": "#8d4f3a", "red": "#8a3b2c", "brown": "#6b4a36", "white": "#e4e1da", "cream": "#e3d9bd",
	"beige": "#cdbf9f", "yellow": "#d8c17a", "grey": "#8e9093", "gray": "#8e9093", "black": "#2f3033",
	"darkgrey": "#55585c", "darkgray": "#55585c", "lightgrey": "#bfc1c2", "lightgray": "#bfc1c2",
	"green": "#5f7a54", "blue": "#56708a", "orange": "#c0703c", "tan": "#b89c78", "sandstone": "#c9b38a",
	"stone": "#b2a993", "slate": "#4a4f57", "tile": "#7d4433", "tiles": "#7d4433", "red_brick": "#8a4636"}

## A colour tag (named or #hex), or `fallback`.
static func tag_colour(t: Dictionary, k: String, fallback: Color) -> Color:
	if not t.has(k):
		return fallback
	var s: String = String(t[k]).strip_edges().to_lower().replace(" ", "")
	if NAMED.has(s):
		return lin(NAMED[s])
	if s.begins_with("#") and (s.length() == 7 or s.length() == 4):
		return Color(s).srgb_to_linear()
	return fallback


## Building kinds whose walls get no windows (the wall texture's plain corner).
const NO_WINDOWS := ["garage", "garages", "shed", "carport", "hut"]


## The roads, paths, railways, decks and tunnels a house may stand over, for its footings.
class WayBelow:
	const CELL := 20.0
	const ROOM := 1.4        # a wall this far or more above a way leaves room under it for a car (a person needs 1.8 m)
	const TALL := 6.0        # what hangs higher than this above a way is in nobody's way
	const SIDE := 1.5        # a footing that ends in the air above a way keeps clear of the tunnel's or cutting's walls too
	const PAVE_IN := 0.3     # a wall may stand this far in over the back of a pavement (houses are mapped that roughly)
	const W := 7
	var ways: PackedFloat32Array
	var cells := {}

	func _init(works: Works, dg: Drawn) -> void:
		if dg == null:
			return               # no ground drawn: no footings
		ways = works.ways
		# the next tiles' roads and paths at ground level, and their decks, tunnels and railways
		for l: VergeLine in dg.index.lines:
			if l.of.x == dg.i and l.of.y == dg.j:
				continue
			var half := maxf(l.half, maxf(l.outer.x, l.outer.y) - PAVE_IN)
			for s in l.p.size() - 1:
				ways.append_array(PackedFloat32Array([l.p[s].x, l.p[s].y, l.p[s + 1].x, l.p[s + 1].y, l.h[s], l.h[s + 1], half]))
		var tile := Rect2(dg.i * Terrain.TILE, dg.j * Terrain.TILE, Terrain.TILE, Terrain.TILE).grow(20.0)
		for di in range(-1, 2):
			for dj in range(-1, 2):
				if di == 0 and dj == 0:
					continue
				for w: BWay in TileBuilder._bx_tile("%d_%d" % [dg.i + di, dg.j + dj])[0]:
					if not (w.bridge or w.tunnel or w.cls == 1) or w.e.size() != w.n or not tile.intersects(Rect2(w.lo, w.hi - w.lo).grow(1.0)):
						continue
					var half := w.half + (2.0 - PAVE_IN if w.cls == 0 else 0.0)     # (it may have pavements)
					for s in w.n - 1:
						ways.append_array(PackedFloat32Array([w.px[s * 2] * 0.1, w.px[s * 2 + 1] * 0.1, w.px[s * 2 + 2] * 0.1, w.px[s * 2 + 3] * 0.1,
							w.e[s] * 0.1, w.e[s + 1] * 0.1, half]))
		for k in range(0, ways.size(), W):
			var half := ways[k + 6] + SIDE
			for cx in range(floori((minf(ways[k], ways[k + 2]) - half) / CELL), floori((maxf(ways[k], ways[k + 2]) + half) / CELL) + 1):
				for cz in range(floori((minf(ways[k + 1], ways[k + 3]) - half) / CELL), floori((maxf(ways[k + 1], ways[k + 3]) + half) / CELL) + 1):
					var c := Vector2i(cx, cz)
					if not cells.has(c):
						cells[c] = PackedInt32Array()
					cells[c].append(k)

	## The parts of the wall a..b, as fractions from and to, where a footing from fl up to base hangs over no way.
	func clear(a: Vector2, b: Vector2, fl: float, base: float) -> PackedFloat32Array:
		var cuts: Array[Vector2] = []
		var seen := {}
		var d := b - a
		var len := d.length()
		for cx in range(floori(minf(a.x, b.x) / CELL), floori(maxf(a.x, b.x) / CELL) + 1):
			for cz in range(floori(minf(a.y, b.y) / CELL), floori(maxf(a.y, b.y) / CELL) + 1):
				for k: int in cells.get(Vector2i(cx, cz), PackedInt32Array()):
					var y := minf(ways[k + 4], ways[k + 5])
					if y > base - ROOM or maxf(ways[k + 4], ways[k + 5]) < fl - TALL or seen.has(k):
						continue
					seen[k] = true
					var p := Vector2(ways[k], ways[k + 1])
					var q := Vector2(ways[k + 2], ways[k + 3])
					var half := ways[k + 6] + (SIDE if fl > y + 0.3 else 0.0)
					var wl := p.distance_to(q)
					if wl > 0.01:
						# square to the stretch
						var u := (q - p) / wl
						var v := u.orthogonal()
						var t := _within(Vector2(0.0, 1.0), (a - p).dot(u), d.dot(u), 0.0, wl)
						t = _within(t, (a - p).dot(v), d.dot(v), -half, half)
						if t.x < t.y:
							# (as high as the way is just there)
							var ha := lerpf(ways[k + 4], ways[k + 5], clampf((a + d * t.x - p).dot(u) / wl, 0.0, 1.0))
							var hb := lerpf(ways[k + 4], ways[k + 5], clampf((a + d * t.y - p).dot(u) / wl, 0.0, 1.0))
							if minf(ha, hb) <= base - ROOM:
								cuts.append(t)
					# round its ends, where the next stretch joins at an angle
					for e in 2:
						var o := p if e == 0 else q
						if ways[k + 4 + e] > base - ROOM:
							continue
						var m := (o - a).dot(d) / (len * len)
						var off := (a + d * m).distance_to(o)
						if off < half:
							var r := sqrt(half * half - off * off) / len
							if m + r > 0.0 and m - r < 1.0:
								cuts.append(Vector2(m - r, m + r))
		var out := PackedFloat32Array()
		cuts.sort()
		var at := 0.0
		var pad := 0.05 / len
		for c in cuts:
			if c.x - pad > at + 0.1 / len:
				out.append(at)
				out.append(c.x - pad)
			at = maxf(at, c.y + pad)
		if at < 1.0 - 0.1 / len:
			out.append(at)
			out.append(1.0)
		return out

	## The part of t (from, to) in which s + t * by lies between lo and hi.
	static func _within(t: Vector2, s: float, by: float, lo: float, hi: float) -> Vector2:
		if absf(by) < 1e-6:
			return t if s >= lo and s <= hi else Vector2(1.0, 0.0)
		var t0 := (lo - s) / by
		var t1 := (hi - s) / by
		return Vector2(maxf(t.x, minf(t0, t1)), minf(t.y, maxf(t0, t1)))


static func _building(p: PackedVector2Array, t: Dictionary, walls: Solid, roofs: Solid, bgrid: Dictionary,detail:Solid, grid: Dictionary, segs: PackedFloat32Array, dg: Drawn = null, below: WayBelow = null) -> void:
	if p.size() < 4:
		return
	var ring := p.slice(0, p.size() - 1)
	var A := area(ring)
	if absf(A) < 4.0:
		return
	if A < 0.0:
		ring.reverse()
	var id := ring[0].x * 7.0 + ring[0].y * 13.0 + ring.size()
	# ground: the lowest point of the footprint from LIDAR; walls start a little below so slopes show no gap
	var y0 := float(t["_g"]) * 0.1 if t.has("_g") else Terrain.height(ring[0].x, ring[0].y)
	var base := y0 - 0.4
	var low := base      # the lowest ground drawn at its corners: beside a road that can be under the survey's
	if dg != null:
		for q in ring:
			low = minf(low, _gh(dg, q.x, q.y) - 0.1)
	var roch := ring[0].distance_to(Geometry2D.get_closest_point_to_segment(ring[0],Vector2(-1908,-148),Vector2(-1570,448)))<65
	var luton := ring[0].distance_to(Vector2(1190,2220))<157
	var strood := _strood_hs(ring[0])
	var oldtown := roch or luton or strood
	var H := float(String(t.get("height", "0")).to_float())
	var rise := -1.0
	var measured := t.has("_hw")
	if not H > 0.0 and measured:
		H = float(t["_hw"]) * 0.1
		rise = float(t["_hr"]) * 0.1 - H
	if not H > 0.0:
		var lv := float(String(t.get("building:levels", "0")).to_float())
		if lv > 0.0:
			H = lv * 3.1 + 1.0
	if not H > 0.0:
		H = BUILD_H.get(t["building"], 9.0 if absf(A) > 700.0 else 6.5 + hs(id) * 2.5)
	if oldtown and not t.has("_site"):
		var levels:=int(t.get("building:levels","0"))
		if levels>0 and levels<=4 and H<levels*2.85:
			rise=maxf(1.0,H+rise-levels*2.85)
			H=levels*2.85
	H = minf(H, 250.0)
	var bt: String = t["building"]
	var shape: String = t.get("roof:shape", "")
	var ind := bt in ["industrial", "warehouse", "retail", "commercial", "supermarket", "manufacture", "hangar"] or absf(A) > 1500.0
	# on the old high streets a mapped "retail" building is a terraced shop with rooms above, not a shed
	if oldtown and bt in ["retail", "commercial"] and absf(A) < 900.0:
		ind = false
	var wc := lin(SHED[int(hs(id + 1.0) * SHED.size())] if ind else BRICK[int(hs(id + 1.0) * BRICK.size())])
	wc = tag_colour(t, "building:colour", wc)
	if t.has("shop") or t.has("_shop") or bt in ["retail", "kiosk", "supermarket"]:
		wc.a = 0.5
	if t.get("building:material", "") in ["brick"] and not t.has("building:colour"):
		var alpha:=wc.a
		wc = lin(BRICK[int(hs(id + 1.0) * 4.0)])
		wc.a=alpha
	if oldtown and not ind and not t.has("_site"):
		var shop_alpha:=wc.a
		if luton and not t.has("shop") and not t.has("amenity") and hs(id+9.0)<0.47: shop_alpha=1.0
		if not t.has("building:colour"):
			var shades:=["#92684f","#a06651","#ded6c3","#b6a384","#806551","#dfd9ce"] if roch else (["#8e5a45","#a0705a","#d9d2c2","#7d5446","#c9b89a","#e2ddd2"] if strood else ["#cbc4b8","#9f745b","#c1b7a5","#866653","#dfd9cd"])
			wc=lin(shades[int(hs(id)*shades.size())%shades.size()])
		if t.get("name","") in ["Eastgate House","Restoration House"]: wc=lin("#985641")
		elif t.get("name","")=="The Six Poor Travellers' House": wc=lin("#d1c3ad")
		else: wc.a=shop_alpha
	var pitched_rc := tag_colour(t, "roof:colour", lin(ROOF[int(hs(id + 2.0) * ROOF.size())]))
	var rc := tag_colour(t, "roof:colour", lin("#5e5e5c") if ind or H > 11.0 else pitched_rc)
	# a flat roof sits between the measured eaves and the parapet / plant on top
	var flat_h := H
	if measured and rise > 0.0:
		flat_h = H + minf(rise, 3.0) * 0.5
	var pitched := false
	if shape in ["gabled", "hipped", "pitched", "half-hipped", "gambrel", "mansard", "saltbox"]:
		pitched = true
	elif shape == "" and not ind and H <= 15.0 and ring.size() <= (24 if oldtown else 14) and absf(A) < 1200.0:
		pitched = not measured or rise > 1.2
	var n := ring.size()
	var u := 0.0
	var top := H if pitched else flat_h
	if pitched and not ind and not oldtown and absf(A) > 28.0 and absf(A) < 260.0 and H < 11.0 and wc.a > 0.75 and not t.has("_site"):
		_house_front(ring, y0, H, rise if rise > 0.0 else 2.2, id, detail, grid, segs, dg)
	var fv := maxf(1.0,roundf((y0 + top - base)/3.1))
	for i in n:
		var a := ring[i]
		var b := ring[(i + 1) % n]
		var d := b - a
		var L := d.length()
		if L < 0.01:
			continue
		var nn := Vector3(d.y / L, 0.0, -d.x / L)
		var u1 := u + L / 3.6
		if oldtown and L>2.8 and L<40 and top>3:
			var axis:=d/L
			var mid:Vector2=(a+b)*0.5
			var outward:=Vector2(nn.x,nn.z)
			if Geometry2D.is_point_in_polygon(mid+outward*0.12,ring): outward=-outward
			var trim:=lin("#d4c7b2" if roch else "#aba397")
			detail.block(mid,axis,y0+top-0.24,L,0.22,0.36,trim)
			if wc.a<0.75:
				var front:=trim
				if roch:
					var paints:=["#1f3b2c","#1d2a44","#5a1f26","#2b2d2f","#e9e2d0","#2f4a3c","#3a2430"]
					front=lin(paints[int(hs(id+i*1.7)*paints.size())%paints.size()])
				for end in [-1,1]:
					detail.block(mid+axis*(L*0.5-0.12)*end,axis,y0,0.20,2.85,0.28,front)
				# Rochester's independent shops have painted timber fronts in deep heritage colours, a deep fascia with
				# thin gilt lines and a stall riser (Street View, Oct 2026; Gemini); elsewhere a plain stone trim
				if roch:
					detail.block(mid,axis,y0+2.5,L,0.62,0.4,front)
					detail.block(mid+outward*0.205,axis,y0+2.56,L-0.5,0.03,0.02,lin("#b8944e"))
					detail.block(mid+outward*0.205,axis,y0+3.06,L-0.5,0.03,0.02,lin("#b8944e"))
					detail.block(mid,axis,y0,L-0.3,0.55,0.24,front)
				else:
					detail.block(mid,axis,y0+2.66,L,0.12,0.46,trim)
				if roch and L<10 and i%2==0:
					var pin:=mid+axis*L*0.32
					detail.block(pin+outward*0.56,axis,y0+4.0,0.06,0.06,1.25,lin("#212424"))
					detail.block(pin+outward*0.73,axis,y0+3.18,0.12,0.76,0.8,lin("#173130"))
					detail.block(pin+outward*0.73,axis,y0+3.2,0.14,0.04,0.8,lin("#c4a364"))
			# Rochester's street lights: black lanterns on scrolled iron brackets fixed to the shop fronts at first-floor
			# level, about one front in two (Street View, Oct 2026)
			if roch and L >= 4.5 and top > 5.0 and hs(id + i * 3.1) < 0.5 and _road_dist(grid, segs, mid + outward * 1.0) < 9.0:
				var lp := mid - axis * L * 0.3
				var lk := lin("#1b1c1e")
				detail.block(lp + outward * 0.08, axis, y0 + 4.3, 0.16, 0.5, 0.1, lk)
				detail.block(lp + outward * 0.38, axis, y0 + 4.62, 0.05, 0.05, 0.62, lk)
				detail.block(lp + outward * 0.3, axis, y0 + 4.4, 0.04, 0.04, 0.45, lk)
				detail.block(lp + outward * 0.68, axis, y0 + 4.5, 0.05, 0.14, 0.05, lk)
				detail.block(lp + outward * 0.68, axis, y0 + 4.42, 0.3, 0.08, 0.3, lk)
				detail.block(lp + outward * 0.68, axis, y0 + 3.92, 0.26, 0.5, 0.26, lin("#eedfc2"))
				detail.block(lp + outward * 0.68, axis, y0 + 3.86, 0.2, 0.08, 0.2, lk)
				detail.block(lp + outward * 0.68, axis, y0 + 4.42, 0.36, 0.05, 0.36, lk)
			if i==0 and not ind and rise>0 and top>4:
				var stack:=mid-outward*1.2
				detail.block(stack,axis,y0+top-0.5,1.1,rise+1.1,0.66,lin("#724539"))
				detail.block(stack,axis,y0+top+rise+0.58,1.22,0.14,0.78,trim)
				for pot in [-1,0,1]:
					detail.block(stack+axis*pot*0.33,axis,y0+top+rise+0.72,0.23,0.56,0.23,lin("#995e40"))
			u=0
			u1=maxf(1,roundf(L/2.75))
		var a0 := Vector3(a.x, base, a.y)
		var b0 := Vector3(b.x, base, b.y)
		var b1 := Vector3(b.x, y0 + top, b.y)
		var a1 := Vector3(a.x, y0 + top, a.y)
		if low < base - 0.02 and not _by_old_ground(a, b):
			# a plain footing down to ground that was lowered to meet a road; none where the wall stands over a road, a
			# path, a tunnel or a deck that people or cars can use under it (it hung across them, solid)
			var fl := maxf(low, base - 9.0)
			var pf := Vector2(0.05, 0.05)
			var keep := below.clear(a, b, fl, base) if below != null else PackedFloat32Array([0.0, 1.0])
			for k in range(0, keep.size(), 2):
				var c := a + d * keep[k]
				var e := a + d * keep[k + 1]
				walls.tri_uv(Vector3(c.x, fl, c.y), Vector3(e.x, fl, e.y), Vector3(e.x, base, e.y), pf, pf, pf, nn, wc)
				walls.tri_uv(Vector3(c.x, fl, c.y), Vector3(e.x, base, e.y), Vector3(c.x, base, c.y), pf, pf, pf, nn, wc)
		if bt in NO_WINDOWS:
			# lock-up garages, sheds and huts: plain wall, no house windows (2.0.0 shots of Coty's Lock-up)
			var pl := Vector2(0.05, 0.05)
			walls.tri_uv(a0, b0, b1, pl, pl, pl, nn, wc)
			walls.tri_uv(a0, b1, a1, pl, pl, pl, nn, wc)
		else:
			walls.tri_uv(a0, b0, b1, Vector2(u, 0.0), Vector2(u1, 0.0), Vector2(u1, fv), nn, wc)
			walls.tri_uv(a0, b1, a1, Vector2(u, 0.0), Vector2(u1, fv), Vector2(u, fv), nn, wc)
		u = u1
	var hip := shape == "hipped" or shape == "half-hipped" or (shape == "" and hs(id + 5.0) < 0.35)
	if not (pitched and _gable(ring, A, y0 + H, rise, hip, wc, pitched_rc, walls, roofs)):
		var idx := Geometry2D.triangulate_polygon(ring)
		for i in range(0, idx.size(), 3):
			var a := ring[idx[i]]
			var b := ring[idx[i + 1]]
			var d := ring[idx[i + 2]]
			roofs.tri(Vector3(a.x, y0 + top, a.y), Vector3(b.x, y0 + top, b.y), Vector3(d.x, y0 + top, d.y), Vector3.UP, rc)
	var bb := Rect2(ring[0], Vector2.ZERO)
	for q in ring:
		bb = bb.expand(q)
	_grid_add(bgrid, bb.position.x, bb.position.y, bb.end.x, bb.end.y, ring)


## Strood High Street and the shops of North Street and Commercial Road at its west end (the one-way loop).
static func _strood_hs(q: Vector2) -> bool:
	return q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(-2140, -385), Vector2(-2420, -630))) < 40.0 \
			or q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(-2420, -630), Vector2(-2590, -655))) < 40.0


const DOORS := ["#1d2f4f", "#5a1a1c", "#1f3a2a", "#151618", "#e6e3da", "#6b4a2e", "#3d4650"]

## What every ordinary house gets: a front door with a white frame and a step on the wall that faces
## the street, and a brick chimney stack with pots on the ridge.
static func _house_front(ring: PackedVector2Array, y0: float, H: float, rise: float, id: float, detail: Solid, grid: Dictionary, segs: PackedFloat32Array, dg: Drawn = null) -> void:
	var n := ring.size()
	var best := -1
	var near := 30.0
	var longest := 0.0
	var ridge := Vector2.RIGHT
	var centre := Vector2.ZERO
	for i in n:
		var a := ring[i]
		var d := ring[(i + 1) % n] - a
		var L := d.length()
		centre += a
		if L > longest:
			longest = L
			ridge = d / L
		if L < 3.2:
			continue
		var out := Vector2(d.y, -d.x) / L
		var mid := a + d * 0.5
		if Geometry2D.is_point_in_polygon(mid + out * 0.12, ring):
			out = -out
		var rd := _road_dist(grid, segs, mid + out * 2.0)
		if rd < near:
			near = rd
			best = i
	centre /= n
	var brick := lin("#7a4a3a")
	var stack := centre + ridge * (longest * 0.3 * (1.0 if hs(id + 3.0) < 0.5 else -1.0))
	detail.block(stack, ridge, y0 + H + rise * 0.35, 0.95, rise * 0.65 + 0.85, 0.5, brick)
	for pot in [-1, 1]:
		detail.block(stack + ridge * pot * 0.24, ridge, y0 + H + rise + 0.85, 0.2, 0.36, 0.2, lin("#a0603f"))
	if best < 0:
		return
	var a := ring[best]
	var d := ring[(best + 1) % n] - a
	var L := d.length()
	var axis := d / L
	var out := Vector2(axis.y, -axis.x)
	if Geometry2D.is_point_in_polygon(a + d * 0.5 + out * 0.12, ring):
		out = -out
	var at := a + d * (0.28 if hs(id + 4.0) < 0.5 else 0.72)
	var g := maxf(y0 - 0.4, minf(_gh(dg, at.x + out.x * 0.5, at.y + out.y * 0.5), y0 + 0.5))
	detail.block(at + out * 0.03, axis, g, 1.16, 2.3, 0.08, lin("#e9e6dd"))
	detail.block(at + out * 0.07, axis, g + 0.12, 0.9, 2.02, 0.08, lin(DOORS[int(hs(id + 6.0) * DOORS.size()) % DOORS.size()]))
	detail.block(at + out * 0.3, axis, g - 0.3, 1.3, 0.42, 0.55, lin("#9c978c"))


const RANK := {"motorway": 6, "trunk": 5, "primary": 4, "secondary": 3, "tertiary": 2, "motorway_link": 5,
	"trunk_link": 4, "primary_link": 3, "secondary_link": 2, "tertiary_link": 1, "service": 0, "track": 0, "pedestrian": 0}

## Dressing every road gets: give-way lines where it ends on a bigger road or a roundabout,
## and lamp columns along roads that have pavements.
static func _dress(dress: Array, marks: Flat, mesh: Solid, grid: Dictionary, segs: PackedFloat32Array, roads: Array, bgrid: Dictionary, white: Color, parked: PackedFloat32Array, parkcol: Solid, props := false, dg: Drawn = null) -> void:
	var grey := lin("#787d80")
	var lens := lin("#d8d8d0")
	for d in dress:
		var p: PackedVector2Array = d[0]
		var hts: PackedFloat32Array = d[1]
		var w: float = d[2]
		var ri: int = d[3]
		if p.size() < 2 or ri >= roads.size():
			continue
		var ow: int = roads[ri][4]
		var rank: int = RANK.get(roads[ri][2], 1)
		var rb: bool = roads[ri][6]
		var span := 0.0
		for i in p.size() - 1:
			span += p[i].distance_to(p[i + 1])
		marks.owner = d[4]
		for e in 2:
			if props:
				break   # second pass: lamp columns and parked cars only, once the buildings are known
			if rb or (e == 0 and ow == 1) or (e == 1 and ow == -1):
				continue
			var last := p.size() - 1
			var at: Vector2 = p[0] if e == 0 else p[last]
			var inward: Vector2 = (p[1] - p[0]).normalized() if e == 0 else (p[last - 1] - p[last]).normalized()
			var major := 0.0
			var c := Vector2i(floori(at.x / 40.0), floori(at.y / 40.0))
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					var cell := c + Vector2i(dx, dz)
					if not grid.has(cell):
						continue
					for si in grid[cell]:
						var o: int = int(si) * SEG
						var other: int = int(segs[o + 4])
						if other == ri or other >= roads.size():
							continue
						if not (roads[other][6] or int(RANK.get(roads[other][2], 1)) > rank):
							continue
						var a := Vector2(segs[o], segs[o + 1])
						var b := Vector2(segs[o + 2], segs[o + 3])
						if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) > 0.6:
							continue
						if absf((b - a).normalized().dot(inward)) > 0.8:
							continue
						major = maxf(major, float(roads[other][3]))
			if major <= 0.0:
				continue
			var back := major * 0.5 + 0.5
			if span < back + 4.0:
				continue
			var h := prof(p, hts, 0 if e == 0 else last, back if e == 0 else -back)
			var mid := at + inward * back
			var left := Vector2(-inward.y, inward.x)
			var from := mid + left * (0.15 if ow == 0 else -(w * 0.5 - 0.25))
			var to := mid + left * (w * 0.5 - 0.25)
			for row in 2:
				var off := inward * (row * 0.45)
				marks.dashes(PackedVector2Array([from + off, to + off]), 0.0, 0.2, 0.6, 0.3, white, PackedFloat32Array([h, h]))
		marks.owner = -1
		if not d[5] or not props:
			continue
		var tall := 6.0 if rank <= 1 else 8.0
		var dist := 0.0
		var next := 14.0
		var index := 0
		for j in range(1, p.size()):
			var a := p[j - 1]
			var b := p[j]
			var length := a.distance_to(b)
			if length < 0.01:
				continue
			var axis := (b - a) / length
			var normal := Vector2(-axis.y, axis.x)
			while next < dist + length:
				var f := (next - dist) / length
				var side := 1.0 if index % 2 == 0 else -1.0
				var q := a.lerp(b, f) + normal * side * (w * 0.5 + 0.55)
				var h := lerpf(hts[j - 1], hts[j], f)
				index += 1
				next += 34.0
				if _in_building(bgrid, q) or _road_dist(grid, segs, q) < w * 0.5 + 0.3:
					continue
				var lamp := q - normal * side * 1.3
				mesh.block(q, axis, h, 0.16, tall, 0.16, grey)
				mesh.block((q + lamp) * 0.5, normal, h + tall, 1.3, 0.09, 0.09, grey)
				mesh.block(lamp, axis, h + tall - 0.1, 0.6, 0.12, 0.26, lens)
				mesh.heads.append([Vector3(lamp.x, h + tall - 0.12, lamp.y), axis, 0.5, 0.2])
			dist += length
		if roads[ri][2] in ["residential", "unclassified", "living_street"]:
			_garden_fronts(mesh, p, w, grid, segs, bgrid, dg)
		if not d[6] or span < 44.0:
			continue
		# residential streets: cars parked half on the pavement, clear of junctions, drives and lamp columns
		for side in [-1.0, 1.0]:
			dist = 0.0
			next = 13.0 + hs(p[0].x * 0.71 + side) * 5.0
			for j in range(1, p.size()):
				var a := p[j - 1]
				var b := p[j]
				var length := a.distance_to(b)
				if length < 0.01:
					continue
				var axis := (b - a) / length
				var normal := Vector2(-axis.y, axis.x)
				var slope := (hts[j] - hts[j - 1]) / length
				while next < dist + length:
					var f := (next - dist) / length
					var here := next
					var q: Vector2 = a.lerp(b, f) + normal * side * (w * 0.5 + 0.55)
					var r := hs(q.x * 1.31 + q.y * 0.77)
					next += 5.7 + hs(q.x * 0.37 + q.y) * 1.3
					if here > span - 13.0 or r > 0.4:
						continue
					# not on a bend: the road must run straight for 9 m either side, or a car rounding it clips the parked one
					var bent := false
					if f * length < 9.0 and j > 1:
						bent = axis.dot((p[j - 1] - p[j - 2]).normalized()) < 0.966
					if not bent and (1.0 - f) * length < 9.0 and j < p.size() - 1:
						bent = axis.dot((p[j + 1] - p[j]).normalized()) < 0.966
					if bent:
						continue
					var k := roundi((here - 14.0) / 34.0)
					if absf(here - (14.0 + 34.0 * k)) < 3.2 and (k % 2 == 0) == (side > 0.0):
						continue
					var clear := true
					for along in [-2.7, 0.0, 2.7]:
						var qq: Vector2 = q + axis * along
						if _in_building(bgrid, qq) or _in_building(bgrid, qq + normal * side * 0.95) or _road_dist(grid, segs, qq) < w * 0.5 + 0.25:
							clear = false
							break
					if not clear:
						continue
					var h := lerpf(hts[j - 1], hts[j], f)
					# no parking where the ground beside the road is a bank or a drop
					if absf(Terrain.height(q.x, q.y) - h) > 0.35:
						continue
					var dir: Vector2 = axis * side
					parked.append_array(PackedFloat32Array([q.x, h + 0.04, q.y, atan2(dir.x, dir.y), slope * side, r]))
					parkcol.block(q, axis, h + 0.1, 4.0, 1.25, 1.72, white)
				dist += length


## Front garden boundaries along a residential street: the map has none, but almost every house front in Medway
## has one. Along the back of each pavement, wherever a house stands 3 to 16 m behind it, each plot of about
## 8 m gets a hedge, a low brick wall with a coping, a timber fence, or nothing (an open front), with a gap
## for the drive. Never across a side road, a building or a path into one.
const GARDEN_STYLES := [["#3f5a2c", 1.05, 0.75], ["#3a5228", 1.3, 0.85], ["#8a5a46", 0.7, 0.24], ["#9a6a52", 0.55, 0.24], ["#6d5440", 1.0, 0.08], ["#e6e3da", 0.8, 0.08]]

static func _garden_fronts(mesh: Solid, p: PackedVector2Array, w: float, grid: Dictionary, segs: PackedFloat32Array, bgrid: Dictionary, dg: Drawn = null) -> void:
	var off := w * 0.5 + 2.15
	for side: float in [-1.0, 1.0]:
		var dist := 0.0
		for j in range(1, p.size()):
			var a := p[j - 1]
			var b := p[j]
			var length := a.distance_to(b)
			if length < 0.5:
				dist += length
				continue
			var axis := (b - a) / length
			var normal: Vector2 = Vector2(-axis.y, axis.x) * side
			var s := 1.5
			while s < length - 1.5:
				var here := dist + s
				var plot := floori(here / 8.0)
				var within := here - plot * 8.0
				var q: Vector2 = a + axis * s + normal * off
				s += 2.0
				# a drive: the first 3 m of the plot, in about half the plots
				var r := hs(float(plot) * 1.7 + q.x * 0.013 + side * 5.1)
				if within < 3.0 and r < 0.55:
					continue
				var style := int(hs(float(plot) * 0.61 + p[0].x * 0.07 + side) * 7.0)
				if style >= GARDEN_STYLES.size():
					continue   # open front
				if _in_building(bgrid, q) or _in_building(bgrid, q + normal * 0.6) or _road_dist(grid, segs, q) < minf(4.6, off - 0.4):
					continue
				var house := false
				for k in [3.0, 6.0, 9.0, 12.0, 16.0]:
					if _in_building(bgrid, q + normal * k):
						house = true
						break
				if not house:
					continue
				var st: Array = GARDEN_STYLES[style]
				var g := _gh(dg, q.x, q.y)
				var col := lin(st[0]) * (0.9 + hs(q.y * 0.3) * 0.2)
				col.a = 1.0
				mesh.block(q + normal * float(st[2]) * 0.5, axis, g - 0.2, 2.02, float(st[1]) + 0.2, float(st[2]), col)
				if style == 2 or style == 3:
					mesh.block(q + normal * float(st[2]) * 0.5, axis, g + float(st[1]), 2.06, 0.07, float(st[2]) + 0.08, lin("#b8b0a0"))
			dist += length


static func _has_kerbstones(t: Dictionary, p: PackedVector2Array) -> bool:
	return t.get("name","")=="Luton High Street" or (t.get("name","")=="High Street" and p[0].x < -1540 and p[0].x > -1950 and t.get("surface","")=="paving_stones")


## The kerbstones of an old high street, both sides of walks[wi]: they follow the road's slope and turn with it, and leave the
## mouths of other roads open. (Until 2.5.0 a level box for every stretch: a step at every joint on a slope, and open ends in a bend.)
## Their top lies just over the pavement and the paving behind, whose edges end under it (LmRochD.STRIP_IN).
static func _kerbstones(mesh: Solid, walks: Array, wi: int, grid: Dictionary, segs: PackedFloat32Array, roads: Array) -> void:
	const FACE := 0.005     # from the road's edge
	const BACK := 0.22
	const UP := 0.15        # over the road's own height
	const DOWN := 0.07
	const BIT := 0.25
	var p: PackedVector2Array = walks[wi][0]
	var hts: PackedFloat32Array = walks[wi][1]
	var half: float = walks[wi][2] * 0.5
	var own: String = roads[walks[wi][4]][0]
	var col := lin("#999489")
	var last := p.size() - 1
	var turns := PackedVector2Array()       # at each point the way out to the +1 side, longer in a bend
	for j in last + 1:
		var d0 := (p[j] - p[j - 1]).normalized() if j > 0 else -_walk_on(walks, wi, p[0])
		var d1 := (p[j + 1] - p[j]).normalized() if j < last else _walk_on(walks, wi, p[last])
		if d0 == Vector2.ZERO or d0.dot(d1) < 0.3: d0 = d1 if j < last else d0
		if d1 == Vector2.ZERO or d0.dot(d1) < 0.3: d1 = d0
		var d := (d0 + d1).normalized()
		turns.append(Vector2(-d.y, d.x) / maxf(d.dot(d1), 0.8))
	for j in range(1, last + 1):
		var a := p[j - 1]
		var b := p[j]
		var length := a.distance_to(b)
		if length < 0.01:
			continue
		var others := PackedInt32Array()    # the other roads' stretches near by
		var c0 := Vector2i(((a.min(b) - Vector2(16, 16)) / 40.0).floor())
		var c1 := Vector2i(((a.max(b) + Vector2(16, 16)) / 40.0).floor())
		for cx in range(c0.x, c1.x + 1):
			for cz in range(c0.y, c1.y + 1):
				for si in grid.get(Vector2i(cx, cz), []):
					var o := int(si) * SEG
					if not others.has(o) and roads[int(segs[o + 4])][0] != own:
						others.append(o)
		var n := ceili(length / BIT)
		for side: float in [-1.0, 1.0]:
			var ea := turns[j - 1] * side
			var eb := turns[j] * side
			var from := -1
			for k in n + 1:
				var free := k < n
				if free:
					var t := (k + 0.5) / n
					var q := (a + ea * (half + 0.1)).lerp(b + eb * (half + 0.1), t)
					var y := lerpf(hts[j - 1], hts[j], t)
					for o in others:
						var oa := Vector2(segs[o], segs[o + 1])
						var ob := Vector2(segs[o + 2], segs[o + 3])
						var near := Geometry2D.get_closest_point_to_segment(q, oa, ob)
						if near.distance_to(q) < float(roads[int(segs[o + 4])][3]) * 0.5 and absf(lerpf(segs[o + 5], segs[o + 6], oa.distance_to(near) / maxf(oa.distance_to(ob), 0.01)) - y) < 1.5:
							free = false
							break
				if free and from < 0:
					from = k
				elif not free and from >= 0:
					var ends := []
					for t: float in [float(from) / n, float(k) / n]:
						var y := lerpf(hts[j - 1], hts[j], t)
						var f := (a + ea * (half + FACE)).lerp(b + eb * (half + FACE), t)
						var g := (a + ea * (half + BACK)).lerp(b + eb * (half + BACK), t)
						ends.append([Vector3(f.x, y - DOWN, f.y), Vector3(f.x, y + UP, f.y), Vector3(g.x, y + UP, g.y), Vector3(g.x, y - DOWN, g.y)])
					var u := Vector3(b.x - a.x, 0.0, b.y - a.y) / length
					var out := Vector3(-u.z, 0.0, u.x) * side
					for face: Array in [[0, 1, -out], [1, 2, Vector3.UP], [2, 3, out]]:
						mesh.tri(ends[0][face[0]], ends[1][face[0]], ends[1][face[1]], face[2], col)
						mesh.tri(ends[0][face[0]], ends[1][face[1]], ends[0][face[1]], face[2], col)
					for e in 2:
						mesh.tri(ends[e][0], ends[e][1], ends[e][2], u * (e * 2 - 1), col)
						mesh.tri(ends[e][0], ends[e][2], ends[e][3], u * (e * 2 - 1), col)
					from = -1


## The direction in which another of the walks goes on from the point at, or none.
static func _walk_on(walks: Array, wi: int, at: Vector2) -> Vector2:
	for k in walks.size():
		var p: PackedVector2Array = walks[k][0]
		if k == wi or p.size() < 2: continue
		if p[0].distance_to(at) < 0.05: return (p[1] - p[0]).normalized()
		if p[-1].distance_to(at) < 0.05: return (p[-2] - p[-1]).normalized()
	return Vector2.ZERO


static func _street(mesh:Solid,walk:Array,grid:Dictionary,segs:PackedFloat32Array,roads:Array,bgrid:Dictionary,dg:Drawn=null) -> void:
	var pts:PackedVector2Array=walk[0]
	var heights:PackedFloat32Array=walk[1]
	var half:float=walk[2]*0.5
	var luton:bool=walk[3]
	var dist:=0.0
	var next:=4.0
	var index:=0
	var iron:=lin("#283137")
	var blue:=lin("#28527a")
	for j in range(1,pts.size()):
		var a:=pts[j-1]
		var b:=pts[j]
		var length:=a.distance_to(b)
		var axis:=(b-a).normalized()
		var normal:=Vector2(-axis.y,axis.x)
		if length<0.01: continue
		while next<dist+length:
			var fraction:float=(next-dist)/length
			var centre:=a.lerp(b,fraction)
			var h:=lerpf(heights[j-1],heights[j],fraction)
			# Rochester: strings of bunting across the street from front to front (Street View, Oct 2026)
			if not luton and index%6==2:
				var span:=half*2.0+5.0
				mesh.block(centre,normal,h+6.3,span,0.03,0.03,lin("#2a2a2a"))
				var flags:=[lin("#c8323a"),lin("#2f5fa8"),lin("#e8c23a"),lin("#f2f2ee"),lin("#3d8a4a")]
				var nf:=int(span/0.55)
				for fi in nf:
					var at:Vector2=centre+normal*(-span*0.5+(fi+0.5)*span/nf)
					mesh.block(at,normal,h+5.98,0.26,0.3,0.02,flags[(fi+index)%flags.size()])
			for side in [-1,1]:
				var q:Vector2=centre+normal*side*(half+0.52)
				if _in_building(bgrid,q) or _road_dist(grid,segs,q)<half+0.1: continue
				if index%7==(0 if side==1 else 3):
					var pole:=blue if luton else iron
					if not luton:
						# street furniture instead: black cast-iron bins with gold bands, and timber benches (Street View, Oct 2026)
						var furn := int(hs(q.x * 0.31 + q.y) * 4.0)
						if furn == 0:
							mesh.block(q, axis, h, 0.5, 0.95, 0.5, lin("#1c1d1f"))
							mesh.block(q, axis, h + 0.72, 0.54, 0.06, 0.54, lin("#b8944e"))
							mesh.block(q, axis, h + 0.95, 0.42, 0.08, 0.42, lin("#1c1d1f"))
						elif furn == 1:
							for leg: float in [-0.7, 0.7]:
								mesh.block(q + axis * leg, axis, h, 0.08, 0.45, 0.5, lin("#1c1d1f"))
							mesh.block(q, axis, h + 0.45, 1.7, 0.06, 0.45, lin("#7a5a3c"))
							mesh.block(q - normal * side * 0.2, axis, h + 0.55, 1.7, 0.4, 0.05, lin("#7a5a3c"))
						# Rochester's street lights are lanterns on the shop fronts (see _building), not columns
						continue
					mesh.block(q,axis,h-0.25,0.17,1.12,0.17,pole)
					mesh.block(q,axis,h+0.8,0.10,4.55,0.10,pole)
					var lamp:Vector2=q-normal*side*0.59
					mesh.block((lamp+q)*0.5,normal,h+5.16,0.79,0.07,0.07,pole)
					mesh.block(lamp,axis,h+4.65,0.33,0.51,0.33,lin("#eedfc2"))
					mesh.heads.append([Vector3(lamp.x, h + 4.9, lamp.y), axis, 0.35, 0.35])
					mesh.block(lamp,axis,h+5.06,0.51,0.13,0.51,iron)
					mesh.block(lamp,axis,h+4.58,0.39,0.09,0.39,iron)
				elif index%2==0 or not luton:
					mesh.block(q,axis,h-0.2,0.13,1.06,0.13,iron)
					mesh.block(q,axis,h+0.69,0.146,0.05,0.146,lin("#b3a790"))
			index+=1
			next+=4.2
		if luton and a.y>2175 and b.y<=2175:
			var q:=a.lerp(b,(a.y-2175)/(a.y-b.y))-normal*(half+1.35)
			var h:=_gh(dg,q.x,q.y)
			for end in [-1,1]:
				for side in [-1,1]:
					mesh.block(q+axis*end*1.95+normal*side*0.72,axis,h-0.24,0.1,2.62,0.10,blue)
			mesh.block(q,axis,h+2.35,4.2,0.15,1.7,blue)
			mesh.block(q-normal*0.4,axis,h+0.48,3.6,0.12,0.5,iron)
			mesh.block(q-normal*0.72,axis,h+1.2,4,0.10,0.07,blue)
			mesh.block(q-normal*0.72,axis,h+2.12,4,0.20,0.07,lin("#d9dcda"))
		dist+=length


## Name boards for named shops: on the wall that faces the nearest road, above the shop window.
## Each is [position, outward normal, text, wall length].
static func _signs(shops: Array, grid: Dictionary, segs: PackedFloat32Array, dg: Drawn = null) -> Array:
	var out := []
	for sh in shops:
		var ring: PackedVector2Array = sh[0]
		var t: Dictionary = sh[1]
		var y0 := float(t.get("_g", "0")) * 0.1
		var best := -1
		var bd := INF
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i + 1) % ring.size()]
			var L := a.distance_to(b)
			if L < 3.0:
				continue
			var m := (a + b) * 0.5
			var d := _road_dist(grid, segs, m) - L * 0.15
			if d < bd:
				bd = d
				best = i
		if best < 0 or bd > 30.0:
			continue
		var a := ring[best]
		var b := ring[(best + 1) % ring.size()]
		var m := (a + b) * 0.5
		var dir := (b - a).normalized()
		var nrm := Vector2(dir.y, -dir.x)
		if Geometry2D.is_point_in_polygon(m + nrm * 0.5, ring):
			nrm = -nrm
		var street_level:=clampf(_gh(dg,m.x,m.y),y0-0.15,y0+1.35)
		var pos := Vector3(m.x + nrm.x * 0.19, street_level + 2.82, m.y + nrm.y * 0.19)
		out.append([pos, Vector3(nrm.x, 0.0, nrm.y), String(t["name"]), a.distance_to(b)])
	return out


## Old high streets (Rochester, Strood, Luton): the paving runs from the kerb to the shop doors. The map's
## pavement is a 2 m strip beside each road, so any gap between it and a shopfront is filled with the same
## paving, wall by wall, up to 9 m deep, never across another building.
static func _roch_hs(q: Vector2) -> bool:
	return q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(-1908, -148), Vector2(-1570, 448))) < 65.0

static func _forecourts(pending: Array, mesh: Solid, grid: Dictionary, segs: PackedFloat32Array, roads: Array, bgrid: Dictionary, pave: Color, dg: Drawn = null) -> void:
	for pb in pending:
		var full: PackedVector2Array = pb[0]
		if full.size() < 4:
			continue
		var ring := full.slice(0, full.size() - 1)
		if not (_roch_hs(ring[0]) or _strood_hs(ring[0]) or ring[0].distance_to(Vector2(1190, 2220)) < 157.0):
			continue
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i + 1) % ring.size()]
			var L := a.distance_to(b)
			if L < 1.5:
				continue
			var axis := (b - a) / L
			var mid := (a + b) * 0.5
			var out := Vector2(axis.y, -axis.x)
			if Geometry2D.is_point_in_polygon(mid + out * 0.15, ring):
				out = -out
			var gap := -1.0
			var s := 0.3
			while s < 9.0:
				var q := mid + out * s
				if _in_building(bgrid, q):
					break
				if _kerb_dist(grid, segs, roads, q) < 2.05:
					gap = s
					break
				s += 0.5
			if gap < 0.5:
				continue
			var edge := mid + out * gap
			var top := _gh(dg, edge.x, edge.y) + 0.01
			# (the corner of Corporation Street and Parrs Head Mews: not out over the mews, the slab stood up through its tarmac)
			var ends := [L * 0.5, L * 0.5]
			for e in (2 if mid.distance_to(Vector2(-1811.3, -88.1)) < 1.0 else 0):
				while ends[e] > 0.0 and _kerb_dist(grid, segs, roads, mid + axis * ends[e] * (e * 2 - 1) + out * (gap + 0.1)) < 0.0:
					ends[e] -= 0.1
			mesh.block(mid + axis * (ends[1] - ends[0]) * 0.5 + out * (gap * 0.5 + 0.05), axis, top - 0.45, ends[0] + ends[1], 0.45, gap + 0.1, pave)


## Distance from q to the nearest road's edge (its centre line less half its width).
## Strood's main roads: a signal crossing wherever a mapped footway crosses them (the map keeps no crossing
## tags here). White studs across, zig-zags along both kerbs, buff tactile paving and a signal pole at each
## end (Street View, Sept 2026; Gemini: the gyratory has signalised crossings with zig-zags and tactile paving).
static func _strood_crossings(feats: Array, mesh: Solid, segs: PackedFloat32Array, roads: Array, dg: Drawn = null) -> void:
	var white := lin("#e6e3d8")
	var tactile := lin("#c9a96b")
	var pole := lin("#3a3d40")
	var done := PackedVector2Array()
	for f in feats:
		var t: Dictionary = f["t"]
		if t.get("highway", "") not in ["footway", "path", "pedestrian"]:
			continue
		var p: Array = f["p"]
		for k in range(0, p.size() - 3, 2):
			var fa := Vector2(p[k], p[k + 1]) * 0.1
			var fb := Vector2(p[k + 2], p[k + 3]) * 0.1
			if not (_strood_hs(fa) or _strood_hs(fb)):
				continue
			for o in range(0, segs.size(), SEG):
				var ri := int(segs[o + 4])
				if ri >= roads.size() or roads[ri][2] not in ["primary", "secondary"]:
					continue
				var sa := Vector2(segs[o], segs[o + 1])
				var sb := Vector2(segs[o + 2], segs[o + 3])
				var hit = Geometry2D.segment_intersects_segment(fa, fb, sa, sb)
				if hit == null:
					continue
				var q: Vector2 = hit
				var near := false
				for d in done:
					if d.distance_to(q) < 12.0:
						near = true
						break
				if near:
					continue
				done.append(q)
				var ax := (sb - sa).normalized()
				var nr := Vector2(-ax.y, ax.x)
				var half: float = float(roads[ri][3]) * 0.5
				var tt := clampf((q - sa).dot(ax) / maxf(sa.distance_to(sb), 0.01), 0.0, 1.0)
				var h := lerpf(segs[o + 5], segs[o + 6], tt) + 0.03
				# two lines of studs across the road, 2.6 m apart
				for side: float in [-1.3, 1.3]:
					var n := int(half * 2.0 / 0.6)
					for s in n:
						var at := q + ax * side + nr * (-half + (s + 0.5) * half * 2.0 / n)
						mesh.block(at, ax, h, 0.12, 0.02, 0.12, white)
					# stop lines 1.7 m back from the studs
					mesh.block(q + ax * side * 2.6, nr, h, half * 2.0 - 0.4, 0.02, 0.3, white)
				# zig-zags along both kerbs, 8 marks each way
				for dir: float in [-1.0, 1.0]:
					for kerb_side: float in [-1.0, 1.0]:
						for z in 8:
							var u0: float = dir * (3.2 + z * 1.0)
							var w0: float = kerb_side * (half - 0.35 - (0.25 if z % 2 == 0 else 0.0))
							var w1: float = kerb_side * (half - 0.35 - (0.0 if z % 2 == 0 else 0.25))
							var a2 := q + ax * u0 + nr * w0
							var b2 := q + ax * (u0 + dir * 1.0) + nr * w1
							var dv := b2 - a2
							mesh.block((a2 + b2) * 0.5, dv.normalized(), h, dv.length(), 0.02, 0.1, white)
				# tactile paving and a signal pole at each end
				for e: float in [-1.0, 1.0]:
					var foot := q + nr * e * (half + 1.0)
					var fh := _gh(dg, foot.x, foot.y) + 0.01
					mesh.block(foot, nr, maxf(fh, h + 0.1), 2.6, 0.02, 1.2, tactile)
					var pp := q + nr * e * (half + 0.6) + ax * 1.7
					var ph := maxf(_gh(dg, pp.x, pp.y), h)
					mesh.block(pp, ax, ph, 0.12, 3.0, 0.12, pole)
					mesh.block(pp, ax, ph + 2.1, 0.32, 0.75, 0.26, lin("#1a1a1a"))
					mesh.block(pp + nr * e * 0.14, ax, ph + 2.55, 0.2, 0.2, 0.03, lin("#c23a2a"))
					mesh.block(pp + nr * e * 0.14, ax, ph + 2.25, 0.2, 0.2, 0.03, lin("#3aa65a"))
					mesh.block(pp, ax, ph + 1.05, 0.16, 0.22, 0.14, lin("#d6b02a"))   # push-button box

static func _kerb_dist(grid: Dictionary, segs: PackedFloat32Array, roads: Array, q: Vector2) -> float:
	var best := INF
	var c := Vector2i(floori(q.x / 40.0), floori(q.y / 40.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cell := c + Vector2i(dx, dz)
			if not grid.has(cell):
				continue
			for si in grid[cell]:
				var o := int(si) * SEG
				var ri := int(segs[o + 4])
				var half: float = float(roads[ri][3]) * 0.5 if ri < roads.size() else 3.0
				var p := Geometry2D.get_closest_point_to_segment(q, Vector2(segs[o], segs[o + 1]), Vector2(segs[o + 2], segs[o + 3]))
				best = minf(best, p.distance_to(q) - half)
	return best


static func _road_dist(grid: Dictionary, segs: PackedFloat32Array, q: Vector2) -> float:
	var best := INF
	var c := Vector2i(floori(q.x / 40.0), floori(q.y / 40.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var cell := c + Vector2i(dx, dz)
			if not grid.has(cell):
				continue
			for si in grid[cell]:
				var o := int(si) * SEG
				var p := Geometry2D.get_closest_point_to_segment(q, Vector2(segs[o], segs[o + 1]), Vector2(segs[o + 2], segs[o + 3]))
				best = minf(best, p.distance_to(q))
	return best


## Ground for one tile: two detail levels, collision, and the land cover colour map.
# Sub-metre coverage in terrain UVs, reaching just past each kerb.
# Exclude bridge spans so their lower roads and riverbanks remain visible.
## Where the tile's ground is not drawn: under tarmac at ground level. Two pixels per metre.
## Each road is stamped along its line with a disc of its half width (native image blits, not per-pixel script).
## paved: runs of land-map cells [row, first column, column past the last] that are block paving (_paved_centres).
## With any, the image keeps a second channel, read by shaders/terrain.gdshader as alpha: 0 where the ground is
## paved, 1 elsewhere (as a one-channel image reads), so the paving needs no texture or uniform of its own.
## Where tarmac hides the ground, 0.5 m a pixel, for the terrain shader (which draws the ground where the image,
## read between pixels, is under one half). The pixels along each edge hold how far inside or outside it they lie, so the
## line the shader cuts along is the road's own edge to a centimetre or two (2.0.1: hard round stamps laid a quarter of
## a metre too far towards +x and +z hid the ground up to 0.6 m beyond one edge of every road without a pavement, an
## open slot with nothing drawn in it, and left tufts of ground standing in the carriageway along the other).
static func _asphalt_mask(lines:Array,origin:Vector2,paved:=PackedInt32Array()) -> Image:
	const N := 2000
	var img:=Image.create(N,N,false,Image.FORMAT_LA8)
	var st := 1
	if not paved.is_empty():
		st = 2
		var px:=N/int(Terrain.info.get("land_n",500))
		img.fill(Color(0,0,0,1))
		for k in range(0,paved.size(),3):
			img.fill_rect(Rect2i(paved[k+1]*px,paved[k]*px,(paved[k+2]-paved[k+1])*px,px),Color(0,0,0,0))
	# the inside of each road first, in whole pixels, kept clear of the pixels its edges cross
	var stamps:={}
	for line in lines:
		var points:PackedVector2Array=line[0]
		var radius:float=float(line[1])-2.0
		if radius<0.5: continue
		var ri:=ceili(radius)
		var size:=ri*2+1
		var sk:=int(radius*4.0)
		if not stamps.has(sk):
			var s:=Image.create(size,size,false,Image.FORMAT_LA8)
			for y in size:
				for x in size:
					if Vector2(x-ri,y-ri).length()<radius: s.set_pixel(x,y,Color(1,1,1,1))
			stamps[sk]=s
		var stamp:Image=stamps[sk]
		var rect:=Rect2i(0,0,size,size)
		for j in range(1,points.size()):
			var a:=(points[j-1]-origin)*2.0
			var b:=(points[j]-origin)*2.0
			if maxf(a.x,b.x)< -ri or maxf(a.y,b.y)< -ri or minf(a.x,b.x)>N+ri or minf(a.y,b.y)>N+ri: continue
			var n:=maxi(1,ceili(a.distance_to(b)/maxf(radius*0.4,1.0)))
			for k in n+1:
				var c:=a.lerp(b,float(k)/n)
				if c.x< -ri or c.y< -ri or c.x>N+ri or c.y>N+ri: continue
				img.blend_rect(stamp,rect,Vector2i(roundi(c.x-0.5)-ri,roundi(c.y-0.5)-ri))
	if paved.is_empty():
		img.convert(Image.FORMAT_R8)
	# then the band along each edge
	var px := img.get_data()
	for line in lines:
		var points: PackedVector2Array = line[0]
		var R := float(line[1]) - 0.06   # 3 cm inside the edge: the stitching strip starts 5 cm inside it
		var np := points.size()
		for j in range(1, np):
			var a := (points[j - 1] - origin) * 2.0
			var b := (points[j] - origin) * 2.0
			if maxf(a.x, b.x) < -R - 2.0 or maxf(a.y, b.y) < -R - 2.0 or minf(a.x, b.x) > N + R + 2.0 or minf(a.y, b.y) > N + R + 2.0:
				continue
			var L := a.distance_to(b)
			if L < 0.02:
				continue
			var u := (b - a) / L
			# as far past each end as the mitre with the next stretch needs; round the outside of a sharper bend, and
			# past the line's ends, an arc
			var ea := 0.0
			var eb := 0.0
			if j > 1:
				var ta := absf((points[j - 1] - points[j - 2]).angle_to(u))
				if ta < 0.35:
					ea = R * tan(ta * 0.5)
				else:
					_mask_arc(px, st, N, a, R)
			else:
				_mask_arc(px, st, N, a, R)
			if j < np - 1:
				var tb := absf(u.angle_to(points[j + 1] - points[j]))
				if tb < 0.35:
					eb = R * tan(tb * 0.5)
			else:
				_mask_arc(px, st, N, b, R)
			for side: float in [-1.0, 1.0]:
				var nr := Vector2(-u.y, u.x) * side
				var p0 := a - u * ea + nr * R
				var p1 := b + u * eb + nr * R
				if absf(u.x) >= absf(u.y):
					# a column at a time: from a pixel beyond the edge, and in to where the stamps reach
					var c0 := maxi(0, ceili(minf(p0.x, p1.x) - 0.5))
					var c1 := mini(N - 1, floori(maxf(p0.x, p1.x) - 0.5))
					var sl := u.y / u.x
					var w := absf(nr.y)
					var inwards := -1 if nr.y > 0.0 else 1
					var deep := ceili(4.4 / w) + 1
					for cx in range(c0, c1 + 1):
						var ze := p0.y + (cx + 0.5 - p0.x) * sl - 0.5      # the edge, in pixel rows
						var cz := floori(ze + 1.0 / w) if inwards < 0 else ceili(ze - 1.0 / w)
						var val := 0.5 + (cz - ze) * inwards * w * 0.5
						for m in deep:
							if cz >= 0 and cz < N:
								var k := (cz * N + cx) * st
								var by := 255 if val >= 1.0 else int(val * 255.0)
								if by > px[k]:
									px[k] = by
									if st == 2 and by > 127:
										px[k + 1] = 255
							cz += inwards
							val += w * 0.5
				else:
					var c0 := maxi(0, ceili(minf(p0.y, p1.y) - 0.5))
					var c1 := mini(N - 1, floori(maxf(p0.y, p1.y) - 0.5))
					var sl := u.x / u.y
					var w := absf(nr.x)
					var inwards := -1 if nr.x > 0.0 else 1
					var deep := ceili(4.4 / w) + 1
					for cz in range(c0, c1 + 1):
						var xe := p0.x + (cz + 0.5 - p0.y) * sl - 0.5
						var cx := floori(xe + 1.0 / w) if inwards < 0 else ceili(xe - 1.0 / w)
						var val := 0.5 + (cx - xe) * inwards * w * 0.5
						for m in deep:
							if cx >= 0 and cx < N:
								var k := (cz * N + cx) * st
								var by := 255 if val >= 1.0 else int(val * 255.0)
								if by > px[k]:
									px[k] = by
									if st == 2 and by > 127:
										px[k + 1] = 255
							cx += inwards
							val += w * 0.5
	return Image.create_from_data(N, N, false, Image.FORMAT_LA8 if st == 2 else Image.FORMAT_R8, px)


## Where a road stands clear above the ground (on an embankment, or beside a drop) the ground under it is drawn after all:
## it cannot come up through the tarmac there, and wherever something lets one look in under the road (a slope left out
## for a lower road, a gap between two walls) there was nothing to see but the sky. In squares of half a metre, each only if
## all of its ground lies VG_UNDER below the lowest road over it.
static func _show_under(img: Image, lines: Array, dg: Drawn, lanes := PackedFloat32Array()) -> void:
	if dg == null:
		return
	const N := 2000            # squares along a side of the tile
	const PIECE := 5.0         # stretches are taken in pieces this long
	const W := 11
	var ox := dg.i * Terrain.TILE
	var oz := dg.j * Terrain.TILE
	var tile := Rect2(ox, oz, Terrain.TILE, Terrain.TILE)
	var parts := PackedFloat32Array()     # ax az dx dz 1/len2 ha hb radius first last raised
	for line in lines:
		var p: PackedVector2Array = line[0]
		var hts: PackedFloat32Array = line[2]
		var R := float(line[1]) * 0.5
		if hts.size() != p.size():
			continue
		for s in p.size() - 1:
			if not Rect2(p[s], Vector2.ZERO).expand(p[s + 1]).grow(R + 1.0).intersects(tile):
				continue
			var ds := p[s + 1] - p[s]
			var n := maxi(1, ceili(ds.length() / PIECE))
			var d := ds / n
			var nr := Vector2(-d.y, d.x) / maxf(d.length(), 1e-3) * R
			for k in n:
				var a := p[s] + d * k
				var ha := lerpf(hts[s], hts[s + 1], float(k) / n)
				var hb := lerpf(hts[s], hts[s + 1], float(k + 1) / n)
				var up := false
				for m in 3:
					var q := a + d * (m * 0.5)
					var y := lerpf(ha, hb, m * 0.5) - VG_UNDER
					var cap := Vector2(nr.y, -nr.x) * (float(m == 2 and k == n - 1) - float(m == 0 and k == 0))      # (and the round end past it)
					if dg.grid_height(q + cap) < y or dg.grid_height(q + nr) < y or dg.grid_height(q - nr) < y:
						up = true
						break
				parts.append_array(PackedFloat32Array([a.x, a.y, d.x, d.y, 1.0 / maxf(d.length_squared(), 1e-6), ha, hb, R,
					float(k == 0), float(k == n - 1), float(up)]))
	# a piece beside a raised one of the same stretch counts as raised: the ground can fall away between the places asked
	var raised := PackedByteArray()
	raised.resize(parts.size() / W)
	var any := false
	for k in raised.size():
		var o := k * W
		if parts[o + 10] > 0.0 or (parts[o + 8] == 0.0 and parts[o - W + 10] > 0.0) or (parts[o + 9] == 0.0 and parts[o + W + 10] > 0.0):
			raised[k] = 1
			any = true
	if not any:
		return
	const NONE := -1e9
	var low := PackedFloat32Array()       # square -> lowest road over it
	low.resize(N * N)
	low.fill(NONE)
	var got := PackedInt32Array()
	var gn := Terrain.n + 2 * Terrain.PAD
	var per := int(Terrain.res * 2.0)     # squares along a side of a cell of the ground grid
	var cn := N / per
	var h := dg.h
	var hot := PackedByteArray()          # cells with one of those squares
	hot.resize(cn * cn)
	for pass_no in 2:
		# first the squares under the raised pieces, then the height of every road over those
		for k in raised.size():
			if pass_no == 0 and raised[k] == 0:
				continue
			var o := k * W
			var ax := parts[o] - ox
			var az := parts[o + 1] - oz
			var dx := parts[o + 2]
			var dz := parts[o + 3]
			var i2 := parts[o + 4]
			var ha := parts[o + 5]
			var hd := parts[o + 6] - ha
			var R := parts[o + 7]
			var first := parts[o + 8] > 0.0
			var last := parts[o + 9] > 0.0
			var x0 := clampi(floori((minf(ax, ax + dx) - R - 1.0) * 2.0), 0, N)
			var x1 := clampi(ceili((maxf(ax, ax + dx) + R + 1.0) * 2.0), 0, N)
			var z0 := clampi(floori((minf(az, az + dz) - R - 1.0) * 2.0), 0, N)
			var z1 := clampi(ceili((maxf(az, az + dz) + R + 1.0) * 2.0), 0, N)
			if x0 >= x1 or z0 >= z1:
				continue
			var reach := (R + 0.36) * (R + 0.36)
			var top := maxf(ha, ha + hd) - VG_UNDER
			for cz in range(z0 / per, (z1 - 1) / per + 1):
				for cx in range(x0 / per, (x1 - 1) / per + 1):
					if pass_no == 1:
						if hot[cz * cn + cx] == 0:
							continue
					else:
						# (ground that is nowhere that far below this road cannot be below the lowest one)
						var g := (cz + Terrain.PAD) * gn + cx + Terrain.PAD
						if minf(minf(h[g], h[g + 1]), minf(h[g + gn], h[g + gn + 1])) >= top:
							continue
					for z in range(maxi(z0, cz * per), mini(z1, cz * per + per)):
						var pz := (z + 0.5) * 0.5 - az
						for x in range(maxi(x0, cx * per), mini(x1, cx * per + per)):
							var c := z * N + x
							if (low[c] == NONE) == (pass_no == 1):
								continue
							var px := (x + 0.5) * 0.5 - ax
							var t := (px * dx + pz * dz) * i2
							if t < 0.0:
								if not first: continue
								t = 0.0
							elif t > 1.0:
								if not last: continue
								t = 1.0
							var ex := px - dx * t
							var ez := pz - dz * t
							if ex * ex + ez * ez > reach:
								continue
							if pass_no == 0:
								low[c] = INF
								got.append(c)
								hot[cz * cn + cx] = 1
							else:
								low[c] = minf(low[c], ha + hd * t)
	_under_others(low, hot, lanes, dg)
	# (first by the corners of the 5 m cell a square lies in: most are clear of the road, or clear of nothing, as a whole)
	var off := Color(0, 0, 0, 1)
	for c in got:
		var y := low[c] - VG_UNDER
		var g := (c / N / per + Terrain.PAD) * gn + c % N / per + Terrain.PAD
		if minf(minf(h[g], h[g + 1]), minf(h[g + gn], h[g + gn + 1])) >= y:
			continue
		if maxf(maxf(h[g], h[g + 1]), maxf(h[g + gn], h[g + gn + 1])) < y:
			img.set_pixel(c % N, c / N, off)
			continue
		var q := Vector2(ox + (c % N) * 0.5, oz + (c / N) * 0.5)
		if dg.grid_height(q) < y and dg.grid_height(q + Vector2(0.5, 0.0)) < y and dg.grid_height(q + Vector2(0.0, 0.5)) < y and dg.grid_height(q + Vector2(0.5, 0.5)) < y:
			img.set_pixel(c % N, c / N, off)


## For _show_under: takes the heights low (of the road over each square, in the cells marked hot) down to every other lane and
## pavement there, and beside a lower lane as the tarmac is eased down to it (Works.merged_height). Without this the ground
## came out as grass on the road where a higher one meets it, and on roads that are not in the mask. A lane or pavement
## well under the ground (a tunnel) counts for nothing. lanes: Works.sp.
static func _under_others(low: PackedFloat32Array, hot: PackedByteArray, lanes: PackedFloat32Array, dg: Drawn) -> void:
	const N := 2000
	const NONE := -1e9
	const LESS := 0.15      # under these VG_UNDER less this is enough
	var was := low.duplicate()
	var o0 := Vector2(dg.i, dg.j) * Terrain.TILE
	var rect := Rect2(o0, Vector2.ONE * Terrain.TILE)
	var ways := PackedFloat32Array()      # ax az dx dz 1/len2 ha hb radius ease
	for o in range(0, lanes.size(), Works.SP):
		var a := Vector2(lanes[o], lanes[o + 1])
		var d := Vector2(lanes[o + 2], lanes[o + 3])
		if Rect2(a, Vector2.ZERO).expand(a + d).grow(lanes[o + 7] + Works.BLEND).intersects(rect):
			ways.append_array(PackedFloat32Array([a.x - o0.x, a.y - o0.y, d.x, d.y, lanes[o + 4], lanes[o + 5], lanes[o + 6], lanes[o + 7], Works.BLEND]))
	for l: VergeLine in dg.index.lines:
		var wide := maxf(l.half, maxf(l.outer.x, l.outer.y))
		var y := minf(l.y_in, l.y_out) if wide > l.half + 0.01 else l.y_in
		for s in l.p.size() - 1:
			if Rect2(l.p[s], Vector2.ZERO).expand(l.p[s + 1]).grow(wide).intersects(rect):
				var d := l.p[s + 1] - l.p[s]
				ways.append_array(PackedFloat32Array([l.p[s].x - o0.x, l.p[s].y - o0.y, d.x, d.y, 1.0 / maxf(d.length_squared(), 1e-4), l.h[s] + y, l.h[s + 1] + y, wide, 0.0]))
	var gn := Terrain.n + 2 * Terrain.PAD
	var per := int(Terrain.res * 2.0)
	var cn := N / per
	var h := dg.h
	for o in range(0, ways.size(), 9):
		var ax := ways[o]
		var az := ways[o + 1]
		var dx := ways[o + 2]
		var dz := ways[o + 3]
		var i2 := ways[o + 4]
		var ha := ways[o + 5]
		var hd := ways[o + 6] - ha
		var R := ways[o + 7] + 0.36
		var ease := ways[o + 8]
		var far := (R + ease) * (R + ease)
		var x0 := clampi(floori((minf(ax, ax + dx) - R - ease) * 2.0), 0, N)
		var x1 := clampi(ceili((maxf(ax, ax + dx) + R + ease) * 2.0), 0, N)
		var z0 := clampi(floori((minf(az, az + dz) - R - ease) * 2.0), 0, N)
		var z1 := clampi(ceili((maxf(az, az + dz) + R + ease) * 2.0), 0, N)
		if x0 >= x1 or z0 >= z1:
			continue
		for cz in range(z0 / per, (z1 - 1) / per + 1):
			for cx in range(x0 / per, (x1 - 1) / per + 1):
				if hot[cz * cn + cx] == 0:
					continue
				var g := (cz + Terrain.PAD) * gn + cx + Terrain.PAD
				if maxf(maxf(h[g], h[g + 1]), maxf(h[g + gn], h[g + gn + 1])) < minf(ha, ha + hd) - VG_UNDER \
						or minf(minf(h[g], h[g + 1]), minf(h[g + gn], h[g + gn + 1])) > maxf(ha, ha + hd) + 1.5:
					continue
				for z in range(maxi(z0, cz * per), mini(z1, cz * per + per)):
					var pz := (z + 0.5) * 0.5 - az
					for x in range(maxi(x0, cx * per), mini(x1, cx * per + per)):
						var c := z * N + x
						var y := was[c]
						if y == NONE:
							continue
						var px := (x + 0.5) * 0.5 - ax
						var t := clampf((px * dx + pz * dz) * i2, 0.0, 1.0)
						var ex := px - dx * t
						var ez := pz - dz * t
						var d2 := ex * ex + ez * ez
						var hy := ha + hd * t + LESS
						if d2 >= far or hy >= y:
							continue
						if d2 <= R * R:
							low[c] = minf(low[c], hy)
						elif hy > y - 2.5:
							low[c] = minf(low[c], lerpf(hy, y, smoothstep(0.0, 1.0, (sqrt(d2) - R + 0.36) / ease)))


## Where the ground comes up to OVER above a lane that is not in the mask (a gravel road, a track), it is not drawn on that lane:
## the fitted ground lay over such a road as patches of grass. In squares of half a metre, clear of the edge of the lane.
static func _hide_over(img: Image, works: Works, dg: Drawn) -> void:
	const N := 2000
	const OVER := 0.3
	var o0 := Vector2(dg.i, dg.j) * Terrain.TILE
	var gn := Terrain.n + 2 * Terrain.PAD
	var per := int(Terrain.res * 2.0)
	var h := dg.h
	var sp := works.sp
	for o in range(0, sp.size(), Works.SP):
		var R := sp[o + 7] - 0.3
		if R < 0.3:
			continue
		var ax := sp[o] - o0.x
		var az := sp[o + 1] - o0.y
		var dx := sp[o + 2]
		var dz := sp[o + 3]
		var x0 := clampi(floori((minf(ax, ax + dx) - R) * 2.0), 0, N)
		var x1 := clampi(ceili((maxf(ax, ax + dx) + R) * 2.0), 0, N)
		var z0 := clampi(floori((minf(az, az + dz) - R) * 2.0), 0, N)
		var z1 := clampi(ceili((maxf(az, az + dz) + R) * 2.0), 0, N)
		if x0 >= x1 or z0 >= z1:
			continue
		for cz in range(z0 / per, (z1 - 1) / per + 1):
			for cx in range(x0 / per, (x1 - 1) / per + 1):
				var g := (cz + Terrain.PAD) * gn + cx + Terrain.PAD
				if maxf(maxf(h[g], h[g + 1]), maxf(h[g + gn], h[g + gn + 1])) < sp[o + 9] - OVER \
						or minf(minf(h[g], h[g + 1]), minf(h[g + gn], h[g + gn + 1])) > sp[o + 10] + OVER:
					continue
				for z in range(maxi(z0, cz * per), mini(z1, cz * per + per)):
					var pz := (z + 0.5) * 0.5 - az
					for x in range(maxi(x0, cx * per), mini(x1, cx * per + per)):
						var px := (x + 0.5) * 0.5 - ax
						var t := clampf((px * dx + pz * dz) * sp[o + 4], -0.01, 1.01)
						if t < 0.0 or t > 1.0:
							continue
						var ex := px - dx * t
						var ez := pz - dz * t
						if ex * ex + ez * ez > R * R or img.get_pixel(x, z).r > 0.5:
							continue
						var q := o0 + Vector2(x + 0.5, z + 0.5) * 0.5
						var y := lerpf(sp[o + 5], sp[o + 6], t) + 0.04
						var gy := dg.grid_height(q)
						if gy > y + OVER or gy < y - OVER:
							continue
						y = works._eased(q, y, 0.0)
						if gy > y - 0.01 and gy < y + OVER:
							img.set_pixel(x, z, Color(1, 1, 1, 1))


## A round end or bend of a road in _asphalt_mask's pixels (centre c, radius R): as the band along its
## edges.
static func _mask_arc(px: PackedByteArray, st: int, N: int, c: Vector2, R: float) -> void:
	for z in range(maxi(0, ceili(c.y - R - 1.5)), mini(N - 1, floori(c.y + R + 0.5)) + 1):
		var dz := z + 0.5 - c.y
		var ro := (R + 1.0) * (R + 1.0) - dz * dz
		if ro <= 0.0:
			continue
		var xo := sqrt(ro)
		var ri := (R - 3.6) * (R - 3.6) - dz * dz
		var xi := sqrt(ri) if ri > 0.0 and R > 3.6 else 0.0
		for side in 2:
			var x0 := ceili(c.x - xo - 0.5) if side == 0 else ceili(c.x + xi - 0.5)
			var x1 := floori(c.x - xi - 0.5) if side == 0 else floori(c.x + xo - 0.5)
			for x in range(maxi(0, x0), mini(N - 1, x1) + 1):
				var dx := x + 0.5 - c.x
				var val := 0.5 + (R - sqrt(dx * dx + dz * dz)) * 0.5
				var by := 255 if val >= 1.0 else int(val * 255.0)
				var k := (z * N + x) * st
				if by > px[k]:
					px[k] = by
					if st == 2 and by > 127:
						px[k + 1] = 255

## Town centres where the map leaves the ground blank (no land use) are paved, not grass: Rochester High Street
## (Street View, Oct 2026) and Strood's High Street, North Street and Commercial Road (Street View and the
## aerial view, Sept 2026: paving, car parks and street trees, almost no grass). Each is [a, b, half width].
const PAVED_CENTRES := [[Vector2(-1908, -148), Vector2(-1570, 448), 22.0],
	[Vector2(-2140, -385), Vector2(-2420, -630), 30.0], [Vector2(-2420, -630), Vector2(-2590, -655), 30.0],
	[Vector2(-2395, -880), Vector2(-2411, -645), 25.0], [Vector2(-2299, -513), Vector2(-2600, -547), 25.0],
	# Chatham High Street (pedestrian part, Military Road to the Brook)
	# (24 m either side since 2.0.1: 16 m left a strip of unpaved ground along the shopfronts)
	[Vector2(-573, 698), Vector2(-500, 711), 24.0], [Vector2(-500, 711), Vector2(-455, 733), 24.0], [Vector2(-455, 733), Vector2(-336, 807), 24.0],
	[Vector2(-336, 807), Vector2(-246, 888), 24.0], [Vector2(-246, 888), Vector2(-119, 997), 24.0],
	# Gillingham High Street (pedestrian part, Canterbury Street to Skinner Street)
	[Vector2(926, 153), Vector2(959, 198), 14.0], [Vector2(959, 198), Vector2(998, 248), 14.0], [Vector2(998, 248), Vector2(1039, 284), 14.0],
	[Vector2(1039, 284), Vector2(1100, 302), 14.0], [Vector2(1100, 302), Vector2(1199, 331), 14.0], [Vector2(1199, 331), Vector2(1276, 351), 14.0],
	# Chatham, Railway Street (pedestrian part, High Street to the end of the block paving; 2.0.1)
	[Vector2(-430, 747), Vector2(-481, 827), 14.0]]

## Returns the cells it paints as runs [row, first column, column past the last], for the terrain shader to draw
## as block paving (through _asphalt_mask) instead of with the grass and soil detail of open ground.
static func _paved_centres(px: PackedByteArray, i: int, j: int, ln: int) -> PackedInt32Array:
	var runs := PackedInt32Array()
	var cell := 1000.0 / ln
	var o := Vector2(i * 1000.0, j * 1000.0)
	for zn in PAVED_CENTRES.size():
		var zone: Array = PAVED_CENTRES[zn]
		# Rochester and Strood: pale grey; Chatham: darker grey; Gillingham: red-brown (Street View, Gemini)
		var pc := [151, 146, 137]
		if zn >= 10 and zn < 16:
			pc = [146, 108, 94]   # Gillingham: red-brown herringbone
		elif zn >= 5:
			pc = [118, 116, 113]  # Chatham: mid-grey blocks with darker bands
		var a: Vector2 = zone[0]
		var b: Vector2 = zone[1]
		var w: float = zone[2]
		var lo := Vector2(minf(a.x, b.x) - w, minf(a.y, b.y) - w) - o
		var hi := Vector2(maxf(a.x, b.x) + w, maxf(a.y, b.y) + w) - o
		var x0 := clampi(floori(lo.x / cell), 0, ln)
		var x1 := clampi(ceili(hi.x / cell), 0, ln)
		var z0 := clampi(floori(lo.y / cell), 0, ln)
		var z1 := clampi(ceili(hi.y / cell), 0, ln)
		for zi in range(z0, z1):
			var run := -1
			for xi in range(x0, x1):
				var k := zi * ln + xi
				var q := o + Vector2((xi + 0.5) * cell, (zi + 0.5) * cell)
				# the town centres are mapped as retail land, which is painted over here; elsewhere only blanks
				# (and what an earlier zone has already paved)
				var on: bool = q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) <= w
				if on and px[k * 4 + 3] != 0 and zn < 5:
					on = px[k * 4] == pc[0] and px[k * 4 + 1] == pc[1] and px[k * 4 + 2] == pc[2]
				if not on:
					if run >= 0:
						runs.append_array(PackedInt32Array([zi, run, xi]))
						run = -1
					continue
				if run < 0:
					run = xi
				px[k * 4] = pc[0]
				px[k * 4 + 1] = pc[1]
				px[k * 4 + 2] = pc[2]
				px[k * 4 + 3] = 255
			if run >= 0:
				runs.append_array(PackedInt32Array([zi, run, x1]))
	return runs


## The roads and footways the ground of tile (i, j) is fitted to: own, and those of the eight tiles around that come
## within VG_NEAR of it (lifted: _bx_solve()'s "near"). Always in the same order, tile by tile, whichever tile asks,
## so that the heights along a shared edge come out the same to the last bit on both sides.
static func _verge_lines_near(i: int, j: int, own: Array, lifted: Dictionary) -> Array:
	var out: Array = []
	var box := Rect2(i * Terrain.TILE, j * Terrain.TILE, Terrain.TILE, Terrain.TILE).grow(VG_NEAR)
	for di in range(-1, 2):
		for dj in range(-1, 2):
			if di == 0 and dj == 0:
				for l: VergeLine in own:
					l.of = Vector2i(i, j)
				out.append_array(own)
				continue
			var ti := (di + 1) * 3 + dj + 1
			for r: Array in _bx_tile("%d_%d" % [i + di, j + dj])[6]:
				var lo: Vector2 = r[2]
				var hi: Vector2 = r[3]
				if lo.x > box.end.x or lo.y > box.end.y or hi.x < box.position.x or hi.y < box.position.y:
					continue
				var l: VergeLine = r[1]
				var up = lifted.get(Vector2i(ti, r[0]))
				if up != null and (up as PackedFloat32Array).size() == l.p.size():
					l = VergeLine.make(l.p, up, l.half, l.outer.x, l.outer.y, l.y_in, l.y_out, l.masked, l.foot, l.name)
					l.of = Vector2i(i + di, j + dj)
				out.append(l)
	return out


## foot: the drawn footways' triangles.
static func _ground(i: int, j: int, lines: Array = [], dg: Drawn = null, lifted := {}, foot := PackedVector3Array(), built := PackedVector3Array()) -> Dictionary:
	# the ground fitted to the road and footway edges (owner's request 4): vertices near each edge take its height,
	# and a stitching strip along each edge closes what a 5 m grid cannot follow
	# (dg: the same ground, where build() has worked it out already)
	if dg == null:
		dg = Drawn.make(i, j, lines, lifted)
		if dg == null:
			return {}
	lines = dg.index.lines
	# the grid with Terrain.PAD more rows on every side (what the next tile's ground is there), and the tile's own
	var ext := dg.h
	var h := Terrain.unpadded(ext)
	var near := Terrain.mesh_from(h, i, j, 1, ext)
	if near.is_empty():
		return {}
	var faces := Terrain.collision_from(h, i, j)
	dg.relaid = _solid_off_lanes(faces, ext, i, j, dg.index, near)
	if not lines.is_empty():
		var extra := PackedVector3Array()
		_verge_strips(ext, i, j, lines, near, extra, dg.index)
		var bake := dg.index.bake
		if bake != null:
			bake.raised_foot(ext, i, j, foot, extra, dg.index)
		else:
			_raised_foot(ext, i, j, foot, extra, dg.index)
		extra = _off_old_ground(extra, i, j)      # (first: the check then clears the ledges this leaves)
		if bake != null:
			extra = bake.check(extra, built, ext, i, j, dg.index)
		else:
			extra = PassCheck.new().run(extra, built, ext, i, j, dg.index)
			_close_cracks(extra, built, ext, i, j)
		faces.append_array(extra)
	var mid := Terrain.mesh_from(h, i, j, 2, ext)
	var far := Terrain.mesh_from(h, i, j, 8)
	var classes: Array = Terrain.info.get("classes", [])
	var pal := PackedColorArray()
	pal.append(Color(0, 0, 0))
	for c in classes:
		var s: String = c
		var col := Color(0, 0, 0)
		if s == "water":
			col = Color("#6d6452")
		elif s.begins_with("hw:"):
			var hw := s.substr(3)
			col = Color(ROAD[hw][1]) if ROAD.has(hw) else Color("#a8a399")
		elif LAND.has(s):
			col = Color(LAND[s])
		pal.append(col)
	var raw := Terrain.land(i, j)
	var ln := int(Terrain.info.get("land_n", 500))
	var img: Image = null
	var paved := PackedInt32Array()
	if raw.size() == ln * ln:
		# each class's four bytes (r, g, b, a) as one number, so a cell is written once
		var pal4 := PackedInt32Array()
		for k in 256:
			var c := pal[k] if k < pal.size() else Color(0, 0, 0)
			pal4.append(int(c.r * 255.0) | int(c.g * 255.0) << 8 | int(c.b * 255.0) << 16 | (0 if k == 0 else 255) << 24)
		var cells := PackedInt32Array()
		cells.resize(ln * ln)
		for k in ln * ln:
			cells[k] = pal4[raw[k]]
		var px := cells.to_byte_array()
		paved = _paved_centres(px, i, j, ln)
		img = Image.create_from_data(ln, ln, false, Image.FORMAT_RGBA8, px)
		img.generate_mipmaps()
	return {"near": near, "mid": mid, "far": far, "faces": faces, "land": img, "paved": paved, "verge": lines}


## Beside a bank a cell of the 5 m grid slopes up from under a carriageway, and as solid ground it stood over the tarmac there
## (which hides it) by up to 1.5 m: cars ran into nothing. Such cells are laid again in half metres, under the tarmac in the lane
## and up to the bank from 0.6 m beside it. near: the drawn ground, laid again with them, a little under the tarmac in the lane.
static func _solid_off_lanes(faces: PackedVector3Array, h: PackedFloat32Array, i: int, j: int, index: VergeIndex, near_mesh: Array) -> Dictionary:
	const OVER := 0.1
	const REACH := 1.9         # (from the lane's edge to where the slope up from it passes TOO_HIGH)
	const TOO_HIGH := 2.6      # (ground this far over a road is over a tunnel)
	const PARTS := 10
	const SL := 9              # ax az dx dz 1/len2 ha hb half, and the greatest distance of a cell's middle
	var n := Terrain.n
	var m := n + 2 * Terrain.PAD
	var res := Terrain.res
	var x0 := i * Terrain.TILE
	var z0 := j * Terrain.TILE
	# the carriageways as the lines have them, which are the same for two tiles side by side
	var ls := PackedFloat32Array()
	var boxes := PackedInt32Array()
	var whose := PackedInt32Array()
	for li in index.lines.size():
		var l: VergeLine = index.lines[li]
		if l.foot:
			continue
		var r := l.half + Works.BLEND
		for s in l.p.size() - 1:
			var p := l.p[s] - Vector2(x0, z0)
			var q := l.p[s + 1] - Vector2(x0, z0)
			# (in a cutting cars are not held by the ground)
			if index.kinds[li][s] == 2 or p.distance_squared_to(q) < 1e-4:
				continue
			var a0 := maxi(-1, floori((minf(p.x, q.x) - r) / res))
			var a1 := mini(n - 1, floori((maxf(p.x, q.x) + r) / res))
			var b0 := maxi(-1, floori((minf(p.y, q.y) - r) / res))
			var b1 := mini(n - 1, floori((maxf(p.y, q.y) + r) / res))
			if a0 > a1 or b0 > b1:
				continue
			ls.append_array(PackedFloat32Array([p.x, p.y, q.x - p.x, q.y - p.y, 1.0 / p.distance_squared_to(q), l.h[s] + 0.04, l.h[s + 1] + 0.04, l.half, r + res * 0.7072]))
			boxes.append_array(PackedInt32Array([a0, a1, b0, b1]))
			whose.append(li)
	# (a bridge too, where it comes down to the ground clear of the tile's edge: the next tile does not know of it)
	for o in index.bridges:
		var sp := index.lanes
		var p := Vector2(sp[o] - x0, sp[o + 1] - z0)
		var q := p + Vector2(sp[o + 2], sp[o + 3])
		var r := sp[o + 7] + Works.BLEND
		var a0 := floori((minf(p.x, q.x) - r) / res)
		var a1 := floori((maxf(p.x, q.x) + r) / res)
		var b0 := floori((minf(p.y, q.y) - r) / res)
		var b1 := floori((maxf(p.y, q.y) + r) / res)
		if a0 < 1 or b0 < 1 or a1 > n - 3 or b1 > n - 3 or p.distance_squared_to(q) < 1e-4:
			continue
		var ra := sp[o + 5] - Terrain.height(sp[o], sp[o + 1])
		var rb := sp[o + 6] - Terrain.height(sp[o] + sp[o + 2], sp[o + 1] + sp[o + 3])
		# (as Works.structure() has it: a tunnel or a cutting)
		if minf(ra, rb) < -0.6 and maxf(ra, rb) <= 1.0:
			continue
		ls.append_array(PackedFloat32Array([p.x, p.y, sp[o + 2], sp[o + 3], 1.0 / p.distance_squared_to(q), sp[o + 5] + 0.04, sp[o + 6] + 0.04, sp[o + 7], r + res * 0.7072]))
		boxes.append_array(PackedInt32Array([a0, a1, b0, b1]))
		whose.append(-2)
	# which cells of the grid stand over the tarmac: the ground is flat on each of a cell's two triangles, so it stands furthest
	# over it at their corners or where their sides cross the line 0.6 m beside the lane
	const NONE := Vector2(INF, -1.0)
	const SIDES := [0, 1, 0, 2, 1, 3, 2, 3, 1, 2]
	# (and one row of cells beyond the edge of the tile: what is found there counts for the cell this side of it, so that two tiles
	# side by side always lay the same cells along their edge again)
	var cells := {}      # cell -> the lanes there
	var weak := {}       # cell that stands over a lane up to 3 m away -> its height, line: over another, if that is eased down to it
	var soft := {}       # those found by weak alone
	var wn := n + 1
	var gs := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var ps := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var ts := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for k in ls.size() / SL:
		var o := k * SL
		var ax := ls[o]
		var az := ls[o + 1]
		var dx := ls[o + 2]
		var dz := ls[o + 3]
		var ll := ls[o + 4]
		var ha := ls[o + 5] + OVER
		var hb := ls[o + 6] + OVER
		var lo := minf(ha, hb)
		var far := (ls[o + 8] - Works.BLEND + REACH) * (ls[o + 8] - Works.BLEND + REACH)
		var wide := ls[o + 7] + 0.6
		var one := sqrt(ll)
		var a0 := boxes[k * 4]
		var a1 := boxes[k * 4 + 1]
		for b in range(boxes[k * 4 + 2], boxes[k * 4 + 3] + 1):
			var g := (b + Terrain.PAD) * m + a0 + Terrain.PAD - 1
			for a in range(a0, a1 + 1):
				g += 1
				if h[g] <= lo and h[g + 1] <= lo and h[g + m] <= lo and h[g + m + 1] <= lo:
					continue
				var c := (b + 1) * wn + a + 1
				if cells.has(c):
					continue
				var px := (a + 0.5) * res - ax
				var pz := (b + 0.5) * res - az
				var t := clampf((px * dx + pz * dz) * ll, 0.0, 1.0)
				px -= dx * t
				pz -= dz * t
				var away2 := px * px + pz * pz
				if away2 < ls[o + 8] * ls[o + 8] and lerpf(ha, hb, t) < (weak.get(c, NONE) as Vector2).x:
					weak[c] = Vector2(lerpf(ha, hb, t), whose[k])
				if away2 > far:
					continue
				var over := false
				for e in 4:
					px = (a + (e & 1)) * res - ax
					pz = (b + (e >> 1)) * res - az
					gs[e] = h[g + (e & 1) + (e >> 1) * m]
					ps[e] = (px * dz - pz * dx) * one
					ts[e] = (px * dx + pz * dz) * ll
					t = clampf(ts[e], 0.0, 1.0)
					px = (ts[e] - t) / one
					if gs[e] > lerpf(ha, hb, t) + 2.0 * maxf(0.0, sqrt(ps[e] * ps[e] + px * px) - wide):
						over = true
						break
				if not over:
					for e in range(0, 10, 2):
						var q: int = SIDES[e]
						var w: int = SIDES[e + 1]
						for line: float in [-wide, wide]:
							if (ps[q] < line) != (ps[w] < line):
								var f := (line - ps[q]) / (ps[w] - ps[q])
								px = lerpf(ts[q], ts[w], f)
								t = clampf(px, 0.0, 1.0)
								px = (px - t) / one
								if lerpf(gs[q], gs[w], f) > lerpf(ha, hb, t) + 2.0 * (sqrt(wide * wide + px * px) - wide):
									over = true
				if over:
					cells[c] = PackedInt32Array()
	for k in ls.size() / SL:
		var o := k * SL
		var most := maxf(ls[o + 5], ls[o + 6])
		for b in range(boxes[k * 4 + 2], boxes[k * 4 + 3] + 1):
			for a in range(boxes[k * 4], boxes[k * 4 + 1] + 1):
				var under: Vector2 = weak.get((b + 1) * wn + a + 1, NONE)
				if under.x < most and int(under.y) != whose[k] and not cells.has((b + 1) * wn + a + 1):
					var px := (a + 0.5) * res - ls[o]
					var pz := (b + 0.5) * res - ls[o + 1]
					var t := clampf((px * ls[o + 2] + pz * ls[o + 3]) * ls[o + 4], 0.0, 1.0)
					px -= ls[o + 2] * t
					pz -= ls[o + 3] * t
					var r := ls[o + 8] - Works.BLEND + REACH
					if lerpf(ls[o + 5], ls[o + 6], t) > under.x and px * px + pz * pz < r * r:
						cells[(b + 1) * wn + a + 1] = PackedInt32Array()
						soft[(b + 1) * wn + a + 1] = true
	if cells.is_empty():
		return {}
	for c: int in cells.keys():
		var a := c % wn - 1
		var b := c / wn - 1
		if a < 0 or b < 0 or a > n - 2 or b > n - 2:
			cells.erase(c)
			var c2 := (clampi(b, 0, n - 2) + 1) * wn + clampi(a, 0, n - 2) + 1
			cells[c2] = PackedInt32Array()
			soft.erase(c2)
	for k in ls.size() / SL:
		var o := k * SL
		for b in range(boxes[k * 4 + 2], boxes[k * 4 + 3] + 1):
			for a in range(boxes[k * 4], boxes[k * 4 + 1] + 1):
				if cells.has((b + 1) * wn + a + 1):
					var px := (a + 0.5) * res - ls[o]
					var pz := (b + 0.5) * res - ls[o + 1]
					var t := clampf((px * ls[o + 2] + pz * ls[o + 3]) * ls[o + 4], 0.0, 1.0)
					px -= ls[o + 2] * t
					pz -= ls[o + 3] * t
					if px * px + pz * pz < ls[o + 8] * ls[o + 8]:
						cells[(b + 1) * wn + a + 1].append(o)
	var away := PackedFloat32Array()
	var tops := PackedFloat32Array()
	var relaid := {}
	var gv: PackedVector3Array = near_mesh[0]
	var gn: PackedVector3Array = near_mesh[1]
	var gu: PackedVector2Array = near_mesh[2]
	var gi: PackedInt32Array = near_mesh[3]
	for c: int in cells:
		var a := c % wn - 1
		var b := c / wn - 1
		var near: PackedInt32Array = cells[c]
		away.resize(near.size())
		tops.resize(near.size())
		var y := PackedFloat32Array()
		var offs := PackedFloat32Array()
		var off := 0.0
		if soft.has(c):
			# (most of these stand well under the tarmac after all: a look at nine points)
			var well := true
			for e in 9:
				if well and _lane_over(ls, near, away, tops, h, (a + (e % 3) * 0.5) * res, (b + (e / 3) * 0.5) * res) > -0.12:
					well = false
			if well:
				continue
		# every second point each way first; those between are asked only next to one that is not well under what is allowed
		offs.resize((PARTS + 1) * (PARTS + 1))
		offs.fill(-INF)
		var sunk := PackedFloat32Array()      # (how much further the drawn ground goes down, by how near a lane is)
		sunk.resize(offs.size())
		for v in range(0, PARTS + 1, 2):
			for u in range(0, PARTS + 1, 2):
				var over := _lane_over(ls, near, away, tops, h, (a + float(u) / PARTS) * res, (b + float(v) / PARTS) * res)
				offs[v * (PARTS + 1) + u] = over
				if over > 0.0:
					sunk[v * (PARTS + 1) + u] = _sunk(away, over)
				off = maxf(off, over + 0.1)
		if off <= 0.0 and soft.has(c):
			continue
		off = 0.0
		for v in PARTS + 1:
			for u in PARTS + 1:
				var p := v * (PARTS + 1) + u
				if (u | v) & 1:
					var du := u & 1
					var dv := (v & 1) * (PARTS + 1)
					if maxf(maxf(offs[p - du - dv], offs[p + du - dv]), maxf(offs[p - du + dv], offs[p + du + dv])) > -0.1:
						offs[p] = _lane_over(ls, near, away, tops, h, (a + float(u) / PARTS) * res, (b + float(v) / PARTS) * res)
						if offs[p] > 0.0:
							sunk[p] = _sunk(away, offs[p])
		for p in offs.size():
			offs[p] = maxf(0.0, offs[p])
			off = maxf(off, offs[p])
			y.append(Terrain.ext_height(h, (a + float(p % (PARTS + 1)) / PARTS) + Terrain.PAD, (b + float(p / (PARTS + 1)) / PARTS) + Terrain.PAD) - offs[p])
		# (what a point is lowered by depends on the point alone: cells side by side, also of two tiles, meet)
		if off < 0.001:
			continue
		# (the cell's own two triangles go down under them, the new ones go on the end)
		var f := (b * (n - 1) + a) * 6
		var ex := a == 0 or a == n - 2
		if ex == (b == 0 or b == n - 2):
			for q in 6:
				faces[f + q].y -= off + 0.05
		else:
			# (on the tile's edge by what is lowered on the edge itself, which the next tile knows too; inside by as much more as
			# keeps the two triangles under the new ones)
			var last := (a if ex else b) != 0
			var on_edge := 0.0
			for s in PARTS + 1:
				on_edge = maxf(on_edge, offs[(s * (PARTS + 1) + (PARTS if last else 0)) if ex else ((PARTS if last else 0) * (PARTS + 1) + s)])
			if on_edge > 0.0:
				on_edge += 0.05
			var inside := on_edge
			for p in offs.size():
				var w := p % (PARTS + 1) if ex else p / (PARTS + 1)
				if last:
					w = PARTS - w
				if w > 0:
					inside = maxf(inside, on_edge + (offs[p] + 0.02 - on_edge) * PARTS / w)
			var edge := (x0 if ex else z0) + (Terrain.TILE if last else 0.0)
			for q in 6:
				faces[f + q].y -= on_edge if absf((faces[f + q].x if ex else faces[f + q].z) - edge) < 0.01 else inside
		for v in PARTS:
			for u in PARTS:
				var p := v * (PARTS + 1) + u
				var ux := x0 + (a + float(u) / PARTS) * res
				var uz := z0 + (b + float(v) / PARTS) * res
				var s := res / PARTS
				var p00 := Vector3(ux, y[p], uz)
				var p10 := Vector3(ux + s, y[p + 1], uz)
				var p01 := Vector3(ux, y[p + PARTS + 1], uz + s)
				var p11 := Vector3(ux + s, y[p + PARTS + 2], uz + s)
				faces.append_array(PackedVector3Array([p00, p10, p01, p10, p11, p01]))
		# the same as it is drawn: its two triangles and the curtain down from the tile's edge there go
		for q in range(1, 6):
			gi[f + q] = gi[f]
		var rim := (n - 1) * (n - 1) * 6
		for s: int in [a if b == 0 else -1, n + b if a == n - 2 else -1, 3 * n - 2 - a if b == n - 2 else -1, 4 * n - 2 - b if a == 0 else -1]:
			if s >= 0:
				for q in range(1, 6):
					gi[rim + s * 6 + q] = gi[rim + s * 6]
		var d0 := gv.size()
		var drawn := y.duplicate()
		for p in y.size():
			var x := (a + float(p % (PARTS + 1)) / PARTS) * res
			var z := (b + float(p / (PARTS + 1)) / PARTS) * res
			drawn[p] -= sunk[p]
			gv.append(Vector3(x0 + x, drawn[p], z0 + z))
			gn.append(_ground_normal(gn, h, i, j, x0 + x, z0 + z))
			gu.append(Vector2(x, z) / Terrain.TILE)
		relaid[b * n + a] = drawn
		for v in PARTS:
			for u in PARTS:
				var p := d0 + v * (PARTS + 1) + u
				gi.append_array(PackedInt32Array([p, p + 1, p + PARTS + 1, p + 1, p + PARTS + 2, p + PARTS + 1]))
	near_mesh[0] = gv
	near_mesh[1] = gn
	near_mesh[2] = gu
	near_mesh[3] = gi
	return relaid


## The bank faces from a road's edge up to the ground (Works.close_edges) come down with the cells laid again: they stood there alone.
static func _faces_down(dg: Drawn, v: PackedVector3Array) -> void:
	const PARTS := 10
	if dg.relaid.is_empty():
		return
	for k in v.size():
		var p := v[k]
		var fx := (p.x - dg.i * Terrain.TILE) / Terrain.res
		var fz := (p.z - dg.j * Terrain.TILE) / Terrain.res
		var a := floori(fx)
		var b := floori(fz)
		if a < 0 or a > Terrain.n - 2:
			continue
		var cell = dg.relaid.get(b * Terrain.n + a)
		if cell == null:
			continue
		var g := dg.grid_height(Vector2(p.x, p.z))
		if absf(p.y - g) < 0.06:
			var y: PackedFloat32Array = cell
			fx = (fx - a) * PARTS
			fz = (fz - b) * PARTS
			var u := mini(int(fx), PARTS - 1)
			var w := mini(int(fz), PARTS - 1)
			var o := w * (PARTS + 1) + u
			v[k].y += lerpf(lerpf(y[o], y[o + 1], fx - u), lerpf(y[o + PARTS + 1], y[o + PARTS + 2], fx - u), fz - w) - g


## The solid ground may stand 0.1 m over the tarmac: drawn, it goes under it, in the lane and half a metre beside it.
static func _sunk(away: PackedFloat32Array, over: float) -> float:
	var best := INF
	for d in away:
		best = minf(best, d)
	return minf(0.15, over * 0.6) * clampf(2.0 - best * 2.0, 0.0, 1.0) if best < 1.0 else 0.0


## How far the ground stands at (x, z) over what is allowed there, 0.1 m over the tarmac and more beside it (less than 0: under it).
static func _lane_over(ls: PackedFloat32Array, near: PackedInt32Array, away: PackedFloat32Array, tops: PackedFloat32Array, h: PackedFloat32Array, x: float, z: float) -> float:
	const OVER := 0.1
	const REACH := 1.9
	const TOO_HIGH := 2.6
	var res := Terrain.res
	var g := Terrain.ext_height(h, x / res + Terrain.PAD, z / res + Terrain.PAD)
	var to := INF
	var beside := INF
	for k in near.size():
		var o := near[k]
		var px := x - ls[o]
		var pz := z - ls[o + 1]
		var t := clampf((px * ls[o + 2] + pz * ls[o + 3]) * ls[o + 4], 0.0, 1.0)
		px -= ls[o + 2] * t
		pz -= ls[o + 3] * t
		tops[k] = lerpf(ls[o + 5], ls[o + 6], t)
		away[k] = maxf(0.0, sqrt(px * px + pz * pz) - ls[o + 7])
		beside = minf(beside, away[k])
	if beside < REACH:
		for k in near.size():
			if away[k] >= REACH or tops[k] < g - TOO_HIGH:
				continue
			# (its tarmac is eased down to a lower road's: Works.merged_height)
			var top := tops[k]
			for w in near.size():
				if away[w] < Works.BLEND and tops[w] < tops[k] - 0.03 and tops[w] > tops[k] - 2.5:
					top = minf(top, lerpf(tops[w], tops[k], smoothstep(0.0, 1.0, away[w] / Works.BLEND)))
			to = minf(to, top + OVER + 2.0 * maxf(0.0, away[k] - 0.6))
	return g - to


## Ground meeting the roads flush (owner's request 4, 20 Dec 2026; checked by tools/road_terrain_check.gd).
## Beyond each outer edge (the back of the pavement, or the carriageway edge) the ground takes the edge's height
## out to VG_FULL metres and eases back to the survey over VG_BLEND more; under a surface it never stands above
## it. Stretches the builder gives an embankment or a cutting (VergeLine.kinds) keep their own works.
const VG_FULL := 5.0
const VG_BLEND := 6.0
const VG_CORE_MAX := 1.5   # the verge is not raised or lowered more than this to meet the edge
const VG_DROP := 0.045     # the fitted grid lies this far below the surface it meets: the strip covers the step
const VG_SINK := 0.003     # the strip's level band lies this far under the edge (1 cm before 2.0.1)
const VG_BAND := 0.6     # the stitching strip lies level with the edge this far out (the check looks 0.5 m out) ...
const VG_SLOPE := 1.4    # ... then runs to the ground over this
const VG_STEP := 2.0     # metres between the strip's stations
const VG_NEAR := 60.0    # the next tiles' roads this near a tile's edge take part in fitting its ground
const VG_DIG := 4.5       # a corner of a bank that would have to come down more than this to clear a verge is left where it is
const VG_MOUND := 5.3     # ... but one that is left as a mound between two that came down may come down as much as this
const VG_PIT := 1.5       # the ground beside a bank is not taken down where that leaves a pit deeper than this, one cell wide
const VG_PIT_ROUNDS := 2 # ... in this many rounds, each of which needs one more of Terrain.PAD's rows
const VG_CUT_RIM := 1.15   # the ground is cut away this far beyond the edge of a road in a cutting (Works._cut)
const VG_PIT_MIN := 0.5   # a pit the fit left is filled (_fill_pits) where the ground stood at least this much higher in 2.0.1
const VG_BACK := 0.4      # ground the fit left this far under the survey comes back up to the 2.0.1 ground, as far as no surface needs it lower
const VG_DIP := 0.3       # the foot of a bank left alone is not taken down to more than this below the ground either side of it
const VG_DECK_SIDE := 6.0 # the ground under a bridge's deck and this far beside it ...
const VG_DECK_RISE := 3.0 # ... that comes within this of its height is the bank it lands on: not taken down
const VG_UNDER := 0.2      # the ground is drawn under a road that stands at least this far above it (_show_under)
const VG_SOLID := 0.25   # a footway this far above the grid is part of the collision ground as well
## false: the raw survey ground, as before 2.0.0 (tools/road_terrain_check.gd --baseline)
static var fit_verges := true


## Where the lines' surfaces, embankments and cuttings reach, for asking whether a point lies on one.
class VergeIndex:
	const CELL := 10.0
	var bake: TileBake = null
	var lines: Array
	var kinds: Array = []
	var reach: Array = []
	var grid := {}
	# every stretch as one row of plain numbers, for the questions the strips ask a hundred thousand times a tile
	# (2.0.1: reading them out of the lines' own arrays took half of the time): first[line] + stretch is the row
	const W := 15
	var first := PackedInt32Array()
	var row := PackedFloat32Array()   # ax az dx dz 1/len2 left right reach kind h0 h1-h0 lift-left lift-right end(1 first, 2 last) widest(left right reach)
	## grid's cells again, for Drawn.height(): the stretches the ground meets, six numbers each: the box its strip can reach
	## to (x from and to, z from and to), the first of its numbers in row and its line
	var close := {}
	var _asked := PackedInt32Array()     # stretch -> the last question that looked at it (candidates(), only while the tile is built)
	var _question := 0

	func _init(ls: Array) -> void:
		lines = ls
		for li in lines.size():
			var l: VergeLine = lines[li]
			var kk := l.kinds()
			var rr := PackedFloat32Array()
			var wide := maxf(l.outer.x, l.outer.y)
			for i in l.p.size() - 1:
				var r := wide
				if kk[i] == 1:
					var hi := maxf(l.h[i] - Terrain.height(l.p[i].x, l.p[i].y), l.h[i + 1] - Terrain.height(l.p[i + 1].x, l.p[i + 1].y))
					r = wide + 0.5 + hi * 1.6
				elif kk[i] == 2:
					r = wide + 1.1
				rr.append(r)
				var a := l.p[i]
				var b := l.p[i + 1]
				for cx in range(floori((minf(a.x, b.x) - r) / CELL), floori((maxf(a.x, b.x) + r) / CELL) + 1):
					for cz in range(floori((minf(a.y, b.y) - r) / CELL), floori((maxf(a.y, b.y) + r) / CELL) + 1):
						var c := Vector2i(cx, cz)
						if not grid.has(c):
							grid[c] = PackedInt32Array()
						grid[c].append(li)
						grid[c].append(i)
			kinds.append(kk)
			reach.append(rr)
			first.append(row.size() / W)
			var ns := l.p.size() - 1
			var ll := l.y_out if l.outer.x > l.half + 0.01 else l.y_in
			var lr := l.y_out if l.outer.y > l.half + 0.01 else l.y_in
			for i in ns:
				var a := l.p[i]
				var d := l.p[i + 1] - a
				var l2 := d.length_squared()
				row.append_array(PackedFloat32Array([a.x, a.y, d.x, d.y, 0.0 if l2 < 1e-6 else 1.0 / l2, maxf(l.outer.x, l.half),
					maxf(l.outer.y, l.half), rr[i], kk[i], l.h[i], l.h[i + 1] - l.h[i], ll, lr, (1 if i == 0 else 0) + (2 if i == ns - 1 else 0),
					maxf(rr[i], maxf(wide, l.half))]))
		_asked.resize(row.size() / W)
		for at: Vector2i in grid:
			var c: PackedInt32Array = grid[at]
			var out := PackedFloat32Array()
			for k in range(0, c.size(), 2):
				var o := (first[c[k]] + c[k + 1]) * W
				if row[o + 8] != 0.0:
					continue
				var r := maxf(row[o + 5], row[o + 6]) + VG_BAND + VG_SLOPE + 0.01
				var ax := row[o]
				var az := row[o + 1]
				var bx := ax + row[o + 2]
				var bz := az + row[o + 3]
				out.append(minf(ax, bx) - r)
				out.append(maxf(ax, bx) + r)
				out.append(minf(az, bz) - r)
				out.append(maxf(az, bz) + r)
				out.append(o)
				out.append(c[k])
			close[at] = out

	# the carriageways' stretches (Works.sp), and cell of grid -> the line (-2: a bridge or a tunnel), first number and open ends
	# (1 the first, 2 the last: no road goes on from there) of those there that lie lower than some line
	var lanes := PackedFloat32Array()
	var low := {}
	var bridges := PackedInt32Array()      # (those of lanes that are no line's)

	## Fills low. Once, before any other thread can see the index.
	func find_low(sp: PackedFloat32Array) -> void:
		lanes = sp
		var top := {}
		var whose := {}
		for li in lines.size():
			var l: VergeLine = lines[li]
			var r := wide_of(l) + VG_BAND + VG_SLOPE
			for s in l.p.size() - 1:
				var a := l.p[s]
				var b := l.p[s + 1]
				var y := maxf(l.h[s], l.h[s + 1])
				if not l.foot:
					whose[Vector4i(roundi(a.x * 10.0), roundi(a.y * 10.0), roundi(b.x * 10.0), roundi(b.y * 10.0))] = li
				for cx in range(floori((minf(a.x, b.x) - r) / CELL), floori((maxf(a.x, b.x) + r) / CELL) + 1):
					for cz in range(floori((minf(a.y, b.y) - r) / CELL), floori((maxf(a.y, b.y) + r) / CELL) + 1):
						var c := Vector2i(cx, cz)
						# (the highest there, whose it is, and the highest of another line)
						var was: Vector3 = top.get(c, Vector3(-INF, -1.0, -INF))
						if li == int(was.y):
							if y > was.x:
								top[c] = Vector3(y, li, was.z)
						elif y > was.x:
							top[c] = Vector3(y, li, was.x)
						elif y > was.z:
							top[c] = Vector3(was.x, was.y, y)
		var met := {}
		for o in range(0, sp.size(), Works.SP):
			for e: Vector2i in [Vector2i(roundi(sp[o] * 10.0), roundi(sp[o + 1] * 10.0)), Vector2i(roundi((sp[o] + sp[o + 2]) * 10.0), roundi((sp[o + 1] + sp[o + 3]) * 10.0))]:
				met[e] = met.get(e, 0) + 1
		for o in range(0, sp.size(), Works.SP):
			var ax := sp[o]
			var az := sp[o + 1]
			var bx := ax + sp[o + 2]
			var bz := az + sp[o + 3]
			var r := sp[o + 7] + Works.BLEND
			var li: int = whose.get(Vector4i(roundi(ax * 10.0), roundi(az * 10.0), roundi(bx * 10.0), roundi(bz * 10.0)), -2)
			if li == -2:
				bridges.append(o)
			var open := (1 if met[Vector2i(roundi(ax * 10.0), roundi(az * 10.0))] == 1 else 0) + (2 if met[Vector2i(roundi(bx * 10.0), roundi(bz * 10.0))] == 1 else 0)
			for cx in range(floori((minf(ax, bx) - r) / CELL), floori((maxf(ax, bx) + r) / CELL) + 1):
				for cz in range(floori((minf(az, bz) - r) / CELL), floori((maxf(az, bz) + r) / CELL) + 1):
					var c := Vector2i(cx, cz)
					var over: Vector3 = top.get(c, Vector3(-INF, -1.0, -INF))
					if sp[o + 9] + 0.06 < (over.z if int(over.y) == li else over.x):
						if not low.has(c):
							low[c] = PackedInt32Array()
						low[c].append(li)
						low[c].append(o)
						low[c].append(open)

	## Height y of the edge of line li at q as it is drawn: eased down to a lower carriageway there (Works.merged_height).
	## A road less than less lower counts as level.
	func eased(q: Vector2, y: float, li := -1, less := 0.06) -> float:
		var cell = low.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)))
		return y if cell == null else eased_to(cell, q, y, li, less)

	func eased_to(c: PackedInt32Array, q: Vector2, y: float, li: int, less: float) -> float:
		var best := y
		var most := y - less
		for k in range(0, c.size(), 3):
			var o := c[k + 1]
			if c[k] == li or lanes[o + 9] >= most:
				continue
			var px := q.x - lanes[o]
			var pz := q.y - lanes[o + 1]
			var t := (px * lanes[o + 2] + pz * lanes[o + 3]) * lanes[o + 4]
			# (past an open end there is no road: a step of up to half a metre to it stays)
			if ((t < 0.0 and c[k + 2] & 1) or (t > 1.0 and c[k + 2] & 2)) and lerpf(lanes[o + 5], lanes[o + 6], clampf(t, 0.0, 1.0)) > y - 0.5:
				continue
			t = clampf(t, 0.0, 1.0)
			var hy := lerpf(lanes[o + 5], lanes[o + 6], t)
			# (2.5 m as merged_height() has it, and the pavement's rise)
			if hy >= most or hy < y - 2.62:
				continue
			px -= lanes[o + 2] * t
			pz -= lanes[o + 3] * t
			var half := lanes[o + 7]
			var d2 := px * px + pz * pz
			if d2 < (half + Works.BLEND) * (half + Works.BLEND):
				best = minf(best, lerpf(Works.slip_height(q.x, q.y, hy + 0.02, y), y, smoothstep(0.0, 1.0, maxf(0.0, sqrt(d2) - half) / Works.BLEND)))
		return best

	## A strip of line li at the height of the tarmac and paving as drawn. The strips stood at each road's own height, but where
	## a road meets a lower one its tarmac is eased down to it: the grass between them was left up to 2 m over both.
	## (h: the ground's grid; an outer end that lies on it stays there.)
	func to_tarmac(seq: Array, lower: PackedInt32Array, li: int, h: PackedFloat32Array, i: int, j: int) -> Array:
		var out := []
		var was := []
		var was_e := []
		var changed := false
		for st: Array in seq:
			if st.is_empty():
				out.append(st)
				was = st
				continue
			var v: Vector3 = st[1]
			var e := _station_eased(st, lower, li, h, i, j)
			if not was.is_empty() and not (is_same(e, st) and is_same(was_e, was) and v.distance_squared_to(was[1]) < 4.0):
				_eased_between(was, was_e, st, e, lower, li, h, i, j, out, 0)
			out.append(e)
			changed = changed or not is_same(e, st)
			was = st
			was_e = e
		return out if changed or out.size() != seq.size() else seq
	## The carriageways lower than stretch s of line li near its strips, as in low. cands: the stretches near.
	func lower_near(li: int, s: int, cands: PackedInt32Array) -> PackedInt32Array:
		var l: VergeLine = lines[li]
		var a := l.p[s]
		var b := l.p[s + 1]
		var up := maxf(l.y_in, l.y_out) - 0.06
		var most := maxf(l.h[s], l.h[s + 1])
		# (up to a higher line beside this one the strip rises, and may stand over this road itself)
		var own := false
		for k in range(0, cands.size(), 2):
			if cands[k] != li:
				var hh: PackedFloat32Array = lines[cands[k]].h
				var y := maxf(hh[cands[k + 1]], hh[cands[k + 1] + 1])
				if y > most:
					own = true
					most = y
		var r := wide_of(l) + VG_BAND + VG_SLOPE
		var out := PackedInt32Array()
		var seen := {}
		for cx in range(floori((minf(a.x, b.x) - r) / CELL), floori((maxf(a.x, b.x) + r) / CELL) + 1):
			for cz in range(floori((minf(a.y, b.y) - r) / CELL), floori((maxf(a.y, b.y) + r) / CELL) + 1):
				var cell = low.get(Vector2i(cx, cz))
				if cell == null:
					continue
				var c: PackedInt32Array = cell
				for k in range(0, c.size(), 3):
					var o := c[k + 1]
					if (c[k] == li and not own) or lanes[o + 9] >= most + up or seen.has(o):
						continue
					seen[o] = true
					var e := Vector2(lanes[o], lanes[o + 1])
					var near := Geometry2D.get_closest_points_between_segments(a, b, e, e + Vector2(lanes[o + 2], lanes[o + 3]))
					if near[0].distance_to(near[1]) >= r + lanes[o + 7] + Works.BLEND:
						continue
					# (most are the next road down the same hill, no lower than this one where they are nearest)
					if own or lerpf(lanes[o + 5], lanes[o + 6], near[1].distance_to(e) * sqrt(lanes[o + 4])) < lerpf(l.h[s], l.h[s + 1], near[0].distance_to(a) / maxf(a.distance_to(b), 0.01)) + up + 0.1:
						out.append_array(PackedInt32Array([c[k], o, c[k + 2]]))
		return out
	func _station_eased(st: Array, lower: PackedInt32Array, li: int, h: PackedFloat32Array, i: int, j: int) -> Array:
		var e := st
		for k in 3:
			var v: Vector3 = st[k]
			# (an outer end half way up to another edge: that one is eased down to the line's own road)
			var y := eased_to(lower, Vector2(v.x, v.z), v.y, li if k < 2 or v.y < st[1].y + 0.05 else -1, 0.06)
			if y < v.y and (k < 2 or v.y > Terrain.mesh_height(h, i, j, v.x, v.z) + 0.03):
				if is_same(e, st):
					e = st.duplicate()
				e[k] = Vector3(v.x, y, v.z)
		return e

	func _eased_between(a: Array, ea: Array, b: Array, eb: Array, lower: PackedInt32Array, li: int, h: PackedFloat32Array, i: int, j: int, out: Array, depth: int) -> void:
		if depth > 4 or (a[1] as Vector3).distance_squared_to(b[1]) < 0.36:
			return
		var m := [(a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5, (a[2] + b[2]) * 0.5]
		var e := _station_eased(m, lower, li, h, i, j)
		var off := 0.0
		for k in 3:
			off = maxf(off, absf(e[k].y - (ea[k].y + eb[k].y) * 0.5))
		if off < 0.03 and depth > 0:
			return
		_eased_between(a, ea, m, e, lower, li, h, i, j, out, depth + 1)
		if off >= 0.03:
			out.append(e)
		_eased_between(m, e, b, eb, lower, li, h, i, j, out, depth + 1)

	## True if q lies on the surface of any stretch but stretch si of line li (the same line's other stretches
	## count, round a bend, unless other_lines), or under the embankment or cutting the builder puts beside one.
	func covered(li: int, si: int, q: Vector2, other_lines := false) -> bool:
		var cell = grid.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)))
		if cell == null:
			return false
		var c: PackedInt32Array = cell
		for k in range(0, c.size(), 2):
			var lj := c[k]
			var sj := c[k + 1]
			if lj == li and (sj == si or other_lines):
				continue
			var l: VergeLine = lines[lj]
			var a := l.p[sj]
			var b := l.p[sj + 1]
			var d := Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q)
			var r: float = reach[lj][sj]
			if kinds[lj][sj] == 0:
				r = l.outer.y if (b - a).cross(q - a) > 0.0 else l.outer.x
				r = maxf(r, l.half)
			elif not _beside(a, b, q):
				r = wide_of(l)
			if d < r + 0.02:
				return true
		return false

	## True if q lies square to the stretch a..b, not past one of its ends.
	static func _beside(a: Vector2, b: Vector2, q: Vector2) -> bool:
		var ab := b - a
		var t := (q - a).dot(ab)
		var l2 := ab.length_squared()
		return t >= -0.01 * l2 and t <= 1.01 * l2

	static func wide_of(l: VergeLine) -> float:
		return maxf(l.half, maxf(l.outer.x, l.outer.y))

	## Every other stretch (as [line, stretch] pairs, leaving out the line's own neighbouring stretches) whose
	## surface, embankment or cutting comes within r of stretch si of line li.
	func candidates(li: int, si: int, r: float) -> PackedInt32Array:
		var out := PackedInt32Array()
		var o0 := (first[li] + si) * W
		var a := Vector2(row[o0], row[o0 + 1])
		var b := a + Vector2(row[o0 + 2], row[o0 + 3])
		var lo := Vector2(minf(a.x, b.x) - r, minf(a.y, b.y) - r)
		var hi := Vector2(maxf(a.x, b.x) + r, maxf(a.y, b.y) + r)
		_question += 1
		for cx in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
			for cz in range(floori(lo.y / CELL), floori(hi.y / CELL) + 1):
				var cell = grid.get(Vector2i(cx, cz))
				if cell == null:
					continue
				var c: PackedInt32Array = cell
				for k in range(0, c.size(), 2):
					var lj := c[k]
					var sj := c[k + 1]
					var at := first[lj] + sj
					if _asked[at] == _question:
						continue
					_asked[at] = _question
					# the stretch itself, and its neighbours along the line: the strips of a bend overlap on the
					# inside under the surface, at the same heights
					if lj == li and absi(sj - si) <= 1:
						continue
					var o := at * W
					# clear of the stretch's box: most of a cell is
					var rj := row[o + 7]
					var x0 := row[o]
					var x1 := x0 + row[o + 2]
					if (x0 > hi.x + rj and x1 > hi.x + rj) or (x0 < lo.x - rj and x1 < lo.x - rj):
						continue
					var z0 := row[o + 1]
					var z1 := z0 + row[o + 3]
					if (z0 > hi.y + rj and z1 > hi.y + rj) or (z0 < lo.y - rj and z1 < lo.y - rj):
						continue
					var cp := Geometry2D.get_closest_points_between_segments(a, b, Vector2(x0, z0), Vector2(x1, z1))
					if cp[0].distance_to(cp[1]) < r + rj:
						out.append(lj)
						out.append(sj)
		return out
	## The pairs of cands that come within r of the band from a..b out to r along nrm (one side of a stretch).
	func candidates_side(cands: PackedInt32Array, a: Vector2, b: Vector2, nrm: Vector2, r: float) -> PackedInt32Array:
		var out := PackedInt32Array()
		var len := a.distance_to(b)
		var ax := (b - a) / maxf(len, 1e-4)
		for k in range(0, cands.size(), 2):
			var o := (first[cands[k]] + cands[k + 1]) * W
			var px := row[o] - a.x
			var pz := row[o + 1] - a.y
			var qx := px + row[o + 2]
			var qz := pz + row[o + 3]
			var rr := row[o + 7]
			# the stretch's own reach on the near side of the band, measured across it
			var dp := px * nrm.x + pz * nrm.y
			var dq := qx * nrm.x + qz * nrm.y
			if (dp < -rr and dq < -rr) or (dp > r + rr and dq > r + rr):
				continue
			var ap := px * ax.x + pz * ax.y
			var aq := qx * ax.x + qz * ax.y
			if (ap < -rr and aq < -rr) or (ap > len + rr and aq > len + rr):
				continue
			out.append(cands[k])
			out.append(cands[k + 1])
		return out
	## Nearest edge among cands to q, leaving out any that runs through origin along dir (the same edge carried on): x its distance (negative inside that surface), y the height of that surface's
	## edge there, z 1 when q lies in an embankment's or a cutting's reach instead, z 2 when the nearest edge is
	## line own's (another stretch of the asking line itself).
	## within: edges further from q than this are not told apart from none.
	func edge_in(cands: PackedInt32Array, q: Vector2, origin: Vector2, dir := Vector2.ZERO, own := -1, within := 1e6) -> Vector3:
		var best_d := INF
		var best_y := 0.0
		var best_o := 0.0
		for k in range(0, cands.size(), 2):
			var o := (first[cands[k]] + cands[k + 1]) * W
			var px := q.x - row[o]
			var pz := q.y - row[o + 1]
			var dx := row[o + 2]
			var dz := row[o + 3]
			var i2 := row[o + 4]
			var tr := (px * dx + pz * dz) * i2
			var t := clampf(tr, 0.0, 1.0)
			var ex := px - dx * t
			var ez := pz - dz * t
			var d := ex * ex + ez * ez
			var far := row[o + 14] + within + 0.03
			if d > far * far:
				continue
			d = sqrt(d)
			if row[o + 8] != 0.0:
				# (an embankment or a cutting lies square to its stretch: past the stretch's ends there is none. 2.0.1:
				# a circle round the end was taken for it, 39 m wide on a bridge's approach, and every road inside it
				# went without a strip)
				if tr >= -0.01 and tr <= 1.01 and d < row[o + 7] + 0.02:
					return Vector3(-1.0, 0.0, 1.0)
				continue
			var right := dx * pz - dz * px > 0.0
			var r := row[o + 6] if right else row[o + 5]
			var dd := d - r
			if dd >= best_d:
				continue
			# past the square end of a line there is neither its surface nor an edge to meet (2.0.1: the ground
			# round a dead end, and inside the bend before a short last stretch, was taken for that stretch's)
			var fl := int(row[o + 13])
			if (tr > 1.0 and fl & 2) or (tr < 0.0 and fl & 1):
				continue
			# an edge running through the origin (the same edge mapped twice, or a line folding back on itself) is
			# not another edge to meet
			var al := (dx * dir.x + dz * dir.y)
			if al * al * i2 > 0.81:
				var ox := origin.x - row[o]
				var oz := origin.y - row[o + 1]
				var t0 := clampf((ox * dx + oz * dz) * i2, 0.0, 1.0)
				ox -= dx * t0
				oz -= dz * t0
				if absf(sqrt(ox * ox + oz * oz) - r) < 0.15:
					# not another edge to meet, though its surface still stops the strip
					if dd >= 0.0:
						continue
					dd = -1.0
					if dd >= best_d:
						continue
			best_d = dd
			best_y = row[o + 9] + row[o + 10] * t + (row[o + 12] if right else row[o + 11])
			best_o = 2.0 if cands[k] == own else 0.0
		return Vector3(best_d, best_y, best_o)

	## The pairs of cands that are stretches of a carriageway.
	func roads_of(cands: PackedInt32Array) -> PackedInt32Array:
		var out := PackedInt32Array()
		for k in range(0, cands.size(), 2):
			if not (lines[cands[k]] as VergeLine).foot:
				out.append(cands[k])
				out.append(cands[k + 1])
		return out

	## True if v lies on a footway at ground level or on a bank of its own, at its height (not in an open cutting).
	func on_path(v: Vector3) -> bool:
		var cell = grid.get(Vector2i(floori(v.x / CELL), floori(v.z / CELL)))
		if cell == null:
			return false
		var c: PackedInt32Array = cell
		for k in range(0, c.size(), 2):
			var o := (first[c[k]] + c[k + 1]) * W
			if row[o + 8] == 2.0 or not (lines[c[k]] as VergeLine).foot:
				continue
			var px := v.x - row[o]
			var pz := v.z - row[o + 1]
			var t := clampf((px * row[o + 2] + pz * row[o + 3]) * row[o + 4], 0.0, 1.0)
			px -= row[o + 2] * t
			pz -= row[o + 3] * t
			var r := row[o + 5] + 0.3
			# (the drawn path is eased down by up to 2.5 m to a lower road it comes to: Works.merged_height)
			var up := v.y - (row[o + 9] + row[o + 10] * t + row[o + 11])
			if up < 0.4 and up > -2.6 and px * px + pz * pz < r * r:
				return true
		return false

	## True if v stands above the carriageway of any of the pairs (roads_of).
	func over_road(roads: PackedInt32Array, v: Vector3) -> bool:
		var q := Vector2(v.x, v.z)
		for k in range(0, roads.size(), 2):
			var o := (first[roads[k]] + roads[k + 1]) * W
			var px := v.x - row[o]
			var pz := v.z - row[o + 1]
			var tq := clampf((px * row[o + 2] + pz * row[o + 3]) * row[o + 4], 0.0, 1.0)
			px -= row[o + 2] * tq
			pz -= row[o + 3] * tq
			var far := row[o + 14] + 0.1
			if px * px + pz * pz > far * far:
				continue        # clear of it, by plain numbers; the rest exactly
			var l: VergeLine = lines[roads[k]]
			var s := roads[k + 1]
			if v.y <= minf(l.h[s], l.h[s + 1]) + 0.06:
				continue
			var a := l.p[s]
			var ab := l.p[s + 1] - a
			var l2 := ab.length_squared()
			var t := 0.0 if l2 < 1e-6 else clampf((q - a).dot(ab) / l2, 0.0, 1.0)
			if (a + ab * t).distance_to(q) < l.half and v.y > lerpf(l.h[s], l.h[s + 1], t) + 0.06:
				return true
		return false

	## The pairs of cands that can matter to a strip's station at the edge point e, out to `out` metres along a direction `steep`
	## long: those whose surface or works come that near. close_by is then how far e is from the
	## nearest surface edge among them (negative inside one; -1 near an embankment or a cutting, whose reach is not an edge to
	## measure to), sure_by how far out along that direction none of them can be nearer than e's own edge.
	var close_by := INF
	var sure_by := INF
	func near_station(cands: PackedInt32Array, e: Vector2, out: float, steep: float) -> PackedInt32Array:
		var kept := PackedInt32Array()
		var best := INF
		var least := INF
		var works := false
		var reach_to := out * (1.0 + maxf(steep, 1.0)) + 0.2
		for k in range(0, cands.size(), 2):
			var o := (first[cands[k]] + cands[k + 1]) * W
			var px := e.x - row[o]
			var pz := e.y - row[o + 1]
			var dx := row[o + 2]
			var dz := row[o + 3]
			var t := (px * dx + pz * dz) * row[o + 4]
			if t < 0.0:
				t = 0.0
			elif t > 1.0:
				t = 1.0
			var ex := px - dx * t
			var ez := pz - dz * t
			var d := ex * ex + ez * ez
			var wide := row[o + 14]
			if d > (wide + reach_to) * (wide + reach_to):
				continue
			kept.append(cands[k])
			kept.append(cands[k + 1])
			d = sqrt(d)
			least = minf(least, d - wide)
			if row[o + 8] != 0.0:
				if d < row[o + 7] + 4.0:
					works = true
			else:
				best = minf(best, d - (row[o + 6] if dx * pz - dz * px > 0.0 else row[o + 5]))
		close_by = -1.0 if works else best
		sure_by = (least - 0.04) / (1.0 + steep)
		return kept

	## covered_in(), but which: the place in cands of the first pair that covers q, or -1.
	func covered_by(cands: PackedInt32Array, li: int, q: Vector2) -> int:
		for k in range(0, cands.size(), 2):
			var lj := cands[k]
			if lj == li:
				continue
			var sj := cands[k + 1]
			var l: VergeLine = lines[lj]
			var a := l.p[sj]
			var b := l.p[sj + 1]
			var r: float = reach[lj][sj]
			if kinds[lj][sj] == 0:
				r = maxf(l.outer.y if (b - a).cross(q - a) > 0.0 else l.outer.x, l.half)
			if Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) < r - 0.1:
				return k
		return -1

	## covered() over a candidates() list, other lines only, leaving out any whose edge runs through origin along dir.
	func covered_in(cands: PackedInt32Array, li: int, q: Vector2, origin := Vector2(INF, INF), dir := Vector2.ZERO) -> bool:
		for k in range(0, cands.size(), 2):
			if cands[k] == li:
				continue
			var o := (first[cands[k]] + cands[k + 1]) * W
			var px := q.x - row[o]
			var pz := q.y - row[o + 1]
			var dx := row[o + 2]
			var dz := row[o + 3]
			var i2 := row[o + 4]
			var tr := (px * dx + pz * dz) * i2
			var t := clampf(tr, 0.0, 1.0)
			var ex := px - dx * t
			var ez := pz - dz * t
			var works := row[o + 8] != 0.0
			var r := row[o + 7] if works else (row[o + 6] if dx * pz - dz * px > 0.0 else row[o + 5])
			if ex * ex + ez * ez >= (r + 0.02) * (r + 0.02):
				continue
			if works:
				if tr < -0.01 or tr > 1.01:
					continue
			else:
				# the same edge carried on by another way (a street split into several ways): not over it
				var al := dx * dir.x + dz * dir.y
				if al * al * i2 > 0.81:
					var ox := origin.x - row[o]
					var oz := origin.y - row[o + 1]
					var t0 := clampf((ox * dx + oz * dz) * i2, 0.0, 1.0)
					ox -= dx * t0
					oz -= dz * t0
					if absf(sqrt(ox * ox + oz * oz) - r) < 0.15:
						continue
			return true
		return false
	## surface_at() over a candidates() list.
	func surface_in(cands: PackedInt32Array, q: Vector2) -> float:
		var best := NAN
		for k in range(0, cands.size(), 2):
			var lj := cands[k]
			var sj := cands[k + 1]
			var l: VergeLine = lines[lj]
			var a := l.p[sj]
			var ab := l.p[sj + 1] - a
			var l2 := ab.length_squared()
			var t := 0.0 if l2 < 1e-6 else clampf((q - a).dot(ab) / l2, 0.0, 1.0)
			var d := (a + ab * t).distance_to(q)
			if kinds[lj][sj] != 0:
				if d < reach[lj][sj] + 0.02:
					return INF
				continue
			var r := maxf(l.outer.y if ab.cross(q - a) > 0.0 else l.outer.x, l.half)
			if d >= r + 0.02:
				continue
			var y := lerpf(l.h[sj], l.h[sj + 1], t) + (l.y_in if d <= l.half else l.y_out)
			if is_nan(best) or y > best:
				best = y
		return best

	## True if another line's surface (or its embankment or cutting) comes within r of q.
	func near_other(li: int, q: Vector2, r: float) -> bool:
		var c0 := Vector2i(floori((q.x - r) / CELL), floori((q.y - r) / CELL))
		var c1 := Vector2i(floori((q.x + r) / CELL), floori((q.y + r) / CELL))
		for cx in range(c0.x, c1.x + 1):
			for cz in range(c0.y, c1.y + 1):
				var cell = grid.get(Vector2i(cx, cz))
				if cell == null:
					continue
				var c: PackedInt32Array = cell
				for k in range(0, c.size(), 2):
					var lj := c[k]
					if lj == li:
						continue
					var sj := c[k + 1]
					var l: VergeLine = lines[lj]
					var a := l.p[sj]
					var b := l.p[sj + 1]
					var d := Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q)
					var rr: float = reach[lj][sj]
					if kinds[lj][sj] == 0:
						rr = maxf(l.outer.y if (b - a).cross(q - a) > 0.0 else l.outer.x, l.half)
					if d < rr + r:
						return true
		return false

	## Height of the highest surface of another stretch at q (as covered() counts them), INF under an embankment
	## or a cutting, NAN on none.
	func surface_at(li: int, si: int, q: Vector2) -> float:
		var best := NAN
		var cell = grid.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)))
		if cell == null:
			return best
		var c: PackedInt32Array = cell
		for k in range(0, c.size(), 2):
			var lj := c[k]
			var sj := c[k + 1]
			if lj == li and sj == si:
				continue
			var l: VergeLine = lines[lj]
			var a := l.p[sj]
			var b := l.p[sj + 1]
			var ab := b - a
			var l2 := ab.length_squared()
			var t := 0.0 if l2 < 1e-6 else clampf((q - a).dot(ab) / l2, 0.0, 1.0)
			var d := (a + ab * t).distance_to(q)
			if kinds[lj][sj] != 0:
				if d < reach[lj][sj] + 0.02:
					return INF
				continue
			var r := maxf(l.outer.y if ab.cross(q - a) > 0.0 else l.outer.x, l.half)
			if d >= r + 0.02:
				continue
			var y := lerpf(l.h[sj], l.h[sj + 1], t) + (l.y_in if d <= l.half else l.y_out)
			if is_nan(best) or y > best:
				best = y
		return best


## The ground of one tile as it is drawn, for standing things on: the fitted grid and, within 2 m of a road's or a
## path's edge, the stitching strip; on a road, pavement or path its surface. Terrain.height() is the raw survey, which
## near a road can lie up to 1.5 m off it. Built once a tile and never changed, so any thread may ask.
class Drawn:
	var h: PackedFloat32Array   # a Terrain.padded() grid
	var i := 0
	var j := 0
	var index: VergeIndex
	var relaid := {}           # cells of the grid that _solid_off_lanes() laid again (row * Terrain.n + column) -> their heights
	var _x0 := 0.0             # the tile's corner, the grid's step and its vertices a side
	var _z0 := 0.0
	var _res := 5.0
	var _m := 0

	## lines: the tile's own; the next tiles' are added (_verge_lines_near). lifted: _bx_solve()'s "near".
	static func make(ti: int, tj: int, lines: Array, lifted := {}) -> Drawn:
		var raw := Terrain.padded(ti, tj)
		if raw.is_empty():
			return null
		var d := Drawn.new()
		d.i = ti
		d.j = tj
		d._x0 = ti * Terrain.TILE
		d._z0 = tj * Terrain.TILE
		d._res = Terrain.res
		d._m = Terrain.n + 2 * Terrain.PAD
		lines = TileBuilder._verge_lines_near(ti, tj, lines, lifted) if TileBuilder.fit_verges else []
		var bake: TileBake = TileBake.open(ti, tj) if not lines.is_empty() else null
		if bake != null:
			d.h = bake.fit(ti, tj, lines, raw)
		else:
			d.h = TileBuilder._fit_ground(ti, tj, lines, raw) if not lines.is_empty() else raw
		d.index = VergeIndex.new(lines)
		d.index.bake = bake
		return d

	## The grid alone, up to Terrain.PAD rows outside the tile (Terrain.mesh_height() written out: the edges of roads ask for it
	## a hundred thousand times a tile).
	func grid_height(q: Vector2) -> float:
		var fx := (q.x - _x0) / _res + Terrain.PAD
		var fz := (q.y - _z0) / _res + Terrain.PAD
		var a := clampi(floori(fx), 0, _m - 2)
		var b := clampi(floori(fz), 0, _m - 2)
		fx = clampf(fx - a, 0.0, 1.0)
		fz = clampf(fz - b, 0.0, 1.0)
		var k := b * _m + a
		if fx + fz <= 1.0:
			var y := h[k]
			return y + fx * (h[k + 1] - y) + fz * (h[k + _m] - y)
		var o := h[k + _m + 1]
		return o + (1.0 - fx) * (h[k + _m] - o) + (1.0 - fz) * (h[k + 1] - o)

	## What is drawn at q, for closing the ground's edge there; outside the tile the grid.
	func edge_height(q: Vector2) -> float:
		if q.x < i * Terrain.TILE or q.y < j * Terrain.TILE or q.x > (i + 1) * Terrain.TILE or q.y > (j + 1) * Terrain.TILE:
			return grid_height(q)
		return height(q.x, q.y)

	func height(x: float, z: float) -> float:
		if x < i * Terrain.TILE or z < j * Terrain.TILE or x > (i + 1) * Terrain.TILE or z > (j + 1) * Terrain.TILE:
			return Terrain.height(x, z)
		var y := Terrain.mesh_height(h, i, j, x, z)
		var best := VG_BAND + VG_SLOPE
		var row := index.row
		var close := index.close
		var top := NAN
		var cz0 := floori((z - best) / VergeIndex.CELL)
		var cz1 := floori((z + best) / VergeIndex.CELL)
		for cx in range(floori((x - best) / VergeIndex.CELL), floori((x + best) / VergeIndex.CELL) + 1):
			for cz in range(cz0, cz1 + 1):
				var cell = close.get(Vector2i(cx, cz))
				if cell == null:
					continue
				var c: PackedFloat32Array = cell
				for k in range(0, c.size(), 6):
					if x < c[k] or x > c[k + 1] or z < c[k + 2] or z > c[k + 3]:
						continue
					var o := int(c[k + 4])
					var px := x - row[o]
					var pz := z - row[o + 1]
					var dx := row[o + 2]
					var dz := row[o + 3]
					var t := clampf((px * dx + pz * dz) * row[o + 4], 0.0, 1.0)
					var right := dx * pz - dz * px > 0.0
					px -= dx * t
					pz -= dz * t
					var out := row[o + 6 if right else o + 5]
					var dq := px * px + pz * pz
					if dq > (best + out) * (best + out):
						continue
					var off := sqrt(dq)
					var dd := maxf(off - out, 0.0)
					if dd >= best and dd > 0.0:
						continue
					var l: VergeLine = index.lines[int(c[k + 5])]
					var s := row[o + 9] + row[o + 10] * t + (l.y_in if off <= l.half else row[o + 12 if right else o + 11])
					# on two surfaces at once, the higher
					if dd == 0.0 and best == 0.0 and s <= top:
						continue
					best = dd
					top = s
		if is_nan(top):
			return y
		top = index.eased(Vector2(x, z), top, -1, 0.18)      # (0.18: its own road, under its pavement)
		return top if best <= VG_BAND else lerpf(top, y, (best - VG_BAND) / VG_SLOPE)


## Drawn height at x, z, or the survey's where there is no drawn ground to ask.
static func _gh(dg: Drawn, x: float, z: float) -> float:
	return dg.height(x, z) if dg != null else Terrain.height(x, z)


## h0: Terrain.padded(i, j); returns the fitted heights on the same grid. lines: _verge_lines_near(). A vertex on or
## beyond the tile's edge comes out as it does in the next tile, which has the same roads near it.
static func _fit_ground(i: int, j: int, lines: Array, h0: PackedFloat32Array) -> PackedFloat32Array:
	var pad := Terrain.PAD
	var n := Terrain.n + 2 * pad
	var res := Terrain.res
	if h0.size() != n * n:
		return h0
	var ox := i * Terrain.TILE - pad * res
	var oz := j * Terrain.TILE - pad * res
	var num := PackedFloat32Array()
	num.resize(n * n)
	var den := PackedFloat32Array()
	den.resize(n * n)
	var mw := PackedFloat32Array()
	mw.resize(n * n)
	var cap := PackedFloat32Array()
	cap.resize(n * n)
	cap.fill(INF)
	var core := cap.duplicate()
	# what the ends of stretches left out below would add to num, den and mw, and the vertices that may take it
	var num2 := num.duplicate()
	var den2 := num.duplicate()
	var mw2 := num.duplicate()
	var deep := PackedByteArray()
	deep.resize(n * n)
	var foot := deep.duplicate()       # 1 beside a road or path more than VG_CORE_MAX below: its bank
	var lid := cap.duplicate()         # the lowest surface on an embankment over or beside it: never lifted past that
	var roofed := deep.duplicate()     # 1 under a road's or path's surface, one on an embankment too
	var tight := PackedInt32Array()   # [line, stretch] pairs at ground level, for _bank_foot()
	for li in lines.size():
		var l: VergeLine = lines[li]
		var kk := l.kinds()
		var wide := maxf(l.outer.x, l.outer.y)
		var reach := wide + VG_FULL + VG_BLEND
		var y_edge_l := l.y_out if l.outer.x > l.half + 0.01 else l.y_in
		var y_edge_r := l.y_out if l.outer.y > l.half + 0.01 else l.y_in
		var half := l.half
		var out_l := l.outer.x
		var out_r := l.outer.y
		var reach2 := reach * reach
		for s in l.p.size() - 1:
			if kk[s] == 2:
				continue
			var bank := kk[s] == 1
			if not bank:
				tight.append(li)
				tight.append(s)
			var ha := l.h[s]
			var hb := l.h[s + 1]
			var a := l.p[s]
			var b := l.p[s + 1]
			var d := b - a
			var l2 := d.length_squared()
			var gx0 := maxi(0, ceili((minf(a.x, b.x) - reach - ox) / res))
			var gx1 := mini(n - 1, floori((maxf(a.x, b.x) + reach - ox) / res))
			var gz0 := maxi(0, ceili((minf(a.y, b.y) - reach - oz) / res))
			var gz1 := mini(n - 1, floori((maxf(a.y, b.y) + reach - oz) / res))
			var il2 := 0.0 if l2 < 1e-6 else 1.0 / l2
			var dx := d.x
			var dz := d.y
			for gz in range(gz0, gz1 + 1):
				var ez := oz + gz * res - a.y
				for gx in range(gx0, gx1 + 1):
					var ex := ox + gx * res - a.x
					var t := clampf((ex * dx + ez * dz) * il2, 0.0, 1.0)
					var nx := ex - dx * t
					var nz := ez - dz * t
					var dist := nx * nx + nz * nz
					if dist >= reach2:
						continue
					dist = sqrt(dist)
					var right := dx * ez - dz * ex > 0.0
					var outer := out_r if right else out_l
					var hc := lerpf(ha, hb, t)
					var k := gz * n + gx
					if dist <= outer:
						roofed[k] = 1
					if bank:
						if dist <= outer + VG_FULL:
							lid[k] = minf(lid[k], hc + minf(l.y_in, l.y_out) - VG_DROP)
						continue
					if dist <= outer:
						# under the surface: below it, never through it
						var under := hc + l.y_out - VG_DROP
						if dist <= half:
							under = hc - 0.05 if l.masked else hc + l.y_in - VG_DROP
						cap[k] = minf(cap[k], under)
						if under - h0[k] > VG_CORE_MAX:
							deep[k] = 1
						continue
					var edge := dist - outer
					# past the end of this stretch the line goes on: where the point lies beside the next stretch, that
					# one's height there is what the ground meets, not this one's end (on a hill the lowest end within
					# reach used to win, and the ground beside every climbing road lay up to 5 m of its slope too low)
					var past := (t >= 1.0 and s + 2 < l.p.size() and (ex - dx) * (l.p[s + 2].x - b.x) + (ez - dz) * (l.p[s + 2].y - b.y) > 0.0) or (t <= 0.0 and s > 0 and ex * (l.p[s - 1].x - a.x) + ez * (l.p[s - 1].y - a.y) > 0.0)
					var target := hc + (y_edge_r if right else y_edge_l) - VG_DROP
					if edge <= VG_FULL:
						# the verge: level with the edge, and below every other edge it is also the verge of
						# (where two roads or a road and its footway lie at different heights the stitching strips
						# run from one to the other over it). An edge the ground there stands or falls well away
						# from (a bank, a drop to a lower street) is left out: the stitching strip runs down or up to
						# the ground from its band, and the vertex is free to meet a nearer level (2.0.1: one such
						# edge used to rule out every other, and the vertex then drifted towards roads further off)
						if absf(target - h0[k]) <= VG_CORE_MAX:
							if not past:
								core[k] = minf(core[k], target)
						elif target < h0[k]:
							if not past:
								foot[k] = 1
						elif not past or kk[s + 1 if t >= 1.0 else s - 1] != 0:
							deep[k] = 1
						continue
					var w := 1.0 - smoothstep(0.0, 1.0, clampf((edge - VG_FULL) / VG_BLEND, 0.0, 1.0))
					# ground far off the road's height there (a drop to the river, a wall) is left to fade back
					var delta := absf(target - h0[k])
					if delta > 4.0:
						w *= 1.0 - smoothstep(4.0, 6.0, delta)
					if w <= 1e-4:
						continue
					var w2 := w * w
					if past:
						num2[k] += target * w2
						den2[k] += w2
						mw2[k] = maxf(mw2[k], w)
						if target > h0[k] and kk[s + 1 if t >= 1.0 else s - 1] != 0:
							deep[k] = 1
						continue
					num[k] += target * w2
					den[k] += w2
					mw[k] = maxf(mw[k], w)
	var h := h0.duplicate()
	# the river and the sea: their banks keep the survey (a quay is the water's edge, not a verge)
	var lands := {Vector2i.ZERO: Terrain.land(i, j)}
	var ln := int(Terrain.info.get("land_n", 500))
	var lres := float(Terrain.info.get("land_res", 2.0))
	var water := (Terrain.info.get("classes", []) as Array).find("water") + 1
	var own: PackedByteArray = lands[Vector2i.ZERO]
	var has_own := own.size() == ln * ln
	for k in h.size():
		var ends := deep[k] == 1 and foot[k] == 0 and den2[k] > 1e-6
		if core[k] == INF and den[k] <= 1e-6 and cap[k] == INF and not ends:
			continue
		if water > 0:
			# a vertex on the tile's edge belongs to both tiles (four at a corner): water if any of their land maps has
			# it so, or the two would differ there
			var gx := k % n - pad
			var gz := k / n - pad
			var last := Terrain.n - 1
			var wet := false
			var inner := gx > 0 and gz > 0 and gx < last and gz < last
			if inner:
				# (this tile's alone)
				wet = has_own and own[clampi(int(gz * res / lres), 0, ln - 1) * ln + clampi(int(gx * res / lres), 0, ln - 1)] == water
			for di in range(1 if inner else (-1 if gx <= 0 else 0), 2 if gx >= last else 1):
				for dj in range(-1 if gz <= 0 else 0, 2 if gz >= last else 1):
					if (di == 0 and (gx < 0 or gx > last)) or (dj == 0 and (gz < 0 or gz > last)):
						continue
					var lk := Vector2i(di, dj)
					if not lands.has(lk):
						lands[lk] = Terrain.land(i + di, j + dj)
					var land: PackedByteArray = lands[lk]
					if land.size() == ln * ln and land[clampi(int((gz - dj * last) * res / lres), 0, ln - 1) * ln + clampi(int((gx - di * last) * res / lres), 0, ln - 1)] == water:
						wet = true
			if wet:
				# never raised; lowered where it would stand over a surface, a level verge or a strip's band
				h[k] = minf(h0[k], minf(cap[k], core[k]))
				continue
		# the verge level with the edge
		if core[k] < INF:
			h[k] = core[k]
		else:
			if den[k] > 1e-6:
				h[k] = lerpf(h0[k], num[k] / den[k], mw[k])
			# deep ground beside a road (more than VG_CORE_MAX below it, or below a stretch's end where the next one has
			# works of its own): nothing above speaks for this vertex, while the ones round it are lifted towards the
			# road, and it was left as a pit one cell wide. The ends count here, but only to lift it
			if ends:
				h[k] = maxf(h[k], minf(lid[k], lerpf(h0[k], (num[k] + num2[k]) / (den[k] + den2[k]), maxf(mw[k], mw2[k]))))
			# under a surface the ground is not drawn down towards other, lower roads: the surface's own edges are at
			# the survey's height there, and the vertex was a pit between them
			if roofed[k] == 1 and h[k] < h0[k] and (cap[k] == INF or h0[k] - cap[k] <= VG_CORE_MAX):
				h[k] = maxf(h[k], minf(h0[k], lid[k]))
		# no higher than a nearby edge allows, and never through a surface
		h[k] = minf(h[k], cap[k])
	_bank_foot(h, h0, i, j, lines, tight)
	var over := _rail_lines(i, j) + _deck_lines(i, j)
	_clear_surfaces(h, h0, i, j, lines, tight, over)
	_fill_pits(h, h0, i, j, lines, tight, over)
	_old_ground(h, h0, i, j, lines, tight)
	for p in UNRAISED:
		var c := ((p - Vector2(ox, oz)) / res).round()
		if c.x >= 0 and c.y >= 0 and c.x < n and c.y < n:
			h[int(c.y) * n + int(c.x)] = minf(h[int(c.y) * n + int(c.x)], h0[int(c.y) * n + int(c.x)])
	return h


## Corners of the grid that stay at the survey, not lifted towards a path on a bank: a lower path runs past them, and the
## lifted ground lay over it. (The foot of the Walderslade footbridge's ramp, which winds round over its own beginning.)
const UNRAISED: Array[Vector2] = [Vector2(-1010.0, 6190.0)]


## Places where the player, walking a path, got through on the 2.1.0 ground and was stopped on the new one, tried with the
## real player (a path drawn well above or under steep ground, each in its own way: no rule was found that cures them all).
## Within OLD_R metres they keep the 2.1.0 ground, eased into the new one over OLD_EASE more, without solid strips and
## without footings under the houses there, which 2.1.0 did not have.
const OLD_GROUND: Array[Vector2] = [
	Vector2(-259.6, 326.6), Vector2(-455.8, 885.3), Vector2(-452.4, 894.8), Vector2(-1486.7, 1328.2), Vector2(-1152.4, 8536.3),
	Vector2(-1553.1, 670.4), Vector2(-2436.1, -1278.8), Vector2(-2118.7, 377.0), Vector2(-2873.3, 1727.9), Vector2(-3498.5, 365.3),
	Vector2(-4309.0, -517.2), Vector2(874.6, -927.5), Vector2(800.3, 1498.3), Vector2(809.0, 1504.0), Vector2(816.3, 1509.4),
	Vector2(3078.4, 1089.7), Vector2(-133.0, -95.2), Vector2(-96.5, -646.6), Vector2(-1752.0, 1744.4), Vector2(-5731.4, 1246.3),
	Vector2(437.8, 1126.0), Vector2(2281.0, -3563.3), Vector2(4538.4, 2603.1)]
const OLD_R := 12.0
const OLD_EASE := 8.0
## the 100 m squares with a place of OLD_GROUND in them or beside them (made once, as the script loads; only read after that)
static var _old_near := _old_squares()

static func _old_squares() -> Dictionary:
	var out := {}
	for p in OLD_GROUND:
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				out[Vector2i(floori(p.x / 100.0) + dx, floori(p.y / 100.0) + dz)] = true
	return out

static func _old_ground(h: PackedFloat32Array, h0: PackedFloat32Array, i: int, j: int, lines: Array, tight: PackedInt32Array) -> void:
	var n := Terrain.n + 2 * Terrain.PAD
	var res := Terrain.res
	var o := Vector2(i * Terrain.TILE - Terrain.PAD * res, j * Terrain.TILE - Terrain.PAD * res)
	var share := {}      # vertex -> how much of the old ground
	for p in OLD_GROUND:
		var c := (p - o) / res
		var r := (OLD_R + OLD_EASE) / res
		for gz in range(maxi(0, ceili(c.y - r)), mini(n - 1, floori(c.y + r)) + 1):
			for gx in range(maxi(0, ceili(c.x - r)), mini(n - 1, floori(c.x + r)) + 1):
				var w := 1.0 - smoothstep(OLD_R, OLD_R + OLD_EASE, (o + Vector2(gx, gz) * res).distance_to(p))
				if w > 0.0:
					share[gz * n + gx] = maxf(w, share.get(gz * n + gx, 0.0))
	if share.is_empty():
		return
	var was := _ground_201(share, h0, i, j, lines, tight, true)
	for k: int in share:
		h[k] = lerpf(h[k], was[k], share[k])


static func _by_old_ground(a: Vector2, b: Vector2) -> bool:
	if not _old_near.has(Vector2i(floori(a.x / 100.0), floori(a.y / 100.0))):
		return false
	for p in OLD_GROUND:
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < OLD_R * OLD_R:
			return true
	return false


## The solid strips and raised footways v without those at a place of OLD_GROUND: the grid alone was solid then.
static func _off_old_ground(v: PackedVector3Array, i: int, j: int) -> PackedVector3Array:
	var here: Array[Vector2] = []
	var tile := Rect2(i * Terrain.TILE, j * Terrain.TILE, Terrain.TILE, Terrain.TILE).grow(OLD_R)
	for p in OLD_GROUND:
		if tile.has_point(p):
			here.append(p)
	if here.is_empty():
		return v
	var out := PackedVector3Array()
	for k in range(0, v.size(), 3):
		var c := (v[k] + v[k + 1] + v[k + 2]) / 3.0
		var keep := true
		for p in here:
			if p.distance_squared_to(Vector2(c.x, c.z)) < OLD_R * OLD_R:
				keep = false
				break
		if keep:
			out.append(v[k])
			out.append(v[k + 1])
			out.append(v[k + 2])
	return out


## Beside a bank the grid's slope starts at the outer edge of the strip's level band, not before it: where the grid
## would stand over the band (or over a path too narrow to have a vertex under it), the high corners of that triangle
## come down just as far as it takes. The bank keeps its height from the next corner on, as steep as a 5 m grid can
## stand. (Until 2.0.1 a vertex more than VG_CORE_MAX above the edge was left at the survey, and the slope it began cut
## up through the verge and the path itself.)
## Three kinds of corner are left alone, though the ground then stands over the band there as it did in 2.0.1:
## - at a bridge's bank (_abutments()): nothing else fills the gap under the deck's end
## - where it would have to come down a whole high bank (VG_DIG): that shows as a scoop out of it
## - where the drop would leave a pit one cell wide in the bank (VG_PIT)
## Every step is worked out from the heights the step before left, so a vertex depends only on the rows round it (two for
## the lowering, two more for the pits), not on the order the roads come in, and the row two tiles share comes out the
## same in both (Terrain.PAD rows of the next tile are in h).
static func _bank_foot(h: PackedFloat32Array, h0: PackedFloat32Array, i: int, j: int, lines: Array, tight: PackedInt32Array) -> void:
	var n := Terrain.n + 2 * Terrain.PAD
	var res := Terrain.res
	var ca := i * (Terrain.n - 1) - Terrain.PAD    # the grid's first column and row, counted over the whole map
	var cb := j * (Terrain.n - 1) - Terrain.PAD
	# the places where the grid stands too high: corners, the first two corners' weights, the height allowed
	var at := PackedInt32Array()
	var wt := PackedFloat32Array()
	# the same along the kerbs of the carriageways the ground is drawn under
	var kerb_at := PackedInt32Array()
	var kerb_wt := PackedFloat32Array()
	for e in range(0, tight.size(), 2):
		var l: VergeLine = lines[tight[e]]
		var s := tight[e + 1]
		var a := l.p[s]
		var b := l.p[s + 1]
		var L := a.distance_to(b)
		if L < 0.05:
			continue
		var nrm := Vector2(-(b - a).y, (b - a).x) / L
		var steps := maxi(1, ceili(L / 1.5))
		var offs := [-l.outer.x - VG_BAND, -l.outer.x, 0.0, l.outer.y, l.outer.y + VG_BAND]
		if not l.masked:
			# the ground is drawn under this carriageway: between a vertex under it and one under its raised pavement the
			# grid came up through the surface along the kerb, as patches of grass
			if l.outer.x > l.half + 0.01: offs.append(-l.half)
			if l.outer.y > l.half + 0.01: offs.append(l.half)
		for oi in offs.size():
			var off: float = offs[oi]
			var kerb := oi > 4
			var oe: float = l.outer.x if off < 0.0 else l.outer.y
			# (a road wide enough to have vertices under it is held down by those: only its bands are asked)
			if not kerb and ((off == 0.0 and l.masked) or (absf(off) == oe and oe > 2.0)):
				continue
			var lift := (l.y_in if kerb or off == 0.0 or oe <= l.half + 0.01 else l.y_out) - VG_DROP
			for k in steps + 1:
				var t := float(k) / steps
				var q := a.lerp(b, t) + nrm * off
				var fx := q.x / res
				var fz := q.y / res
				var gx := floori(fx)
				var gz := floori(fz)
				var tx := fx - gx
				var tz := fz - gz
				gx -= ca
				gz -= cb
				if gx < 0 or gz < 0 or gx > n - 2 or gz > n - 2:
					continue
				var c := gz * n + gx
				# the triangle under q (Terrain.mesh_height) and q's weights in it
				var k2 := c
				if tx + tz > 1.0:
					k2 = c + n + 1
					var was := tx
					tx = 1.0 - tz
					tz = 1.0 - was
				var top := lerpf(l.h[s], l.h[s + 1], t) + lift
				if (h[c + 1] - top) * tx + (h[c + n] - top) * tz + (h[k2] - top) * (1.0 - tx - tz) > 0.02:
					if kerb:
						kerb_at.append_array([c + 1, c + n, k2])
						kerb_wt.append_array([tx, tz, top])
					else:
						at.append(c + 1)
						at.append(c + n)
						at.append(k2)
						wt.append(tx)
						wt.append(tz)
						wt.append(top)
	if at.is_empty() and kerb_at.is_empty():
		return
	var held := _abutments(i, j, h0)
	var low := _lowered(h, at, wt, held)
	if not kerb_at.is_empty():
		# (on their own: worked out together with the others they changed the second round, and corners came out higher)
		var low2 := _lowered(h, kerb_at, kerb_wt, held)
		for k in kerb_at:
			low[k] = minf(low[k], low2[k])
	var alone := {}      # the corners left alone
	var down := {}       # those that came down enough to leave a pit
	var dug := {}        # those a little over the limit, and the height they would have come down to
	for e in at.size():
		var k := at[e]
		if held[k] == 1:
			if h[k] > wt[e - e % 3 + 2]:
				alone[k] = true
		elif h[k] - low[k] > VG_DIG:
			if h[k] - low[k] <= VG_MOUND and held[k] == 0:
				dug[k] = low[k]
			low[k] = h[k]
			alone[k] = true
		elif h[k] - low[k] >= 1.0:
			down[k] = true
	for again in 2:      # a corner left alone can make a pit of the one beside it
		var was := low.duplicate()
		for k: int in down:
			var gx := k % n
			var gz := k / n
			if gx < 1 or gz < 1 or gx > n - 2 or gz > n - 2:
				continue
			for d: int in [1, n, n + 1, n - 1]:
				if minf(was[k - d], was[k + d]) - was[k] > VG_PIT:
					low[k] = h[k]
					alone[k] = true
					break
	# the limit left some standing as a mound one cell wide, over the pavement, where the bank either side of them came
	# down just under it: those come down as well, unless that leaves a pit or takes the ground from under a road or path
	if not dug.is_empty():
		for l: VergeLine in lines:
			for s in l.p.size() - 1:
				var a := l.p[s]
				var b := l.p[s + 1]
				var wide := maxf(l.outer.x, l.outer.y) + VG_BAND + VG_SLOPE    # with the strip, which lands on the ground there
				for k: int in dug.keys():
					var q := Vector2(ca + k % n, cb + k / n) * res
					if q.x < minf(a.x, b.x) - wide or q.x > maxf(a.x, b.x) + wide or q.y < minf(a.y, b.y) - wide or q.y > maxf(a.y, b.y) + wide:
						continue
					if Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) <= wide and minf(l.h[s], l.h[s + 1]) > dug[k] + 1.0:
						dug.erase(k)
	for again in 3:
		var was := low.duplicate()
		for k: int in dug:
			var gx := k % n
			var gz := k / n
			if not alone.has(k) or gx < 1 or gz < 1 or gx > n - 2 or gz > n - 2:
				continue
			var mound := false
			var pit := false
			for d: int in [1, n, n + 1, n - 1]:
				if was[k] - maxf(was[k - d], was[k + d]) > VG_PIT:
					mound = true
				if minf(was[k - d], was[k + d]) - dug[k] > VG_PIT:
					pit = true
			if mound and not pit:
				low[k] = dug[k]
				alone.erase(k)
	for k in at:
		h[k] = low[k]
	for k in kerb_at:
		h[k] = low[k]
	if alone.is_empty():
		return
	_as_before(h, alone, h0, i, j, lines, tight)
	# Where the ground still stands over the band because of a corner left alone, the other corners of that triangle come
	# down to the 2.0.1 ground's height too: that one held them a little under the survey, and without it the slope came
	# up to half a metre higher over the edge than it had been. Not so far that one is left in a dip (VG_DIP).
	var foot := {}
	for e in range(0, at.size(), 3):
		if not (alone.has(at[e]) or alone.has(at[e + 1]) or alone.has(at[e + 2])):
			continue
		if h[at[e]] * wt[e] + h[at[e + 1]] * wt[e + 1] + h[at[e + 2]] * (1.0 - wt[e] - wt[e + 1]) - wt[e + 2] <= 0.02:
			continue
		for c in 3:
			if not alone.has(at[e + c]):
				foot[at[e + c]] = true
	if foot.is_empty():
		return
	var old := h.duplicate()
	_as_before(h, foot, h0, i, j, lines, tight)
	for k: int in foot:
		var gx := k % n
		var gz := k / n
		if gx < 1 or gz < 1 or gx > n - 2 or gz > n - 2:
			h[k] = old[k]
			continue
		var least := h[k]
		for d: int in [1, n, n + 1, n - 1]:
			least = maxf(least, minf(old[k - d], old[k + d]) - VG_DIP)
		h[k] = minf(old[k], least)


## h with the high corners of the triangles in at and wt (_bank_foot()) taken down, half way and then all of it.
## held: 1 for a corner that stays where it is (_abutments()).
static func _lowered(h: PackedFloat32Array, at: PackedInt32Array, wt: PackedFloat32Array, held: PackedByteArray) -> PackedFloat32Array:
	var out := h.duplicate()
	for part: float in [0.5, 1.0]:
		var was := out.duplicate()
		for e in range(0, at.size(), 3):
			var w0 := wt[e]
			var w1 := wt[e + 1]
			var w2 := 1.0 - w0 - w1
			var top := wt[e + 2]
			var e0 := was[at[e]] - top
			var e1 := was[at[e + 1]] - top
			var e2 := was[at[e + 2]] - top
			if e0 * w0 + e1 * w1 + e2 * w2 <= 0.0:
				continue
			# only the corners above the edge come down, all in the same proportion, and none below it: the ones at or
			# under the edge are the flat side's, and taking them down too would dig a pit there
			var c0 := e0 > 0.0 and held[at[e]] != 1
			var c1 := e1 > 0.0 and held[at[e + 1]] != 1
			var c2 := e2 > 0.0 and held[at[e + 2]] != 1
			var up := (e0 * w0 if c0 else 0.0) + (e1 * w1 if c1 else 0.0) + (e2 * w2 if c2 else 0.0)
			var rest := e0 * w0 + e1 * w1 + e2 * w2 - up
			if up < 1e-4:
				continue
			var keep := lerpf(1.0, clampf(-rest / up, 0.0, 1.0), part)
			if c0: out[at[e]] = minf(out[at[e]], top + e0 * keep)
			if c1: out[at[e + 1]] = minf(out[at[e + 1]], top + e1 * keep)
			if c2: out[at[e + 2]] = minf(out[at[e + 2]], top + e2 * keep)
	return out


## The vertices of the padded() grid h0 that are the bank a bridge lands on: under the deck of any bridge (road, railway
## or footway) or within VG_DECK_SIDE of its edge, where the survey is within VG_DECK_RISE of the deck's mapped height.
## 1 for those, 2 for the others that near a deck, which _bank_foot() does not take down past VG_DIG.
## Read from the map's own ways and heights, so two tiles have the same along their edge.
static func _abutments(i: int, j: int, h0: PackedFloat32Array) -> PackedByteArray:
	var n := Terrain.n + 2 * Terrain.PAD
	var res := Terrain.res
	var out := PackedByteArray()
	out.resize(n * n)
	var ox := i * Terrain.TILE - Terrain.PAD * res
	var oz := j * Terrain.TILE - Terrain.PAD * res
	var box := Rect2(ox, oz, (n - 1) * res, (n - 1) * res).grow(VG_DECK_SIDE + 20.0)
	for di in range(-1, 2):
		for dj in range(-1, 2):
			for w: BWay in _bx_tile("%d_%d" % [i + di, j + dj])[0]:
				if not w.bridge or w.lo.x > box.end.x or w.lo.y > box.end.y or w.hi.x < box.position.x or w.hi.y < box.position.y:
					continue
				var reach := w.half + VG_DECK_SIDE
				for s in w.n - 1:
					var a := Vector2(w.px[s * 2], w.px[s * 2 + 1]) * 0.1
					var b := Vector2(w.px[s * 2 + 2], w.px[s * 2 + 3]) * 0.1
					var ha := w.e[s] * 0.1 if not w.e.is_empty() else Terrain.height(a.x, a.y)
					var hb := w.e[s + 1] * 0.1 if not w.e.is_empty() else Terrain.height(b.x, b.y)
					var d := b - a
					var l2 := maxf(d.length_squared(), 1e-6)
					for gz in range(maxi(0, ceili((minf(a.y, b.y) - reach - oz) / res)), mini(n - 1, floori((maxf(a.y, b.y) + reach - oz) / res)) + 1):
						for gx in range(maxi(0, ceili((minf(a.x, b.x) - reach - ox) / res)), mini(n - 1, floori((maxf(a.x, b.x) + reach - ox) / res)) + 1):
							var q := Vector2(ox + gx * res, oz + gz * res)
							var t := clampf((q - a).dot(d) / l2, 0.0, 1.0)
							if q.distance_squared_to(a + d * t) <= reach * reach:
								if absf(h0[gz * n + gx] - lerpf(ha, hb, t)) < VG_DECK_RISE:
									out[gz * n + gx] = 1
								elif out[gz * n + gx] == 0:
									out[gz * n + gx] = 2
	return out


## The corners _bank_foot() left alone (the keys of alone) stand no higher than the 2.0.1 ground did: that one was fitted
## to the edges in its own way, and took some of them down a little. Worked out for these few vertices only.
static func _as_before(h: PackedFloat32Array, alone: Dictionary, h0: PackedFloat32Array, i: int, j: int, lines: Array, tight: PackedInt32Array) -> void:
	var was := _ground_201(alone, h0, i, j, lines, tight)
	for k: int in was:
		h[k] = minf(h[k], was[k])


## The height the 2.0.1 ground had at the vertices ks_in (keys) of the padded() grid: {vertex: height}.
## own: from the roads of the vertex's own tile alone, as it was then (else the next tiles' count as well).
static func _ground_201(ks_in: Dictionary, h0: PackedFloat32Array, i: int, j: int, lines: Array, tight: PackedInt32Array, own := false) -> Dictionary:
	var out := {}
	var n := Terrain.n + 2 * Terrain.PAD
	var res := Terrain.res
	var ox := i * Terrain.TILE - Terrain.PAD * res
	var oz := j * Terrain.TILE - Terrain.PAD * res
	var got := {}        # vertex -> [lowest height allowed, the verge's, sum, sum of weights, greatest weight]
	var cells := {}      # 8 x 8 vertices -> those of ks_in in it
	for k: int in ks_in:
		got[k] = [INF, INF, 0.0, 0.0, 0.0]
		var c := Vector2i(k % n >> 3, k / n >> 3)
		if not cells.has(c):
			cells[c] = PackedInt32Array()
		cells[c].append(k)
	var lim_r := res * 1.4142 + VG_BAND
	for e in range(0, tight.size(), 2):
		var l: VergeLine = lines[tight[e]]
		var s := tight[e + 1]
		var a := l.p[s]
		var b := l.p[s + 1]
		var reach := maxf(l.outer.x, l.outer.y) + VG_FULL + VG_BLEND
		var gx0 := maxi(0, ceili((minf(a.x, b.x) - reach - ox) / res))
		var gx1 := mini(n - 1, floori((maxf(a.x, b.x) + reach - ox) / res))
		var gz0 := maxi(0, ceili((minf(a.y, b.y) - reach - oz) / res))
		var gz1 := mini(n - 1, floori((maxf(a.y, b.y) + reach - oz) / res))
		for cx in range(gx0 >> 3, (gx1 >> 3) + 1):
			for cz in range(gz0 >> 3, (gz1 >> 3) + 1):
				var ks = cells.get(Vector2i(cx, cz))
				if ks == null:
					continue
				for k: int in ks:
					var q := Vector2(ox + k % n * res, oz + k / n * res)
					if own and l.of != Vector2i(floori(q.x / Terrain.TILE), floori(q.y / Terrain.TILE)):
						continue
					var d := b - a
					var t := clampf((q - a).dot(d) / maxf(d.length_squared(), 1e-6), 0.0, 1.0)
					var dist := q.distance_to(a + d * t)
					if dist >= reach:
						continue
					var g: Array = got[k]
					var outer: float = l.outer.y if d.cross(q - a) > 0.0 else l.outer.x
					var hc := lerpf(l.h[s], l.h[s + 1], t)
					if dist <= outer:
						g[0] = minf(g[0], hc + l.y_out - VG_DROP if dist > l.half else (hc - 0.05 if l.masked else hc + l.y_in - VG_DROP))
						continue
					var edge := dist - outer
					var target := hc + (l.y_out if outer > l.half + 0.01 else l.y_in) - VG_DROP
					if edge < lim_r:
						var share := 2.0 * (1.0 - (edge - VG_BAND) / (res * 1.4142))
						var top := target + (0.0 if share >= 1.0 else 0.03 / maxf(share, 0.02))
						if h0[k] - top <= VG_CORE_MAX:
							g[0] = minf(g[0], top)
					if edge <= VG_FULL:
						if absf(target - h0[k]) <= VG_CORE_MAX:
							g[1] = minf(g[1], target)
						continue
					var w := (1.0 - smoothstep(0.0, 1.0, (edge - VG_FULL) / VG_BLEND)) * (1.0 - smoothstep(4.0, 6.0, absf(target - h0[k])))
					if w > 1e-4:
						g[2] += target * w * w
						g[3] += w * w
						g[4] = maxf(g[4], w)
	for k: int in ks_in:
		var y := h0[k]
		# (the rows two tiles share were left at the survey)
		if posmod(k % n - Terrain.PAD, Terrain.n - 1) != 0 and posmod(k / n - Terrain.PAD, Terrain.n - 1) != 0:
			var g: Array = got[k]
			if g[1] < INF:
				y = g[1]
			elif g[3] > 1e-6:
				y = lerpf(y, g[2] / g[3], g[4])
			y = minf(y, g[0])
		out[k] = y
	return out


## Where the ground is left with a pit one cell wide (VG_PIT) that the 2.0.1 ground did not have, its corner comes back
## up: level with the lower side of the pit, but
## - never above the 2.0.1 ground there (_ground_201());
## - never so far that the ground of a triangle it is a corner of would stand over the surface of a road, path or railway or
##   the level band beside it (2 cm, as in _bank_foot()). Where a cutting is open there is no ground: there it stays
##   below the tops of the walls;
## - never in the river or the sea.
## The bank under a bridge's deck and beside it (_abutments()) comes back to the 2.0.1 height itself, pit or not, within the
## same limits, except that it may stand over the edge of the road below as far as it did in 2.0.1.
## Then once more for the corners that this left as a pit beside one that came up. In each round all go up at once, from
## the heights the round before left, so the row two tiles share comes out the same in both.
## A corner that came up does not stay up where that leaves the one beside it, held down by a road, in a new pit.
static func _fill_pits(h: PackedFloat32Array, h0: PackedFloat32Array, i: int, j: int, lines: Array, tight: PackedInt32Array, extra: Array) -> void:
	var first := h.duplicate()
	var banks := _fill_up(h, h0, i, j, lines, tight, extra)      # (the bank under a bridge stays up)
	var n := Terrain.n + 2 * Terrain.PAD
	var back := {}
	var ask := {}            # the corners beside one that came up
	for k in h.size():
		if h[k] > first[k] + 0.05:
			for d: int in [1, n, n + 1, n - 1]:
				ask[k - d] = true
				ask[k + d] = true
	for k: int in ask:
		if k >= 2 * n and k < (n - 2) * n and k % n >= 2 and k % n < n - 2:
			for d: int in [1, n, n + 1, n - 1]:
				var now := minf(h[k - d], h[k + d]) - h[k]
				var then := minf(first[k - d], first[k + d]) - first[k]
				if now > VG_PIT and now > then + 0.1:
					for m: int in [k - d, k + d]:
						if h[m] > first[m] + 0.05 and h[m] > h[k] + VG_PIT and not banks.has(m):
							back[m] = minf(back.get(m, INF), maxf(first[m], h[k] + minf(VG_PIT, 1.0)))
	for m: int in back:
		h[m] = back[m]


static func _fill_up(h: PackedFloat32Array, h0: PackedFloat32Array, i: int, j: int, lines: Array, tight: PackedInt32Array, extra: Array) -> Dictionary:
	var n := Terrain.n + 2 * Terrain.PAD
	var res := Terrain.res
	var ox := i * Terrain.TILE - Terrain.PAD * res
	var oz := j * Terrain.TILE - Terrain.PAD * res
	var pits := {}
	for gz in range(1, n - 1):
		var o := gz * n
		for k in range(o + 1, o + n - 1):
			var y := h[k] + VG_PIT
			if h[k] < h0[k] - VG_BACK or (h[k - 1] > y and h[k + 1] > y) or (h[k - n] > y and h[k + n] > y) or (h[k - n - 1] > y and h[k + n + 1] > y) or (h[k - n + 1] > y and h[k + n - 1] > y):
				pits[k] = true
	var free := pits.duplicate()     # these come back up to the 2.0.1 ground itself, not only to the side of the pit
	# the ground under a bridge's deck or beside it comes back up as well, wherever it was higher
	var held := _abutments(i, j, h0)
	var banks := {}
	var round_them := {}      # the 2.0.1 ground there and at the corners next to them
	for k in held.size():
		if held[k] != 0 and k % n > 0 and k % n < n - 1 and k >= n and k < n * (n - 1):
			banks[k] = true
			pits[k] = true
			for d: int in [0, 1, n, n + 1, n - 1]:
				round_them[k - d] = 0.0
				round_them[k + d] = 0.0
	if not banks.is_empty():
		round_them = _ground_201(round_them, h0, i, j, lines, tight, true)
	var first := h.duplicate()
	var over := lines + extra
	var lands := {}
	for again in VG_PIT_ROUNDS:
		if pits.is_empty():
			return banks
		var was := _ground_201(pits, h0, i, j, lines, tight, true)
		var near := {}      # the cells (by their first corner) with a corner in pits
		var some := {}      # 50 m squares with such a cell
		for k: int in was:
			if was[k] - h[k] < VG_PIT_MIN or _in_water(k, i, j, lands):
				pits.erase(k)
				continue
			for c: int in [k, k - 1, k - n, k - n - 1]:
				near[c] = true
				some[Vector2i(c % n / 10, c / n / 10)] = true
		if pits.is_empty():
			return banks
		# the places on and beside every surface in those cells: the triangle's corners, two weights, the height allowed
		var at := PackedInt32Array()
		var wt := PackedFloat32Array()
		for li in over.size():
			var l: VergeLine = over[li]
			var rail := li >= lines.size()
			var wide := maxf(l.outer.x, l.outer.y) + VG_CUT_RIM
			var kk := l.kinds()
			for s in l.p.size() - 1:
				var a := l.p[s]
				var b := l.p[s + 1]
				var hit := false
				for cx in range(floori((minf(a.x, b.x) - wide - ox) / 50.0), floori((maxf(a.x, b.x) + wide - ox) / 50.0) + 1):
					for cz in range(floori((minf(a.y, b.y) - wide - oz) / 50.0), floori((maxf(a.y, b.y) + wide - oz) / 50.0) + 1):
						if some.has(Vector2i(cx, cz)):
							hit = true
				var L := a.distance_to(b)
				if not hit or L < 0.05:
					continue
				var nrm := Vector2(-(b - a).y, (b - a).x) / L
				var steps := maxi(1, ceili(L))
				# (a railway or a deck has no level band; its cutting is as wide as its bed, l.outer)
				var offs := [-l.half, 0.0, l.half] if rail else [-l.outer.x - VG_BAND, -l.outer.x, -l.half, 0.0, l.half, l.outer.y, l.outer.y + VG_BAND]
				var open := kk[s] == 2
				var rim := offs.size()
				if open:
					offs.append_array([-l.outer.x - VG_CUT_RIM, l.outer.y + VG_CUT_RIM])
				for oi in offs.size():
					var off: float = offs[oi]
					var oe: float = l.outer.x if off < 0.0 else l.outer.y
					var lift := (l.y_in if absf(off) <= l.half or oe <= l.half + 0.01 else l.y_out) - VG_DROP
					for m in steps + 1:
						var t := float(m) / steps
						var q := a.lerp(b, t) + nrm * off
						var fx := (q.x - ox) / res
						var fz := (q.y - oz) / res
						var gx := floori(fx)
						var gz := floori(fz)
						if gx < 0 or gz < 0 or gx > n - 2 or gz > n - 2:
							continue
						var c := gz * n + gx
						if not near.has(c):
							continue
						var tx := fx - gx
						var tz := fz - gz
						var k2 := c
						if tx + tz > 1.0:
							k2 = c + n + 1
							var x := tx
							tx = 1.0 - tz
							tz = 1.0 - x
						var top := lerpf(l.h[s], l.h[s + 1], t)
						if oi >= rim:
							top = maxf(top, Terrain.height(q.x, q.y)) + 0.8      # just below the wall's
						else:
							top += lift
							if open and first[c + 1] * tx + first[c + n] * tz + first[k2] * (1.0 - tx - tz) > top + 0.02:
								continue      # cut away (Works._cut)
						at.append_array([c + 1, c + n, k2])
						wt.append_array([tx, tz, top])
		var from := h.duplicate()
		for k: int in pits:
			var side := maxf(maxf(minf(from[k - 1], from[k + 1]), minf(from[k - n], from[k + n])), maxf(minf(from[k - n - 1], from[k + n + 1]), minf(from[k - n + 1], from[k + n - 1])))
			pits[k] = (was[k] if banks.has(k) or free.has(k) else minf(was[k], side)) - from[k]
		for e in range(0, at.size(), 3):
			var w := [wt[e], wt[e + 1], 1.0 - wt[e] - wt[e + 1]]
			var room := wt[e + 2]
			var part := 0.0
			for c in 3:
				room -= from[at[e + c]] * w[c]
				if pits.has(at[e + c]):
					part += w[c]
			if part < 1e-3:
				continue
			# how far the ground here is under the 2.0.1 ground
			var before := 0.02
			if banks.has(at[e]) or banks.has(at[e + 1]) or banks.has(at[e + 2]):
				var d := 0.0
				for c in 3:
					d += (float(round_them[at[e + c]]) - from[at[e + c]]) * w[c]
				before = maxf(before, d)
			for c in 3:
				if w[c] > 1e-3 and pits.has(at[e + c]):
					pits[at[e + c]] = minf(pits[at[e + c]], maxf(room, before if banks.has(at[e + c]) else 0.02) / part)
		var next := {}
		for k: int in pits:
			if pits[k] < 0.1:      # nothing to see
				continue
			h[k] = from[k] + pits[k]
			for d: int in [1, n, n + 1, n - 1]:
				next[k - d] = true
				next[k + d] = true
		# a corner that came up can leave the one beside it a pit
		pits.clear()
		for k: int in next:
			var gx := k % n
			var gz := k / n
			if gx < 1 or gz < 1 or gx > n - 2 or gz > n - 2:
				continue
			var y := h[k] + VG_PIT
			if (h[k - 1] > y and h[k + 1] > y) or (h[k - n] > y and h[k + n] > y) or (h[k - n - 1] > y and h[k + n + 1] > y) or (h[k - n + 1] > y and h[k + n - 1] > y):
				pits[k] = true
	return banks


## Where the fit took a corner up past the 2.0.1 ground, to meet one road or path, and the ground of a triangle it is a
## corner of stands over the surface of another, or over a railway or a bridge's deck, it comes back down: as far as that
## surface needs, never below the 2.0.1 ground.
static func _clear_surfaces(h: PackedFloat32Array, h0: PackedFloat32Array, i: int, j: int, lines: Array, tight: PackedInt32Array, extra: Array) -> void:
	var n := Terrain.n + 2 * Terrain.PAD
	var res := Terrain.res
	var ox := i * Terrain.TILE - Terrain.PAD * res
	var oz := j * Terrain.TILE - Terrain.PAD * res
	# the places where the ground stands over a surface: the triangle's corners, two weights, the surface's height
	var at := PackedInt32Array()
	var wt := PackedFloat32Array()
	var high := {}
	var held := PackedByteArray()      # the bank under a bridge stays as high as it is over a cutting (_abutments())
	var level := PackedByteArray()     # the corners that carry a road or path which is not in a cutting: they stay up beside one
	level.resize(n * n)
	var cut := PackedByteArray()       # per triple of at: from a cutting
	for li in lines.size() + extra.size():
		var l: VergeLine = lines[li] if li < lines.size() else extra[li - lines.size()]
		var kk := l.kinds()
		for s in l.p.size() - 1:
			var a := l.p[s]
			var b := l.p[s + 1]
			var L := a.distance_to(b)
			if L < 0.05:
				continue
			# a cutting is cut out of the ground one sees (Works._cut), but one walks on the grid there: no new ledge over it
			var free := 0.3 if kk[s] == 2 else 0.02
			var nrm := Vector2(-(b - a).y, (b - a).x) / L * l.half
			var steps := ceili(L)
			for m in steps + 1:
				var t := float(m) / steps
				var top := lerpf(l.h[s], l.h[s + 1], t) + l.y_in - VG_DROP
				for off: float in [-1.0, 0.0, 1.0]:
					var q := a.lerp(b, t) + nrm * off
					var fx := (q.x - ox) / res
					var fz := (q.y - oz) / res
					var gx := floori(fx)
					var gz := floori(fz)
					if gx < 0 or gz < 0 or gx > n - 2 or gz > n - 2:
						continue
					var c := gz * n + gx
					var tx := fx - gx
					var tz := fz - gz
					var k2 := c
					if tx + tz > 1.0:
						k2 = c + n + 1
						var x := tx
						tx = 1.0 - tz
						tz = 1.0 - x
					if kk[s] != 2:
						level[c + 1] = 1
						level[c + n] = 1
						level[k2] = 1
					if h[c + 1] * tx + h[c + n] * tz + h[k2] * (1.0 - tx - tz) <= top + free:
						continue
					if kk[s] == 2:
						if held.is_empty():
							held = _abutments(i, j, h0)
						if held[c + 1] + held[c + n] + held[k2] > 0:
							continue
					cut.append(1 if kk[s] == 2 else 0)
					at.append_array([c + 1, c + n, k2])
					wt.append_array([tx, tz, top])
					high[c + 1] = true
					high[c + n] = true
					high[k2] = true
	if high.is_empty():
		return
	var was := _ground_201(high, h0, i, j, lines, tight, true)
	var low := {}
	for e in range(0, at.size(), 3):
		var w := [wt[e], wt[e + 1], 1.0 - wt[e] - wt[e + 1]]
		var over: float = -wt[e + 2]
		var part := 0.0
		for c in 3:
			var k := at[e + c]
			over += h[k] * w[c]
			if cut[e / 3] == 0 or level[k] == 0:
				part += w[c] * maxf(h[k] - was[k], 0.0)
		if part < 1e-3:
			continue
		# all that the fit took up come down in the same proportion
		var share := minf(over / part, 1.0)
		for c in 3:
			var k := at[e + c]
			if w[c] > 1e-3 and h[k] > was[k] and (cut[e / 3] == 0 or level[k] == 0):
				low[k] = minf(low.get(k, INF), lerpf(h[k], was[k], share))
	for k: int in low:
		if h[k] - low[k] > 0.05:
			h[k] = low[k]


## The decks of the road and foot bridges in tile (i, j) and the eight around it, as lines like the railways'.
static func _deck_lines(i: int, j: int) -> Array:
	var out: Array = []
	var box := Rect2(i * Terrain.TILE, j * Terrain.TILE, Terrain.TILE, Terrain.TILE).grow(VG_NEAR)
	for di in range(-1, 2):
		for dj in range(-1, 2):
			for w: BWay in _bx_tile("%d_%d" % [i + di, j + dj])[0]:
				if w.cls == 1 or not w.bridge or w.tunnel or w.n < 2 or w.lo.x > box.end.x or w.lo.y > box.end.y or w.hi.x < box.position.x or w.hi.y < box.position.y:
					continue
				var p := PackedVector2Array()
				var hts := PackedFloat32Array()
				for k in w.n:
					p.append(Vector2(w.px[k * 2], w.px[k * 2 + 1]) * 0.1)
					if not w.e.is_empty():
						hts.append(w.e[k] * 0.1)
				var y := LAYER_Y[L_FOOT if w.cls == 2 else L_MINOR]
				var l := VergeLine.make(p, hts, w.half, w.half, w.half, y, y, false, w.cls == 2, w.name)
				l._kk.resize(w.n - 1)      # never a cutting
				out.append(l)
	return out


## The railways above ground in tile (i, j) and the eight around it, as lines like the roads' (_fill_pits).
static func _rail_lines(i: int, j: int) -> Array:
	var out: Array = []
	var box := Rect2(i * Terrain.TILE, j * Terrain.TILE, Terrain.TILE, Terrain.TILE).grow(VG_NEAR)
	for di in range(-1, 2):
		for dj in range(-1, 2):
			for w: BWay in _bx_tile("%d_%d" % [i + di, j + dj])[0]:
				if w.cls != 1 or w.tunnel or w.lo.x > box.end.x or w.lo.y > box.end.y or w.hi.x < box.position.x or w.hi.y < box.position.y:
					continue
				var p := PackedVector2Array()
				var hts := PackedFloat32Array()
				for k in w.n:
					p.append(Vector2(w.px[k * 2], w.px[k * 2 + 1]) * 0.1)
					if not w.e.is_empty():
						hts.append(w.e[k] * 0.1)
				out.append(VergeLine.make(p, hts, 1.8, w.half, w.half, LAYER_Y[L_RAIL], LAYER_Y[L_RAIL], false, false, w.name))
	return out


## Vertex k of tile (i, j)'s padded() grid lies in the river or the sea on the land cover map of any tile that has it.
## lands: the maps read so far (tile -> Terrain.land()), each is a file to unpack.
static func _in_water(k: int, i: int, j: int, lands: Dictionary) -> bool:
	var water := (Terrain.info.get("classes", []) as Array).find("water") + 1
	if water == 0:
		return false
	var ln := int(Terrain.info.get("land_n", 500))
	var lres := float(Terrain.info.get("land_res", 2.0))
	var last := Terrain.n - 1
	var n := Terrain.n + 2 * Terrain.PAD
	var x := i * last + k % n - Terrain.PAD
	var z := j * last + k / n - Terrain.PAD
	for ti in range(floori(float(x - 1) / last), floori(float(x) / last) + 1):
		for tj in range(floori(float(z - 1) / last), floori(float(z) / last) + 1):
			if not lands.has(Vector2i(ti, tj)):
				lands[Vector2i(ti, tj)] = Terrain.land(ti, tj)
			var land: PackedByteArray = lands[Vector2i(ti, tj)]
			if land.size() == ln * ln and land[clampi(int((z - tj * last) * Terrain.res / lres), 0, ln - 1) * ln + clampi(int((x - ti * last) * Terrain.res / lres), 0, ln - 1)] == water:
				return true
	return false


## Stitching strips along every outer edge: from just inside the edge at its height, level for VG_BAND metres,
## then down or up to the fitted ground over VG_SLOPE. Where another road or footway is met within that reach the
## strip stops at the midpoint between the two edges, at the height halfway between them, where that one's own
## strip meets it. They go into the near ground mesh itself (same material, same UVs), so the asphalt mask and the
## open cuttings cut them as they cut the ground.
## solid: the collision ground, which gains the strips too (_strip_solid).
static func _verge_strips(h: PackedFloat32Array, i: int, j: int, lines: Array, near: Array, solid := PackedVector3Array(), index: VergeIndex = null) -> void:
	var v: PackedVector3Array = near[0]
	var nr: PackedVector3Array = near[1]
	var uv: PackedVector2Array = near[2]
	var idx: PackedInt32Array = near[3]
	var reach_max := VG_BAND + VG_SLOPE
	# h reaches past the tile's edge, and so do the strips' stations (a step and a strip's width, rect); what lies
	# outside the tile is cut off exactly on the edge (_strip_emit), where the next tile's half of the same strip
	# carries on
	var tile := Rect2(i * Terrain.TILE, j * Terrain.TILE, Terrain.TILE, Terrain.TILE)
	var rect := tile.grow(VG_STEP + reach_max + 1.0)
	if index == null:
		index = VergeIndex.new(lines)
	for li in lines.size():
		var l: VergeLine = lines[li]
		var kk: PackedInt32Array = index.kinds[li]
		for s in l.p.size() - 1:
			if kk[s] != 0:
				continue
			var a := l.p[s]
			var b := l.p[s + 1]
			var L := a.distance_to(b)
			if L < 0.05:
				continue
			var rim := (maxf(l.outer.x, l.outer.y) + reach_max) * 1.5
			if maxf(a.x, b.x) + rim < tile.position.x or maxf(a.y, b.y) + rim < tile.position.y or minf(a.x, b.x) - rim > tile.end.x or minf(a.y, b.y) - rim > tile.end.y:
				continue
			var whole := minf(a.x, b.x) - rim > tile.position.x and minf(a.y, b.y) - rim > tile.position.y and maxf(a.x, b.x) + rim < tile.end.x and maxf(a.y, b.y) + rim < tile.end.y
			var u := (b - a) / L
			# every stretch whose surface or works come near this one's verges, on either side
			# (as far as the corner of a wedge outside a bend reaches, which is further than the strip itself)
			var cands := index.candidates(li, s, (maxf(l.outer.x, l.outer.y) + reach_max) * 1.4143 + 0.5)
			var lower := index.lower_near(li, s, cands)
			for side: float in [-1.0, 1.0]:
				var outer: float = l.outer.x if side < 0.0 else l.outer.y
				var pav := outer > l.half + 0.01
				var y_edge := l.y_out if pav else l.y_in
				var nrm := Vector2(-u.y, u.x) * side
				var along_v := Vector2(nrm.y, -nrm.x)
				# the candidates on this side only
				var side_w := index.candidates_side(cands, a, b, nrm, outer + reach_max + 0.5)
				var bend := PackedInt32Array()      # this line's own stretches round a bend towards this side
				if pav and not side_w.is_empty():
					# a pavement is mitred round a bend, so its edge cuts the corner inside the square outline the
					# index keeps for each stretch: the stretches of this line just round the corner are not in the
					# strip's way (those further along it, the other leg of a hairpin or a loop, are)
					var keep := PackedInt32Array()
					for k in range(0, side_w.size(), 2):
						var sj := side_w[k + 1]
						if side_w[k] == li and absi(sj - s) <= 4:
							var between := 0.0
							for m in range(mini(s, sj) + 1, maxi(s, sj)):
								between += l.p[m].distance_to(l.p[m + 1])
							if between < 2.0 * outer + 4.0:
								if kk[sj] == 0 and nrm.dot(l.p[sj] + l.p[sj + 1] - a - b) > 0.5:
									bend.append(sj)
								continue
						keep.append(side_w[k])
						keep.append(sj)
					side_w = keep
				var side_c := side_w
				# the two ends follow the drawn surface's edge round each joint (2.0.1): square ends lapped over each
				# other inside every bend, at different heights on a hill, and left a pavement's mitred corner open
				var e0 := _strip_end(l, s, false, side, nrm, outer, y_edge, pav, kk[s - 1] if s > 0 else 0, L)
				var e1 := _strip_end(l, s, true, side, nrm, outer, y_edge, pav, kk[s + 1] if s + 2 < l.p.size() else 0, L)
				# the part of the stretch between the two ends (all of it but inside a bend)
				var ta: float = float(e0[5]) / L
				var tb: float = 1.0 - float(e1[5]) / L
				if tb - ta < 0.02:
					continue
				var legs := PackedVector2Array()
				if pav:
					var ex := ((e1[1] as Vector2) - (e0[1] as Vector2)).dot(u)
					# no further than half way to the line's own edge across the bend, as drawn (2.0.1: these
					# stretches were left out altogether, and strips ran across the far pavement of a small loop)
					# (where the bend is tighter than the pavement is wide the mitred edge runs backwards, across the
					# pavements before and after it: those count too, and nothing is left of it under them; a little way
					# back, the strip is the wedge that joins theirs)
					if ex < 0.05 and ex > -1.0:
						bend.clear()
					elif ex < 0.05:
						for sj: int in [s - 1, s + 1]:
							if sj >= 0 and sj < l.p.size() - 1 and kk[sj] == 0:
								bend.append(sj)
					for sj in bend:
						var uj := (l.p[sj + 1] - l.p[sj]).normalized()
						var nj := Vector2(-uj.y, uj.x) * side
						var g0 := _strip_end(l, sj, false, side, nj, outer, y_edge, true)
						var g1 := _strip_end(l, sj, true, side, nj, outer, y_edge, true)
						if ((g1[1] as Vector2) - (g0[1] as Vector2)).dot(uj) < 0.05:
							continue
						legs.append_array(PackedVector2Array([g0[1], g1[1], l.p[sj + 1], l.p[sj], Vector2(g0[3], g1[3])]))
				if not pav:
					# inside a bend the next stretch of the line is a surface to meet like any other: the strip stops
					# on the bisector, halfway between the two edges' heights, where that stretch's own strip stops
					for o: int in [s - 1, s + 1]:
						if o < 0 or o >= l.p.size() - 1 or kk[o] != 0:
							continue
						var wv := (l.p[o] - a) if o < s else (l.p[o + 1] - b)
						if nrm.dot(wv) > 0.02 * wv.length():
							if side_c == side_w:
								side_c = side_w.duplicate()
							side_c.append(li)
							side_c.append(o)
				var sta := func(t: float) -> Array:
					if t <= 0.0:
						return _strip_station(h, i, j, index, side_c, li, s, l, y_edge, e0[0], e0[1], e0[2], along_v, e0[3], e0[4], rect, legs)
					if t >= 1.0:
						return _strip_station(h, i, j, index, side_c, li, s, l, y_edge, e1[0], e1[1], e1[2], along_v, e1[3], e1[4], rect, legs)
					var top := lerpf(l.h[s], l.h[s + 1], t) + y_edge
					if pav:
						# a pavement's edge runs straight from one mitred corner to the next, and the strip fans
						# from one corner's direction to the next's, so the strips of two stretches never lap
						return _strip_station(h, i, j, index, side_c, li, s, l, y_edge, (e0[0] as Vector2).lerp(e1[0], t), (e0[1] as Vector2).lerp(e1[1], t), (e0[2] as Vector2).lerp(e1[2], t), along_v, top, top, rect, legs)
					var tt := lerpf(ta, tb, t)
					var c := a.lerp(b, tt)
					top = lerpf(l.h[s], l.h[s + 1], tt) + y_edge
					return _strip_station(h, i, j, index, side_c, li, s, l, y_edge, c + nrm * (outer - 0.05), c + nrm * outer, nrm, along_v, top, top, rect)
				var first: Array = sta.call(0.0)
				var last: Array = sta.call(1.0)
				var steps := maxi(1, ceili(L * (tb - ta) / VG_STEP))
				if steps == 1 and (first.is_empty() or last.is_empty()) and L > 0.3:
					# a short stretch with no strip at an end (under another surface there): look between
					steps = 2
				if side_w.is_empty() and legs.is_empty() and steps > 1:
					# nothing near but the line's own next stretch: the two ends do, unless the ground under the
					# strip's outer edge bends between them (where an end is cut short inside a bend, the stations
					# that follow the cut are found from the two ends, below)
					var g0 := a + nrm * (outer + reach_max)
					var g1 := b + nrm * (outer + reach_max)
					var gm := (g0 + g1) * 0.5
					if rect.has_point(g0) and rect.has_point(g1) and absf(Terrain.mesh_height(h, i, j, gm.x, gm.y) - (Terrain.mesh_height(h, i, j, g0.x, g0.y) + Terrain.mesh_height(h, i, j, g1.x, g1.y)) * 0.5) < 0.02:
						steps = 1
				var seq: Array = []
				var prev: Array = []
				var prev_t := 0.0
				# closes in on where the strip has to stop or start between a station that has one and one that has
				# not, so it is not a whole station short: [t, station] of the last that has one
				var close_in := func(ok_t: float, bad_t: float, ok: Array) -> Array:
					for it in 4:
						var mt := (ok_t + bad_t) * 0.5
						var st: Array = sta.call(mt)
						if st.is_empty():
							bad_t = mt
						else:
							ok_t = mt
							ok = st
					return [ok_t, ok]
				for k in steps + 1:
					var t := float(k) / steps
					var cur: Array = first if k == 0 else (last if k == steps else sta.call(t))
					if k > 0 and cur.is_empty() != prev.is_empty():
						if cur.is_empty():
							var r: Array = close_in.call(prev_t, t, prev)
							if r[0] > prev_t:
								_strip_refine(sta, prev_t, prev, r[0], r[1], seq, 0, nrm, true)
								seq.append(r[1])
							seq.append([])
						else:
							var r: Array = close_in.call(t, prev_t, cur)
							seq.append([])
							if r[0] < t:
								seq.append(r[1])
								_strip_refine(sta, r[0], r[1], t, cur, seq, 0, nrm, true)
					elif k > 0 and cur.is_empty() and (t - prev_t) * L * (tb - ta) > 0.6:
						# none at either station: a short strip may still lie between them (a footway that comes out
						# from under a street's pavement and goes under the next surface within two metres). Not
						# where both lie well under the same stretch of another line, or two that follow each other.
						var mt := 0.0
						var sm: Array = []
						var k0 := index.covered_by(side_c, li, a.lerp(b, lerpf(ta, tb, prev_t)) + nrm * outer)
						var k1 := index.covered_by(side_c, li, a.lerp(b, lerpf(ta, tb, t)) + nrm * outer) if k0 >= 0 else -1
						var same: bool = k0 >= 0 and k1 >= 0 and side_c[k0] == side_c[k1] and absi(side_c[k0 + 1] - side_c[k1 + 1]) <= 1
						for f: float in ([] if same else [0.5, 0.25, 0.75]):
							mt = lerpf(prev_t, t, f)
							sm = sta.call(mt)
							if not sm.is_empty():
								break
						if not sm.is_empty():
							var r0: Array = close_in.call(mt, prev_t, sm)
							var r1: Array = close_in.call(mt, t, sm)
							seq.append([])
							if r0[0] < mt:
								seq.append(r0[1])
								_strip_refine(sta, r0[0], r0[1], mt, sm, seq, 0, nrm, true)
							seq.append(sm)
							if r1[0] > mt:
								_strip_refine(sta, mt, sm, r1[0], r1[1], seq, 0, nrm, true)
								seq.append(r1[1])
							seq.append([])
					elif k > 0 and not cur.is_empty():
						# where the strip's reach changes along the stretch (it meets another surface part of the way)
						# put stations between, so its outline follows rather than cutting across that surface; and
						# next to an end that runs to a point inside a bend, where it widens from nothing
						_strip_refine(sta, prev_t, prev, t, cur, seq, 0, nrm, (k == 1 and float(e0[5]) > 0.0) or (k == steps and float(e1[5]) > 0.0))
					seq.append(cur)
					prev = cur
					prev_t = t
				# outside a bend the surface has its round joint: a wedge at the joint's height carries the strip on
				# from its square end to the bisector, where the next stretch's wedge meets it
				if (e0.size() > 6 and not first.is_empty()) or (e1.size() > 6 and not last.is_empty()):
					# the wedge's corner lies further out than the stretch's own strip: every stretch near is asked
					if e0.size() > 6 and not first.is_empty():
						var w0 := _strip_station(h, i, j, index, cands, li, s, l, y_edge, e0[6], e0[7], e0[8], along_v, e0[9], e0[10], rect)
						if not w0.is_empty():
							seq.insert(0, w0)
					if e1.size() > 6 and not last.is_empty():
						var w1 := _strip_station(h, i, j, index, cands, li, s, l, y_edge, e1[6], e1[7], e1[8], along_v, e1[9], e1[10], rect)
						if not w1.is_empty():
							seq.append(w1)
				# side -1 runs the other way round: flip its triangles so they face up as the grid's do (the terrain
				# shader is double-sided and turns a back face's normal down, which lit it as if from below)
				if not lower.is_empty():
					seq = index.to_tarmac(seq, lower, li, h, i, j)
				_strip_emit(seq, v, nr, uv, idx, h, i, j, side < 0.0, whole)
				_strip_solid(seq, h, i, j, solid, 0.083 if pav else 0.0, index, side_c)
				# beside a stretch on an embankment or in a cutting the strip stops: its end runs down to the grid, or it
				# would be a ledge across the way of anybody walking beside the path
				if s > 0 and kk[s - 1] != 0 and not (seq[0] as Array).is_empty():
					_strip_ramp(seq[0], -u, h, i, j, solid)
				if s + 2 < l.p.size() and kk[s + 1] != 0 and not (seq[-1] as Array).is_empty():
					_strip_ramp(seq[-1], u, h, i, j, solid)
	near[0] = v
	near[1] = nr
	near[2] = uv
	near[3] = idx


## The drawn footways' triangles that stand more than VG_SOLID above the ground grid, for the collision ground:
## beside a lower road or path the grid keeps the lower level, and a foot or a wheel sank through the upper path to it.
## (index: the footways at ground level or on a bank; a footbridge's deck has collision of its own.)
static func _raised_foot(h: PackedFloat32Array, i: int, j: int, foot: PackedVector3Array, out: PackedVector3Array, index: VergeIndex) -> void:
	var rect := Rect2(i * Terrain.TILE, j * Terrain.TILE, Terrain.TILE, Terrain.TILE)
	var x0 := i * Terrain.TILE
	var z0 := j * Terrain.TILE
	var res := Terrain.res
	var pad := Terrain.PAD
	var m := Terrain.n + 2 * pad
	for k in range(0, foot.size() - 2, 3):
		var c := foot[k]
		if not rect.has_point(Vector2(c.x, c.z)):
			continue
		# asked at the corners, the middles of the sides and the centre: a triangle can begin level with the ground and end
		# well above it, and without its collision you walked in under the path, up to a ledge where the next one began
		var d := foot[k + 1]
		var e := foot[k + 2]
		var mid := (c + d + e) / 3.0
		for s in 7:
			var q := c if s == 0 else (d if s == 1 else (e if s == 2 else ((c + d) * 0.5 if s == 3 else ((d + e) * 0.5 if s == 4 else ((e + c) * 0.5 if s == 5 else mid)))))
			# (Terrain.mesh_height() written out)
			var fx := (q.x - x0) / res + pad
			var fz := (q.z - z0) / res + pad
			var ga := clampi(floori(fx), 0, m - 2)
			var gb := clampi(floori(fz), 0, m - 2)
			fx = clampf(fx - ga, 0.0, 1.0)
			fz = clampf(fz - gb, 0.0, 1.0)
			var g := gb * m + ga
			var y := h[g + m + 1]
			if fx + fz <= 1.0:
				y = h[g] + fx * (h[g + 1] - h[g]) + fz * (h[g + m] - h[g])
			else:
				y = y + (1.0 - fx) * (h[g + m] - y) + (1.0 - fz) * (h[g + 1] - y)
			if q.y - y > VG_SOLID:
				if index.on_path(mid):
					_solid_tri(out, c, d, e)
				break


## The strips and raised footways as solid ground stand over the 5 m grid, and where one starts with a ledge, hangs low
## over another way or leads into a railing it shut a way that the grid alone leaves open (steps and lanes by a lower road:
## the player was held under them for good). So every road and path near such a sheet is walked here, both ways, near
## both edges and, on a path, on its centre. A sheet that stops a walk which the grid alone lets through goes, as far as it stands
## higher than a step above the grid: there the player walks on the grid under the drawn path, as before 2.2.
class PassCheck:
	const CELL := 2.0
	const PACE := 0.4       # metres
	const STEP := 0.42       # the player steps up this much (player.gd STEP_H)
	const HEAD := 1.75
	const ROUNDS := 5
	var pool: PackedVector3Array
	var gone := PackedByteArray()
	var high := {}           # cell -> the extra triangles that stand clear of the grid there
	var rows := {}           # the same cells -> every triangle there (_row), made when first asked for
	var both := {}           # the cells whose rows have the built faces as well
	var built := {}          # the same cells -> corners of the roads', decks' and walls' own faces
	var beside := {}         # cells not in high -> the lower triangles there that are in a cell of high as well
	var joints := {}         # triangle -> _joints(), for those _drop() has asked for
	var h: PackedFloat32Array
	var i := 0
	var j := 0

	## extra: the triangles to look at; faces: Works.colli. Returns the triangles to keep, in their order.
	func run(extra: PackedVector3Array, faces: PackedVector3Array, hh: PackedFloat32Array, ti: int, tj: int, index: VergeIndex) -> PackedVector3Array:
		pool = extra
		h = hh
		i = ti
		j = tj
		gone.resize(pool.size() / 3)
		# only a sheet more than a step above the grid can be in the way; the lower ones beside it lead up to it
		var low := PackedInt32Array()
		var x0 := i * Terrain.TILE
		var z0 := j * Terrain.TILE
		var res := Terrain.res
		var pad := Terrain.PAD
		for k in range(0, pool.size(), 3):
			var up := 0.0
			for q in 3:
				var v := pool[k + q]
				up = maxf(up, v.y - Terrain.ext_height(h, (v.x - x0) / res + pad, (v.z - z0) / res + pad))
			if up > STEP:
				_bin(k, false)
			elif up > 0.1:
				low.append(k)
		if high.is_empty():
			return pool
		for k in low:
			_bin(k, true)
		var walks := _walks(index).filter(_under_sheet)
		if walks.is_empty():
			return pool
		_bin_built(faces)
		var cols := []
		for w: PackedVector3Array in walks:
			cols.append(null)
		var todo := range(walks.size())
		var any := false
		for r in ROUNDS:
			var drop := PackedInt32Array()
			for wi: int in todo:
				if cols[wi] == null:
					cols[wi] = _columns(walks[wi])
				_walk_both(walks[wi], cols[wi], drop)
			if drop.is_empty():
				break
			any = true
			var touched := _drop(drop)
			var next := []
			for wi: int in todo:
				for p: Vector3 in walks[wi]:
					if touched.has(Vector2i(floori(p.x / CELL), floori(p.z / CELL))):
						next.append(wi)
						break
			todo = next
		if not any:
			return pool
		var out := PackedVector3Array()
		for k in gone.size():
			if gone[k] == 0:
				out.append(pool[k * 3])
				out.append(pool[k * 3 + 1])
				out.append(pool[k * 3 + 2])
		return out

	func _bin(k: int, only: bool) -> void:
		var a := pool[k]
		var b := pool[k + 1]
		var c := pool[k + 2]
		var out: Array[Vector2i] = []
		var in_high := not only
		for cx in range(floori(minf(a.x, minf(b.x, c.x)) / CELL), floori(maxf(a.x, maxf(b.x, c.x)) / CELL) + 1):
			for cz in range(floori(minf(a.z, minf(b.z, c.z)) / CELL), floori(maxf(a.z, maxf(b.z, c.z)) / CELL) + 1):
				var at := Vector2i(cx, cz)
				if not high.has(at):
					if only:
						out.append(at)
						continue
					high[at] = PackedInt32Array()
				in_high = true
				high[at].append(k / 3)
		if in_high:
			for at in out:
				if not beside.has(at):
					beside[at] = PackedInt32Array()
				beside[at].append(k / 3)

	func _bin_built(faces: PackedVector3Array) -> void:
		for k in range(0, faces.size(), 3):
			var a := faces[k]
			var b := faces[k + 1]
			var c := faces[k + 2]
			var x0 := floori((minf(a.x, minf(b.x, c.x)) - 0.1) / CELL)
			var x1 := floori((maxf(a.x, maxf(b.x, c.x)) + 0.1) / CELL)
			var z0 := floori((minf(a.z, minf(b.z, c.z)) - 0.1) / CELL)
			var z1 := floori((maxf(a.z, maxf(b.z, c.z)) + 0.1) / CELL)
			for cx in range(x0, x1 + 1):
				for cz in range(z0, z1 + 1):
					var at := Vector2i(cx, cz)
					if high.has(at):
						if not built.has(at):
							built[at] = PackedVector3Array()
						built[at].append(a)
						built[at].append(b)
						built[at].append(c)

	## The parts of every line that pass near a raised sheet, as points a pace apart (y: the line's own height).
	func _walks(index: VergeIndex) -> Array:
		var out := []
		var rect := Rect2(i * Terrain.TILE, j * Terrain.TILE, Terrain.TILE, Terrain.TILE).grow(-0.2)
		for l: VergeLine in index.lines:
			var o := maxf(l.outer.x, l.outer.y)
			var hot := PackedByteArray()      # per stretch: a sheet near it
			hot.resize(l.p.size())
			for s in l.p.size() - 1:
				var a := l.p[s]
				var b := l.p[s + 1]
				for cx in range(floori((minf(a.x, b.x) - o) / CELL), floori((maxf(a.x, b.x) + o) / CELL) + 1):
					for cz in range(floori((minf(a.y, b.y) - o) / CELL), floori((maxf(a.y, b.y) + o) / CELL) + 1):
						if high.has(Vector2i(cx, cz)):
							hot[s] = 1
							break
					if hot[s] == 1:
						break
			if not hot.has(1):
				continue
			for off: float in ([0.013, o - 0.35, 0.35 - o] if l.foot else [o - 0.35, 0.35 - o]):
				var pts := PackedVector3Array()
				var cold := 99           # paces since the last one near a sheet
				var lead := PackedVector3Array()
				for s in l.p.size() - 1:
					var a := l.p[s]
					var b := l.p[s + 1]
					var ln := a.distance_to(b)
					if ln < 0.05:
						continue
					var nr := (b - a).orthogonal() / ln * off
					var n := maxi(1, ceili(ln / PACE))
					var q0 := 0
					if hot[s] == 0 and cold >= 7 and n > 5:
						# far from any sheet: only the last five points count, as the lead to what comes next
						q0 = n - 5
						cold += q0
						lead.clear()
					for q in range(q0, n):
						var t := float(q) / n
						var p := a.lerp(b, t) + nr
						var v := Vector3(p.x, lerpf(l.h[s], l.h[s + 1], t), p.y)
						var inside := rect.has_point(p)
						if inside and high.has(Vector2i(floori(p.x / CELL), floori(p.y / CELL))):
							cold = 0
						else:
							cold += 1
						if inside and cold < 8:
							if pts.is_empty():
								pts.append_array(lead)
							pts.append(v)
						else:
							if pts.size() > 1:
								out.append(pts)
							pts = PackedVector3Array()
						if not inside:
							lead.clear()
						else:
							lead.append(v)
							if lead.size() > 5:
								lead.remove_at(0)
				if pts.size() > 1:
					out.append(pts)
		return out

	## A triangle as the numbers that say whether it lies over a point and how high: its box, a corner, two side
	## functions, its plane; and its number (-1 the grid, -2 built; 0.5 more for a sheet too steep to stand on).
	const W := 14
	static func _row(a: Vector3, b: Vector3, c: Vector3, id: int, out: PackedFloat32Array) -> void:
		var bx := b.x - a.x
		var bz := b.z - a.z
		var cx := c.x - a.x
		var cz := c.z - a.z
		var d := bx * cz - bz * cx
		if absf(d) < 1e-5:
			return
		var steep := absf((b - a).cross(c - a).normalized().y) < 0.695
		if steep and id < 0:
			return
		var by := (b.y - a.y) / d
		var cy := (c.y - a.y) / d
		out.append_array(PackedFloat32Array([minf(a.x, minf(b.x, c.x)), maxf(a.x, maxf(b.x, c.x)), minf(a.z, minf(b.z, c.z)), maxf(a.z, maxf(b.z, c.z)),
			a.x, a.z, cz / d, cx / d, bx / d, bz / d, a.y, by * cz - cy * bz, cy * bx - by * cx, id + 0.5 if steep else float(id)]))

	## The rows of a cell's sheets, and with all of the built faces there after them.
	func _rows(at: Vector2i, all: bool) -> PackedFloat32Array:
		if not rows.has(at):
			var made := PackedFloat32Array()
			for id: int in high.get(at, PackedInt32Array()):
				_row(pool[id * 3], pool[id * 3 + 1], pool[id * 3 + 2], id, made)
			rows[at] = made
		if all and built.has(at) and not both.has(at):
			both[at] = true
			var more: PackedFloat32Array = rows[at]
			var v: PackedVector3Array = built[at]
			for k in range(0, v.size(), 3):
				_row(v[k], v[k + 1], v[k + 2], -2, more)
			rows[at] = more
		return rows[at]

	## True if a sheet stands more than a step over the grid at any point of a walk.
	func _under_sheet(pts: PackedVector3Array) -> bool:
		var was := Vector2i(1 << 30, 0)
		var o := PackedFloat32Array()
		for p in pts:
			var x := p.x
			var z := p.z
			var at := Vector2i(floori(x / CELL), floori(z / CELL))
			if at != was:
				was = at
				o = _rows(at, false)
			for k in range(0, o.size(), W):
				if x < o[k] or x > o[k + 1] or z < o[k + 2] or z > o[k + 3]:
					continue
				var px := x - o[k + 4]
				var pz := z - o[k + 5]
				var u := px * o[k + 6] - pz * o[k + 7]
				var w := pz * o[k + 8] - px * o[k + 9]
				if u < -0.004 or w < -0.004 or u + w > 1.004:
					continue
				if o[k + 10] + px * o[k + 11] + pz * o[k + 12] > Terrain.mesh_height(h, i, j, x, z) + STEP:
					return true
		return false

	## Every surface at each point of a walk, as pairs of its height and the triangle's number.
	func _columns(pts: PackedVector3Array) -> Array:
		var out := []
		for p in pts:
			var x := p.x
			var z := p.z
			var c := PackedFloat32Array([Terrain.mesh_height(h, i, j, x, z), -1.0])
			var at := Vector2i(floori(x / CELL), floori(z / CELL))
			var o := _rows(at, true)
			for k in range(0, o.size(), W):
				if x < o[k] or x > o[k + 1] or z < o[k + 2] or z > o[k + 3]:
					continue
				var px := x - o[k + 4]
				var pz := z - o[k + 5]
				var u := px * o[k + 6] - pz * o[k + 7]
				var w := pz * o[k + 8] - px * o[k + 9]
				if u < -0.004 or w < -0.004 or u + w > 1.004:
					continue
				c.append(o[k + 10] + px * o[k + 11] + pz * o[k + 12])
				c.append(o[k + 13])
			out.append(c)
		return out
	## Walks both ways; adds the sheets in the way to drop. A stop that the walk without any sheet makes as well
	## (within 3 m) is not theirs.
	func _walk_both(pts: PackedVector3Array, cols: Array, drop: PackedInt32Array) -> void:
		for dir: int in [1, -1]:
			var hits := _walk(pts, cols, dir, true)
			if hits.is_empty():
				continue
			var bare := _walk(pts, cols, dir, false)
			for k in range(0, hits.size(), 2):
				var own := true
				for m in range(0, bare.size(), 2):
					if absi(bare[m] - hits[k]) <= 8:
						own = false
						break
				if own and hits[k + 1] >= 0:
					drop.append(hits[k + 1])

	## [index of the point, the sheet to blame or -1] for every stop.
	func _walk(pts: PackedVector3Array, cols: Array, dir: int, sheets: bool) -> PackedInt32Array:
		var out := PackedInt32Array()
		var feet := NAN
		var on := -1
		var n := pts.size()
		var was := Vector3.ZERO
		for m in n:
			var q := m if dir == 1 else n - 1 - m
			var c: PackedFloat32Array = cols[q]
			var top := pts[q].y + 0.5 if is_nan(feet) else feet + STEP
			var y := NAN
			var id := -1
			for k in range(0, c.size(), 2):
				var f := c[k + 1]
				if f >= 0.0 and (not sheets or gone[int(f)] == 1 or f != floorf(f)):
					continue
				if c[k] <= top and (is_nan(y) or c[k] > y):
					y = c[k]
					id = int(f)
			if is_nan(y):
				if not is_nan(feet):
					out.append(q)
					out.append(on)
				feet = NAN
				continue
			var stop := false
			var blame := -1
			var low := INF
			if not is_nan(feet):
				for k in range(0, c.size(), 2):
					var f := c[k + 1]
					if f >= 0.0 and (not sheets or gone[int(f)] == 1):
						continue
					if c[k] > y + STEP and c[k] < y + HEAD and c[k] < low:
						stop = true
						low = c[k]
						blame = int(f) if f >= 0.0 else maxi(id, on)
				if not stop and (id >= 0 or on >= 0 or not sheets) and _wall(was, pts[q], y):
					stop = true
					blame = maxi(id, on)
			if stop:
				out.append(q)
				out.append(blame)
				feet = NAN
				on = -1
				continue
			feet = y
			on = id
			was = pts[q]
		return out

	func _wall(a: Vector3, b: Vector3, y: float) -> bool:
		var v: PackedVector3Array = built.get(Vector2i(floori(b.x / CELL), floori(b.z / CELL)), PackedVector3Array())
		for k in range(0, v.size(), 3):
			var p := v[k]
			var q := v[k + 1]
			var r := v[k + 2]
			var lo := minf(p.y, minf(q.y, r.y))
			var hi := maxf(p.y, maxf(q.y, r.y))
			if lo > y + 1.6 or hi < y + 0.5 or absf((q - p).cross(r - p).normalized().y) > 0.69:
				continue
			for up: float in [0.5, 1.0, 1.6]:
				if lo <= y + up and hi >= y + up and Geometry3D.segment_intersects_triangle(Vector3(a.x, y + up, a.z), Vector3(b.x, y + up, b.z), p, q, r) != null:
					return true
		return false

	## Takes the sheets out, each with the ones joined to it as far as they stand more than a step over the grid.
	## Returns the cells they lay in.
	func _drop(from: PackedInt32Array) -> Dictionary:
		var cells := {}
		var todo := from.duplicate()
		var first := {}
		for id in from:
			first[id] = true
		while not todo.is_empty():
			var id := todo[todo.size() - 1]
			todo.remove_at(todo.size() - 1)
			if gone[id] == 1:
				continue
			if not first.has(id):
				var up := 0.0
				for k in 3:
					var v := pool[id * 3 + k]
					up = maxf(up, v.y - Terrain.mesh_height(h, i, j, v.x, v.z))
				if up < STEP - 0.04:
					continue
			gone[id] = 1
			for k in 3:
				var v := pool[id * 3 + k]
				cells[Vector2i(floori(v.x / CELL), floori(v.z / CELL))] = true
			for o in _joined(id):
				todo.append(o)
			var m := (pool[id * 3] + pool[id * 3 + 1] + pool[id * 3 + 2]) / 3.0
			cells[Vector2i(floori(m.x / CELL), floori(m.z / CELL))] = true
		return cells

	## The triangles still there that share one of the _joints() of triangle id.
	func _joined(id: int) -> PackedInt32Array:
		var out := PackedInt32Array()
		var mine := {}
		for key in _joints(id):
			mine[key] = true
		var a := pool[id * 3]
		var b := pool[id * 3 + 1]
		var c := pool[id * 3 + 2]
		var x0 := minf(a.x, minf(b.x, c.x)) - 0.1
		var x1 := maxf(a.x, maxf(b.x, c.x)) + 0.1
		var z0 := minf(a.z, minf(b.z, c.z)) - 0.1
		var z1 := maxf(a.z, maxf(b.z, c.z)) + 0.1
		var seen := {}
		for cx in range(floori(x0 / CELL), floori(x1 / CELL) + 1):
			for cz in range(floori(z0 / CELL), floori(z1 / CELL) + 1):
				for bins: Dictionary in [high, beside]:
					for o: int in bins.get(Vector2i(cx, cz), PackedInt32Array()):
						if gone[o] == 1 or seen.has(o):
							continue
						seen[o] = true
						var p := pool[o * 3]
						var q := pool[o * 3 + 1]
						var r := pool[o * 3 + 2]
						if minf(p.x, minf(q.x, r.x)) > x1 or maxf(p.x, maxf(q.x, r.x)) < x0 or minf(p.z, minf(q.z, r.z)) > z1 or maxf(p.z, maxf(q.z, r.z)) < z0:
							continue
						if not joints.has(o):
							joints[o] = _joints(o)
						for key: Vector2i in joints[o]:
							if mine.has(key):
								out.append(o)
								break
		return out

	## Where a triangle can meet others: its corners and the middles and quarters of its sides (Works._fit_fine halves
	## the sides of one piece and not of the next).
	func _joints(id: int) -> Array[Vector2i]:
		var out: Array[Vector2i] = []
		for k in 3:
			var a := pool[id * 3 + k]
			var b := pool[id * 3 + (k + 1) % 3]
			for f: float in [0.0, 0.25, 0.5, 0.75]:
				var v := a.lerp(b, f)
				out.append(Vector2i(roundi(v.x * 20.0), roundi(v.z * 20.0)))
		return out


## One end of the stitching strip of stretch s of line l on one side (at_end: at its far point), where the drawn
## surface's edge turns at the joint with the next stretch: [inner point, edge point, direction outwards (scaled so
## that one unit is a metre square to the stretch), edge height, height of the level band, metres of the stretch
## left without a strip at this end], and, outside a bend of a road or footway with no pavement, six more for the
## wedge that carries the strip on from the square end to the bisector.
##  - a pavement (Flat.verge) is mitred at every point of the line, along the normal of the chord between the two
##    neighbouring points, unscaled, at the point's own height: the strip's end lies on that corner;
##  - a carriageway or footway (Flat.ribbon) is square-ended quads, with a round joint on roads: the strip ends
##    square too. Outside a bend the wedge covers the joint; inside one the two quads lap over each other, and
##    the strip ends at the corner where the two edges cross (kk_o: what the next stretch is built as, L: this
##    stretch's length), cut on the way there where it meets the next stretch (_verge_strips).
static func _strip_end(l: VergeLine, s: int, at_end: bool, side: float, nrm: Vector2, outer: float, y_edge: float, pav: bool, kk_o := 0, L := INF) -> Array:
	var vi := s + 1 if at_end else s
	var o := s + 1 if at_end else s - 1
	var v := l.p[vi]
	var top := l.h[vi] + y_edge
	var sq := [v + nrm * (outer - 0.05), v + nrm * outer, nrm, top, top, 0.0]
	if o < 0 or o >= l.p.size() - 1:
		return sq
	var oa := l.p[o]
	var ob := l.p[o + 1]
	var ol := oa.distance_to(ob)
	if ol < 0.01:
		return sq
	var n1 := Vector2(-(ob - oa).y, (ob - oa).x) / ol * side
	if pav:
		var ch := l.p[vi + 1] - l.p[vi - 1]
		if ch.length() < 0.001:
			return sq
		var bd := Vector2(-ch.y, ch.x).normalized() * side
		var pc := 0.5 * (bd.dot(nrm) + bd.dot(n1))
		if pc < 0.5:
			return sq
		return [v + bd * (outer - 0.05), v + bd * outer, bd / maxf(pc, 0.7), top, top, 0.0]
	var m := nrm + n1
	if m.length() < 1e-3:
		return sq
	m = m.normalized()
	var cs := m.dot(nrm)
	# a bend so slight that the two square ends part or lap by less than a quarter of a metre at the strip's
	# outer edge is left square (most joints of a drawn curve: a wedge or a corner at each would double the
	# strip's triangles for nothing that shows)
	var tn := sqrt(maxf(1.0 / (cs * cs) - 1.0, 0.0))
	if 2.0 * (outer + VG_BAND + VG_SLOPE) * tn < 0.25:
		return sq
	# along the other stretch, away from the joint: it turns away from this side outside the bend
	var w := (ob - v) if at_end else (oa - v)
	if nrm.dot(w) < 0.0:
		if cs >= 0.7072:
			var ms := m / cs
			sq.append_array([v + m * ((outer - 0.05) * cs), v + ms * outer, ms, top, top, 0.0])
		return sq
	# inside the bend: the strip ends where this edge runs under the next stretch's, short of the joint by `cut`
	if kk_o != 0 or cs < 0.3:
		return sq
	var cut := outer * tn
	if cut > L * 0.9 or cut > ol * 0.9:
		return sq
	var c := v + (l.p[s] - v).normalized() * cut if at_end else v + (l.p[s + 1] - v).normalized() * cut
	var hc := _prof_at(l, s, c) + y_edge
	return [c + nrm * (outer - 0.05), c + nrm * outer, nrm, hc, hc, cut]

## Height of line l's centre profile on stretch s beside q.
static func _prof_at(l: VergeLine, s: int, q: Vector2) -> float:
	var a := l.p[s]
	var d := l.p[s + 1] - a
	var l2 := d.length_squared()
	var t := 0.0 if l2 < 1e-6 else clampf((q - a).dot(d) / l2, 0.0, 1.0)
	return lerpf(l.h[s], l.h[s + 1], t)


## One station of a stitching strip of stretch s of line li: [inner, middle, outer] points, or [] where none
## belongs (the edge under another surface, the strip running onto one or into an embankment, or off the tile).
## p_in: the inner point, just inside the surface's edge; e: the point on the edge; d: the direction outwards (one
## unit a metre square to the stretch); along: the stretch's direction; top: the edge's height; top_mid: the
## height the level band keeps (NAN: the stretch's own profile beside the band's outer point). legs: the line's own
## pavements across a bend, five points each (outer edge from and to, centre line to and from, the edge's two
## heights).
static func _strip_station(h: PackedFloat32Array, i: int, j: int, index: VergeIndex, cands: PackedInt32Array, li: int, s: int, l: VergeLine, y_edge: float, p_in: Vector2, e: Vector2, d: Vector2, along: Vector2, top: float, top_mid: float, rect: Rect2, legs := PackedVector2Array()) -> Array:
	var bake := index.bake
	if bake != null and not bake.rec and bake.strip_at < bake.strip.size():
		var code := bake.strip[bake.strip_at]
		bake.strip_at += 1
		if code == 0:
			return []
		if code < 66:
			return bake.station(h, i, j, p_in, e, d, top, code, 0.0)
		if code < 255:
			bake.strip_y_at += 1
			return bake.station(h, i, j, p_in, e, d, top, code, bake.strip_y[bake.strip_y_at - 1])
	var got := _strip_station_0(h, i, j, index, cands, li, s, l, y_edge, p_in, e, d, along, top, top_mid, rect, legs)
	if bake != null and bake.rec:
		bake.note_station(h, i, j, p_in, e, d, top, top_mid, got)
	return got


static func _strip_station_0(h: PackedFloat32Array, i: int, j: int, index: VergeIndex, cands: PackedInt32Array, li: int, s: int, l: VergeLine, y_edge: float, p_in: Vector2, e: Vector2, d: Vector2, along: Vector2, top: float, top_mid: float, rect: Rect2, legs := PackedVector2Array()) -> Array:
	if not rect.has_point(p_in):
		return []
	var reach := VG_BAND + VG_SLOPE
	var y_end := NAN
	var cut_own := false
	# only the stretches whose edges come near this station's own line out from the edge
	if not cands.is_empty():
		cands = index.near_station(cands, e, reach + 0.02, d.length())
	if not cands.is_empty():
		if index.covered_in(cands, li, p_in, e, along):
			return []
		# out along the line until a point lies nearer another surface's edge than this one's: the strips of the
		# two meet there, on the line halfway between the edges, at the height halfway between them
		var march := 0.5
		# (no nearer than half way to the nearest of those edges: the steps before that are not looked at)
		var clear := index.close_by
		if clear > 1.5:
			march = floorf(clear) * 0.5
			# (nor any of them, where even the strip's far end is nearer its own edge)
			if clear > (reach + 0.05) * (1.0 + d.length()):
				march = INF
		# (nor the steps no edge can be nearer at)
		while march < index.sure_by:
			march += 0.5
		while march <= VG_BAND + VG_SLOPE + 0.01:
			var ed := index.edge_in(cands, e + d * march, e, along, li, march)
			if ed.z == 1.0 or ed.x <= march:
				var lo := march - 0.5
				var hi := march
				var y_o := ed.y
				var own := ed.z == 2.0
				var works := ed.z == 1.0
				for it in 4:
					var md := (lo + hi) * 0.5
					var em := index.edge_in(cands, e + d * md, e, along, li, md)
					if em.z == 1.0 or em.x <= md:
						hi = md
						works = em.z == 1.0
						if not works:
							y_o = em.y
							own = em.z == 2.0
					else:
						lo = md
				if works:
					# an embankment or a cutting of another stretch: its own earth meets the ground there. The
					# strip stops at its foot, on the ground (2.0.1: it used to be left out altogether, leaving
					# a road that passes within 2 m of a bank with no strip on that side); none where the edge
					# itself lies in the works
					if lo < 0.06:
						return []
					reach = lo
					break
				# (3 cm past the meeting line, so that no crack is left between the two where it bends)
				reach = hi + 0.03
				y_end = lerpf(top, y_o, 0.5)
				cut_own = own
				break
			march += 0.5

	if not legs.is_empty():
		# across a small loop: half way to where the line out from the edge runs onto the far pavement
		var r := 0.0
		while r < reach * 2.0:
			var q := e + d * r
			var hit := -1
			for k in range(0, legs.size(), 5):
				if Geometry2D.is_point_in_polygon(q, legs.slice(k, k + 4)):
					hit = k
					break
			if hit >= 0:
				var ab := legs[hit + 1] - legs[hit]
				var t := clampf((q - legs[hit]).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
				if r == 0.0:
					if (legs[hit] + ab * t).distance_to(q) > 0.05:
						return []
				else:
					reach = maxf(r * 0.5, 0.06)
					y_end = lerpf(top, lerpf(legs[hit + 4].x, legs[hit + 4].y, t), 0.5)
					cut_own = false
					break
			r += 0.25
	if reach < 0.06:
		# the strip runs to a point where two edges cross (a junction's corner, the inside of a bend): none past
		# it, where this edge lies under the other surface
		if is_nan(y_end) or index.edge_in(cands, e, e, along, li, 0.0).x < -0.02:
			return []
	# level with the edge for VG_BAND where there is room, then on to the ground or the meeting line
	var mid_off := VG_BAND if reach >= VG_BAND + 0.25 else reach * 0.5
	if not is_nan(y_end) and not cut_own:
		# another road or footway at its own height: level with this edge right up to a short bank on the meeting line,
		# 1 in 1 where there is room for it (it used to begin half way there, 5 cm off the edge or more at once)
		mid_off = minf(VG_BAND, reach - clampf(absf(top - y_end), 0.02, reach * 0.25 if reach < 0.65 else maxf(reach - 0.54, 0.08)))
	var p_mid := e + d * mid_off
	var p_out := e + d * reach
	if not rect.has_point(p_out):
		return []
	if is_nan(top_mid):
		top_mid = _prof_at(l, s, p_mid) + y_edge
	if cut_own:
		# another stretch of this line, inside a bend: the two strips meet on the bisector, a point as far from one
		# edge as from the other, at one height both work out alike: halfway between the two edges' heights as far
		# out as the level band, easing to the ground under that very point beyond it. (Each used to keep its own
		# height up to there, which left a step along the bisector of every bend on a hill, up to 1.2 m.)
		y_end -= VG_SINK
		if reach > VG_BAND:
			y_end = lerpf(y_end, Terrain.mesh_height(h, i, j, p_out.x, p_out.y), minf((reach - VG_BAND) / VG_SLOPE, 1.0))
		# level with this edge as far as leaves room for the slope to the meeting line
		mid_off = minf(VG_BAND, maxf(reach - 0.25, reach * 0.5))
		p_mid = e + d * mid_off
		var y_own := top_mid - VG_SINK
		return [Vector3(p_in.x, top - 0.005, p_in.y), Vector3(p_mid.x, y_own if reach > 0.4 else lerpf(y_own, y_end, 0.5), p_mid.y), Vector3(p_out.x, y_end, p_out.y)]
	var y_out := Terrain.ext_height(h, (p_out.x - i * Terrain.TILE) / Terrain.res + Terrain.PAD, (p_out.y - j * Terrain.TILE) / Terrain.res + Terrain.PAD) if is_nan(y_end) else y_end - 0.01
	var y_mid := top_mid - VG_SINK
	return [Vector3(p_in.x, top - 0.005, p_in.y), Vector3(p_mid.x, y_mid, p_mid.y), Vector3(p_out.x, y_out, p_out.y)]


## Stations between two where the strip's reach changes. probe: look at the middle even if the two ends reach as
## far as each other (next to where a strip starts or stops its reach can swell and shrink again between them).
static func _strip_refine(sta: Callable, t0: float, s0: Array, t1: float, s1: Array, seq: Array, depth: int, nrm: Vector2, probe := false) -> void:
	# the reach measured square to the stretch (a station on a bisector is longer for the same reach)
	var r0 := (Vector2(s0[2].x, s0[2].z) - Vector2(s0[0].x, s0[0].z)).dot(nrm)
	var r1 := (Vector2(s1[2].x, s1[2].z) - Vector2(s1[0].x, s1[0].z)).dot(nrm)
	# (always where one end reaches less than the level band's width and the other more: a station near where
	# the band reaches its full width keeps it level up to there)
	var band := depth < 3 and (r0 - VG_BAND - 0.1) * (r1 - VG_BAND - 0.1) < 0.0 and absf(r0 - r1) > 0.3
	if depth >= 4 or (absf(r0 - r1) < 0.3 and not probe and not band):
		return
	var tm := (t0 + t1) * 0.5
	var sm: Array = sta.call(tm)
	if sm.is_empty():
		seq.append([])
		return
	# nothing to add where the strip runs straight from one station to the other: its reach and the heights of
	# its middle and outer points half way are the means of the two ends'
	var rm := (Vector2(sm[2].x, sm[2].z) - Vector2(sm[0].x, sm[0].z)).dot(nrm)
	if not band and absf(rm - (r0 + r1) * 0.5) < 0.04 and absf((sm[2] as Vector3).y - ((s0[2] as Vector3).y + (s1[2] as Vector3).y) * 0.5) < 0.02 \
			and absf((sm[1] as Vector3).y - ((s0[1] as Vector3).y + (s1[1] as Vector3).y) * 0.5) < 0.01:
		return
	_strip_refine(sta, t0, s0, tm, sm, seq, depth + 1, nrm, probe)
	seq.append(sm)
	_strip_refine(sta, tm, sm, t1, s1, seq, depth + 1, nrm, probe)


## Adds a strip's stations ([] breaks it) to the mesh arrays, three shared vertices a station. What lies outside the
## tile is cut off on its edge (whole: known to lie inside it).
static func _strip_emit(seq: Array, v: PackedVector3Array, nr: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array, h: PackedFloat32Array, i: int, j: int, flip := false, whole := false) -> void:
	var prev := -1
	var prev_in := false
	var x0 := i * Terrain.TILE
	var z0 := j * Terrain.TILE
	var x1 := x0 + Terrain.TILE
	var z1 := z0 + Terrain.TILE
	for k in seq.size():
		var st: Array = seq[k]
		if st.is_empty():
			prev = -1
			continue
		var inside := true
		if not whole:
			for pv: Vector3 in st:
				if pv.x < x0 or pv.x > x1 or pv.z < z0 or pv.z > z1:
					inside = false
		# a station with nothing either side of it draws nothing
		var nxt: bool = k + 1 < seq.size() and not (seq[k + 1] as Array).is_empty()
		if prev < 0 and not nxt:
			continue
		var base := v.size()
		for pv: Vector3 in st:
			v.append(pv)
			uv.append(Vector2((pv.x - x0) / Terrain.TILE, (pv.z - z0) / Terrain.TILE))
		var m1: Vector3 = st[1]
		var m2: Vector3 = st[2]
		var fall := m2.y - m1.y
		var up: Vector3
		if absf(fall) > 0.15 and fall * fall > 0.36 * ((m2.x - m1.x) * (m2.x - m1.x) + (m2.z - m1.z) * (m2.z - m1.z)):
			# a bank between two levels: lit, and coloured by the terrain shader, as the slope it is
			var run := Vector2(m2.x - m1.x, m2.z - m1.z)
			var sl := run * (-fall / maxf(run.length_squared(), 1e-4))
			# (no steeper than 25 degrees to the shader: worn grass and soil, not the bare chalk of a pit face)
			up = Vector3(sl.x, maxf(1.0, sl.length() * 2.2), sl.y).normalized()
		else:
			up = _ground_normal(nr, h, i, j, m2.x, m2.z)
		nr.append(Vector3.UP)
		nr.append(Vector3.UP.lerp(up, 0.5).normalized())
		nr.append(up)
		if prev >= 0:
			var q := PackedInt32Array([prev, prev + 1, base, prev + 1, base + 1, base,
				prev + 1, prev + 2, base + 1, prev + 2, base + 2, base + 1]) if flip else PackedInt32Array([prev, base, prev + 1,
				prev + 1, base, base + 1, prev + 1, base + 1, prev + 2, prev + 2, base + 1, base + 2])
			# every triangle faces up, as the grid's do, whichever way its strip runs (2.0.1 review: where a strip
			# fans round a pavement's corner, is cut on a bisector or closes in on a junction, two stations' points
			# can cross, and the crossed piece was drawn wrong way up, lit as if from below: 28 to 184 triangles a
			# tile, none in 2.0.0)
			for t: int in [0, 3, 6, 9]:
				var a := v[q[t]]
				var ab := v[q[t + 1]] - a
				var ac := v[q[t + 2]] - a
				if ab.z * ac.x - ab.x * ac.z > 0.0:
					var sw := q[t + 1]
					q[t + 1] = q[t + 2]
					q[t + 2] = sw
			if inside and prev_in:
				idx.append_array(q)
			else:
				for t in range(0, 12, 3):
					_clip_tri(q[t], q[t + 1], q[t + 2], v, nr, uv, idx, x0, z0, x1, z1)
		prev = base
		prev_in = inside


## Adds the part of triangle a, b, c (indices into v) that lies in the tile x0..x1, z0..z1.
static func _clip_tri(a: int, b: int, c: int, v: PackedVector3Array, nr: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array, x0: float, z0: float, x1: float, z1: float) -> void:
	var poly := PackedInt32Array([a, b, c])
	for side in 4:
		var ax := 0 if side < 2 else 2
		var lim: float = [x0, x1, z0, z1][side]
		var sg := 1.0 if side % 2 == 0 else -1.0
		var next := PackedInt32Array()
		for m in poly.size():
			var p := poly[m]
			var q := poly[(m + 1) % poly.size()]
			var dp := (v[p][ax] - lim) * sg
			var dq := (v[q][ax] - lim) * sg
			if dp >= 0.0:
				next.append(p)
			if (dp > 0.0 and dq < 0.0) or (dp < 0.0 and dq > 0.0):
				var t := dp / (dp - dq)
				var at := v[p].lerp(v[q], t)
				at[ax] = lim
				next.append(v.size())
				v.append(at)
				nr.append(nr[p].lerp(nr[q], t).normalized())
				uv.append(uv[p].lerp(uv[q], t))
		poly = next
		if poly.size() < 3:
			return
	for m in range(1, poly.size() - 1):
		idx.append_array(PackedInt32Array([poly[0], poly[m], poly[m + 1]]))



## The strips as collision ground (the drawn verge can stand a metre over the 5 m grid beside it: 2.0.0 and 2.0.1 had
## no collision there, and feet and wheels sank into it, 15 cm at the middle of the range). Stations that lie on the
## line between their neighbours are left out, and stretches the grid follows within 8 cm (a pavement's own collision lies 8 cm down too). drop: how far the strip's
## inner edge goes down to meet the collision of the pavement, which lies that much under the drawn one. index, cands: the
## stretches near by: never a ledge in a carriageway, where a strip's end laps over one at a junction.
static func _strip_solid(seq: Array, h: PackedFloat32Array, i: int, j: int, out: PackedVector3Array, drop: float, index: VergeIndex, cands: PackedInt32Array) -> void:
	# (most lie on the grid from end to end: nothing to add)
	var overs := PackedByteArray()
	overs.resize(seq.size())
	var x0 := i * Terrain.TILE
	var z0 := j * Terrain.TILE
	var res := Terrain.res
	for k in seq.size():
		var st: Array = seq[k]
		if not st.is_empty():
			var m: Vector3 = st[1]
			if m.y - Terrain.ext_height(h, (m.x - x0) / res + Terrain.PAD, (m.z - z0) / res + Terrain.PAD) > 0.08:
				overs[k] = 1
	if not overs.has(1):
		return
	var run: Array = []
	var start := 0         # run's first place in seq
	var roads := index.roads_of(cands)
	var tile := Rect2(i * Terrain.TILE, j * Terrain.TILE, Terrain.TILE, Terrain.TILE)
	for k in seq.size() + 1:
		var st: Array = seq[k] if k < seq.size() else []
		if not st.is_empty():
			if run.is_empty():
				start = k
			run.append(st)
			continue
		if run.size() > 1:
			var from := 0
			var p0: Array = run[0]
			var over0 := overs[start] == 1
			for m in range(1, run.size()):
				var p1: Array = run[m]
				if m < run.size() - 1 and m - from < 6:
					# left out where this station and any left out before it lie on the way to the next
					var p2: Array = run[m + 1]
					var ax: Vector3 = p0[0]
					var ln := (p2[0] - ax) as Vector3
					var l2 := ln.x * ln.x + ln.z * ln.z
					var skip := l2 > 1e-4
					for z in range(from + 1, m + 1):
						if not skip:
							break
						var pz: Array = run[z]
						var f: float = ((pz[0].x - ax.x) * ln.x + (pz[0].z - ax.z) * ln.z) / l2
						skip = f > 0.0 and f < 1.0 and absf(lerpf(p0[1].y, p2[1].y, f) - pz[1].y) < 0.035 \
							and (p0[2] as Vector3).lerp(p2[2], f).distance_squared_to(pz[2]) < 0.0625
					if skip:
						continue
				var over1 := overs[start + m] == 1
				if (over0 or over1) and (tile.has_point(Vector2(p0[1].x, p0[1].z)) or tile.has_point(Vector2(p1[1].x, p1[1].z))) \
						and (roads.is_empty() or not (index.over_road(roads, p0[1]) or index.over_road(roads, p0[2]) or index.over_road(roads, p1[1]) or index.over_road(roads, p1[2]))):
					var a0: Vector3 = p0[0]
					var a1: Vector3 = p1[0]
					a0.y -= drop
					a1.y -= drop
					var b0: Vector3 = p0[1]
					var b1: Vector3 = p1[1]
					var c0: Vector3 = p0[2]
					var c1: Vector3 = p1[2]
					if absf(lerpf(a0.y, c0.y, _part(a0, b0, c0)) - b0.y) < 0.06 and absf(lerpf(a1.y, c1.y, _part(a1, b1, c1)) - b1.y) < 0.06:
						# flat enough from the edge to the ground: one piece
						_solid_tri(out, a0, a1, c0)
						_solid_tri(out, c0, a1, c1)
					else:
						_solid_tri(out, a0, a1, b0)
						_solid_tri(out, b0, a1, b1)
						_solid_tri(out, b0, b1, c0)
						_solid_tri(out, c0, b1, c1)
				from = m
				p0 = p1
				over0 = over1
		run = []


## The end of a strip's collision ground, from its last station st on along dir down to the 5 m grid.
static func _strip_ramp(st: Array, dir: Vector2, h: PackedFloat32Array, i: int, j: int, out: PackedVector3Array) -> void:
	var up := 0.0
	for v: Vector3 in st:
		up = maxf(up, v.y - Terrain.mesh_height(h, i, j, v.x, v.z))
	if up < VG_SOLID or up > 2.0:
		return
	var tile := Rect2(i * Terrain.TILE, j * Terrain.TILE, Terrain.TILE, Terrain.TILE)
	var foot: Array[Vector3] = []
	for v: Vector3 in st:
		var q := Vector2(v.x, v.z) + dir * (up / 0.75)
		if not tile.has_point(q):
			return
		foot.append(Vector3(q.x, Terrain.mesh_height(h, i, j, q.x, q.y), q.y))
	for k in 2:
		_solid_tri(out, st[k], st[k + 1], foot[k])
		_solid_tri(out, foot[k], st[k + 1], foot[k + 1])


## How far b lies along the way from a to c, on the map.
static func _part(a: Vector3, b: Vector3, c: Vector3) -> float:
	var l := Vector2(c.x - a.x, c.z - a.z).length()
	return 0.0 if l < 0.01 else Vector2(b.x - a.x, b.z - a.z).length() / l



## A raised footway's collision that ends just short of a railing or wall left a crack narrower than the player: he hung in
## it by the hips, over the ground and unable to move. There the sheet goes on, level, as far as the wall.
static func _close_cracks(extra: PackedVector3Array, built: PackedVector3Array, h: PackedFloat32Array, i: int, j: int) -> void:
	const REACH := 0.6       # the player is 0.56 m wide
	const STEP := 0.42
	# the sides that belong to one triangle only and stand more than a step over the grid
	var sides := {}
	var x0 := i * Terrain.TILE
	var z0 := j * Terrain.TILE
	var res := Terrain.res
	for k in range(0, extra.size(), 3):
		for e in 3:
			var a := extra[k + e]
			var b := extra[k + (e + 1) % 3]
			var m := (a + b) * 0.5
			if m.y - Terrain.ext_height(h, (m.x - x0) / res + Terrain.PAD, (m.z - z0) / res + Terrain.PAD) < STEP:
				continue
			var key := Vector3i((m * 50.0).round())
			if sides.has(key):
				sides[key] = null
			else:
				sides[key] = [a, b, extra[k + (e + 2) % 3]]
	var open := []
	var cells := {}          # 1 m cell -> the upright faces there, as ax az bx bz low high
	for key: Vector3i in sides:
		if sides[key] == null:
			continue
		var a: Vector3 = sides[key][0]
		var b: Vector3 = sides[key][1]
		var c: Vector3 = sides[key][2]
		var d := Vector2(b.x - a.x, b.z - a.z)
		if d.length() < 0.05:
			continue
		var n := d.orthogonal().normalized()
		if n.dot(Vector2(c.x - a.x, c.z - a.z)) > 0.0:
			n = -n
		open.append([a, b, n])
		for q: Vector3 in [a, (a + b) * 0.5, b]:
			for u: float in [0.0, REACH]:
				cells[Vector2i(floori(q.x + n.x * u), floori(q.z + n.y * u))] = PackedFloat32Array()
	if open.is_empty():
		return
	var wide := {}           # 8 m cells at and round those: a face of up to 8 m that touches one has all its corners here
	for at: Vector2i in cells:
		var w := Vector2i(floori(at.x / 8.0), floori(at.y / 8.0))
		if not wide.has(w * 2):
			wide[w * 2] = true
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					wide[(w + Vector2i(dx, dz)) * 2 + Vector2i.ONE] = true
	for k in range(0, built.size(), 3):
		var a := built[k]
		var b := built[k + 1]
		var c := built[k + 2]
		if not wide.has(Vector2i(floori(a.x / 8.0) * 2 + 1, floori(a.z / 8.0) * 2 + 1)) \
				and maxf(maxf(absf(a.x - b.x), absf(b.x - c.x)), maxf(absf(a.z - b.z), absf(b.z - c.z))) <= 8.0:
			continue
		if absf((b - a).cross(c - a).normalized().y) > 0.2:
			continue
		# (an upright triangle on the map: its longest side)
		var p := Vector2(a.x, a.z)
		var q := Vector2(b.x, b.z)
		var o := Vector2(c.x, c.z)
		if o.distance_squared_to(p) > p.distance_squared_to(q):
			if o.distance_squared_to(q) > o.distance_squared_to(p):
				p = o
			else:
				q = o
		elif o.distance_squared_to(q) > p.distance_squared_to(q):
			p = o
		var row := PackedFloat32Array([p.x, p.y, q.x, q.y, minf(a.y, minf(b.y, c.y)), maxf(a.y, maxf(b.y, c.y))])
		var was := Vector2i(1 << 30, 0)
		for s in ceili(p.distance_to(q) / 0.5) + 1:
			var g := p.move_toward(q, s * 0.5)
			var at := Vector2i(floori(g.x), floori(g.y))
			if at != was and cells.has(at):
				was = at
				cells[at].append_array(row)
	for s: Array in open:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var n: Vector2 = s[2]
		var far := 0.0
		for q: Vector3 in [a, (a + b) * 0.5, b]:
			var from := Vector2(q.x, q.z) - n * 0.02
			var to := from + n * REACH
			for at: Vector2i in [Vector2i(floori(from.x), floori(from.y)), Vector2i(floori(to.x), floori(to.y))]:
				var v: PackedFloat32Array = cells.get(at, PackedFloat32Array())
				for k in range(0, v.size(), 6):
					# in the way of a body standing at the sheet's level
					if v[k + 5] < q.y + 0.4 or v[k + 4] > q.y + 1.4:
						continue
					var x = Geometry2D.segment_intersects_segment(from, to, Vector2(v[k], v[k + 1]), Vector2(v[k + 2], v[k + 3]))
					if x != null:
						far = maxf(far, from.distance_to(x))
		if far < 0.04:
			continue
		var w := Vector3(n.x, 0.0, n.y) * far
		_solid_tri(extra, a, b, a + w)
		_solid_tri(extra, a + w, b, b + w)


## One collision triangle facing up; slivers are left out (a zero-area face gives the wheel rays a NaN normal).
static func _solid_tri(out: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	var up := (b.z - a.z) * (c.x - a.x) - (b.x - a.x) * (c.z - a.z)
	if absf(up) < 0.01:
		return
	out.append(a)
	if up > 0.0:
		out.append(c)
		out.append(b)
	else:
		out.append(b)
		out.append(c)


## The ground mesh's own normal at a point (its vertices' normals, nr's first, between them), so a strip is lit as the
## ground it runs out onto. Outside the tile (a strip that crosses its edge) from the padded() grid h.
static func _ground_normal(nr: PackedVector3Array, h: PackedFloat32Array, i: int, j: int, x: float, z: float) -> Vector3:
	var n := Terrain.n
	var fx := (x - i * Terrain.TILE) / Terrain.res
	var fz := (z - j * Terrain.TILE) / Terrain.res
	if fx < 0.0 or fz < 0.0 or fx > n - 1 or fz > n - 1:
		fx += Terrain.PAD
		fz += Terrain.PAD
		var s := 0.5
		return Vector3(Terrain.ext_height(h, fx - s, fz) - Terrain.ext_height(h, fx + s, fz), 2.0 * s * Terrain.res,
			Terrain.ext_height(h, fx, fz - s) - Terrain.ext_height(h, fx, fz + s)).normalized()
	var a := clampi(int(fx), 0, n - 2)
	var b := clampi(int(fz), 0, n - 2)
	fx -= a
	fz -= b
	var k := b * n + a
	if fx + fz <= 1.0:
		return (nr[k] * (1.0 - fx - fz) + nr[k + 1] * fx + nr[k + n] * fz).normalized()
	return (nr[k + n + 1] * (fx + fz - 1.0) + nr[k + n] * (1.0 - fx) + nr[k + 1] * (1.0 - fz)).normalized()


