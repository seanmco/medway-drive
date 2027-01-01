extends RefCounted
## A kart circuit as numbers (2.8.0): reads data/karts/<name>.json and answers questions about it. No nodes, no drawing: the
## rules (kart_race.gd), the computer drivers (kart_ai.gd) and the builder (kart_circuit.gd) all ask here. A new circuit is a new
## file; nothing in the code knows this one. Heights are in the data and used everywhere: the ground need not be flat.
##
## The file (metres; x east, y up, z south as in the game; everything but "origin" is relative to it):
##   id, name       id: best times are kept under it, so a changed line needs a new id
##   origin [x,y,z], yaw (degrees)     where it stands in the world
##   ground         "build": kart_circuit.gd makes tarmac, grass and their collision from the line;
##                  "world": the game's own ground and road are there already, only the furniture is put up
##   points         the middle of the track, a closed line in driving order: [x, y, z, width, bank]; width and bank (degrees,
##                  + = the left edge is higher) may be left out (then as the point before, 0). A curve goes through them.
##   start [x,z], checkpoints [[x,z], ...]     places on the line (the nearest point of it is taken), checkpoints in driving order
##   grid {first, gap, side, slots}    metres from the line to the first kart, from row to row, off the middle
##   pit {points [[x,y,z],...], width, stand [x,z]}    the pit lane and where a kart waits in it
##   walls [{side "L"/"R", from [x,z], to [x,z], off, high}]    tyre walls: off = metres from the track's edge, high = tyre
##                  walls on top of each other; {points [[x,y,z],...], high}: a free line
##   kerbs [{side, from, to}]
##   boards [{part, at [x,y,z], face [x,z]}]   parts of kart_kit.gd that face that way
##   laps, karts

const STEP := 1.0             # m between the samples of the line
const DIR := "res://data/karts/"

var data := {}
var id := ""
var title := ""
var to_world := Transform3D.IDENTITY
var pos := PackedVector3Array()          # the middle line in the world, every STEP metres (length / count exactly)
var dir := PackedVector3Array()          # along it
var left := PackedVector3Array()         # to the left edge, square to it, banked
var half := PackedFloat32Array()         # half the width
var length := 0.0
var step := 1.0
var gates := PackedFloat32Array()        # s of the start line (0) and the checkpoints, rising
var laps := 5
var _cells := {}                         # Vector2i (16 m) -> sample numbers, for a search from nowhere


static func open(file: String) -> RefCounted:
	var path := file if file.contains("/") else DIR + file + ".json"
	var d = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not d is Dictionary: return null
	var t: RefCounted = (load("res://scripts/karts/kart_track.gd") as GDScript).new()
	return t if t.read(d) else null


func read(d: Dictionary) -> bool:
	data = d
	var raw: Array = d.get("points", [])
	if raw.size() < 4 or not d.has("start"): return false
	id = str(d.get("id", "track"))
	title = str(d.get("name", id))
	laps = int(d.get("laps", 5))
	var o: Array = d.get("origin", [0, 0, 0])
	to_world = Transform3D(Basis(Vector3.UP, deg_to_rad(float(d.get("yaw", 0.0)))), Vector3(o[0], o[1], o[2]))
	# a centripetal curve through the points, sampled finely, then evenly
	var ctl := PackedVector3Array()
	var wid := PackedFloat32Array()
	var bank := PackedFloat32Array()
	for p in raw:
		ctl.append(Vector3(p[0], p[1], p[2]))
		wid.append(float(p[3]) if p.size() > 3 else (wid[-1] if not wid.is_empty() else 8.0))
		bank.append(float(p[4]) if p.size() > 4 else 0.0)
	var fine := PackedVector3Array()
	var fw := PackedFloat32Array()
	var fb := PackedFloat32Array()
	var n := ctl.size()
	for i in n:
		for k in 24:
			var u := k / 24.0
			fine.append(_curve(ctl[(i - 1 + n) % n], ctl[i], ctl[(i + 1) % n], ctl[(i + 2) % n], u))
			fw.append(lerpf(wid[i], wid[(i + 1) % n], smoothstep(0.0, 1.0, u)))
			fb.append(lerpf(bank[i], bank[(i + 1) % n], smoothstep(0.0, 1.0, u)))
	# begin at the start line
	var st := Vector2(d.start[0], d.start[1])
	var first := 0
	var best := INF
	for i in fine.size():
		var q := Vector2(fine[i].x, fine[i].z).distance_squared_to(st)
		if q < best:
			best = q
			first = i
	var m := fine.size()
	var run := PackedFloat32Array([0.0])
	for i in m:
		run.append(run[-1] + fine[(first + i) % m].distance_to(fine[(first + i + 1) % m]))
	length = run[-1]
	var count := maxi(8, roundi(length / STEP))
	step = length / count
	var j := 0
	for i in count:
		var s := i * step
		while run[j + 1] < s: j += 1
		var u := (s - run[j]) / maxf(run[j + 1] - run[j], 0.0001)
		var a := (first + j) % m
		var b := (a + 1) % m
		pos.append(to_world * fine[a].lerp(fine[b], u))
		half.append(lerpf(fw[a], fw[b], u) * 0.5)
		left.append(Vector3(lerpf(fb[a], fb[b], u), 0, 0))
	for i in count:
		var t := (pos[(i + 1) % count] - pos[(i - 1 + count) % count]).normalized()
		dir.append(t)
		left[i] = Vector3.UP.cross(t).normalized().rotated(t, -deg_to_rad(left[i].x))
		var c := Vector2i(floori(pos[i].x / 16.0), floori(pos[i].z / 16.0))
		if not _cells.has(c): _cells[c] = PackedInt32Array()
		_cells[c].append(i)
	gates = PackedFloat32Array([0.0])
	for c in d.get("checkpoints", []):
		var s := s_of(c)
		if s > gates[-1] + 5.0: gates.append(s)
	return gates.size() >= 3


static func _curve(a: Vector3, b: Vector3, c: Vector3, e: Vector3, u: float) -> Vector3:
	var t1 := sqrt(maxf(a.distance_to(b), 0.01))
	var t2 := t1 + sqrt(maxf(b.distance_to(c), 0.01))
	var t3 := t2 + sqrt(maxf(c.distance_to(e), 0.01))
	var t := lerpf(t1, t2, u)
	var a1 := a.lerp(b, t / t1)
	var a2 := b.lerp(c, (t - t1) / (t2 - t1))
	var a3 := c.lerp(e, (t - t2) / (t3 - t2))
	return a1.lerp(a2, t / t2).lerp(a2.lerp(a3, (t - t1) / (t3 - t1)), (t - t1) / (t2 - t1))


## The place on the line nearest a point [x, z] of the file.
func s_of(p: Array) -> float:
	var w := to_world * Vector3(p[0], 0.0, p[1])
	var best := INF
	var bi := 0
	for i in pos.size():
		var q := Vector2(pos[i].x - w.x, pos[i].z - w.z).length_squared()
		if q < best:
			best = q
			bi = i
	return bi * step


func count() -> int:
	return pos.size()


func ring(s: float) -> float:
	return fposmod(s, length)


## The way from a to b along the track, the shorter way round (below 0: b is behind a).
func ahead(a: float, b: float) -> float:
	return wrapf(b - a, -length * 0.5, length * 0.5)


func _mix(a: PackedVector3Array, s: float) -> Vector3:
	var f := ring(s) / step
	var i := int(f) % pos.size()
	return a[i].lerp(a[(i + 1) % pos.size()], f - int(f))


func at(s: float, off := 0.0) -> Vector3:
	return _mix(pos, s) + _mix(left, s) * off


func along(s: float) -> Vector3:
	return _mix(dir, s).normalized()


func up(s: float) -> Vector3:
	return along(s).cross(_mix(left, s).normalized()).normalized()


func half_at(s: float) -> float:
	return half[int(ring(s) / step) % half.size()]


## A kart standing at s, off metres to the left of the middle, nose the right way.
func stand(s: float, off := 0.0) -> Transform3D:
	var f := along(s)
	var u := up(s)
	return Transform3D(Basis(u.cross(f).normalized(), u, f), at(s, off) + u * 0.02)


## Where p is: {"i", "s", "off" (metres to the left of the middle), "high" (over the track), "d"}. hint: the "i" of a moment ago,
## -1 when not known. Near the hint first, so that a stretch of track that passes close by does not take over; a point far off
## its own stretch is looked for everywhere.
func find(p: Vector3, hint := -1) -> Dictionary:
	var n := pos.size()
	var bi := -1
	var best := INF
	if hint >= 0:
		for k in range(-12, 13):
			var i := posmod(hint + k, n)
			var q := pos[i].distance_squared_to(p)
			if q < best:
				best = q
				bi = i
	if bi < 0 or best > pow(half[bi] + 6.0, 2.0):
		var c := Vector2i(floori(p.x / 16.0), floori(p.z / 16.0))
		for r in [1, 3]:
			for x in range(c.x - r, c.x + r + 1):
				for z in range(c.y - r, c.y + r + 1):
					for i in _cells.get(Vector2i(x, z), PackedInt32Array()):
						var q := pos[i].distance_squared_to(p) + (16.0 if hint >= 0 else 0.0)
						if q < best:
							best = q
							bi = i
			if bi >= 0: break
	if bi < 0:
		for i in range(0, n, 4):
			var q := pos[i].distance_squared_to(p)
			if q < best:
				best = q
				bi = i
	var d := p - pos[bi]
	return {"i": bi, "s": ring(bi * step + clampf(d.dot(dir[bi]), -step, step)), "off": d.dot(left[bi]),
		"high": d.dot(dir[bi].cross(left[bi])), "d": d.length()}


## Kart number k's place on the grid (0 = pole): [s, off].
func grid(k: int) -> Array:
	var g: Dictionary = data.get("grid", {})
	return [ring(-float(g.get("first", 5.0)) - k * float(g.get("gap", 3.6))), float(g.get("side", 1.7)) * (1.0 if k % 2 == 0 else -1.0)]


func slots() -> int:
	return int((data.get("grid", {}) as Dictionary).get("slots", 8))


## A stretch of the data ({side, from, to}) as [s0, s1 (>= s0, may run past the length), +1 left / -1 right].
func stretch(w: Dictionary) -> Array:
	var a := s_of(w.from)
	var b := s_of(w.to)
	return [a, b if b > a else b + length, 1.0 if str(w.get("side", "L")) == "L" else -1.0]


## The points of a free line of the data in the world.
func line(points: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in points: out.append(to_world * Vector3(p[0], p[1], p[2]))
	return out


# ---------- the way round for the computer drivers ----------

## How far to the left of the middle a quick kart goes at each sample: the line that bends least between the edges.
func racing_line(margin := 1.0) -> PackedFloat32Array:
	var n := pos.size()
	var every := 4
	var m := n / every
	var o := PackedFloat32Array(); o.resize(m)
	for reach in [6, 3, 1]:
		for pass_no in [160, 160, 120][[6, 3, 1].find(reach)]:
			for i in m:
				var k := i * every
				var a: int = (i - reach + m) % m
				var b: int = (i + reach) % m
				var pa := pos[a * every] + left[a * every] * o[a]
				var pb := pos[b * every] + left[b * every] * o[b]
				var want := ((pa + pb) * 0.5 - pos[k]).dot(left[k])
				var lim := maxf(half[k] - margin, 0.2)
				o[i] = clampf(lerpf(o[i], want, 0.6), -lim, lim)
	var out := PackedFloat32Array(); out.resize(n)
	for i in n:
		var f := float(i) / every
		var a := int(f) % m
		out[i] = lerpf(o[a], o[(a + 1) % m], f - int(f))
	for pass_no in 3:
		var was := out.duplicate()
		for i in n: out[i] = (was[(i - 2 + n) % n] + was[(i - 1 + n) % n] + was[i] + was[(i + 1) % n] + was[(i + 2) % n]) / 5.0
	return out


## The speed at each sample along the line off, for a kart that corners at lat (m/s2), brakes at brk and pulls as push(v) (m/s2)
## says. Up and down hill are in it.
func speeds(off: PackedFloat32Array, lat: float, brk: float, push: Callable, top: float) -> PackedFloat32Array:
	var n := pos.size()
	var p := PackedVector3Array(); p.resize(n)
	for i in n: p[i] = pos[i] + left[i] * off[i]
	var v := PackedFloat32Array(); v.resize(n)
	for i in n:
		var a := p[(i - 3 + n) % n]
		var b := p[i]
		var c := p[(i + 3) % n]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var bc := Vector2(c.x - b.x, c.z - b.z)
		var bend := absf(ab.angle_to(bc)) / maxf((ab.length() + bc.length()) * 0.5, 0.01)
		v[i] = minf(top, sqrt(lat / maxf(bend, 0.0005)))
	for lap in 2:
		for q in n:
			var i := n - 1 - q
			var j := (i + 1) % n
			var ds := p[i].distance_to(p[j])
			var hill := 9.8 * (p[j].y - p[i].y) / maxf(ds, 0.01)
			v[i] = minf(v[i], sqrt(v[j] * v[j] + 2.0 * maxf(brk + hill, 1.0) * ds))
	for lap in 2:
		for i in n:
			var j := (i + 1) % n
			var ds := p[i].distance_to(p[j])
			var hill := 9.8 * (p[j].y - p[i].y) / maxf(ds, 0.01)
			v[j] = minf(v[j], sqrt(maxf(v[i] * v[i] + 2.0 * (float(push.call(v[i])) - hill) * ds, 1.0)))
	return v


## Seconds round at those speeds.
func time_of(off: PackedFloat32Array, v: PackedFloat32Array) -> float:
	var t := 0.0
	var n := pos.size()
	for i in n:
		var j := (i + 1) % n
		t += (pos[i] + left[i] * off[i]).distance_to(pos[j] + left[j] * off[j]) / maxf((v[i] + v[j]) * 0.5, 0.5)
	return t
