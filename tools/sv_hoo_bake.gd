extends SceneTree
## Fits the house types to the mapped footprints of Knights Road (tools/sv_hoo_table.txt) and, by size, of the other
## streets of the same estate, and writes scripts/lm_sv_hoo_knights_data.gd and tools/sv_hoo_houses.csv.
## Run after the tile data changes:  godot --headless --path <project> --script res://tools/sv_hoo_bake.gd

const TILES := ["1_-4", "2_-4", "1_-5", "2_-5"]
## type -> outline sizes to try (width along the street, depth), the nominal one first
const SIZE := {
	"d": [[13.6, 7.65], [12.2, 7.2]], "d4": [[27.4, 7.65], [25.8, 7.8]], "a": [[13.4, 8.0], [12.5, 8.2], [15.6, 8.1]], "b": [[12.8, 8.55], [13.2, 7.7]],
	"b2": [[18.4, 8.9], [17.6, 9.2]], "c": [[20.0, 7.0], [19.0, 7.1]], "e": [[12.2, 7.7]], "f": [[27.2, 8.8]], "p": [[43.4, 17.8]],
	"g": [[11.0, 8.4]], "k": [[9.6, 11.4], [11.4, 9.6]], "j": [[10.6, 7.4]], "h": [[15.4, 8.4]], "t": [[14.7, 8.4]], "t1": [[9.0, 8.2]], "tg": [[5.5, 8.8]],
	"dq": [[13.6, 7.65]], "d3": [[21.8, 7.7]], "k2": [[12.1, 10.1]]}
## the model's own size
const MODEL := {"d": [13.6, 7.6], "d4": [27.4, 7.6], "a": [13.4, 8.0], "b": [12.8, 8.5], "b2": [18.4, 8.9], "c": [20.0, 7.0], "e": [12.2, 7.8], "f": [27.2, 8.8],
	"p": [43.4, 17.8], "g": [11.0, 8.4], "k": [9.6, 11.4], "j": [10.6, 7.4], "t": [14.7, 8.4], "t1": [9.0, 8.2], "tg": [5.5, 8.8],
	"dq": [13.6, 7.6], "d3": [21.8, 7.6], "k2": [12.1, 10.1], "v": [9.5, 8.0], "h": [15.4, 8.4]}
## Small garages and sheds that scripts/lm_sv_hoo_fronts.gd also makes (its SKIP): marked "y", and left to it when it is there.
const FRONTS := ["17387,-36518", "20361,-40349", "21495,-37201", "21738,-37591", "18149,-36131", "17876,-38024", "18760,-36671", "18204,-36614", "16416,-36706", "16587,-36666",
	"20636,-40462", "19486,-36925", "19507,-38715", "17274,-37551", "18266,-38042", "19430,-39742", "19903,-40607", "18885,-38332", "20513,-40571"]
## Garages the Street View pictures show: flat roof, door, brick.
const SEEN := {"21738,-37591": [false, 3, 0], "17387,-36518": [true, 11, 10], "20361,-40349": [true, 6, 0], "21495,-37201": [true, 0, 11]}
## The rule for the rest of Hoo: only these streets (at least a quarter of their houses have one of the sizes below, and
## each runs into Knights Road or into one that does); types by by_size().
const STREETS := ["Knights Road", "Wylie Road", "Robson Drive", "Walters Road", "St Johns Road", "Miskin Road", "Trubridge Road", "Aveling Close", "Knights Close"]
## Wylie Road as seen from the street (looked at only, Oct 2026 and older views): outline -> [type, 1 = mirrored, colours and parts
## as in look(), additions by hand, front garden (empty: by _garden()),
## the house so many metres to the right of where its outline has it]. The rule is right for 34 of the 39; what it cannot know
## are plain gabled pairs of the size of the tile-hung ones, the side of one gable, and the pair with two gables (h).
## What the LIDAR surface model says of the roofs (tools/hoo_roofs.ps1): outline -> [type, gable left of the middle, end the
## additions are not at]. Only for houses with a front gable and for blocks grown together.
const WYLIE := {
	"18040,-36834": ["d", 0, "0;0;2;2;4;3;0;0;", "", "tim:.02-.97:.6 pth:.14-.2 pth:.84-.9 bush:.3:.8:1 bush:.45:.85:.8 bush:.62:.8:1.1 bush:.72:.7:.8"],
	"18078,-36857": ["d", 0, "0;0;2;2;0;0;0;0;gL", "", "con:.02-.4 /red:.41:.8:0-.6 red:.42-.55:.8 gat:.56-.62:.9 pth:.56-.62 red:.63-.97:.8 bush:.75:.35:1.1 bush:.9:.5:1.4"],
	"18334,-36677": ["d", 0, "0;0;2;2;4;0;0;0;", "", "tim:.02-.97:.6 pth:.14-.19 pth:.66-.71 rl:.66:.8 /pdk:.985:1.7:.6-1"],
	"18329,-36762": ["d4", 0, "0/14;0/14;2;2;0;1;0;0;", "lean 10.2 13.7 -1.2 0.05 d0.6/1 w2.3/1.5", "con:.02-.22 old:.235-.265:.9 con:.28-.48 /pgr:.5:.9:0-.8 pth:.55-.58 pdk:.6-.84:.7 bush:.66:.3:.9 bush:.72:.35:1 bush:.79:.3:.8 pth:.86-.9"],
	"18220,-36940": ["d4", 0, "0/14;0/14;2;2;0;0;0;0;", "", "con:.02-.22 /pdk:.23:1:0-.4 con:.24-.46 /pgr:.52:1.1:0-.9 blk:.53-.73 /pic:.75:.9:0-.8 gry:.77-.98"],
	"18764,-36916": ["d", 0, "0;0;2;2;0;1;0;0;", "lean -0.9 6.75 -1.3 0.05 t7 w2.6/3.0 d6.9/1", "gry:.02-.38 old:.41-.47:.6 tan:.5-.97 /pgr:.985:1.1:.3-1"],
	"18624,-37147": ["d", 0, "0;0;2;2;0;0;0;0;", "", "blk:.02-.45 cbl:.47-.7:.9 tim:.72-.97:.6 spik:.52:.7:2.4 bush:.62:.7:1.8 pth:.8-.85"],
	"18624,-37247": ["d", 0, "0;0;2;2;0;0;0;0;gR", "", "con:.02-.3 red:.32-.48:.6 bush:.4:.4:1.1 blk:.5-.96 /ptp:.985:1.1"],
	"18872,-36977": ["d", 0, "2;2;8;8;2;0;0;0;", "", "con:.02-.55 gry:.57-.97 bin:.05:.93 bin:.55:.95 /pgr:.005:1.7:.4-1"],
	"18956,-37038": ["d", 0, "2;2;2;2;0;0;0;0;", "", "con:.02-.13 cbr:.16-.97:1.3 bush:.3:.5:2 bush:.45:.4:1.6 bush:.62:.6:1.3 redt:.5:.7:3"],
	"18777,-37331": ["d", 0, "0;0;2;2;0;0;0;0;", "", "gry:.02-.56 /pbr:.01:1.7:.6-1 pgr:.6-.9:1 bush:.7:.5:1.2 bush:.8:.35:1 pth:.92-.97"],
	"19118,-37122": ["d", 0, "0;2;2;2;0;1;0;0;", "", "con:.02-.45 /pgr:.0:1.6:.3-1 hed:.5-.75:.9 con:.78-.97"],
	"18961,-37359": ["d", 0, "0;0;2;2;0;0;0;0;", "", ""],
	"19118,-37454": ["d", 0, "2;2;2;2;0;1;0;0;", "", "soi!!:.12-.5 bush:.2:.6:1.5 bush:.33:.35:.9 bush:.44:.7:1.1 con:.55-.97"],
	"19245,-37278": ["d4", 0, "2/14;2/14;3;3;12;7;0;0;r=5.1", "", "tim:.06-.27:.7 bush:.1:.75:1.2 bush:.24:.62:2.1 /rdp:.3:.85:0-.75 con:.31-.5 /rdp:.51:.85:0-.75 rdp:.51-.62:.85 bush:.55:.35:.8 pgr:.63-.71:.75 peb:.76-.97"],
	"19266,-37542": ["d", 0, "2;2/13;2;2;0;0;0;0;", "", "con:.02-.46 ptp:.5-.85:.9 bush:.6:.4:1 bush:.75:.5:.8 con:.88-.98"],
	"19574,-37334": ["d", 0, "0;0;7;7;0;0;0;0;", "", "con:.02-.28:5 ptp:.3-.42:1.1 irn:.44-.9:1 bush:.6:.8:.7 bush:.75:.8:.7 pth:.92-.97"],
	"19879,-37505": ["d", 0, "2;2/13;4;4;0;0;0;0;", "", "blk:.02-.6 con:.63-.97 bush:.48:.88:1.3"],
	"20038,-37700": ["d", 0, "2;2;4;4;0;0;0;0;", "", "tim:.16-.72:.7 bush:.3:.8:.7 bush:.4:.85:.6 con:.78-.97"],
	"19552,-37686": ["d", 0, "0/1;0/1;1;1;0;0;0;0;", "", "blk:.02-.25 ptp:.3-.48:1 con:.52-.8 red:.82-.86:1 irn:.87-.97:1"],
	"19553,-37783": ["d", 0, "0/1;0/1;1;1;1;7;0;0;", "", "con:.02-.13 tim:.16-.7:.6 sla!!:.3-.5 spik:.2:.4:.9 spik:.27:.7:1 spik:.37:.25:1 spik:.45:.6:.8 rl:.55:.7 con:.76-.97"],
	"19745,-37803": ["d4", 0, "0;0;2;2;0;0;0;0;", "", "blk:.02-.2 /tim:.22:.7 pth:.25-.28 bush:.31:.4:1.6 bush:.37:.6:1.3 bush:.43:.4:1.5 blk:.47-.6 cbg:.64-.84:1 gat:.86-.93:1 pth:.87-.92"],
	"20238,-37988": ["d", 0, "1;13;2;2;0;0;0;0;", "", "blk:.0-.1 red:.12-.14:.9 hed:.24-.88:1.5"],
	"20085,-37641": ["d4", 0, "2/14;2/14;7;7;0;7;0;0;", "", "cbg:.04-.26:1.1 pbr:.27-.5:1 bush:.1:.4:1.9 bush:.2:.6:1.4 bush:.55:.25:1.7 tim:.57-.78:.7 bush:.66:.5:1.2 bush:.75:.4:1.4 gst:.8-.95:.9"],
	"20548,-37878": ["b", 0, "2;2;0;0;0;0;0;0;gC ch=-4.2,2.9", "", "old:.02-.46:.7 bush:.1:.25:1 bush:.2:.2:.9 bush:.32:.25:1.1 gat:.48-.54:.9 pth:.48-.54 old:.56-.97:.7 tree:.93:.4:5.5"],
	"20947,-37947": ["c", 0, "2;2;2;2;0;0;0;0;hC", "hip 3.6 8.4 -2.2 0.05 g2.4/0/2.5", "old:.02-.28:.7 bush:.12:.4:1 hed:.3-.52:1 pth:.53-.57 con:.62-.9"],
	"20934,-38024": ["c", 1, "2;2;0;0;0;0;0;0;hC", "", "old:.05-.36:.6 bush:.15:.4:1.6 con:.4-.5 hed:.55-.97:1.5"],
	"21399,-38030": ["a", 0, "2;2;2;2;0;0;0;0;hC", "", "hew:.12-.97:2 pgr:.0-.05:1.2"],
	"21440,-37970": ["a", 0, "2;2;2;2;0;0;0;0;hC r=-4.6,-2.2,2.2,4.6", "", ""],
	"21778,-38668": ["f", 0, "2;2;0;0;4;0;0;0;hC", "", "con:.03-.18 ptp:.24-.32:1 con:.34-.47 pth:.51-.53 con:.58-.7 gry:.78-.97 bush:.27:.6:1.2"],
	"21687,-38411": ["a", 0, "2;2;0;0;0;0;0;0;gL gR sR", "", "con:.55-.97 red:.2-.5:.6:.55 bush:.3:.8:1.2"],
	"21648,-38197": ["h", 0, "2;0;0;0;1;0;0;0;", "", "cbl:.05-.58:1.1:.5 cbl:.66-.97:1.1:.5 bush:.85:.75:1.8 tree:.9:.2:8"],
	"21830,-38061": ["a", 0, "0;0;2;2;0;0;0;0;pC gL sR", "", "con:.02-.2 bush:.24:.7:1 red:.3-.72:.6 bush:.6:.4:.8 gry:.78-.97"],
	"21848,-37834": ["a", 0, "0;0;2;2;0;0;0;0;gC", "", "con:.02-.12 red:.16-.4:.6 bush:.22:.3:1.5 bush:.34:.35:1.2 gat:.42-.47:1 pth:.42-.47 gry:.5-.97", -1.75],
	"21316,-38549": ["a", 0, "0;0;8;8;0;0;2;2;hC", "", "con:.02-.3 hed:.4-.9:1.2"],
	"21342,-38459": ["b", 0, "0;0;2;2;0;0;0;0;hC sL", "", "blk:.04-.2 irn:.34-.6:1:.4 palm:.45:.7:2.5"],
	"21056,-38278": ["a", 0, "0;0;8;8;0;0;0;0;gL gR", "", "red:.05-.5:.8 bush:.15:.5:1.8 pth:.52-.57 con:.6-.78 whg:.6-.78:1 red:.8-.95:.9"],
	"20867,-38203": ["a", 0, "0;0;8;8;0;0;0;0;hC", "", ""],
	"20797,-38178": ["a", 0, "2;2;0;0;0;0;0;0;hC", "", "con:.03-.14:5 /red:.15:.6:0-.5 blk:.3-.58 red:.62-.95:.6 bush:.7:.5:1 bush:.8:.4:1.3"],
	"20598,-38110": ["b", 1, "2;2;0;0;0;0;0;0;hC sR", "", "rhw:.1-.45:1.3 pth:.5-.55 red:.58-.84:.6 con:.87-.97"]}
const ROOFS := preload("res://tools/hoo_roofs.gd").ROOFS

var roads := []
var all := {}
var done_small := {}
var tried := []             # [type seen from the street, type by the rule, outline, width, depth]
var homes := []             # every house put down: [key, type, front middle, facing, width, depth, additions, source]


static func area(r: PackedVector2Array) -> float:
	var s := 0.0
	for i in r.size():
		s += r[i].cross(r[(i + 1) % r.size()])
	return absf(s) * 0.5


## The front of an outline seen along -n: [middle of the front, n, its width, the depth of the plain house behind it, 1.0].
## Additions stand behind or beside: the front is what lies within 0.45 m of the foremost line, the depth nearly the
## least of the columns behind it.
static func body(ring: PackedVector2Array, n: Vector2) -> Array:
	var t := Vector2(n.y, -n.x)
	var u0 := INF; var u1 := -INF; var v1 := -INF; var v0 := INF
	for q in ring:
		u0 = minf(u0, q.dot(t)); u1 = maxf(u1, q.dot(t)); v1 = maxf(v1, q.dot(n)); v0 = minf(v0, q.dot(n))
	var a := INF
	var b := -INF
	var deeps := []
	var u := u0 + 0.05
	while u < u1:
		var hi := -INF
		var back := -INF
		for i in ring.size():
			var p := ring[i]
			var q := ring[(i + 1) % ring.size()]
			var pu := p.dot(t) - u
			var qu := q.dot(t) - u
			if (pu < 0.0) == (qu < 0.0):
				continue
			var v := lerpf(p.dot(n), q.dot(n), pu / (pu - qu))
			if v > hi:
				back = hi
				hi = v
			else:
				back = maxf(back, v)
		if hi > v1 - 0.45:
			a = minf(a, u)
			b = maxf(b, u)
			if hi - back > 6.0:
				deeps.append(hi - back)
		u += 0.1
	deeps.sort()
	var deep: float = deeps[deeps.size() * 15 / 100] if not deeps.is_empty() else 0.0       # (corners cut by the turned rows are thinner)
	return [t * (a + b) * 0.5 + n * v1, n, b - a + 0.1, deep, 1.0]


## The type for a front w wide and d deep, "" when none has that size; "?" = a block with additions on two sides.
static func by_size(w: float, d: float) -> String:
	if w > 25.8 and w < 28.9:
		return "d4" if d > 7.2 and d < 8.1 else ("f" if d > 8.2 and d < 9.4 else "")
	if w > 18.4 and w < 22.5 and d > 6.5 and d < 7.4:
		return "c"
	if w > 17.3 and w < 19.7 and d > 8.3 and d < 9.7:
		return "b2"
	if w > 14.7 and w < 16.3 and d >= 8.0 and d < 8.6:
		return "e"              # the wide hipped pair; the nearest type is the hipped one, stretched
	if w > 11.8 and w < 14.2:
		if d > 6.9 and d < 7.85:
			return "d"
		if d >= 7.85 and d < 9.15:
			return "b" if d - 0.6 * (w - 13.0) > 8.45 else "a"
	if w > 14.4 and w < 17.6 and d > 9.5 and d < 13.0:
		return "?"
	return ""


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


## For tools/hoo_roofs.ps1: a front whose roof the LIDAR should look at.
func _ask(key: String, type: String, b: Array) -> void:
	if "--ask" in OS.get_cmdline_user_args():
		print("ASK;%s;%s;%.2f;%.2f;%.4f;%.4f;%.2f;%.2f" % [key, type, b[0].x, b[0].y, b[1].x, b[1].y, b[2], b[3]])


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
static func look(type: String, street: String, s: float, at: Vector2) -> Array:
	var tiles := [[0, 0.36], [1, 0.3], [2, 0.18], [8, 0.06], [4, 0.05], [5, 0.05]] if type in ["d", "d4"] else [[0, 0.6], [2, 0.25], [1, 0.15]]
	var doors := [[0, 0.5], [1, 0.12], [2, 0.08], [3, 0.08], [7, 0.07], [4, 0.05], [6, 0.05], [11, 0.05]]
	var rl := pick(hs(s + 1.0), tiles)
	var rr := rl if hs(s + 2.0) < 0.68 else pick(hs(s + 3.0), tiles)
	# one builder, one load of bricks: houses within 60 m or so share theirs
	var b := pick(hs(floorf(at.x / 60.0) * 3.1 + floorf(at.y / 60.0) * 7.7), [[2, 0.5], [8, 0.3], [0, 0.2]]) if street in ["Miskin Road", "Trubridge Road"] else pick(hs(s + 4.0), [[0, 0.68], [4, 0.16], [1, 0.08], [3, 0.08]])
	var fl := pick(hs(s + 7.0), [[0, 0.9], [1, 0.05], [2, 0.05]])
	var fr := pick(hs(s + 8.0), [[0, 0.9], [1, 0.05], [2, 0.05]])
	var o: Array = []
	if type in ["a", "b", "b2", "f"]:
		o.append("hC" if hs(s + 9.0) < 0.75 else "gC")
	elif type == "e":
		o.append_array(["hL", "hR"] if hs(s + 10.0) < 0.6 else ["bL", "hR"])
	elif type in ["d", "d4"]:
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
		if types.size() == 1:
			# the rule asked about the houses that were looked at
			var bd := body(ring, fit(ring, types[0], want, force)[1]) if SIZE.has(types[0]) else []
			if not bd.is_empty():
				if types[0] in ["a", "b"]:
					_ask(c[0], types[0], bd)
				var says := by_size(bd[2], bd[3])
				if says == "" and area(ring) < 215.0:
					var pair := fit(ring, "d", want, false)
					says = "d" if not pair.is_empty() and pair[4] > 0.965 else ""
				tried.append([types[0], says, c[0], bd[2], bd[3]])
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
	var left_over := {}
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
		var dirs: Array = [r[1], -r[1], Vector2(-r[1].y, r[1].x), Vector2(r[1].y, -r[1].x)]
		dirs.sort_custom(func(x, y): return x.dot(want) > y.dot(want))
		var ty := ""
		var ft: Array = []
		for n: Vector2 in dirs.slice(0, 2):
			if ty == "" and n.dot(want) > 0.3:
				ft = body(ring, n)
				ty = by_size(ft[2], ft[3])
		if ty in ["a", "b", "?"]:
			_ask(key, ty, ft)
		if ty == "?":
			# the plain house of 12.7 or 13.4 m at one end of the block, an addition beside it: which, the roof tells
			var roof: Array = ROOFS.get(key, ["b", 0, 1])
			ty = roof[0]
			var w := 13.4 if ty == "a" else 12.7
			var side := (float(ft[2]) - w) * 0.5 * float(roof[2])
			ft = [ft[0] - Vector2(ft[1].y, -ft[1].x) * side, ft[1], w, 8.2 if ty == "a" else 8.6, 1.0]
		elif ty == "" and A < 215.0 and nr[0] not in ["Miskin Road", "Trubridge Road"]:
			# the common tile-hung pair with additions: the outline must hold nearly all of it
			ft = fit(ring, "d", want, false)
			if not ft.is_empty() and ft[4] > 0.965:
				ty = "d"
		if ty == "":
			left_over[nr[0]] = left_over.get(nr[0], []) + ["%s %.1fx%.1f" % [key, ft[2] if not ft.is_empty() else 0.0, ft[3] if not ft.is_empty() else 0.0]]
		var seen_there: Array = WYLIE.get(key, [])
		if not seen_there.is_empty():
			if ty == "" and seen_there[0] == "a":
				ft = body(ring, dirs[0])
			ty = seen_there[0]
			if seen_there.size() > 5:
				ft[0] += Vector2(ft[1].y, -ft[1].x) * seen_there[5]
		if ty == "" or ft.is_empty():
			continue
		var s := hs(ctr.x * 0.173 + ctr.y * 0.311) * 100.0
		var mir := "1" if ty in ["b", "b2", "c"] and _towards_corner(ctr, ft) < 0.0 else "0"
		if ROOFS.has(key) and ty == "b":
			mir = str(ROOFS[key][1])
		var lk := look(ty, nr[0], s, ctr)
		var ax := annexes(ring, ft, [], hs(ctr.x))
		if not seen_there.is_empty():
			mir = str(seen_there[1])
			lk = Array((seen_there[2] as String).split(";"))
			ax.append_array(by_hand(seen_there[3]))
		_row(rows, csv, b, key, ty, mir, ft, lk, ax, nr[0], "rule", true)
		counts[ty] = counts.get(ty, 0) + 1
		counts[nr[0]] = counts.get(nr[0], 0) + 1
	print("rule: ", counts, " of ", seen)
	for k in left_over:
		print("no type: ", k, " ", left_over[k])
	var right := tried.filter(func(e): return ("d" if e[0] == "dq" else e[0]) == e[1])
	print("rule against the survey of Knights Road: %d of %d right" % [right.size(), tried.size()])
	for e in tried:
		if e not in right:
			print("   seen %s, rule '%s' %s %.1f x %.1f" % e)
	_streets()
	var out := PackedStringArray()
	out.append("extends RefCounted")
	out.append("## Written by tools/sv_hoo_bake.gd from the tile data and tools/sv_hoo_table.txt. Do not edit by hand.")
	out.append("## tile -> houses: [first x, first z (tenths of a metre), type, front middle x, z, facing x, z, width, depth, 0 (its height is asked of the ground), colours and parts, additions, street when from the rule, else empty]")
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


## Two maps joined: these lie across one another, or across a house, as mapped. Moved apart (one made narrower): outline ->
## [front middle x, z, facing x, z, width]. Never left out: the map's own building would stand there again, some as a tower.
const APART := {
	"20611,-34563": [2060.41, -3456.43, 0.1192, -0.9929, 2.61], "20566,-34568": [2057.59, -3456.54, 0.2119, -0.9773, 3.06],
	"20477,-34643": [2046.12, -3471.62, -0.0294, -0.9996, 3.50], "20414,-34709": [2042.73, -3470.95, -0.0712, -0.9975, 3.41],
	"21751,-35520": [2174.04, -3551.70, 0.2334, 0.9724, 3.08], "21678,-35583": [2170.67, -3551.25, 0.2113, 0.9774, 3.67],
	"19559,-41521": [1949.26, -4159.21, -0.6234, -0.7819, 4.08], "19441,-41567": [1944.79, -4157.69, -0.6234, -0.7819, 4.26],
	"21100,-34719": [2111.28, -3482.23, -0.1806, -0.9836, 5.90]}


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
		if APART.has(key):
			var q: Array = APART[key]
			f = Vector2(q[0], q[1])
			n = Vector2(q[2], q[3])
			w = q[4]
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
		";".join(lks), _ax(ax), "\"%s\"" % (street if src == "rule" else "")])
	homes.append([key, ty, f, n, float(ft[2]), float(ft[3]), ax, src])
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

# ---------------------------------------------------------------- the front gardens of the other streets

## road, plots, spec, lamps and poles of every street but Knights Road -> scripts/lm_sv_hoo_wide_data.gd, in the form of the
## tables of lm_sv_hoo_fronts.gd.
func _streets() -> void:
	var out := PackedStringArray(["extends RefCounted",
		"## Written by tools/sv_hoo_bake.gd from the tile data. Do not edit by hand. Front gardens by rule for the other streets of the",
		"## Knights Road estate, in the form of the tables of lm_sv_hoo_fronts.gd (ROAD, PLOTS, SPEC, LAMPS, POLES).", "const STREET := {"])
	for street: String in STREETS:
		if street == "Knights Road":
			continue
		var line := _line(street)
		if line.is_empty():
			continue
		var road := PackedStringArray()
		for q in line:
			road.append("%.1f, %.1f" % [q.x, q.y])
		# side pieces behind it (the readers of ROAD skip steps of more than 30 m)
		var pieces := [line]
		for rd in roads:
			if rd[0] == street and street in LmSvHooKnights.WIDE and _far(rd[1][rd[1].size() / 2], line) > 5.0:
				pieces.append(rd[1])
				for q: Vector2 in rd[1]:
					road.append("%.1f, %.1f" % [q.x, q.y])
		var mine := homes.filter(func(h): return h[1] not in ["out", "v", "p"] and near_road((h[2] as Vector2) + h[3] * 2.0)[0] == street and (h[7] == "rule" or _far(h[2] + h[3] * 6.0, _line("Knights Road")) > 14.0))
		var plots := PackedStringArray()
		var specs := PackedStringArray()
		var gaps := []
		for h: Array in mine:
			var p := _frame(h, mine, pieces)
			if p.is_empty():
				continue
			var nums := PackedStringArray()
			for v in p:
				nums.append(str(snappedf(v, 0.001)))
			plots.append("\t\t\"%s\": [%s]" % [h[0], ", ".join(nums)])
			specs.append("\t\t\"%s\": \"%s\"" % [h[0], WYLIE[h[0]][4] if WYLIE.has(h[0]) and WYLIE[h[0]][4] != "" else _garden(h, p)])
			for e in [0.0, 1.0]:
				var c: Vector2 = Vector2(p[0], p[1]) + Vector2(p[2], p[3]) * p[4] * e + Vector2(p[5], p[6]) * (p[9] if e == 0.0 else p[13])
				gaps.append(c)
		var posts := _posts(line, gaps)
		out.append("\t\"%s\": {" % street)
		out.append("\t\"road\": [%s]," % ", ".join(road))
		out.append("\t\"plots\": {\n%s}," % ",\n".join(plots))
		out.append("\t\"spec\": {\n%s}," % ",\n".join(specs))
		out.append("\t\"lamps\": [%s]," % ", ".join(posts[0]))
		out.append("\t\"poles\": [%s]}," % ", ".join(posts[1]))
		print("street %s: %d houses, %d plots, %d lamps, %d poles" % [street, mine.size(), plots.size(), posts[0].size(), posts[1].size()])
	out.append("}")
	FileAccess.open("res://scripts/lm_sv_hoo_wide_data.gd", FileAccess.WRITE).store_string("\n".join(out) + "\n")


## The pieces of a road in one line.
func _line(street: String) -> PackedVector2Array:
	var parts := []
	for rd in roads:
		if rd[0] == street:
			parts.append((rd[1] as PackedVector2Array).duplicate())
	var out := PackedVector2Array()
	if parts.is_empty():
		return out
	out = parts.pop_front()
	var grown := true
	while grown:
		grown = false
		for p: PackedVector2Array in parts:
			var turned := p.duplicate()
			turned.reverse()
			for q: PackedVector2Array in [p, turned]:
				if not grown and q[0].distance_to(out[-1]) < 0.3:
					out.append_array(q.slice(1)); grown = true
				elif not grown and q[-1].distance_to(out[0]) < 0.3:
					var o := q.slice(0, q.size() - 1)
					o.append_array(out)
					out = o; grown = true
			if grown:
				parts.erase(p)
				break
	return out


static func _far(p: Vector2, line: PackedVector2Array) -> float:
	var d := INF
	for i in line.size() - 1:
		d = minf(d, Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1]).distance_to(p))
	return d


## A plot: as far along the front as this house is the nearest, no more than 5 m past its walls.
func _frame(h: Array, mine: Array, pieces: Array) -> Array:
	var n: Vector2 = h[3]
	var t := Vector2(n.y, -n.x)
	var reach := func(p: Vector2) -> float:
		var s := 0.0
		while s < 45.0:
			if pieces.any(func(l): return _far(p + n * s, l) <= 5.5):
				return s
			s += 0.1
		return 99.0
	var ends := []
	for side in [-1.0, 1.0]:
		var m := 5.0
		while m > 0.2:
			var c: Vector2 = h[2] + t * side * (h[4] * 0.5 + m)
			var s: float = reach.call(c)
			var ok := s < 45.0
			for o: Array in mine:
				if o[0] == h[0]:
					continue
				for at in [c, c + n * minf(s, 45.0)]:
					# the wall of the other house nearest to it must be further than the own one
					var ot := Vector2(o[3].y, -o[3].x)
					var near := Geometry2D.get_closest_point_to_segment(at, o[2] - ot * o[4] * 0.5, o[2] + ot * o[4] * 0.5)
					var own := Geometry2D.get_closest_point_to_segment(at, h[2] - t * h[4] * 0.5, h[2] + t * h[4] * 0.5)
					if near.distance_to(at) < own.distance_to(at) + 0.3:
						ok = false
			for k: String in all:
				if k != h[0] and all[k][0][0].distance_to(c) < 40.0 and area(all[k][0]) > 9.0 and Geometry2D.is_point_in_polygon(c - n, all[k][0]):
					ok = false
			if ok:
				break
			m -= 0.25
		ends.append(maxf(m, 0.2))
	var w: float = h[4] + ends[0] + ends[1]
	var p0: Vector2 = h[2] - t * (h[4] * 0.5 + ends[0])
	var out := [p0.x, p0.y, t.x, t.y, w, n.x, n.y, ends[0] / w, 1.0 - ends[1] / w]
	for i in 5:
		out.append(reach.call(p0 + t * w * i * 0.25))
	if pieces.size() > 1:
		# at the end of a side piece only the middle of the front meets the footway
		for i in range(9, 14):
			if out[i] > 40.0:
				out[i] = out[11] + 3.0
	return out if out[11] > 2.0 and out[11] < 22.0 else []


## What stands there. A pair has two homes: each has its own drive at its outer end (just over half are paved right across),
## the rest behind a low wall, now and then a hedge or a fence. Shares as counted on this estate's streets, places by chance.
func _garden(h: Array, p: Array) -> String:
	var s := hs(p[0] * 0.173 + p[1] * 0.311) * 100.0
	var w: float = p[4]
	var out := PackedStringArray()
	var wall: String = ["red", "old", "yel", "red"][int(hs(s + 1.0) * 3.99)]
	for right in [false, true]:
		var k := s + (50.0 if right else 0.0)
		var q := func(t: float) -> String: return "%.3f" % (1.0 - t if right else t)
		var span := func(a: float, b: float) -> String: return "%.3f-%.3f" % ([1.0 - b, 1.0 - a] if right else [a, b])
		var past: float = (1.0 - p[8] if right else p[7]) * w          # metres beside the house
		var pave := pick(hs(k + 2.0), [[0, 0.4], [1, 0.27], [2, 0.18], [3, 0.15]])
		var kind: String = ["con", "blk", "gry", "tar"][pave]
		var gate := 0.0             # an addition with a garage door on that side: how far back
		for a: Array in h[6]:
			if a[5] == 1 and (a[1] > 0.0) == right and a[3] > 0.0:
				gate = a[3]
		var t1 := 0.44
		if hs(k + 3.0) < 0.5:
			out.append("%s:%s" % [kind, span.call(0.012, 0.44)])
			if hs(k + 4.0) < 0.35:
				out.append("/%s:%s:0.6:0-0.8" % [wall, q.call(0.005)])
		else:
			t1 = clampf(maxf(past, 2.7) / w, 0.1, 0.24)
			var on := gate if gate > 0.0 else (5.0 if past > 2.5 else 0.0)
			out.append("%s:%s%s" % [kind, span.call(0.012, t1), ":%.1f" % on if on > 0.0 and past > 2.4 else ""])
			var f := hs(k + 5.0)
			if f < 0.68:
				out.append("%s:%s:%.2f" % [wall, span.call(t1 + 0.015, 0.45), 0.5 + 0.35 * hs(k + 6.0)])
			elif f < 0.8:
				out.append("hed:%s:%.2f" % [span.call(t1 + 0.015, 0.45), 1.0 + 0.5 * hs(k + 6.0)])
			elif f < 0.92:
				out.append("%s:%s:1.1" % [["pan", "ptp", "pgr"][int(hs(k + 6.0) * 2.99)], span.call(t1 + 0.015, 0.45)])
			if hs(k + 7.0) < 0.6:
				out.append("bush:%s:%.2f:%.1f" % [q.call(lerpf(t1 + 0.06, 0.38, hs(k + 8.0))), 0.3 + 0.4 * hs(k + 9.0), 0.8 + 0.9 * hs(k + 10.0)])
			out.append("pth:%s" % span.call(0.455, 0.5))
		if hs(k + 11.0) < 0.3:
			out.append("bin:%s:0.93" % q.call(t1 * 0.5 + 0.2))
	if hs(s + 12.0) < 0.55:
		out.append("/%s:0.5:0.6:0-0.75" % wall)
	return " ".join(out)


## Lamps along the outer side of the street, poles along the other, each at the end of a plot, never before a drive.
func _posts(line: PackedVector2Array, gaps: Array) -> Array:
	var out := [PackedStringArray(), PackedStringArray()]
	var run := []
	for c: Vector2 in gaps:
		var at := 0.0
		var best := INF
		var where := 0.0
		var side := 0.0
		for i in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(c, line[i], line[i + 1])
			if q.distance_to(c) < best:
				best = q.distance_to(c)
				where = at + q.distance_to(line[i])
				side = signf((line[i + 1] - line[i]).cross(c - q))
			at += line[i].distance_to(line[i + 1])
		if best < 9.0 and where > 12.0 and where < _length(line) - 12.0:
			run.append([where, side, c])
	run.sort_custom(func(x, y): return x[0] < y[0])
	for e in [[1.0, 34.0], [-1.0, 38.0]]:
		var last := -INF
		for r in run:
			# (Wylie Road: the bend by Knights Road, where the inner footway is cut short by the walkers)
			if r[1] == e[0] and r[0] - last > e[1] and (r[2] as Vector2).distance_to(Vector2(1805.7, -3661.4)) > 12.0:
				last = r[0]
				if e[0] > 0.0:
					out[0].append("[\"%s\", %.1f, %.1f]" % ["plain" if hs(r[0]) < 0.6 else "swan", r[2].x, r[2].y])
				else:
					out[1].append("[%.1f, %.1f, 0]" % [r[2].x, r[2].y])
	return out


static func _length(line: PackedVector2Array) -> float:
	var s := 0.0
	for i in line.size() - 1:
		s += line[i].distance_to(line[i + 1])
	return s