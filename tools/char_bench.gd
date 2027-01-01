extends "res://tools/char_shots.gd"
## Time on the card of the old and the new figures in the game's street, walking on the spot; needs a real window:
##   godot --path GAME --gpu-index 0 --position -4000,100 --resolution 1600x900 --audio-driver Dummy --script res://tools/char_bench.gd -- --out=C:/somewhere
## Prints BENCH|where|figure|ms on the card|quarter..three quarters|ms per frame: for "none" (the empty street) as they are, for a figure what it adds.
## near: one figure filling the picture (1.5 m); player: one figure as the chase camera sees the player (4.4 m); group: eight at 3..7 m.
func med(a: Array) -> float:
	a.sort(); return a[a.size() / 2]


## In quick turns (the street itself drifts by more than a figure costs): each round shows everybody for a moment, and what counts is
## the median over the rounds of the difference to the empty street in the same round.
func measure(place: String, who: Array, show_: Callable) -> void:
	var gpu := {}; var ft := {}
	for w in who: gpu[w] = []; ft[w] = []
	for r in 24:
		var c := {}; var t := {}
		for w in who:
			show_.call(w); await frames(5)
			c[w] = []; t[w] = []
			for i in 12:
				var u := Time.get_ticks_usec(); await process_frame; t[w].append((Time.get_ticks_usec() - u) / 1000.0)
				c[w].append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		for w in who: gpu[w].append(med(c[w]) - (med(c.none) if w != "none" else 0.0)); ft[w].append(med(t[w]) - (med(t.none) if w != "none" else 0.0))
	for w in who:
		var q: Array = gpu[w]; var m := med(q)
		print("BENCH|%s|%s|%.2f|%.2f..%.2f|%.2f" % [place, w, m, q[q.size() / 4], q[q.size() * 3 / 4], med(ft[w])])


func set_(_names: Array, _tag: String) -> void:      # called by _run at noon with everything standing ready
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	g.play_settings.limits.process_mode = Node.PROCESS_MODE_DISABLED; Engine.max_fps = 0; OS.low_processor_usage_mode = false; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var crowd := {}
	for w in ["sam", "sam_a", "kit_new"]:
		crowd[w] = []
		for i in 8:
			var f: Node3D = Figure.new(); f.configure({"model": w}); g.add_child(f); f.visible = false; crowd[w].append(f)
			f.global_position = o + way.cross(Vector3.UP) * ((i % 4) - 1.5) * 1.0 + way * (1.5 if i < 4 else -1.5); f.rotation = Vector3(0, atan2(-way.x, -way.z), 0); f.set_motion(1.4, true, 0.0)
	var one := func(w: String) -> void:
		stand([w] if w != "none" else [], 1.0)
		if w != "none": figs[w].set_motion(1.4, true, 0.0)
	var many := func(w: String) -> void:
		for k in crowd:
			for f in crowd[k]: f.visible = k == w
	print("CARD ", RenderingServer.get_video_adapter_name())
	var all := ["none", "sam", "sam_a", "kit_new", "robson"]
	look(Vector3(0.1, 1.62, 1.1), Vector3(0, 1.5, 0), 40.0); await frames(60); await measure("near", all, one)
	look(Vector3(0.6, 1.9, -4.4), Vector3(0, 1.2, 0), 60.0); await frames(60); await measure("player", all, one)
	stand([], 1.0); look(Vector3(0, 1.7, 5.0), Vector3(0, 1.0, 0), 60.0); await frames(60); await measure("group8", ["none", "sam", "sam_a", "kit_new"], many)
