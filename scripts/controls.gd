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
const CONTEXTS := {
	"drive": ["drive"],
	"foot": ["fists", "armed"],
	"fists": ["fists"],
	"armed": ["armed"],
	"play": ["drive", "fists", "armed"],
	"always": ["drive", "fists", "armed", "scene"],
	"scene": ["scene"],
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
	["reset_car", "Back onto the road", [KEY_R], [], [JOY_BUTTON_BACK], [], "drive"],
	# car sound (scripts/audio/vehicle_audio.gd reads "horn", scripts/audio/radio.gd reads "radio")
	["horn", "Horn", [KEY_H], [], [JOY_BUTTON_LEFT_STICK], [], "drive"],
	["radio", "Next radio station", [KEY_N], [], [JOY_BUTTON_DPAD_LEFT], [], "drive"],
	# roof gun (2.1, scripts/car_weapon_aim.gd); the mouse or the right stick aims, through the look_* actions
	["gun_fire", "Roof gun", [], [MOUSE_BUTTON_LEFT], [JOY_BUTTON_RIGHT_SHOULDER], [], "drive"],
	# nitrous (2.1, scripts/car.gd _read_input)
	["nos", "Nitrous", [KEY_SHIFT], [], [JOY_BUTTON_X], [], "drive"],
	# tuning overlay in free roam (2.1, scripts/tuning_ui.gd _input)
	["tune", "Tuning (free roam)", [KEY_U], [], [JOY_BUTTON_RIGHT_STICK], [], "drive"],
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
	if v is Array:
		for k in v:
			if int(k) != 0:
				out.append(int(k))
	elif int(v) != 0:
		out.append(int(v))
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
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(name, ev)
		for mb in a[3]:
			var me := InputEventMouseButton.new()
			me.button_index = mb
			InputMap.action_add_event(name, me)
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
	Settings.cfg().save(Settings.PATH)
	setup()


static func set_deadzone(v: float) -> void:
	Settings.set_value("controls", "deadzone", v)
	for a in ACTIONS:
		if InputMap.has_action(a[0]):
			InputMap.action_set_deadzone(a[0], v)
