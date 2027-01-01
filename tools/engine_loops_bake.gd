extends SceneTree
## Packs the loops of one or more engines into assets/audio/engines (2.9.0). First run import_style.py for the style.
##   Godot --headless --path . --script res://tools/engine_loops_bake.gd -- in=<folder with <style>.json and <style>/*.wav> mini van gt
## Writes <style>.res (two layers), <style>_low.res (one layer) and <style>_road.res (the traffic loop), packed as QOA.

const Loops = preload("res://scripts/audio/engine_loops.gd")
const Table = preload("res://scripts/audio/engine_table.gd")

var _dir := ""


func _initialize() -> void:
	var styles := []
	for s in OS.get_cmdline_user_args():
		if s.begins_with("in="): _dir = s.substr(3)
		elif s.begins_with("fx="): _fx(s.substr(3))
		else: styles.append(s)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Table.DIR))
	var bad := 0
	for s in styles:
		if not _style(s): bad += 1
	quit(bad)


func _wav(style: String, name: String, cycle := 0, cycles := 0, packed := true) -> AudioStreamWAV:
	var o := {"compress/mode": 2 if packed else 0}
	if cycle > 0:
		o.merge({"edit/loop_mode": 2, "edit/loop_begin": cycle, "edit/loop_end": cycle * (cycles + 1)})
	var w := AudioStreamWAV.load_from_file(_dir.path_join("%s/%s.wav" % [style, name]), o)
	if cycle > 0: w.mix_rate = cycle * 8
	return w


## fx=<name>[:begin:end]: one sound of <in>/<name>.wav to assets/audio, looped from sample begin to end.
func _fx(s: String) -> void:
	var p := s.split(":")
	var o := {"compress/mode": 2}
	if p.size() > 2: o.merge({"edit/loop_mode": 2, "edit/loop_begin": int(p[1]), "edit/loop_end": int(p[2])})
	var w := AudioStreamWAV.load_from_file(_dir.path_join(p[0] + ".wav"), o)
	print("BAKE %s: %s" % [p[0], error_string(ResourceSaver.save(w, "res://assets/audio/%s.res" % p[0]))])


func _style(style: String) -> bool:
	var m = JSON.parse_string(FileAccess.get_file_as_string(_dir.path_join(style + ".json")))
	if m == null:
		print("BAKE %s: no %s.json" % [style, style])
		return false
	var size := []
	for low in [false, true]:
		var r := Loops.new()
		r.grid = PackedFloat32Array(m.grid)
		for l in m.loops:
			var n := "%s_%d_" % [l.load, int(l.rpm)]
			var k: String = "M" if low else "A"
			r.a.append(_wav(style, n + k, int(l[k].P), int(l.N)))
			r.gain_a.append(l[k].gain)
			if not low:
				r.b.append(_wav(style, n + "B", int(l.B.P), int(l.N)))
				r.gain_b.append(l.B.gain)
		r.start = _wav(style, "start")
		r.stop = _wav(style, "stop")
		r.thump = _wav(style, "thump", 0, 0, false)
		r.gain_start = m.ev.start.gain
		r.gain_stop = m.ev.stop.gain
		r.gain_thump = m.ev.thump.gain
		r.eq = PackedFloat32Array(m.eq)
		r.idle = m.idle
		r.redline = m.red
		r.params = m.player
		r.params.trim_db = m.trim_db
		var f := Table.file(style, low)
		if ResourceSaver.save(r, f) != OK: return false
		size.append(FileAccess.get_file_as_bytes(f).size())
	var w := _wav(style, "road", int(m.road.P), int(m.road.N))
	w.set_meta(&"level", m.road.rms)
	w.set_meta(&"idle", m.idle)
	w.set_meta(&"red", m.red)
	var g := Table.road_file(style)
	if ResourceSaver.save(w, g) != OK: return false
	size.append(FileAccess.get_file_as_bytes(g).size())
	print("BAKE %s: two layers %d, Low %d, traffic %d bytes" % [style, size[0], size[1], size[2]])
	return true
