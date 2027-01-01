extends RefCounted
class_name HouseTypes
## The shared house types of Medway. Type 1: the Victorian terrace with a bay (models/terrace.glb). Type 2: the small terrace straight on the pavement (models/small.glb).
## Type 3: one half of a 1930s pair (models/semi.glb). Type 4: post-war council house (models/council.glb). Type 5: 1960s to 1980s estate house (models/estate.glb).
##   warm()                once, on the main thread, before the first tile: loads the parts
##   list = from_kit(plan) the houses of HouseKit.plan(): every terrace_pair becomes two houses, every victorian_house one
##   node = build(list)    the drawing nodes of one tile; needs no tree, so it may run on the tile's worker
##   mirror nodes: see far_sets(list) and WetMirror.add_houses()
## A house is a Dictionary: at (Transform3D: middle of the front wall on the ground, x along the street, z out to the road; x and z may be stretched),
## garden (metres from the front wall to the garden wall, 0 none), row (a number the whole row shares), flip (door on the other side), type (1 to 5; missing: 1), left, right (true: end of the row),
## mix (a street's or town's own taste, a Dictionary of weights, every key may be missing; the same place still always gives the same house):
##   wall [6] stock yellow, brown stock, pale stock, red, dark red, orange red   painted 0..1 share of painted or rendered houses   paint [7] white brick, cream brick, pale blue brick, cream render, buff render, pebbledash, pink render
##   dress [5] stone, white, red brick, grey stone, cream   roof [6] slate, slate, brown concrete, red brown concrete, clay, dark concrete   style [3] sash, plastic, painted casements (type 3: casements, plastic, sash)
##   bay [2] kind of front   door [3]   front [4] wall, low wall and rail, hedge, open   dish 0..1
const PATHS := {"": "res://assets/models/types/terrace.glb", "s_": "res://assets/models/types/small.glb", "d_": "res://assets/models/types/semi.glb", "c_": "res://assets/models/types/council.glb", "e_": "res://assets/models/types/estate.glb"}   # the parts of type 2 are called s_.., of type 3 d_..
const CELL := 48.0
const NEAR := [40.0, 55.0, 75.0, 100.0]     # full parts up to here (Low .. Ultra), then the middle model
const MID := [110.0, 150.0, 200.0, 260.0]   # then the far one
const FAR := 480.0
static var plain := 1.0                     # share of NEAR and MID for types 4 and 5; smaller spares the processor some draw calls, the graphics card nothing
const WIDTH := 4.8
const DEPTH := 8.6
const SIZE := {1: Vector3(4.8, 7.35, 8.6), 2: Vector3(4.8, 6.6, 8.6), 3: Vector3(7.0, 6.85, 8.4), 4: Vector3(6.4, 6.5, 8.0), 5: Vector3(7.4, 6.05, 8.4)}   # width, height of the collision box, depth
static var _m := {}                         # part -> Mesh
static var _hull := {}                      # part one could walk into (bays, closed porches, the brick screen) -> its outline on the ground, x and z, and its top as the last entry's x
static var _span := {}                      # slab of a garden path or drive -> from x to x
static var wall_mat: ShaderMaterial
static var trim_mat: ShaderMaterial
static var _lock := Mutex.new()

static func warm() -> void:
	_lock.lock()
	if _m.is_empty():
		wall_mat = ShaderMaterial.new(); wall_mat.shader = load("res://shaders/house_wall.gdshader")
		wall_mat.set_shader_parameter("ch", load("res://assets/surf/wall_ch.webp")); wall_mat.set_shader_parameter("nra", load("res://assets/surf/wall_nra.webp"))
		trim_mat = ShaderMaterial.new(); trim_mat.shader = load("res://shaders/house_trim.gdshader")
		for pre: String in PATHS:
			var s := (load(PATHS[pre]) as PackedScene).instantiate()
			for n in s.find_children("*", "MeshInstance3D", true, false):
				var me: Mesh = (n as MeshInstance3D).mesh
				for k in me.get_surface_count(): me.surface_set_material(k, wall_mat if me.surface_get_material(k).resource_name == "wall" else trim_mat)
				_m[pre + String(n.name)] = me
			s.free()
		for part: String in _m.keys(): _prepare(part)
	_lock.unlock()

## Once a part is loaded (2.8): the windows of the end walls come forward, paths are parted from the walls beside them, and what is solid gets its outline.
static func _prepare(part: String) -> void:
	var b := part.trim_suffix("_m")
	if b == "end" or b == "s_end": _m[part] = _windows_out(_m[part])
	if b.contains("gpath_") or b.contains("gmpath_"):
		var name := part
		if not b.begins_with("e_") and b.contains("gpath_"):      # the slab follows the ground piece by piece, the low walls and fence beside it stay one straight piece
			name = part.replace("gpath_", "gslab_"); _m[name] = _some(_m[part], true); _m[part.replace("gpath_", "gside_")] = _some(_m[part], false)
		var bb := (_m[name] as Mesh).get_aabb(); _span[name] = Vector2(bb.position.x, bb.end.x)
	if b.begins_with("bay_") or b.begins_with("d_bay_") or b in ["c_door_2", "c_door_3", "e_door_2"]:
		var ps := PackedVector2Array(); var top := 0.0
		for v in (_m[part] as Mesh).get_faces():
			if v.z < 0.0 or (b == "c_door_2" and absf(v.x) < 2.55): continue
			if v.z > 0.3: top = maxf(top, v.y)
			if (v.y > 0.2 and v.y < 2.2) or b == "c_door_2": ps.append(Vector2(v.x, v.z))
		var side := Vector2(INF, -INF)
		for q in ps: side = Vector2(minf(side.x, q.x), maxf(side.y, q.x))
		for x in [side.x, side.y]: ps.append(Vector2(x, -0.7))      # back into the wall of the map, which may stand a little behind the model's
		var ring := Geometry2D.convex_hull(ps); ring.resize(ring.size() - 1); var i := 0
		while ring.size() > 4 and i < ring.size():      # corners that make less than 60 cm2 of difference are mouldings
			var p := ring[i]; var q := ring[i - 1]; var r := ring[(i + 1) % ring.size()]
			if absf((p - q).cross(r - q)) < 0.012: ring.remove_at(i); i = 0
			else: i += 1
		ring.append(Vector2(top, 0.0)); _hull[part] = ring

## The windows of an end wall were set 3 cm behind the plain side of the house, which hid their glass: 5 cm out, still 3 cm back from the bricks round them.
static func _windows_out(me: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for k in me.get_surface_count():
		var a := me.surface_get_arrays(k); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		for i in v.size():
			if u[i].x > 19.5 and u[i].x < 22.5: v[i].x += 0.05 * signf(v[i].x)
		a[Mesh.ARRAY_VERTEX] = v; out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(k, me.surface_get_material(k))
	return out

## Only the path (slot 7), or only what is not path, of a garden part.
static func _some(me: Mesh, path: bool) -> ArrayMesh:
	var out := ArrayMesh.new()
	for k in me.get_surface_count():
		var a := me.surface_get_arrays(k); var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var keep := PackedInt32Array()
		for i in range(0, ix.size(), 3):
			if (absf(u[ix[i]].x - 7.0) < 0.5) == path: keep.append_array([ix[i], ix[i + 1], ix[i + 2]])
		if keep.is_empty(): continue
		a[Mesh.ARRAY_INDEX] = keep; out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(out.get_surface_count() - 1, me.surface_get_material(k))
	return out

## From x to x of a house's path or drive, in metres from the middle of its front; ZERO without one.
static func path_span(e: Dictionary) -> Vector2:
	if float(e.get("garden", 0.0)) <= 0.9: return Vector2.ZERO
	var k := look(e); var f := "_m" if e.get("flip", false) else ""; var x := (e["at"] as Transform3D).basis.x.length()
	for p: Array in (k["all"] if k.has("all") else _parts(e, k)):
		if p[1] == 2 and (p[0] as String).contains("gpath_"): return _span[p[0] if _span.has(p[0]) else (p[0] as String).replace("gpath_", "gslab_")] * x
	return Vector2.ZERO

## The pieces of a path on the ground, see HouseSwap._path(): from joint to joint, leaning with the ground, the far end along the edge of the pavement.
static func _path(e: Dictionary) -> Array:
	var t: Transform3D = e["at"]; var w: Dictionary = e["path"]; var out := []; var n := t.basis.z.normalized(); var x := t.basis.x; var j: PackedVector2Array = w["joints"]
	var bx := x + (n * float(w["skew"]) + Vector3(0, w["lean"], 0)) * x.length(); var o := t.origin - (n * float(w["skew"]) + Vector3(0, w["lean"], 0)) * float(w["mid"])
	for i in j.size() - 1: out.append(Transform3D(Basis(bx, Vector3.UP, n * (j[i + 1].x - j[i].x) + Vector3(0, j[i + 1].y - j[i].y, 0)), o + n * j[i].x + Vector3(0, j[i].y, 0)))
	return out

## The solid sides and top of what stands out from the front, for the tile's collision: from 8 to 16 triangles for a house that has any.
static func solid(e: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Array in pieces(e)[0]:
		if p[2] != 0 or not _hull.has(p[0]): continue
		var r: PackedVector2Array = _hull[p[0]]; var t: Transform3D = p[1]; var n := r.size() - 1; var hi := r[n].x
		for i in n:
			var a := r[i]; var b := r[(i + 1) % n]
			if a.y < -0.6 and b.y < -0.6: continue      # the back
			var a0 := t * Vector3(a.x, -0.5, a.y); var b0 := t * Vector3(b.x, -0.5, b.y); var a1 := t * Vector3(a.x, hi, a.y); var b1 := t * Vector3(b.x, hi, b.y)
			out.append_array([a0, b0, b1, a0, b1, a1])
		for i in range(1, n - 1): out.append_array([t * Vector3(r[0].x, hi, r[0].y), t * Vector3(r[i].x, hi, r[i].y), t * Vector3(r[i + 1].x, hi, r[i + 1].y)])
	return out

static func h(a: float, b: float) -> float:
	var v := sin(a * 12.9898 + b * 78.233) * 43758.5453
	return v - floorf(v)

static func pick(r: float, weights: Array) -> int:
	var t := 0.0
	for w in weights: t += w
	r *= t
	for i in weights.size():
		r -= weights[i]
		if r < 0.0: return i
	return weights.size() - 1

## Everything that differs from house to house, from its place alone: the same place always gives the same house.
static func look(e: Dictionary) -> Dictionary:
	if e.get("type", 1) > 3: return _look45(e)
	var mx: Dictionary = e.get("mix", {}); var o: Vector3 = (e["at"] as Transform3D).origin; var own := 1.0 + floorf(h(snappedf(o.x, 0.25) * 0.173, snappedf(o.z, 0.25) * 0.311) * 999.0); var row: float = e.get("row", 0.0)
	var small: bool = e.get("type", 1) == 2; var rr := h(row, 1.0); var base: int = pick(rr, mx.get("wall", [34, 20, 12, 16, 10, 8] if small else [30, 15, 10, 22, 12, 11])); var wall := base        # one brick for the whole row ...
	if h(own, 2.0) < mx.get("painted", 0.34 if small else 0.20): wall = 8 + pick(h(own, 3.0), mx.get("paint", [28, 12, 7, 26, 12, 10, 5]))                      # ... and some painted or rendered since
	var dress := pick(h(row, 4.0), mx.get("dress", [35, 20, 30 if base < 3 else 0, 15])); if h(own, 5.0) < 0.35: dress = 1
	if wall >= 8 and dress == 2: dress = 1
	var roof := pick(h(own, 6.0), mx.get("roof", [46, 12, 16, 9, 3, 14])); var style := pick(h(own, 7.0), mx.get("style", [26, 56, 18])); var plastic := style == 1
	var door := pick(h(own, 8.0), mx.get("door", [38, 24, 38])); var frame := (pick(h(own, 9.0), [82, 0, 11, 7]) if plastic else pick(h(own, 9.0), [35, 40, 5, 0, 20]))
	var dc := (pick(h(own, 10.0), [8, 6, 8, 6, 0, 4, 5, 6, 8, 0, 42, 7]) if door == 2 else pick(h(own, 10.0), [14, 13, 9, 11, 7, 7, 8, 9, 8, 7, 2, 5]))
	var semi: bool = e.get("type", 1) == 3
	if semi:                                   # brick below, render or brick above, clay tiles
		base = pick(rr, mx.get("wall", [5, 0, 6, 34, 25, 30])); wall = base if h(own, 2.0) > mx.get("painted", 0.10) else 8 + pick(h(own, 3.0), mx.get("paint", [28, 12, 0, 26, 12, 10, 5]))
		dress = pick(h(row, 4.0), mx.get("dress", [18, 34, 22 if base == 3 else 0, 14, 26]))
		if h(own, 5.0) < 0.22 and dress != 2 and not mx.has("dress"): dress = pick(h(own, 5.5), [20, 45, 0, 10, 25])
		roof = pick(h(row, 6.0) if h(own, 6.5) > 0.25 else h(own, 6.0), mx.get("roof", [4, 0, 14, 28, 36, 18]))
	var gw := pick(h(own, 11.0), [45, 20, 15, 20]); var bin := pick(h(own, 12.0), [50, 15, 20, 15])
	return {"own": own, "style": style, "small": small, "pre": "s_" if small else ("d_" if semi else ""), "bay": pick(h(row, 13.0), mx.get("bay", [60, 40] if small or semi else [72, 28])), "door": door, "chimney": -1 if h(own, 14.0) < 0.10 else (1 if h(own, 15.0) < 0.35 else 0),
		"dish": h(own, 16.0) < mx.get("dish", 0.30), "rooflight": h(own, 17.0) < 0.13, "front": pick(h(own, 18.0), mx.get("front", [40, 22, 18, 20])), "bins": pick(h(own, 19.0), [30, 35, 35]),
		"custom": Color(wall + 32 * dress, roof + 8 * dc, frame + 8 * gw + 64 * bin + 256 * base, own)}

static func from_kit(plan: Dictionary) -> Array:
	var out: Array = []; var pairs: Array = []
	for it: Array in plan.get("inst", []):
		var t: Transform3D = it[1]; var g := 0.0 if it[3] else 3.05
		if it[0] == "terrace_pair":
			for k in 2: out.append({"at": Transform3D(t.basis, t * Vector3(-2.4 + 4.8 * k, 0, 0)), "garden": g, "flip": k == 1})
		elif it[0] == "semi_pair":
			var o: Vector3 = t.origin; var row := floorf(o.x) * 0.37 + floorf(o.z) * 0.73 + 0.5
			for k in 2: pairs.append({"at": Transform3D(t.basis, t * Vector3(-3.5 + 7.0 * k, 0, 0)), "garden": 0.0 if it[3] else 6.0, "flip": k == 0, "type": 3, "row": row, "left": false, "right": false})
		elif it[0] == "victorian_house": out.append({"at": t, "garden": g, "flip": false})
	rows(out)
	# a row without room for front gardens is the small terrace on the pavement
	var n := {}
	for e in out: n[e["row"]] = int(n.get(e["row"], 0)) + (1 if e["garden"] < 0.9 else -1)
	for e in out: e["type"] = 2 if n[e["row"]] > 0 else 1
	out.append_array(pairs); return out

## Finds which houses stand side by side: gives every row its number and marks its ends.
static func rows(list: Array) -> void:
	var at := {}
	for i in list.size():
		for s in [-1, 1]:
			var p: Vector3 = (list[i]["at"] as Transform3D) * Vector3(s * WIDTH * 0.5, 0, 0); var k := Vector2i(roundi(p.x), roundi(p.z))
			if not at.has(k): at[k] = []
			at[k].append([i, s, p])
	var next := {}
	for i in list.size():
		for s in [-1, 1]:
			var p: Vector3 = (list[i]["at"] as Transform3D) * Vector3(s * WIDTH * 0.5, 0, 0); var best := -1; var bd := 0.9
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					for q: Array in at.get(Vector2i(roundi(p.x) + dx, roundi(p.z) + dz), []):
						var d := Vector2(q[2].x - p.x, q[2].z - p.z).length()
						if q[0] != i and q[1] == -s and d < bd and (list[q[0]]["at"].basis.z as Vector3).normalized().dot((list[i]["at"].basis.z as Vector3).normalized()) > 0.95: best = q[0]; bd = d
			next[Vector2i(i, s)] = best; list[i]["left" if s < 0 else "right"] = best < 0
	for i in list.size():
		if list[i].has("row"): continue
		# to the left end of the row, then along it
		var a := i; var n := 0
		while next[Vector2i(a, -1)] >= 0 and n < 400 and not (n > 0 and a == i): a = next[Vector2i(a, -1)]; n += 1
		var o: Vector3 = list[a]["at"].origin; var row := floorf(o.x) * 0.37 + floorf(o.z) * 0.73; n = 0
		while a >= 0 and n < 400 and not list[a].has("row"): list[a]["row"] = row; a = next[Vector2i(a, 1)]; n += 1

static func _parts(e: Dictionary, k: Dictionary) -> Array:      # [[part, moved out to the garden wall?, stretched garden?], ...]
	var f := "_m" if e.get("flip", false) else ""; var p := []
	if k.has("all"): return p                  # types 4 and 5 bring their own list, see _look45()
	if k["small"]:
		p = [["s_body_%d" % k["bay"] + f, 0], ["s_upper_%d%d" % [k["bay"], k["style"]] + f, 0], ["s_front_%d" % k["style"] + f, 0], ["s_door_%d" % k["door"] + f, 0]]
		if k["chimney"] >= 0: p.append(["s_chimney_%d" % k["chimney"] + f, 0])
		if k["dish"]: p.append(["s_dish" + f, 0])
		if k["rooflight"]: p.append(["s_rooflight" + f, 0])
		if k["bins"] == 2: p.append(["s_bins_0" + f, 0])
		if e.get("right", false): p.append(["s_end", 0])
		if e.get("left", false): p.append(["s_end_m", 0])
		return p
	var pre: String = k["pre"]; p = [["body" + f, 0], ["upper_%d" % k["style"] + f, 0], ["bay_%d%d" % [k["bay"], k["style"]] + f, 0], ["door_%d" % k["door"] + f, 0]]
	if k["chimney"] >= 0: p.append(["chimney_%d" % k["chimney"] + f, 0])
	if k["dish"]: p.append(["dish" + f, 0])
	if k["rooflight"]: p.append(["rooflight" + f, 0])
	if e.get("right", false): p.append(["end", 0])
	if e.get("left", false): p.append(["end_m", 0])
	if float(e.get("garden", 0.0)) > 0.9:
		p.append(["gpath_%d" % (1 if k["front"] == 3 else 0) + f, 2])
		if k["front"] < 3: p.append(["gwall_%d" % k["front"] + f, 1])
		if k["bins"] > 0: p.append(["bins_%d" % (k["bins"] - 1) + f, 0])
	if pre != "":
		for q in p: q[0] = pre + q[0]
	return p

static func _place(e: Dictionary, how: int) -> Transform3D:
	var t: Transform3D = e["at"]; var sz := t.basis.z.length(); var g: float = e.get("garden", 0.0) / sz
	if how == 3:                               # the glazed porch beside a garage door: from the garage's side a little narrower, and less deep, so that it leaves the door free
		var from := 0.60 if e.get("flip", false) else -0.60
		return t * Transform3D(Basis.from_scale(Vector3(0.86, 1, 0.78)), Vector3(from * 0.14, 0, 0))
	if how > 0 and e.has("fall"):              # the garden follows the ground: "fall" = metres it rises to the pavement, "tilt" = and along the street, a metre
		var b := t.basis; b.x.y = float(e["tilt"]) * b.x.length(); b.y = Vector3.UP; var far := t.origin + t.basis.z * g
		if how == 1: return Transform3D(b, far - t.basis.z.normalized() * 0.12 + Vector3(0, e["fall"], 0))
		b.x.y = 0.0; b.z = t.basis.z * g + Vector3(0, e["fall"], 0); return Transform3D(b, t.origin)
	if how == 1: return t * Transform3D(Basis(), Vector3(0, 0, g - 0.12))
	if how == 2: return t * Transform3D(Basis.from_scale(Vector3(1, 1, g)), Vector3.ZERO)
	return t

## Everything one house draws: [[part, Transform3D, level 0 full 1 middle], ...] and its four numbers. (The game's way, see house_swap.gd; build() below is for a test scene.)
static func pieces(e: Dictionary) -> Array:
	var k := look(e); var f := "_m" if e.get("flip", false) else ""; var out := []; var way := _path(e) if e.has("path") else []
	for p: Array in (k["all"] if k.has("all") else _parts(e, k)):
		var lod: int = p[2] if k.has("all") else 0
		if lod > 1: continue
		if p[1] != 2 or way.is_empty():
			out.append([p[0], _place(e, p[1]), lod])
			continue
		var slab: String = (p[0] as String).replace("gpath_", "gslab_") if _m.has((p[0] as String).replace("gpath_", "gslab_")) else p[0]
		for t: Transform3D in way: out.append([slab, t, lod])
		if slab != p[0]: out.append([(p[0] as String).replace("gpath_", "gside_"), _place(e, 2), lod])
	if not k.has("all"):
		out.append([k["pre"] + "mid_%d" % k["bay"] + f, e["at"], 1])
		if not k["small"] and float(e.get("garden", 0.0)) > 0.9 and k["front"] < 3: out.append([k["pre"] + "gmid" + f, _place(e, 1), 1])
	return [out, k["custom"]]

## Parts too small to throw a shadow worth seeing.
static func flat(part: String) -> bool:
	var pt := part.trim_prefix("s_").trim_prefix("d_").trim_prefix("c_").trim_prefix("e_")
	for a in ["upper", "front", "dish", "rooflight", "gpath", "gslab", "gside", "win_", "gmpath", "gdrive", "gapron", "mgarage"]:
		if pt.begins_with(a): return true
	return false

## The house's wall and roof as today's far blocks show them: linear colours of shaders/house_look.gdshaderinc.
const WALLS := [[0.40, 0.29, 0.155], [0.34, 0.245, 0.135], [0.43, 0.33, 0.20], [0.27, 0.095, 0.058], [0.23, 0.078, 0.052], [0.31, 0.125, 0.078], [0.19, 0.115, 0.075], [0.24, 0.145, 0.085], [0.72, 0.69, 0.62], [0.62, 0.60, 0.50],
	[0.48, 0.56, 0.60], [0.68, 0.64, 0.54], [0.60, 0.50, 0.36], [0.46, 0.40, 0.32], [0.58, 0.40, 0.36], [0.25, 0.085, 0.055], [0.40, 0.285, 0.175], [0.265, 0.165, 0.105], [0.255, 0.125, 0.080], [0.165, 0.098, 0.066]]
const ROOFS := [[0.092, 0.102, 0.122], [0.115, 0.115, 0.13], [0.135, 0.092, 0.072], [0.17, 0.085, 0.058], [0.23, 0.075, 0.042], [0.10, 0.092, 0.088], [0.155, 0.148, 0.140], [0.165, 0.110, 0.075]]
static func colours(custom: Color) -> Array:
	var w: Array = WALLS[int(custom.r + 0.5) % 32 % 20]; var r: Array = ROOFS[int(custom.g + 0.5) % 8]
	return [Color(w[0], w[1], w[2]), Color(r[0], r[1], r[2])]

static func build(list: Array, quality := 2) -> Node3D:
	warm(); var root := Node3D.new(); root.name = "Houses"; var groups := {}
	for e: Dictionary in list:
		var o: Vector3 = e["at"].origin; var c := Vector2i(floori(o.x / CELL), floori(o.z / CELL)); var k := look(e); var f := "_m" if e.get("flip", false) else ""
		var all := []
		for p: Array in _parts(e, k): all.append([p[0], p[1], 0])
		if k.has("all"): all = k["all"]
		elif k["pre"] != "": all.append([k["pre"] + "mid_%d" % k["bay"] + f, 0, 1]); all.append([k["pre"] + "far_%d" % k["bay"] + f, 0, 2])
		else: all.append(["mid_%d" % k["bay"] + f, 0, 1]); all.append(["far" + f, 0, 2])
		if not k["small"] and float(e.get("garden", 0.0)) > 0.9 and k["front"] < 3: all.append([k["pre"] + "gmid" + f, 1, 1])
		for p: Array in all:
			var key := [c, p[2], p[0]]
			if not groups.has(key): groups[key] = []
			groups[key].append([_place(e, p[1]), k["custom"]])
	var mids := {}; var boxes := {}
	for e: Dictionary in list:
		var o: Vector3 = e["at"].origin; var c := Vector2i(floori(o.x / CELL), floori(o.z / CELL)); var b := AABB(o - Vector3(9, 1, 9), Vector3(18, 12, 18)).merge(AABB(e["at"] * Vector3(0, 0, -12.5), Vector3.ZERO))
		boxes[c] = (boxes[c] as AABB).merge(b) if boxes.has(c) else b
	for key: Array in groups:
		var c: Vector2i = key[0]; var lod: int = key[1]; var g: Array = groups[key]; var mid := (boxes[c] as AABB).get_center(); var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = _m[key[2]]; mm.instance_count = g.size()
		for i in g.size(): mm.set_instance_transform(i, Transform3D((g[i][0] as Transform3D).basis, (g[i][0] as Transform3D).origin - mid)); mm.set_instance_custom_data(i, g[i][1])
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.position = mid; n.custom_aabb = AABB((boxes[c] as AABB).position - mid, (boxes[c] as AABB).size)   # one box for all levels, so they change over at the same distance
		n.set_meta("lod", lod); n.set_meta("part", key[2]); root.add_child(n)
	set_quality(root, quality); return root

## Change-over distances and shadows for a preset; may be called again when the player changes it.
static func set_quality(root: Node3D, q: int) -> void:
	wall_mat.set_shader_parameter("simple", q == 0); trim_mat.set_shader_parameter("simple", q == 0)
	for n in root.get_children():
		var g := n as MultiMeshInstance3D
		if g == null: continue
		var l: int = g.get_meta("lod"); var part: String = g.get_meta("part"); var sh := plain if part.begins_with("c_") or part.begins_with("e_") else 1.0; g.visibility_range_begin = [0.0, NEAR[q] * sh, MID[q] * sh][l]; g.visibility_range_end = [NEAR[q] * sh, MID[q] * sh, FAR][l]
		# only what throws a shadow worth seeing
		var pt: String = (g.get_meta("part") as String).trim_prefix("s_").trim_prefix("d_").trim_prefix("c_").trim_prefix("e_"); var small := pt.begins_with("upper") or pt.begins_with("front") or pt.begins_with("dish") or pt.begins_with("rooflight") or pt.begins_with("gpath") or pt.begins_with("win_") or pt.begins_with("gmpath") or pt.begins_with("gdrive") or pt.begins_with("gapron") or pt.begins_with("mgarage")
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if l == 2 or small else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## Walls and tops as triangles for the tile's collision, one box a house, as HouseKit makes them (its own plan already holds these).
static func collision(list: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for e: Dictionary in list:
		var t: Transform3D = e["at"]; var z: Vector3 = SIZE[e.get("type", 1)]; var w := z.x * 0.5; var p := [Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(w, 0, -z.z), Vector3(-w, 0, -z.z)]; var lo := Vector3(0, -0.4, 0); var hi := Vector3(0, z.y, 0)
		for k in 4: var a: Vector3 = t * p[k]; var b: Vector3 = t * p[(k + 1) % 4]; out.append_array([a + lo, b + lo, b + hi, a + lo, b + hi, a + hi])
		out.append_array([t * p[0] + hi, t * p[1] + hi, t * p[2] + hi, t * p[0] + hi, t * p[2] + hi, t * p[3] + hi])
	return out

## Types 4 (post-war council house, models/council.glb, c_..) and 5 (1960s to 1980s estate house, models/estate.glb, e_..). "row" is one block: a pair or a short terrace; its two end houses have the door on the free side
## (flip on the left end). Type 5 may carry "beside": true where 2.8 m are free on its door side: then a garage may stand there. The list of parts comes along: "all" = [[part, as in _place(), level], ...].
static func _look45(e: Dictionary) -> Dictionary:
	var mx: Dictionary = e.get("mix", {}); var o: Vector3 = (e["at"] as Transform3D).origin; var own := 1.0 + floorf(h(snappedf(o.x, 0.25) * 0.173, snappedf(o.z, 0.25) * 0.311) * 999.0); var row: float = e.get("row", 0.0)
	var c: bool = e["type"] == 4; var f := "_m" if e.get("flip", false) else ""; var l: bool = e.get("left", false); var r: bool = e.get("right", false); var free: bool = l if e.get("flip", false) else r; var g: float = e.get("garden", 0.0); var all := []
	var base: int = [16, 17, 18, 19, 5, 7][pick(h(row, 1.0), mx.get("wall", [22, 30, 20, 14, 4, 10] if c else [34, 20, 24, 8, 8, 6]))]; var wall := base
	if h(own, 2.0) < mx.get("painted", 0.13 if c else 0.06): wall = 8 + pick(h(own, 3.0), mx.get("paint", [26, 18, 4, 30, 8, 14, 0]))
	var under: int = {16: 2, 17: 7, 18: 6, 19: 6}.get(base, base)       # the nearest brick the third number has room for
	var up: int; var dress: int
	if c:                                      # upper floor: brick, or rendered or tile-hung for the whole block
		up = pick(h(row, 13.0), mx.get("bay", [72, 28])); dress = [1, 3, 4, 5, 6][pick(h(row, 4.0), [20, 14, 30, 22, 14])]
		if h(own, 5.0) < 0.25: dress = [1, 4][pick(h(own, 5.5), [60, 40])]
	else:                                      # upper floor: clad, a panel between the floors, plain brick
		up = pick(h(row, 13.0) if h(own, 13.5) > 0.18 else h(own, 13.0), mx.get("bay", [52, 36, 12])); dress = [5, 6, 7, 1][pick(h(row, 4.0), [34, 18, 40, 8])]
		if h(own, 5.0) < 0.28: dress = [5, 6, 7, 1][pick(h(own, 5.5), [14, 8, 54, 24])]
	var roof: int = [2, 3, 5, 6, 7][pick(h(row, 6.0) if h(own, 6.5) > 0.14 else h(own, 6.0), mx.get("roof", [26, 24, 24, 12, 14]))]
	var style := pick(h(own, 7.0), mx.get("style", [20, 52, 28] if c else [24, 40, 36])); var frame := pick(h(own, 9.0), [58, 24, 0, 18] if style == 0 else [80, 0, 8, 12])
	var door := pick(h(own, 8.0), mx.get("door", [38, 22, 24, 16] if c else [30, 38, 32])); var plastic: bool = (door >= 2) if c else door == 1
	var dc := (pick(h(own, 10.0), [8, 6, 8, 8, 0, 4, 5, 6, 8, 0, 40, 7]) if plastic else pick(h(own, 10.0), [13, 7, 9, 12, 9, 6, 13, 9, 8, 6, 4, 4]))
	var gw := pick(h(own, 11.0), [58, 14, 14, 14]); var bin := pick(h(own, 12.0), [50, 15, 20, 15]); var ch := h(own, 14.0); var pre := "c_" if c else "e_"
	var add := func(p: String, how := 0, lod := 0) -> void: all.append([pre + p, how, lod])
	if c:
		var hip := 1 if h(row, 20.0) < 0.42 and free and not (l and r) else 0; var front := pick(h(own, 18.0), mx.get("front", [34, 18, 22, 26])); var sur := 1 if h(row, 21.0) < 0.35 else 0
		add.call("body_%d" % up + f); add.call("roof_%d" % hip + f); add.call("upper_%d%d" % [sur, style] + f); add.call("door_%d" % door + f); add.call("chimney_%d" % (1 if ch < 0.35 else 0) + f)
		if hip == 1: add.call("end_1" + f)
		else:
			if r: add.call("end_0")
			if l: add.call("end_0_m")
		if g > 0.9:
			add.call("gpath_%d" % (1 if front == 3 else 0) + f, 2)
			if front < 3: add.call("gwall_%d" % front + f, 1)
			add.call("gmpath_%d" % (1 if front == 3 else 0) + f, 2, 1)
			if front == 0 or front == 2: add.call("gmid_%d" % front + f, 1, 1)
			if h(own, 19.0) > 0.35: add.call("bins_%d" % (1 if h(own, 19.0) > 0.70 else 0) + f)
		add.call("mid_%d%d" % [hip, up] + f, 0, 1); add.call("far_%d%d" % [hip, up] + f, 0, 2)
	else:
		var beside: bool = e.get("beside", false) and free; var inside := 0 if h(row, 20.0) < (0.50 if beside or free else 0.30) else 1; var gd := pick(h(own, 21.0), [44, 30, 26]); beside = beside and inside == 1 and h(own, 22.0) < 0.85
		var dr := door if inside == 0 or door > 0 else 1; var paved := h(own, 18.0) < 0.22 and inside == 0
		add.call("body" + f)
		if f == "" or r: add.call("pipe" + f)          # two neighbours share one
		add.call("clad_%d" % up + f); add.call("ground_%d" % inside + f); add.call("win_%d%d%d" % [inside, 1 if up == 1 else 0, style] + f); add.call("door_%d" % dr + f, 3 if dr == 2 and inside == 0 else 0)
		if inside == 0: add.call("garage_%d" % gd + f); add.call("mgarage_%d" % (1 if gd == 1 else 0) + f, 0, 1)
		if beside: add.call("side_%d" % gd + f); add.call("midside" + f, 0, 1); add.call("farside" + f, 0, 2)
		if r: add.call("end")
		if l: add.call("end_m")
		if ch < 0.62: add.call("chimney_%d" % (1 if ch < 0.16 else 0) + f); add.call("mchimney" + f, 0, 1)
		if g > 0.9:
			add.call("gpath_%d" % (3 if paved else (0 if inside == 0 else 1)) + f, 2)
			if beside: add.call("gdrive" + f, 2); add.call("gapron" + f); add.call("gdrive" + f, 2, 1); add.call("gapron" + f, 0, 1)
			add.call("gmpath_%d" % (3 if paved else (0 if inside == 0 else 1)) + f, 2, 1)
			if not paved and h(own, 23.0) < 0.38: add.call("gwall_%d" % (0 if h(own, 23.0) < 0.24 else 1) + f, 1)
			if h(own, 19.0) > 0.62: add.call("bins_%d" % (1 if h(own, 19.0) > 0.82 else 0) + f)
		add.call("mid_%d%d" % [inside, up] + f, 0, 1); add.call("far_%d%d" % [inside, up] + f, 0, 2)
	if h(own, 16.0) < mx.get("dish", 0.34 if c else 0.26): add.call("dish" + f)
	if h(own, 17.0) < 0.07: add.call("rooflight" + f)
	return {"own": own, "style": style, "small": true, "pre": pre, "bay": up, "door": door, "front": 3, "all": all, "custom": Color(wall + 32 * dress, roof + 8 * dc, frame + 8 * gw + 64 * bin + 256 * under, own)}

## Which houses a neighbourhood has, as the owner confirmed on 30 Dec 2026: 4 council, 5 estate, 3 1930s semis, 1 Victorian terraces. x, z: the middles of scripts/random_place.gd.
const AGES := [["Twydall", 3680, 1650, 4], ["Parkwood", 4520, 4600, 5], ["Lordswood", 1090, 5490, 5], ["Walderslade", -230, 5500, 5], ["Hempstead", 2950, 5000, 5], ["Wigmore", 3850, 4350, 5], ["Darland", 2240, 2170, 3], ["Luton", 650, 1950, 1]]
## The type for a place, 0 where nobody has said (keep today's houses). others: middles of the other named places (Vector2), so that a house nearer to one of those stays as it is. reach is a judgement, the map has no borders.
static func age_at(x: float, z: float, others: Array = [], reach := 900.0) -> int:
	var best := reach; var t := 0; var p := Vector2(x, z)
	for a: Array in AGES:
		var d := p.distance_to(Vector2(a[1], a[2]))
		if d < best: best = d; t = a[3]
	for o: Vector2 in others:
		if p.distance_to(o) < best: return 0
	return t
