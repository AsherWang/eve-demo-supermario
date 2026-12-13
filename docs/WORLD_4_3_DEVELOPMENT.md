# World 4-3 development

Based on bc24b4a. ROM SHA256 f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de.

Stage index: World4Areas[3] = $2c. Area stream $a88f (103 bytes), enemy stream $9fa9 (37 bytes). Normal entrance selector sets WorldNumber=3, LevelNumber=2 and AreaNumber=3 before InitializeArea; no route-time writes.

The map is a continuous ROM parser extraction with separately verified goal continuation, 164 columns of 13 metatiles. Extraction uses an above-terrain fixture only for data generation and is not route acceptance evidence. Flag column 147, castle column 150, star flag column 154. Ground palette/daylight; mushroom area style. Five red Koopas, one vertical red Paratroopa, eight scale platforms (four linked pairs), three vertical platforms. No enemy row-$e bonus-area link exists. One power-up question block (43,2), 27 map coins. Full branch matrix: tests/fixtures/world43_branch_matrix.json.

The owned module reuses World 3-3 actor movement, platform contact and OAM helpers while owning World 4-3 loading, streams, terrain, textures and descriptor. Parent dispatch interfaces: startWorld43(g), isWorld43(g), updateWorld43Actors(g), drawWorld43Actors(g,behind), drawWorld43Background(g), world43TileTexture(g,x,y,tile), updateWorld43DeathReload(g), world43LevelDescriptor(). Reference entry: world43_reference.build_world43_origin_lua().

Status (2026-12-13): strict whole-route acceptance complete for main and mushroom v2. Main-11 (1725 frames) and powerup-11 (2057 frames) pass all six unchanged gates at zero tolerance, from normal entrance through real World 4-4 with 35 directional frames. The historical diagnostic sections below preserve failed and superseded work; final evidence is in tests/fixtures/world43_main_evidence.json and world43_powerup_evidence.json.

Commands (run at C:/Users/ash/.codex/worktrees/world33-development/super-mario):

```powershell
./tools/setup_worktree.ps1 -SharedTools 'D:/workspace/eve-demos/super-mario/.tools'
./.venv/Scripts/python.exe tools/extract_world43.py --rom 'D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes'
$env:MESEN_AGENT='D:/workspace/eve-demos/super-mario/.tools/mesen/mesen-agent.exe'
./.venv/Scripts/python.exe tools/parity/world43_capture_map.py --rom 'D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes' --output local-parity/world43-map-01
./.venv/Scripts/python.exe -m unittest discover -s tests/parity -p test_world43_data.py
```

## Initial strict entrance diagnostic

`world-4-3-idle` passed all six unchanged gates for every frame 0..119. Evidence is `local-parity/world43-idle-01/capture/reports/world-4-3-idle/summary.json`; checked-in index is `tests/fixtures/world43_idle_evidence.json`. This is not whole-level or branch acceptance.

Shared runtime hooks are a separate commit, 02bd75c (simulation/render/parity). Parent 3954d87 was cherry-picked as 9f044ca. Parent-owned main/level_data/common/run_reference additions were merged from main 21fded4 (merge 6fc1b50); no local parent-owned changes remain.

```powershell
$env:EVE_EXE='D:/workspace/eve-demos/super-mario/.tools/evengine/eve-sdk/win32/bin/eve.exe'
$env:MESEN_AGENT='D:/workspace/eve-demos/super-mario/.tools/mesen/mesen-agent.exe'
./.venv/Scripts/python.exe tools/parity/world43_run_case.py --movie tests/parity/movies/world-4-3-idle.json --rom 'D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes' --output local-parity/world43-idle-01
```

The wrapper freezes main/config/scripts/assets/tools/native into a new output directory before calling standard run_case, which owns the shared GPU lock. Never wrap it in another lock. Use fresh output directories for retries.

Initial always-forward random route search (5000 trials) reached x=1726, then died; it supplied no accepted movie. A branching controller search is used to plan a candidate; only independent continuous replay from the normal entrance can qualify as route evidence.

## Continuous main-route diagnostics

The fixed main candidate independently reaches the flag and settlement in the original ROM and runtime with three lives. The initial search emitted directional input on comparison frame 0; the standard original origin is a pre-control observation. Candidate frame 0 is now neutral, with all later controller frames unchanged. The search also starts with a neutral pass. No runtime frame-dependent correction was added.

`world43-cpu-04` matches all 1515 frames of the standard state gate against original main-01 state evidence: flag frame 949, settlement frame 1514. This is a CPU diagnostic using the original's unchanged effective controller sequence, not six-gate acceptance. Fresh main-02 capture is pending.

Two ROM-backed corrections are owned by world43.nut: platform admission uses the current frame's projected scrolling boundary; InitVStf clears speed/force while retaining the reused slot's vertical dummy fraction. The latter matters for a scale reusing a vertical-platform slot. World33 helpers and source remain unchanged.

```powershell
./.venv/Scripts/python.exe tools/parity/world43_run_simulation.py --movie tests/parity/movies/world-4-3-main-candidate.json --output local-parity/world43-cpu-04
./.venv/Scripts/python.exe tools/parity/compare_states.py --reference local-parity/world43-main-01/capture/reference/world-4-3-runtime-clear-candidate/state.jsonl --actual local-parity/world43-cpu-04/state.jsonl --output local-parity/world43-cpu-04/reports
./.venv/Scripts/python.exe tools/parity/world43_run_case.py --movie tests/parity/movies/world-4-3-main-candidate.json --rom 'D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes' --output local-parity/world43-main-02
```


## Main-02 and real next-stage tail

Main-02 completed all 1515 frames with artifacts/states/events/APU/audio PASS. Frames FAIL (mushroom palette and remaining presentation diagnostics); zero tolerances retained. ROM MushroomPaletteData at $8d44 replaces background palette zero with $22,$27,$16,$0f for AreaStyle=1; the extractor now applies that packet.

Merged parent real World 4-4/5-1 loaders in d8821bd. `world-4-3-main-complete.json` is 1725 frames and adds normal 4-4 loading plus 35 frames of right input. Integrated CPU replay `world43-tail-cpu-01` reaches controllable 4-4 at frame1681, no deaths, three lives. No stub exists in this route. Graphics and six-gate tail verification pending.

`tools/parity/world43_regressions.nut` passes the projected parser boundary and retained vertical-fraction fixtures. The complete replay is still the acceptance authority.


Power-up route: `world-4-3-powerup-complete.json` runs 1977 frames, collects the mushroom normally at frame408, reaches flag1143 and restores real World4-4 control1933. `world43-powerup-cpu-01` shows three lives/no deaths and big Mario retained at the endpoint. Original/six-gate evidence pending. Main merge cb21d49 includes the latest integrated World4-2 and World4-4 hooks.

Render attempts world43-render-03 and -04 failed during Vulkan initialization with VK_INCOMPLETE; both are retained. Each retry freezes into a new directory before waiting on the shared lock.


## Scale and rendering iteration (2026-12-13)

Main was merged again at 7f98e2f. World43-owned scale/rope implementation is
committed as dc0926a; minimal shared admission/rope/flag-palette hooks are
958558a. Parent-owned dispatch and registration files remain unchanged locally.

`world43-cpu-07/comparison/state-report.json` passes every standard state field
for all 1515 frames. Additionally, every active red Koopa/red Paratroopa slot's
x/y matches the original throughout this movie after independent scale-slot
retirement. This extra diagnostic does not substitute for any acceptance gate.

`world43-render-06/reports/report.json` compares every frame with channel and
pixel tolerance zero: 200 of 1515 frames differ (down from 948 in render-05).
Remaining categories were scale pre-move drawing order, OAM shuffle phase,
primary rope-buffer consumption, and retained animation timer on flag contact.
Render-07 was frozen before waiting on the shared GPU lock and is retained as a
separate diagnostic; later fixes will use a fresh snapshot.

Commands for this iteration (from this worktree, with shared EVE_EXE):

```powershell
./.venv/Scripts/python.exe -m unittest discover -s tests/parity -p test_world43_data.py
& $env:EVE_EXE run --no-window -r tools/parity/world43_regressions.nut
./.venv/Scripts/python.exe tools/parity/world43_run_simulation.py --movie tests/parity/movies/world-4-3-main-candidate.json --output local-parity/world43-cpu-07 --require-clear
./.venv/Scripts/python.exe tools/parity/compare_states.py --reference local-parity/world43-main-02/capture/reference/world-4-3-main-candidate/state.jsonl --actual local-parity/world43-cpu-07/state.jsonl --output local-parity/world43-cpu-07/comparison
./.venv/Scripts/python.exe tools/parity/world43_run_render.py --movie tests/parity/movies/world-4-3-main-candidate.json --reference local-parity/world43-main-02/capture/reference/world-4-3-main-candidate --output local-parity/world43-render-07
```

No whole-level acceptance is claimed yet. The 1725-frame main route and
1977-frame collected-mushroom route still need six-gate evidence through the
real controllable World4-4 tail.


## Resumed full-route verification (2026-12-13)

Merged main `7c3a3df` as `62ae806`, preserving the newer local primary-rope
consumption implementation. Original uncommitted coin-search work is retained.
Shared transition fix `3bcc5e6` initializes the normal 4-4 entrance acceleration
before the first directional input. `world43-tail-cpu-04/comparison` passes all
1725 frames of the unchanged state comparator. `world43-tail-cpu-05` records
11 map coins and a real 35-frame directional 4-4 tail ending at X=63.
Original route verification independently finds flag949/control1681, three
lives throughout, and the same X=63 endpoint. These are state/route diagnostics,
not six-gate acceptance.

`world43-main-03` and `world43-main-04` retain native Vulkan VK_INCOMPLETE
failures. Retry processes use `VK_LOADER_LAYERS_DISABLE=~implicit~`, as in the
existing repository capture instructions; no machine environment was changed.
`world43-main-05` was cancelled while queued because its pre-transition-fix
snapshot was superseded; `world43-main-06`
is frozen after the fix and reuses the byte-identical complete main-04 original
capture. Both use the single 1800-second lock owned by world4_run_case.

The first original mushroom route capture, `world43-powerup-01`, disproves the
old CPU-only route: original pickup390, no flag, life loss879. Do not promote
its CPU completion to accepted coverage. Diagnostics `world43-powerup-cpu-04`
through `-06` isolate global emergence phase, blocked reversal friction, and
visible-item collision; growth freeze/size/score timing remains unfinished.
The experimental shared patch is retained at
`local-parity/world43-powerup-cpu-06/shared-diagnostic.patch` and is not in the
runtime commits. Original CPU routes jointly cover 17 of 27 coins; that is not
strict accepted coverage. All-coins search01 stalled at X=577 and is retained.

All-coins search02 adds walking/released-input choices and reaches X=853, then
exhausts its frontier without a complete route. It is planning evidence only.


## Mushroom route correction (not accepted)

The resumed scope requires main and mushroom routes, without imposing a single
all-coins run. Main-06 exhausted its 1800-second GPU queue wait without native
capture. Main-07 is a fresh freeze after parent dd80b4b, with identical original
main evidence reused.

ROM trace and the published SMBDIS PlayerChangeSize/SetPRout routines establish
TimerControl=$ff, PlayerSize toggle at $f8, and control restoration at $c4.
The 4-3-owned growth handler preserves movement registers, freezes world timers,
retains pre-growth controller history, and delays the score through the existing
floatey-number path. Power-up collision checks use alternate frame phase and
original box geometry; growth uses the global four-frame phase. The middle grow
pose and 1000-point tiles are extracted from the verified ROM into owned assets.
Source: https://gist.github.com/emilyst/976f75ca3a2c51daa831

`world43-powerup-cpu-08` matches the old original route through frame622, including
all growth animation-control bytes at frames390..449. Its later falling/death
behavior is not accepted. The new controller-only v2 route is 2057 frames:
CPU pickup378, flag1125, settlement1846, real 4-4 control2013, then 35 direction
frames to X63, three lives. `world43-powerup-02` freezes the initial v2 diagnostic
before the alternate-frame collision/render refinements; original replay and
all six gates remain pending. No accepted whole-route claim follows from CPU
or component evidence.


## Main-07 strict full-route acceptance

All six unchanged gates PASS for all 1725 frames in world43-main-07.
Original normal entry, flag949, real 4-4 control1681, 35 directional frames
to X63, no deaths or lost lives. The versioned main evidence fixture records
movie, frozen manifest and all report SHA256 values. This accepts the main
route only; the mushroom route remains required.

Powerup-03 completed both captures for v2 (2057 frames); all six gates FAIL.
First state divergence is vertical speed at frame357, before collection.
Retain and reuse its original capture for repairs; do not repeat acquisition.


## Powerup v2 strict repair progress

Original v2 independently clears all 2057 frames: pickup378, flag1125,
real 4-4 control2013 and 35 directional frames to X63, no deaths.
Powerup-04/05 pass artifacts, states, APU and audio. Events failed only
because original PowerUpGrab ($FE bit $20) was not synthesized as collection;
275ab5c fixes that decoder and the unchanged event comparator passes on
the same captures. The original six-gate summaries remain retained unchanged.

0b39e9c fixes used-block rebound, inclusive item collision, and retained
player ability during castle loading; CPU2057 and main1725 states PASS.
The render repairs include native growth cells (5964b48), block movement
(b30bc40), mirrored big stand tiles (fe50e7f), big/fire OAM cells (678e82a),
and score/HUD composition (13be2c1 + b014b2f). Powerup-05 still has183
mismatching frames before the latter repairs. Powerup-06 freezes all of them
and waits under the shared 1800-second lock, reusing the original v2 capture.
Main acceptance is separate from the still-incomplete item route.


## Main-10 integrated regression

All six gates PASS again on all1725 frames, with channel and pixel tolerance
zero, after merging parent World44 timer dispatch (ffc15d8 lineage).
Frozen manifests of main-10 and powerup-10 are identical (5205 files).
An earlier speculative clipping change failed main-08 and was withdrawn;
its report remains. The replacement buffers the pre-movement enemy clip
coordinate together with prepared OAM, rather than mixing presentation and
live movement samples. Main-10 passes every pixel with this replacement.
Queued superseded powerup-07/08/09 and main-09 were cancelled before actual
capture, with cancellation records retained. Powerup-10 is in progress.


## Final strict acceptance (2026-12-13)

Runtime commit cdf1b09. Main-11 and powerup-11 use identical frozen runtime,
assets and tools (5205 files); each source hash matches the committed checkout.
Both use normal entry, fixed controller inputs, all-frame captures and the
unchanged artifacts/frames/states/events/APU/audio gates. Channel tolerance,
allowed mismatched pixels, missing frames and failed frames are all zero.

| Route | Frames | Collection | Flag | Real 4-4 control | Direction tail | Result |
| --- | --- | --- | --- | --- | --- | --- |
| Main-11 | 1725 | n/a | 949 | 1681 | 35 frames, ends X63 | six PASS |
| Powerup-11 | 2057 | 378 | 1125 | 2013 | 35 frames, ends X63 | six PASS |

The original retains three lives throughout both movies. Mushroom v2 retains
big Mario into 4-4 (raw size0/status1). No independent bonus/warp area links
exist in the verified 4-3 enemy stream. The item matrix covers its one power-up
block; no all-coins route is an acceptance condition. No map sample or component
test substitutes for either accepted complete movie.

Final reports: local-parity/world43-main-11/capture/reports/world-4-3-main-complete
and local-parity/world43-powerup-11/capture/reports/world-4-3-powerup-complete-v2.
Versioned fixtures include movie, frozen-manifest and six report SHA256 hashes,
plus independently checked original normal-entry/control-tail proof.

The last two pixel failures in powerup-10 were the growth-frozen enemy pose
being selected from live TimerControl. cdf1b09 buffers that pose alongside OAM;
powerup-11 and the same-version main-11 both pass. Parent already integrated
82ba089, 22ee323, 473812e and b1810e9; the final shared runtime cherry-pick is
cdf1b09, followed by this final evidence commit. Do not cherry-pick merge commits.
No push was performed.
