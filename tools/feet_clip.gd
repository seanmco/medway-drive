extends SceneTree
const Figure = preload("res://scripts/figure.gd")
func _initialize() -> void:
	_go()
func _go() -> void:
	var f := Figure.new()
	get_root().add_child(f)
	await process_frame
	var sk: Skeleton3D = f._skel
	for i in sk.get_bone_count():
		printt(i, sk.get_bone_name(i), sk.get_bone_parent(i), sk.get_bone_global_rest(i).origin)
	for an in f._ap.get_animation_list():
		var a: Animation = f._ap.get_animation(an)
		print(an, " len ", a.length, " tracks ", a.get_track_count(), " loop ", a.loop_mode)
	for an in ["walk", "run", "idle"]:
		var a: Animation = f._ap.get_animation(an)
		f._ap.play(an)
		print("== ", an)
		for s in 25:
			f._ap.seek(a.length * s / 24.0, true)
			sk.force_update_all_bone_transforms()
			var L := sk.get_bone_global_pose(sk.find_bone("LeftFoot")).origin
			var R := sk.get_bone_global_pose(sk.find_bone("RightFoot")).origin
			var H := sk.get_bone_global_pose(0).origin
			var t := sk.find_bone("LeftToes")
			var T := sk.get_bone_global_pose(t).origin if t >= 0 else Vector3.ZERO
			print("%.3f L z%.3f y%.3f  toe z%.3f y%.3f  R z%.3f y%.3f hips y%.3f" % [a.length * s / 24.0, L.z, L.y, T.z, T.y, R.z, R.y, H.y])
	quit()