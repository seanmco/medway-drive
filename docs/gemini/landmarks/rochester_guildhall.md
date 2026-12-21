# Rochester Guildhall (Guildhall Museum, High Street, Rochester): Blender model

- Reference image: `docs/gemini/landmarks/rochester_guildhall.png` (Gemini). Used for the level of detail and look only.
  The massing follows the mapped OSM footprint "Guildhall Museum" (tile `-2_-1`). That footprint covers three parts:
  1. the recessed 1687 Guildhall front, 14.9 m wide;
  2. a lower wing on the left that comes 3.7 m forward;
  3. a narrow building on the right that stands on the street line, 5.1 m in front of the Guildhall face.
- Script: `tools/blender/lm_rochester_guildhall.py` (log `tools/blender/rochester_guildhall.log`)
- Model: `assets/models/rochester_guildhall.glb` (7792 triangles, 16 materials)
- Preview: `tools/blender/previews/rochester_guildhall.png`

## What is modelled

- **Guildhall:**
  - Open arcade of paired white Tuscan columns, with a second row behind and a paved floor. Its back wall has a door and two windows.
  - White entablature.
  - Dark red-brown brick first floor: four tall sashes with keystones and stone aprons, rusticated stone quoins and a central cartouche.
  - White modillion cornice.
  - Segmental pediment with a pale blue tympanum, white moulding and the arms (white cartouche, gilded shield).
  - Hipped tile roof with three dormers on each side slope.
  - Lead-clad cupola: square base, white lantern, lead dome and gilded ball. It carries the gilded ship weather vane, whose hull is about 20.7 m above Y0 (the same height as the old vane, 27.5 m absolute). The cupola sits on the ridge, 9 m behind the front.
  - Tall windows on the back wall and on the right side above a low rear annex, which has a flat lead roof.
- **Left wing:**
  - Two storeys in red brick with brick quoins, a stone string course and a white eaves cornice.
  - Hipped tile roof with a front dormer and a chimney.
  - Sashes on the front and on the exposed west side, which faces the gap before Café Nucleus.
- **Right street building:**
  - Three storeys in red brick with a white cornice and a slate hipped roof.
  - Door, shop window and fascia on the ground floor, four sashes above, and two windows in the side wall that faces the arcade.

## Placement

- Origin OX, OZ = -1880.0, -100.0. Ground Y0 = 6.8 (tile `_g` 68; the old `_guildhall_front` kit also used 6.8). Walls go down to 0.6 m below Y0.
- Heights above Y0:
  - arcade soffit 4.2
  - Guildhall cornice top 11.3 (tile `_hw` 113)
  - main ridge 15.7 (tile `_hr` 161)
  - cupola dome top about 19.7
  - ship vane top about 22.4
  - wing eaves 8.4, wing ridge about 11.4
  - right building parapet 10.2, its ridge about 12.1
- The front axis runs along (0.5026, 0.8645) in game x, z. Inward from the front is (0.8645, -0.5026), so the front faces the High Street to the west-south-west.
- Materials: ch_brick_old (Guildhall), ch_brick_red (wing, right building), ch_tile, ch_slate, ch_ashlar_lt, ch_paving, glass, #ecebe4 (white paint), #a9c4d6 (tympanum), #c9a227 (gilding), #4a4f55 (lead), #2b2622, #3a2a1e, #3e4247, #8e4632, #a85c3e.

```gdscript
LmChatham._blender("rochester_guildhall.glb", "Rochester Guildhall", -1880.0, 6.8, -100.0,
	[-1870.1, -92.5, -1868.0, -88.8, -1882.1, -81.9, -1884.0, -85.2, -1879.6, -87.8, -1887.1, -100.7,
	 -1890.5, -99.1, -1893.7, -104.6, -1871.9, -117.8, -1868.3, -112.6, -1871.7, -110.4, -1870.0, -108.2,
	 -1868.1, -109.4, -1859.3, -95.1, -1860.5, -94.4, -1862.2, -97.2],
	18.1)
```

- foot (game x, z): the mapped footprint, 16 points, exactly as in `data/tiles/t_-2_-1.json`.
- The model's walls fill the outline's 2.1 x 2.5 m back-left notch (between (-1871.7, -110.4), (-1870.0, -108.2) and (-1868.1, -109.4); an open yard with no other mapped building) so the rectangular hipped roof does not overhang open air. Collision still follows the mapped outline, so that notch has no collision wall.
- top (absolute, for the collision walls): 18.1. That is Y0 + 11.3, the Guildhall cornice. Use 22.5 instead if the collision should reach the main ridge.

## Wiring in

Changes to `scripts/lm_rochester.gd`:

- Add to `SKIP`: `Vector2(-1870.1, -92.5),    # Rochester Guildhall (Guildhall Museum)`. This is the first point of the mapped footprint.
- In `factories`, case `"-2_-1"`:
  - Remove `out.append(func(): return _guildhall_ship())` and `out.append(func(): return _guildhall_front())`.
  - Add `out.append(func(): return LmChatham._blender(...))` with the call above.
- Remove `_guildhall_ship()` and its doc comment (lines 764-778). The model has its own vane.
- Remove `_guildhall_front()` (lines 1230-1265) and its doc comment (lines 1142-1144). That comment currently sits above `_corn_exchange`, so keep the Corn Exchange comment from line 1145 on.
- `rx_sky` (line 99) and `rx_gbrick` (line 110) are then used only by Restoration House (`rx_gbrick`) or not at all (`rx_sky`). They can stay.

Change to `scripts/landmarks.gd`:

- Remove the `"Guildhall Museum":` case in `_details` (lines 477-484, the old box cupola). This is tidying only: checked in `tile_builder.gd` (~line 2009) that `LandmarkSets.skipped(p[0])` runs before the `Landmarks.SITES` lookup and `continue`s, so a skipped footprint never becomes a "Guildhall Museum" site and `_details` never runs for it.
- Side effect of the SKIP: the same `continue` also drops the "Guildhall Museum" named sign (`named_shops`) that the site path added. Add a sign separately if it is wanted.
