extends CanvasLayer
## Medway Drive's menus, "Night drive" (docs/PLAN_2_2_OPEN_WORLD.md section 13): start, car, place, story, settings,
## credits and pause in one look over the game's own Rochester after dark.
##
## main.gd makes it (_setup_ui), calls open_start() from _show_menu() and open_pause() from _pause(), and keeps two empty
## controls, start_sign (main's `menu`) and pause_sign (`pause_menu`): each is visible exactly while its menu is up, and
## hiding it from outside puts the menu away. Games are started, continued, saved and left through main's own functions.
##
## Screens are built from plain sizes for a 1600 x 900 window (put()) and built again when the window changes size.
## One thing always has the focus: the mouse gives it by pointing, keys and gamepad by moving; _process() puts it back
## if it is ever lost. Esc and B go back one step.

const Look = preload("res://scripts/menu_look.gd")
const Item = preload("res://scripts/menu_item.gd")
const SlantButton = preload("res://scripts/slant_button.gd")
const View = preload("res://scripts/menu_view.gd")
const Showroom = preload("res://scripts/menu_showroom.gd")
const Cars = preload("res://scripts/menu_cars.gd")
const Rows = preload("res://scripts/menu_settings.gd")
const RandomPlace = preload("res://scripts/random_place.gd")
const Settings = preload("res://scripts/settings.gd")
const Controls = preload("res://scripts/controls.gd")
const SaveGame = preload("res://scripts/savegame.gd")

const LEFT := 96.0               # where the words start
const STILL := "res://assets/menu/night.jpg"
const PLACES := "res://assets/menu/places/"
const LOGO := "res://assets/ui/logo.png"
const KEEP_S := 15.0             # seconds to keep a display change

signal screen_shown(name: String)

var game: Node = null
var updates: Node = null         # scripts/update_ui.gd: its panel stands on the start and the pause page
var start_sign := Control.new()
var pause_sign := Control.new()
var mode := ""                   # "start", "pause" or "" while playing
var version := "Version " + str(ProjectSettings.get_setting("application/config/version", ""))
var screen := ""                 # "" while playing
var view: Node3D
var showroom: SubViewport = null  # made when the car screen opens, gone when play starts
var stack: Array[String] = []
var root: Control
var page: Control                # what this screen put up
var dialog_box: Control = null
var dialog := {}                 # {title, text, buttons: [[text, Callable], ...], back: Callable, until: ms}
var back_still: TextureRect
var back_room: TextureRect
var back_shade: TextureRect
var back_dim: ColorRect
var toast_lbl: Label
var _stick := Vector2.ZERO       # the left stick, read as four directions
var _held := -1                  # the D-pad button (or the stick, as one) being held down
var _held_t := 0.0               # seconds until it counts again
var _stick_wait := false         # the stick was already over when the menu came up: let go first
var by_pad := false              # the last input came from a gamepad: the hints name its buttons
var rebinding := ""
var _over := {}                  # sticks and triggers that were already pushed when a new button was asked for
var _focus_of := {}              # screen -> name of what had the focus
var _dw := 1600.0                # the window's size in 1600 x 900 units
var _dh := 900.0
var _size := Vector2i.ZERO
var _style := "civic"
var _paint := 0
var _tab := 0
var _hints: Control
var _hint_list: Array = []
var _played := true              # something may have changed since the last save: leaving asks first
var _press: InputEvent = null    # the last key or button that went down, and in which frame
var _press_f := -1
var _turned_ms := -10000         # when a click last changed the screen, and where the mouse was: see _twice()
var _turned_at := Vector2.INF
var _held_ticks := -1            # the game stands still until these two frames are over: see _use_up()
var _held_frame := -1
var _lent: Array = []            # [key, action, event]: keys taken out of the game's hands until they are let go
var _quality := -1
var _toast_t := 0.0
var _parts := {}                 # controls of this screen by name
var _live_frames := 0            # drawn with the town behind the still picture, before the picture fades
var _slow := 0.0                 # seconds the live town has been too much for this computer
var _keep_still := false         # ... for too long: the still picture stays, until the start menu is opened again


func _init() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 10
	for c in [start_sign, pause_sign]:
		c.visible = false
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		c.visibility_changed.connect(_sign_changed)


func setup(g: Node) -> void:
	game = g
	_style = String(Settings.get_value("car", "style"))
	if not _style in Cars.styles(): _style = "civic"
	_paint = clampi(int(Settings.get_value("car", "paint")), 0, game.PAINTS.size() - 1)
	_use_car()
	view = View.new()
	view.process_mode = Node.PROCESS_MODE_ALWAYS
	game.add_child(view)
	view.setup(game)
	_build_backs()
	get_viewport().size_changed.connect(_resized)
	_measure()
	Rows.apply(game)
	_quality = game.quality
	apply_still()
	open_start()


# ---------- opening and closing ----------

func _sign_changed() -> void:
	if (mode == "start" and not start_sign.visible) or (mode == "pause" and not pause_sign.visible): _shut()


func open_start() -> void:
	if mode == "pause": _shut()
	mode = "start"
	start_sign.visible = true
	stack.clear()
	if back_still.texture == null: back_still.texture = picture(STILL)
	back_still.modulate.a = 1.0
	_live_frames = 0
	_slow = 0.0
	_keep_still = false
	view.open()
	show_screen("start", false)


func open_pause() -> void:
	mode = "pause"
	pause_sign.visible = true
	stack.clear()
	_focus_of.erase("pause")         # however the last one was left, a new one begins on Resume
	_hide_gauges()
	show_screen("pause", false)


## While paused only the town shows behind the words: every other layer of the screen (speed, map, money, markers) is
## put away, and put back as it was when the game goes on. The colours for colour blindness lie over the menu too and stay.
var _hidden: Array[CanvasLayer] = []

func _hide_gauges() -> void:
	_hidden.clear()
	for c in game.find_children("", "CanvasLayer", true, false):
		if game.play_settings != null and game.play_settings.is_ancestor_of(c): continue
		if c != self and not is_ancestor_of(c) and (c as CanvasLayer).visible:
			(c as CanvasLayer).visible = false
			_hidden.append(c)


func _show_gauges() -> void:
	for c in _hidden:
		if is_instance_valid(c): c.visible = true
	_hidden.clear()


## Off the screen: the game goes on (or a game begins, and what only the start menu needs is let go).
func _shut() -> void:
	_turned()
	_keep_focus_name()
	var was := mode
	mode = ""
	screen = ""
	dialog = {}
	stack.clear()
	_clear_page()
	_show_gauges()
	get_viewport().disable_3d = false
	root.visible = false
	if was == "start":
		if view.active:
			view.close()
			game._apply_quality()
			Rows.apply(game)
		back_still.texture = null
		if showroom != null:
			back_room.texture = null
			showroom.leave()
			showroom = null
			Showroom.small.clear()
	start_sign.visible = false
	pause_sign.visible = false


func say_version(t: String) -> void:
	version = t
	if screen == "start" and _parts.has("version"): _parts.version.text = t


func _open_room() -> void:
	if showroom == null:
		showroom = Showroom.new()
		showroom.game = game
		showroom.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(showroom)
		showroom.turning = not view.still
		back_room.texture = showroom.get_texture()
		showroom.picture_made.connect(func(k: String, t: Texture2D) -> void:
			if _parts.has("thumb_" + k): _parts["thumb_" + k].set_d("pic", t))
	showroom.open(_room_px())


## The showroom is drawn in the window's own pixels: with larger text (settings) the menu counts in fewer of them.
func _room_px() -> Vector2i:
	return Vector2i(Vector2(_size) * get_window().content_scale_factor)


func play_hour() -> float:
	return view.kept_hour if view.active else float(game.daynight.hour)


func set_play_hour(h: float) -> void:
	view.kept_hour = h
	if not view.active:
		game.daynight.set_hour(h)
		_played = true


func apply_still() -> void:
	var still := bool(Settings.read("gameplay", "still_menu", false))
	view.still = still
	if showroom != null: showroom.turning = not still


# ---------- the pictures behind ----------

func _build_backs() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.focus_mode = Control.FOCUS_NONE
	add_child(root)
	var full := func(c: Control) -> void:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(c)
	back_still = TextureRect.new()
	back_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back_still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	full.call(back_still)
	back_room = TextureRect.new()
	back_room.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	full.call(back_room)
	back_dim = ColorRect.new()
	full.call(back_dim)
	back_shade = TextureRect.new()
	back_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	full.call(back_shade)
	var foot := TextureRect.new()
	foot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	foot.texture = Look.foot()
	full.call(foot)


## A picture of the game's own: the imported one, or straight from the file in a copy that has not been imported.
static func picture(path: String) -> Texture2D:
	if ResourceLoader.exists(path): return load(path)
	var f := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(f): return null
	var im := Image.load_from_file(f)
	return ImageTexture.create_from_image(im) if im != null else null


func _measure() -> void:
	_size = Vector2i(get_viewport().get_visible_rect().size)
	Look.s = maxf(minf(_size.x / 1600.0, _size.y / 900.0), 0.3)
	_dw = _size.x / Look.s
	_dh = _size.y / Look.s


func _resized() -> void:
	var now := Vector2i(get_viewport().get_visible_rect().size)
	if now == _size: return
	_measure()
	if screen == "": return
	_keep_focus_name()
	_draw_screen()
	if screen == "car": showroom.size = _room_px()


# ---------- building a screen ----------

func show_screen(name: String, push := true) -> void:
	_give_back_keys()                     # the settings read them
	_turned()
	_keep_focus_name()
	if push and screen != "": stack.append(screen)
	if push: _focus_of.erase(name)        # opened anew it starts at the top; stepped back to, where it was left
	if screen == "":
		_held = -1
		_stick = Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
		_stick_wait = _stick.length() > 0.4
	screen = name
	root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_draw_screen()
	screen_shown.emit(name)


func back() -> void:
	if not dialog.is_empty():
		var f: Callable = dialog.back
		close_dialog()
		f.call()
		return
	_sound("back")
	if screen == "settings" and focused() != null and focused().kind == "row":
		_parts["tab_%d" % _tab].grab_focus()
		return
	if screen == "settings": Settings.cfg().save(Settings.PATH)
	if stack.is_empty():
		if screen == "pause": resume()
		return
	_leave(screen)
	var to: String = stack.pop_back()
	show_screen(to, false)


func _leave(from: String) -> void:
	if from == "car": _use_car()


func _clear_page() -> void:
	_parts.clear()
	if page != null:
		root.remove_child(page)
		page.queue_free()
		page = null
	dialog_box = null


func _draw_screen() -> void:
	_clear_page()
	rebinding = ""
	page = Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(page)
	var room := screen == "car"
	back_room.visible = room
	_town_drawn()
	view.wanted = not screen in ["car", "place", "flying"]
	if room: _open_room()
	elif showroom != null: showroom.close()
	var shades := {"start": [0.80, 0.52, 0.0, 0.0], "car": [0.72, 0.35, 0.0, 0.0], "place": [0.86, 0.72, 0.62, 0.32], "flying": [0.86, 0.72, 0.62, 0.32], "settings": [0.84, 0.76, 0.72, 0.42],
		"story": [0.86, 0.72, 0.5, 0.3], "credits": [0.86, 0.8, 0.78, 0.45], "pause": [0.92, 0.78, 0.06, 0.2]}
	var sh: Array = shades[screen]
	back_shade.texture = Look.shade(sh[0], sh[1], sh[2])
	back_dim.color = Color(Look.INK, sh[3])
	_hints = Control.new()
	put(_hints, LEFT, _dh - 62, _dw - LEFT * 2.0, 28)
	_hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hints.draw.connect(_draw_hints)
	call("_page_" + screen)
	toast_lbl = Look.label("", 20, Look.ACCENT)
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	put(toast_lbl, _dw - LEFT - 900, 40, 900, 30)
	if not dialog.is_empty(): _draw_dialog()
	else: _give_focus()


## The same screen again, after something that changes how it is drawn (settings: Larger text).
func redraw() -> void:
	if screen == "": return
	_measure()
	_keep_focus_name()
	_draw_screen()


## Place a control in 1600 x 900 units.
func put(c: Control, x: float, y: float, w: float, h: float, into: Control = null) -> Control:
	c.position = Vector2(Look.px(x), Look.px(y))
	c.size = Vector2(Look.px(w), Look.px(h))
	c.custom_minimum_size = c.size if into is Container else Vector2.ZERO
	(into if into != null else page).add_child(c)
	return c


func item(id: String, kind: String, data: Dictionary, x: float, y: float, w: float, h: float, act: Callable, into: Control = null) -> Item:
	var b: Item = Item.new(kind, data)
	b.name = id
	# every way out of a thing is said (chain(), link()); nothing is left to the engine's own search by position
	for side in ["left", "top", "right", "bottom"]: b.set("focus_neighbor_" + side, NodePath("."))
	put(b, x, y, w, h, into)
	b.pressed.connect(func() -> void:
		if act.is_valid():
			if kind != "row": _sound("click")
			act.call())
	b.focus_entered.connect(func() -> void: _sound("select") if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else null)
	_parts[id] = b
	return b


func text(t: String, x: float, y: float, w: float, size: float, col := Look.TEXT, kind := "text", wrap := false) -> Label:
	var l := Look.label(t, size, col, kind)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	elif Look.text_k > 1.0: Look.shrink(l, w)
	put(l, x, y, w, size * 1.4)
	return l


func line(x: float, y: float, w: float, col := Look.LINE, thick := 1.0) -> void:
	var r := ColorRect.new()
	r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	put(r, x, y, w, thick)


func heading(t: String, x := LEFT, y := 84.0, w := 560.0) -> void:
	Look.shrink(text(t.to_upper(), x - 2, y, w, 52, Look.TEXT, "bold"), w)      # capitals are wide: never past their place
	line(x, y + 78, 96, Color("#ffc62e"), 5)


## The way back for the mouse (Esc and B do the same), at the foot of every screen where a list has the top.
func way_back() -> void:
	item("done", "line", {"text": "Back", "size": 30}, LEFT, _dh - 126, 300, 48, back)


## Down a list, round at the ends; left and right stay put unless told otherwise.
func chain(ids: Array, across := false) -> void:
	for i in ids.size():
		var a: Control = _parts[ids[i]]
		var prev: NodePath = a.get_path_to(_parts[ids[(i - 1 + ids.size()) % ids.size()]])
		var next: NodePath = a.get_path_to(_parts[ids[(i + 1) % ids.size()]])
		var here := NodePath(".")
		a.focus_neighbor_top = here if across else prev
		a.focus_neighbor_bottom = here if across else next
		a.focus_neighbor_left = prev if across else here
		a.focus_neighbor_right = next if across else here
		a.focus_previous = prev
		a.focus_next = next


func link(from: String, side: String, to: String) -> void:
	var a: Control = _parts[from]
	a.set("focus_neighbor_" + side, a.get_path_to(_parts[to]))


# ---------- focus ----------

func focused() -> Item:
	var f := get_viewport().gui_get_focus_owner()
	return f as Item if f is Item and root.is_ancestor_of(f) else null


func _keep_focus_name() -> void:
	var f := focused()
	if f != null and screen != "" and dialog.is_empty(): _focus_of[screen] = String(f.name)


func _give_focus() -> void:
	var want := String(_focus_of.get(screen, ""))
	if not dialog.is_empty():
		var bs: Array = dialog.buttons
		_parts["say_%d" % int(dialog.get("first", bs.size() - 1))].grab_focus()
		return
	if _parts.has(want) and not _parts[want].disabled:
		_parts[want].grab_focus()
		return
	for id in _parts:
		if _parts[id] is Item and not _parts[id].disabled and _parts[id].is_visible_in_tree():
			_parts[id].grab_focus()
			return


func _sound(kind: String) -> void:
	game._ui_sound(kind)


# ---------- input ----------

func _input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and (e is InputEventKey or e is InputEventMouseButton or (e is InputEventJoypadButton and e.device != OWN)):
		var again := _twice(e)
		_press = e
		_press_f = Engine.get_process_frames()
		if again:
			_turned_ms = Time.get_ticks_msec()
			if screen == "": _use_up()
			else: get_viewport().set_input_as_handled()
			return
		_turned_ms = -10000               # any other press in between: the next click is a new one
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5): _hint_kind(true)
	elif e is InputEventKey or e is InputEventMouseButton: _hint_kind(false)
	if screen == "": return
	if rebinding != "" and e is InputEventMouseButton and e.pressed and not e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		_keep_input()                     # a click anywhere ends the waiting for a key, and then does what it does
	if rebinding != "" and _take_pad(e):
		get_viewport().set_input_as_handled()
		return
	if e is InputEventJoypadMotion:
		_read_stick(e)
		get_viewport().set_input_as_handled()
		return
	if e is InputEventJoypadButton and e.device != OWN and e.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		_held = e.button_index if e.pressed else -1
		_held_t = 0.45
	if rebinding != "":
		if e is InputEventKey and e.pressed and not e.echo:
			_take_key(e.physical_keycode if e.physical_keycode != 0 else e.keycode)
			get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if screen == "pause" and dialog.is_empty() and e.is_action_pressed("pause"): resume()
		else: back()
		return
	if screen == "settings" and dialog.is_empty() and e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_open_tab(posmod(_tab + (1 if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), Rows.TABS.size()))
		get_viewport().set_input_as_handled()
	if screen == "credits" and dialog.is_empty() and _parts.has("scroll"):
		var bar: VScrollBar = (_parts.scroll as RichTextLabel).get_v_scroll_bar()
		if e.is_action_pressed("ui_down", true): bar.value += Look.px(70)
		elif e.is_action_pressed("ui_up", true): bar.value -= Look.px(70)
	if screen == "car" and dialog.is_empty() and focused() != null and focused().kind == "thumb":
		for step in [["ui_left", -1], ["ui_right", 1]]:
			if e.is_action_pressed(step[0], true):
				_next_car(step[1])
				get_viewport().set_input_as_handled()
				return
	if screen == "car" and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_next_car(1 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		get_viewport().set_input_as_handled()


# ---------- one press, one thing ----------

const DOUBLE_MS := 500           # two clicks in this time are a double click

## Called whenever the screen changes: was it a click that did it?
func _turned() -> void:
	if _press is InputEventMouseButton and _press_f == Engine.get_process_frames():
		_turned_ms = Time.get_ticks_msec()
		_turned_at = (_press as InputEventMouseButton).position


## The second half of a double click whose first half has changed the screen: it was meant for what stood there before.
## Once the game is on, only what the system itself calls a double click counts: a quick shot is a shot.
func _twice(e: InputEvent) -> bool:
	var b := e as InputEventMouseButton
	return b != null and b.button_index == MOUSE_BUTTON_LEFT and Time.get_ticks_msec() - _turned_ms < DOUBLE_MS and (b.double_click or (screen != "" and b.position.distance_to(_turned_at) < Look.px(8)))


## The press that goes on with the game has done its work in the menu. The game would see it too (Resume by mouse fired the
## gun, Space and A jumped): it is let go for every action, and the game stands still for the one tick in which it still
## counts as just pressed. A key that is held on also repeats itself, so it is taken out of the actions until it is let go.
func _use_up() -> void:
	if _press == null or _press_f != Engine.get_process_frames(): return
	var seen := false
	for a in InputMap.get_actions():
		if String(a).begins_with("ui_") or not InputMap.event_is_action(_press, a): continue
		if not (Input.is_action_pressed(a) or Input.is_action_just_pressed(a)): continue
		seen = true
		Input.action_release(a)
		if _press is InputEventKey:
			for ev in InputMap.action_get_events(a):
				if ev is InputEventKey and ev.is_match(_press, false):
					InputMap.action_erase_event(a, ev)
					_lent.append([_press, a, ev])
	if not seen or mode != "" or not game.playing: return
	_held_ticks = Engine.get_physics_frames()
	_held_frame = Engine.get_process_frames()
	get_tree().paused = true


func _let_go() -> void:
	if _held_ticks >= 0 and Engine.get_physics_frames() > _held_ticks and Engine.get_process_frames() > _held_frame:
		_held_ticks = -1
		if mode == "": get_tree().paused = false
	if not _lent.is_empty():
		var k: InputEventKey = _lent[0][0]
		if not (Input.is_physical_key_pressed(k.physical_keycode) if k.physical_keycode != 0 else Input.is_key_pressed(k.keycode)): _give_back_keys()


func _give_back_keys() -> void:
	for l in _lent:
		if InputMap.has_action(l[1]): InputMap.action_add_event(l[1], l[2])
	_lent.clear()


## A stick sends an event for every small movement; the engine would take each as a new step. Here one push is one step,
## and holding it (or the D-pad) goes on after a moment.
const OWN := 77                  # the device number on the steps made here

func _read_stick(e: InputEventJoypadMotion) -> void:
	if e.axis == JOY_AXIS_LEFT_X: _stick.x = e.axis_value
	elif e.axis == JOY_AXIS_LEFT_Y: _stick.y = e.axis_value
	else: return
	var far := maxf(absf(_stick.x), absf(_stick.y))
	if far < 0.4:
		_stick_wait = false
		_held = -1
	elif far > 0.6 and not _stick_wait:
		var to := (JOY_BUTTON_DPAD_RIGHT if _stick.x > 0.0 else JOY_BUTTON_DPAD_LEFT) if absf(_stick.x) > absf(_stick.y) else (JOY_BUTTON_DPAD_DOWN if _stick.y > 0.0 else JOY_BUTTON_DPAD_UP)
		if to == _held: return
		_held = to
		_held_t = 0.45
		_step_pad.call_deferred(to)


func _step_pad(button: int) -> void:
	for down in [true, false]:
		var s := InputEventJoypadButton.new()
		s.device = OWN
		s.button_index = button
		s.pressed = down
		if screen != "": get_viewport().push_input(s)


## While a menu is up, nothing the menu did not use may reach the game (main.gd reads keys in _unhandled_input).
func _unhandled_input(e: InputEvent) -> void:
	if screen != "" and (e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion):
		get_viewport().set_input_as_handled()


func _hint_kind(pad: bool) -> void:
	if by_pad == pad: return
	by_pad = pad
	if _hints != null and is_instance_valid(_hints): _hints.queue_redraw()


## The town is not drawn while nothing of it can be seen: behind the showroom, and behind the still picture until it is built.
## Once that picture has begun to fade the town stays, also while one more house is made: there is nothing else to see.
func _town_drawn() -> void:
	get_viewport().disable_3d = screen == "car" or (mode == "start" and back_still.modulate.a >= 1.0 and (not view.ready_now or _keep_still))


func hints(list: Array) -> void:
	_hint_list = list


## The keys that work here, in the words of whatever was used last: [keyboard, gamepad, what it does].
func _draw_hints() -> void:
	var x := 0.0
	var f := Look.font()
	var fs := Look.px(16 * Look.text_k)
	var y := Look.px(20)
	for h in _hint_list:
		var k := String(h[1] if by_pad else h[0])
		if k == "": continue
		var w := f.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_hints.draw_string(f, Vector2(x, y), k, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Look.ACCENT)
		x += w + Look.px(9)
		_hints.draw_string(f, Vector2(x, y), String(h[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Look.SOFT)
		x += f.get_string_size(String(h[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + Look.px(34)


func _process(dt: float) -> void:
	_let_go()
	if mode == "" and game.playing and not game.waiting_spawn and not get_tree().paused: _played = true
	if game.quality != _quality:       # the preset changed (F while playing): the player's own choices go back over it
		_quality = game.quality
		Rows.apply(game)
	if screen == "": return
	# the still picture until the town is built and has been drawn a few times behind it, then the live one
	_town_drawn()
	if mode == "start" and view.ready_now and screen != "car" and not _keep_still:
		_live_frames += 1
		# (a limit is not a slow computer, and neither is one that has another window in front)
		if not game.play_settings.limits.background: _slow = _slow + dt if dt > 1.0 / Rows.PlaySettings.FrameLimit.too_few(24.0) else maxf(0.0, _slow - dt)
		_keep_still = _slow > 5.0
	if _live_frames > 12: back_still.modulate.a = move_toward(back_still.modulate.a, 1.0 if _keep_still else 0.0, minf(dt, 0.05) * 0.7)
	back_still.visible = mode == "start" and back_still.modulate.a > 0.0 and screen != "car"
	if _held >= 0 and rebinding == "":
		_held_t -= dt
		if _held_t <= 0.0:
			_held_t = 0.13
			_step_pad(_held)
	_keep_focus_name()          # so that a lost focus comes back to where it was, not to where the screen began
	if focused() == null and rebinding == "" and _parts.size() > 0: _give_focus()
	if _toast_t > 0.0:
		_toast_t -= dt
		toast_lbl.modulate.a = clampf(_toast_t, 0.0, 1.0)
	if dialog.has("until"):
		var left := int(ceil((int(dialog.until) - Time.get_ticks_msec()) / 1000.0))
		if left <= 0: back()
		elif _parts.has("dialog_text"): _parts.dialog_text.text = String(dialog.text) % left


func toast(t: String) -> void:
	toast_lbl.text = t
	toast_lbl.modulate.a = 1.0
	_toast_t = 5.0


# ---------- start ----------

func _page_start() -> void:
	var mark := TextureRect.new()
	mark.texture = picture(LOGO)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	put(mark, LEFT - 40, 14, 521, 320)
	var y := 346.0
	var ids := []
	if SaveGame.has_save():
		var d := SaveGame.load_data()
		if not d.is_empty():
			var h := float(d.hour)
			item("continue", "line", {"text": "Continue", "under": "%s   %02d:%02d   %s" % [d.place.name, int(h), int(fmod(h, 1.0) * 60.0), money(int(d.money))]}, LEFT, y, 520, 86, continue_game)
			ids.append("continue")
			y += 100
	for it in [["free", "Free roam", func() -> void: show_screen("car")], ["story", "Story", func() -> void: show_screen("story")], ["settings", "Settings", func() -> void: show_screen("settings")],
			["credits", "Credits", func() -> void: show_screen("credits")], ["exit", "Exit game", exit_game]]:
		item(it[0], "line", {"text": it[1]}, LEFT, y, 520, 57, it[2])
		ids.append(it[0])
		y += 66
	chain(ids)
	hints([["Up, Down", "D-pad", "choose"], ["Enter", "A", "select"]])
	var right := 620.0
	var v := text("", _dw - LEFT - right, _dh - 126, right, 15, Look.SOFT)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.text = version
	_parts["version"] = v
	var m := text("Map data © OpenStreetMap contributors, ODbL. Contains Environment Agency information © Environment Agency and/or database right, and OS data © Crown copyright and database right 2026 (Open Government Licence).",
		_dw - LEFT - right, _dh - 98, right, 14, Look.SOFT, "text", true)
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	m.size.y = Look.px(64)
	if updates != null: updates.on_page()


static func money(n: int) -> String:
	var t := str(absi(n))
	var out := ""
	while t.length() > 3:
		out = "," + t.right(3) + out
		t = t.left(t.length() - 3)
	return ("-" if n < 0 else "") + "£" + t + out


func continue_game() -> void:
	if SaveGame.load_data().is_empty():
		toast("That save can't be read")
		return
	saved()
	_shut()
	game._continue_game()
	_use_up()


# ---------- car ----------

const SHOWN := 7               # car pictures in the row at once
const GO_W := 350.0            # kept free at the row's right end for its arrow and "Choose a place"
const THUMB_W := 144.0
const NAME_W := 760.0          # the car's name takes no more: capitals are wide
var _first := 0                # the first one in the row

func _page_car() -> void:
	text("Choose your car", LEFT, 78, 460, 20, Look.SOFT)
	_parts["car_name"] = text("", LEFT - 3, 104, NAME_W, 60, Look.TEXT, "bold")
	_parts["car_class"] = text("", LEFT, 188, 460, 20, Look.ACCENT)
	var bars := Control.new()
	put(bars, LEFT, 246, 348, 270)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.draw.connect(_draw_bars.bind(bars))
	_parts["bars"] = bars
	_parts["paint_name"] = text("", LEFT, 534, 400, 18, Look.SOFT)
	var paints := []
	for i in game.PAINTS.size():
		var id := "paint_%d" % i
		var sw := item(id, "swatch", {"colour": _swatch(i)}, LEFT - 6 + i * 40, 566, 38, 38, func() -> void: _choose_paint(i))
		sw.focus_entered.connect(func() -> void: _choose_paint(i))
		paints.append(id)
	chain(paints, true)
	var styles := Cars.styles()
	for k in styles:
		var id := "thumb_" + String(k)
		var th := item(id, "thumb", {"pic": Showroom.small.get(k)}, 0, 682, THUMB_W, 81, func() -> void:
			if not _parts["thumb_" + String(k)].by_mouse: _car_done())      # a click chooses the car; Enter and A go on with it
		th.focus_entered.connect(func() -> void: _choose_car(k))
	for way in [-1, 1]:
		var a := item("arrow_%d" % way, "plain", {"text": "‹" if way < 0 else "›", "size": 34, "bare": true}, LEFT - 52 if way < 0 else _dw - LEFT - GO_W + 8, 698, 46, 48, func() -> void: _next_car(way))
		a.focus_mode = Control.FOCUS_NONE
	_parts["count"] = text("", _dw - LEFT - GO_W - 300, 772, 300, 16, Look.SOFT)
	_parts.count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var random := bool(Settings.read("gameplay", "random_start", false))
	way_back()
	item("next", "plain", {"text": "Drive" if random else "Choose a place", "size": 31, "main": true}, _dw - LEFT - 282, 692, 282, 60, _car_done)
	link("next", "left", paints[-1])
	link(paints[-1], "right", "next")
	link("next", "right", "next")
	link("done", "right", "next")
	hints([["Left, Right", "D-pad", "change car"], ["Up", "D-pad up", "colour"], ["Enter", "A", "choose a place" if not random else "drive"], ["Esc", "B", "back"]])
	_show_choice()
	showroom.pictures(styles)
	if not _focus_of.has("car") or String(_focus_of.car).begins_with("thumb"): _focus_of["car"] = "thumb_" + _style


func _swatch(i: int) -> Color:
	var hex := String(game.PAINTS[i][1])
	return Color.html(hex if hex != "" else String(CarModel.spec(_style).colour))


func _choose_car(k: String) -> void:
	if k == _style: return
	_style = k
	_show_choice()


func _choose_paint(i: int) -> void:
	if i == _paint: return
	_paint = i
	_show_choice()


func _next_car(way: int) -> void:
	var st := Cars.styles()
	_choose_car(st[posmod(st.find(_style) + way, st.size())])
	_parts["thumb_" + _style].grab_focus()


## Everything on the car screen that follows the chosen car and colour.
func _show_choice() -> void:
	var st := Cars.styles()
	var at := st.find(_style)
	var called := Cars.name_of(_style).to_upper()
	_parts.car_name.text = called
	_parts.car_name.add_theme_font_size_override("font_size", Look.text_px(Look.fit(called, 60, "bold", Look.px(NAME_W))))
	_parts.car_class.text = Cars.class_of(_style)
	_parts.paint_name.text = "Colour   " + (String(game.PAINTS[_paint][0]))
	_parts.count.text = "%d of %d" % [at + 1, st.size()]
	_parts.bars.queue_redraw()
	for i in game.PAINTS.size():
		var sw: Item = _parts["paint_%d" % i]
		sw.marked = i == _paint
		sw.d.colour = _swatch(i)
		sw.queue_redraw()
		sw.focus_neighbor_bottom = sw.get_path_to(_parts["thumb_" + _style])
	_parts.next.focus_neighbor_bottom = _parts.next.get_path_to(_parts["thumb_" + _style])
	_parts.done.focus_neighbor_top = _parts.done.get_path_to(_parts["thumb_" + _style])
	_first = clampi(clampi(_first, at - SHOWN + 2, at - 1), 0, st.size() - SHOWN)
	var gap := (_dw - LEFT * 2.0 - GO_W - THUMB_W * SHOWN) / (SHOWN - 1)
	for i in st.size():
		var th: Item = _parts["thumb_" + String(st[i])]
		th.visible = i >= _first and i < _first + SHOWN
		th.marked = i == at
		th.position.x = Look.px(LEFT + (i - _first) * (THUMB_W + gap))
		th.focus_neighbor_top = th.get_path_to(_parts["paint_%d" % _paint])
		th.focus_neighbor_bottom = th.get_path_to(_parts.done)
		th.queue_redraw()
	showroom.show_car(_style, _colour(), game.car.mods)


func _colour() -> Color:
	var hex := String(game.PAINTS[_paint][1])
	return Color(-1, 0, 0) if hex == "" else Color.html(hex).srgb_to_linear()


func _draw_bars(c: Control) -> void:
	var f := Look.font()
	var y := 0.0
	for b in Cars.bars(_style):
		var fs := Look.px(18)
		c.draw_string(f, Vector2(0, Look.px(y + 18)), b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Look.SOFT)
		var w := f.get_string_size(b[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		c.draw_string(f, Vector2(c.size.x - w, Look.px(y + 18)), b[2], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Look.TEXT)
		c.draw_rect(Rect2(0, Look.px(y + 32), c.size.x, Look.px(3)), Color(1, 0.96, 0.9, 0.14))
		c.draw_rect(Rect2(0, Look.px(y + 32), c.size.x * clampf(b[1], 0.02, 1.0), Look.px(3)), Look.ACCENT)
		y += 66


## The chosen car becomes the player's: main.gd's own picker did the same.
func _use_car() -> void:
	Settings.set_value("car", "style", _style)
	Settings.set_value("car", "paint", _paint)
	if game.car.style == _style and game.car.paint == _colour(): return
	var keep = game.car.mods          # set_style() makes the car standard; free roam's parts go over to the new one
	game.hold_cars()
	game.car.set_style(_style, _colour())
	if keep != null: game.car.set_mods(keep)
	game.free_cars()


func _car_done() -> void:
	_use_car()
	if bool(Settings.read("gameplay", "random_start", false)): start_random()
	else: show_screen("place")


# ---------- place ----------

func _page_place() -> void:
	heading("Where to?", LEFT, 84, 340)
	_parts["place_name"] = text("", LEFT, 208, 330, 27, Look.TEXT, "light")
	_parts["place_area"] = text("", LEFT, 248, 330, 19, Look.ACCENT)
	var map := Control.new()
	put(map, LEFT, 300, 320, 283)
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.draw.connect(_draw_map.bind(map))
	_parts["map"] = map
	text("Your car", LEFT, 612, 320, 16, Look.DIM)
	text(Cars.name_of(_style), LEFT, 634, 330, 21, Look.TEXT)
	var x0 := 456.0
	var gap := 16.0
	var w := (_dw - LEFT - x0 - gap * 2.0) / 3.0
	var h := minf(w * 0.66, (_dh - 88 - 100 - gap * 2.0) / 3.0)
	for i in game.SPOTS.size() + 1:
		var pic: Texture2D = null
		var name := "Somewhere random"
		var area := "Any safe road on the map"
		if i < game.SPOTS.size():
			name = game.SPOTS[i][0]
			area = game.SPOTS[i][1]
			pic = picture(place_picture(name))
		var data := {"text": name, "under": area, "pic": pic}
		if i == game.SPOTS.size(): data["map"] = game.water_map_tex
		var c := item("place_%d" % i, "card", data, x0 + (i % 3) * (w + gap), 88 + (i / 3) * (h + gap), w, h, func() -> void: start_at(i))
		c.focus_entered.connect(func() -> void: _point_place(i))
	way_back()
	item("flying", "line", {"text": "Flying, three airfields", "size": 22}, LEFT, 684, 336, 42, func() -> void: show_screen("flying"))
	item("karts", "line", {"text": "Go-karts, Duckmore Park", "size": 22}, LEFT, 727, 336, 42, start_karts)
	link("flying", "bottom", "karts")
	link("karts", "top", "flying")
	link("karts", "bottom", "done")
	link("done", "top", "karts")
	for i in 9:
		var me := "place_%d" % i
		link(me, "left", "place_%d" % (i - 1) if i % 3 > 0 else "done")
		link(me, "right", "place_%d" % (i + 1 if i % 3 < 2 else i))
		link(me, "top", "place_%d" % (i - 3 if i > 2 else i + 6))
		link(me, "bottom", "place_%d" % (i + 3 if i < 6 else i - 6))
	hints([["Arrows", "D-pad", "choose"], ["Enter", "A", "start here"], ["Esc", "B", "back"]])
	_point_place(0)


## The three airfields, a card each (scripts/airfield.gd FIELDS).
func _page_flying() -> void:
	heading("Flying", LEFT, 84, 340)
	text("Aeroplanes and a helicopter stand ready at each airfield. Walk up to one and get in.", LEFT, 208, 330, 21, Look.TEXT, "light", true)
	var fields: Dictionary = game.air.Airfield.FIELDS
	var x0 := 456.0
	var gap := 16.0
	var w := (_dw - LEFT - x0 - gap * 2.0) / 3.0
	var i := 0
	for f: String in fields:
		var data := {"text": fields[f].name, "under": fields[f].under, "pic": picture(place_picture(fields[f].name))}
		item("field_%d" % i, "card", data, x0 + i * (w + gap), 208, w, w * 0.66, start_flying.bind(f))
		i += 1
	way_back()
	for k in 3:
		link("field_%d" % k, "left", "field_%d" % (k - 1) if k > 0 else "done")
		link("field_%d" % k, "right", "field_%d" % mini(k + 1, 2))
		link("field_%d" % k, "top", "field_%d" % k)
		link("field_%d" % k, "bottom", "done")
	link("done", "right", "field_0")
	link("done", "top", "field_0")
	hints([["Arrows", "D-pad", "choose"], ["Enter", "A", "start here"], ["Esc", "B", "back"]])


## The picture of a starting place, as tools/place_shots.gd names it.
static func place_picture(name: String) -> String:
	return PLACES + name.to_lower().replace(" ", "_") + ".jpg"


var _place := 0

func _point_place(i: int) -> void:
	_place = i
	var random: bool = i >= game.SPOTS.size()
	_parts.place_name.text = "Somewhere random" if random else String(game.SPOTS[i][0])
	_parts.place_area.text = "Any safe road on the map" if random else String(game.SPOTS[i][1])
	_parts.map.queue_redraw()
	link("done", "right", "place_%d" % i)
	link("karts", "right", "place_%d" % i)
	link("flying", "right", "place_%d" % i)
	link("flying", "top", "place_%d" % i)


## The Medway from above, with the chosen place lit.
func _draw_map(c: Control) -> void:
	c.draw_texture_rect(game.water_map_tex, Rect2(Vector2.ZERO, c.size), false, Color(1.0, 0.74, 0.54, 0.85))
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Look.LINE, false, Look.px(1))
	for i in game.SPOTS.size():
		var p: Vector2 = game.spot_at(i)
		var at := Vector2((p.x - game.meta.x0) / game.meta.w, (p.y - game.meta.z0) / game.meta.h) * c.size
		var on: bool = i == _place or _place >= game.SPOTS.size()
		if on: c.draw_circle(at, Look.px(9), Color(Look.ACCENT, 0.25), true, -1.0, true)
		c.draw_circle(at, Look.px(4.5 if on else 2.5), Look.ACCENT if on else Color(Look.TEXT, 0.7), true, -1.0, true)


func start_at(i: int) -> void:
	if i >= game.SPOTS.size():
		start_random()
		return
	_played = true
	_shut()
	game._start(i)
	_use_up()


## Free roam from the car park of the kart circuit (scripts/karts/kart_event.gd).
func start_karts() -> void:
	_played = true
	_shut()
	game.karts.begin_here()
	_use_up()


## Free roam beside the aircraft of an airfield (scripts/air.gd).
func start_flying(field := "rochester") -> void:
	_played = true
	_shut()
	game.air.begin_here(field)
	_use_up()


func start_random() -> void:
	var went := false
	if game.nav.ready:
		_played = true
		went = RandomPlace.new().go(game)        # hides start_sign, which puts this menu away
	if went: _use_up()
	else: toast("The road map is still loading. Try again in a moment.")


# ---------- story ----------

func _page_story() -> void:
	heading("Story")
	text("Countless Stones", LEFT, 200, 500, 27, Look.ACCENT, "light")
	var blurb := text("Sam Ash is back in Strood after five years away, owing money to the wrong people. Fifteen missions across the Medway towns, from the Cooling marshes to Blue Bell Hill.",
		LEFT, 248, 620, 19, Look.SOFT, "text", true)
	blurb.size.y = Look.px(110)
	var y := 390.0 if Look.text_k <= 1.0 else 410.0      # larger text: the yellow bar keeps clear of the last line above it
	var left := []
	for slot in range(1, Settings.SLOTS + 1):
		var d := Settings.load_slot(slot)
		var empty := d.is_empty()
		var under := "Empty: start the story here" if empty else "Mission %d   %s   %s" % [int(d.mission) + 1, money(int(d.money)), str(d.time).replace("T", " ").left(16)]
		var id := "slot_%d" % slot
		item(id, "line", {"text": "Slot %d" % slot, "under": under, "size": 32}, LEFT, y, 520, 80, func() -> void: start_story(slot, empty))
		left.append(id)
		if not empty:
			item("again_%d" % slot, "plain", {"text": "Start again", "size": 20}, LEFT + 560, y + 3, 230, 44, func() -> void:
				ask("Start slot %d again?" % slot, "The story in this slot goes back to the beginning. This cannot be undone.",
					[["Start again", start_story.bind(slot, true)], ["Keep it", Callable()]]))
		y += 104
	way_back()
	left.append("done")
	chain(left)
	for slot in range(1, Settings.SLOTS + 1):
		if _parts.has("again_%d" % slot):
			link("slot_%d" % slot, "right", "again_%d" % slot)
			link("again_%d" % slot, "left", "slot_%d" % slot)
	hints([["Up, Down", "D-pad", "choose"], ["Enter", "A", "play"], ["Esc", "B", "back"]])


func start_story(slot: int, fresh: bool) -> void:
	_played = true
	_shut()
	game._start_story(slot, fresh)
	_use_up()


# ---------- credits ----------

func _page_credits() -> void:
	heading("Credits")
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.focus_mode = Control.FOCUS_NONE
	for k in ["normal", "bold"]:
		t.add_theme_font_override(k + "_font", Look.font())
		t.add_theme_font_size_override(k + "_font_size", Look.px(18))
	t.add_theme_color_override("default_color", Look.SOFT)
	t.add_theme_constant_override("line_separation", Look.px(4))
	var bb: String = game.credits_bbcode(game._credits_text())
	bb = bb.replace("#f2c230", "#" + Look.ACCENT.to_html(false)).replace("[font_size=21]", "[font_size=%d]" % Look.px(23)).replace("[font_size=26]", "[font_size=%d]" % Look.px(26))
	t.text = bb
	put(t, 520, 96, minf(_dw - LEFT - 520, 900), _dh - 200)
	_style_bar(t.get_v_scroll_bar())
	_parts["scroll"] = t
	item("done", "line", {"text": "Back", "size": 30}, LEFT, 200, 300, 48, back)
	chain(["done"])
	hints([["Up, Down", "D-pad", "scroll"], ["Esc", "B", "back"]])


# ---------- settings ----------

var _rows: Array = []          # the rows of the open tab

func _page_settings() -> void:
	heading("Settings", LEFT, 84, 340)
	var ids := []
	for i in Rows.TABS.size():
		var id := "tab_%d" % i
		var t := item(id, "tab", {"text": Rows.TABS[i]}, LEFT, 204 + i * 48, 300, 42, func() -> void: _enter_rows())
		t.marked = i == _tab
		t.focus_entered.connect(func() -> void: if _tab != i: _open_tab(i, false))
		ids.append(id)
	way_back()
	ids.append("done")
	chain(ids)
	_parts["help"] = text("", LEFT, 500, 300, 18, Look.SOFT, "text", true)
	_parts.help.size.y = Look.px(250)
	_build_rows()


func _open_tab(i: int, into := false) -> void:
	var was_row := focused() != null and focused().kind == "row"
	_tab = i
	for k in Rows.TABS.size():
		_parts["tab_%d" % k].marked = k == i
		_parts["tab_%d" % k].queue_redraw()
	_build_rows()
	if was_row or into: _enter_rows()
	elif focused() == null or focused().name != "tab_%d" % i: _parts["tab_%d" % i].grab_focus()


func _enter_rows() -> void:
	_parts["row_0"].grab_focus()


func _build_rows() -> void:
	rebinding = ""
	if _parts.has("rows"):
		for id in _parts.keys():
			if String(id).begins_with("row_"): _parts.erase(id)
		var old: Control = _parts.rows
		_parts.erase("rows")
		page.remove_child(old)
		old.queue_free()
	var x := 456.0
	var w := minf(_dw - LEFT - x, 1150.0)
	var sc := ScrollContainer.new()
	sc.follow_focus = true
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	put(sc, x, 88, w, 88)
	sc.size.y = floorf((Look.px(_dh) - Look.px(88 + 70)) / float(Look.px(46))) * Look.px(46)      # whole rows only
	_parts["rows"] = sc
	_style_bar(sc.get_v_scroll_bar())
	var keys: bool = Rows.TABS[_tab] == "Controls"

	hints([["Up, Down", "D-pad", "choose"], ["Enter" if keys else "Left, Right", "A" if keys else "D-pad", "new key" if keys else "change"], ["", "LB, RB", "next tab"], ["Esc", "B", "back"]])
	_hints.queue_redraw()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(box)
	_rows = Rows.rows(Rows.TABS[_tab], game, self)
	_rows.append({"id": "reset", "text": "Back to standard", "type": "do", "help": "Puts everything on this page back as it came."})
	var ids := []
	for i in _rows.size():
		var r: Dictionary = _rows[i]
		var id := "row_%d" % i
		var b := item(id, "row", {"text": r.text, "type": r.type, "planned": r.get("planned", false)}, 0, 0, w - 16, 46, func() -> void: _press_row(i), box)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.stepped.connect(func(by: int) -> void: _step_row(i, by))
		b.slid.connect(func(v: float) -> void: _set_row(i, lerpf(r.lo, r.hi, v)))
		b.focus_entered.connect(func() -> void: _parts.help.text = r.help)
		_show_row(i)
		if r.type == "head":
			b.focus_mode = Control.FOCUS_NONE
			b.disabled = true
			continue
		ids.append(id)
	chain(ids)
	for id in ids: link(id, "left", "tab_%d" % _tab)
	for k in Rows.TABS.size(): link("tab_%d" % k, "right", "row_0")
	link("done", "right", "row_0")
	if focused() == null or focused().kind != "row": _parts.help.text = {"Controls": "Every key, with the gamepad's button beside it.", "Stats": "Numbers and lines in the corner while you play. What is off costs nothing."}.get(Rows.TABS[_tab], "")


func _style_bar(bar: VScrollBar) -> void:
	bar.custom_minimum_size.x = Look.px(4)
	for st in ["scroll", "scroll_focus", "grabber", "grabber_highlight", "grabber_pressed"]:
		var b := StyleBoxFlat.new()
		b.bg_color = Color(1, 0.96, 0.9, 0.08) if st.begins_with("scroll") else Color(Look.ACCENT, 0.6)
		b.set_corner_radius_all(Look.px(2))
		bar.add_theme_stylebox_override(st, b)


func _show_row(i: int) -> void:
	var r: Dictionary = _rows[i]
	var b: Item = _parts["row_%d" % i]
	match String(r.type):
		"choice": b.d["value"] = String(r.options[clampi(int(r.get.call()), 0, r.options.size() - 1)])
		"slider":
			var v := float(r.get.call())
			b.d["value"] = r.show.call(v)
			b.d["part"] = (v - r.lo) / (r.hi - r.lo)
		"key":
			b.d["waiting"] = rebinding == r.id
			b.d["value"] = "Key or button" if rebinding == r.id else Controls.key_name(r.id)
			b.d["pad"] = Controls.pad_name(r.id)
	b.queue_redraw()


func _set_row(i: int, v: float) -> void:
	var r: Dictionary = _rows[i]
	r.set.call(clampf(snappedf(v, r.step), r.lo, r.hi))
	_show_row(i)


func _step_row(i: int, by: int) -> void:
	var r: Dictionary = _rows[i]
	if r.get("planned", false):
		_sound("back")
		return
	if r.type == "slider":
		_set_row(i, float(r.get.call()) + by * maxf(r.step, 0.0))
	else:
		_sound("click")
		var n: int = r.options.size()
		r.set.call(posmod(int(r.get.call()) + by, n))
		if not is_instance_valid(page) or not _parts.has("row_%d" % i): return      # the window changed size
		for k in _rows.size(): _show_row(k)


func _press_row(i: int) -> void:
	var r: Dictionary = _rows[i]
	match String(r.type):
		"choice":
			var by := 1
			var b: Item = _parts["row_%d" % i]
			if b.by_mouse:
				var from_right := b.size.x - b.press_x
				if from_right > Look.px(330): return        # on the name: only points at the row
				if from_right > Look.px(200): by = -1
			_step_row(i, by)
		"key":
			_sound("click")
			rebinding = r.id
			_over.clear()
			for ax in JOY_AXIS_SDL_MAX: _over[ax] = absf(Input.get_joy_axis(0, ax)) > 0.4
			_show_row(i)
		"do":
			if r.has("press"): r.press.call()
			else: _reset_tab()


func _take_key(key: int) -> void:
	if key == KEY_ESCAPE and rebinding != "pause": _keep_input()
	else: _new_input(key, OS.get_keycode_string(key))


func _keep_input() -> void:
	rebinding = ""
	for k in _rows.size(): _show_row(k)


## A button, trigger or stick of the gamepad while a new one is waited for. Menu (Start) keeps the old one, as Esc does.
func _take_pad(e: InputEvent) -> bool:
	var p := []
	if e is InputEventJoypadButton and e.pressed and e.device != OWN:
		if e.button_index == JOY_BUTTON_START and rebinding != "pause":
			_keep_input()
			return true
		p = ["b", int(e.button_index)]
	elif e is InputEventJoypadMotion:
		if absf(e.axis_value) < 0.4: _over[int(e.axis)] = false
		if absf(e.axis_value) < 0.7 or _over.get(int(e.axis), false): return true
		p = ["a", int(e.axis), signf(e.axis_value)]
		_stick_wait = true              # let go before the stick moves through the list again
		_held = -1
	else: return false
	_new_input(p, Controls.pad_input_name(p))
	return true


## The new key or button for `rebinding`. In use already: say so first, and take it only when the player wants that.
func _new_input(what: Variant, name: String) -> void:
	var action := rebinding
	_keep_input()
	if action == "pause" and Rows.menu_needs(what):
		toast("%s works the menus: choose another for Pause." % name)
		return
	var take := func() -> void:
		if what is Array: Controls.rebind_pad(action, what)
		else: Controls.rebind(action, what)
		for k in _rows.size(): _show_row(k)
	var lost := Controls.users(action, what)
	if lost.is_empty(): take.call()
	else:
		ask("%s is already in use" % name, "It is also: %s. Use it here, and it is gone from there." % ", ".join(lost),
			[["Use it here", take], ["Leave it as it was", Callable()]])


func _reset_tab() -> void:
	ask("Back to standard?", "Everything under %s goes back to how the game came." % Rows.TABS[_tab], [["Put it back", func() -> void:
		if Rows.TABS[_tab] == "Controls": Controls.reset_defaults()
		var list := _rows.duplicate()
		for r in list:
			if r.has("def") and not r.get("planned", false) and not r.id in ["mode", "resolution"]: r.set.call(r.def)
		if Rows.TABS[_tab] == "Display":
			Settings.set_value("display", "mode", 0)
			Settings.set_value("display", "resolution", "1600x900")
			game._apply_display()
		if _parts.has("row_0"):
			for k in _rows.size(): _show_row(k)
		toast("%s is back to standard" % Rows.TABS[_tab])], ["Leave it", Callable()]])


## Window mode or size: done at once, and undone after 15 seconds unless it is kept.
func change_display(key: String, v: Variant) -> void:
	var was = Settings.get_value("display", key)
	if was == v: return
	if key == "resolution" and int(Settings.get_value("display", "mode")) != 0:
		Settings.set_value("display", key, v)          # nothing changes on the screen until it is a window again
		return
	Settings.cfg().set_value("display", key, v)        # not in the file yet: a game that is shut now comes back as it was
	game._apply_display()
	var undo := func() -> void:
		Settings.set_value("display", key, was)
		game._apply_display()
		if screen == "settings" and _parts.has("row_0"):
			for k in _rows.size(): _show_row(k)
	ask("Keep this display?", "It goes back by itself in %d seconds.", [["Keep it", func() -> void: Settings.set_value("display", key, v)], ["Go back", undo]], undo, Time.get_ticks_msec() + int(KEEP_S * 1000.0))


# ---------- pause ----------

func _page_pause() -> void:
	heading("Paused")
	var h := play_hour()
	var cash := int(game.missions.money()) if game.missions != null and game.missions.has_method("money") else 0
	text("%s   %02d:%02d   %s" % [game.place_lbl.text, int(h), int(fmod(h, 1.0) * 60.0), money(cash)], LEFT, 192, 640, 20, Look.SOFT)
	var ids := []
	var y := 292.0
	for it in [["resume", "Resume", resume], ["save", "Save game", save_game], ["settings", "Settings", func() -> void: show_screen("settings")],
			["menu", "Back to the start menu", func() -> void: _ask_save("Back to the start menu", to_start)], ["exit", "Exit game", func() -> void: _ask_save("Exit game", exit_game)]]:
		item(it[0], "line", {"text": it[1]}, LEFT, y, 560, 57, it[2])
		ids.append(it[0])
		y += 66
	chain(ids)
	hints([["Up, Down", "D-pad", "choose"], ["Enter", "A", "select"], ["Esc", "B", "resume"]])
	if updates != null: updates.on_page()


func resume() -> void:
	game._resume()
	_use_up()


func saved() -> void:
	_played = false


func save_game() -> bool:
	if SaveGame.can_save(game) and SaveGame.save(game):
		saved()
		toast("Game saved")
		return true
	toast("Land first, then you can save" if _in_the_air() else "You can't save now: you are wanted, or in the middle of a job")
	return false


func _in_the_air() -> bool:
	var air = game.get("air")
	return air != null and not air.can_save()


## Before leaving a game: "Save before you go?", unless nothing was played since the last save.
func _ask_save(what: String, then: Callable) -> void:
	if not _played:
		then.call()
		return
	if SaveGame.can_save(game):
		ask("Save before you go?", "Anything since your last save is lost if you don't.", [["Save and leave", func() -> void: if save_game(): then.call()], ["Leave without saving", then], ["Stay", Callable()]], Callable(), 0, 0)
	else:
		ask("Leave without saving?", "Land first, then you can save." if _in_the_air() else "You can't save now: you are wanted, or in the middle of a job.", [["Leave without saving", then], ["Stay", Callable()]])


func to_start() -> void:
	game._quit_to_menu()


func exit_game() -> void:
	game._exit_game()


# ---------- questions ----------

## buttons: [[text, Callable], ...]; back: what Esc and B do; until: ms after which back happens by itself (put %d in
## the text for the seconds left); words with a line break in them may take several lines; first: which button has the focus (the last one unless told).
func ask(title: String, words: String, buttons: Array, on_back := Callable(), until := 0, first := -1) -> void:
	_turned()
	_keep_focus_name()
	dialog = {"title": title, "text": words, "buttons": buttons, "back": on_back if on_back.is_valid() else func() -> void: pass, "first": first if first >= 0 else (0 if until > 0 else buttons.size() - 1)}
	if until > 0: dialog["until"] = until
	_draw_dialog()


var _behind: Array[Control] = []

func _draw_dialog() -> void:
	for id in _parts:
		if _parts[id] is Item: _parts[id].focus_mode = Control.FOCUS_NONE
	dialog_box = ColorRect.new()
	(dialog_box as ColorRect).color = Color(Look.INK, 0.6)
	dialog_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_behind.clear()
	for c in page.get_children():         # one thing to read at a time
		if c.visible and c != toast_lbl:
			c.visible = false
			_behind.append(c)
	page.add_child(dialog_box)
	var y := _dh * 0.36
	var hold := page
	page = dialog_box
	Look.shrink(text(String(dialog.title).to_upper(), LEFT - 2, y, 1100, 46, Look.TEXT, "bold"), 1100)
	line(LEFT, y + 72, 96, Color("#ffc62e"), 5)
	_parts["dialog_text"] = text(String(dialog.text) % int(KEEP_S) if dialog.has("until") else String(dialog.text), LEFT, y + 98, 1100, 21, Look.SOFT, "text", "\n" in String(dialog.text))
	if "\n" in String(dialog.text):          # the answers stand under the last line
		var l: Label = _parts.dialog_text
		l.size.y = l.get_line_count() * (l.get_line_height() + l.get_theme_constant("line_spacing"))
		y += maxf(0.0, l.size.y / Look.s - 21.0 * 1.4)
	var x := LEFT - 16.0           # the first answer's words stand under the question's
	var ids := []
	for i in dialog.buttons.size():
		var b: Array = dialog.buttons[i]
		var w := SlantButton.wide(b[0], Look.px(24)) / Look.s + 4.0
		var id := "say_%d" % i
		item(id, "plain", {"text": b[0], "size": 24}, x, y + 158, w, 54, func() -> void:
			var f: Callable = b[1]
			close_dialog()
			if f.is_valid(): f.call())
		ids.append(id)
		x += w + 14
	page = hold
	chain(ids, true)
	_give_focus()


func close_dialog() -> void:
	_turned()
	dialog = {}
	for c in _behind:
		if is_instance_valid(c): c.visible = true
	_behind.clear()
	for id in _parts.keys():
		if String(id).begins_with("say_") or id == "dialog_text": _parts.erase(id)
	if dialog_box != null and is_instance_valid(dialog_box): dialog_box.queue_free()
	dialog_box = null
	for id in _parts:
		if _parts[id] is Item and not String(id).begins_with("arrow_") and _parts[id].d.get("type", "") != "head": _parts[id].focus_mode = Control.FOCUS_ALL
	_give_focus()