# World 4-4 implementation and evidence

Branch: `codex/world44-development`, base `bc24b4a`. Owned module/assets/tools only. No whole-level acceptance yet.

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

`startWorld44(g)` and `isWorld44(g)` own castle state `g.world44`; dispatch mirrors the accepted World34 hooks. Loader registration: world=4, stage=4, checkpointPage=0. Parent owns shared main/registry/reference dispatch. `world44_harness.py` copies/adapts shared files solely in ignored output snapshots.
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
