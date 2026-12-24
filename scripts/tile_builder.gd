class_name TileBuilder
extends RefCounted
## Turns one tile of OpenStreetMap features into mesh arrays.
## Runs on worker threads, so nothing here may touch the scene tree.

enum { L_LAND, L_WATER, L_RAIL, L_PAVE, L_FOOT, L_MINOR, L_MAJOR, L_MARK }
## Height of each flat layer above the ground, so they stack without flicker.
const HouseKit = preload("res://scripts/house_kit.gd")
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
	# The pavement stands `rise` above the road, with a sloping kerbstone face.
	func verge(p:PackedVector2Array,width:float,ht:PackedFloat32Array,col:Color,kerb:=Color(-1,0,0),rise:=0.0,outer_only:=false) -> void:
		var last:=Vector2.ZERO
		for j in p.size():
			var d:=(p[mini(j+1,p.size()-1)]-p[maxi(j-1,0)]).normalized()
			var nrm:=Vector2(-d.y,d.x)
			if j>0:
				for side in [-1.0,1.0]:
					if outer_only and side>0: continue
					var x:Vector2=last*side
					var y1:Vector2=nrm*side
					var h:=width*0.5-0.08
					if rise<=0.0:
						quad(p[j-1]+x*h,p[j-1]+x*(h+2.08),p[j]+y1*(h+2.08),p[j]+y1*h,col,ht[j-1],ht[j-1],ht[j],ht[j])
						continue
					var k:=h+0.14
					quad(p[j-1]+x*h,p[j-1]+x*k,p[j]+y1*k,p[j]+y1*h,kerb,ht[j-1],ht[j-1]+rise,ht[j]+rise,ht[j])
					quad(p[j-1]+x*k,p[j-1]+x*(h+2.08),p[j]+y1*(h+2.08),p[j]+y1*k,col,ht[j-1]+rise,ht[j-1]+rise,ht[j]+rise,ht[j]+rise)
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
			# round joints only where the line bends (or ends), not at every point along a straight
			var seg := 12 if w > 9.0 else 8
			for i in p.size():
				if i > 0 and i < p.size() - 1:
					var d0 := (p[i] - p[i - 1]).normalized()
					var d1 := (p[i + 1] - p[i]).normalized()
					if d0.dot(d1) > 0.995:
						continue
				if not has:
					disc(p[i],h,col,seg)
					continue
				var lo:=maxi(i-1,0)
				var hi:=mini(i+1,p.size()-1)
				var delta:=p[hi]-p[lo]
				var grad:=delta*((hts[hi]-hts[lo])/maxf(delta.length_squared(),0.01))
				for k in seg:
					var x:=Vector2.from_angle(TAU*k/seg)*h
					var z:=Vector2.from_angle(TAU*(k+1)/seg)*h
					# follow the road's own rises and falls, so a joint never stands proud of the surface on a hump
					var jd := TileBuilder.line_dir(p, i)
					tri(p[i].x,p[i].y,p[i].x+x.x,p[i].y+x.y,p[i].x+z.x,p[i].y+z.y,col,hts[i],TileBuilder.prof(p,hts,i,x.dot(jd)),TileBuilder.prof(p,hts,i,z.dot(jd)))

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
	func kinds() -> PackedInt32Array:
		var out := PackedInt32Array()
		for i in p.size() - 1:
			var ra := h[i] - Terrain.height(p[i].x, p[i].y)
			var rb := h[i + 1] - Terrain.height(p[i + 1].x, p[i + 1].y)
			var hi := maxf(ra, rb)
			var lo := minf(ra, rb)
			out.append(1 if hi > 0.6 and lo > -0.3 else (2 if lo < -0.6 else 0))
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
	var conc := Solid.new()    # concrete and steel
	var earth := Solid.new()   # grassy embankment slopes
	var tube := Solid.new()    # tunnel lining
	var glow := Solid.new()    # tunnel light strips
	var colli := Solid.new()   # extra collision faces (road surfaces, decks, parapets, walls)
	var cuts := PackedFloat32Array()    # open cuttings, ax az bx bz radius: the ground is cut away here
	var below := PackedFloat32Array()   # cuttings and tunnels: the car ignores the ground here
	var lamps := PackedVector3Array()
	const TOP := 5.6                    # tunnel ceiling height above the road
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
	var soft_own := {}                     # owner ids whose lanes leave a walkers' street whole: other walkers' streets, service roads, block paving
	# the same lanes precomputed for the hot lookups (in_lane, merged_height), SP floats each:
	# ax az dx dz 1/len² ha hb half id hmin hmax
	const SP := 11
	var sp := PackedFloat32Array()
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
			if compact < 0.08 or (compact < 0.15 and wid < 5.0):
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

	func merged_height(q: Vector2, y: float, owner: int, list = null) -> float:
		var best := y
		var cell = list if list != null else car_grid.get(Vector2i(floori(q.x / 20.0), floori(q.y / 20.0)))
		if cell == null:
			return y
		var fo := float(owner)
		for si in cell:
			var o: int = si * SP
			if sp[o + 8] == fo:
				continue
			# quick reject on height: every point of this stretch is above y, or far below it
			if sp[o + 9] + 0.04 >= y - 0.01 or sp[o + 10] + 0.04 < y - 2.5:
				continue
			var px := q.x - sp[o]
			var pz := q.y - sp[o + 1]
			var dx := sp[o + 2]
			var dz := sp[o + 3]
			var t := clampf((px * dx + pz * dz) * sp[o + 4], 0.0, 1.0)
			var ex := px - dx * t
			var ez := pz - dz * t
			var r2 := ex * ex + ez * ez
			var half := sp[o + 7]
			if r2 > (half + BLEND) * (half + BLEND):
				continue
			var h := lerpf(sp[o + 5], sp[o + 6], t) + 0.04
			if h >= y - 0.01 or h < y - 2.5:
				continue
			var f := 0.0
			if r2 > half * half:
				f = smoothstep(0.0, 1.0, (sqrt(r2) - half) / BLEND)
			best = minf(best, lerpf(h, y, f))
		return best

	## Re-emit a driving-surface triangle in small pieces, each corner eased to meet lower crossing roads.
	## Split only where the eased surface bends: a piece whose edge midpoints and centre lie within 1 cm of
	## the flat plane through its corners is kept whole. Corner heights (ha, hb, hc) come from the parent.
	func merge_tri(a: Vector3, b: Vector3, c: Vector3, owner: int, out: PackedVector3Array, depth := 0, cl = null,
			ha := NAN, hb := NAN, hc := NAN) -> void:
		if is_nan(ha):
			ha = merged_height(Vector2(a.x, a.z), a.y, owner, cl)
			hb = merged_height(Vector2(b.x, b.z), b.y, owner, cl)
			hc = merged_height(Vector2(c.x, c.z), c.y, owner, cl)
		var longest := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
		if longest > 1.6 and depth < 6:
			var ab := (a + b) * 0.5
			var bc := (b + c) * 0.5
			var ca := (c + a) * 0.5
			var m := (a + b + c) / 3.0
			var hab := merged_height(Vector2(ab.x, ab.z), ab.y, owner, cl)
			var hbc := merged_height(Vector2(bc.x, bc.z), bc.y, owner, cl)
			var hca := merged_height(Vector2(ca.x, ca.z), ca.y, owner, cl)
			var hm := merged_height(Vector2(m.x, m.z), m.y, owner, cl)
			if absf(hab - (ha + hb) * 0.5) > 0.01 or absf(hbc - (hb + hc) * 0.5) > 0.01 or absf(hca - (hc + ha) * 0.5) > 0.01 \
					or absf(hm - (ha + hb + hc) / 3.0) > 0.01:
				merge_tri(a, ab, ca, owner, out, depth + 1, cl, ha, hab, hca)
				merge_tri(ab, b, bc, owner, out, depth + 1, cl, hab, hb, hbc)
				merge_tri(ca, bc, c, owner, out, depth + 1, cl, hca, hbc, hc)
				merge_tri(ab, bc, ca, owner, out, depth + 1, cl, hab, hbc, hca)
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
			_fit(fl.v[ti * 3], fl.v[ti * 3 + 1], fl.v[ti * 3 + 2], fl.c[ti * 3], owner, cut, fl.y, ov, oc, 0)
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

	func _fit(a: Vector3, b: Vector3, c: Vector3, col: Color, owner: int, cut: bool, ly: float, ov: PackedVector3Array, oc: PackedColorArray, depth: int) -> void:
		var longest := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
		if longest > 8.0 and depth < 4:
			var ab := (a + b) * 0.5
			var bc := (b + c) * 0.5
			var ca := (c + a) * 0.5
			_fit(a, ab, ca, col, owner, cut, ly, ov, oc, depth + 1)
			_fit(ab, b, bc, col, owner, cut, ly, ov, oc, depth + 1)
			_fit(ca, bc, c, col, owner, cut, ly, ov, oc, depth + 1)
			_fit(ab, bc, ca, col, owner, cut, ly, ov, oc, depth + 1)
			return
		# only the few other roads that can reach this triangle are tested; with none it stays as it is
		var cl := cands(a, b, c, -ly, owner, BLEND)
		var touched := false
		for v in ([] if cl.is_empty() else [a, b, c, (a + b + c) / 3.0, (a + b) * 0.5, (b + c) * 0.5, (c + a) * 0.5]):
			var q := Vector2(v.x, v.z)
			var y0: float = v.y - ly
			if (cut and in_lane(q, y0, 3.0, 3.0, 0.0, owner, cl)) or merged_height(q, y0 + 0.04, owner, cl) < y0 + 0.035:
				touched = true
				break
		if not touched:
			ov.append(a); ov.append(b); ov.append(c)
			oc.append(col); oc.append(col); oc.append(col)
			return
		_fit_fine(a, b, c, _samp(a, owner, cut, ly, cl), _samp(b, owner, cut, ly, cl), _samp(c, owner, cut, ly, cl), col, owner, cut, ly, ov, oc, 0, cl)

	## One point of a layer: x is its fitted height, y is 1 when it lies inside another road's lane.
	func _samp(v: Vector3, owner: int, cut: bool, ly: float, cl) -> Vector2:
		var y0: float = v.y - ly
		var q := Vector2(v.x, v.z)
		var ins := 1.0 if cut and in_lane(q, y0, 3.0, 3.0, 0.0, owner, cl) else 0.0
		return Vector2(merged_height(q, y0 + 0.04, owner, cl) - 0.04 + ly, ins)

	## Corners arrive already sampled (ra, rb, rc), so each step samples only its edge midpoints and centre.
	func _fit_fine(a: Vector3, b: Vector3, c: Vector3, ra: Vector2, rb: Vector2, rc: Vector2, col: Color, owner: int, cut: bool, ly: float, ov: PackedVector3Array, oc: PackedColorArray, depth: int, cl = null) -> void:
		var longest := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
		if longest > 1.2 and depth < 5:
			var ab := (a + b) * 0.5
			var bc := (b + c) * 0.5
			var ca := (c + a) * 0.5
			# split only where it matters: a triangle wholly inside another road's lane goes, and one wholly
			# clear of lanes whose fitted heights are a flat plane stays whole
			var rab := _samp(ab, owner, cut, ly, cl)
			var rbc := _samp(bc, owner, cut, ly, cl)
			var rca := _samp(ca, owner, cut, ly, cl)
			var rm := _samp((a + b + c) / 3.0, owner, cut, ly, cl)
			var inside := int(ra.y + rb.y + rc.y + rab.y + rbc.y + rca.y + rm.y)
			if inside == 7:
				return
			if inside == 0 and absf(rab.x - (ra.x + rb.x) * 0.5) < 0.02 and absf(rbc.x - (rb.x + rc.x) * 0.5) < 0.02 \
					and absf(rca.x - (rc.x + ra.x) * 0.5) < 0.02 and absf(rm.x - (ra.x + rb.x + rc.x) / 3.0) < 0.02:
				ov.append(Vector3(a.x, ra.x, a.z)); ov.append(Vector3(b.x, rb.x, b.z)); ov.append(Vector3(c.x, rc.x, c.z))
				oc.append(col); oc.append(col); oc.append(col)
				return
			_fit_fine(a, ab, ca, ra, rab, rca, col, owner, cut, ly, ov, oc, depth + 1, cl)
			_fit_fine(ab, b, bc, rab, rb, rbc, col, owner, cut, ly, ov, oc, depth + 1, cl)
			_fit_fine(ca, bc, c, rca, rbc, rc, col, owner, cut, ly, ov, oc, depth + 1, cl)
			_fit_fine(ab, bc, ca, rab, rbc, rca, col, owner, cut, ly, ov, oc, depth + 1, cl)
			return
		if cut:
			# a piece with one or two corners in another road's lane is cut along the lane's edge (2.0.1: it
			# used to stay or go whole by its centre, which left pavements and footways with a saw-tooth edge
			# of 1 m triangles at every junction, and odd triangles of pavement out on the tarmac)
			var n_in := int(ra.y + rb.y + rc.y)
			if n_in == 1 or n_in == 2:
				_fit_clip([a, b, c], [ra, rb, rc], n_in == 1, col, owner, ly, ov, oc, cl)
				return
		var m := (a + b + c) / 3.0
		if cut and in_lane(Vector2(m.x, m.z), m.y - ly, 3.0, 3.0, 0.0, owner, cl):
			return
		ov.append(Vector3(a.x, ra.x, a.z)); ov.append(Vector3(b.x, rb.x, b.z)); ov.append(Vector3(c.x, rc.x, c.z))
		oc.append(col); oc.append(col); oc.append(col)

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
	func _lane_edge(pa: Vector3, pb: Vector3, a_in: bool, owner: int, ly: float, cl) -> Vector3:
		var t_out := 1.0 if a_in else 0.0
		var t_in := 0.0 if a_in else 1.0
		for it in 5:
			var tm := (t_out + t_in) * 0.5
			var m := pa.lerp(pb, tm)
			if in_lane(Vector2(m.x, m.z), m.y - ly, 3.0, 3.0, 0.0, owner, cl):
				t_in = tm
			else:
				t_out = tm
		return pa.lerp(pb, t_out)

	func overlaps_lower(a: Vector3, b: Vector3, c: Vector3, owner: int, cl = null) -> bool:
		for v in [a, b, c, (a + b + c) / 3.0, (a + b) * 0.5, (b + c) * 0.5, (c + a) * 0.5]:
			if merged_height(Vector2(v.x, v.z), v.y, owner, cl) < v.y - 0.005:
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
		var n := colli.v.size() / 3
		for i in n:
			var a := colli.v[i * 3]
			var b := colli.v[i * 3 + 1]
			var c := colli.v[i * 3 + 2]
			var nrm := (b - a).cross(c - a).normalized()
			var owner := colli_car[i] - 1 if i < colli_car.size() else -1
			var car_floor := owner >= 0 and absf(nrm.y) > 0.7
			var drop := false
			# only the roads that can reach this face are tested; with none it is kept as it is
			var cl := cands(a, b, c, 0.0, owner if car_floor else -1, BLEND)
			if cl.is_empty():
				keep.append(a); keep.append(b); keep.append(c)
				continue
			if car_floor:
				# where this road's surface lies over a lower crossing road (a level street across a hill),
				# ease it down to meet that road so it leaves no ledge
				if overlaps_lower(a, b, c, owner, cl):
					merge_tri(a, b, c, owner, keep, 0, cl)
					continue
			else:
				# sample the face: corners, edge midpoints, centre and a few inner points
				for w in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0.5, 0.5, 0), Vector3(0, 0.5, 0.5), Vector3(0.5, 0, 0.5),
						Vector3(0.34, 0.33, 0.33), Vector3(0.7, 0.15, 0.15), Vector3(0.15, 0.7, 0.15), Vector3(0.15, 0.15, 0.7)]:
					var q: Vector3 = a * w.x + b * w.y + c * w.z
					if in_lane(Vector2(q.x, q.z), q.y, -0.12, 3.2, 0.55, -1, cl):
						drop = true
						break
			if not drop:
				keep.append(a); keep.append(b); keep.append(c)
		colli.v = keep
		# and the same for what is drawn: embankment grass, verges, retaining walls, abutments and footbridge
		# parapets of one way that stand on another road's carriageway (where a raised or sunken road meets a
		# junction, or a footway mapped along a bridge lies over the road deck) are cut away there
		_clear_lanes(conc)
		_clear_lanes(earth)

	## Drop the parts of a structure surface that stand on or poke up through a car road's carriageway (its
	## own road's too, on the inside of a bend): anything over the road surface (from just under it, as coplanar
	## grass would fight it) on a face that starts less than 3 m over the road, so a wall standing in the road
	## goes from its foot to its top while a deck or parapet passing well over the road stays. Faces touching a
	## lane are split down to about half a metre, so a slope or wall keeps everything that stands clear of it.
	func _clear_lanes(s: Solid) -> void:
		if car_segs.is_empty() or s.v.is_empty():
			return
		var ov := PackedVector3Array()
		var on := PackedVector3Array()
		var oc := PackedColorArray()
		for i in s.v.size() / 3:
			var a := s.v[i * 3]
			var b := s.v[i * 3 + 1]
			var c := s.v[i * 3 + 2]
			var cl := cands(a, b, c, 0.0, -1, 0.0)
			var n0 := ov.size()
			if cl.is_empty():
				ov.append(a); ov.append(b); ov.append(c)
			else:
				_clear_tri(a, b, c, minf(a.y, minf(b.y, c.y)), cl, ov, 0)
			for k in range(n0, ov.size(), 3):
				on.append(s.n[i * 3]); on.append(s.n[i * 3]); on.append(s.n[i * 3])
				oc.append(s.c[i * 3]); oc.append(s.c[i * 3]); oc.append(s.c[i * 3])
		s.v = ov
		s.n = on
		s.c = oc

	## True if p lies over a car lane (0.4 m in from its edge), no lower than 2 cm under the road surface,
	## on a face whose foot `base` is less than 3 m over that surface.
	func _on_lane(p: Vector3, base: float, cl) -> bool:
		for si in cl:
			var o: int = si * SP
			if p.y <= sp[o + 9] - 0.02 or base >= sp[o + 10] + 3.0:
				continue
			var reach := sp[o + 7] - 0.4
			if reach <= 0.0:
				continue
			var px := p.x - sp[o]
			var pz := p.z - sp[o + 1]
			var t := clampf((px * sp[o + 2] + pz * sp[o + 3]) * sp[o + 4], 0.0, 1.0)
			var ex := px - sp[o + 2] * t
			var ez := pz - sp[o + 3] * t
			if ex * ex + ez * ez > reach * reach:
				continue
			var h := lerpf(sp[o + 5], sp[o + 6], t)
			if p.y > h - 0.02 and base < h + 3.0:
				return true
		return false

	## True if some lane's carriageway (0.4 m in from its edge) crosses the face's outline in plan, at a height
	## where it would count (the face reaches above the surface and starts less than 3 m over it).
	## `inset`: how much further in from that edge the outline must reach to count.
	func _touches(a: Vector3, b: Vector3, c: Vector3, base: float, cl, inset := 0.0) -> bool:
		var top := maxf(a.y, maxf(b.y, c.y))
		var tri := PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)])
		for si in cl:
			var o: int = si * SP
			if top <= sp[o + 9] - 0.02 or base >= sp[o + 10] + 3.0:
				continue
			var reach := sp[o + 7] - 0.4 - inset
			if reach <= 0.0:
				continue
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
	func _clear_tri(a: Vector3, b: Vector3, c: Vector3, base: float, cl, out: PackedVector3Array, depth: int) -> bool:
		var m := (a + b + c) / 3.0
		var hits := 0
		for p in [a, b, c, m, (a + b) * 0.5, (b + c) * 0.5, (c + a) * 0.5]:
			if _on_lane(p, base, cl):
				hits += 1
		var longest := maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
		# a lane can pass between the sample points of a big face: look closer before keeping it whole. A smaller
		# one (a wall whose foot corner is under the road and whose top is clear of it) is looked at only where
		# the lane reaches well into it
		if hits == 0 and (longest < 0.8 or depth >= 7 or not _touches(a, b, c, base, cl, 0.0 if longest >= 2.5 else 0.35)):
			out.append(a); out.append(b); out.append(c)
			return true
		# a small piece touching the road at all goes (one under the surface is hidden by it anyway)
		if hits == 7 or longest < 0.8 or depth >= 7:
			return false
		var n0 := out.size()
		var ab := (a + b) * 0.5
		var bc := (b + c) * 0.5
		var ca := (c + a) * 0.5
		var whole := _clear_tri(a, ab, ca, base, cl, out, depth + 1)
		whole = _clear_tri(ab, b, bc, base, cl, out, depth + 1) and whole
		whole = _clear_tri(ca, bc, c, base, cl, out, depth + 1) and whole
		whole = _clear_tri(ab, bc, ca, base, cl, out, depth + 1) and whole
		if whole:
			# nothing of it went: keep the face as it was
			out.resize(n0)
			out.append(a); out.append(b); out.append(c)
		return whole
	func quad(s: Solid, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nn: Vector3, col: Color, solid := false) -> void:
		s.tri(a, b, c, nn, col)
		s.tri(a, c, d, nn, col)
		if solid:
			ctri(a, b, c)
			ctri(a, c, d)

	## the driving surface, for physics: the car rides on the road itself, not the terrain under it
	func road_collision(p: PackedVector2Array, hts: PackedFloat32Array, w: float) -> void:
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
				ctri(V(p[i], hts[i] + 0.04), V(p[i] + o0, TileBuilder.prof(p, hts, i, o0.dot(dir)) + 0.04), V(p[i] + o1, TileBuilder.prof(p, hts, i, o1.dot(dir)) + 0.04))

	func structure(p: PackedVector2Array, hts: PackedFloat32Array, w: float, bridge: bool, tunnel: bool, ps: bool, pe: bool) -> void:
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
						lamps.append(Vector3(q.x, lerpf(ha, hb, t) + TOP - 0.5, q.y))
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
				quad(conc, V(a + w2, ga), V(b + w2, gb), V(b + w2, hb + 0.9), V(a + w2, ha + 0.9), n_out, wall_col, true)
				quad(conc, V(a + e, ha + 0.9), V(b + e, hb + 0.9), V(b + w2, hb + 0.9), V(a + w2, ha + 0.9), Vector3.UP, concrete)
				quad(conc, V(a + e, ha), V(b + e, hb), V(b + e, hb + 0.9), V(a + e, ha + 0.9), -n_out, wall_col, true)
				continue
			if maxf(ra, rb) > 0.8:
				_note_bank(PackedVector2Array([a + o, b + o, b + eb, a + ea]))
			quad(earth, V(a + e, ha), V(b + e, hb), V(b + eb, minf(G(b + eb), hb) - 0.3), V(a + ea, minf(G(a + ea), ha) - 0.3), slope, grass)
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
		cuts.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, half + 1.15]))
		below.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, half + 1.0]))

	func _tube(a: Vector2, b: Vector2, ha: float, hb: float, nr: Vector2, half: float) -> void:
		var hw := half + 0.9
		for s in [-1.0, 1.0]:
			var e: Vector2 = nr * s * hw
			var o: Vector2 = nr * s * half
			var n_in := Vector3(-nr.x * s, 0.0, -nr.y * s)
			quad(tube, V(a + e, ha), V(b + e, hb), V(b + e, hb + TOP), V(a + e, ha + TOP), n_in, lining, true)
			# raised service walkway along each wall
			quad(tube, V(a + o, ha + 0.25), V(b + o, hb + 0.25), V(b + e, hb + 0.25), V(a + e, ha + 0.25), Vector3.UP, dark, true)
			quad(tube, V(a + o, ha), V(b + o, hb), V(b + o, hb + 0.25), V(a + o, ha + 0.25), n_in, dark, true)
			# light strip
			var l0: Vector2 = nr * s * (half * 0.55)
			var l1: Vector2 = nr * s * (half * 0.55 + 0.3)
			quad(glow, V(a + l0, ha + TOP - 0.03), V(b + l0, hb + TOP - 0.03), V(b + l1, hb + TOP - 0.03), V(a + l1, ha + TOP - 0.03), Vector3.DOWN, Color.WHITE)
		var c := nr * hw
		quad(tube, V(a + c, ha + TOP), V(b + c, hb + TOP), V(b - c, hb + TOP), V(a - c, ha + TOP), Vector3.DOWN, roof, true)
		below.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, hw + 0.5]))

	## headwall over a tunnel mouth, facing out along `out`
	func _portal(c: Vector2, out: Vector2, h: float, half: float) -> void:
		var nr := Vector2(-out.y, out.x) * (half + 1.5)
		var n3 := Vector3(out.x, 0.0, out.y)
		var top := maxf(G(c) + 1.2, h + TOP)
		quad(conc, V(c + nr, h + TOP), V(c - nr, h + TOP), V(c - nr, top), V(c + nr, top), n3, concrete, true)
		quad(conc, V(c + nr, h + TOP), V(c - nr, h + TOP), V(c - nr, top), V(c + nr, top), -n3, concrete)
		quad(conc, V(c + nr, h + TOP - 0.6), V(c - nr, h + TOP - 0.6), V(c - nr, h + TOP), V(c + nr, h + TOP), n3, dark)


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
## railway bridges, lo, hi, indices of the footbridges]. Read once and kept (the tiles around ask again);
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
		for cx in range(floori(w.lo.x / BX_CELL), floori(w.hi.x / BX_CELL) + 1):
			for cz in range(floori(w.lo.y / BX_CELL), floori(w.hi.y / BX_CELL) + 1):
				var ck := Vector2i(cx, cz)
				if not grid.has(ck):
					grid[ck] = PackedInt32Array()
				grid[ck].append(wi)
	var rec: Array = [ways, grid, bridges, lo, hi, foot]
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
	var out := {"fix": {}, "seam": {}}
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
	if t.get("ref","")=="A2" and t.get("name","") in ["New Road","New Road Avenue"] and not is_bridge:
		w = 4.6 if lanes==1 else (10.5 if lanes==3 else 7.8)
	return w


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
				road_mask.append([PackedVector2Array([Vector2(extra[j],extra[j+1]),Vector2(extra[j+2],extra[j+3])]),extra[j+6]*2.0])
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
			if not ROAD.has(hw):
				if FOOT.has(hw):
					flats[L_FOOT].ribbon(p, FOOT[hw], foot, false, hts, true)
					if not is_bridge and not is_tunnel:
						verge_lines.append(VergeLine.make(p, hts, FOOT[hw] * 0.5, FOOT[hw] * 0.5, FOOT[hw] * 0.5, LAYER_Y[L_FOOT], LAYER_Y[L_FOOT], false, true, t.get("name", hw)))
					# a footway belongs to no car road: its decks, slopes and walls give way to every carriageway
					var keep_id := works.owner_id
					works.owner_id = -1
					works.structure(p, hts, FOOT[hw], is_bridge, false, false, false)
					works.owner_id = keep_id
					if is_bridge:
						works.road_collision(p, hts, FOOT[hw])
				continue
			ease_grade(p,hts)
			if lift != null:
				hts = lift
			var st: Array = ROAD[hw]
			works.owner_id += 1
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
			if not is_bridge and not is_tunnel and (a2 or portal_road or not SURFACE.has(t.get("surface", ""))): road_mask.append([p,w])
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
				flats[L_PAVE].verge(p,w,hts,pave,kerb,0.1,a2 and oneway)
				deck_w = w + 4.0
				has_pave = true
			var old_town:bool=t.get("name","")=="High Street" and p[0].x < -1540 and p[0].x > -1950 and t.get("surface","")=="paving_stones"
			var luton:bool=t.get("name","")=="Luton High Street"
			if old_town or luton:
				walks.append([p,hts,w,luton])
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
				var ly: float = LAYER_Y[L_MAJOR if st[2] else L_MINOR]
				var o_l := w * 0.5 + (2.0 if has_pave else 0.0)
				var o_r := w * 0.5 + (2.0 if has_pave and not (a2 and oneway) else 0.0)
				var masked: bool = a2 or portal_road or not SURFACE.has(t.get("surface", ""))
				verge_lines.append(VergeLine.make(p, hts, w * 0.5, o_l, o_r, ly, 0.1 + LAYER_Y[L_PAVE] if has_pave else ly, masked, false, t.get("name", hw)))
			if raised:
				works.owner_car = true
				works.add_car_line(p, hts, w * 0.5)
				works.road_collision(p, hts, deck_w)
				works.owner_car = false
				works.structure(p, hts, deck_w, is_bridge, is_tunnel, t.has("_ps"), t.has("_pe"))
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
	for fl_i in [[L_PAVE, true, "pavements"], [L_FOOT, true, "footways"], [L_MINOR, false, "minor roads"], [L_MAJOR, false, "major roads"]]:
		var n0: int = flats[fl_i[0]].v.size() / 3
		works.fit_flat(flats[fl_i[0]], fl_i[1])
		tm["fit " + fl_i[2]] = "%d ms, %d to %d triangles" % [Time.get_ticks_msec() - tl, n0, flats[fl_i[0]].v.size() / 3]
		tl = Time.get_ticks_msec()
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
						_building(closed, pb[1], walls, roofs, bgrid, detail, grid, segs)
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
				_building(closed, pb[1], walls, roofs, bgrid, detail, grid, segs)
			_span(bspans, pb[0], walls, roofs, w0, r0)
			continue
		_building(pb[0], pb[1], walls, roofs, bgrid,detail, grid, segs)
		_span(bspans, pb[0], walls, roofs, w0, r0)
		if pb[1].has("_site"):
			var wall := float(pb[1].get("_hw","0"))*0.1
			var rise := maxf(0.0,float(pb[1].get("_hr","0"))*0.1-wall)
			landmarks.append([pb[1]._site,pb[0],float(pb[1].get("_g","0"))*0.1,wall+minf(rise,3)*0.5,rise])
	_dress(dress, flats[L_MARK], detail, grid, segs, roads, bgrid, white, parked, parkcol, true)
	_forecourts(pending_buildings, detail, grid, segs, roads, bgrid, pave)
	_strood_crossings(feats, detail, segs, roads)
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
		if not works.in_lane(at,lidar_trees[j+3],2.5,2.5,-0.25):
			trees.append_array(lidar_trees.slice(j,j+5))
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
			trees.append_array(PackedFloat32Array([q.x, q.y, hs(sd), Terrain.height(q.x, q.y), 0.0]))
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
			var gq := Terrain.height(q.x, q.y)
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
			var gh := Terrain.height(q.x, q.y)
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
	for walk in walks: _street(detail,walk,grid,segs,roads,bgrid)
	var signs := _signs(named_shops, grid, segs)
	for fl in flats:
		layers.append([fl.v, fl.c])
	var ground := {}
	var ij := key.split("_")
	if ij.size() == 2 and ij[0].is_valid_int() and Terrain.available():
		ground = _ground(int(ij[0]), int(ij[1]), verge_lines)
		tm["ground"] = Time.get_ticks_msec() - tl
		tl = Time.get_ticks_msec()
		if not ground.is_empty() and not (road_mask.is_empty() and (ground["paved"] as PackedInt32Array).is_empty()):
			ground["asphalt"]=_asphalt_mask(road_mask,Vector2(int(ij[0]),int(ij[1]))*1000.0,ground["paved"])
	tm["asphalt mask"] = Time.get_ticks_msec() - tl
	return {"build_ms": tm, "detail":[detail.v,detail.n,detail.c],"ground": ground,"layers": layers, "walls": [walls.v, walls.n, walls.c, walls.uv], "roofs": [roofs.v, roofs.n, roofs.c], "bspans": bspans,
		"trees": trees, "segs": segs, "roads": roads, "grid": grid, "signs": signs, "landmarks": landmarks,
		"conc": [works.conc.v, works.conc.n, works.conc.c], "earth": [works.earth.v, works.earth.n, works.earth.c],
		"tube": [works.tube.v, works.tube.n, works.tube.c], "glow": [works.glow.v, works.glow.n, works.glow.c],
		"gwalls": [gwalls.v, gwalls.n, gwalls.c, gwalls.uv], "groofs": [groofs.v, groofs.n, groofs.c], "parked": parked, "parkcol": parkcol.v, "col": works.colli.v, "cuts": works.cuts, "below": works.below, "lamps": works.lamps, "heads": detail.heads, "houses": houses,
		"verge": verge_lines}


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


static func _building(p: PackedVector2Array, t: Dictionary, walls: Solid, roofs: Solid, bgrid: Dictionary,detail:Solid, grid: Dictionary, segs: PackedFloat32Array) -> void:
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
		_house_front(ring, y0, H, rise if rise > 0.0 else 2.2, id, detail, grid, segs)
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
static func _house_front(ring: PackedVector2Array, y0: float, H: float, rise: float, id: float, detail: Solid, grid: Dictionary, segs: PackedFloat32Array) -> void:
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
	var g := maxf(y0 - 0.4, minf(Terrain.height(at.x + out.x * 0.5, at.y + out.y * 0.5), y0 + 0.5))
	detail.block(at + out * 0.03, axis, g, 1.16, 2.3, 0.08, lin("#e9e6dd"))
	detail.block(at + out * 0.07, axis, g + 0.12, 0.9, 2.02, 0.08, lin(DOORS[int(hs(id + 6.0) * DOORS.size()) % DOORS.size()]))
	detail.block(at + out * 0.3, axis, g - 0.3, 1.3, 0.42, 0.55, lin("#9c978c"))


const RANK := {"motorway": 6, "trunk": 5, "primary": 4, "secondary": 3, "tertiary": 2, "motorway_link": 5,
	"trunk_link": 4, "primary_link": 3, "secondary_link": 2, "tertiary_link": 1, "service": 0, "track": 0, "pedestrian": 0}

## Dressing every road gets: give-way lines where it ends on a bigger road or a roundabout,
## and lamp columns along roads that have pavements.
static func _dress(dress: Array, marks: Flat, mesh: Solid, grid: Dictionary, segs: PackedFloat32Array, roads: Array, bgrid: Dictionary, white: Color, parked: PackedFloat32Array, parkcol: Solid, props := false) -> void:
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
			_garden_fronts(mesh, p, w, grid, segs, bgrid)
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

static func _garden_fronts(mesh: Solid, p: PackedVector2Array, w: float, grid: Dictionary, segs: PackedFloat32Array, bgrid: Dictionary) -> void:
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
				var g := Terrain.height(q.x, q.y)
				var col := lin(st[0]) * (0.9 + hs(q.y * 0.3) * 0.2)
				col.a = 1.0
				mesh.block(q + normal * float(st[2]) * 0.5, axis, g - 0.2, 2.02, float(st[1]) + 0.2, float(st[2]), col)
				if style == 2 or style == 3:
					mesh.block(q + normal * float(st[2]) * 0.5, axis, g + float(st[1]), 2.06, 0.07, float(st[2]) + 0.08, lin("#b8b0a0"))
			dist += length


static func _street(mesh:Solid,walk:Array,grid:Dictionary,segs:PackedFloat32Array,roads:Array,bgrid:Dictionary) -> void:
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
		for side in [-1,1]:
			var mid:Vector2=(a+b)*0.5+normal*side*(half+0.08)
			var height:float=(heights[j-1]+heights[j])*0.5
			if absf(heights[j-1]-heights[j])<0.22:
				mesh.block(mid,axis,height-0.07,length,0.18,0.15,lin("#999489"))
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
			var h:=Terrain.height(q.x,q.y)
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
static func _signs(shops: Array, grid: Dictionary, segs: PackedFloat32Array) -> Array:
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
		var street_level:=clampf(Terrain.height(m.x,m.y),y0-0.15,y0+1.35)
		var pos := Vector3(m.x + nrm.x * 0.19, street_level + 2.82, m.y + nrm.y * 0.19)
		out.append([pos, Vector3(nrm.x, 0.0, nrm.y), String(t["name"]), a.distance_to(b)])
	return out


## Old high streets (Rochester, Strood, Luton): the paving runs from the kerb to the shop doors. The map's
## pavement is a 2 m strip beside each road, so any gap between it and a shopfront is filled with the same
## paving, wall by wall, up to 9 m deep, never across another building.
static func _roch_hs(q: Vector2) -> bool:
	return q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(-1908, -148), Vector2(-1570, 448))) < 65.0

static func _forecourts(pending: Array, mesh: Solid, grid: Dictionary, segs: PackedFloat32Array, roads: Array, bgrid: Dictionary, pave: Color) -> void:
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
			var top := Terrain.height(edge.x, edge.y) + 0.1
			mesh.block(mid + out * (gap * 0.5 + 0.05), axis, top - 0.45, L, 0.45, gap + 0.1, pave)


## Distance from q to the nearest road's edge (its centre line less half its width).
## Strood's main roads: a signal crossing wherever a mapped footway crosses them (the map keeps no crossing
## tags here). White studs across, zig-zags along both kerbs, buff tactile paving and a signal pole at each
## end (Street View, Sept 2026; Gemini: the gyratory has signalised crossings with zig-zags and tactile paving).
static func _strood_crossings(feats: Array, mesh: Solid, segs: PackedFloat32Array, roads: Array) -> void:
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
					var fh := Terrain.height(foot.x, foot.y) + 0.14
					mesh.block(foot, nr, maxf(fh, h + 0.1), 2.6, 0.02, 1.2, tactile)
					var pp := q + nr * e * (half + 0.6) + ax * 1.7
					var ph := maxf(Terrain.height(pp.x, pp.y), h)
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
static func _asphalt_mask(lines:Array,origin:Vector2,paved:=PackedInt32Array()) -> Image:
	var img:=Image.create(2000,2000,false,Image.FORMAT_LA8)
	if not paved.is_empty():
		var px:=2000/int(Terrain.info.get("land_n",500))
		img.fill(Color(0,0,0,1))
		for k in range(0,paved.size(),3):
			img.fill_rect(Rect2i(paved[k+1]*px,paved[k]*px,(paved[k+2]-paved[k+1])*px,px),Color(0,0,0,0))
	var stamps:={}
	for line in lines:
		var points:PackedVector2Array=line[0]
		# the full half width and 5 cm over (the image counts half metres): an inset at each kerb left a strip of
		# ground between two ways that meet side by side at a junction, standing up through the tarmac as a
		# jagged line of grass wherever the ground there is higher than the road
		var radius:float=float(line[1])+0.1
		if radius<1.0: continue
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
			if maxf(a.x,b.x)< -ri or maxf(a.y,b.y)< -ri or minf(a.x,b.x)>2000+ri or minf(a.y,b.y)>2000+ri: continue
			var n:=maxi(1,ceili(a.distance_to(b)/maxf(radius*0.5,1.0)))
			for k in n+1:
				var c:=a.lerp(b,float(k)/n)
				if c.x< -ri or c.y< -ri or c.x>2000+ri or c.y>2000+ri: continue
				img.blend_rect(stamp,rect,Vector2i(roundi(c.x)-ri,roundi(c.y)-ri))
	if paved.is_empty():
		img.convert(Image.FORMAT_R8)
	return img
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


static func _ground(i: int, j: int, lines: Array = []) -> Dictionary:
	# the ground fitted to the road and footway edges (owner's request 4): vertices near each edge take its height,
	# and a stitching strip along each edge closes what a 5 m grid cannot follow
	var h := Terrain.tile(i, j)
	if h.is_empty():
		return {}
	if not fit_verges:
		lines = []
	if not lines.is_empty():
		h = _fit_ground(i, j, lines, h)
	var near := Terrain.mesh_from(h, i, j, 1)
	if near.is_empty():
		return {}
	if not lines.is_empty():
		_verge_strips(h, i, j, lines, near)
	var mid := Terrain.mesh_from(h, i, j, 2)
	var far := Terrain.mesh_from(h, i, j, 8)
	var faces := Terrain.collision_from(h, i, j)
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
		var px := PackedByteArray()
		px.resize(ln * ln * 4)
		for k in ln * ln:
			var c := pal[raw[k]] if raw[k] < pal.size() else Color(0, 0, 0)
			px[k * 4] = int(c.r * 255.0)
			px[k * 4 + 1] = int(c.g * 255.0)
			px[k * 4 + 2] = int(c.b * 255.0)
			px[k * 4 + 3] = 0 if raw[k] == 0 else 255
		paved = _paved_centres(px, i, j, ln)
		img = Image.create_from_data(ln, ln, false, Image.FORMAT_RGBA8, px)
		img.generate_mipmaps()
	return {"near": near, "mid": mid, "far": far, "faces": faces, "land": img, "paved": paved}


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
## false: the raw survey ground, as before 2.0.0 (tools/road_terrain_check.gd --baseline)
static var fit_verges := true


## Where the lines' surfaces, embankments and cuttings reach, for asking whether a point lies on one.
class VergeIndex:
	const CELL := 10.0
	var lines: Array
	var kinds: Array = []
	var reach: Array = []
	var grid := {}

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
			if d < r + 0.02:
				return true
		return false

	## Every other stretch (as [line, stretch] pairs, leaving out the line's own neighbouring stretches) whose
	## surface, embankment or cutting comes within r of stretch si of line li.
	func candidates(li: int, si: int, r: float) -> PackedInt32Array:
		var out := PackedInt32Array()
		var l: VergeLine = lines[li]
		var a := l.p[si]
		var b := l.p[si + 1]
		var seen := {}
		for cx in range(floori((minf(a.x, b.x) - r) / CELL), floori((maxf(a.x, b.x) + r) / CELL) + 1):
			for cz in range(floori((minf(a.y, b.y) - r) / CELL), floori((maxf(a.y, b.y) + r) / CELL) + 1):
				var cell = grid.get(Vector2i(cx, cz))
				if cell == null:
					continue
				var c: PackedInt32Array = cell
				for k in range(0, c.size(), 2):
					var lj := c[k]
					var sj := c[k + 1]
					# the stretch itself, and its neighbours along the line: the strips of a bend overlap on the
					# inside under the surface, at the same heights
					if lj == li and absi(sj - si) <= 1:
						continue
					var key := lj * 65536 + sj
					if seen.has(key):
						continue
					seen[key] = true
					var o: VergeLine = lines[lj]
					var cp := Geometry2D.get_closest_points_between_segments(a, b, o.p[sj], o.p[sj + 1])
					if cp[0].distance_to(cp[1]) < r + float(reach[lj][sj]):
						out.append(lj)
						out.append(sj)
		return out

	## The pairs of cands whose surface, embankment or cutting comes within margin of the segment p..q.
	func candidates_ray(cands: PackedInt32Array, p: Vector2, q: Vector2, margin := 0.0) -> PackedInt32Array:
		var out := PackedInt32Array()
		var mid := (p + q) * 0.5
		var half_len := p.distance_to(q) * 0.5
		for k in range(0, cands.size(), 2):
			var lj := cands[k]
			var sj := cands[k + 1]
			var l: VergeLine = lines[lj]
			var a := l.p[sj]
			var ab := l.p[sj + 1] - a
			var r: float = reach[lj][sj]
			if kinds[lj][sj] == 0:
				r = maxf(r, l.half)
			# cheap reject on the ray's midpoint first
			var l2 := ab.length_squared()
			var t := 0.0 if l2 < 1e-6 else clampf((mid - a).dot(ab) / l2, 0.0, 1.0)
			var dm := (a + ab * t).distance_to(mid)
			if dm > r + half_len + margin + 0.03:
				continue
			var cp := Geometry2D.get_closest_points_between_segments(p, q, a, a + ab)
			if cp[0].distance_to(cp[1]) < r + margin + 0.03:
				out.append(lj)
				out.append(sj)
		return out

	## The pairs of cands that come within r of the band from a..b out to r along nrm (one side of a stretch).
	func candidates_side(cands: PackedInt32Array, a: Vector2, b: Vector2, nrm: Vector2, r: float) -> PackedInt32Array:
		var out := PackedInt32Array()
		var len := a.distance_to(b)
		var ax := (b - a) / maxf(len, 1e-4)
		for k in range(0, cands.size(), 2):
			var lj := cands[k]
			var sj := cands[k + 1]
			var l: VergeLine = lines[lj]
			var p := l.p[sj]
			var q := l.p[sj + 1]
			var rr: float = reach[lj][sj]
			if kinds[lj][sj] == 0:
				rr = maxf(rr, l.half)
			# the stretch's own reach on the near side of the band, measured across it
			var dp := (p - a).dot(nrm)
			var dq := (q - a).dot(nrm)
			if (dp < -rr and dq < -rr) or (dp > r + rr and dq > r + rr):
				continue
			var ap := (p - a).dot(ax)
			var aq := (q - a).dot(ax)
			if (ap < -rr and aq < -rr) or (ap > len + rr and aq > len + rr):
				continue
			out.append(lj)
			out.append(sj)
		return out

	## Nearest edge among cands to q, leaving out any that runs through origin along dir (the same edge carried on): x its distance (negative inside that surface), y the height of that surface's
	## edge there, z 1 when q lies in an embankment's or a cutting's reach instead, z 2 when the nearest edge is
	## line own's (another stretch of the asking line itself).
	func edge_in(cands: PackedInt32Array, q: Vector2, origin: Vector2, dir := Vector2.ZERO, own := -1) -> Vector3:
		var best := Vector3(INF, 0.0, 0.0)
		for k in range(0, cands.size(), 2):
			var lj := cands[k]
			var sj := cands[k + 1]
			var l: VergeLine = lines[lj]
			var a := l.p[sj]
			var ab := l.p[sj + 1] - a
			var l2 := ab.length_squared()
			var tr := 0.0 if l2 < 1e-6 else (q - a).dot(ab) / l2
			var t := clampf(tr, 0.0, 1.0)
			var d := (a + ab * t).distance_to(q)
			if kinds[lj][sj] != 0:
				if d < reach[lj][sj] + 0.02:
					return Vector3(-1.0, 0.0, 1.0)
				continue
			# past the square end of a line there is neither its surface nor an edge to meet (2.0.1: the ground
			# round a dead end, and inside the bend before a short last stretch, was taken for that stretch's)
			if (tr > 1.0 and sj == l.p.size() - 2) or (tr < 0.0 and sj == 0):
				continue
			var right := ab.cross(q - a) > 0.0
			var r := maxf(l.outer.y if right else l.outer.x, l.half)
			# an edge running through the origin (the same edge mapped twice, or a line folding back on itself) is
			# not another edge to meet
			var t0 := 0.0 if l2 < 1e-6 else clampf((origin - a).dot(ab) / l2, 0.0, 1.0)
			var dd := d - r
			if absf(ab.normalized().dot(dir)) > 0.9 and absf((a + ab * t0).distance_to(origin) - r) < 0.15:
				# not another edge to meet, though its surface still stops the strip
				if dd >= 0.0:
					continue
				dd = -1.0
			if dd < best.x:
				var oe: float = l.outer.y if right else l.outer.x
				best = Vector3(dd, lerpf(l.h[sj], l.h[sj + 1], t) + (l.y_out if oe > l.half + 0.01 else l.y_in), 2.0 if lj == own else 0.0)
		return best

	## How far q is from the nearest surface edge among cands (negative inside one), whatever runs through it;
	## -1 if any of them is an embankment or a cutting (their reach is not an edge to measure to).
	func clearance(cands: PackedInt32Array, q: Vector2) -> float:
		var best := INF
		for k in range(0, cands.size(), 2):
			var lj := cands[k]
			var sj := cands[k + 1]
			if kinds[lj][sj] != 0:
				return -1.0
			var l: VergeLine = lines[lj]
			var a := l.p[sj]
			var ab := l.p[sj + 1] - a
			var l2 := ab.length_squared()
			var t := 0.0 if l2 < 1e-6 else clampf((q - a).dot(ab) / l2, 0.0, 1.0)
			best = minf(best, (a + ab * t).distance_to(q) - maxf(l.outer.y if ab.cross(q - a) > 0.0 else l.outer.x, l.half))
		return best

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
			var lj := cands[k]
			if lj == li:
				continue
			var sj := cands[k + 1]
			var l: VergeLine = lines[lj]
			var a := l.p[sj]
			var b := l.p[sj + 1]
			var d := Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q)
			var r: float = reach[lj][sj]
			if kinds[lj][sj] == 0:
				r = maxf(l.outer.y if (b - a).cross(q - a) > 0.0 else l.outer.x, l.half)
				# the same edge carried on by another way (a street split into several ways): not over it
				if absf((b - a).normalized().dot(dir)) > 0.9 and absf(Geometry2D.get_closest_point_to_segment(origin, a, b).distance_to(origin) - r) < 0.15:
					continue
			if d < r + 0.02:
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


static func _fit_ground(i: int, j: int, lines: Array, h0: PackedFloat32Array) -> PackedFloat32Array:
	var n := Terrain.n
	var res := Terrain.res
	if h0.size() != n * n:
		return h0
	var ox := i * Terrain.TILE
	var oz := j * Terrain.TILE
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
	var lim := cap.duplicate()
	# a grid vertex up to this far beyond the level verge still has a share in the ground over the stitching
	# strip's band (it is a corner of a 5 m cell that reaches it): see lim below
	var lim_r := res * 1.4142 + VG_BAND
	for l: VergeLine in lines:
		var kk := l.kinds()
		var wide := maxf(l.outer.x, l.outer.y)
		var reach := wide + VG_FULL + VG_BLEND
		var y_edge_l := l.y_out if l.outer.x > l.half + 0.01 else l.y_in
		var y_edge_r := l.y_out if l.outer.y > l.half + 0.01 else l.y_in
		for s in l.p.size() - 1:
			if kk[s] != 0:
				continue
			var a := l.p[s]
			var b := l.p[s + 1]
			var d := b - a
			var l2 := d.length_squared()
			var gx0 := maxi(0, ceili((minf(a.x, b.x) - reach - ox) / res))
			var gx1 := mini(n - 1, floori((maxf(a.x, b.x) + reach - ox) / res))
			var gz0 := maxi(0, ceili((minf(a.y, b.y) - reach - oz) / res))
			var gz1 := mini(n - 1, floori((maxf(a.y, b.y) + reach - oz) / res))
			for gz in range(gz0, gz1 + 1):
				for gx in range(gx0, gx1 + 1):
					var q := Vector2(ox + gx * res, oz + gz * res)
					var t := 0.0 if l2 < 1e-6 else clampf((q - a).dot(d) / l2, 0.0, 1.0)
					var dist := q.distance_to(a + d * t)
					if dist >= reach:
						continue
					var right := d.cross(q - a) > 0.0
					var outer: float = l.outer.y if right else l.outer.x
					var hc := lerpf(l.h[s], l.h[s + 1], t)
					var k := gz * n + gx
					if dist <= outer:
						# under the surface: below it, never through it
						var under := hc + l.y_out - VG_DROP
						if dist <= l.half:
							under = hc - 0.05 if l.masked else hc + l.y_in - VG_DROP
						cap[k] = minf(cap[k], under)
						continue
					var edge := dist - outer
					var target := hc + (y_edge_r if right else y_edge_l) - VG_DROP
					if edge < lim_r:
						# the share this vertex can have in the ground over the band, at most, and so what it may
						# stand above the edge by without the ground there rising through the strip (2.0.1: vertices
						# just past the level verge, on a bank or lifted towards a higher road, did)
						# (not where the survey stands well above this edge, a bank: see VG_CORE_MAX)
						var share := 2.0 * (1.0 - (edge - VG_BAND) / (res * 1.4142))
						var top_k := target + (0.0 if share >= 1.0 else 0.03 / maxf(share, 0.02))
						if h0[k] - top_k <= VG_CORE_MAX:
							lim[k] = minf(lim[k], top_k)
					if edge <= VG_FULL:
						# the verge: level with the edge, and below every other edge it is also the verge of
						# (where two roads or a road and its footway lie at different heights the stitching strips
						# run from one to the other over it). An edge the ground there stands or falls well away
						# from (a bank, a drop to a lower street) is left out: the stitching strip runs down or up to
						# the ground from its band, and the vertex is free to meet a nearer level (2.0.1: one such
						# edge used to rule out every other, and the vertex then drifted towards roads further off)
						if absf(target - h0[k]) <= VG_CORE_MAX:
							core[k] = minf(core[k], target)
						continue
					var w := 1.0 - smoothstep(0.0, 1.0, clampf((edge - VG_FULL) / VG_BLEND, 0.0, 1.0))
					# ground far off the road's height there (a drop to the river, a wall) is left to fade back
					var delta := absf(target - h0[k])
					if delta > 4.0:
						w *= 1.0 - smoothstep(4.0, 6.0, delta)
					if w <= 1e-4:
						continue
					var w2 := w * w
					num[k] += target * w2
					den[k] += w2
					mw[k] = maxf(mw[k], w)
	var h := h0.duplicate()
	# the river and the sea: their banks keep the survey (a quay is the water's edge, not a verge)
	var land := Terrain.land(i, j)
	var ln := int(Terrain.info.get("land_n", 500))
	var lres := float(Terrain.info.get("land_res", 2.0))
	var water := (Terrain.info.get("classes", []) as Array).find("water") + 1
	for k in h.size():
		# the tile's outer rows are shared with the next tile, which fits them to its own roads only: they keep the
		# survey in both, or the two grids part at the seam (by up to 2.3 m before 21 Dec 2026)
		var gx := k % n
		var gz := k / n
		if gx == 0 or gz == 0 or gx == n - 1 or gz == n - 1:
			continue
		if water > 0 and land.size() == ln * ln:
			var lx := clampi(int((k % n) * res / lres), 0, ln - 1)
			var lz := clampi(int((k / n) * res / lres), 0, ln - 1)
			if land[lz * ln + lx] == water:
				# never raised; lowered where it would stand over a surface, a level verge or a strip's band
				h[k] = minf(minf(h0[k], cap[k]), minf(lim[k], core[k]))
				continue
		# the verge level with the edge
		if core[k] < INF:
			h[k] = core[k]
		elif den[k] > 1e-6:
			h[k] = lerpf(h0[k], num[k] / den[k], mw[k])
		# no higher than a nearby edge allows, and never through a surface
		h[k] = minf(h[k], minf(lim[k], cap[k]))
	return h


## Stitching strips along every outer edge: from just inside the edge at its height, level for VG_BAND metres,
## then down or up to the fitted ground over VG_SLOPE. Where another road or footway is met within that reach the
## strip stops at the midpoint between the two edges, at the height halfway between them, where that one's own
## strip meets it. They go into the near ground mesh itself (same material, same UVs), so the asphalt mask and the
## open cuttings cut them as they cut the ground.
static func _verge_strips(h: PackedFloat32Array, i: int, j: int, lines: Array, near: Array) -> void:
	var v: PackedVector3Array = near[0]
	var nr: PackedVector3Array = near[1]
	var uv: PackedVector2Array = near[2]
	var idx: PackedInt32Array = near[3]
	var rect := Rect2(i * Terrain.TILE, j * Terrain.TILE, Terrain.TILE, Terrain.TILE)
	var index := VergeIndex.new(lines)
	var reach_max := VG_BAND + VG_SLOPE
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
			var u := (b - a) / L
			# every stretch whose surface or works come near this one's verges, on either side
			# (as far as the corner of a wedge outside a bend reaches, which is further than the strip itself)
			var cands := index.candidates(li, s, (maxf(l.outer.x, l.outer.y) + reach_max) * 1.4143 + 0.5)
			for side: float in [-1.0, 1.0]:
				var outer: float = l.outer.x if side < 0.0 else l.outer.y
				var pav := outer > l.half + 0.01
				var y_edge := l.y_out if pav else l.y_in
				var nrm := Vector2(-u.y, u.x) * side
				var along_v := Vector2(nrm.y, -nrm.x)
				# the candidates on this side only
				var side_w := index.candidates_side(cands, a, b, nrm, outer + reach_max + 0.5)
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
						return _strip_station(h, i, j, index, side_c, li, s, l, y_edge, e0[0], e0[1], e0[2], along_v, e0[3], e0[4], rect)
					if t >= 1.0:
						return _strip_station(h, i, j, index, side_c, li, s, l, y_edge, e1[0], e1[1], e1[2], along_v, e1[3], e1[4], rect)
					var top := lerpf(l.h[s], l.h[s + 1], t) + y_edge
					if pav:
						# a pavement's edge runs straight from one mitred corner to the next, and the strip fans
						# from one corner's direction to the next's, so the strips of two stretches never lap
						return _strip_station(h, i, j, index, side_c, li, s, l, y_edge, (e0[0] as Vector2).lerp(e1[0], t), (e0[1] as Vector2).lerp(e1[1], t), (e0[2] as Vector2).lerp(e1[2], t), along_v, top, top, rect)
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
				if side_w.is_empty() and steps > 1:
					# nothing near but the line's own next stretch: the two ends do, unless the ground under the
					# strip's outer edge bends between them (where an end is cut short inside a bend, the stations
					# that follow the cut are found from the two ends, below)
					var g0 := a + nrm * (outer + reach_max)
					var g1 := b + nrm * (outer + reach_max)
					var gm := (g0 + g1) * 0.5
					if absf(Terrain.mesh_height(h, i, j, gm.x, gm.y) - (Terrain.mesh_height(h, i, j, g0.x, g0.y) + Terrain.mesh_height(h, i, j, g1.x, g1.y)) * 0.5) < 0.02:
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
				_strip_emit(seq, v, nr, uv, idx, h, i, j, side < 0.0)
	near[0] = v
	near[1] = nr
	near[2] = uv
	near[3] = idx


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
## height the level band keeps (NAN: the stretch's own profile beside the band's outer point).
static func _strip_station(h: PackedFloat32Array, i: int, j: int, index: VergeIndex, cands: PackedInt32Array, li: int, s: int, l: VergeLine, y_edge: float, p_in: Vector2, e: Vector2, d: Vector2, along: Vector2, top: float, top_mid: float, rect: Rect2) -> Array:
	if not rect.has_point(p_in):
		return []
	var reach := VG_BAND + VG_SLOPE
	var y_end := NAN
	var cut_own := false
	if cands.size() > 6:
		# only the stretches whose edges come near this station's own line out from the edge (with three or
		# fewer, sorting them out costs as much as asking them all)
		cands = index.candidates_ray(cands, p_in, e + d * reach, reach)
	if not cands.is_empty():
		if index.covered_in(cands, li, p_in, e, along):
			return []
		# out along the line until a point lies nearer another surface's edge than this one's: the strips of the
		# two meet there, on the line halfway between the edges, at the height halfway between them
		var march := 0.5
		# (no nearer than half way to the nearest of those edges: the steps before that are not looked at)
		var clear := index.clearance(cands, e)
		if clear > 1.5:
			march = floorf(clear) * 0.5
		while march <= VG_BAND + VG_SLOPE + 0.01:
			var ed := index.edge_in(cands, e + d * march, e, along, li)
			if ed.z == 1.0 or ed.x <= march:
				var lo := march - 0.5
				var hi := march
				var y_o := ed.y
				var own := ed.z == 2.0
				var works := ed.z == 1.0
				for it in 4:
					var md := (lo + hi) * 0.5
					var em := index.edge_in(cands, e + d * md, e, along, li)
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
				reach = hi
				y_end = lerpf(top, y_o, 0.5)
				cut_own = own
				break
			march += 0.5
	if reach < 0.06:
		# the strip runs to a point where two edges cross (a junction's corner, the inside of a bend): none past
		# it, where this edge lies under the other surface
		if is_nan(y_end) or index.edge_in(cands, e, e, along, li).x < -0.02:
			return []
	# level with the edge for VG_BAND where there is room, then on to the ground or the meeting line
	var mid_off := VG_BAND if reach >= VG_BAND + 0.25 else reach * 0.5
	var p_mid := e + d * mid_off
	var p_out := e + d * reach
	if not rect.has_point(p_out):
		return []
	if is_nan(top_mid):
		top_mid = _prof_at(l, s, p_mid) + y_edge
	if cut_own:
		# another stretch of this line, inside a bend: the strip keeps its own shape (level, then down to the
		# ground) and is cut short on the bisector, where the other stretch's strip is cut too. On a hill the two
		# differ in height there, as the two lapped surfaces do.
		var far := e + d * (VG_BAND + VG_SLOPE)
		var y_far := Terrain.mesh_height(h, i, j, far.x, far.y)
		if reach > VG_BAND + 0.05:
			p_mid = e + d * VG_BAND
			return [Vector3(p_in.x, top - 0.005, p_in.y), Vector3(p_mid.x, top_mid - VG_SINK, p_mid.y), Vector3(p_out.x, lerpf(top_mid - VG_SINK, y_far, (reach - VG_BAND) / VG_SLOPE), p_out.y)]
		# all of it level: the middle point next to the outer one, so that between this station and one that
		# reaches further the level band keeps its width as far as it can
		p_mid = e + d * (reach * 0.96)
		return [Vector3(p_in.x, top - 0.005, p_in.y), Vector3(p_mid.x, top_mid - VG_SINK, p_mid.y), Vector3(p_out.x, top_mid - VG_SINK, p_out.y)]
	var y_out := Terrain.mesh_height(h, i, j, p_out.x, p_out.y) if is_nan(y_end) else y_end - 0.01
	var y_mid := top_mid - VG_SINK if is_nan(y_end) or reach >= VG_BAND + 0.25 else lerpf(top_mid, y_end, 0.5) - 0.01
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


## Adds a strip's stations ([] breaks it) to the mesh arrays, three shared vertices a station.
static func _strip_emit(seq: Array, v: PackedVector3Array, nr: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array, h: PackedFloat32Array, i: int, j: int, flip := false) -> void:
	var prev := -1
	for k in seq.size():
		var st: Array = seq[k]
		if st.is_empty():
			prev = -1
			continue
		# a station with nothing either side of it draws nothing
		var nxt: bool = k + 1 < seq.size() and not (seq[k + 1] as Array).is_empty()
		if prev < 0 and not nxt:
			continue
		var base := v.size()
		for pv: Vector3 in st:
			v.append(pv)
			uv.append(Vector2((pv.x - i * Terrain.TILE) / Terrain.TILE, (pv.z - j * Terrain.TILE) / Terrain.TILE))
		var up := _ground_normal(h, i, j, (st[2] as Vector3).x, (st[2] as Vector3).z)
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
			for t in range(0, 12, 3):
				var a := v[q[t]]
				var b := v[q[t + 1]]
				var c := v[q[t + 2]]
				if (b.z - a.z) * (c.x - a.x) - (b.x - a.x) * (c.z - a.z) > 0.0:
					var sw := q[t + 1]
					q[t + 1] = q[t + 2]
					q[t + 2] = sw
			idx.append_array(q)
		prev = base


static func _ground_normal(h: PackedFloat32Array, i: int, j: int, x: float, z: float) -> Vector3:
	var e := 2.5
	var dx := Terrain.mesh_height(h, i, j, x - e, z) - Terrain.mesh_height(h, i, j, x + e, z)
	var dz := Terrain.mesh_height(h, i, j, x, z - e) - Terrain.mesh_height(h, i, j, x, z + e)
	return Vector3(dx, 2.0 * e, dz).normalized()