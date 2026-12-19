# Medway Drive 1.1.4.5 handoff

Start here. This is a source checkpoint toward 1.1.5, based on public commit fe5ccfc29dc6a19bbef69020e4e523794b3d3786. The live release remains 1.1.4. Keep the release gates and open-data policy in [ROADMAP.md](ROADMAP.md). The older README-HANDOFF.md describes the pre-publication project and is historical.

## Verified checkpoint results

The Windows build passed [eight targeted drives](bridges/DRIVES_1145.md) including both previous failures. It also passed all 16 support checks on the four M2 and HS1 paths, and the navigation regression passed in Godot. The accelerated eastbound New Road run waited 2.322 seconds for the next tile. Review the [six current screenshots](COMPARE.md) before editing the models. A full suite rerun after the fixes is pending.

The 1920 × 1080 benchmark ran on the laptop's RTX PRO 2000 Blackwell GPU. Both drives completed. The 100 ms performance gate **failed** after batching.

| Route | Mean ms | 95th percentile ms | Worst ms | Frames above 100 ms | Peak measured upload slice ms |
|---|---:|---:|---:|---:|---:|
| M2 | 17.06 | 20.96 | 483.81 | 6 | 59.73 |
| Rochester | 18.75 | 23.42 | 396.11 | 10 | 387.95 |

Measure per-frame timings for worker completion, scene-tree attachment, collision registration, shader compilation, landmark construction and tile removal. The upload timer begins after roads are attached. Its peak alone does not explain the M2 stall. Benchmark the same routes without other test jobs running. Preserve the functional fixes even if tuning the graphics.

## What changed in GitHub history

| Commit | Content | Implication |
|---|---|---|
| 45c9c0ee | Initial repository | README only. |
| 0574770c | 1.1.1 project, processed mapping, tools, updater and tests | Reuse the processed survey. Source and playable releases are separate. |
| c7e5018a | 1.1.2 aerial navigation, street and shader work | Retain aerial focus and the car's neighbourhood while panning. |
| 71041339 | 1.1.3 driving, pavement fitting, speed and loading changes | Retain height-aware lane fitting and the revised car. |
| fe5ccfc2 | 1.1.4 cars, streets, landmark registry, bridge data and roadmap | Bridge decoration was deliberately disabled. Several second-round Gillingham and Strood models were already present. |
| This checkpoint | Enables the bridge set, resolves overlapping supports, adds collision preparation on workers, batches bridge transforms, stages uploads, adds New Road and Pier Road tests and benchmark instrumentation | No assets from outside the repository are required to run the Godot project. |

The other local prototype called 1.1.4 diverged from GitHub. Its New Road tests and width corrections have been adapted to the newer lane fitting. Do not replace this tree with that older workspace. The alternative prototype shopfront details are not merged here.

## Reproduce

Use Godot 4.8 from the root. First import the project. On Windows use the console executable for logs. For a packed build use an absolute path to the JSON file for the screenshot run.

```text
godot --headless --import
godot --headless --script tools/regression.gd
godot --headless --script tools/bridge_regression.gd
godot --headless --fixed-fps 20 -- --autotest --drives --seed=1105
godot --resolution 1920x1080 -- --autotest --bench
godot --resolution 1120x630 --fixed-fps 30 -- --autotest --shotlist=res://docs/bridges/views115.json
```

Inspect the drive summary and errors even when the process exits zero. The benchmark uses elapsed time, with a nonzero exit on failure. Keep it separate from other heavy jobs. The drive suite disables traffic for physical route checks. A sampled route can be selected more than once. No coverage claim extends to every road.

## Next work

1. Check the latest results in [TESTED_AREAS.md](TESTED_AREAS.md). Initial run on the development branch passed 61/63. Eastbound New Road entered an unfinished tile. A hold now preserves momentum until the tile is ready. The accelerated rerun passed with a 7.7 second hold, which is still a performance issue. Pier Road hit a terrain collider at x 406.9, z -1113.4. The approach now has a continuous cutting mask.
2. The initial 1080p benchmark failed the 100 ms gate. M2 averaged 16.91 ms with 192.86 ms worst and 7 slow frames. Rochester averaged 19.73 ms with 411.15 ms worst and 13 slow frames. Peak upload slices were 103.36 and 404.02 ms. Those measurements predate the bridge MultiMesh conversion. Profile non-bridge landmark generation, terrain mesh creation and tile teardown next. The 3 ms upload target is cooperative. A single operation can exceed it.
3. Finish the near, middle and far streaming rings and light pooling. Keep collision available before crossing a seam. Avoid hiding stalls by dropping the worst frames from the benchmark. Move remaining misses into 1.1.6.
4. [Compare the crossings](COMPARE.md), check flagged height differences against actual intersecting surfaces, and add camera views for unresolved landmarks. Roadmap 1.2.0 covers signals, road furniture, kerb collision and all-road visibility. Keep the planned order for the subsequent 1.3–2.0 features.
5. Run the full seed 1105 suite again after all changes. Publish only with owner approval. The Windows exporter needs local Godot export templates in tools/export_templates. Four-part builds must retain exactly four numeric components in the Windows metadata.

Gemini Helium supplied design suggestions, example scripts and camera prompts. Its useful station checks, timing and support exclusion ideas were adapted locally. Its sample clearance calculation measured elevation, so the inventory uses the existing intersection survey instead. No generated script was trusted as a test result.

