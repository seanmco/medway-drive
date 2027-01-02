extends Control
## Full-screen map (M). Scroll to zoom, drag to move, click a spot or search for a place to set the sat nav.

const SlantButton = preload("res://scripts/slant_button.gd")
var game: Node = null
var zoom := 0.12          # pixels per metre
var centre := Vector2.ZERO
var _drag := false
var _moved := 0.0
var search: LineEdit
var results: ItemList
var info: Label
var _hits := []

const ROAD_COLS := [Color(0.35, 0.62, 0.95), Color(0.98, 0.82, 0.35), Color(0.98, 0.93, 0.7), Color(0.92, 0.92, 0.92), Color(0.7, 0.7, 0.68)]
const ROAD_W := [3.0, 2.5, 2.0, 1.4, 1.0]
const KIND_COLS := {"landmark": Color(0.85, 0.35, 0.95), "hospital": Color(0.95, 0.25, 0.25), "shopping": Color(0.25, 0.8, 0.85),
	"station": Color(0.3, 0.5, 1.0), "leisure": Color(0.35, 0.8, 0.35), "food": Color(1.0, 0.6, 0.2), "shop": Color(0.9, 0.9, 0.5),
	"fuel": Color(0.95, 0.75, 0.3), "church": Color(0.75, 0.75, 0.75), "school": Color(0.6, 0.6, 0.9)}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var panel := PanelContainer.new()
	panel.position = Vector2(16,16)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#101d2b")
	style.set_corner_radius_all(12)
	style.set_content_margin_all(14)
	style.set_border_width_all(1)
	style.border_color = Color("#486074")
	panel.add_theme_stylebox_override("panel",style)
	panel.custom_minimum_size = Vector2(380, 0)
	add_child(panel)
	var vb := VBoxContainer.new()
	panel.add_child(vb)
	var title := Label.new()
	title.text = "Medway   /   Sat nav"
	title.add_theme_font_size_override("font_size",22)
	title.add_theme_color_override("font_color",Color("#89e1d3"))
	vb.add_theme_constant_override("separation",8)
	vb.add_child(title)
	search = LineEdit.new()
	search.placeholder_text = "Search streets and places, e.g. GFC"
	search.text_changed.connect(_on_search)
	search.text_submitted.connect(func(_t): if results.item_count > 0: _pick(0))
	vb.add_child(search)
	results = ItemList.new()
	results.custom_minimum_size = Vector2(360, 0)
	results.auto_height = false
	results.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	results.add_theme_constant_override("v_separation",7)
	results.custom_minimum_size.y = clampf(get_viewport_rect().size.y-370,90,310)
	results.item_activated.connect(_pick)
	results.item_clicked.connect(func(i, _p, _b): _pick(i))
	vb.add_child(results)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	var clear := SlantButton.new()
	clear.text = "Clear route"
	clear.pressed.connect(func(): game.set_destination(null, ""); _update_info())
	hb.add_child(clear)
	var fly := SlantButton.new()
	fly.text = "3D aerial"
	fly.pressed.connect(func(): game.aerial_open(centre))
	hb.add_child(fly)
	var close := SlantButton.new()
	close.text = "Close (M)"
	close.pressed.connect(func(): game.toggle_big_map())
	hb.add_child(close)
	var fuel := SlantButton.new()
	fuel.text = "Nearest fuel station"
	fuel.pressed.connect(func(): game.fuel.guide(); _update_info(); queue_redraw())
	vb.add_child(fuel)
	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD
	info.custom_minimum_size = Vector2(360, 0)
	vb.add_child(info)
	var help := Label.new()
	help.text = "Scroll: zoom   Drag: move   Click: go there"
	help.modulate = Color(1, 1, 1, 0.7)
	vb.add_child(help)


func open() -> void:
	var cp: Vector3 = _veh().global_position
	centre = Vector2(cp.x, cp.z)
	search.text = ""
	_on_search("")
	_update_info()
	queue_redraw()


const NOTES := {
	"Rochester Castle":"Norman keep beside the Medway",
	"Rochester Cathedral":"Cathedral precinct, Rochester",
	"Gun Wharf":"Medway Council offices, Chatham",
	"Medway Maritime Hospital":"Hospital campus, Windmill Road",
	"Fort Amherst":"Historic defences above Chatham",
	"The Victorian Ropery":"Historic Dockyard, Chatham",
	"Upnor Castle":"Riverside artillery fort",
	"Guildhall Museum":"High Street, Rochester",
	"GFC, Gillingham Fried Chicken":"Canterbury Street. Robson waits outside",
	"Robson":"Outside GFC, the chicken shop in Canterbury Street",
	"Dockside Outlet Centre":"Shopping at Chatham Maritime",
	"Rochester Airport":"Light aeroplanes and helicopters on the grass, yours to fly",
	"Stoke Airfield":"Small grass strip by the marsh, aircraft to fly",
	"Farthing Corner Airfield":"Small grass strip in the Downs, aircraft to fly"
}

func _update_info() -> void:
	if game.dest_name != "":
		var miles: float = game.route_left / 1609.344
		info.text = game.dest_name + ("  ·  %.1f mi" % miles if miles>0 else "  ·  No route")
		if NOTES.has(game.dest_name): info.text += "\n" + NOTES[game.dest_name]
	else:
		info.text = ""


func _on_search(t: String) -> void:
	results.clear()
	_hits.clear()
	var nav: Nav = game.nav
	if nav == null or not nav.ready:
		return
	var cp: Vector3 = _veh().global_position
	var here := Vector2(cp.x, cp.z)
	var q := t.strip_edges().to_lower()
	var cands := []
	q = q.replace("'","").replace("’","")
	if q.length()>=2:
		for road in nav.streets:
			if road[0].to_lower().replace("'","").contains(q): cands.append(road)
	for p in nav.places:
		var nm: String = p[0]
		if q == "":
			if p[1] in ["landmark", "hospital", "shopping", "station"] and (p[2] as Vector2).distance_to(here) < 6000.0:
				cands.append(p)
		elif nm.to_lower().replace("'","").replace("’","").contains(q) or (p[1] as String) == q or (p[1] == "fuel" and _fuel_word(q)):
			cands.append(p)
	if q != "": cands.append_array(nav.towns.filter(func(t): return (t[0] as String).to_lower().contains(q)))
	cands.sort_custom(func(a, b):
		var sa: float = (a[2] as Vector2).distance_to(here) - _asked_for(a, q)
		var sb: float = (b[2] as Vector2).distance_to(here) - _asked_for(b, q)
		return sa < sb)
	for p in cands.slice(0, 10):
		_hits.append(p)
		results.add_item("%s    %.1f mi" % [p[0], (p[2] as Vector2).distance_to(here) / 1609.0])


## How many metres nearer a find counts for what was typed: a town whose name (or a word of it) starts that way comes first,
## then the places with a note (Robson before Robson Drive), then other names that start that way.
func _asked_for(p: Array, q: String) -> float:
	var nm := (p[0] as String).to_lower().replace("'", "")
	if p[1] == "town" and q != "" and (" " + nm).contains(" " + q): return 2.0e6
	if not nm.begins_with(q): return 0.0
	return 1.0e6 if q != "" and NOTES.has(p[0]) else 3000.0
func _pick(i: int) -> void:
	if i < 0 or i >= _hits.size():
		return
	var p: Array = _hits[i]
	search.release_focus()
	game.set_destination(p[2], p[0])
	centre = p[2]
	zoom = maxf(zoom, 0.25)
	_update_info()
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			_zoom_at(e.position, 1.2)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			_zoom_at(e.position, 1.0 / 1.2)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_drag = true
				_moved = 0.0
			else:
				_drag = false
				if _moved < 6.0:
					var w := _to_world(e.position)
					game.set_destination(w, _nearest_name(w))
					_update_info()
					queue_redraw()
	elif e is InputEventMouseMotion and _drag:
		centre -= e.relative / zoom
		_moved += e.relative.length()
		queue_redraw()


func _nearest_name(w: Vector2) -> String:
	var nav: Nav = game.nav
	var best := ""
	var bd := 60.0
	for p in nav.places:
		var d := (p[2] as Vector2).distance_to(w)
		if d < bd:
			bd = d
			best = p[0]
	if best != "":
		return best
	var n := nav.nearest_node(w)
	if n >= 0:
		for e in nav.adj[n]:
			var nm := nav.names[nav.e_name[e]]
			if nm != "":
				return nm
	return "Map point"


func _zoom_at(pos: Vector2, f: float) -> void:
	var before := _to_world(pos)
	zoom = clampf(zoom * f, 0.01, 3.0)
	centre += before - _to_world(pos)
	queue_redraw()


func _origin() -> Vector2:
	return Vector2(size.x*0.5+minf(212.0,size.x*0.23),size.y*0.5)

func _to_world(s: Vector2) -> Vector2:
	return centre + (s - _origin()) / zoom


func _to_screen(w: Vector2) -> Vector2:
	return (w - centre) * zoom + _origin()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.17, 0.2, 0.17))
	if game == null:
		return
	var m: Dictionary = game.meta
	draw_set_transform(_origin() - centre * zoom, 0.0, Vector2(zoom, zoom))
	draw_texture_rect(game.water_map_tex, Rect2(Vector2(m.x0, m.z0), Vector2(m.w, m.h)), false)
	var nav: Nav = game.nav
	if nav != null and nav.ready:
		for c in [4, 3, 2, 1, 0]:
			if c == 4 and zoom < 0.15:
				continue
			if c == 3 and zoom < 0.04:
				continue
			var L: PackedVector2Array = nav.lines[c]
			if not L.is_empty():
				var ink: Color = ROAD_COLS[c]
				if c>=3: ink = Color("#687470") if zoom<0.3 else Color("#a7afac")
				draw_multiline(L,ink,ROAD_W[c]/zoom*(1.0+minf(zoom,1.0)))
	if game.route_pts.size() > 1:
		draw_polyline(game.route_pts, Color("#082746"), 9.0 / zoom)
		draw_polyline(game.route_pts, Color("#30bdff"), 5.0 / zoom)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var font := get_theme_default_font()
	if nav != null and nav.ready:
		var taken: Array[Rect2] = [Rect2(0,0,440,size.y),Rect2(size.x-200,size.y-75,200,75)]
		var here: Vector3 = _veh().global_position
		taken.append(Rect2(_to_screen(Vector2(here.x,here.z))-Vector2(17,17),Vector2(34,34)))
		if game.dest != null: taken.append(Rect2(_to_screen(game.dest)-Vector2(15,15),Vector2(30,30)))
		_draw_events(font, taken)        # first: the place names then keep off these
		_draw_fuel(font, taken)
		for priority in [true,false]:
			for p in nav.places:
				var k: String = p[1]
				if k == "fuel": continue      # _draw_fuel()
				var key: bool = NOTES.has(p[0]) or k=="hospital" or k=="station"
				if key!=priority: continue
				if not key and (zoom<0.16 or (zoom<0.5 and k not in ["landmark","shopping"])): continue
				var sp := _to_screen(p[2])
				if sp.x<440 or sp.x>size.x-30 or sp.y<18 or sp.y>size.y-18: continue
				var width := font.get_string_size(p[0],HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
				var rect := Rect2(sp-Vector2(7,12),Vector2(width+24,24))
				if rect.end.x>size.x-5: continue
				var blocked := false
				for box in taken:
					if box.intersects(rect):
						blocked=true
						break
				if blocked: continue
				taken.append(rect.grow(4))
				draw_rect(rect,Color(0.045,0.085,0.12,0.88))
				draw_circle(sp,4.0,KIND_COLS.get(k,Color.WHITE))
				draw_string(font,sp+Vector2(9,5),p[0],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
	if game.dest != null:
		var dp := _to_screen(game.dest)
		draw_circle(dp, 9.0, Color(0.9, 0.15, 0.15))
		draw_circle(dp, 4.0, Color.WHITE)
	var cp: Vector3 = _veh().global_position
	var f: Vector3 = _veh().fwd()
	var c := _to_screen(Vector2(cp.x, cp.z))
	var ang := atan2(f.x, -f.z)
	var arrow := PackedVector2Array([Vector2(0, -13), Vector2(9, 10), Vector2(0, 5), Vector2(-9, 10)])
	for i in arrow.size():
		arrow[i] = c + arrow[i].rotated(ang)
	draw_colored_polygon(arrow, Color(0.95, 0.2, 0.2))
	draw_polyline(arrow + PackedVector2Array([arrow[0]]), Color.WHITE, 2.0)
	# scale bar
	var metres := 1000.0 if zoom < 0.2 else (200.0 if zoom < 1.0 else 50.0)
	var bl := metres * zoom
	draw_line(Vector2(size.x - 40 - bl, size.y - 40), Vector2(size.x - 40, size.y - 40), Color.WHITE, 3.0)
	draw_string(font, Vector2(size.x - 40 - bl, size.y - 48), ("%d m" % metres) if metres < 1000 else "1 km", HORIZONTAL_ALIGNMENT_LEFT, -1, 14)


## 2.1: where the time trials start, tonight's meet and the speed cameras (each module gives its own markers), and the
## line of the trial being run.
func _draw_events(font: Font, taken: Array[Rect2]) -> void:
	var tt = game.get("time_trials")
	if tt != null:
		if tt.running():
			var line: PackedVector2Array = tt.route_points(str(tt.current.id)).duplicate()
			for i in line.size():
				line[i] = _to_screen(line[i])
			if line.size() > 1:
				draw_polyline(line, Color(1.0, 0.75, 0.2, 0.9), 4.0)
		for mk in tt.get_map_markers():
			_marker(font, mk, 7.0, true, taken)
	var ks = game.get("karts")
	if ks != null: _marker(font, ks.get_map_marker(), 7.0, true, taken)
	var nm = game.get("night_meet")
	if nm != null:
		var mk: Dictionary = nm.get_map_marker()      # {} unless a meet is on tonight
		if not mk.is_empty():
			_marker(font, mk, 7.0, true, taken)
	var sc = game.get("speed_cameras")
	if sc != null and zoom > 0.08:
		for mk in sc.get_map_markers():
			_marker(font, mk, 4.0, false, taken)


## What people type when they look for one.
func _fuel_word(q: String) -> bool:
	if q.length() < 3: return false
	for t: String in ["fuel station", "petrol station", "diesel", "filling station", "gas station", "forecourt"]:
		if t.begins_with(q): return true
	return false


## The fuel stations: a small pump on a dark plate, with the name when the map is close enough.
func _draw_fuel(font: Font, taken: Array[Rect2]) -> void:
	if zoom < 0.045: return
	var u := clampf(zoom * 60.0, 5.0, 9.0)
	for p in game.nav.places:
		if p[1] != "fuel": continue
		var at := _to_screen(p[2])
		if at.x < 440.0 or at.x > size.x - 8.0 or at.y < 8.0 or at.y > size.y - 8.0: continue
		var plate := Rect2(at - Vector2(u, u), Vector2(u, u) * 2.0)
		draw_rect(plate.grow(1.0), Color(0.95, 0.75, 0.3))
		draw_rect(plate, Color(0.05, 0.16, 0.12))
		var ink := Color(1.0, 0.93, 0.75)
		draw_rect(Rect2(at + Vector2(-0.55, -0.65) * u, Vector2(0.75, 1.3) * u), ink)
		draw_rect(Rect2(at + Vector2(-0.4, -0.48) * u, Vector2(0.45, 0.35) * u), Color(0.05, 0.16, 0.12))
		draw_polyline(PackedVector2Array([at + Vector2(0.2, 0.1) * u, at + Vector2(0.42, 0.15) * u, at + Vector2(0.45, 0.5) * u, at + Vector2(0.65, 0.45) * u, at + Vector2(0.65, -0.3) * u, at + Vector2(0.4, -0.6) * u]), ink, maxf(1.0, u * 0.14))
		taken.append(plate.grow(2.0))
		if zoom < 0.3: continue
		var w := font.get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 12.0
		var rect := Rect2(at + Vector2(u + 4.0, -12.0), Vector2(w, 24.0))
		if rect.end.x > size.x - 5.0: rect.position.x = at.x - u - 4.0 - w
		var clear := true
		for box in taken: clear = clear and (box == taken[-1] or not box.intersects(rect))
		if not clear: continue
		taken.append(rect.grow(2.0))
		draw_rect(rect, Color(0.045, 0.085, 0.12, 0.88))
		draw_string(font, rect.position + Vector2(6.0, 17.0), p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


func _marker(font: Font, mk: Dictionary, r: float, label: bool, taken: Array[Rect2]) -> void:
	var p := _to_screen(mk.pos)
	if p.x < 440.0 or p.x > size.x or p.y < 0.0 or p.y > size.y:
		return
	draw_circle(p, r + 2.0, Color(0.045, 0.085, 0.12, 0.9))
	draw_circle(p, r, mk.color)
	taken.append(Rect2(p - Vector2(r + 2.0, r + 2.0), Vector2(r + 2.0, r + 2.0) * 2.0))
	if not label or zoom <= 0.05:
		return
	# the name to the right, else to the left, above or below, wherever nothing is written yet
	var w := font.get_string_size(str(mk.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 12.0
	for at: Vector2 in [Vector2(r + 4.0, -12.0), Vector2(-r - 4.0 - w, -12.0), Vector2(-w * 0.5, -r - 28.0), Vector2(-w * 0.5, r + 4.0)]:
		var rect := Rect2(p + at, Vector2(w, 24.0))
		if rect.position.x < 440.0 or rect.end.x > size.x - 5.0:
			continue
		var blocked := false
		for box in taken:
			if box.intersects(rect):
				blocked = true
				break
		if blocked:
			continue
		taken.append(rect.grow(2.0))
		draw_rect(rect, Color(0.045, 0.085, 0.12, 0.88))
		draw_string(font, rect.position + Vector2(6.0, 17.0), str(mk.label), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, mk.color)
		return


## The car, or the boat the player is driving (main.map_vehicle(), 2.0.0).
func _veh() -> Node3D:
	return game.map_vehicle() if game.has_method("map_vehicle") else game.car
