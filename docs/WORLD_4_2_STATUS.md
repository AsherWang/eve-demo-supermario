# 最终状态：4-2已严格验收（2026-12-14）

全部六条正常入口路线、17347帧六项通过，含金币房往返并通关4-3、地下warp5、藤蔓warp6/7/8及真实目的地控制尾。证据：`tests/fixtures/world42_evidence.json`。以下是保留的开发历史，旧pending和失败记录不代表当前状态。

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

The real shared dispatch was committed separately in `da098c3` and integrated
by the parent into `ae0e853`. Runners freeze actual integrated sources without
dispatch overrides. `pipeAreaTaskState` exposes each world's own task object.

- `541775d`: original underground Beetle/Koopa sprites and actor drawing API.
- `1aafe62`: actor render/fireball hooks and staged pipe OAM priority. Beetles
  retain the original TallBBox; fireballs explode without defeating them.
  Parent is taking over their focused ROM regression and precision fixes.
- `world42-idle-six-006`: 420 entrance frames; artifacts/states/events/APU/audio
  pass, one frame differs by five pixels (pipe priority). `007` retains an
  additional HUD rendering failure. Both failed attempts are preserved.
- `world42-idle-six-008`: corrected priority; direct zero-tolerance comparison
  matches all 420 frames. Standard six-gate summary: ALL SIX PASS, zero tolerance.
- `world42-route-001`: controller-only CPU candidate reaches x978 and dies at
  the first lift gap. `002` with earlier jumps dies at x263. Neither is
  acceptance evidence. Only controller input changes after normal origin.

Known unfinished mechanics: lift slot allocation/OAM, warp activation,
bonus/vine transitions and complete destination loading timing need original
trace comparison. No whole-route, bonus roundtrip or warp destination route is
accepted. Warp scope ends only after real 5-1/6-1/7-1/8-1 control resumes.
Destination entries are coordinated externally (`dd07863`, `1943cbe`); their
CPU handoff and independent entrance tests do not prove the complete warp.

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

## Current commands

Run in the absolute worker checkout above. Reference reuse checks ROM/movie
hashes and unchanged generator source, copies into an independent output, and
runs all validators. Queue wait changes no tolerance.

```powershell
$env:EVE_EXE='D:/workspace/eve-demos/super-mario/.tools/evengine/eve-sdk/win32/bin/eve.exe'
$env:MESEN_AGENT='D:/workspace/eve-demos/super-mario/.tools/mesen/mesen-agent.exe'
./.venv/Scripts/python.exe tools/extract_world42_sprites.py --rom 'D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes'
./.venv/Scripts/python.exe tools/parity/world42_run_case.py --movie tests/parity/movies/world42-normal-entrance-idle.json --rom 'D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes' --output local-parity/world42-idle-six-008 --reference local-parity/world42-idle-six-006/artifacts/reference/world42-normal-entrance-idle
./.venv/Scripts/python.exe tools/parity/world42_route_probe.py --output local-parity/world42-route-001
./.venv/Scripts/python.exe tools/parity/world42_route_probe.py --output local-parity/world42-route-002 --lookahead 64
```

The longer `world42-bonus-six-001` candidate failed all six gates. The first
image difference is frame 572, and the first player motion divergence is the
Goomba stomp at frame 659. The CPU-only candidate did not establish a valid
ROM bonus route. Correcting the enemy NMI phase makes the same controller
movie's X, enemy0, score, coins and time agree through 1540 CPU samples; the
movie now fails on both implementations and must be rerouted. Death handling
and native OAM still require comparison. CPU snapshots are diagnostic only.

Bonus page-eight camera retention and exact side-pipe bottom-metatile contact
are now checked by `world42_cpu_probe.py`; the previous open-ended X predicate
incorrectly allowed entry after landing on the pipe shaft. The old frozen
candidate is retained unchanged. `world42-route-009` reached real 4-3 and 40
control frames without death before the enemy phase correction; it also needs
rerouting and original-ROM validation, and is not accepted.

## Resume on 2026-12-13: campaign handoff and route diagnostics

Merged parent main `7c3a3df` in `5e3ae08`, retaining existing 4-2 commits
and uncommitted input-authoring files. Parent integrated `d8eb41c` (owned
transition) and `86f8907` (shared hook), and reports main `3079809`.

`local-parity/world42-from41-cpu-001/reports/state-report.json` passes every
standard state field for the unchanged 2686-frame parent 4-1 movie (SHA256
`a041f89a9cdff1b56bb6d70388b2b0b28666926bc6a16deebb2041d285e22dff`).
Underground control resumes at frame 2645, with three lives and no death.
Parent owns native six-gate confirmation. The worker's duplicate queued
`world42-from41-six-001` was stopped; it is not acceptance evidence.

`world42-main-six-003` fails all gates: original plant collision at frame
1223 was absent in the runtime because eager walkers occupied slots needed
by lifts. The slot-ordered scheduler reproduces that collision with every
standard state field matching through frame 1223. The original recording in
`world42-main-six-004` identifies later platform-side contact; its actual
capture failed with VK_INCOMPLETE and is retained. `cab98da` owns the stream,
lift collision and scroll-lock fixes; `1a744d1` contains only shared hooks.
Neither is a claim of strict whole-route acceptance.

`world42-route-017` is the current main CPU candidate (3152 frames to 4-3).
Coin-room and warp input candidates also reach real destinations with control
tails, but they require fresh original comparison after lift corrections.
No whole 4-2 route is accepted yet; all failed directories remain intact.

## Parent main03 handoff and frame 2104 diagnosis

Parent has integrated `be6fc17` and `851b90a` and frozen main03 at
`624db60`. Offline APU replay against integrated02 passes all 2686 frames
(15648 writes), recorded in `local-parity/world42-from41-apu-001/reports/apu-report.json`.
Native entrance frames 2266--2269 await the parent's unified capture.

The integrated02 right floor gap is already present at frames 1700, 2000,
2102 and 2103, as well as 2104. At (250,220), the original is RGB
(254,204,197), while actual is sky (146,144,255), not black. The 238-column
4-1 map ends at world X=3808; camera X=3561 leaves screen X=247..255
uncovered. `drawTiles` clamps to areaWidth-1. Frame 2104 retains the old
scene through loadingRenderLevel; startWorld42 runs later. Evidence:
`local-parity/world42-from41-floor-boundary.json`. Parent owns extending
4-1's ROM-derived terminal map; no loader timing change is justified.

## Main006 and single-task GPU queue

`local-parity/world42-main-six-006/capture/reports/world42-main-candidate`
passes artifacts, all 3152 standard states, events, 17207 APU writes, and
audio. Frames alone fails (1058 mismatching frames, first 744). This is not
whole-route acceptance. Original main005 capture is reused byte-identically.

`f98c24b` + shared `80a6008` implement the normal side-pipe running-timer
friction, scroll-lock object/warp controller, rise-to-control timer tick,
and 4-3 interlevel clock/palette. `a0bf9ae` + shared `0ba7c2c` add native
World 4-2 sprite cells and preserve retired lift Y dummy registers. The
latter leaves all 3152 standard states matching and all active reference
lift Y samples matching in `world42-main-platform-diagnostic-002`.

Main007 freezes these changes plus parent's HUD fix, and is the only worker
GPU task. No queue is nested. The six fixed candidate inputs are now listed
in `tests/fixtures/world42_branch_matrix.json`; none is accepted yet. Warp
movies include extra controller time for original destination loading, whose
normal transition still requires reference validation and repair. Old failed
references/movies are retained. No additional coin coverage is required.

## Current canonical convergence and parent split

Parent owns coin-room canonical capture and its independent findings, frozen at
8ce84d4 in world42-coinroom-integrated-01-20261213. This worker queues no
coin-room GPU jobs. Parent death fix d891521 is cherry-picked as 8b371c5.

Main007 retained a VK_INCOMPLETE startup failure. Main008 completed with five
non-image gates passing and 560 frame differences, first 936. Subsequent wall
probe, slot retirement and pipe actor fixes are CPU-verified; a fresh native
main proof remains required. No World 4-2 route is accepted yet.

Warp8 canonical001 preserves the original 2870-frame input and evidence. It
never reaches warp8 in the original. Correcting vine alignment, the real sky
loading position and automatic climb timing, and left screen boundary speed
makes all 2870 standard states match (world42-vine-entry-cpu-003/reports).
Main3152 CPU state regression also passes (world42-main-vine-regression-cpu-001).
These are diagnostics, not six-gate acceptance. Commits bf3dec9 and shared
4485c5a contain these fixes. Reauthored canonical warp8 is 2912 frames, frozen
in world42-warp8-canonical-002; its normal destination loader still needs
reference verification. Old capture manifests are unchanged.

## Canonical main002 and warp8 normal loading

Main canonical001 acquired all3152 original frames, then actual startup failed
with VK_INCOMPLETE. Canonical002 reused that byte-identical reference and
passed artifacts/states/events/APU/audio, with269 failed image frames (first
1286). HUD sprite-zero, shell flips, SetupJumpCoin origin, entrance plant
allocation, source-palette blanking and animation reload have since been
corrected. CPU main-animation-cpu-001 passes3152 states and matches all three
animation timer/control fields over flag contact and real4-3 control tail.
Fresh native main confirmation remains required; no acceptance claim.

Warp8 canonical002 original reaches selected8-1 at2582, initializes2632,
and resumes control2797. Commits a0da6f6/b6c7f68 implement this real loader;
world42-warp-load-cpu-003 passes2912 states/events and17253 APU writes.
Canonical003 is frozen and singly queued to verify the updated native images.
Canonical vine6/7 inputs have been reauthored and CPU reach actual6-1/7-1
with normal loading and control tails; no original/six-gate acceptance yet.

Parent owns coin-room (3217-frame ecdbd16 movie/matrix retained by merge
acf338d), and delegated warp5 validation to the World4-3 worker. Parent's
66981ed pipe fixes are incorporated as344a12f. No coin-room GPU is queued
by this worker. Main and vine GPU jobs remain strictly one at a time.

## Vine8 canonical003 findings and canonical004 freeze

Canonical003 completed all2912 frames: artifacts/states/events/APU/audio PASS,
frames FAIL598 (first982). It is not acceptance. The real original reaches8-1
and supplies a normal controllable tail; the canonical movie remains unchanged.

Shared300d192 fixes the single underground vine maximum48 and coin-score
presentation phase; owned ae76c10 places warp text at ROM nametable coordinates.
Shared27eca35 uses the ROM graphics skid threshold9 for4-2, matching animation
timer/set/control through the former1336..1367 failures. Owned808a574 gives the
automatic sky-vine climb background priority and clears it after control resumes.
Shared44d7330 separates normal transition loading from direct-entry priming:
real destination enemy slots now dispatch on InitializeGame/PlayerEntrance,
not during screen setup. All destination enemy slot/X/Y samples2793..2911
match, with all2912 standard states PASS in world42-warp-enemy-load-cpu-002.

Parent warp-loader b854555/011cb38 are incorporated as92ca341/bd8bd28.
Parent5d1c02e falling reload is incorporated as80f45d1. Merge da4323f includes
main throughf18d6c5 (including fixed coin-room camera98f3ee0) and retains vine
priority cleanup. Main3152 standard states PASS in
world42-main-parent-merged-cpu-002/reports after that merge.

world42-warp8-canonical-004 freezes da4323f and reuses the byte-identical
canonical003 original. It is this worker's only queued GPU job. Native image
confirmation remains pending. Parent owns coin-room; Nietzsche owns warp5.
Vine6/7 have canonical movies but still require original full-route capture
and all six strict gates. No old proof manifest or coin matrix entry changed.

## Native warp8 canonical004/005: three frames remain

Canonical004:2912 frames, five non-image gates PASS; only2349,2350,2639
failed images. Canonical005: same five gates PASS, only2350(34pixels),
2633/2634(blue source palette incorrectly cleared black) failed. All other
2909 images match exactly, including both vine coin scores and the8-1
beetle/control tail. Old manifests are retained unchanged.

Parent merges6f9a338 and subsequent993ac47 integration add block fraction
reset, castle last-control animation, warp text delay, plant retirement,
life-screen first-pass blank and regression coverage. Shared8c7aaca keeps
vine score pixels while preserving the parent's then-current brick score
formula algebraically. Parent's later3cd47bb coin-only convergence is under
cross-route review; it is NOT blindly mixed into canonical006.

Owned437734a retains the sky source palette during InitializeArea and the
sky warp plant's last prepared page; sharedc8da035 draws retained pages.
world42-vine-last-oam-cpu-001 passes2912 standard states. Canonical006 freezes
these fixes and is the only queued GPU task. Parent retains coin-room, and
Nietzsche retains underground warp5. Main and vine6/7 full native proofs
remain required. No route is marked accepted yet.

Owned2c27ae2 advances plant presentation without physics on the final pipe
pass, equivalent to the parent's integrated final drain. Coin3217 standard
states PASS in world42-coin-final-plant-cpu-001; final displayY79 matches the
original visible top80. Parent performs native coin confirmation.

## Final parallel ownership update

Parent assigned main3152 native validation to Nash after World4-4 completion.
This worker now owns only vine6/7/8 strict captures and shared vine fixes;
no main, coin-room or warp5 GPU job is queued here. Canonical006 is running.
Merge71ebca6 incorporates parent0ab5e4f, including d5b60d4's adopted unified
score formula. Plant retirement now exclusively uses warpRetiredFrames=2
for active plants in both underground and sky, replacing warpRetirePages.
The source-area palette distinction is preserved. Parent3cd47bb's interim
score formula is not used. Component world42_presentation reports PASS.

## Vine8 accepted

world42-warp8-canonical-006 passes all six strict gates for2912/2912 frames,
zero pixel/channel tolerance. tests/fixtures/world42_vine8_evidence.json
records report/movie/freeze hashes, original area topology, three lives with
no deaths and40 real8-1 control frames. Parent canonical movie is byte-identical.
Canonical reference/actual/reports are copied to the parent's local-parity
case world-4-2-warp-8 without modifying source proofs or parent source files.

Only vine8 is accepted in this worker's matrix update; parent owns the overall
level decision and other delegated routes. Vine6 canonical001 now starts its
first complete original/actual capture, with vine7 next. Both use parent unified
plant retirement and score implementation in71ebca6.

## Vine6 and vine8 final handoff

Vine6 canonical002:2833/2833 frames, all six gates PASS, zero tolerance.
Vine8 canonical006:2912/2912 frames, all six gates PASS, zero tolerance.
tests/fixtures/world42_vines_evidence.json combines both immutable proof
sets, hashes and original loaded-area/control-tail audits. Both reference
and actual have three lives, no deaths and40 real destination control frames.
The parent movie bytes match exactly. Canonical reference/actual/reports
for both cases are copied to parent local-parity; existing targets are
preserved as timestamped backups before replacement. Source captures remain.

Vine6 canonical001's sole state defect was omitted ColorRotation at the
entry cycle divisible by8, with64 HUD coin palette image failures.
Owned9aea905 fixes this real entrance pass;002 confirms the complete route.
Sharedfa5f167 retains producer carry in the score origin: carry1 preserves
parent coin10's candidate output, carry0 preserves the proven vine pixels.
Parent has incorporated both changes. No new GPU jobs remain in this worker.

Final ownership: main=Nash; coin-room=parent; warp5/vine7=Nietzsche;
vine6/vine8=this worker. Whole-level acceptance stays false until parent
collects every required route. Proof handoff order:06aa751 (vine8), then
this combined vine6/vine8 evidence commit. No push was performed.
