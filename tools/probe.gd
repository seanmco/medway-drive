extends SceneTree
# What is mapped at a point: buildings containing or near it, and roads near it.
func _init() -> void:
	Terrain.setup()
	var a := OS.get_cmdline_user_args()
	var q := Vector2(float(a[0]), float(a[1]))
	var key := "%d_%d" % [floori(q.x / 1000.0), floori(q.y / 1000.0)]
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
	print("PROBE tile ", key, " ground ", Terrain.height(q.x, q.y))
	for f in data:
		var t: Dictionary = f.get("t", {})
		var raw: Array = f["p"]
		var p := PackedVector2Array()
		for i in range(0, raw.size() - 1, 2):
			p.append(Vector2(float(raw[i]) * 0.1, float(raw[i + 1]) * 0.1))
		if t.has("building"):
			var near := INF
			for i in p.size() - 1:
				near = minf(near, Geometry2D.get_closest_point_to_segment(q, p[i], p[i + 1]).distance_to(q))
			if Geometry2D.is_point_in_polygon(q, p) or near < 30.0:
				var lo := p[0]
				var hi := p[0]
				for v in p:
					lo = lo.min(v)
					hi = hi.max(v)
				print("PROBE building ", t, " points ", p.size(), " edge dist ", snappedf(near, 0.1), " bbox ", lo, " ", hi, " centre ground ", Terrain.height((lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5))
		elif t.has("highway"):
			for i in p.size() - 1:
				var d := Geometry2D.get_closest_point_to_segment(q, p[i], p[i + 1]).distance_to(q)
				if d < 12.0:
					var e: Array = f.get("e", [])
					print("PROBE road ", t.get("highway"), " ", t.get("name", ""), " dist ", snappedf(d, 0.1), " seg ", p[i], p[i + 1], " e ", (e[i] if e.size() > i else "none"), " bridge ", t.get("bridge", "no"), " layer ", t.get("layer", ""))
					break
	quit(0)

