class_name Nav
extends RefCounted
## The whole drivable road network (data/nav.json) and the sat nav: shortest-time routes that obey
## one-way streets, and turn-by-turn directions along them.

var ready := false
var nodes := PackedVector2Array()        # junction positions (m)
var e_a := PackedInt32Array()
var e_b := PackedInt32Array()
var e_dir := PackedInt32Array()          # 1: a->b only, -1: b->a only, 0: both
var e_cls := PackedInt32Array()          # 0 motorway/trunk, 1 primary/secondary, 2 tertiary, 3 local, 4 service
var e_name := PackedInt32Array()
var e_p0 := PackedInt32Array()
var e_pn := PackedInt32Array()
var e_len := PackedFloat32Array()
var pts := PackedVector2Array()
var names := PackedStringArray()
var adj := []                            # node -> PackedInt32Array of edge ids touching it
var lines := []                          # per class: PackedVector2Array for draw_multiline
var places := []                         # [name, kind, Vector2, ground]
## The towns and villages of the starting menu, [name, "town", Vector2], for the map's search only: places.json has no towns.
var towns := []
var segments := {}
var streets := []
var _grid := {}                          # 200 m cells -> node ids

const SPEEDS := [27.0, 15.0, 12.5, 9.0, 5.0]   # m/s used to cost each class
const ACROSS := 6.0        # metres a road square to the car's heading counts as farther away
const FOLLOW_AHEAD := 60.0 # how far along the route the car can have got since the last look
const REJOIN := 12.0       # within this of a later part of the route, driving along it, the car has taken a short cut

## Pieces of data/nav.json that the rebuilt streets have closed to cars. They stay out of the graph, the snapping and the
## map's roads. Each is named by a point of its own line (decimetres, as in the file; no junction with a road that stays open),
## not by its number, so they stay closed when tools/build-tiles.ps1 writes nav.json again. tools/satnav_walls_test.gd looks
## after them and searches for more.
const CLOSED := {
	Vector2i(-13981, 5709): "St Margaret's Banks, Rochester: a raised walk behind a wall and railings",
	Vector2i(-14436, 5318): "its west end, up from the High Street",
	Vector2i(-14461, 5486): "the lane behind it, which has no other way out",
	Vector2i(-14058, 5220): "yard north of the High Street, shut by a wall at its mouth",
	Vector2i(-14168, 5410): "the 7 m from the High Street to that wall",
	Vector2i(-11418, 7178): "St Margaret's Banks, the east half: a railed walk from the High Street on",
	Vector2i(-11878, 7058): "St Margaret's Banks, the east half, on to its west end with the bollards",
	Vector2i(-11610, 7176): "the lane behind it, which has no other way out",
	Vector2i(-13803, 5378): "Lyon Court, the yard behind the houses: joined to no other road",
	Vector2i(-13792, 5366): "Lyon Court",
	Vector2i(-13748, 5331): "Lyon Court",
	Vector2i(-13682, 5403): "Lyon Court",
	Vector2i(-13922, 5271): "Lyon Court (its blind end)",
	Vector2i(-16343, 3612): "Eastgate Court, Rochester: the arch from the High Street is too narrow for cars; the way in is Eastgate Terrace",
	Vector2i(9758, 4993): "passage through the houses at 497 Canterbury Street, built up",
	Vector2i(-33590, 4571): "Cuxton Road, the fuel station: a way past its shop, too narrow for a car",
	Vector2i(-3234, 1012): "Dock Road, the fuel station: a way through its shop, and the stub that led to it",
	Vector2i(-41715, -9429): "Watling Street, Strood, the fuel station: a way against a post of the canopy",
	Vector2i(-10563, -12323): "Anthonys Way, the fuel station: a way through a pump",
	Vector2i(130029, 51518): "Sittingbourne, the fuel station in the west: a way through the pumps",
	Vector2i(-10511, -12312): "Anthonys Way, the fuel station: a way through the car wash",
	Vector2i(15172, 14607): "Nelson Road, the fuel station: a way against its shop",
	Vector2i(-18896, 745): "College Yard, Rochester, the west half: the cathedral's front stands on it",
	Vector2i(-18166, 1166): "the lane from Deanery Gate through the north side of Rochester Cathedral",
	Vector2i(-18116, 1580): "what that lane led to",
	Vector2i(-17937, 1579): "what that lane led to",
}


func load_all() -> void:
	var f := FileAccess.open("res://data/nav.json", FileAccess.READ)
	if f == null:
		return
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var nd: Array = d.nodes
	nodes.resize(nd.size() / 2)
	for i in nodes.size():
		nodes[i] = Vector2(nd[i * 2], nd[i * 2 + 1]) * 0.1
	var pp: Array = d.pts
	pts.resize(pp.size() / 2)
	for i in pts.size():
		pts[i] = Vector2(pp[i * 2], pp[i * 2 + 1]) * 0.1
	names = PackedStringArray(d.names)
	for i in names.size(): names[i] = FuelStations.plain(names[i])
	var ed: Array = d.edges
	var ne := ed.size() / 8
	for arr in [e_a, e_b, e_dir, e_cls, e_name, e_p0, e_pn]:
		arr.resize(ne)
	e_len.resize(ne)
	adj.resize(nodes.size())
	for i in nodes.size():
		adj[i] = PackedInt32Array()
	for c in 5:
		lines.append(PackedVector2Array())
	var indexed := {}
	for i in ne:
		var o := i * 8
		e_a[i] = ed[o]; e_b[i] = ed[o + 1]; e_dir[i] = ed[o + 2]; e_cls[i] = ed[o + 3]
		e_name[i] = ed[o + 4]; e_p0[i] = ed[o + 5]; e_pn[i] = ed[o + 6]; e_len[i] = maxf(float(ed[o + 7]) * 0.1, 0.5)
		var shut := false
		for k in range(e_p0[i], e_p0[i] + e_pn[i]):
			shut = shut or CLOSED.has(Vector2i(pp[k * 2], pp[k * 2 + 1]))
		if not shut:
			_open(i)
		var nm := names[e_name[i]]
		var centre := pts[e_p0[i] + e_pn[i]/2]
		var key := nm + str(Vector2i((centre/1800.0).floor()))
		if nm != "" and not indexed.has(key):      # a closed street can still be looked up: the way there ends at the nearest road
			indexed[key] = true
			streets.append([nm, "road", centre, 0.0])
	for i in nodes.size():
		if adj[i].is_empty():      # only closed pieces met here
			continue
		var c := Vector2i(floori(nodes[i].x / 200.0), floori(nodes[i].y / 200.0))
		if not _grid.has(c):
			_grid[c] = PackedInt32Array()
		_grid[c].append(i)
	var pf := FileAccess.open("res://data/places.json", FileAccess.READ)
	if pf:
		for p in JSON.parse_string(pf.get_as_text()):
			places.append([p[0], p[1], Vector2(p[2], p[3]) * 0.1, float(p[4]) * 0.1])
	for place in [["Rochester Corn Exchange","landmark",Vector2(-1844,-23)],["Robson","landmark",Vector2(1009.6,578.2)],
			["The Victorian Ropery","landmark",Vector2(-328,-155)],["Covered Slipways","landmark",Vector2(-171,-748)],
			["Mountbatten House","landmark",Vector2(-369,667)],["Fort Amherst","landmark",Vector2(-287,295)],
			["Gun Wharf – Medway Council","landmark",Vector2(-407,108)]]:
		places.append([place[0],place[1],place[2],0.0])
	for town in [["Rochester", Vector2(-1806, 144)], ["Strood", Vector2(-2357, -313)], ["Chatham", Vector2(-281.8, 598.5)], ["Gillingham", Vector2(2138.3, 693.2)],
			["Rainham", Vector2(5488, 3095)], ["Walderslade", Vector2(-201.8, 5672.2)], ["Hoo St Werburgh", Vector2(2362, -3095)], ["Isle of Grain", Vector2(12782, -7406)]]:
		towns.append([town[0], "town", town[1], 0.0])
	places = FuelStations.on_map(places)
	ready = true


## Link i goes into the graph, the 100 m squares and the map's lines.
func _open(i: int) -> void:
	adj[e_a[i]].append(i)
	adj[e_b[i]].append(i)
	var L: PackedVector2Array = lines[e_cls[i]]
	for k in range(e_p0[i], e_p0[i] + e_pn[i] - 1):
		var a := pts[k]
		var b := pts[k + 1]
		var lo := Vector2i((a.min(b) / 100.0).floor())
		var hi := Vector2i((a.max(b) / 100.0).floor())
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				var cell := Vector2i(x, y)
				if not segments.has(cell):
					segments[cell] = PackedInt32Array()
				segments[cell].append(i)
				segments[cell].append(k)
		L.append(a); L.append(b)
	lines[e_cls[i]] = L


func nearest_node(p: Vector2) -> int:
	var best := -1
	var bd := INF
	var c := Vector2i(floori(p.x / 200.0), floori(p.y / 200.0))
	for r in 6:
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var cell := c + Vector2i(dx, dz)
				if not _grid.has(cell):
					continue
				for n in _grid[cell]:
					var d := nodes[n].distance_squared_to(p)
					if d < bd:
						bd = d
						best = n
		if best >= 0 and r >= 1:
			break
	return best


## Points of edge e, in the direction leaving node `from`.
func edge_points(e: int, from: int) -> PackedVector2Array:
	var out := pts.slice(e_p0[e], e_p0[e] + e_pn[e])
	if from != e_a[e]:
		out.reverse()
	return out


## Fastest route from p to q: [{"pts": PackedVector2Array, "steps": [[pos, text, turn]], "length": m}] or {}.
func route(p: Vector2, fwd: Vector2, q: Vector2) -> Dictionary:
	if not ready:
		return {}
	var a := snap(p, fwd)
	var b := snap(q)
	if a.is_empty() or b.is_empty():
		return {}
	# Split only for this synchronous search. Restore the graph before returning.
	var n := nodes.size()
	var m := e_a.size()
	var count := pts.size()
	var kept := {}      # junction -> its links before the split
	var s: int
	var t: int
	if a.e == b.e:
		var a_first: bool = a.k < b.k or (a.k == b.k and a.d <= b.d)
		var ids := _split(a.e, [a, b] if a_first else [b, a], kept)
		s = ids[0 if a_first else 1]
		t = ids[1 if a_first else 0]
	else:
		s = _split(a.e, [a], kept)[0]
		t = _split(b.e, [b], kept)[0]
	var result := _search(a.point,fwd,b.point,s,t)
	for u in kept:
		adj[u] = kept[u]
	for arr in [e_a,e_b,e_cls,e_name,e_dir,e_len,e_p0,e_pn]:
		arr.resize(m)
	pts.resize(count)
	adj.resize(n)
	nodes.resize(n)
	return result

func snap(p: Vector2, heading := Vector2.ZERO) -> Dictionary:
	var best := {}
	var score := INF
	var c := Vector2i((p/100.0).floor())
	for r in 12:
		for x in range(-r,r+1):
			for y in range(-r,r+1):
				if maxi(absi(x),absi(y)) != r: continue
				var list: PackedInt32Array = segments.get(c+Vector2i(x,y),PackedInt32Array())
				for i in range(0,list.size(),2):
					var e := list[i]
					var k := list[i+1]
					var v := pts[k+1]-pts[k]
					if v.length_squared()<0.001: continue
					var q := Geometry2D.get_closest_point_to_segment(p,pts[k],pts[k+1])
					var cost := p.distance_to(q)
					var along := heading.dot(v.normalized())
					if along*e_dir[e] < -0.4: cost += 5.0
					# a road that crosses over, under or at a junction is not the one the car is on
					cost += absf(heading.cross(v.normalized())) * ACROSS
					if cost < score:
						score = cost
						best = {"e":e,"k":k,"point":q,"d":pts[k].distance_to(q)}
		if score < r*100.0: break
	return best


## Where the car is on `line`: x = the piece (point x to point x + 1), y = metres off it, z = metres along that piece.
## `at` is the z of the last look (the line starts with the piece found then). Only the next FOLLOW_AHEAD metres
## count, so a later part of the route that crosses over or under this road is not taken for it.
static func follow(line: PackedVector2Array, at: float, cp: Vector2) -> Vector3:
	var best := Vector3(0, INF, 0)
	var score := INF
	var start := -at      # of piece i, metres ahead of the last look
	for i in line.size() - 1:
		if i > 0 and start > FOLLOW_AHEAD:
			break
		var a := line[i]
		var L := a.distance_to(line[i + 1])
		var b := line[i + 1]
		if start + L > FOLLOW_AHEAD:
			b = a.lerp(b, clampf((FOLLOW_AHEAD - start) / L, 0.0, 1.0))
		var q := Geometry2D.get_closest_point_to_segment(cp, a, b)
		var d := q.distance_to(cp)
		var z := a.distance_to(q)
		var sc := d + maxf(start + z, 0.0) * 0.05   # of two parts as near, the next one
		if sc < score:
			score = sc
			best = Vector3(i, d, z)
		start += L
	return best


## The nearest later part of the route the car is driving along, as follow() gives it (y = INF if there is none).
static func rejoin(line: PackedVector2Array, cp: Vector2, fwd: Vector2) -> Vector3:
	var best := Vector3(0, INF, 0)
	for i in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(cp, line[i], line[i + 1])
		var d := q.distance_to(cp)
		if d < minf(best.y, REJOIN) and (line[i + 1] - line[i]).normalized().dot(fwd) > 0.7:
			best = Vector3(i, d, line[i].distance_to(q))
	return best

## Cuts link e at `hits` (in order from its first end) and returns the junction id of each. The whole link leaves the
## graph for this search: with it still there a route could run to the next junction and back over its own start.
func _split(e: int, hits: Array, kept: Dictionary) -> PackedInt32Array:
	var ids := PackedInt32Array()
	var from := e_a[e]
	var line := PackedVector2Array([pts[e_p0[e]]])
	var next := e_p0[e] + 1
	var cut := false
	for hit in hits:
		var at: Vector2 = hit.point
		if nodes[e_a[e]].distance_to(at) < 0.1:
			ids.append(e_a[e])
			continue
		if nodes[e_b[e]].distance_to(at) < 0.1:
			ids.append(e_b[e])
			continue
		if not cut:
			cut = true
			for u in [e_a[e], e_b[e]]:
				if not kept.has(u):
					kept[u] = (adj[u] as PackedInt32Array).duplicate()
				var rest := PackedInt32Array()
				for o in adj[u]:
					if o != e: rest.append(o)
				adj[u] = rest
		var id := nodes.size()
		nodes.append(at)
		adj.append(PackedInt32Array())
		line.append_array(pts.slice(next, hit.k + 1))
		next = hit.k + 1
		if line.size() > 1 and line[-1].distance_to(at) < 0.05: line[-1] = at
		else: line.append(at)
		_link(e, from, id, line)
		from = id
		line = PackedVector2Array([at])
		ids.append(id)
	if cut:
		if next < e_p0[e] + e_pn[e] - 1 and line[0].distance_to(pts[next]) < 0.05: next += 1
		line.append_array(pts.slice(next, e_p0[e] + e_pn[e]))
		_link(e, from, e_b[e], line)
	return ids

func _link(e:int,a:int,b:int,line:PackedVector2Array) -> void:
	var length := 0.0
	for j in range(1,line.size()): length += line[j].distance_to(line[j-1])
	adj[a].append(e_a.size())
	adj[b].append(e_a.size())
	e_a.append(a)
	e_b.append(b)
	e_cls.append(e_cls[e])
	e_name.append(e_name[e])
	e_dir.append(e_dir[e])
	e_p0.append(pts.size())
	e_pn.append(line.size())
	e_len.append(length)
	pts.append_array(line)


func _search(p:Vector2,fwd:Vector2,q:Vector2,s:int,t:int) -> Dictionary:
	if s < 0 or t < 0:
		return {}
	var n := nodes.size()
	var g := PackedFloat32Array()
	g.resize(n)
	g.fill(INF)
	var came := PackedInt32Array()
	came.resize(n)
	came.fill(-1)
	var closed := PackedByteArray()
	closed.resize(n)
	var heap := []   # [f, node] binary heap
	g[s] = 0.0
	_push(heap, [nodes[s].distance_to(nodes[t]) / 27.0, s])
	var found := false
	while not heap.is_empty():
		var top: Array = _pop(heap)
		var u: int = top[1]
		if closed[u]:
			continue
		closed[u] = 1
		if u == t:
			found = true
			break
		for e in adj[u]:
			var v: int
			if e_a[e] == u:
				if e_dir[e] == -1:
					continue
				v = e_b[e]
			else:
				if e_dir[e] == 1:
					continue
				v = e_a[e]
			if closed[v]:
				continue
			var cost: float = e_len[e] / SPEEDS[e_cls[e]] + 2.0
			if u == s:
				# starting off backwards means a U-turn
				var ep := edge_points(e, u)
				if ep.size() > 1 and (ep[1] - ep[0]).normalized().dot(fwd) < -0.3:
					cost += 25.0
			var ng: float = g[u] + cost
			if ng < g[v]:
				g[v] = ng
				came[v] = e
				_push(heap, [ng + nodes[v].distance_to(nodes[t]) / 27.0, v])
	if not found:
		return {}
	var chain := []
	var cur := t
	while cur != s:
		var e := came[cur]
		var prev := e_a[e] if e_b[e] == cur else e_b[e]
		if e_a[e] == e_b[e]:
			break
		chain.push_front([e, prev])
		cur = prev
	var line := PackedVector2Array([p])
	var steps := []
	var total := 0.0
	for i in chain.size():
		var e: int = chain[i][0]
		var ep := edge_points(e, chain[i][1])
		if i > 0:
			var pe: int = chain[i - 1][0]
			var prev_pts := edge_points(pe, chain[i - 1][1])
			var din := (prev_pts[prev_pts.size() - 1] - prev_pts[maxi(prev_pts.size() - 2, 0)]).normalized()
			var dout := (ep[mini(1, ep.size() - 1)] - ep[0]).normalized()
			var ang := rad_to_deg(din.angle_to(dout))   # + is a right turn (z points south)
			var nm := names[e_name[e]]
			var renamed := nm != names[e_name[pe]] and nm != ""
			var branches := 0
			for o in adj[chain[i][1]]:
				if o != pe:
					branches += 1
			if (absf(ang) > 35.0 and branches > 1) or (renamed and branches > 1 and absf(ang) > 12.0):
				var word := "Continue"
				if ang > 120.0: word = "Turn sharp right"
				elif ang > 35.0: word = "Turn right"
				elif ang > 12.0: word = "Bear right"
				elif ang < -120.0: word = "Turn sharp left"
				elif ang < -35.0: word = "Turn left"
				elif ang < -12.0: word = "Bear left"
				steps.append([ep[0], word + (" onto " + nm if nm != "" else ""), ang])
		for k in range(1, ep.size()):
			total += ep[k].distance_to(ep[k - 1])
		line.append_array(ep.slice(1))
	if line[-1] != q: line.append(q)
	steps.append([q, "You have arrived", 0.0])
	return {"pts": line, "steps": steps, "length": total}


func _push(h: Array, item: Array) -> void:
	h.append(item)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if h[p][0] <= h[i][0]:
			break
		var tmp = h[p]; h[p] = h[i]; h[i] = tmp
		i = p


func _pop(h: Array) -> Array:
	var top: Array = h[0]
	var last: Array = h.pop_back()
	if h.is_empty():
		return top
	h[0] = last
	var i := 0
	var n := h.size()
	while true:
		var l := i * 2 + 1
		var r := l + 1
		var m := i
		if l < n and h[l][0] < h[m][0]: m = l
		if r < n and h[r][0] < h[m][0]: m = r
		if m == i:
			break
		var tmp = h[m]; h[m] = h[i]; h[i] = tmp
		i = m
	return top
