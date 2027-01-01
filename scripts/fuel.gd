extends Node
## Fuel for the player's road car (2.9.0): the tank runs down, the gauge, filling at the 44 stations, the fuel can and the help.
##
## The level is a share of the tank, 0..1, and is kept on the car (car.gd `fuel`), so it goes where the car goes: a car left
## in the street (car_entry.gd, meta "fuel"), the lock-up's list (garage.gd "fuel"), the save (savegame.gd car.fuel). This
## node alone takes from it and adds to it, and only for game.car while the player sits in it: police, traffic, trains, karts
## and boats are other classes and know nothing of it.
##
## One key does everything, the one that gets in and out (E, pad B): a tap is still "get out" or "get in", holding it does
## what the prompt says. car_entry.gd asks take_key() first; a tap is handed back to it (car_entry.tap).
##
## Never stuck, whatever the player has:
##   on a job, a time trial or a street race the tank stops falling at FLOOR: a job never fails for want of fuel
##   at a pump without a pound: a quarter of a tank for nothing
##   anywhere else, engine dead: the can if he has one, else help comes, HELP_COST pounds, or free when he has not got that
##
## Cost: some sums a physics tick while driving; everything else ten times a second. The stations are in a grid made once;
## only the cell the car stands in is looked at, and only when the car stands.

const PlaySettings = preload("res://scripts/play_settings.gd")
const Controls = preload("res://scripts/controls.gd")
const Spec = preload("res://scripts/vehicle_spec.gd")

## Every car the player can drive: [kind, tank in litres (electric: kWh), engine size in litres, 0: what its spec says].
## The engine decides the thirst (see use()), the tank how long it lasts: all come to 20 to 30 minutes of ordinary driving.
## No car of the game is electric yet. One that is gets a row like ["electric", 36.0, 1.2] and charges at the same pumps.
static var cars := {
	"hatch": ["petrol", 38.0, 0.0], "city": ["petrol", 35.0, 0.0], "mini": ["petrol", 37.0, 0.0], "fiesta": ["petrol", 42.0, 0.0],
	"golf": ["petrol", 50.0, 0.0], "estate": ["petrol", 52.0, 0.0], "police": ["petrol", 55.0, 0.0], "saloon": ["petrol", 52.0, 0.0],
	"civic": ["petrol", 50.0, 0.0], "hothatch": ["petrol", 50.0, 0.0], "tuner": ["petrol", 55.0, 0.0], "coupe": ["petrol", 60.0, 0.0],
	"executive": ["petrol", 66.0, 0.0], "gt": ["petrol", 78.0, 0.0], "wedge": ["petrol", 85.0, 0.0],
	"suv": ["diesel", 50.0, 0.0], "van": ["diesel", 55.0, 0.0], "pickup": ["diesel", 57.0, 0.0], "smallvan": ["diesel", 45.0, 0.0],
}
const OTHER := ["petrol", 50.0, 0.0]
## name on the prompt, unit, row of the station's sign ("" : ELECTRIC_P), thirst beside petrol, filled in a second
const KINDS := {
	"petrol": {"name": "petrol", "unit": "litres", "row": "unleaded", "use": 1.0, "flow": 4.0},
	"diesel": {"name": "diesel", "unit": "litres", "row": "diesel", "use": 0.88, "flow": 4.0},
	"electric": {"name": "electricity", "unit": "kWh", "row": "", "use": 0.8, "flow": 3.0},
}
const ELECTRIC_P := 59.0          # pence a kWh: the signs have no row for it

## Litres a second of a 1.6 litre petrol engine: ticking over, for every m/s, and with the foot right down.
const IDLE := 0.002
const ROLL := 0.0011
const PUSH := 0.030
const PER_METRE := 0.0024         # ... a metre of ordinary driving, all in all (how much help is brought)

const LOW := 0.25
const LAST := 0.08
const COUGH := 0.02
const FLOOR := 0.03
const JOB_START := 0.5            # a story mission (and a try again) begins with at least this much
const CAN := 5.0                  # litres
const CAN_COST := 8.0             # pounds, without what is in it
const HELP_COST := 15
const TAP := 0.35                 # s: shorter is a tap
const HOLDS := {"can": 1.0, "pour": 2.0, "help": 2.0}
const REACH := 2.6                # metres from the car's side to the pump
const STILL := 0.5                # m/s
const CELL := 200.0

var game: Node = null
var car: Car = null
var has_can := false
var offer := ""                   # "", "fill", "free", "can", "pour", "help": what holding the key does now
var filling := false
var litres := 0.0                 # of this filling
var pence := 0.0
var price := 0.0                  # pence a litre at the pump the car stands at
var site := {}                    # the station the car stands at a pump of, {} when at none
var gauge: Control
var panel: PanelContainer
var label: Label
var bar: ProgressBar

var _credit := 0.0                # pence paid and not used: money goes in whole pounds
var _grid := {}                   # Vector2i -> [[site, pumps], ...]
var _seen := Vector3.INF          # where the pumps were last looked for
var _style := ""
var _kind := {}
var _tank := 50.0
var _k := 1.0
var _t := 0.0
var _down := false                # the key is ours
var _down_t := 0.0
var _spent := false               # this press has done its work
var _from := Vector3.ZERO
var _warned := 0                  # 0 none, 1 low, 2 nearly gone, 3 on the reserve
var _cough_t := 2.0
var _cut_t := 0.0


func setup(g: Node) -> void:
	game = g
	car = g.car
	for s: Dictionary in FuelStations.sites():
		var pumps := PackedVector3Array()
		var box := Rect2(s.x, s.z, 0.0, 0.0)
		for p: Array in s.parts:
			if p[0] == "pump":
				pumps.append(Vector3(s.x + p[1], s.y + p[2], s.z + p[3]))
				box = box.expand(Vector2(s.x + p[1], s.z + p[3]))
		box = box.grow(8.0)
		for i in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
			for j in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
				_grid.get_or_add(Vector2i(i, j), []).append([s, pumps])
	if g.missions: g.missions.mission_started.connect(_on_job)
	_build_ui()


# ---------- the sums ----------

static func row(style: String) -> Array:
	return cars.get(style, OTHER)


static func tank(style: String) -> float:
	return row(style)[1]


## How thirsty a car is beside a 1.6 litre petrol one.
static func thirst(style: String) -> float:
	var r := row(style)
	var size: float = r[2] if r[2] > 0.0 else (Spec.for_style(style) as Spec).engine_litres
	return float(KINDS[r[0]].use) * sqrt(size / 1.6)


## Litres a second at speed v (m/s) with the foot down by `push` (0..1).
static func use(style: String, v: float, push: float) -> float:
	return thirst(style) * (IDLE + ROLL * absf(v) + PUSH * push)


## What is in a car found in the street: the same car always has the same, a third to nearly full.
static func found(at: Vector3) -> float:
	return 0.35 + 0.6 * float(absi(hash(Vector2i(roundi(at.x), roundi(at.z)))) % 1000) / 1000.0


## Pence a litre (kWh) at a station for a kind of car.
static func price_at(s: Dictionary, kind: String) -> float:
	var r: String = KINDS[kind].row
	return ELECTRIC_P if r == "" else float(s.price[r])


func on() -> bool:
	return PlaySettings.fuel


## A job, a trial or a race that must not end because the tank is empty.
func on_job() -> bool:
	if game.missions and game.missions.state == "running": return true
	return game.time_trials != null and game.time_trials.running() or game.night_meet != null and game.night_meet.racing()


## A new game: a full tank, no can.
func new_game() -> void:
	car.fuel = 1.0
	has_can = false
	_credit = 0.0
	_warned = 0


func _on_job(id: String) -> void:
	var m: Dictionary = game.missions.catalog.get(id, {})
	car.fuel = maxf(car.fuel, JOB_START if str(m.get("kind", "")) != "side" else FLOOR)


func _fit() -> void:
	if _style == car.style: return
	_style = car.style
	_kind = KINDS[row(_style)[0]]
	_tank = tank(_style)
	_k = thirst(_style)
	_seen = Vector3.INF          # another fuel, another price


func _money() -> int:
	return game.missions.money() if game.missions else 0


func _pay(pounds: int) -> void:
	if game.missions: game.missions._set_money(maxi(0, _money() - pounds))


# ---------- every tick ----------

func _physics_process(dt: float) -> void:
	if car == null: return
	if not on() or not game.playing or game.waiting_spawn:
		if car.engine_dead or car.engine_cut or offer != "" or gauge.visible or _down: _rest()
		return
	_fit()
	var in_car: bool = game.car_entry.driving() and not game.car_entry.in_boat()
	if in_car and not car.freeze and not car.wrecked:
		_burn(dt)
	else:
		car.engine_cut = false
	car.engine_dead = car.fuel <= 0.0
	if _down: _hold(dt, in_car)
	car.pump_hold = _down and not _spent
	_t -= dt
	if _t <= 0.0:
		_t = 0.1
		_look(in_car)


## Fuel is switched off, or nobody is playing.
func _rest() -> void:
	car.pump_hold = false
	car.engine_dead = false
	car.engine_cut = false
	_let_go()
	_offer("")
	gauge.visible = false


func _burn(dt: float) -> void:
	if car.fuel <= 0.0: return
	var v := car.linear_velocity.dot(car.fwd())
	var push := car.throttle_in
	if v < 0.5 and car.brake_in > 0.01 and not car.handbrake and not car.brake_hold: push = maxf(push, car.brake_in * 0.5)      # backing
	var left := car.fuel - _k * (IDLE + ROLL * absf(v) + PUSH * push) * dt / _tank
	if left < FLOOR and on_job():
		left = FLOOR
		if _warned < 3:
			_warned = 3
			_say("On the reserve. It will last until this is done.")
	car.fuel = maxf(0.0, left)
	# nearly empty: it misses a beat now and then
	_cut_t -= dt
	if car.fuel < COUGH:
		_cough_t -= dt
		if _cough_t <= 0.0:
			_cough_t = lerpf(0.7, 3.0, car.fuel / COUGH) * randf_range(0.7, 1.3)
			_cut_t = 0.25
			_sound("fx_sputter", -6.0)
	car.engine_cut = _cut_t > 0.0
	if car.fuel <= 0.0:
		car.engine_cut = false
		_sound("fx_sputter", 0.0)
		_say("Out of fuel. Let it roll to the side.")


func _sound(id: String, db: float) -> void:
	if game.audio: game.audio.play_at(id, car.global_position, db)


func _say(t: String) -> void:
	game._message(t)


# ---------- ten times a second: the gauge, the warnings, what the key does ----------

func _look(in_car: bool) -> void:
	gauge.visible = in_car
	if in_car:
		gauge.show_level(car.fuel, _kind.row == "")
		_warn()
	if filling: return
	var near := in_car or _beside_car()
	if not near or _busy() or car.linear_velocity.length() > STILL or car.wrecked:
		_offer("")
		return
	if car.global_position.distance_squared_to(_seen) > 0.0025: _find_pump()
	_offer(_what())


## Something else is open or going on.
func _busy() -> bool:
	return game.big_map.visible or game.aerial or game.director != null and game.director.active or get_tree().paused


## On foot, within reach of the car, with no other prompt showing.
func _beside_car() -> bool:
	if game.car_entry.state != game.car_entry.FOOT or not car.visible or game.interact.has_focus(): return false
	return _gap(game.player.global_position) < 1.6 and absf(game.player.global_position.y - car.global_position.y) < 2.0


## Metres from a point to the car's sides, on the ground.
func _gap(p: Vector3) -> float:
	var q := car.global_transform.affine_inverse() * p
	return Vector2(maxf(0.0, absf(q.x) - car._box.size.x * 0.5), maxf(0.0, absf(q.z) - car._box.size.z * 0.5)).length()


func _find_pump() -> void:
	_seen = car.global_position
	site = {}
	var best := REACH
	for e: Array in _grid.get(Vector2i(floori(_seen.x / CELL), floori(_seen.z / CELL)), []):
		for p: Vector3 in e[1]:
			if absf(p.y - _seen.y) > 2.5: continue
			var d := _gap(p)
			if d < best:
				best = d
				site = e[0]
	if not site.is_empty(): price = price_at(site, row(_style)[0])


func _what() -> String:
	if not site.is_empty():
		if car.fuel < 0.995:
			if _money() > 0 or _credit >= price * 0.1: return "fill"
			if car.fuel < LOW: return "free"
			return ""
		return "can" if not has_can and _kind.row != "" and _money() >= can_price() else ""
	if car.fuel > 0.0: return ""
	return "pour" if has_can and _kind.row != "" else "help"


func can_price() -> int:
	return ceili(CAN_COST + CAN * price / 100.0)


func _offer(what: String) -> void:
	if what == offer: return
	offer = what
	panel.visible = what != ""
	if what == "": return
	var t := ""
	match what:
		"fill": t = "%s: %s, %.1fp a %s" % ["Charge" if _kind.row == "" else "Fill up", _kind.name, price, "kWh" if _kind.row == "" else "litre"]
		"free": t = "No money? A quarter of a tank on the house"
		"can": t = "Buy a fuel can, %d litres: £%d" % [roundi(CAN), can_price()]
		"pour": t = "Pour in the fuel can"
		"help": t = "Call for fuel: " + ("£%d" % HELP_COST if _money() >= HELP_COST else "free, you have no money")
	label.text = "Hold %s   %s" % [Controls.key_name("enter_car"), t]
	bar.value = car.fuel if what in ["fill", "free"] else 0.0


func _warn() -> void:
	var is_now := 2 if car.fuel < LAST else (1 if car.fuel < LOW else 0)
	if is_now == 0: _warned = 0
	if is_now <= _warned or car.fuel <= 0.0: return
	_warned = is_now
	var n := nearest(false)
	if n.is_empty(): return
	_say("%s Nearest station: %s. The map has the way." % ["Almost empty!" if is_now == 2 else "Fuel is low.", _miles(n.d)])
	if is_now == 2 and game.audio: game.audio.play_ui("fx_overheat", -12.0)


static func _miles(d: float) -> String:
	return "%d yards" % (roundi(d * 1.094 / 50.0) * 50) if d < 400.0 else "%.1f miles" % (d / 1609.0)


# ---------- the key ----------

## car_entry.gd: the key has just gone down. True: it is ours until it is let go.
func take_key() -> bool:
	if offer == "" or _down: return _down
	_down = true
	_down_t = 0.0
	_spent = false
	_from = car.global_position
	return true


func _hold(dt: float, in_car: bool) -> void:
	if not Input.is_action_pressed("enter_car"):
		var tap := _down_t < TAP and not _spent
		_let_go()
		if tap: game.car_entry.tap = true
		return
	_down_t += dt
	if _spent or _down_t < TAP: return
	if car.linear_velocity.length() > STILL + 0.1 or car.global_position.distance_to(_from) > 0.5 or _busy() or offer == "" \
			or car.wrecked or not in_car and not _beside_car():
		_stop()
		return
	if offer in ["fill", "free"]:
		if not filling:
			filling = true
			litres = 0.0
			pence = 0.0
		_pour(dt)
		return
	bar.value = (_down_t - TAP) / (HOLDS[offer] - TAP)
	if _down_t >= HOLDS[offer]: _do(offer)


func _let_go() -> void:
	if filling: _stop()
	_down = false
	if offer not in ["", "fill", "free"]: bar.value = 0.0


## Ends this filling and this press.
func _stop(why := "") -> void:
	_spent = true
	if filling:
		filling = false
		if litres > 0.0:
			_say("%s%.1f %s, %s" % [why, litres, _kind.unit, "£%.2f" % (pence / 100.0) if pence > 0.0 else "on the house"])
			if game.missions: game.missions._write_save()       # the story's money lies in its slot
	offer = "-"                  # said again at the next look, as it is then
	_offer("")
	_t = 0.0                     # ... which is at once: a quick second press is not "get out"


func _pour(dt: float) -> void:
	var free := offer == "free"
	var most := (LOW + 0.005 if free else 1.0) - car.fuel
	var add := minf(float(_kind.flow) * dt, most * _tank)
	var why := "" if add < most * _tank else ("Full. " if not free else "")
	if not free:
		var cost := add * price
		while _credit < cost and _money() > 0:
			_pay(1)
			_credit += 100.0
		if _credit < cost:
			add = _credit / price
			cost = _credit
			why = "No money left. "
		_credit -= cost
		pence += cost
	litres += add
	car.fuel = minf(1.0, car.fuel + add / _tank)
	bar.value = car.fuel
	if why != "" or add >= most * _tank:
		if not free and most * _tank - add < 0.001: car.fuel = 1.0
		_stop(why)
	elif Engine.get_physics_frames() % 8 == 0:
		label.text = "%s   %.1f %s   %s" % [String(_kind.name).capitalize(), litres, _kind.unit, "free" if free else "£%.2f" % (pence / 100.0)]


func _do(what: String) -> void:
	match what:
		"can":
			_pay(can_price())
			has_can = true
			_say("The fuel can is in the boot.")
			if game.missions: game.missions._write_save()
		"pour":
			has_can = false
			car.fuel = minf(1.0, car.fuel + CAN / _tank)
			_say("%d litres in. That gets you to a station." % roundi(CAN))
		"help":
			var paid := _money() >= HELP_COST
			if paid: _pay(HELP_COST)
			var l := help_litres()
			car.fuel = minf(1.0, l / _tank)
			_say("%d %s, %s. Enough to reach a station." % [roundi(l), _kind.unit, "£%d" % HELP_COST if paid else "free"])
			if game.missions: game.missions._write_save()
	_warned = 2                  # not at once again what he knows
	_stop()


## Enough for the nearest station, by road about half as far again as it looks, and 5 litres at least.
func help_litres() -> float:
	_fit()
	var n := nearest(false)
	return clampf((n.d if not n.is_empty() else 0.0) * 1.7 * PER_METRE * _k, CAN, _tank * 0.8)


# ---------- the nearest station (when asked, never in a frame's own work) ----------

## {"site", "d" metres}: as the crow flies, or the shortest way by road of the four nearest (the river lies between many).
func nearest(by_road := true) -> Dictionary:
	var from: Vector3 = game.player.global_position if by_road and not game.car_entry.driving() else car.global_position
	var p := Vector2(from.x, from.z)
	var list := []
	for s: Dictionary in FuelStations.sites(): list.append([p.distance_to(Vector2(s.x, s.z)), s])
	if list.is_empty(): return {}
	list.sort_custom(func(a, b): return a[0] < b[0])
	var best := {"site": list[0][1], "d": list[0][0]}
	if not by_road or game.nav == null or not game.nav.ready: return best
	var f := car.fwd()
	var least := INF
	for e: Array in list.slice(0, 4):
		if e[0] > least: break
		var r: Dictionary = game.nav.route(p, Vector2(f.x, f.z).normalized(), Vector2(e[1].x, e[1].z))
		if not r.is_empty() and float(r.length) < least:
			least = r.length
			best = {"site": e[1], "d": least}
	return best


## The map's button: sat nav to the nearest station.
func guide() -> void:
	var n := nearest()
	if not n.is_empty(): game.set_destination(Vector2(n.site.x, n.site.z), String(n.site.name))


# ---------- looks ----------

func _build_ui() -> void:
	gauge = Gauge.new()
	gauge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	gauge.offset_left = -318; gauge.offset_top = -100; gauge.offset_right = -178; gauge.offset_bottom = -68      # above the phone's badge (phone.gd)
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge.visible = false
	game.hud.add_child(gauge)
	# the prompt: as interact.gd's, in the same place (never both: that one is for walkers and comes first)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", game._box(Color(0.05, 0.06, 0.08, 0.72), Color(0, 0, 0, 0), 0, 6))
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_left = -190; panel.offset_right = 190; panel.offset_top = -150; panel.offset_bottom = -96
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false
	game.hud.add_child(panel)
	var vb := VBoxContainer.new()
	panel.add_child(vb)
	label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	vb.add_child(label)
	bar = ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	vb.add_child(bar)


## A small pump (or a flash) and a bar with a mark at every quarter. Amber under a quarter, red and blinking when nearly empty.
class Gauge extends Control:
	var level := -1.0
	var electric := false
	var dim := false
	var _n := 0

	func show_level(v: float, is_electric: bool) -> void:
		_n += 1
		var blink := v < LAST and _n % 10 < 4
		if absf(v - level) < 0.005 and blink == dim and electric == is_electric and (v > 0.0) == (level > 0.0): return
		level = v
		dim = blink
		electric = is_electric
		queue_redraw()

	func _draw() -> void:
		var ink := Color(0.9, 0.9, 0.9)
		var col := ink
		if level < LAST: col = Color(1.0, 0.25, 0.15, 0.35 if dim else 1.0)
		elif level < LOW: col = Color(1.0, 0.7, 0.2)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.07, 0.72))
		var c := Vector2(17.0, size.y * 0.5)
		var u := 11.0
		if electric:
			draw_colored_polygon(PackedVector2Array([c + Vector2(0.25, -1.0) * u, c + Vector2(-0.6, 0.15) * u, c + Vector2(-0.05, 0.15) * u, c + Vector2(-0.25, 1.0) * u, c + Vector2(0.6, -0.2) * u, c + Vector2(0.05, -0.2) * u]), col)
		else:        # as on the map (bigmap.gd _draw_fuel)
			draw_rect(Rect2(c + Vector2(-0.7, -0.9) * u, Vector2(0.95, 1.8) * u), col)
			draw_rect(Rect2(c + Vector2(-0.5, -0.65) * u, Vector2(0.55, 0.5) * u), Color(0.05, 0.06, 0.07))
			draw_polyline(PackedVector2Array([c + Vector2(0.25, 0.1) * u, c + Vector2(0.5, 0.15) * u, c + Vector2(0.55, 0.7) * u, c + Vector2(0.85, 0.6) * u, c + Vector2(0.85, -0.4) * u, c + Vector2(0.5, -0.8) * u]), col, 1.6)
		var b := Rect2(36.0, 9.0, size.x - 46.0, size.y - 18.0)
		draw_rect(b, Color(1, 1, 1, 0.14))
		if level > 0.0: draw_rect(Rect2(b.position, Vector2(maxf(2.0, b.size.x * level), b.size.y)), col)
		for i in range(1, 4): draw_line(b.position + Vector2(b.size.x * i * 0.25, 0), b.position + Vector2(b.size.x * i * 0.25, b.size.y), Color(0, 0, 0, 0.6), 2.0)
		draw_rect(b, ink if level >= LAST else col, false, 1.5)
