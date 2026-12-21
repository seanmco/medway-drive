extends SceneTree
## Headless test of scripts/mission_systems.gd on its own (the full step-by-step play of every story-system step
## type is in tools/mission_playtest.gd, fixture_story_systems): place look-ups at load time, schema checks,
## challenge scoring and the checkpoint snapshot surviving the JSON save.
##   godot --headless --path . --script res://tools/mission_systems_test.gd
## Prints "TEST <name> PASS|FAIL" lines and "TEST mission_systems PASS|FAIL (n failed)".

const MS = preload("res://scripts/mission_systems.gd")
const Missions = preload("res://scripts/missions.gd")
const Interiors = preload("res://scripts/interiors.gd")
const Climb = preload("res://scripts/climb.gd")

var failed := 0


func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		failed += 1
	print("TEST %s %s%s" % [name, "PASS" if ok else "FAIL", ("  " + detail) if detail != "" else ""])


func _init() -> void:
	# every interior door resolves to its portal's outside point
	var bad: Array = []
	for id in Interiors.DEFS:
		for pn in Interiors.DEFS[id].portals:
			var s := {"type": "enter_interior", "interior": id, "portal": pn}
			var e := MS.resolve_step(s)
			var o: Vector2 = Interiors.DEFS[id].portals[pn].out
			if not e.is_empty() or Vector2(float(s.x), float(s.z)).distance_to(o) > 0.01:
				bad.append("%s/%s %s" % [id, pn, e])
	check("enter_interior_doors", bad.is_empty(), "bad: %s" % [bad])
	# inside steps get x, z, y (in the pocket) and "inside"
	var t := {"type": "take_object", "interior": "warehouse", "object": "cash", "flag": "c"}
	var te := MS.resolve_step(t)
	check("take_object_place", te.is_empty() and t.has("x") and float(t.get("y", 0.0)) > Interiors.POCKET_Y - 100.0
		and str(t.get("inside", "")) == "warehouse", "%s %s" % [te, t])
	var x := {"type": "exit_interior", "interior": "tunnels", "portal": "lines"}
	MS.resolve_step(x)
	check("exit_interior_door_marker", str(x.get("marker", "")) == "door_lines" and x.has("x") and str(x.inside) == "tunnels", str(x))
	var sc := {"type": "set_clocks"}
	MS.resolve_step(sc)
	check("set_clocks_default_house", str(sc.get("interior", "")) == "havisham" and sc.has("x"), str(sc))
	# climbing surfaces
	var w := {"type": "climb_to", "surface": "waghorn"}
	MS.resolve_step(w)
	var c := {"type": "climb_to", "surface": "castle_west"}
	MS.resolve_step(c)
	check("climb_surfaces", Vector2(float(w.x), float(w.z)).distance_to(Climb.STATUE_C) < 3.0
		and Vector2(float(c.x), float(c.z)).distance_to(Climb.CASTLE_WALLS.castle_west[0]) < 0.01, "%s %s" % [w, c])
	# routes and chase paths give the goal
	var f := {"type": "follow_unseen", "route": [[1.0, 2.0], [30.0, 40.0]]}
	MS.resolve_step(f)
	var ch := {"type": "chase", "mode": "follow", "target": {"path": [[0, 0], [100, 50]], "speed": 10}}
	MS.resolve_step(ch)
	check("route_ends", is_equal_approx(float(f.x), 30.0) and is_equal_approx(float(f.z), 40.0)
		and is_equal_approx(float(ch.x), 100.0) and is_equal_approx(float(ch.z), 50.0), "%s %s" % [f, ch])
	# unknown names are load errors, not crashes
	var u := {"type": "take_object", "interior": "warehouse", "object": "no_such_thing", "flag": "a"}
	check("unknown_marker_rejected", not MS.resolve_step(u).is_empty())
	# a mission that uses the systems validates; the carried ledger counts take_object / search_objects
	var m := {"id": "t", "title": "t", "kind": "side", "start": {"x": 0, "z": 0}, "steps": [
		{"type": "take_object", "interior": "dockyard", "object": "crate_1", "flag": "crate"},
		{"type": "deliver", "flag": "crate", "x": 0, "z": 0}]}
	check("ledger_balanced", Missions.validate(m).is_empty(), str(Missions.validate(m)))
	var m2 := {"id": "t", "title": "t", "kind": "side", "start": {"x": 0, "z": 0}, "steps": [
		{"type": "take_object", "interior": "dockyard", "object": "crate_1", "flag": "crate"}]}
	check("ledger_unbalanced_rejected", not Missions.validate(m2).is_empty())
	# challenges: scoring and the save round trip of the checkpoint snapshot
	var eng: Node = Missions.new()
	eng.setup(null)
	var sys = eng.sys
	sys.begin({"challenge": [{"kind": "no_alarms", "reward": 10}, {"kind": "take_over", "flag": "take", "value": 100, "reward": 20},
		{"kind": "under_time", "value": 60, "reward": 5}, {"kind": "no_damage", "reward": 7}]})
	sys.alarms = 1
	eng.flags = {"take": 150}
	eng.mission_t = 30.0
	var r: Array = sys.results(80.0)
	var met := {}
	for e in r:
		met[e.kind] = e.met
	check("challenge_scoring", not met.no_alarms and met.take_over and met.under_time and not met.no_damage, str(r))
	sys.spans = {"stealth": 3, "boat:launch": 1}
	var snap: Dictionary = sys.snapshot()
	var back = JSON.parse_string(JSON.stringify(snap))
	sys.on_retry(back, "")
	check("snapshot_json_round_trip", sys.spans.get("stealth") == 3 and sys.spans.get("boat:launch") == 1 and sys.alarms == 1
		and sys.challenges.size() == 4 and sys.restore_pending(), "%s" % [sys.spans])
	sys.cleanup()
	check("cleanup_empties", sys.spans.is_empty() and sys.challenges.is_empty() and not sys.restore_pending())
	eng.free()
	print("TEST mission_systems %s (%d failed)" % ["PASS" if failed == 0 else "FAIL", failed])
	quit(0 if failed == 0 else 1)
