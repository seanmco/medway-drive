extends SceneTree
## Fits the house types to the mapped footprints of Knights Road (tools/sv_hoo_table.txt) and, by size, of the other
## streets of the same estate, and writes scripts/lm_sv_hoo_knights_data.gd and tools/sv_hoo_houses.csv.
## Run after the tile data changes:  godot --headless --path <project> --script res://tools/sv_hoo_bake.gd

const TILES := ["1_-4", "2_-4", "1_-5", "2_-5"]
## type -> outline sizes to try (width along the street, depth), the nominal one first
const SIZE := {
	"d": [[13.6, 7.65], [12.2, 7.2]], "d4": [[27.4, 7.65], [25.8, 7.8]], "a": [[13.4, 8.0], [12.5, 8.2], [15.6, 8.1]], "b": [[12.8, 8.55], [13.2, 7.7]],
	"b2": [[18.4, 8.9], [17.6, 9.2]], "c": [[20.0, 7.0], [19.0, 7.1]], "e": [[12.2, 7.7]], "f": [[27.2, 8.8]], "p": [[43.4, 17.8]],
	"g": [[11.0, 8.4]], "k": [[9.6, 11.4], [11.4, 9.6]], "j": [[10.6, 7.4]], "t": [[14.7, 8.4]], "t1": [[9.0, 8.2]], "tg": [[5.5, 8.8]],
	"dq": [[13.6, 7.65]], "d3": [[21.8, 7.7]], "k2": [[12.1, 10.1]]}
## the model's own size
const MODEL := {"d": [13.6, 7.6], "d4": [27.4, 7.6], "a": [13.4, 8.0], "b": [12.8, 8.5], "b2": [18.4, 8.9], "c": [20.0, 7.0], "e": [12.2, 7.8], "f": [27.2, 8.8],
	"p": [43.4, 17.8], "g": [11.0, 8.4], "k": [9.6, 11.4], "j": [10.6, 7.4], "t": [14.7, 8.4], "t1": [9.0, 8.2], "tg": [5.5, 8.8],
	"dq": [13.6, 7.6], "d3": [21.8, 7.6], "k2": [12.1, 10.1], "v": [9.5, 8.0]}
## Small garages and sheds that scripts/lm_sv_hoo_fronts.gd also makes (its SKIP): marked "y", and left to it when it is there.
const FRONTS := ["17387,-36518", "20361,-40349", "21495,-37201", "21738,-37591", "18149,-36131", "17876,-38024", "18760,-36671", "18204,-36614", "16416,-36706", "16587,-36666",
	"20636,-40462", "19486,-36925", "19507,-38715", "17274,-37551", "18266,-38042", "19430,-39742", "19903,-40607", "18885,-38332", "20513,-40571"]
## Garages the Street View pictures show: flat roof, door, brick.
const SEEN := {"21738,-37591": [false, 3, 0], "17387,-36518": [true, 11, 10], "20361,-40349": [true, 6, 0], "21495,-37201": [true, 0, 11]}
## The rule for the rest of Hoo: only these streets (at least a quarter of their houses have one of the sizes below, and
## each runs into Knights Road or into one that does); type -> [least width, most, least depth, most].
const STREETS := ["Knights Road", "Wylie Road", "Robson Drive", "Walters Road", "St Johns Road", "Miskin Road", "Trubridge Road", "Aveling Close", "Knights Close"]
const RULE := {"d": [11.8, 14.0, 6.95, 7.88], "d4": [26.0, 29.6, 7.3, 8.05], "a": [12.2, 13.8, 7.88, 8.32], "b": [12.2, 13.3, 8.32, 9.05],
	"b2": [17.4, 19.6, 8.3, 9.7], "c": [18.5, 22.4, 6.6, 7.3], "f": [26.0, 28.6, 8.5, 9.3]}

var roads := []
var all := {}
var done_small := {}


static func area(r: PackedVector2Array) -> float:
	var s := 0.0
	for i in r.size():
		s += r[i].cross(r[(i + 1) % r.size()])
	return absf(s) * 0.5


static func rect(ring: PackedVector2Array) -> Array:
	var hull := Geometry2D.convex_hull(ring)
	var best := INF
	var out: Array = []
	for i in hull.size() - 1:
		var e := hull[i + 1] - hull[i]
		if e.length_squared() < 0.01:
			continue
		e = e.normalized()
		var p := Vector2(-e.y, e.x)
		var la := INF
		var ha := -INF
		var lb := INF
		var hb := -INF
		for q in hull:
			la = minf(la, q.dot(e)); ha = maxf(ha, q.dot(e)); lb = minf(lb, q.dot(p)); hb = maxf(hb, q.dot(p))
		if (ha - la) * (hb - lb) < best:
			best = (ha - la) * (hb - lb)
			var c := e * (la + ha) * 0.5 + p * (lb + hb) * 0.5
			out = [c, e, ha - la, hb - lb] if ha - la >= hb - lb else [c, p, hb - lb, ha - la]
	return out


func near_road(c: Vector2, only := "") -> Array:
	var bd := INF
	var out := ["", c + Vector2(0, 1)]
	for rd in roads:
		if only != "" and rd[0] != only:
			continue
		var l: PackedVector2Array = rd[1]
		for i in l.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(c, l[i], l[i + 1])
			if q.distance_to(c) < bd:
				bd = q.distance_to(c)
				out = [rd[0], q, bd]
	return out


## Front middle f, facing n, width w (along t = (n.y, -n.x), the viewer's right), depth d.
static func box(f: Vector2, n: Vector2, u0: float, u1: float, v0: float, v1: float) -> PackedVector2Array:
	var t := Vector2(n.y, -n.x)
	return PackedVector2Array([f + t * u0 - n * v0, f + t * u1 - n * v0, f + t * u1 - n * v1, f + t * u0 - n * v1])


static func inter(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var s := 0.0
	for p in Geometry2D.intersect_polygons(a, b):
		s += -area(p) if Geometry2D.is_polygon_clockwise(p) else area(p)
	return s


## Best place for a type on a ring: [front middle, facing, width, depth, share of the body on the outline].
func fit(ring: PackedVector2Array, type: String, want: Vector2, force: bool, push := 0.0) -> Array:
	var r := rect(ring)
	var dirs: Array = [r[1], -r[1], Vector2(-r[1].y, r[1].x), Vector2(r[1].y, -r[1].x)]
	var best := -INF
	var out: Array = []
	var A := area(ring)
	for n: Vector2 in dirs:
		if force and n.dot(want) < 0.7:
			continue
		if not force and n.dot(want) < -0.25:
			continue
		var t := Vector2(n.y, -n.x)
		var u0 := INF; var u1 := -INF; var v0 := INF; var v1 := -INF
		for q in ring:
			u0 = minf(u0, q.dot(t)); u1 = maxf(u1, q.dot(t)); v0 = minf(v0, q.dot(n)); v1 = maxf(v1, q.dot(n))
		var fw := u1 - u0
		var fd := v1 - v0
		for sz: Array in SIZE[type]:
			var w: float = sz[0]
			var d: float = sz[1]
			# a plain outline of about this size: use it as mapped
			if A / (fw * fd) > 0.93 and absf(fw / w - 1.0) < 0.11 and absf(fd / d - 1.0) < 0.09:
				var sc := A + 30.0 + 8.0 * n.dot(want)
				if sc > best:
					best = sc
					out = [t * (u0 + u1) * 0.5 + n * v1, n, fw, fd, 1.0]
				continue
			var iu := maxi(0, ceili((fw - w) / 0.25)) + 4
			var iv := maxi(0, ceili((fd - d) / 0.25)) + 4
			for a in iu + 1:
				for b in iv + 1:
					var cu := u0 + w * 0.5 - 0.5 + a * 0.25
					var cv := v1 + 0.5 - b * 0.25
					var f := t * cu + n * cv
					var on := inter(ring, box(f, n, -w * 0.5, w * 0.5, 0.0, d))
					var sc := on - 1.3 * (w * d - on) + 8.0 * n.dot(want) - 0.12 * b * 0.25 - push * a
					if sc > best:
						best = sc
						out = [f, n, w, d, on / (w * d)]
	return out


## What is left of the outline beside, behind and in front of the house: [kind, u0, u1, v0, v1] (v back from the front).
func annexes(ring: PackedVector2Array, ft: Array, opts: Array, seed: float) -> Array:
	var out: Array = []
	var f: Vector2 = ft[0]
	var n: Vector2 = ft[1]
	var t := Vector2(n.y, -n.x)
	var w: float = ft[2] * 0.5
	var d: float = ft[3]
	var far := 40.0
	for zone in [["L", -far, -w - 0.05, -far, far], ["R", w + 0.05, far, -far, far], ["B", -w, w, d + 0.05, far], ["F", -w, w, -far, -0.05]]:
		for p: PackedVector2Array in Geometry2D.intersect_polygons(ring, box(f, n, zone[1], zone[2], zone[3], zone[4])):
			var a := area(p)
			if a < 2.6:
				continue
			var u0 := INF; var u1 := -INF; var v0 := INF; var v1 := -INF
			for q in p:
				var o := q - f
				u0 = minf(u0, o.dot(t)); u1 = maxf(u1, o.dot(t)); v0 = minf(v0, -o.dot(n)); v1 = maxf(v1, -o.dot(n))
			if u1 - u0 < 1.0 or v1 - v0 < 1.0:
				continue
			if a / ((u1 - u0) * (v1 - v0)) < 0.72:
				# an L: keep the largest straight part of it
				var cut := (v0 + v1) * 0.5
				var a1 := inter(p, box(f, n, u0, u1, v0, cut))
				var a2 := inter(p, box(f, n, u0, u1, cut, v1))
				if a1 > a2: v1 = cut
				else: v0 = cut
				if maxf(a1, a2) / ((u1 - u0) * (v1 - v0)) < 0.6:
					u0 = lerpf(u0, u1, 0.2); u1 = lerpf(u0, u1, 0.75)
			# touch the house
			if zone[0] == "L": u1 = -w + 0.1
			if zone[0] == "R": u0 = w - 0.1
			if zone[0] == "B": v0 = d - 0.1
			if zone[0] == "F": v1 = 0.1
			var kind := "annex_flat" if zone[0] == "B" or fmod(seed * 7.0, 1.0) < 0.35 else "annex_hip"
			if ("2" + str(zone[0])) in opts and v1 - v0 > 4.0:
				kind = "annex_two"
			var door := 0
			if zone[0] in ["L", "R", "F"] and u1 - u0 > 1.7:
				door = 1 if u1 - u0 > 2.5 and u1 - u0 < 6.5 and zone[0] != "F" else 2       # 1 garage door, 2 window
			var tok := ""
			if zone[0] == "F" and u1 - u0 > 5.0:
				# across both halves: a door by each end and a window beside it
				kind = "annex_lean"
				door = 0
				var ww := u1 - u0
				tok = "d0.9 w2.7/1.6 w%.1f/1.6 d%.1f" % [ww - 2.7, ww - 0.9]
			out.append([kind, snappedf(u0, 0.01), snappedf(u1, 0.01), snappedf(v0, 0.01), snappedf(v1, 0.01), door, tok])
	return out


## The type stood at a place given in the table: at = middle of the front from the middle of the outline, fr = metres back
## from its front edge, w and d = size.
func placed(ring: PackedVector2Array, type: String, want: Vector2, o: Dictionary) -> Array:
	var r := rect(ring)
	var n: Vector2 = r[1]
	for c: Vector2 in [-r[1], Vector2(-r[1].y, r[1].x), Vector2(r[1].y, -r[1].x)]:
		if c.dot(want) > n.dot(want):
			n = c
	var t := Vector2(n.y, -n.x)
	var u0 := INF; var u1 := -INF; var v1 := -INF
	for q in ring:
		u0 = minf(u0, q.dot(t)); u1 = maxf(u1, q.dot(t)); v1 = maxf(v1, q.dot(n))
	var w: float = float(o.w) if o.has("w") else SIZE[type][0][0]
	var d: float = float(o.d) if o.has("d") else SIZE[type][0][1]
	var f := t * ((u0 + u1) * 0.5 + float(o.at)) + n * (v1 - float(o.get("fr", "0")))
	return [f, n, w, d, inter(ring, box(f, n, -w * 0.5, w * 0.5, 0.0, d)) / (w * d)]


## "kind u0 u1 v0 v1 things|..." of the table, in metres from the middle of the front, v back from it.
static func by_hand(s: String) -> Array:
	var out: Array = []
	for e in s.split("|", false):
		var c := e.strip_edges().split(" ", false)
		if c.size() < 5:
			continue
		var k := c[0] if c[0] in ["front", "endL", "endR", "patch", "upatch", "hpan", "hpanu"] else "annex_" + c[0]
		out.append([k, float(c[1]), float(c[2]), float(c[3]), float(c[4]), 0, " ".join(c.slice(5))])
	return out


static func hs(n: float) -> float:
	var v := sin(n * 12.9898 + 78.233) * 43758.5453
	return v - floor(v)


static func pick(v: float, table: Array) -> int:
	var s := 0.0
	for e in table:
		s += e[1]
		if v < s:
			return e[0]
	return table[0][0]


## Colours and parts for a house nobody has looked at, from its position only, in the shares seen on Knights Road.
static func look(type: String, street: String, s: float) -> Array:
	var tiles := [[0, 0.36], [1, 0.3], [2, 0.18], [8, 0.06], [4, 0.05], [5, 0.05]] if type in ["d", "d4"] else [[0, 0.6], [2, 0.25], [1, 0.15]]
	var doors := [[0, 0.5], [1, 0.12], [2, 0.08], [3, 0.08], [7, 0.07], [4, 0.05], [6, 0.05], [11, 0.05]]
	var rl := pick(hs(s + 1.0), tiles)
	var rr := rl if hs(s + 2.0) < 0.68 else pick(hs(s + 3.0), tiles)
	var b := 2 if street in ["Miskin Road", "Trubridge Road"] and type in ["a", "b", "b2"] else pick(hs(s + 4.0), [[0, 0.68], [4, 0.16], [1, 0.08], [3, 0.08]])
	var fl := pick(hs(s + 7.0), [[0, 0.9], [1, 0.05], [2, 0.05]])
	var fr := pick(hs(s + 8.0), [[0, 0.9], [1, 0.05], [2, 0.05]])
	var o: Array = []
	if type in ["a", "b", "b2", "f"]:
		o.append("hC" if hs(s + 9.0) < 0.75 else "gC")
	elif type in ["d", "d4", "e"]:
		var q := hs(s + 10.0)
		if q < 0.1: o.append("hL")
		elif q < 0.2: o.append("gR")
		elif q < 0.26: o.append("bL")
	if hs(s + 11.0) < 0.07:
		o.append("sL" if hs(s + 12.0) < 0.5 else "sR")
	return [str(rl), str(rr), b, b, pick(hs(s + 5.0), doors), pick(hs(s + 6.0), doors), fl, fr, " ".join(o)]


func _init() -> void:
	var blds := {}
	for k: String in TILES:
		for f in JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % k)):
			var t: Dictionary = f.t
			if not f.has("p"):
				continue
			var r := PackedVector2Array()
			for i in range(0, f.p.size() - 1, 2):
				r.append(Vector2(f.p[i], f.p[i + 1]) * 0.1)
			if t.has("highway") and t.has("name") and t.get("highway") not in ["footway", "path", "service"]:
				roads.append([t.name, r])
			elif t.has("building") and r.size() > 3:
				if r[0].distance_to(r[-1]) < 0.01:
					r.resize(r.size() - 1)
				blds["%d,%d" % [int(f.p[0]), int(f.p[1])]] = [r, t, k]
	all = blds
	var rows := {}
	for k in TILES:
		rows[k] = []
	var csv: Array = ["first_x,first_z,centre_x,centre_z,street,source,type,mirror,width,depth,on_outline,left_tiles,right_tiles,left_brick,right_brick,left_door,right_door,left_frames,right_frames,parts,additions"]
	var done := {}
	var skipped: Array = []
	for line in FileAccess.get_file_as_string("res://tools/sv_hoo_table.txt").split("\n"):
		line = line.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		var c := line.split(";")
		if not blds.has(c[0]):
			print("NOT ON THE MAP ", c[0])
			continue
		var b: Array = blds[c[0]]
		done[c[0]] = true
		var ring: PackedVector2Array = b[0]
		var ctr: Vector2 = rect(ring)[0]
		var opts := Array(c[11].split(" ", false))
		var want: Vector2 = (near_road(ctr, "Knights Road")[1] - ctr).normalized()
		var force := false
		for o: String in opts:
			if o.begins_with("f="):
				want = Vector2(float(o.substr(2).split(",")[0]), float(o.substr(2).split(",")[1])).normalized()
				force = true
		var set_ := {}
		for o: String in opts:
			if o.contains("=") and not o.begins_with("f="):
				set_[o.get_slice("=", 0)] = o.get_slice("=", 1)
		if c[0] == "20000,-36331":
			want = Vector2(0.9, -0.4).normalized()
			force = true
		var left := ring
		var types := c[1].to_lower().split("+")
		for ti in types.size():
			var ty: String = types[ti]
			if c[0] == "19819,-40035" and ty == "t1": ty = "tg"
			var ft := placed(ring, ty, want, set_) if set_.has("at") else fit(left, ty, want, force, 0.4 if ti < types.size() - 1 else 0.0)
			if ft.is_empty():
				print("NO FIT ", line); continue
			var ax: Array = []
			if ti < types.size() - 1:
				var rest := Geometry2D.clip_polygons(left, box(ft[0], ft[1], -ft[2] * 0.5 - 0.1, ft[2] * 0.5 + 0.1, -0.5, ft[3] + 0.5))
				rest.sort_custom(func(x, y): return area(x) > area(y))
				left = rest[0]
			elif ty != "p":
				ax = annexes(left, ft, opts, hs(ctr.x))
			if c.size() > 12 and c[12].strip_edges() != "":
				# seen from the street: only what lies behind is still taken from the outline
				var s := c[12]
				# "2:" before the entries: they belong to the second house on the outline, not the first
				if s.begins_with("2:") != (ti == 1):
					s = ""
				s = s.trim_prefix("2:")
				if s != "" or ti == 0:
					ax = ax.filter(func(e): return e[3] > ft[3] - 0.3 and not s.begins_with("fall"))
				ax.append_array(by_hand(s))
			_row(rows, csv, b, c[0], ty, c[2], ft, [c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11]], ax, "Knights Road", "survey", ti == 0)
	_terrace(rows, csv)
	var small := _outhouses(rows, csv)
	print("small garages and sheds: ", small)
	# the rule
	var counts := {}
	var seen := {}
	for key: String in blds:
		if done.has(key) or done_small.has(key) or key == "22715,-36948":
			continue
		var b: Array = blds[key]
		var ring: PackedVector2Array = b[0]
		var A := area(ring)
		var hr := float(b[1].get("_hr", "0"))
		var ctr: Vector2 = rect(ring)[0]
		var nr := near_road(ctr)
		if nr[0] not in STREETS or nr.size() < 3 or nr[2] > 45.0 or A < 80.0 or b[1].building not in ["yes", "house", "semidetached_house", "terrace", "residential"] or b[1].has("name"):
			continue
		seen[nr[0]] = seen.get(nr[0], 0) + 1
		if hr < 58 or hr > 84:
			continue
		var r := rect(ring)
		var want: Vector2 = (nr[1] - ctr).normalized()
		var ty := ""
		var ft: Array = []
		if A / (r[2] * r[3]) > 0.93:
			for k: String in RULE:
				var q: Array = RULE[k]
				if r[2] >= q[0] and r[2] <= q[1] and r[3] >= q[2] and r[3] <= q[3]:
					ty = k
		if ty != "":
			ft = fit(ring, ty, want, false)
		elif A < 215.0:
			# a pair with additions: the outline must hold a whole pair, with less than 1 m2 in 30 over its edge
			var best := 0.0
			for k: String in (["d", "a", "b"] if nr[0] not in ["Miskin Road", "Trubridge Road"] else ["a", "b"]):
				var tr := fit(ring, k, want, false)
				if not tr.is_empty() and tr[4] > 0.965 and tr[4] * tr[2] * tr[3] - (4.0 if k == "a" else 0.0) > best:
					best = tr[4] * tr[2] * tr[3]
					ty = k
					ft = tr
		if ty == "" or ft.is_empty():
			continue
		var s := hs(ctr.x * 0.173 + ctr.y * 0.311) * 100.0
		var mir := "1" if ty in ["b", "b2", "c"] and _towards_corner(ctr, ft) < 0.0 else "0"
		var lk := look(ty, nr[0], s)
		_row(rows, csv, b, key, ty, mir, ft, lk, annexes(ring, ft, [], hs(ctr.x)), nr[0], "rule", true)
		counts[ty] = counts.get(ty, 0) + 1
		counts[nr[0]] = counts.get(nr[0], 0) + 1
	print("rule: ", counts, " of ", seen)
	var out := PackedStringArray()
	out.append("extends RefCounted")
	out.append("## Written by tools/sv_hoo_bake.gd from the tile data and tools/sv_hoo_table.txt. Do not edit by hand.")
	out.append("## tile -> houses: [first x, first z (tenths of a metre), type, front middle x, z, facing x, z, width, depth, 0 (its height is asked of the ground), colours and parts, additions, from the rule]")
	out.append("const HOUSES := {")
	for k in TILES:
		out.append("\t\"%s\": [" % k)
		for r in rows[k]:
			out.append("\t\t%s," % r)
		out.append("\t],")
	out.append("}")
	FileAccess.open("res://scripts/lm_sv_hoo_knights_data.gd", FileAccess.WRITE).store_string("\n".join(out) + "\n")
	FileAccess.open("res://tools/sv_hoo_houses.csv", FileAccess.WRITE).store_string("\n".join(csv) + "\n")
	quit()


## The terrace on Bell's Lane beside the junction (one mapped outline, 22715,-36948): six pairs, the end house pink.
func _terrace(rows: Dictionary, csv: Array) -> void:
	var b: Array = all["22715,-36948"]
	var n := Vector2(-47.8, 10.7).normalized()
	var t := Vector2(n.y, -n.x)
	var p0 := Vector2(2260.8, -3742.6) - t * 8.4
	for i in 6:
		var f := p0 + t * (9.55 * (i + 0.5))
		var br: Array = [[9, 7], [10, 5], [7, 10], [5, 7], [10, 7], [7, 5]][i]
		var dr: Array = [[0, 6], [1, 0], [3, 4], [0, 0], [6, 1], [0, 3]][i]
		_row(rows, csv, b, "22715,-36948", "v", "0", [f, n, 9.55, 8.0, 1.0], ["2", "2", br[0], br[1], dr[0], dr[1], 0, 0, ""], [], "Bell's Lane", "survey", i == 0)


## Small garages and sheds round these streets: the map gives most of them no height, and as houses they came out as towers.
func _outhouses(rows: Dictionary, csv: Array) -> int:
	var count := 0
	for key: String in all:
		var b: Array = all[key]
		var ring: PackedVector2Array = b[0]
		var A := area(ring)
		if A < 8.0 or A > 66.0 or b[1].has("name") or b[1].building not in ["yes", "garage", "garages", "shed", "house"]:
			continue
		if b[1].has("_hw") and float(b[1]._hw) > 32.0:
			continue
		var r := rect(ring)
		if A / (r[2] * r[3]) < 0.6:
			continue
		var ctr: Vector2 = r[0]
		var best := INF
		var road := ctr
		for s: String in STREETS + ["Bell's Lane", "Bells Lane"]:
			var q := near_road(ctr, s)
			if q.size() > 2 and q[2] < best:
				best = q[2]
				road = q[1]
		if best > 70.0:
			continue
		# the door is in the short end that looks to the road
		var n: Vector2 = r[1]
		var w: float = r[3]
		var d: float = r[2]
		if absf(r[2] - r[3]) < 1.2 or r[2] > 12.0:
			var p := Vector2(-n.y, n.x)
			if absf(p.dot((road - ctr).normalized())) > absf(n.dot((road - ctr).normalized())):
				n = p
				w = r[2]
				d = r[3]
		if n.dot(road - ctr) < 0.0:
			n = -n
		var s := hs(ctr.x * 0.37 + ctr.y * 0.19)
		var flat := s < 0.55 if not b[1].has("_hr") else float(b[1]._hr) - float(b[1].get("_hw", "24")) < 5.0
		var shed := A < 14.0
		var brick := pick(hs(s * 71.0), [[10, 0.35], [11, 0.3], [5, 0.2], [0, 0.15]]) if not shed else 10
		var col := pick(hs(s * 53.0), [[0, 0.55], [11, 0.15], [7, 0.12], [6, 0.08], [3, 0.1]])
		if SEEN.has(key):
			flat = SEEN[key][0]
			col = SEEN[key][1]
			brick = SEEN[key][2]
		var tok := "b%d t2" % brick
		if shed or w < 2.5:
			tok += " d%.2f/%d" % [w * 0.5, col]
		elif w > 5.0:
			tok += " g%.2f/%d g%.2f/%d" % [w * 0.27, col, w * 0.73, col]
		else:
			tok += " g%.2f/%d" % [w * 0.5, col]
		var f := ctr + n * d * 0.5
		_row(rows, csv, b, key, "out", "0", [f, n, w, d, 1.0], ["2", "2", brick, brick, col, col, 0, 0, "y" if key in FRONTS else ""], [["annex_flat" if flat else "annex_gaf", snappedf(-w * 0.5, 0.01), snappedf(w * 0.5, 0.01), 0.0, snappedf(d, 0.01), 0, tok]], "-", "small", true)
		done_small[key] = true
		count += 1
	return count


## Which end of the house lies nearer a second street: more than 0 for the viewer's right.
func _towards_corner(ctr: Vector2, ft: Array) -> float:
	var t := Vector2(ft[1].y, -ft[1].x)
	var own: String = near_road(ctr)[0]
	var bd := INF
	var side := 1.0
	for rd in roads:
		for i in rd[1].size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(ctr, rd[1][i], rd[1][i + 1])
			var o: Vector2 = q - ctr
			if absf(o.normalized().dot(t)) > 0.7 and o.length() < bd:
				bd = o.length()
				side = signf(o.dot(t))
	return side


## [[kind, u0, u1, v0, v1, thing in the front, things given by hand], ...] as written into the data.
static func _ax(ax: Array) -> String:
	var o := PackedStringArray()
	for a: Array in ax:
		o.append("[\"%s\",%s,%s,%s,%s,%d,\"%s\"]" % [a[0], str(a[1]), str(a[2]), str(a[3]), str(a[4]), a[5], a[6]])
	return "[%s]" % ",".join(o)


func _row(rows: Dictionary, csv: Array, b: Array, key: String, ty: String, mir: String, ft: Array, lk: Array, ax: Array, street: String, src: String, first: bool) -> void:
	var p := key.split(",")
	var name := ty + ("_m" if mir == "1" and ty in ["b", "b2", "c", "g"] else "")
	var f: Vector2 = ft[0]
	var n: Vector2 = ft[1]
	var c: Vector2 = f - n * float(ft[3]) * 0.5
	var lks := PackedStringArray()
	for e in lk: lks.append(str(e))
	rows[b[2]].append("[%s, %s, \"%s\", %.2f, %.2f, %.4f, %.4f, %.2f, %.2f, 0, \"%s\", %s, %s]" % [p[0], p[1], name, f.x, f.y, n.x, n.y, ft[2], ft[3],
		";".join(lks), _ax(ax), "true" if src == "rule" else "false"])
	csv.append(",".join([p[0], p[1], "%.0f" % c.x, "%.0f" % c.y, street, src, ty.to_upper(), mir, "%.1f" % ft[2], "%.1f" % ft[3], "%.2f" % ft[4], lks[0], lks[1], lks[2], lks[3], lks[4], lks[5], lks[6], lks[7], lks[8].replace(",", "/"), str(ax.size())]))
	var solid := [box(f, n, -ft[2] * 0.5, ft[2] * 0.5, 0.0, ft[3])]
	for a in ax:
		if (a[0] as String).begins_with("annex"):
			solid.append(box(f, n, a[1], a[2], a[3], a[4]))
	for q: PackedVector2Array in solid:
		var mid := (q[0] + q[2]) * 0.5
		for rd in roads:
			for i in rd[1].size() - 1:
				for k in 4:
					var e := Geometry2D.get_closest_points_between_segments(q[k], q[(k + 1) % 4], rd[1][i], rd[1][i + 1])
					if e[0].distance_to(e[1]) < 4.0:
						print("NEAR ROAD %.1f m %s %s" % [e[0].distance_to(e[1]), key, rd[0]])
		for o: String in all:
			if o != key and all[o][0][0].distance_to(mid) < 60.0 and inter(all[o][0], q) > 1.0:
				print("OVERLAP %.1f m2 %s with %s %s" % [inter(all[o][0], q), key, o, all[o][1].building])
	if ft[4] < 0.93 and src != "small":
		print("poor fit %.2f  %s %s" % [ft[4], key, ty])