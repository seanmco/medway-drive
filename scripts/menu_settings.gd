extends RefCounted
## Every row of the settings screen as data: what it is called, what it does, how it is read and set. menu.gd draws them.
## Row: {id, text, type: choice | slider | key | do, help, get, set, options, lo, hi, step, show, def}
## Every setting the game had before 2.3 is here with its old place in the settings file. What the new ones do in play is
## in play_settings.gd; tools/menu_settings_test.gd measures each of them in the running game.

const Settings = preload("res://scripts/settings.gd")
const Controls = preload("res://scripts/controls.gd")
const Weapons = preload("res://scripts/weapons.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")
const Look = preload("res://scripts/menu_look.gd")
const Stats = preload("res://scripts/stats.gd")

const TABS := ["Display", "Sound", "Gameplay", "Stats", "Controls", "Accessibility"]
const SIZES := ["1280x720", "1600x900", "1920x1080", "2560x1440", "3840x2160"]
const LIMITS := [0, 30, 60, 90, 120, 144]
const DAYS := [12.0, 24.0, 48.0, 96.0, 0.0]
## Sound bus -> what the row is called and what it says about it. Which of them there are is up to settings.gd (BUSES).
const SOUNDS := {"Master": ["All sound", "Everything together."], "Music": ["Music and radio", "The car radio and the music."], "SFX": ["Effects", "Engines, tyres, doors, steps and shots."],
	"Voices": ["Voices", "People talking and phone calls."], "Ambience": ["Town", "Traffic hum and wind."], "Places": ["Places", "Birds, animals, crowds, pubs, bells and trains: what belongs to where you are."]}


static func _of(section: String, key: String, def: Variant) -> Variant:
	return Settings.read(section, key, def)


static func _choice(id: String, text: String, help: String, options: Array, def: int, get_f: Callable, set_f: Callable) -> Dictionary:
	return {"id": id, "text": text, "type": "choice", "help": help, "options": options, "def": def, "get": get_f, "set": set_f}


static func _flag(id: String, text: String, help: String, def: bool, get_f: Callable, set_f: Callable) -> Dictionary:
	return _choice(id, text, help, ["Off", "On"], int(def), func() -> int: return int(bool(get_f.call())), func(i: int) -> void: set_f.call(i == 1))


static func _slider(id: String, text: String, help: String, lo: float, hi: float, step: float, def: float, get_f: Callable, set_f: Callable, show: Callable) -> Dictionary:
	return {"id": id, "text": text, "type": "slider", "help": help, "lo": lo, "hi": hi, "step": step, "def": def, "get": get_f, "set": set_f, "show": show}


## Rows whose value is kept by play_settings.gd under the name k.
static func _play(k: String, text: String, help: String, options: Array, g: Node) -> Dictionary:
	if PlaySettings.standard(k) is bool:
		return _choice(k, text, help, options, int(PlaySettings.standard(k)), func() -> int: return int(PlaySettings.value(k)), func(i: int) -> void: PlaySettings.put(k, i == 1, g))
	return _choice(k, text, help, options, PlaySettings.standard(k), func() -> int: return PlaySettings.value(k), func(i: int) -> void: PlaySettings.put(k, i, g))


static func _play_slider(k: String, text: String, help: String, lo: float, hi: float, step: float, show: Callable, g: Node) -> Dictionary:
	return _slider(k, text, help, lo, hi, step, PlaySettings.standard(k), func() -> float: return PlaySettings.value(k), func(v: float) -> void: PlaySettings.put(k, v, g), show)


static func rows(tab: String, game: Node, menu: Node) -> Array:
	var pct := func(v: float) -> String: return "%d%%" % roundi(v * 100.0)
	match tab:
		"Display":
			var gfx := func(id: String, text: String, help: String, options: Array) -> Dictionary:
				return _choice(id, text, help, options, 0, func() -> int: return int(_of("graphics", id, 0)), func(i: int) -> void:
					Settings.set_value("graphics", id, i)
					game._apply_quality())
			var limit := func(id: String, text: String, help: String) -> Dictionary:
				var std: int = PlaySettings.FrameLimit.LIMITS[id]
				var list := LIMITS.duplicate()
				if not PlaySettings.FrameLimit._of(id) in list:        # typed into the file by hand
					list.append(PlaySettings.FrameLimit._of(id))
					list.sort()
				return _choice(id, text, help, list.map(func(n) -> String: return "None" if n == 0 else str(n)), list.find(std),
					func() -> int: return maxi(0, list.find(PlaySettings.FrameLimit._of(id))), func(i: int) -> void:
						Settings.set_value("graphics", id, list[i])
						apply(game))
			return [
				_choice("mode", "Display mode", "A window, or the whole screen. After a change you have 15 seconds to keep it.", ["In a window", "Full screen", "Exclusive full screen"], 0,
					func() -> int: return int(Settings.get_value("display", "mode")), func(i: int) -> void: menu.change_display("mode", i)),
				_choice("resolution", "Window size", "Only for playing in a window. Never larger than your screen.", SIZES, 1,
					func() -> int: return maxi(0, SIZES.find(str(Settings.get_value("display", "resolution")))), func(i: int) -> void: menu.change_display("resolution", SIZES[i])),
				_flag("vsync", "V-sync", "Stops the picture tearing. Off can feel quicker.", true, func() -> bool: return bool(Settings.get_value("display", "vsync")),
					func(on: bool) -> void:
						Settings.set_value("display", "vsync", on)
						DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)),
				limit.call("fps_limit", "Frame limit", "The most frames a second. A limit keeps a laptop cooler and quieter."),
				limit.call("menu_limit", "Limit in menus", "The most frames a second in the start menu and the pause menu. Driving is not affected."),
				limit.call("back_limit", "Limit in the background", "The most frames a second while another window is in front."),
				_slider("brightness", "Brightness", "Makes the whole game lighter or darker.", 0.7, 1.4, 0.05, 1.0, func() -> float: return float(_of("graphics", "brightness", 1.0)),
					func(v: float) -> void:
						Settings.set_value("graphics", "brightness", v)
						apply(game), pct),
				_choice("preset", "Graphics", "Sets everything below at once. Medium suits most gaming laptops.", game.QUALITY_NAMES, 2, func() -> int: return int(game.quality), func(i: int) -> void:
					game.quality = i
					game._apply_quality()
					game._save_quality()),
				gfx.call("shadows", "Shadows", "How far away things still cast a shadow. Long shadows cost a lot.", ["As the preset", "Near", "Middling", "Far", "Very far"]),
				gfx.call("view", "View distance", "How much of the town is built around you. Costs memory and loading time.", ["As the preset", "Shorter", "Longer"]),
				gfx.call("reflections", "Reflections", "Wet-looking reflections on water, glass and paint. A medium cost.", ["As the preset", "Off", "On"]),
				gfx.call("aa", "Smooth edges", "Takes the steps off edges (MSAA). Costs more in a large window.", ["As the preset", "Off", "2x", "4x", "8x"]),
				gfx.call("scale", "Resolution scale", "Draws the town smaller and sharpens it. The quickest way to more frames.", ["As the preset", "50%", "67%", "80%", "100%"]),
				gfx.call("traffic", "Traffic", "How many cars are on the roads. Costs the processor, not the graphics card.", ["As the preset", "Few", "More", "Most"]),
				_play("trees", "Trees", "How far away trees keep their leaves, and how far off they are drawn at all.", ["Nearer", "Standard", "Further"], game),
			]
		"Sound":
			var out := []
			for bus: String in ["Master"] + Settings.BUSES:       # one for every bus there is
				var b: Array = SOUNDS.get(bus, [bus, "How loud this group of sounds is."])
				out.append(_slider(bus, b[0], b[1], 0.0, 1.0, 0.05, float(Settings.DEFAULTS.sound.get(bus, 0.8)), func() -> float: return float(Settings.get_value("sound", bus)),
					func(v: float) -> void: Settings.set_volume(bus, v), pct))
			out.append(_flag("mute_unfocused", "Mute in the background", "Silence while another window is in front.", true, func() -> bool: return bool(Settings.get_value("sound", "mute_unfocused")),
				func(on: bool) -> void: Settings.set_value("sound", "mute_unfocused", on)))
			out.append(_play("no_swearing", "No swearing", "Plays only the songs that are known to have no swearing. That is very few for now. Your own music is not looked at.", ["Off", "On"], game))
			out.append({"id": "my_music", "text": "My music: open the folder", "type": "do", "help": "Put MP3, OGG or WAV files there and they play on the radio station My music. They stay on this computer.",
				"press": func() -> void: game.audio.radio.open_my_dir()})
			return out
		"Gameplay":
			return [
				_flag("random_start", "Always start somewhere random", "Free roam skips the choice of place and picks a road for you.", false, func() -> bool: return bool(_of("gameplay", "random_start", false)),
					func(on: bool) -> void: Settings.set_value("gameplay", "random_start", on)),
				_choice("day_minutes", "Length of a day", "How long one day in the game lasts in real minutes.", DAYS.map(func(v) -> String: return "Time stands still" if v == 0.0 else "%d minutes" % int(v)), 2,
					func() -> int: return maxi(DAYS.find(float(Settings.get_value("world", "day_minutes"))), 0), func(i: int) -> void:
						Settings.set_value("world", "day_minutes", DAYS[i])
						game.daynight.day_minutes = DAYS[i]),
				_slider("hour", "Time of day", "What the clock says when you play.", 0.0, 23.75, 0.25, 13.0, func() -> float: return snappedf(menu.play_hour(), 0.25), func(v: float) -> void:
					menu.set_play_hour(v)
					Settings.set_value("world", "start_hour", v), func(v: float) -> String: return "%02d:%02d" % [int(v), roundi(fmod(v, 1.0) * 60.0)]),
				_slider("pedestrians", "People on the streets", "From nobody to twice as many. Costs the processor.", 0.0, 2.0, 0.1, 1.0, func() -> float: return float(_of("world", "pedestrians", 1.0)), func(v: float) -> void:
					Settings.set_value("world", "pedestrians", v)
					if game.pedestrians: game.pedestrians.set_density(v), pct),
				_flag("blood", "Blood", "Marks when somebody is hurt.", true, func() -> bool: return Weapons.blood_on(), func(on: bool) -> void:
					if game.weapons: game.weapons.set_blood(on)
					else: Settings.set_value("world", "blood", on)),
				_play("always_dry", "Weather", "Rain comes and goes by itself, or never. Rain that is falling stops, and the roads dry.", ["Changing", "Always dry"], game),
				_flag("torch_battery", "Torch batteries run down", "Off: the torch never goes out.", false, func() -> bool: return bool(Settings.get_value("gameplay", "torch_battery")), func(on: bool) -> void:
					Settings.set_value("gameplay", "torch_battery", on)
					if game.inventory: game.inventory.refresh_settings()),
				_play("fuel", "Fuel", "Your car uses fuel: fill up at a Fuel's Gold station. Off: the tank never runs down.", ["Off", "On"], game),
				_play_slider("cam_far", "Camera distance", "How far behind you the camera stands, in the car and on foot.", 0.7, 1.8, 0.05, pct, game),
				_play_slider("cam_high", "Camera height", "How high over the car the camera stands.", 0.5, 2.0, 0.05, pct, game),
				_play_slider("fov", "Field of view", "How wide the view is. Wider feels faster; narrower is calmer.", -15.0, 25.0, 1.0, func(v: float) -> String: return "%d°" % roundi(68.0 + v), game),
				_play_slider("shake", "Camera shake", "The view shakes in a crash and trembles at speed.", 0.0, 1.0, 0.1, func(v: float) -> String: return "Off" if v < 0.05 else "%d%%" % roundi(v * 100.0), game),
				_play("kmh", "Speed in", "Miles or kilometres an hour. Road signs stay in miles, as in the real towns.", ["mph", "km/h"], game),
				_play("driving_help", "Driving help", "How much the car keeps itself from sliding and spinning. Less lets the tail out.", ["Less", "Standard", "More"], game),
				_play("manual", "Gears", "Change gear yourself with X and Z (see Controls). For a gamepad, choose two buttons there first.", ["Automatic", "I change gear"], game),
			]
		"Stats":
			return Stats.STATS.keys().map(func(id: String) -> Dictionary:
				var s: Array = Stats.STATS[id]
				return _choice("stat_" + id, s[2], s[3], Stats.MODES, Stats.STANDARD[id], func() -> int: return Stats.read(id), func(i: int) -> void: game.stats.put(id, i)))
		"Controls":
			var out := [
				_slider("deadzone", "Gamepad stick dead zone", "Raise it if the car pulls to one side with the stick let go.", 0.02, 0.4, 0.01, 0.12, func() -> float: return float(Settings.get_value("controls", "deadzone")),
					func(v: float) -> void: Controls.set_deadzone(v), pct),
				_play_slider("mouse_speed", "Mouse speed", "How fast the view turns with the mouse, in the car, on foot and with the roof gun.", 0.2, 3.0, 0.05, pct, game),
				_play_slider("stick_speed", "Right stick speed", "How fast the view turns with the gamepad.", 0.2, 3.0, 0.05, pct, game),
				_play_slider("rumble", "Vibration", "The gamepad shakes in crashes, when you shoot and when you are hit.", 0.0, 1.0, 0.1, func(v: float) -> String: return "Off" if v < 0.05 else "%d%%" % roundi(v * 100.0), game),
			]
			out.append({"id": "head", "text": "", "type": "head", "help": ""})
			for a in Controls.ACTIONS:
				out.append({"id": a[0], "text": a[1], "type": "key", "help": "Press Enter or A, then the new key or gamepad button. Esc or Menu keeps the old one. Mouse buttons stay as they are."})
			return out
		"Accessibility":
			return [
				_flag("subtitles", "Subtitles", "Words on screen for everything that is said.", true, func() -> bool: return bool(Settings.get_value("story", "subtitles")),
					func(on: bool) -> void: Settings.set_value("story", "subtitles", on)),
				_choice("subtitle_size", "Subtitle size", "The size of those words.", ["Small", "Medium", "Large"], 1, func() -> int: return clampi(int(Settings.get_value("story", "subtitle_size")), 0, 2),
					func(i: int) -> void:
						Settings.set_value("story", "subtitle_size", i)
						if game.missions and game.missions.ui: game.missions.ui.refresh_sub()),
				_play("sub_back", "Subtitle background", "A dark band behind the words.", ["Off", "Light", "Dark"], game),
				_play("big_text", "Larger text", "Bigger words and gauges while you play, and in this menu. How far it can go depends on the window: 1280x720 has no room for it in play.", ["Off", "Large", "Larger", "Largest"], game).merged({"set": func(i: int) -> void:
					PlaySettings.put("big_text", i, game)
					Look.text_k = PlaySettings.MENU_TEXT_K[PlaySettings.big_text]
					menu.redraw.call_deferred()}, true),
				_play("colours", "Colours for colour blindness", "Moves the colours you cannot tell apart into ones you can, over the whole picture.", ["Off", "Red-weak", "Green-weak", "Blue-weak"], game),
				_play("sprint_press", "Sprint", "Hold the button, or press it once and stop to end it.", ["Hold", "Press once"], game),
				_play("aim_press", "Aim a gun", "Hold the button, or press it once to aim and again to stop.", ["Hold", "Press once"], game),
				_flag("still_menu", "Still menu picture", "Stops the slow camera behind the menu and the turning car.", false, func() -> bool: return bool(_of("gameplay", "still_menu", false)), func(on: bool) -> void:
					Settings.set_value("gameplay", "still_menu", on)
					menu.apply_still()),
			]
	return []


## The player's own graphics choices, over whatever the preset has just set, and the size of the menu's words.
static func apply(game: Node) -> void:
	PlaySettings.after_quality(game)
	Look.text_k = PlaySettings.MENU_TEXT_K[PlaySettings.big_text]


## Keys and buttons that the menus themselves need: Pause may not take them, or it would shut the menu at every step.
static func menu_needs(what: Variant) -> bool:
	if what is Array:
		return what[0] == "a" or int(what[1]) in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]
	return int(what) in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]
