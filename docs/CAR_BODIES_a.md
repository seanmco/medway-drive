# Car bodies, set "a": hothatch, coupe, tuner

Same conventions as `docs/CAR_BODIES.md` (space, node names, origins, markers, materials, LOD files, AO texture). Only
the differences are listed here. Nothing in the game uses these files yet and the Godot import has not been run.

| Style key | Game name | LOD0 tris | LOD1 | LOD2 | Wheel fitted in previews |
|---|---|---|---|---|---|
| `hothatch` | Marlowe Kite 200 | 11,631 | 2,090 | 522 | `Wheel_Vane` |
| `coupe` | Aldermoor Petrel | 11,684 | 2,252 | 578 | `Wheel_Turbine` |
| `tuner` | Kitsune Kaido R | 11,884 | 2,194 | 562 | `Wheel_Mesh` |

LOD0 includes the interior (about 1,800); wheels are separate.

## Files

- `assets/models/car_<key>.glb`, `_lod1.glb`, `_lod2.glb`; `assets/textures/car/car_<key>_ao.png` (1024 x 512).
- `assets/models/car_wheels_a.glb`: `Wheel_Vane` (1,116 tris), `Wheel_Turbine` (1,006), `Wheel_Mesh` (1,146), each with a
  `_lod1` twin (about 142). Same unit size and axes as `car_wheels.glb`; the brake disc is still that file's `BrakeDisc`.
  Two extra materials: `rim_dark` (Vane) and `rim_gold` (Mesh).
- `tools/blender/car_build_a.py` (the cars), `car_common_a.py` (own copy of the generator), log `car_build_a.log`.
- `tools/blender/previews/car_<key>.png`, `car_<key>_detail.png` (close-ups, cabin, top), `car_set_a.png`.

Rebuild: `blender-launcher.exe --background --python <abs>/tools/blender/car_build_a.py [-- key ... quick cull sheet wheels]`.
`cull` renders with back faces hidden, to find faces wound the wrong way.

## Hard points

| Style | Doors z0..z1 | Hinge x | Seat (y, z) | `ExhaustTip` (game's point) |
|---|---|---|---|---|
| hothatch | -0.430..0.890 | 0.873 | 0.600, -0.330 | -0.520, 0.285, -2.001 (-0.580, 0.210, -2.068) |
| coupe | -0.630..0.660 | 0.908 | 0.480, -0.530 | -0.590, 0.300, -2.156 (-0.610, 0.210, -2.226) |
| tuner | -0.570..0.760 | 0.872 | 0.460, -0.470 | -0.555, 0.285, -2.256 (-0.575, 0.210, -2.324) |

Door edges, hinges, seats and sills are the game's own numbers. The exhaust is not: use the marker. The coupe and tuner
have a second pipe mirrored in x, without a marker. The skin is `hw` at its widest and no part is above `roof_top()`.
Black splitters, skirts and spoilers stand a few centimetres outside the shell, and the tuner's is the longest:
z -2.330 to 2.374 against a game length of 4.60. Wheel arch clearance over the tyre is 6 cm (hothatch) and 5.5 cm (others).

## For the integrator

- **Tuner `Wing`** is a child of `Boot` (so it lifts with the lid), origin on the lid. Search for it by name at any depth.
  It is part of `Body` in LOD1 and LOD2. Skip the game's own box wing (`"wing": true`) for this body.
- The hothatch's roof spoiler and its high brake light are fixed: the spoiler is in `Boot`, the light in `Lights_Tail`,
  as are all tail lamps and `Plate_R`. They stay behind when the tailgate opens, as in batch 1.
- **Keep materials double-sided on LOD0.** The files say so; a replacement paint `StandardMaterial3D` culls back faces
  by default, and then daylight shows through the shut lines and door gaps. Set `cull_mode = CULL_DISABLED`.
- Lamps are open recesses in the body (black housing, separate lenses), with no clear cover.
- LOD2 lamps are one flat patch each: no indicator or reversing-lamp material there.
- All three are two-door cars: there is no `Door_RL` or `Door_RR`.

## How each differs from its sheet

- **hothatch**: the sheet's swept triangular lamps, six-sided grille and hooked light signature are gone. Square-cornered
  lamps with two square units over a light bar, a thin slot between them, a wide mouth with upright bars, tall corner
  slots; tail lamps that run level and drop at the corner; five split-spoke wheels; long level rear side window.
- **coupe**: the teardrop lamps and smiling grille are gone. Narrow letter-box lamps with two small round units, one deep
  barred mouth, blade ducts; no rear side window but a solid pillar with two level slots; leaning stacks of bars at the
  tail corners; a small upturned tail; nine swept blades in the wheels.
- **tuner**: the wrap-round lamps, twin nose slots, full-width tail panel and hoop wing are gone. One round lamp in a
  square pod with an amber strip, a mouth that widens downwards over an intercooler, one bonnet outlet, corner blades,
  two level tail bars a side with body colour between, a two-plane wing on leaning plates, crossed-spoke wheels.

## Known weak points

- Panels between the wheels are plain; the fold along the doors is subtle in flat light.
- The bumper corners show facets close up.
- LOD2 wheel arches are three straight edges with a dark sheet behind the wheel; faint lines of LOD0 details (bonnet
  vents, bumper slots) remain in the shared AO texture on LOD2.
- The cabin narrows between the rear wheel arches, so the rear seats are narrow (0.39 to 0.48 m) and close-packed, as the game's cabin length dictates. There are no pedals or instrument faces.
- Not yet seen in Godot.
