extends SceneTree
## Measures the walking crowd (section 9 of PLAN_2_2): sideways jumps at corners and slip of planted feet by build.
##   godot --headless --path . --fixed-fps 60 --script res://tools/feet_crowd.gd [-- old]
const WalkGraph = preload("res://scripts/walk_graph.gd")
const KEY := "-2_-1"
var pd: Node


func _initialize() -> void:
	_go()


func _go() -> void:
	var old := "old" in OS.get_cmdline_user_args()
	Terrain.setup()
	await process_frame
	var F = load("res://old/figure.gd" if old else "res://scripts/figure.gd")
	print("CROWD %s" % ("OLD" if old else "NEW"))
	# stride: a figure moved at a steady pace, its feet watched
	for bd: float in [0.82, 1.0, 1.25]:
		for spd: float in [1.35, 3.6]:
			var f: Node3D = F.new()
			f.configure({"height": 1.74, "build": bd, "top": "#2b4a7a", "sex": "M", "outfit": ["hoodie", "jeans", "trainers"]})
			get_root().add_child(f)
			var sk: Skeleton3D = f._skel
			var bone := sk.find_bone("LeftToes")
			var worst: Array[float] = []
			var from := Vector3.INF
			for i in 300:
				f.position.z -= spd / 60.0
				f.set_motion(spd, true, 0.0)
				await process_frame
				if i < 60:
					continue
				var b: Vector3 = sk.global_transform * sk.get_bone_global_pose(bone).origin
				if b.y < 0.028 * f._k + 0.008:
					if from == Vector3.INF:
						from = b
						worst.append(0.0)
					worst[-1] = maxf(worst[-1], absf(b.z - from.z))
				else:
					from = Vector3.INF
			worst.sort()
			print("  build %.2f at %.2f m/s: slip a step %.1f cm" % [bd, spd, 100.0 * (worst[worst.size() / 2] if not worst.is_empty() else NAN)])
			f.free()
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % KEY))
	var res := TileBuilder.build(data, KEY)
	pd = load("res://old/pedestrians.gd" if old else "res://scripts/pedestrians.gd").new()
	get_root().add_child(pd)
	pd._rng.seed = 7
	pd.setup(null)
	pd._rng.seed = 7
	pd.add_tile(KEY, WalkGraph.new().build(res, data, KEY))
	pd.focus_override = Vector3(-1500, Terrain.height(-1500, -500), -500)
	pd.target_override = 120
	var last := {}
	var jumps := 0
	var big := 0.0
	var steps := 0
	var all := PackedFloat32Array()
	var off := 0
	for i in 3600:
		await process_frame
		for w in 160:
			if pd._state[w] == 0 or pd._dodge[w] > 0.0 or pd._off[w] != Vector2.ZERO:
				last.erase(w)
				continue
			var p: Vector3 = pd._pos[w]
			if last.has(w):
				var d := Vector2(p.x - last[w].x, p.z - last[w].z).length()
				var too: float = d - (pd._cur[w] + 0.65) / 60.0
				steps += 1
				if d < 6.0 and too > 0.02:
					jumps += 1
					big = maxf(big, d)
					all.append(d)
				if pd._state[w] == 1 and d > 0.004:
					var v := Vector2(p.x - last[w].x, p.z - last[w].z).normalized()
					var face := Vector2(-sin(pd._yaw[w]), -cos(pd._yaw[w]))
					if absf(v.angle_to(face)) > 0.6:
						off += 1
			last[w] = p
	all.sort()
	print("  %d walkers, 60 s: %d jumps of more than 2 cm beyond a step (median %.2f m, biggest %.2f m), walking askew %.2f%% of the time" % [pd.walker_count(), jumps, all[all.size() / 2] if not all.is_empty() else 0.0, big, 100.0 * off / maxi(steps, 1)])
	quit()
