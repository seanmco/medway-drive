extends Node
## Asks about a newer version of the game and shows how its download is getting on (the download itself: updater.gd).
## main.gd makes it next to the menus. On the start menu: a question when there is a newer version (never over anything
## else: may_ask()), then a panel with a bar at the right; "Later" leaves "Update available" there. The pause menu has the
## same panel without the offer. While playing: a small bar at the left, over the health. At the end: start again now or later.

const Look = preload("res://scripts/menu_look.gd")
const SlantButton = preload("res://scripts/slant_button.gd")
const NOTES_MOST := 420        # letters of the release's own words
const MB := 1048576.0
const CALM_MS := 700           # no question right after a press: the next one would answer it
const GUARD_MS := 350          # and presses in the first moment of a question do not count
const WIDE := 540.0            # the panel, in the menu's 1600 x 900 units
const NOTICE_S := 12.0         # how long the end of a download is told while playing

var game: Node
var menus: CanvasLayer
var upd: Node
var asked := false             # this session's offer has been made
var told := false              # the question about starting again has been put
var small: Small               # the bar while playing
var _box: Control              # the panel on the menu page that is up now
var _bar: Bar
var _words := []               # the panel's labels that change
var _stale := false            # the panel shows an older state
var _press_ms := -10000
var _ask_ms := -10000
var _tick := 0.0
var _seen: Array = []          # [ms, bytes] of the last seconds
var _speed := 0.0              # bytes a second, 0 = not known yet
var _left := -1.0              # seconds, steadied
var _notice := 0.0


class Bar extends Control:
	var part := 0.0:
		set(v):
			if absf(v - part) > 0.0005: queue_redraw()
			part = v

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		SlantButton.slab(self, Rect2(Vector2.ZERO, size), Color(1.0, 0.96, 0.9, 0.2))
		if size.x * part >= 2.0: SlantButton.slab(self, Rect2(Vector2.ZERO, Vector2(size.x * part, size.y)), SlantButton.PLATE)


class Small extends PanelContainer:
	var bar := Bar.new()
	var left := Label.new()
	var right := Label.new()

	func _init() -> void:
		name = "UpdateBar"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var b := StyleBoxFlat.new()
		b.bg_color = Color(0, 0, 0, 0.55)
		b.set_corner_radius_all(8)
		b.content_margin_left = 10; b.content_margin_right = 10; b.content_margin_top = 5; b.content_margin_bottom = 8
		add_theme_stylebox_override("panel", b)
		anchor_top = 1.0; anchor_bottom = 1.0
		offset_left = 20; offset_right = 236; offset_top = -138; offset_bottom = -94
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 3)
		add_child(v)
		var h := HBoxContainer.new()
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(h)
		for l: Label in [left, right]:
			l.add_theme_font_override("font", Look.font())
			l.add_theme_font_size_override("font_size", 14)
			l.add_theme_color_override("font_color", Look.TEXT)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(l)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(0, 7)
		v.add_child(bar)
		visible = false


func setup(g: Node, m: CanvasLayer, u: Node) -> void:
	name = "UpdateUI"
	process_mode = Node.PROCESS_MODE_ALWAYS
	game = g
	menus = m
	upd = u
	menus.updates = self
	upd.changed.connect(_changed)
	small = Small.new()
	game.hud.add_child(small)
	_press_ms = Time.get_ticks_msec()


func _changed() -> void:
	_stale = true
	_tick = 0.0
	_seen.clear()
	_speed = 0.0
	_left = -1.0
	_notice = NOTICE_S if upd.state in ["ready", "failed", "room"] else 0.0
	if upd.state != "ready": told = false


# ---------- words ----------

## Words from outside as plain text: one paragraph, no signs that cannot be seen or that turn the writing round, not too long.
static func plain(v: Variant, most := NOTES_MOST) -> String:
	if not v is String: return ""
	var out := ""
	var gap := false
	for c in (v as String).left(most * 4):
		var n := c.unicode_at(0)
		if n <= 32 or (n >= 127 and n <= 160) or n in [0x2028, 0x2029]:
			gap = out != ""
			continue
		if n == 0xAD or n == 0x61C or n == 0xFEFF or (n >= 0x200B and n <= 0x200F) or (n >= 0x202A and n <= 0x202E) or (n >= 0x2060 and n <= 0x206F) or (n >= 0xD800 and n <= 0xF8FF) or (n >= 0xFFF0 and n <= 0xFFFF): continue
		if gap: out += " "
		gap = false
		out += c
	return out if out.length() <= most else out.left(most - 1).strip_edges() + "…"


static func mb(n: int) -> String:
	return str(maxi(1, roundi(n / MB)))


static func time_left(s: float) -> String:
	if s < 10.0: return "a few seconds left"
	if s < 55.0: return "about %d seconds left" % (ceili(s / 10.0) * 10)
	if s < 90.0: return "about a minute left"
	if s < 3600.0: return "about %d minutes left" % roundi(s / 60.0)
	if s < 5400.0: return "about an hour left"
	return "about %d hours left" % roundi(s / 3600.0) if s < 86400.0 else "more than a day left"


func _version() -> String:
	return str(upd._manifest.get("version", ""))


## "390 of 905 MB"
func _amount() -> String:
	return "%s of %s MB" % [mb(upd._have) if upd._have > 0 else "0", mb(upd._size)] if upd._size > 0 else "%s MB" % (mb(upd._have) if upd._have > 0 else "0")


func share() -> float:
	if upd._size <= 0: return 0.0
	return clampf(float(upd._summed if upd.state == "checking" else upd._have) / upd._size, 0.0, 1.0)


func _speed_words() -> String:
	if _speed <= 0.0: return ""
	return "%.1f MB a second" % (_speed / MB) if _speed >= 0.1 * MB else "%d KB a second" % maxi(1, roundi(_speed / 1024.0))


# ---------- questions ----------

## Only on the bare start menu: no game, loading screen, scene or other question, and nobody in the middle of a press.
func may_ask() -> bool:
	return menus.mode == "start" and menus.screen == "start" and menus.dialog.is_empty() and not game.playing and not game.waiting_spawn \
		and not game.load_screen.visible and menus._held < 0 and Time.get_ticks_msec() - _press_ms > CALM_MS


func offer() -> void:
	if upd.state != "offer": return
	asked = true
	_ask_ms = Time.get_ticks_msec()
	var t := "Version %s is out." % _version()
	if upd._size > 0: t = "Version %s is out. The download is %s MB." % [_version(), mb(upd._size)]
	var go := "Update now"
	if upd._have > 0:
		go = "Carry on"
		t += " All of it is already here." if upd._size > 0 and upd._have >= upd._size else " %s MB of it are already here." % mb(upd._have)
	var notes := plain(upd._manifest.get("notes", ""))
	if notes != "": t += "\n" + notes
	t += "\nYou can go on playing while it downloads."
	menus.ask("Update available", t, [[go, upd.start], ["Later", Callable()]], Callable(), 0, 0)


func ask_restart() -> void:
	told = true
	_ask_ms = Time.get_ticks_msec()
	menus.ask("Update ready", "Version %s is here. The game closes and starts again with it.\nIf you choose Later, it is used the next time you start the game." % _version(),
		[["Restart now", restart], ["Later", Callable()]], Callable(), 0, 0)


## Out as by "Exit game", and the same program again. boot.gd then takes the new pack.
func restart() -> void:
	OS.set_restart_on_exit(true, arguments())
	game._exit_game()


## What this game was started with. The engine keeps its own arguments to itself: those that matter are told from what is in
## force (another way of drawing, no window, no sound; the project's folder when it is not an exported game).
static func arguments() -> PackedStringArray:
	var out := PackedStringArray()
	if not OS.has_feature("template"): out.append_array(["--path", ProjectSettings.globalize_path("res://").trim_suffix("/")])
	if DisplayServer.get_name() == "headless": out.append("--headless")
	else:
		var way := RenderingServer.get_current_rendering_method()
		var driver := RenderingServer.get_current_rendering_driver_name()
		if way != str(ProjectSettings.get_setting_with_override("rendering/renderer/rendering_method")): out.append_array(["--rendering-method", way, "--rendering-driver", driver])
		elif way != "gl_compatibility" and driver != str(ProjectSettings.get_setting_with_override("rendering/rendering_device/driver")): out.append_array(["--rendering-driver", driver])
	if AudioServer.get_driver_name() == "Dummy": out.append_array(["--audio-driver", "Dummy"])
	out.append_array(OS.get_cmdline_args())
	if not OS.get_cmdline_user_args().is_empty():
		out.append("--")
		out.append_array(OS.get_cmdline_user_args())
	return out


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton) or not e.is_pressed(): return
	var now := Time.get_ticks_msec()
	_press_ms = now
	if now - _ask_ms < GUARD_MS and not menus.dialog.is_empty(): get_viewport().set_input_as_handled()


# ---------- every frame ----------

func _process(dt: float) -> void:
	if may_ask():
		if upd.state == "offer" and not asked: offer()
		elif upd.state == "ready" and not told: ask_restart()
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.5
		_measure()
		_say()
	if _bar != null and is_instance_valid(_bar): _bar.part = share()
	_show_small(dt)
	if _stale and menus.screen in ["start", "pause"] and menus.dialog.is_empty(): _draw_again()


## Speed over the last ten seconds, and a time that follows it slowly.
func _measure(now := Time.get_ticks_msec()) -> void:
	if upd.state != "loading": return
	if not _seen.is_empty() and upd._have < _seen.back()[1]: _seen.clear()       # from the start again
	_seen.append([now, upd._have])
	while _seen.size() > 2 and now - _seen[0][0] > 10000: _seen.pop_front()
	var over: float = (now - _seen[0][0]) / 1000.0
	if over < 2.0: return
	_speed = (upd._have - _seen[0][1]) / over
	if upd._size <= 0 or _speed <= 0.0:
		_left = -1.0
		return
	var raw: float = (upd._size - upd._have) / _speed
	_left = raw if _left < 0.0 or raw < 10.0 else maxf(0.0, lerpf(_left - 0.5, raw, 0.12))


func _show_small(dt: float) -> void:
	var s: String = upd.state
	var on: bool = s in ["loading", "lost", "checking"]
	if not on and _notice > 0.0 and game.hud.is_visible_in_tree() and not game.load_screen.visible and not get_tree().paused:
		_notice -= dt
		on = true
	var jobs = game.missions.ui.phone_box if game.missions != null and game.missions.ui != null else null
	on = on and game.playing and not (jobs != null and jobs.visible)           # the list of jobs has this whole side
	small.visible = on
	if not on: return
	small.bar.part = 1.0 if s == "ready" else share()
	var x := 20.0
	var st: Control = game.stats
	if st != null and st.is_visible_in_tree() and not st.rows.is_empty() and st.position.y + st.size.y > small.position.y - 4.0: x = st.position.x + st.size.x + 8.0
	if small.offset_left != x:
		small.offset_left = x
		small.offset_right = x + 216.0


## The words that change, twice a second.
func _say() -> void:
	var s: String = upd.state
	match s:
		"loading":
			small.left.text = "Update %d%%" % int(share() * 100.0) if upd._size > 0 else "Update"
			small.right.text = time_left(_left).trim_suffix(" left").trim_prefix("about ").replace(" seconds", " s").replace(" minutes", " min") if _left >= 0.0 else ""
		"lost": small.left.text = "Update: trying again"
		"checking": small.left.text = "Update: checking"
		"ready": small.left.text = "Update ready: see Pause"
		_: small.left.text = "Update stopped: see Pause"
	if s != "loading": small.right.text = ""
	if _words.is_empty() or not is_instance_valid(_words[0]): return
	var w := ["", "", ""]
	match s:
		"loading":
			w = ["%d%%" % int(share() * 100.0) if upd._size > 0 else "", _amount(), _speed_words()]
			if _left >= 0.0: w[2] += ", " + time_left(_left)
		"lost": w = ["%d%%" % int(share() * 100.0) if upd._size > 0 else "", _amount(), "Trying again. What is here is kept."]
		"checking": w = ["%d%%" % int(share() * 100.0), "", "This takes a few seconds."]
	for i in 3:
		if _words[i].text != w[i]:
			_words[i].text = w[i]
			if i == 2: _fit(_words[i])


func _fit(l: Label) -> void:
	l.add_theme_font_size_override("font_size", Look.text_px(18))
	Look.shrink(l, WIDE - 56.0)


# ---------- the panel on the menu ----------

## menu.gd has built its start or pause page.
func on_page() -> void:
	_box = Control.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menus.put(_box, menus._dw - menus.LEFT - WIDE, menus._dh - 374, WIDE, 226)
	_draw_panel()


func _draw_again() -> void:
	if _box == null:             # the page the game starts with was built before this node was there
		on_page()
		return
	if not is_instance_valid(_box) or not _box.is_inside_tree(): return
	var f = menus.focused()
	var had: bool = f != null and String(f.name).begins_with("upd_")
	for id in ["upd_0", "upd_1"]: menus._parts.erase(id)
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_draw_panel()
	if had:
		if menus._parts.has("upd_0"): menus._parts.upd_0.grab_focus()
		else: menus._give_focus()


func _draw_panel() -> void:
	_stale = false
	_bar = null
	_words.clear()
	var s: String = upd.state
	var pause: bool = menus.screen == "pause"
	var title := ""
	var words := ""
	var bar := false
	var buttons := []
	match s:
		"offer":
			if not pause: buttons = [["Update available", offer]]
		"loading":
			title = "Downloading version " + _version()
			bar = true
			buttons = [["Cancel", upd.cancel]]
		"lost":
			title = "Connection lost"
			bar = true
			buttons = [["Cancel", upd.cancel]]
		"checking":
			title = "Checking the download"
			bar = true
			buttons = [["Cancel", upd.cancel]]
		"ready":
			title = "Version %s is ready" % _version()
			words = "The game uses it the next time it starts."
			buttons = [["Restart now", (func() -> void: menus._ask_save("Restart", restart)) if pause else restart]]
		"failed":
			title = "The update stopped"
			words = "%s MB are kept. Trying again carries on from there." % mb(upd._part()) if upd._part() > 0 else "The download did not work. Nothing has changed in your game."
			buttons = [["Try again", upd.start], ["Not now", upd.cancel]]
		"room":
			title = "Not enough room on the disk"
			words = "The update needs %s MB free." % mb(maxi(0, upd._size - upd._part()) + upd.SPARE)
			buttons = [["Try again", upd.start], ["Not now", upd.cancel]]
	_links(buttons.size())
	if buttons.is_empty(): return
	if title != "":
		var back := ColorRect.new()
		back.color = Color(Look.INK, 0.78)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		menus.put(back, 0, 0, WIDE, 226, _box)
		var t := Look.label(title.to_upper(), 27, Look.TEXT, "bold")
		Look.shrink(t, WIDE - 56.0)
		menus.put(t, 28, 18, WIDE - 56.0, 38, _box)
	if bar:
		_bar = Bar.new()
		_bar.part = share()
		menus.put(_bar, 28, 72, WIDE - 56.0, 14, _box)
		for at in [[96.0, 18.0, Look.TEXT, 0], [96.0, 18.0, Look.TEXT, 2], [126.0, 18.0, Look.SOFT, 0]]:
			var l := Look.label("", at[1], at[2])
			l.horizontal_alignment = at[3]
			menus.put(l, 28, at[0], WIDE - 56.0, 26, _box)
			_words.append(l)
		_say()
	elif words != "":
		var l := Look.label(words, 18, Look.SOFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		menus.put(l, 28, 72, WIDE - 56.0, 80, _box)
	var x := WIDE - 16.0 if title == "" else 16.0
	for i in buttons.size():
		var w: float = SlantButton.wide(buttons[i][0], Look.px(23)) / Look.s + 4.0
		if title == "": x = WIDE - w
		menus.item("upd_%d" % i, "plain", {"text": buttons[i][0], "size": 23, "main": title == ""}, x, 164, w, 46, buttons[i][1], _box)
		x += w + 12
	_join(buttons.size())


## From every line of the menu, Right goes to the panel's first button; Left goes back to the line one came from.
func _lines() -> Array:
	return menus._parts.keys().filter(func(id: String) -> bool: return menus._parts[id] is BaseButton and not id.begins_with("upd_") and not id.begins_with("say_"))


func _links(n: int) -> void:
	for id in _lines(): menus._parts[id].focus_neighbor_right = NodePath(".")
	menus._hint_list = menus._hint_list.filter(func(h: Array) -> bool: return h[2] != "update")
	if n > 0: menus._hint_list.append(["Right", "D-pad right", "update"])
	menus._hints.queue_redraw()


func _join(n: int) -> void:
	for id in _lines(): menus.link(id, "right", "upd_0")
	if n > 1:
		menus.link("upd_0", "right", "upd_1")
		menus.link("upd_1", "left", "upd_0")
	var first: Control = menus._parts.upd_0
	menus.link("upd_0", "left", _lines()[0])
	first.focus_entered.connect(func() -> void:
		var from := String(menus._focus_of.get(menus.screen, ""))
		if from in _lines(): menus.link("upd_0", "left", from))
