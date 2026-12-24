# Car bodies, set f: fiesta, wedge and gt rebuilt

Rebuilds of three batch 1 bodies. Same file names, nodes, hinges, markers, axes and door edges as `docs/CAR_BODIES.md`;
only the modelling, and these notes, are new. Not imported into Godot or tried in the game yet.

| Key | LOD0 tris (batch 1) | LOD1 | LOD2 | Interior |
|---|---|---|---|---|
| `fiesta` | 11,962 (6,380) | 1,748 (1,388) | 494 (528) | 1,892 (410) |
| `wedge` | 11,042 (6,982) | 1,807 (1,468) | 627 (582) | 1,600 (310) |
| `gt` | 11,995 (6,800) | 2,078 (1,542) | 588 (552) | 1,864 (354) |

## Files

- Replaced: `assets/models/car_<key>.glb`, `_lod1.glb`, `_lod2.glb`, `assets/textures/car/car_<key>_ao.png`,
  `tools/blender/previews/car_<key>.png`.
- New: `tools/blender/car_common_f.py`, `car_build_f.py`, `car_build_f.log`; previews `car_<key>_detail.png`,
  `car_set_f.png` (batch 1 left, rebuild right, front then rear); `previews/car_batch1_old/` (batch 1 renders it uses).
- Rebuild: `blender-launcher.exe --background --python <abs>/tools/blender/car_build_f.py [-- key ... [quick] [sheet]]`
- **Do not run `car_build.py` for these three keys (or with no keys): it writes the batch 1 bodies back over these.**

## What changed

- Lamps are set into pockets cut in the shell: a bright reflector bowl with a domed lens (head), stepped lenses (rest).
- Bumpers have ledges, deep mouths with bars or fins, a splitter and a rear valance or diffuser.
- fiesta: no amber blades on the wings; the indicator is in the outer end of the lamp. Fog lamps, fuel flap, stub aerial.
- wedge: flat bonnet between folded, flat-topped wings; one hard fold along the side; the door is hollowed towards a
  bladed intake; four clean six-sided tail lamps (they were round; round pairs on a red mid-engined car read as a real make); slatted engine cover. Batch 1's arch liners came through the wings; fixed.
- gt: waist drawn in, broader hips, bonnet bulge between two sharp lines, one line over the rear wheel, full diffuser.
- Shut lines are closed behind, so no daylight shows through. AO is darker (96 samples, 0.8 m, floor 0.22).

## For the integrator

- Compared node by node with the batch 1 files: every node is present and in the same place except the number plates,
  which follow the new bumpers (`Plate_F` up to 5 mm, `Plate_R` 10 to 26 mm).
- LOD0 material names are unchanged. The far models differ: fiesta LOD1 gains `light_tail` and `light_rev`, gt LOD1
  gains `light_rev`; fiesta LOD2 gains `light_tail` and loses `light_ind`; wedge LOD2 loses `light_rev`.
  Look surfaces up by material name.
- `Lights_Head` now has `chrome` and `trim_black` surfaces too, and includes the fiesta's fog lamps. The fiesta's two low
  rear bumper lamps are in `Lights_Tail`. Override by material, not by whole node.
- Mirrors are a little wider (fiesta 1.046 from the centre line, was 1.010; gt 1.149, was 1.128; wedge 1.182, was 1.175).
  The fiesta's aerial reaches 1.535 m, over the 1.48 m roof. The body sides stay within `hw`.
- On the wedge the seat cushions sit about 4 cm higher than the marker implies, to clear the floor.

## Weak points

- No clear outer cover over the lamps, so no new material was needed; close up the lens is a plain bright block.
- The fiesta's flanks are still plain, and its lower corners are faceted.
- The gt's side line is faint in dark paint; its wheel arches show their segments close up.
- The recesses themselves are not in the AO bake. LOD2 lamps are single flat patches.
- The wedge reads as a generic 1980s mid-engined wedge. No single car was copied, but it is the one to look at twice.
- The tools started from a snapshot of `car_common_a.py` (itself a copy of `car_common.py`), so the two overlap.

## Fixed in checking

- wedge: the engine cover's slats had their sides turned upwards and stood 2 cm proud; they are now flush, with dark gaps.
- gt: the bumper shut lines let daylight through at the corners; a dark strip now closes them.
- All three: the front splitter ran on through the wheel arch and left a black stub on each front sill; it now stops at the bumper.
- gt: trimmed under 12,000 triangles (two fewer mouth fins, a coarser splitter).
- All three: the cabin's side walls (and the rear seats of the fiesta and gt) stood inside the rear wheel arches, as in batch 1; the cabin now narrows there and the seats sit closer together.
