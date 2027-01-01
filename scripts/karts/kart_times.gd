extends RefCounted
## Best kart times (2.8.0), per circuit id: {"lap": s, "race": {"5": s of a race of 5 laps}}. As with the time trials' ghosts a
## new best is written at once, in its own file; the game save carries a copy ("karts", savegame.gd) and whichever is quicker
## counts, so neither an old save (without the key) nor a lost file takes a time away.

static var path := "user://kart_times.json"
static var best := {}
static var _read := false


static func load_all() -> void:
	if _read: return
	_read = true
	if FileAccess.file_exists(path): from_save(JSON.parse_string(FileAccess.get_file_as_string(path)))


static func _num(x: Variant) -> bool:
	return (x is float or x is int) and is_finite(float(x)) and float(x) > 1.0


## Take in what a save knows; only times that are quicker, and only what is well formed.
static func from_save(d: Variant) -> void:
	if not d is Dictionary: return
	for id in d:
		if not d[id] is Dictionary: continue
		var e: Dictionary = d[id]
		if _num(e.get("lap")): _take(str(id), "", float(e.lap))
		if e.get("race") is Dictionary:
			for n in e.race:
				if _num(e.race[n]) and int(str(n)) > 0: _take(str(id), str(int(str(n))), float(e.race[n]))


static func to_save() -> Dictionary:
	load_all()
	return best.duplicate(true)


static func _take(id: String, race: String, secs: float) -> bool:
	if not best.has(id): best[id] = {"lap": -1.0, "race": {}}
	if race == "":
		if float(best[id].lap) > 0.0 and float(best[id].lap) <= secs: return false
		best[id].lap = secs
	else:
		if best[id].race.has(race) and float(best[id].race[race]) <= secs: return false
		best[id].race[race] = secs
	return true


static func lap(id: String) -> float:
	load_all()
	return float(best[id].lap) if best.has(id) else -1.0


static func race(id: String, laps: int) -> float:
	load_all()
	return float(best[id].race.get(str(laps), -1.0)) if best.has(id) else -1.0


## A time just driven (laps 0: one lap). True when it is a new best; it is on disk then.
static func put(id: String, laps: int, secs: float) -> bool:
	load_all()
	if not _num(secs) or not _take(id, "" if laps <= 0 else str(laps), secs): return false
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null: return true
	f.store_string(JSON.stringify(best))
	f.close()
	DirAccess.rename_absolute(path + ".tmp", path)
	return true


## Tests: forget what is in memory, use another file.
static func use(p: String) -> void:
	path = p
	best = {}
	_read = false
