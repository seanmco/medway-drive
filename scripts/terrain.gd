class_name Terrain
extends RefCounted
## Real ground heights from Environment Agency LIDAR (metres above Ordnance Datum),
## stored per 1 km tile as 201 x 201 samples every 5 m, plus a 2 m land cover map.
## Safe to call from worker threads.

const TILE := 1000.0
static var info := {}
static var res := 5.0
static var n := 201
static var water_level := 1.0
static var _cache := {}
static var _mutex := Mutex.new()
static var _ready := false


static func setup() -> void:
	if _ready:
		return
	var txt := FileAccess.get_file_as_string("res://data/terrain/terrain.json")
	if txt != "":
		info = JSON.parse_string(txt)
		res = info.res
		n = int(info.n)
		water_level = info.water_level
	_ready = true


static func available() -> bool:
	setup()
	return not info.is_empty()


## Heights of tile (i, j), row-major, n x n. Empty when there is no terrain file.
static func tile(i: int, j: int) -> PackedFloat32Array:
	var key := Vector2i(i, j)
	_mutex.lock()
	var got = _cache.get(key)
	_mutex.unlock()
	if got != null:
		return got
	var out := PackedFloat32Array()
	var path := "res://data/terrain/h_%d_%d.bin" % [i,j]
	# Some OSM ways continue beyond the southern survey. Extend the last
	# sampled row under them, matching the source builder's clamped edge.
	if j==9 and not FileAccess.file_exists(path):
		var north := tile(i,j-1)
		if not north.is_empty():
			var row := north.slice(north.size()-n)
			for z in n: out.append_array(row)
	var raw := FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
	if not raw.is_empty():
		var b := raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		out.resize(b.size() / 2)
		for k in out.size():
			out[k] = b.decode_s16(k * 2) * 0.1
	_mutex.lock()
	_cache[key] = out
	_mutex.unlock()
	return out


static func forget(i: int, j: int) -> void:
	_mutex.lock()
	_cache.erase(Vector2i(i, j))
	_mutex.unlock()


## Ground height at x, z (bilinear between samples).
static func height(x: float, z: float) -> float:
	var i := floori(x / TILE)
	var j := floori(z / TILE)
	var h := tile(i, j)
	if h.is_empty():
		return 0.0
	var fx := (x - i * TILE) / res
	var fz := (z - j * TILE) / res
	var a := clampi(floori(fx), 0, n - 2)
	var b := clampi(floori(fz), 0, n - 2)
	var tx := clampf(fx - a, 0.0, 1.0)
	var tz := clampf(fz - b, 0.0, 1.0)
	var k := b * n + a
	return lerpf(lerpf(h[k], h[k + 1], tx), lerpf(h[k + n], h[k + n + 1], tx), tz)


## Land cover classes of tile (i, j): land_n x land_n bytes, 0 = none; names in info.classes (1-based).
static func land(i: int, j: int) -> PackedByteArray:
	var path := "res://data/terrain/l_%d_%d.bin" % [i,j]
	if not FileAccess.file_exists(path): return PackedByteArray()
	var raw := FileAccess.get_file_as_bytes(path)
	if raw.is_empty():
		return PackedByteArray()
	return raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)


## Ground mesh for one tile. step: samples per vertex (1 = 5 m, 4 = 20 m).
## Returns [vertices, normals, uvs, indices]. Skirts hide cracks between detail levels.
static func mesh_arrays(i: int, j: int, step: int) -> Array:
	return mesh_from(tile(i, j), i, j, step)


## Height of the drawn ground mesh of tile (i, j) built from heights h (n x n): the grid's triangles split each
## cell along the diagonal from (a + 1, b) to (a, b + 1), as mesh_from() and collision_from() lay them.
static func mesh_height(h: PackedFloat32Array, i: int, j: int, x: float, z: float) -> float:
	if h.size() != n * n:
		return height(x, z)
	var fx := (x - i * TILE) / res
	var fz := (z - j * TILE) / res
	var a := clampi(floori(fx), 0, n - 2)
	var b := clampi(floori(fz), 0, n - 2)
	var tx := clampf(fx - a, 0.0, 1.0)
	var tz := clampf(fz - b, 0.0, 1.0)
	var k := b * n + a
	if tx + tz <= 1.0:
		return h[k] + tx * (h[k + 1] - h[k]) + tz * (h[k + n] - h[k])
	return h[k + n + 1] + (1.0 - tx) * (h[k + n] - h[k + n + 1]) + (1.0 - tz) * (h[k + 1] - h[k + n + 1])


## The same mesh from given heights (TileBuilder fits the ground to the road edges first).
static func mesh_from(h: PackedFloat32Array, i: int, j: int, step: int) -> Array:
	if h.is_empty():
		return []
	var m := (n - 1) / step + 1
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	v.resize(m * m)
	nr.resize(m * m)
	uv.resize(m * m)
	var ox := i * TILE
	var oz := j * TILE
	var d := res * step
	for b in m:
		for a in m:
			var k := (b * step) * n + a * step
			var y := h[k]
			v[b * m + a] = Vector3(ox + a * d, y, oz + b * d)
			uv[b * m + a] = Vector2(float(a) / (m - 1), float(b) / (m - 1))
			var hl := h[k - step] if a > 0 else y
			var hr := h[k + step] if a < m - 1 else y
			var hu := h[k - step * n] if b > 0 else y
			var hd := h[k + step * n] if b < m - 1 else y
			var sx := (2.0 if a > 0 and a < m - 1 else 1.0) * d
			var sz := (2.0 if b > 0 and b < m - 1 else 1.0) * d
			nr[b * m + a] = Vector3((hl - hr) / sx, 1.0, (hu - hd) / sz).normalized()
	for b in m - 1:
		for a in m - 1:
			var k := b * m + a
			idx.append_array(PackedInt32Array([k, k + 1, k + m, k + 1, k + m + 1, k + m]))
	# skirts: a 4 m curtain down from every edge
	var edges := []
	for a in m:
		edges.append([a, 0, Vector3(0, 0, -1)])
	for b in m:
		edges.append([m - 1, b, Vector3(1, 0, 0)])
	for a in range(m - 1, -1, -1):
		edges.append([a, m - 1, Vector3(0, 0, 1)])
	for b in range(m - 1, -1, -1):
		edges.append([0, b, Vector3(-1, 0, 0)])
	var base := v.size()
	for e in edges:
		var top: Vector3 = v[e[1] * m + e[0]]
		v.append(top)
		nr.append(e[2])
		uv.append(uv[e[1] * m + e[0]])
		v.append(top - Vector3(0, 4.0, 0))
		nr.append(e[2])
		uv.append(uv[e[1] * m + e[0]])
	for s in edges.size() - 1:
		var t0 := base + s * 2
		var t1 := t0 + 2
		idx.append_array(PackedInt32Array([t0, t0 + 1, t1, t1, t0 + 1, t1 + 1]))
	return [v, nr, uv, idx]


## Collision faces for one tile at full detail.
static func collision_faces(i: int, j: int) -> PackedVector3Array:
	return collision_from(tile(i, j), i, j)


static func collision_from(h: PackedFloat32Array, i: int, j: int) -> PackedVector3Array:
	var f := PackedVector3Array()
	if h.is_empty():
		return f
	f.resize((n - 1) * (n - 1) * 6)
	var ox := i * TILE
	var oz := j * TILE
	var o := 0
	for b in n - 1:
		for a in n - 1:
			var k := b * n + a
			var p00 := Vector3(ox + a * res, h[k], oz + b * res)
			var p10 := Vector3(ox + (a + 1) * res, h[k + 1], oz + b * res)
			var p01 := Vector3(ox + a * res, h[k + n], oz + (b + 1) * res)
			var p11 := Vector3(ox + (a + 1) * res, h[k + n + 1], oz + (b + 1) * res)
			f[o] = p00; f[o + 1] = p10; f[o + 2] = p01
			f[o + 3] = p10; f[o + 4] = p11; f[o + 5] = p01
			o += 6
	return f
