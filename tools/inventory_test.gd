extends SceneTree
## Headless test of the inventory (scripts/inventory.gd, inventory_ui.gd), the torch (scripts/torch.gd) and the
## hardware shop (scripts/shop.gd). A real Figure for the hand, stand-ins for the player, interact's bag and the
## mission engine (story save and money).
##   godot --headless --path . --script res://tools/inventory_test.gd
## Prints "TEST inventory PASS/FAIL (n failed)".

const Inventory = preload("res://scripts/inventory.gd")
const Shop = preload("res://scripts/shop.gd")
const Figure = preload("res://scripts/figure.gd")
const Controls = preload("res://scripts/controls.gd")


class FakeMissions extends Node:
	var save := {"money": 0}
	var active := {}
	var writes := 0
	func money() -> int:
		return int(save.money)
	func _set_money(v: int) -> void:
		save.money = v
	func _write_save() -> void:
		writes += 1


class FakeInteract extends Node:
	var bag: Array = []
	var hands := {}
	var prompts := {}
	func carrying() -> int:
		return 2 if not hands.is_empty() else (1 if not bag.is_empty() else 0)
	func add(def: Dictionary) -> int:
		prompts[prompts.size() + 1] = def
		return prompts.size()


class FakePlayer extends Node3D:
	var figure: Node3D
	var active := true
	var control_enabled := true
	var face_yaw := 0.0
	var mouse_captured := true
	func capture_mouse(on: bool) -> void:
		mouse_captured = on


class FakeOpenable extends Node:
	var is_open := false


class FakeDirector extends Node:
	var active := false


class FakeGame extends Node3D:
	var player: Node3D
	var interact: Node
	var missions: Node
	var inventory: Node
	var shop: Node
	var garage: Node = null
	var phone: Node = null
	var director: Node = null
	var quality := 2
	var playing := true


var failed := 0
var total := 0
var game: FakeGame
var inv: Node
var ms: FakeMissions
var it: FakeInteract
var pl: FakePlayer


func _initialize() -> void:
	_watchdog()
	_run()


func _watchdog() -> void:
	await create_timer(90.0, true, true, true).timeout
	print("TEST inventory FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	total += 1
	print("  %s %s %s" % ["ok  " if ok else "FAIL", name, detail])
	if not ok:
		failed += 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _key(k: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	return e


func _texts(btns: Array) -> Array:
	var out: Array = []
	for b in btns:
		out.append(str(b.text))
	return out


func _find(btns: Array, text: String) -> Button:
	for b in btns:
		if str(b.text) == text:
			return b
	return null


func _run() -> void:
	await process_frame
	game = FakeGame.new()
	root.add_child(game)
	ms = FakeMissions.new()
	game.add_child(ms)
	game.missions = ms
	it = FakeInteract.new()
	game.add_child(it)
	game.interact = it
	pl = FakePlayer.new()
	game.add_child(pl)
	game.player = pl
	var fig := Figure.new()
	pl.add_child(fig)
	pl.figure = fig
	pl.rotation.y = 0.7          # facing somewhere other than -Z
	inv = Inventory.new()
	inv.name = "Inventory"
	game.add_child(inv)
	game.inventory = inv
	inv.setup(game)
	inv.battery_enabled = false
	await frames(2)

	# --- definitions and keys ---
	check("items.json loads, torch first", Inventory.item_ids().size() >= 3 and Inventory.item_ids()[0] == "torch",
		str(Inventory.item_ids()))
	check("torch is sold", "torch" in Inventory.for_sale() and Inventory.price("torch") > 0)
	check("loot is never sold", not ("holdall" in Inventory.for_sale()))
	check("bag names map to items", Inventory.loot_id("Holdall") == "holdall" and Inventory.loot_id("Cash box") == "cash"
		and Inventory.loot_id("Nothing") == "")
	var keys_ok := InputMap.has_action("inventory") and InputMap.has_action("torch")
	var free_ok := true
	for row in Controls.ACTIONS:
		if row[0] not in ["inventory", "torch"] and (KEY_I in row[2] or KEY_L in row[2]):
			free_ok = false
	check("inventory (I) and torch (L) actions made", keys_ok)
	check("I and L clash with no controls.gd row", free_ok)

	# --- free roam ---
	check("free roam: torch always there", inv.count("torch") == 1 and inv.has_item("torch"))
	check("free roam: first slot is the torch", not inv.slots().is_empty() and str(inv.slots()[0].id) == "torch")
	check("nothing held at the start", inv.equipped() == "" and not inv.torch_lit())
	check("equip torch", inv.equip("torch") == "" and inv.equipped() == "torch")
	await frames(2)
	var hand: Node3D = fig.attach("hand_l")
	check("torch in the left hand", inv.torch.get_parent() == hand, str(inv.torch.get_parent()))
	check("torch lit on equip", inv.torch_lit())
	var beam_dir: Vector3 = -inv.torch.light.global_basis.z
	var face: Vector3 = -fig.global_basis.z
	check("beam points where the figure faces", beam_dir.dot(face) > 0.9, "dot %.2f" % beam_dir.dot(face))
	check("beam points a little down", beam_dir.y < -0.05 and beam_dir.y > -0.4, "y %.2f" % beam_dir.y)
	game.quality = 0
	inv.refresh_quality()
	check("no shadows on low quality", not inv.torch.light.shadow_enabled)
	game.quality = 2
	inv.refresh_quality()
	check("shadows on high quality", inv.torch.light.shadow_enabled)
	inv._unhandled_input(_key(KEY_L))
	check("L switches it off", not inv.torch_lit() and inv.equipped() == "torch")
	inv._unhandled_input(_key(KEY_L))
	check("L switches it back on", inv.torch_lit())
	pl.active = false            # in a car
	await frames(2)
	check("put away in a car", not inv.torch_lit() and not inv.torch.held())
	pl.active = true
	await frames(2)
	check("back in hand on foot", inv.torch_lit() and inv.torch.get_parent() == fig.attach("hand_l"))
	it.hands = {"name": "Crate", "weight": 18.0}
	await frames(2)
	check("put away while both hands carry", not inv.torch_lit())
	it.hands = {}
	await frames(2)
	check("back after putting the load down", inv.torch_lit())
	fig.configure({"height": 1.7})   # the figure rebuilt (frees the old hand and the torch with it)
	await frames(3)
	check("survives the figure being rebuilt", inv.torch_lit() and inv.torch.get_parent() == fig.attach("hand_l"),
		"lit %s parent %s hand %s" % [inv.torch_lit(), inv.torch.get_parent() if is_instance_valid(inv.torch) else "freed",
		fig.attach("hand_l")])
	inv.unequip()
	check("unequip", inv.equipped() == "" and not inv.torch_lit())
	inv._unhandled_input(_key(KEY_L))
	check("L with nothing held takes out the best torch", inv.equipped() == "lantern_torch" and inv.torch_lit(),
		inv.equipped())
	check("light values from items.json", is_equal_approx(inv.torch.light.spot_range, 40.0))

	# --- the bag ---
	it.bag = [{"name": "Holdall", "weight": 8.0}, {"name": "Holdall", "weight": 8.0}, {"name": "Odd thing", "weight": 1.0}]
	var ids: Array = []
	for s in inv.slots():
		ids.append(str(s.id))
	check("bag items show in slots", "holdall" in ids and "bag:Odd thing" in ids, str(ids))
	check("bag counts", inv.count("holdall") == 2)
	check("loot cannot be held", inv.equip("holdall") != "")
	it.bag = []

	# --- free roam save ---
	var fr: Dictionary = JSON.parse_string(JSON.stringify(inv.to_save()))
	check("free roam save keeps the held torch", str(fr.free.equipped) == "lantern_torch")

	# --- story mode ---
	inv.set_story_mode(true)
	await frames(2)
	check("story: no torch until bought", inv.count("torch") == 0 and inv.equipped() == "" and not inv.torch_lit())
	check("story: L says where to buy one", inv.toggle_torch().contains("Hardware"))
	check("story: buying needs money", inv.buy("torch") != "" and inv.count("torch") == 0)
	ms.save.money = 100
	var w0 := ms.writes
	check("story: buy torch", inv.buy("torch") == "", inv.message)
	check("story: money taken", ms.money() == 100 - Inventory.price("torch"), str(ms.money()))
	check("story: kept in the story slot", int(ms.save.get("inventory", {}).get("owned", {}).get("torch", 0)) == 1)
	check("story: slot written", ms.writes > w0)
	check("story: only one torch", inv.buy("torch") != "")
	check("story: equip bought torch", inv.equip("torch") == "" and inv.equipped() == "torch")
	check("story: big torch not owned", inv.equip("lantern_torch") != "")
	ms.save = {"money": 0}         # missions.new_story() replaces the save Dictionary
	check("story: new story starts with nothing", inv.count("torch") == 0)
	inv.set_story_mode(true)
	await frames(1)
	check("story: new story drops the torch from the hand", inv.equipped() == "" and not inv.torch_lit())
	ms.save = {"money": 100, "inventory": {"owned": {"torch": 1.0, "batteries": 2}, "equipped": "torch", "lit": true,
		"battery": 0.5}}
	inv.set_story_mode(true)
	await frames(2)
	check("story: slot from disk (JSON floats)", inv.count("torch") == 1 and inv.equipped() == "torch" and inv.torch_lit())

	# --- batteries (optional, off by default) ---
	var fresh := Inventory.new()
	check("battery off by default", not fresh.battery_enabled)
	fresh.free()
	inv.battery_enabled = true
	inv._process(Inventory.BATTERY_LIFE)
	check("battery runs flat", not inv.torch_lit() and inv.battery() <= 0.0, inv.message)
	check("flat torch will not switch on", inv.set_lit(true) != "")
	check("use batteries", inv.use("batteries") == "" and is_equal_approx(inv.battery(), 1.0))
	check("a battery pack used up (story)", inv.count("batteries") == 1)
	check("switch on again", inv.set_lit(true) == "" and inv.torch_lit())
	inv.battery_enabled = false

	# --- whole-game save round trip ---
	var sv: Dictionary = JSON.parse_string(JSON.stringify(inv.to_save()))
	var inv2 := Inventory.new()
	game.add_child(inv2)
	var ms_save_backup: Dictionary = ms.save
	ms.save = {"money": 0}         # a slot written before the inventory existed
	inv2.setup(game)
	inv2.set_story_mode(true)
	inv2.from_save(sv)
	check("from_save fills an empty story slot", inv2.count("torch") == 1 and inv2.equipped() == "torch",
		str(ms.save.get("inventory")))
	inv2.queue_free()
	ms.save = ms_save_backup
	inv.set_story_mode(true)
	await frames(2)

	# --- the inventory screen ---
	inv._unhandled_input(_key(KEY_I))
	await frames(2)
	check("I opens the screen", inv.is_open() and not pl.control_enabled)
	var bt: Array = inv.ui.buttons()
	check("screen shows the held torch's buttons", "Switch off" in _texts(bt) and "Put away" in _texts(bt), str(_texts(bt)))
	var slot_count := 0
	for b in bt:
		if b.custom_minimum_size == Vector2(140, 64):
			slot_count += 1
	check("screen has every slot", slot_count == Inventory.SLOTS, str(slot_count))
	_find(bt, "Switch off").pressed.emit()
	await frames(1)
	check("screen button switches the torch off", not inv.torch_lit())
	inv._unhandled_input(_key(KEY_L))
	check("L does nothing while the screen is open", not inv.torch_lit())
	inv._unhandled_input(_key(KEY_I))
	await frames(2)
	check("I closes it and gives control back", not inv.is_open() and pl.control_enabled)
	inv.set_lit(true)

	# --- review fixes: when the screen must not open, and control handed back ---
	var fake_phone := FakeOpenable.new()
	game.add_child(fake_phone)
	game.phone = fake_phone
	fake_phone.is_open = true
	inv._unhandled_input(_key(KEY_I))
	check("inventory stays shut while the phone is open", not inv.is_open())
	fake_phone.is_open = false
	var fake_dir := FakeDirector.new()
	game.add_child(fake_dir)
	game.director = fake_dir
	fake_dir.active = true
	inv._unhandled_input(_key(KEY_I))
	check("inventory stays shut in a cut-scene", not inv.is_open())
	fake_dir.active = false
	pl.control_enabled = false       # control taken away on foot by something else
	inv._unhandled_input(_key(KEY_I))
	check("inventory stays shut while on-foot control is off", not inv.is_open())
	pl.control_enabled = true
	pl.active = false                # in a car: opens, does not freeze, buttons take no keyboard focus
	await frames(2)
	inv._unhandled_input(_key(KEY_I))
	await frames(1)
	var nofocus: bool = inv.is_open()
	if inv.is_open():
		for b in inv.ui.buttons():
			if b.focus_mode != Control.FOCUS_NONE:
				nofocus = false
	check("in a car: screen opens, no button takes keyboard focus", nofocus)
	pl.control_enabled = false       # a cut-scene took control while it was open...
	inv.close_ui()
	check("closing never hands control back it did not take", not pl.control_enabled)
	pl.control_enabled = true
	pl.active = true
	await frames(2)

	# --- the shop ---
	var shop := Shop.new()
	shop.name = "Shop"
	game.add_child(shop)
	game.shop = shop
	shop.setup(game)
	check("shop prompt added at the door", it.prompts.size() == 1 and str(it.prompts[1].text).contains(Shop.NAME))
	check("door is outside the footprint", not Shop.in_footprint(Shop.DOOR))
	check("door is close to the building", Shop.in_footprint(Shop.DOOR - Shop.OUT * 3.0))
	check("sign dressing added", game.get_node_or_null("HardwareShop") != null)
	(it.prompts[1].callback as Callable).call(1)
	await frames(1)
	check("prompt opens the counter", shop.is_open and not pl.control_enabled)
	inv._unhandled_input(_key(KEY_I))
	check("inventory stays shut while the shop is open", not inv.is_open())
	ms.save.money = 100
	shop._refresh_ui()
	await frames(1)
	var sb: Array = shop.menu_buttons()
	var buys := 0
	for b in sb:
		if str(b.text) == "Buy" and not b.disabled:
			buys += 1
	check("story: can buy the big torch and batteries", buys >= 2, str(buys))
	var got := []
	shop.bought.connect(func(id: String, _p: int) -> void: got.append(id))
	check("shop sells the big torch", shop.buy("lantern_torch") == "" and inv.count("lantern_torch") == 1)
	check("shop bought signal", got == ["lantern_torch"])
	check("shop refuses a second torch", shop.buy("torch") != "")
	shop.close_menu()
	check("leaving gives control back", not shop.is_open and pl.control_enabled)
	inv.open_ui()
	shop.open_menu()
	check("the shop shuts the inventory screen first", shop.is_open and not inv.is_open())
	shop.close_menu()
	check("and control comes back after both", pl.control_enabled, str(pl.control_enabled))
	inv.set_story_mode(false)
	shop.open_menu()
	await frames(1)
	buys = 0
	for b in shop.menu_buttons():
		if str(b.text) == "Buy" and not b.disabled:
			buys += 1
	check("free roam: nothing to buy", buys == 0)
	check("free roam: buy refused", shop.buy("torch") != "")
	shop.close_menu()

	print("  %d checks" % total)
	print("TEST inventory %s (%d failed)" % ["PASS" if failed == 0 else "FAIL", failed])
	quit(0 if failed == 0 else 1)
