# Former Chatham Town Hall (Brook Theatre), The Brook, Chatham

- Reference: `docs/gemini/landmarks/chatham_town_hall.png` (Gemini). The Gemini image shows red-brick infill
  panels; the real 1900 building is Bath stone all over, so the model is stone throughout.
- Blender script: `tools/blender/lm_chatham_town_hall.py` (log `tools/blender/chatham_town_hall.log`)
- Model: `assets/models/chatham_town_hall.glb`, 7750 triangles, 12 materials
- Preview: `tools/blender/previews/chatham_town_hall.png`

## Placement

Origin OX, OZ = -287.2, 535.4 (the centre the old box builder `_town_hall` used), ground height Y0 = 4.9
(mapped ground 5.2 m; the walls start 0.3 m lower so they never float).
Axes: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0. The model is built in world
orientation, so no rotation is needed.

```gdscript
out.append(func(): return _blender("chatham_town_hall.glb", "Brook Theatre", -287.2, 4.9, 535.4,
		[-281.7, 513.1, -289.8, 517.9, -303.5, 535.7, -303.8, 539.4, -292.8, 557.5, -276.7, 548.0, -264.9, 540.9],
		17.85))
```

- `foot` (game x, z): the mapped OSM footprint "Former Town Hall and Medway Arts Centre" in tile `-1_0`
  (`_g` 52, `_hw` 115, `_hr` 180).
- Wall collision top: 17.85 (Y0 + 12.95, top of the balustrade/parapet).
- Heights (game Y): main cornice 16.7, parapet 17.85, slate mansard top 21.1, roof cupola top about 25.6,
  clock-tower shaft top 28.9, lantern dome finial 39.3.
- The clock tower stands at kit (u, v) = (1.8, -13.3), i.e. game (-299.5, 540.7), as in the old builder.

## SKIP list

First point of the mapped footprint: `Vector2(-281.7, 513.1)`. It is already in `LmChatham.SKIP`
("Former Town Hall (Brook Theatre)"), so nothing new is needed there.

## Builder lines to remove when wiring the model in

- In `factories("-1_0")`: replace `out.append(func(): return _town_hall())` with the `_blender(...)` line above.
- The whole `static func _town_hall() -> Node3D:` function (and its doc comment) in `scripts/lm_chatham.gd`
  becomes unused and can be deleted.

## Materials used

`ch_ashlar` (walls), `ch_ashlar_lt` (dressings, columns, balustrades), `ch_ashlar_base` (rusticated ground
storey), `ch_slate`, `glass`, and plain colours `#e6e0cf` (window frames), `#7a7364` (rustication joints),
`#6fa08f` (copper domes), `#5a1e22` (doors), `#2a2826` (lantern interiors, clock hands, finials),
`#3a3632` / `#f1ead2` (clock dial ring and face). `ch_ashlar` and `ch_ashlar_base` are keys in the game's
`LmChatham.TEX` table (not in kit.GAME_TEX, so the Blender preview shows them flat).
