# Medway Drive: road to 2.0.0

Written 19 Dec 2026. One release per stage, each small enough to test and publish on its own.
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

### 1.2.0: roads right

- **Features:** roundabout islands with chevrons; traffic signals, zebra and pelican crossings with zig-zags, bus stops and shelters, guard railing, barriers. The map builder is changed to keep those OpenStreetMap points, then the map is rebuilt.
- **Fixes:** a new automatic road check samples every road in every tile and reports any point below the terrain, under a building or covered by another asset; all reported points fixed. Kerbs get collision.
- **Decision:** street furniture goes where the map says it is; where the map has none, by rule (as lamps are now), and the rule is written down.
- **Exit test:** the road check reports zero hidden or buried points across all tiles.

### 1.3.0: performance on the minimum machine

- Streaming and the benchmark arrive in 1.1.5 and 1.1.6; this release is the graphics presets and tuning down to the RTX 3050 floor.

- **Features:** a benchmark run (`--bench`) on fixed routes that records average and worst frame time; graphics presets Low, Medium, High, Ultra (draw distance, shadows, parked-car and tree density, detail range).
- **Fixes:** the stall while map tiles load (seen at 6 fps): mesh and collision building moved off the main thread and spread over frames; fewer draw calls per tile; levels of detail for buildings and landmarks.
- **Decision:** performance comes before new visuals from here on; any later feature that breaks the floor is cut back or made a setting.
- **Exit test:** the performance floor is met on a 3050, and this laptop holds 60 fps on High.

### 1.4.0: menu and settings

- **Features:** new main menu and pause menu; settings for graphics preset, resolution, window mode, sound volumes, controls with key rebinding, and gamepad support; settings saved between sessions.
- **Fixes:** the loading screen, re-checked at every resolution.
- **Decision:** the menu is built in Godot's own UI with the game's look; nothing copied from another game's interface.
- **Exit test:** every setting changes what it says and survives a restart.

### 1.5.0: day and night

- **Features:** moving sun and moon, sky colours, a clock on the HUD and a time setting; street lamps, shop windows and house windows lit at night; car headlights and tail lights automatic; traffic lights visible at night.
- **Fixes:** lamp positions reused as real lights without breaking the performance floor (lights pooled near the player).
- **Decision:** one in-game day lasts 48 minutes by default, adjustable in settings. Weather waits until after 2.0.0.
- **Exit test:** benchmark at midnight still meets the floor.

### 1.6.0: on foot

- **Features:** a playable character with third-person camera: walk, run, jump, step up kerbs; get in and out of the player's car and of parked cars (one key); the car stays where it is left.
- **Fixes:** collision everywhere a person can reach that a car could not (pavements, parks, piers, stadium).
- **Decision:** the character is an original simple figure built for the game; an open-licence rigged model is used only if the owner approves a specific file.
- **Exit test:** an automatic walk test crosses each town centre on foot without getting stuck, and enters and leaves a car.

### 1.7.0: pedestrians

- **Features:** people walking the pavements and footpaths, waiting and crossing at crossings, stepping back from cars; density by place and time of day; a density setting.
- **Fixes:** traffic gives way to people on crossings and brakes for anyone in the road, but can still hit someone who steps out too late.
- **Decision:** pedestrians are pooled around the player (about 150 m) and are simple figures at a distance, to hold the performance floor. Cars can hit them. Traffic never means to, but accidents happen; the player's car sends a person flying or knocks them flat (a ragdoll tumble, no blood), and they stay down for a while or are cleared away.
- **Exit test:** benchmark in Chatham High Street at midday meets the floor.

### 1.8.0: cars and traffic

- **Features:** see-through glass with an interior and right-hand steering wheel, a true driver's-seat camera, indicators and reverse lights; more vehicle types (van, bus, SUV, estate); traffic that obeys signals, give-way lines and roundabouts; better engine and road sound.
- **Fixes:** re-time every car's acceleration and top speed; traffic and parked cars use the same models.
- **Decision:** cars stay unbranded look-alikes.
- **Exit test:** each car passes the checklist in `docs/REFERENCE_AUDIT.md` section 3.

### 1.9.0: the towns finished

- **Features:** house types by era and street (terraces with bays, inter-war semis, estates), shopfront variety on every high street, garden walls, hedges and fences, more trees where the LIDAR shows them, town sounds; the remaining landmarks from the comparison list.
- **Fixes:** a second full comparison pass, town by town.
- **Decision:** this is the last content release; after it only fixes go in.
- **Exit test:** the comparison document has no open rows that can be fixed from open data.

### 2.0.0: release

- **Features:** save and continue (place, car, time of day); final menu polish; police who respond to hitting people or cars, on-foot combat, and blood as a setting that can be turned off.
- **Fixes:** everything found in a full play-through of each town on all three benchmark machines.
- **Exit test:** every line under "What 2.0.0 means" passes its test, and the performance floor is met on a 3050.

## Still to settle with the owner

- The desktop's graphics card, to set the Ultra target.
- Whether any open-licence character or vehicle models may be downloaded (asked per file when the time comes).
