# Gemini review: three-ring streaming (19 Dec 2026)

Asked through gemini.google.com after loading stalls were fixed (worst frame 49 ms on both benchmark routes).

| Its suggestion | Decision here |
|---|---|
| Measure draw calls, objects drawn, process against physics time and video memory before changing anything | Adopted: these go into the benchmark output |
| Near ring 0 to 600 m: full detail, collision, trees, cars, props, shadows | Adopted, with collision kept to the tiles the car can reach before the next load |
| Middle ring 600 m to 1.5 km: simplified buildings, no collision, no props | Adopted |
| Far ring 1.5 to 2.6 km: lowest terrain level, box buildings, no shadows | Adopted |
| Split each tile's building mesh into a 4 x 4 grid so blocks cull and swap separately | Adopted, with a far box mesh made per block on the worker; draw calls are watched so the split does not cost more than it saves |
| Impostor billboards | Rejected for now: no built-in baking in Godot 4, high effort |
| Sun shadows only to 300 m; none on middle and far meshes | To test: measure the frame time change first |
| Box occluders generated with the buildings for terrace streets | To test after the rings: occlusion culling has its own CPU cost |
| Pool of 32 to 64 street lights moved to the nearest lamp positions | Adopted for the day and night release (1.5.0) |