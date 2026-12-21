# Street furniture and road kit (Blender props)

Built by `tools/blender/props.py` (headless Blender, see the script header). One model each in
`assets/models/<name>.glb`, preview render in `tools/blender/previews/<name>.png`. Rebuild one or more with
`blender-launcher.exe --background --python <abs path>/tools/blender/props.py -- <name> <name>`; the log is
`tools/blender/props.log` and ends with `DONE`.

Headless check of the exported files (no editor import needed):
`godot --headless --path . --script res://tools/test_props_glb.gd` prints one line per model and
`TEST props_glb (15 models) PASS`. It checks material names, the 600-tri budget, foot at ground level, height,
the +Z working face and that signal lenses are exported unlit.

The exact wiring for main.gd is the INTEGRATION block at the top of `tools/blender/props.py`.

## Conventions

- Origin at the foot of the prop, on the pavement (game y = 0 is ground level). Place each at the terrain
  height (`Terrain.height(x, z)`) plus the kerb or pavement lift.
- Units are metres. Blender -y = game +z, so every face of interest (shelter opening, sign faces, signal
  lenses, letter-box slot, bench seat front, bin front) faces **game +z**. Rotate the instance about y so
  that +z points at the road (or along the approach, for signals and chevrons).
- The bus shelter's origin is on its front post line at mid-length: the shelter runs 1.45 m back toward -Z and
  the roof overhangs 0.35 m toward +Z, so put the origin about 0.6 m back from the kerb edge. The other props
  are centred on their origin.
- One mesh per glb, one surface per material. All props are well under the 600-triangle prop budget, so
  they can share MultiMeshInstance3D batches per tile (one MultiMesh per model per tile, near ring only,
  per the ROADMAP ring rules).

## Catalogue

| model | size (w x d x h, m) | tris | intended use | materials |
|---|---|---|---|---|
| bus_shelter | 3.4 x 1.8 x 2.43 | 312 | bus stops on main roads (open side to the kerb) | `#3b4046`, `#5a6068`, `glass`, `#e8e8e2`, `glow_advert` |
| pillar_box | 0.55 x 0.55 x 1.58 | 374 | post boxes at street corners, outside shops | `#c41e24`, `#a3181d`, `#1d1f21`, `#0f0f10`, `#f2f2ee`, `#d4b24a` |
| belisha_beacon | 0.33 x 0.33 x 2.98 | 492 | both ends of every zebra crossing | `#1d1f21`, `#efefeb`, `glow_amber` |
| wheelie_bin | 0.62 x 0.86 x 1.06 | 188 | front gardens, back alleys, collection-day kerbs | `tint_bin`, `#1d1f21` |
| telegraph_pole | 1.6 x 0.9 x 9.12 | 582 | residential streets, rural lanes (every ~40 m) | `#4e3d2c`, `#a7adb1`, `#2a2c2e`, `#e8e6de`, `#d9d4c2` |
| chevron_board | 2.4 x 0.14 x 1.5 | 132 | roundabout central islands facing each entry; sharp bends | `#1d1f21`, `#efefeb`, `#a7adb1` |
| keep_left_bollard | 0.52 x 0.42 x 1.19 | 99 | traffic islands, refuges, roundabout splitter islands | `#4a4d50`, `glow_bollard`, `glow_sign_blue`, `#efefeb` |
| signal_head | 0.62 x 0.5 x 3.3 | 408 | signalled junctions and pelican/puffin crossings | `#555a5e`, `#1d1f21`, `#efefeb`, `#d8d4c4`, `sig_red`, `sig_amber`, `sig_green` |
| traffic_cone | 0.38 x 0.38 x 0.76 | 126 | road works, mission set dressing, physics props | `#1d1f21`, `#ef5a1c`, `#efefeb` |
| crowd_barrier | 2.3 x 0.75 x 1.12 | 320 | Priestfield match days, events, mission cordons | `#a7adb1` |
| road_barrier | 1.5 x 0.72 x 1.2 | 194 | road works, closed roads | `#d42a2a`, `#efefeb`, `#e9e9e4`, `#2a2c2e` |
| litter_bin | 0.55 x 0.6 x 0.95 | 512 | high streets, parks, bus stops | `#1d1f21`, `#c9a227`, `#0b0b0c` |
| bench | 1.8 x 0.62 x 0.85 | 216 | high streets, parks, Rochester esplanade | `#22262a`, `#8a6440` |
| victorian_lamp | 0.64 x 0.64 x 4.71 | 594 | Rochester High Street and historic streets (instead of lamp_column) | `#1b1e20`, `glow_lamp` |
| bollard_iron | 0.25 x 0.25 x 0.96 | 286 | pedestrianised streets, Rochester, Chatham dockyard kerbs | `#1d1f21` |

Sizes are approximate bounding boxes; tris are the exported triangle counts from `props.log`.

## Materials main.gd must map

Plain `#rrggbb` keys and `tint_bin` resolve through `LmChatham._m(key)` and `LmChatham.BLENDER_MATS`. Do not
place props with `LmChatham._blender()`: it builds a node tree and a ConcavePolygon collision wall per instance,
and it sends unknown keys to `Landmarks.mat()`, which returns plain white for every `glow_*` / `sig_*` name and
discards the glb's own emission. Instead, map the surfaces of each model's shared mesh once at load
(`mesh.surface_get_material(s).resource_name` gives the key; set it with `mesh.surface_set_material`) and batch
instances in MultiMeshes. `glass` (shelter panes only) should map to a shared transparent material, because
`Landmarks.mat("glass")` is opaque near-black.

The names below are new and must be added to the game's material table. The glb carries a fallback: the
`glow_*` materials are exported emissive (lit all day), and the `sig_*` lenses are exported in their dark OFF
state with no emission. The game should replace all of them by name:

| key | day look | night look (emissive) | notes |
|---|---|---|---|
| `glow_amber` | amber glass `#f0a020` | amber `#ffa418`, energy ~2 | Belisha globe; real beacons flash at ~1 Hz (toggle emission or swap material on a shared timer) |
| `glow_lamp` | warm frosted glass `#f6e7c0` | warm white `#ffd890`, energy ~1.5 | Victorian lantern panes; on when `daynight.night > 0.5`, like the existing lamp columns |
| `glow_bollard` | white plastic `#f4f4f0` | soft white, energy ~0.4 | keep-left bollard shell (internally lit) |
| `glow_sign_blue` | sign blue `#1f55b0` | blue `#2a64d0`, energy ~0.6 | keep-left sign disc |
| `glow_advert` | light panel `#dfe6ea` | cool white `#f2f6ff`, energy ~0.6 | bus shelter advert light box (plain, no branding) |
| `sig_red` | dark red lens `#5a0a0c` when off | red `#ff2010`, energy ~3 when lit | signal aspects: drive by the signal controller (1.8.0); lit by day as well as night when the aspect is on |
| `sig_amber` | dark amber `#5a3a08` when off | amber `#ffa000`, energy ~3 when lit | |
| `sig_green` | dark green `#0a4028` when off | green `#20ffa0`, energy ~3 when lit | |

All `glow_*` and `sig_*` materials should be shared StandardMaterial3D instances (one each, not per
instance), so a single emission change per tick switches every lamp or every beacon at once; per-junction
signal phases need one material set per signal group (or instance shader parameters), not per lamp.

`tint_bin` is tinted per instance (black, green, blue, brown bins) when the tint shader takes it; until then
`BLENDER_MATS` maps it to `#2a2d30`.

## Placement notes

- Belisha beacons: pairs, one each side of a zebra crossing, 0.5 m back from the kerb edge.
- Chevron boards: on the roundabout central island facing each entry arm, bottom edge 0.9 m above ground.
- Keep-left bollards: at the approach nose of each splitter island and pedestrian refuge.
- Signal heads: primary head at the stop line on the near side, secondary across the junction.
- Telegraph poles: no wires are modelled; if overhead wires are wanted, string a thin line between the ring
  heads (8.65 m) of neighbouring poles.
- No prop has collision in the glb. Give the solid ones (pillar box, telegraph pole, signal pole, lamps,
  bollards, litter bin, shelter posts) a small cylinder or box StaticBody when placed in the near ring; cones,
  road barriers, wheelie bins and crowd barriers are good candidates for knock-over RigidBodies.
