extends SceneTree
## Headless test for voiced dialogue: every spoken line in the data has audio, the audio loads, and
## scripts/voice_player.gd finds and routes lines. Run (after Godot --headless --path . --import):
##   Godot --headless --path . --script res://tools/voice_test.gd
## Prints "  ok/FAIL <check>" lines, overrun notes, then "TEST voice PASS/FAIL (n failed)"; exit 1 on failure.
## The line ids are worked out here the same way as tools/voices/voice_lines.py collect(), so a line added to
## the data but not yet voiced shows up as a failure until voice_lines.py is re-run.

const VoicePlayer = preload("res://scripts/voice_player.gd")
const Phone = preload("res://scripts/phone.gd")

var fails := 0
var passes := 0
var alias := {}


func check(name: String, ok: bool, detail := "") -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("  FAIL %s %s" % [name, detail])


func _initialize() -> void:
	_load_alias()
	var lines := collect()
	var vp: Node = VoicePlayer.new()
	if AudioServer.get_bus_index("Music") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Music")
	root.add_child(vp)
	vp.setup(null)
	_test_manifest(vp, lines)
	_test_overruns(vp)
	_test_lookup(vp, lines)
	_test_player(vp, lines)
	_test_phone(vp)
	print("  ok %d checks" % passes)
	print("TEST voice %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


# ---------------- the lines in the data (mirror of voice_lines.py collect) ----------------

func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _load_alias() -> void:
	var cast: Dictionary = (_json("res://data/story/cast.json") as Dictionary).get("cast", {})
	for cid in cast:
		alias[str(cid).to_lower()] = str(cid)
		for k in ["short", "name"]:
			var v := str((cast[cid] as Dictionary).get(k, "")).strip_edges().lstrip("\"").rstrip("\"").to_lower()
			if v != "" and not alias.has(v):
				alias[v] = str(cid)


func _norm(s: String) -> String:
	var l := s.strip_edges().to_lower()
	if alias.has(l):
		return alias[l]
	return "unknown" if l == "" else l.replace(" ", "_")


func _safe(s: String) -> String:
	var re := RegEx.create_from_string("[^a-z0-9_]+")
	var out := re.sub(s.to_lower(), "_", true)
	return out.lstrip("_").rstrip("_")


func _call_lines(lines: Variant, caller: String) -> Array:
	var out := []
	if not lines is Array:
		return out
	for l in lines:
		if l is Dictionary:
			out.append([str(l.get("who", caller)), str(l.get("text", ""))])
		elif l is Array and (l as Array).size() >= 2:
			out.append([str(l[0]), str(l[1])])
		else:
			out.append([caller, str(l)])
	return out


func _add(out: Array, mission: String, kind: String, where: String, speaker: String, text: String) -> void:
	text = text.strip_edges()
	if text == "":
		return
	var sp := _norm(speaker)
	var h := ("%s|%s" % [sp, text]).sha1_text().substr(0, 8)
	out.append({"id": "%s_%s_%s" % [_safe(mission), _safe(where), h], "kind": kind, "speaker": sp, "text": text,
		"mission": _safe(mission), "short": "%s_%s" % [_safe(where), h]})


func _sorted_files(dir: String, prefix: String) -> Array:
	var fs := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json") and f.begins_with(prefix):
			fs.append(f)
	fs.sort()
	return fs


func collect() -> Array:
	var out := []
	var owner := {}
	for f in _sorted_files("res://data/missions", ""):
		var m: Dictionary = _json("res://data/missions/" + f)
		var mid := str(m.get("id", f.get_basename()))
		var steps: Array = m.get("steps", [])
		for i in steps.size():
			var s: Dictionary = steps[i]
			match str(s.get("type", "")):
				"say":
					_add(out, mid, "say", "s%02d" % i, str(s.get("speaker", "")), str(s.get("text", "")))
				"phone_call":
					var cl := _call_lines(s.get("lines"), str(s.get("from", "")))
					for j in cl.size():
						_add(out, mid, "call", "s%02dl%d" % [i, j], cl[j][0], cl[j][1])
				"scene":
					if s.has("id") and not owner.has(str(s.id)):
						owner[str(s.id)] = mid
	for f in _sorted_files("res://data/story", "scenes_"):
		var scenes: Dictionary = (_json("res://data/story/" + f) as Dictionary).get("scenes", {})
		for sid in scenes:
			var cues: Array = (scenes[sid] as Dictionary).get("cues", [])
			var mo := str(owner.get(sid, "scenes"))
			for k in cues.size():
				var c: Dictionary = cues[k]
				if str(c.get("do", "")) == "say":
					_add(out, mo, "scene", "%s_c%02d" % [sid, k], str(c.get("who", "")), str(c.get("text", "")))
				if c.get("phone_call") is Dictionary:
					var pc: Dictionary = c.phone_call
					var cl := _call_lines(pc.get("lines"), str(pc.get("from", "")))
					for j in cl.size():
						_add(out, mo, "call", "%s_c%02dl%d" % [sid, k, j], cl[j][0], cl[j][1])
	return out


# ---------------- manifest and files ----------------

func _test_manifest(vp: Node, lines: Array) -> void:
	var man: Dictionary = vp.manifest
	check("manifest_loads", man.size() > 0, "empty or missing assets/voice/manifest.json")
	check("lines_found", lines.size() >= 100, "only %d lines in the data" % lines.size())
	var want := {}
	var kinds := {}
	for l in lines:
		want[l.id] = true
		kinds[l.kind] = int(kinds.get(l.kind, 0)) + 1
		if not man.has(l.id):
			check("covered", false, "%s (%s: %s)" % [l.id, l.speaker, l.text])
			continue
		var e: Dictionary = man[l.id]
		check("text_" + l.id, str(e.get("text", "")) == l.text and str(e.get("speaker", "")) == l.speaker)
		check("file_named_" + l.id, str(e.get("file", "")) == "%s/%s.ogg" % [l.mission, l.short], str(e.get("file", "")))
		var path := "res://assets/voice/" + str(e.get("file", ""))
		check("file_exists_" + l.id, FileAccess.file_exists(path), path)
		check("imported_" + l.id, ResourceLoader.exists(path), "run Godot --headless --path . --import")
		var s: AudioStream = vp.stream_for(l.id)
		check("loads_" + l.id, s != null, path)
		if s != null:
			var n := s.get_length()
			check("length_" + l.id, n > 0.3 and absf(n - float(e.get("seconds", 0.0))) < 0.25,
				"stream %.2f s, manifest %.2f s" % [n, float(e.get("seconds", 0.0))])
		if bool(e.get("flagged", false)):
			print("  note: %s still flagged by Voice Studio's wording check after one re-render" % l.id)
	var extra := 0
	for id in man:
		if not want.has(id):
			extra += 1
	check("no_stale_entries", extra == 0, "%d manifest ids not in the data (re-run voice_lines.py)" % extra)
	print("  lines: %d (%s), manifest: %d" % [lines.size(), str(kinds), man.size()])


## Scene cue times are fixed: a voiced line longer than the gap to the next say cue gets cut off by it.
func _test_overruns(vp: Node) -> void:
	var n := 0
	for f in _sorted_files("res://data/story", "scenes_"):
		var scenes: Dictionary = (_json("res://data/story/" + f) as Dictionary).get("scenes", {})
		for sid in scenes:
			var says := []
			for c in (scenes[sid] as Dictionary).get("cues", []):
				if str(c.get("do", "")) == "say":
					says.append(c)
			for i in says.size() - 1:
				var secs: float = vp.seconds_for(str(says[i].who), str(says[i].text))
				var gap := float(says[i + 1].at) - float(says[i].at)
				if secs > gap + 0.15:
					n += 1
					print("  overrun: %s at %.1f s (%s) voice %.1f s, next line after %.1f s" % [sid, float(says[i].at), says[i].who, secs, gap])
	print("  overruns: %d scene lines run into the next (informational; retime cues in scenes_*.json)" % n)


## Every line is found the way the game asks for it: missions.subtitle sends the cast SHORT name (missions.who),
## director.line_shown and phone lines send the id as written in the data. The audio found must be this speaker
## saying these words (two lines with the same speaker and words may share one take).
func _test_lookup(vp: Node, lines: Array) -> void:
	var cast: Dictionary = (_json("res://data/story/cast.json") as Dictionary).get("cast", {})
	for l in lines:
		if not vp.manifest.has(l.id):
			continue
		var asks: Array = [str(l.speaker)]
		if cast.has(l.speaker):
			asks.append(str((cast[l.speaker] as Dictionary).get("short", l.speaker)))
		for who in asks:
			var id: String = vp.find_line(who, l.text)
			var e: Dictionary = vp.manifest.get(id, {})
			check("lookup_" + l.id, id != "" and str(e.get("speaker", "")) == l.speaker and str(e.get("text", "")) == l.text,
				"asked as \"%s\" got \"%s\"" % [who, id])
	# a call Sam makes: the other end is filtered, Sam's own voice is not
	var sam_line := ""
	var other := ""
	for id in vp.manifest:
		var e: Dictionary = vp.manifest[id]
		if str(e.get("kind", "")) == "call":
			if str(e.speaker) == "sam" and sam_line == "":
				sam_line = id
			elif str(e.speaker) != "sam" and other == "":
				other = id
	if sam_line != "" and other != "":
		vp.play_id(sam_line, "call", "sam")
		check("sam_rings_own_voice_clear", vp._flat.bus != "Phone", vp._flat.bus)
		vp.play_id(other, "call", "sam")
		check("sam_rings_other_end_filtered", vp._flat.bus == "Phone", vp._flat.bus)
		vp.stop()


# ---------------- voice_player ----------------

func _test_player(vp: Node, lines: Array) -> void:
	var pi := AudioServer.get_bus_index("Phone")
	check("phone_bus", pi != -1 and AudioServer.get_bus_send(pi) == "Voices")
	var has_bp := false
	if pi != -1:
		for k in AudioServer.get_bus_effect_count(pi):
			has_bp = has_bp or AudioServer.get_bus_effect(pi, k) is AudioEffectBandPassFilter
	check("phone_bandpass", has_bp)
	var ci := AudioServer.get_bus_index("VoiceCar")
	check("car_reverb", ci != -1 and AudioServer.get_bus_effect_count(ci) > 0 and AudioServer.get_bus_effect(ci, 0) is AudioEffectReverb)
	check("music_duck_effect", vp._duck != null)
	var kit := {}
	var pas := {}
	var call := {}
	for l in lines:
		if not vp.manifest.has(l.id):
			continue
		if l.kind == "say" and l.speaker in ["kit", "mags"] and kit.is_empty():
			kit = l
		if l.speaker == "passenger" and pas.is_empty():
			pas = l
		if l.kind == "call" and l.speaker != "sam" and call.is_empty():
			call = l
	if kit.is_empty() or vp.manifest.is_empty():
		check("have_sample_lines", false)
		return
	# by short name, as missions.subtitle sends it
	check("find_by_short_name", vp.find_line(str(kit.speaker).capitalize(), kit.text) == kit.id)
	check("find_by_cast_id", vp.find_line(str(kit.speaker), kit.text) == kit.id)
	if not pas.is_empty():
		check("find_passenger", vp.find_line("Passenger", pas.text) == pas.id)
	var n: float = vp.play_line(str(kit.speaker).capitalize(), kit.text)
	check("play_line", n > 0.3 and vp.speaking() and vp.current_id == kit.id)
	check("on_foot_bus", vp._flat.bus == "Voices" or vp._pos.bus == "Voices", vp._flat.bus)
	for i in 30:
		vp.tick(0.05)
	check("music_ducked", vp.duck_db() < -5.0, str(vp.duck_db()))
	vp.stop()
	check("stopped", not vp.speaking())
	for i in 40:
		vp.tick(0.05)
	check("music_restored", vp.duck_db() > -0.01, str(vp.duck_db()))
	# subtitles-only fallback
	var before: int = vp.missing
	check("no_audio_returns_zero", vp.play_line("kit", "A line nobody has written yet.") == 0.0 and not vp.speaking())
	check("missing_counted", vp.missing == before + 1)
	# in-car
	vp.in_car_fn = func() -> bool: return true
	vp.play_id(kit.id)
	check("in_car_bus", vp._flat.bus == "VoiceCar", vp._flat.bus)
	vp.in_car_fn = Callable()
	vp.stop()
	if not call.is_empty():
		vp.play_id(call.id)
		check("call_bus", vp._flat.bus == "Phone", vp._flat.bus)
		vp.stop()
	# by id with seconds
	check("seconds_for", absf(vp.seconds_for(str(kit.speaker).capitalize(), kit.text) - float(vp.manifest[kit.id].seconds)) < 0.001)


func _test_phone(vp: Node) -> void:
	var call := {}
	var reply := {}
	for id in vp.manifest:
		var e: Dictionary = vp.manifest[id]
		if str(e.get("kind", "")) == "call":
			if str(e.speaker) == "sam" and reply.is_empty():
				reply = e
			elif str(e.speaker) != "sam" and call.is_empty():
				call = e
	if call.is_empty():
		check("have_call_lines", false)
		return
	var ph: Node = Phone.new()
	root.add_child(ph)
	ph.setup(null, false)
	var lines: Array = [call.text]
	if not reply.is_empty():
		lines.append({"who": "sam", "text": reply.text})
	ph.phone_call(str(call.speaker), lines)
	vp.attach(null, null, ph)
	ph.tick(0.1)          # rings
	ph.press()            # answer
	vp._poll_phone()
	check("phone_line_plays", vp.speaking() and str(vp.manifest[vp.current_id].text) == str(call.text))
	check("phone_line_filtered", vp._flat.bus == "Phone", vp._flat.bus)
	check("phone_line_stretched", float(ph.line_left) >= float(call.seconds))
	if not reply.is_empty():
		ph.press()        # next line: Sam's reply
		vp._poll_phone()
		check("sam_reply_not_filtered", vp.speaking() and vp._flat.bus != "Phone", vp._flat.bus)
	ph.press()
	ph.press()
	check("hang_up_stops", not vp.speaking() or vp.current_kind != "call")
	vp.stop()
	ph.queue_free()
