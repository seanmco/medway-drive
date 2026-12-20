# Medway Drive: road to 2.0.0

Written 19 Dec 2026; stages 1.2.0 to 2.0.0 revised 20 Dec 2026 after Gemini's review. One release per stage, each small enough to test and publish on its own.
Every release must pass the full drive test and is published only with the owner's go-ahead.

## What 2.0.0 means

- Walk around on foot, get in and out of cars, pedestrians on the pavements, traffic on the roads.
- A day and night cycle.
- A new menu with a settings screen.
- Correct landmarks, bridges and street detail in every town.
- Every road built and visible: none below the grass or under a building.
- Smooth play. Minimum target: RTX 3050 at 1080p. This laptop and the owner's desktop are the higher-end benchmarks.

## Standing decisions

| Decision | Choice | Why |
|---|---|---|
| What "like GTA" covers | How it plays: open world, on foot and driving, entering cars, pedestrians, traffic, day and night, camera and controls. Not its name, characters, art, music, map or look | The game stays Medway with its own art |
| Combat, blood, police | Added in the 2.0.0 release itself, after walking, entering cars and pedestrians work | Owner's call, 19 Dec: these come last |
| Where geometry comes from | Open data only: OpenStreetMap, Environment Agency LIDAR and aerials, Wikimedia Commons. Google, YouTube and photos are looked at by eye to judge the look | Google's terms forbid copying, and the game is public |
| Downloaded models or sounds | Only CC0 or similarly open files, each one approved by the owner first (name, source, size) | Standing rule for this project |
| Performance floor | RTX 3050, 1080p, Medium preset, 45 fps or better while driving, no stall longer than 0.1 s | A number to test against from 1.3.0 onward |
| Version numbers | 1.1.x fixes and landmarks; 1.2 to 1.9 one theme each; 2.0.0 when every line under "What 2.0.0 means" passes its test | Keeps each release reviewable |

## How Gemini Helium is used

Gemini Helium (the Gemini app on this laptop) is a second opinion and a drafting aid at every stage. Nothing it
produces goes in untested.

| Use | When | Rule |
|---|---|---|
| Describing real places | Every landmark, bridge and newly tested street: what it looks like from the road, materials, colours, layout, what stands next to what | A description to build from by eye, checked against open data and photos; it can be wrong. No imagery, map data or measurements are copied from it |
| Design review | Before each stage's main piece of work (streaming, day and night, on-foot controller, pedestrians, police) | Asked for approaches and pitfalls; the choice is made here and written in the roadmap |
| Draft code | Self-contained pieces with a clear contract: pedestrian state machine, character controller, sky and lighting curves, menu layouts, benchmark analysis | Reviewed, adapted to the existing code and run through the drive test and benchmark before it counts |
| Fault finding | When a test fails or a frame stalls: it is given the measurements and the relevant code excerpt | Its diagnosis is a lead to verify with a measurement, not a conclusion |
| Release review | Before each release: reads the change list and asks what was missed | Findings become checks in that release's test |

What is sent to it: code and questions about the public game only. No personal details, account data or the owner's
address. Each stage's notes record what it suggested, what was used and what was rejected.

## How every release is tested

1. **Full drive test:** bridges, tunnels, viaduct, hills and sampled roads in every town.
2. **New ground each time:** each release also drives and screenshots streets that no earlier release tested.
   `docs/TESTED_AREAS.md` records which roads and places each version covered, so the next one picks different ones
   until the whole map has been driven.
3. **Against the real street:** for each newly tested street, the game screenshot is compared with the real one
   (Street View, aerials and photos, by eye): road width and markings, junction layout, pavements, parking,
   house types, landmarks in view. Differences are written into the comparison document and fixed or listed.
4. **Performance:** from 1.3.0, the benchmark run on the fixed routes plus the newly tested streets.
5. **Two key areas per release (owner's call, 20 Dec 2026):** besides the new streets, every release takes two key
   areas and makes them as close to the real place as the data allows: every road level and bridge checked against
   the survey and Street View by eye, every building's type, height, materials and roof, the street furniture, the
   walls and verges. Gemini is asked for each area's layout and look, and for code where it helps. An area counts
   as done when the game shots and the real street agree in `docs/COMPARE.md`.

| Release | Key area 1 | Key area 2 |
|---|---|---|
| 1.2.0 | Chatham station: New Road (A2) over Railway Street, the junction and the retaining walls | Hoo St Werburgh, the whole village (plus the Medway Maritime Hospital entrance roundabout, reported by the owner) |
| 1.3.0 | Rochester High Street, Eastgate House to the bridge | Strood town centre and the station approach |
| 1.4.0 | Chatham High Street and the Pentagon | Gillingham High Street and the station |
| 1.5.0 | ME7 5JG: York Avenue, Brompton Academy, the hospital and its wall | Rainham centre and the station |
| 1.6.0 | Chatham Dockyard | Upnor and Lower Upnor |
| 1.7.0 | Rochester Castle and Cathedral precinct, Rochester Bridge | Luton Arches, Chatham Hill and Luton |
| 1.8.0 | Isle of Grain and Allhallows | Walderslade and Lordswood |
| 1.9.0 | Twydall and Hempstead | Frindsbury, Wainscott and Cliffe Woods |

## Stages

### 1.1.4: streets, cars, first landmarks (publishing now)

- **Features:** raised kerbs, give-way lines, double yellows, lamp columns, parked cars, front doors and chimneys on houses; rebuilt car bodies, headlights on L; Priestfield; about 100 landmarks across Rochester, Chatham, the Dockyard, Strood, Rainham, Hoo and Grain.
- **Fixes:** buildings that a road runs into are cut back from the road instead of vanishing.
- **Exit test:** full drive test passes; landmark contact sheets reviewed.

### 1.1.5: smooth to play, landmarks finished, bridges dressed

- **Performance first (owner's call, 19 Dec: a playable, stall-free game by 1.1.5 or 1.1.6):** stream the world the way open-world driving games do. Only what is near the player is built and drawn; the rest is a cheap far version or nothing.
  - Tile meshes and collision are made off the main thread and added a little per frame, so loading never stalls the game (today it drops to 6 fps).
  - Three rings around the player: full detail and collision nearby, simplified buildings and no small props further out, a flat far view beyond that. Parked cars, lamps, doors, chimneys and landmark ornaments only in the near ring.
  - Tiles ahead of the direction of travel are loaded first; tiles behind are dropped.
  - Lights, traffic and (later) pedestrians are pooled around the player.
  - A benchmark run (`--bench`) on fixed routes records average and worst frame time; it becomes part of every release test.
- **Exit test for performance:** no frame longer than 0.1 s on the benchmark routes on this laptop; whatever misses goes into 1.1.6.

- **Features:** Gillingham and Strood second round (Upnor Castle, Municipal Buildings, Library, Victory Pier); every road and rail bridge dressed to match the real one (M2 and HS1 viaducts, railway bridges over the high streets).
- **Fixes:** whatever the bridge geometry audit lists (deck steps, low clearances, piers in lanes).
- **Deliverable:** `docs/COMPARE.md`, one row per landmark and bridge: the game render beside a description of the real thing, with what matches and what is still off.
- **Decision:** landmarks with no usable reference stay generic rather than invented, and are listed.
- **Exit test:** every row in the comparison is "matches" or has a written reason.

### 1.1.7: quicker start, lighter roads

- **Start-up:** driving starts once roads, ground and ordinary buildings are in; landmark models and bridge decoration are built next on a separate worker and appear a few seconds later. Landmarks are assembled as plain geometry with one mesh per material, instead of asking the renderer for each part (which made a worker wait a frame per part).
- **Road surfaces:** pavements and road surfaces are split into small pieces only where they meet a crossing road's edge or change height, not everywhere near it: three to seven times fewer triangles.
- **Bridges:** decoration moved to the raised deck heights.
- **Buildings cut back from roads:** thin leftover strips are dropped.
- **Exit test:** full suite on new streets (seed 1107), benchmark, start-up time measured.

### 1.1.8: driving feel, streaming speed, detail rings

Order follows Gemini's ranking of the open bugs by what a player notices first (notes in `docs/gemini/bugfix_1_1_8.md`), adjusted where our code already covers part of it.

1. **Light cars sliding at full lock:** checked first. The wedge was not sliding (tyres held full grip throughout); the turning test held 30% throttle, which keeps a 566 kW car accelerating past 50 mph, where the steering rightly opens out. The test now holds car-park speed for every car and covers the GT too.
2. **Tile building speed:** done. Busy tiles 7.5 s to about 2.8 s; spawn about 4 s (was 12.8 s).
3. **Distance rings for the RTX 3050:** done. Buildings, doors and lamp columns, and trees in 250 m blocks (a range is measured to a mesh's middle, so per-tile meshes vanished at tile corners); small buildings stop at 480 m; each tile's buildings become one far mesh beyond 1 km from its middle (swapped with `visibility_parent`, as Gemini suggested). Parked cars were already multimeshes per block.
4. **Bridge approaches:** done for roads. Car roads over 8.5% because of the pass: 24 to 13; more than 2 points steeper: 18 to 3. Rail approaches unchanged (moved to 1.2.0).
5. **Chatham landmark models:** measured, nothing to do: every hand-made model together builds in about 0.3 s.
6. **Embankments clipping houses:** done. Houses are trimmed back from slopes over 0.8 m (9 to 15 per busy tile).
7. **Castle Road strips:** done, by shape (4πA/P²).
- **New checks (from Gemini's list):** parked cars sit on the flat road surface at its height and slope and are never placed on bends or banks, so all four wheels touch. Tile-edge gaps and junction flicker move to 1.2.0 (roads right), where the junction surfaces are rebuilt anyway.
- **Exit test:** full suite on new streets (seed 1108), turning test, benchmark, start-up time.

### Frame budget on the RTX 3050 (1080p, 45 fps = 22 ms a frame)

Agreed with Gemini's review on 20 Dec 2026 (`docs/gemini/plan_2_0_0.md`). Each system has a ceiling; the benchmark measures it from the release that adds it. Anything over its ceiling is cut back or made a setting.

| System | Ceiling | How it stays there |
|---|---|---|
| World (roads, buildings, landmarks) | 8 to 10 ms GPU, under 2,000 draw calls | Three distance rings, merged meshes per block, shared materials |
| Day and night lighting | 3 ms GPU | One sun, emissive windows, at most 32 shadowless lamp lights moved to the lamps nearest the camera |
| Traffic | 2 ms CPU | About 60 cars, pooled |
| Player on foot | 0.5 ms CPU | One character controller |
| Pedestrians | 2 ms CPU | Pooled walkers within about 150 m on a pavement graph, simple figures far off |
| Ragdolls | inside the pedestrian budget | At most 8 at once, pooled, asleep and cleared after a few seconds |
| Police and combat | 1.5 ms CPU | Pooled police cars, at most 30 blood marks, reused ray queries |
| Menus | negligible | Hidden when not open |

### 1.2.0: roads right

Done so far (20 Dec 2026), from the owner's test of 1.1.8 (a car dropping off the pavement on New Road, Chatham):
- **Ground fitted to the roads:** the 5 m ground grid smeared Chatham's retaining walls, leaving streets 1 to 6 m
  above or below the grass, and the builder filled the gaps with overlapping banks and walls. A one-off step
  (`tools/conform_terrain.gd`, method agreed with Gemini) now bakes the surveyed road heights into the ground:
  389 tiles, 1.8 million samples moved, real embankments and cuttings over 4 m kept. Roundabout islands are laid
  level with their ring (the hump at the hospital entrance is gone).
- **Bridges over roads:** an approach embankment that would slope down onto the road under it is a brick retaining
  wall; the cutting walls under a deck rise to meet it, as abutments; no wall stands in another road's lanes.
- **Hoo and every residential street:** front garden hedges, low brick walls and fences in front of houses; gardens
  and churchyards greener.

Still to do in 1.2.0:
- **Features:** roundabout islands with chevrons; traffic signals, zebra and pelican crossings with zig-zags, bus stops and shelters, guard railing, barriers. The map builder is changed to keep those OpenStreetMap points, then the map is rebuilt.
- **Fixes:** a new automatic road check samples every road in every tile and reports any point below the terrain, under a building or covered by another asset; all reported points fixed. Junctions get one flat surface instead of overlapping road pieces, and road layers get a fixed small height order by road class, so nothing flickers. Grass, trees and props are kept off a buffer around every road. Kerbs get collision.
- **Decision:** street furniture goes where the map says it is; where the map has none, by rule (as lamps are now), and the rule is written down.
- **Exit test:** the road check reports zero hidden or buried points across all tiles.

### 1.3.0: performance on the minimum machine

- **Features:** graphics presets Low, Medium, High, Ultra (draw distance, shadows, parked-car and tree density, detail range, render scale with FSR).
- **Fixes:** the three distance rings from 1.1.8 extended to landmarks; parked cars, lamps and trees drawn as multimeshes; video memory checked against a 4 GB card in the heaviest views (Rochester from Strood, the Medway valley from Blue Bell Hill).
- **Decision:** performance comes before new visuals from here on; any later feature that breaks the floor is cut back or made a setting. Any engine feature Gemini named (such as texture streaming) is used only after it is confirmed in Godot 4.8's own documentation.
- **Exit test:** the performance floor is met on a 3050 and this laptop holds 60 fps on High.

### 1.4.0: menu and settings

- **Features:** new main menu and pause menu; settings for graphics preset, resolution, window mode, sound volumes, controls with key rebinding, and gamepad support, saved in one settings file. The settings for later features (time of day speed, pedestrian density, blood) are put in now and switched on as each feature arrives.
- **Fixes:** the loading screen, re-checked at every resolution; switching between keyboard and gamepad mid-game; stick dead zones.
- **Decision:** the menu is built in Godot's own UI with the game's look; nothing copied from another game's interface. Every action goes through the input map, never a hard-coded key.
- **Exit test:** every setting changes what it says and survives a restart.

### 1.5.0: day and night

- **Features:** moving sun and moon, sky colours, a clock on the HUD and a time setting; street lamps, shop windows and house windows lit at night; car headlights and tail lights automatic; traffic lights visible at night.
- **Fixes:** windows glow through their material (no light cost); real lamp light comes from a pool of at most 32 shadowless lights moved to the lamps nearest the camera.
- **Decision:** one in-game day lasts 48 minutes by default, adjustable in settings. Weather waits until after 2.0.0.
- **Exit test:** benchmark at midnight still meets the floor.

### 1.6.0: on foot

- **Features:** a playable character with third-person camera on a spring arm (does not pass through walls): walk, run, jump, step up kerbs; get in and out of the player's car and of parked and traffic cars with one key; the car stays where it is left.
- **Fixes:** before getting out, the game checks the driver's side for room and uses the other side or the roof line if it is blocked; collision everywhere a person can reach that a car could not (pavements, parks, piers, stadium).
- **Decision:** the character is an original figure built for the game, animated with a state machine (idle, walk, run, jump, enter, exit); an open-licence rigged model is used only if the owner approves a specific file.
- **Exit test:** an automatic walk test crosses each town centre on foot without getting stuck, and enters and leaves a car parked against a wall.

### 1.7.0: pedestrians

- **Features:** people walking the pavements and footpaths, waiting and crossing at crossings, stepping back from cars; density by place and time of day; the density setting goes live.
- **Fixes:** traffic gives way to people on crossings and brakes for anyone in the road, but can still hit someone who steps out too late.
- **Decision:** pedestrians follow a walking graph built from the map's pavements, footpaths and crossings in each tile, not a navigation mesh baked at run time (too slow for streamed tiles). They are pooled around the player (about 150 m) and are simple figures at a distance.
- **Exit test:** benchmark in Chatham High Street at midday meets the floor.

### 1.8.0: knocks, ragdolls and traffic

- **Features:** cars can hit pedestrians. Traffic never means to, but accidents happen; the player's car sends a person flying or knocks them flat. On impact the walker becomes a ragdoll pushed by the car's speed; they stay down for a few seconds, then get up or are cleared. Traffic obeys signals, give-way lines and roundabouts; more vehicle types (van, bus, SUV, estate).
- **Fixes:** at most 8 ragdolls at once, pooled, so physics never spikes; re-time every car's acceleration and top speed; traffic and parked cars use the same models.
- **Decision:** no blood until 2.0.0; cars stay unbranded look-alikes.
- **Exit test:** a scripted test drives through a crowd and the worst physics frame stays under the floor; each car passes the checklist in `docs/REFERENCE_AUDIT.md` section 3.

### 1.9.0: the towns finished and close-up look

- **Features:** house types by era and street (terraces with bays, inter-war semis, estates), shopfront variety on every high street, garden walls, hedges and fences, more trees where the LIDAR shows them, town sounds; the remaining landmarks from the comparison list. Car interiors with right-hand steering wheel, see-through glass, a driver's-seat camera, indicators and reverse lights. A close-up pass now the player can walk up to buildings: contact shadows, ambient occlusion and texture detail tuned on foot.
- **Fixes:** a second full comparison pass, town by town; slow landmark models built ahead of time and loaded in the background.
- **Decision:** this is the last content release before 2.0.0; after it only fixes and the 2.0.0 features go in.
- **Exit test:** the comparison document has no open rows that can be fixed from open data, and the floor still holds.

### 2.0.0: release

- **Features:** police who respond to hitting people or cars, with a wanted level that rises and falls, pooled police cars that chase by line of sight and lose you when you hide; on-foot combat (aimed hits with cooldowns); blood as a setting that can be turned off, using a small pool of marks; save and continue (place, car, time of day); final menu polish.
- **Fixes:** everything found in a full play-through of each town on all three benchmark machines.
- **Decision:** police, combat and blood come last because they need everything before them (on foot, pedestrians, ragdolls, settings).
- **Exit test:** every line under "What 2.0.0 means" passes its test, and the performance floor is met on a 3050.

## Still to settle with the owner

- The desktop's graphics card, to set the Ultra target.
- Whether any open-licence character or vehicle models may be downloaded (asked per file when the time comes).
