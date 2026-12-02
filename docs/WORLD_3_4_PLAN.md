# World 3-4 implementation and evidence

Base: main `5568751`. Worker branch `codex/world34-development`. Shared runtime is not edited here. The isolated harness copies and adapts shared files only inside ignored `local-parity/` outputs.

## Parent integration contract

- Load `scripts/world34.nut` after common castle dependencies. `loadWorld34Assets()` loads `assets/world34/`; audio reuses castle assets.
- Register `{world=3, stage=4, checkpointPage=0, load=function(g) {startWorld34(g);}}`. `startWorld34(g)` selects castle, 160 columns, 300 seconds, normal raised entrance (x=40, canonical y=80; small collision body y=96). `isWorld34(g)` checks world/stage.
- Actor pass: `updateWorld34Actors(g)` at the same point as World24. It includes `updateWorld34Platforms(g)`; do not tick platforms twice. All state is in `g.world34`.
- Early castle ending: `updateWorld34Transition(g)` returns whether it handled the frame. States: `world34Axe`, `world34VictoryWalk`, `world34Rescue`, `world34EndWorld`.
- Death: `updateWorld34DeathReload(g)` consumes one life and restarts 3-4 at frame 166 with checkpoint 0. Shared reset must select the current world, not World1.
- Parser: call `parseWorld34AreaColumn(g, completedTask)` where World24 is called. Camera scrolling must honor `g.world34.scrollLocked`. Apply the same VRAM packet 8 / pending palette handling and 18-frame bump lifetime as World24.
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
- Strict six gates: **NOT PASSED**. Shared strict registration, native rendering and audio integration are parent work. Reference route capture/audit remains in progress; no tolerance changed, no formal acceptance/ROADMAP entries changed.

## Reproduce

Set `EVE_EXE` / `MESEN_AGENT` to the main repository `.tools` executables (see `tools/tool_paths.py`). Run:

```powershell
python tools/parity/run_world34_simulation.py --movie tests/parity/movies/world-3-4-host-route.json --output local-parity/world34-recheck-new --normal-start --self-test --require-clear
python tools/parity/capture_world34_map.py --rom <local-rom> --output local-parity/world34-map-new
```

Use a new output directory for each attempt. All Mesen captures use `world23_capture_lock.capture_lock`, resolving to the main repository lock.
