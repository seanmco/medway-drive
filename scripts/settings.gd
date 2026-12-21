extends RefCounted
## One settings file and the story save slots, both with a version number so later releases upgrade them
## instead of breaking them (roadmap 1.4.0). Also sets up the sound buses every later sound uses.

const PATH := "user://settings.cfg"
## Settings file version. Raise it when a key moves or changes meaning, and add a step to _upgrade().
## 1: 1.4.0. 2: 2.0.0 sound buses (Cars -> SFX, World -> Ambience, mute_unfocused) and [gameplay] torch_battery.
const VERSION := 2
## Story save version, same rule, steps in upgrade_save().
## 1: 1.4.0 (mission, checkpoint, money, done, side). 2: 1.5.0 adds the mission system's keys (resume, stats,
## phone, slot of side-job records in "side"); see docs/MISSIONS.md.
const SAVE_VERSION := 2
const SLOTS := 3
## Sound buses under Master (2.0.0, scripts/audio/audio_manager.gd): "Cars" became "SFX" and "World" became
## "Ambience" (settings version 2 carries the old volumes over); "Voices" keeps its name because
## scripts/voice_player.gd hangs its Phone and VoiceCar buses under it.
const BUSES := ["Music", "SFX", "Voices", "Ambience"]

const DEFAULTS := {
	"graphics": {"preset": 2},
	"car": {"style": "civic", "paint": 0},
	"sound": {"Master": 0.8, "Music": 0.7, "SFX": 0.9, "Voices": 1.0, "Ambience": 0.8, "mute_unfocused": true},
	"gameplay": {"torch_battery": false},
	"story": {"subtitles": true, "subtitle_size": 1},
	"controls": {"deadzone": 0.12},
	"display": {"mode": 0, "resolution": "1600x900", "vsync": true},
	"world": {"day_minutes": 48.0, "start_hour": 13.0},
}

static var _cfg: ConfigFile = null


static func cfg() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		var had := _cfg.load(PATH) == OK
		_upgrade(had)
	return _cfg


static func get_value(section: String, key: String) -> Variant:
	return cfg().get_value(section, key, DEFAULTS.get(section, {}).get(key))


static func set_value(section: String, key: String, value: Variant) -> void:
	cfg().set_value(section, key, value)
	_cfg.save(PATH)


## Bring a settings file from any earlier release up to VERSION; fill in anything missing with the defaults.
static func _upgrade(had_file: bool) -> void:
	var v := int(_cfg.get_value("meta", "version", 0))
	# version 0 is every release before 1.4.0: same keys as version 1, just no version number
	if v > VERSION:
		push_warning("settings file is from a newer release (%d); keeping what this release understands" % v)
	# 1 -> 2 (2.0.0 sound): the "Cars" and "World" volumes become "SFX" and "Ambience"
	if v < 2:
		for pair in [["Cars", "SFX"], ["World", "Ambience"]]:
			if _cfg.has_section_key("sound", pair[0]) and not _cfg.has_section_key("sound", pair[1]):
				_cfg.set_value("sound", pair[1], _cfg.get_value("sound", pair[0]))
	for section in DEFAULTS:
		for key in DEFAULTS[section]:
			if not _cfg.has_section_key(section, key):
				_cfg.set_value(section, key, DEFAULTS[section][key])
	_cfg.set_value("meta", "version", VERSION)
	if had_file or v != VERSION:
		_cfg.save(PATH)


## Sound buses under Master, created once at start-up, at the saved volumes.
static func setup_audio() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	for b in ["Master"] + BUSES:
		set_volume(b, float(get_value("sound", b)), false)


static func set_volume(bus: String, linear: float, save := true) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1:
		return
	linear = clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(i, linear <= 0.001)
	if save:
		set_value("sound", bus, linear)


# ---------- story save slots ----------

## Where the slots live. The mission play-tester points this somewhere else so it never touches real saves.
static var slot_prefix := "user://story_"
const PHONE_KEEP := 20   # texts kept in the save for the phone


static func slot_path(slot: int) -> String:
	return slot_prefix + "%d.json" % slot


## A fresh story save: the version, where the story is, money, and the side jobs done.
## mission: index of the next story mission; checkpoint: index of the last checkpoint step in it (0 = start);
## done: ids of story missions passed; side: {job id: {"done": n, "best_time": s, "earned": £}};
## resume: {} or the mission in progress at its last checkpoint {"id", "step", "flags", "money", "timers", "x", "z"};
## stats: running totals; phone: the last PHONE_KEEP texts [{"from", "text"}].
static func new_save() -> Dictionary:
	return {"version": SAVE_VERSION, "mission": 0, "checkpoint": 0, "money": 0, "done": [], "side": {},
		"resume": {}, "stats": {"fares": 0, "parcels": 0, "marsh": 0, "jobs": 0, "earned": 0, "failed": 0},
		"phone": [], "garage": {}, "inventory": {}, "time": Time.get_datetime_string_from_system()}


static func load_slot(slot: int) -> Dictionary:
	var p := slot_path(slot)
	if not FileAccess.file_exists(p):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	return upgrade_save(d)


static func save_slot(slot: int, data: Dictionary) -> bool:
	data["version"] = SAVE_VERSION
	data["time"] = Time.get_datetime_string_from_system()
	var f := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	return true


## Bring a story save from any earlier release up to SAVE_VERSION; anything missing gets the fresh value.
static func upgrade_save(d: Dictionary) -> Dictionary:
	var fresh := new_save()
	var v := int(d.get("version", 1))
	if v > SAVE_VERSION:
		push_warning("story save is from a newer release (%d); keeping what this release understands" % v)
	for k in fresh:
		if not d.has(k):
			d[k] = fresh[k]
	# 1 -> 2: same keys as 1 plus resume/stats/phone (added above); make sure the old ones have the right shapes
	if typeof(d.side) != TYPE_DICTIONARY:
		d.side = {}
	if typeof(d.done) != TYPE_ARRAY:
		d.done = []
	if typeof(d.resume) != TYPE_DICTIONARY:
		d.resume = {}
	if typeof(d.phone) != TYPE_ARRAY:
		d.phone = []
	if typeof(d.get("garage")) != TYPE_DICTIONARY:
		d["garage"] = {}             # owned cars at the lock-up (scripts/garage.gd)
	if typeof(d.get("inventory")) != TYPE_DICTIONARY:
		d["inventory"] = {}          # bought kit: torch, batteries (scripts/inventory.gd)
	if typeof(d.stats) != TYPE_DICTIONARY:
		d.stats = {}
	for k in fresh.stats:
		if not d.stats.has(k):
			d.stats[k] = fresh.stats[k]
	d.money = int(d.money)
	d.mission = int(d.mission)
	d.checkpoint = int(d.checkpoint)
	d["version"] = SAVE_VERSION
	return d


## One line for the menu: "Empty" or where that save has got to.
static func slot_summary(slot: int) -> String:
	var d := load_slot(slot)
	if d.is_empty():
		return "Slot %d: empty" % slot
	return "Slot %d: mission %d, £%d, %s" % [slot, int(d.mission) + 1, int(d.money), str(d.time).replace("T", " ").left(16)]
