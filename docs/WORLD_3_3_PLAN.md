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


## Final worker handoff / remaining strict work

Code commits: a2d4df6, ee381f8, 2ab9f1d (in order). Latest CPU movie is 1763 frames; the 1760-frame movie belongs to the superseded code.

Both original full-input diagnostic runs completed normally at the emulator level, but **neither clears the course**:

| Local artifact folder | Movie frames | Min lives | Furthest X | Flag / next stage |
|---|---:|---:|---:|---|
| world33-reference-03 | 1760, superseded | 2 | 1474 | neither |
| world33-reference-04 | 1763, current | 1 | 891 | neither |

Each reference includes all-frame RAM traces, decoded states, APU writes, continuous audio and selected screenshots, at the worktree local-parity path. Source stage-selection is bootstrap-only; capture callbacks do not modify player state. Hash inventory and explicit negative outcomes are committed in tests/fixtures/world33_reference_evidence.json. These are failed diagnostics, not accepted full-route movies. The GPU lock was released after each run.

For the old movie, platform-side correction moved the first >4px coordinate difference to frame 471 (before correction frame 207). For the new movie the first >1px position difference is frame 179 near the first Goomba, and the first >4px difference is frame 235 at the first platform sequence. Shared enemy-contact order/activation and ROM platform slot inheritance need investigation before pursuing six-gate equality. Do not lower comparison tolerances.

Outstanding parent integration: shared startup/render/actor dispatch and 3-4 loader, definition-owned death/checkpoint handling. Outstanding exactness: enemy/platform five-slot allocation and fractional carry; exact platform rider collision order; 8px rope VRAM updates and OAM cell clipping/buffering; score-popup and death-loading timing; independently successful original full-route movie, then all six gates. No formal acceptance manifest or roadmap was changed.


## Continued strict-state diagnosis: normal entrance acceleration

The earlier Goomba attribution was premature. Exact register comparison finds the first mismatch at frame 8 (first directional input), before any enemy contact: original entrance acceleration is $0130, whereas the old loader used ordinary running $00e4. `startWorld33` now initializes movingDir=0 and the existing entrance-friction flag once at normal level load. No route-time positions or other states are patched. An isolated regression waits eight frames, then checks the exact first acceleration/speed/fraction tuple (1,48,16).

On the retained 1763-frame failed movie, this correction makes player X/Y exactly equal through frame 404; the first speed disagreement is frame 404 after both players have fallen below the screen. The host starts pit-death motion earlier than the original. This is a shared death/physics issue for parent integration, not a module-local platform-contact defect. The first two horizontal platforms also match at the investigated frames 230¨C240.

The corrected normal-entry gameplay movie is now **1790 frames** (trial 1553), independently replayed without deaths: flag frame 1148, settlement frame 1789. `world-3-3-original-candidate.json` adds 200 neutral controller frames for original next-stage loading; it is a candidate, not an accepted reference. Exact-field diagnostics are reproducible using tools/parity/compare_world33_states.py; this tool does not relax tolerances or grant strict acceptance.


## Continued strict-state diagnosis: inclusive platform landing

The 1990-frame candidate in world33-reference-entry failed (minimum lives 1, furthest X=883). Its first live-route mismatch is frame 231: ROM player x=419 reaches a platform at x=432 with bounding-box right edge x+13; the old width=12 rider helper misses it until the following frame. World33 now uses its own rider helper with original small/big bounding-box edges and a 0..5px top-contact window, including contact while the platform moves. Isolated fixture reproduces the exact x=419, y=50, platform=(432,64) contact.

Replaying the retained candidate after this fix gives exact player X/Y through frame 371; the next mismatch is again shared pit-death timing after the failed input path falls below screen. The current gameplay movie is now **1773 frames** (trial 1885): flag frame 1128, settlement frame 1772, minimum lives 3. Search now releases a held jump before requesting another, so landing during a held jump no longer perpetually refreshes the same press; every trial still starts normally and exports controller input only. Candidate original movie is 1973 frames including 200 neutral tail frames.
