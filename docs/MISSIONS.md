# Missions as data (1.5.0)

The mission system from roadmap 1.5.0 "Story": every mission, story or side job, is a JSON file in
`data/missions/`. New missions need no code. The engine is `scripts/missions.gd`, the HUD is
`scripts/mission_ui.gd`, progress goes into the story save slots in `scripts/settings.gd`, and
`tools/mission_playtest.gd` checks and plays every mission automatically.

## What 1.5.0 ships

27 side jobs that only need driving, in all seven towns:

| Kind | Jobs | Giver (invented) | How it plays |
|---|---|---|---|
| Taxi fares | 15: two in each of Rochester, Strood, Chatham, Gillingham, Rainham, Hoo and Grain, and a night fare from Rochester (21:00 to 03:00) | Pip's Cabs | Stop at the pick-up, then reach the drop-off before the meter timer runs out |
| Parcel rounds | 7, one per town, 3 or 4 drops each | Wemmick's Parcels | Load at the depot, then deliver to named streets before the round timer runs out. Checkpoint after each drop |
| Mags's marsh deliveries | 5 on the Hoo peninsula: Egypt Bay, Cliffe, St Mary's Marshes, Allhallows (midnight only, 22:00 to 04:00), Grain | Mags | Collect the goods, then beat the tide clock to the shore. Leave the marshes with the goods and the job fails |

Pick-ups and drop-offs are real places from `data/places.json` (stations, churches, parks, landmarks, the
hospital, Priestfield) and real street names from `data/nav.json`. Every point is snapped onto the drivable road
network, and the play-tester checks it is within 40 m of a road. Shops and pubs are never used as job points. The
taxi firm, the parcel firm and every passenger are invented. "Pip" and "Wemmick" come from *Great Expectations*
(out of copyright). Timers come from the sat-nav route length: about 8.5 m/s average plus a margin. The
play-tester checks that each one can be beaten at 14 m/s.

Some places sit far from a road and are reached by the nearest connected road instead:
- Egypt Bay: the end of Wharf Lane, about 800 m inland.
- Cliffe Pools: the track past Cliffe church.
- The Grain sea wall: a track about 370 m in.

## Playing

- **Starting a job.** When you are not on a job, the nearest six jobs within 1.5 km show on the minimap. Stop
  inside a job's start circle and press **J** (`mission_start`) to take it. A job set at night shows its hours
  instead of a prompt. Jobs that drive (taxis, parcels, marsh runs: any side job with a `goto`, `drive_to`,
  `pickup` or `deliver` step not marked `"foot"`, or `"needs_car": true` in its file) start only from a car; on
  foot the prompt says "Get in a car to start this job" (the map circle keeps its colour).
- **During a job.** The goal has a marker on screen, plus an edge arrow when it is out of view. The sat nav is set
  to the goal. The objective and timer sit at the top, money sits under the minimap, and spoken lines appear as
  subtitles. Subtitles follow the Subtitles setting and the subtitle size.
- **Phone.** Press **P** (`phone`) to see the last texts and the nearby jobs. With the phone open, **J** sets the
  sat nav to the nearest job.
- **When a job fails.** **J** retries from the last checkpoint and **Backspace** (`mission_abandon`) gives up.
  Money paid out before the checkpoint is kept. A retry restores the money, the carried goods and the timers as
  they were at the checkpoint, and the car is put back there.
- **Saving.** The slot is written after every checkpoint, pass, fail and give-up.

All three actions are added to the input map at start-up when they are missing, so they can be rebound like any
other action. Gamepad: the left shoulder button starts a job (X is the on-foot interact button), d-pad right
opens the phone, and d-pad down gives up.

When `scripts/phone.gd` is wired in, it owns the **P** key by default (`phone.toggle_with_action = true`): mission
texts go straight to it, and the job list above stays shut. **J** with that phone open still sets the sat nav to
the nearest job. Set `phone.toggle_with_action = false` to use the job list as the phone screen instead.

## File format

A file holds one mission object, or `{"missions": [ ... ]}`. Files load in name order.

```json
{
  "id": "taxi_chatham_1",              // unique
  "title": "Taxi: Chatham station to Fort Amherst",
  "kind": "side",                      // "side" or "story"
  "category": "taxi",                  // taxi | parcel | marsh | ... (map colour, save stats)
  "town": "Chatham",
  "giver": "Pip's Cabs dispatch",      // used in "X only works from ..." prompts
  "summary": "...",
  "time_window": {"from": 21.0, "to": 3.0},   // optional; may wrap midnight; DayNight.hour
  "start": {"x": -611.0, "z": 1062.0, "radius": 25.0, "label": "Chatham station"},
  "fail": {"car_destroyed": true},     // optional mission-wide fail rules (same keys as fail_if)
  "sat_nav": true,                     // optional, default true: route the sat nav to each goal
  "steps": [ ... ]
}
```

Coordinates are world metres: x east, z south. Use x = (lon - 0.53) × 69465.46 and z = -(lat - 51.39) × 110540.

### Steps

| type | fields | what it does |
|---|---|---|
| `goto` | `x, z, radius=15, label, vehicle="any"\|"car"\|"foot", stop=false, hold=0` | Marker and sat nav to the point. Completes inside the radius, in the right vehicle state, under 4 m/s if `stop`, after `hold` seconds there |
| `drive_to` | as `goto`, plus `time`, `fail_text` | A `goto` with its own countdown. Fails with `fail_text` when the time runs out |
| `pickup` | as `goto`, plus `flag`, `count=1` | On arrival, adds `count` to the carry flag |
| `deliver` | as `goto`, plus `flag` | Needs the flag above 0. On arrival, takes one away |
| `wait` | `time`, `label` | Waits (loading, a cut-scene pause) |
| `say` | `speaker`, `text`, `time=3.5`, `block=false` | A subtitle line, queued so it plays while driving. With `block: true` the mission waits for it |
| `phone_text` | `from`, `text` | A text to Sam's phone: a toast, kept in the save (last 20) |
| `timer` | `name="Time"`, `time`, `fail_text` | Starts a named countdown that runs across steps (the tide clock, a parcel round) |
| `timer_stop` | `name` | Stops it |
| `set_time` | `hour` | Sets the time of day (`DayNight.set_hour`) |
| `spawn_marker` | `id, x, z, label, color="#d880ff"` | An extra marker on the map and screen |
| `clear_marker` | `id` | Removes it |
| `checkpoint` | `name`, optional `x, z` (restart point, else the last goal reached), `grace` (seconds added to running timers on a restart) | Snapshot for restarts and the save |
| `payout` | `amount`, `label` | Pays money now. A fail never takes back money paid before the last checkpoint |
| `fail_if` | any of `car_destroyed: true`, `on_foot: true`, `left_area: {x, z, radius, text}` | Adds fail rules |
| `fail_clear` | none | Removes all fail rules |

Load-time checks (`Missions.validate`): the required keys, known step types, sane hours, timers stopped only after
they are started, and every pickup matched by a deliver.

### Story and on-foot additions (1.6.0)

Mission keys: `"chapter": n` (story order: the mission offered next is chapter `save.mission + 1`), and
`"spawn": {x, z, heading, on_foot, car: {x, z}}` (where a story mission opens; `heading` in degrees in the player's
yaw convention: 0 faces north, 90 faces west, -90 faces east). Any goal step can have `"at": "car"`: the goal is
wherever the player's car is when the step starts (x and z are the fallback). A checkpoint can have
`"on_foot": true` so a restart there puts the player on foot beside the restart point.

| type | fields | what it does |
|---|---|---|
| `walk_to` | as `goto`; `vehicle` defaults to `"foot"` | A goal on foot. The sat nav is cleared for walking goals |
| `interact` | `x, z, radius, hold, prompt, label` | A prompt (`game.interact`); the step completes when it is used. Without the module it completes on arrival after `hold` seconds |
| `carry` | `x, z, radius, item, kind="bag"\|"hands", weight, flag, count=1, hold, prompt` | Picks an item up into the bag or both hands and adds `count` to `flag` |
| `load_vehicle` | `x, z` or `at: "car"`, `radius, flag, count=1, into, prompt` | Needs `count` of `flag`; takes the mission's items off the player and adds to the `into` counter |
| `scene` | `id` (from `data/story/scenes_*.json`) | Plays a director scene and waits for it. Timers, patrols and fail rules pause meanwhile |
| `phone_call` | `from` (cast id), `lines` (String, `{who, text}` or `[who, text]`), `block=true` | Rings `game.phone`; blocking calls pause timers like a scene |
| `patrol` | `id, path [[x, z], ...], speed, sight=25, spot_flag, foot_only, loop, delay, fail_text, style` | A scripted patrol car (visual only) on a fixed path; fails the mission if it sees the player within `sight` while carrying `spot_flag` (and on foot, with `foot_only`). Its clock is saved with the checkpoint |
| `patrol_stop` | `id` | Removes it |
| `spawn_vehicle` | `id, style, x, z, heading` | Calls `game.spawn_mission_vehicle()` if main has it |
| `actor` | `id` (cast id), `do`: `"remove"` or `"place"` with `x, z, heading` | Takes a cast figure away (Kit gets in the car) or puts one on the ground, through the director |

**Cast and scenes.** A scene's `walk` / `place` cues for a cast id spawn that character as the shared figure rig,
dressed from its `look` in `data/story/cast.json` (every cast member has different clothes); `sam` moves the
player's own body. Figures stay where the scene left them until an `actor` remove step or the end of the mission.
A figure a scene put there is not in the save, so a checkpoint after that scene needs an `actor` place step just
after it if the character should still be there on "Continue" (story_02 puts Kit back by the car after "At the
statue"). A scene entered while main's load screen is up (`game.waiting_spawn`) waits for the load to finish;
abandoning a mission mid-scene stops that scene (`director.stop()`, no cues emitted).
Every Act 1 mission has an intro and an outro scene: story_01 `m1_arrival` / `m1_esplanade`, story_02 `m2_bet` /
`m2_payoff`, story_03 `m3_boat` / `m3_bay`. A scene's `call` cue can carry `"phone_call": {from, lines}` (rings the
phone after the scene, without holding up the mission), `"text_ref": id` (sends that text) and
`"remove_cast": [ids]`; these happen when the scene is skipped too. While a scene plays, only the director shows
subtitles: a mission `say` line or a call's lines (with no phone) wait and show after it.

`phone_text` can use `{"ref": id}` for a text in `data/story/texts_*.json`; those files also hold a `schedule` of
texts sent a number of seconds after a mission passes. Texts still to come are kept in the story save
(`pending_texts`, written when one is sent and every 10 s while any wait, and on quitting), so they arrive after
quitting and loading; a new story clears them. Retries restore the mission's flags but not the bag or the hands: put
checkpoints where nothing is being carried (a fail takes the mission's items off the player).

Story menu: `missions.new_story(slot)` and `missions.continue_story(slot)` (see INTEGRATION 7 in
`scripts/missions.gd`). The per-mission record in `save.side` is written for story missions too; filter on the
catalogue's `kind` for a side-job scoreboard.

### Story systems (2.0.0)

These step types run in `scripts/mission_systems.gd` (the engine's `sys`). Each uses a game module found by field
name on `game` (`interiors`, `boats` / `spawn_boat()`, `stealth`, `ghosts`, `crews`, `crew_switch`, `climb`,
`interact`, `wanted`, `police`, `weapons`, `car_entry`). Without the module (headless play-tests) a step falls back
to "go to its x, z", so every mission can still be played through by the fake player.

**New keys on any goal step** (`goto`, `walk_to`, `interact`, ... and the goal-like steps below):

| key | meaning |
|---|---|
| `vehicle: "boat"` | Must be at the helm of a boat (`car_entry.in_boat()`). `"car"` now means a car, not a boat |
| `inside: "<interior>"` | The goal is inside that interior. A goal without `inside` needs the player outside: interiors sit high above their doors, at the same x, z, so the distance alone cannot tell |
| `y` | Height of the goal marker (filled in for interior markers); the HUD draws it there when the player is near that height |
| `as: "<slot id>"` | While a `switch_character` pair is set up, only that character can complete it |

**New mission keys:** `"challenge": {...}` or a list of them (optional goals for a bonus, see `challenge`), and
`"fists_only": true` (rival crews and the player's weapons are off for the whole mission; mission 11). A
`checkpoint` can have `"boat": "<spawn_boat id>"`: a restart there puts the player back at the helm of that boat.

**Where x, z come from.** Steps that name an interior, a marker, a route or a climbing surface get their `x, z`
(and `y` inside) filled in when the mission loads, so the data does not repeat coordinates: interior doors from
`interiors.gd` `DEFS`, markers and objects from the interior model, the last point of a route, a climbing surface's
foot. `"marker": "<name>"` (with `interior`) works on any step that has no `x, z` of its own.

**What survives a fail.** Guards (`stealth_zone`), ghosts (`ghost` spawn / walk / lead), crews sent in
(`spawn_crew`), `crew_action` block_road / ally, the switch (`switch_character`), mission boats (`spawn_boat`) and
`interior_set` changes are recorded with each checkpoint. A retry, or "Continue" from the save, takes down what the
failed attempt left and makes the checkpoint's set again; a checkpoint inside an interior restarts the player at
the door and walks him back in. Steps that put people or boats in the world wait until a load-screen spawn has
finished. Objects already taken from an interior stay taken (its state is kept for the session).

#### Interiors

| type | fields | what it does |
|---|---|---|
| `enter_interior` | `interior` (warehouse, havisham, tunnels, dockyard), `portal` (default the first), `radius=15`, `label`, `auto=false` | Goal at the door outside; done when the player is inside (through the door's "Enter" prompt, or straight away on arrival with `auto`) |
| `exit_interior` | `interior`, `portal`, `label` | Goal at the inside door marker (`door_<portal>`); done when the player is back outside |
| `interior_set` | `interior`, any of: `reset: true`, `door` with `locked` and/or `open`, `portal` with `enabled`, `clocks: "all"`, `open_safe: true` | Instant. Puts an interior in the state the mission needs (a locked tunnel door, the front door shut) |
| `take_object` | `interior`, `object` (an `IA_` name: `cash`, `pallet_1`, `ledger`, `money_2`, `crate_3` ...), `flag`, `count=1`, `label` | Goal at the object; done when its prompt has taken it (into the bag or the hands, as `interiors.gd` KINDS says). Adds `count` to `flag`, which a later `deliver` / `load_vehicle` must use up |
| `use_object` | `interior`, `object` (`safe`, `door_1`, `clock_hall` ...), `label` | Done when the object's prompt is used (the safe only once it is open) |
| `set_clocks` | `interior="havisham"`, `label` | The clock puzzle: the marker moves from clock to clock; done when every clock in the house is going (`clocks_running == clocks_total`), which opens the safe |

Marker names (inside): **warehouse** door_main, spawn_main, loot_cash, loot_pallet_1, loot_pallet_2, shutter,
office, office_door, fire_door, guard_1..3, rival_spawn_1..3, cover_1..4; objects cash, pallet_1, pallet_2.
**havisham** door_front, spawn_front, safe, loot_ledger, at_clock_hall, at_clock_drawing, at_clock_dining,
at_clock_study, at_clock_library, guard_post_1..2, guard_route_1..12, hide_1..3, lady; objects clock_hall,
clock_drawing, clock_dining, clock_study, clock_library, safe, ledger. **tunnels** door_sally, spawn_sally,
door_lines, spawn_lines, door_1_front, door_1_back, door_2_front, door_2_back, loot_money_1..3, chamber, guard_1..3,
soldier_1..7; objects door_1, door_2, money_1..3. **dockyard** door_main, spawn_main, side_door, guard_1..4,
rival_spawn_1..2, police_spawn, loot_cash_1..2, loot_crate_1..4, cage, cage_gate, office, office_door, crates,
cover_1..3; objects cash_1, cash_2, crate_1..4. Outside (street level): warehouse shutter_out, van_out,
lookout_out; havisham gate_out, car_out; tunnels sally_port, ditch_out; dockyard van_out, kit_wait_out; and
`door_out_<portal>` for every portal.

#### Boats

| type | fields | what it does |
|---|---|---|
| `spawn_boat` | `id`, `style` ("launch" or "rib"), `x, z`, `heading` (deg), `ai` {`mode`: follow \| ram \| goto, `target`: "player" or another boat id, `gap=9`, `skill=1`, `goal`: [x, z]} | Instant. A drivable boat on the water (y is the surface); with `ai` it drives itself and cannot be boarded |
| `remove_boat` | `id` | Instant. Takes it away (not while the player is in it) |
| `boat_to` | `x, z, radius=15, stop, hold, label`; `vehicle` defaults to `"boat"` | A goal on the water. No sat nav (no roads on the river) |

#### Stealth and ghosts

| type | fields | what it does |
|---|---|---|
| `stealth_zone` | `guards`: [{`route`: [[x, z] \| [x, y, z] \| marker name ...], `waits`, `mode` loop \| pingpong \| once \| stand, `yaw`, `range=22`, `angle=55`, `hear=9`, `speed=1.4`, `torch`, `look`, `snap_ground`}], `interior` (route marker names are looked up there), `response` fail \| police \| rivals \| none (default fail), `fail_text`, `police_level=2`, `lamps` [[x, y, z, r]], `radio=25` | Instant. Guards patrol until `stealth_end` or the mission ends. An alert with `response: "fail"` fails the mission; every alarm counts against the `no_alarms` challenge |
| `stealth_end` | none | Instant. Guards gone |
| `follow_unseen` | `route` (2+ points as above), `interior`, `speed=1.3`, `waits`, `look`, `max_dist=35`, `warn_dist=25`, `min_dist=3.5`, `lost_grace=6`, `glance_every=[6, 11]`, `glance_time=1.8`, `range=18`, `angle=50`, `lost_text`, `seen_text`, `name`, `keep_walker=false`, `label` | Follow a walker without being seen. The marker rides on the walker; done when the walk ends; fails if the player falls behind too long or is seen when it glances back |
| `ghost` | `do`: `spawn` (`id, kind` lady \| soldier \| boy \| hitchhiker, `x, z`, `heading`, `look`, `keep`), `walk` (`id, route, interior, speed, loop, scare_radius, scare_secs`), `lead` (as `ghost_lead`, but does not wait), `passenger` (`text`, `id="hitchhiker"`, `speaker`, `appear`, `hold`, `line_secs`, `fade_out`), `say` (`id, text, secs=3, speaker`), `vanish` (`id, secs=1.5`), `remove` (`id`) | Instant. Original ghost figures; lines go through the mission subtitles |
| `ghost_lead` | `id`, `kind`, `route` (2+ points), `interior`, `look`, `speed=1.6`, `wait_dist=9`, `resume_dist=5`, `vanish_at_end=true`, `end_line`, `speaker`, `radius`, `label` | The ghost walks the route ahead of the player, waiting when he lags; done when it arrives (spawned at the route's start if not already there) |
| `photo` | `spot`, `x, z`, `y` (default ground + 1.2), `max_dist=60`, `label` | A ghost-hunt photo: done when the "photo" action (T) takes a picture that counts (spot in frame, near enough, unblocked, at night) |

#### Crews and the switch

Crew names: `lantern_boys`, `brice`, `havisham`, `brook_end`, `player_crew`, `gate_lads` (the Gate Lads are
bystanders only, as in STORY_MODE).

| type | fields | what it does |
|---|---|---|
| `spawn_crew` | `crew`, `count` or `waves` [sizes] or `members` [cast ids], `x, z`, `mode` melee \| ranged \| follow \| guard \| bystander, `van_from` [x, z], `chase`, `van_speed`, `hp`, `weapon`, `accuracy`, `next_at`, `post` [x, z] | Instant. Sends a crew in (on foot, or by van from `van_from`) |
| `defeat_crew` | `crew`, `label`, `time` (s, optional: survive that long instead), `escape` {x, z, radius=60} (getting that far away also ends it), `escaped_flag` | Waits until nobody of that crew is standing and no van or wave is still to come |
| `survive_waves` | `crew`, `waves` [sizes], `x, z`, `mode`, the `spawn_crew` options, `time`, `escape`, `label` | Sends the waves and waits as `defeat_crew` |
| `crew_action` | `do`: `escort` (`crew, cast [ids], x, z, speed=1.1`), `block_road` (`x, z, heading, stop_crew, style="van"`), `ally` (`crew, other, allied=true`), `post` (`crew, x, z`), `fists_only` (`on=true`) | Instant |
| `clear_crew` | `crew` (optional: all) | Instant. Takes a crew away |
| `switch_character` | `a`, `b`: {`id`, `kind` foot \| car, `x, z`, `heading`, `style`, `goal` [x, z], `look`} | Instant. Sets up the two-person switch (key K); the player becomes `a` |
| `switch_to` | `id` | Switches to that character (waits up to 5 s until a switch is allowed) |
| `switch_end` | none | Instant. Back to one player |

#### Climbing, searching, the heist loop, chases and the police

| type | fields | what it does |
|---|---|---|
| `climb_to` | `surface` (waghorn, castle_east, castle_south, castle_west, castle_north), `down=false`, `label`, `radius` | Goal at the foot; done when the player is on top (or, with `down`, back at the bottom) |
| `search_objects` | `objects` [{`x, z` or `marker`, `label`, `prompt`, `hold`, `wrong_text`}] (2+), `right` (index or "random"), `flag`, `count=1`, `item`, `kind` bag \| hands, `weight`, `prompt="Search"`, `hold=1.5`, `radius=1.8`, `interior`, `wrong_text`, `right_text`, `label` | Pick the right one of N: each object has a prompt; a wrong one says so and goes; the right one gives the item and adds to `flag` |
| `loot` | `items` [{`x, z` or `object` (interior), `item`, `kind`, `weight`, `value`, `prompt`, `hold`, `radius`}], `at: "car"` or `x, z` (where it is loaded), `required` (default all), `into="loaded"`, `value_flag`, `label`, `prompt`, `hold`, `radius`, `interior` | The heist loop (load_vehicle with a required take): fetch items in any order, load each into the vehicle. Done when all are in, or when `required` are in and the player drives off. `into` counts loaded items, `value_flag` adds up their `value` (for `take_over`) |
| `chase` | `mode`: `follow` / `catch` with `target` {`style` (a car style, or "launch" / "rib" for a boat), `paint`, `path` [[x, z] ...], `speed` m/s}, `max_dist=120`, `lose_time=8`, `lost_text`, `catch_dist=8`, `fail_text`; `escape` with `by` police \| crew \| boat, `level=2`, `crew`, `count`, `from` [x, z], `style="rib"`, `ai="ram"`, `skill`, `lose_dist=150`, `hold=5`, `catch_dist=7`, `caught_time=4`, `fail_text`, optional `x, z, radius` (a place to reach); `label`, `vehicle` | follow: stay within `max_dist` until the target reaches the end (it eases off if the player falls behind). catch: get within `catch_dist` before it gets there. escape: get `lose_dist` away from every pursuer for `hold` s (or to `x, z`; by police: until the wanted level is 0) |
| `wanted` | `level` 0..5, `police` (true / false: police on or off for the rest of the mission) | Instant |
| `lose_police` | `label`; to make it easier: `head_start` (s before the police set off), `grace` (s of being chased before they can arrest him), `tire` (s of being chased after which the level goes down by one), `max_level` (crimes on the way cannot pass it) | Waits until the wanted level is 0 |

#### Who is present when someone speaks (2.0.0)

Keys any step may carry. `tools/talk_presence_test.gd` fails a `say` from anyone who is not placed, in a crew,
switched to, the step's `passenger` or marked as a phone line.

| key | on | what it does |
|---|---|---|
| `passenger` | any step | A cast id (e.g. `"kit"`). While the steps ask for it, that director figure rides in the player's passenger seat: it walks round and gets in when the player gets in (or is put straight into the seat if it is missing or far off, e.g. after a checkpoint restart), and gets out with the player (`car_entry.gd`) |
| `waits_in_car` | a step with `passenger` | The passenger stays in the seat when the player gets out (story_04: Kit waits in the van) |
| `phone` | `say` | The speaker is not there but on the phone: the line plays through the phone filter (`voice_player.gd` kind "call") |
| `challenge` | `kind`: `no_alarms`, `not_wanted`, `take_over` (`flag`, `value`), `under_time` (`value` s), `no_damage` (`value`=35: car damage at most); `reward`, `label` | Instant. Arms an optional challenge (also as the mission's `"challenge"`). At the end each is shown as done or missed; each one met pays its `reward` as a bonus (in `last_result.bonus`, the mission's earned money and `save.side[id].challenges`) |
## The save (settings.gd, story save version 2)

Version 1 saves from 1.4.0 are upgraded in place: missing keys get fresh values and nothing is reset.

```
version 2, mission (next story mission), checkpoint (step of the last story checkpoint), money, done (story ids),
side: {job id: {"done": n, "best_time": s, "earned": £}},
resume: {} or {"id", "step", "flags", "timers", "money", "earned", "x", "z", "rules", "markers", "sys"},
  ("sys": the story-system state at the checkpoint: {"spans", "inside", "alarms", "wanted_seen", "chal"})
stats: {"fares", "parcels", "marsh", "jobs", "earned", "failed"},
phone: [{"from", "text"}] (last 20), time,
pending_texts: [[seconds left, from, text]] (scheduled texts not yet sent; extra key, no version change),
garage: {} (owned cars at the lock-up, scripts/garage.gd; extra key, no version change)
```

`missions.resume_saved()` carries on a mission from `resume`, for "Continue" on the story menu (whole-game saves
arrive in 2.0.0). `Settings.slot_prefix` moves the slots elsewhere; the play-tester uses this so it never touches
real saves.

## Frame budget (0.5 ms)

- Triggers are checked five times a second, and the scan for nearby jobs runs once a second over about 30 jobs.
- The minimap list (`get_map_markers()`) is cached and rebuilt only when something changes.
- The HUD changes label text only when the shown value changes (the timer only when the whole second changes).
- On screen, at most 6 circles and an arrow are drawn, with each marker's ground height read once.

## Testing

```
godot --headless --path . --script res://tools/mission_playtest.gd [-- --only=<id> --verbose]
godot --headless --path . --script res://tools/story_act1_test.gd
godot --headless --path . --script res://tools/story_act1_m45_test.gd     # missions 4 and 5
godot --headless --path . --script res://tools/story_act2_test.gd         # missions 6 to 11
godot --headless --path . --script res://tools/story_act3_test.gd         # missions 12 to 16, ghost hunts, turf runs
godot --headless --path . --script res://tools/story_full_test.gd         # the whole story from a fresh save
```

`story_full_test.gd` plays "New story" in a fresh slot through all sixteen chapters with a teleporting
auto-player, starts each chapter the way the menu's Continue does (a fresh engine reading the save), quits and
resumes odd chapters at their first checkpoint, buys a car at the lock-up after chapter 5, and checks the save,
money (payouts plus challenge bonuses), scheduled texts and chaining after every mission, and that nothing is left
to play after the epilogue. The mission play-tester's money checks after a retry or resume include the challenge
bonus, and a checkpoint that restarts at the mission's own spawn is exempt from the road rule.

`story_act1_test.gd` checks the Act 1 data (cast, scenes, texts), the patrol in The Cone, prompts, scenes and
calls through fake modules, the story offer and scheduled texts, and the glue to main.gd (story menu starts,
on-foot starts after a load-screen spawn, texts to phone.gd, the snap-to-road fallback, double prompt presses),
plus, with the real director: call cues ringing the phone (also when skipped), no subtitle shown twice during a
scene, cast figures spawned and cleared, and scheduled texts surviving a quit and reload.
`tools/phone_director_test.gd` checks the cast looks (all valid, no two tops alike) and the director's figures
(spawn, walk, arrive, stay, clear; Sam as the player's body with control off during the scene). The play-tester
also checks that every driving side job refuses to start on foot and starts from a car.

The play-tester:
- loads the catalogue and fails on any schema error;
- checks that taxis and parcels cover all seven towns, that there are 3 or more marsh jobs on the peninsula, and
  that no two start circles overlap;
- checks the save upgrade from version 1, and that broken missions are rejected;
- runs a fixture mission that uses every step type;
- tests job offers near the player.

For each mission, it then:
1. checks that every point is on the map and within 40 m of a road, and that goals lie inside their fail area;
2. checks that every timer can be beaten along sat-nav routes;
3. does a clean run with a fake player who teleports from goal to goal, then checks the payouts, the checkpoints
   reached and the saved slot;
4. checks that the job is closed outside its time window;
5. lets the last clock in the mission run out, then checks the fail, the fail count saved, and that the retry
   restores the step and money at the checkpoint and still passes with the right total;
6. wrecks the car, then retries;
7. leaves the area, then retries;
8. resumes from the saved checkpoint in a new engine and finishes.

Story systems: `tools/mission_systems_test.gd` checks the load-time look-ups (interior doors and markers, climbing
surfaces, route ends), the schema and challenge scoring; `tools/mission_playtest.gd` plays one fixture mission
that uses every story-system step type (`fixture_story_systems`, `fixture_covers_new_types`,
`schema_rejects_bad_systems`, `fixture_systems_resume`).

## Adding jobs

Write a JSON file by hand, or copy one and edit it. Run the play-tester, which tells you if a point is off the
road or a timer is impossible. The 1.5.0 files came from a one-off generator script run outside the project. It
snapped places to class 1 to 3 roads with `Nav`, sized timers from `Nav.route()` lengths, and rounded the
coordinates to 0.1 m. The files are now the source of truth.
