# Gemini Helium: what to bug-fix in 1.1.8 (asked 2026-12-20)

Asked to rank our seven open issues by player impact and to list common bugs in procedurally built map worlds. Summary in our words:

## Ranking
1. Light car sliding at full lock: players drive all the time, so control comes first. Suggests rear grip bias, a lower centre of mass, speed-limited steering (we already have this) and light downforce.
2. Tile build time: causes pop-in at speed. Suggests keeping mesh work on workers (we do), spreading the main-thread attach over frames (we do, 2.5 ms budget) and fast height lookups.
3. Distance detail rings: three bands with visibility ranges; multimeshes for repeated props.
4. Steep bridge approaches: lengthen the ramp to height/grade and ease it with a smooth curve rather than straight segments.
5. Slow landmark models in one town: pre-build or load them in the background.
6. Embankments clipping houses: mask the embankment and trim or drop houses it covers.
7. Thin strips: lowest impact; drop pieces that are long and thin by area against perimeter.

## Other things to test for
- Flicker where road surfaces overlap at junctions.
- Gaps at tile edges (skirts).
- Collision snags where road pieces meet.
- Parked cars floating or sunk on slopes (sit them on four wheel points).
- Inside-out buildings from reversed outlines.
- Broken outlines stopping a tile build.
- Underpasses sealed by embankments.
