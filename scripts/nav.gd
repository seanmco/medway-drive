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
var segments := {}
var streets := []
var _grid := {}                          # 200 m cells -> node ids

const SPEEDS := [27.0, 15.0, 12.5, 9.0, 5.0]   # m/s used to cost each class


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
		adj[e_a[i]].append(i)
		adj[e_b[i]].append(i)
		var L: PackedVector2Array = lines[e_cls[i]]
		for k in range(e_p0[i], e_p0[i] + e_pn[i] - 1):
			var a := pts[k]
			var b := pts[k+1]
			var lo := Vector2i((a.min(b)/100.0).floor())
			var hi := Vector2i((a.max(b)/100.0).floor())
			for x in range(lo.x, hi.x+1):
				for y in range(lo.y, hi.y+1):
					var cell := Vector2i(x,y)
					if not segments.has(cell):
						segments[cell] = PackedInt32Array()
					segments[cell].append(i)
					segments[cell].append(k)
			L.append(pts[k]); L.append(pts[k + 1])
		lines[e_cls[i]] = L
		var nm := names[e_name[i]]
		var centre := pts[e_p0[i] + e_pn[i]/2]
		var key := nm + str(Vector2i((centre/1800.0).floor()))
		if nm != "" and not indexed.has(key):
			indexed[key] = true
			streets.append([nm, "road", centre, 0.0])
	for i in nodes.size():
		var c := Vector2i(floori(nodes[i].x / 200.0), floori(nodes[i].y / 200.0))
		if not _grid.has(c):
			_grid[c] = PackedInt32Array()
		_grid[c].append(i)
	var pf := FileAccess.open("res://data/places.json", FileAccess.READ)
	if pf:
		for p in JSON.parse_string(pf.get_as_text()):
			places.append([p[0], p[1], Vector2(p[2], p[3]) * 0.1, float(p[4]) * 0.1])
	for place in [["Rochester Corn Exchange","landmark",Vector2(-1844,-23)],["KFC Gillingham","food",Vector2(1014.3,583.3)],["Robson","landmark",Vector2(1014.3,583.3)],
			["The Victorian Ropery","landmark",Vector2(-328,-155)],["Covered Slipways","landmark",Vector2(-171,-748)],
			["Mountbatten House","landmark",Vector2(-369,667)],["Fort Amherst","landmark",Vector2(-287,295)],
			["Gun Wharf – Medway Council","landmark",Vector2(-407,108)]]:
		places.append([place[0],place[1],place[2],0.0])
	ready = true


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
	var s := _split(a)
	var t := _split(b)
	if a.e == b.e and s >= n and t >= n:
		var forward: bool = a.k < b.k or (a.k == b.k and a.d <= b.d)
		var first := a if forward else b
		var last := b if forward else a
		var part := pts.slice(first.k+1,last.k+1)
		part.insert(0,first.point)
		part.append(last.point)
		_link(a.e,s if forward else t,t if forward else s,part)
	var result := _search(a.point,fwd,b.point,s,t)
	for i in range(e_a.size()-1,m-1,-1):
		for u in [e_a[i],e_b[i]]:
			adj[u].resize(adj[u].size()-1)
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
					if heading.dot(v.normalized())*e_dir[e] < -0.4: cost += 5.0
					if cost < score:
						score = cost
						best = {"e":e,"k":k,"point":q,"d":pts[k].distance_to(q)}
		if score < r*100.0: break
	return best


func _split(hit: Dictionary) -> int:
	var e: int = hit.e
	for u in [e_a[e],e_b[e]]:
		if nodes[u].distance_to(hit.point)<0.1: return u
	var id := nodes.size()
	nodes.append(hit.point)
	adj.append(PackedInt32Array())
	var left := pts.slice(e_p0[e],hit.k+1)
	var right := pts.slice(hit.k+1,e_p0[e]+e_pn[e])
	if left[-1] != hit.point: left.append(hit.point)
	if right[0] != hit.point: right.insert(0,hit.point)
	_link(e,e_a[e],id,left)
	_link(e,id,e_b[e],right)
	return id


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
