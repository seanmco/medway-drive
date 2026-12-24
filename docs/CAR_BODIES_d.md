# Car bodies, set d: estate, police, executive

Same conventions as `docs/CAR_BODIES.md` (space, nodes, markers, materials, LOD files, AO texture). Only the
differences are written here. Nothing in the game uses these files yet. The
last build ended at 17:46 on 23 December; import again if the files are newer than their .import.

| Key | Game name | LOD0 tris (interior) | LOD1 | LOD2 | Preview wheel |
|---|---|---|---|---|---|
| `estate` | Wexley Longacre | 11,858 (1,884) | 1,912 | 580 | `Wheel_Vee7` |
| `police` | patrol estate, STYLES["estate"] numbers | 12,196 (1,920) | 2,784 | 918 | `Wheel_Patrol` |
| `executive` | Aldermoor Merrow (proposed) | 11,842 (1,868) | 1,948 | 624 | `Wheel_Fan12` |

Over budget: police on every level (its blocks are cut into the panels as real faces; the lettering is a thin film on
them), and slightly all three LOD2 files (target about 500; the far models keep their wheel-arch liners). On LOD1 and
LOD2 the grilles, intakes and lamp bays are dark patches laid on the panels.

## Files

- `assets/models/car_<key>.glb`, `_lod1.glb`, `_lod2.glb`; `assets/textures/car/car_<key>_ao.png`.
- `assets/models/car_wheels_d.glb` (extra, same rules as `car_wheels.glb`): `Wheel_Vee7` (810 tris),
  `Wheel_Patrol` (1,018), `Wheel_Fan12` (766), each with a `_lod1` twin (108 to 122). `BrakeDisc` stays in
  `car_wheels.glb`. Any `car_wheels.glb` design fits these cars too.
- `tools/blender/car_common_d.py` (copy of the generator, small fixes), `car_kit_d.py` (what this set adds:
  recesses, creases, livery cutting, seats, wheels), `car_build_d.py`, `car_build_d.log`.
- `tools/blender/previews/car_<key>.png`, `car_set_d.png`.

Rebuild: `blender-launcher.exe --background --python <abs>/tools/blender/car_build_d.py [-- key ... [quick] [sheet] [wheels]]`

## Numbers (body space)

| | estate, police | executive |
|---|---|---|
| Front doors z0..z1, hinge x | -0.319..1.025, 0.892 | -0.389..1.037, 0.928 |
| Rear doors z0..z1, hinge x | -1.440..-0.439, 0.900 | -1.530..-0.509, 0.934 |
| Seat_Driver | -0.378, 0.630, -0.229 | -0.393, 0.600, -0.299 |
| Sill_R | -0.850, 0.190, 0 | -0.885, 0.190, 0 |
| ExhaustTip | estate -0.520, 0.285, -2.265; police -0.500, 0.290, -2.272 | -0.655, 0.318, -2.405 (a second pipe at +0.655) |
| Boot hinge (origin) | 0, 1.398, -1.990 | 0, 1.032, -2.070 |
| Length with plates, half width without mirrors | 4.70, 0.900 | 5.00, 0.935 |

- As in batch 1, `ExhaustTip` is not at `CarModel.exhaust_points()`: use the marker.
- The boot opening is narrower below the window (estate, police) or deck (executive), so the tail lamps stay on
  `Body` when it opens. The estates' tailgate carries the roof spoiler, back window, rear wiper and a lining.
- Tail lamp lenses are in `Lights_Tail`, but the low bumper reflectors use `light_tail` inside `Body`, and the
  mirror repeaters use `light_ind` inside the front doors. Override lamps by material name, not by node.

## Materials added

`display` (screens), `seat_tan` (executive seats), and for the police car `police_white`, `police_blue`,
`police_yellow` (each its colour factor times the AO texture; there is no `paint` on that car, so do not tint it),
`light_blue` (emissive), `lamp_clear` (middle of the light bar). LOD0 glass is alpha 0.55 as in batch 1.

## Police car

- Extra nodes on LOD0: `Lightbar` (0, 1.493, -0.160), `Beacon_L` (+0.360, 1.543, -0.160) and `Beacon_R`
  (-0.360, 1.543, -0.160). `_L` is the passenger side (+X), as with `Sill_L`.
- LOD1 and LOD2 have `Beacon_L` and `Beacon_R` as separate nodes beside `Body`, so they can flash at any distance.
  These files therefore have three nodes, not one.
- Both beacons share the one `light_blue` material: give each its own override material to flash them in turn.
  Two small fixed blue lamps in the front visor use the same material inside `Body`.
- Top of the bar is 1.595 m, above the estate's collision roof (1.47).
- POLICE is on both front doors, the bonnet and the tailgate, in plain block letters drawn by the build script.
  No force name, crest or number. The door words swing with the doors.
- `scripts/police.gd` spawns the style "police" and today fits its own bar, side band and lettering onto the
  estate body. That kit must be switched off for this body or everything appears twice.

## Executive: proposed style and spec

Not in the game yet. "Aldermoor" is the maker already used for the GT8 and the Petrel. For `CarModel.STYLES`:

```gdscript
"executive": {"name": "Aldermoor Merrow (executive saloon)", "hw": 0.935, "wz": 1.48, "wr": 0.345, "len": 4.96, "pipes": 2,
	"shell": [[2.46, 0.31], [2.51, 0.55], [2.34, 0.8], [1.06, 0.94], [-1.86, 1.0], [-2.42, 0.95], [-2.47, 0.34]],
	"glass": [[1.09, 0.93], [0.17, 1.37], [-1.12, 1.38], [-1.98, 1.0]],
	"roof": [[0.22, 1.36], [-1.1, 1.37], [-1.06, 1.44], [0.14, 1.43]],
	"sec_shell": [[0.04, 0.0], [0.0, 0.4], [0.02, 0.86], [0.1, 1.0]],
	"engine": 11500.0, "kw": 210.0, "eff": 0.64, "launch": 5.2, "top": 68.0, "grip": 1.08, "mass": 1780.0, "colour": "#23262b",
	"t_acc": 2.8, "t_dec": 6.8, "t_top": 40.0},
```

`data/cars/executive.tres` (the numbers are a proposal and have not been driven):

```
[gd_resource type="Resource" script_class="VehicleSpec" format=3]

[ext_resource type="Script" path="res://scripts/vehicle_spec.gd" id="1_executive"]

[resource]
script = ExtResource("1_executive")
style_name = "executive"
display_name = "Aldermoor Merrow"
car_class = "executive"
price = 5200
body_glb = "res://assets/models/car_executive.glb"
mass = 1780.0
power_kw = 210.0
efficiency = 0.64
top_speed = 68.0
launch_a = 5.2
engine_n = 11500.0
engine_litres = 3.0
drive = 1
gears = 6
gear_tops = PackedFloat32Array(0.2, 0.34, 0.49, 0.65, 0.82, 1)
redline_rpm = 6500.0
idle_rpm = 700.0
grip = 1.08
front_slip = 4.6
rear_slip = 4.3
turn_radius = 5.7
susp_rest = 0.2
susp_travel = 0.2
susp_stiffness = 44.0
susp_max_force = 30000.0
damp_compression = 2.4
damp_relaxation = 3.1
roll_influence = 0.13
wheel_radius = 0.345
wheel_x = 0.795
wheel_y = 0.475
wheel_z_front = 1.48
wheel_z_rear = 1.48
underside_y = 0.175
```

It also needs a line in `scripts/garage.gd` PRICES if it is to be sold there, and in `scripts/audio/synth.gd`
STYLE_PROFILE if it should not sound like the default "petrol". If the style row changes, change
`C.GAME["executive"]` in `car_kit_d.py` to match and rebuild.

## How each differs from its sheet

- **estate** (sheet: a German performance estate with a huge honeycomb grille, slim lamps and a full-width tail
  light): one narrow slot with a painted blade, two square lamp units a side over an amber strip, a plain low
  mouth with round fog lamps, upright four-part tail stacks with no bar between them, a small quarter window under
  a raked pillar, one round-cornered pipe, no box arches, seven open V spokes.
- **police** (sheet: a Czech-style estate with an angular framed grille, sharp lamps and slashed tail lamps): a
  full-width dark visor with three round lamps a side, a low mesh mouth that widens downwards, small square tail
  clusters, two rows of blocks instead of one, the word on the front door only, plain fleet wheels.
- **executive** (sheet: a large saloon with a wide chrome-edged grille, arrow-shaped running lights and a full-width
  tail bar): no upper grille at all, a row of four small lamp cubes each side, a low mouth with four bars, a two-blade
  tail cluster each side and no joining bar, a chrome line at the belt only, twelve swept blades.

## Known weak points

- The bumper shut line makes a small step where it turns the corner of the nose and tail.
- The three cars share the generator's stance, so the bonnets are long and flat and the noses are related.
- Lamp units are plain bright blocks in dark recesses: no clear outer cover and no reflector detail.
- Side creases are subtle and hard to see in flat light or dark paint.
- The shut-line AO is good; the arches and undersides are dark, but the lamp and grille recesses are not in the bake.
- LOD2 windows can catch one large flat highlight.
- Materials export double sided, as in batch 1. In places the inner side of a body panel can be glimpsed through the
  glass, most visibly the coloured blocks on the police car.
