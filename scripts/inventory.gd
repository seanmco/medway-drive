extends Node
## Inventory and torch (OWNER_REQUESTS_2_0 section 3). A grid of SLOTS slots (I opens it; Tab stays "Next
## weapon"): kit (the torch first), consumables, and the mission bag items from interact.gd's bag, all defined in
## data/items.json. Free roam: every kit item marked free_roam is always there to equip. Story mode: kit has to be
## bought at the hardware shop (scripts/shop.gd, Lantern & Lever Hardware in Strood) and is kept in the story slot
## (missions.save["inventory"], written with the slot like the garage's cars). The torch is a SpotLight3D in the
## figure's left hand (scripts/torch.gd); L switches it on and off; shadows only on High quality and up; batteries
## are optional (Settings [gameplay] torch_battery, off by default).
##
## ======================================== INTEGRATION ========================================
## main.gd (owner: integrator):
## 1. Preloads and fields:
##        const Inventory = preload("res://scripts/inventory.gd")
##        const Shop = preload("res://scripts/shop.gd")
##        var inventory: Node
##        var shop: Node
## 2. In _setup_story(), after `missions.setup(self)` (and after the garage if it is wired):
##        inventory = Inventory.new(); inventory.name = "Inventory"; add_child(inventory); inventory.setup(self)
##        shop = Shop.new(); shop.name = "Shop"; add_child(shop); shop.setup(self)
##    inventory.setup(game) reads game.player (.figure, .active, .control_enabled, capture_mouse()),
##    game.interact (bag), game.missions (save, money(), _set_money(), _write_save()), game.quality,
##    game.playing, game.car_entry (driving()); all optional. shop.setup(game) reads game.inventory, game.interact
##    (the "Go into Lantern & Lever Hardware" prompt), game.missions; it adds its sign under `game` (Node3D).
## 3. Story or free roam (kit is free in free roam, bought in story):
##        _start_story(): after `var ok: bool = missions.new_story(...) / continue_story(...)`:
##            inventory.set_story_mode(ok)
##        _start(i) (free roam start), at its top:     inventory.set_story_mode(false)
##        _continue_game(): before SaveGame.apply(...): inventory.set_story_mode(int(d.story.slot) > 0)
##    (set_story_mode(true) also re-reads the slot, so call it after missions.use_slot / new_story.)
##    (in _start_story put it before `if not ok: _start(0)`; _start(0) then sets free roam itself)
## 4. _show_menu(), as its FIRST lines (before it sets MOUSE_MODE_VISIBLE: closing puts the mouse back), and in
##    _reset_world_people() (so _start, _spawn_at / every teleport and _start_story):
##        if inventory: inventory.close_ui()
##        if shop: shop.close_menu()
## 5. Minimap (_draw_minimap_extras, after the story_spots loop; uses its ov and c2):
##        if shop != null:
##            var hq: Vector2 = shop.map_pos() - c2
##            if hq.length() < 900.0:
##                ov.draw_rect(Rect2(hq - Vector2(12, 12), Vector2(24, 24)), Shop.MAP_COLOUR)
## 6. End of _apply_quality(): if inventory: inventory.refresh_quality()  (it also polls once a second)
## export_presets.cfg: append ", data/items.json" to include_filter (see below).
## Blocks itself (no wiring): pause, phone/garage/shop open, director.active, on foot with control_enabled off.
## scripts/controls.gd ACTIONS (owner: integrator), add under "# whole game" / "# on foot":
##        ["inventory", "Inventory", [KEY_I], [], [], [], "play"],
##        ["torch", "Torch on / off", [KEY_L], [], [], [], "foot"],
##    (I and L are free in every context; Tab is weapon_next. No pad buttons are free; none given.)
##    inventory.gd ensure_actions() makes the same defaults if the rows are missing.
## scripts/savegame.gd (owner: integrator), so free roam keeps the held torch and the story copy rides along:
##    fresh():   "inventory": {},
##    capture(): var iv = game.get("inventory")
##               if iv != null and iv.has_method("to_save"): d.inventory = iv.to_save()
##    apply():   after the missions block:
##               var iv = game.get("inventory")
##               if iv != null and iv.has_method("from_save"): iv.from_save(d.get("inventory", {}))
##    (upgrade() already replaces a missing or wrong-typed key with fresh()'s {}.)
## scripts/settings.gd new_save() (optional): add  "inventory": {}  (data() makes it on first use anyway).
##    Optional setting: DEFAULTS "gameplay": {"torch_battery": false} and a toggle in the settings screen;
##    inventory reads Settings.cfg() [gameplay] torch_battery (default false) at setup and refresh_settings().
## export_presets.cfg include_filter: add  data/items.json  (else the exported game falls back to the torch only).
## Missions / stealth (optional): inventory.has_item("torch"), inventory.torch_lit(), signal torch_changed(lit).
##    A night stealth step can check has_item("torch") to hint "Buy a torch at Lantern & Lever Hardware".
## Headless test: godot --headless --path . --script res://tools/inventory_test.gd
## Cost: one SpotLight3D while the torch is lit; a few vector sums a frame while it is held; the UI exists only
## while open.
## ==============================================================================================

const Controls = preload("res://scripts/controls.gd")
const Settings = preload("res://scripts/settings.gd")
const TorchScript = preload("res://scripts/torch.gd")
const InventoryUI = preload("res://scripts/inventory_ui.gd")

signal changed
signal torch_changed(lit: bool)
signal ui_toggled(open: bool)

const ITEMS_PATH := "res://data/items.json"
const SLOTS := 12
const BATTERY_LIFE := 900.0       # seconds of light from full
const BATTERY_LOW := 0.15
const QUALITY_DT := 1.0
## [action, default key] (the rows the integrator adds to controls.gd ACTIONS must match; see INTEGRATION).
const ACTIONS := [["inventory", KEY_I], ["torch", KEY_L]]
## Used when data/items.json is missing (the exported game before its include filter is updated).
const FALLBACK := [{"id": "torch", "name": "Torch", "kind": "kit", "equip": "torch", "price": 25, "free_roam": true,
	"stack": 1, "light": {}, "desc": "A hand torch."}]

static var _defs := {}
static var _order: Array = []

var game: Node = null
var story_mode := false
var battery_enabled := false
var store := {}                   # inventory data in free roam (and with no missions node)
var story_store := {}             # story data when there is no missions node (tests)
var torch: TorchScript = null
var ui: Node = null
var message := ""                 # last result line (shown in the UI)
var _quality_t := 0.0
var _hand: Node3D = null


# ---------- item definitions ----------

static func load_defs(force := false) -> void:
	if not _defs.is_empty() and not force:
		return
	_defs = {}
	_order = []
	var list: Array = FALLBACK
	if FileAccess.file_exists(ITEMS_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(ITEMS_PATH))
		if d is Dictionary and d.get("items") is Array:
			list = d["items"]
	for it in list:
		if it is Dictionary and str(it.get("id", "")) != "":
			_defs[str(it.id)] = it
			_order.append(str(it.id))


static func def(id: String) -> Dictionary:
	load_defs()
	return _defs.get(id, {})


static func item_ids() -> Array:
	load_defs()
	return _order


static func kind(id: String) -> String:
	return str(def(id).get("kind", ""))


static func price(id: String) -> int:
	return int(def(id).get("price", 0))


static func stack(id: String) -> int:
	return maxi(1, int(def(id).get("stack", 1)))


## Items the hardware shop sells, in items.json order.
static func for_sale() -> Array:
	var out: Array = []
	for id in item_ids():
		if price(id) > 0 and kind(id) in ["kit", "consumable"]:
			out.append(id)
	return out


## The loot item a bag entry's name belongs to ("" when none matches).
static func loot_id(item_name: String) -> String:
	for id in item_ids():
		var d := def(id)
		if str(d.get("kind")) == "loot" and item_name in (d.get("match", []) as Array):
			return id
	return ""


# ---------- set-up ----------

func setup(g: Node) -> void:
	game = g
	load_defs()
	ensure_actions()
	refresh_settings()
	torch = TorchScript.new()
	refresh_quality()
	data()
	_refresh_hold()


static func ensure_actions() -> void:
	for a in ACTIONS:
		if InputMap.has_action(a[0]):
			continue
		InputMap.add_action(a[0], 0.2)
		var ev := InputEventKey.new()
		ev.physical_keycode = a[1]
		InputMap.action_add_event(a[0], ev)


func refresh_settings() -> void:
	battery_enabled = bool(Settings.cfg().get_value("gameplay", "torch_battery", false))


## Shadows on the beam at High quality and up (main.gd quality >= 2).
func refresh_quality() -> void:
	if torch == null:
		return
	var q = game.get("quality") if game != null else null
	torch.set_shadows(q != null and int(q) >= 2)


## Story mode: kit must be bought and is kept in the story slot. Free roam: free_roam kit is always there.
func set_story_mode(on: bool) -> void:
	story_mode = on
	data()
	var eq := equipped()
	if eq != "" and count(eq) <= 0:
		data().equipped = ""
		data().lit = false
	_refresh_hold()
	changed.emit()


# ---------- the data ----------

## {"owned": {id: count}, "equipped": id or "", "lit": bool, "battery": 0..1}. In story mode it lives in
## missions.save["inventory"] (read fresh each time: new_story() replaces the save Dictionary).
func data() -> Dictionary:
	var d: Dictionary = store
	if story_mode:
		d = story_store
		var ms = _missions()
		if ms != null:
			var sv = ms.get("save")
			if sv is Dictionary:
				if typeof(sv.get("inventory")) != TYPE_DICTIONARY:
					sv["inventory"] = {}
				d = sv["inventory"]
	if typeof(d.get("owned")) != TYPE_DICTIONARY:
		d["owned"] = {}
	if not d.has("equipped"):
		d["equipped"] = ""
	if not d.has("lit"):
		d["lit"] = false
	if not d.has("battery"):
		d["battery"] = 1.0
	return d


func _missions() -> Node:
	if game == null:
		return null
	var ms = game.get("missions")
	return ms if ms is Node and ms.has_method("money") else null


func _interact() -> Node:
	if game == null:
		return null
	var it = game.get("interact")
	return it if it is Node else null


func _save() -> void:
	if not story_mode:
		return
	var ms = _missions()
	if ms != null and ms.has_method("_write_save"):
		ms._write_save()


## How many of an item the player has now. Loot counts what is in interact.gd's bag (and hands).
func count(id: String) -> int:
	var d := def(id)
	if d.is_empty():
		return 0
	var k := str(d.get("kind"))
	if k == "loot":
		var n := 0
		for b in _bag_names():
			if loot_id(b) == id:
				n += 1
		return n
	if not story_mode and bool(d.get("free_roam", false)):
		return stack(id)
	return int(data().owned.get(id, 0))


func has_item(id: String) -> bool:
	return count(id) > 0


func _bag_names() -> Array:
	var out: Array = []
	var it := _interact()
	if it == null:
		return out
	var bag = it.get("bag")
	if bag is Array:
		for b in bag:
			if b is Dictionary:
				out.append(str(b.get("name", "")))
	var hands = it.get("hands")
	if hands is Dictionary and not (hands as Dictionary).is_empty():
		out.append(str(hands.get("name", "")))
	return out


## Add n of an item to the owned kit (story; in free roam free_roam kit needs no adding). "" or the reason.
func add_item(id: String, n := 1) -> String:
	var d := def(id)
	if d.is_empty() or str(d.get("kind")) == "loot":
		return "Not an inventory item"
	var have := int(data().owned.get(id, 0))
	if have + n > stack(id):
		return "No room for more"
	if have == 0 and slots().size() >= SLOTS:
		return "Inventory full"
	data().owned[id] = have + n
	changed.emit()
	return ""


func remove_item(id: String, n := 1) -> void:
	var o: Dictionary = data().owned
	var left := int(o.get(id, 0)) - n
	if left > 0:
		o[id] = left
	else:
		o.erase(id)
		if equipped() == id:
			unequip()
	changed.emit()


## What fills the slots, in order: kit and consumables (items.json order), then the bag. Each
## {"id", "name", "kind", "count", "equipped", "desc", "weight"}; unknown bag things get id "bag:<name>".
func slots() -> Array:
	var out: Array = []
	for id in item_ids():
		if kind(id) == "loot":
			continue
		var n := count(id)
		if n > 0:
			var d := def(id)
			out.append({"id": id, "name": str(d.get("name", id)), "kind": kind(id), "count": n,
				"equipped": equipped() == id, "desc": str(d.get("desc", "")), "weight": 0.0})
	var bag_slots := {}
	var it := _interact()
	var entries: Array = []
	if it != null:
		var bag = it.get("bag")
		if bag is Array:
			entries.append_array(bag)
		var hands = it.get("hands")
		if hands is Dictionary and not (hands as Dictionary).is_empty():
			entries.append(hands)
	for b in entries:
		var nm := str(b.get("name", ""))
		var id := loot_id(nm)
		if id == "":
			id = "bag:" + nm
		if bag_slots.has(id):
			bag_slots[id].count += 1
			bag_slots[id].weight += float(b.get("weight", 0.0))
			continue
		var d := def(id)
		bag_slots[id] = {"id": id, "name": str(d.get("name", nm)), "kind": "loot", "count": 1, "equipped": false,
			"desc": str(d.get("desc", "From the job.")), "weight": float(b.get("weight", 0.0))}
		out.append(bag_slots[id])
	return out


# ---------- equipping and the torch ----------

func equipped() -> String:
	return str(data().equipped)


## Hold an item (only "equip" items: the torches). "" or the reason.
func equip(id: String) -> String:
	var d := def(id)
	if d.is_empty() or str(d.get("equip", "")) == "":
		return "That can't be held"
	if count(id) <= 0:
		return "You haven't got one" if story_mode else "Not available"
	data().equipped = id
	data().lit = true
	if battery_enabled and float(data().battery) <= 0.0:
		data().lit = false
		message = "The torch is flat. Use some batteries."
	else:
		message = "%s in hand." % str(d.get("name", id))
	_refresh_hold()
	changed.emit()
	torch_changed.emit(torch_lit())
	return ""


func unequip() -> void:
	data().equipped = ""
	data().lit = false
	_refresh_hold()
	changed.emit()
	torch_changed.emit(false)


## L: switch the held torch on or off; with nothing held, take out the best torch the player has. "" or reason.
func toggle_torch() -> String:
	var eq := equipped()
	if eq == "":
		var best := ""
		for id in item_ids():
			if str(def(id).get("equip", "")) == "torch" and count(id) > 0:
				best = id         # later entries are the better torches
		if best == "":
			message = "No torch. Lantern & Lever Hardware in Strood sells them." if story_mode else "No torch"
			return message
		return equip(best)
	return set_lit(not bool(data().lit))


func set_lit(on: bool) -> String:
	if equipped() == "":
		return "No torch in hand"
	if on and battery_enabled and float(data().battery) <= 0.0:
		message = "The torch is flat. Use some batteries."
		return message
	data().lit = on
	_refresh_hold()
	torch_changed.emit(torch_lit())
	return ""


## The beam is on and the torch is in the player's hand (on foot).
func torch_lit() -> bool:
	return torch != null and is_instance_valid(torch) and torch.light.visible


func battery() -> float:
	return clampf(float(data().battery), 0.0, 1.0)


## Use a consumable (batteries fill the torch). "" or the reason.
func use(id: String) -> String:
	if count(id) <= 0:
		return "You haven't got any"
	if id == "batteries":
		if battery() >= 0.999:
			return "The torch is already full"
		data().battery = 1.0
		if story_mode:
			remove_item(id, 1)
		message = "Fresh batteries in."
		_save()
		changed.emit()
		return ""
	return "Nothing to do with that"


func _player() -> Node:
	if game == null:
		return null
	var p = game.get("player")
	return p if p is Node and is_instance_valid(p) else null


func _on_foot() -> bool:
	var p := _player()
	if p == null:
		return false
	if p.get("active") == false:
		return false
	var it := _interact()
	if it != null and it.has_method("carrying") and int(it.carrying()) == 2:
		return false        # both hands on a load: the torch is put away for now
	return true


## Put the torch in the hand or away, and set its light, from the data.
func _refresh_hold() -> void:
	if torch == null or not is_instance_valid(torch):
		# freed with the figure it was held by (a new player model, a scene reload): make a new one
		torch = TorchScript.new()
		_hand = null
		refresh_quality()
	var eq := equipped()
	var hand: Node3D = null
	if eq != "" and _on_foot():
		var p := _player()
		var fig = p.get("figure") if p != null else null
		if fig != null and fig.has_method("attach"):
			hand = fig.attach("hand_l")
	if eq != "":
		torch.configure(def(eq).get("light", {}))
		torch.set_model(eq)
	if hand != _hand or (hand != null and torch.get_parent() != hand):
		_hand = hand
		torch.hold(hand)
	torch.set_lit(eq != "" and bool(data().lit))


func _exit_tree() -> void:
	if torch != null and is_instance_valid(torch) and torch.get_parent() == null:
		torch.free()
		torch = null


func _process(dt: float) -> void:
	if game == null:
		return
	if torch == null or not is_instance_valid(torch):      # a freed torch compares equal to null too
		_refresh_hold()
	_quality_t -= dt
	if _quality_t <= 0.0:
		_quality_t = QUALITY_DT
		refresh_quality()
	var want_held := equipped() != "" and _on_foot()
	if want_held != (_hand != null and is_instance_valid(_hand)):
		_refresh_hold()
	if _hand != null and not is_instance_valid(_hand):
		_hand = null
		_refresh_hold()
	if torch.held():
		var p := _player()
		var fig = p.get("figure") if p != null else null
		var aimed: bool = p != null and p.get("active") == true and p.has_method("held_torch") \
			and p.held_torch() != null
		if fig is Node3D and not aimed:     # player.gd aims a hand-held torch at the camera itself
			torch.forward = -(fig as Node3D).global_basis.z
	if battery_enabled and torch_lit():
		var b := battery() - dt / BATTERY_LIFE
		data().battery = maxf(b, 0.0)
		if b <= 0.0:
			data().lit = false
			message = "The torch has gone flat."
			_refresh_hold()
			torch_changed.emit(false)


# ---------- buying (the shop calls these) ----------

func money() -> int:
	var ms = _missions()
	return int(ms.money()) if ms != null else 0


func _set_money(v: int) -> void:
	var ms = _missions()
	if ms != null:
		ms._set_money(v)


## Buy one at the shop. Story mode only (free roam kit is free). "" or the reason.
func buy(id: String) -> String:
	var p := price(id)
	if p <= 0:
		return "Not for sale"
	if not story_mode:
		return "Free roam: it's already yours (press I)"
	if int(data().owned.get(id, 0)) >= stack(id):
		return "You've got one" if stack(id) == 1 else "You can't carry more"
	if money() < p:
		return "Not enough money (£%d)" % p
	var err := add_item(id, 1)
	if err != "":
		return err
	_set_money(money() - p)
	_save()
	message = "Bought: %s for £%d." % [str(def(id).get("name", id)), p]
	return ""


# ---------- the whole-game save (savegame.gd) ----------

## What savegame.gd keeps: free-roam data always, and a copy of the story data.
func to_save() -> Dictionary:
	return {"free": _clean(store), "story": _clean(data()) if story_mode else {}}


## Put a saved inventory back. The story slot is the authority for owned kit; its copy is used only when the
## slot has no inventory yet (a slot written before the inventory existed keeps what this file says).
func from_save(d) -> void:
	if not (d is Dictionary):
		return
	if d.get("free") is Dictionary:
		store = _clean(d.free)
	if story_mode and d.get("story") is Dictionary and not (d.story as Dictionary).is_empty():
		var cur := data()
		if (cur.owned as Dictionary).is_empty():
			var s := _clean(d.story)
			for k in s:
				cur[k] = s[k]
	data()
	set_story_mode(story_mode)


static func _clean(d: Dictionary) -> Dictionary:
	var owned := {}
	var o = d.get("owned", {})
	if o is Dictionary:
		for k in o:
			if int(o[k]) > 0:
				owned[str(k)] = int(o[k])        # JSON gives floats back
	return {"owned": owned, "equipped": str(d.get("equipped", "")), "lit": bool(d.get("lit", false)),
		"battery": clampf(float(d.get("battery", 1.0)), 0.0, 1.0)}


# ---------- the inventory screen and keys ----------

func open_ui() -> void:
	if ui != null:
		return
	ui = InventoryUI.new()
	ui.name = "InventoryUI"
	add_child(ui)
	ui.open(self)
	ui_toggled.emit(true)


func close_ui() -> void:
	if ui == null:
		return
	ui.close()
	ui.queue_free()
	ui = null
	ui_toggled.emit(false)


func is_open() -> bool:
	return ui != null


func _blocked() -> bool:
	if game == null:
		return true
	if game.get("playing") == false:
		return true
	if get_tree().paused:
		return true
	for n in ["garage", "shop", "phone"]:
		var m = game.get(n)
		if m is Object and is_instance_valid(m) and m.get("is_open") == true:
			return true
	var dr = game.get("director")
	if dr is Object and is_instance_valid(dr) and dr.get("active") == true:
		return true          # a cut-scene
	var p := _player()
	if p != null and p.get("active") != false and p.get("control_enabled") == false:
		return true          # on foot with control taken away (a cut-scene, another menu)
	return false


func _unhandled_input(e: InputEvent) -> void:
	if e.is_echo():
		return
	if e.is_action_pressed("inventory"):
		if ui != null:
			close_ui()
		elif not _blocked():
			open_ui()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("torch") and ui == null and not _blocked() and _on_foot():
		toggle_torch()
		get_viewport().set_input_as_handled()
