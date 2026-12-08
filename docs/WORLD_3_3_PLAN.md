# World 3-3 worker integration

Base: main 5568751. Isolated branch codex/world33-development. No shared runtime edits.

## Current verification result (2026-12-03)

**Full native graphics PASS: 1973/1973 frames, zero failed/missing, zero channel/pixel tolerances.** Native state comparison also passes all1973 frames. The controller-only successful original route starts at normal entrance, triggers flag1128, retains3lives/no deaths, and restores3-4control1912. Capture snapshot a80ad44 includes module fixes through01d4288 and parent shared renderer d1e4584, including starFlagColumn158.

Final local evidence: `local-parity/world33-native-06/reports/report.html`, `state-report/state-report.html`, immutable `actual/runtime-project`, and all1973 original PNGs at `local-parity/world33-native-01/reference/frames`. Committed hash/provenance index: `tests/fixtures/world33_native_evidence.json`. The original state's1973 rows/APU15019 writes match the earlier successful reference. Capture lock released; all prior failed directories preserved.

Worker changes: green treetop palette extraction; defeated-slot fractional carry; inclusive post-movement platform retirement; shuffled platform OAM offsets. Parent integrated shared OAM collection/enemy/score rows and postflag rendering. No shared source edited by worker. Module Python tests5/5, isolated mechanics regressions and full integrated CPU state comparison pass. All five slot-fraction RAM bytes match across0-1127 (5640 comparisons).

**Not six-gate acceptance:** parent still runs/registers artifacts/events/APU/audio. This movie does not cover every alternative scale/rope activation or death/checkpoint path; isolated mechanics fixtures do not establish native parity for those cases. The earlier dated sections below are diagnostic history and superseded outcomes, not current acceptance claims.

## Parent integration hooks

- Load `scripts/world33.nut` after world13 helpers; module loads its generated data/map.
- Asset startup: `loadWorld33Assets()` (after shared assets).
- Registry: `{world=3,stage=3,checkpointPage=4,load=function(g){startWorld33(g);}}`.
- `startWorld33(g,page=0)`: retains big/fire, creates fresh enemies/platforms, normal entry x=page*256+40,y=176. Sets world=3,level=3,stage="world33",area="main",time=300.
- Gameplay dispatch: `updateWorld33Actors(g)` instead of `updateWorld13Actors(g)` for `isWorld33(g)`. Shared player, coin, shell, red Koopa and red Paratroopa demotion remain active. Module deliberately uses existing world13 collision arrays/actor field names.
- Render background: `drawWorld33Background(g)` (black); tiles: `world33TileTexture(g,tx,ty,tile)`; actors: `drawWorld33Actors(g,behind)`. Coins use assets.world33.coins; red Koopa/Paratroopa textures may reuse identical world13 sprite palette. World3-3 retains the original green ground palette; only the backdrop is black.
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

On the retained 1763-frame failed movie, this correction makes player X/Y exactly equal through frame 404; the first speed disagreement is frame 404 after both players have fallen below the screen. The host starts pit-death motion earlier than the original. This is a shared death/physics issue for parent integration, not a module-local platform-contact defect. The first two horizontal platforms also match at the investigated frames 230–240.

The corrected normal-entry gameplay movie is now **1790 frames** (trial 1553), independently replayed without deaths: flag frame 1148, settlement frame 1789. `world-3-3-original-candidate.json` adds 200 neutral controller frames for original next-stage loading; it is a candidate, not an accepted reference. Exact-field diagnostics are reproducible using tools/parity/compare_world33_states.py; this tool does not relax tolerances or grant strict acceptance.


## Continued strict-state diagnosis: inclusive platform landing

The 1990-frame candidate in world33-reference-entry failed (minimum lives 1, furthest X=883). Its first live-route mismatch is frame 231: ROM player x=419 reaches a platform at x=432 with bounding-box right edge x+13; the old width=12 rider helper misses it until the following frame. World33 now uses its own rider helper with original small/big bounding-box edges and a 0..5px top-contact window, including contact while the platform moves. Isolated fixture reproduces the exact x=419, y=50, platform=(432,64) contact.

Replaying the retained candidate after this fix gives exact player X/Y through frame 371; the next mismatch is again shared pit-death timing after the failed input path falls below screen. The current gameplay movie is now **1773 frames** (trial 1885): flag frame 1128, settlement frame 1772, minimum lives 3. Search now releases a held jump before requesting another, so landing during a held jump no longer perpetually refreshes the same press; every trial still starts normally and exports controller input only. Candidate original movie is 1973 frames including 200 neutral tail frames.


## Successful original whole-course route and slot inheritance

The original **1973-frame** controller-only movie completed without deaths: flag frame 1128, 3-4 transition frame 1746, minimum lives 3. Evidence: local-parity/world33-reference-rider/. The unchanged captured movie bytes are now at tests/parity/movies/world-3-3-original-clear.json (SHA256 412d8595ce18e19fff2e7d2202b0f1d57ffa34d0bdfd0e9db654e559ebc57909); the name inside the JSON remains the original candidate identity to preserve evidence hashes. This proves an original clear only, not host parity or six-gate acceptance. Full-frame RAM/APU/audio and selected screenshots retained; common lock released.

The first remaining live-route position mismatch was frame 996, caused by the sixth horizontal platform. Original slot-3 X fractional byte was $a0 on admission; host hardcoded zero. The module now maintains five slot fractional registers, captures retiring enemy/platform fractions, initializes new occupants from their actual slot, and respects red Paratroopa's aliased original-Y byte. This is general slot reuse, not movie-dependent phase constants. The inherited fractions for the inspected original route's horizontal admissions are 00,00,80,00,00,a0. A regression checks released-slot $a0 reuse. All 76 Python tests and mechanics regressions pass.

Same 1773-frame host movie still clears with three lives. Against the successful original, player X is now exact through frame 1222 (first difference frame 1223), Y through frame 1225, speed first differs frame 1219. All are AFTER flag contact at 1128. Diagnostic summary: tests/fixtures/world33_state_comparison.json. Exactness beyond the listed fields is not claimed.

Parent shared-runtime work still needed: automatic walk off the flag base differs starting frame 1219 (host speed 4 vs ROM 3; grounding diverges frame 1223), and post-clear countdown reaches the next-stage transition 27 frames late when comparing host levelComplete+1 against original frame 1746. Existing shared code uses a fixed level-3 clear delay of 118 except World2-3, and world-3 stage loader time is special-cased in this baseline. Use the actual reference state trace to fix these shared paths; do not time-shift reference frames. Pit death also begins earlier in host after falling below screen. These shared files were not edited.

Latest implementation additions for cherry-pick after the previous worker commits: 6b16026 (entrance), 87b0829 (rider bounds), followed by the slot-inheritance/evidence commit containing this section. Native render, APU/PCM and whole-route state gates remain unrun/unpassed. Shared hooks and next-stage loading must be integrated before strict run_case acceptance.


## Entrance timer phase follow-up

Original first-control RAM has GameTimerControl=23 and IntervalTimerControl=1. The loader's pre-pass values must therefore be 24 and 2, because simulateFixed decrements both before the first captured gameplay state. Corrected these module-local initial values and added an isolated exact countdown regression: first second changes at frame 23, not frame 22. Same 1773-frame fixed movie still clears with three lives; gameplay player match is unchanged. The time counter is now exact until frame 1280, where shared post-flag settlement first differs (instead of the old frame-22 mismatch). Parent should preserve shared stage-loader ownership when integrating this initializer. No world34 or shared file changed.


## Native full-route graphics verification (2026-12-03)

Reused worktree world33-development; merged parent 13cc2bc and ce062a8 (native frame-zero simulation, shared timer/render fixes, grounded export). No shared source was edited by this worker.

The earlier world33-reference-rider contains full state/audio but only six PNGs. New world33-native-01/reference contains all 1973 original frames. Its 1973 state rows and 15019 APU writes exactly equal the earlier successful original reference. The controller sequence is unchanged; capture_frames alone expands to every frame. Native-01 failed initialization due to a missing local audio DLL; output is retained. The local ignored native/bin dependencies were copied from main before native-02.

Native-02 completes all 1973 frames, including the 3-4 tail. Strict zero-tolerance pixel comparison fails; this is not six-gate acceptance. The primary module defect is the extractor applying the snow palette to World 3-3. Original pixels show green treetops: $29/$1a/$0f, not the snow override $30/$00/$10. Removed the override and regenerated module assets. Frames 200, 300, 500, 600 and 700 have only these palette differences. Updated the former incorrect snow-asset assertion; all five World33 Python tests pass. Native-03 is the full-route recapture for this correction; pending at this checkpoint.

Other baseline residuals include platform pixels (e.g. frame230, 16 pixels at y72) and a red Koopa image difference (frame400, 145 pixels around x176..192/y90..112). These remain under investigation. Parent owns postflag score/enemy-active state fixes; the worker does not duplicate that investigation.


### Native residual corrections and shared-render handoff

Native-03 (palette fix, before parent 43feaec): 1973 compared, 155 failed, zero missing, strict zero pixel/channel tolerances. Report: local-parity/world33-native-03/reports/report.json. Postflag groups delegated to parent: 1217; 1570-1595; 1602-1627; 1634-1659; 1748-1750. Parent 43feaec changes fireworks lifetime and has now been merged for subsequent runs.

Two module-local slot-fraction defects were identified from original RAM, rather than image offsets:

* A stomp rounds shared corpse geometry to integral X. Enemy_X_MoveForce is nevertheless retained by the ROM. world33RememberEnemyFractions now retains the defeated enemy's last moving fraction instead of replacing it with zero. Slot0 retains $80 and the later red Koopa's alternating X values now match (original admission frame356).
* OffscreenBoundsCheck erases at the inclusive camera-minus-73 boundary. At frame767 the old platform at X1484 meets camera1557-minus73. The old strict-less-than check ran an extra frame and changed slot3 fraction $a0 to $d0. Inclusive retirement restores $a0 for the next platform; no route-specific phase constants are introduced.

Added isolated regression cases for both mechanisms. All mechanics regressions pass. Integrated CPU replay with both fixes and parent43feaec: 1973 frames, flag1128, 3-4control1912, minimum3lives, zero death frames. These are mechanics/state results, not native six-gate acceptance. Native-04 has only the corpse correction (immutable snapshot made before the retirement edit); next full native must include both.

Shared rendering recommendation (worker does not edit render/simulation): render.nut's OAM collection condition excludes isWorld33(g), and drawEnemy does not assign World33 enemy-slot OAM offsets. The early platform leaks at frames230-236/242-244/256-257 occur on Mario-overlap scanlines and require evaluating all sprite cells together. Enable World33 OAM collection, assign shuffled slot offsets for enemies and platforms, and preserve the prepared/display phase latency. ROM DrawLargePlatform uses six sequential OAM entries at Enemy_SprDataOffset[slot], with the same SpriteShuffler as normal enemies. A phase-aware module helper can be wired once parent owns the shared presentation-phase hook. Do not mask fixed movie coordinates or alter reference images.


Module OAM interface: `world33OamOffset(g,slot)` now exposes each actor's six-cell base, including $28 rebase on shuffler overflow. `drawWorld33Actors` sets it per platform; the normal actor pass advances `g.world33OamPhase` from loader phase0 (visible OAM lags raw RAM by two passes). Parent render integration must include World33 in (1) OAM collection, (2) drawEnemy base-offset assignment and (3) floating score replacement-row accounting. For (2)/(3), select world33OamOffset instead of world21OamOffset. Floating-score collection must replace its owner's first two cells; without that, the 8-sprite scanline limit misses the 230-244 overflow. The module hook is pending native verification with those shared call sites enabled; no acceptance claim.


Retirement-order follow-up: native-05 cleared the sixth-platform offsets but exposed another Koopa's inherited fraction. ROM OffscreenBoundsCheck executes AFTER movement; testing the old X prematurely retires a right-moving platform that steps back inside the boundary. Recompute the inclusive boundary after assigning newX. With this correction all five Enemy_X_MoveForce registers match original RAM for every frame0-1127 (5640 exact byte comparisons). The 1973-frame integrated CPU state gate still passes, flag1128/control1912/3lives/no deaths. Added a regression for moving right back inside the retirement boundary. Native-05 remains failed diagnostic evidence (162 failed, zero missing); subsequent native includes this correction and parent4d0d6ca.


Reproducible all-frame native command (shared GPU lock is acquired by this stage-only wrapper; do not nest another lock):

```powershell
$env:EVE_EXE='D:/workspace/eve-demos/super-mario/.tools/evengine/eve-sdk/win32/bin/eve.exe'
python tools/parity/run_world33_native.py --movie tests/parity/movies/world-3-3-original-clear.json --rom 'D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes' --output local-parity/world33-native-NEW --reference local-parity/world33-native-01/reference
```

Omit --reference to collect a fresh original full reference. Every output directory must be new; failures are retained and locks are released by context cleanup. Reused references must have the exact expanded capture-movie hash and all1973 PNGs; the old six-screenshot reference is rejected. The expanded movie hash is dc4cb310c0d6f33c628a4bb5e47514a2d4403216ee622f53ef378c2892303326; only screenshot selection differs from the original committed movie. run_actual takes an immutable runtime-project snapshot. compare_frames uses unchanged strict zero tolerances. This wrapper tests graphics only and never grants six-gate acceptance.

## Integrated acceptance (2026-12-08)

The standard strict33-main pipeline passed all six gates for all1973 frames of world-3-3-original-candidate. Registered in level_acceptance.json; canonical reference/actual/reports copied under local-parity. See WORLD_3_INTEGRATION.md for current integrated status. Earlier pending notes above are historical.
