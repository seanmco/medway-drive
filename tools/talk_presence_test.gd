extends SceneTree
## Headless data test (OWNER_REQUESTS_2_0 section 8, "actor removed but still talking"): every "say" step in
## data/missions/*.json must come from someone who is there to say it. Walks each mission's steps in order and
## keeps who is about:
##   - "sam" is the player, always there.
##   - present: placed by an "actor" step ("place"), or by a scene's "place" / "walk" cue (cast figures stay
##     where a scene leaves them); gone after "actor" "remove" or a scene "call" cue's "remove_cast".
##   - in a crew spawned by "spawn_crew" (its members from scripts/crews.gd CREWS, plus the crew id itself)
##     until "clear_crew"; the one switched to by "switch_character" ("as" / "to" / "id").
##   - in the car: the say step (or the step itself) carries "passenger": <id> (car_entry.gd seats that director
##     figure in the passenger seat while the step runs, story_01 Kit).
##   - on the phone: the say step has "phone": true, or its text starts "(phone)".
##   - staged off-screen but there: the text starts with a "(... from ...)" direction ("(shouting from a van)").
##   Also: a step's "passenger" must be a cast member with a look; "waits_in_car" needs a "passenger".
##   - walk-ons who are not in data/story/cast.json: a taxi fare ("Passenger") after the pick-up stop, a guard
##     while a "stealth_zone" runs.
## Speakers are matched to cast ids by id, short name or name (case-insensitive), as voice_player.gd does.
##   godot --headless --path . --script res://tools/talk_presence_test.gd
## Prints one "TEST talk_presence <mission> FAIL ..." line per line spoken by nobody, and
## "TEST talk_presence PASS|FAIL (n failed, m lines checked)"; exit code 1 on any failure.

const Crews = preload("res://scripts/crews.gd")

var cast := {}
var names := {}          # lower-case id / short / name -> cast id
var scenes := {}


func _initialize() -> void:
	var cd = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/cast.json"))
	cast = cd.cast if cd is Dictionary and cd.get("cast") is Dictionary else {}
	for id in cast:
		names[str(id).to_lower()] = str(id)
		for k in ["short", "name"]:
			var v := str((cast[id] as Dictionary).get(k, "")).strip_edges().lstrip("\"").rstrip("\"").to_lower()
			if v != "":
				names[v] = str(id)
	for f in DirAccess.get_files_at("res://data/story"):
		if f.begins_with("scenes_") and f.ends_with(".json"):
			var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/" + f))
			if d is Dictionary and d.get("scenes") is Dictionary:
				for sid in d.scenes:
					scenes[sid] = d.scenes[sid]
	var fails := 0
	var checked := 0
	var files := Array(DirAccess.get_files_at("res://data/missions"))
	files.sort()
	for f in files:
		if not str(f).ends_with(".json"):
			continue
		var m = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/" + f))
		if not (m is Dictionary) or not (m.get("steps") is Array):
			continue
		var r := check_mission(m)
		checked += int(r.checked)
		for line in r.bad:
			fails += 1
			print("TEST talk_presence %s FAIL %s" % [str(m.get("id", f)), line])
	# the rule itself: story_01's Kit rides in the passenger seat, not removed from the world
	var m1 = JSON.parse_string(FileAccess.get_file_as_string("res://data/missions/story_01.json"))
	var kit_rides := false
	var kit_removed := false
	for s in m1.steps:
		if str(s.get("passenger", "")) == "kit":
			kit_rides = true
		if str(s.type) == "actor" and str(s.get("do", "")) == "remove" and str(s.get("id", "")) == "kit":
			kit_removed = true
	var ok1 := kit_rides and not kit_removed
	if not ok1:
		fails += 1
	print("TEST talk_presence story_01_kit_passenger %s" % ("PASS" if ok1 else "FAIL"))
	# and the check catches the old data: a say after the actor was removed
	var old := check_mission({"id": "t", "category": "story", "steps": [
		{"type": "actor", "do": "place", "id": "kit", "x": 0, "z": 0},
		{"type": "goto", "x": 1, "z": 1, "vehicle": "car"},
		{"type": "actor", "do": "remove", "id": "kit"},
		{"type": "say", "speaker": "kit", "text": "Right out of here."},
		{"type": "say", "speaker": "kit", "text": "On the bridge.", "passenger": "kit"},
		{"type": "say", "speaker": "kit", "text": "Ring me.", "phone": true}]})
	var ok2: bool = old.bad.size() == 1 and int(old.checked) == 3
	if not ok2:
		fails += 1
	print("TEST talk_presence catches_removed_speaker %s  %s" % ["PASS" if ok2 else "FAIL", old.bad])
	print("TEST talk_presence %s (%d failed, %d lines checked)" % ["PASS" if fails == 0 else "FAIL", fails, checked])
	quit(1 if fails > 0 else 0)


## "(from a van)", "(shouting from a van)", "(from the stairs)": staged as heard from somewhere near.
static func _staged_from(text: String) -> bool:
	if not text.begins_with("("):
		return false
	var e := text.find(")")
	return e > 0 and (" " + text.substr(1, e - 1) + " ").contains(" from ")


func cast_id(speaker: String) -> String:
	var l := speaker.strip_edges().lstrip("\"").rstrip("\"").to_lower()
	return names.get(l, "")


func _crew_members(crew: String) -> Array:
	var c := str(Crews.ALIASES.get(crew, crew))
	var out := [c]
	var def: Dictionary = Crews.CREWS.get(c, {})
	for k in ["members"]:
		if def.get(k) is Array:
			out.append_array(def[k])
	if str(def.get("cast", "")) != "":
		out.append(str(def.cast))
	return out


## {"bad": [descriptions], "checked": n}
func check_mission(m: Dictionary) -> Dictionary:
	var present := {"sam": true}
	var crews := {}            # crew id -> members
	var stealth := false
	var fare := false
	var taxi := str(m.get("category", "")) == "taxi"
	var bad := []
	var checked := 0
	var steps: Array = m.steps
	for i in steps.size():
		var s = steps[i]
		if not (s is Dictionary):
			continue
		var t := str(s.get("type", ""))
		match t:
			"actor":
				var id := str(s.get("id", ""))
				if str(s.get("do", "")) == "remove":
					present.erase(id)
				else:
					present[id] = true
			"scene":
				var sc = scenes.get(str(s.get("id", "")), {})
				for c in (sc.get("cues", []) if sc is Dictionary else []):
					var d := str(c.get("do", ""))
					if d in ["place", "walk"] and str(c.get("actor", "")) != "":
						present[str(c.actor)] = true
					if c.get("remove_cast") is Array:
						for id in c.remove_cast:
							present.erase(str(id))
			"spawn_crew":
				var cr := str(s.get("crew", s.get("id", "")))
				var mem := _crew_members(cr)
				if s.get("members") is Array:
					mem.append_array(s.members)
				crews[cr] = mem
			"clear_crew":
				crews.erase(str(s.get("crew", s.get("id", ""))))
			"switch_character":
				for k in ["as", "to", "id", "character"]:
					if str(s.get(k, "")) != "":
						present[str(s[k])] = true
				for k in ["a", "b"]:
					if s.get(k) is Dictionary and str(s[k].get("id", "")) != "":
						present[str(s[k].id)] = true
			"stealth_zone":
				stealth = true
			"stealth_end":
				stealth = false
			"goto", "pickup":
				if taxi:
					fare = true
			"deliver":
				if taxi:
					fare = false
		# the car_entry.gd keys: a passenger is a cast member with a look (the director makes the figure)
		if s.has("passenger"):
			var pid := str(s.passenger)
			if not (cast.get(pid, {}).get("look") is Dictionary):
				bad.append("step %d: passenger '%s' is not a cast member with a look" % [i, pid])
		if s.has("waits_in_car") and not s.has("passenger"):
			bad.append("step %d: waits_in_car with no passenger" % i)
		if t != "say":
			continue
		checked += 1
		var who := str(s.get("speaker", ""))
		var text := str(s.get("text", "")).strip_edges()
		if who.to_lower() == "sam" or cast_id(who) == "sam":
			continue
		if bool(s.get("phone", false)) or text.begins_with("(phone)") or _staged_from(text):
			continue
		var id := cast_id(who)
		if id == "":
			# a walk-on: a fare in the cab, a guard on his rounds
			if (taxi and fare) or stealth:
				continue
			id = who
		if present.has(id) or present.has(who):
			continue
		if str(s.get("passenger", "")) == id:
			continue
		var in_crew := false
		for cr in crews:
			if (crews[cr] as Array).has(id) or (crews[cr] as Array).has(who):
				in_crew = true
		if in_crew:
			continue
		bad.append("step %d: %s says \"%s\" but is not there (not placed, not in the car, not on the phone)" % [i, who, text.left(60)])
	return {"bad": bad, "checked": checked}
