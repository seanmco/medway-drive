extends RefCounted
## Every control goes through Godot's input map (roadmap 1.4.0): actions are made here at start-up with their
## default keys, mouse buttons and gamepad inputs, and any key the player rebinds is saved in the settings file.
## Controls.setup() runs first in main._ready(), so the modules' own ensure_actions()/add_input() (player.gd,
## interact.gd, melee.gd, weapons.gd, missions.gd, phone.gd, director.gd, main._setup_story) find every action
## already made and add nothing; their defaults must match the rows here (tools/controls_test.gd checks that).

const Settings = preload("res://scripts/settings.gd")

## Where an action can fire. Two actions may share a key / button only if their context sets do not overlap.
##   drive: in a car.  fists / armed: on foot, unarmed / holding a weapon (melee.gd stops reading its input
##   while weapons.gd has a weapon out).  scene: a director cut-scene (main ignores play input then).
##   air: flying.  seat: in a car or an aircraft (the radio).
##   wheel: the radio's wheel is open (audio/radio.gd takes these before anything else sees them).
const CONTEXTS := {
	"drive": ["drive"],
	"foot": ["fists", "armed"],
	"fists": ["fists"],
	"armed": ["armed"],
	"air": ["air"],
	"seat": ["drive", "air"],
	"play": ["drive", "fists", "armed", "air"],
	"always": ["drive", "fists", "armed", "air", "scene"],
	"scene": ["scene"],
	"wheel": ["wheel"],
}
## Pairs that share a key on purpose: E is "interact" while a prompt shows, otherwise the car (player.gd 15.).
const SHARED := [["enter_car", "interact"]]

## [action, label shown in settings, default keys (physical), mouse buttons, gamepad buttons,
##  gamepad axis [axis, direction] or [], context (CONTEXTS key)]
const ACTIONS := [
	# driving
	["accelerate", "Accelerate", [KEY_W, KEY_UP], [], [], [JOY_AXIS_TRIGGER_RIGHT, 1.0], "drive"],
	["brake", "Brake / reverse", [KEY_S, KEY_DOWN], [], [], [JOY_AXIS_TRIGGER_LEFT, 1.0], "drive"],
	["steer_left", "Steer left", [KEY_A, KEY_LEFT], [], [], [JOY_AXIS_LEFT_X, -1.0], "drive"],
	["steer_right", "Steer right", [KEY_D, KEY_RIGHT], [], [], [JOY_AXIS_LEFT_X, 1.0], "drive"],
	["handbrake", "Handbrake", [KEY_SPACE], [], [JOY_BUTTON_A], [], "drive"],
	["reset_car", "Back onto the road", [KEY_R], [], [JOY_BUTTON_BACK], [], "seat"],
	# car sound (scripts/audio/vehicle_audio.gd reads "horn", scripts/audio/radio.gd reads "radio")
	["horn", "Horn", [KEY_H], [], [JOY_BUTTON_LEFT_STICK], [], "drive"],
	["radio", "Next radio station (hold: choose)", [KEY_N], [], [JOY_BUTTON_DPAD_LEFT], [], "seat"],
	["radio_next_song", "Next song", [KEY_PERIOD], [], [], [], "seat"],
	["radio_prev_song", "Song before", [KEY_COMMA], [], [], [], "seat"],
	["radio_wheel_next", "Next song, while choosing a station", [], [], [JOY_BUTTON_RIGHT_SHOULDER], [], "wheel"],
	["radio_wheel_prev", "Song before, while choosing a station", [], [], [JOY_BUTTON_LEFT_SHOULDER], [], "wheel"],
	# roof gun (2.1, scripts/car_weapon_aim.gd); the mouse or the right stick aims, through the look_* actions
	["gun_fire", "Roof gun", [], [MOUSE_BUTTON_LEFT], [JOY_BUTTON_RIGHT_SHOULDER], [], "drive"],
	# nitrous (2.1, scripts/car.gd _read_input)
	["nos", "Nitrous", [KEY_SHIFT], [], [JOY_BUTTON_X], [], "drive"],
	# tuning overlay in free roam (2.1, scripts/tuning_ui.gd _input)
	["tune", "Tuning (free roam)", [KEY_U], [], [JOY_BUTTON_RIGHT_STICK], [], "drive"],
	# settings: Gears, "I change gear" (scripts/car.gd _change_gear). Every gamepad button has a use in the car already
	["gear_up", "Gear up", [KEY_X], [], [], [], "drive"],
	["gear_down", "Gear down", [KEY_Z], [], [], [], "drive"],
	# flying (scripts/aircraft.gd _read_input; the mouse flies too)
	["air_power", "Fly: more power / helicopter up", [KEY_W], [], [], [JOY_AXIS_TRIGGER_RIGHT, 1.0], "air"],
	["air_less", "Fly: less power, brake / helicopter down", [KEY_S], [], [], [JOY_AXIS_TRIGGER_LEFT, 1.0], "air"],
	["air_left", "Fly: turn left", [KEY_A, KEY_LEFT], [], [], [JOY_AXIS_LEFT_X, -1.0], "air"],
	["air_right", "Fly: turn right", [KEY_D, KEY_RIGHT], [], [], [JOY_AXIS_LEFT_X, 1.0], "air"],
	["air_up", "Fly: nose up / helicopter back", [KEY_DOWN], [], [], [JOY_AXIS_LEFT_Y, 1.0], "air"],
	["air_down", "Fly: nose down / helicopter forward", [KEY_UP], [], [], [JOY_AXIS_LEFT_Y, -1.0], "air"],
	["air_brake", "Fly: wheel brakes", [KEY_SPACE], [], [JOY_BUTTON_A], [], "air"],
	# on foot (player.gd ACTIONS, interact.gd)
	["move_forward", "Walk forward", [KEY_W, KEY_UP], [], [], [JOY_AXIS_LEFT_Y, -1.0], "foot"],
	["move_back", "Walk back", [KEY_S, KEY_DOWN], [], [], [JOY_AXIS_LEFT_Y, 1.0], "foot"],
	["move_left", "Walk left", [KEY_A, KEY_LEFT], [], [], [JOY_AXIS_LEFT_X, -1.0], "foot"],
	["move_right", "Walk right", [KEY_D, KEY_RIGHT], [], [], [JOY_AXIS_LEFT_X, 1.0], "foot"],
	["sprint", "Sprint", [KEY_SHIFT], [], [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_STICK], [], "foot"],
	["walk", "Walk slowly", [KEY_ALT], [], [], [], "foot"],
	["jump", "Jump", [KEY_SPACE], [], [JOY_BUTTON_A], [], "foot"],
	["crouch", "Crouch", [KEY_CTRL], [], [], [], "foot"],
	["look_left", "Look left", [], [], [], [JOY_AXIS_RIGHT_X, -1.0], "foot"],
	["look_right", "Look right", [], [], [], [JOY_AXIS_RIGHT_X, 1.0], "foot"],
	["look_up", "Look up", [], [], [], [JOY_AXIS_RIGHT_Y, -1.0], "foot"],
	["look_down", "Look down", [], [], [], [JOY_AXIS_RIGHT_Y, 1.0], "foot"],
	["enter_car", "Get in / out of a car", [KEY_E], [], [JOY_BUTTON_B], [], "play"],
	["interact", "Use / pick up", [KEY_E], [], [JOY_BUTTON_X], [], "foot"],
	["torch", "Torch on / off", [KEY_L], [], [], [], "foot"],
	# fists (melee.gd ACTIONS)
	["punch", "Punch", [], [MOUSE_BUTTON_LEFT], [], [JOY_AXIS_TRIGGER_RIGHT, 1.0], "fists"],
	["block", "Block", [KEY_Q], [MOUSE_BUTTON_RIGHT], [], [JOY_AXIS_TRIGGER_LEFT, 1.0], "fists"],
	["shove", "Shove", [KEY_V], [], [JOY_BUTTON_RIGHT_STICK], [], "fists"],
	["grab", "Grab / hold", [KEY_G], [], [JOY_BUTTON_BACK], [], "fists"],
	# weapons (weapons.gd ACTIONS)
	["fire", "Fire", [], [MOUSE_BUTTON_LEFT], [], [JOY_AXIS_TRIGGER_RIGHT, 1.0], "armed"],
	["aim", "Aim", [], [MOUSE_BUTTON_RIGHT], [], [JOY_AXIS_TRIGGER_LEFT, 1.0], "armed"],
	["weapon_next", "Next weapon", [KEY_TAB], [], [JOY_BUTTON_DPAD_LEFT], [], "foot"],
	# whole game
	["camera", "Change camera", [KEY_C], [], [JOY_BUTTON_Y], [], "play"],
	["map", "Map", [KEY_M], [], [JOY_BUTTON_DPAD_UP], [], "play"],
	["aerial", "Aerial view", [KEY_B], [], [], [], "play"],
	["graphics", "Next graphics preset", [KEY_F], [], [], [], "play"],
	["phone", "Phone", [KEY_P], [], [JOY_BUTTON_DPAD_RIGHT], [], "play"],
	["inventory", "Inventory", [KEY_I], [], [], [], "play"],
	["mission_start", "Start / retry job", [KEY_J], [], [JOY_BUTTON_LEFT_SHOULDER], [], "play"],
	["mission_abandon", "Give up job", [KEY_BACKSPACE], [], [JOY_BUTTON_DPAD_DOWN], [], "play"],
	["save_game", "Save game", [KEY_F5], [], [], [], "play"],
	# story systems (ghosts.gd, crew_switch.gd)
	["photo", "Take photo", [KEY_T], [], [], [], "play"],
	["crew_switch", "Switch character", [KEY_K], [], [], [], "play"],
	["skip_scene", "Skip cut-scene", [KEY_ENTER, KEY_KP_ENTER], [], [JOY_BUTTON_B], [], "scene"],
	["pause", "Pause", [KEY_ESCAPE], [], [JOY_BUTTON_START], [], "always"],
]


static func row(action: String) -> Array:
	for a in ACTIONS:
		if a[0] == action:
			return a
	return []


## True when the two actions can be live at the same moment (so they must not share an input).
static func clash(a: String, b: String) -> bool:
	if a == b:
		return false
	for p in SHARED:
		if (p[0] == a and p[1] == b) or (p[0] == b and p[1] == a):
			return false
	var ra := row(a)
	var rb := row(b)
	if ra.is_empty() or rb.is_empty():
		return false
	for c in CONTEXTS[ra[6]]:
		if c in CONTEXTS[rb[6]]:
			return true
	return false


## The saved keys for an action, or null when it keeps its defaults. Saved as one keycode (older files and
## rebind()), or an Array of keycodes (what an action keeps after rebind() took one of its keys); 0 = no key.
static func _saved_keys(action: String) -> Variant:
	var c := Settings.cfg()
	if not c.has_section_key("controls", action):
		return null
	var v = c.get_value("controls", action)
	var out: Array = []
	var list: Array = v if v is Array else [v]
	for k in list:
		if not Settings.fits(k, 0): return null       # a damaged file: the standard keys
		if int(k) != 0:
			out.append(int(k))
	return out


## The saved gamepad inputs of an action, or null when it keeps its defaults: [["b", button], ["a", axis, direction], ...]
## under "pad_" and the action's name. A release before 2.3 does not know them and leaves them be.
static func _saved_pad(action: String) -> Variant:
	var c := Settings.cfg()
	if not c.has_section_key("controls", "pad_" + action):
		return null
	var v = c.get_value("controls", "pad_" + action)
	var out := []
	if v is Array:
		for p in v:
			if p is Array and p.size() == 2 and str(p[0]) == "b" and Settings.fits(p[1], 0): out.append(p)
			elif p is Array and p.size() == 3 and str(p[0]) == "a" and Settings.fits(p[1], 0) and Settings.fits(p[2], 0): out.append(p)
			else: return null                           # a damaged file: the standard buttons
	else: return null
	return out


## Has the player given this key to something that is live together with the action? Then a default does not take it
## back: that matters for an action that is new since his file was written.
static func _given_away(action: String, key: int) -> bool:
	for a in ACTIONS:
		if clash(action, a[0]):
			var s = _saved_keys(a[0])
			if s != null and key in s:
				return true
	return false


static func _pad_event(p: Array) -> InputEvent:
	if str(p[0]) == "b":
		var jb := InputEventJoypadButton.new()
		jb.button_index = int(p[1])
		return jb
	var jm := InputEventJoypadMotion.new()
	jm.axis = int(p[1])
	jm.axis_value = signf(float(p[2]))
	return jm


static func _pad_list(action: String) -> Array:
	var out := []
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton: out.append(["b", int((ev as InputEventJoypadButton).button_index)])
			elif ev is InputEventJoypadMotion: out.append(["a", int((ev as InputEventJoypadMotion).axis), signf((ev as InputEventJoypadMotion).axis_value)])
	return out


## Make the actions, then apply the player's saved keys over the defaults.
static func setup() -> void:
	var dz := float(Settings.get_value("controls", "deadzone"))
	for a in ACTIONS:
		var name: String = a[0]
		if InputMap.has_action(name):
			InputMap.erase_action(name)
		InputMap.add_action(name, dz)
		var saved = _saved_keys(name)
		var keys: Array = a[2] if saved == null else saved
		for k in keys:
			if saved == null and _given_away(name, k): continue
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(name, ev)
		for mb in a[3]:
			var me := InputEventMouseButton.new()
			me.button_index = mb
			InputMap.action_add_event(name, me)
		var pads = _saved_pad(name)
		if pads != null:
			for p in pads: InputMap.action_add_event(name, _pad_event(p))
			continue
		for b in a[4]:
			var jb := InputEventJoypadButton.new()
			jb.button_index = b
			InputMap.action_add_event(name, jb)
		if not (a[5] as Array).is_empty():
			var jm := InputEventJoypadMotion.new()
			jm.axis = a[5][0]
			jm.axis_value = a[5][1]
			InputMap.action_add_event(name, jm)
	# Godot gives the menus' arrows to the pad but neither button: A presses, B goes back
	_menu_button(&"ui_accept", JOY_BUTTON_A)
	_menu_button(&"ui_cancel", JOY_BUTTON_B)


static func _menu_button(action: StringName, button: int) -> void:
	if not InputMap.has_action(action):
		return
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == button:
			return
	var jb := InputEventJoypadButton.new()
	jb.device = -1
	jb.button_index = button
	InputMap.action_add_event(action, jb)


## The key currently bound to an action, for the settings screen (the mouse button when it has no key).
static func key_name(action: String) -> String:
	if not InputMap.has_action(action):
		return "-"
	var mouse := ""
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return OS.get_keycode_string((ev as InputEventKey).physical_keycode)
		if ev is InputEventMouseButton and mouse == "":
			match (ev as InputEventMouseButton).button_index:
				MOUSE_BUTTON_LEFT: mouse = "Left mouse"
				MOUSE_BUTTON_RIGHT: mouse = "Right mouse"
				MOUSE_BUTTON_MIDDLE: mouse = "Middle mouse"
				_: mouse = "Mouse %d" % (ev as InputEventMouseButton).button_index
	return mouse if mouse != "" else "-"


const PAD_BUTTONS := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu",
	JOY_BUTTON_LEFT_STICK: "L stick press", JOY_BUTTON_RIGHT_STICK: "R stick press", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down", JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right"}


static func pad_input_name(p: Array) -> String:
	if str(p[0]) == "b": return String(PAD_BUTTONS.get(int(p[1]), "Button %d" % int(p[1])))
	var plus := float(p[2]) > 0.0
	match int(p[1]):
		JOY_AXIS_TRIGGER_LEFT: return "LT"
		JOY_AXIS_TRIGGER_RIGHT: return "RT"
		JOY_AXIS_LEFT_X: return "L stick right" if plus else "L stick left"
		JOY_AXIS_LEFT_Y: return "L stick down" if plus else "L stick up"
		JOY_AXIS_RIGHT_X: return "R stick right" if plus else "R stick left"
		JOY_AXIS_RIGHT_Y: return "R stick down" if plus else "R stick up"
	return "Axis %d" % int(p[1])


## The gamepad's button for an action, for the settings screen.
static func pad_name(action: String) -> String:
	var l := _pad_list(action)
	return "-" if l.is_empty() else pad_input_name(l[0])


## What else has this input (a key's code, or a gamepad input as in _saved_pad) at the same time as the action: the
## labels of all that would lose it.
static func users(action: String, what: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	for a in ACTIONS:
		if not clash(action, a[0]) or not InputMap.has_action(a[0]): continue
		if what is Array:
			if what in _pad_list(a[0]): out.append(a[1])
		else:
			for ev in InputMap.action_get_events(a[0]):
				if ev is InputEventKey and (ev as InputEventKey).physical_keycode == int(what): out.append(a[1])
	return out


static func _set_pad(action: String, list: Array) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			InputMap.action_erase_event(action, ev)
	for p in list: InputMap.action_add_event(action, _pad_event(p))
	Settings.cfg().set_value("controls", "pad_" + action, list)


## Give an action another gamepad button, trigger or stick direction (keys and mouse stay). As with keys, whatever is live
## at the same time loses it, and what that keeps is saved too.
static func rebind_pad(action: String, p: Array) -> void:
	for a in ACTIONS:
		if clash(action, a[0]) and InputMap.has_action(a[0]):
			var l := _pad_list(a[0])
			if p in l:
				l.erase(p)
				_set_pad(a[0], l)
	_set_pad(action, [p])
	Settings.cfg().save(Settings.PATH)


## Rebind an action's keyboard key (mouse and gamepad inputs stay). The key is taken from any other action that
## can be live at the same time (clash()); actions in other contexts keep it (W walks on foot and accelerates).
## What the other action keeps is saved too, so a reload does not hand the key back to both.
static func rebind(action: String, key: int) -> void:
	for a in ACTIONS:
		var other: String = a[0]
		if other == action or not clash(action, other) or not InputMap.has_action(other):
			continue
		var took := false
		var left: Array = []
		for ev in InputMap.action_get_events(other):
			if ev is InputEventKey:
				if (ev as InputEventKey).physical_keycode == key:
					InputMap.action_erase_event(other, ev)
					took = true
				else:
					left.append(int((ev as InputEventKey).physical_keycode))
		if took:
			Settings.cfg().set_value("controls", other, left if not left.is_empty() else 0)
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			InputMap.action_erase_event(action, ev)
	var nk := InputEventKey.new()
	nk.physical_keycode = key
	InputMap.action_add_event(action, nk)
	Settings.set_value("controls", action, key)


static func reset_defaults() -> void:
	for a in ACTIONS:
		if Settings.cfg().has_section_key("controls", a[0]):
			Settings.cfg().erase_section_key("controls", a[0])
		if Settings.cfg().has_section_key("controls", "pad_" + a[0]):
			Settings.cfg().erase_section_key("controls", "pad_" + a[0])
	Settings.cfg().save(Settings.PATH)
	setup()


static func set_deadzone(v: float) -> void:
	Settings.set_value("controls", "deadzone", v)
	for a in ACTIONS:
		if InputMap.has_action(a[0]):
			InputMap.action_set_deadzone(a[0], v)
