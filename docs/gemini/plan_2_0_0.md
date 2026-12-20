# Gemini Helium: how best to reach 2.0.0 (asked 2026-12-20)

Asked for the best Godot 4.8 technique, main pitfall and RTX 3050 budget for each 2.0.0 goal, and a build order. Summary in our words, with what we did with it.

| Goal | Suggested technique | Pitfall it warned about | Used? |
|---|---|---|---|
| Roads always visible | Fixed height order by road class, flat junction surfaces, road buffer that keeps grass and buildings off | Flicker at junctions, thin slivers after cutting | Yes, in 1.1.8 and 1.2.0 |
| Realistic look | Pre-built landmark models loaded in the background, three distance rings, contact shadows and ambient occlusion, texture streaming | Running out of video memory on a 4 GB card | Rings and pre-building yes; texture streaming only once confirmed in Godot's own docs |
| Day and night | One sun, sky shader, emissive windows, a pool of about 32 shadowless lights moved to the nearest lamps | Hundreds of real lights with shadows | Yes, 1.5.0 |
| Menu and settings | Godot UI, one settings file, input map rebinding, gamepad detection, presets including FSR | Hard-coded keys, dead zones, switching devices | Yes, 1.4.0 |
| On foot | CharacterBody3D, spring-arm camera, AnimationTree state machine, room check before getting out | Getting out into a wall | Yes, 1.6.0 |
| Pedestrians and ragdolls | Walkers on a pavement graph rather than a run-time navigation mesh; pooled; ragdoll on impact with the car's push, at most 6 to 8 at once | Dozens of ragdolls at once spiking physics | Yes, 1.7.0 and 1.8.0 (cap 8) |
| Police, combat, blood | Wanted-level state, pooled police cars chasing by line of sight, aimed hits with cooldowns, pooled blood marks (about 30) behind a setting | Unbounded marks, allocating ray queries every frame | Yes, 2.0.0 |

Its build order: world and streaming, then the performance floor, menus, day and night, on foot, a close-up visual pass, pedestrians, ragdolls, and police/combat last.
Our order matches, except the close-up visual pass is folded into 1.9.0 (so the ten-release count stays) and ragdolls share 1.8.0 with traffic rules.
Its total estimate was 15 to 19 ms a frame with everything on, under the 22 ms floor; the per-system ceilings are in the roadmap.
