# World 3-4 implementation and evidence

Base: main `5568751`. Worker branch `codex/world34-development`. Shared runtime is not edited here. The isolated harness copies and adapts shared files only inside ignored `local-parity/` outputs.

## Parent integration contract

- Load `scripts/world34.nut` after common castle dependencies. `loadWorld34Assets()` loads `assets/world34/`; audio reuses castle assets.
- Register `{world=3, stage=4, checkpointPage=0, load=function(g) {startWorld34(g);}}`. `startWorld34(g)` selects castle, 160 columns, 300 seconds, normal raised entrance (x=40, canonical y=80; small collision body y=96). `isWorld34(g)` checks world/stage.
- Actor pass: `updateWorld34Actors(g)` at the same point as World24. It includes `updateWorld34Platforms(g)`; do not tick platforms twice. All state is in `g.world34`.
- Early castle ending: `updateWorld34Transition(g)` returns whether it handled the frame. States: `world34Axe`, `world34VictoryWalk`, `world34Rescue`, `world34EndWorld`.
- Death: `updateWorld34DeathReload(g)` consumes one life and restarts 3-4 at frame 166 with checkpoint 0. Shared reset must select the current world, not World1.
- Parser: call `parseWorld34AreaColumn(g, completedTask)` where World24 is called. Camera scrolling must honor `g.world34.scrollLocked`. Apply the same VRAM packet 8 / pending palette handling and 18-frame bump lifetime as World24.
- Renderer: `loadWorld34Assets()` registers generated `WORLD34_OAM_CELLS` into the shared OAM texture registry, avoiding any shared registry edit. `drawWorld34Background` also paints ROM-parsed guard columns beyond the playable width for victory-scroll overshoot; the map still has 160 playable columns.
- Renderer: `drawWorld34Background`, `world34TileTexture`, `drawWorld34Actors(g, behind)`. Mirror World24 OAM collection, sprite-zero/HUD coin palette, bump redraw and player hiding (`g.world34.drawAllHidden`). The loading-scene renderer must use `scene.world34`, hide its retainer after frame 1, and restore `world34EndWorld`, not `world24EndWorld`.
- Serializer: `world34RomMode(g)` supplies the live ROM task state, with no route frame lookup. Coin visual erase scheduling uses the same castle rule as World24.
- Exit: `beginWorld41Load(g)` snapshots the 3-4 scene and retains powers/time, then sets world=4, level=1, state=`nextStageLoad`, stageLoadFrames=0. `world34NextLevelDescriptor()` describes pointer `$22`, internal area 0, entry 40/176, time=400. Parent must register an authentic 4-1 entry loader before advancing that request. This worker does not claim 4-1 is implemented or complete.

## ROM and implemented content

Verified SHA-256 `f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de`. World3 area pointer sequence `$24,$35,$20,$63`: castle internal area is **3**, not 4. Area `$a302` (109 bytes), enemies `$9ddf` (43 bytes), CastleArea4. Map uses the ROM RenderAreaGraphics callback at `$88ae`, single forward traversal. Extraction deliberately disables collision only in its isolated geometry fixture, never in movie replay.

Nine short firebars (both directions), six Podoboos, one horizontal platform (column 138), Bowser (column 135), axe (141), thirteen bridge metatiles (128..140), retainer (153). Runtime implements contact, flame/projectile behavior, axe/bridge collapse, Bowser fall, victory walk, retainer text and world-load request by adapting the accepted World24 castle engine.

## Validation status

- Geometry: `local-parity/world34-map-01/`; shared main-repository capture lock held and released by context manager. No ROM committed.
- Fresh host whole-castle input replay: `local-parity/world34-route-01/verification.json`, **1618 frames**, three lives, no death. Axe frame 914; victory walk 1049; rescue 1236; 4-1 load request 1617. Ends at load request, **not restored 4-1 control**.
- Fixed inputs: `tests/parity/movies/world-3-4-host-route.json`. Search state copies are discarded; verification creates a fresh game and replays inputs only.
- Mechanics regression + full 1618-frame replay passed together in `local-parity/world34-unit-route-01/`: both Bowser defeat branches, firebar rotation, lava, three death locations, power/progress loading, rescue timer behavior.
- Unit state mutation is isolated in `tests/fixtures/world34_mechanics.nut`; it is not route evidence.
- Original-only whole route: `tests/parity/movies/world-3-4-original-clear.json`, **1821 frames**, verified in `local-parity/world34-reference-02/verification.json`. No deaths, three lives; axe 915, retainer 1239, next world 1618, restored 4-1 control 1785. All 1821 screenshots retained. Continuous boot versus restored origin has identical decoded state and APU writes (`continuous-video/proof.json`). This is original evidence, not host acceptance.
- ROM-phase host replay: `local-parity/world34-rom-phase-host-03/`, 1619 frames through 4-1 load request. `compare_states.py` against the **untrimmed 1821-frame reference** reports **FAIL with 202 missing frames**; all existing selected state fields have **zero mismatches across 1619 common frames**. No fields/tolerances were changed. The missing tail needs the authentic host 4-1 entry loader.
- Found and fixed Podoboo reused-slot vertical fraction inheritance (`Enemy_YMF_Dummy`). This also fixes Bowser fall / victory-walk timing; added an explicit unit fixture. Both normal route and ROM-phase route pass again. Normal route's updated walk/rescue frames are 1050/1237; axe and exit remain 914/1617.
- Python regression: all **75 tests pass**, including four new stream/hash/map/texture/origin/movie checks.
- Failed first reference attempt remains in `local-parity/world34-reference-01/`: normal-host input origin phase caused death at 440 and continuous-video mismatch. It is not accepted evidence. Failed short host-tail attempt remains in `world34-rom-phase-host-01/`.
- Strict six gates: **NOT PASSED**. Shared strict registration, native rendering and audio integration are parent work. No tolerance changed, no formal acceptance/ROADMAP entries changed.

## Reproduce

Set `EVE_EXE` / `MESEN_AGENT` to the main repository `.tools` executables (see `tools/tool_paths.py`). Run:

```powershell
python tools/parity/run_world34_simulation.py --movie tests/parity/movies/world-3-4-host-route.json --output local-parity/world34-recheck-new --normal-start --self-test --require-clear
python tools/parity/capture_world34_map.py --rom <local-rom> --output local-parity/world34-map-new
python tools/parity/run_world34_reference.py --rom <local-rom> --movie tests/parity/movies/world-3-4-original-clear.json --output local-parity/world34-reference-new
python tools/parity/verify_world34_reference.py --movie tests/parity/movies/world-3-4-original-clear.json --reference local-parity/world34-reference-new
python -m unittest discover -s tests/parity
```

Use a new output directory for each attempt. All Mesen captures use `world23_capture_lock.capture_lock`, resolving to the main repository lock.

## Module-local native diagnostics (follow-up)

`tools/parity/run_world34_actual.py` uses a generated integration snapshot and the unchanged shared producer, under the main GPU lock. It takes an explicit diagnostic prefix movie (the original movie with frames=1619) until the real 4-1 loader is integrated. It never writes shared checkout files. Native DLL may be copied read-only from the main checkout when absent locally.

First native attempt (`world34-native-01`) failed to load the DLL, preserving logs and releasing the lock. `world34-native-02` exposed missing OAM cell registration for the new asset paths and a one-pixel right-edge gap when the victory camera stops at 2305. The module now registers its own extracted 8x8 cells and renders sixteen additional ROM parser columns as a visual guard, without changing collision width or camera bounds. `world34-native-03` rechecks those fixes. All 76 Python tests and the normal 1618-frame route/mechanics pass after these rendering changes.

`world34-native-03`: 1619 common frames, only 16 mismatching images (917..932, 133 pixels each); the other 1603 images match exactly. All selected state fields match. Full comparison correctly fails with 202 missing tail frames. The remaining mismatch is the right-foot axe cell's queued erase preceding bridge collapse. A module-local presentation-age map now applies that VRAM erase on the next preparation pass (visible two captured frames after contact); explicit fixture and 1618-frame normal replay pass. Native recheck `world34-native-04` subsequently found the single buffered-frame issue detailed below. Neither comparison is promoted to full strict acceptance.

Follow-up code commit: `8bcdfd7` (after `45b98ea`). Event diagnostic `world34-event-diagnostic-03` compared against the full reference fails only for the absent loading-tail music events: silence 1620 and overworld 1783. All events within the captured castle interval match at zero frame tolerance.

`world34-native-04` narrowed the image difference to frame 917 alone (133 axe pixels). Corrected the extra preparation-pass delay: the renderer itself already supplies a one-frame display buffer. The updated axe timing fixture, full normal host route and 76 Python tests pass. Attempts `world34-native-05` and `world34-native-06` failed before frame capture with Vulkan `VK_INCOMPLETE(5)` during window creation; logs retained, locks released, no evidence credited. The fresh `world34-native-07` capture subsequently completed successfully.

## Final native follow-up result

Code commits to apply after `45b98ea`: **`8bcdfd7`, `fbe0507`**. `world34-native-07` finished and released the shared GPU lock. At unchanged zero-pixel tolerance, **all 1619 common frames match exactly**, including axe erase and rescue-room right edge. All existing selected state fields match on all 1619 common frames. Events in this interval match at zero frame tolerance.

The full, **untrimmed 1821-frame** reference remains the comparison input: image/state reports correctly **FAIL with 202 missing frames**; event report fails only for missing tail music at 1620/1783. No prefix is promoted to whole-level acceptance. APU/PCM host reconstruction was not rerun by this worker; parent owns shared full-tail integration and the six-gate run.

Reports: `local-parity/world34-image-diagnostic-07/report.json`, `world34-native-state-07/state-report.json`, `world34-event-diagnostic-07/event-report.json`. `tests/fixtures/world34_evidence.json` records report hashes and source identity. No more graphical captures are queued by this worker. This remains the **3-4** worker; no 3-2/shared-transition ownership was taken.

## Parent integrated acceptance (2026-12-03)

Supersedes the earlier missing-tail diagnostics above: main runtime snapshot `13cc2bc`, `local-parity/world3-development-20261203/strict34-buffered-retry`, all1821 frames present and pixel-exact, all six gates PASS. Includes real4-1 loader and normal control1785. Canonical report `local-parity/reports/world-3-4-original-clear/index.html`; committed evidence `tests/parity/world3_strict_evidence.json`. The World4 entry dependency does not claim complete World4 gameplay.
