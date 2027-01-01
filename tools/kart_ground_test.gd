extends SceneTree
## The kart circuit's tarmac in the game's own ground (Duckmore Park, highway=kartway in t_-2_5 and t_-3_5): the lap, the pit lane,
## the short cuts and the way in, felt with rays as a kart's wheels feel them. No step, no hole, no ground through the tarmac,
## nothing solid on it, no walkers' way along it, no traffic, no sat nav. And what is drawn, along every edge and at every mouth:
## no place where one sees through the map between tarmac and grass, no grass over the tarmac, no two tarmacs at one height.
##   godot --headless --path . --fixed-fps 60 --script res://tools/kart_ground_test.gd        -- --verbose: every place
## Prints "TEST kart_ground PASS/FAIL (n failed)".
const GAME := "extends \"res://scripts/main.gd\"\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\n"
const Layers = preload("res://scripts/layers.gd")
const TILES := ["-2_5", "-3_5"]
const FEEL := 0.25           # m between two rays along the way
const STEP := 0.02           # m: more than the slope explains between two of them is a step (0.03 off the lap)
const BUMP := 0.05           # m over the straight line through the places 1 m before and behind (a kart's length)
var g: Node3D
var space: PhysicsDirectSpaceState3D
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func check(what: String, ok: bool, say := "") -> void:
	if not ok: bad += 1
	print("  %s %s %s" % ["ok  " if ok else "FAIL", what, say])


func floor_at(q: Vector2, y: float) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, y + 1.5, q.y), Vector3(q.x, y - 2.0, q.y), Layers.WORLD | Layers.TERRAIN))


## Joins the two tiles' stretches of a way: [points, heights, half width, start painted]
func ways() -> Array:
	var out := []
	for k: String in TILES:
		for f in JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % k)):
			var t: Dictionary = f.t
			if t.get("highway", "") != "kartway": continue
			var p := TileBuilder._pts(f.p)
			var h := PackedFloat32Array()
			for e in f.e: h.append(float(e) * 0.1)
			var a := int(t.get("_a", "0"))
			var b := p.size() - int(t.get("_b", "0"))
			out.append([p.slice(a, b), h.slice(a, b), TileBuilder.road_width(t, false) * 0.5, t.has("_p")])
	var joined := true
	while joined:
		joined = false
		for i in out.size():
			for j in out.size():
				if i != j and not joined and out[i][2] == out[j][2] and (out[i][0] as PackedVector2Array)[-1].distance_to(out[j][0][0]) < 0.02:
					out[i][0].append_array(out[j][0].slice(1))
					out[i][1].append_array(out[j][1].slice(1))
					out[i][3] = out[i][3] or out[j][3]
					out.remove_at(j)
					joined = true
	return out


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var s := GDScript.new()
	s.source_code = GAME
	s.reload()
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	g.set_script(s)
	root.add_child(g)
	for i in 5: await process_frame
	g.autotest = true
	g.load_r = 420.0
	g.traffic.max_cars = 0
	g.wanted.enabled = false
	g._police_on(false)
	g.menu.visible = false
	g.playing = true
	await g._spawn_at(Vector2(-1990, 5180))
	var calm := 0
	while calm < 20:
		await physics_frame
		calm = calm + 1 if g.jobs == 0 and g.model_jobs == 0 and g.attach_head >= g.attach_queue.size() else 0
	g.car.freeze = true
	g.car.global_position = Vector3(-1990, 160, 5400)
	for i in 5: await physics_frame
	space = g.get_world_3d().direct_space_state
	var all := ways()
	var laps := all.filter(func(w): return w[3])
	check("the circuit is there", laps.size() == 1 and all.size() == 12, "%d ways" % all.size())
	if laps.size() != 1:
		finish()
		return
	var lap: Array = laps[0]
	check("the lap is one closed line", lap[0][0].distance_to(lap[0][-1]) < 0.02 and absf(lap[1][0] - lap[1][-1]) < 0.01, "%d points" % lap[0].size())
	var verbose := "--verbose" in OS.get_cmdline_user_args()
	for w: Array in all:
		feel(w, "lap" if w == lap else "way %.0f m wide from (%.0f, %.0f)" % [w[2] * 2.0, w[0][0].x, w[0][0].y], verbose, w == lap)
	clear_way(all, lap)
	surface(all)
	others(all)
	finish()


func feel(w: Array, name: String, verbose: bool, is_lap: bool) -> void:
	var p: PackedVector2Array = w[0]
	var h: PackedFloat32Array = w[1]
	var half: float = w[2]
	var holes := 0
	var step := 0.0
	var step_at := Vector2.ZERO
	var bump := 0.0
	var bump_at := Vector2.ZERO
	var over := 0.0
	var over_at := Vector2.ZERO
	var under := 0.0
	var steep := 0.0
	var tilt := 0.0
	var long := 0.0
	var many := 0
	for off: float in [-1.0, -0.6, -0.25, 0.0, 0.25, 0.6, 1.0]:
		var o := off * (half - 0.25) + 0.017      # (never along an edge between two triangles: a ray falls through there)
		var ys := PackedFloat32Array()
		var qs := PackedVector2Array()
		for i in p.size() - 1:
			var n0 := TileBuilder.line_dir(p, i) if not is_lap or i > 0 else ((p[1] - p[0]).normalized() + (p[-1] - p[-2]).normalized()).normalized()
			var n1 := TileBuilder.line_dir(p, i + 1)
			var a := p[i] + Vector2(-n0.y, n0.x) * o
			var b := p[i + 1] + Vector2(-n1.y, n1.x) * o
			var m := maxi(1, ceili(p[i].distance_to(p[i + 1]) / FEEL))
			if off == 0.0:
				long += p[i].distance_to(p[i + 1])
				steep = maxf(steep, absf(h[i + 1] - h[i]) / maxf(p[i].distance_to(p[i + 1]), 0.1))
			for k in m:
				var q := a.lerp(b, (k + 0.37) / m)
				var y := lerpf(h[i], h[i + 1], (k + 0.37) / m) + 0.04
				var hit := floor_at(q, y)
				many += 1
				if hit.is_empty():
					holes += 1
					continue
				tilt = maxf(tilt, 1.0 - hit.normal.y)
				var d: float = hit.position.y - y
				if d > over:
					over = d
					over_at = q
				under = minf(under, d)
				ys.append(hit.position.y)
				qs.append(q)
				if verbose and d > 0.03: print("    over %.3f at %s off %.1f %s" % [d, q, o, hit.collider.name])
		for i in range(2, ys.size() - 1):
			# (a step: the height jumps by more than the slope before and behind it)
			var d0 := qs[i].distance_to(qs[i - 1])
			if d0 > 0.6 or d0 < 0.02 or qs[i - 1].distance_to(qs[i - 2]) < 0.02 or qs[i + 1].distance_to(qs[i]) < 0.02: continue
			var s0 := (ys[i - 1] - ys[i - 2]) / qs[i - 1].distance_to(qs[i - 2])
			var s1 := (ys[i + 1] - ys[i]) / qs[i + 1].distance_to(qs[i])
			var jump := absf(ys[i] - ys[i - 1] - (s0 + s1) * 0.5 * d0)
			if jump > step:
				step = jump
				step_at = qs[i]
			if verbose and jump > STEP: print("    step %.3f at %s off %.1f" % [jump, qs[i], o])
		for i in range(4, ys.size() - 4):
			var a := qs[i - 4].distance_to(qs[i])
			var b := qs[i + 4].distance_to(qs[i])
			if a > 1.6 or b > 1.6 or a < 0.3 or b < 0.3: continue
			var d := absf(ys[i] - (ys[i - 4] * b + ys[i + 4] * a) / (a + b))
			if d > bump:
				bump = d
				bump_at = qs[i]
	var say := "%.0f m, %d rays, step %.3f m at (%.1f, %.1f), bump %.3f m at (%.1f, %.1f), %.3f over at (%.1f, %.1f) and %.3f under its own line, steepest %.1f %%" % [
		long, many, step, step_at.x, step_at.y, bump, bump_at.x, bump_at.y, over, over_at.x, over_at.y, -under, steep * 100.0]
	check(name + ": no holes", holes == 0, "%d" % holes)
	check(name + ": smooth", step <= (STEP if is_lap else 0.03) and bump <= (0.02 if is_lap else BUMP), say)
	if is_lap: check("lap: on its own heights", over < 0.02 and under > -0.02, "")
	check(name + ": can be climbed", steep < (0.09 if is_lap else 0.18), "%.1f %%" % (steep * 100.0))


## Nothing solid from 12 cm to 2 m over the tarmac: a box pushed along every way, on the lap 0.6 m wider than it at each side.
func clear_way(all: Array, lap: Array) -> void:
	for w: Array in all:
		var p: PackedVector2Array = w[0]
		var h: PackedFloat32Array = w[1]
		var wide: float = w[2] * 2.0 + (1.2 if w == lap else 0.0)
		var hits := {}
		for i in p.size() - 1:
			var a := Vector3(p[i].x, h[i], p[i].y)
			var b := Vector3(p[i + 1].x, h[i + 1], p[i + 1].y)
			if a.distance_to(b) < 0.05: continue
			var box := BoxShape3D.new()
			box.size = Vector3(wide, 1.7, a.distance_to(b))
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = box
			var z := (b - a).normalized()
			var x := Vector3.UP.cross(z).normalized()
			q.transform = Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5 + Vector3.UP * 1.2)
			q.collision_mask = Layers.WORLD | Layers.TERRAIN | Layers.TRUNKS | Layers.CARS | Layers.PEOPLE
			for c in space.intersect_shape(q, 4):
				hits["%s near (%.0f, %.0f)" % [c.collider.name, p[i].x, p[i].y]] = true
		check("clear way, %.0f m wide from (%.0f, %.0f)" % [w[2] * 2.0, p[0].x, p[0].y], hits.is_empty(), str(hits.keys().slice(0, 5)))


func away(w: Array, q: Vector2) -> float:
	var best := INF
	var p: PackedVector2Array = w[0]
	for i in p.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(q, p[i], p[i + 1]).distance_to(q))
	return best


## The drawn side: the tarmac is in the layer of the minor roads (rain, puddles and tyre marks belong to that), every bit of it.
func surface(all: Array) -> void:
	var seen := {}
	var drawn := 0
	var holes := 0
	var near := 0
	var walk := 0
	var where := {}
	for k: String in TILES:
		var feats = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % k))
		FuelStations.before(feats, k)
		var res := TileBuilder.build(feats, k)
		var v: PackedVector3Array = res.layers[TileBuilder.L_MINOR][0]
		var cells := {}
		for i in range(0, v.size(), 3):
			var lo := v[i].min(v[i + 1]).min(v[i + 2])
			var hi := v[i].max(v[i + 1]).max(v[i + 2])
			if hi.x < -2110.0 or lo.x > -1840.0 or hi.z < 5070.0 or lo.z > 5300.0: continue
			drawn += 1
			for cx in range(floori(lo.x / 4.0), floori(hi.x / 4.0) + 1):
				for cz in range(floori(lo.z / 4.0), floori(hi.z / 4.0) + 1):
					var c := Vector2i(cx, cz)
					if not cells.has(c): cells[c] = PackedInt32Array()
					cells[c].append(i)
		var ij := k.split("_")
		var rect := Rect2(int(ij[0]) * 1000.0, int(ij[1]) * 1000.0, 1000.0, 1000.0)
		gaps(all, res, rect, seen)
		for w: Array in all:
			var p: PackedVector2Array = w[0]
			for i in p.size() - 1:
				var d := TileBuilder.line_dir(p, i)
				for off: float in [-0.94, -0.5, 0.0, 0.5, 0.94]:
					var q: Vector2 = p[i].lerp(p[i + 1], 0.31) + Vector2(-d.y, d.x) * (off * w[2] + 0.017)
					if not rect.has_point(q): continue
					var on := false
					for c in cells.get(Vector2i(floori(q.x / 4.0), floori(q.y / 4.0)), PackedInt32Array()):
						if Geometry2D.point_is_inside_triangle(q, Vector2(v[c].x, v[c].z), Vector2(v[c + 1].x, v[c + 1].z), Vector2(v[c + 2].x, v[c + 2].z)):
							on = true
							break
					if not on:
						holes += 1
						if "--verbose" in OS.get_cmdline_user_args() and holes % 20 == 1: print("    not drawn ", q, " of the way from ", p[0], " off ", off)
		for i in range(0, res.trees.size() - 4, 5):
			for w: Array in all:
				if away(w, Vector2(res.trees[i], res.trees[i + 1])) < w[2] + 1.0: near += 1
		var wg = load("res://scripts/walk_graph.gd").new().build(res, LmRochA.walk_feats(feats, k), k)
		for i in wg.pos.size():
			var q := Vector2(wg.pos[i].x, wg.pos[i].z)
			if q.x < -2110.0 or q.x > -1840.0 or q.y < 5070.0 or q.y > 5300.0: continue
			for j in range(wg.adj_start[i], wg.adj_start[i + 1]):
				var e := Vector2(wg.pos[wg.adj[j]].x, wg.pos[wg.adj[j]].z)
				for m in 5:
					for w: Array in all:
						if away(w, q.lerp(e, m * 0.25)) < w[2]:
							walk += 1
							where["%.0f, %.0f" % [q.x, q.y]] = true
	check("drawn: looked at from above", seen.get("looked", 0) > 50000, "%d places" % seen.get("looked", 0))
	for what: String in ["gap", "grass on tarmac", "two tarmacs"]:
		var at: Array = seen.get(what, [])
		check("drawn: no " + what, at.is_empty(), "%d places %s" % [at.size(), _heaps(at)])
	check("no tree on the verge", near == 0, "%d within a metre" % near)
	check("walkers: no way over it", walk == 0, "%d %s" % [walk, where.keys().slice(0, 6)])
	check("tarmac drawn all over", drawn > 1000 and holes == 0, "%d triangles, %d places without" % [drawn, holes])


## Places as heaps: where, and how many of them there.
func _heaps(at: Array) -> String:
	var heaps := []
	for q: Vector2 in at:
		var put := false
		for h: Array in heaps:
			if h[0].distance_to(q) < 3.0:
				h[1] += 1
				put = true
				break
		if not put: heaps.append([q, 1])
	heaps.sort_custom(func(a, b): return a[1] > b[1])
	return ", ".join(heaps.slice(0, 14).map(func(h): return "(%.1f, %.1f) x%d" % [h[0].x, h[0].y, h[1]]))


## Triangles of v (idx: its corners, else three by three) by the squares of 1 m they touch, only near the circuit.
func _squares(v: PackedVector3Array, idx := PackedInt32Array()) -> Dictionary:
	var out := {}
	var many := idx.size() if idx.size() else v.size()
	for i in range(0, many, 3):
		var a := v[idx[i]] if idx.size() else v[i]
		var b := v[idx[i + 1]] if idx.size() else v[i + 1]
		var c := v[idx[i + 2]] if idx.size() else v[i + 2]
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		if hi.x < -2110.0 or lo.x > -1840.0 or hi.z < 5070.0 or lo.z > 5300.0: continue
		var f := [a, b, c, i]
		for x in range(maxi(floori(lo.x), -2110), mini(floori(hi.x), -1840) + 1):
			for z in range(maxi(floori(lo.z), 5070), mini(floori(hi.z), 5300) + 1):
				var s := Vector2i(x, z)
				if out.has(s): out[s].append(f)
				else: out[s] = [f]
	return out


## [height, first corner] of every triangle of sq over or under q.
func _at(sq: Dictionary, q: Vector2) -> Array:
	var out := []
	for f: Array in sq.get(Vector2i(floori(q.x), floori(q.y)), []):
		var a: Vector3 = f[0]
		var u := Vector2(f[1].x - a.x, f[1].z - a.z)
		var w := Vector2(f[2].x - a.x, f[2].z - a.z)
		var d := u.cross(w)
		if absf(d) < 1e-7: continue      # (it stands upright: nothing of it is seen from above)
		var r := q - Vector2(a.x, a.z)
		var s := r.cross(w) / d
		var t := u.cross(r) / d
		if s >= -0.002 and t >= -0.002 and s + t <= 1.002: out.append([a.y + s * (f[1].y - a.y) + t * (f[2].y - a.y), f[3]])
	return out


## Looks straight down on what the tile draws, without a window: on the tarmac, on the banks of the works, on the ground where
## the picture that cuts it away under tarmac lets it be seen (read as shaders/terrain_body.gdshaderinc reads it).
func gaps(all: Array, res: Dictionary, rect: Rect2, seen: Dictionary) -> void:
	var tar: PackedVector3Array = res.layers[TileBuilder.L_MINOR][0]
	var hue: PackedColorArray = res.layers[TileBuilder.L_MINOR][1]
	var tars := _squares(tar)
	var more := _squares(res.layers[TileBuilder.L_MAJOR][0])
	var banks := _squares(res.earth[0])
	var near: Array = res.ground.near
	var land := _squares(near[Mesh.ARRAY_VERTEX] if near.size() > 4 else near[0], near[Mesh.ARRAY_INDEX] if near.size() > 4 else near[3])
	var mask: Image = res.ground.asphalt
	var places := {}
	for w: Array in all:
		var p: PackedVector2Array = w[0]
		for i in p.size() - 1:
			var d := TileBuilder.line_dir(p, i)
			var m := ceili(p[i].distance_to(p[i + 1]) / 0.35)
			for k in m:
				for o: float in [-0.2, 0.02, 0.07, 0.15, 0.3, 0.5, 0.8]:
					for s: float in [-1.0, 1.0]: places[p[i].lerp(p[i + 1], (k + 0.4) / m) + Vector2(-d.y, d.x) * s * (w[2] + o)] = true
		for e: Vector2 in [p[0], p[-1]]:
			if p[0].distance_to(p[-1]) < 0.1: continue
			for x in range(-70, 71):
				for z in range(-70, 71): places[Vector2(snappedf(e.x + x * 0.08, 0.08) + 0.013, snappedf(e.y + z * 0.08, 0.08) + 0.017)] = true
	for q: Vector2 in places:
		if not rect.has_point(q) or all.all(func(w: Array) -> bool: return away(w, q) > w[2] + 0.9): continue      # (further off: other roads' joints)
		seen["looked"] = seen.get("looked", 0) + 1
		var top := -INF
		var on := _at(tars, q)
		for t: Array in on: top = maxf(top, t[0])
		for t: Array in on:
			if t[0] > top - 0.002 and absf(hue[t[1]].r - hue[_top(on)[1]].r) > 0.01:
				seen.get_or_add("two tarmacs", []).append(q)
				break
		var grass := -INF
		var g := (q - rect.position) * 2.0 - Vector2(0.5, 0.5)
		var x0 := clampi(floori(g.x), 0, mask.get_width() - 2)
		var z0 := clampi(floori(g.y), 0, mask.get_height() - 2)
		var fx := g.x - x0
		var fz := g.y - z0
		if lerpf(lerpf(mask.get_pixel(x0, z0).r, mask.get_pixel(x0 + 1, z0).r, fx), lerpf(mask.get_pixel(x0, z0 + 1).r, mask.get_pixel(x0 + 1, z0 + 1).r, fx), fz) <= 0.5:
			for t: Array in _at(land, q): grass = maxf(grass, t[0])
		if on.is_empty() or grass > -INF:
			for t: Array in _at(banks, q): grass = maxf(grass, t[0])
		elif not on.is_empty():
			for t: Array in _at(banks, q):
				if t[0] > top: grass = t[0]
		if on.is_empty() and grass == -INF and _at(more, q).is_empty():
			seen.get_or_add("gap", []).append(q)
		elif grass > top + 0.002 and not on.is_empty():
			# (not at its very edge, where the thickness of the tarmac goes down into the ground)
			if [Vector2(0.1, 0), Vector2(-0.1, 0), Vector2(0, 0.1), Vector2(0, -0.1)].all(func(o: Vector2) -> bool: return _level(_at(tars, q + o), top)):
				seen.get_or_add("grass on tarmac", []).append(q)
				if "--verbose" in OS.get_cmdline_user_args(): print("    grass ", q, " ", grass - top, " ground ", _at(land, q).map(func(t): return t[0] - top), " banks ", _at(banks, q).map(func(t): return t[0] - top))


func _level(on: Array, y: float) -> bool:
	return not on.is_empty() and absf(_top(on)[0] - y) < 0.04


func _top(on: Array) -> Array:
	var best: Array = on[0]
	for t: Array in on:
		if t[0] > best[0]: best = t
	return best


## Sat nav, traffic and walkers keep off.
func others(all: Array) -> void:
	var nav: Nav = g.nav
	var on := 0
	for i in range(0, nav.pts.size()):
		var q: Vector2 = nav.pts[i]
		if q.x < -2110.0 or q.x > -1840.0 or q.y < 5070.0 or q.y > 5300.0: continue
		for w: Array in all:
			if w[2] > 2.2 and away(w, q) < w[2]:      # (the way in begins at the end of a road it knows)
				on += 1
				break
	check("sat nav: no line on the circuit", on == 0, "%d points" % on)
	check("traffic: closed to it", "kartway" in Traffic.NO_TRAFFIC)


func finish() -> void:
	print("TEST kart_ground %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad else 0)
