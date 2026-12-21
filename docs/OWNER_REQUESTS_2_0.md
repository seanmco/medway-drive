# Owner requests for 2.0.0 (20 Dec 2026, evening)

Raised by the owner while the story-completion workflow was running. These are done in a follow-up workflow once
that one finishes, because they touch the same files (police.gd, figure.gd, car_model.gd, car_entry.gd, tile_builder.gd).

## 1. Police are too strong

"The police are too op: they drive too fast and just ram you."

- Cap police speed to what traffic of that road type can do plus a modest margin, and make them brake for corners
  and junctions like the player has to.
- Ramming only as a deliberate, telegraphed PIT-style move at a high wanted level, never at level 1 to 2; at low
  levels they follow, flash, siren, and try to box the player in when stopped.
- Losing them must be possible: line-of-sight and distance decide it, with a search phase.
- A test that measures police top speed against the player's car and counts rams per minute at each wanted level.

## 2. Realistic NPC and player models

- References: `docs/gemini/characters/player_sam.png` (the player, Sam: charcoal hoodie, dark jeans, white trainers)
  and `docs/gemini/characters/pedestrians.png` (eight varied winter pedestrians: quilted coat and shopping bag,
  tracksuit teen, hi-vis worker, long coat and scarf, flat cap and stick, office worker with lanyard, puffer jacket,
  mum with pushchair).
- Build in Blender: one shared realistic low-poly body (about 3 to 5k tris, proper proportions, hands, face shape)
  rigged to a Skeleton3D with the bones the figure rig needs, plus clothing pieces and hair styles as separate meshes
  so outfits can be mixed and tinted per pedestrian; a far stand-in beyond about 40 m.
- Walk, run, idle, sit-in-car, and the door get-in / get-out clips made in Blender (or procedurally in Godot on the
  skeleton), with crowd LOD so 80 walkers still fit the frame budget on an RTX 3050.
- The player gets its own higher-detail version from the Sam reference.

## 3. Torch and inventory

There is no inventory or torch in the game today (checked).

- An inventory (Tab or I) with slots; items: torch first, later the bag items from missions.
- Free roam: the torch can be equipped from the inventory at any time.
- Story mode: the torch, and similar kit, are only available once bought from the shop meant for it (an invented
  hardware shop; the garage system's shop UI can be reused). Some story missions (night stealth) should make buying
  it worthwhile.
- Torch: a SpotLight3D from the player's hand with a cone, shadows off on low quality, battery optional.

## 4. Terrain flush with roads everywhere

"Is there a way to run a calculation so that all terrain meets road flush with no holes or raised bits?"

- Yes: a global pass over every tile that, for each road and footway edge, samples the terrain mesh along both kerb
  lines and a verge band, and reports any gap (terrain below the road edge, a hole) or any terrain poking above the
  road surface, with its size and position. Then fix the cause in the terrain cut / verge stitching so the terrain
  meets the road edge exactly (snapping terrain vertices inside the verge band to the road edge height and blending out).
- The report runs as a tool (tools/road_terrain_check.gd) over all tiles and must reach zero gaps over 5 cm and zero
  raised bits over 5 cm, except at deliberate walls and bridges.

## 5. Old High Street dip, Rochester to Chatham

- The real High Street between Star Hill and Chatham dips down and rises again: LIDAR heights along it (tools/probe.gd)
  fall from 5.1 m at x -1388 to 1.75 m at x -1327 and x -1297, then rise to 6.3 m at x -1220. The game has this right.
- **Bug:** in the game a brick wall wedge sits across the carriageway at the bottom of the dip, about (-1330..-1305,
  615..635). Street View (Oct 2026, by eye) shows a plain two-way street there: a tall dark-brick retaining wall
  about 3 m high with black railings runs ALONG the west side, with yellow stock-brick Victorian warehouses behind it
  (one with a faded painted company sign), and modern four-storey flats in pale render and yellow brick with glass
  balconies on the east side, then older two-storey brick terraces. So the wall piece is laid across the road
  instead of along it.
- There is also a 1.2 m terrain bump at x -1309 between the two low points; check whether it is real or LIDAR noise
  and smooth it under the road if it is noise.
- Reference render: `docs/gemini/streets/old_high_street_dip.png`. Build the retaining wall with railings, the
  warehouse block and the flats in Blender from it.
- The owner's own Street View screenshots (20 Dec) add, near the bottom of the dip:
  - **The railway bridge over the High Street at St Margaret's Banks:** a riveted steel plate-girder bridge painted
    pale green, with curved arched bracing under the deck, standing on riveted green steel columns at the kerb and
    on brick abutments; a "15'6"" low-bridge warning sign on the approach; iron railings and a low brick wall along
    the raised footway beside it. The 1.2 m LIDAR bump at x -1309 is most likely this bridge, not the road:
    flatten the road under it to the dip's true low point and build the bridge over it with full clearance.
  - **The Nags Head, No. 292, on the corner of Nags Head Lane:** a white weatherboarded pub with a dark slate roof,
    black window frames, a hanging painted pub sign, a dark fascia with the name in gold, hanging baskets, a black
    railing along a raised pavement in front. A real pub, so it appears as scenery only, as the other real venue
    fascias do; never a story target.
  - **On the opposite corner:** a yellow stock-brick building with red-brick bands and a large painted wall sign
    reading "…INSTRUMENTS" (ghost sign, dark blue with white letters), and a blue "Maidstone" cycle-route sign.
  - Further on: tall brick terraces and gabled weatherboarded houses, a bus shelter by the bridge, lamp columns.
- Reference renders: `docs/gemini/streets/high_street_railway_bridge.png` and `docs/gemini/streets/nags_head.png`.
  The owner's screenshots were taken in Google Earth (Street View inside it); they are the authority over the renders.
  Gemini put the bridge's columns in the carriageway: in reality they stand at the kerb edge, so keep both lanes
  clear. The pub render shows the right style but not the real pub's exact proportions: follow the mapped
  footprint and the owner's screenshot.

## 7. Game sound and voiced story dialogue

The game has almost no sound today: only a phone ring in phone.gd and a siren flag in police.gd.

- **World and vehicle sound:** engine note following rpm and load per car style (petrol hatch, van diesel, bus, GT),
  gear changes, tyre roll and skid by surface, wind with speed, collisions scaled by impact, horn, indicator tick,
  doors opening and closing, the boat's outboard and water slap. 3D positional sound for traffic with a voice limit.
- **Town ambience:** traffic hum by road size, birds by day, gulls by the river, pub chatter near pubs at night,
  trains on the railway bridges, wind on the marshes and the estuary.
- **On foot:** footsteps by surface (pavement, grass, gravel, metal, wood), breathing when sprinting, punches,
  falls and ragdolls, weapons, police sirens with doppler, the police radio, a busted sting.
- **Interface and story:** menu clicks, mission passed and failed stings, phone ring and text pings, and an in-car
  radio with invented stations playing original music (no real songs, no real station names).
- **Voiced dialogue:** every story `say` line, scene line and phone call gets a voice, one distinct British voice
  per character, matching cast.json; lines are pre-rendered to .ogg files at build time from the mission data, so a
  changed line is re-voiced by re-running the tool; subtitles stay as they are. Phone calls are filtered to sound
  like a phone; in-car talk sounds like it's in the car.
- **Sources:** sounds made procedurally where they can be (engine, wind, tyres), the rest from CC0 sound libraries
  only, with a credits file. Voices from a local text-to-speech engine with British voices (this PC has Hazel,
  George and Susan; a neural engine sounds far better and needs the owner's OK to download).
- Volume sliders for master, music, effects, voices; a mute-when-unfocused option.
- **Sound effects downloaded (20 Dec 2026):** Kenney's CC0 packs in `third_party/sfx/` (unzipped): impact-sounds
  (130), interface-sounds (100), rpg-audio (52, includes footsteps, doors, cloth, metal), ui-audio (52). 334 sounds,
  all CC0 (licence file inside each pack). Copy only the sounds used into `assets/sfx/`, converted to .ogg, and credit
  Kenney in the credits screen. Nothing here covers engines, tyres, wind, sirens, birds, gulls or traffic hum: make
  those procedurally (AudioStreamGenerator or baked from synthesis), or ask the owner before downloading more.
- **How the voices are made (set up 20 Dec 2026):**
  - Piper 2023.11.14-2 and six British voices are in `third_party/tts/` (ignored by Godot and git). Usable licences
    only: vctk, aru, alba (CC BY 4.0), northern_english_male, southern_english_female (CC BY-SA 4.0), cori (public
    domain). The voice configs come from the piper-voices `v1.0.0` revision, because the current ones break the 2023
    binary. Credits for each must go in the game's credits file.
  - `tools/voices/make_refs.py` makes an 18-second reference clip per character (`tools/voices/refs/`) and checks its
    pitch matches the character's gender; all 18 pass.
  - The owner's Voice Studio (running locally; see its `/api/state`) now has one profile per character named
    "Medway Drive · <name>"; their ids are in `tools/voices/profiles.json`. Generate each line with
    `POST /api/jobs` {profile_id, title, text, settings: {model_id: "v3", render_device: "cuda"}}, wait for
    `status: complete`, then fetch `files/narration.wav` and `files/quality.json` (speech-recognition wording check;
    re-render any sentence it flags). Test lines for Kit, Sam, Mags, Brice and Havisham passed the wording check and
    kept their pitch. CPU takes 35 to 127 s a line; use the GPU. At most 10 jobs may be queued.
  - The owner's existing profiles are their own recordings and may be used; the two profiles cloned from real
    actors may not, whatever the owner's fair-use view (the game's no-real-people rule).
  - Write a tool that reads every `say`, scene and phone line from the mission data, voices any line whose text
    changed (hash in a manifest), converts to .ogg, and stores it under `assets/voice/<mission>/<line>.ogg`, with the
    phone filter (band-pass 300 to 3400 Hz) applied at playback rather than baked in.

## 8. Mission 1: Kit vanishes when Sam gets in the car

Owner asked whether the talk at the start of the story is a phone call. It isn't meant to be: mission 1 opens with
a text from Kit, then Kit meets Sam at Strood station and rides with Sam. But step 10 of data/story/story_01.json
removes Kit's figure when Sam gets in the driver's seat, so all of Kit's lines during the drive come from nobody and
read like a phone call. Fix: Kit gets in the passenger seat (using the new door and get-in animation), stays visible
during the drive, and gets out with Sam on the Esplanade. Check every mission for the same "actor removed but still
talking" problem; a test should flag a `say` from a character who is neither present, in the car, nor on the phone.

## 6. Car doors and getting in and out

- Car models get separate driver and passenger doors that hinge open (CarModel styles), shared by traffic, parked
  cars and the player's car.
- Get-in: walk to the door, door opens, figure steps in and sits, door closes, then driving starts. Get-out is the
  reverse. About 1.5 s each, cancellable by pressing again; dragging a driver out of a traffic car uses the same door.
