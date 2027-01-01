extends SceneTree
## The larger warm-up (scripts/warmup.gd MORE) runs only where there is memory for it, and never on Low.
##   godot --headless --path . --script res://tools/warmup_gate_test.gd
func _init() -> void:
	var w: GDScript = load("res://scripts/warmup.gd")
	var gb := 1024 * 1024 * 1024
	var bad := 0
	for c: Array in [["8_gb_off", 8 * gb, 2, false], ["12_gb_off", 12 * gb, 3, false], ["16_gb_on", 16 * gb, 2, true], ["16_gb_reported_15_7_on", int(15.7 * gb), 2, true],
			["medium_on", 16 * gb, 1, true], ["ultra_on", 32 * gb, 3, true], ["low_off", 32 * gb, 0, false], ["unknown_off", -1, 2, false], ["zero_off", 0, 2, false]]:
		var ok: bool = w.more_wanted(c[1], c[2]) == c[3]
		if not ok: bad += 1
		print("TEST warmup_gate_%s %s" % [c[0], "PASS" if ok else "FAIL"])
	print("TEST warmup_gate %s (this PC: %.1f GB)" % ["PASS" if bad == 0 else "FAIL", OS.get_memory_info().physical / float(gb)])
	quit(1 if bad else 0)
