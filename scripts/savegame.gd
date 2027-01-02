extends RefCounted
## Whole-game save and continue (roadmap 2.0.0): where you are, which car, the time of day, money, which story
## slot you were playing (and that slot's mission, checkpoint and missions done), the player's weapons.
## Its own file, user://game_save.json, separate from the settings file and the story slots (settings.gd).
## The file has a version number; upgrade() brings any older file up to VERSION instead of breaking it, the same
## rule as the settings and story saves. Written to a .tmp file first and then moved over the old one, with the
## previous save kept as .bak, so a crash while saving never leaves a broken file.
##
## The story slot stays the authority for story progress (missions.gd saves it after every checkpoint); this
## file records which slot to continue and a copy of its summary for the menu, and restores free-roam money.
##
## ======================================== INTEGRATION (main.gd) ========================================
## 1. Preload: const SaveGame = preload("res://scripts/savegame.gd")   (static functions only; no node)
## 2. Saving: when the player pauses and picks "Save", and automatically after every mission passed
##    (missions.gd signal, or in main where it handles the end of a mission):
##        if SaveGame.can_save(self): SaveGame.save(self)
##    can_save() is false while wanted (level > 0), with no car, or mid-way through a mission step that has no
##    checkpoint (missions.active with no resume point) - the menu can grey the button out with it.
## 3. Main menu: a "Continue" button, shown when SaveGame.has_save(); its text SaveGame.summary().
##    On press:
##        var d := SaveGame.load_data()
##        if not d.is_empty():
##            var sp := SaveGame.spawn_of(d)          # {"pos": Vector3, "yaw": float, "name": String, "on_foot": bool}
##            _start_at(sp)                           # new main.gd helper, like _start(i) but with sp.pos and
##                                                    #  place_lbl.text = sp.name (copy _start's lines 1162-1177)
##            SaveGame.apply(self, d, false)          # car style and paint, hour, money, story slot, weapons
##    and where the spawn finishes (after car_entry.start_in_car()), turn the car to sp.yaw:
##            car.place(car.global_position, Vector3(sin(sp.yaw), 0, cos(sp.yaw)))
##    and, if sp.on_foot, car_entry.start_on_foot(car.global_position + car side * 2.5, sp.yaw).
##    apply(game, d, true) instead calls game._spawn_at(Vector2(x, z)) itself (useful from the pause menu).
## 4. Reads (all optional, skipped when missing): game.car (style, paint, set_style, global_transform),
##    game.daynight (hour, set_hour), game.missions (slot, save, money(), use_slot(), _set_money(), active),
##    game.weapons (player_inv, player_weapon), game.wanted (level), game.car_entry (driving()), game.player,
##    game.place_lbl (the place name shown on the HUD), game.inventory (to_save(), from_save(); 2.0.0 torch kit).
## No input actions, no command-line flags. Headless test: godot --headless --path . --script res://tools/wanted_test.gd
## =========================================================================================================

const Mods = preload("res://scripts/vehicle_mods.gd")
const Settings = preload("res://scripts/settings.gd")
const KartTimes = preload("res://scripts/karts/kart_times.gd")

const VERSION := 1
const KERB_PAINT_2_0 := ["#3a3d42", "#101114", "#e8e8ea", "#9aa0a6", "#1f3f7a", "#8a1318", "#c8ccd0", "#2b2f36", "#5a6068", "#24452f"]   # main.gd PARK_PAINT
## Where the save lives. The headless test points this somewhere else so it never touches a real save.
static var path := "user://game_save.json"


static func fresh() -> Dictionary:
	return {
		"version": VERSION,
		"saved_at": "",
		"place": {"x": 0.0, "y": 0.0, "z": 0.0, "yaw": 0.0, "name": "Medway"},
		"on_foot": false,
		# paint [] = the style's own colour, else [r, g, b] linear; mods: vehicle_mods.gd to_dict(), {} = standard;
		# lockup_parts: those parts are the lock-up's (garage.gd); "lockup_i" (which of its cars) only when known
		"car": {"style": "civic", "paint": [], "damage": 0.0, "mods": {}, "lockup_parts": false,
			"fuel": 1.0},                # share of the tank (2.9); a save without it: full
		"fuel_can": false,              # scripts/fuel.gd: a full can in the boot
		"hour": 13.0,
		"weather": {"kind": "", "left": 0.0, "dry_left": 0.0, "turn": 0.0, "rain": 0.0, "wet": 0.0, "pools": 0.0, "cloud": 0.0},   # scripts/rain.gd; kind "" = none kept
		"money": 0,
		"story": {"slot": 0, "mission": 0, "checkpoint": 0, "done": []},   # the slot in use, in free roam too
		"free_roam": false,               # saved in free roam (is_story())
		"weapons": {"current": "", "inv": {}},
		"inventory": {},                  # scripts/inventory.gd to_save(): free-roam kit and a copy of the story kit
		"trials": {},                     # scripts/time_trials.gd to_save(): best time per trial and per car
		"job": {},                        # a free-roam job at its last checkpoint (the story's is in the story slot)
		"radio": "",                      # scripts/audio/radio.gd station_id(), "off"; "" in a save from before 2.9: as it is
		"karts": {},                      # scripts/karts/kart_times.gd to_save(): best kart times per circuit
		"aircraft": {},                   # scripts/air.gd to_save(): aircraft that are not on their stands, and the one he is in
		"play_seconds": 0,
	}


static func has_save() -> bool:
	return FileAccess.file_exists(path)


## Was this save made in the story? (missions.gd always has a slot in use, so the slot alone cannot tell.)
static func is_story(d: Dictionary) -> bool:
	return int(d.story.slot) > 0 and not bool(d.get("free_roam", false))


## The game can be saved now (not wanted, a car exists, not between checkpoints of a running mission).
static func can_save(game: Node) -> bool:
	if game == null or game.get("car") == null:
		return false
	var air = game.get("air")
	if air != null and not air.can_save():      # not in mid-air
		return false
	var w = game.get("wanted")
	if w != null and int(w.level) > 0:
		return false
	var m = game.get("missions")
	if m != null and m.get("active") != null and not (m.active is Dictionary and (m.active as Dictionary).is_empty()):
		var sv = m.get("save")
		if m.has_method("resume_point"):
			sv = {"resume": m.resume_point()}
		if not (sv is Dictionary and not (sv.get("resume", {}) as Dictionary).is_empty()):
			return false
	return true


## Everything worth keeping, read from the running game.
static func capture(game: Node) -> Dictionary:
	var d := fresh()
	d.saved_at = Time.get_datetime_string_from_system()
	var focus: Node3D = game.get("car")
	var on_foot := false
	var ce = game.get("car_entry")
	if ce != null and ce.has_method("driving") and not ce.driving() and game.get("player") != null:
		focus = game.player
		on_foot = true
	d.on_foot = on_foot
	var iv = game.get("inventory")
	d.free_roam = iv != null and iv.get("story_mode") == false      # main.gd sets it at every start
	if focus != null:
		var p := focus.global_position
		var f: Vector3 = focus.call("fwd") if focus.has_method("fwd") else focus.global_transform.basis.z
		var yaw := atan2(f.x, f.z)
		if on_foot and game.player.get("face_yaw") != null:
			yaw = float(game.player.face_yaw)
		d.place = {"x": p.x, "y": p.y, "z": p.z, "yaw": yaw, "name": "Medway"}
	var lbl = game.get("place_lbl")
	if lbl is Label:
		d.place.name = (lbl as Label).text
	var car = game.get("car")
	if car != null:
		if car.get("style") != null:
			d.car.style = String(car.style)
		var pc = car.get("paint")
		if pc is Color and (pc as Color).r >= 0.0:
			d.car.paint = [pc.r, pc.g, pc.b]
		if car.get("damage") != null:
			d.car["damage"] = float(car.damage)
		if car.get("fuel") != null:
			d.car["fuel"] = float(car.fuel)
		d.car["mods"] = car.mods.to_dict() if car.get("mods") != null else {}
		d.car["lockup_parts"] = bool(car.get_meta("lockup_parts", false))
		if car.has_meta("lockup_i"):
			d.car["lockup_i"] = int(car.get_meta("lockup_i"))
		# the rounds and the gas left go to the lock-up's list too; free roam's own car is not the lock-up's business
		var gar = game.get("garage")
		if gar != null and gar.has_method("sync_current") and (not d.free_roam or d.car.lockup_parts):
			gar.sync_current()
	if game.get("fuel") != null:
		d.fuel_can = bool(game.fuel.has_can)
	if game.get("audio") != null:
		d.radio = game.audio.radio.station_id()
	var dn = game.get("daynight")
	if dn != null and dn.get("hour") != null:
		d.hour = float(dn.hour)
	var rn = game.get("rain")
	if rn != null and rn.has_method("to_save"):
		(d.weather as Dictionary).merge(rn.to_save(), true)
	var m = game.get("missions")
	if m != null:
		if m.has_method("money"):
			d.money = int(m.money())
		if m.has_method("note_save"):
			m.note_save()
			if m.roaming:
				d.job = m.roam_point.duplicate(true)
		var sv = m.get("save")
		if m.get("slot") != null and sv is Dictionary and not (sv as Dictionary).is_empty():
			d.story = {"slot": int(m.slot), "mission": int(sv.get("mission", 0)), "checkpoint": int(sv.get("checkpoint", 0)),
				"done": (sv.get("done", []) as Array).duplicate()}
	var w = game.get("weapons")
	if w != null and w.get("player_inv") != null:
		d.weapons = {"current": String(w.player_weapon), "inv": (w.player_inv as Dictionary).duplicate()}
	if iv != null and iv.has_method("to_save"):
		d.inventory = iv.to_save()
	var tt = game.get("time_trials")
	if tt != null and tt.has_method("to_save"):
		d.trials = tt.to_save()
	d.karts = KartTimes.to_save()
	var air = game.get("air")
	if air != null:
		d.aircraft = air.to_save()
		if air.flying():                 # the place is the aircraft's, not that of the car he left
			var ap: Vector3 = air.me.global_position
			var af: Vector3 = air.me.fwd()
			d.place = {"x": ap.x, "y": ap.y, "z": ap.z, "yaw": atan2(af.x, af.z), "name": d.place.name}
	d.play_seconds = int(Time.get_ticks_msec() / 1000)
	return d


static func save(game: Node) -> bool:
	return save_data(capture(game))


## Write d to the save file (tmp file, then swap; the old save becomes .bak).
static func save_data(d: Dictionary) -> bool:
	d["version"] = VERSION
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("game save: cannot write %s (%d)" % [tmp, FileAccess.get_open_error()])
		return false
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		return false
	var name := path.get_file()
	if dir.file_exists(name):
		if dir.file_exists(name + ".bak"):
			dir.remove(name + ".bak")
		dir.rename(name, name + ".bak")
	return dir.rename(tmp.get_file(), name) == OK


## The save, upgraded to VERSION, or {} if there is none (or it is unreadable and so is the .bak).
static func load_data() -> Dictionary:
	for p in [path, path + ".bak"]:
		if not FileAccess.file_exists(p):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(p))
		if typeof(d) == TYPE_DICTIONARY:
			return upgrade(d)
	return {}


static func delete_save() -> void:
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		return
	for n in [path.get_file(), path.get_file() + ".bak", path.get_file() + ".tmp"]:
		if dir.file_exists(n):
			dir.remove(n)


## Bring a save from any earlier release up to VERSION; anything missing gets the fresh value, wrong types are
## replaced. Add a step here for every VERSION raise (see settings.gd for the same rule).
static func upgrade(d: Dictionary) -> Dictionary:
	var fresh_d := fresh()
	if not d.has("job"):
		d["job"] = {"id": ""}             # up to 2.7.1 a free-roam job's checkpoint was in the story slot: job_of() looks there
	var v := int(d.get("version", 0)) if _is_num(d.get("version", 0)) else 0
	if v > VERSION:
		push_warning("game save is from a newer release (%d); keeping what this release understands" % v)
	# 0 -> 1: saves written before the version key existed (none were released; kept as the pattern)
	if v < 1:
		if d.has("x") and d.has("z") and not d.has("place"):
			d.place = {"x": float(d.x), "y": float(d.get("y", 0.0)), "z": float(d.z), "yaw": float(d.get("yaw", 0.0)), "name": "Medway"}
		if d.has("style") and not d.has("car"):
			d.car = {"style": String(d["style"]), "paint": []}
		for k in ["x", "y", "z", "yaw", "style"]:
			d.erase(k)
	# 2.0 saves do not say "free_roam", but they keep a copy of the story kit only when saved in the story
	if not d.has("free_roam") and d.get("inventory") is Dictionary:
		var kit = d.inventory.get("story")
		d["free_roam"] = kit is Dictionary and (kit as Dictionary).is_empty()
	# 2.0 saves (no "mods") hold a kerb car's paint as plain sRGB, every other paint as linear: make it linear
	if d.get("car") is Dictionary and not d.car.has("mods") and d.car.get("paint") is Array and d.car.paint.size() == 3 and d.car.paint.all(_is_num):
		for h in KERB_PAINT_2_0:
			var kc := Color(h)
			if absf(kc.r - float(d.car.paint[0])) < 0.002 and absf(kc.g - float(d.car.paint[1])) < 0.002 and absf(kc.b - float(d.car.paint[2])) < 0.002:
				kc = kc.srgb_to_linear()
				d.car.paint = [kc.r, kc.g, kc.b]
				break
	for k in fresh_d:
		if not d.has(k) or typeof(d[k]) != typeof(fresh_d[k]) and not (_is_num(d[k]) and _is_num(fresh_d[k])):
			d[k] = fresh_d[k]
		elif fresh_d[k] is Dictionary:
			for k2 in fresh_d[k]:
				# missing, or damaged: every value has the kind it has in a new save
				if not (d[k] as Dictionary).has(k2) or typeof(d[k][k2]) != typeof(fresh_d[k][k2]) and not (_is_num(d[k][k2]) and _is_num(fresh_d[k][k2])):
					d[k][k2] = fresh_d[k][k2]
	d.place.x = float(d.place.x)
	d.place.y = float(d.place.y)
	d.place.z = float(d.place.z)
	d.place.yaw = float(d.place.yaw)
	d.place.name = str(d.place.name)
	d.hour = fposmod(float(d.hour), 24.0)
	d.money = int(d.money)
	d.on_foot = bool(d.on_foot)
	d.story.slot = int(d.story.slot)
	d.story.mission = int(d.story.mission)
	d.story.checkpoint = int(d.story.checkpoint)
	if typeof(d.story.done) != TYPE_ARRAY:
		d.story.done = []
	if typeof(d.car.paint) != TYPE_ARRAY or not ((d.car.paint as Array).is_empty() or (d.car.paint as Array).size() == 3 and (d.car.paint as Array).all(_is_num)):
		d.car.paint = []
	d.car.style = String(d.car.style)
	d.car.fuel = clampf(float(d.car.fuel), 0.0, 1.0)
	if typeof(d.car.get("mods")) != TYPE_DICTIONARY:
		d.car["mods"] = {}
	d.car["lockup_parts"] = d.car.get("lockup_parts") is bool and d.car.lockup_parts
	if d.car.has("lockup_i"):
		if _is_num(d.car.lockup_i):
			d.car["lockup_i"] = int(d.car.lockup_i)
		else:
			d.car.erase("lockup_i")
	if typeof(d.weapons.inv) != TYPE_DICTIONARY:
		d.weapons.inv = {}
	var inv := {}
	for id in d.weapons.inv:
		if _is_num(d.weapons.inv[id]): inv[String(id)] = int(d.weapons.inv[id])     # JSON gives floats back
	d.weapons.inv = inv
	d.weapons.current = String(d.weapons.current)
	d.play_seconds = int(d.play_seconds)
	d["version"] = VERSION
	return d


static func _is_num(x: Variant) -> bool:
	return typeof(x) == TYPE_INT or typeof(x) == TYPE_FLOAT


## Where to put the player back: {"pos": Vector3, "yaw": float, "name": String, "on_foot": bool}.
static func spawn_of(d: Dictionary) -> Dictionary:
	return {"pos": Vector3(d.place.x, d.place.y, d.place.z), "yaw": float(d.place.yaw), "name": String(d.place.name),
		"on_foot": bool(d.on_foot)}


## The job this save goes on with, at its last checkpoint (missions.gd go_on()), or {}. The story slot knows the story's:
## it is written at every checkpoint, and emptied when the job is given up or done.
static func job_of(d: Dictionary) -> Dictionary:
	var own: Dictionary = d.get("job", {})
	if not is_story(d) and (own.is_empty() or str(own.get("id", "")) != ""):
		return own
	var r = Settings.load_slot(int(d.story.slot)).get("resume", {}) if int(d.story.slot) > 0 else {}
	if not (r is Dictionary):
		return {}
	if not is_story(d) and (r.has("at") or str(r.get("id", "")).begins_with("story_")):
		return {}
	return r


## Put a loaded save into the running game. With teleport, game._spawn_at() is called for the place too
## (it streams the tiles in and snaps the car to the road); otherwise main.gd places the player (step 3 above).
static func apply(game: Node, d: Dictionary, teleport := true) -> bool:
	if game == null or d.is_empty():
		return false
	d = upgrade(d)
	var car = game.get("car")
	if car != null and car.has_method("set_style"):
		var pa: Array = d.car.paint
		var col := Color(-1, 0, 0) if pa.size() != 3 else Color(float(pa[0]), float(pa[1]), float(pa[2]))
		if car.get("style") != d.car.style or car.get("paint") != col:
			car.set_style(d.car.style, col)
		if car.has_method("set_mods"):
			var md: Dictionary = d.car.get("mods", {})
			car.set_mods(null if md.is_empty() else Mods.from_dict(md))
		car.set_meta("lockup_parts", bool(d.car.lockup_parts))
		if d.car.has("lockup_i"):
			car.set_meta("lockup_i", int(d.car.lockup_i))
		elif car.has_meta("lockup_i"):
			car.remove_meta("lockup_i")
		if car.get("damage") != null:
			car.damage = float(d.car.get("damage", 0.0))   # scripts/damage_fx.gd shows it at its next check
		if car.get("fuel") != null:
			car.fuel = float(d.car.fuel)
	if game.get("fuel") != null:
		game.fuel.has_can = d.fuel_can
	if game.get("audio") != null:
		game.audio.radio.restore(d.radio)
	var dn = game.get("daynight")
	if dn != null:
		if dn.has_method("set_hour"):
			dn.set_hour(float(d.hour))
		else:
			dn.set("hour", float(d.hour))
	var rn = game.get("rain")
	if rn != null and rn.has_method("from_save"):
		rn.from_save(d.weather)
	var m = game.get("missions")
	if m != null:
		var unwritten := false      # no file of that slot yet: missions.gd makes an empty one with the time of now, which says nothing
		if int(d.story.slot) > 0 and m.has_method("use_slot"):
			unwritten = Settings.load_slot(int(d.story.slot)).is_empty()
			m.use_slot(int(d.story.slot))       # story progress comes from the slot itself
			var ce = game.get("car_entry")
			if ce != null and ce.has_method("disown_shells"):
				ce.disown_shells()              # cars left in the street were another slot's, or an earlier game's
		# money lives in the story slot too; this file's figure wins unless the slot was written later
		var sv = m.get("save")
		var slot_time := ""
		if sv is Dictionary:
			slot_time = str(sv.get("time", ""))
		if int(d.story.slot) <= 0 or unwritten or slot_time == "" or String(d.saved_at) >= slot_time:
			if m.has_method("_set_money"):
				m._set_money(int(d.money))
			elif sv is Dictionary:
				sv["money"] = int(d.money)
	var iv = game.get("inventory")
	if iv != null and iv.has_method("from_save"):
		iv.from_save(d.get("inventory", {}))
	var air = game.get("air")
	if air != null:
		air.from_save(d.get("aircraft", {}) if d.get("aircraft") is Dictionary else {})
	var tt = game.get("time_trials")
	if tt != null and tt.has_method("from_save"):
		tt.from_save(d.get("trials", {}))
	KartTimes.from_save(d.get("karts", {}))
	var w = game.get("weapons")
	if w != null and w.get("player_inv") != null:
		w.player_inv = (d.weapons.inv as Dictionary).duplicate()
		var cur := String(d.weapons.current)
		w.player_weapon = cur if (cur == "" or w.player_inv.has(cur)) else ""
	var wa = game.get("wanted")
	if wa != null and wa.has_method("clear"):
		wa.clear()
	if teleport and game.has_method("_spawn_at"):
		var lbl = game.get("place_lbl")
		if lbl is Label:
			(lbl as Label).text = String(d.place.name)
		game.call("_spawn_at", Vector2(float(d.place.x), float(d.place.z)))
	return true


## One line for the menu: "Continue: <place>, 14:05, £120 (saved 2026-12-20 18:02)".
static func summary() -> String:
	var d := load_data()
	if d.is_empty():
		return "No saved game"
	var h := float(d.hour)
	return "Continue: %s, %02d:%02d, £%d (saved %s)" % [d.place.name, int(h), int(fmod(h, 1.0) * 60.0), int(d.money),
		str(d.saved_at).replace("T", " ").left(16)]
