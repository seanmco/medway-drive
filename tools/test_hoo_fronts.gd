extends SceneTree
## Headless check of scripts/lm_sv_hoo_fronts.gd:
##   godot --headless --path . --script res://tools/test_hoo_fronts.gd
## Nothing may stand on a carriageway, every plot must read, and it prints how much there is to draw.

func _init() -> void:
	var H = load("res://scripts/lm_sv_hoo_fronts.gd")
	var roads := []
	for key: String in H.KEYS:
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
		for f in j:
			var t: Dictionary = f.get("t", {})
			if not t.has("highway") or t.highway in ["footway", "path", "steps", "cycleway", "service"]:
				continue
			var p: Array = f.p
			for i in range(0, p.size() - 3, 2):
				roads.append([Vector2(p[i], p[i + 1]) * 0.1, Vector2(p[i + 2], p[i + 3]) * 0.1, t.get("name", "")])
	var low := ["wall", "wallc", "pier", "pierc", "hedge", "panel", "post", "picket", "rails", "railing", "gate", "bush", "ballbush", "trunk", "rock", "garage", "shed", "bin", "pole", "board", "cabinet", "gritbin", "busflag", "bollard", "hoop", "lamp_swan", "lamp_plain", "lamp_arm", "spiky", "carport", "step"]
	var bad := 0
	var insts := 0
	var near := 0
	var most := 0
	var cells := {}
	for key: String in H.KEYS:
		for c: Callable in H.factories(key):
			cells[c.get_bound_arguments()[0]] = true
	for cell: Vector2i in cells:
		var k = H.gather(cell)
		var tris := 0
		for part: String in k.inst:
			var xs: Array = k.inst[part][0]
			insts += xs.size()
			var mesh: Mesh = H._parts.get(part)
			if mesh == null:
				print("NO PART ", part)
				bad += 1
				continue
			for s in mesh.get_surface_count():
				tris += mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 3 * xs.size()
			if not part in low:
				continue
			for xf: Transform3D in xs:
				var ends := [xf.origin + k.o]
				if part in ["wall", "wallc", "hedge", "panel", "picket", "rails", "railing", "gate"]:
					ends.append(xf * Vector3(1, 0, 0) + k.o)
				for e: Vector3 in ends:
					var q := Vector2(e.x, e.z)
					for r in roads:
						var d := Geometry2D.get_closest_point_to_segment(q, r[0], r[1]).distance_to(q)
						if d < 3.45:
							bad += 1
							print("ON ROAD %s at %.1f, %.1f: %.2f m from the middle of %s" % [part, q.x, q.y, d, r[2]])
							break
		tris += k.gv.land.size() / 3 + k.gv.lawn.size() / 3
		near += tris
		most = maxi(most, tris)
	print("HOO test: %d cells, %d placed parts, %d near triangles in all, %d in the fullest cell, %d faults" % [cells.size(), insts, near, most, bad])
	quit(1 if bad > 0 else 0)