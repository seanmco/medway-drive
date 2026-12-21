# Former Theatre Royal (1899), High Street, Chatham

- Reference: `docs/gemini/landmarks/theatre_royal_chatham.png` (Gemini). The Gemini image shows a wide front that
  wraps round two street faces. The real theatre has one narrow High Street front, so the model keeps to the mapped
  9.3 m front and puts the plain brick auditorium and fly tower behind it.
- Blender script: `tools/blender/lm_theatre_royal_chatham.py` (log `tools/blender/theatre_royal_chatham.log`)
- Model: `assets/models/theatre_royal_chatham.glb`, 3485 triangles, 13 materials
- Preview: `tools/blender/previews/theatre_royal_chatham.png`

## What is modelled

- **High Street front** (`ch_terracotta` red with `ch_cream` dressings):
  - a cream ground storey with three arched doorways, each with panelled doors, a fanlight, a keystone and a step
  - a first-floor loggia of four arches on columns behind a balustrade, with roundels in the spandrels
  - three second-floor windows in cream surrounds
  - an entablature and cornice
  - balustraded parapets either side of a central attic, which has an oculus, a pediment and finials
  - corner piers with cream quoin bands, topped by two octagonal turrets with lead domes and finials
- **Auditorium**: plain red brick (`ch_brick_red`) with pilasters, a darker brick plinth and eaves band
  (`ch_brick_old`), and two rows of windows. It has a slate gable roof with its ridge running back from the front,
  a ridge cresting and two roof ventilators. A brick gable closes the roof against the back of the front block.
- **Fly tower**: on the wider rear part of the mapped outline. Tall and plain brick, with a brick parapet, a flat roof
  with a low slate ridge, vents, small high windows, a side exit door and a scenery dock door on the rear.

## Placement

The origin is the old box builder's kit centre. Ground height Y0 = 7.4 (mapped ground `_g` 77 = 7.7 m, less 0.3 m so
the walls never float, as in `_theatre_royal`).
Axes: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0. The model is built in world
orientation (the kit u axis (0.258, -0.966) faces the High Street), so it needs no rotation.

```gdscript
out.append(func(): return _blender("theatre_royal_chatham.glb", "Theatre Royal", -564.0, 7.4, 714.3,
		[-572.5, 724.9, -566.1, 701.1, -557.1, 703.5, -559.3, 714.0, -561.2, 720.1, -560.0, 720.4, -561.9, 727.7],
		22.0))
```

- OX, OZ = -564.0, 714.3 ; Y0 = 7.4
- `foot` (game x, z) is the mapped OSM footprint "Theatre Royal" in tile `-1_0` (`_g` 77, `_hw` 101, `_hr` 143).
  The three front corners are squared onto the kit's front line. The mapped points are (-566.2, 701.3),
  (-558.1, 703.4) and (-557.1, 703.3), and the squared points are within 0.25 m of them.
- Roof top (for `top`): 14.6 above Y0 = **22.0** absolute. This is the fly tower's slate ridge, at the mapped
  `_hr` of 14.3 m above the 7.7 m ground.
- Other heights, in absolute game Y:
  - front cornice: 18.7
  - front balustrade: 19.6
  - central pediment apex: 21.45, and its finial about 21.9
  - turret finials: about 21.45
  - auditorium eaves: 17.8, and its ridge 21.15
  - fly tower parapet: 21.3
- The doorway steps stand up to 0.7 m out from the front face (0.15 m high), over the pavement; they have no
  collision.

## SKIP list

First point of the mapped footprint: `Vector2(-572.5, 724.9)`. It is **not** in `LmChatham.SKIP` yet. Add:

```gdscript
	Vector2(-572.5, 724.9),    # Theatre Royal (Blender model)
```

## Builder lines to replace when wiring the model in

- In `factories("-1_0")` (scripts/lm_chatham.gd line 185): replace `out.append(func(): return _theatre_royal())`
  with the `_blender(...)` line above.
- The whole `static func _theatre_royal() -> Node3D:` function (lines 533-567, with its doc comment) becomes unused
  and can be deleted.

## Materials used

- Game texture keys:
  - `ch_terracotta` and `ch_cream` are in `LmChatham.TEX` but not in `kit.GAME_TEX`, so the preview shows them flat.
  - `ch_brick_red`, `ch_brick_old` and `ch_slate`.
- `glass`.
- Plain colours:
  - `#efe9da` window frames
  - `#3d2620` doors
  - `#24120e` door meeting line
  - `#4b3a33` scenery dock door
  - `#1d1b1b` arch recesses and finials
  - `#6c727a` lead turret domes and roof ventilators
  - `#4a4d52` flat roofs
