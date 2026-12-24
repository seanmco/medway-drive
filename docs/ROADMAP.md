# Medway Drive: road to 2.0.0

Written 19 Dec 2026; stages 1.2.0 to 2.0.0 revised 20 Dec 2026 after Gemini's review. One release per stage, each small enough to test and publish on its own.
Every release must pass the full drive test and is published only with the owner's go-ahead.

## What 2.0.0 means

- Walk around on foot, get in and out of cars, pedestrians on the pavements, traffic on the roads.
- A day and night cycle.
- A new menu with a settings screen.
- Correct landmarks, bridges and street detail in every town.
- Every road built and visible: none below the grass or under a building.
- **The centrepiece:** story mode, "Countless Stones": all fifteen missions, the town characters and the side jobs in `docs/STORY_MODE.md`, playable start to finish and saved between sessions.
- Smooth play. Minimum target: RTX 3050 at 1080p. This laptop and the owner's desktop are the higher-end benchmarks.

## Standing decisions

| Decision | Choice | Why |
|---|---|---|
| What "like GTA" covers | How it plays: open world, on foot and driving, entering cars, pedestrians, traffic, day and night, camera and controls. Not its name, characters, art, music, map or look | The game stays Medway with its own art |
| Combat, blood, police | Added in the 2.0.0 release itself, after walking, entering cars and pedestrians work | Owner's call, 19 Dec: these come last |
| Where geometry comes from | Open data only: OpenStreetMap, Environment Agency LIDAR and aerials, Wikimedia Commons. Google, YouTube and photos are looked at by eye to judge the look | Google's terms forbid copying, and the game is public |
| Downloaded models or sounds | Only CC0 or similarly open files, each one approved by the owner first (name, source, size) | Standing rule for this project |
| Foundations before story | A mission is only built on systems that have already passed their own exit test; each release's world and system work comes first and its story content last | The story is the most important part of 2.0.0 and can only be as good as what it stands on |
| Story mode | Built up release by release from 1.4.0, each release adding the missions its new systems allow; finished in 2.0.0 | Owner's call, 20 Dec 2026: story mode is part of 2.0.0, not after it |
| Story characters | Invented, including the town characters; no real living people, real firms or real businesses as targets, even under changed names. Gillingham FC appears only as the home side at Priestfield, its fans never in a fight or crime | The game is public; real people and groups have not agreed to be in it |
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

| Release | Key area 1 | Key area 2 | Mission locations made ready (a release ahead of their missions) |
|---|---|---|---|
| 1.2.0 | Chatham station: New Road (A2) over Railway Street, the junction and the retaining walls | Hoo St Werburgh, the whole village (plus the Medway Maritime Hospital entrance roundabout, reported by the owner) | |
| 1.3.0 | Rochester High Street, Eastgate House to the bridge | Strood town centre and the station approach | Strood station and the Esplanade (mission 1), done |
| 1.4.0 | Chatham High Street and the Pentagon | Gillingham High Street and the station | Waghorn's statue (mission 2); Priestfield, Redfern Avenue and the Strand (11, Cup Run) |
| 1.5.0 | ME7 5JG: York Avenue, Brompton Academy, the hospital and its wall | Rainham centre and the station | The Cooling marshes, Egypt Bay and the Hoo lanes, with drivable tracks to the shore (3, 5) |
| 1.6.0 | Chatham Dockyard | Upnor and Lower Upnor | Medway City Estate and the warehouse (4); the Dockyard and Upnor also serve 10 and 13 |
| 1.7.0 | Rochester Castle and Cathedral precinct, Rochester Bridge | Luton Arches, Chatham Hill and Luton | Fort Amherst and the Great Lines (9); Havisham's street in Rochester (7); the castle serves 8 |
| 1.8.0 | Isle of Grain and Allhallows | Walderslade and Lordswood | Blue Bell Hill, the A229 and Kit's Coty (12, 14, 15) |
| 1.9.0 | Twydall and Hempstead | Frindsbury, Wainscott and Cliffe Woods | The Frindsbury scrapyard (Cup Run); a last check of every mission location |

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
| Missions | 0.5 ms CPU | Steps and triggers checked a few times a second, mission characters from the pedestrian pool, at most 12 fighters at once in a brawl |
| Menus | negligible | Hidden when not open |
| Sound | 0.3 ms CPU | All players pooled and made at start; 8 traffic engine voices within 70 m, 3 sirens, 6 ambience beds, loops stopped when silent (`audio_test`: about 25 to 45 us a frame) |

Measured in 2.0.1 (24 Dec 2026) on this laptop's RTX PRO 2000, not a 3050. Frame times are held at 60 fps by v-sync, and the time on the graphics card was not measured per system, so this does not show that the 3050 budget is met.

| System | Ceiling | Measured in 2.0.1 |
|---|---|---|
| World | under 2,000 draw calls | Peak 1,561 on High, 1,095 on Low (whole scene); 1,458 MB of video memory on High, 978 MB on Low |
| Traffic | 2 ms CPU | 1.0 to 3.0 ms a step in the windowed autotest with 39 to 60 cars; single steps of 4 to 8 ms seen by the traffic testers. **Not reliably inside the ceiling** |
| Pedestrians | 2 ms CPU | Crowd tick 0.09 to 0.17 ms on average, worst 1.2 ms, in the windowed autotest with 80 walkers on Low. A worse tick of 4.5 ms was seen in a tester's run on a busy machine |
| Everything else | see above | Not measured again in 2.0.1 |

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

Done so far (20 Dec 2026):
- **Graphics presets** Low, Medium, High (default) and Ultra, in the menu, on the F key and saved in
  `user://settings.cfg`; Low and Medium render at 67% and 80% with FSR 1 upscaling. If the game is slow for long
  it steps down one preset by itself and says so.
- **Slow-frame trace:** any frame over 100 ms prints which stage took the time. On this laptop the stalls come from
  waits on the graphics card (another copy of the game was open), not from the game's own code.
- **Key areas, three rounds each, checked against Street View, the aerial view, Wikipedia and Gemini**
  ([log](DEV_1_3_0.md)): Rochester High Street (Corn Exchange and its clock, painted shopfronts, wall-bracket
  lanterns, bunting, red-brown block paving, bins and benches, paving up to the shop doors) and Strood town
  centre (terraced shops with pitched roofs, paving and car parks instead of grass, street trees, signal crossings
  with zig-zags).

Published 20 Dec 2026. Moved to 1.4.0: multimeshes for parked cars and lamps, the distance rings for landmarks,
the 4 GB video memory check, and a benchmark with no other copy of the game running.

### 1.4.0: menu and settings

- **Features:** new main menu and pause menu; settings for graphics preset, resolution, window mode, sound volumes, controls with key rebinding, and gamepad support, saved in one settings file. The settings for later features (time of day speed, pedestrian density, blood) are put in now and switched on as each feature arrives.
- **Carried from 1.3.0:** multimeshes for parked cars and lamps; the distance rings for landmarks; the 4 GB video memory check; a clean benchmark with nothing else using the graphics card.
- **Fixes:** the loading screen, re-checked at every resolution; switching between keyboard and gamepad mid-game; stick dead zones.
- **Decision:** the menu is built in Godot's own UI with the game's look; nothing copied from another game's interface. Every action goes through the input map, never a hard-coded key.
- **Story:** the main menu offers Story and Free Roam; a subtitle setting and three story save slots are put in now. Music is original or open-licence, each track approved by the owner. The save file has a version number from the first release that writes it, and each later release upgrades older saves instead of breaking them. The sound mixer (buses for music, cars, voices, world) is set up here.
- **Exit test:** every setting changes what it says and survives a restart.

Done so far (20 Dec 2026): one versioned settings file (`scripts/settings.gd`; files from earlier releases are
upgraded, not reset), three versioned story save slots, sound buses (Music, Cars, Voices, World) at saved volumes,
and on the menu a Free Roam / Story switch, the story's slots, a volume slider and a subtitles setting. The
garbled copyright sign in the credits is fixed. `--menushot` saves pictures of the menu for each release's checks. Then: a pause
menu (Esc or Start) and a settings screen (display, sound, controls) reached from the menu or the pause menu; every
control goes through the input map, keys can be rebound and the gamepad dead zone set. The carried 1.3.0 items are
settled: parked cars, trees and lamp columns were already batched, landmarks now have distance rings, peak video
memory is 984 MB, and with the other copy of the game closed all three presets pass the benchmark. Key areas:
Chatham and Gillingham pedestrian High Streets paved and furnished, and the Thomas Waghorn statue built
([log](DEV_1_4_0.md)). Moved to 1.5.0: the loading screen re-checked at every resolution.

### 1.5.0: day and night

- **Features:** moving sun and moon, sky colours, a clock on the HUD and a time setting; street lamps, shop windows and house windows lit at night; car headlights and tail lights automatic; traffic lights visible at night.
- **Fixes:** windows glow through their material (no light cost); real lamp light comes from a pool of at most 32 shadowless lights moved to the lamps nearest the camera.
- **Decision:** one in-game day lasts 48 minutes by default, adjustable in settings. Weather waits until after 2.0.0.
- **Story:** the mission system, written as data (steps, map markers, checkpoints, timers, dialogue as subtitles, payouts and money), with times of day so missions can be set at night. A scene director for story scenes (camera moves and blends, subtitles, characters walking to marks), so missions 1 to 3 have their scenes ready when they arrive. The collision layers are fixed once and written down (cars, people, ragdolls, climbable edges, water, sight lines, shots) so later systems never hit the wrong shapes. Story progress saved after every mission and checkpoint (whole-game save and continue still comes in 2.0.0); a phone for calls and texts from the cast; an automatic mission play-tester that drives each mission's steps the way the drive test drives routes. First playable jobs that need only driving: taxi and delivery side jobs across all seven towns and Mags's marsh deliveries against the tide clock.
- **Exit test:** benchmark at midnight still meets the floor.

### 1.6.0: on foot

- **Features:** a playable character with third-person camera on a spring arm (does not pass through walls): walk, run, jump, step up kerbs; get in and out of the player's car and of parked and traffic cars with one key; the car stays where it is left. Interaction prompts (walk up, press E, hold bar) and carrying things in a bag or with two hands, which slows the player; built general so story missions can use them later.
- **Fixes:** before getting out, the game checks the driver's side for room and uses the other side or the roof line if it is blocked; collision everywhere a person can reach that a car could not (pavements, parks, piers, stadium).
- **Decision:** the character is an original figure built for the game, animated with a state machine (idle, walk, run, jump, enter, exit); an open-licence rigged model is used only if the owner approves a specific file.
- **Story:** first, the character pipeline is fixed: one skeleton for every person in the game, an animation tree, and hand and foot points for holding things, climbing and car doors, so carrying, climbing, fighting and shooting later all use the same rig. Footsteps that sound right on tarmac, paving and grass. Then the van and minibus the story needs from here on (moved forward from 1.8.0). Act 1 missions 1 to 3 (Home Again, The Cone, Mags); in The Cone the police are a scripted patrol car, not the wanted level, which arrives in 2.0.0: walking, prompts, climbing and the first carry-and-load job; the cast's first original character models (Sam, Kit, Mags).
- **Exit test:** an automatic walk test crosses each town centre on foot without getting stuck, and enters and leaves a car parked against a wall; missions 1 to 3 finish on an automatic play-test from every checkpoint.

### 1.7.0: pedestrians

- **Features:** people walking the pavements and footpaths, waiting and crossing at crossings, stepping back from cars; density by place and time of day; the density setting goes live.
- **Fixes:** traffic gives way to people on crossings and brakes for anyone in the road, but can still hit someone who steps out too late.
- **Decision:** pedestrians follow a walking graph built from the map's pavements, footpaths and crossings in each tile, not a navigation mesh baked at run time (too slow for streamed tiles). They are pooled around the player (about 150 m) and are simple figures at a distance.
- **Story:** characters who stand, talk and walk with the player, built on the pedestrian system: the town characters (Tay on the Way, Dex Reacts, Petal Pete, Lend-a-Quid Len), the Gate Lads and match-day crowds at Priestfield; a hard cap on characters: full figures within about 40 m, simple shapes beyond, sight cones checked only near the player, crowds counted in the pedestrian budget; engine sounds and the sound of each town; being seen by characters (sight cones, reused later for stealth), needed for mission 6 (Ghost Walk, follow without being seen); cyclists who ride the road graph, for Petal Pete; the Cup Run side jobs; Petal Pete's shortcuts and Len's tips.
- **Exit test:** benchmark in Chatham High Street at midday meets the floor; the Cup Run and mission 6 play-tests pass.

### 1.8.0: knocks, ragdolls and traffic

- **Features:** cars can hit pedestrians. Traffic never means to, but accidents happen; the player's car sends a person flying or knocks them flat. On impact the walker becomes a ragdoll pushed by the car's speed; they stay down for a few seconds, then get up or are cleared. Traffic obeys signals, give-way lines and roundabouts; more vehicle types (van, bus, SUV, estate).
- **Fixes:** at most 8 ragdolls at once, pooled, so physics never spikes; re-time every car's acceleration and top speed; traffic and parked cars use the same models.
- **Decision:** no blood until 2.0.0; cars stay unbranded look-alikes.
- **Story:** melee combat with fists only (punch, shove, block, grab, knock down, recover), using the ragdolls for knock-downs; rival crews (Lantern Boys, Brook End Lot) as groups that fight the player and each other; boats for mission 5; interiors as small separate scenes loaded behind doors, with their own lighting so the outdoor sun stays out, and their own navigation for characters indoors (the pavement graph does not go inside); the warehouse interior for mission 4 (brought forward from 1.9.0); pooled impact sounds; a garage to keep and buy cars with mission money. Rivals fight with fists until 2.0.0. Missions 4 and 5 (Sales Centre with the Lantern Boys turning up mid-job, Low Tide) and the brawl half of mission 11.
- **Exit test:** a scripted test drives through a crowd and the worst physics frame stays under the floor; a 12-fighter brawl stays inside the floor; each car passes the checklist in `docs/REFERENCE_AUDIT.md` section 3.

### 1.9.0: the towns finished and close-up look

- **Features:** house types by era and street (terraces with bays, inter-war semis, estates), shopfront variety on every high street, garden walls, hedges and fences, more trees where the LIDAR shows them, town sounds; the remaining landmarks from the comparison list. Car interiors with right-hand steering wheel, see-through glass, a driver's-seat camera, indicators and reverse lights. A close-up pass now the player can walk up to buildings: contact shadows, ambient occlusion and texture detail tuned on foot.
- **Fixes:** a second full comparison pass, town by town; slow landmark models built ahead of time and loaded in the background.
- **Decision:** this is the last content release before 2.0.0; after it only fixes and the 2.0.0 features go in.
- **Story:** walk-in interiors for the rest of the missions (Havisham's house, the Fort Amherst tunnels, the castle walls and Upnor), stealth with guard rounds, climbing; Act 2 missions 7, 8 and 9 and Act 3 mission 13; the ghost characters (the Lady on the Walls, the soldier, the boy at Upnor, the Hitchhiker) and the ghost-hunt side jobs.
- **Exit test:** the comparison document has no open rows that can be fixed from open data, and the floor still holds; every mission so far passes its play-test.

### 2.0.0: release

- **Features:** police who respond to hitting people or cars, with a wanted level that rises and falls, pooled police cars that chase by line of sight and lose you when you hide; on-foot combat (aimed hits with cooldowns); blood as a setting that can be turned off, using a small pool of marks; save and continue (place, car, time of day); final menu polish.
- **Fixes:** everything found in a full play-through of each town on all three benchmark machines.
- **Decision:** police, combat and blood come last because they need everything before them (on foot, pedestrians, ragdolls, settings).
- **Story:** ranged combat arrives with the police, and the rivals in Sales Centre and the Dockyard Job are given it (Gillingham Front stays fists only). The rest of the story, now police and the wanted level exist: missions 10 (the Dockyard Job, switching between Sam and Kit), the chase half of 11, 12, 14 and 15 and the epilogue; story saves; a full play-through.
- **Exit test:** every line under "What 2.0.0 means" passes its test, the whole story plays through on all three benchmark machines from a fresh save, and the performance floor is met on a 3050.

#### Status, 21 Dec 2026 (story completion build, version 2.0.0, not published)

1.9.0 was published as the last release before 2.0.0. The integration build of 20 Dec joined five pieces of work
(driving and performance, controls, collision and police, story, landmarks); the story completion build of 21 Dec
adds missions 4 to 15, the epilogue, ghost hunts, turf runs and the systems they need (interiors, boats, stealth,
ghosts, crews, the lock-up, car damage). Logs: [DEV_1_4_0.md](DEV_1_4_0.md#200-integration-20-dec-2026-not-published)
and [DEV_1_4_0.md, 2.0.0 story completion](DEV_1_4_0.md#200-story-completion-21-dec-2026-not-published).
The exit test is **not** met yet (no hand play-through on the three benchmark machines, no 3050 measurement), so
2.0.0 is not ready to publish.

| "What 2.0.0 means" | Status (2.0.1 final test, 24 Dec 2026; log: [DEV_1_4_0.md, 2.0.1](DEV_1_4_0.md#201-24-dec-2026-not-built-or-published)) |
|---|---|
| On foot, getting in and out of cars, pedestrians, traffic | Done in the automatic tests and in pictures: Blender characters for Sam, pedestrians, crews, police on foot, ghosts and ragdolls (`figure_test`, `crowd_test`); doors open and shut round a 1.5 s get-in clip, Kit rides in the passenger seat (`car_entry_test`, `car_doors_test`); `traffic_test`, `--onfoot` pass. Not yet played by hand. Ragdoll shoulders and knees are approximate, hand props do not swing |
| Day and night cycle | Done |
| New menu with a settings screen | Done: rebindable actions with a clash check (`controls_test`), settings survive a restart (8 of 8, upgrade 6 of 6), Sound tab with five sliders, credits screen |
| Correct landmarks, bridges and street detail in every town | Partial. Fixed in 2.0.1: Rochester Castle's curtain wall (solid, with its parapet), the paving shards on the Old High Street, Railway Street's ground, two interior fronts. `road_terrain_check` lists 25 spots over 5 cm without a written reason (2,738 in 2.0.0; owner's target: zero). Still wrong: a trench inside the castle's west wall, a few pavement slivers at the Alexandra junction, scalloped grass edges by some roads, railway parapets crossing the tracks on the Strood side. The interior doors are panels on generic buildings |
| Every road built and visible | Done on the drive tests (seed 1504: 64 of 64; the one failure in the first run was the test's own loading limit) |
| Story mode, all fifteen missions | **Built and passing headless, not yet played by hand.** All missions and side jobs pass the mission play-tester (64 of 64); a headless whole-story play-through from a fresh save passes (180 checks); every line is voiced (529 of 529, `voice_test` passes); nobody speaks who is not there (`talk_presence_test`, 123 lines). Nothing has been played through in the windowed game |
| Police, wanted level, ranged combat, blood setting, save and continue | Done headless; `police_feel_test` passed 5 of 5 runs (its police generator is now seeded). A police chase is seen in pictures. Police look-ahead steering is still untested by hand |
| Smooth play on an RTX 3050 at 1080p, 45 fps | **Not measured on a 3050.** On this laptop all five 2.0.1 benchmark runs pass the 100 ms gate: 60 fps (the v-sync limit) on Low and High, worst frame 30 ms on High in three runs and 38 ms at midnight on Low, none over 50 ms |

## How the work runs from 20 Dec 2026

The owner now tests only 2.0.0. The stages 1.4.0 to 1.9.0 stay as internal milestones: each one still gets the full
automatic checks (drive suite with a new seed, benchmarks on all presets, turning test, grade check, settings check,
exe smoke test) and a log in `docs/DEV_x_y_z.md`, but nothing is published until 2.0.0, and 2.0.0 is published only
on the owner's yes.

## Blender asset track (all stages)

From 20 Dec 2026 buildings and street furniture are modelled in Blender, from the owner's Gemini reference renders
(`docs/gemini/`) and Google Maps / Street View by eye. Each model is a Python script under `tools/blender/` run headless
(`build_assets.py` for the shared set, one script per landmark such as `alexandra.py`), exported to
`assets/models/*.glb` with a preview in `tools/blender/previews/`. Material names are the game's own material keys,
so every model takes the world-projected textures; parts named `tint_*` (doors, garden walls, bins) are tinted per
house so a repeated model does not look copied. Repeating models are placed as multimeshes with a flat stand-in
beyond about 180 m.

| Set | Models | Used for | Stage |
| --- | --- | --- | --- |
| Houses | Victorian terrace pair, end-of-terrace house, 1930s semi pair (done); Gillingham shop-house, corner pub | generic `building=house/terrace/semidetached` footprints matched by size and era (OS age data where mapped, else street pattern) | 1.5.0 to 1.9.0, town by town |
| Gillingham urban and industrial | corner pub, shop with flat over, engine shed, brick warehouse, bus shelter, pillar box, Belisha beacon, bins, telegraph pole | Gillingham, Brompton and Chatham back streets; props along every street | 1.5.0 (props), 1.9.0 (buildings) |
| Chatham dockyard and defence | covered slip, Ropery storehouse, dockyard guard house, Fort Amherst bastion and sally port, slipway and brick paving tiles, maritime props | the Historic Dockyard and Fort Amherst (story missions 10, 13) | 1.8.0 to 1.9.0 |
| Rochester historic | timber-framed jettied house, Georgian clock building, gatehouse, shopfronts, Victorian lamp, benches, bollards, setts | Rochester High Street (story missions 7 to 9) | 1.9.0 |
| Landmarks | Alexandra (done), the old fire station (Tap 'n' Tin, Gurkha Fire), Wickes, Gillingham Tesco Extra, the castle keep (done), Priestfield stand and floodlights (done), the parish church | replacing box-built landmarks one by one | every stage |
| Roads and roundabouts | lamp column and guard railing (done), chevron boards, keep-left bollards, signal heads, crossing beacons, gantries, cones, barriers | dressing the generated roads, roundabouts and crossings | 1.5.0 (lamps light at night), 1.8.0 (traffic signals) |

## Story mode by 2.0.0 ("Countless Stones")

The owner's request of 20 Dec 2026: a full story mode with missions played like the heist clip they sent (walk up to
loot, prompts, carry it out, load a van, rivals arrive mid-job, get away), a cast drawn from Medway's folklore,
town characters, and a fists-only street brawl in Gillingham. Script, cast and rules: [`STORY_MODE.md`](STORY_MODE.md).
It is built up inside the stages above and finished in 2.0.0:

| Release | Systems it adds for the story | Story content playable |
|---|---|---|
| 1.4.0 | Story and Free Roam on the menu, subtitles, save slots, approved music | None yet |
| 1.5.0 | Mission system as data, markers, checkpoints, money, story progress saves, the phone, the mission play-tester, missions at night | Taxi, delivery and marsh side jobs |
| 1.6.0 | Prompts, carrying, climbing, van and minibus, first character models | Missions 1 to 3 |
| 1.7.0 | Talking characters, sight cones, cyclists, crowds, match days | Mission 6, the Cup Run, the town characters |
| 1.8.0 | Fist fights, rival crews, boats, the warehouse interior, the garage | Missions 4, 5 and the brawl in 11 |
| 1.9.0 | Other interiors, stealth, ghosts, car interiors (for the Hitchhiker), one shared cockpit per car class shown only when the camera is close | Missions 7, 8, 9, 13 and ghost hunts |
| 2.0.0 | Police, wanted level, ranged combat, whole-game saves | Missions 10, 11 (chase), 12, 14, 15, epilogue |

- **Decision:** missions copy how the clip plays, never another game's names, characters, art, music or map.
- **Decision:** characters are original models; dialogue is written as subtitles first, and voices are a separate
  decision for the owner.
- **Decision:** if a stage runs long, its story content moves to the next stage rather than holding up the
  release; 2.0.0 is not published until the whole story plays through.
- **Decision:** public releases play the story in order, as far as it is complete; missions built ahead of their
  place in the story (such as 13 in 1.9.0) open in a "Preview" list instead, and join the story when the missions
  before them exist.

### Plan check (20 Dec 2026)

Each mission was checked against the release that brings it, for every system and place it needs. Found and fixed:

| Gap | Fix |
|---|---|
| Missions 3 and 4 and the Cup Run need a van and minibus, but vehicle types came in 1.8.0 | Van and minibus moved to 1.6.0 |
| Mission 2 needed the police, which come in 2.0.0 | A scripted patrol car instead |
| Mission 4 needs the warehouse interior, but interiors came in 1.9.0 | That interior moved to 1.8.0 |
| Mission 6 needs characters who can see the player, but stealth came in 1.9.0 | Sight cones moved to 1.7.0 |
| Petal Pete rides a bike, and nothing rode bikes | Cyclists added to 1.7.0 |
| Story progress could not be saved until 2.0.0, though missions arrive from 1.5.0 | Story progress saves in 1.5.0 |
| Missions had no automatic test | A mission play-tester in 1.5.0, before the first mission |
| Mission money had nothing to spend it on | A garage in 1.8.0 |
| The clip's rivals are armed, but only fists existed before 2.0.0 | Fists until 2.0.0, then ranged combat for the heists; the Gillingham brawl stays fists only |
| Mission places (marshes, Medway City Estate, Fort Amherst, Blue Bell Hill, Kit's Coty) were not in any key area | Each made ready a release before its mission (table above). All are on the map |
| Missions built out of story order would break the story | The Preview list |
| No animation pipeline before the on-foot and fighting systems (Gemini) | One skeleton and animation tree fixed at the start of 1.6.0 |
| Interiors had no loading, lighting or indoor navigation plan (Gemini) | Interiors as separate scenes behind doors with their own light and navigation, 1.8.0 |
| No scene director for story scenes before the first missions (Gemini) | Scene director in 1.5.0 |
| Sound was not on the plan (Gemini) | Mixer 1.4.0, footsteps 1.6.0, engines and towns 1.7.0, impacts 1.8.0 |
| Climbing, boats, ragdolls, sight lines and shots could collide wrongly (Gemini) | Collision layers fixed and written down in 1.5.0 |
| Saves from earlier releases would break (Gemini) | Versioned save file from 1.4.0 |
| Match-day crowds could break the floor on a 3050 (Gemini) | Hard character cap and simple figures beyond 40 m in 1.7.0 |
| Car interiors could cost too much before the 2.0.0 chases (Gemini) | One shared cockpit per car class, shown only up close |
## Still to settle with the owner

- The desktop's graphics card, to set the Ultra target.
- Whether any open-licence character or vehicle models may be downloaded (asked per file when the time comes).
