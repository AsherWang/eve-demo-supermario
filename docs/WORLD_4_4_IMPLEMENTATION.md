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
