# Integrating 2.1 (car specs and mods)

Each chain of the 2.1 work lists here, under its own heading, the exact changes it needs in files it does not
own. Append; do not rewrite another chain's section. Line numbers are as of 23 Dec 2026.

## Chain: car physics (VehicleSpec, VehicleModState, Boost, car.gd)

Done in this chain's own files, nothing to integrate: `scripts/car.gd`, `scripts/vehicle_spec.gd`,
`scripts/vehicle_mods.gd`, `scripts/boost.gd`, `data/cars/*.tres` (nine, one per `CarModel.STYLES` key),
`tools/vehicle_spec_test.gd`, `tools/mods_test.gd`, `tools/make_car_specs.gd`.

With none of the steps below done the game runs exactly as 2.0.0: no car has mods, the "nos" action does not
exist and `car.gd` checks for it before reading it.

Use the three scripts by preload, not by class name (the class names are declared, but the editor has not
listed them yet, and a preload works either way):

```gdscript
const Spec = preload("res://scripts/vehicle_spec.gd")
const Mods = preload("res://scripts/vehicle_mods.gd")
const BoostModel = preload("res://scripts/boost.gd")
```

Do not name a constant `VehicleSpec`, `VehicleModState` or `Boost`: once the editor lists the classes that is
a clash.

### Rule that every caller of `car.set_style()` must know

`car.set_style(style, paint)` now makes the car standard (`car.mods = null`), because mods belong to an owned
car and `car.gd` cannot know which car it has become. Whoever knows calls `car.set_mods(state)` straight after.
Taking a car off the street (`car_entry.gd:683`) and the crew's cars (`crew_switch.gd:94`) want it standard, so
they need no change.

### 1. `scripts/controls.gd` (the "nos" action)

In `ACTIONS`, after the `"radio"` row (line 37), add:

```gdscript
	# nitrous (2.1, scripts/car.gd _read_input)
	["nos", "Nitrous", [KEY_SHIFT], [], [JOY_BUTTON_X], [], "drive"],
```

Shift is `sprint` and pad X is `interact`, both on foot only, so neither clashes in the `drive` context. The
plan's header comment says 36 actions; it becomes 37. `tools/controls_test.gd` has no fixed count.

### 2. `scripts/garage.gd` (mods per owned car, Tune tab)

1. An owned-car entry gains `"mods": {}` (a `Mods.to_dict()`; missing or `{}` means standard). In `data()`
   (line 118) the starting car becomes `{"style": START_CAR, "paint": [], "damage": 0.0, "mods": {}}`; a bought
   car gets `"mods": {}` too.
2. Taking a car out (line 248), straight after `c.set_style(str(e.style), col)`:
   `c.set_mods(Mods.from_dict(e.get("mods", {})))`
3. Respray (line 304): keep the fitted state across the `set_style`:
   `var keep = c.mods` before it, `c.set_mods(keep)` after it.
4. `sync_current()`: also store the mods, so the bottle level is saved:
   `e["mods"] = c.mods.to_dict() if c.mods != null else {}`
5. Tune tab: change fields of the car's state (`c.mods`, or a new `Mods.new()` if it is null), then call
   `c.set_mods(state)` again to refit, then `sync_current()` and `_save()`. Fields and ranges:
   `ride_height_offset` -0.18..0.05, `turbo_stage` 0..3, `nos_capacity` (seconds; `Mods.NOS_BOTTLES` =
   0, 8, 14, 20), `nos_shot_kw` (`Mods.NOS_SHOTS` = 35, 55, 75), `tyres` 0..3, `brakes` 0..3, `exhaust` 0..3,
   `remap` 0..2. Prices are the garage's to set; none are in `vehicle_mods.gd`.
6. Refill: `var secs: float = c.nos_refill()` fills the bottle and returns the seconds of gas added
   (0..capacity); charge `ceil(secs * price_per_second)`.
7. Rolling road read-out: `state.peak_power_kw(spec)` (kW at full boost), `state.top_speed(spec)` (m/s),
   `BoostModel.spool_time(stage)` (s), `BoostModel.max_psi(stage)`, `state.drop(spec)` (the drop the car really
   gets: most cars bottom out before -0.18, see open issues), with `var spec = Spec.for_style(style)`.
   0-60 is not a formula; measured figures for the civic are in `tools/mods_test.gd`'s output.
8. `PRICES` and the car names can come from the spec: `Spec.for_style(s).price`, `.display_name`
   (invented names; `CarModel.STYLES[s].name` still says "Civic-style", "Fiesta-style", "Golf-style").

### 3. `scripts/savegame.gd` (free roam's car)

1. `fresh()` line 49: `"car": {"style": "civic", "paint": [], "damage": 0.0, "mods": {}},`
   (`upgrade()` then gives old saves `mods: {}`; no VERSION raise is needed for an added key, but raise it if
   that is the rule.) In `upgrade()` add: `if typeof(d.car.get("mods")) != TYPE_DICTIONARY: d.car["mods"] = {}`
2. `capture()` after line 107:
   `d.car["mods"] = car.mods.to_dict() if car.get("mods") != null else {}`
3. `apply()`: the `set_style` at line 245 clears mods, so after the `if car.get("style") != ...` block (and
   outside it, so a same-style load still refits) add:
   ```gdscript
   if car.has_method("set_mods"):
       var md: Dictionary = d.car.get("mods", {})
       car.set_mods(null if md.is_empty() else Mods.from_dict(md))
   ```
   In story mode the garage's entry is the truth; let `garage.gd` refit after this as it does for damage.

### 4. `scripts/main.gd` (hook-up only)

1. Car picker (line 2412) and the test helpers (2968, 3005, 3063, 3419) call `car.set_style`: the picker is
   free roam, so keep the mods if wanted: `var keep = car.mods` / `car.set_mods(keep)` round it. The tests want
   a standard car and need nothing.
2. HUD, read each frame from `car` (plain properties, no calls): `car.rpm`, `car.gear` (0 = first),
   `car.spec.redline_rpm`, `car.boost_psi` and `BoostModel.max_psi(car.mods.turbo_stage)` for the gauge's
   full scale, `car.heat` (0..1, warn above 0.8; 1.0 is the cut), `car.nos_fraction` (0..1), `car.nos_active`.
   Show the boost gauge only when `car.mods != null and car.mods.turbo_stage > 0`, the bottle only when
   `car.mods != null and car.mods.has_nos()`.
3. Camera: ease the FOV out while `car.nos_active` (the plan's FOV kick).
4. Free-roam tuning overlay: same calls as the Tune tab (section 2, step 5), nothing charged.
5. Sparks and flame: connect once after the car is made (the signals are on the `Car`, so they survive
   `set_mods`):
   `car.scraped.connect(func(pos: Vector3, speed: float, depth: float): ...)` (sent at most every 0.08 s
   while a sill is on the road), `car.nos_flame.connect(func(on: bool): ...)`, `car.nos_purge.connect(...)`.
6. Police interest: `car.nos_active` and `car.exhaust_loudness` (0..1) are the inputs for the wanted nudge.

### 5. `scripts/audio/` (whistle, blow-off, scrape, purge, exhaust)

All from the `Car` passed to `vehicle_audio.attach(v)`; guard with `v.has_signal("scraped")` (boats have none).
Connect in `attach()` and disconnect from the previous vehicle.

1. `v.turbo_whistle(level: float)`: 0..1, sent only when it moves by 0.05; set the whistle loop's volume and
   pitch from it (0 = stop).
2. `v.turbo_blow_off(strength: float)`: one-shot on lifting off with boost up; volume by strength (0.35..1).
3. `v.scraped(pos: Vector3, speed: float, depth: float)`: scrape sound at `pos`, loudness by speed; or run a
   loop while `v.scraping` is true.
4. `v.nos_flame(on: bool)`: hiss/roar loop on and off. `v.nos_purge()`: one-shot hiss. `v.nos_empty()`: a
   sputter if wanted.
5. `v.overheated(on: bool)`: a warning chime if wanted.
6. Exhaust: `v.exhaust_loudness` and `v.exhaust_tone` (both 0 standard .. 1 straight-through); suggested
   `engine.volume_db = 6.0 * v.exhaust_loudness` and a brighter filter with tone. Read them in `attach()`
   and again when `v.mods` changes (cheap enough to read each `update`).
7. The engine sound already follows the mods: `vehicle_audio.update` passes `v.top_speed` to
   `engine.drive()`, and `car.top_speed` is now the modded top speed, so the gears stay in step with
   `car.rpm` / `car.gear` (same five-speed box, same shift points; the sound alone has the 0.2 s shift cut).

### 6. `scripts/car_model.gd` (camber, flame and spark points)

1. Camber: `car.camber` (radians, negative = tops lean in; -1.8 degrees on a slammed civic, 0 standard). The
   wheel meshes are children of the spinning `VehicleWheel3D`s (`car.wheels[i].get_child(0)`), so camber has to
   go on a node between the wheel and its mesh that is counter-rotated against the spin, or be baked into the
   mesh; `car.gd` does not apply it.
2. `car.ride_drop` (metres the body sits below standard; negative = raised) is the real drop if the model
   wants to check arch clearance. On a slammed civic the tyre tops sit 70 mm further up inside the arches.
3. Spark points are the `scraped` positions (world space). Flame point: the tailpipe, model's choice.

### 7. Speed humps (tile builder / landmarks chain)

The scrape rays use the car's own `collision_mask`, so a hump only needs ordinary road collision. The test
hump is a 75 mm x 3.7 m round top (`tools/mods_test.gd` `_hump()`): a standard civic clears it by 50 mm at
20 mph, a slammed one scrapes (0.2 damage points a hump).

### 8. Editor class list (optional)

`class_name VehicleSpec`, `VehicleModState` and `Boost` are declared but `.godot/global_script_class_cache.cfg`
is only rewritten by the editor (or `--import`). Nothing here needs it. Opening the project in the editor once
registers them; the `.tres` files load either way (they reference the script by path).

### Tests to keep green

```
godot --headless --path . --fixed-fps 120 --script res://tools/vehicle_spec_test.gd   # 2.0.0 handling, 2% band
godot --headless --path . --fixed-fps 120 --script res://tools/mods_test.gd
```

`vehicle_spec_test.gd` also fails if a `data/cars/*.tres` stops matching `CarModel.STYLES`, so a new car
needs its style in `STYLES`, its row in `VehicleSpec.EXTRA` (or a hand-written `.tres`) and a new `BASELINE`
row (`-- --record` prints one).

## Chain: new cars and mod looks (car_model.gd, data/cars, new_cars_test)

Done in this chain's own files: `scripts/car_model.gd` (eight styles in `STYLES`, listed in `STYLES_2_1`; camber,
fitted parts, flame, sparks and purge in its last section), `data/cars/{saloon,city,mini,smallvan,hothatch,pickup,
coupe,tuner}.tres` (hand-written, every field given), `tools/new_cars_test.gd`. Line numbers as of 23 Dec 2026,
after the review; `main.gd`, `warmup.gd` and the audio files are being edited by 2.0.1, so find each place by the
quoted text, not the number.

Reviewed 23 Dec 2026 (second pass). Fixed in this chain's files: the five 2.0.0 styles that still had plain
names (wedge, gt, van, suv, estate) now carry the spec's invented name, so all 17 `CarModel.STYLES[...].name` are
"<display_name> (<description>)"; `fit_mods()` / `fit_parts()` now put the flame and sparks out, because
`car.set_mods()` replaces the boost model mid-flow and the old one never sends `nos_flame(false)`. New checks in
`new_cars_test`: every 2.1 car on the lowest setting at rest, in a 30 mph full-lock corner and on a 12% hill.

With none of the steps below done: the eight cars are already in the free-roam car picker (it lists
`CarModel.STYLES`) and drive; `tools/vehicle_spec_test.gd` FAILS until step 1 (it has no baseline for them);
no car shows camber, parts, flame or sparks until step 2; the lock-up does not sell them until step 3; traffic
does not use them until step 4.

| style | name | class | price | drive | kW / kg | 0-60 s | top after 100 s mph | circle m |
|---|---|---|---|---|---|---|---|---|
| saloon | Garrow Aldwick | saloon | 550 | RWD | 77 / 1120 | 11.5 | 99 | 11.3 |
| city | Halden Dot | city | 650 | FWD | 50 / 900 | 14.1 | 92 | 9.9 |
| mini | Dunmore Pip | classic | 800 | FWD | 46 / 680 | 11.9 | 87 | 9.3 |
| smallvan | Stroudley Dray | van | 1100 | FWD | 66 / 1380 | 16.1 | 91 | 11.3 |
| hothatch | Marlowe Kite 200 | hot_hatch | 2400 | FWD | 147 / 1180 | 6.6 | 139 | 11.1 |
| pickup | Stroudley Oast | pickup | 2800 | AWD | 105 / 1900 | 14.3 | 94 | 13.0 |
| coupe | Aldermoor Petrel | coupe | 4200 | RWD | 170 / 1420 | 6.4 | 147 | 11.8 |
| tuner | Kitsune Kaido R | tuner | 5200 | RWD | 206 / 1480 | 5.5 | 154 | 11.6 |

### 1. `tools/vehicle_spec_test.gd` (so it passes again)

As it stands: `TEST vehicle_spec FAIL (56 failed of 803 checks)`, all on the eight new styles. With the two
steps below applied to a temporary copy (re-run in the review, rows taken from this file):
`TEST vehicle_spec PASS (0 failed of 675 checks)`, largest difference from the 2.0.0 baseline 0.2250%.

1. In `BASELINE`, after the `"estate"` row (line 30), add these rows (recorded with this test's own procedure):

```gdscript
	"saloon": {"t60": 11.5196, "t30_70": 12.1877, "vmax": 44.2165, "brake60": 17.4863, "lat_g": 0.8909, "circle_fwd": 11.3350, "circle_rev": 28.5755, "roll": 3.8718, "rest_y": -0.0330},
	"city": {"t60": 14.0841, "t30_70": 16.3056, "vmax": 40.9993, "brake60": 15.1821, "lat_g": 0.9431, "circle_fwd": 9.9265, "circle_rev": 28.4299, "roll": 3.5921, "rest_y": -0.0290},
	"mini": {"t60": 11.9004, "t30_70": 14.1135, "vmax": 38.7925, "brake60": 12.4536, "lat_g": 1.0072, "circle_fwd": 9.2570, "circle_rev": 28.2852, "roll": 3.7222, "rest_y": -0.0234},
	"smallvan": {"t60": 16.1366, "t30_70": 19.1696, "vmax": 40.8914, "brake60": 19.8228, "lat_g": 0.9112, "circle_fwd": 11.3435, "circle_rev": 18.2106, "roll": 2.7052, "rest_y": -0.0307},
	"hothatch": {"t60": 6.6251, "t30_70": 5.7511, "vmax": 62.2616, "brake60": 18.1377, "lat_g": 1.0527, "circle_fwd": 11.0726, "circle_rev": 27.6250, "roll": 3.0545, "rest_y": -0.0273},
	"pickup": {"t60": 14.3132, "t30_70": 16.5349, "vmax": 42.1418, "brake60": 23.4949, "lat_g": 0.8677, "circle_fwd": 12.9939, "circle_rev": 12.9056, "roll": 2.6799, "rest_y": -0.0334},
	"coupe": {"t60": 6.3528, "t30_70": 5.8896, "vmax": 65.7876, "brake60": 20.2363, "lat_g": 1.0913, "circle_fwd": 11.8298, "circle_rev": 11.7532, "roll": 3.0794, "rest_y": -0.0284},
	"tuner": {"t60": 5.4645, "t30_70": 5.0060, "vmax": 68.6263, "brake60": 20.7012, "lat_g": 1.1525, "circle_fwd": 11.6013, "circle_rev": 11.5278, "roll": 3.3039, "rest_y": -0.0273},
```

2. In `_check_specs()`, straight before `var fb: Resource = spec_script.from_style(style)` (line 150), add:

```gdscript
		if style in CarModel.STYLES_2_1:
			continue    # hand-written specs: drive, suspension and steering are not CarModel's defaults
```

(`VehicleSpec.EXTRA` needs no rows: every 2.1 car has a file. `from_style()` is only their fallback.)

### 2. `scripts/car.gd` (camber, fitted parts, flame, sparks, purge: five places)

1. `_make_wheels()`, after `w.add_child(wm)` (line 387):
   `CarModel.set_camber(wm, camber, signf(float(wd[0])))`
   (zero camber adds no node; a cambered wheel gets one small node that runs each frame, player's car only).
2. `_ready()`, after `_make_boost()` (line 133):

```gdscript
	CarModel.fit_mods(_parts, mods)
	nos_flame.connect(func(on: bool) -> void: CarModel.set_flame(_parts, on))
	turbo_blow_off.connect(func(strength: float) -> void:
		if mods != null and (mods.turbo_stage >= 2 or mods.exhaust >= 2):
			CarModel.pop_flame(_parts, strength))
	scraped.connect(func(pos: Vector3, speed: float, depth: float) -> void: CarModel.sparks(_parts, pos, speed, depth))
	nos_purge.connect(func() -> void: CarModel.purge(_parts))
```

3. `set_mods()`, after `_make_boost()` (line 170): `CarModel.fit_mods(_parts, mods)`
   (this also puts out a flame left burning by the boost model that `_make_boost()` has just replaced; if the
   button is still held the new model lights it again on the next tick).
4. `set_style()` needs nothing: the new body is standard and `mods` is null there.
5. Nothing per frame. The emitters are made by `fit_mods()` when a turbo, nitrous or a lowered ride is fitted
   (so the first flame does not stall), or on first use otherwise; a standard car never has them.

`CarModel.set_flame / pop_flame / sparks / purge` take the body's `parts` Dictionary, so `main.gd` need not
connect `scraped`, `nos_flame` or `nos_purge` for looks (core chain's section 4 step 5); it still wants
`nos_active` for the FOV and the police.

The snippet in step 2 was parse-checked as written (the multi-line lambda included) in a scratch script, and
`new_cars_test` makes the same connections from outside on a real `Car`; it has not been run inside `car.gd`.

### 3. `scripts/garage.gd` (prices)

`PRICES` (line 59) gains, or reads from `Spec.for_style(s).price`:

```gdscript
	"saloon": 550, "city": 650, "mini": 800, "smallvan": 1100, "hothatch": 2400, "pickup": 2800,
	"coupe": 4200, "tuner": 5200,
```

`Garage.style_name()` already reads `CarModel.spec(style).name`, which now gives the invented name for every car
("Sorrel Vantis (sports hatch)", "Castellan V12 (supercar)", "Stroudley Hauler (panel van)" and so on). This
replaces the core chain's section 2 step 8 remark that the style names still say "Civic-style": they do not.

### 4. `scripts/traffic.gd` (which new styles the traffic uses, and how often)

Replace the body of `_pick_style()` (line 493) below the bus rule with a weight table. Shares of all
non-bus traffic: van 9%, small van 5%, pickup 3%, SUV 12%, estate 10%, old saloon 4%, city car 7%, hot hatch
3%, coupe 2%, classic small car 1%, tuner coupe 0.7%, wedge 0.6%, GT 0.7%; the other 42% is the four everyday
hatchbacks in equal shares, as now.

```gdscript
const STYLE_WEIGHTS := [["van", 0.09], ["smallvan", 0.05], ["pickup", 0.03], ["suv", 0.12], ["estate", 0.10],
	["saloon", 0.04], ["city", 0.07], ["hothatch", 0.03], ["coupe", 0.02], ["mini", 0.01], ["tuner", 0.007],
	["wedge", 0.006], ["gt", 0.007]]

func _pick_style(road: Array) -> String:
	var hw: String = road[2]
	if hw in ["trunk", "primary", "secondary", "tertiary"] and _rng.randf() < 0.04:
		return "bus"
	var r := _rng.randf()
	for w in STYLE_WEIGHTS:
		r -= float(w[1])
		if r < 0.0:
			return String(w[0])
	return CAR_STYLES[_rng.randi() % CAR_STYLES.size()]
```

The snippet was run as written in a scratch script (400,000 picks): shares came out as listed (hatch 10.5%, civic
10.5%, fiesta 10.5%, golf 10.6%, SUV 12.0%, estate 10.0%, van 9.0%, city 7.0%, small van 5.0%, saloon 4.0%, pickup
3.0%, hot hatch 3.0%, coupe 2.0%, mini 1.0%, tuner 0.7%, GT 0.7%, wedge 0.6%), bus 4.1% on a primary road. It has
not been run inside `traffic.gd`; `tools/traffic_test.gd` should be re-run after it goes in.

In `_colour_for()` (line 509) give the small van the van colours: `elif style == "van" or style == "smallvan":`.
Each style has `t_acc`, `t_dec`, `t_top` in `CarModel.STYLES`, so `traffic_car.gd` needs nothing. The night meet
wants "tuner", "hothatch", "coupe" and "mini", dressed with `CarModel.fit_parts(car.parts, 2, 3)` (big tips and
an intercooler; static meshes, no per-frame cost). `car_entry.gd` tells a traffic car's style from its box:
all 17 styles differ by at least 6 cm in width plus length (`new_cars_test` checks it).
Parked cars: any 2.1 style works with `CarModel.parked_mesh(style)` (8 surfaces, under 2,500 triangles).
Optional, `scripts/main.gd` `const PARK_STYLES := ["hatch", "fiesta", "golf", "civic"]` (line 1801): add
`, "saloon", "city", "hothatch", "smallvan"` for more variety at the kerb. Each extra style is one more MultiMesh
per tile that has one (8 draw calls), so add few; `car_entry.register_parked_tile()` already walks every style.

### 5. `scripts/audio/synth.gd`

`STYLE_PROFILE` (line 33): add `"pickup": "diesel", "smallvan": "diesel"`. The rest fall to "petrol", which suits
them.

### 6. `scripts/warmup.gd`

In `_car_step()`, beside `root.add_child(CarModel.wheel())` (line 245 at the review; the file is moving), add
`root.add_child(CarModel.fx_sample())` so the flame, spark and purge pipelines are compiled at warm-up (one
of each emitter, running). The eight new styles are warmed automatically (it walks `CarModel.STYLES`); that is
eight more bodies in the warm-up.

### 7. Tests to keep green

```
godot --headless --path . --fixed-fps 120 --script res://tools/new_cars_test.gd   # 1112 checks
godot --headless --path . --script res://tools/car_doors_test.gd     # now 17 styles, 1936 checks
```

### 8. Measured in the review (lowest setting, -0.18 asked)

| style | real drop m | under the sills m | camber deg | still at rest | 30 mph full-lock corner | 12% hill, flat out |
|---|---|---|---|---|---|---|
| saloon | 0.130 | 0.029 | -3.25 | 0.0 mm | 0 scrapes | 13.5 m/s, 0.7 mm bounce |
| city | 0.129 | 0.033 | -3.24 | 0.0 mm | 0 scrapes | 12.4 m/s, 0.6 mm |
| mini | 0.129 | 0.037 | -3.23 | 0.0 mm | 0 scrapes | 14.4 m/s, 0.7 mm |
| smallvan | 0.164 | 0.034 | -4.11 | 0.0 mm | 0 scrapes | 11.6 m/s, 0.3 mm |
| hothatch | 0.130 | 0.034 | -3.26 | 0.0 mm | 0 scrapes | 20.3 m/s, 1.1 mm |
| pickup | 0.180 | 0.158 | -4.50 | 0.0 mm | 0 scrapes | 12.5 m/s, 0.3 mm |
| coupe | 0.130 | 0.034 | -3.26 | 0.0 mm | 0 scrapes | 21.5 m/s, 1.0 mm |
| tuner | 0.130 | 0.035 | -3.25 | 0.0 mm | 0 scrapes | 24.0 m/s, 1.0 mm |

The 2.1 cars sit 16 cm off their sills as standard (the 2.0.0 hatchbacks 8.5 to 10), so the lowest setting
lowers them about 13 cm, against 6 to 7 for the 2.0.0 cars. Nothing shook, tipped or bounced.

For the car physics chain (not this chain's files):

- Fitting a lowered ride to a standing car lets the body fall onto its new springs; on the way the sills touch
  the road for a moment (0.01 to 0.03 damage, no `scraped` signal counted in the corner afterwards). Harmless, but the
  tuning menu may want to `repair()` or hold damage while fitting.
- Every parked car (`driver_present = false`), standard 2.0.0 ones too, creeps 7 mm a second down a 12% hill
  (the mini 12 mm a second); on the handbrake alone the pickup creeps 35 mm a second. As 2.0.0; not changed.

## Chain: tuning, HUD and street events (tuning_ui, boost_hud, time_trials, night_meet, speed_cameras)

Done in this chain's own files, nothing to integrate: `scripts/tuning_ui.gd`, `scripts/boost_hud.gd`,
`scripts/time_trials.gd`, `scripts/night_meet.gd`, `scripts/speed_cameras.gd`, `scripts/show_car.gd` (a car body
with wheels and no physics: the trial ghost and the meet's cars), `data/time_trials.json`,
`tools/make_time_trials.gd` (writes that file from `data/nav.json`), `tools/tuning_test.gd`,
`tools/time_trials_test.gd`, `tools/street_test.gd`.

Reviewed 23 Dec 2026 (second pass). Every step below was applied, exactly as written, to scratch copies
of `controls.gd`, `garage.gd`, `savegame.gd` and `main.gd` as they stood at 13:06: each anchor text was found
exactly once and all four copies pass `--check-only`; the patched lock-up's Tune button was pressed in a
headless run (opens the bay, a part is bought, the owned car's `"mods"` is written, shutting the lock-up shuts
the bay). `main.gd` is still moving under 2.0.1, so find each place by the quoted text; line numbers are a guide.
Indentation in the snippets is tabs, as in the files.

With none of the steps below done the game runs as before: none of the five scripts is loaded by anything.
Each step group stands alone (the HUD gauge without the trials, the cameras without the meet, and so on); the
only order that matters is inside `main.gd` step 4 (tuning after the garage).

These lean on the core chain's steps listed above: `controls.gd` "nos" row (section 1), `garage.gd` steps 1 to 4
(mods kept per owned car and refitted on taking a car out), `savegame.gd` mods (section 3). The tuning bay writes
the owned car's `"mods"` itself, so it works before the core's `sync_current()` step is in, but a car swapped out
and back loses its parts until the core's garage step 2 is done.

Changed in the review (all in this chain's files; details in the report):

- The free-roam overlay no longer touches the lock-up's list (it called `garage.sync_current()`, which can set
  the story slot's `current` to -1, and wrote free parts into the owned car's entry).
- The lock-up's bay only works on the owned car that is out (`data().owned[current]`, same style as the car):
  on a car taken in the street it says "Only a car from your lock-up can be tuned" and takes no money (the
  parts had nowhere to be saved).
- The bay opened from the lock-up's menu leaves the car's controls to the lock-up and shuts when the lock-up's
  menu shuts (its `closed` signal), so the old garage step 3 is gone. Before, a lock-up shut from under the bay
  left the car with `auto_input` on: it could not be driven.
- A dimmed full-screen backing stops clicks reaching the lock-up's buttons round the bay's panel.
- Taking a paid part off, or "Back to standard", at the lock-up needs the button pressed twice (nothing is
  refunded). The free overlay does not ask.
- `tuning.refit_owned()` (new, step 4.5): a story slot starts with what its lock-up says the car has, not with
  parts fitted for nothing in free roam.
- Time trials: the ghost file keeps the best run's gate times, so the clock's split is against the run the
  best time names (it showed a made-up `+0.00` when the best was known only from its ghost); `to_save()` now
  includes a best that so far lived only with its ghost; no trial starts with the tuning or lock-up menu up or
  in a meet sprint; gates and the start board are set on the road again as the car nears them.
- Night meet: the rival's spec and mods are made once a rival, not once a physics tick; it keeps to the
  ground along the run; no sprint starts during a time trial or with the tuning overlay up; only the first
  three wins a night pay (`PAID_WINS`).
- Speed cameras: a camera stood up before its road had loaded is made again once the car is within 90 m.
- Boost gauge: a standard car costs one test a frame (it built a Dictionary every frame).

### 1. `scripts/controls.gd` (the free-roam tuning key)

In `ACTIONS`, after the `"radio"` row (line 37) and the core chain's `"nos"` row, add:

```gdscript
	# tuning overlay in free roam (2.1, scripts/tuning_ui.gd _input)
	["tune", "Tuning (free roam)", [KEY_U], [], [JOY_BUTTON_RIGHT_STICK], [], "drive"],
```

U is unused; pad right-stick click is `shove`, which is `fists` only, so there is no clash in `drive`
(`tools/controls_test.gd` checks clashes, not the count). `tuning_ui.gd` reads the action only if it exists.

### 2. `scripts/garage.gd` (the Tune button: two places)

1. Add this helper straight above `func _car() -> Node:` (line 336):

```gdscript
## The tuning bay (scripts/tuning_ui.gd), if the game has one.
func _tuning() -> Node:
	var t = game.get("tuning") if game != null else null
	return t if t is Node and is_instance_valid(t) and t.has_method("open") else null


```

2. In `_refresh_ui()`, the "Your car" row (line 544, three tabs deep). Replace

```gdscript
			["Respray £%d" % RESPRAY, wr or money() < RESPRAY or busy(), func(): _act(respray())]])
```

   with

```gdscript
			["Respray £%d" % RESPRAY, wr or money() < RESPRAY or busy(), func(): _act(respray())],
			["Tune", wr or busy() or _tuning() == null, func(): _tuning().open(true)]])
```

   `open(true)` is the charging bay: it draws over the lock-up's menu (its layer is 7, the lock-up's 6), spends
   through `garage.money()` / `garage._set_money()`, writes `data().owned[current]["mods"]`, calls
   `garage._save()`, and calls `garage._refresh_ui()` when it shuts so the money shown is right.

Nothing is needed in `close_menu()`: the bay connects to the lock-up's `closed` signal while it is open over it.

Prices are in `tuning_ui.gd` (`PARTS`, `RIDE_SETUP`, `REFILL_PER_S`), not in `garage.gd`: turbo £450 / £1100 /
£2400, bottle £180 / £320 / £520, jets £0 / £140 / £320, tyres £90 / £220 / £480, brakes £80 / £190 / £420,
exhaust £70 / £180 / £390, map £150 / £380, ride set-up £120 a change, refill £5 a second of gas (a 14 s
bottle from empty: £70). Going up a level costs the difference; going down is free, with no refund.

### 3. `scripts/savegame.gd` (best trial times)

1. `fresh()`, after the `"inventory": {},` line (54):
   `"trials": {},                     # scripts/time_trials.gd to_save(): best time per trial and per car`
   (`upgrade()` needs nothing: its loop gives old saves `trials: {}` and replaces a wrong type.)
2. `capture()`, after `d.inventory = iv.to_save()` (line 124), one tab deep:

```gdscript
	var tt = game.get("time_trials")
	if tt != null and tt.has_method("to_save"):
		d.trials = tt.to_save()
```

3. `apply()`, after `iv.from_save(d.get("inventory", {}))` (line 270), one tab deep:

```gdscript
	var tt = game.get("time_trials")
	if tt != null and tt.has_method("from_save"):
		tt.from_save(d.get("trials", {}))
```

Shape: `{trial id: {car style: {"t": seconds, "splits": [seconds at each gate]}}}`. Ghosts are not in the save:
`time_trials.gd` keeps them in `user://trial_ghosts.json` (about 110 KB with all four trials run in one car),
written the moment a best is set, with that run's gate times. A best whose game was never saved is still known
from its ghost, and goes into the save the next time the player saves.

### 4. `scripts/main.gd` (hook-up only)

1. Preloads, after `const DamageFx = preload("res://scripts/damage_fx.gd")` (line 30):

```gdscript
const TuningUi = preload("res://scripts/tuning_ui.gd")
const BoostHud = preload("res://scripts/boost_hud.gd")
const TimeTrials = preload("res://scripts/time_trials.gd")
const NightMeet = preload("res://scripts/night_meet.gd")
const SpeedCameras = preload("res://scripts/speed_cameras.gd")
```

2. Fields, after `var damage_fx: Node = null` (line 160):

```gdscript
var tuning: Node = null               # scripts/tuning_ui.gd
var boost_hud: Control = null         # scripts/boost_hud.gd
var time_trials: Node = null          # scripts/time_trials.gd
var night_meet: Node = null           # scripts/night_meet.gd
var speed_cameras: Node = null        # scripts/speed_cameras.gd
```

   The names matter: the modules find each other through `game.get("tuning")`, `"time_trials"`, `"night_meet"`.
3. The HUD builder, after `hud.add_child(mph)` (about line 2572):

```gdscript
	# boost gauge and nitrous bar (2.1): left of the speed, shown only on a car with a turbo or a bottle
	boost_hud = BoostHud.new()
	boost_hud.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	boost_hud.offset_left = -560; boost_hud.offset_top = -168; boost_hud.offset_right = -320; boost_hud.offset_bottom = -18
	hud.add_child(boost_hud)
```

   (The speed label ends at -300 from the right, so the gauge sits clear of it.)
4. `_setup_story()`. After the `garage = Garage.new(); garage.name = "Garage"; add_child(garage); garage.setup(self)`
   line (about 4365), and it must be after it, so that Esc reaches the bay before the lock-up's menu under it:

```gdscript
	tuning = TuningUi.new(); tuning.name = "Tuning"; add_child(tuning); tuning.setup(self)
```

   After the `damage_fx = DamageFx.new(); damage_fx.name = "DamageFx"; add_child(damage_fx); damage_fx.setup(self)`
   line (about 4369):

```gdscript
	time_trials = TimeTrials.new(); time_trials.name = "TimeTrials"; add_child(time_trials); time_trials.setup(self)
	night_meet = NightMeet.new(); night_meet.name = "NightMeet"; add_child(night_meet); night_meet.setup(self)
	speed_cameras = SpeedCameras.new(); speed_cameras.name = "SpeedCameras"; add_child(speed_cameras); speed_cameras.setup(self)
	if boost_hud: boost_hud.car = car
```

5. Story mode on and off. Add this helper straight above `func _clear_story_systems() -> void:`:

```gdscript
## 2.1: story mode charges for tuning (and fines for speeding, pays for a sprint); free roam does neither.
func _story_mode_2_1(on: bool) -> void:
	if tuning: tuning.set_story_mode(on)
	if night_meet: night_meet.set_story_mode(on)
	if speed_cameras: speed_cameras.set_story_mode(on)


```

   and call it in the three places that start play:
   - `_start()`, after `if inventory: inventory.set_story_mode(false)    # free roam: ...` (about line 1471):

```gdscript
	_story_mode_2_1(false)
```

   - `_start_story()`, after `if inventory: inventory.set_story_mode(ok)     # story kit is bought ...`
     (about 4681):

```gdscript
	_story_mode_2_1(ok)
	if ok and tuning: tuning.refit_owned()
```

   - `_continue_game()`, after `if inventory: inventory.set_story_mode(int(d.story.slot) > 0)` (about 4702):

```gdscript
	_story_mode_2_1(int(d.story.slot) > 0)
```

     and, in the same function, after the `SaveGame.apply(self, d, true)      # sets the car, ...` line:

```gdscript
	if int(d.story.slot) > 0 and tuning: tuning.refit_owned()
```

   `refit_owned()` gives the car what the slot's lock-up says it has: the owned car that is out gets its saved
   parts (if the save already put the same parts on, the bottle stays as the car has it); any other car is made
   standard. The two `inventory.set_story_mode` calls in the automated shop check (about 3655 and 3701) need
   nothing.
6. `_clear_story_systems()` (menu return and every teleport), after `if garage: garage.close_menu()`
   (about 4615):

```gdscript
	if tuning: tuning.close()
	if time_trials: time_trials.cancel()
	if night_meet: night_meet.clear()
```

7. Automated drive suites, two places.
   In `_run_autotest()`, after

```gdscript
	police.enabled = false
	police.clear()
	await get_tree().create_timer(0.5).timeout
```

   add (one tab deep):

```gdscript
	if speed_cameras: speed_cameras.enabled = false
	if night_meet: night_meet.enabled = false
	if time_trials: time_trials.enabled = false
```

   In the shots suite (about line 3693), after

```gdscript
			wanted.enabled = false
			police.enabled = false
```

   add (three tabs deep):

```gdscript
			if speed_cameras: speed_cameras.enabled = false
			if night_meet: night_meet.enabled = false
			if time_trials: time_trials.enabled = false
```

8. Minimap (optional), in `_draw_minimap_extras()` after the `if shop != null:` block, that is after its last
   line `ov.draw_rect(Rect2(hq - Vector2(12, 12), Vector2(24, 24)), Shop.MAP_COLOUR)` (about 4533), one tab deep:

```gdscript
	if time_trials != null:
		for mk in time_trials.get_map_markers():
			var tq: Vector2 = mk.pos - c2
			if tq.length() < 900.0:
				ov.draw_circle(tq, 14.0, mk.color)
	if night_meet != null:
		var nmk: Dictionary = night_meet.get_map_marker()      # {} unless a meet is on tonight
		if not nmk.is_empty() and ((nmk.pos as Vector2) - c2).length() < 900.0:
			ov.draw_circle((nmk.pos as Vector2) - c2, 16.0, nmk.color)
```

   The big map can use the same markers; `time_trials.route_points(id)` is a trial's line (a point every
   20 m) and `speed_cameras.get_map_markers()` the nine cameras, if wanted.
9. Help text on the menu (optional, about line 2548): in the long string, change `H  horn     N  radio station`
   to `H  horn     N  radio station     U  tuning (free roam)     Shift  nitrous`.
10. Nothing per frame, no `_process` or `_physics_process` lines, no input lines: each module runs itself and
    shows its messages through `main._message()` (the trials have their own small panel on a layer of their
    own, 5, hidden with `hud`).

### 5. `scripts/wanted.gd` (nothing)

Not edited and no change needed. Used as it is: `report("street_racing", pos)` from the night meet (a kind
not in `HEAT`, so it weighs as the lightest, 6 heat: two make one star; the meet stops reporting at two
stars), and `set_level(1)` plus `last_known` from the cameras on the third flash in ten minutes (only when
`enabled`, not `frozen`, `max_level >= 1` and the level is 0).

### 6. `scripts/audio/` (optional sounds; nothing is silent-broken without them)

- `speed_cameras.flashed(site: String, mph: int, limit: int)`: a camera "clack".
- `time_trials.trial_armed(id)`, `trial_started(id)`, `gate_passed(id, index, time)`,
  `trial_finished(id, time, new_best, medal)`, `trial_abandoned(id, reason)`: countdown beeps, a gate chime.
- `night_meet.sprint_started(rival)`, `sprint_finished(won, player_s, rival_s)`, `meet_started`, `meet_ended`:
  a crowd, engines at the meet (the cars there are silent scenery).
- `tuning.fitted(part, level, cost)`, `refilled(seconds, cost)`: a ratchet, a hiss.

### 7. Frame budget (ROADMAP "Frame budget on the RTX 3050")

All five sit inside "Menus: negligible" and "Missions: 0.5 ms" with room to spare; none touches traffic.
Measured headless in the review on this machine, a standard car far from every start, camera and the meet:
time trials 0.5 us a frame and 0.9 us a tick, night meet 0.25 and 0.23, speed cameras 0.44 and 0.24, the gauge
0.4 us a frame (5 us a frame on a tuned car); under 3 us a frame for all of it.

| Module | Idle | Busy |
|---|---|---|
| tuning_ui | no `_process`; nothing | menu open: built once per press; the rolling road is 2 to 3.6 ms per redraw (measured: standard civic 2.0 ms, stage 3 with a bottle 3.6 ms), and in the free overlay once per slider step; 1.5 s of one comparison a tick after a fit |
| boost_hud | standard car: one `mods == null` test a frame | tuned car: six property reads and a small Dictionary a frame, a redraw only when a value moves a visible step |
| time_trials | four distances twice a second | a run: one line-crossing test a tick, a label ten times a second, one ghost transform a frame, two gate markers set on the road twice a second (two `nearest_road()` calls) |
| night_meet | one clock read twice a second | meet near: up to 8 parked show cars (no scripts running in them), a noise test four times a second; sprint: one moving box, one ground-height read a tick |
| speed_cameras | nine distances twice a second | within 90 m of one: a line-crossing test a tick; within 500 m: 5 meshes, a hidden light |

### Tests

```
godot --headless --path . --fixed-fps 120 --script res://tools/tuning_test.gd      # TEST tuning (119), TEST boost_hud (11)
godot --headless --path . --script res://tools/time_trials_test.gd                 # TEST time_trials (111)
godot --headless --path . --script res://tools/street_test.gd                      # TEST speed_cameras (41), TEST night_meet (55)
godot --headless --path . --script res://tools/make_time_trials.gd                 # rewrites data/time_trials.json
```

`time_trials_test` and `street_test` check every gate, camera and the sprint line against `data/nav.json`, so
they fail if the road data is rebuilt and a road moves: rerun `make_time_trials.gd`, and for the cameras and
the meet move the constants (`SpeedCameras.SITES`, `NightMeet.SPRINT_LINE`, `NightMeet.CAR_PARK`).
`tuning_test` compares the rolling road with `vehicle_spec_test`'s BASELINE and the new-cars chain's rows
(copied into it): if a car's spec changes on purpose, update `DRIVEN` / `DRIVEN_2_1` there too.

### Open issues for the integrator

- Nothing here has been seen on screen: the game was not launched (owner may be playing). Layout of the
  tuning menu and the gauge, the gate arches, the start boards, the camera boxes and the meet's cars in the
  car park all want one look in the running game.
- Pad and keyboard focus can still walk from the bay's buttons to the lock-up's buttons underneath (the
  dimmer stops the mouse, not the focus). Pressing one works on the lock-up as usual; if that is unwanted the
  lock-up's `_refresh_ui()` could disable its buttons while `_tuning().is_open`.
- Gate, start-board and camera heights come from `main.nearest_road()` with the car's own height as the
  guide, and are set again as the car nears, so the M2 bridge deck and the tunnel floor should be right;
  headless that path is not exercised (the tests have no tiles) and the fallback is the LIDAR ground. The
  gate heights in `data/time_trials.json` (`y`) are LIDAR ground too and are not used.
- The night meet's car park is the OpenStreetMap parking area; the cars stand on `Terrain.height()` there. If
  the tile builder puts a fence, a kerb or a building edge inside that outline, a car may stand in it.
- Medal times are from a point-mass lap of each line in the standard Sorrel Vantis, times 1.1 / 1.25 / 1.5.
  Nobody has driven them: traffic and the real handling will decide whether gold is fair.
- Ghosts and the times that come with them are one file for every save slot and for free roam, so a best set
  in one slot shows (and is then saved) in another. Best times in the save itself are per slot.
- The story carries over whatever car free roam was driving (as 2.0.0 does); with step 4.5 it arrives
  standard unless it is the slot's own car. Without step 4.5 it arrives with its free parts.
- The night counter is not saved: it starts from the real day of the month each session and steps at game
  noon. The three paid wins a night are counted per session too.
- Speed limits are by road class, as asked (40 on the primary A2 and A229, 70 on the Blue Bell Hill dual
  carriageway), not the signed limits in the map data (`maxspeed` is in the tiles and could be used later).
- The Chatham loop passes the "A2 New Road, Chatham" camera; during a trial or a sprint a camera still
  flashes but does not fine or count a strike.
- Removing the nitrous bottle and fitting one again puts the jets back to 35 kW (the state cannot tell paid
  jets from the default once there is no bottle).

## Chain: car physics, review of 23 Dec 2026 (read with the two sections above)

Independent re-check of `car.gd`, `vehicle_spec.gd`, `vehicle_mods.gd`, `boost.gd` and their tests after the
other chains built on them. What changed, and what that does to the lists above.

### Already done in this chain's files: do NOT apply again

1. "New cars and mod looks" section 1 (`tools/vehicle_spec_test.gd`: the eight `BASELINE` rows and the
   `STYLES_2_1` skip in `_check_specs()`): applied. `TEST vehicle_spec PASS (0 failed of 675 checks)`.
2. "New cars and mod looks" section 2 (`scripts/car.gd`, five places): applied as written.
   `_make_wheels()` calls `CarModel.set_camber(wm, camber, signf(float(wd[0])))`; `_ready()` calls
   `CarModel.fit_mods(_parts, mods)` and connects `nos_flame`, `turbo_blow_off`, `scraped` and `nos_purge` to
   `CarModel.set_flame / pop_flame / sparks / purge`; `set_mods()` calls `CarModel.fit_mods(_parts, mods)`.
   So `main.gd` must not connect those four signals for looks as well (it would draw every spark twice); it
   still reads `car.nos_active` for the FOV and the police. `tools/new_cars_test.gd` makes the same connections
   from outside on its own cars; that only doubles its own sparks and it passes as it is.

### Fixed in the review (no change needed elsewhere)

- A refit in mid-flow (`set_mods()`, `set_style()`) threw the old turbo and nitrous model away without a word, so
  the flame, the whistle and an overheat warning could stay on. `_make_boost()` now resets the old model first,
  which sends `nos_flame(false)`, `turbo_whistle(0.0)` and `overheated(false)` if they were on. Listeners need
  nothing extra.
- A frozen car (`freeze = true`: a menu, a cutscene) kept its flame lit and its boost reading up for as long as
  it was frozen. It now lets the boost fall away and stops the gas; the bottle does not drain while frozen.
- Blow-off needed the throttle to go from over 0.3 to under 0.1 in one physics tick, which a key does and a pad
  trigger does not. The throttle now counts as "was down" for 0.2 s (`Boost.THR_HOLD`); one blow-off a lift.
- `Boost.setup()` / `step()` and `VehicleModState.sanitise()` let a NaN through (`clampf()` and `maxf()` pass
  it on); they now drop NaN and infinities. `step()` also limits one step to 0.25 s.
- `VehicleSpec.for_style()` now calls `make_safe()` on what it loads: a hand-edited `.tres` with no gears, a
  zero redline, top speed or mass can no longer put a NaN into the car. It changes no shipped file (tested).
- Fitting a lowered ride to a standing car no longer costs 0.01 to 0.03 damage: scrape drag, damage and the
  `scraped` signal now go by the speed along the car's floor, not by the body dropping onto its springs. So
  the tuning menu does not need to `repair()` after a fit (the note at the end of the new-cars section).

### Line numbers in `scripts/car.gd` have moved

Sections that quote them: `_ready()` is now at 116, `set_style()` 149, `set_mods()` 170, `nos_refill()` 184,
`_apply_stats()` 194, `_make_boost()` 226, `_make_wheels()` 364, `place()` 415, `_read_input()` 455,
`_physics_process()` 465. No public name or signature changed. New: `VehicleSpec.make_safe() -> void`,
`Boost.THR_HOLD`, `Car._step_boost(on: float, nos: bool, delta: float) -> void` (private).

### The list for the integrator, in order (everything still to do for this chain)

1. `scripts/controls.gd`: the `"nos"` row (section 1 of this chain, unchanged).
2. `scripts/garage.gd`: section 2 of this chain, steps 1 to 8, unchanged, plus the new cars' prices
   (new-cars section 3) and the Tune button (tuning chain section 2).
3. `scripts/savegame.gd`: section 3 of this chain, unchanged. The save is written with
   `JSON.stringify(d, "\t")`; the mod Dictionary survives it (300 random states tested), the bottle level to
   better than a microsecond of gas.
4. `scripts/main.gd`: section 4 of this chain, steps 1 to 4 and 6. Step 5 (connecting `scraped`, `nos_flame`,
   `nos_purge` for sparks and flame) is now done inside `car.gd`: leave it out.
5. `scripts/audio/`: section 5 of this chain, unchanged. `turbo_whistle(0.0)` and `nos_flame(false)` now
   always arrive when a car is refitted or its style changes, so loops can rely on them to stop.
6. `scripts/car_model.gd`: nothing left (the new-cars chain did camber, parts, flame and sparks).
7. `scripts/traffic.gd`, `scripts/audio/synth.gd`, `scripts/warmup.gd`: new-cars sections 4 to 6, unchanged.

### Tests (all run after the fixes, 23 Dec 2026)

```
godot --headless --path . --fixed-fps 120 --script res://tools/vehicle_spec_test.gd   # PASS, 675 checks
godot --headless --path . --fixed-fps 120 --script res://tools/mods_test.gd           # PASS, 62 checks
godot --headless --path . --fixed-fps 120 --script res://tools/mods_stress_test.gd    # PASS, 73 checks (new)
```

`tools/mods_stress_test.gd` is new: a 16% hill with ripples, a pothole edge and a hump for seven cars standard
and on the lowest ride; two cars with everything fitted and a 150 kW shot held for a 60 s bottle; 120 refits in
40 s flat out; a frozen car; the boost model fed NaN and infinities; 300 save round trips; traffic has no mods.

### Still open (not changed in the review)

- Every car, standard ones too, creeps 8 to 31 mm a second down a 16% slope on the foot brake (the mini most).
  As 2.0.0: the brake assist fades to nothing at a standstill. Not a mods fault; left alone.
- The mini takes 0.2 to 0.3 damage from the 60 mm pothole edge at 30 mph, standard or lowered (small wheels).
- Not tested here: the real game's `--turning` run and the 64-drive suite (they need `main.gd`), and tile
  streaming at the new top speeds (a Castellan V12 with everything fitted and a 150 kW shot reaches 284 mph;
  the tuning bay offers 75 kW at most).
- `car.gd` writes the bottle level into the fitted state every tick it changes, so fill the bottle with
  `car.nos_refill()`, not `state.nos_refill()`, on the car being driven (the tuning bay already does).

## Chain: car weapons (the roof gun)

A machine gun on the roof of any car the player drives, in the open world: get in, drive, shoot. No mode or menu to
enter. Three levels. It is off in story missions, in menus and on foot.

Done in this chain's own files, nothing to integrate: `scripts/car_weapons.gd` (the gun, damage, wrecks, people),
`scripts/car_weapon_aim.gd` (mouse and pad), `scripts/car_weapon_hud.gd` (crosshair, heat, rounds),
`scripts/car_weapon_fx.gd` (pooled effects), `data/car_weapons.json` (every number), `assets/models/rg_gun_1..3.glb`.

Rockets, mines and the ram plate are finished but switched off by one setting, `"offered": ["gun"]` in
`data/car_weapons.json`: they cannot be fitted, bought, fired, shown or saved. The list below does not mention them.

### The list, in order

Do it after the core chain's `controls.gd`, `garage.gd` and `savegame.gd` steps and the whole of the tuning chain's
section: the gun is sold in the tuning bay and saved with the car's mods. Each step says what to find (it is there
exactly once) and what to put instead. Tabs, LF, no BOM.

**1. `scripts/vehicle_mods.gd`**, the state. Find

```gdscript
@export_range(0, 2) var remap := 0
```

and put

```gdscript
@export_range(0, 2) var remap := 0
## Car weapons (scripts/car_weapons.gd, its state Dictionary); {} with none. The car's CarWeapons node uses this very
## Dictionary while the state is fitted, so the rounds left are saved with the car.
var weapons := {}
```

**2. `scripts/vehicle_mods.gd`**, `sanitise()`. Find

```gdscript
	remap = clampi(remap, 0, int(MAX_LEVEL.remap))
```

and put

```gdscript
	remap = clampi(remap, 0, int(MAX_LEVEL.remap))
	if not weapons.is_empty():
		# loaded when needed: car_weapons.gd names Car, which preloads this script
		var guns: GDScript = load("res://scripts/car_weapons.gd")
		weapons = guns.sanitised(weapons)
		if guns.is_stock_state(weapons):
			weapons = {}
```

**3. `scripts/vehicle_mods.gd`**, `is_stock()`. Find

```gdscript
		and brakes == 0 and exhaust == 0 and remap == 0
```

and put

```gdscript
		and brakes == 0 and exhaust == 0 and remap == 0 and weapons.is_empty()
```

**4. `scripts/vehicle_mods.gd`**, `to_dict()`. Find

```gdscript
	return {"ride": ride_height_offset, "turbo": turbo_stage, "nos_cap": nos_capacity, "nos_left": nos_remaining,
		"nos_shot": nos_shot_kw, "tyres": tyres, "brakes": brakes, "exhaust": exhaust, "remap": remap}
```

and put

```gdscript
	var d := {"ride": ride_height_offset, "turbo": turbo_stage, "nos_cap": nos_capacity, "nos_left": nos_remaining,
		"nos_shot": nos_shot_kw, "tyres": tyres, "brakes": brakes, "exhaust": exhaust, "remap": remap}
	if not weapons.is_empty():
		d["weapons"] = weapons.duplicate()
	return d
```

**5. `scripts/vehicle_mods.gd`**, `from_dict()`. Find

```gdscript
	m.remap = int(_num(d, "remap", 0.0))
```

and put

```gdscript
	m.remap = int(_num(d, "remap", 0.0))
	if d.get("weapons") is Dictionary:
		m.weapons = (d.weapons as Dictionary).duplicate()
```

**6. `scripts/car.gd`**, `set_style()`: another car has no gun. Find

```gdscript
	paint = col
	mods = null
```

and put

```gdscript
	paint = col
	mods = null
	_fit_weapons()
```

**7. `scripts/car.gd`**, `set_mods()`. Find

```gdscript
		mods.sanitise()
	_apply_stats()
```

and put

```gdscript
		mods.sanitise()
	_fit_weapons()
	_apply_stats()
```

**8. `scripts/car.gd`**, the function. Find

```gdscript
## Fill the nitrous bottle; returns the seconds of gas added (the lock-up charges by it). 0 with no bottle.
```

and put

```gdscript
## The roof gun (scripts/car_weapons.gd): what the mod state says, or nothing. A car that has never been armed has no
## weapons node and is not given one here.
func _fit_weapons() -> void:
	var guns: GDScript = load("res://scripts/car_weapons.gd")
	var want: Dictionary = mods.weapons if mods != null else {}
	var w: Node = guns.of(self)
	if w == null and want.is_empty():
		return
	if w == null:
		w = guns.attach(self)
	w.call("fit_from", want)


## Fill the nitrous bottle; returns the seconds of gas added (the lock-up charges by it). 0 with no bottle.
```

**9. `scripts/controls.gd`**, in `ACTIONS` (left mouse, pad RB). Find

```gdscript
	["radio", "Next radio station", [KEY_N], [], [JOY_BUTTON_DPAD_LEFT], [], "drive"],
```

and put

```gdscript
	["radio", "Next radio station", [KEY_N], [], [JOY_BUTTON_DPAD_LEFT], [], "drive"],
	# roof gun (2.1, scripts/car_weapon_aim.gd); the mouse or the right stick aims, through the look_* actions
	["gun_fire", "Roof gun", [], [MOUSE_BUTTON_LEFT], [JOY_BUTTON_RIGHT_SHOULDER], [], "drive"],
```

**10. `scripts/tuning_ui.gd`**, preload. Find

```gdscript
const BoostModel = preload("res://scripts/boost.gd")
```

and put

```gdscript
const BoostModel = preload("res://scripts/boost.gd")
const Guns = preload("res://scripts/car_weapons.gd")
```

**11. `scripts/tuning_ui.gd`**, in `PARTS` (prices as in `data/car_weapons.json`: change both). Find

```gdscript
		"note": "A little more power everywhere."},
```

and put

```gdscript
		"note": "A little more power everywhere."},
	{"id": "gun", "name": "Roof gun", "levels": ["None", "Light", "Medium", "Heavy"], "prices": [0, 600, 1400, 2900],
		"note": "Comes with a full belt. Fire it in the street and the police come fast."},
```

**12. `scripts/tuning_ui.gd`**, `level_of()`. Find

```gdscript
		"nos_shot": return _nearest(Mods.NOS_SHOTS, m.nos_shot_kw) if m.has_nos() else 0
```

and put

```gdscript
		"nos_shot": return _nearest(Mods.NOS_SHOTS, m.nos_shot_kw) if m.has_nos() else 0
		"gun": return Guns.level_in(m.weapons, id)
```

**13. `scripts/tuning_ui.gd`**, `apply_level()`. Find

```gdscript
		"nos_shot": m.nos_shot_kw = float(Mods.NOS_SHOTS[clampi(level, 0, Mods.NOS_SHOTS.size() - 1)])
```

and put

```gdscript
		"nos_shot": m.nos_shot_kw = float(Mods.NOS_SHOTS[clampi(level, 0, Mods.NOS_SHOTS.size() - 1)])
		"gun": Guns.set_level_in(m.weapons, id, level)
```

**14. `scripts/tuning_ui.gd`**, buying rounds (40p each at the lock-up, nothing in free roam). Find

```gdscript
## Take everything off (free; nothing is refunded).
```

and put

```gdscript
## What filling the belt would cost now (0 when full, unarmed or free).
func rounds_cost() -> int:
	return Guns.refill_cost(state().weapons) if charge else 0


## Fill the belt. Returns "" or the reason.
func buy_rounds() -> String:
	var why := can_work()
	if why != "":
		return why
	var m := state()
	if m.weapons.is_empty():
		return "No gun fitted"
	if Guns.refill_cost(m.weapons) <= 0:
		return "The belt is full"
	var cost := rounds_cost()
	if money() < cost:
		return "Not enough money (£%d)" % cost
	_spend(cost)
	Guns.refill_in(m.weapons)
	_commit(m)
	message = "Belt filled%s" % (" for £%d" % cost if cost > 0 else "")
	return ""


## Take everything off (free; nothing is refunded).
```

**15. `scripts/tuning_ui.gd`**, `_refresh_ui()`: its button, on the gun's row. Find

```gdscript
		_list.add_child(row)
	var std := Button.new()
```

and put

```gdscript
		if id == "gun" and not m.weapons.is_empty():
			var ab := Button.new()
			var ac := rounds_cost()
			var loaded := Guns.refill_cost(m.weapons) <= 0
			ab.text = "Belt full" if loaded else ("Rounds £%d" % ac if charge else "Rounds")
			ab.disabled = loaded or stop != "" or money() < ac
			ab.pressed.connect(func() -> void: _act(buy_rounds()))
			_hook(ab)
			row.add_child(ab)
		_list.add_child(row)
	var std := Button.new()
```

**16. `scripts/tuning_ui.gd`**, `refit_owned()`: rounds fired since the lock-up last looked stay fired. Find

```gdscript
			b.erase("nos_left")
```

and put

```gdscript
			b.erase("nos_left")
			for q in [a, b]:
				if q.has("weapons"):
					q.weapons.erase("ammo")
```

**17. `scripts/car_entry.gd`**, `find_car()`: a burnt-out car cannot be taken (it would turn into a whole one). Find

```gdscript
			if not is_instance_valid(c) or not c.alive or c.global_position.distance_squared_to(p) > 64.0:
```

and put

```gdscript
			if not is_instance_valid(c) or not c.alive or c.has_meta("cw_wrecked") or c.global_position.distance_squared_to(p) > 64.0:
```

**18. `scripts/car_entry.gd`**, `_shell_from_car()`: the car left behind keeps its parts and its gun, and stays the lock-up's. Find

```gdscript
	_make_shell(car.style, paint, Transform3D(xf.basis.orthonormalized(), xf.origin))
```

and put

```gdscript
	var sb := _make_shell(car.style, paint, Transform3D(xf.basis.orthonormalized(), xf.origin))
	var had = car.get("mods")
	var gar = game.get("garage") if game else null
	sb.set_meta("lockup_i", int(car.get_meta("lockup_i", int(gar.data().current) if gar != null else -1)))
	if had != null:
		sb.set_meta("mods", had)
		if not (had.weapons as Dictionary).is_empty():
			(load("res://scripts/car_weapons.gd") as GDScript).attach(sb).fit_from((had.weapons as Dictionary).duplicate())
```

**19. `scripts/car_entry.gd`**, `_take_over()`: the car taken has only what is fitted to it. Find

```gdscript
	if style != car.style or paint != car.paint:
		car.set_style(style, paint)
```

and put

```gdscript
	var kept = null
	var whose := -1          # which of the lock-up's cars this is; -1: none, taken in the street
	if t.kind == "shell":
		kept = t.node.get_meta("mods") if t.node.has_meta("mods") else null      # (a null default is an error)
		whose = int((t.node as Node).get_meta("lockup_i", -1))
	if style != car.style or paint != car.paint:
		car.set_style(style, paint)
	if car.has_method("set_mods") and (kept != null or car.get("mods") != null):
		car.set_mods(kept)
	car.set_meta("lockup_i", whose)
```

**20. `scripts/garage.gd`**, `sync_current()`: a car like yours taken in the street is not yours (its empty roof would be saved over the gun you paid for). Find

```gdscript
	var i := int(d.current)
	if i < 0 or i >= d.owned.size() or str(d.owned[i].style) != str(c.get("style")):
```

and put

```gdscript
	if c.has_meta("lockup_i"):
		d.current = int(c.get_meta("lockup_i"))      # car_entry.gd: which of ours it is, or -1
	var i := int(d.current)
	if i < 0 or i >= d.owned.size() or str(d.owned[i].style) != str(c.get("style")):
```

**21. `scripts/garage.gd`**, `take_out()`. Find

```gdscript
		c.set_style(str(e.style), col)
```

and put

```gdscript
		c.set_style(str(e.style), col)
		c.set_meta("lockup_i", i)
```

**22. `scripts/savegame.gd`**, `capture()`: whose car it is, and the rounds left go to the lock-up's list too. Find

```gdscript
			d.car["damage"] = float(car.damage)
```

and put

```gdscript
			d.car["damage"] = float(car.damage)
		if car.has_meta("lockup_i"):
			d.car["lockup_i"] = int(car.get_meta("lockup_i"))
		var gar = game.get("garage")
		if gar != null and gar.has_method("sync_current"):
			gar.sync_current()
```

**23. `scripts/savegame.gd`**, `apply()`. Find

```gdscript
		if car.get("damage") != null:
			car.damage = float(d.car.get("damage", 0.0))   # scripts/damage_fx.gd shows it at its next check
```

and put

```gdscript
		if d.car.has("lockup_i"):
			car.set_meta("lockup_i", int(d.car.lockup_i))
		elif car.has_meta("lockup_i"):
			car.remove_meta("lockup_i")
		if car.get("damage") != null:
			car.damage = float(d.car.get("damage", 0.0))   # scripts/damage_fx.gd shows it at its next check
```

**24. `tools/tuning_test.gd`**, one more part. Find

```gdscript
	check(g, "seven parts on sale", TuningUi.PARTS.size() == 7)
```

and put

```gdscript
	check(g, "eight parts on sale", TuningUi.PARTS.size() == 8)
```

**25. `scripts/main.gd`**, preloads. Find

```gdscript
const DamageFx = preload("res://scripts/damage_fx.gd")
```

and put

```gdscript
const DamageFx = preload("res://scripts/damage_fx.gd")
const CarWeapons = preload("res://scripts/car_weapons.gd")
const CarAim = preload("res://scripts/car_weapon_aim.gd")
const GunHud = preload("res://scripts/car_weapon_hud.gd")
```

**26. `scripts/main.gd`**, fields. Find

```gdscript
var damage_fx: Node = null
```

and put

```gdscript
var damage_fx: Node = null
var car_weapons: Node3D = null        # scripts/car_weapons.gd, on the player's car
var car_aim: RefCounted = null        # scripts/car_weapon_aim.gd
var gun_hud: Control = null           # scripts/car_weapon_hud.gd
```

**27. `scripts/main.gd`**, `_setup_story()`. Find

```gdscript
	damage_fx = DamageFx.new(); damage_fx.name = "DamageFx"; add_child(damage_fx); damage_fx.setup(self)
```

and put

```gdscript
	damage_fx = DamageFx.new(); damage_fx.name = "DamageFx"; add_child(damage_fx); damage_fx.setup(self)
	# roof gun (2.1): nothing runs until one is fitted
	car_weapons = CarWeapons.attach(car)
	car_weapons.game = self
	car_weapons.fire_allowed = guns_allowed
	car_weapons.target_provider = func() -> Array: return traffic.cars
	car_weapons.fired_in_public.connect(func(kind: String, pos: Vector3) -> void: wanted.report(kind, pos))
	car_weapons.fired.connect(func(_kind: String, from: Vector3, _to: Vector3) -> void:
		if audio: audio.gunshot(from, "carbine"))
	car_aim = CarAim.new()
	gun_hud = GunHud.new()
	hud.add_child(gun_hud)
	gun_hud.watch(car_weapons)
```

**28. `scripts/main.gd`**, two functions. Find

```gdscript
func _snap_camera() -> void:
```

and put

```gdscript
## May the roof gun be used now? At the wheel, with nothing open over the game, and never on a job.
func guns_allowed() -> bool:
	if not playing or waiting_spawn or aerial or big_map.visible or not car_entry.driving() or car_entry.in_boat():
		return false
	if director != null and director.active:
		return false
	if missions != null and not (missions.active as Dictionary).is_empty():
		return false
	if inventory != null and inventory.is_open():
		return false
	for k in ["garage", "shop", "phone", "tuning"]:
		var m = get(k)
		if m != null and m.is_open:
			return false
	return true


## Aim the roof gun with this frame's camera; the pointer at the edge of the screen turns the view.
func _aim_guns(dt: float) -> void:
	if car_aim == null or not (car_aim.active or car_weapons.is_armed()):
		return
	car_aim.tick(dt, cam, car_weapons, guns_allowed())
	gun_hud.refresh(dt, cam, car_aim, car_weapons)
	if car_aim.active and not orbit_held:
		orbit_yaw = wrapf(orbit_yaw + car_aim.look_yaw, -PI, PI)
		# outside, looking up means bringing the camera down
		orbit_pitch = clampf(orbit_pitch + car_aim.look_pitch * (1.0 if cam_mode == 1 else -1.0), -0.25, 1.3)


func _snap_camera() -> void:
```

**29. `scripts/main.gd`**, `_process()`. Find

```gdscript
	_lap("f: camera")
```

and put

```gdscript
	_lap("f: camera")
	_aim_guns(dt)
```

**30. `scripts/main.gd`**, `_update_camera()`: the view does not ease back while the player aims. Find

```gdscript
	if not orbit_held:
		var k := 1.0 - exp(-dt * 2.5)
```

and put

```gdscript
	if not orbit_held and not (car_aim != null and car_aim.holding):
		var k := 1.0 - exp(-dt * 2.5)
```

**31. `scripts/main.gd`**, `_input()`: the mouse and its left button are the gun's while it is in use; the right button still swings the camera. Find

```gdscript
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		if big_map != null and big_map.visible:
```

and put

```gdscript
	if car_aim != null and car_aim.handle_input(e, orbit_held):
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		if big_map != null and big_map.visible:
```

**32. `scripts/main.gd`**, `_start_story()`: the slot's own lock-up says which car is out. Find

```gdscript
	var ok: bool = missions.new_story(slot_n) if fresh else missions.continue_story(slot_n)
```

and put

```gdscript
	if car.has_meta("lockup_i"): car.remove_meta("lockup_i")
	var ok: bool = missions.new_story(slot_n) if fresh else missions.continue_story(slot_n)
```

**33. `scripts/main.gd`**, `_clear_story_systems()` (menu and every teleport). Find

```gdscript
	if garage: garage.close_menu()
```

and put

```gdscript
	if garage: garage.close_menu()
	CarWeapons.clear_world()
```

**34. DROPPED, do not do it:** `weapons.gd frighten()` now makes people run from any shooter, once a second each. The old step was:
in `scripts/main.gd`, find

```gdscript
	weapons.player_down.connect(_on_player_down)
```

and put

```gdscript
	weapons.player_down.connect(_on_player_down)
	weapons.shot.connect(func(_by: Node, from: Vector3, _to: Vector3) -> void:
		if pedestrians: pedestrians.scare(from, 40.0))
```

### How the mouse and the right stick are shared

Only while `car_aim.active` (at the wheel of an armed car and `guns_allowed()`); in any other car nothing changes.

| Input | Chase and far view | Driver's view |
|---|---|---|
| Mouse, or right stick | moves the pointer on the screen; past 62% of the way to an edge it also adds to `orbit_yaw` / `orbit_pitch` and the view turns (2.2 and 1.1 rad/s at the very edge) | the same; looking up is + there and - in the outside views, because outside the camera comes down to look up |
| Left mouse, pad RB | fires | fires |
| Right mouse held | swings the camera exactly as now (`orbit_held`); the pointer waits, and the gun can still fire where it points | the same |
| Nothing for 2 s | the pointer goes home, just over the roof, and the view eases back as now | the same |

`main.gd` places that matter: `_input()` (the `MOUSE_BUTTON_RIGHT` block with `orbit_held`), `_update_camera()` (the
`if not orbit_held:` easing) and `_process()` (after `_lap("f: camera")`). The mouse is captured while the gun is in
use; right-button release makes it visible and the next frame captures it again. The right stick is read through the
`look_*` actions, which nothing else reads in a car.

Keys against `controls.gd`: left mouse is `punch` / `fire` and pad RB is `sprint`, all on foot only, so neither clashes
in `drive`. NOS (Shift, pad X), tuning (U, right-stick click), handbrake (A), horn (left-stick click), camera (Y), get
out (B) are untouched.

### People and the police

- A shot looks for what `weapons.gd` looks for (`SHOT_RAY_MASK`). Characters with a body (crews, guards, officers)
  go through `weapons.gd _apply_hit()`: `take_hit()`, the blood setting, `"kill"` to the wanted level when downed. A shot
  is 24 health points at every level, the carbine's figure.
- Passers-by have no body: `pedestrians.gd` keeps them as numbers. Guns on foot and the roof gun both find them along the
  shot through one function, `weapons.gd shoot_walker()`: `pedestrians.knock()` (the usual ragdoll; most get up),
  `weapons.add_blood()` under the blood setting and `wanted.report("kill")` once a person, for the player's own shots
  only. `weapons.gd frighten()` makes people within 40 m run, once a second a shooter.
- The wanted level uses `wanted.report()` with its own kinds: `shots`, `shot_car`, `shot_police`, `wreck_police` (`hit_car` and
  `hit_police` stay for bumps by car). Gunfire alone stops at level 3, reached after about 15 s seen.
- A wrecked police car leaves `police.gd` through `traffic.car_pooled`; the wreck stays, and another unit is sent.
- Wrecks roll to a stand, burn 20 s, smoke 20 s more, and go after 45 s once the camera is 90 m away.

### Roof places

`data/car_weapons.json "roof"` has z and y for all 17 drivable styles, on today's bodies and on the Blender bodies
(told apart by their node `Body`): the four feet stand in the roof on every one, the plate clear of it. The van and the small
van carry it on the load box, the pickup on the cab. The bus has none: nobody can drive it. A new style needs a row; without one
the gun stands on the middle of the roof profile.

### Tests

```
godot --headless --path . --fixed-fps 120 --script res://tools/car_weapons_test.gd          # the core, roofs, the switch
godot --headless --path . --fixed-fps 120 --script res://tools/car_weapon_hud_test.gd       # HUD, mouse and stick
godot --headless --path . --fixed-fps 120 --script res://tools/car_weapons_street_test.gd   # real traffic, police, people
```

### Frame budget

No gun fitted: no tick, no nodes, no pool, one test a frame in `main.gd`. Measured headless on this machine with a gun: see
the test's own output (`car_weapons_test`, `car_weapon_hud_test`). Effects draw nothing when idle; at worst 8 small lights
without shadows. Rendering not measured.

### Open issues

- Nothing has been seen on screen: the crosshair, the effects and the feel of the pointer want one session in the game.
- Traffic drivers do not react to being shot at; they drive on until the car is wrecked. A wreck blocks its lane meanwhile.
- Parked cars and empty cars left in the street are solid scenery to the gun: sparks, no damage.
- Boats are not damaged (`boat.gd` has no `take_weapon_hit`).
- An armed car left in the street is one of `car_entry.gd`'s shells: the farthest goes once there are more than 8, and
  shells are not in the save. The lock-up still has an owned car with its gun; free roam's is lost.
- `crew_switch.gd` changes the car's style for a job and with it takes the mods off; the lock-up's list still has them.

## Chain: weapon models (rg_*.glb)

Made by `tools/blender/rg_build.py` (with `rg_common.py`, `rg_tex.py`); previews in `tools/blender/previews/rg_*.png`.
All are in game axes (y up, front +z) and need no rotation. One material, `rg_atlas`, with one shared 2048 atlas in
`assets/textures/rg/`. Nothing to integrate: `car_weapons.gd` loads them itself, the rocket launcher included.

- In use: `rg_gun_1`, `rg_gun_2`, `rg_gun_3` (nodes `Base`, `Yaw`, `Pitch`, `Muzzle`; hinge 0.48 m above the roof, muzzle 0.90 m
  in front of it).
- In the build but switched off with their weapons: `rg_rocket`, `rg_launcher`, `rg_mine`, `rg_ram`.
- **Archived, not part of the game**: the arena models `rg_barrier`, `rg_ramp`, `rg_pickup_ammo`, `rg_pickup_repair`,
  `rg_pickup_nos` are in `work/demolition_parked/models`. `tools/rg_models_test.gd` still lists them (its own chain's file).

## Owner decisions, 23 Dec 2026 (do these after the car weapons chain)

1. **On-foot guns affect passers-by (owner: "Yes, add it").** Today `pedestrians.gd` keeps passers-by as numbers with
   no body, so `weapons.gd` shots pass through them and nobody reacts. Make on-foot shots behave as the roof gun does:
   find passers-by along the ray up to the first solid hit, then use the same existing pieces (`pedestrians.knock()`,
   `weapons.add_blood()` under the blood setting, `wanted.report`, `pedestrians.scare()`). Share ONE function between
   `weapons.gd` and `car_weapons.gd` rather than copying it. Do optional step 34 as well (people run from on-foot
   shots). Applies to the player's shots and to other gunmen's stray shots; police officers must not report a crime
   against the player for their own bullets. No new gore. Test: hit, miss, behind a wall, blood off, crowd flees,
   wanted level rises once per person, no cost when nobody is shooting.
2. **Wanted level from gunfire rises too fast.** With a police car watching, the roof gun goes from level 2 to 5 in
   about 8 s. The owner has already complained that police were "too op". Firing alone should reach level 3 at most,
   over roughly 15 s seen; levels 4 and 5 need police or people actually hurt, or police cars wrecked. Same rule for
   on-foot guns. Keep `wanted_test`, `police_feel_test` and `car_weapons_street_test` passing (update what they expect).
3. **`tools/rg_models_test.gd`** (or whichever file prints `TEST rg_models`): drop the five archived arena models
   (three pick-ups, barrier, ramp) from its list.