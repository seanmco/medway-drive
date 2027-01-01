extends Control
## Mission HUD (roadmap 1.5.0): the objective, the timer, money, one subtitle line with the speaker's name, phone
## texts, the job-start prompt, banners, and the mission markers projected onto the screen (with an edge arrow when
## they are off screen). Made and owned by scripts/missions.gd; main.gd does not need to call anything here.
## Labels change only when the engine says something changed; _draw reads the engine's cached marker list.
##
## Minimap hook: the minimap reads game.missions.get_map_markers() (see INTEGRATION in missions.gd); this node
## also offers screen_markers() for any other overlay.

const Settings = preload("res://scripts/settings.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")

const GOLD := Color(1.0, 0.82, 0.25)
const SPEAKER_COLS := {"Mags": "#7fdc8f", "Kit": "#6ec3ff", "Dispatch": "#ffd23f", "Passenger": "#f0f0f0", "Sam": "#ff9b6b"}

var eng: Node = null
var obj_box: PanelContainer
var obj_lbl: Label
var timer_lbl: Label
var money_lbl: Label
var flash_lbl: Label
var sub_lbl: RichTextLabel
var toast_box: PanelContainer
var toast_lbl: RichTextLabel
var banner_box: VBoxContainer
var banner_top: Label
var banner_sub: Label
var phone_box: PanelContainer
var phone_lbl: RichTextLabel
var _flash_t := 0.0
var _toast_t := 0.0
var _banner_t := 0.0
var _shown_secs := -1
var _font: Font
var _heights := {}                  # marker key -> ground height, so terrain is read once per marker


func setup(engine: Node) -> void:
	eng = engine
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = get_theme_default_font()

	obj_box = PanelContainer.new()
	obj_box.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.6), GOLD, 2, 8))
	obj_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	obj_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	obj_box.offset_top = 62
	add_child(obj_box)
	obj_lbl = _label("", 20, Color.WHITE)
	obj_box.add_child(obj_lbl)

	timer_lbl = _label("", 34, Color.WHITE)
	timer_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	timer_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	timer_lbl.offset_top = 128
	add_child(timer_lbl)

	flash_lbl = _label("", 24, GOLD)
	flash_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	flash_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	flash_lbl.offset_top = 176
	add_child(flash_lbl)

	money_lbl = _label("", 26, Color(0.55, 0.95, 0.6))
	money_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	money_lbl.offset_left = -270; money_lbl.offset_right = -20; money_lbl.offset_top = 276; money_lbl.offset_bottom = 310
	add_child(money_lbl)

	sub_lbl = RichTextLabel.new()
	sub_lbl.bbcode_enabled = true
	sub_lbl.fit_content = true
	sub_lbl.scroll_active = false
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	# above the "press E" prompt (interact.gd) and the boost gauge, and left of the roof gun's panel in a 1280 window
	sub_lbl.offset_left = -390; sub_lbl.offset_right = 390; sub_lbl.offset_top = -262; sub_lbl.offset_bottom = -172
	sub_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	sub_lbl.add_theme_constant_override("shadow_offset_x", 2)
	sub_lbl.add_theme_constant_override("shadow_offset_y", 2)
	add_child(sub_lbl)

	toast_box = PanelContainer.new()
	toast_box.add_theme_stylebox_override("panel", _box(Color(0.06, 0.08, 0.1, 0.85), Color(0.4, 0.75, 1.0), 2, 10))
	toast_box.position = Vector2(20, 70)
	toast_box.custom_minimum_size = Vector2(360, 0)
	toast_box.visible = false
	add_child(toast_box)
	toast_lbl = _rich(17)
	toast_lbl.custom_minimum_size = Vector2(340, 0)
	toast_box.add_child(toast_lbl)

	phone_box = PanelContainer.new()
	phone_box.add_theme_stylebox_override("panel", _box(Color(0.05, 0.06, 0.08, 0.92), Color(0.75, 0.78, 0.82), 3, 14))
	phone_box.position = Vector2(20, 180)
	phone_box.custom_minimum_size = Vector2(380, 420)
	phone_box.visible = false
	add_child(phone_box)
	phone_lbl = _rich(16)
	phone_lbl.custom_minimum_size = Vector2(360, 400)
	phone_box.add_child(phone_lbl)

	banner_box = VBoxContainer.new()
	banner_box.set_anchors_preset(Control.PRESET_CENTER)
	banner_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	banner_box.offset_top = -160
	banner_box.visible = false
	add_child(banner_box)
	banner_top = _label("", 52, GOLD)
	banner_box.add_child(banner_top)
	banner_sub = _label("", 22, Color.WHITE)
	banner_box.add_child(banner_sub)

	refresh()
	refresh_money()
	refresh_sub()


func _box(bg: Color, border: Color, bw: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14; s.content_margin_right = 14
	s.content_margin_top = 6; s.content_margin_bottom = 6
	return s


func _label(t: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _rich(sz: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", sz)
	r.add_theme_font_size_override("bold_font_size", sz)
	return r


static func _esc(t: String) -> String:
	return t.replace("[", "[lb]")


# ---------- called by the engine when something changes ----------

func refresh() -> void:
	if eng == null:
		return
	var t := ""
	if eng.state == "failed":
		t = "Failed: %s.  %s: retry from checkpoint   %s: give up" % [eng.fail_reason, eng.key_for("mission_start"), eng.key_for("mission_abandon")]
	elif not eng.active.is_empty():
		t = eng.objective
	elif not eng.offer_here.is_empty():
		var why: String = eng.blocked_reason(eng.offer_here)
		t = (eng.offer_here.title + " - " + why) if why != "" else ("%s: %s" % [eng.key_for("mission_start"), eng.offer_here.title])
	obj_lbl.text = t
	obj_box.visible = t != ""
	_heights.clear()
	queue_redraw()


func refresh_money() -> void:
	if eng != null:
		money_lbl.text = "£%d" % eng.money()


func refresh_sub() -> void:
	if eng == null:
		return
	var s: Dictionary = eng.sub_now
	# while a director scene plays, the director shows the lines; ours waits (never two subtitles at once)
	if s.is_empty() or eng.subs_held() or not bool(Settings.get_value("story", "subtitles")):
		sub_lbl.text = ""
		return
	var size_i := int(Settings.get_value("story", "subtitle_size"))
	var fs: int = [20, 24, 30][clampi(size_i, 0, 2)]
	sub_lbl.add_theme_font_size_override("normal_font_size", fs)
	sub_lbl.add_theme_font_size_override("bold_font_size", fs)
	var who := str(s.speaker)
	var col: String = eng.speaker_colour(who)          # the cast colour, as the director and the phone use
	if col == "":
		col = SPEAKER_COLS.get(who, "#ffd23f")
	sub_lbl.text = "[center]%s[/center]" % PlaySettings.on_band("%s%s" % ["" if who == "" else "[b][color=%s]%s:[/color][/b] " % [col, _esc(who)], _esc(str(s.text))])


func toast(from: String, text: String) -> void:
	toast_lbl.text = "[color=#6ec3ff][b]%s[/b][/color]\n%s" % [_esc(from), _esc(text)]
	toast_box.visible = true
	_toast_t = 7.0
	if phone_box.visible:
		refresh_phone()


func flash(text: String) -> void:
	flash_lbl.text = text
	_flash_t = 2.5


func banner(top: String, sub: String) -> void:
	banner_top.text = top
	banner_sub.text = sub
	banner_box.visible = true
	_banner_t = 3.5


func refresh_phone() -> void:
	phone_box.visible = eng.phone_open
	if not eng.phone_open:
		return
	var t := "[b]Phone[/b]   [color=#9aa0a6]%s: close[/color]\n\n[b]Texts[/b]\n" % eng.key_for("phone")
	var ph: Array = eng.save.get("phone", [])
	if ph.is_empty():
		t += "[color=#9aa0a6]No messages[/color]\n"
	for k in range(ph.size() - 1, maxi(ph.size() - 6, 0) - 1, -1):
		t += "[color=#6ec3ff]%s:[/color] %s\n" % [_esc(str(ph[k].from)), _esc(str(ph[k].text))]
	t += "\n[b]Jobs nearby[/b]\n"
	if eng.offers.is_empty():
		t += "[color=#9aa0a6]None near here; drive into a town[/color]\n"
	var p: Vector2 = eng._pos2()
	for o in eng.offers:
		var d := p.distance_to(Vector2(float(o.start.x), float(o.start.z)))
		var why: String = eng.blocked_reason(o)
		t += "%s  [color=#9aa0a6]%.1f km%s[/color]\n" % [_esc(str(o.title)), d / 1000.0, "" if why == "" else " (" + _esc(why) + ")"]
	if not eng.offers.is_empty():
		t += "\n[color=#ffd23f]%s: sat nav to the nearest job[/color]" % eng.key_for("mission_start")
	t += "\n\n[color=#9aa0a6]Jobs done %d   Earned £%d[/color]" % [int(eng.save.stats.get("jobs", 0)), int(eng.save.stats.get("earned", 0))]
	phone_lbl.text = t


# ---------- per frame ----------

## Top to bottom in the middle of the screen: the sat nav sign (main.gd, one or two lines), the objective, the clock, main's
## message, the note. Each stands under the one above it that shows.
func _stack() -> void:
	if eng.game == null:
		return
	var y := 62.0
	var nb = eng.game.get("nav_box")
	if nb is Control and (nb as Control).visible:
		y = maxf(y, (nb as Control).position.y + (nb as Control).size.y + 6.0)
	_put(obj_box, y)
	if obj_box.visible:
		y += obj_box.size.y + 4.0
	y = maxf(y, 90.0)
	if timer_lbl.text != "":
		_put(timer_lbl, y)
		y += 46.0
	var ml = eng.game.get("msg_lbl")
	if ml is Control:
		_put(ml, y)
		if (ml as Control).visible:
			y += 42.0
	_put(flash_lbl, y)


static func _put(c: Control, y: float) -> void:
	if absf(c.offset_top - y) > 0.5:
		c.offset_top = y


func _process(dt: float) -> void:
	if eng == null:
		return
	_stack()
	if _flash_t > 0.0:
		_flash_t -= dt
		if _flash_t <= 0.0:
			flash_lbl.text = ""
	if _toast_t > 0.0:
		_toast_t -= dt
		if _toast_t <= 0.0:
			toast_box.visible = false
	if _banner_t > 0.0:
		_banner_t -= dt
		banner_box.modulate.a = clampf(_banner_t, 0.0, 1.0)
		if _banner_t <= 0.0:
			banner_box.visible = false
	var td: Array = eng.timer_display()
	var secs := -1 if td.is_empty() else ceili(float(td[1]))
	if secs != _shown_secs:
		_shown_secs = secs
		if secs < 0:
			timer_lbl.text = ""
		else:
			var lead: String = (str(td[0]) + "  ") if str(td[0]) != "" else ""
			timer_lbl.text = "%s%d:%02d" % [lead, maxi(secs, 0) / 60, maxi(secs, 0) % 60]
			timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.3, 0.25) if secs <= 15 else Color.WHITE)
	# markers move on screen as the camera moves, so they are redrawn every frame (a handful of circles)
	if not eng.get_map_markers().is_empty():
		queue_redraw()


func _draw() -> void:
	if eng == null or eng.game == null:
		return
	var cam: Camera3D = eng.game.get("cam")
	if cam == null:
		return
	var list: Array = eng.get_map_markers()
	if list.is_empty():
		return
	var me := eng._pos3() as Vector3
	var rect := get_viewport_rect().size
	var centre := rect * 0.5
	for mk in list:
		var p2: Vector2 = mk.pos
		var key := Vector2i(p2)
		if not _heights.has(key):
			_heights[key] = Terrain.height(p2.x, p2.y) if Vector2(me.x, me.z).distance_to(p2) < 3000.0 else me.y
		var world := Vector3(p2.x, float(_heights[key]) + 4.0, p2.y)
		# interiors sit high above their doors (scripts/interiors.gd POCKET_Y): a marker in one carries its height;
		# inside, the street's markers would be far below the floor, so only the interior's own show
		var inside_now := me.y > float(_heights[key]) + 200.0
		if mk.has("y") and absf(float(mk.y) - me.y) < 60.0:
			world.y = float(mk.y) + 1.2
		elif inside_now:
			continue
		var dist := Vector2(me.x, me.z).distance_to(p2)
		var col: Color = mk.color
		var r := 12.0 if mk.goal else 8.0
		if not cam.is_position_behind(world):
			var s := cam.unproject_position(world)
			if Rect2(Vector2(30, 30), rect - Vector2(60, 60)).has_point(s):
				draw_circle(s, r + 3.0, Color(0, 0, 0, 0.55))
				draw_circle(s, r, col)
				if mk.goal or dist < 400.0:
					draw_string(_font, s + Vector2(-40, -r - 8), "%d m" % int(dist) if dist < 1000.0 else "%.1f km" % (dist / 1000.0),
						HORIZONTAL_ALIGNMENT_CENTER, 80, 16, Color.WHITE)
				continue
		if not mk.goal:
			continue
		# off screen or behind: an arrow on the screen edge pointing the way
		var dir3 := cam.global_transform.basis.inverse() * (world - cam.global_position)
		var d2 := Vector2(dir3.x, -dir3.y)
		if d2.length_squared() < 0.0001:
			d2 = Vector2.UP
		d2 = d2.normalized()
		var edge := centre + d2 * (minf(rect.x, rect.y) * 0.5 - 40.0)
		var a := d2.angle()
		var tri := PackedVector2Array([edge + Vector2(18, 0).rotated(a), edge + Vector2(-10, 11).rotated(a), edge + Vector2(-10, -11).rotated(a)])
		draw_colored_polygon(tri, col)
		draw_polyline(tri + PackedVector2Array([tri[0]]), Color.BLACK, 2.0)


## Screen positions of the markers in front of the camera: [[Vector2, Color, goal]] (for other overlays).
func screen_markers() -> Array:
	var out: Array = []
	var cam: Camera3D = eng.game.get("cam") if eng != null and eng.game != null else null
	if cam == null:
		return out
	for mk in eng.get_map_markers():
		var w := Vector3(mk.pos.x, float(_heights.get(Vector2i(mk.pos), 0.0)) + 4.0, mk.pos.y)
		if not cam.is_position_behind(w):
			out.append([cam.unproject_position(w), mk.color, mk.goal])
	return out
