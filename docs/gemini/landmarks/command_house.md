# The Command House (Gun Wharf, Chatham) - Blender model

- Reference: `docs/gemini/landmarks/command_house.png` (Gemini). The render shows a three-storey centre block with
  a parapet; the mapped heights (walls 6.1 m, roof 11.4 m above ground) only leave room for two storeys over a raised
  basement plus a hipped roof, so the model keeps the render's look but at the real building's height.
- Script: `tools/blender/lm_command_house.py` (log `tools/blender/command_house.log`; set env `CH_BACK=1` to render
  the preview from the back instead)
- Model: `assets/models/command_house.glb` - 2920 triangles, 2930 vertices, 15 materials
- Preview: `tools/blender/previews/command_house.png`

## What is modelled

Old red brick (`ch_brick_old`) throughout on a stone plinth (`ch_greystone`). Centre block 14 m wide: two storeys of
five bays of six-over-six white sashes with stone sills and rubbed-brick flat arches, basement lights, stone string
course, white cornice, redder brick corner pilasters (`ch_brick_red`), and a tall hipped clay-tile roof (`ch_tile`)
up to the mapped roof height with three attic dormers on the river slope and two tall end stacks with pots.
Lower two-storey hipped wings either side (one stack each), a flat-roofed back range with a brick parapet and stone
coping on the slanting rear part of the footprint. White pedimented doorcase with fanlight up three stone steps with
iron hand rails; paved river terrace (4 m deep, in front of the footprint) with a low coped brick wall, gate piers,
pub benches; a hanging pub sign on an iron bracket at the corner of the north-west wing.

## Placement

Origin = the old box builder's kit centre; Y0 = mapped ground 4.3 m less 0.3 m (as the builder). The model is built
in world orientation (no rotation needed). Axes: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.

```gdscript
LmChatham._blender("command_house.glb", "The Command House", -434.9, 4.0, 308.4, [-440.8, 293.7, -430.9, 313.7, -428.0, 311.9, -420.6, 315.9, -419.5, 317.6, -436.4, 326.9, -450.6, 298.5], 15.7)
```

- OX, OZ = -434.9, 308.4 ; Y0 = 4.0
- foot (game x, z, wall collision) = the mapped OSM footprint "The Command House" in tile `-1_0`
  (`_g` 43, `_hw` 61, `_hr` 114): `[-440.8, 293.7, -430.9, 313.7, -428.0, 311.9, -420.6, 315.9, -419.5, 317.6, -436.4, 326.9, -450.6, 298.5]`
- roof top = 11.7 m above Y0 = 15.7 absolute (mapped _hr 11.4 m above the 4.3 m ground). Centre eaves 8.2 above Y0,
  wing eaves 6.0, wing roofs 8.5, back range walls 7.9 (parapet 8.3); chimney pots reach 14.25 above Y0 (18.25 absolute).
- The front (river side, the footprint's west edge F-G) faces game direction (-0.894, 0.447). The terrace and steps
  stand up to 4.0 m out from that wall (terrace top 0.8 above Y0; the game's LIDAR ground under it is 0.4-0.7 above
  Y0, so it stands 0.1-0.4 m proud; its slab goes down to 0.5 m below Y0). The terrace has no collision (the wall
  collision is the footprint only).
- The site is built into a slope: the game ground (data/terrain) is about 0.4 above Y0 at the front wall, about 3 m
  at the centre block's back wall and 4.6-5.8 m along the back range's outer walls. The script samples that ground:
  back and end windows whose sill the ground would bury are left out (the ground-floor row on the centre block's and
  the north-west wing's back), and the back range's windows and door are set from the ground outside them. The lower
  parts of the back walls are meant to be under the hillside.

## SKIP

First point of the mapped footprint: `Vector2(-440.8, 293.7)` - already in `LmChatham.SKIP` ("The Command House"), keep it.

## Wiring it in (scripts/lm_chatham.gd)

- In `factories()`, case `"-1_0"` (line 182): replace `out.append(func(): return _command_house())` with
  `out.append(func(): return _blender("command_house.glb", "The Command House", -434.9, 4.0, 308.4, [-440.8, 293.7, -430.9, 313.7, -428.0, 311.9, -420.6, 315.9, -419.5, 317.6, -436.4, 326.9, -450.6, 298.5], 15.7))`
- Remove the box builder `static func _command_house()` (lines 438-484: doc comment and function body).

## Materials used

`ch_brick_old`, `ch_brick_red`, `ch_greystone`, `ch_tile`, `ch_paving`, and plain colours `#f2efe6` (sashes,
cornice, doorcase), `#1b2228` (glass), `#a4503a` (rubbed-brick arches), `#24302a` (doors), `#1e1f21` (iron),
`#5b6066` (lead flat), `#a5512f` (chimney pots), `#4a3a2a` (benches), `#1f3a2c` / `#c9a54a` (pub sign).
`ch_paving` is in `LmChatham.TEX` (and kit.GAME_TEX); all other keys are in both tables.
