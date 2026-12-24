# Integration steps for 2.2

**State, 24 Dec 2026:** the script steps below (police.gd, car.gd, traffic.gd, garage.gd, main.gd, sound) are in the 2.1
code but switched off: `tougher_police` in `scripts/main.gd` is false, because the plan puts the tougher police after 2.1.
Set it to true to turn them on, and check with `tools/main_wiring_test.gd -- --tough-police`. Not done: "Police models"
step 6 (not needed: `traffic_car.gd set_far()` leaves a car wearing an armed body alone) and step 7. `savegame.gd` does not keep the
burst tyres of the car being driven; the lock-up's list does.

## Police models (Blender)

Details: `docs/POLICE_MODELS.md`. In this order (reviewed; numbers 2 to 5 are kept because the next part refers to them):

1. Run the Godot import once (new: `assets/models/pol_*.glb`, `assets/textures/pol/*`). It has not been run.
   Before and after it: `tools/pol_models_test.gd` (reads the files straight from disk).
2. Done in `scripts/police_armed.gd`: "response" is on STYLES["suv"].
3. Done there: police.gd's own bar is hidden and the model's beacons copy its lamp materials.
4. Done there: `_lod1` from 25 m, `_lod2` from 80 m.
5. Done in `scripts/police_heli.gd`: nodes, axes and `pol_heli_lod1.glb` from 90 m.
6. REQUIRED for fairness. Beyond 120 m `traffic.gd` calls `set_far(true)`, which hides `parts.root` (and with it the
   police model, which hangs there) and shows the plain far mesh. police.gd's own bar is hidden too, so a response car
   or van further off than that is a plain white SUV or van with no blue lights. Three edits:
   - `scripts/traffic.gd`, `_lod_pass()`: `if d > 120.0 * 120.0:` becomes

         if d > 120.0 * 120.0 and not c.has_meta(&"own_lod"):

   - `scripts/police_armed.gd`, `_dress()`, just before `_sleep_or_wake()`:

         c.set_meta(&"own_lod", true)      # traffic's plain far mesh would hide the model and its lights
         c.set_far(false)

   - `scripts/police_armed.gd`, `_undress()`, right after `_dressed.erase(id)`:

         c.remove_meta(&"own_lod")

7. `scripts/police_roadblocks.gd`, looks only (the code-made cone and strip work without this). Add:

       ## The mesh of node Body in a model file, a copy of its own.
       func _glb_mesh(path: String) -> Mesh:
           if not ResourceLoader.exists(path):
               return null
           var n: Node = (load(path) as PackedScene).instantiate()
           var b := n.find_child("Body", true, false) as MeshInstance3D
           var mesh: Mesh = b.mesh.duplicate() if b != null else null
           n.free()
           return mesh

   - `_set_cones()`: `_cones = _multi(_cone_mesh(m), MAX_CONES)` becomes

         var cone := _glb_mesh("res://assets/models/pol_cone.glb")
         _cones = _multi(cone if cone != null else _cone_mesh(m), MAX_CONES)

   - `_make_strip()`: `var mi := _multi(box, MAX_LINKS)` becomes

         var link := _glb_mesh("res://assets/models/pol_spike_link.glb")
         if link != null:
             link.surface_set_material(0, m)      # the pad takes the yellow and black instance colours
         var mi := _multi(link if link != null else box, MAX_LINKS)

     and in `_draw_strip()` the height `0.03` becomes `0.005` (the link stands on its origin, the box is centred on it;
     keep 0.03 if the file is missing).
   - Do NOT lay `pol_spikes.glb` (a fixed 6.5 m) in place of the links: on a narrow road it would close the gap lane.
8. `pol_spikes.glb`, `pol_barrier.glb` and `pol_sign.glb` are not used by any script. If somebody places them, only in the
   closed part of the road (`lat` over `site.gl` + 1.3 for the barrier), never in the gap; they have no collision.
## Armed police and helicopter (levels 4 and 5, the cool-down rule)

New: `scripts/police_armed.gd`, `scripts/police_heli.gd`, `tools/police_armed_test.gd`, `tools/police_heli_test.gd`.
Do these in order. The model steps 2 to 5 under "Police models" above are already done in the two scripts (the response
car is on "suv", the beacons follow police.gd's lamps, the `_lod1` / `_lod2` files are used); only its import is left.
`car.tyres` (the burst tyre steps) must be in for shots to burst tyres; without it they do nothing to them.

### 1. scripts/police.gd (10 edits)

The same edits are in `PATCHES` in `tools/police_armed_test.gd`, which makes them on a copy in memory and fails if a
piece of text is no longer there exactly once. Once `var armed: Node` is in the file it tests the file as it is.

1. After `var units: Array = []`:

       var armed: Node = null            # scripts/police_armed.gd (levels 4 and 5), set by main.gd
       var heli: Node = null             # scripts/police_heli.gd, set by main.gd

2. `_on_level()`: `if u.state != "patrol":` becomes
   `if u.state != "patrol" and not (armed != null and armed.controls(u)):` (a car waits for its officers).
3. `_ai()`, after `u.cap =road_cap(_road_under(uc), level)`:

       if armed != null:
           u.cap = armed.cap_for(u, u.cap)

4. `_ai()`, just before `if _seen_now:` / `_seen_vel = _pvel`:

       if (heli != null and heli.sees_player()) or (armed != null and armed.sees_player()):
           _seen_now = true

5. `_ai()`, in the unit loop just before `if level > 0 and u.state != "leave":` (after the release check):

       if armed != null and armed.controls(u):
           i -= 1
           continue

6. `_keep_gap()`: `c.keep_gap = c.half_len + GAP_FOOT` becomes
   `c.keep_gap = c.half_len + (armed.STANDOFF if armed != null and level >= armed.ARMED_LEVEL else GAP_FOOT)`.
7. `_spawn_unit()`, in the candidate loop before `if not traffic.seg_near(`:

       if armed != null and armed.in_view(cand):
           continue

8. `_spawn_unit()`: the `traffic.spawn_special(STYLE, ...)` line becomes

       var kind: String = armed.next_kind(level) if armed != null else "patrol"
       var c: TrafficCar = traffic.spawn_special(armed.style_for(kind) if armed != null else STYLE, pos, pp - pos, LIVERY)

9. `_spawn_unit()`, after `units.append(u)`:

       if armed != null:
           armed.unit_spawned(u, kind)

10. `_check_foot()`, after its first `return`:

        if armed != null and armed.active():
            return                    # armed officers make the arrest

### 2. scripts/garage.gd

- With the other signals: `signal resprayed`.
- `respray()`, just before its last `return ""`: `resprayed.emit()`.

Taking out another car (`car_taken`) and getting into one (`car_entry.entered`) are connected by the module itself.
wanted.gd needs no change: the rule uses its `level`, `is_seen()`, `unseen_t`, `frozen`, `set_level()` and `clear()`.

### 3. scripts/main.gd

1. Preloads and fields:

       const PoliceArmed = preload("res://scripts/police_armed.gd")
       const PoliceHeli = preload("res://scripts/police_heli.gd")
       var police_armed: Node = null
       var police_heli: Node3D = null

2. `_setup_story()`, right after the line that makes `weapons`:

       police_armed = PoliceArmed.new(); police_armed.name = "PoliceArmed"; add_child(police_armed); police_armed.setup(self)
       police_heli = PoliceHeli.new(); police_heli.name = "PoliceHeli"; add_child(police_heli); police_heli.setup(self)
       police.armed = police_armed
       police.heli = police_heli

   and right after the line that makes `garage`: `police_armed.hook_garage(garage)`.
3. In `_show_menu()` and `_reset_world_people()`, before `if police: police.clear()`:

       if police_armed: police_armed.clear()
       if police_heli: police_heli.clear()

4. `_on_player_down()`, first line. REQUIRED: today he gets up on the spot with the level kept, and would be shot again.

       if wanted: wanted.clear()
       if police_armed: police_armed.clear()
       if police_heli: police_heli.clear()
       if police: police.clear()

   Officers may be cleared from inside the shot that put him down: `police_armed.gd` allows for that.
5. `_setup_story()`, after `weapons.player_down.connect(...)`. REQUIRED for fairness: today nothing in the game shows that
   he has been hit (`weapons.player_hit` is not connected to anything) and lost health never comes back, so the second
   shoot-out would start with whatever the first one left him.

       weapons.player_hit.connect(func(_d: float, hp: float) -> void: _message("You're hit! Health %d" % ceili(hp)))
       wanted.cleared.connect(func() -> void: weapons.heal_player())

6. `_run_autotest()`, where it sets `police.enabled = false`: also `police_armed.enabled = false` and
   `police_heli.enabled = false`. In the staged shots (`opt.has("police")`) set all three true and false together, or
   level 4 and 5 pictures show ordinary cars only. Set them before `wanted.set_level()`: both modules look at `enabled`
   when the level changes.
7. Messages (the first is part of the warning):

       police_armed.officer_shout.connect(func(_p: Vector3, l: String) -> void:
           if l == "armed_police": _message("Armed police! Stand still, hands empty, to give up"))
       police_armed.cooled_down.connect(func(_how: String, _l: int) -> void: _message("They have lost track of your car"))

### 4. Sound

- Shots already sound through `weapons.shot`.
- `police_heli.rotor_changed(on)`: start / stop a looping AudioStreamPlayer3D under `police_heli` (max_distance about
  600 m: it must be heard on its way in, or the warning is only what can be seen). `rotor_load(0..1)`: its pitch.
- `radio(line)` from both, `officer_shout(pos, line)`: voice lines; ids are in the script headers. No recordings exist.

### 5. Checks after integrating

`tools/police_armed_test.gd`, `tools/police_heli_test.gd`, then `wanted_test`, `police_feel_test`, `garage_test`. The level
4 row of `police_feel_test` will change: two of the four units are now response cars that stop to let officers out.
Then look at levels 4 and 5 once in a window, by day and at night: officers' cover and gun, model doors and beacons, the
helicopter and its light have only been run headless. The models were imported on 23 Dec 2026 at 23:20.

## Roadblocks, spike strips and burst tyres (levels 3 to 5)

New: `scripts/police_roadblocks.gd`, `scripts/tyre_damage.gd`, `data/police_roadblocks.json`,
`tools/police_roadblocks_test.gd`. Reviewed. Do these in order.

### 1. scripts/car.gd (5 edits)

1. After `const BoostModel = preload("res://scripts/boost.gd")`:

       const TyreDamage = preload("res://scripts/tyre_damage.gd")

2. After `var _upset_t := 0.0`:

       var tyres := TyreDamage.new()         # burst tyres (2.2): burst(i), repair(), to_mask()

3. The very last lines of `_physics_process()`, after `CarModel.set_brake(_parts, brk > 1.0 or handbrake, 4.0)`:

       if tyres.needs_apply():
           tyres.apply(self, delta)

   It must run after the wheels are set for the tick. With four good tyres only the check runs.
4. `repair()`, first line (so also `place()`: a new start, a reset, another car taken), and `set_style()`, just before
   its first `_apply_stats()`: `tyres.repair()`.
5. `_ready()`, after the `scraped.connect(...)` line:

       tyres.rim_sparks.connect(func(pos: Vector3, speed: float) -> void: CarModel.sparks(_parts, pos, speed, 0.02))

`tyre_damage.gd` repeats two numbers from `_physics_process()`: the sideways hold (2.5) and the brake assist (7.5). If
either changes there, change `CAR_SIDE_K` / `CAR_BRAKE_A`.

### 2. scripts/traffic.gd (2 edits)

1. After `var show_signals := true`:

       var blocks: Node = null          # scripts/police_roadblocks.gd: where traffic must queue

2. `_target_speed()`, just before its last `return v`:

       if blocks != null:
           v = minf(v, blocks.hold_speed(c))

   Without this, traffic drives through the blocks. Nothing standing: one call that returns at once.

### 3. scripts/garage.gd (6 edits)

A car with only a burst tyre has `damage` 0, so today the garage says "Nothing to fix"; and without edit 5 a respray
(it calls `set_style()`) would mend all four tyres.

1. After `const RESPRAY := 60`: `const TYRE_COST := 60             # a new tyre` (the price is a suggestion).
2. `repair_cost()` becomes

       static func repair_cost(damage: float, wrecked: bool, flats := 0) -> int:
           if wrecked:
               return WRECK_REPAIR + flats * TYRE_COST
           return int(ceil(clampf(damage, 0.0, 100.0) * REPAIR_PER_POINT)) + flats * TYRE_COST

3. `repair()`: `var cost := repair_cost(float(c.get("damage")), bool(c.get("wrecked")), c.tyres.flat_count())`.
   `_refresh_ui()`: `var rc := repair_cost(dm, wr, c.tyres.flat_count())`, and just before it

       if c.tyres.flat_count() > 0:
           cond += ", %d flat" % c.tyres.flat_count()

4. `sync_current()`, last line: `d.owned[i].tyres = c.tyres.to_mask()`. `take_out()`, after
   `c.set("wrecked", dm >= 100.0)`: `c.tyres.from_mask(int(e.get("tyres", 0)))`. Otherwise putting a car away and
   taking it out again mends its tyres for nothing.
5. `respray()`: after its `var dm := float(c.get("damage"))` add `var flat: int = c.tyres.to_mask()`, and after its
   `c.set("damage", dm)` add `c.tyres.from_mask(flat)`.
6. Nothing for old saves: a car without "tyres" has four good ones.

### 4. scripts/main.gd (4 edits)

1. After `const Police = preload("res://scripts/police.gd")`:
   `const PoliceRoadblocks = preload("res://scripts/police_roadblocks.gd")`; after `var police: Node = null`:
   `var roadblocks: Node = null`.
2. `_setup_story()`, right after the line that makes `police`:

       roadblocks = PoliceRoadblocks.new(); roadblocks.name = "PoliceRoadblocks"; add_child(roadblocks); roadblocks.setup(self)
       traffic.blocks = roadblocks

3. `_show_menu()` and `_reset_world_people()`, just before `if police: police.clear()`:
   `if roadblocks: roadblocks.clear()`. The same line in `_on_player_down()`, just before the `if police: police.clear()`
   that step 3.4 of "Armed police and helicopter" adds there (after its `wanted.clear()`).
   The drive suites need nothing: `police.enabled = false` stops new blocks and ends a standing one.
4. `_setup_story()`, after `police.pit_warning.connect(_on_pit_warning)`. REQUIRED, part of the reaction time:

       roadblocks.block_warning.connect(func(kind: String, _m: float, _p: Vector3) -> void:
           _message("Police spikes ahead: keep to the clear lane" if kind == "strip" else "Roadblock ahead: look for the gap"))

   Sounds, if wanted: `block_warning` and `strip_thrown(pos)` a siren yelp there; `strip_hit(wheel)` or
   `car.tyres.burst_tyre(wheel, pos)` a bang (the second also fires for shots); `cone_hit(pos, speed)` a knock.

scripts/police.gd needs no edit. The module uses these private parts of it, so keep their names: `_take_bar()`,
`_give_bar()`, `_lights()` and `_pit_gap_t` (held above 0 while he comes up to a block, so nobody spins him into it).

### 5. Models

Skip number 7 under "Police models": the module already takes `pol_cone.glb` and `pol_spike_link.glb` by itself when they
are imported, at the right height, and draws plain shapes when they are not.

### 6. Checks after integrating

`tools/police_roadblocks_test.gd`, then `traffic_test`, `vehicle_spec_test`, `garage_test`, `police_feel_test`,
`police_armed_test`. In the roadblock test `HookTraffic._target_speed` and `HookCar` can then go (use `Car`). Then drive
through one at levels 3 and 5 in a window, by day and at night: the looks (cones, strip, officers, light bars on standing
cars) and the frame time of the first block (its cars and officers are built then) have not been seen or measured.

## Player health: the bar, the hit flash and recovery

New: `scripts/player_health.gd`, `tools/player_health_test.gd`. After "Armed police and helicopter": it takes the place of
that part's step 3.5. Places are given by their text, as `main.gd` is still moving. No edit in weapons.gd, melee.gd,
player.gd, mission_ui.gd, police_armed.gd, savegame.gd or settings.gd.

### 1. scripts/main.gd (6 edits)

Tried on 24 Dec 2026 on a copy of the 2.1 scripts of that day, with `tougher_police` off and on: they fit, parse and pass
`main_wiring_test`. The module does not mind `police_armed` being null (`tougher_police` off).

1. After `const PoliceArmed = preload("res://scripts/police_armed.gd")`:
   `const PlayerHealth = preload("res://scripts/player_health.gd")`; after the line `var police_armed: Node = null ...`:
   `var player_health: Node = null       # scripts/player_health.gd: the bar, the hit flash, recovery`.
2. `_setup_story()`: DELETE both lines of step 3.5 (the 2.1 copy has them already):

       weapons.player_hit.connect(func(_d: float, hp: float) -> void: _message("You're hit! Health %d" % ceili(hp)))
       wanted.cleared.connect(func() -> void: weapons.heal_player())

   The bar and the flash say the first. The module does the second itself in story missions; in free roam slow recovery
   replaces it. Left in, the second would heal him at once and there would be no recovery to see.
   Keep `weapons.player_down.connect(_on_player_down)` and the `weapons.heal_player()` in `_on_player_down()`.
3. `_setup_story()`, right after `gun_hud.watch(car_weapons)` (it needs hud, weapons, melee, wanted, police_armed,
   missions and car_weapons):

       player_health = PlayerHealth.new(); player_health.name = "PlayerHealth"; add_child(player_health); player_health.setup(self)

4. `_show_menu()`, after `if weapons: weapons.clear_marks()` (the same line is in `_reset_world_people()`: not there): `if player_health: player_health.restore()`. Every start and
   Continue comes from the menu, so each begins at full health; health is not saved. Not in `_reset_world_people()`: that
   also runs inside missions, which keep their own rules.
5. `_continue_game()`, a new last line, after and not inside `if story and tuning: ...`: `if player_health: player_health.refresh()` (`SaveGame.apply()` puts a weapon in his hand
   without a signal, and the bar would not know).
6. `_build_overlays()`, after `_settings_row(wld, "Blood", bl)`:

       var rf := CheckBox.new()
       rf.button_pressed = PlayerHealth.reduced()
       rf.toggled.connect(func(on: bool) -> void:
           if player_health: player_health.set_reduced(on)
           else: Settings.set_value("gameplay", "reduce_flashes", on))
       _settings_row(wld, "Reduce flashes when hit", rf)

### 2. tools/main_wiring_test.gd

It expects the message that step 1.2 takes out. Delete these two lines, and add `"player_health"` after `"audio"` in the list
of names:

	g.weapons.player_hit.emit(20.0, 60.0)
	check("hit_warning", g.msg_lbl.text.contains("60"), g.msg_lbl.text)

(An older copy of the test has `seen.append(g.msg_lbl.text)` and `and seen[3].contains("60")` instead of the second line:
delete those.) Run it without and with `-- --tough-police`. Its headless process may end with an access violation after
printing PASS; the 2.1 copy did so before these steps too, so go by the printed line.

### 3. Checks after integrating

`tools/player_health_test.gd`, `main_wiring_test`, `police_armed_test`, `crews_test`, `wanted_test`. Then in a window: be shot
at from each side on foot and in a car, by day and at night, with the setting off and on. The looks have not been seen.

### 4. Rules to know

- Falls and crashes cost no health today and still do not. `player_health.hurt(damage, from)` is there if the owner asks.
- Missions, side jobs too, may go on using `weapons.player_hp`, `heal_player()` and `melee.heal()`.
- It reads `police._bust_t` (being boxed in): keep the name. `wanted.is_seen()` stops recovery as well, so being followed in
  sight by patrol cars or the helicopter counts as danger.
- `police_armed_test`'s own survival runs with this module added (24 Dec 2026, level 4, moving in the open): median 13 to 15 s
  from full health with it, 15 to 16 s without; about 9 s from the 60 cap. Nothing came back during a fight.
