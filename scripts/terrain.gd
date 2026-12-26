class_name Terrain
extends RefCounted
## Real ground heights from Environment Agency LIDAR (metres above Ordnance Datum),
## stored per 1 km tile as 201 x 201 samples every 5 m, plus a 2 m land cover map.
## Safe to call from worker threads.

const TILE := 1000.0
const PAD := 10               # rows of the tiles around that padded() adds on every side (TileBuilder._bank_foot, _fill_pits)
static var info := {}
static var res := 5.0
static var n := 201
static var water_level := 1.0
static var _cache := {}
static var _drawn := {}       # tile -> TileBuilder.Drawn of the tiles that have been built
static var _grid_idx := {}   # vertices a side -> the grid's triangle indices (mesh_from)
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
	_drawn.erase(Vector2i(i, j))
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


## Height of the ground as it is drawn and stood on: fitted to the road and path edges and with their surfaces, where the
## tile has been built (it is kept from TileBuilder.build to forget()); the survey's elsewhere. Use this, not height(),
## to stand anything on the ground.
static func ground(x: float, z: float) -> float:
	_mutex.lock()
	var d = _drawn.get(Vector2i(floori(x / TILE), floori(z / TILE)))
	_mutex.unlock()
	return height(x, z) if d == null else float(d.height(x, z))


static func set_drawn(i: int, j: int, d: RefCounted) -> void:
	_mutex.lock()
	_drawn[Vector2i(i, j)] = d
	_mutex.unlock()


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
## cell along the diagonal from (a + 1, b) to (a, b + 1), as mesh_from() and collision_from() lay them. h may also be
## a padded() grid, which reaches PAD samples past the tile's edge.
static func mesh_height(h: PackedFloat32Array, i: int, j: int, x: float, z: float) -> float:
	var big := h.size() == (n + 2 * PAD) * (n + 2 * PAD)
	if not big and h.size() != n * n:
		return height(x, z)
	var fx := (x - i * TILE) / res
	var fz := (z - j * TILE) / res
	var m := n
	if big:
		m += 2 * PAD
		fx += PAD
		fz += PAD
	var a := clampi(floori(fx), 0, m - 2)
	var b := clampi(floori(fz), 0, m - 2)
	var tx := clampf(fx - a, 0.0, 1.0)
	var tz := clampf(fz - b, 0.0, 1.0)
	var k := b * m + a
	if tx + tz <= 1.0:
		return h[k] + tx * (h[k + 1] - h[k]) + tz * (h[k + m] - h[k])
	return h[k + m + 1] + (1.0 - tx) * (h[k + m] - h[k + m + 1]) + (1.0 - tz) * (h[k + 1] - h[k + m + 1])


## mesh_height() on a padded() grid, at grid coordinates counted from its first row (metres from the tile's corner
## / res + PAD): the stitching strips ask for it over a hundred thousand times a tile.
static func ext_height(h: PackedFloat32Array, fx: float, fz: float) -> float:
	var m := n + 2 * PAD
	var a := clampi(int(fx), 0, m - 2)
	var b := clampi(int(fz), 0, m - 2)
	var tx := clampf(fx - a, 0.0, 1.0)
	var tz := clampf(fz - b, 0.0, 1.0)
	var k := b * m + a
	if tx + tz <= 1.0:
		var y := h[k]
		return y + tx * (h[k + 1] - y) + tz * (h[k + m] - y)
	var o := h[k + m + 1]
	return o + (1.0 - tx) * (h[k + m] - o) + (1.0 - tz) * (h[k + 1] - o)


## The survey heights of tile (i, j) with PAD more rows on every side from the tiles around it, row-major,
## (n + 2 PAD) squared. Where there is no tile the edge row carries on. A vertex two or more tiles share takes the
## lowest of their values (three in the whole map differ, by up to 0.3 m), so every tile has the same there.
static func padded(i: int, j: int) -> PackedFloat32Array:
	var t: Array = []
	for dj in range(-1, 2):
		for di in range(-1, 2):
			t.append(tile(i + di, j + dj))
	var own: PackedFloat32Array = t[4]
	var out := PackedFloat32Array()
	if own.size() != n * n:
		return out
	for gz in range(-PAD, n + PAD):
		var dj := -1 if gz < 0 else (1 if gz >= n else 0)
		var z := clampi(gz, 0, n - 1)
		for di in range(-1, 2):
			var got: PackedFloat32Array = t[(dj + 1) * 3 + di + 1]
			var tz := gz - dj * (n - 1)
			var from := got.size() == n * n
			if not from:
				# no tile there: the edge row of the one beside it, or this tile's own
				got = t[3 + di + 1]
				tz = z
				from = got.size() == n * n
			if di == 0:
				out.append_array(got.slice(tz * n, tz * n + n))
			elif from:
				var x := n - 1 - PAD if di < 0 else 1
				out.append_array(got.slice(tz * n + x, tz * n + x + PAD))
			else:
				var y := out[out.size() - 1] if di > 0 else own[z * n]
				for x in PAD:
					out.append(y)
	var m := n + 2 * PAD
	for k in n:
		for e: Vector2i in [Vector2i(0, k), Vector2i(n - 1, k), Vector2i(k, 0), Vector2i(k, n - 1)]:
			var y := own[e.y * n + e.x]
			for dj in range(-1 if e.y == 0 else 0, 2 if e.y == n - 1 else 1):
				for di in range(-1 if e.x == 0 else 0, 2 if e.x == n - 1 else 1):
					var o: PackedFloat32Array = t[(dj + 1) * 3 + di + 1]
					if o.size() == n * n:
						y = minf(y, o[(e.y - dj * (n - 1)) * n + e.x - di * (n - 1)])
			out[(e.y + PAD) * m + e.x + PAD] = y
	return out


## The tile's own n x n heights out of a padded() grid.
static func unpadded(h: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var m := n + 2 * PAD
	for z in n:
		out.append_array(h.slice((z + PAD) * m + PAD, (z + PAD) * m + PAD + n))
	return out


## The same mesh from given heights (TileBuilder fits the ground to the road edges first).
## ext: the same heights as a padded() grid, for the slope across the tile's edge (else the light breaks there).
static func mesh_from(h: PackedFloat32Array, i: int, j: int, step: int, ext := PackedFloat32Array()) -> Array:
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
	var last := m - 1
	var row := step * n
	for b in m:
		var sz := (2.0 if b > 0 and b < last else 1.0) * d
		var o := b * m
		var z := oz + b * d
		var w := float(b) / last
		for a in m:
			var k := b * row + a * step
			var y := h[k]
			v[o + a] = Vector3(ox + a * d, y, z)
			uv[o + a] = Vector2(float(a) / last, w)
			var hu := h[k - row] if b > 0 else y
			var hd := h[k + row] if b < last else y
			if a > 0 and a < last:
				nr[o + a] = Vector3((h[k - step] - h[k + step]) / (2.0 * d), 1.0, (hu - hd) / sz).normalized()
			else:
				nr[o + a] = Vector3((y - h[k + step] if a == 0 else h[k - step] - y) / d, 1.0, (hu - hd) / sz).normalized()
	if step <= PAD and not ext.is_empty():
		var w := n + 2 * PAD
		for k in m:
			for e: Vector2i in [Vector2i(0, k), Vector2i(m - 1, k), Vector2i(k, 0), Vector2i(k, m - 1)]:
				var o := (e.y * step + PAD) * w + e.x * step + PAD
				nr[e.y * m + e.x] = Vector3((ext[o - step] - ext[o + step]) / (2.0 * d), 1.0, (ext[o - step * w] - ext[o + step * w]) / (2.0 * d)).normalized()
	# (the grid's triangles are the same for every tile: made once for each step)
	_mutex.lock()
	var got = _grid_idx.get(m)
	_mutex.unlock()
	if got == null:
		for b in m - 1:
			for a in m - 1:
				var k := b * m + a
				idx.append_array(PackedInt32Array([k, k + 1, k + m, k + 1, k + m + 1, k + m]))
		_mutex.lock()
		_grid_idx[m] = idx.duplicate()
		_mutex.unlock()
	else:
		idx = (got as PackedInt32Array).duplicate()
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
		var za := oz + b * res
		var zb := za + res
		var p10 := Vector3(ox, h[b * n], za)
		var p11 := Vector3(ox, h[b * n + n], zb)
		for a in n - 1:
			var k := b * n + a
			var x := ox + (a + 1) * res
			var p00 := p10
			var p01 := p11
			p10 = Vector3(x, h[k + 1], za)
			p11 = Vector3(x, h[k + n + 1], zb)
			f[o] = p00; f[o + 1] = p10; f[o + 2] = p01
			f[o + 3] = p10; f[o + 4] = p11; f[o + 5] = p01
			o += 6
	return f
