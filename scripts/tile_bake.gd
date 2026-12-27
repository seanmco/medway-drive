extends RefCounted
## What TileBuilder.build() works out the slow way and always finds the same for a tile, found once by tools/ld_bake.gd and
## read back from data/terrain/b_<i>_<j>.bin: not the finished surfaces (they would be hundreds of megabytes) but the
## answers that shape them: which ground heights change, which triangles go, how far each strip reaches.
## Every part is kept with a hash of what it was worked out from (the ways, the heights, the triangles themselves). Where
## that differs, or there is no file, build() does its own sums as before. A change of the code cannot be seen that way:
## the file also holds a stamp of the two scripts, looked at wherever they are readable (in the project; an exported game
## has them compiled, and tools/ld_bake.gd -- check is run before a release).
## One object a build, used by one worker thread.

const DIR := "res://data/terrain/b_%d_%d.bin"
const FORMAT := 3
const SCRIPTS := ["res://scripts/tile_builder.gd", "res://scripts/terrain.gd", "res://scripts/tile_bake.gd"]

static var use := not ("--nobake" in OS.get_cmdline_user_args())
static var recording := false            # tools/ld_bake.gd
static var trial := {}                  # ... and what it has found but not yet proved: Vector2i -> the file's bytes
static var keep := false                # ... which looks at the object afterwards
static var _stamp := ""                 # of the scripts here, "?" where they cannot be read
static var _lock := Mutex.new()

var rec := false
var data := {}
var hits := 0
var misses := 0
# the two streams read a value at a time
var strip := PackedByteArray()
var strip_y := PackedFloat32Array()
var strip_at := 0
var strip_y_at := 0
var edge := PackedByteArray()
var edge_at := 0


static func stamp() -> String:
	_lock.lock()
	if _stamp == "":
		var s := ""
		for p: String in SCRIPTS:
			s += FileAccess.get_md5(p) if FileAccess.file_exists(p) else "?"
		_stamp = "?" if s.contains("?") else s.md5_text()
	var out := _stamp
	_lock.unlock()
	return out


## The tile's file, or null: then nothing below is asked. While recording, an empty one to fill.
static func open(i: int, j: int) -> RefCounted:
	var me: RefCounted = new()
	if recording:
		me.rec = true
		return me
	if not use:
		return null
	var path := DIR % [i, j]
	if trial.has(Vector2i(i, j)):
		me.data = unpack(trial[Vector2i(i, j)])
	elif FileAccess.file_exists(path):
		me.data = unpack(FileAccess.get_file_as_bytes(path))
	else:
		return null
	return me if fits(me.data) else null


## build() is over: the drawn ground stays as long as the tile, this need not.
func done(index) -> void:
	if not keep:
		index.bake = null


static func fits(d: Dictionary) -> bool:
	return d.get("format", 0) == FORMAT and (stamp() == "?" or d.get("stamp", "") == stamp())


static func pack(d: Dictionary) -> PackedByteArray:
	var raw := var_to_bytes(d)
	var out := PackedByteArray([0, 0, 0, 0])
	out.encode_u32(0, raw.size())
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out


static func unpack(b: PackedByteArray) -> Dictionary:
	if b.size() < 8:
		return {}
	var n := b.decode_u32(0)
	if n < 8 or n > 1 << 26:
		return {}
	var raw := b.slice(4).decompress(n, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != n:
		return {}
	var d = bytes_to_var(raw)
	return d if d is Dictionary else {}


## True (and counted) if part k is there and was worked out from the same things.
func _same(k: String, key: int) -> bool:
	var ok: bool = data.has(k) and data[k][0] == key
	if ok:
		hits += 1
	else:
		misses += 1
	return ok


static func _lines_key(lines: Array) -> int:
	var a := PackedInt64Array()
	for l in lines:
		a.append(hash(l.p))
		a.append(hash(l.h))
		a.append(hash(l._kk))
		a.append(hash([l.half, l.outer, l.y_in, l.y_out, l.masked, l.foot, l.of]))
	return hash(a)


# ---- the ground grid (TileBuilder._fit_ground)

func fit(i: int, j: int, lines: Array, raw: PackedFloat32Array) -> PackedFloat32Array:
	# (the river, the railways and the decks near by count as well: the land map here, and the ways round about)
	for l in lines:
		l.kinds()
	var over := PackedInt64Array([hash(raw), _lines_key(lines), hash(Terrain.land(i, j))])
	for l in TileBuilder._rail_lines(i, j) + TileBuilder._deck_lines(i, j):
		over.append(hash(l.p))
		over.append(hash(l.h))
	var key := hash(over)
	data["ways"] = key if rec else data.get("ways", 0)
	if not rec and _same("fit", key):
		var h := raw.duplicate()
		var runs: PackedInt32Array = data["fit"][1]
		var v: PackedFloat32Array = data["fit"][2]
		var at := 0
		var o := 0
		for r in range(0, runs.size(), 2):
			at += runs[r]
			for k in runs[r + 1]:
				h[at] = v[o]
				at += 1
				o += 1
		_streams(key)
		return h
	var out := TileBuilder._fit_ground(i, j, lines, raw)
	if rec:
		var runs := PackedInt32Array()
		var v := PackedFloat32Array()
		var last := 0
		var k := 0
		while k < out.size():
			if out[k] == raw[k]:
				k += 1
				continue
			var from := k
			while k < out.size() and out[k] != raw[k]:
				v.append(out[k])
				k += 1
			runs.append(from - last)
			runs.append(k - from)
			last = k
		data["fit"] = [key, runs, v]
	return out


## The strips' stations and the roads' edges depend on nothing but the ways and the grid.
func _streams(key: int) -> void:
	if _same("strip", key):
		strip = data["strip"][1]
		strip_y = data["strip"][2]
	if _same("edge", key):
		edge = data["edge"][1]


# ---- the squares whose ground is drawn after all, or is not, once the roads' heights are looked at (TileBuilder._show_under)

## lanes: Works.sp; how: does it the slow way (on img).
func show_under(img: Image, lines: Array, dg, lanes: PackedFloat32Array, how: Callable) -> void:
	var a := PackedInt64Array([data["ways"], hash(dg.h), hash(img.get_data()), hash(lanes)])
	for l: Array in lines:
		a.append(hash(l[0]))
		a.append(hash(l[1]))
		a.append(hash(l[2]))
	var key := hash(a)
	var w := img.get_width()
	if not rec and _same("under", key):
		var runs: PackedInt32Array = data["under"][1]
		var at := 0
		# (squares since the last run, how many, and what they become: brightness, and alpha above it)
		for r in range(0, runs.size(), 3):
			at += runs[r]
			var g := ((runs[r + 2] & 255) + 0.25) / 255.0
			img.fill_rect(Rect2i(at % w, at / w, runs[r + 1], 1), Color(g, g, g, ((runs[r + 2] >> 8) + 0.25) / 255.0))
			at += runs[r + 1]
		return
	var was := img.get_data() if rec else PackedByteArray()
	how.call()
	if rec:
		var now := img.get_data()
		var st := now.size() / (w * w)
		var runs := PackedInt32Array()
		var last := 0
		for row in w:
			if now.slice(row * w * st, (row + 1) * w * st) == was.slice(row * w * st, (row + 1) * w * st):
				continue
			var x := 0
			while x < w:
				var k := (row * w + x) * st
				if now[k] == was[k] and (st == 1 or now[k + 1] == was[k + 1]):
					x += 1
					continue
				var from := x
				var to := now[k] | (now[k + 1] if st == 2 else 255) << 8
				while x < w:
					k = (row * w + x) * st
					if (now[k] == was[k] and (st == 1 or now[k + 1] == was[k + 1])) or (now[k] | (now[k + 1] if st == 2 else 255) << 8) != to:
						break
					x += 1
				runs.append(row * w + from - last)
				runs.append(x - from)
				runs.append(to)
				last = row * w + x
		data["under"] = [key, runs]
		var again := Image.create_from_data(w, w, false, img.get_format(), was)
		rec = false
		show_under(again, lines, dg, lanes, how)
		rec = true
		if again.get_data() != now:
			data.erase("under")


# ---- the solid sheets by the strips and paths that go, and what closes the cracks (PassCheck.run, _close_cracks)

func check(extra: PackedVector3Array, built: PackedVector3Array, h: PackedFloat32Array, i: int, j: int, index) -> PackedVector3Array:
	var key := hash(PackedInt64Array([data["ways"], hash(extra), hash(built), hash(h)]))
	if not rec and _same("check", key):
		return _edited(extra, data["check"][1], data["check"][2])
	var out: PackedVector3Array = TileBuilder.PassCheck.new().run(extra, built, h, i, j, index)
	if rec:
		var gone := PackedInt32Array()      # kept so many, dropped so many, ...
		var o := 0
		var k := 0
		while k < extra.size():
			var from := k
			while k < extra.size() and o < out.size() and extra[k] == out[o] and extra[k + 1] == out[o + 1] and extra[k + 2] == out[o + 2]:
				k += 3
				o += 3
			gone.append((k - from) / 3)
			from = k
			while k < extra.size() and not (o < out.size() and extra[k] == out[o] and extra[k + 1] == out[o + 1] and extra[k + 2] == out[o + 2]):
				k += 3
			gone.append((k - from) / 3)
		var kept := out.size()
		TileBuilder._close_cracks(out, built, h, i, j)
		data["check"] = [key, gone, out.slice(kept)]
		if _edited(extra, gone, out.slice(kept)) != out:
			data.erase("check")
	else:
		TileBuilder._close_cracks(out, built, h, i, j)
	return out


static func _edited(v: PackedVector3Array, gone: PackedInt32Array, more: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var at := 0
	for r in range(0, gone.size(), 2):
		out.append_array(v.slice(at, at + gone[r] * 3))
		at += (gone[r] + gone[r + 1]) * 3
	out.append_array(more)
	return out


# ---- the footways' own triangles that are solid ground (TileBuilder._raised_foot)

func raised_foot(h: PackedFloat32Array, i: int, j: int, foot: PackedVector3Array, out: PackedVector3Array, index) -> void:
	var key := hash(PackedInt64Array([data["ways"], hash(foot), hash(h)]))
	if not rec and _same("foot", key):
		var at := 0
		for d: int in (data["foot"][1] as PackedInt32Array):
			at += d
			TileBuilder._solid_tri(out, foot[at * 3], foot[at * 3 + 1], foot[at * 3 + 2])
		return
	if not rec:
		TileBuilder._raised_foot(h, i, j, foot, out, index)
		return
	var got := PackedInt32Array()
	var last := 0
	for k in range(0, foot.size() - 2, 3):
		var n0 := out.size()
		TileBuilder._raised_foot(h, i, j, foot.slice(k, k + 3), out, index)
		if out.size() > n0:
			got.append(k / 3 - last)
			last = k / 3
	data["foot"] = [key, got]


# ---- what stands in a car lane (Works._clear_lanes)

## s: the Solid; name: which. Every triangle stays (0), goes (1) or is split in four (2, then the codes of the quarters).
func clear(works, s, name: String) -> void:
	if works.car_segs.is_empty() or s.v.is_empty():
		return
	var key := hash(PackedInt64Array([hash(s.v), hash(works.sp)]))
	if not rec and _same(name, key):
		var runs: PackedInt32Array = data[name][1]
		var tree: PackedByteArray = data[name][2]
		var v: PackedVector3Array = s.v
		var n: PackedVector3Array = s.n
		var c: PackedColorArray = s.c
		var ov := PackedVector3Array()
		var on := PackedVector3Array()
		var oc := PackedColorArray()
		var at := 0
		var pos := 0
		for r in range(0, runs.size(), 2):
			var to := at + runs[r] * 3
			ov.append_array(v.slice(at, to))
			on.append_array(n.slice(at, to))
			oc.append_array(c.slice(at, to))
			at = to
			for q in runs[r + 1]:
				if tree[pos] == 1:
					pos += 1
				else:
					var n0 := ov.size()
					pos = _split(v[at], v[at + 1], v[at + 2], tree, pos, ov)
					for k in ov.size() - n0:
						on.append(n[at])
						oc.append(c[at])
				at += 3
		s.v = ov
		s.n = on
		s.c = oc
		return
	if not rec:
		works._clear_lanes(s)
		return
	var runs := PackedInt32Array()
	var tree := PackedByteArray()
	var kept := 0
	var cut := 0
	var v: PackedVector3Array = s.v
	var ok := true
	for k in range(0, v.size(), 3):
		var one = s.get_script().new()
		one.v = v.slice(k, k + 3)
		one.n = s.n.slice(k, k + 3)
		one.c = s.c.slice(k, k + 3)
		works._clear_lanes(one)
		if one.v == v.slice(k, k + 3):
			if cut > 0:
				runs.append(kept)
				runs.append(cut)
				kept = 0
				cut = 0
			kept += 1
			continue
		cut += 1
		var left := [0]
		tree.append_array(_tree(v[k], v[k + 1], v[k + 2], one.v, left, 0))
		if left[0] != one.v.size():
			ok = false
	runs.append(kept)
	runs.append(cut)
	works._clear_lanes(s)
	if ok:
		data[name] = [key, runs, tree]


static func _split(a: Vector3, b: Vector3, c: Vector3, tree: PackedByteArray, pos: int, out: PackedVector3Array) -> int:
	var code := tree[pos]
	pos += 1
	if code == 1:
		return pos
	if code == 0:
		out.append(a)
		out.append(b)
		out.append(c)
		return pos
	var ab := (a + b) * 0.5
	var bc := (b + c) * 0.5
	var ca := (c + a) * 0.5
	pos = _split(a, ab, ca, tree, pos, out)
	pos = _split(ab, b, bc, tree, pos, out)
	pos = _split(ca, bc, c, tree, pos, out)
	return _split(ab, bc, ca, tree, pos, out)


## The codes that make the pieces v (from left[0] on) out of a triangle.
static func _tree(a: Vector3, b: Vector3, c: Vector3, v: PackedVector3Array, left: Array, depth: int) -> PackedByteArray:
	var o: int = left[0]
	if o < v.size() and v[o] == a and v[o + 1] == b and v[o + 2] == c:
		left[0] = o + 3
		return PackedByteArray([0])
	if o >= v.size() or depth >= 7:
		return PackedByteArray([1])
	var ab := (a + b) * 0.5
	var bc := (b + c) * 0.5
	var ca := (c + a) * 0.5
	var out := PackedByteArray([2])
	for q: Array in [[a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca]]:
		out.append_array(_tree(q[0], q[1], q[2], v, left, depth + 1))
	return PackedByteArray([1]) if out == PackedByteArray([2, 1, 1, 1, 1]) else out


# ---- the bank faces along the roads' edges (Works._edge_face): most of the places asked have none

## True if this call makes nothing.
func no_edge() -> bool:
	if edge_at >= edge.size() * 8:
		return false
	var bit := edge[edge_at >> 3] >> (edge_at & 7) & 1
	edge_at += 1
	return bit == 0


func note_edge(made: bool) -> void:
	if edge_at & 7 == 0:
		edge.append(0)
	if made:
		edge[edge_at >> 3] |= 1 << (edge_at & 7)
	edge_at += 1


# ---- the strips' stations (TileBuilder._strip_station)
# a code each: 0 none; 1 its full reach; 2..65 stopped at a bank's foot, 66..129 at another edge, 130..193 at the line's own
# other edge, each (code - base) / 32 m out; 194..225 across a loop, in eighths; 255 ask the original.
# With an edge, that edge's height in strip_y.

const NONE := 0
const FULL := 1
const BANK := 2
const MET := 66
const OWN := 130
const LOOP := 194
const ASK := 255

func station(h: PackedFloat32Array, i: int, j: int, p_in: Vector2, e: Vector2, d: Vector2, top: float, code: int, y: float) -> Array:
	const BAND := TileBuilder.VG_BAND
	const SINK := TileBuilder.VG_SINK
	var reach := BAND + TileBuilder.VG_SLOPE
	if code != FULL:
		if code < MET:
			reach = (code - BANK) * 0.03125
		elif code < OWN:
			reach = (code - MET + 1) * 0.03125 + 0.03
		elif code < LOOP:
			reach = (code - OWN + 1) * 0.03125 + 0.03
		else:
			reach = maxf((code - LOOP) * 0.125, 0.06)
	var mid_off := BAND if reach >= BAND + 0.25 else reach * 0.5
	var p_out := e + d * reach
	if code < MET:
		var p_mid := e + d * mid_off
		return [Vector3(p_in.x, top - 0.005, p_in.y), Vector3(p_mid.x, top - SINK, p_mid.y), Vector3(p_out.x,
			Terrain.ext_height(h, (p_out.x - i * Terrain.TILE) / Terrain.res + Terrain.PAD, (p_out.y - j * Terrain.TILE) / Terrain.res + Terrain.PAD), p_out.y)]
	var y_end := lerpf(top, y, 0.5)
	if code < OWN or code >= LOOP:
		mid_off = minf(BAND, reach - clampf(absf(top - y_end), 0.02, reach * 0.25 if reach < 0.65 else maxf(reach - 0.54, 0.08)))
		var p_mid := e + d * mid_off
		return [Vector3(p_in.x, top - 0.005, p_in.y), Vector3(p_mid.x, top - SINK, p_mid.y), Vector3(p_out.x, y_end - 0.01, p_out.y)]
	y_end -= SINK
	if reach > BAND:
		y_end = lerpf(y_end, Terrain.mesh_height(h, i, j, p_out.x, p_out.y), minf((reach - BAND) / TileBuilder.VG_SLOPE, 1.0))
	mid_off = minf(BAND, maxf(reach - 0.25, reach * 0.5))
	var p_mid := e + d * mid_off
	var y_own := top - SINK
	return [Vector3(p_in.x, top - 0.005, p_in.y), Vector3(p_mid.x, y_own if reach > 0.4 else lerpf(y_own, y_end, 0.5), p_mid.y), Vector3(p_out.x, y_end, p_out.y)]


## Finds the code that gives got, and keeps it.
func note_station(h: PackedFloat32Array, i: int, j: int, p_in: Vector2, e: Vector2, d: Vector2, top: float, top_mid: float, got: Array) -> void:
	if got.is_empty():
		strip.append(NONE)
		return
	if top_mid == top:
		if station(h, i, j, p_in, e, d, top, FULL, 0.0) == got:
			strip.append(FULL)
			return
		var far := Vector2(got[2].x, got[2].z).distance_to(e) / maxf(d.length(), 1e-6)
		var y0: float = got[2].y
		for base: int in [BANK, MET, OWN, LOOP]:
			var at := far * 32.0 if base == BANK else (far * 8.0 if base == LOOP else (far - 0.03) * 32.0 - 1.0)
			for n in range(maxi(0, roundi(at) - 1), roundi(at) + 2):
				if n >= (32 if base == LOOP else 64):
					continue
				var code := base + n
				if base == BANK:
					if station(h, i, j, p_in, e, d, top, code, 0.0) == got:
						strip.append(code)
						return
					continue
				# the other edge's height, from that of the end
				var ye := y0 + 0.01
				if base == OWN:
					var reach := (n + 1) * 0.03125 + 0.03
					var p := e + d * reach
					var w := minf((reach - TileBuilder.VG_BAND) / TileBuilder.VG_SLOPE, 1.0) if reach > TileBuilder.VG_BAND else 0.0
					if w > 0.999:
						ye = top
					else:
						ye = (y0 - Terrain.mesh_height(h, i, j, p.x, p.y) * w) / (1.0 - w) + TileBuilder.VG_SINK
				var b := PackedFloat32Array([2.0 * ye - top]).to_byte_array()
				var bits := b.decode_s32(0)
				for u: int in [0, 1, -1, 2, -2, 3, -3, 4, -4]:
					b.encode_s32(0, bits + u)
					var y := b.decode_float(0)
					if station(h, i, j, p_in, e, d, top, code, y) == got:
						strip.append(code)
						strip_y.append(y)
						return
	strip.append(ASK)


# ---- the footways' solid floor where the ground is ignored (Works.foot_floor): its triangles as they are

## The buildings count too (room to stand under them), so this fits only where the house models are loaded, as in the game.
func foot_floor(works, foot: PackedVector3Array, faces: PackedVector3Array, dg, blocks: Array) -> void:
	if works._all.is_empty() and works.below.is_empty():
		return
	var over := PackedInt64Array([data["ways"], hash(foot), hash(faces), hash(dg.h), hash(dg.relaid), hash(works.colli.v), hash(works.sp),
		hash(works._all), hash(works.below), hash(works.cuts), hash(works.cut_h), hash(works.cut_segs), works.next_lanes, hash(works.rails),
		hash(works.soft_own), hash(works.walk_own), hash(works.track_own), works.owner_id, int(works.owner_car)])
	for b: PackedVector3Array in blocks:
		over.append(hash(b))
	var key := hash(over)
	if not rec and _same("floor", key):
		works.colli.v.append_array(data["floor"][1])
		return
	var before: int = works.colli.v.size()
	works.foot_floor(foot, faces, dg, blocks)
	if rec:
		data["floor"] = [key, works.colli.v.slice(before)]

## After a build that was recorded: what to write.
func made() -> Dictionary:
	if data.has("ways"):
		data["strip"] = [data["ways"], strip, strip_y]
		data["edge"] = [data["ways"], edge]
	data["format"] = FORMAT
	data["stamp"] = stamp()
	return data