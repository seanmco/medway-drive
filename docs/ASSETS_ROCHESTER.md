# Rochester historic kit and the parish church (Blender, 20 Dec 2026)

Script: `tools/blender/rochester.py` (helpers from `tools/blender/kit.py`, not changed).
Build all: `blender-launcher.exe --background --python <abs>/tools/blender/rochester.py`
Build some: append `-- gatehouse parish_church` (function names). Log: `tools/blender/rochester.log` ends with `DONE`
(a partial build rewrites the log with only the models it built). Each log line gives verts, tris, materials and the
bounding box in game axes.
Output: `assets/models/<name>.glb`, previews in `tools/blender/previews/<name>.png`.

All designs are original. They are in the spirit of the old city (jettied timber houses, a Georgian building
with a bracket clock, precinct gates, Kentish ragstone churches) but copy no real building's elevation.

## Conventions

- Metres. Blender x = game x, Blender -y = game +z, z = height (the glTF export turns it Y-up).
- **Front faces game +Z** (Blender -y). The building body lies behind the front line, at local **z < 0**; jetties,
  steps, the clock and shopfronts reach forward into z > 0.
- Origin: ground level, centred in x on the front wall line (houses, Georgian building, gatehouse); shopfronts have
  their back at local z = 0; the church and lychgate are centred on their plan (see the table). Walls go 0.4 to
  0.6 m below y = 0 to hide sloping ground.
- Materials are game keys, resolved by `LmChatham._blender` / `LmChatham._m`: `ch_*` textures (all in
  `LmChatham.TEX`), `#rrggbb` flat colours, `#1b2228` (mapped to the reflective `glass` by
  `LmChatham.BLENDER_MATS`), and `tint_door` (doors; `#24508f` through `BLENDER_MATS`).
- No model uses `tint_wall`. In game `tint_wall` is the stock-brick garden wall (`BLENDER_MATS` maps it to
  `ch_stock_g`, and HouseKit's `shaders/tinted.gdshader` draws it as brick). Shopfront joinery is a flat colour
  per model instead (see Shopfronts).
- Do not draw these models through HouseKit's tint shader: its door part picks a different colour for every
  vertex with local x < 0, which would split the centred doors of `shopfront_a`, `shopfront_c` and the Georgian
  building in two colours. Use `LmChatham._blender` (flat `tint_door`) or override the surface yourself.

## Models

Bounding boxes are in game axes after import (x, z, height y), from `rochester.log`.

| Model | Bounding box x / z / y (m) | Tris | Notes |
|---|---|---|---|
| `timber_jettied_house` | -3.48..3.48 / -8.30..1.11 / -0.40..10.37 | 1460 | 6 m wide, 8 m deep main block; upper floor jettied 0.55 m and gable a further 0.2 m; ridge 10 m. Black oak frame (`#1e1c1a`) on white limewash (`ch_render`), steep `ch_tile` roof with its gable to the street, brick plinth and chimney (`ch_brick_old`), door `tint_door` on the right, wide window on the left. Side walls are plain so it can stand in a row or alone. |
| `timber_jettied_house_m` | same | 1460 | Mirror image (door on the left, chimney on the left). Alternate the two along a street. |
| `georgian_clock_building` | -6.25..6.25 / -11.06..2.96 / -0.40..13.10 | 2725 | 12 by 11 m, three bays. Rusticated ashlar ground floor (`ch_ashlar_lt`) with three round arches (glazed side bays, centre door `tint_door`), red brick first floor (`ch_brick_red`), stone quoins, modillion cornice, parapet with central pediment, hipped `ch_slate` roof. Double-faced clock on a scrolled iron bracket at x = -2, dial centre 7.2 m up, case bottom about 6.0 m; the clock reaches 2.96 m in front of the wall. |
| `gatehouse` | -5.25..5.65 / -8.65..0.36 / -0.60..12.35 | 3530 | 10 by 8 m ragstone (`ch_rag`) precinct gate with freestone (`ch_greystone`) dressings. Carriage passage 3.5 m wide (3.2 m clear between the folded-back gates), 4.75 m to the crown, running along local z through x = 0; setts (`ch_paving`) 2 cm proud of y = 0. Stair turret at the back right corner (x 2.85..5.65, z -8.65..-5.95). |
| `shopfront_a` | -2.65..2.65 / -0.01..1.20 / 0.00..3.93 | 684 | Victorian: central recessed door between two display windows. Joinery `#2f4a3a` (deep green). The hanging-sign bracket reaches z = 1.2. |
| `shopfront_b` | -2.65..2.65 / -0.01..0.54 / 0.00..3.93 | 704 | Late Victorian: one wide window with arched glazing heads, recessed door on the right, blind box (`#2f4a3a`), dark cornice. Joinery `#22304a` (navy). |
| `shopfront_c` | -2.65..2.65 / 0.00..0.60 / -0.05..3.93 | 1276 | Georgian style: two canted bow windows, six-panel door under a fanlight, stone step. Joinery `#5c2126` (oxblood). |
| `parish_church` | -17.42..17.42 / -5.22..8.29 / -0.60..20.00 | 5137 | Kentish ragstone church, 34.84 m long. **Long axis on x, west tower at -x, chancel at +x, south porch toward +z.** Centred in x on its full length; z = 0 is the nave's centre line (main walls z -4.3..4.3; the porch reaches z = 8.29). Nave 18.5 by 8.6 (walls 6.4, ridge 11.8), chancel 9 by 6.6, west tower 17.2 m to the corbel table, 20.0 to the vane. |
| `lychgate` | -2.32..2.32 / -1.78..1.78 / -0.40..4.77 | 800 | Oak (`#6b5a45`) frame on low ragstone walls with benches, steep tiled roof. The path runs along z; the gates are on the -z side (face them toward the church), the open side +z toward the road. |

## Integration

No GDScript, no input actions, no `--test` flags. The `.glb` files need the integration agent's `--import`
pass before `load()` works. Landmark code (the `factories(key)` function of the `lm_*.gd` file that owns the
tile, key `"%d_%d" % [floori(x / 1000.0), floori(z / 1000.0)]`) places a model like this:

```gdscript
# x, z: world position of the model origin; g: ground height in metres (a footprint's "_g" / 10.0)
# foot: the mapped outline as a flat world [x0, z0, x1, z1, ...] Array for wall collision, or [] for none
var root: Node3D = LmChatham._blender("parish_church.glb", "Parish church", x, g, z, foot, g + 7.0)
var inst := root.get_child(0) as Node3D     # the model; the collision body is in world space, leave root alone
inst.rotation.y = -deg_to_rad(axis)          # church: long axis along the footprint (table below)
inst.scale = Vector3.ONE * s                 # optional uniform scale, s = footprint length / 34.84
return root
```

- **Facing a street:** for a front that must face the unit direction `f` (x, z), `inst.rotation.y = atan2(f.x, f.z)`.
  Positive rotation about y turns +x toward -z.
- **Skip the generic box:** add the footprint's first point to the owning file's `SKIP` list (as
  `LmRochester.SKIP` does) whenever a model stands on a mapped footprint.
- **Collision:** `_blender` builds walls round `foot` only. For the **gatehouse pass `foot = []`** (a wall round
  its footprint would close the carriage passage) and add two box piers under `inst`: `StaticBody3D` with two
  `CollisionShape3D` / `BoxShape3D` size `(3.25, 9.7, 8.0)` at local `(-3.375, 4.85, -4.0)` and
  `(3.375, 4.85, -4.0)`. Houses, the Georgian building and the church can use their footprint outline.
  Shopfronts and the lychgate need none of their own (the lychgate is walk-through; give it two thin boxes for
  its side walls, `(0.34, 1.0, 2.8)` at `(+-1.63, 0.5, 0.0)`, if walkers should not pass through them).
- **Shopfronts:** stand the model with its back (local z = 0) on the ground-floor face of a building, scaled in x
  for frontages of 4.5 to 6 m. For variety, override the joinery surface (the material named after its colour
  above) per instance with `set_surface_override_material`, from a heritage palette (deep green, oxblood, navy,
  black, cream, grey-blue).
- **Repeats:** houses and shopfronts repeat, so draw them as one MultiMesh per model per block with a flat
  stand-in beyond about 180 m (the HouseKit pattern, but with `LmChatham._m` materials, see Conventions). The
  church and gatehouse are single landmarks: `_blender` already sets a visibility range of 1800 m.

## Suggested places

The towns' High Street ground is already set out by the 1.3.0 Rochester work (`scripts/lm_rochester.gd`).
Points below are game metres (x east, z south) from the mapped footprints in `data/tiles`.

- **Timber houses and shopfronts:** generic narrow `building=yes` frontages along Rochester High Street between
  the bridge end and Eastgate House (Eastgate House footprint starts at (-1656.8, 302.7)), mixed with the
  existing generated buildings; also old Strood High Street. Frontages 5.5 to 6.5 m wide suit the house model.
- **Georgian clock building:** a civic or market building in a town centre. The Rochester Corn Exchange already
  has its own clock and front in `scripts/lm_rochester.gd` (and an older one in `scripts/landmarks.gd`), so do
  not stand this model there unless that landmark is removed: two clocks would be drawn.
- **Gatehouse:** the cathedral precinct (Rochester Cathedral footprint centre (-1856.6, 116.1)). College Gate
  at (-1833.0, 41.6) already has a hand-made model, so use this one for other precinct gates, or as a generic
  medieval gate in story missions 7 to 9.
- **Lychgate:** at the churchyard entrance of each church that gets `parish_church`, on the path from the road.

### Churches for `parish_church`

Every medieval church in the Medway towns proper already has a hand-made landmark, with its footprint in that
file's `SKIP` list: St Mary Magdalene, Gillingham (`lm_gillingham.gd`); St Margaret's, Rainham, Hoo St Werburgh
and St Helen's, Cliffe (`lm_rainham.gd`); St Nicholas, Strood and All Saints, Frindsbury (`lm_strood.gd`);
St Margaret's, Rochester (`lm_rochester.gd`). **Do not add `parish_church` at those places** unless the owner
decides to replace the hand-made landmark, in which case its factory must be removed as well (otherwise both
are drawn). The generic ragstone church with a west tower does not suit St Nicholas, Strood (a plain classical
box) or flint-walled All Saints, Frindsbury in any case.

Mapped `amenity=place_of_worship` footprints with no landmark yet, sized for the model. Names are the map's;
check each against the aerial view before use (tower position, walling). Centre is the middle of the footprint's
bounding box; axis is the direction of the longest mapped edge, normalised to -90..90 degrees, measured from +x
toward +z, so **`inst.rotation.y = -deg_to_rad(axis)`** lays the model's length along it with the tower at the
west end. Ground is the footprint's `_g` (decimetres in the data, metres here).

| Map name | Tile | Centre x, z | Footprint bbox (x by z) | Axis | Ground | First point (for `SKIP`) |
|---|---|---|---|---|---|---|
| St. James's (Cooling) | -1_-8 | (-251.5, -7217.0) | 34.0 by 16.2 m | -7.6 deg | 11.5 | (-235.6, -7225.1) |
| St John the Baptist, Halling | -6_4 | (-5750.4, 4590.3) | 33.1 by 22.6 m | -12.9 deg | 9.4 | (-5733.9, 4590.3) |
| Shorne Parish Church | -7_-3 | (-6971.8, -2541.5) | 37.1 by 28.4 m | 22.6 deg | 73.0 | (-6987.4, -2552.9) |
| St Mary the Virgin | -8_-5 | (-7657.5, -4039.5) | 34.2 by 11.8 m | 0.4 deg | 34.2 | (-7640.4, -4045.3) |
| St Michael and All Angels | 7_4 | (7616.4, 4658.9) | 29.2 by 18.0 m | 0.7 deg | 55.6 | (7602.8, 4658.0) |

The model is 34.84 m long; scale it uniformly to the footprint's long dimension (about 0.85 to 1.1 for these) or
keep 1.0. The footprint bbox centre includes porches and aisles, so the model may sit a metre or two off the
mapped walls; nudge it along its own z if needed.

## Budgets

Every model is one mesh with 5 to 11 materials, all under the 6000-tri building budget (largest: the church
at 5137). Houses and shopfronts repeat: place them as multimeshes per model with a stand-in beyond about 180 m.
