extends SceneTree
## Bakes every synthesised sound (scripts/audio/synth.gd) and the three radio stations (scripts/audio/music.gd)
## into assets/audio/, so the game loads files instead of synthesising at start-up.
##   sounds up to 2 s  -> assets/audio/<name>.res  (AudioStreamWAV, 16-bit 22.05 kHz, loop points kept)
##   longer sounds     -> assets/audio/<name>.ogg  (ffmpeg libvorbis; AudioManager sets loop on load)
## Run: Godot --headless --path . --script res://tools/audio_bake.gd   then   Godot --headless --path . --import
## Optional argument after "--": a name filter, e.g. -- engine_  (only names containing it).
## Needs ffmpeg on PATH for the .ogg files (winget Gyan.FFmpeg). Re-run after changing synth.gd or music.gd.

const Synth = preload("res://scripts/audio/synth.gd")
const Music = preload("res://scripts/audio/music.gd")


func _initialize() -> void:
	var filt := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filt = args[0]
	var out_dir := ProjectSettings.globalize_path("res://assets/audio")
	var tmp := ProjectSettings.globalize_path("res://build/audio_tmp")
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.make_dir_recursive_absolute(tmp)
	var made := 0
	var fails := 0
	var t0 := Time.get_ticks_msec()
	for n in Synth.all_names():
		if filt != "" and not n.contains(filt):
			continue
		var s := Synth.make(n)
		if not _write(n, s, Synth.is_loop(n), out_dir, tmp):
			fails += 1
		made += 1
	for i in Music.STATIONS.size():
		var n := "radio_station_%d" % i
		if filt != "" and not n.contains(filt):
			continue
		var s := Music.render(i)
		if not _write(n, s, true, out_dir, tmp, true):
			fails += 1
		made += 1
	print("BAKE audio: %d sounds, %d failed, %.1f s" % [made, fails, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if fails > 0 else 0)


func _write(n: String, s: PackedFloat32Array, loop: bool, out_dir: String, tmp: String, force_ogg := false) -> bool:
	var sec := s.size() / float(Synth.SR)
	var w := Synth.to_wav(s, loop)
	if sec <= 2.0 and not force_ogg:
		var err := ResourceSaver.save(w, "res://assets/audio/%s.res" % n)
		print("  %s.res %.2f s %s" % [n, sec, "ok" if err == OK else "ERROR %d" % err])
		return err == OK
	var wav := tmp.path_join(n + ".wav")
	w.save_to_wav(wav)
	var ogg := out_dir.path_join(n + ".ogg")
	var out := []
	var code := OS.execute("ffmpeg", ["-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a",
			"3" if n.begins_with("radio_") else "4", ogg], out, true)
	print("  %s.ogg %.2f s %s" % [n, sec, "ok" if code == 0 else "ffmpeg ERROR %d %s" % [code, str(out)]])
	return code == 0
