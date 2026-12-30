extends SceneTree
## Cuts the car lanes out of the mapped outlines of the Pentagon Centre's inner blocks, by the rule of TileBuilder's lane_cut.
## Reads tools/models/lm_sv_chatham_brook_cut_in.json (roads as x, z, x, z, half width; rings), writes lm_sv_chatham_brook_inner.json beside it.
func _init() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/models/lm_sv_chatham_brook_cut_in.json"))
	var out := {}
	for id: String in d.rings:
		var ring := PackedVector2Array()
		for q in d.rings[id]: ring.append(Vector2(q[0], q[1]))
		if Geometry2D.is_polygon_clockwise(ring): ring.reverse()
		var rects: Array = []
		for r in d.roads:
			var a := Vector2(r[0], r[1])
			var b := Vector2(r[2], r[3])
			var half: float = r[4] + 0.7
			var u := (b - a).normalized()
			var n := Vector2(-u.y, u.x) * half
			var rc := PackedVector2Array([a - u * half + n, b + u * half + n, b + u * half - n, a - u * half - n])
			if Geometry2D.is_polygon_clockwise(rc): rc.reverse()
			rects.append(rc)
		var pieces: Array = [ring]
		var progress := true
		while progress and not rects.is_empty():
			progress = false
			var waiting: Array = []
			for rc in rects:
				var next: Array = []
				var holed := false
				for shape in pieces:
					var res := Geometry2D.clip_polygons(shape, rc)
					var hole := false
					for part in res: hole = hole or Geometry2D.is_polygon_clockwise(part)
					if hole:
						holed = true
						next.append(shape)
					else: next.append_array(res)
				pieces = next
				if holed: waiting.append(rc)
				else: progress = true
			rects = waiting
		var keep: Array = []
		for p: PackedVector2Array in pieces:
			var ar := 0.0
			var per := 0.0
			for i in p.size():
				ar += p[i].cross(p[(i + 1) % p.size()]) * 0.5
				per += p[i].distance_to(p[(i + 1) % p.size()])
			var wid := 2.0 * absf(ar) / per
			print("CUT %s area %.0f width %.1f points %d" % [id, absf(ar), wid, p.size()])
			if absf(ar) < 14.0 or wid < 1.6: continue
			var l: Array = []
			for q in p: l.append([snappedf(q.x, 0.01), snappedf(q.y, 0.01)])
			keep.append(l)
		print("CUT %s: lanes left inside %d, kept %d" % [id, rects.size(), keep.size()])
		out[id] = keep
	FileAccess.open("res://tools/models/lm_sv_chatham_brook_inner.json", FileAccess.WRITE).store_string(JSON.stringify(out))
	quit()
