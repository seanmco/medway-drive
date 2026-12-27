extends SceneTree
## The house types by rule on Miskin Road, Hoo (tools/sv_hoo_bake.gd, LmSvHooKnights.WIDE) against what stands there (looked at
## from the street, Oct 2026): type, side of the front gable, a front garden for each, nothing of the map's own left in its place.
##   godot --headless --path . --script res://tools/hoo_wide_test.gd        prints "TEST hoo_wide PASS/FAIL (n failed)"

const STREET := "Miskin Road"
## first mapped point -> type; b = gable right of the middle, b_m = left. (e = the wide hipped pair, for which there is no type of its own)
const SEEN := {"19955,-36266": "a", "20093,-35989": "a", "20117,-35952": "a", "20266,-35653": "b_m", "20357,-35620": "f", "20681,-35633": "c", "21094,-35668": "b",
	"21268,-35726": "a", "21339,-35750": "b_m", "21435,-35892": "c", "21902,-36185": "f", "21820,-36267": "b", "21883,-36573": "a", "21867,-36613": "a", "21817,-36849": "a",
	"21717,-36940": "b_m", "21504,-36911": "b", "21549,-36744": "a", "21485,-36684": "a", "21480,-36375": "b_m", "21508,-36266": "e", "21288,-36059": "b", "21074,-36000": "a",
	"20904,-36064": "a", "20871,-35910": "b_m", "20614,-35845": "e", "20422,-35957": "b", "20328,-36139": "a", "20190,-36419": "a", "20248,-36497": "b_m"}
## Garages and sheds of the estate that lie across one another as mapped: each still has its model, or the map's own building
## comes back in its place, some of them as house towers of two and three floors.
const SHEDS := ["20611,-34563", "20566,-34568", "20477,-34643", "20414,-34709", "21751,-35520", "21678,-35583", "19559,-41521", "19441,-41567", "21100,-34719"]

var failed := 0


func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		failed += 1
	print("  %s %s %s" % ["ok  " if ok else "FAIL", name, detail])


func _init() -> void:
	var K = load("res://scripts/lm_sv_hoo_knights.gd")
	var F = load("res://scripts/lm_sv_hoo_fronts.gd")
	var rows := {}
	for key: String in K.Data.HOUSES:
		for r: Array in K.Data.HOUSES[key]:
			rows["%d,%d" % [r[0], r[1]]] = r
	var types := 0
	var gables := 0
	var sides := 0
	var gone := 0
	var plots := 0
	var wrong := []
	var specs = F.get("SPEC") if F.get("SPEC") != null else F.get_script_constant_map().get("SPEC", {})
	for id: String in SEEN:
		var want: String = SEEN[id]
		var got: String = rows[id][2] if rows.has(id) else "none"
		if got.trim_suffix("_m") == want.trim_suffix("_m"):
			types += 1
		else:
			wrong.append("%s is %s, not %s" % [id, want, got])
		if want.begins_with("b"):
			sides += 1
			if got == want: gables += 1
			else: wrong.append("%s gable: %s, not %s" % [id, want, got])
		if K.skipped(Vector2(float(id.get_slice(",", 0)), float(id.get_slice(",", 1))) * 0.1): gone += 1
		if specs.has(id): plots += 1
	check("types_as_seen", types == SEEN.size(), "%d of %d" % [types, SEEN.size()])
	check("gables_on_their_side", gables >= sides - 1, "%d of %d (the LIDAR has 2.5 m cells: one may be wrong)" % [gables, sides])
	check("no_mapped_house_beside_a_model", gone == SEEN.size(), "%d of %d" % [gone, SEEN.size()])
	check("a_front_garden_each", plots == SEEN.size(), "%d of %d" % [plots, SEEN.size()])
	var lost := SHEDS.filter(func(id): return not rows.has(id) or not K.skipped(Vector2(float(id.get_slice(",", 0)), float(id.get_slice(",", 1))) * 0.1))
	check("no_shed_back_as_a_house", lost.is_empty(), "%d of %d lost %s" % [lost.size(), SHEDS.size(), lost])
	for w in wrong:
		print("       ", w)
	print("TEST hoo_wide %s (%d failed)" % ["PASS" if failed == 0 else "FAIL", failed])
	quit(1 if failed > 0 else 0)