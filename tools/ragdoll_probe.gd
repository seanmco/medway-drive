extends SceneTree
## Scratch probe for ragdoll stability at different pushes and joint kinds (crowd_test covers the real checks).
##   godot --headless --path . --fixed-fps 60 --script res://tools/ragdoll_probe.gd

const Ragdoll = preload("res://scripts/ragdoll.gd")
const Layers = preload("res://scripts/layers.gd")


func _initialize() -> void:
	_run()


func _run() -> void:
	var w := Node3D.new()
	root.add_child(w)
	var fb := StaticBody3D.new()
	fb.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(5000, 1, 3000)
	cs.shape = bs
	fb.add_child(cs)
	fb.position = Vector3(0, -0.5, 0)
	w.add_child(fb)
	var cases := [[Vector3(7, 3, 0), Vector3.INF], [Vector3(14, 0, 0), Vector3.INF], [Vector3(12, 5, 0), Vector3.INF],
		[Vector3(23, 6.6, 0), Vector3(0, 0.9, 0)], [Vector3(10, 3, 0), Vector3(0, 0.9, 0)], [Vector3(3, 1.4, 0), Vector3(0, 1.3, 0)]]
	var x := -2400.0
	var modes: Array = OS.get_cmdline_user_args() if not OS.get_cmdline_user_args().is_empty() else ["full", "plain", "pin"]
	for mode in modes:
		Ragdoll.joint_mode = mode
		var rd := Ragdoll.new()
		w.add_child(rd)
		await process_frame
		print("joints ", mode)
		for c in cases:
			x += 100.0
			var start := Vector3(x, 0.12, 0)
			var hp: Vector3 = c[1]
			if hp != Vector3.INF:
				hp += start
			var id: int = rd.spawn(Transform3D(Basis.IDENTITY, start), {}, c[0], hp, 2.0, true)
			var low := INF
			var high := -INF
			var settled := -1
			for k in 720:
				await physics_frame
				if not rd.is_active(id):
					break
				var pp: Vector3 = rd.pelvis_position(id)
				low = minf(low, pp.y)
				high = maxf(high, pp.y)
				if settled < 0 and rd.is_settled(id):
					settled = k
			print("  push %s: pelvis lowest %.2f highest %.2f, settled at physics frame %d" % [c[0], low, high, settled])
			rd.clear_all()
		rd.queue_free()
	quit()
