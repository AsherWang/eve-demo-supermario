# World 3-3 worker integration

Base: main 5568751. Isolated branch codex/world33-development. No shared runtime edits.

## Parent integration hooks

- Load `scripts/world33.nut` after world13 helpers; module loads its generated data/map.
- Asset startup: `loadWorld33Assets()` (after shared assets).
- Registry: `{world=3,stage=3,checkpointPage=4,load=function(g){startWorld33(g);}}`.
- `startWorld33(g,page=0)`: retains big/fire, creates fresh enemies/platforms, normal entry x=page*256+40,y=176. Sets world=3,level=3,stage="world33",area="main",time=300.
- Gameplay dispatch: `updateWorld33Actors(g)` instead of `updateWorld13Actors(g)` for `isWorld33(g)`. Shared player, coin, shell, red Koopa and red Paratroopa demotion remain active. Module deliberately uses existing world13 collision arrays/actor field names.
- Render background: `drawWorld33Background(g)` (black); tiles: `world33TileTexture(g,tx,ty,tile)`; actors: `drawWorld33Actors(g,behind)`. Coins use assets.world33.coins; red Koopa/Paratroopa textures may reuse identical world13 sprite palette. Snow palette applies only to terrain group 0.
- Death dispatch: `updateWorld33DeathReload(g)` provides functional 166-frame reload; parent may use generic definition checkpointPage=4 handling. Exact death-loading timing is not parity validated.
- `world33LevelDescriptor()` provides pointer 0x20, entry, flag column 151, castle column 154, checkpoint 4, 300 seconds, no bonus/warp branches.
- Normal exit uses shared flag/settlement. Parent registers 3-4 loader; isolated harness stops at levelComplete and does not fabricate next-stage completion.
- Strict reference registration: movie world=3,level=3 uses `build_world33_origin_lua` from tools/parity/world33_reference.py. This only selects stage before initialization; full route thereafter is controller-only. Do not register as accepted yet.

## Original data and scope

Verified ROM SHA256 f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de. Streams: area $a46b (99 bytes), enemies $9e59 (37 bytes). ROM is not committed.

164x13 metatiles/collision columns extracted by the original parser in a single forward pass. `assets/world33/map-manifest.json` records source/output hashes. The extraction-only player-above-map fixture is NOT a gameplay movie. First failed capture (64 columns) is retained locally in local-parity/world33-map-01; successful capture world33-map-02. Capture uses the common-repository world23_capture_lock and releases it on success or exception.

Actual objects: horizontal moving platforms, one drop platform, two balance pairs, Goomba, red Koopas and one vertical red Paratroopa. Balance motion conserves paired height, decelerates after stepping off, snaps at top stop and breaks under continued rider load; broken platforms fall independently. Exact enemy-slot allocator/fraction inheritance and rope VRAM/OAM timing still require reference comparison.

## Validation

Controller-only CPU search found a normal-entry to shared levelComplete route in 1763 frames, trial 1464, no deaths, no player patches. Fixed movie: tests/parity/movies/world-3-3-gameplay-clear.json. Independent replay passed: flag frame 1210, settlement frame 1762, minimum lives 3. Isolated mechanics tests pass (inventory, pair height conservation, riding, unloading, break/fall, drop platform and actual death-reload checkpoints). Five Python tests pass: stream/map provenance, palette distinction, reference selection-only writes and fixed-input schema. Not strict acceptance: all six gates remain unrun/unregistered. Dynamic rope length and delayed 1000-point popup are implemented; exact VRAM tile-update latency and score OAM remain unverified.


Reproduce (set EVE_EXE/MESEN_AGENT using tools/tool_paths.py; resources may point read-only into the main checkout):

```powershell
python -m unittest discover -s tests/parity -p test_world33_data.py
python tools/parity/run_world33_regressions.py --output local-parity/world33-regression-new
python tools/parity/run_world33_simulation.py --movie tests/parity/movies/world-3-3-gameplay-clear.json --output local-parity/world33-replay-new --require-clear
python tools/parity/run_world33_reference.py --rom <local-ROM> --movie tests/parity/movies/world-3-3-gameplay-clear.json --output local-parity/world33-reference-new
```

The first reference launch timed out waiting for other workers' GPU lock (120s); no emulator was started and no lock was removed. A second serialized request uses a bounded 600s lock wait.


## Reference-driven platform contact correction

Original same-input replay of the first 1760-frame movie completed in local-parity/world33-reference-03: **failed** (no flag/exit, minimum lives 2, furthest X=1474). ROM and runtime first materially diverged at frame 205: ROM large-platform side collision stopped X speed, but the inherited 1-3 platform helper omitted sides/underside. Added 3-3-specific `world33PlatformContact`, using the 48x13 platform box and original small/big player bounding boxes, shared `impedePlayerMove`, and underside jump cancellation. Isolated fixture covers this exact contact. Dynamic paired platforms are retained until both halves leave the screen.

The old fixed movie no longer clears with this correction and is superseded, not reported as passing. Current 1763-frame movie has been independently replayed after the fix; all three lives retained. Second ROM run is in world33-reference-04. The first runner signature error occurred before launching Mesen and released the lock; corrected runner now takes the explicit ROM path.
