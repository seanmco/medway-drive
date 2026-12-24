# Car bodies, set C: pickup and small van

Same conventions as `docs/CAR_BODIES.md` (space, node names, markers, materials, AO texture, LOD files). Only the
differences are listed here. Built by `tools/blender/car_build_c.py` with `car_common_c.py` (a copy of `car_common.py`).

| Style key | Game name | LOD0 tris | LOD1 | LOD2 | Preview wheels |
|---|---|---|---|---|---|
| `pickup` | Stroudley Oast | 11,036 | 1,990 | 598 | `Wheel_Alloy5` |
| `smallvan` | Stroudley Dray | 10,938 | 1,770 | 500 | `Wheel_Steel` |

Files: `assets/models/car_<key>.glb`, `_lod1.glb`, `_lod2.glb`; `assets/textures/car/car_<key>_ao.png`;
`tools/blender/previews/car_<key>.png`, `car_set_c.png`.

Rebuild: `blender-launcher.exe --background --python <abs>/tools/blender/car_build_c.py [-- key ... [quick]]`,
log `tools/blender/car_build_c.log`, about a minute for both.

## Nodes that differ

| Node | Origin (body space) | Opening |
|---|---|---|
| pickup `Tailgate` | 0, 0.700, -2.445 (its bottom hinge) | `rotation.x = -PI/2` lies level with the bed floor |
| smallvan `Door_BackL` (+X), `Door_BackR` (-X) | +-0.746, 0, -2.099 (on the ground under the outer edge) | `rotation.y` about -105 deg (L), +105 deg (R). Names as on the big van |

- Neither has a `Boot` node or rear passenger doors (`doors: 2`).
- The small van's sliding side doors are shut lines, rails and handles on `Body`; they do not open.
- The number plates are on the bumpers, so nothing on the tailgate or back doors has to move with them.
- The high brake light is part of `Lights_Tail` and stays put when the tailgate or back doors open.
- At LOD1 and LOD2 everything, tailgate and back doors included, is one `Body`.
- Pickup rear axle, mud flaps and bed fittings are part of `Body`. Bed floor y 0.72, from z -0.645 to -2.41;
  clear width 1.43 m at the tailgate; top of the bed sides y 1.165.

## Hard points

| | Front doors z0..z1 | Hinge x | Seat (driver) | Sill marker y | ExhaustTip | Arch radius |
|---|---|---|---|---|---|---|
| pickup | -0.080..1.130 | 0.932 | -0.395, 0.920, 0.020 | 0.365 | -0.620, 0.360, -2.514 | wr + 0.07 |
| smallvan | -0.020..1.130 | 0.902 | -0.384, 0.900, 0.080 | 0.225 | -0.615, 0.210, -2.118 | wr + 0.045 |

- Use `ExhaustTip`, not `CarModel.exhaust_points()`. The pickup's pipe is 15 cm higher than the game's point.
  For `smallvan` the Python port of `_reach()` returns the NOSE (z +2.12): the closing segment of the lowered shell
  profile crosses y 0.24 only at the front. The game function has the same logic; not run in Godot, so check it.
- `smallvan`: `CarModel.arch_gap()` is 2.5 cm optimistic (the door edge leaves no room for a 7 cm gap).
- `STYLES.pickup.bed` describes a covered bed; the game's own cover must not be added over this model.

## How they differ from the sheets

- **pickup** (sheet: a current double-cab with C-shaped lamps, a honeycomb grille, a light bar and sail-shaped
  hoops): an extended single cab, plain upright nose, a tall outer lamp beside a small one over the amber
  indicator, two painted bars with four dividers, three separate square tail lamps, a tubular window guard,
  black arch flares, a black step bumper, five-spoke wheels.
- **smallvan** (no sheet; family of van.jpg: black bumpers, side strip, pressed panels): round lamps in
  eight-sided surrounds, one thin slot, an upturned mouth, round indicators in the bumper, three round tail
  lamps a side, glazed back doors.

## What is new in car_common_c.py

Blunt shell ends closed by "sheets" (free grids with recessed lamps and grilles, shaped bumpers, their own atlas
area and normals shared with the shell at the seam), creases by angle, a side crease at a fixed distance below the
shoulder, stronger AO (floor 0.28, 0.8 m), chamfered pads, shaped seats, dashboard, wheel and door cards.

## Changes made in the check pass

- `Car.stitch()` fills the slivers between the end rings and the nose/tail sheets (they were open by up to 6 cm at
  the bumper corners on LOD1/LOD2 and 3 cm on LOD0). The log prints the filler count and the gap it closed.
- LOD2 has wheel-arch liners and a flat-topped arch, and drops cross-sections that only matter close up (`FAR`).
- The far small van has black lamp surrounds and a black slot, so its face shows on white paint.
- The side crease runs to the pickup's nose and tail (`fade`); the small van's waistline and load panels are straight
  (`sh_min`); a dark strip closes the gap under the front doors; the pickup's bed wall no longer shows in the rear arch.
