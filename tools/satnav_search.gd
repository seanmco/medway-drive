extends RefCounted
## Looks along every open road of the sat nav (scripts/nav.gd) for a place where no car gets on: a solid wall, posts too close
## together, or a high step; and for a stretch where there is no road any more: a landmark has taken it out or laid its own
## floor over it, such as a raised walk. Used by tools/satnav_walls_test.gd.
## A car is a box 1.8 m wide that is moved along the road's line, 0.75 m at a time, and may go up to WIDE m to either side of
## it, 0.3 m a step. What it meets below 0.45 m does not count, but a step of more than STEP m in the floor does.

const Layers = preload("res://scripts/layers.gd")
const PACE := 0.75
const SIDE := 0.3
const STEP := 0.32
const WIDE := 1.5            # at least; more on a wider road
const OFF := 1.5             # the middle of the nearest road is farther than this from the sat nav's line, or
const OVER := 0.3            # the floor is this much above or below it: no road there
const GONE := 8.0            # metres of that in one piece count
const NEAR := 12.0
const BLIND := 1.5
var g: Node3D
var space: PhysicsDirectSpaceState3D
var box := PhysicsShapeQueryParameters3D.new()
var ray := PhysicsRayQueryParameters3D.new()
var looked := 0              # metres
var skipped := 0             # metres without a floor under them


func _init(game: Node3D) -> void:
	g = game
	space = g.get_world_3d().direct_space_state
	var b := BoxShape3D.new()
	b.size = Vector3(1.8, 0.7, 0.9)
	box.shape = b
	box.collision_mask = Layers.WORLD


## The tiles must be in. The places on open roads inside `area` that shut them, within NEAR m of something solid of a landmark:
## [[edge, place, what stands there], ...]. `all`: also those with no landmark near (steep banks, bridge joints and the like).
func blocked(area: Rect2, all := false) -> Array:
	var out := []
	var nav: Nav = g.nav
	var no: Array[RID] = [g.car.get_rid()]
	for b in g.find_children("ParkedCars", "StaticBody3D", true, false):
		no.append(b.get_rid())
	box.exclude = no
	ray.exclude = no
	for e in nav.e_a.size():
		if not nav.adj[nav.e_a[e]].has(e):
			continue
		var line := PackedVector2Array()      # places on the road, and which way it goes there
		var way := PackedVector2Array()
		var pt := nav.edge_points(e, nav.e_a[e])
		for i in range(1, pt.size()):
			var n := maxi(1, ceili(pt[i - 1].distance_to(pt[i]) / PACE))
			for k in n + (1 if i == pt.size() - 1 else 0):
				var p := pt[i - 1].lerp(pt[i], float(k) / n)
				if area.has_point(p):
					line.append(p)
					way.append((pt[i] - pt[i - 1]).normalized())
				elif line.size() > 1:
					_road(e, line, way, out)
					line.clear()
					way.clear()
		if line.size() > 1:
			_road(e, line, way, out)
	# what stands within a car's nose of a blind end is the end of that road, nothing across it
	out = out.filter(func(b):
		for u in [nav.e_a[b[0]], nav.e_b[b[0]]]:
			if nav.adj[u].size() == 1 and nav.nodes[u].distance_to(Vector2(b[1].x, b[1].z)) < BLIND:
				return false
		return true)
	return out if all else out.filter(func(b): return _by_landmark(b[1]))


func _by_landmark(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = NEAR
	q.shape = ball
	q.collision_mask = Layers.WORLD
	q.transform = Transform3D(Basis(), p)
	for h in space.intersect_shape(q, 64):
		var n: Node = h.collider
		while n != null and n != g:
			if n.name == &"Models":
				return true
			n = n.get_parent()
	return false


func _road(e: int, line: PackedVector2Array, way: PackedVector2Array, out: Array) -> void:
	var h := NAN
	var half := WIDE
	var was := {}              # sideways step -> floor there, of the places a car can have reached
	var alone := true          # only the middle of the road was looked at so far
	var last := -99
	var gone := 0.0
	for i in line.size():
		if i % 12 == 0 or is_nan(h):
			var n: Dictionary = g.nearest_road(line[i], 1, false, h)
			if not n.is_empty() and n.d < 2.0:
				h = n.h
				half = clampf(float(n.road[3]) * 0.5 - 0.9, WIDE, 4.0)
		if is_nan(h):
			skipped += 1
			continue
		looked += 1
		var mid := _cell(line[i], way[i], 0, h)
		if i % 3 == 0 and not is_nan(mid[0]):
			var r: Dictionary = g.nearest_road(line[i], 1, false, mid[0])
			# a forecourt is a floor to drive on; what stands on it, and a step in it, count below as everywhere
			if not FuelStations.on_forecourt(line[i]) and (r.is_empty() or r.d > OFF or absf(r.h - mid[0]) > OVER):
				if gone < GONE and gone + PACE * 3.0 >= GONE:
					out.append([e, Vector3(line[i].x, mid[0], line[i].y), "no road: %s" % ("none near" if r.is_empty() else "%s %.1f m off, %.2f m lower" % [r.road[2], r.d, mid[0] - r.h])])
				gone += PACE * 3.0
			else:
				gone = 0.0
		if was.is_empty():     # the start: anywhere on the road
			was = _row(line[i], way[i], half, h)
			alone = false
			if not is_nan(mid[0]):
				h = mid[0]
			continue
		if alone and mid[1] and absf(mid[0] - was[0]) <= STEP:
			was = {0: mid[0]}
			h = mid[0]
			continue
		if alone:              # the middle is shut: go back 6 m and look at the whole width
			alone = false
			var from := maxi(0, i - 8)
			was = _row(line[from], way[from], half, h)
			for k in range(from + 1, i):
				var to := _next(was, _row(line[k], way[k], half, h))
				if not to.is_empty():
					was = to
		var row := _row(line[i], way[i], half, h)
		var now := _next(was, row)
		if now.is_empty():
			if i - last > 6:   # one line for each wall
				out.append([e, Vector3(line[i].x, h, line[i].y), _what(line[i], way[i], mid, h)])
			last = i
			now = row
		was = now
		if mid[1]:
			h = mid[0]
			if was.has(0) and i - last > 6:
				was = {0: mid[0]}
				alone = true


## Where a car can be at one place of the road: sideways step -> floor.
func _row(p: Vector2, d: Vector2, half: float, h: float) -> Dictionary:
	var out := {}
	var n := int(half / SIDE)
	for k in range(-n, n + 1):
		var c := _cell(p, d, k, h)
		if c[1]:
			out[k] = c[0]
	return out


func _next(was: Dictionary, row: Dictionary) -> Dictionary:
	var out := {}
	# sideways along the new row as well: a car that waits can still turn
	for k: int in row:
		for o in [k, k - 1, k + 1]:
			if was.has(o) and absf(was[o] - row[k]) <= STEP:
				out[k] = row[k]
				break
	return out


## [floor (NAN: none), a car can stand here]
func _cell(p: Vector2, d: Vector2, k: int, h: float) -> Array:
	var q := p + d.orthogonal() * k * SIDE
	ray.from = Vector3(q.x, h + 1.4, q.y)
	ray.to = Vector3(q.x, h - 1.6, q.y)
	ray.collision_mask = Layers.WORLD
	var a := space.intersect_ray(ray)
	if a.is_empty():
		ray.collision_mask = Layers.TERRAIN
		a = space.intersect_ray(ray)
	if a.is_empty():
		return [NAN, false]
	box.transform = Transform3D(Basis(Vector3(-d.y, 0, d.x), Vector3.UP, Vector3(-d.x, 0, -d.y)), Vector3(q.x, a.position.y + 0.8, q.y))
	return [a.position.y, space.intersect_shape(box, 1).is_empty()]


func _what(p: Vector2, d: Vector2, mid: Array, h: float) -> String:
	if is_nan(mid[0]):
		return "no floor"
	if mid[1]:
		return "a step"
	box.transform = Transform3D(Basis(Vector3(-d.y, 0, d.x), Vector3.UP, Vector3(-d.x, 0, -d.y)), Vector3(p.x, mid[0] + 0.8, p.y))
	var hit := space.intersect_shape(box, 1)
	var a := PackedStringArray()
	var n: Node = hit[0].collider if not hit.is_empty() else null
	while n != null and n != g and a.size() < 5:
		a.insert(0, str(n.name))
		n = n.get_parent()
	return "/".join(a)
