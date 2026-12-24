extends Node
## Sam's phone (roadmap 1.5.0): texts and calls from the story cast, with a portrait (a coloured circle with
## initials, from data/story/cast.json), a notification ping, and a queue so nothing talks over anything else.
##
## INTEGRATION (main.gd, integration agent only)
##   1. At the top of main.gd, next to the other preloads:
##          const Phone = preload("res://scripts/phone.gd")
##      and a field:   var phone: Node = null
##   2. In _ready(), after Controls.setup() (main.gd:173, so a rebinding pass cannot erase the action this adds),
##      after Settings.setup_audio() (main.gd:172, so the "SFX" bus exists) and right after the director block
##      (see director.gd INTEGRATION step 2):
##          phone = Phone.new()
##          add_child(phone)
##          phone.setup(self)
##      setup() adds the input action "phone" if missing (P, gamepad D-pad right: the same defaults missions.gd
##      uses, so whichever module makes the action first, the keys agree), loads the cast, builds its own
##      CanvasLayer (layer 6) and a pre-made ping on the "SFX" bus (used only when game.audio, scripts/audio/audio_manager.gd, is missing: with it the ring is its looping ring tone and a text its text ping). It processes itself (_process); nothing
##      else needs calling each frame. It reads game.playing / game.director.active by name, nothing else.
##   2b. missions.gd ALSO reacts to the "phone" action (its own phone list, mission_ui.gd). Pick one:
##      either set `phone.toggle_with_action = false` (then the action only answers / advances calls here and
##      missions.gd keeps the open/close list), or leave missions' list closed. To show mission texts here too:
##          missions.phone_text.connect(phone.text)
##   3. Story code then calls:
##          phone.text("kit", "Meet me at the Esplanade.")
##          phone.phone_call("mags", ["Evening, lad.", {"who": "sam", "text": "Who is this?"}, "Egypt Bay."],
##                  func(): mission.advance())
##      (the brief's call(from, lines, on_end) is named phone_call: call() is Object's own vararg method and
##      phone.call("mags", ...) would try to run a method named "mags")
##      `from` is a cast id from cast.json (unknown ids show as the id with a grey portrait).
##      A call line is a String (spoken by the caller), {"who": id, "text": s} or [id, s].
##   4. Calls and toasts wait (and a ringing or running call pauses, with the phone hidden) while a story scene
##      plays, while game.playing is false (start menu), and while the tree is paused: the phone reads
##      game.director.active and game.playing if main has those fields; or set phone.hold = true/false yourself.
##   5. Optional: add ["phone", "Phone", [KEY_P], [JOY_BUTTON_DPAD_RIGHT], []] to controls.gd ACTIONS so it appears on the rebinding screen (not done here: that
##      file belongs to another agent). Phone texts are not subtitles; they always show. Call lines are shown on the
##      phone screen, which pops up for the call, so they show whatever the subtitles setting is.
##   No --test flag; headless logic test: tools/phone_director_test.gd.
##
## Cost: one small CanvasLayer, a fixed pool of rows; labels change only when something happens, never per frame.

const Settings = preload("res://scripts/settings.gd")

const CAST_PATH := "res://data/story/cast.json"
const ACTION := "phone"
const HISTORY_MAX := 40
const ROWS := 5
const TOAST_TIME := 3.5
const RING_EVERY := 1.1
## A call nobody answers is picked up by itself after this long, so a mission never waits forever.
const AUTO_ANSWER := 6.0
const LINE_MIN := 2.2
const LINE_PER_CHAR := 0.055
const LINE_MAX := 7.0
const GREY := Color(0.5, 0.5, 0.5)

signal texted(from: String, body: String)
signal call_started(from: String)
signal call_ended(from: String)

enum { IDLE, RINGING, TALKING }

var game: Node = null
var cast: Dictionary = {}
## Every text and finished call, newest last: {from, body, call}
var history: Array = []
var unread := 0
## Set true to hold calls and toasts (a story scene, a menu); texts still go into the history.
var hold := false
## False: the "phone" action only answers and advances calls (another module owns open/close).
var toggle_with_action := true
var is_open := false
var state := IDLE
var call_from := ""
var call_lines: Array = []
var call_end := Callable()
var line_i := 0
var line_left := 0.0
var ring_left := 0.0
var ring_total := 0.0
var toast_left := 0.0
var pings := 0               # how many pings played (for tests)
var _calls: Array = []       # waiting calls: [from, lines, on_end]
var _toasts: Array = []      # waiting notifications: [from, body]
var _popped := false         # the phone was opened by a call, close it after
var _close_left := 0.0
var _ui := false
var _was_held := false
var _paused := false
var _ping: AudioStreamPlayer
var _layer: CanvasLayer
var _toast: PanelContainer
var _toast_pic: Array        # [Panel, StyleBoxFlat, Label]
var _toast_name: Label
var _toast_body: Label
var _panel: PanelContainer
var _head: Label
var _rows: Array = []        # [HBoxContainer, portrait Array, name Label, body Label]
var _call_box: VBoxContainer
var _call_pic: Array
var _call_name: Label
var _call_state: Label
var _call_line: Label
var _badge: Label


## game may be null (headless tests); build_ui false skips every Control and sound.
func setup(g: Node, build_ui := true) -> void:
	game = g
	cast = load_cast()
	add_input()
	if build_ui:
		_build_ui()


static func load_cast() -> Dictionary:
	if not FileAccess.file_exists(CAST_PATH):
		push_warning("phone: no cast file at " + CAST_PATH)
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(CAST_PATH))
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("cast")) != TYPE_DICTIONARY:
		push_warning("phone: cast file unreadable")
		return {}
	return d.cast


static func add_input() -> void:
	if InputMap.has_action(ACTION):
		return
	InputMap.add_action(ACTION)
	# same defaults as missions.gd (D-pad down there is "mission_abandon", so never use it here)
	var k := InputEventKey.new()
	k.physical_keycode = KEY_P
	InputMap.action_add_event(ACTION, k)
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_DPAD_RIGHT
	InputMap.action_add_event(ACTION, b)


# ---------------- who is who ----------------

func display_name(id: String) -> String:
	var c: Dictionary = cast.get(id, {})
	return str(c.get("short", id.capitalize())) if not c.is_empty() else id.capitalize()


func initials(id: String) -> String:
	var c: Dictionary = cast.get(id, {})
	if c.has("initials"):
		return str(c.initials)
	var parts := id.replace("_", " ").strip_edges().split(" ", false)
	var s := ""
	for p in parts:
		s += p.left(1).to_upper()
	return s.left(2) if s != "" else "?"


func colour(id: String) -> Color:
	var c: Dictionary = cast.get(id, {})
	var h := str(c.get("colour", ""))
	return Color.html(h) if h != "" and Color.html_is_valid(h) else GREY


func number(id: String) -> String:
	return str(cast.get(id, {}).get("number", ""))


## How long a line stays up: long enough to read.
static func line_time(text: String) -> float:
	return clampf(LINE_MIN + LINE_PER_CHAR * text.length(), LINE_MIN, LINE_MAX)


## A call line as [speaker id, text].
func parse_line(line: Variant, caller: String) -> Array:
	if line is Dictionary:
		return [str(line.get("who", caller)), str(line.get("text", ""))]
	if line is Array and (line as Array).size() >= 2:
		return [str(line[0]), str(line[1])]
	return [caller, str(line)]


# ---------------- public API ----------------

## A text message: into the history at once, with a notification and a ping (held while a scene plays).
func text(from: String, body: String) -> void:
	_remember(from, body, false)
	unread += 1
	_toasts.append([from, body])
	texted.emit(from, body)
	_refresh()


## A phone call: rings, is answered (by the "phone" action or by itself after AUTO_ANSWER), plays its lines,
## then calls on_end. Calls queue one after another.
## Named phone_call, not call: call() is Object's own method, and phone.call("kit", ...) would try to run a
## method called "kit".
func phone_call(from: String, lines: Array = [], on_end: Callable = Callable()) -> void:
	_calls.append([from, lines, on_end])


## Open or close the phone (the "phone" action does this when no call is ringing or talking).
func toggle() -> void:
	set_open(not is_open)


func set_open(v: bool) -> void:
	is_open = v
	_popped = false
	if is_open:
		unread = 0
	_refresh()


## What the "phone" action does: answer a ringing call, skip to the next line of a call, or open/close.
func press() -> void:
	match state:
		RINGING:
			_answer()
		TALKING:
			_next_line()
		_:
			if toggle_with_action:
				toggle()


func busy() -> bool:
	return state != IDLE or not _calls.is_empty()


func pending_calls() -> int:
	return _calls.size()


func current_line() -> Array:
	if state != TALKING or line_i >= call_lines.size():
		return []
	return parse_line(call_lines[line_i], call_from)


# ---------------- time ----------------

func _process(dt: float) -> void:
	if InputMap.has_action(ACTION) and Input.is_action_just_pressed(ACTION) and not _held():
		press()
	tick(dt)


## Advance the phone by dt seconds (headless tests call this directly).
func tick(dt: float) -> void:
	var held := _held()
	if held != _was_held:
		_was_held = held
		_update_layer()
	_sync_ring(state == RINGING and not held)
	if held:
		return   # everything waits: queued calls, a ringing or running call, notifications, auto-close
	match state:
		IDLE:
			if not _calls.is_empty():
				_ring(_calls.pop_front())
		RINGING:
			ring_left -= dt
			ring_total += dt
			if ring_left <= 0.0:
				ring_left = RING_EVERY
				_play_ping(true)
			if ring_total >= AUTO_ANSWER:
				_answer()
		TALKING:
			line_left -= dt
			if line_left <= 0.0:
				_next_line()
	if _close_left > 0.0:
		_close_left -= dt
		if _close_left <= 0.0 and _popped and state == IDLE:
			if _calls.is_empty():
				is_open = false
			_popped = false
			_refresh()
	# notifications: one at a time, not over a call or a scene
	if toast_left > 0.0:
		toast_left -= dt
		if toast_left <= 0.0:
			_show_toast(false)
	elif state == IDLE and not _toasts.is_empty():
		var t: Array = _toasts.pop_front()
		toast_left = TOAST_TIME
		_play_ping()
		_set_toast(t[0], t[1])
		_show_toast(not is_open)


func _held() -> bool:
	if hold:
		return true
	if game != null and is_instance_valid(game):
		var pl = game.get(&"playing")
		if pl is bool and not pl:
			return true   # start menu: nothing pops up over it
		var d = game.get(&"director")
		if d is Node and is_instance_valid(d) and bool(d.get(&"active")):
			return true
	return false


func _update_layer() -> void:
	if _ui:
		_layer.visible = not _was_held and not _paused


func _notification(what: int) -> void:
	# the pause menu lives on main's CanvasLayer 1; never cover it
	if what == NOTIFICATION_PAUSED:
		_paused = true
		_update_layer()
	elif what == NOTIFICATION_UNPAUSED:
		_paused = false
		_update_layer()


func _ring(c: Array) -> void:
	call_from = c[0]
	call_lines = c[1]
	call_end = c[2]
	state = RINGING
	ring_left = 0.0
	ring_total = 0.0
	line_i = 0
	_popped = _popped or not is_open
	is_open = true
	_close_left = 0.0
	if toast_left > 0.0:
		toast_left = 0.0
		_show_toast(false)
	call_started.emit(call_from)
	_refresh()


func _answer() -> void:
	if state != RINGING:
		return
	state = TALKING
	line_i = -1
	_next_line()


func _next_line() -> void:
	line_i += 1
	if line_i >= call_lines.size():
		_hang_up()
		return
	var l := parse_line(call_lines[line_i], call_from)
	line_left = line_time(l[1])
	# a voiced line (scripts/voice_player.gd) keeps the phone on it until the voice has finished
	var v = game.get("voice") if game != null and is_instance_valid(game) else null
	if v != null and v.has_method("seconds_for"):
		line_left = maxf(line_left, v.seconds_for(l[0], l[1]) + 0.3)
	_refresh()


func _hang_up() -> void:
	var who := call_from
	var summary := "Call, %d line%s" % [call_lines.size(), "" if call_lines.size() == 1 else "s"]
	_remember(who, summary, true)
	var cb := call_end
	state = IDLE
	call_from = ""
	call_lines = []
	call_end = Callable()
	line_i = 0
	_close_left = 1.0
	_refresh()
	call_ended.emit(who)
	if cb.is_valid():
		cb.call()


func _remember(from: String, body: String, is_call: bool) -> void:
	history.append({"from": from, "body": body, "call": is_call})
	if history.size() > HISTORY_MAX:
		history.pop_front()


# ---------------- look ----------------

## ring: a ring-tone beat while RINGING (with the game's sound module that is one looping ring, _sync_ring),
## otherwise a text notification (the sound module's text ping, or this file's own two-tone ping).
func _play_ping(ring := false) -> void:
	pings += 1
	var a = _audio()
	if a != null:
		if not ring:
			a.text_ping()
		return
	if _ping != null and _ping.is_inside_tree():
		_ping.play()


## The game's sound module (scripts/audio/audio_manager.gd, main.gd `audio`), or null (tests, before set-up).
func _audio() -> Node:
	if game == null or not is_instance_valid(game):
		return null
	var a = game.get(&"audio")
	return a if a is Node and is_instance_valid(a) and a.has_method("phone_ring") else null


var _ring_on := false

## The sound module's ring-tone loop follows the RINGING state (stopped while held by a scene or the menu).
func _sync_ring(on: bool) -> void:
	if on == _ring_on:
		return
	_ring_on = on
	var a = _audio()
	if a != null:
		a.phone_ring(on)


## A two-tone ping made once at start-up (no sound file needed).
static func make_ping() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.22)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var f := 1318.5 if t < 0.09 else 1760.0
		var env := minf(1.0, t * 200.0) * clampf(1.0 - (fmod(t, 0.11) / 0.11), 0.0, 1.0)
		var v := int(sin(TAU * f * t) * env * 9000.0)
		data.encode_s16(i * 2, v)
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = false
	s.data = data
	return s


func _portrait(size: float) -> Array:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(size, size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = GREY
	sb.set_corner_radius_all(int(size * 0.5))
	sb.border_color = Color(1, 1, 1, 0.85)
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", int(size * 0.38))
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 4)
	p.add_child(l)
	return [p, sb, l]


func _set_portrait(pic: Array, id: String) -> void:
	(pic[1] as StyleBoxFlat).bg_color = colour(id)
	(pic[2] as Label).text = initials(id)


func _label(size: int, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _box_style(alpha: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.09, alpha)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(10)
	sb.border_color = Color(0.3, 0.32, 0.36)
	sb.set_border_width_all(2)
	return sb


func _build_ui() -> void:
	_ui = true
	_ping = AudioStreamPlayer.new()
	_ping.stream = make_ping()
	_ping.volume_db = -6.0
	_ping.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"
	add_child(_ping)
	_layer = CanvasLayer.new()
	_layer.layer = 6
	add_child(_layer)
	# notification, top right
	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", _box_style(0.88))
	_toast.anchor_left = 1.0
	_toast.anchor_right = 1.0
	_toast.offset_left = -380.0
	_toast.offset_right = -20.0
	_toast.offset_top = 20.0
	_toast.offset_bottom = 96.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	_toast.add_child(th)
	_toast_pic = _portrait(52.0)
	th.add_child(_toast_pic[0])
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(tv)
	_toast_name = _label(17, Color(1, 0.85, 0.5))
	tv.add_child(_toast_name)
	_toast_body = _label(15)
	_toast_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_body.max_lines_visible = 2
	_toast_body.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(_toast_body)
	_toast.visible = false
	_layer.add_child(_toast)
	# the phone itself, bottom right
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _box_style(0.94))
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -330.0
	_panel.offset_right = -24.0
	_panel.offset_top = -500.0
	_panel.offset_bottom = -24.0
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	_head = _label(15, Color(0.75, 0.78, 0.85))
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_head)
	for i in ROWS:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var pic := _portrait(40.0)
		h.add_child(pic[0])
		var rv := VBoxContainer.new()
		rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rv.add_theme_constant_override("separation", 0)
		h.add_child(rv)
		var nm := _label(15, Color(1, 0.85, 0.5))
		rv.add_child(nm)
		var bd := _label(14)
		bd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bd.max_lines_visible = 3
		bd.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		rv.add_child(bd)
		v.add_child(h)
		_rows.append([h, pic, nm, bd])
	_call_box = VBoxContainer.new()
	_call_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_call_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_call_box.add_theme_constant_override("separation", 10)
	v.add_child(_call_box)
	_call_pic = _portrait(110.0)
	var cc := CenterContainer.new()
	cc.add_child(_call_pic[0])
	_call_box.add_child(cc)
	_call_name = _label(24)
	_call_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_call_box.add_child(_call_name)
	_call_state = _label(15, Color(0.6, 0.85, 0.6))
	_call_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_call_box.add_child(_call_state)
	_call_line = _label(17)
	_call_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_call_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_call_line.custom_minimum_size = Vector2(270, 0)
	_call_box.add_child(_call_line)
	_panel.visible = false
	_layer.add_child(_panel)
	# unread badge, bottom right, while the phone is closed
	_badge = _label(16, Color.WHITE)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.8, 0.15, 0.15, 0.95)
	bs.set_corner_radius_all(12)
	bs.set_content_margin_all(6)
	_badge.add_theme_stylebox_override("normal", bs)
	_badge.anchor_left = 1.0
	_badge.anchor_right = 1.0
	_badge.anchor_top = 1.0
	_badge.anchor_bottom = 1.0
	_badge.offset_left = -302.0      # left of the speed and its "mph", right of the boost gauge (main.gd)
	_badge.offset_right = -176.0
	_badge.offset_top = -60.0
	_badge.offset_bottom = -24.0
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.visible = false
	_layer.add_child(_badge)
	_refresh()


func _set_toast(from: String, body: String) -> void:
	if not _ui:
		return
	_set_portrait(_toast_pic, from)
	_toast_name.text = display_name(from)
	_toast_body.text = body


func _show_toast(v: bool) -> void:
	if _ui:
		_toast.visible = v


## Redraw the phone; called only when something changed.
func _refresh() -> void:
	if not _ui:
		return
	_panel.visible = is_open
	_badge.visible = not is_open and unread > 0
	if _badge.visible:
		_badge.text = "%d new (%s)" % [unread, _key_name()]
	var in_call := state != IDLE
	_call_box.visible = in_call
	for r in _rows:
		(r[0] as Control).visible = false
	if in_call:
		_head.text = number(call_from) if number(call_from) != "" else "Withheld"
		_set_portrait(_call_pic, call_from)
		_call_name.text = display_name(call_from)
		if state == RINGING:
			_call_state.text = "Incoming call  [%s] answer" % _key_name()
			_call_line.text = ""
		else:
			var l := current_line()
			_call_state.text = "On the phone  [%s] next" % _key_name()
			if not l.is_empty():
				_call_line.text = "%s: %s" % [display_name(l[0]), l[1]] if l[0] != call_from else str(l[1])
		return
	_head.text = "Messages  [%s] close" % _key_name()
	var n := mini(ROWS, history.size())
	for i in n:
		var e: Dictionary = history[history.size() - 1 - i]
		var r: Array = _rows[i]
		(r[0] as Control).visible = true
		_set_portrait(r[1], e.from)
		(r[2] as Label).text = display_name(e.from)
		(r[3] as Label).text = ("[Call] " if e["call"] else "") + str(e.body)


func _key_name() -> String:
	if InputMap.has_action(ACTION):
		for ev in InputMap.action_get_events(ACTION):
			if ev is InputEventKey:
				return OS.get_keycode_string((ev as InputEventKey).physical_keycode)
	return ACTION
