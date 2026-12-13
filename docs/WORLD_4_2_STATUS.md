# World 4-2 — development, not accepted

Base: `bc24b4a`. Branch: `codex/world42-development`.
Worker checkout: `C:/Users/ash/.codex/worktrees/world32-development/super-mario`.
The current user-selected worker model takes precedence over the older worktree guide.

## Original area graph and integration dependencies

| Route | Original stream / trigger | Required endpoint | Status |
| --- | --- | --- | --- |
| Normal | `$29` intro → `$41` underground → `$25`, page 11 | flag, settlement, normal 4-3 entrance | pending runtime and six gates |
| Coin room | `$41` pipe column 84, metatile row 10 → `$42`, page 8 | return `$41`, page 8, then normal exit and 4-3 | pending |
| Vine | `$41` vine brick column 64, metatile row 5 → `$2f`, page 0 | traverse raised ground and choose warp | pending |
| Underground warp | `$41` pipe column 214, row 10 | normal 5-1 entry | target loader dependency |
| Vine left warp | `$2f` pipe column 50, row 10 | normal 8-1 entry | target loader dependency |
| Vine middle warp | `$2f` pipe column 54, row 10 | normal 7-1 entry | target loader dependency |
| Vine right warp | `$2f` pipe column 58, row 10 | normal 6-1 entry | target loader dependency |

The vine destination is the dedicated ground warp area, not the 2-1/3-1
cloud bonus. It has no return-area link. The shared underground bonus stream
also contains a 4-1 return at column 113; 4-2 starts at column 128 and uses
the return at column 145. Enemy-link columns are parser activation positions,
not the physical pipe/vine trigger columns.

Parent coordination: 4-3 and 5-1/6-1/7-1/8-1 loaders are outside this worker's
ownership. Missing destinations remain explicitly incomplete. Do not count
`warpComplete`, pointer changes, or a selection overlay as destination evidence.
No shared runtime files are changed by the data/interface commit.

## Incremental implementation evidence

- `6a123c8`: verified streams, branch graph, interface and three data tests.
- `3fd9426`: all five parser maps and `build_world42_origin_lua()`.
- Parent `3954d87` merged before runtime work (shared returnFromSky fix).
- `local-parity/world42-cpu-001`: frozen CPU probe, 420 frames from surface
  intro to underground controllable state; all five builders execute. Main
  area has 13 walkers (including four Buzzy Beetle records) and seven lifts.
- `local-parity/world42-map-underground-003` is the successful 240-column
  forward parser capture. `world42-map-{bonus,vine_warp,intro,exit}-001`
  contain the other maps. Underground attempts 001/002 retain a Lua syntax
  failure / ceiling-obstructed extraction respectively.

Runtime APIs: `startWorld42(g)`, `initializeWorld42Parity(g)`,
`buildWorld42Area(g,stage)`, `tryWorld42Pipe(g)`,
`updateWorld42Transition(g)`, `world42TileTexture(g,tx,ty,tile)`.
Load both `scripts/world42.nut` and `scripts/world42_transition.nut`.
Normal ROM adapter: `tools/parity/world42_reference.py`,
`build_world42_origin_lua()` (no checkpoint argument).

`world42_harness.py` and `world42_run_case.py` record the temporary hooks in
explicit local frozen snapshots. They do not edit parent-owned dispatch or
registration. Parent must integrate equivalent hooks after review. Transition
serialization/render currently reuses a local alias of the established 2-2
task fields; the snapshot manifests retain these adaptations.

Known unfinished mechanics: beetles are tagged with original ID 2 but still
use the shell actor foundation; dedicated graphics/fire immunity and exact
collision shape are pending. Lift enemy-slot allocation and warp activation
must be checked against ROM traces. Entrance timing has CPU smoke evidence
only, not parity. No whole-route, bonus roundtrip or warp destination route is
accepted. Warp scope ends only after real 5-1/6-1/7-1/8-1 control resumes;
5-1 loader is assigned to the 4-4 worker, the other destination loaders belong
to parent coordination. Missing loaders expose an unavailable state and never
report completion.

## Reproduction

Run in the absolute worker checkout above:

```powershell
./tools/setup_worktree.ps1 -SharedTools D:/workspace/eve-demos/super-mario/.tools
./.venv/Scripts/python.exe tools/extract_world42.py --rom 'D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes'
./.venv/Scripts/python.exe -m unittest discover -s tests/parity -p test_world42_data.py -v
```

`assets/world42/manifest.json` retains complete object/enemy records, including
world-filtered link data, CPU addresses and per-stream SHA256. The extractor
requires ROM SHA256 `f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de`.

Strict acceptance requires artifacts, every frame, states, events, APU writes
and audio with zero tolerance; all paths must begin at the normal controller
entrance. Static parser captures and selected-area fixtures are only map/data
provenance. Freeze each runtime before waiting for the shared capture lock;
`run_case` owns its lock, whereas raw actual/reference captures need an outer
`world23_capture_lock.capture_lock`. Retry VK_INCOMPLETE in a fresh output
directory while preserving the failed attempt.
