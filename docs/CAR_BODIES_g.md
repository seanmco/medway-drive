# Car bodies, set g: bus and suv improved

Replaces the batch 2 `bus` and `suv` of `docs/CAR_BODIES.md` (same files, same names). Everything the game relies on
in that document still holds: space, axes, doors, hinge origins, node names, markers, material names, LOD files, AO texture names.

| Style | LOD0 tris (was) | LOD1 (was) | LOD2 (was) | AO |
|---|---|---|---|---|
| `bus` | 9,208 (11,072) | 2,449 (2,338) | 1,287 (860) | 2048 x 1024 |
| `suv` | 9,789 (9,852) | 2,231 (1,664) | 1,050 (632) | 1024 x 512 |

Build: `blender-launcher.exe --background --python <abs>/tools/blender/car_build_g.py [-- bus suv quick sheet]`, log
`tools/blender/car_build_g.log`, ends `DONE`. `car_common_g.py` is this set's copy of `car_common.py`; the outline cutter in
it was written for set b and copied. `car_build_g.py` also imports `car_build.py` (tile) and `car_build2.py` (specs, saloon).
**Running `car_build2.py` for bus or suv puts the old bodies back.**
Previews: `tools/blender/previews/car_bus.png`, `car_suv.png`, `car_*_close.png`, `car_set_g.png` (old left, new right in each pair).

## What changed

- **Cutter** (`CarG.cut`): any outline, seen from any direction, is cut into the finished shell and sunk or raised. A view
  from the corner gives lamps that slant and wrap. LOD1 and LOD2 are recoloured along the same outline, not sunk.
- **Fragment merge** (`CarG.merge`): coplanar pieces left by the cuts are joined, only where the AO coordinates run straight on.
- **bus**: slanted headlamp pockets round the front corners (three round lamps, bright strip over the top and round the
  inner point, amber strip on the wing); round fog lamps; rounded screen in a black surround that dips in the middle;
  cream pillars from the roof edge sweeping in over the lamps, turquoise dome between them; tall slanted tail lamps round the corners (red strip, amber and white
  blocks); shaped back window and vents; window band cut off on the slant with a pane that follows it; dark vents on the
  roof pod. Livery colours and sash as before, but nose and tail are now turquoise to the foot with a navy centre panel, as
  in the owner's image, and the gold line no longer crosses the door. No name, logo or route.
- **suv**: nose and tail rounder in plan, shoulder inset faded out at the ends (it made the folded corner); lamps cut as one
  outline from the grille onto the wing (two round lamps, bright strip, amber end), so the notch is gone; black bumper
  bars wrapped round nose and tail with round fog and reversing lamps; plain slot grille, three bars, no bright frame.

## For the integrator

- The suv's front indicators moved from the bumper to the outer end of the headlamps. The bus's are the amber strips.
- `Lights_Head` includes the fog lamps on both, so they light with the headlamps.
- New lamp materials on LODs: `light_head`, `light_tail` on bus LOD2, `light_tail` on suv LOD2, `light_head`, `light_rev`
  on bus LOD1, `light_rev` on suv LOD1. Bus LOD2 has no `display` surface any more. Find surfaces by name.
- LOD0 `Body` also carries small `light_*` surfaces (the sides of the raised lenses): override lamp materials by surface name on `Body`
  as well as on the `Lights_*` nodes, or those thin edges stay unlit.
- Plate origins moved by about 1 cm at most. Markers did not move.
- Both AO textures changed: reimport them with the glbs.
- The bus door is still where the model has it, not where `doors_of()` puts it (see CAR_BODIES.md).

## Still weak

- Lamp faces are plain domes and strips, with no reflector pattern.
- The suv's corner is still a fairly tight turn, its bumper bar meets the valance in a visible step near the corner, and its
  tail lamps keep the batch 2 shape.
- The bus's front corner is a tight edge, not a broad curve.
- Bus LOD2 shows a faint shut line along the roof edge (the AO texture is shared with LOD0). Wheel arches on LOD2 are angular.
- No damage meshes.