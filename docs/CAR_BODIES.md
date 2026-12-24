# Car bodies built in Blender (batch 1)

Six car bodies and one shared set of wheels, built headless in Blender to replace the code-lofted bodies of
`scripts/car_model.gd`. Nothing in the game uses them yet: this batch only adds files. The integration steps
are at the end.

| Style key | Game name | What it is | LOD0 tris | LOD1 | LOD2 |
|---|---|---|---|---|---|
| `hatch` | Halden Pico | budget five-door hatch, 2000s | 6,506 | 1,410 | 492 |
| `civic` | Sorrel Vantis | five-door sports liftback | 7,052 | 1,488 | 528 |
| `fiesta` | Wexley Mote | five-door supermini | 6,380 | 1,388 | 528 |
| `golf` | Kessler Tor | boxy 80s five-door hatch | 6,904 | 1,370 | 474 |
| `wedge` | Supercar (V12 wedge) | 80s mid-engined wedge, two doors | 6,982 | 1,468 | 582 |
| `gt` | Grand tourer (V8 GT) | front-engined 2+2 coupe, two doors | 6,800 | 1,542 | 552 |

LOD0 counts include the interior (310 to 410 tris) and every fitting; wheels are separate. LOD0 is under the
9 to 12k budget on purpose (room for damage meshes or more trim later).

## Files

- `assets/models/car_<key>.glb`: LOD0, separate nodes (below).
- `assets/models/car_<key>_lod1.glb`, `car_<key>_lod2.glb`: one node `Body` each, same origin, same materials.
- `assets/models/car_wheels.glb`: `Wheel_Steel` (674 tris), `Wheel_Alloy5` (536), `Wheel_Multi` (610),
  `Wheel_Dish` (720), each with a `_lod1` twin (132), and `BrakeDisc` (140).
- `assets/textures/car/car_<key>_ao.png` (1024 x 512): the paint's ambient occlusion and shut lines.
- `tools/blender/car_common.py` (generator), `car_build.py` (the six cars), `car_wheels.py`.
- `tools/blender/previews/car_<key>.png` (front and rear three-quarter, side, driver's door open 60 degrees,
  front, rear, LOD1, LOD2), `car_batch1.png` (contact sheet), `car_wheels.png`.

Rebuild: `blender-launcher.exe --background --python <abs>/tools/blender/car_build.py [-- key ... [quick]]`
(log `tools/blender/car_build.log`, ends `DONE`; all six take about three minutes). `quick` skips the bake
and the export and only renders previews. `car_wheels.py` is run the same way.

## Space and dimensions

Same body space as `CarModel.body(col, 1.0, ...)`: origin on the ground under the middle of the car between
the axles, +Y up, nose towards +Z, driver (right-hand drive) on -X. For a car built with `front = -1`, turn
the imported scene half a turn about Y.

Every hard point comes from `CarModel.STYLES` through a Python port of the game's own functions
(`car_common.Game`): half width `hw`, wheel positions `wz`, wheel radius `wr`, length `len`, roof height
(`roof_top`, so the collision box still fits), the windscreen and roof positions of the style's `glass`
profile, and the door edges of `doors_of()`.

- Wheel arches are circles about `(±(hw - 0.14), wr, ±wz)`. Radius `wr + 0.07` (`ARCH_CLEAR`) on the four
  hatches; `wr + 0.04` on the wedge and `wr + 0.055` on the gt, whose wings are too low for a 7 cm gap.
  `CarModel.arch_gap()` is therefore 3 cm and 1.5 cm optimistic for those two.
- Body side at its widest is exactly `hw`. Sill underside is at 0.17 to 0.20 m.
- Overall length is within 3 cm of `len` (the nose and tail are bowed in plan, so the corners are shorter).

## Nodes of car_<key>.glb

| Node | Origin (body space) | Contents |
|---|---|---|
| `Body` | 0, 0, 0 | shell without doors, bonnet or boot; bumpers, sills, underside, wheel-arch liners, grille, wipers, mirrors' sails |
| `Door_FL`, `Door_FR` | `CarModel.door_hinge()` exactly: `(±_half(z1), 0, z1)`, on the ground under the front edge | door skin, its window (material `glass`) in a rubber seal, frame, mirror, handle, inner card. `Door_FR` is the driver's |
| `Door_RL`, `Door_RR` | same rule, rear doors (the four five-doors only) | as above, no mirror |
| `Bonnet` | centre line at the base of the windscreen, on the surface | bonnet skin; hinge axis is X through the origin |
| `Boot` | hatches and civic: centre line at the back of the roof (the tailgate carries the back window and rear wiper). wedge, gt: centre line at the front edge of the engine cover / boot lid | hinge axis is X through the origin |
| `Glass` | 0, 0, 0 | fixed glass: windscreen, quarter lights, the wedge's and gt's back window |
| `Interior` | 0, 0, 0 | floor, bulkheads, dashboard, steering wheel on the right, seats, headlining |
| `Lights_Head`, `Lights_Tail`, `Lights_Indicator`, `Lights_Reverse` | 0, 0, 0 | lenses (and their black or chrome rims on the head and tail nodes) |
| `Plate_F`, `Plate_R` | centre of the plate | blank plate on a black backing; the plate faces ±Z |
| `Exhaust` | 0, 0, 0 | tailpipe(s); child empty `ExhaustTip` at the mouth of the driver's-side pipe |
| `Seat_Driver`, `Seat_Passenger` | `CarModel.seat_point(style, ∓1)` | empties: hips of the two front seats |
| `Sill_L`, `Sill_R` | `CarModel.sill_points()[1]` and `[0]` | empties: +X (passenger) and -X (driver) sill |

Doors open about their own Y axis; the driver's door opens with a positive rotation about +Y in Godot
terms seen from above as the rear edge swinging out to -X (the preview turns `Door_FR` +60 degrees about
Blender Z, which is Godot Y). `CarDoors` already works out the sign from the side.

Door edges (profile z, nose +), identical to `CarModel.doors_of()`:

| Style | Front doors z0..z1 | Rear doors z0..z1 | Hinge x (front / rear) |
|---|---|---|---|
| hatch | -0.423..0.835 | -1.320..-0.543 | 0.863 / 0.868 |
| civic | -0.480..0.980 | -1.415..-0.600 | 0.892 / 0.898 |
| fiesta | -0.440..0.842 | -1.295..-0.560 | 0.858 / 0.863 |
| golf | -0.360..0.910 | -1.360..-0.480 | 0.888 / 0.894 |
| wedge | -0.861..0.584 | none | 1.014 |
| gt | -0.787..0.493 | none | 0.974 |

`ExhaustTip` is NOT at `CarModel.exhaust_points()`: the pipe ends 2.5 cm inside the rearmost point of the
new bumper, about 9 cm ahead of the game's point (hatch tip z -1.949, game -2.038). The wedge's pipes are
also further inboard (x -0.385, game -0.715) and the gt's higher (y 0.30, game 0.21). Use the marker.

## Materials

| Name | Use | Notes |
|---|---|---|
| `paint` | all painted panels | white base colour times `car_<key>_ao.png`; clear coat on. Tint it. One UV atlas for the whole car, shared by LOD0, LOD1 and LOD2 and mirrored left to right. Small painted parts (mirrors, handles) sit on a white texel, panel edges inside shut lines on a dark one |
| `trim_black` | bumpers (golf), grilles, sails, arch liners, underside, wiper arms | |
| `chrome` | mirror glass, tailpipes, the golf's lamp rims, grille bars and handles | |
| `glass` | all windows | LOD0: dark, alpha 0.55, so the interior shows. LOD1 and LOD2: opaque (they have no interior) |
| `interior` | cabin | |
| `rubber` | window seals, wiper blades | |
| `light_head`, `light_tail`, `light_ind`, `light_rev` | lenses | emission colour set, strength 0.35 in the file |
| `plate_f`, `plate_r` | blank plates | white and yellow |
| `rubber`, `rim`, `hub`, `chrome`, `disc` | car_wheels.glb | |

The AO texture is referenced from the .glb as `../textures/car/car_<key>_ao.png` (not embedded). It was
baked in Cycles with the wheels fitted and the car on the ground, kept light (it never takes off more than
60 %), with every panel border drawn in as a dark line. That line is what shows the doors on LOD1 and LOD2,
where the doors are part of `Body`.

## Wheels

Unit radius, axle along X, outer face towards +X, 0.68 wide (the game's tyre is 0.23 wide at radius 0.34).
Scale by the style's `wr`; on the -X side use `scale.x = -wr`. `BrakeDisc` is 0.5 radius with a caliper and
sits just inside the spokes. Previews fit: hatch and golf `Wheel_Steel`, civic `Wheel_Multi`, fiesta and gt
`Wheel_Alloy5`, wedge `Wheel_Dish`.

## How each differs from its reference sheet

The sheets in `docs/gemini/cars/` were used for stance and level of detail only. The side profiles are the
game's own invented ones. No badges or badge shapes anywhere; plates are blank.

- **hatch** (sheet: a rounded Korean-style budget hatch): swept teardrop lamps and oval grille replaced by
  small upright rectangular lamps with a slim slot between; low rounded tail clusters replaced by tall
  strips up the back pillars beside the glass; no quarter window; plain slotted wheel trims.
- **civic** (sheet: a mid-2000s German family hatch with twin round lamps in teardrop housings): a
  fastback liftback instead, slim lamps joined by a black bar, one wide low intake, a single light bar
  right across the tail, lip spoiler, black sills, a quarter light behind the rear door, seven twin-spoke
  wheels.
- **fiesta** (sheet: a three-door German supermini): five doors (the game's style has four doors, and
  `CarDoors` needs the rear pair), no upper grille, lamps with an amber blade running back along the wing
  top, wedge-shaped tail clusters, body-colour pillars, five-spoke wheels.
- **golf** (sheet: a Soviet-style 80s hatch with rectangular lamps and a black tail panel): two round lamps
  a side in a full-width black panel with bright bars, indicators in the bumper, narrow upright tail stacks
  with no tail panel, no quarter window, whip aerial.
- **wedge** (sheet: the classic Italian wedge with scissor-door proportions, pop-up lamps, NACA ducts and
  box arches): fixed slim lamps in a black nose band, smooth round arches with raised wing tops, one upright
  intake behind each door plus a sill scoop, four round tail lamps in a black panel, slatted engine cover,
  conventional doors, deep-dish wheels.
- **gt** (sheet: a British V12 GT with its signature grille outline, side strake and curved tail lamps):
  a wide rectangular mouth split by a painted bar, thin straight blade lamps front and rear, a plain upright
  wing vent, no strake, five-spoke wheels.

## Integration steps (not done; other chains own these scripts)

1. `scripts/car_model.gd`, `body()`: for a style in `["hatch", "civic", "fiesta", "golf", "wedge", "gt"]`,
   instantiate `load("res://assets/models/car_%s.glb" % style)` under `root` instead of adding the
   `shell`, `glass`, `roof` meshes, lamps, plates, sills, pipes, mirrors, pillars, intakes, tub and
   `door_mesh()` doors. If `front < 0`, set `rotation.y = PI` on the instance.
2. Paint: make `pm` as now, set `pm.albedo_texture` to the albedo texture of the imported `paint` material
   (or load `res://assets/textures/car/car_<style>_ao.png`), and set it as the surface override on every
   surface whose material is named `paint` (walk all `MeshInstance3D` under the instance). `repaint()` then
   works unchanged.
3. Lamps: make `head` and `tail` as now and override the surfaces named `light_head` and `light_tail` with
   them; give `light_ind` and `light_rev` their own per-car materials if indicators and reversing lamps are
   wanted, otherwise override them with `_shared("lamp_dead")`-style unlit copies. `lamps` (the beam
   positions) can be the centres of the `Lights_Head` mesh's two halves, or keep `_fittings().head`.
   `head_mis` / `tail_mis` become `[Lights_Head]` / `[Lights_Tail]` (one mesh each, so the "one lamp left"
   damage look needs a material swap instead of hiding one of two meshes).
4. Glass: override `glass` surfaces with a per-game transparent material on LOD0 (the cabin is modelled),
   and with `_shared("glass")` on LOD1 and LOD2. Glass faces are single-sided.
5. Doors: `door_mis` = the `Door_*` nodes in the order of `doors_of()` (driver, passenger, rear_driver,
   rear_passenger = `Door_FR`, `Door_FL`, `Door_RR`, `Door_RL`). Their origins already equal
   `door_hinge()`, so `DoorsScript.setup(style, front, door_mis)` and all of `scripts/car_doors.gd` work
   unchanged. `set_damage()` sets surface 1 of a door to a glass material: on these meshes find the surface
   by material name instead.
6. Returned `parts`: `shell_mi` -> `Body`, `glass_mi` -> `Glass`, `roof_mi` -> none (the roof is part of
   `Body`), `pipe_mis` -> `[Exhaust]`. Add `bonnet` and `boot` for the damage and opening work.
7. `exhaust_points()`, `seat_point()`, `sill_points()`: for these six styles read `ExhaustTip`,
   `Seat_Driver` / `Seat_Passenger` and `Sill_R` / `Sill_L` from the scene (seat and sill markers equal
   the present functions; the exhaust does not, see above).
8. `set_damage()` dents the lofted triangles; these meshes have no dented stages. Until damage meshes are
   made, keep the paint darkening and glass swaps and skip `dent_points` for these styles.
9. Wheels: `wheel()` -> instantiate one node of `car_wheels.glb` scaled by `wr / 1.0` (today's meshes are
   built at 0.34 and scaled by `wr / 0.34`), `scale.x` negative on the -X side, with `BrakeDisc` as a
   child that does not spin.
10. Traffic (`traffic_car.gd`) and parked cars: near traffic uses LOD0 or LOD1 as above;
    `parked_mesh()` can append the LOD2 mesh's surfaces (it has one surface per material and the paint
    surface takes the instance colour once `vertex_color_use_as_albedo` is on and the AO texture is set).
    Suggested switch distances: LOD0 under 25 m, LOD1 to 80 m, LOD2 beyond. Lengths and widths are
    unchanged, so spacing and collision boxes stay valid.
11. `scripts/car_entry.gd`: nothing to change; `seat_local` / `door_local` still match.

# Batch 2: van, suv, bus

Three more bodies from the same generator (`car_common.Car`), built by `tools/blender/car_build2.py`. Nothing
in the game uses them yet. Everything in the batch 1 sections above holds (space, axes, node names, markers,
materials, LOD files, AO atlas) except where this section says otherwise.

| Style key | Game name | What it is | LOD0 tris | LOD1 | LOD2 | AO texture |
|---|---|---|---|---|---|---|
| `van` | Stroudley Hauler | panel van, sliding nearside door, twin back doors | 9,042 | 1,690 | 628 | 1024 x 512 |
| `suv` | Garrow Ridge | five-door SUV | 9,852 | 1,664 | 632 | 1024 x 512 |
| `bus` | Single-deck bus (`TRAFFIC_ONLY`) | 10.8 m low-floor single decker with a saloon | 11,072 | 2,338 | 860 | 2048 x 1024 |

LOD0 counts include the interiors (van 308, suv 378, bus 964). The bus is well under its 16k allowance.

Files: `assets/models/car_<key>.glb`, `car_<key>_lod1.glb`, `car_<key>_lod2.glb`,
`assets/textures/car/car_<key>_ao.png`, previews `tools/blender/previews/car_<key>.png` (same eight views as
batch 1; the "door" view opens the driver's and back doors of the van, the driver's door of the suv, both
leaves of the bus door), `car_<key>_close.png` (nose and tail close up) and the contact sheet
`car_batch2.png`. Rebuild: `blender-launcher.exe --background --python <abs>/tools/blender/car_build2.py
[-- key ... [quick] [sheet]]` (log `tools/blender/car_build2.log`, ends `DONE`; about three minutes for all).

## What is better than batch 1, and how

All of it is new options in `car_common.py` whose defaults leave batch 1 as it was (`DEFAULTS`, "batch 2
options").

- **Lamps, grilles and intakes are set into the body.** They are no longer patches laid on the surface: they
  are cells of the shell itself, pushed in 1.5 to 3.5 cm with dark walls (`recess`, picked by the vehicle's
  `classify` function). The `Lights_*` nodes are those cells.
- **Shaped bumpers.** The nose and tail profiles have ledges and hard corners (a bumper that stands proud, a
  step under the grille, a valance), with an intake and lamp pods set into the bumper face.
- **Creases.** `sharp=30`: two faces more than 30 degrees apart keep their own normals, so bumper ledges,
  bonnet lips, arch lips, the suv's shoulder line and the box edges of the van and bus are crisp; the rows
  named in `soft_rows` (roof edges, the corners of the nose) stay smooth.
- **More rows where the shape turns.** `xrows` adds rows across the nose, tail and roof (19 rows for the van
  and suv, 21 for the bus, against 16), which is what rounds the bus's front in plan (`bow_pow`, `bow_x1`).
- **Pressed panels** on the van (`recess` with the panel's own paint): the sliding door, the quarter panels
  and the back doors.
- **Stronger AO.** 96 samples, 0.9 m reach, baked with face normals, floor 0.22 instead of 0.4 and a 1.35
  gamma, so the sills, arches, bumper ledges and the parts fitted to the body shade it clearly darker.
- **Livery cut into the mesh.** `Part.split()` cuts faces along any line, used for the bus's cream sash.

Still weak, honestly: lamp outlines can only follow the grid, so every lamp is a rectangle or a strip
(the reference bus's lamps are slanted, these are not); lamp faces are flat with no reflector or lens detail;
the suv's nose is blocky at the corners; glass has no thickness; there are no damage meshes.

## Nodes that differ from batch 1

| File | Node | Origin (body space) | Notes |
|---|---|---|---|
| van | `Door_FL`, `Door_FR` | `CarModel.door_hinge()`: (±0.973, 0, 1.707) | cab doors, z 0.722..1.707 as `doors_of()` |
| van | `Door_Slide` | (0.998, 0, 0.66): front lower corner | nearside (+x) sliding door, z -0.62..0.66. Slides back along z (about 1.2 m, after moving out 0.06 m). Not in `doors_of()` |
| van | `Door_BackL`, `Door_BackR` | (±0.778, 0, -2.596): outer edge, on the ground | twin back doors, hinged about Y at their outer edges (the preview opens them 105 degrees: `Door_BackL` -105, `Door_BackR` +105 about Blender Z). Not in `doors_of()` |
| van | no `Boot` | | the back doors replace it |
| suv | as batch 1 | | four doors z -0.339..0.975 and -1.420..-0.459, hinge x 0.922 / 0.929 |
| bus | `Door_FL` | (1.27, 0, 4.85): front edge | front leaf of the door, z 4.175..4.85, hinged at its front edge |
| bus | `Door_FL2` | (1.27, 0, 3.50): back edge | back leaf, z 3.50..4.175, hinged at its back edge (the leaves open away from each other: preview +80 and -80 degrees) |
| bus | `Seat_Cab` | (-0.74, 1.08, 4.2) | empty: hips of the modelled driver's seat (cab on the right) |
| bus | no `Bonnet`, `Boot` | | |

Markers (`Seat_Driver`, `Seat_Passenger`, `Sill_L`, `Sill_R`, `ExhaustTip`) are made from the game's
functions exactly as in batch 1: van seat (∓0.42, 1.29, 0.534), suv (∓0.391, 0.84, -0.249), bus
(∓0.67, 0.9, 1.55). `ExhaustTip` again sits at the end of the modelled pipe, not at
`CarModel.exhaust_points()`: van (-0.70, 0.30, -2.646), suv (-0.63, 0.31, -2.21), bus (-0.97, 0.36, -5.298).

**The bus door is not where `doors_of()` puts it.** The game's bus door is z 1.0..2.1, behind the front
wheel (hinge (1.264, 0, 2.1)). The owner's reference has a two-leaf door in the front overhang, ahead of the
wheel, and the model follows the reference: z 3.50..4.85. `Seat_Driver` / `Seat_Passenger` still mark the
game's point "just inside its door" (z 1.55), which on this model is a seat row over the front wheel. To
use the modelled door, change the bus branch of `doors_of()` to two leaves at these edges (and the bus
branch of `seat_point()` to z about 4.2); the bus is not enterable, so only `CarDoors` is affected.

The body side of the bus is flat at x = ±1.27 for its whole length (no taper at the ends), so the hinges are
at 1.27, not at `_half()`'s 1.177.

## Materials added

| Name | Use |
|---|---|
| `bus_body`, `bus_cream`, `bus_skirt` | the bus's fixed livery: turquoise body, cream screen pillars / front dome / roof pod / sash, navy skirt and bumpers. Each is a base colour factor times `car_bus_ao.png`; do NOT tint them. The bus has no `paint` material at all |
| `display` | the blank destination display over the windscreen (dark, unlit). No name, logo or route text anywhere on the bus |
| `seat_fabric`, `floor_grey`, `pole` | bus saloon: seats, floor, yellow poles (also the gold line over the skirt) |
| `steel` | the van / bus wheel, the suv's roof rails and skid plate |

The suv has black cladding (`trim_black`) on its sills, valances, arch lips and the foot of the doors; that is
part of the body and door meshes, not tintable.

## Wheels

`car_wheels.glb` gains `Wheel_Bus` (880 tris) and `Wheel_Bus_lod1` (180): a bare pressed-steel commercial
wheel with eight hand holes and six studs, material `steel`. Same conventions (unit radius, axle along X,
outer face +X). The other four designs and `BrakeDisc` are unchanged. Previews fit `Wheel_Bus` to the van
and bus and `Wheel_Multi` to the suv. With the game's wheel position (`hw - 0.14`) and tyre width the bus
tyre stands 3 cm outside the body side; the bus's arches have a 3 cm lip to cover it.

## How each differs from its reference sheet

- **van** (sheet: a current German large van): proportions only. A longer, lower bonnet; small upright lamps
  with an amber strip under them instead of the sheet's swept lamps; a slim two-bar grille and no badge
  shape; a narrow rub strip instead of the deep black side band; plain pressed panels; tall three-colour
  lamp strips in the corner posts; six-stud steel wheels with hand holes.
- **suv** (sheet: a current Korean SUV with a full-width patterned grille that hides its lamps, slashed
  flanks and arrow tail lamps): an upright rectangular grille of bright bars with slim lamps at its top
  corners, amber pods in the bumper, plain flanks with one shoulder crease, tall lamp strips up the back
  pillars beside the glass (no light bar), a straight window line with a quarter light, roof rails,
  seven twin-spoke wheels.
- **bus** (the owner's own reference): followed on purpose: flat bowed front with the screen wrapping to
  cream pillars, two-leaf door in the front overhang, long window band on black pillars, roof pod and two
  hatches, lamp strips up the back corners, engine louvres, turquoise / cream / navy livery with the sash
  behind the front wheel and a gold line over the skirt. Not followed: the slanted lamp shapes (rectangles
  here), the slanted end of the window band, the height (the game's 3.02 m roof, pod to 3.19 m).

## Integration notes for batch 2 (not done)

Steps 1 to 11 above apply, with these differences:

1. `van`: `door_mis` is still `[Door_FR, Door_FL]`. `Door_Slide`, `Door_BackL`, `Door_BackR` are extra nodes;
   leave them shut or drive them separately. The load bay has a plain lining so open doors show an inside.
2. `bus`: no `paint` surfaces to tint; skip step 2. Use `[Door_FL, Door_FL2]` only once `doors_of()` knows the
   two leaves (see above); until then leave them shut. Glass on LOD0 should be the transparent material: the
   saloon (seats, poles, cab) is modelled.
3. Lamps are one mesh per `Lights_*` node as in batch 1. The van's side repeaters and the suv's bumper pods
   are in `Lights_Indicator`; the van's high brake lamp is in `Lights_Tail`.
4. LOD1 and LOD2 carry the AO shade of parts that only LOD0 has (roof rails, mirrors), which is faint.
