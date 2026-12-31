extends SceneTree
## Does any hand-made model (LandmarkSets.factories) stand in or right before a house that is drawn as one of the five types? No window needed.
## Run: godot --headless --path . --script res://tools/house_types_clash.gd [-- 1_1 0_1 ...]

const HouseSwap = preload("res://scripts/house_swap.gd")
const HouseKit = preload("res://scripts/house_kit.gd")


func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	Terrain.setup()
	HouseKit.warm()
	HouseSwap.warm()
	HouseSwap.only = []
	var keys: Array = Array(OS.get_cmdline_user_args())
	if keys.is_empty():
		var seen := {}
		for l: Array in HouseSwap.streets.values():
			for s: Array in l:
				for dx in [-300.0, 300.0]:
					for dz in [-300.0, 300.0]: seen["%d_%d" % [floori((s[0] + dx) / 1000.0), floori((s[1] + dz) / 1000.0)]] = true
		keys = seen.keys()
	var bad := 0
	for key: String in keys:
		var path := "res://data/tiles/t_%s.json" % key
		if not FileAccess.file_exists(path): continue
		var feats: Array = JSON.parse_string(FileAccess.get_file_as_string(path))
		var res := TileBuilder.build(feats, key)
		var p := HouseSwap.plan(res, feats, key)
		if p.houses.is_empty(): continue
		var grid := {}                 # 10 m square -> houses
		for e: Dictionary in p.houses:
			var inv: Transform3D = Transform3D(Basis(Vector3(e.n.y, 0, -e.n.x), Vector3.UP, Vector3(e.n.x, 0, e.n.y)), e.at.origin).affine_inverse()
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					var k := Vector2i(floori(e.at.origin.x / 10.0) + dx, floori(e.at.origin.z / 10.0) + dz)
					if not grid.has(k): grid[k] = []
					grid[k].append([e, inv])
		var hits := {}
		var corners := 0
		for maker in LandmarkSets.factories(key):
			var made = (maker as Callable).call() if maker is Callable else maker
			for part in (made if made is Array else [made]):
				if not part is Node: continue
				root.add_child(part)
				for g in [part] + part.find_children("*", "GeometryInstance3D", true, false):
					var pts := PackedVector3Array()
					if g is MeshInstance3D and g.mesh != null:
						for s in g.mesh.get_surface_count(): pts.append_array(g.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
					elif g is MultiMeshInstance3D and g.multimesh != null:
						for i in g.multimesh.instance_count: pts.append(g.multimesh.get_instance_transform(i).origin)
					corners += pts.size()
					for v in pts:
						var w: Vector3 = g.global_transform * v
						for h: Array in grid.get(Vector2i(floori(w.x / 10.0), floori(w.z / 10.0)), []):
							var q: Vector3 = h[1] * w
							if absf(q.x) < h[0].width * 0.5 - 0.1 and q.z < 1.3 and q.z > -h[0].depth and q.y > 0.6 and q.y < 7.0:
								var id := "%s / %s" % [part.name, g.name]
								if not hits.has(id): hits[id] = {}
								hits[id][Vector2i(h[0].at.origin.x, h[0].at.origin.z)] = true
				part.free()
		print("tile %s: %d houses, %d corners of hand-made models, %d models in the way" % [key, p.houses.size(), corners, hits.size()])
		for id: String in hits: print("  CLASH ", id, " with ", hits[id].size(), " houses: ", hits[id].keys().slice(0, 4))
		bad += hits.size()
	print("TEST house_types_clash: %s" % ("PASS" if bad == 0 else "FAIL %d" % bad))
	quit(0 if bad == 0 else 1)
