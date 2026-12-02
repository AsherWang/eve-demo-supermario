# World 3-2 implementation and evidence

Base: main `5568751`; isolated branch `codex/world32-development`.
Only 3-2 files are changed. This document distinguishes runtime, CPU fixtures,
normal controller-only movies, and strict whole-level acceptance.

## Parent integration interface

Load `scripts/world32.nut` after World 2-1 helpers. Register
`{world=3, stage=2, checkpointPage=6, load=function(g){startWorld32(g);}}`.

| Hook | Contract |
|---|---|
| `isWorld32(g)` | Exact world=3 / level=2 predicate |
| `world32LevelDescriptor()` | Fresh descriptor; area `$35`, 300 seconds, checkpoint page 6, entry (40,176), flag column 209, castle column 213 |
| `startWorld32(g)` | Set up actual map, collision, original enemy stream, pipe plant, items and goal; called through `startLevel` to preserve score/lives/power |
| `loadWorld32Assets()` | Load night ground metatiles; shared item/enemy sprites still come from normal ground assets |
| `world32TileTexture(g,tx,ty,tile)` | Map texture dispatch; changed blocks fall back to `tileTexture`; hidden/blank cells expose a used block after activation |
| `initializeWorld32Parity(g)` | Offline fixture origin only: counters from captured first control, never called in normal gameplay |
| `world32CourseClearDelay(g)` | `5*21+intervalTimerControl+1`; call when entering postClearDelay, replacing fixed 126-frame wait |
| `initializeWorld32Checkpoint(g,page,entryCounter=null)` | Reset entrance at page*256+40 and restore parser/actor admission; normally page 0 or 6 |
| `updateWorld32DeathReload(g)` | ROM-style lives screen and page-6 respawn; timer resets to 301 then first normal tick to 300 |
| Actor and item hooks | Reuse `updateWorld21Actors`, `parseWorld21PlantColumn`, `drawWorld21Actors`, ground slot allocation, block motion/restoration, star and shell handling |
| Flag/settlement hooks | Reuse existing ground `world21FlagStep`, score/time countdown, castle flag and fireworks; world-preserving transition to 3-3 belongs to parent |

`g.world32` is the authoritative per-course state; `g.world21` aliases that
same table for existing ground helper compatibility (slot fractions, plant
parser, block state, OAM staging, death timers). Do not point it to stale 2-1
state. Shared `isWorld21` mechanics need a ground-family predicate admitting
3-2, while actual 2-1 pipe/vine/branch entry must remain exact-world gated.
`tryStartAreaTransition` must return false for 3-2: no optional area branch.
The standalone harness demonstrates these hooks without modifying shared files.
Render the 3-2 sky black and use its own metatile table. Header BackgroundColorCtrl=6 selects the same night-snow foliage palette as 3-1 (white trees).
Draw shared plants using the ground actor path. World-aware reset, death and
next-stage dispatch must precede legacy `g.level==2` routes to 1-2.
Next-stage loading must use descriptor time 300 rather than world-wide 400.

## Original data audit

Verified ROM SHA256:
`f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de`.
World3Areas = `$24,$35,$20,$63`; 3-2 uses GroundArea22.
Area stream `$ac02`, length 51; enemy stream `$a0b3`, length 37.
Header `$96,$31` selects nighttime ground with 300 seconds and NightSnowPaletteData ($0f,$30,$00,$10) for background palette zero.
HalfwayPageNybbles World3 `$66,$40`: 3-2 checkpoint page 6.

Items: powerup question block (60,6), star brick (77,5), multi-coin brick
(77,9). No vine, hidden 1-up, area-link command, underground or sky bonus.
No fabricated branch should be registered. Original stream hashes and item
inventory are in `assets/world32/manifest.json`.

## Verification status

- Static extraction completed; ROM is read-only and never committed.
- Map capture is an explicitly isolated offline parser fixture. It holds the
  common main-repository GPU lock and may position the fixture player above
  terrain. It is not a gameplay movie or completion proof.
- `tools/parity/run_world32_simulation.py` uses `world32_harness.py` to install
  temporary integration hooks in memory. Normal-route replay only applies
  controller inputs; no position/health/enemy overrides. It stops at settled
  `levelComplete` without inventing a next-level implementation.
- Strict six-gate whole-level acceptance is **NOT PASSED**. Shared reference
  registry and actual capture adapter remain parent integration work.
- Full normal route and original-ROM route are now complete; see results below.
  Partial diagnostics still do not constitute six-gate whole-level acceptance.

## First implementation validation

- Map fixture `local-parity/world32-map-002`: 223/223 columns, one continuous
  forward ROM parse, no tail splice needed; common capture lock released.
- `local-parity/world32-units-002`: item reveal, seven non-solid collectible
  coins, independent fresh map, death at camera 1535/1536/2800, right-edge enemy
  skipping and 3-2 checkpoint respawn passed.
- `python -m unittest discover -s tests/parity -p test_world32_data.py`: 3 passed.
- Route candidates remain unsuccessful and retained under `local-parity/`.
  The apparent x=2979 stall was enemy death (state remains playing during the
  death arc), not a terrain wall. Whole normal route is still pending.
- Seven static coins at (55..57,9), (168..171,6) are separate mutable actors.
  Renderer must dispatch `world32TileTexture` before broad ground-family map
  handling and draw level coins with night ground color. Generic item/plant
  ground assets are shared with 2-1.

## Controller-only whole host route (completed)

`tests/parity/movies/world-3-2-host-route.json`: **2019 frames**, normal small
Mario entrance, three lives throughout, no death, reaches settled
`levelComplete` at frame 2018. Flag slide begins 1458, time bonus 1619,
castle flag 1860. After the divider hook, settlement finishes at frame 2016
(the movie still records all 2019 frames). Current evidence
`local-parity/world32-route-final-002/` includes
all 2019 state rows and the exact harness. Expected summary is committed as
`tests/fixtures/world32_gameplay_expected.json`.

The controller planner inspected terrain/enemies to produce a candidate, but
this successful proof is a fresh replay of fixed inputs only. No map, enemy,
player ability, position or invulnerability changes occur in the movie.
Only the harness hooks listed above differ from base shared runtime.
The endpoint is this course's full settlement; parent integration must prove
3-2 -> 3-3 loading. It is not a six-gate or original-ROM completion claim.

Reproduce (set EVE_EXE/MESEN_AGENT to the read-only shared tool paths as needed):

```powershell
python tools/regression/world32_units.py --output local-parity/world32-units-fresh
python tools/parity/run_world32_simulation.py --movie tests/parity/movies/world-3-2-host-route.json --output local-parity/world32-route-fresh --require-clear
python -m unittest discover -s tests/parity -p test_world32_data.py
```

Original route capture is implemented in `tools/parity/capture_world32_route.py`.
It holds the shared capture lock, creates a new output directory, bootstraps
only before the first controllable course frame, then records controller-only
RAM/APU traces, audio and sparse screenshot evidence. Sparse restored-state
screenshots are explicitly **not continuous pixel-parity proof**. Failed output
is retained. Original-ROM route results are recorded below.

## Original-ROM completion and final integration hooks

`tests/parity/movies/world-3-2-original-clear.json` is **2218 frames**, from
normal 3-2 control through 3-3 control, no death and three lives throughout.
A clean ROM bootstrap and full replay passed in
`local-parity/world32-original-route-final-002/`; `verification.json` is also
committed as `tests/fixtures/world32_original_expected.json`.
Next-stage selection is frame **1998**, final frame 2217 is 3-3 playing.
The movie contains only controller input. Course selection occurs before
first-control origin; the capture script does not write RAM during replay.
Evidence includes all 2218 RAM frames, APU writes, PPU writes, audio queues,
frame timing, audio.wav and sparse screenshots. It is not a continuous-image
six-gate artifact. Earlier failed reference outputs remain available locally.

Two final parent hooks are required in addition to the initial interface:

1. `initializeWorld32Parity(g)` in the **offline strict origin adapter only**,
   with parityOriginFriction and existing first-frame origin semantics. The
   normal start function never invokes it. Raw origin RAM: `$09=1a`,
   `$077f=01`, `$0787=17`, `$06d4=01`, moving direction zero.
2. In `updateCourseClear`, on entry to `postClearDelay`, use
   `world32CourseClearDelay(g)` (or equivalent common ground-family logic).
   This replaces the legacy fixed `6*21` delay with the current divider phase.
   The independent harness demonstrates exact placement. The original route
   now reaches host `levelComplete` at 1997, ready for parent's world-preserving
   `beginNextStageLoad` at 1998. This route has no fireworks; general fireworks
   timing remains covered only by existing shared behavior, not a new strict
   3-2 fireworks movie.

Palette correction: BackgroundColorCtrl=6 dispatches VRAM control $0a,
NightSnowPaletteData, so the foliage is white, not daytime green. Updated
`assets/world32` and the extractor use `$0f,$30,$00,$10`; the regression locks
this palette. The shared next-stage palette scheduler must send control $0a
for 3-2 as well as 3-1 at the corresponding loading palette pass.

`tools/parity/probe_world32_host.py` is the isolated matched-origin state
harness. `tools/parity/compare_world32_route.py` compares the 3-2 prefix before
3-3 selection and explicitly excludes the 220-frame next-course suffix.
Current diagnostic `tests/fixtures/world32_reference_diagnostic.json`:

- 1998 frames, 16 core fields, **zero differences**: player X/Y, X/Y speed,
  size/status, X/Y fractions, camera, time, score, coins, lives, frame counter.
- Enemy slot tuples **do differ in 1652 frames**. First reference frame has
  slot 0 koopa at (271,184), while the fixture host has not primed that initial
  enemy yet. Subsequent slot/OAM/retirement differences need the shared ground
  adapter/initialization audit; this is not a passed state gate.
- Native rendering, every-frame pixel comparison, semantic events, APU/PCM
  comparisons and the 3-3 host loading suffix are **not passed** by this worker.
  Parent must register the shared strict tooling and run the complete movie.

Reproduce original evidence (new directory required):

```powershell
python tools/parity/capture_world32_route.py --rom "D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes" --movie tests/parity/movies/world-3-2-original-clear.json --output local-parity/world32-original-fresh --require-clear
python tools/parity/probe_world32_host.py --movie tests/parity/movies/world-3-2-original-clear.json --output local-parity/world32-origin-host-fresh
python tools/parity/compare_world32_route.py --reference local-parity/world32-original-fresh/ram-trace.jsonl --actual local-parity/world32-origin-host-fresh/state.jsonl --output local-parity/world32-comparison-fresh.json
```

All 74 Python tests passed before this final follow-up; the final run and
isolated units also verify the palette and phase-dependent settlement change.

## Follow-up: original walker state parity

The prior 1652-frame enemy tuple warning combined three distinct issues. It
must not be interpreted as 1652 frames of wrong enemy motion:

1. The first ROM koopa was already admitted and moved twice before the
   first-control snapshot. `initializeWorld32Parity` now executes the real
   `updateGoombas` admission plus two movement passes at counters $18..$1a,
   before the movie. This yields slot 0 at (271,184). It never assigns actor
   coordinates or changes any movie frame. Normal start does not invoke it.
2. The generic `enemies` diagnostic exports host collision-body Y, whereas
   ROM Enemy_Y is sprite origin. Goombas and short shells differ by 10 pixels;
   the existing generic `enemy0` serializer already uses that conversion.
   The original tuple diagnostic also included plants and flag actors against
   a host list containing only walkers. That raw diagnostic is retained.
3. Stationary shells stop movement but retain ROM Enemy_X_Speed. The host
   physical velocity is correctly zero, so it cannot double as that register.
   `rememberWorld32ShellSpeed(e)` saves the pre-stop raw speed. Parent should
   call it immediately before `enterKoopaShell` and `stopKoopaShell`, or use an
   equivalent shared retained-register field. The independent harness wraps
   those calls without altering their movement behavior.

`world32WalkerStateJson(g)` exposes comparable slot/X/Y/raw-speed values.
The diagnostic explicitly selects original IDs 0/6/14 (walking koopa, goomba,
jumping koopa); it does not pretend to compare plants, goal actors or OAM.
This changes the coordinate/field representation, **not tolerances**. Old raw
mismatch output is retained alongside the new explicit normalized report.

Current evidence: `local-parity/world32-parity-origin-host-004/` and
`local-parity/world32-comparison-002.json` (committed summary in
`tests/fixtures/world32_reference_diagnostic.json`). Across all **1998 3-2
frames**, all 16 core fields and all walker slot/X/Y/raw-speed tuples have
**zero differences**. The unchanged original 2218-frame movie still has its
clean-ROM completion evidence from `world32-original-route-final-002`.
The 220-frame next-stage suffix remains outside this isolated host comparison.

Regression: `world32-units-004` passes origin admission and both directions
of walking-shell/moving-shell register retention, as well as previous units;
`world32-route-final-003` replays the unchanged normal 2019-frame movie with
three lives and no death; all 74 Python tests pass. No 3-3 code or assets were
changed. Strict full-image/event/APU/PCM gates and plant/goal/OAM state are
still pending parent integration; this is not a six-gate completion claim.

## Integrated native rendering follow-up (main 3f0cabf)

Merged main `3f0cabf` into the worker for diagnostics (merge `64e90d2`; do not
cherry-pick that merge back to main). Keep parent's `groundObjectRuntime=true`,
`loadWorld21Assets()` dependency and per-course `groundObjectState` dispatch;
the obsolete `g.world21` alias is no longer needed by integrated runtime.
No shared source files are edited in this follow-up.

`probe_world32_host.py --integrated` now exercises actual main hooks without
legacy wrapper replacements. All 1998 course-prefix core/walker fields remain
identical. Full 2218-frame replay enters 3-3 playing with three lives; world,
level, time, score, coins and lives match every original frame. Only X and
frame_counter differ at shared loading frames 1998 and 1999. That shared
transition issue is reported to parent, not patched by this worker.

Native baseline `local-parity/world32-native-001` found two texture dispatch
errors: `drawLevelCoins` picked underground cyan coins and `drawFlagpole`
picked daytime green shaft/ball. Stage-local fixes provide six verified ROM
coin palettes plus `world32CoinTexture(g)` and `world32FlagpoleTexture(ball)`.
Parent must wire exactly these three render selections:

- In `drawLevelCoins`, choose `isWorld32(g)?world32CoinTexture(g):...` before
  the fallback to other world assets.
- In `drawFlagpole`, choose `isWorld32(g)?world32FlagpoleTexture(false):assets.scenery.flagShaft`.
- Likewise choose `isWorld32(g)?world32FlagpoleTexture(true):assets.scenery.flagBall`.

`run_world32_actual.py --stage-render-hooks` applies those three substitutions
only to its fresh integration snapshot, records them in `stage-render-hooks.json`,
and holds the common main-repository GPU lock. Without that flag it captures
the actual integrated source unchanged. Read-only shared native/bin is copied
into the snapshot so no worker modifies a shared binary or source checkout.

After fixes (`local-parity/world32-native-002`), sampled frames 120,240,...,1920
are all zero-difference at tolerance 0. Frame 0 has 143 differing Mario pixels
against the old restored-state screenshot; full continuous-reference video is
queued to distinguish snapshot-prefix loss from an initial OAM error. The
17-sample diagnostic is committed as `tests/fixtures/world32_native_samples.json`.
This is explicitly not whole-movie image acceptance. Full-frame continuous
reference and native captures are being collected under new output directories.


## Continuous original video proof

`local-parity/world32-continuous-reference-005/` provides all 2218 continuous
screenshots for the unchanged original-clear movie. Its proof passes exact
comparison of all decoded states and all comparison APU writes against
`world32-original-route-final-002`. Nine origin-boundary APU writes remain
in the raw evidence; the existing shared proof excludes them only because
the saved-origin trace has no frame-zero writes.

The 3-2 wrapper must omit the controller input at comparison frame zero:
the saved-state run observes that origin without advancing input. All later
input boundaries retain their original frame indices. This is input schedule
alignment, not image/state shifting or tolerance relaxation. Failed attempts
003 (input consumed at origin) and 004 (all input boundaries delayed) remain
on disk. The successful 005 proof is summarized in
`tests/fixtures/world32_continuous_reference.json`.

Main `13cc2bc` has the three render hooks and shared clear/transition fixes.
Subsequent native runs omit `--stage-render-hooks`; no shared files are patched
in the worker. Complete native comparisons and modeled audio are pending.


## Flag-contact animation hook (awaiting full native verification)

Full 2218-frame old native comparison against continuous reference 005 has
12 mismatches: frames 1464/1465/1468/1469/1472/1473/1476/1477 each have
89 Mario pixels; 1998 and 2000..2002 concern the old shared transition.
At contact frame 1459 ROM animation timer/reload/control is 2/2/1, while
old host is 4/4/1. At 1460 ROM changes reload to 4, retaining timer 1.
The collision frame still uses the animation-speed reload selected during
normal player movement; forced-down climbing starts on the following pass.
Source: `game/player/physics.asm` climbing-speed selection and
`rendering/actors/player.asm` animation reload (local reconstructed source).

Module helper `world32FlagAnimationTimer(g)` preserves the existing reload
while `stateTimer==0`, and selects 4 after the first course-clear movement.
Parent hook: in `updatePlayerAnimationState`'s `flagSlide` branch replace
`p.playerAnimTimerSet = 4` with
`p.playerAnimTimerSet = isWorld32(g)?world32FlagAnimationTimer(g):4`.
No shared checkout file is changed here. The optional
`run_world32_actual.py --stage-animation-hook` applies only this replacement
in a fresh diagnostic snapshot and records it for review. Do not pass it
after the hook is formally integrated.

Old native full-003's semantic events (158) and modeled APU writes (13823)
already pass exact comparison, under `world32-audio-diagnostic-003`.
PCM rendering and all gates against the corrected native remain pending.


## Remaining transition-only pixels after contact fix

`world32-native-animation-006` is a complete 2218-frame capture based on
main 13cc2bc plus the now-integrated contact-animation hook. Exact image
comparison `world32-native-comparison-006` has only four failures:
1998 = 216 pixels (unwanted central WORLD 3-2 completion overlay),
2000/2001/2002 = 61440 pixels each (daytime blue instead of black blanking).
All eight contact-animation mismatches are resolved. No missing frames.

Shared render integration required: exclude `isWorld32(g)` from the
`drawHud` levelComplete central-label branch; include destination
`isWorld33(g)` in the night-black `nextStageLoad && stageLoadFrames<=3`
branch. `run_world32_actual.py --stage-transition-render-hooks` applies
exactly these two changes only in its diagnostic snapshot and records them.
The ordinary runtime checkout is untouched. Parent is producing standard
reference artifacts; worker does not repeat that reference capture.


## Final worker handoff to parent

Committed `tests/fixtures/world32_native_handoff.json` records exact paths,
hashes, the four remaining full-movie image differences, and gate scope.
Parent's standard full reference under
`D:/workspace/eve-demos/super-mario/local-parity/world3-development-20261203/strict32-main/reference/world-3-2-original-clear`
has a passing 2218-state/APU continuous proof. Its movie hash is
`09d3eefb12dc159002efea1b9032a76a243f0ac07b8db5b2cecb3f2909c4ac0c`.
JSON content equals the worker bf2... movie, but the file bytes/hash differ;
never relabel old native manifests as the new hash.

Parent 4d0d6ca covers the night-black loading condition. At handoff its
`drawHud` central levelComplete-label branch still needs `&& !isWorld32(g)`
to remove frame 1998's extra 216 pixels. This was reported before parent
final capture. Parent owns final native and six-gate acceptance. Worker
queued native 010 was canceled before acquiring the GPU lock; the lock was
not touched. Failed Vulkan startup directories 004 and 008 are retained.
No claim of a passing whole-movie image gate or all-six-gate completion is
made by this handoff. No ROM or shared-runtime edits are part of worker commits.
