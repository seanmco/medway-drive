# Current handoff

Read [the 1.1.4.5 checkpoint](docs/CHECKPOINT_1_1_4_5.md) first. The material below is an archived record of 1.1.1 and contains obsolete release and repository instructions.

# Medway Drive: handoff (18 Dec 2026)

A 3D driving game of the Medway towns (Rochester, Strood, Chatham, Gillingham, Rainham, Hoo, Grain),
made in Godot 4.8 from open map data. It self-updates from GitHub Releases at **seanmco/medway-drive**
(public). That repo holds only README.md and the release files: **the source code is not pushed.
Don't push it without the owner's explicit yes.**

Released: v1.0.0 and v1.1.0. **v1.1.1 is in progress, not yet published.**

## Update, 19 Dec, later (read this first; it supersedes the section below)

- **1.1.3 is released.** Source commit `7104133` on `main`.
- On top of 1.1.3, for **1.1.4** (see `docs/REFERENCE_AUDIT.md` for the audit behind it):
  - `tile_builder.gd`:
    - `_dress()`: give-way lines, lamp columns every 34 m, and cars parked half on the pavement on
      residential streets (returned as `parked` and `parkcol`; placed by rule, not real positions).
    - `Flat.verge()`: pavements stand 0.1 m above the road with a sloping kerb face (visual only).
    - Double yellow lines on main roads with pavements; edge lines cut at junction mouths.
    - `_house_front()`: a front door facing the street and a chimney on every ordinary house.
    - The mapped `building=stadium` block at Priestfield is skipped; the hand-made stadium replaces it.
  - `landmarks.gd`: `priestfield()` (four stands, ten masts, four floodlight pylons), added on tile `2_0`.
    Stand heights and mast positions are estimates fitted to the mapped pitch and outline.
  - `car_model.gd`: bodies lofted from cross-sections with wheel arches; `parked_mesh()` low-detail car for
    MultiMesh; lamps off in daylight, `set_lights()` and `set_brake()`.
  - `car.gd`: L toggles headlights (two spotlights); the collision box follows the car style;
    `eye_local()` gives a driver's-seat eye point but the cockpit camera does **not** use it yet,
    because the glass is opaque from inside.
  - `main.gd`: `_add_parked()`; test arguments `--carshots` and `--landmarks`.
- Still open: signals, crossings, bus shelters and barriers (the map builder drops those OSM points;
  `tools/build-tiles.ps1` needs to keep them, then a rebuild), roundabout islands, see-through car
  glass with an interior, other hero landmarks listed in the audit, a performance pass on tile loading.

## Update, 19 Dec

- Another session pushed the source to GitHub and released **1.1.1 and 1.1.2**. The repo is now the
  base. This folder was synced to repo commit `c7e5018` (v1.1.2); the pre-merge scripts are kept in
  `backup-before-merge/`. This folder is not a git checkout and git is not installed; the repo was
  fetched as a zip with `gh`.
- On top of 1.1.2, **not yet pushed or released** (the next release is **1.1.3**):
  - `tile_builder.gd`:
    - `prof()` and `line_dir()`: bend pads and visible joints follow the road's own height profile.
      The old flat or tilted pads stood up as hidden ledges on humps and stopped the car (found on New Road, A2).
    - `Works.fit_flat()`: cuts pavements and footways out of other roads' carriageways and eases road
      surfaces and markings down where they cross a lower road. `Flat.own` holds a road id per triangle.
  - `car.gd`, `car_model.gd`:
    - Engine-default linear damping is off; it capped hatchbacks near 40 mph.
    - Each car has real power (`kw`, `eff`), launch grip (`launch`) and top speed; drag is sized so the
      top speed is the real one. Measured 0-60 mph: civic 8.1 s, wedge 2.9 s, gt 3.5 s, hatch 13.8 s.
      Fiesta and Golf were nudged after measuring (10.8 s and 9.3 s before the nudge).
  - `main.gd`:
    - Loading screen: night aerial (`icon/aerial.jpg`, made by `tools/make-aerial.ps1`), logo, progress bar, tips.
    - Drive tests run at each road's real speed (up to 70 mph), not 30 mph.
    - New test arguments: `--road=New_Road` drives the longest stretches of a named road;
      `--accel` times every car from 0 to 60 and 100 mph.
- `tools/ollama-jobs.ps1` runs text jobs on the local model. A trial of 8 place descriptions took
  141 s, left 7 blank and got 1 wrong, so it is **not** used for facts. It may still suit shop categories.
- The sections below were written before the merge; where they disagree with this section, this one wins.

## Tools and paths

- Godot (console):
  `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe`
  - After any data or class change: `--headless --path . --import`
  - Check a script: `--headless --path . --check-only --script res://scripts/X.gd`
  - GDScript can't infer types from untyped arrays or dictionaries, so declare them (`var o: int = ...`).
- The owner's own Godot editor may be open (a Downloads copy of Godot). Don't stop it.
- GitHub CLI: `"C:\Program Files\GitHub CLI\gh.exe"`
- Ollama is installed with model `qwen3.6:35b-a3b`. Side jobs for it are in `SIDE-JOBS.md`, and its output goes to `side-jobs/out/`. Check that output before using any of it.
- Scratch data (OSM pbf, LIDAR cache, OS zip, build output, test runner) is in the session scratchpad:
  `%TEMP%\claude\s\333597865346\scratchpad`
  - `osm\kent.osm.pbf`, `lidar\`, `os\opmplc_essh_tq.zip`, `out\` (build output)
  - `run-test.ps1 -Limit <s> -Extra "<args>"` runs `--autotest <args>` and writes `at.log` and `at.err` there.
  - A reboot may clear the scratchpad. The PBF is the Geofabrik Kent extract. The LIDAR comes from the Environment Agency WCS (pace requests; see the memory note on rate limits).

## Map coordinates

Origin LAT0 51.39, LON0 0.53, LONM about 69497 m per degree. x points east, z points south. Data files store decimetre integers. Tiles are 1 km, named `t_i_j.json` in `data/tiles`.

## Building the map data (about 8 minutes)

```powershell
$sp="$env:TEMP\claude\s\333597865346\scratchpad"
Start-Process powershell -ArgumentList "-ExecutionPolicy Bypass -File `"$PWD\tools\build-tiles.ps1`" -Pbf `"$sp\osm\kent.osm.pbf`" -Out `"$sp\out\data\tiles`" -Cache `"$sp\lidar`" -OsZip `"$sp\os\opmplc_essh_tq.zip`"" -WindowStyle Hidden -RedirectStandardOutput "$sp\out\build.log" -RedirectStandardError "$sp\out\build.err" -PassThru -Wait
Copy-Item "$sp\out\data\*" data -Recurse -Force   # then run Godot --import
```

`build-tiles.ps1` is C# compiled with Add-Type. Check `build.err` for `error CS`.

The build writes the tiles plus:
- `data/nav.json`: the sat nav graph, 25543 junctions and 28360 links
- `data/places.json`: 2611 places, each `[name, kind, x, z, g, hr]`
- the water mask, terrain and trees

The current data build is installed. It includes the carve priority and the water and road-height smoothing.

## What each script does

- `scripts/main.gd`:
  - Menus, including the car and colour picker (saved in `user://settings.cfg`) and the start spots.
  - Tile loading, plus fog and despawning: load_r 1900 (fast mode 1200). Quality drops to fast automatically below 38 fps.
  - HUD, the sat nav (`set_destination`, reroute), the big map (M key), and the right-mouse camera orbit.
  - Shop signs. Robson outside KFC Gillingham.
  - Autotest: `--autotest`, `--drives`, `--record`, `--sample=N`, `--verbose`.
- `scripts/tile_builder.gd`: builds each tile's meshes and collision. Its `Works` class keeps lanes clear:
  - `add_car_line` records each driving lane.
  - `finish()` skips bridge piers that would stand in a lane, and drops non-road collision inside a lane.
  - `merged_height` and `merge_tri` ease a higher road surface down where it crosses a lower road.
  - `blocks_lane(ring)` finds buildings that stand in a lane; those are left out.
  - Road pads at bends tilt with the road's slope.
- `scripts/car.gd`: the player's car (VehicleBody3D). `set_style(style, colour)` changes the model; the handling numbers come from `CarModel.STYLES`.
- `scripts/car_model.gd`: `STYLES` holds hatch, civic, fiesta, golf, wedge and gt as extruded side profiles, with stats for each.
- `scripts/traffic.gd`, `scripts/traffic_car.gd`: AI traffic. Cars give way at roundabouts and pick exit 1, 2 or 3. They despawn at 480 m. A few percent are supercars.
- `scripts/nav.gd`: A* routing with turn-by-turn steps.
- `scripts/bigmap.gd`: the full-screen map, with search.
- `scripts/minimap.gd`: the corner map.
- `scripts/landmarks.gd`: hand-built models of Rochester Castle, Rochester Cathedral and the Naval Memorial, plus Robson.
- `tools/make-update.ps1 -Version X -Repo seanmco/medway-drive -Notes "..."`:
  - Exports `build\MedwayDrive.exe` and puts the icon on it.
  - Exports the pck.
  - Writes `latest.json` to `build\update`. Its field is `pck`, not `url`.
- `tools/make-icon.ps1`: draws `icon/icon.png` and `icon/icon.ico`.
- `tools/set-exe-icon.ps1`: writes the icon into the exe's `GODOT_ICON` resource. rcedit isn't needed. Tested on a copy of the exe: the icon shows and the exe still runs.

## Where things stand

- Done this round (not yet released):
  - Hills and roads are smoothed.
  - Roundabout AI.
  - Steering and brakes.
  - Right-mouse camera orbit.
  - Landmarks: Pav's Phones, KFC with Robson, the hospital, Gun Wharf, Dockside, the castle, the cathedral and the memorial.
  - Big map with sat nav.
  - Solid roofs.
  - Fog and despawning, measured at 60 fps.
  - Car picker.
  - Buildings in lanes are left out.
  - Ledges are merged.
  - The icon.
- Drive test: Rochester Bridge passes; Sturla Road gets past its old stall points.
- **A full drive test was running at handoff**: `--drives --record --sample=6`. It drives:
  - 4 bridge and tunnel crossings
  - the 6 steepest hills
  - 6 random roads around each of the 8 towns

  Results are in `scratchpad\at.log` (lines starting `TEST drive`, and `TEST sample failures:`). Screenshots are `shots/drive_*.png` and `shots/fail_*.png`.

## Drive test results (finished 19 Dec): 50 of 57 passed

- Passed:
  - Rochester Bridge and the Strood rail/road bridge.
  - The hills Scotby Avenue, Sturla Road, Shorts Way and Bimbury Lane.
  - 45 of 48 random town roads.
- Failed. Rerun each with `--verbose` to see what blocks it:
  - `m2_viaduct`: too slow, 3518 m short after 365 s. The route goes the long way round (a routing problem, not a blockage). Start and end the test on the M2 itself, or give the motorway its own crossing points.
  - `medway_tunnel`: flipped at (217.0, -9.5, -1149.9) inside the tunnel. Check the floor and walls near the east portal.
  - Bicknor Lane: never moved; the car sits stuck where it spawns at (10157, 119, 8458). This is a spawn problem.
  - Prince Charles Avenue: stalled at (467.7, 106.2, 4994.0).
  - Strood Rochester Avenue: stalled at (-1933.5, 24.5, 911.3).
  - Chatham Chaucer Road: stalled at (1331.3, 71.4, 1415.3).
  - Rainham Thomas Stanley Drive: stalled at (6673.7, 19.2, 2526.6).
- Screenshots: `shots/drive_*.png` and `shots/fail_*.png`.

## Next steps

1. Read the drive results. For each failure, rerun just that drive with `--verbose`. It prints wheel contacts and, at a stall, the collider the car touches (the body is named `Roads`, `Buildings`, or a traffic car) and the contact point. Find the cause and fix it. To rerun one drive alone, edit the `--verbose` branch in `_drive_suite`.
2. Known open items:
   - The Medway Tunnel portal stall: check it again with the lane filter in place.
   - The Bicknor Lane spawn.
   - The M2 route wandering.
3. Remove the `--verbose` single-hill shortcut in `_drive_suite`, or leave it as debug only.
4. Take in the Ollama results from `side-jobs/out/` once checked:
   - descriptions on the big map's info line
   - shop names on the signs
5. Promised but not modelled yet: hand-built Pentagon/Mountbatten House, Fort Amherst, the Dockyard's covered slips and ropery, Upnor Castle, the Guildhall, the hospital, Gun Wharf and Dockside. For now these are map and sat nav labels only.
6. Publish v1.1.1:
   - Run `tools/make-update.ps1 -Version 1.1.1 ...`.
   - Test `build\MedwayDrive.exe --autotest`.
   - Run `gh release create v1.1.1 build\update\* --repo seanmco/medway-drive --latest`.
   - Fetch `latest.json` and check its sha256.
7. For the owner:
   - Street-level photo realism needs a Mapillary token, which they must create themselves.
   - Robson's look is a default (hoodie and jeans) until they describe him.

## Rules carried over

- Never type passwords or tokens.
- Ask before downloading files, giving the name, source and size.
- Don't send the owner's personal details to any outside service.
- Only stop processes you started.
- Map credits must stay in the menu (OSM ODbL, Environment Agency, OS OGL).
