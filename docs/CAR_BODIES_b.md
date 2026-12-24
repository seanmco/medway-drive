# Car bodies, set b: city, mini, saloon

Conventions, axes, node names, materials and integration steps are those of `docs/CAR_BODIES.md`. This page
only lists what is new or different.

| Style key | Game name | What it is | LOD0 tris (interior) | LOD1 | LOD2 | Wheel |
|---|---|---|---|---|---|---|
| `city` | Halden Dot | tall three-door town car | 11,853 (2,038) | 1,740 | 508 | `Wheel_Dot` |
| `mini` | Dunmore Pip | tiny 1960s two-door with a stub boot | 10,978 (1,760) | 1,942 | 584 | `Wheel_Pip` |
| `saloon` | Garrow Aldwick | early-80s four-door three-box | 11,994 (2,114) | 2,230 | 692 | `Wheel_Aldwick` |

All are inside the 9 to 12k budget at LOD0. LOD2 is about 500 except the saloon (692: four doors and bumpers).

## Files

- `assets/models/car_<key>.glb`, `_lod1.glb`, `_lod2.glb`; `assets/textures/car/car_<key>_ao.png`.
- `assets/models/car_wheels_b.glb` (extra, optional): `Wheel_Dot` 906 tris, `Wheel_Pip` 1,196, `Wheel_Aldwick`
  1,162, each with a `_lod1` twin (132). Same space and materials as `car_wheels.glb`; `BrakeDisc` stays there.
- `tools/blender/car_common_b.py` (a copy of `car_common.py` plus the "set b kit"), `car_build_b.py`,
  `car_build_b.log`, `previews/car_<key>.png` (last row: close-ups and cabin), `previews/car_set_b.png`.

Rebuild: `blender-launcher.exe --background --python <abs>/tools/blender/car_build_b.py [-- key ... [quick] [sheet] [wheels]]`.

## What the kit adds

- `CarB.cut()`: any outline cut into the finished shell from any direction and sunk with walls (lamps, grilles,
  intakes, windows with rounded corners). LOD1 and LOD2 recolour the same outline in place, so lamps cannot
  flicker through the paint.
- `rim()` seals and bezels, `bulb()` lamp units, `wrap()` bumper bars swept round the plan outline.
- `cabin()`: lofted seats, bench, dashboards of three periods, instruments, pedals, gear lever, door cards, door posts.
- Stronger AO: floor 0.16 (batch 1: 0.4), reach 1.1 m.

## Door edges and markers (from CarModel)

| Style | Front doors z0..z1 | Rear doors | Hinge x (front / rear) | ExhaustTip | game's exhaust point |
|---|---|---|---|---|---|
| city | -0.230..0.930 | none | 0.808 | -0.520, 0.210, -1.690 | z -1.789 |
| mini | -0.270..0.720 | none | 0.713 | -0.420, 0.210, -1.456 | z -1.566 |
| saloon | -0.174..0.970 | -1.090..-0.294 | 0.838 / 0.845 | -0.545, 0.210, -2.107 | z -2.259 |

Rear axles are at `wzr` (1.14, 1.0, 1.26), not `wz`. `ARCH_CLEAR` is 0.07 on city and saloon, 0.055 on mini.

## Differences the integrator must know

- `Boot`: city is a tailgate hinged at the back of the roof (carries glass, wiper, spoiler). mini and saloon have
  a boot lid hinged at its front edge; the back window is in `Glass`.
- The city's tail lamps overlap the tailgate edge. The lenses are in `Lights_Tail` and stay put when it opens; the
  high stop lamp above the back window is also in `Lights_Tail`, so it does not follow the tailgate either.
- Headlamps at LOD0 are round lenses in a chrome or black pocket, so the lit area is smaller than at LOD1.
- LOD1 and LOD2 have no reversing lamps; only the saloon's LOD1 has indicators.
- Bright trim (`chrome`) is used for window frames, bumpers and strips on mini and saloon.
- Aerials stand above the roof collision height: city to 1.645 (roof 1.51), saloon to 1.536 (1.43).
- The saloon's mud flaps hang to y 0.13, below the sills (0.19).
- The saloon's fuel flap and the mini's filler cap are on the driver's side only.
- The files were rebuilt on the evening of 23 December (check pass), after the last Godot import, so they need one more
  import. They have not been looked at in Godot.

## How each differs from its sheet

- **city** (sheet: a five-door electric-looking car, scale-pattern grille, full-width rear light bar): three doors as
  the game's style needs, no upper grille (one thin slot), pill lamps with three round units, one low mouth with round
  fog lamps, upright capsule tail lamps, body-colour rear pillar with a kicked-up side window, six-petal covers.
- **mini** (sheet: very close to the classic): a separate stub boot, arched roof falling into a sloping back window,
  kicked-up rear side window, one chrome-framed opening across the nose holding both lamps and upright bars, two quarter
  bumpers, lying capsule tail lamps, straight waist strip, no outside seams.
- **saloon** (sheet: a generic 80s saloon with twin rectangular lamps and pillar louvres): two round units in one
  chrome tray, ambers on the corners, five-slat panel, wrapped bumpers with a bright insert, tall ribbed corner lamps
  joined by a dark ribbed panel holding the plate, plain rear pillar, eight-window steel wheels.

## Known weak points

- City: nose and tail are one piece with the wings (no bumper shut line); a faint level crease shows beside the front plate.
- LOD2 arches have plain dark boards behind the wheels instead of liners.
- No engine bay or boot interior behind `Bonnet` and `Boot`; no damage meshes.
