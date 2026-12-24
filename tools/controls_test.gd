extends SceneTree
## Headless check of the rebinding table (scripts/controls.gd):
##  1. every action Controls.setup() makes has the row's keys, mouse buttons, pad buttons and axis;
##  2. the modules that also add actions (player.gd, melee.gd, weapons.gd, missions.gd, phone.gd, director.gd,
##     interact.gd, inventory.gd, main.gd save_game) use the same defaults as the table;
##  3. no two actions that can be live at once (Controls.clash) share a key, mouse button, pad button or axis;
##  4. a rebind (including one that takes a key from another action) is saved and comes back after a reload,
##     and reset_defaults() brings back every column, mouse buttons included.
## The player's settings file is copied first and put back at the end.
## godot --headless --path . --script res://tools/controls_test.gd

const Settings = preload("res://scripts/settings.gd")
const Controls = preload("res://scripts/controls.gd")
const Player = preload("res://scripts/player.gd")
const Melee = preload("res://scripts/melee.gd")
const Weapons = preload("res://scripts/weapons.gd")
const Missions = preload("res://scripts/missions.gd")
const Phone = preload("res://scripts/phone.gd")
const Director = preload("res://scripts/director.gd")
const Inventory = preload("res://scripts/inventory.gd")

var fails := 0
var passes := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		passes += 1
	else:
		fails += 1
		print("FAIL ", what)


func _live(action: String) -> Dictionary:
	var d := {"keys": [], "mouse": [], "pad": [], "axis": []}
	if not InputMap.has_action(action):
		return d
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			d.keys.append(int((ev as InputEventKey).physical_keycode))
		elif ev is InputEventMouseButton:
			d.mouse.append(int((ev as InputEventMouseButton).button_index))
		elif ev is InputEventJoypadButton:
			d.pad.append(int((ev as InputEventJoypadButton).button_index))
		elif ev is InputEventJoypadMotion:
			d.axis.append("%d%s" % [(ev as InputEventJoypadMotion).axis, "+" if (ev as InputEventJoypadMotion).axis_value > 0.0 else "-"])
	for k in d:
		d[k].sort()
	return d


func _want(keys: Array, mouse: Array, pad: Array, axis: Array) -> Dictionary:
	var d := {"keys": keys.duplicate(), "mouse": mouse.duplicate(), "pad": pad.duplicate(), "axis": []}
	if not axis.is_empty():
		d.axis.append("%d%s" % [int(axis[0]), "+" if float(axis[1]) > 0.0 else "-"])
	for k in d:
		d[k].sort()
	return d


func _row_want(r: Array) -> Dictionary:
	return _want(r[2], r[3], r[4], r[5])


## Erase the actions, let the module add them its own way, compare with the table, then put Controls' back.
func _module_check(names: Array, adder: Callable, who: String) -> void:
	for n in names:
		if InputMap.has_action(n):
			InputMap.erase_action(n)
	adder.call()
	for n in names:
		var r := Controls.row(n)
		_check(not r.is_empty(), "%s action %s is in Controls.ACTIONS" % [who, n])
		if not r.is_empty():
			_check(_live(n) == _row_want(r), "%s %s defaults %s match Controls %s" % [who, n, _live(n), _row_want(r)])
	Controls.setup()


func _init() -> void:
	var path := ProjectSettings.globalize_path(Settings.PATH)
	var had := FileAccess.file_exists(Settings.PATH)
	var backup := FileAccess.get_file_as_bytes(Settings.PATH) if had else PackedByteArray()
	print("controls_test: settings file %s (backed up: %s)" % [path, had])

	# 1. table -> input map, from defaults
	Settings._cfg = null
	Controls.reset_defaults()
	var names := {}
	for r in Controls.ACTIONS:
		_check(r.size() == 7, "%s row has 7 columns" % r[0])
		_check(not names.has(r[0]), "%s listed once" % r[0])
		names[r[0]] = true
		_check(Controls.CONTEXTS.has(r[6]), "%s context %s known" % [r[0], r[6]])
		_check(_live(r[0]) == _row_want(r), "%s live %s == row %s" % [r[0], _live(r[0]), _row_want(r)])
	print("PASS table: %d actions made with every column" % Controls.ACTIONS.size() if fails == 0 else "FAIL table")

	# 2. module defaults match the table
	var f0 := fails
	for a in Player.ACTIONS:
		var r := Controls.row(a[0])
		_check(not r.is_empty(), "player %s in Controls.ACTIONS" % a[0])
		if not r.is_empty():
			_check(_want(a[2], [], a[3], a[4]) == _row_want(r), "player %s matches" % a[0])
	for a in Melee.ACTIONS:
		var r := Controls.row(a[0])
		_check(not r.is_empty(), "melee %s in Controls.ACTIONS" % a[0])
		if not r.is_empty():
			_check(_want(a[2], a[3], a[4], a[5]) == _row_want(r), "melee %s matches" % a[0])
			_check(r[6] == "fists", "melee %s context fists" % a[0])
	for a in Weapons.ACTIONS:
		var r := Controls.row(a[0])
		_check(not r.is_empty(), "weapons %s in Controls.ACTIONS" % a[0])
		if not r.is_empty():
			_check(_want(a[2], a[3], a[4], a[5]) == _row_want(r), "weapons %s matches" % a[0])
	_check(Controls.row("weapon_next")[2] == [KEY_TAB], "weapon_next defaults to Tab (main.gd's Q->Tab move is a no-op)")
	_module_check(["mission_start", "mission_abandon", "phone"], func() -> void: Missions._add_actions(), "missions")
	_module_check(["phone"], func() -> void: Phone.add_input(), "phone")
	_module_check([Director.SKIP_ACTION], func() -> void: Director.add_input(), "director")
	_module_check(Player.ACTIONS.map(func(a): return a[0]), func() -> void: Player.ensure_actions(), "player")
	_module_check(Melee.ACTIONS.map(func(a): return a[0]), func() -> void: Melee.ensure_actions(), "melee")
	_module_check(Weapons.ACTIONS.map(func(a): return a[0]), func() -> void: Weapons.ensure_actions(), "weapons")
	# inventory.gd ensure_actions() (keys only) must agree with the table's key column
	for a in Inventory.ACTIONS:
		var r := Controls.row(a[0])
		_check(not r.is_empty(), "inventory %s in Controls.ACTIONS" % a[0])
		if not r.is_empty():
			_check(r[2] == [a[1]], "inventory %s default key %s matches Controls %s" % [a[0], OS.get_keycode_string(a[1]), r[2]])
	for a in Inventory.ACTIONS:
		InputMap.erase_action(a[0])
	Inventory.ensure_actions()
	for a in Inventory.ACTIONS:
		_check(_live(a[0]).keys == Controls.row(a[0])[2], "inventory.gd ensure_actions %s key matches" % a[0])
	Controls.setup()
	# the pad works the menus: A presses, B goes back (once, however often setup() runs)
	for mb in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		_check((_live(mb[0]).pad as Array).count(int(mb[1])) == 1, "pad button on %s: %s" % [mb[0], _live(mb[0]).pad])
	# the sound module reads "horn" and "radio" only from the table (no module of its own adds them)
	_check(_live("horn").keys == [KEY_H] and _live("radio").keys == [KEY_N], "horn = H, radio = N")
	_check(_live("interact") == _want([KEY_E], [], [JOY_BUTTON_X], []), "interact.gd defaults (E, pad X)")
	_check(_live("save_game") == _want([KEY_F5], [], [], []), "main.gd save_game default (F5)")
	print("PASS modules: every module's defaults match the table" if fails == f0 else "FAIL modules")

	# 3. no shared input between actions that can be live together
	f0 = fails
	var pairs := 0
	var acts: Array = Controls.ACTIONS.map(func(a): return a[0])
	for i in acts.size():
		for j in range(i + 1, acts.size()):
			if not Controls.clash(acts[i], acts[j]):
				continue
			pairs += 1
			var a := _live(acts[i])
			var b := _live(acts[j])
			for col in ["keys", "mouse", "pad", "axis"]:
				for v in a[col]:
					_check(not (v in b[col]), "%s and %s (contexts %s / %s) share %s %s" % [acts[i], acts[j],
						Controls.row(acts[i])[6], Controls.row(acts[j])[6], col,
						OS.get_keycode_string(v) if col == "keys" else str(v)])
	_check(not Controls.clash("enter_car", "interact"), "enter_car / interact share E on purpose")
	_check(not Controls.clash("punch", "fire"), "punch / fire never live together")
	_check(Controls.clash("grab", "mission_abandon") and Controls.clash("shove", "mission_start"), "fists clash with play-wide actions")
	print("PASS clashes: %d live-together pairs, no shared key, mouse button, pad button or axis" % pairs if fails == f0 else "FAIL clashes")

	# 4. rebind, save, reload
	f0 = fails
	Controls.rebind("grab", KEY_V)            # takes V from shove (both fists)
	Controls.rebind("accelerate", KEY_Q)      # Q stays on block (driving and fists are never live together)
	Controls.rebind("steer_left", KEY_RIGHT)  # takes Right from steer_right, which keeps D
	Controls.rebind("punch", KEY_K)           # a key for a mouse-only action; the mouse button stays
	Settings._cfg = null                      # forget everything in memory: read the file again
	for r in Controls.ACTIONS:
		InputMap.erase_action(r[0])
	Controls.setup()
	_check(_live("grab").keys == [KEY_V], "grab = V after reload")
	_check(_live("shove").keys == [], "shove lost V and stays keyless after reload")
	_check(_live("accelerate").keys == [KEY_Q], "accelerate = Q after reload")
	_check(_live("block").keys == [KEY_Q], "block keeps Q")
	_check(_live("steer_left").keys == [KEY_RIGHT], "steer_left = Right after reload")
	_check(_live("steer_right").keys == [KEY_D], "steer_right keeps D only after reload")
	_check(_live("punch").keys == [KEY_K] and _live("punch").mouse == [MOUSE_BUTTON_LEFT], "punch = K + left mouse after reload")
	_check(_live("grab").pad == [JOY_BUTTON_BACK], "grab keeps its pad button")
	_check(Controls.key_name("grab") == "V" and Controls.key_name("fire") == "Left mouse", "key_name: V, Left mouse")
	Controls.reset_defaults()
	Settings._cfg = null
	Controls.setup()
	for r in Controls.ACTIONS:
		_check(_live(r[0]) == _row_want(r), "%s back to defaults after reset_defaults" % r[0])
	print("PASS round trip: rebinds saved, reloaded, reset (mouse column kept)" if fails == f0 else "FAIL round trip")

	# put the player's file back
	Settings._cfg = null
	if had:
		var fw := FileAccess.open(Settings.PATH, FileAccess.WRITE)
		fw.store_buffer(backup)
		fw.close()
	elif FileAccess.file_exists(Settings.PATH):
		DirAccess.remove_absolute(path)
	print("CONTROLS_TEST %s (%d checks, %d failed)" % ["PASS" if fails == 0 else "FAIL", passes + fails, fails])
	quit(1 if fails > 0 else 0)
