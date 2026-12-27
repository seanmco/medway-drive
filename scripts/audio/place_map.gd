extends Resource
## What kind of place every spot on the map is, for the sounds of places (scripts/audio/places.gd). Made from the
## map tiles by tools/sound_map_bake.gd and saved as data/sound_map.res; nothing here is worked out while playing.

## Cell values of `grid` (the order is saved in the file: only add at the end).
const KINDS := ["open", "housing", "high_street", "centre", "old_town", "retail", "river", "docks", "marsh", "woods",
	"park", "farmland", "main_road", "motorway", "station", "industrial", "stadium", "school", "car_park", "graveyard",
	"shore"]
const CELL := 32.0

@export var x0 := 0.0
@export var z0 := 0.0
@export var w := 0
@export var h := 0
@export var grid := PackedByteArray()
## Things a sound can come from: kind -> points (metres, x and z).
@export var points := {}
## Tunnels, subways and passages: ax, az, bx, bz, half width, one after another.
@export var tunnels := PackedFloat32Array()


func cell(x: float, z: float) -> int:
	var i := int((x - x0) / CELL)
	var j := int((z - z0) / CELL)
	if x < x0 or z < z0 or i >= w or j >= h:
		return 0
	return grid[j * w + i]


const BUCKET := 200.0
var _tubes := {}          # the same for the tunnels
var _buckets := {}        # kind -> {Vector2i: PackedInt32Array}, for the kinds with many points


## Sort the long lists by 200 m squares, once, so that finding the nearest road is quick.
func prepare() -> void:
	for k in points:
		var p: PackedVector2Array = points[k]
		if p.size() < 300 or _buckets.has(k):
			continue
		var b := {}
		for i in p.size():
			var c := Vector2i((p[i] / BUCKET).floor())
			if not b.has(c):
				b[c] = PackedInt32Array()
			b[c].append(i)
		_buckets[k] = b
	for i in range(0, tunnels.size(), 5):
		var a := Vector2(tunnels[i], tunnels[i + 1])
		var e := Vector2(tunnels[i + 2], tunnels[i + 3])
		var wide := Vector2(tunnels[i + 4], tunnels[i + 4])
		var lo := Vector2i(((a.min(e) - wide) / BUCKET).floor())
		var hi := Vector2i(((a.max(e) + wide) / BUCKET).floor())
		for cx in range(lo.x, hi.x + 1):
			for cz in range(lo.y, hi.y + 1):
				var c := Vector2i(cx, cz)
				if not _tubes.has(c):
					_tubes[c] = PackedInt32Array()
				_tubes[c].append(i)


## Index into the points of `kind` of the one nearest (x, z), or -1 if none is within `reach` metres.
func nearest(kind: String, x: float, z: float, reach: float) -> int:
	if not points.has(kind):
		return -1
	var p: PackedVector2Array = points[kind]
	var at := Vector2(x, z)
	var best := reach * reach
	var bi := -1
	if _buckets.has(kind):
		var b: Dictionary = _buckets[kind]
		var lo := Vector2i(((at - Vector2(reach, reach)) / BUCKET).floor())
		var hi := Vector2i(((at + Vector2(reach, reach)) / BUCKET).floor())
		for cx in range(lo.x, hi.x + 1):
			for cz in range(lo.y, hi.y + 1):
				var c := Vector2i(cx, cz)
				if b.has(c):
					for i in b[c]:
						var d := p[i].distance_squared_to(at)
						if d < best:
							best = d
							bi = i
		return bi
	for i in p.size():
		var d := p[i].distance_squared_to(at)
		if d < best:
			best = d
			bi = i
	return bi

## Is (x, z) in a tunnel, a subway or a passage under a building?
func in_tunnel(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for i in _tubes.get(Vector2i((p / BUCKET).floor()), PackedInt32Array()):
		var a := Vector2(tunnels[i], tunnels[i + 1])
		var c := Geometry2D.get_closest_point_to_segment(p, a, Vector2(tunnels[i + 2], tunnels[i + 3]))
		if c.distance_squared_to(p) < tunnels[i + 4] * tunnels[i + 4]:
			return true
	return false
