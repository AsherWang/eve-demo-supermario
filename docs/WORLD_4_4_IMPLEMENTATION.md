# World 4-4 implementation and evidence

Branch: `codex/world44-development`, base `bc24b4a`. Owned module/assets/tools; shared simulation hooks committed separately. All seven required full routes are strictly accepted.

## Final full-route acceptance (2026-12-13)

All seven required fixed-input normal-entrance routes pass artifacts, frames, states, events, APU and audio: **42/42 gates, 17,969/17,969 frames, no missing frames, zero channel tolerance and zero allowed mismatched pixels**. Each original trace proves the exact grounded/airborne maze decisions, no death or life loss, normal 5-1 loading and subsequent real right-input movement. No injected checkpoint/test state or map/component-only evidence is accepted. The castle has no reward side-area or warp route.

| Route | Frames | Strict case | 5-1 control frame |
|---|---:|---|---:|
| correct-clear | 2117 | `world44-palette-final-correct-01` | 2079 |
| first-loop-recover | 2525 | `world44-first-loop-strict-05` | 2478 |
| first-lower-recover | 2581 | `world44-first-lower-strict-04` | 2541 |
| second-loop-recover | 2605 | `world44-palette-final-second-loop-01-initretry1` | 2562 |
| second-upper-recover | 2621 | `world44-palette-final-second-upper-01` | 2583 |
| second-middle-recover | 2573 | `world44-second-middle-strict-final-03` | 2541 |
| repeated-loops-recover | 2947 | `world44-palette-final-repeated-loops-01` | 2898 |

`tests/fixtures/world44_evidence.json` records movie identity, frozen manifests, all report hashes, exact route predicates and original control-tail evidence. Its `whole_level_accepted` and `runtime_consistency.passed` are both true. All seven final snapshots have the same 4556 runtime/asset files; the sorted path-to-hash mapping SHA-256 is `e6f4089874dfdf2955e6c3c2843df05fda5a53486fd3993f3e774a0c6181c5a2`. The runtime source includes `9fcdb9a` and `8d6e63c`; queue tool fix `6dee5f3` changes no runtime behavior.

Final fixes preserve Bowser's initial `$df` direction byte, use bit 0 for rear placement and bit 1 for sprite flipping, and retain the castle sprite palette until the axe-selected VRAM palette packet is consumed. Timer packets discarded by that selection are not later recreated from RAM. This resolves the second-middle edge sprite and repeated-loop HUD discrepancies without frame-specific patches or tolerance changes.

The previously accepted routes were rerun after the flame/shared-hook fixes; all seven final cases also include the final Bowser palette fix. Failed captures and `VK_INCOMPLETE` initialization attempts remain in `local-parity`. The old correct `strict-10` report-only queue timeout was recovered using its existing native capture; final acceptance instead references `world44-palette-final-correct-01`. Only one capture request was queued at a time, with a 1800-second shared-lock window and no nested locks.

Re-audit the seven case directories below with `tools/parity/world44_acceptance.py`; runtime consistency additionally compares the `main.nut`, `config.nut`, `scripts/`, `assets/`, and `native/bin/` entries of their frozen manifests. Parent owns final integration. This accepts World 4-4 and the real 5-1 entry/control dependency; it does not claim the whole of 5-1.

```powershell
./.venv/Scripts/python.exe tools/parity/world44_acceptance.py --case local-parity/world44-palette-final-correct-01 --case local-parity/world44-first-loop-strict-05 --case local-parity/world44-first-lower-strict-04 --case local-parity/world44-palette-final-second-loop-01-initretry1 --case local-parity/world44-palette-final-second-upper-01 --case local-parity/world44-second-middle-strict-final-03 --case local-parity/world44-palette-final-repeated-loops-01 --output local-parity/world44-final-reaudit.json
```

The development milestones below are historical; their pending/failure notes are superseded by this final acceptance.

## ROM data and interface

Verified ROM SHA-256: `f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de`.
World4Areas is `$22,$29,$41,$2c,$61`; 4-4 selects pointer `$61`, internal area 4.
CastleArea2 area stream at `$a210` (127 bytes), enemy stream at `$9d97` (25 bytes).
`tools/extract_world44.py` generates only world44 textures, data and OAM registry; castle audio is shared read-only.
`tools/parity/world44_capture_map.py` extracts geometry through the original parser; collision and loop suppression belong only to this offline geometry fixture, never route evidence.
`tools/parity/world44_reference.py` selects the normal castle entrance before comparison; rejects checkpoint injection.

## Maze requirements

`tests/fixtures/world44_branch_matrix.json` lists required controller-only full routes.
The original loop commands occur at columns 76 and 140. Decisions occur with current parser column zero at pages 5 and 9. First requires canonical player Y `$40`, second `$b0`; both require player state 0 (grounded). An airborne player at the correct height still fails.
Failure subtracts four pages from player, current parser, screen left/right and area-object page; resets enemy/area page select and enemy stream offset/page; restores area stream offset `$12` or `$36`, and kills enemies. Timer and lives are not reset. No reward side-area pointer is present in the castle enemy stream.
Source: original `game/enemies/loop_command_data.asm`, `stream_and_initialization.asm`, `data/levels/index_and_enemies.asm`.

## Reproduce

Use this worktree `.venv/Scripts/python.exe`. Shared tools are under `D:/workspace/eve-demos/super-mario/.tools`; local plugin is independently compiled.

```powershell
./.venv/Scripts/python.exe tools/extract_world44.py --rom 'D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes'
$env:MESEN_AGENT='D:/workspace/eve-demos/super-mario/.tools/mesen/mesen-agent.exe'
./.venv/Scripts/python.exe tools/parity/world44_capture_map.py --rom 'D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes' --output local-parity/world44-map-01
```

Map capture freezes its Lua before waiting on the common `world23_capture_lock.capture_lock`. All output is worktree-local. Data/matrix provenance does not constitute route or strict-six-gate evidence. 5-1 is an entry dependency only and is not claimed complete.

## Runtime milestone (not strict acceptance)

`startWorld44(g)` and `isWorld44(g)` own castle state `g.world44`; dispatch mirrors the accepted World34 hooks. Loader registration: world=4, stage=4, checkpointPage=0. Parent owns shared main/registry/reference dispatch. `world44_harness.py` copies runtime files into ignored output snapshots without replacing runtime behavior.
`beginWorld51Load(g)` retains progress and enters the shared normal next-stage loader. `scripts/world44_entry51.nut` provides `startWorld51(g)`, `world51TileTexture`, `isWorld51`; register world=5,stage=1. Only the first 48 real ROM columns are supplied; 5-1 is NOT complete.

Map `local-parity/world44-map-02` captured all 192 course columns plus 16 guard columns. First failed extraction is retained at `world44-map-01` (2000 frames insufficient for complete tail).
Fixed controller candidate `world44-search-05/movie.json`, freshly replayed in `world44-host-01`, passes host mechanics and 2117-frame no-death entrance/axe/rescue/5-1-control checks. Axe 1209, victory walk 1347, rescue 1534, next-world request 1912. This is host evidence only. Canonical `world-4-4-correct-clear.json` adds a final right-input segment to exercise 5-1 control; must be checked against the ROM afresh.

```powershell
$env:EVE_EXE='D:/workspace/eve-demos/super-mario/.tools/evengine/eve-sdk/win32/bin/eve.exe'
./.venv/Scripts/python.exe tools/parity/world44_simulation.py --movie local-parity/world44-search-05/movie.json --output local-parity/world44-host-01 --self-test --require-clear
./.venv/Scripts/python.exe -m unittest discover -s tests/parity -p test_world44.py
```

Four Python data/map/OAM/origin tests pass. Explicit mechanics fixture exercises both maze decisions at exact/wrong heights while grounded/airborne, checking preserved lives/time/motion and correct stream rewind offsets. It is not normal-route evidence.

## Integrated strict comparison follow-up

Parent main dispatch is merged. `world44_harness.prepare` now copies the real runtime without replacements; `world44_run_case` invokes the ordinary `run_case.py` and optionally reuses a verified matching reference.
Reference `world44-strict-03` proves the full 2117-frame original controller route, both correct decisions 424/924, restored 5-1 control 2079, final X 64, no life loss. Continuous boot has identical state/APU trace. Native initialization failed with VK_INCOMPLETE; preserved.
`world44-strict-04`: artifacts, states, events, APU and audio PASS, frames FAIL (433/2117; zero tolerance). Difference intervals: 217..321, 666..730, 786..887, 1086..1210, 2081..2116. Investigation identifies missing pipe-generated Piranha/slot inheritance, reversal-animation handling and next-world Koopa initialization. These are being fixed and rechecked; not accepted.
`3e298a3` / `a283a56` correct ROM timer headers (castle 400, 5-1 300), entrance acceleration and day-snow packet 9. `9f1a665` / `b4ad15a` add the pipe plant, slot behavior, retained maze nametable buffers, wrapped camera page, castle reversal animation and 5-1 enemy startup. Full integrated CPU replay and mechanics pass after these updates. Visual rerun remains required.

First failed-decision controller diagnostic: `world44-first-wrong-host-02`, 425 frames, no death, decision 424 at Y54 airborne; this prefix is explicitly NOT full branch acceptance. Both maze height/ground predicates also have isolated mechanics tests. Wrong-path camera/nametable behavior awaits full original/host branch comparison.

`world44-strict-05`: all five non-image gates PASS again; exactly four image failures (1173:18px, 1175:49px, 1176:36px, 1178:8px). Original OAM RAM shows the transparent `$fc,$fc` top row of Podoboo still occupying scanline sprite slots. Commit `d368dd1` counts that row without drawing pixels or keying on frames; adds a dedicated unit assertion. `world44-strict-06` queues the normal full native recheck with the exact same reference/movie.

First full wrong-path host route: `world44-first-wrong-host-full-01`, 2525 frames, no deaths. First failure 424 (Y54 airborne), corrected first decision 838, correct second 1333, axe 1620, next-world control 2478. `tests/parity/movies/world-4-4-first-loop-recover.json` includes final 5-1 movement. Full ROM/six-gate proof is still pending. Branch matrix now distinguishes the first upper/lower lanes and second upper/middle/lower lanes; isolated airborne-at-exact-height unit inputs are not claimed controller-reachable.

## Correct-route strict acceptance

`local-parity/world44-strict-06/artifacts/reports/world-4-4-correct-clear/summary.json`: all six gates **PASS** at unchanged zero tolerance. All 2117 frames are present and pixel-identical; selected states, semantic events, ordered APU writes and PCM comparison pass. Original controller proof confirms both correct decisions 424/924 and 5-1 restored control 2079, final X64. Snapshot runtime source includes `d368dd1`; file/report hashes are in `tests/fixtures/world44_evidence.json`.
This accepts only the correct-route case. Overall 4-4 remains development until wrong-lane/airborne/repeated-loop full-route coverage passes; 5-1 remains entry-only.

```powershell
./.venv/Scripts/python.exe tools/parity/world44_run_case.py --rom 'D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes' --movie tests/parity/movies/world-4-4-correct-clear.json --output local-parity/world44-strict-06 --reuse-reference local-parity/world44-strict-03/artifacts/reference/world-4-4-correct-clear
./.venv/Scripts/python.exe tools/parity/world44_verify_route.py --movie tests/parity/movies/world-4-4-correct-clear.json --reference local-parity/world44-strict-06/artifacts/reference/world-4-4-correct-clear
```

## Continued maze recovery work (2026-12-13)

Main `7c3a3df` merged without conflicts as `b9e39ef`; all pre-existing local commits were retained. Parent subsequently integrated `1a6c8a1` and `2a81ce2` into main `dd80b4b`.

- `2a81ce2`: restarted enemy stream skips entries before the visible right edge; the frenzy timer continues while its generator is outside the rewound parser boundary; the flame sequence counter survives the rewind; Bowser collision respects the ROM even-frame phase.
- `fa831d5`: separate shared simulation hook, restricted to World 4-4. Vertical collision selects the post-gravity speed, including the frame whose upward displacement ends at speed zero. The original first-lower candidate now matches all 2765 state frames; that candidate itself does NOT clear in the ROM and is retained only as a failing diagnostic.
- Current owned-module follow-up: preserve the preceding OAM page for the single rewind presentation and treat the axe as solid to side probes while retaining its foot action. An earlier second-loop candidate reached the axe from the side in the host but was correctly blocked in the ROM. New input tails are required; failed traces remain intact.
- Correct-route state regression: `world44-apex-correct-cpu-01` PASS, 2117 frames. First-airborne-loop state regression: `world44-first-loop-regression-cpu-01` PASS, 2525 frames. CPU results do not replace strict six gates.
- Fixed-input candidates now cover first lower, first airborne, second upper, second middle, second airborne and repeated first-loop failures. All include the actual 5-1 loader and right-input control tail. Final strict acceptance is still pending.

GPU capture attempts are serialized using the shared lock with a 1800-second wait, after freezing the runtime. Waiting-only captures were exited on parent request to allow 4-1 native captures to acquire the non-FIFO lock; their frozen directories are retained. The active first-lower capture was allowed to finish. Subsequent recovery captures are queued sequentially, not as a large concurrent wait group.

`tools/parity/world44_acceptance.py` audits the unchanged six reports, every zero-tolerance frame, original route trace, exact ground-lane/airborne predicates, and real 5-1 control. It will not accept a partial route matrix.

### Second-airborne recovery, strict-03

`local-parity/world44-second-loop-strict-03` independently verifies the 2605-frame ROM route: correct first decision 424, airborne second failure 924, corrected second decision 1418, restored 5-1 control 2562, no life loss. Artifacts, states, events, APU and audio PASS. Frames FAIL: 122 differences starting at 1580, confined to the final-room actors. This is not strict acceptance.

`786e278` fixes the observed cause: a flame's offscreen cleanup must compare its origin with `ScreenLeft - $48`; using its width plus a host-specific margin released slot 0 early and made the final firebar inherit slot 0's angle instead of slot 1's. ROM slot/angle diagnostics and all 2605 CPU state frames match after correction. Correct-route and first-airborne-recovery CPU regressions also pass. Fresh native checks are pending; the seven-route acceptance audit remains fail-closed.

### First-maze recovery acceptance

- `world44-first-loop-strict-04`: all six gates PASS over all 2525 frames at zero tolerance. Original decisions: airborne failure 424, corrected first 838, correct second 1333; normal 5-1 control 2478, final X78, no life loss.
- `world44-first-lower-strict-03`: all six gates PASS over all 2581 frames at zero tolerance. Original lower-grounded failure 463, corrected first 891, correct second 1395; normal 5-1 control 2541, no life loss.
- `world44-second-loop-strict-04`: five non-image gates PASS; remaining 47 image failures are the Podoboo's inherited vertical fraction. Commit `2d99dd8` preserves the flame lane in the aliased Enemy_YMF_Dummy slot byte; native verification pending.

The v2 evidence index records report hashes and original route predicates. Three of seven required routes are accepted; no whole-level claim yet. Correct strict-08 preserves a VK_INCOMPLETE initialization failure and does not invalidate the prior accepted correct-route evidence.

### Remaining second-maze diagnostics

Second-middle strict-final-01: all five non-image gates PASS across 2573 frames; exactly one image failure at 1576 (17 pixels at x255). ROM InitBowser stores `$df` in MovingDir as well as the fire timer. Graphics/rear placement reads bit 0, whereas patrol compares the full byte with 1. Preserving that initial byte and testing bit 0 fixes the prematurely left-facing rear at the right screen edge. Full CPU replay and mechanics pass; fresh native acceptance remains required.

Second-upper strict-final-01 has a parser-task-7 ambient flame admission discrepancy; `7a09e94` defers admission while retaining global timer progression. CPU whole-route states pass after the fix; native retry is pending.
