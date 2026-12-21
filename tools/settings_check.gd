extends SceneTree
## Run twice: "write" stores test values, "read" checks them after a fresh start of the engine.
## "upgrade" (one run) writes a version 1 file with the 1.x sound keys and checks that version 2 carries them over.
## This overwrites user://settings.cfg: back the player's file up first and put it back after.

const Settings = preload("res://scripts/settings.gd")
const Controls = preload("res://scripts/controls.gd")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := "read" if "read" in args else ("upgrade" if "upgrade" in args else "write")
	print("CHECK file ", ProjectSettings.globalize_path(Settings.PATH))
	if mode == "upgrade":
		var old := ConfigFile.new()
		old.set_value("meta", "version", 1)
		old.set_value("sound", "Master", 0.6)
		old.set_value("sound", "Cars", 0.33)
		old.set_value("sound", "World", 0.44)
		old.save(Settings.PATH)
		Settings._cfg = null
		var ok := 0
		ok += int(int(Settings.get_value("meta", "version")) == Settings.VERSION)
		ok += int(is_equal_approx(float(Settings.get_value("sound", "SFX")), 0.33))
		ok += int(is_equal_approx(float(Settings.get_value("sound", "Ambience")), 0.44))
		ok += int(is_equal_approx(float(Settings.get_value("sound", "Master")), 0.6))
		ok += int(Settings.get_value("sound", "mute_unfocused") == true)
		ok += int(Settings.get_value("gameplay", "torch_battery") == false)
		print("CHECK upgrade: %d of 6 (version %d, SFX %.2f, Ambience %.2f)" % [ok, int(Settings.get_value("meta", "version")),
			float(Settings.get_value("sound", "SFX")), float(Settings.get_value("sound", "Ambience"))])
	elif mode == "write":
		Settings.set_value("graphics", "preset", 0)
		Settings.set_value("sound", "Music", 0.25)
		Settings.set_value("sound", "SFX", 0.4)
		Settings.set_value("sound", "mute_unfocused", false)
		Settings.set_value("story", "subtitles", false)
		Settings.set_value("display", "resolution", "1280x720")
		Controls.setup()
		Controls.rebind("handbrake", KEY_K)
		Controls.set_deadzone(0.3)
		print("CHECK wrote")
	else:
		Controls.setup()
		var ok := 0
		ok += int(int(Settings.get_value("graphics", "preset")) == 0)
		ok += int(is_equal_approx(float(Settings.get_value("sound", "Music")), 0.25))
		ok += int(is_equal_approx(float(Settings.get_value("sound", "SFX")), 0.4))
		ok += int(Settings.get_value("sound", "mute_unfocused") == false)
		ok += int(Settings.get_value("story", "subtitles") == false)
		ok += int(String(Settings.get_value("display", "resolution")) == "1280x720")
		ok += int(Controls.key_name("handbrake") == "K")
		ok += int(is_equal_approx(InputMap.action_get_deadzone("steer_left"), 0.3))
		print("CHECK read: %d of 8 settings kept (handbrake key %s, dead zone %.2f)" % [ok, Controls.key_name("handbrake"), InputMap.action_get_deadzone("steer_left")])
	quit()
