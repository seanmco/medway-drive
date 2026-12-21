# Eastgate House (Blender model)

- Reference: docs/gemini/landmarks/eastgate_house.png (Gemini). Proportions, bays and placement follow the
  mapped footprint and the existing hand-built house in scripts/lm_rochester.gd `eastgate_house()`.
- Script: tools/blender/lm_eastgate_house.py (run headless with blender-launcher.exe --background --python)
- Model: assets/models/eastgate_house.glb (5348 triangles, 11 materials)
- Preview: tools/blender/previews/eastgate_house.png

## What is modelled

Red brick (ch_brick_red) house on the mapped outline under three tiled (ch_tile) ranges with ridges along the
High Street; two jettied timber-framed gabled bays to the street (black timber, white render ch_render,
oriels, bargeboards, pendants), stone plinth and sills (ch_ashlar_lt); white rendered gables with
bargeboards to the north and to the back; on the garden (south) side the brick chimney gable with its stack,
the octagonal four-stage stair turret with a gabled cap, the three-storey glazed octagonal bay with a tiled
cap, the porch with a hipped roof and pedimented stone doorway, and the back bay with a lean-to; rubble stone
(ch_rag), long window band and render on the rear range; four tall stacks with pots; garden railings, gate
with overthrow and lamp along the High Street south of the house. Leaded lights are "#1b2228", timber
"#1d1b19", pots "#9a4b2e", ironwork "#151515".

## Placement

Origin OX = -1656.83, OZ = 310.94 (the old kit centre), ground Y0 = 5.35 (mapped ground 5.4 m; walls go
0.6 m below Y0). The house frame: +u = game (0.475, 0.88) along the street to the south, +v = game
(-0.88, 0.475) out to the street; the model already carries that rotation, so no extra rotation in Godot.

Roof top (main ridge) = Y0 + 11.5 = 16.85 (chimneys reach Y0 + 13.4 = 18.75).

```gdscript
LmChatham._blender("eastgate_house.glb", "Eastgate House", -1656.83, 5.35, 310.94,
	[-1656.8, 302.7, -1658.8, 303.9, -1660.2, 304.7, -1653.5, 317.1, -1653.2, 317.0, -1652.2, 316.5,
	 -1650.8, 316.7, -1649.4, 315.9, -1649.1, 314.9, -1648.2, 314.5, -1647.4, 314.8, -1645.8, 314.0,
	 -1645.8, 313.3, -1644.9, 312.8, -1644.3, 314.1, -1641.7, 312.9, -1642.4, 311.6, -1640.7, 310.7,
	 -1639.6, 311.2, -1638.1, 310.5, -1637.9, 309.2, -1636.0, 308.4, -1640.3, 299.3, -1645.0, 301.5,
	 -1647.0, 297.7], 16.85)
```

## SKIP

First point of the mapped footprint (OSM "Eastgate House", data/tiles/t_-2_0.json): `Vector2(-1656.8, 302.7)`.
It is ALREADY in `LmRochester.SKIP` (# Eastgate House), so nothing to add.

## Wiring it in / lines to remove

- scripts/landmarks.gd `eastgate()` (lines 609-611): replace `return LmRochester.eastgate_house()` with the
  `LmChatham._blender(...)` call above.
- scripts/lm_rochester.gd: remove `eastgate_house()` (lines 977-1112) and its helpers `_lwin` (901-909),
  `_lwin_u` (912-920), `_eg_stack` (923-929) and `_eg_bay` (932-974). KEEP `_bar_v` (893-898): the Dickens
  Chalet builder still uses it. The `eg_*` material entries (lines ~102-117) can stay or go; check that the
  chalet does not use them before deleting.
- The railings/gate south of the house (formerly lines 1099-1111) are part of the model now.
