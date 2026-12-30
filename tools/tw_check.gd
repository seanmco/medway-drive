extends SceneTree
## Checks: replaced outlines found, no solid on a road or footway, triangles of the street things.
func _init() -> void:
	Terrain.setup()
	var L := LmSvTunnelWest
	L._load()
	var out: Array = ["ways %d outlines %d" % [L._ways.size(), L._rings.size()]]
	for s in L.SKIP:
		var hit := false
		for r in L._rings:
			if (r[1][0] as Vector2).distance_to(s) < 0.2: hit = true
		if not hit: out.append("SKIP not found %s" % s)
	var all: Array = []
	for g in LmSvTunnelWestData.GROUPS: all.append_array(LmSvTunnelWestData.GROUPS[g])
	for d in all:
		var ring := PackedVector2Array()
		for i in range(0, (d.r as Array).size(), 2): ring.append(Vector2(d.r[i], d.r[i + 1]))
		for w in L._ways:
			if w.tunnel: continue
			for i in w.p.size() - 1:
				for z in 9:
					var q: Vector2 = w.p[i].lerp(w.p[i + 1], z / 8.0)
					if ring.size() > 2 and Geometry2D.is_point_in_polygon(q, ring):
						out.append("%s on %s %s at %s" % [d.n, w.t.get("highway"), w.nm, q]); break
		for bx in d.b:
			var c := Vector2(bx[0], bx[1])
			for w in L._ways:
				for i in w.p.size() - 1:
					var g := Geometry2D.get_closest_point_to_segment(c, w.p[i], w.p[i + 1]).distance_to(c) - (w.half if w.car else 0.6) - float(bx[2])
					if g < 0.0 and not w.tunnel: out.append("box of %s %s overlaps %s %s by %.2f" % [d.n, c, w.t.get("highway"), w.nm, -g]); break
	for key in L.TILES:
		for fn: Callable in L.factories(key):
			var t0 := Time.get_ticks_msec()
			var n: Node3D = fn.call()
			var tris := 0
			for m in n.find_children("*", "MeshInstance3D", true, false):
				for s in m.mesh.get_surface_count(): tris += m.mesh.surface_get_array_len(s) / 3 if m.mesh.surface_get_array_index_len(s) == 0 else m.mesh.surface_get_array_index_len(s) / 3
			var inst := 0
			for m in n.find_children("*", "MultiMeshInstance3D", true, false): inst += m.multimesh.instance_count
			# walls and rails: every solid triangle against the roads at the same height
			var bad := {}
			for b in n.find_children("*", "CollisionShape3D", true, false):
				var fc: PackedVector3Array = b.shape.get_faces()
				for i in range(0, fc.size(), 3):
					var c := (fc[i] + fc[i + 1] + fc[i + 2]) / 3.0
					var lo := minf(fc[i].y, minf(fc[i + 1].y, fc[i + 2].y))
					if not L._clear(Vector2(c.x, c.z), -0.1, lo + 1.0, 0.4): bad[Vector2i(int(c.x), int(c.z))] = 1
			if tris + inst > 0: out.append("%s %s tris %d instances %d ms %d  solids on a route: %s" % [key, n.name, tris, inst, Time.get_ticks_msec() - t0, str(bad.keys().slice(0, 8))])
			n.free()
		out.append("%s lamps %d" % [key, L.lamp_heads(key).size()])
	for k in 3:
		var tr := 0
		var tm: ArrayMesh = L._tree(k)
		for s in tm.get_surface_count(): tr += tm.surface_get_array_len(s) / 3
		out.append("tree %d tris %d" % [k, tr])
	print("\n".join(out))
	quit()