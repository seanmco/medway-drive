# Car bodies, set E: hatch, civic and golf rebuilt

Replaces the batch 1 models of `hatch`, `civic` and `golf` under the same file names. Everything in
`docs/CAR_BODIES.md` (space, axes, nodes, markers, materials, LOD files, AO texture) still holds; this file lists
only what changed. Built by `tools/blender/car_build_e.py` with `car_common_e.py`.

| Style key | LOD0 tris (was) | LOD1 (was) | LOD2 (was) |
|---|---|---|---|
| `hatch` | 11,650 (6,506) | 1,738 (1,410) | 766 (492) |
| `civic` | 11,992 (7,052) | 1,592 (1,488) | 652 (528) |
| `golf` | 11,780 (6,904) | 1,426 (1,370) | 676 (474) |

Rebuild: `blender-launcher.exe --background --python <abs>/tools/blender/car_build_e.py [-- key ... [quick] [sheet]]`,
log `tools/blender/car_build_e.log`, ends `DONE`. `quick` renders a few previews to `%TEMP%/md_car_e` and writes
nothing to the project except the log. After an export the log prints a `CHECK` of each .glb against the batch 1 file, if
the batch 1 files are still in the folder named by `MD_CAR_OLD` (default: a scratch folder that may be gone).

**Do not run `car_build.py` without naming keys: it would put the batch 1 versions of these three cars back.**

## Checked against the batch 1 files

- LOD0: same node names, same material names, same image path on all three cars.
- Door edges, door hinges, bonnet and boot hinges, seat and sill markers: the same to 1.5 mm.
- Moved: `ExhaustTip` by up to 8 mm; `Plate_F` down 18 to 21 mm on hatch and golf (12 mm forward on hatch), up 7 mm on civic;
  `Plate_R` 12 to 32 mm further forward (into the body).
- Overall size: width over the mirrors within 2 mm a side, nose and tail within 15 mm.
- The highest point is now an aerial: hatch 1.618 m, golf 1.576 m (was 1.551), civic a fin at 1.449 m. The roofs
  are where they were (hatch 1.433, civic 1.412, golf 1.483 m, was 1.481). The lowest point is now the mud flaps, 0.125 m. Take
  a collision box from the game's numbers, not from the mesh bounds.
- LOD1 and LOD2: the hatch now also uses `light_rev` (and `light_ind` at LOD2), the civic `light_rev` at LOD1. So
  surface counts and order differ from batch 1: find surfaces by material name.

## What is new on each car

- **hatch**: same small upright lamps, slim slot and tall pillar lamps. The lamps sit in dark wells behind a bright sloping
  frame with a fluted lens; a bumper ledge, a wide slatted intake, black corner strips in line with the door strip.
- **civic**: same slim lamps joined by a black bar, low intake with corner pods and full-width tail bar. The bar is one
  recess with two small projectors, a fluted lens and an amber end each side; round fog lamps in the pods (material `light_head`,
  so they light with the headlamps); a dark rear valance.
- **golf**: same black panel with two round lamps a side and bright bars, black bumpers and upright tail stacks. Roof edge, wing
  edge and waist crease are now hard lines, the corners of nose and tail are 4.5 cm instead of 15 to 20 cm round, black
  rain gutters, a bright line along bumpers and door strip.
- All: shaped front seats, rear bench with head rests, dashboard with dials, centre stack and vents, three-spoke wheel, pedals,
  door cards, parcel shelf, luggage bay, engine tray, inner skins on bonnet and tailgate, pull handles, new mirrors, side
  repeaters, mud flaps, fuel flap on +X.
- The A-pillar foot: the crease along the side now runs level over the front arch instead of being pushed up by it,
  and faces more than 30 degrees apart (golf 22) no longer share normals, so the kink is gone.
- AO: 128 samples, 0.9 m reach, floor 0.22.

## car_common_e.py

It starts from `car_common_c.py` (itself a copy of `car_common.py`), because set C's nose and tail "sheets", pads and
cabin were what these cars needed. Added: `hard_rows` (rows that are always a crease), `lodrows`, class `CarE` (`slab`, `rect_lamp`,
`round_lamp`, `loft`, `lining`, `mirrors3`, `rear_cabin`). Fixed: a sheet recess shared by two nodes (the civic's
tail bar, on `Boot` and `Body`) mixed up their vertices and drew a stray strip through the cabin. `car_common_c.py` has the
same fault but it only shows if a car gives one recess group to two nodes.

- Rear wheel wells kept clear (added in checking): the cabin floor, back wall, side trim, rear door cards, the strip behind the rear door's
  bottom edge, the rear bench and the inner wheel housing used to stand in the wheel's space, showing as black flaps in the arch. The housing is now a drum
  round the outside of the liner.

## Known weaknesses

- The lamps and rear plate are fixed nodes, as before: with the `Boot` open they stay where they are. This shows most on
  the civic, whose tail bar crosses the opening.
- Bonnet opened in the preview at -48 degrees about X (Blender), tailgate +62. The engine bay is an empty black tray with the tops of
  the arches showing through it.
- LOD1 and LOD2 carry faint shadows of handles and repeaters that only LOD0 has. The civic's LOD2 nose shows smudges from the
  intake and pods.
- The end rings and the nose and tail panels do not share points; filler triangles close gaps of up to 5 cm at LOD2 and 3 cm at LOD0.
- Bumper strips stop short at the nose corners, so there is a small break between the front and side pieces.
- Glass has no thickness; there are no damage meshes.
