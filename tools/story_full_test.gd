extends SceneTree
## Whole-story play-through (2.0.0 exit test, headless): "New story" in a fresh slot, then missions 1 to 15 and the
## epilogue in order, played by an auto-player that teleports from goal to goal (as tools/mission_playtest.gd).
## Between missions the engine is thrown away and the next one is reached the way the menu does it
## (continue_story on a fresh engine reading the save), so chaining runs through the save file every time.
## Odd chapters are also quit at their first checkpoint and resumed in a fresh engine ("Continue" mid-mission).
## Checked after every mission: passed, the save on disk (chapter, done list, money, empty resume entry), money
## equals what the mission's payouts and challenge bonuses add up to, the next chapter is offered at its start
## circle, and every text scheduled after it reaches the phone. After chapter 5 a car is bought at the lock-up
## (scripts/garage.gd) and must stay owned, and paid for, to the end. After the epilogue nothing is left to play.
## Never touches real saves (user://storyfull_story_*.json, deleted at the end).
##
##   godot --headless --path . --script res://tools/story_full_test.gd [-- --verbose]
## Prints "TEST story_full PASS|FAIL (n failed)".

const Missions = preload("res://scripts/missions.gd")
const Settings = preload("res://scripts/settings.gd")
const Garage = preload("res://scripts/garage.gd")

const LAST_CHAPTER := 16          # 1 to 15 and the epilogue
const BUY_AFTER := 5              # chapter after which the lock-up sells Sam a car
const BUY_STYLE := "fiesta"

var fails := 0
var checks := 0
var verbose := false
var texts_seen: Array = []        # [from, text] received by any engine in the run


func _init() -> void:
	verbose = "--verbose" in OS.get_cmdline_user_args()
	Settings.slot_prefix = "user://storyfull_story_"
	_clean()
	_run()
	_clean()
	print("TEST story_full %s (%d failed of %d checks)" % ["PASS" if fails == 0 else "FAIL", fails, checks])
	quit(0 if fails == 0 else 1)


func check(name: String, ok: bool, detail := "") -> bool:
	checks += 1
	if not ok:
		fails += 1
	if not ok or verbose:
		print("  %s %s %s" % ["ok  " if ok else "FAIL", name, detail])
	return ok


func _clean() -> void:
	for s in range(1, Settings.SLOTS + 1):
		var p := Settings.slot_path(s)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _engine() -> Node:
	var e: Node = Missions.new()
	e.setup(null)
	e.phone_text.connect(func(f: String, t: String) -> void: texts_seen.append([f, t]))
	return e


## Expected money from one pass: payout steps (challenge bonuses are added from the result).
func _payouts(m: Dictionary) -> int:
	var t := 0
	for s in m.steps:
		if s.type == "payout":
			t += int(s.amount)
	return t


## The auto-player: stand on every goal (in the right vehicle, inside the right interior, as the right character).
func _drive(eng: Node, stop_at := Callable(), limit := 8000) -> void:
	for k in limit:
		if eng.state != "running":
			return
		if stop_at.is_valid() and stop_at.call(eng):
			return
		var g: Vector2 = eng.goal_pos()
		if g != Vector2.INF:
			eng.sim_pos = Vector3(g.x, 0.0, g.y)
			eng.sim_speed = 0.0
			var v := str(eng.goal.get("vehicle", "any"))
			eng.sim_in_vehicle = v != "foot"
			eng.sim_in_boat = v == "boat"
			eng.sim_inside = str(eng.goal.get("inside", ""))
			if eng.goal.has("as"):
				eng.sim_as = str(eng.goal.as)
		eng.tick(0.25)


## A stub `game` for the lock-up: it only needs `missions` (money and the story save).
func _garage_for(eng: Node) -> Node:
	var gs := GDScript.new()
	gs.source_code = "extends Node\nvar missions: Node = null\n"
	gs.reload()
	var stub: Node = gs.new()
	stub.set("missions", eng)
	var gar: Node = Garage.new()
	gar.setup(stub)
	return gar


func _run() -> void:
	var cat_eng := _engine()
	check("catalog_loads", cat_eng.load_errors.is_empty(), "; ".join(cat_eng.load_errors))
	# the story chapters, in order
	var chapter_ids := {}
	for id in cat_eng.order:
		var m: Dictionary = cat_eng.catalog[id]
		if m.kind == "story":
			chapter_ids[int(m.get("chapter", 0))] = id
	var missing: Array = []
	for c in range(1, LAST_CHAPTER + 1):
		if not chapter_ids.has(c):
			missing.append(c)
	check("chapters_1_to_16", missing.is_empty(), "missing chapters %s" % [missing])
	if not missing.is_empty():
		cat_eng.free()
		return
	check("epilogue_is_last", str(cat_eng.catalog[chapter_ids[LAST_CHAPTER]].title).begins_with("Epilogue"),
		"chapter 16 is '%s'" % cat_eng.catalog[chapter_ids[LAST_CHAPTER]].title)
	var schedule: Array = cat_eng.text_schedule.duplicate(true)
	var texts: Dictionary = cat_eng.texts.duplicate(true)
	cat_eng.free()

	# ---- New story ----
	var eng := _engine()
	var ok_new: bool = eng.new_story(1)
	check("new_story_starts_mission_1", ok_new and eng.state == "running" and str(eng.active.id) == chapter_ids[1],
		"running %s" % eng.active.get("id", "-"))
	var money_want := 0
	var bought := false
	var total_earned := 0
	for c in range(1, LAST_CHAPTER + 1):
		var id: String = chapter_ids[c]
		var m: Dictionary = eng.catalog[id]
		if c > 1:
			# a new session: the menu's Continue reads the save and starts the next chapter
			eng.free()
			eng = _engine()
			var before := Settings.load_slot(1)
			check("ch%02d_save_points_here" % c, int(before.get("mission", -1)) == c - 1 and (before.get("resume", {}) as Dictionary).is_empty(),
				"save mission %s, resume %s" % [before.get("mission"), before.get("resume")])
			eng.use_slot(1)
			check("ch%02d_next_story_id" % c, eng.next_story_id() == id, "next '%s', want %s" % [eng.next_story_id(), id])
			# offered on the map at its start circle (in its time window, in a car)
			eng.sim_pos = Vector3(float(m.start.x), 0.0, float(m.start.z))
			eng.sim_in_vehicle = true
			eng.sim_speed = 0.0
			eng.sim_hour = fposmod(float(m.time_window.from) + 0.5, 24.0) if m.has("time_window") else 12.0
			eng.tick(1.1)
			check("ch%02d_offered_at_start" % c, str(eng.offer_here.get("id", "")) == id and eng.blocked_reason(m) == "",
				"offer_here %s, blocked '%s'" % [eng.offer_here.get("id", "-"), eng.blocked_reason(m)])
			var ok_cont: bool = eng.continue_story(1)
			check("ch%02d_continue_starts_it" % c, ok_cont and eng.state == "running" and str(eng.active.id) == id,
				"running %s" % eng.active.get("id", "-"))
		var m0: int = eng.money()
		check("ch%02d_money_carried" % c, m0 == money_want, "money £%d, want £%d" % [m0, money_want])
		# odd chapters: quit at the first checkpoint and Continue in a fresh engine
		if c % 2 == 1:
			_drive(eng, func(e: Node) -> bool: return int(e.cp.step) >= 0)
			if eng.state == "running":
				var cp_step: int = eng.cp.step
				eng.free()
				eng = _engine()
				var mid := Settings.load_slot(1)
				check("ch%02d_checkpoint_saved" % c, str((mid.get("resume", {}) as Dictionary).get("id", "")) == id,
					"resume entry %s" % mid.get("resume"))
				var ok_res: bool = eng.continue_story(1)
				check("ch%02d_resumed" % c, ok_res and eng.state == "running" and str(eng.active.id) == id and eng.step_i > cp_step,
					"running %s at step %d (checkpoint %d)" % [eng.active.get("id", "-"), eng.step_i, cp_step])
		_drive(eng)
		var res: Dictionary = eng.last_result
		var passed: bool = res.get("passed", false) and str(res.get("id", "")) == id and eng.state == "idle"
		check("ch%02d_%s_passed" % [c, id], passed, "state %s, fail '%s', step %d" % [eng.state, eng.fail_reason, eng.step_i])
		if not passed:
			eng.free()
			return
		var bonus := int(res.get("bonus", 0))
		money_want = m0 + _payouts(m) + bonus
		total_earned += _payouts(m) + bonus
		check("ch%02d_money" % c, eng.money() == money_want, "money £%d, want £%d (payouts £%d, bonus £%d)" % [eng.money(), money_want, _payouts(m), bonus])
		var sv := Settings.load_slot(1)
		check("ch%02d_saved" % c, int(sv.get("mission", -1)) == c and id in sv.get("done", []) and int(sv.get("money", -1)) == money_want
			and (sv.get("resume", {}) as Dictionary).is_empty() and int(sv.get("version", 0)) == Settings.SAVE_VERSION,
			"mission %s, done %d, money %s, resume %s" % [sv.get("mission"), (sv.get("done", []) as Array).size(), sv.get("money"), sv.get("resume")])
		# the texts scheduled after this mission arrive (tick the idle clock past the longest delay)
		var want_texts: Array = []
		var longest := 0.0
		for e in schedule:
			if str(e.get("after", "")) == id and texts.has(str(e.get("text", ""))):
				want_texts.append(texts[str(e.text)])
				longest = maxf(longest, float(e.get("delay", 0.0)))
		# idle near nothing (out at sea, far from every start circle) so no job is offered meanwhile
		eng.sim_pos = Vector3(0.0, 0.0, -30000.0)
		var waited := 0.0
		while waited < longest + 2.0:
			eng.tick(1.0)
			waited += 1.0
		var got_all := true
		for tx in want_texts:
			if not texts_seen.has([str(tx.get("from", "")), str(tx.get("text", ""))]):
				got_all = false
		check("ch%02d_texts_after" % c, got_all, "%d scheduled after %s" % [want_texts.size(), id])
		if c < LAST_CHAPTER:
			check("ch%02d_chains" % c, eng.next_story_id() == chapter_ids[c + 1], "next '%s'" % eng.next_story_id())
		# the lock-up: buy a car with the story money, once
		if c == BUY_AFTER:
			var gar := _garage_for(eng)
			var price: int = Garage.price(BUY_STYLE)
			var err: String = gar.buy(BUY_STYLE) if eng.money() >= price else "not enough money (£%d)" % eng.money()
			bought = err == ""
			if bought:
				money_want -= price
			var sg := Settings.load_slot(1)
			var owned_saved := false
			for o in (sg.get("garage", {}) as Dictionary).get("owned", []):
				if str(o.get("style", "")) == BUY_STYLE:
					owned_saved = true
			check("garage_buy_after_ch%02d" % c, bought and eng.money() == money_want and int(sg.money) == money_want and owned_saved,
				"'%s', money £%d (want £%d), saved owned %s" % [err, eng.money(), money_want, owned_saved])
			gar.get("game").free()
			gar.free()

	# ---- after the epilogue ----
	check("epilogue_done", eng.next_story_id() == "", "next '%s'" % eng.next_story_id())
	eng.free()
	eng = _engine()
	var end_ok: bool = eng.continue_story(1)
	var fin := Settings.load_slot(1)
	check("story_finished_continue_false", not end_ok and eng.state == "idle", "continue_story returned %s" % end_ok)
	check("final_save", int(fin.mission) == LAST_CHAPTER and (fin.done as Array).size() >= LAST_CHAPTER and int(fin.money) == money_want,
		"mission %s, %d done, money £%s (want £%d, earned £%d)" % [fin.mission, (fin.done as Array).size(), fin.money, money_want, total_earned])
	var still_owned := false
	for o in (fin.get("garage", {}) as Dictionary).get("owned", []):
		if str(o.get("style", "")) == BUY_STYLE:
			still_owned = true
	check("garage_car_kept_to_the_end", still_owned)
	print("  story: %d chapters, earned £%d, bought a %s, ended with £%d" % [LAST_CHAPTER, total_earned, BUY_STYLE, int(fin.money)])
	eng.free()
