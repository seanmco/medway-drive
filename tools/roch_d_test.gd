extends SceneTree
## Headless test of scripts/lm_roch_d.gd on the real tiles:
##   godot --headless --path . --script res://tools/roch_d_test.gd [-- <file for the plan, JSON>]
## Every generic flag, lantern, bollard, bin and bench of the street is taken out and only those; every piece stands
## clear of every carriageway, of the walkers' lines and of the buildings; the nodes build; triangles and cost.
## The old path and the ground as it is drawn do not come through the open spaces' slabs.
## The paving is stood on where it is seen, off the roads of both tiles, and ends in slopes; a bus shelter, if there is
## one, is seen from its road; no lettering of part C is behind its own building; the columns light their roads.
## Prints "TEST roch_d PASS/FAIL (n failed of N checks)".

const WalkGraph = preload("res://scripts/walk_graph.gd")
const WALKER := 0.22        # half the width of a walker
const AGREE := 0.05         # metres between the paving seen and the ground stood on
var built := {}             # tile key -> its finished "res"
var failed := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
	print("  %s %s" % ["ok  " if ok else "FAIL", what])


func _colours(res: Dictionary, hexes: Array) -> int:
	var want := {}
	for h in hexes:
		want[TileBuilder.lin(h)] = true
	var n := 0
	var c: PackedColorArray = res.detail[2]
	var v: PackedVector3Array = res.detail[0]
	for i in range(0, c.size(), 3):
		if want.has(c[i]) and LmRochD._near(v[i]):
			n += 1
	return n


func _run() -> void:
	var plan_out := []
	var tris := 0
	var esp := TileBuilder.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % LmRochD.ESP_KEY)), LmRochD.ESP_KEY)
	var was := [(esp.earth[0] as PackedVector3Array).size(), (esp.conc[0] as PackedVector3Array).size()]
	LmRochD.apply(esp, [], LmRochD.ESP_KEY)
	var now := [(esp.earth[0] as PackedVector3Array).size(), (esp.conc[0] as PackedVector3Array).size()]
	_check(now[1] > was[1] and now[0] + now[1] == was[0] + was[1] and (esp.conc[2] as PackedColorArray).size() == now[1]
		and (esp.earth[2] as PackedColorArray).size() == now[0], "Esplanade: the upright grass by the castle is brick (%d triangles)" % ((now[1] - was[1]) / 3))
	_check(LmRochD._esplanade_wall(esp) == 0, "Esplanade: no upright grass left there")
	for key: String in LmRochD.KEYS:
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
		var res := TileBuilder.build(data, key)
		var before := (res.detail[0] as PackedVector3Array).size()
		var heads := (res.heads as Array).size()
		var flags := _colours(res, ["#c8323a", "#e8c23a", "#3d8a4a"])
		var wg = WalkGraph.new().build(res, data, key)
		res["walk"] = wg
		LmRochD.apply(res, data, key)
		built[key] = res
		var st: Dictionary = LmRochD.stats[key]
		print(key, " ", st)
		# 29 lanterns on tile -2_-1 in version 2.1.0, 8 once parts B and C have replaced their buildings
		_check(st.flags >= 6 and st.lanterns >= 5 and st.bollards >= 40, "%s: generic pieces found" % key)
		_check((st.left_out as Array).is_empty(), "%s: every listed piece has room" % key)
		if key == "-2_-1":
			_check(st.islet > 0 and LmRochD._islet(res) == 0, "%s: the islet at the bridge end lies no higher than the tarmac by it (%d corners down)" % [key, st.islet])
		_check(flags > 0 and _colours(res, ["#c8323a", "#e8c23a", "#3d8a4a"]) == 0, "%s: no square flag left (%d triangles before)" % [key, flags])
		_check(_colours(res, ["#283137", "#b3a790"]) == 0, "%s: no generic bollard left" % key)
		_check((res.detail[0] as PackedVector3Array).size() == (res.detail[1] as PackedVector3Array).size()
			and (res.detail[0] as PackedVector3Array).size() == (res.detail[2] as PackedColorArray).size(), "%s: arrays agree" % key)
		var want := int(st.flags) * 0
		want += int(st.bollards) * 72 + int(st.lanterns) * 288 + int(st.bins) * 108 + int(st.benches) * 144
		var gone := before - (res.detail[0] as PackedVector3Array).size()
		_check((gone - want) % (36 * 21) == 0 and (gone - want) / (36 * 21) == int(st.flags), "%s: only those pieces taken (%d vertices, %d in %d strings)" % [key, gone, gone - want, st.flags])
		print("  heads %d -> %d" % [heads, (res.heads as Array).size()])
		var rings := LmRochD._rings(data)
		var in_wall := []
		for o in range(0, (res.parked as PackedFloat32Array).size(), 6):
			var c := Vector2(res.parked[o], res.parked[o + 2])
			var f := Vector2(sin(res.parked[o + 3]), cos(res.parked[o + 3]))
			for z: Vector2 in [f * 2.1, f * -2.1, f.orthogonal() * 0.9, f.orthogonal() * -0.9]:
				if LmRochD._inside(rings, c + z):
					in_wall.append(c)
					break
		_check(in_wall.is_empty(), "%s: no parked car stands in a building %s" % [key, in_wall])
		for flat: Array in LmRochD.SLABS.get(key, []):
			var whole := PackedVector2Array()
			for i in range(0, flat.size(), 2):
				whole.append(Vector2(flat[i], flat[i + 1]))
			var laid := 0.0
			for s: PackedVector2Array in LmRochD._plan[key].slabs:
				for both: PackedVector2Array in Geometry2D.intersect_polygons(s, whole):
					laid += absf(TileBuilder.area(both))
			_check(laid > 20.0, "%s: slabs laid from %.0f,%.0f (%.0f m2)" % [key, flat[0], flat[1], laid])
		var put: Dictionary = LmRochD._plan[key].put
		var bad := []
		for model: String in put:
			var nm := model.get_slice(":", 0)
			var mesh := LmRochD._model(model)
			_check(mesh != null, "%s: model %s" % [key, model])
			if mesh == null:
				continue
			var mt := 0
			for s in mesh.get_surface_count():
				mt += (mesh as ArrayMesh).surface_get_array_index_len(s) / 3
			tris += mt * (put[model] as Array).size()
			var bb := mesh.get_aabb()
			print("    ", model, " x%d, %d tris, box " % [(put[model] as Array).size(), mt], bb)
			for xf: Transform3D in put[model]:
				plan_out.append([nm, xf.origin.x, xf.origin.z, xf.origin.y])
				if nm in ["rs_lantern_wall", "rs_flower_bowl"]:
					continue
				# the outline at walking height, as points every 0.2 m
				var lo := bb.position
				var hi := bb.end
				if nm in ["rs_column1", "rs_column2"]:
					lo = Vector3(-0.11, 0, -0.11); hi = -lo
				elif nm == "rs_lantern_post":
					lo = Vector3(-0.17, 0, -0.17); hi = -lo
				elif nm == "rs_lamp_cream":
					lo = Vector3(-0.2, 0, -0.2); hi = -lo
				var road := INF
				var walk := INF
				var inside := false
				var nx := maxi(1, ceili((hi.x - lo.x) / 0.2))
				var nz := maxi(1, ceili((hi.z - lo.z) / 0.2))
				for a in nx + 1:
					for b in nz + 1:
						var p := xf * Vector3(lerpf(lo.x, hi.x, float(a) / nx), 0, lerpf(lo.z, hi.z, float(b) / nz))
						if nm == "rs_railings":
							# the way through is open: only the fences and the folded leaves count
							var lp := Vector3(lerpf(lo.x, hi.x, float(a) / nx), 0, lerpf(lo.z, hi.z, float(b) / nz))
							if absf(lp.x) < 1.1:
								continue
						var q := Vector2(p.x, p.z)
						road = minf(road, LmRochD._road(res, q)[0])
						inside = inside or LmRochD._inside(rings, q)
						walk = minf(walk, _walk(wg, q))
				if road < 0.02:
					bad.append("%s at %.1f,%.1f reaches %.2f m into a road" % [nm, xf.origin.x, xf.origin.z, -road])
				if walk < WALKER:
					bad.append("%s at %.1f,%.1f is %.2f m from a walkers' line" % [nm, xf.origin.x, xf.origin.z, walk])
				if inside and nm != "rs_railings":
					bad.append("%s at %.1f,%.1f touches a building" % [nm, xf.origin.x, xf.origin.z])
				var top := LmRochD._top(res, Vector2(xf.origin.x, xf.origin.z))
				if absf(top - xf.origin.y) > 0.12:
					bad.append("%s at %.1f,%.1f stands %.2f m off the paving" % [nm, xf.origin.x, xf.origin.z, xf.origin.y - top])
		# the sign on the islet stands on the solid ground there, by a ray
		var solid := TriangleMesh.new()
		if key == "-2_-1" and solid.create_from_faces(res.ground.faces):
			for xf: Transform3D in put["rs_keepleft"]:
				if LmRochD.ISLET.has_point(Vector2(xf.origin.x, xf.origin.z)):
					var hit := solid.intersect_segment(xf.origin + Vector3.UP * 3.0, xf.origin - Vector3.UP * 3.0)
					_check(not hit.is_empty() and absf(hit.position.y - xf.origin.y) < 0.12, "%s: the islet's sign stands on the ground (%.2f, ground %s)" % [key, xf.origin.y, hit.get("position")])
		for b in bad:
			print("    ", b)
		_check(bad.is_empty(), "%s: all clear of roads, walkers and walls (%d not)" % [key, bad.size()])
		for made: Callable in LmRochD.factories(key):
			var t := Time.get_ticks_usec()
			var node: Node3D = made.call()
			var bodies := node.find_children("*", "StaticBody3D", true, false)
			var draws := 0
			for g in node.find_children("*", "GeometryInstance3D", true, false):
				if g is MultiMeshInstance3D:
					draws += (g.multimesh.mesh as Mesh).get_surface_count()
				else:
					draws += 1
			for bn in node.find_children("Bunting*", "MeshInstance3D", true, false):
				var bt := ((bn as MeshInstance3D).mesh as ArrayMesh).surface_get_array_len(0) / 3
				tris += bt
				print("  bunting mesh: %d triangles" % bt)
			print("  %s built in %.1f ms: %d parts, %d surfaces, %d bodies" % [key, (Time.get_ticks_usec() - t) / 1000.0, node.get_child_count(), draws, bodies.size()])
			_check(node.get_child_count() > 3, "%s: nodes made" % key)
			node.free()
	for key: String in LmRochD.KEYS:
		_paving(key)
		_night(key)
	_slabs_whole()
	_shelters()
	_signs()
	print("  all street parts: %d triangles" % tris)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var f := FileAccess.open(args[0], FileAccess.WRITE)
		f.store_string(JSON.stringify(plan_out))
		f.close()
	print("TEST roch_d %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	quit(1 if failed > 0 else 0)


static func _mesh_of(f: PackedVector3Array) -> TriangleMesh:
	var g := PackedVector3Array()
	for i in range(0, f.size() - 2, 3):
		if LmRochD._near(f[i]):
			g.append_array([f[i], f[i + 1], f[i + 2]])
	var t := TriangleMesh.new()
	t.create_from_faces(g)
	return t


static func _under(t: TriangleMesh, p: Vector3) -> float:
	var e := t.intersect_segment(p + Vector3(0, 1.0, 0), p - Vector3(0, 3.0, 0))
	return -INF if e.is_empty() else (e.position as Vector3).y


## Where two fronts meet beside the kerb a few small corners differ by up to 0.13 m: allowed for 1 triangle in 200.
func _paving(key: String) -> void:
	var paving: PackedVector3Array = LmRochD._plan[key].paving
	# both tiles' ground, and all that is drawn flat over it: where two pieces lie over each other the upper one is seen
	var solid := PackedVector3Array()
	var drawn := PackedVector3Array()
	var ours := PackedVector3Array()
	for other: String in built:
		solid.append_array(built[other].ground.faces)
		solid.append_array(built[other].col)
		ours.append_array(LmRochD._plan[other].paving)
		for l in built[other].layers:
			drawn.append_array(l[0])
	var ground := _mesh_of(solid)
	var top_of := _mesh_of(ours)
	var others := _mesh_of(drawn)
	var covered := 0
	var off := 0
	var worst := 0.0
	var on_road := 0
	var steep := 0
	for i in range(0, paving.size(), 3):
		var m := (paving[i] + paving[i + 1] + paving[i + 2]) / 3.0
		var d := absf(_under(ground, m) - _under(top_of, m))
		if _under(others, m) > _under(top_of, m) + 0.005:      # the ground builder's own pavement or path is what is seen there
			covered += 1
			d = 0.0
		worst = maxf(worst, d)
		if d > AGREE:
			off += 1
			if off < 40:
				print("    paving seen at %.2f, stood on at %.2f: %.1f,%.1f, %.2f m from the road" % [_under(top_of, m), _under(ground, m), m.x, m.z, LmRochD._road(built[key], Vector2(m.x, m.z))[0]])
		var n := (paving[i + 1] - paving[i]).cross(paving[i + 2] - paving[i])
		var tall := maxf(paving[i].y, maxf(paving[i + 1].y, paving[i + 2].y)) - minf(paving[i].y, minf(paving[i + 1].y, paving[i + 2].y))
		if tall > 0.12 and absf(n.normalized().y) < cos(deg_to_rad(40.0)):       # lower than a kerb's height it is no slope to climb
			steep += 1
			print("    steep: %s %s %s" % [paving[i], paving[i + 1], paving[i + 2]])
		for other: String in built:
			if LmRochD._road(built[other], Vector2(m.x, m.z))[0] < -0.02:
				on_road += 1
				print("    paving on a road at %.1f,%.1f" % [m.x, m.z])
	_check(paving.size() > 1500 and off * 200 <= paving.size() / 3 and worst < 0.15, "%s: paving stood on where it is seen (%d of %d over %.2f m, worst %.3f; under a pavement of the tile's own %d)" % [key, off, paving.size() / 3, AGREE, worst, covered])
	_check(on_road == 0, "%s: no paving on a road of either tile (%d)" % [key, on_road])
	_check(steep == 0, "%s: no paving steeper than 40 degrees (%d)" % [key, steep])
	# from the paving outwards: no step a walker (0.4 m) or a wheel (0.15 m) meets
	var edges := {}
	for i in range(0, paving.size(), 3):
		for k in 3:
			var a := Vector3i((paving[i + k] * 100.0).round())
			var b := Vector3i((paving[i + (k + 1) % 3] * 100.0).round())
			var e := [a, b] if a < b else [b, a]
			edges[e] = [paving[i + k], paving[i + (k + 1) % 3], paving[i + (k + 2) % 3]] if not edges.has(e) else null
	var rings := LmRochD._rings(JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key)))
	var ends := 0
	var steps := 0
	var top := 0.0
	for e in edges:
		if edges[e] == null:
			continue
		var a: Vector3 = edges[e][0]
		var b: Vector3 = edges[e][1]
		var o := Vector3(b.z - a.z, 0, a.x - b.x).normalized()
		if o.dot(edges[e][2] - a) > 0.0:
			o = -o
		var m := (a + b) * 0.5 + o * 0.03
		if o == Vector3.ZERO or LmRochD._inside(rings, Vector2(m.x + o.x * 0.15, m.z + o.z * 0.15)):
			continue
		ends += 1
		var s := absf(_under(ground, m) - _under(ground, m - o * 0.06))
		top = maxf(top, s)
		if s > 0.15:
			steps += 1
			print("    a step of %.2f m at %.1f,%.1f, %.2f m from the road" % [_under(ground, m) - _under(ground, m - o * 0.06), m.x, m.z, LmRochD._road(built[key], Vector2(m.x, m.z))[0]])
	_check(ends > 100 and steps == 0, "%s: paving ends without a step (%d of %d, worst %.2f m)" % [key, steps, ends, top])


## The slabs every 0.2 m: neither tile's paths nor its ground as drawn lie over them.
func _slabs_whole() -> void:
	var ours := PackedVector3Array()
	var under := {"path": PackedVector3Array(), "ground": PackedVector3Array()}
	for key: String in built:
		ours.append_array(LmRochD._plan[key].paving)
		under.path.append_array(built[key].layers[TileBuilder.L_FOOT][0])
		var near: Array = built[key].ground.near
		for i: int in near[3]:
			under.ground.append(near[0][i])
	var top := _mesh_of(ours)
	for what: String in under:
		var low := _mesh_of(under[what])
		var points := 0
		var through := 0
		var worst := 0.0
		for key: String in built:
			for ring: PackedVector2Array in LmRochD._plan[key].slabs:
				var box := Rect2(ring[0], Vector2.ZERO)
				for q in ring: box = box.expand(q)
				for a in int(box.size.x / 0.2):
					for b in int(box.size.y / 0.2):
						var q := box.position + Vector2(a + 0.5, b + 0.5) * 0.2
						if not Geometry2D.is_point_in_polygon(q, ring): continue
						var p := Vector3(q.x, Terrain.height(q.x, q.y) + 1.0, q.y)
						var y := _under(top, p)
						if y == -INF: continue       # a corner left open to a bend of the road
						points += 1
						var over := _under(low, p) - y
						if over > 0.002:
							through += 1
							worst = maxf(worst, over)
		_check(points > 5000 and through == 0, "no %s through the slabs (%d of %d points, worst %.3f m)" % [what, through, points, worst])


func _night(key: String) -> void:
	var lights := LmRochD.lights(key)
	var bad := 0
	for l: Array in lights:
		var over := (l[0] as Vector3).y - Terrain.height(l[0].x, l[0].z)
		if over < 3.0 or over > 7.5:
			bad += 1
	_check(bad == 0 and (key != "-2_-1" or lights.size() >= 20), "%s: the columns' lights hang near the road (%d, %d not)" % [key, lights.size(), bad])


## Is the road seen from a shelter at `q`? Its road's middle must not lie behind a railway wall, nor the walkers' line in it.
func _seen_from_road(q: Vector2) -> bool:
	var r := LmRochD._road(built["-2_-1" if q.y < 0.0 else "-2_0"], q)
	for w: Array in LmRochA.WALL:
		for i in range(0, w.size() - 2, 2):
			if Geometry2D.segment_intersects_segment(q, r[3], Vector2(w[i], w[i + 1]), Vector2(w[i + 2], w[i + 3])) != null:
				return false
	return true


func _shelters() -> void:
	var hidden := 0
	for key: String in built:
		for xf: Transform3D in (LmRochD._plan[key].put as Dictionary).get("bus_shelter", []):
			for x: float in [-1.6, 0.0, 1.6]:
				var p := xf * Vector3(x, 0, -1.4)
				if not _seen_from_road(Vector2(p.x, p.z)):
					hidden += 1
	_check(hidden == 0, "every bus shelter seen from its road")
	_check(not _seen_from_road(Vector2(-1827.4, -129.0)), "the old shelter's back, behind the railway wall, is told from one in view")


## Every sign of the pubs and the row by College Gate, from straight in front and from 35 degrees either side: nothing of its own building before it.
func _signs() -> void:
	var hid := []
	for id: String in ["sx_pubs", "sx_row"]:
		var set: Dictionary = LmSvRochWest2.DATA[id]
		var org := Vector3((set.origin as Vector2).x, 0, (set.origin as Vector2).y)
		var faces := PackedVector3Array()
		var model := (load("res://assets/models/%s.glb" % id) as PackedScene).instantiate()
		for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			faces.append_array(mi.mesh.get_faces())
		model.free()
		var mesh := TriangleMesh.new()
		mesh.create_from_faces(faces)
		for s: Array in set.signs:
			var l := LmRochC._lettering(s)
			var wide := l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size if l.font else minf(float(s[8]), 0.62 * float(s[6]) * 1.45 * (s[0] as String).length())
			l.free()
			var n := Vector3(s[4], 0, s[5]).normalized()
			var along := Vector3(n.z, 0, -n.x)
			var c := Vector3(s[1], s[2], s[3]) - org
			for turn: float in [-35.0, 0.0, 35.0]:
				for k in 5:
					var p := c + along * wide * (k / 4.0 - 0.5) + n * 0.01
					var e := mesh.intersect_segment(p, p + n.rotated(Vector3.UP, deg_to_rad(turn)) * 1.0)
					if not e.is_empty():
						hid.append("%s %.0f deg, letter place %d" % [s[0], turn, k])
	for h in hid:
		print("    behind its building: ", h)
	_check(hid.is_empty(), "no lettering of the pubs and the row hidden by its building (%d places)" % hid.size())


func _walk(wg, q: Vector2) -> float:
	var d := INF
	for i in wg.pos.size():
		var a := Vector2(wg.pos[i].x, wg.pos[i].z)
		if a.distance_to(q) > 16.0:
			continue
		for k in range(wg.adj_start[i], wg.adj_start[i + 1]):
			var b := Vector2(wg.pos[wg.adj[k]].x, wg.pos[wg.adj[k]].z)
			d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)))
	return d
