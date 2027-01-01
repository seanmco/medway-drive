extends Node
## The lock-up (STORY_MODE "How missions play" 7, Payout: "money left after the crew's cut buys cars, a garage,
## and the next job"). Coty's Lock-up is Kit's rented unit in the row of lock-up garages off Hilltop Road,
## Frindsbury, Strood (two OpenStreetMap building=garages rows facing each other across a lane, tile t_-2_-2;
## the business name is invented). Walk or drive in and a menu opens: buy cars (CarModel styles, PRICES), take
## an owned car out, repair the car you came in, respray it. Money is the story slot's (scripts/missions.gd);
## owned cars are kept in the same story save under "garage", so they belong to that slot like the money.
##
## ======================================== INTEGRATION (main.gd) ========================================
## 1. Preload and field:   const Garage = preload("res://scripts/garage.gd")      var garage: Node
## 2. In _setup_story() (main.gd:3733), after `missions.setup(self)`:
##        garage = Garage.new(); garage.name = "Garage"; add_child(garage); garage.setup(self)
##    setup(game) reads game.missions (money and the story save), game.car, game.player, game.car_entry,
##    game.interact (the on-foot "Open the lock-up" prompt) and game.nearest_road (ground height); all optional.
##    It adds the sign and the bay marking under `game` (Node3D) and its menu on its own CanvasLayer (layer 6).
## 3. Minimap: in _draw_minimap_extras() (main.gd, the MissionMarks overlay), next to the story spots:
##        if garage != null:
##            var gq: Vector2 = garage.map_pos() - c2
##            if gq.length() < 900.0:
##                ov.draw_rect(Rect2(gq - Vector2(12, 12), Vector2(24, 24)), Garage.MAP_COLOUR)
##    (the big map can draw the same point with its own transform; label Garage.NAME).
## 4. _show_menu() (main.gd:1325) and every teleport: garage.close_menu() (harmless when shut).
## 5. Nothing per frame; no input actions of its own: "interact" (E) opens it on foot, stopping in the bay opens
##    it in a car, and ui_cancel (Esc) or the Leave button shuts it (Esc is eaten so the pause menu stays shut).
## Owners of other files (exact changes, all optional, the lock-up works without them):
##   scripts/settings.gd new_save(): add  "garage": {}  to the fresh dictionary, and in upgrade_save() add
##        if typeof(d.get("garage")) != TYPE_DICTIONARY: d["garage"] = {}
##     (missing keys are already kept as they are; this only gives old saves the right shape).
##   scripts/missions.gd: none. Used: save (Dictionary), money(), _set_money(v), _write_save(), active.
##   scripts/savegame.gd: none needed (the game save keeps the car's style and paint; owned cars live in the
##     story slot). Optional: keep the car's damage too: in the "car" entry write "damage": game.car.damage, and
##     in apply() after set_style:  game.car.damage = float(d.car.get("damage", 0.0))
## Headless test: godot --headless --path . --script res://tools/garage_test.gd
## Cost: a 2-D distance check five times a second; the menu exists only while open.
## =========================================================================================================

const SlantButton = preload("res://scripts/slant_button.gd")
const Layers = preload("res://scripts/layers.gd")
const Mods = preload("res://scripts/vehicle_mods.gd")
const TyreDamage = preload("res://scripts/tyre_damage.gd")
const TuningUi = preload("res://scripts/tuning_ui.gd")      # the look of the buttons

signal opened
signal closed
signal bought(style: String, price: int)
signal repaired(cost: int)
signal resprayed
signal car_taken(style: String)

const NAME := "Coty's Lock-up"
const MAP_COLOUR := Color(0.35, 0.9, 0.6)
## In front of our door on the north row (its south face runs (-1951.7, -1865.2) to (-1921.8, -1869.4)).
const DOOR := Vector2(-1940.0, -1868.4)
## Where a car comes out: the middle of the lane, pointing east to its open end.
const BAY := Vector2(-1935.0, -1871.6)
const BAY_DIR := Vector2(0.987, -0.16)
const ZONE_R := 8.0               # the menu opens in here
const CAR_NEAR := 30.0            # the car you came in counts as "here" for repairs within this of the bay
const STOP_SPEED := 2.0           # m/s: in a car, the menu opens once you are this slow in the zone
const BAY_CLEAR := 3.5            # on foot this close to the bay when a car comes out: moved to the door
const CHECK_DT := 0.2

## Price of each drivable style in pounds (as data/cars/*.tres). Mission payouts so far run £7 to £150 a job.
const PRICES := {"hatch": 400, "fiesta": 900, "civic": 1500, "estate": 1600, "golf": 1800, "van": 2200,
	"suv": 2600, "gt": 9000, "wedge": 18000,
	"saloon": 550, "city": 650, "mini": 800, "smallvan": 1100, "hothatch": 2400, "pickup": 2800,
	"coupe": 4200, "tuner": 5200, "executive": 5200}
const START_CAR := "civic"        # main.gd's car is a civic; every story slot starts owning it
const REPAIR_PER_POINT := 3       # £ per point of damage
const WRECK_REPAIR := 450         # £ to rebuild a wrecked car
const TYRE_COST := 60             # £ for a new tyre in place of a burst one
const RESPRAY := 60
## Respray colours (sRGB, as CarModel styles give theirs).
const PAINTS := ["#e8e8ea", "#1f5fbf", "#b0121b", "#2c3e50", "#3a3d42", "#e6b800", "#1d6b4f", "#6b0508", "#101012"]

var game: Node = null
var store := {}                   # the garage data when there is no missions node (tests, free roam headless)
var wallet := 0                   # money when there is no missions node
var is_open := false
var _saved_hold := false          # phone.gd hold, as it was
var _quiet_until := 0     # no focus tick before this (ms): opening or redrawing the menu moves the focus itself
var message := ""                 # last result line shown in the menu
var _armed := true                # opens automatically on entering the zone; re-armed on leaving it
var _check_t := 0.0
var _prompt_id := -1
var _y := NAN
var _layer: CanvasLayer = null
var _list: VBoxContainer = null
var _title: Label = null
var _msg: Label = null
var _first_button: Button = null
var _saved_control := true
var _saved_auto := false
var _in_car := false              # the menu was opened from the driver's seat (close_menu undoes what open did)
var _dress: Node3D = null


func setup(g: Node) -> void:
	game = g
	data()          # make sure the save has the garage's shape
	var it = g.get("interact") if g != null else null
	if it != null and it.has_method("add"):
		_prompt_id = it.add({"pos": door_pos(), "text": "Open the lock-up", "radius": 2.2,
			"callback": func(_id: int) -> void: open_menu()})
	if g is Node3D:
		_dress = _make_dressing()
		g.add_child(_dress)


## Tile key's ground is in (main._tile_ready): the prompt and the signs, made at start-up on the survey, go to the
## ground as drawn.
func tile_ready(key: String) -> void:
	if key != "%d_%d" % [floori(DOOR.x / Terrain.TILE), floori(DOOR.y / Terrain.TILE)] or _dress == null:
		return
	var it = game.get("interact")
	if it != null and it.items.has(_prompt_id):
		it.items[_prompt_id].pos = door_pos()
	_dress.queue_free()
	_dress = _make_dressing()
	game.add_child(_dress)


# ---------- the data (inside the story save) ----------

## {"owned": [{"style", "paint": [] or [r, g, b] linear, "damage", "mods": vehicle_mods.gd to_dict(), {} or missing:
## standard}], "current": index of the owned car being driven or -1}. Lives in missions.save["garage"]; created on
## first use with the starting car.
## Two marks on the car itself go with it: "lockup_i", which of these it is (-1: none of them), and "lockup_parts",
## that the parts on it are the ones in this list (not free roam's free ones).
func data() -> Dictionary:
	var ms = _missions()
	var d: Dictionary
	if ms != null:
		var sv = ms.get("save")
		if not sv is Dictionary:
			return store
		if not (sv as Dictionary).has("garage") or typeof(sv["garage"]) != TYPE_DICTIONARY:
			sv["garage"] = {}
		d = sv["garage"]
	else:
		d = store
	if not d.has("owned") or typeof(d.owned) != TYPE_ARRAY:
		d["owned"] = [{"style": START_CAR, "paint": [], "damage": 0.0, "mods": {}}]
		d["current"] = 0
	if not d.has("current"):
		d["current"] = 0
	d.current = int(d.current)
	return d


func owned() -> Array:
	return data().owned


func owns(style: String) -> bool:
	for e in owned():
		if str(e.style) == style:
			return true
	return false


func money() -> int:
	var ms = _missions()
	return int(ms.money()) if ms != null else wallet


func _set_money(v: int) -> void:
	var ms = _missions()
	if ms != null:
		ms._set_money(v)
	else:
		wallet = v


func _save() -> void:
	var ms = _missions()
	if ms != null and ms.has_method("_write_save"):
		ms._write_save()


func _missions() -> Node:
	if game == null:
		return null
	var ms = game.get("missions")
	return ms if ms is Node and ms.has_method("money") else null


static func price(style: String) -> int:
	return int(PRICES.get(style, -1))


static func repair_cost(damage: float, wrecked: bool, flats := 0) -> int:
	if wrecked:
		return WRECK_REPAIR + flats * TYRE_COST
	return int(ceil(clampf(damage, 0.0, 100.0) * REPAIR_PER_POINT)) + flats * TYRE_COST


static func style_name(style: String) -> String:
	return str(CarModel.spec(style).get("name", style))


## Styles on sale, cheapest first (drivable ones with a price).
static func for_sale() -> Array:
	var out: Array = []
	for s in PRICES:
		if CarModel.STYLES.has(s):
			out.append(s)
	out.sort_custom(func(a, b): return price(a) < price(b))
	return out


## Is a mission on? The lock-up does no business mid-job (the mission may be relying on the car).
func busy() -> bool:
	var ms = _missions()
	if ms == null:
		return false
	var a = ms.get("active")
	return a is Dictionary and not (a as Dictionary).is_empty()


# ---------- what the menu does ----------

## Buy a style into the lock-up. Returns "" or the reason it cannot be done.
func buy(style: String) -> String:
	var p := price(style)
	if p < 0 or not CarModel.STYLES.has(style):
		return "Not for sale"
	if owns(style):
		return "Already in the lock-up"
	if busy():
		return "Not during a job"
	if money() < p:
		return "Not enough money (£%d)" % p
	_set_money(money() - p)
	owned().append({"style": style, "paint": [], "damage": 0.0, "mods": {}})
	_save()
	message = "Bought the %s for £%d. It's in the lock-up." % [style_name(style), p]
	bought.emit(style, p)
	return ""


## The player's car is one of ours: keep its damage in the list (called whenever the menu opens and before a swap).
func sync_current() -> void:
	var d := data()
	var c := _car()
	if c == null:
		return
	if c.has_meta("lockup_i"):
		d.current = int(c.get_meta("lockup_i"))      # car_entry.gd: which of ours it is, or -1
	var i := int(d.current)
	if i < 0 or i >= d.owned.size() or str(d.owned[i].style) != str(c.get("style")):
		# driving something that is not ours (taken in the street): match by style if we own one like it
		d.current = -1
		return
	d.owned[i].damage = 100.0 if bool(c.get("wrecked")) else float(c.get("damage"))
	d.owned[i].paint = _paint_arr(c.get("paint"))
	d.owned[i]["tyres"] = _tyres(c).to_mask()
	if c.get("fuel") != null: d.owned[i]["fuel"] = snappedf(float(c.fuel), 0.001)
	# only parts that came from this list go back to it (the nitrous and the rounds left): free roam starts in a
	# standard car, and its free overlay fits what it likes; neither may be written over what was paid for
	if bool(c.get_meta("lockup_parts", false)):
		var m = c.get("mods")
		d.owned[i]["mods"] = m.to_dict() if m != null and not m.is_stock() else {}


## Swap the player's car for owned car i (the one now driven goes into the lock-up). On foot the car comes out
## into the bay; in a car it is swapped where it stands. Returns "" or the reason.
func take_out(i: int) -> String:
	var d := data()
	if i < 0 or i >= d.owned.size():
		return "No such car"
	if busy():
		return "Not during a job"
	if i == int(d.current):
		return "You're in it"
	var c := _car()
	sync_current()
	var e: Dictionary = d.owned[i]
	d.current = i
	if c != null:
		var col := _paint_col(e.get("paint", []))
		c.set_style(str(e.style), col)
		c.set_meta("lockup_i", i)
		c.set_meta("lockup_parts", true)
		var md = e.get("mods")
		if c.has_method("set_mods") and md is Dictionary and not (md as Dictionary).is_empty():
			c.set_mods(Mods.from_dict(md))
		var ce = game.get("car_entry")
		if ce != null and ce.has_method("disown_shells"):
			ce.disown_shells(i)       # it was left in the street: this is that car, fetched back
		if not _driving():
			_clear_bay()
			var y := _ground_y(BAY)
			c.place(Vector3(BAY.x, y + 0.6, BAY.y), Vector3(BAY_DIR.x, 0.0, BAY_DIR.y))
		var dm := clampf(float(e.get("damage", 0.0)), 0.0, 100.0)
		c.set("damage", dm)
		c.set("wrecked", dm >= 100.0)
		_tyres(c).from_mask(int(e.get("tyres", 0)))
		if c.get("fuel") != null: c.fuel = clampf(float(e.get("fuel", 1.0)), 0.0, 1.0)
	_save()
	message = "The %s is out in the lane." % style_name(str(e.style))
	car_taken.emit(str(e.style))
	return ""


## Repair the car you came in (it must be near the bay). Returns "" or the reason.
func repair() -> String:
	var c := _car()
	if c == null or not car_here():
		return "Bring the car to the lock-up"
	if busy():
		return "Not during a job"
	var cost := repair_cost(float(c.get("damage")), bool(c.get("wrecked")), _tyres(c).flat_count())
	if cost <= 0:
		return "Nothing to fix"
	if money() < cost:
		return "Not enough money (£%d)" % cost
	_set_money(money() - cost)
	c.repair()
	sync_current()
	_save()
	message = "Repaired for £%d." % cost
	repaired.emit(cost)
	return ""


## Respray the car you came in with the next colour in PAINTS. Returns "" or the reason.
func respray() -> String:
	var c := _car()
	if c == null or not car_here():
		return "Bring the car to the lock-up"
	if busy():
		return "Not during a job"
	if bool(c.get("wrecked")):
		return "Repair it first"
	if bool(CarModel.spec(str(c.get("style"))).get("unlisted", false)):
		return "Nobody here will paint a police car"      # its livery is fixed: the money would buy nothing
	if money() < RESPRAY:
		return "Not enough money (£%d)" % RESPRAY
	_set_money(money() - RESPRAY)
	var cur := _paint_arr(c.get("paint"))
	var k := 0
	for j in PAINTS.size():
		var pc := Color.html(PAINTS[j]).srgb_to_linear()
		if cur.size() == 3 and absf(pc.r - float(cur[0])) < 0.01 and absf(pc.g - float(cur[1])) < 0.01 and absf(pc.b - float(cur[2])) < 0.01:
			k = (j + 1) % PAINTS.size()
			break
	var col := Color.html(PAINTS[k]).srgb_to_linear()
	var dm := float(c.get("damage"))
	var keep = c.get("mods")
	var ours := bool(c.get_meta("lockup_parts", false))
	var flats: int = _tyres(c).to_mask()
	c.set_style(str(c.get("style")), col)
	if keep != null:
		c.set_mods(keep)
	c.set_meta("lockup_parts", ours)
	c.set("damage", dm)
	_tyres(c).from_mask(flats)      # paint does not mend a tyre
	sync_current()
	_save()
	message = "Resprayed for £%d." % RESPRAY
	resprayed.emit()
	return ""


## On foot in the bay when a car comes out into it: step back to the door first (the car would land on you).
func _clear_bay() -> void:
	var p = game.get("player") if game != null else null
	if not (p is Node3D) or not p.has_method("place") or not bool(p.get("active")):
		return
	var pp := (p as Node3D).global_position
	if Vector2(pp.x, pp.z).distance_to(BAY) > BAY_CLEAR:
		return
	var to := BAY - DOOR
	p.place(Vector3(DOOR.x, _ground_y(DOOR) + 0.05, DOOR.y), atan2(-to.x, -to.y))


static func _paint_arr(p) -> Array:
	if p is Color and (p as Color).r >= 0.0:
		return [snappedf(p.r, 0.0001), snappedf(p.g, 0.0001), snappedf(p.b, 0.0001)]
	return []


static func _paint_col(a) -> Color:
	if a is Array and (a as Array).size() == 3:
		return Color(float(a[0]), float(a[1]), float(a[2]))
	return Color(-1, 0, 0)


## The tuning bay (scripts/tuning_ui.gd), if the game has one.
func _tuning() -> Node:
	var t = game.get("tuning") if game != null else null
	return t if t is Node and is_instance_valid(t) and t.has_method("open") else null


## The car's burst tyres (car.gd `tyres`); a car without them has four good ones.
func _tyres(c: Node) -> TyreDamage:
	var t = c.get("tyres")
	return t if t is TyreDamage else TyreDamage.new()


func _car() -> Node:
	if game == null:
		return null
	var c = game.get("car")
	return c if c is Node and is_instance_valid(c) else null


func _driving() -> bool:
	var ce = game.get("car_entry") if game != null else null
	if ce != null and ce.has_method("driving"):
		return ce.driving()
	return false


func car_here() -> bool:
	var c := _car() as Node3D
	if c == null:
		return false
	return Vector2(c.global_position.x, c.global_position.z).distance_to(BAY) <= CAR_NEAR


# ---------- where ----------

func map_pos() -> Vector2:
	return DOOR


func get_map_marker() -> Dictionary:
	return {"pos": DOOR, "label": NAME, "color": MAP_COLOUR, "goal": false}


func _ground_y(p: Vector2) -> float:
	if game != null and game.has_method("nearest_road"):
		var n: Dictionary = game.nearest_road(p, 1)
		if not n.is_empty() and n.has("h") and (n.point as Vector2).distance_to(p) < 12.0:
			return float(n.h)
	return Terrain.ground(p.x, p.y)


func door_pos() -> Vector3:
	return Vector3(DOOR.x, Terrain.ground(DOOR.x, DOOR.y) + 0.9, DOOR.y)


## Where the player is (on foot or in the car), and how fast.
func _player_state() -> Array:
	if game == null:
		return [Vector3.INF, 0.0]
	if _driving():
		var c := _car() as RigidBody3D
		if c == null:
			return [Vector3.INF, 0.0]
		return [c.global_position, c.linear_velocity.length()]
	var p = game.get("player")
	if p is Node3D:
		return [(p as Node3D).global_position, 0.0]
	return [Vector3.INF, 0.0]


func in_zone(pos: Vector3) -> bool:
	return Vector2(pos.x, pos.z).distance_to((DOOR + BAY) * 0.5) <= ZONE_R


func _process(dt: float) -> void:
	if game == null or is_open:
		return
	_check_t -= dt
	if _check_t > 0.0:
		return
	_check_t = CHECK_DT
	if game.get("playing") == false:
		return
	var st := _player_state()
	var pos: Vector3 = st[0]
	if not pos.is_finite():
		return
	var inside := in_zone(pos)
	if not inside:
		if Vector2(pos.x, pos.z).distance_to((DOOR + BAY) * 0.5) > ZONE_R + 3.0:
			_armed = true
		return
	if _armed and float(st[1]) < STOP_SPEED and not busy():
		_armed = false
		open_menu()


# ---------- the menu ----------

func open_menu() -> void:
	if is_open:
		return
	is_open = true
	_armed = false
	sync_current()
	var p = game.get("player") if game != null else null
	if p != null and "control_enabled" in p:
		_saved_control = p.control_enabled
		p.control_enabled = false
		if p.has_method("capture_mouse"):
			p.capture_mouse(false)
	var c := _car()
	_in_car = c != null and _driving()
	if _in_car:
		_saved_auto = bool(c.get("auto_input"))
		c.set("auto_input", true)
		c.set("throttle_in", 0.0)
		c.set("steer_in", 0.0)
		c.set("brake_in", 1.0)
		c.set("handbrake", true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# the pad's arrows walk through this menu: they must not open the phone as well
	var ph = game.get("phone") if game != null else null
	if ph is Node and is_instance_valid(ph) and "hold" in ph:
		_saved_hold = bool(ph.get("hold"))
		ph.set("hold", true)
	_build_ui()
	opened.emit()


func close_menu() -> void:
	if not is_open:
		return
	is_open = false
	if _layer != null:
		_layer.queue_free()
		_layer = null
		_list = null
	var p = game.get("player") if game != null else null
	# undo what open_menu did, as it was then (a teleport may have moved the player in or out of the car since)
	var foot := not _in_car
	_in_car = false
	if p != null and "control_enabled" in p:
		p.control_enabled = _saved_control
		if foot and p.has_method("capture_mouse"):
			p.capture_mouse(true)
	var c := _car()
	if c != null and not foot:
		c.set("auto_input", _saved_auto)
		c.set("brake_in", 0.0)
		c.set("handbrake", false)
	message = ""
	closed.emit()
	# last: the tuning bay, which shuts on this signal, puts back what it found, which is this menu's hold
	var ph = game.get("phone") if game != null else null
	if ph is Node and is_instance_valid(ph) and "hold" in ph:
		ph.set("hold", _saved_hold)


## What the menu has no use for goes no further (as in tuning_ui.gd): no map, camera change or reset behind it.
func _shortcut_input(_e: InputEvent) -> void:
	if is_open:
		get_viewport().set_input_as_handled()


func _input(e: InputEvent) -> void:
	if is_open and (e.is_action_pressed("ui_cancel") or (InputMap.has_action(&"pause") and e.is_action_pressed(&"pause"))):
		_ui("back")
		close_menu()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 6
		_layer.name = "GarageMenu"
		add_child(_layer)
		var panel := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.07, 0.08, 0.92)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(18)
		panel.add_theme_stylebox_override("panel", sb)
		panel.set_anchors_preset(Control.PRESET_CENTER)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		panel.custom_minimum_size = Vector2(640, 520)
		_layer.add_child(panel)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		panel.add_child(vb)
		_title = Label.new()
		_title.add_theme_font_size_override("font_size", 26)
		vb.add_child(_title)
		_msg = Label.new()
		_msg.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
		_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(_msg)
		var sc := ScrollContainer.new()
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.follow_focus = true      # the pad and the arrow keys can reach the cars below the fold
		vb.add_child(sc)
		_list = VBoxContainer.new()
		_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.add_theme_constant_override("separation", 4)
		sc.add_child(_list)
		var leave := SlantButton.new()
		leave.text = "Leave"
		leave.pressed.connect(close_menu)
		_hook(leave, "back")
		vb.add_child(leave)
	_refresh_ui()


func _refresh_ui() -> void:
	if _list == null:
		return
	_quiet_until = Time.get_ticks_msec() + 250
	for ch in _list.get_children():
		ch.queue_free()
	_first_button = null
	_title.text = "%s    £%d" % [NAME, money()]
	_msg.text = ("Closed while you're on a job." if busy() else message)
	var c := _car()
	# the car you came in
	_heading("Your car")
	if c != null and car_here():
		var dm := float(c.get("damage"))
		var wr := bool(c.get("wrecked"))
		var cond := "wrecked" if wr else "%d%%" % roundi(100.0 - dm)
		if _tyres(c).flat_count() > 0:
			cond += ", %d flat" % _tyres(c).flat_count()
		var rc := repair_cost(dm, wr, _tyres(c).flat_count())
		_row("%s, condition %s" % [style_name(str(c.get("style"))), cond], [
			["Repair £%d" % rc if rc > 0 else "No repairs needed", rc <= 0 or money() < rc or busy(), func(): _act(repair())],
			["Respray £%d" % RESPRAY, wr or money() < RESPRAY or busy(), func(): _act(respray())],
			["Tune", wr or busy() or _tuning() == null, func(): _tuning().open(true)]])
	else:
		_row("Not here. Bring it to the lane to repair or respray it.", [])
	# the lock-up
	_heading("In the lock-up")
	var d := data()
	for i: int in (d.owned as Array).size():
		var e: Dictionary = d.owned[i]
		var cur: bool = i == int(d.current)
		var dm := float(e.get("damage", 0.0))
		var state := "wrecked" if dm >= 100.0 else "%d%%" % roundi(100.0 - dm)
		_row("%s, %s%s" % [style_name(str(e.style)), state, "  (driving)" if cur else ""],
			[["Take out", cur or busy(), func(): _act(take_out(i))]])
	# for sale
	_heading("For sale")
	for s in for_sale():
		if owns(s):
			continue
		var p := price(s)
		_row("%s   £%d" % [style_name(s), p], [["Buy", money() < p or busy(), func(): _act(buy(s))]])
	if _first_button != null and DisplayServer.get_name() != "headless":
		_first_button.grab_focus.call_deferred()


func _act(err: String) -> void:
	if err != "":
		message = err
		_ui("error")
	_refresh_ui()


## A menu sound through the game's audio manager (scripts/audio/audio_manager.gd ui(): "click", "back", "select",
## "error"). Silent when the game has none (tests).
func _ui(kind: String) -> void:
	var a = game.get("audio") if game != null else null
	if a != null and is_instance_valid(a) and a.has_method("ui"):
		a.ui(kind)


## Sounds for one button: kind when pressed, a tick when keyboard or pad focus moves to it. The "ui_sound" mark
## is the one main.gd's _hook_ui_sounds leaves, so a button is never given two clicks.
func _hook(b: BaseButton, kind := "click") -> void:
	if b.has_meta(&"ui_sound"):
		return
	b.set_meta(&"ui_sound", true)
	b.pressed.connect(_ui.bind(kind))
	b.focus_entered.connect(_focus_tick)


func _focus_tick() -> void:
	if Time.get_ticks_msec() >= _quiet_until and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_ui("select")


func _heading(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", MAP_COLOUR)
	_list.add_child(l)


## A line of text and buttons: [[label, disabled, Callable], ...].
func _row(text: String, buttons: Array) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hb.add_child(l)
	for b in buttons:
		var bt := SlantButton.new()
		bt.text = b[0]
		bt.disabled = b[1]
		bt.pressed.connect(b[2])
		_hook(bt)
		hb.add_child(bt)
		if _first_button == null and not bt.disabled:
			_first_button = bt
	_list.add_child(hb)


## Buttons in the open menu, by their text (tests and automation).
func menu_buttons() -> Array:
	var out: Array = []
	if _layer == null:
		return out
	var stack: Array = [_layer]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Button and not n.is_queued_for_deletion():
			out.append(n)
		for ch in n.get_children():
			if not ch.is_queued_for_deletion():
				stack.append(ch)
	return out


# ---------- in the world ----------

## A painted sign over our door and a box marked out on the lane where cars come out (no collision).
func _make_dressing() -> Node3D:
	var root := Node3D.new()
	root.name = "LockUp"
	var gy := Terrain.ground(DOOR.x, DOOR.y)
	var board := Label3D.new()
	board.text = "COTY'S\nLOCK-UP"
	board.font_size = 64
	board.pixel_size = 0.006
	board.modulate = Color(0.95, 0.9, 0.75)
	board.outline_modulate = Color(0.1, 0.1, 0.1)
	board.outline_size = 10
	# the row's south face turns 0.139 rad from due east; the sign faces the lane (+Z side)
	board.position = Vector3(DOOR.x, gy + 2.3, DOOR.y - 1.3)
	board.rotation.y = 0.139
	root.add_child(board)
	var bay := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.6, 0.02, 5.0)
	bay.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.8, 0.15, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bay.material_override = mat
	bay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bay.position = Vector3(BAY.x, Terrain.ground(BAY.x, BAY.y) + 0.05, BAY.y)
	bay.rotation.y = atan2(BAY_DIR.x, BAY_DIR.y)
	root.add_child(bay)
	return root
