# Integration notes for the 2.0.0 owner requests

Each chain appends its own section. Re-read this file before adding to it.

## Voiced dialogue (OWNER_REQUESTS_2_0 section 7, "How the voices are made")

New files: `tools/voices/voice_lines.py`, `tools/voices/walk_ons.json`, `scripts/voice_player.gd`,
`tools/voice_test.gd`, `assets/voice/<mission>/*.ogg`, `assets/voice/manifest.json`.
Full detail is in the INTEGRATION block at the top of `scripts/voice_player.gd`.

**main.gd (required, the only change needed for voices to play):**

```gdscript
const VoicePlayer = preload("res://scripts/voice_player.gd")
var voice: Node = null
# in _ready(), after Settings.setup_audio() and after missions, director and phone are set up:
voice = VoicePlayer.new()
add_child(voice)
voice.setup(self)
voice.attach(missions, director, phone)
```

`attach()` connects to signals that already exist (`missions.subtitle`, `director.line_shown`,
`director.scene_finished`, `phone.call_ended`) and polls `phone.current_line()`; nothing in missions.gd,
director.gd, phone.gd or mission_ui.gd has to change. It makes the buses `Phone` (band-pass 300 to 3400 Hz) and
`VoiceCar` (light reverb), both sending to the existing `Voices` bus, and puts an `AudioEffectAmplify`
named `VoiceDuck` on `Music` for ducking.

**export_presets.cfg include_filter: add `assets/voice/manifest.json`** (a plain JSON file, not a resource, so
an export leaves it out otherwise and every line falls back to subtitles only). The .ogg files are imported
resources and export by themselves.

In-car detection: `voice.in_car_fn = func() -> bool: return <player in a vehicle>` if main has no
`player_in_vehicle()` (default tries that, then `missions._in_vehicle()`).

**Optional, cleaner timing (for the owners of those files):**

All three files already have a `game` field; `game.get("voice")` is null in headless tests and before main sets
`voice`, so each line is safe without it.

- missions.gd `_queue_sub()`, first line:
  `var v = game.get("voice") if game != null else null` then
  `if v != null: secs = maxf(secs, v.seconds_for(speaker, text) + 0.25)` (pass the raw `speaker`, before `who()`).
- phone.gd `_next_line()`, after `line_left = line_time(l[1])`:
  `var v = game.get("voice") if game != null else null` then
  `if v != null: line_left = maxf(line_left, v.seconds_for(l[0], l[1]) + 0.3)`.
- director.gd `_fire()` "say" branch, after `sub_left = float(c.get("dur", 3.0))`:
  `var v = game.get("voice") if game != null else null` then
  `if v != null: sub_left = maxf(sub_left, v.seconds_for(str(c.get("who", "")), str(c.get("text", ""))))`.
- Until those are in, voice_player stretches `missions._sub_t`, `phone.line_left` and `director.sub_left` itself
  (`voice.stretch_lines = true`, the default), so they are tidier but not required.
- **Recommended, director.gd `tick()`** (207 of 368 scene lines are longer as voiced than the gap to the next
  "say" cue, so without this a line is cut off by the next one): hold the scene clock while a voiced scene line
  is still playing and the next cue is a "say":
  ```gdscript
  # in tick(), inside `if wait_actor == "":`, replace `t += dt` with:
  var v = game.get("voice") if game != null else null
  var hold_for_voice: bool = v != null and v.speaking() and v.current_kind == "scene" \
          and next_i < cur.cues.size() and str(cur.cues[next_i].get("do", "")) == "say" \
          and float(cur.cues[next_i].at) <= t + dt
  if not hold_for_voice:
      t += dt
  ```
  (camera moves keep running on their own clock, so the shot simply lasts a little longer). The alternative is to
  retime cues in `data/story/scenes_*.json`; `tools/voice_test.gd` prints every "overrun" with its numbers.

**Build steps when lines change (missions 4 to 15 and later):**

```powershell
& "$env:USERPROFILE\Downloads\VoiceStudio-1.6.0-payload\runtime\python.exe" -I tools\voices\voice_lines.py
& $godot --headless --path . --import
& $godot --headless --path . --script res://tools/voice_test.gd
```

Voice Studio must be running (the tool finds its port). New walk-on speakers (not in cast.json) get a voice from
`tools/voices/walk_ons.json` ("mission|speaker" -> cast id) or a stable pick from a pool of minor voices.

**Credits:** lines rendered with the owner's Voice Studio from the "Medway Drive" character profiles, whose
reference clips come from the Piper voices in `third_party/tts/` (tools/voices/make_refs.py): the credits file
needs each Piper voice and its licence (vctk, aru, alba CC BY 4.0; northern_english_male, southern_english_female
CC BY-SA 4.0; cori public domain), as section 7 of OWNER_REQUESTS_2_0.md says. No actor-cloned profile is used.

## Torch and inventory (OWNER_REQUESTS_2_0 section 3)

New files: scripts/inventory.gd (full INTEGRATION block at its top), scripts/inventory_ui.gd, scripts/torch.gd,
scripts/shop.gd, data/items.json, tools/inventory_test.gd (`TEST inventory PASS/FAIL (n failed)`).

main.gd
1. Preloads and fields:
       const Inventory = preload("res://scripts/inventory.gd")
       const Shop = preload("res://scripts/shop.gd")
       var inventory: Node
       var shop: Node
2. _setup_story(), after `missions.setup(self)` (after the garage if wired):
       inventory = Inventory.new(); inventory.name = "Inventory"; add_child(inventory); inventory.setup(self)
       shop = Shop.new(); shop.name = "Shop"; add_child(shop); shop.setup(self)
3. Story or free roam:
       _start_story(): after `var ok: bool = missions.new_story(...) if fresh else missions.continue_story(...)`:
           inventory.set_story_mode(ok)
       _start(i), at its top:                inventory.set_story_mode(false)
       _continue_game(), before SaveGame.apply(self, d, true):
           inventory.set_story_mode(int(d.story.slot) > 0)
       (put it after that line and before `if not ok: _start(0)`; _start(0) then sets free roam itself)
4. Shut both screens:
       _show_menu(), as its FIRST lines (before `Input.mouse_mode = Input.MOUSE_MODE_VISIBLE`, because closing
       them puts the mouse back to captured):
           if inventory: inventory.close_ui()
           if shop: shop.close_menu()
       _reset_world_people() (called by _start, _spawn_at and so every teleport, _start_story), add the same two lines.
5. _draw_minimap_extras(), after the `for k in story_spots:` loop, before the on-foot dot (uses its `ov` and `c2`):
       if shop != null:
           var hq: Vector2 = shop.map_pos() - c2
           if hq.length() < 900.0:
               ov.draw_rect(Rect2(hq - Vector2(12, 12), Vector2(24, 24)), Shop.MAP_COLOUR)
6. At the end of _apply_quality():  if inventory: inventory.refresh_quality()  (it also polls once a second, so
   this only makes the change instant; _apply_quality runs before _setup_story, hence the null check)

scripts/controls.gd ACTIONS (I and L are free in every context; Tab stays weapon_next; no free pad buttons):
       ["inventory", "Inventory", [KEY_I], [], [], [], "play"],
       ["torch", "Torch on / off", [KEY_L], [], [], [], "foot"],

scripts/savegame.gd (inventory is kept in the story slot as missions.save["inventory"]; this carries the free-roam
held torch and a copy of the story data):
       fresh():   add  "inventory": {},
       capture(): var iv = game.get("inventory")
                  if iv != null and iv.has_method("to_save"): d.inventory = iv.to_save()
       apply():   after the missions block:
                  var iv = game.get("inventory")
                  if iv != null and iv.has_method("from_save"): iv.from_save(d.get("inventory", {}))

scripts/settings.gd (optional): new_save() add  "inventory": {} ; DEFAULTS add  "gameplay": {"torch_battery": false}
and a settings toggle; then call inventory.refresh_settings() after it changes.

export_presets.cfg include_filter: add  data/items.json  (append ", data/items.json" to the existing
include_filter string; without it the exported game falls back to the torch only)

Behaviour notes for the integrator (no wiring needed): the inventory will not open while the pause menu, phone,
garage or shop is open, during a director cut-scene, or on foot while player.control_enabled is false; opening the
shop shuts the inventory screen first. In a car the screen opens without freezing anything and its buttons take
no keyboard focus (arrows steer, Space is the handbrake). L is also the car's hard-coded headlight key; the torch
only reads it on foot, so they do not clash.

Missions (optional, for night stealth): inventory.has_item("torch"), inventory.torch_lit(), signal torch_changed(lit).
A night job can hint "Lantern & Lever Hardware on South Eastern Road, Strood, sells torches" when has_item is false.

## Chain: car doors (owner request 6)

Done (owned files): scripts/car_model.gd, scripts/car_doors.gd (class CarDoors), tools/car_doors_test.gd.
Every CarModel.body() now has separate doors (front pair; rear pair on hatch, civic, fiesta, golf, suv, estate;
front pair only on wedge, gt, van; the bus its glazed kerb-side door) hinged at the front edge, cut out of the
lofted shell and side glass, window glass on the door, door mirrors on the front doors (and the sports cars'
side intakes), and a dark cabin tub with seats behind them. Collision is unchanged. A "CarDoors" node sits under
the body root and body() returns it as parts.doors, so the player's car, traffic cars, car_entry shells and
mission cars all have working doors with no change to their scripts. Parked cars in tile MultiMeshes stay one
uncut mesh (they become `car` when taken, see step 2).

API (scripts/car_doors.gd header): CarDoors.of(node), CarDoors.side_name(sign, rear),
CarDoors.stand_local / entry_local / seat_local(style, side) (static, car space), open(side, secs := 0.6),
close(side, secs := 0.6), toggle(side, secs), is_open / is_closed / is_moving / is_fully_open / openness(side),
set_open_now, close_all(now), door_world_point(side), door_world_facing(side), entry_world_point(side),
seat_world_point(side), hinge_world_point(side), door_node(side), sides(), has_door(side); signals
door_opened(side), door_closed(side) when a swing ends. open()/close() on a door already there return true and
emit nothing: check is_fully_open()/is_closed() before waiting for a signal. Sides: "driver" (right, RHD),
"passenger", "rear_driver", "rear_passenger". Calling the other one mid-swing reverses (cancellable).
Points: door_world_point = where the figure waits while the door swings (0.5 m out, 0.3 m behind the door's back
edge, clear of the whole swing); entry_world_point = in the doorway 0.55 m outboard of the seat's hips, where
car_get_in starts and car_get_out ends (docs/CHARACTERS.md "Car clips frame"); seat_world_point("driver") equals
car_entry.seat_local(style).

Timing (docs/CHARACTERS.md): car_get_in / car_get_out are 1.5 s with the root fixed in the seat frame
(root = seat - 0.93 m * k, facing the nose; scale.x = -1 on the passenger side). Door open(side, 0.3) at the
start, close(side, 0.25) at 1.25 s. figure.gd DUR enter_car / exit_car = 1.5.

To do in car_entry.gd / player.gd (owned by another chain):
1. WALK_TO (_try_enter): the path's last point becomes CarDoors.stand_local(style, CarDoors.side_name(_side))
   instead of door_local(style, _side); the room probes in _try_enter and _begin_exit use
   xf * CarDoors.stand_local(...) instead of door_local. Do NOT call _take_parked() early: it only hides the
   MultiMesh car and turns its collision off (no shell is made).
2. _begin_enter, right after `_take_over(_target); vehicle = car`: `var doors := CarDoors.of(car)` (_take_over has
   put `car` in the target's place and rebuilt it with doors if style or paint changed);
   side = CarDoors.side_name(_side). If doors == null or not doors.has_door(side), keep today's path.
   a. doors.open(side, 0.3); over those 0.3 s move the figure to doors.entry_world_point(side), turning to the
      car's heading.
   b. play "car_get_in" (1.5 s) with the root on _seat_xf() (it can stay). At 1.25 s doors.close(side, 0.25).
   c. at the end loop "sit" and _set_driver(true) (or on door_closed).
   Cancel (key again) during a-b: back out to door_world_point (car_get_out from the current time, or lerp),
   then doors.close(side, 0.25), state FOOT.
3. Get out (_begin_exit, at or under EXIT_SPEED): _set_driver(false); doors.open(side, 0.3) at once;
   "car_get_out" (1.5 s) from the seat; 0.3 s from entry_world_point to door_world_point; doors.close(side,
   0.25); FOOT. No room on the driver's side: "passenger" throughout (slide seat_world_point("driver") ->
   seat_world_point("passenger") first).
4. Kit (request 8, story mission 1): as 2 with "passenger" on the player's car: walk to
   door_world_point("passenger"), open, entry_world_point, car_get_in (mirrored), seated at
   seat_world_point("passenger") parented to the car's body root (CarDoors node's parent) so Kit rides visibly,
   close. Out on the Esplanade is 3 with "passenger". Each door animates on its own, so Sam and Kit can get in
   together.
5. Dragging a driver out of a traffic car: _try_enter makes a shell at once and _begin_enter replaces it with
   `car`, so do the drag after _take_over on CarDoors.of(car): open("driver", 0.3), an NPC figure at
   seat_world_point("driver") plays car_get_out (or a "dragged" clip) to entry_world_point("driver") and is pushed
   0.8 m further out, past door_world_point; then the player does 2a-c through the same open door (open() on an
   open door is a no-op).
6. car_entry.gd SHOW_DRIVER can be true now (cabin has a floor and seats; closed glass is still opaque).
7. traffic_car.reuse() and teleports/respawns: CarDoors.of(car).close_all(true).
8. Savegame: nothing (doors load shut).
9. Sound (optional): door_opened / door_closed fire when a swing ends (the close "thunk").

## Chain: game sound (owner request 7, not the voices)

New files (all owned by this chain): `scripts/audio/audio_manager.gd` (main file; full INTEGRATION block in its
header), `synth.gd`, `music.gd`, `engine_sound.gd`, `vehicle_audio.gd`, `traffic_audio.gd`, `ambience.gd`,
`radio.gd`; `tools/audio_bake.gd` (re-bakes `assets/audio/` from synth.gd / music.gd, needs ffmpeg),
`tools/audio_test.gd`; `assets/audio/` (54 baked sounds incl. 3 radio stations, 1.9 MB); `assets/sfx/` (79 Kenney
CC0 .ogg files, 0.6 MB); `docs/CREDITS.md`.

1. **settings.gd** (bus list and keys; raise VERSION to 2):
   - `const BUSES := ["Music", "SFX", "Voices", "Ambience"]` ("Voices" keeps its name: voice_player.gd hangs its
     Phone / VoiceCar buses under it; "Cars" becomes "SFX", "World" becomes "Ambience").
   - `"sound": {"Master": 0.8, "Music": 0.7, "SFX": 0.9, "Voices": 1.0, "Ambience": 0.8, "mute_unfocused": true}`
   - in `_upgrade()`, before filling defaults: `if v < 2:` copy `sound/Cars` to `sound/SFX` and `sound/World` to
     `sound/Ambience` when the new key is missing.
   - phone.gd's ping bus line: `_ping.bus = "SFX" if AudioServer.get_bus_index("SFX") != -1 else "Master"`.
2. **main.gd**: `const AudioManager = preload("res://scripts/audio/audio_manager.gd")`, `var audio: Node = null`;
   in `_ready()` after `Settings.setup_audio()` and after traffic, daynight, car_entry, police, wanted, melee,
   weapons, player and phone exist: `audio = AudioManager.new(); add_child(audio); audio.setup(self)`.
   setup() hooks itself to car_entry (driving()/vehicle polled each frame; entered/exited for doors, or the car's
   CarDoors door_opened/door_closed signals when the car has them), police.busted, melee.hit, weapons.shot,
   player.landed, player.figure.footstep and (only for a phone without its own ping) phone.texted.
3. **main.gd, optional map hooks** (defaults until then: asphalt tyres, pavement footsteps, hum from nearby traffic
   count, no gulls / marsh / pubs / trains): `audio.surface_probe`, `audio.foot_surface_probe`,
   `audio.ambience.road_probe`, `.water_probe`, `.marsh_probe`, `audio.ambience.add_pub(pos)`,
   `audio.ambience.add_rail_bridge(a, b)` (signatures in the audio_manager.gd header, step 3).
4. **main.gd sound tab**: sliders for `["Master", "Music", "SFX", "Voices", "Ambience"]` (labels All sound, Music,
   Effects, Voices, Town) via `Settings.set_volume`; CheckBox "Mute when the game is in the background" on
   `Settings.set_value("sound", "mute_unfocused", on)`; menu buttons call `audio.ui("click" | "back" | "select")`.
5. **controls.gd ACTIONS** (read only if present): `["horn", "Horn", [KEY_H], [], [JOY_BUTTON_LEFT_STICK], [], "drive"]`,
   `["radio", "Next radio station", [KEY_N], [], [JOY_BUTTON_DPAD_LEFT], [], "drive"]`; HUD:
   `audio.radio.station_changed.connect(func(i, t): _message(t))`.
6. **missions / HUD / car_entry**: `audio.mission_passed()`, `audio.mission_failed()` from the missions' pass and
   fail. **car_entry.gd**: `game.audio.watch_doors(target_car)` when the walk to a car starts. Without it a car
   with CarDoors makes no door sound on getting in (`entered` fires only once seated, after the door has shut);
   getting out works once the car has been watched. Optional: `audio.set_indicator(dir)`, `audio.duck(on)`
   (Ambience only; voice_player.gd ducks Music), `audio.set_sprinting(on)`. Do NOT call `audio.phone_ring(on)`
   while phone.gd keeps its own ring (it pings every RING_EVERY while RINGING); use it only if that ping is
   removed. `audio.ui()` may be called from the paused pause menu (its players process ALWAYS).
   Gunshots: the player's gun comes from `weapons.player_weapon`; NPC shots sound like a pistol (the `shot`
   signal carries no weapon id; adding one to weapons.gd would fix it).
7. **docs/ROADMAP.md frame budget table**, new row: `| Sound | 0.3 ms CPU | All players pooled and made at start;
   8 traffic engine voices within 70 m, 3 sirens, 6 ambience beds, loops stopped when silent |`
   (measured 45 us a frame in tools/audio_test.gd with 60 cars, 6 police units and the player's car).
8. Credits screen: show docs/CREDITS.md (Kenney CC0 line is required by the owner's brief).

Test: `Godot --headless --path . --script res://tools/audio_test.gd` -> `TEST audio PASS (0 failed, 32 passed)`.
(Reviewed 20 Dec 2026: player gun read from `weapons.player_weapon`, menu sounds play while paused, radio key
ignored in the aerial view, phone_ring / watch_doors notes above corrected.)

## Chain: police feel (owner request 1, "the police are too op")

Changed (owned by this chain): `scripts/police.gd` (full INTEGRATION block in its header), `scripts/wanted.gd`
(contact fairness only). New: `tools/police_feel_test.gd`. Public API unchanged (busted, siren_changed, units,
clear(), patrol, enabled, can_bust); added `can_pit`, signals `pit_warning(car, side)` and `pit_struck(car)`,
counters `rams`, `rams_at[level]`, `pits`, `pit_warns`, and `road_cap(road_class, level)`.

What changed in play: police speed is capped by the road under them (Traffic.SPEED x 1.12 to 1.4 by level
+ 2 m/s, never over 40 m/s nor 0.8 x the player's car top speed; e.g. level 1 residential 14 m/s / 31 mph,
level 3 primary 24 m/s / 54 mph); they brake for bends on their route and on the player's trail with the
player's own grip (8.5 m/s2), slow through give-way, turning and signal junctions and when the road class
drops, crawl while turning hard, stop short of people (Traffic's people provider) and pull up instead of
meeting the player head-on. Levels 1-2: follow at 9 m + 0.9 s (level 1) bumper to bumper, lights and siren,
box in a stopped player (one unit closes up behind, the next drives round to the front) and bust after 4 s.
Level 3+: one telegraphed PIT at a time (line up beside the rear quarter, 1.4 s white strobe + pit_warning,
then steer in; sideways shove at the rear), per-unit cooldown 30 s, any unit 30/24/18 s at levels 3/4/5, unit
drops back afterwards. Units searching use the last sighting plus 3 s of the player's speed; beyond 35 m a
unit cannot see straight behind itself. wanted.gd no longer counts a contact as the player's crime when the
police car was mid-PIT or drove into the player (`Wanted.police_at_fault()`).

**main.gd: nothing required.** police.setup(self) already reads game.nav and game.car.top_speed.
Optional (recommended, it is the telegraph's on-screen half):

```gdscript
# after police.setup(self) and police.busted.connect(_on_busted):
police.pit_warning.connect(func(_car, _side): _message("Police lining up to spin you: brake or swerve!"))
# _traffic_stats() test line, optional:
print("TEST police: units %d, foot %d, busts %d, rams %d, pits %d" % [police.units.size(), police.foot_count(), police.busts, police.rams, police.pits])
```

Missions that must stay gentle (e.g. an early story chase): `police.can_pit = false` at mission start and
`true` at mission end/fail (alongside the existing `can_bust` / `enabled` switches).

**Sound chain (optional):** a short siren "yelp" on `police.pit_warning`.

**traffic_car.gd / traffic.gd: no change needed.** police.gd reads TrafficCar `_path`, `_pi`, `_yaw`, `_avoid`
and Traffic `_pn`, `_people_ahead()`, `_sig` without writing them; if those are renamed, update
police.gd `_govern()` / `_scan_path()` / `_signal_at()`. TrafficCar.chase_top is now set every physics frame by
police.gd (the old `maxf(chase_top, 34.0)` is gone).

Tests: `Godot --headless --path . --script res://tools/police_feel_test.gd` -> `TEST police_feel PASS (0 failed)`
(builds 9 real tiles round Chatham, about 60-70 s, then 2100-2600 s of simulated chases in about 10-15 s; the
units' spawning is random, so engage times vary run to run); `tools/wanted_test.gd` ->
`TEST wanted, police, weapons and save: PASS (0 failed)`. Debug flags after `--`: `--only-box` (contact blame
and four rounds of the box-in tests only), `--only-people` (four rounds of the people test), `--debug-box`,
`--debug-people`, `--debug-pit`, `--debug-engage`, `--debug`.
(Reviewed 20 Dec 2026: a PIT cut short by losing sight, level 0 or a fresh chase now still costs its 30 s unit
cooldown and the any-unit gap, and clears the unit's "pit_until" fault window; a PIT shove lands only on a
side-on touch on the unit's own side, never from straight behind; lining up or warning is called off in the
same physics frame when the player turns hard or slows (a unit beside him in a sharp turn was counted as a
ram at level 5); a chasing unit now also looks for people towards its aim and leg by leg along its sat-nav
route, not only straight ahead (about 1 in 20 people tests had a unit pass within 0.6 m of a person round a
bend; 41 of 41 stopped short after). Tests added: contact blame (`Wanted.police_at_fault`), the
abandoned-PIT cooldown, and a level-2 box-in where the second unit goes round to block the front (it is sent
every time; it gets right round in roughly half the runs, which the line reports but does not gate). The
per-class speed check now allows one sample up to 3.5 m/s over cap (a unit braking after a road-class flip
at a junction); the share of samples over cap + 1 m/s (about 0.02%) is the main measure.)
Not yet checked in the windowed game: the feel of the PIT shove (`PIT_DV` 2.8 m/s at the rear) and the hint.
Known limits: the front block can fail on narrow streets or when the unit is already past him; brief sideways-g
spikes (p99 about 21 m/s2) need a lateral-acceleration-limited yaw rate in traffic_car.gd (not this chain's
file); a lone level-1 unit can take up to about 2 minutes to reach a player in central Chatham.

## Chain: Old High Street dip, Star Hill to Chatham (owner request 5)

Owned and done: `scripts/lm_bridges.gd` (`LmBridges.road_fix`, pale green girders on the High Street railway bridge),
`scripts/lm_rochester.gd` (six Blender models and their SKIP outlines in tile -2_0), `scripts/lm_chatham.gd` (TEX keys
`hs_*`), `tools/blender/hs_models.py`, `assets/models/hs_*.glb`, `tools/hs_heights.gd`, `tools/hs_dip_test.gd`.
Test: `godot --headless --path . --script res://tools/hs_dip_test.gd` prints `TEST hs_dip PASS (0 failed)`; once the
three changes below are in, it also checks that nothing stands in the High Street lanes at the dip.

**What the brick wedge was:** St Margaret's Banks (the raised road beside the High Street, mapped only 5 to 8 m from
the High Street's centre line) is built as a 10.5 m road with pavements both sides. Its embankment code (`Works._bank`)
saw the High Street 1.5 m or more below it and stood a brick retaining wall at half + 0.85 m = 6.1 m from its own
centre line, which is 1.3 m inside the High Street carriageway, with a strip of grass verge on top; its second
pavement also floated over the lane edge. The High Street itself was pulled down into a V to 0.1 m at x -1309.5,
where the Leech Court car park ramp (layer -1, -0.4 m) shares a node with it. The "1.2 m bump" at x -1309 is not the
railway bridge (that crosses at x -1227, z 683, 80 m east, and is unchanged): the LIDAR along the near kerb reads 1.6
to 2.0 m all the way through the dip, and the higher cells come from the St Margaret's Banks wall bleeding into the
road. The road now follows the true low point (2.0 m at x -1332.6, 1.69 m at the bottom, 1.8 m at x -1293.2).

All three changes are in `scripts/tile_builder.gd` (owned by the terrain/roads chain):

1. `TileBuilder.survey_fix()`: first line of the function body, before the `if key != "-1_0" ...` return:

        LmBridges.road_fix(key, t, p, hts)

2. class `Works`, `_bank()`: replace the first six lines of the `for s in [-1.0, 1.0]:` body

        var e: Vector2 = nr * s * (half + 0.5)
        var o: Vector2 = nr * s * half
        var ra := maxf(ha - G(a + e), 0.0)
        var rb := maxf(hb - G(b + e), 0.0)
        var ea: Vector2 = nr * s * (half + 0.5 + ra * 1.6)
        var eb: Vector2 = nr * s * (half + 0.5 + rb * 1.6)

   with

        # a bank beside a lower road stops short of that road's lanes, kerb included (St Margaret's Banks above
        # the High Street dip stood its wall and verge 1.3 m into the carriageway)
        var reach := half + 0.85
        while reach > 1.5 and (_lane_below(a + nr * s * reach, ha) or _lane_below(b + nr * s * reach, hb) or _lane_below((a + b) * 0.5 + nr * s * reach, (ha + hb) * 0.5)):
            reach -= 0.25
        var e: Vector2 = nr * s * minf(half + 0.5, reach - 0.35)
        var o: Vector2 = nr * s * minf(half, reach - 0.85)
        var ra := maxf(ha - G(a + e), 0.0)
        var rb := maxf(hb - G(b + e), 0.0)
        var ea: Vector2 = e + nr * s * ra * 1.6
        var eb: Vector2 = e + nr * s * rb * 1.6

   in the retaining-wall branch below it replace `var w2: Vector2 = nr * s * (half + 0.85)` with
   `var w2: Vector2 = nr * s * reach`, and add to class `Works`, just above `## embankment: grass verge, ...`:

        ## True when another road's lane runs more than a metre below height top at q (its kerb 0.3 m wider).
        func _lane_below(q: Vector2, top: float) -> bool:
            return in_lane(q, top, -1.0, 14.0, -0.3, owner_id)

3. `build()`: a road tagged `sidewalk=left` gets its pavement on that side only:

        flats[L_PAVE].verge(p,w,hts,pave,kerb,0.1,a2 and oneway)

   becomes

        flats[L_PAVE].verge(p,w,hts,pave,kerb,0.1,(a2 and oneway) or sw == "left")

Checked on a patched copy of tile_builder.gd (tile -2_0): triangles standing in the High Street lanes at the bottom
of the dip went from 81 wall + 68 verge + 63 pavement to 0. Review (21 Dec): the three changes were applied verbatim
to an in-memory copy of the current tile_builder.gd (each anchor text found exactly once, script compiles); the
broader count in `tools/hs_dip_test.gd` (every works/earth/layer face more than 0.4 m above the lanes) goes from 228 to
16, inside the test's limit of 20. Change 2 applies map-wide (any embankment wall beside a lower road now stops at
that road's kerb): over all 546 tiles, embankment faces standing more than 0.4 m above another road's lane went from
6798 to 6056; 55 tiles change, 54 for the better, one (0_5) by a single extra face. `tools/bridge_regression.gd`
still passes (518 records, 0 failures). Change 3 also drops the right-hand pavement from every other road tagged
`sidewalk=left` (31 tiles carry the tag), which is what the tag means. After landing, run
`tools/hs_dip_test.gd` (the lane check then becomes pass/fail) and `tools/bridge_regression.gd`. Where the High Street
road now sits up to 1.2 m below the LIDAR (x -1321 to -1302) the generated cutting walls remain until the
terrain-flush pass (request 4) lowers the ground under the road; my retaining wall model stands 0.2 m behind the
south-west kerb, in front of where the generated wall then sits. Nothing is needed in main.gd: the models come in
through `LmRochester.factories("-2_0")`.

Optional, for the walking-NPC chain: `scripts/walk_graph.gd` reads footway heights straight from the tile's `e`
array (around line 147) and never calls `TileBuilder.survey_fix`, so its High Street footway at the dip (and the
existing -1_0 fixes) keeps the old survey heights. If walkers should follow the built pavement, call
`TileBuilder.survey_fix(key, tg, fp, fh, false)` after `fh` is filled (`key` is the tile key member set in `build()`).

## Chain: terrain flush with roads (owner request 4)

Owned and done: `scripts/tile_builder.gd` (VergeLine, VergeIndex, `_fit_ground`, `_verge_strips` and helpers, the
`verge` result key, `TileBuilder.fit_verges`), `scripts/terrain.gd` (`mesh_from`, `collision_from`, `mesh_height`;
`mesh_arrays` and `collision_faces` unchanged in behaviour). New: `tools/road_terrain_check.gd` (the map-wide check,
INTEGRATION block in its header), `tools/road_terrain_test.gd` (`TEST road_terrain PASS/FAIL (n failed)`),
`docs/road_terrain_spots.tsv` (every remaining spot with position, size and reason).

**main.gd and every other file: nothing required.** The stitching strips are appended to `ground.near`'s own
arrays, so `_prebuild` draws them with the terrain material unchanged; `ground.mid`, `ground.far` and
`ground.faces` (collision) come from the fitted heights. The new result key `verge` can be ignored.

What it does: every road and footway at ground level (not bridges, tunnels, or the stretches Works gives an
embankment or cutting) is a `VergeLine`. Ground vertices under a surface are kept below it (carriageway 5 cm under
the road, so the car's road collision at +4 cm stays on top); vertices within 5 m beyond the outer edge (back of
the pavement, or the carriageway edge) take the edge's height (the lowest edge where several meet, never moved more
than 1.5 m, never on water), easing back to the survey over 6 m more. A stitching strip along each edge (level for
0.5 m, then to the ground 1.5 m further out, or to the halfway line with a neighbouring road or footway at the
height halfway between them) closes what the 5 m grid cannot follow.

Notes for the integrator:
- Cost: the ground stage of `TileBuilder.build` went from about 80 ms to about 1.0 to 1.4 s on the busiest town
  tiles (whole build about 3.4 to 4.2 s before, 4.2 to 4.6 s after, on worker threads). Kill switch:
  `TileBuilder.fit_verges = false` (for example from the lowest quality preset) restores the old ground.
- `Terrain.height()` still returns the raw survey. Things placed with it within about 5 m of a road edge can sit a
  few centimetres (rarely up to 1.5 m) off the drawn ground.
- The Old High Street chain's change 3 above (`sidewalk=left`): if it is applied to the `verge(...)` call in
  `build()`, apply the same condition to `o_r` in the `verge_lines.append(...)` just below the road ribbon
  (`var o_r := w * 0.5 + (2.0 if has_pave and not ((a2 and oneway) or sw == "left") else 0.0)`), or the strips
  will be laid at the back of a pavement that is not there. Its changes 1 and 2 need nothing from this chain.
  Stretches the builder gives a cutting (road over 0.6 m below the survey) keep the survey ground and their walls:
  this pass does not lower the ground under them.

- Tile seams: the outer row of each tile's ground grid keeps the raw survey, because the next tile fits that shared
  row to its own roads only. (Review, 21 Dec: before this the two tiles' grids parted at the seam by up to 2.3 m on
  every pair checked, 58 to 101 of 201 edge vertices over 5 cm; now 0.) Within 5 m of a seam the road edges are
  therefore only partly fitted; the check lists those as "seam".
- Review, 21 Dec: the stitching strips on side -1 of every line were wound the other way round from the ground
  (half of all strip triangles). The terrain shader is `cull_disabled`, so Godot turned their normals down and lit
  them as if from below; they are now wound like the grid.

Results (`godot --headless --path . --script res://tools/road_terrain_check.gd`, all 546 tiles, 5.5 million
samples, about 8 minutes): before, 243,285 spots over 5 cm (2,201,434 gap samples and 64,704 raised samples); after
the review fixes, 13,373 spots (10,046 gap and 8,614 raised samples): 10,635 with a reason and 2,738 without (108
gaps, 2,630 raised bits, mostly 5 to 15 cm, worst 1.64 m on Church Hill (1210, 2045) and 1.30 m on a footway at
(-1971, 55)), and 0 tiles with seam rows off the survey. Remaining spots carry one of three written reasons (two
levels: 6,142, two surfaces at different heights within 2 m; steep: 804, survey ground over 0.6 m off the edge with
no embankment, cutting or wall; seam: 3,689, within 5 m of a tile edge) or none; the ones with none are listed first
in the tool's output and in `docs/road_terrain_spots.tsv`. The owner's target (zero over 5 cm except deliberate
walls and bridges) is not met yet: `TEST road_terrain_check FAIL (2738 failed)`.

After landing anything else in `tile_builder.gd` (for example the Old High Street chain's three changes), run:
`tools/road_terrain_test.gd` (`TEST road_terrain PASS (0 failed)`), `tools/bridge_regression.gd` (`failures=0`),
`tools/regression.gd` (`PASS navigation graph ...`) and, for the totals, `tools/road_terrain_check.gd`.