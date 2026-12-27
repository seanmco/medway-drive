# Medway Drive credits

<!-- The game's Credits screen (main menu) shows data/credits.md, a copy of this file: docs/ is not exported.
     Copy this file over data/credits.md after any change. -->

## Sound effects

Footsteps, impacts, punches, falls, door latches and interface clicks in `assets/sfx/` come from these packs by
**Kenney** (www.kenney.nl), released under **Creative Commons Zero (CC0 1.0)**. Credit is not required by the
licence, but it is given gladly. Thank you, Kenney.

- Impact Sounds (footsteps on concrete, grass, wood and carpet; metal, glass, wood, soft and punch impacts)
- RPG Audio (gravel footsteps, metal latch and click)
- Interface Sounds (menu clicks, select, back, confirmation, error, switch, toggle, scroll)

The original packs and their licence files are kept in `third_party/sfx/` (not shipped). Only the files the game
uses are copied into `assets/sfx/`, unchanged.

## Procedural sound and music

Every other sound in the game is made from scratch by the game's own code (`scripts/audio/synth.gd`,
`scripts/audio/music.gd`, baked by `tools/audio_bake.gd` into `assets/audio/`): car, van, bus, GT, supercar and
outboard engines, tyres, skids, wind, horn, indicators, sirens, police radio chatter (bleeps and static, no
voices), phone ring and text ping, the mission passed, failed and busted stings, the traffic hum, birds, gulls,
pub chatter, trains and marsh wind.

The three radio stations (Tideline 97.3, Slipway Soul 101.9 and Hulk Beats 88.6) are invented, and their music is
composed procedurally by the game. No real songs, artists or stations are used.

## Sounds of places

The sounds of streets, water, woods, stations, factories and weather (`assets/audio/pl_*.ogg`) were made for this game
by its own code (`tools/place_sounds.cs`). Most are pure synthesis: sine waves, filtered noise and simple models of
bells, bubbles, engines and struck metal. Shop and house doors, gates, creaks, pallets, dropped metal, footsteps in mud
and on shingle, and the car's handbrake, belt and gear stick are layered from altered recordings in **Kenney**'s Impact
Sounds and RPG Audio packs (CC0 1.0, see above). The crowds are made by the code from buzzes and filters: no real voice
was recorded or used, and they say no words. The bells, the station chime, the ice-cream van's tune and the bass line
behind the bar door are the game's own.

## Voices

The story's spoken lines were rendered through the owner's own Voice Studio, from one "Medway Drive" character
profile per speaker. Each profile's reference clip was made with the Piper text-to-speech engine
(github.com/rhasspy/piper) from these British voices:

- vctk (en_GB-vctk-medium): Creative Commons Attribution 4.0 (CC BY 4.0); dataset: CSTR VCTK Corpus,
  University of Edinburgh (datashare.ed.ac.uk/handle/10283/3443)
- aru (en_GB-aru-medium): CC BY 4.0; dataset: ARU speech corpus, Acoustics Research Unit, University of
  Liverpool
- alba (en_GB-alba-medium): CC BY 4.0; dataset: University of Edinburgh (datashare.ed.ac.uk/handle/10283/3270)
- northern_english_male (en_GB-northern_english_male-medium): Creative Commons Attribution-ShareAlike 4.0
  (CC BY-SA 4.0); dataset: OpenSLR 83, crowdsourced high-quality UK and Ireland English dialect speech
- southern_english_female (en_GB-southern_english_female-low): CC BY-SA 4.0; dataset: OpenSLR 83
- cori (en_GB-cori-high): public domain; voice by Bryce Beattie from LibriVox recordings

No voice is cloned from a real actor. The characters are invented.

## Map data

Streets and buildings: © OpenStreetMap contributors, Open Database Licence (ODbL).

Ground heights: contains Environment Agency information © Environment Agency and/or database right, and OS data
© Crown copyright and database right 2026 (Open Government Licence).
