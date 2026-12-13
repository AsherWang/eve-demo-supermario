# 4-2 destination entrance dependencies

Scope: **only the first 48 original columns of 6-1, 7-1 and 8-1**. This does
not complete any of those courses, their bonus routes, or the 4-2 warp routes.
World 5-1 remains owned by `world44_entry51.nut` and is unchanged.

## Integration contract

`scripts/warp_entries.nut` exports:

- `startWarpDestination(g, world)` — loader for the LEVEL_DATA callback.
- `isWarpDestinationEntry(g)` — worlds 6–8, level 1.
- `warpDestinationDescriptor(world)` — `entryOnly=true`, 48 columns, original
  area pointer, no playable bonus destinations and no reachable invented goal.
- `warpDestinationTileTexture(g,tx,ty,tile)` and
  `drawWarpDestinationBackground(g)` — original metatiles; night backdrop in 6-1,
  AreaStyle 2 snow scenery palette in 7-1.
- `isWarpEntryBeetle(e)` / `drawWarpEntryBeetle(g,e)` — original Buzzy graphics,
  sharing existing normal-enemy movement and shell behavior.

Call `startLevel(g, world, 1)` at warp loading completion to preserve powers,
score, coins and lives while resetting the area. Do not bypass the shared
stage reset. The 4-2 vine-warp order is left **8**, middle **7**, right **6**.

`tools/parity/warp_entry_hooks.py:apply` is the executable minimal integration
recipe for main, LEVEL_DATA, rendering and fire immunity. It is applied only in frozen test snapshots here; the parent owns the
actual integration commit. After merging main 8031034, the random-register
hook advances the alias returned by `world41SharedRandom` once per destination
NMI; the 4-2 handoff retains `world42Transition.random` by reference. No
input/movie/frame index controls gameplay.

The shared ground-object capability drives pipe plants, jumping Koopas,
ordinary enemy slots and interactions. Secondary hard mode enables flagged spawns in
these destinations; ordinary walker speed still uses primary hard mode. The entrance parser retains stream order and the ROM's
ScreenRight skip rule. 6-1's first Lakitu is at x=512; 8-1's first Buzzy Beetle
is at x=288. Neither is hidden to make captures pass.

## Provenance and reproduction

ROM SHA256:
`f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de`.

| Entrance | Area pointer | Area stream CPU address | Enemy stream CPU address |
|---|---:|---:|---:|
| 6-1 | 0x2e | 0xa95b | 0x9ff1 |
| 7-1 | 0x33 | 0xab7e | 0xa08e |
| 8-1 | 0x30 | 0xa9ff | 0x9ffb |

`tools/extract_warp_entries.py --rom <verified ROM>` resolves both original
pointer tables, parses record boundaries to terminators, and extracts CHR and
ground palette data. `tools/parity/warp_entry_capture.py --world 6|7|8 --rom
<ROM> --output <fresh output>` captures both original area-parser metatiles
and collision buffers. Its flying/invulnerable geometry fixture is explicitly
for map extraction, never gameplay/entrance acceptance.

Capture Lua is written before `capture_lock(wait_seconds=1800)`. All generated
game assets and source are checked in; shipping/runtime does not access a ROM,
emulator, reference checkout or SDK.

## Evidence status

Initial simulation evidence: `local-parity/warp-entries/unit1/log.txt`, nine
cases (three power states × three entrances), every case accepts 40 right-input
frames while preserving progress. The 8-1 beetle is checked awake and present.
Map captures: `local-parity/warp-entries/maps/{61,71,81}/columns.jsonl`.

6-1 normal entrance + 40 right frames: **all six gates passed**, zero-tolerance,
at `local-parity/warp-entries/strict61-b/case/reports/warp-entry-61-right40`.
The earlier `strict61-a` preserves an SDK Vulkan startup failure.

After merging main 8031034, `local-parity/warp-entries/current-head-cpu/log.txt`
records 18 successful simulation cases: direct entrances and actual
`tryWorld42Pipe` / transition / `startLevel` handoffs for each destination and
each of small/big/fire Mario. All preserve progress and accept 40 right frames;
handoffs verify the shared random-register alias. These fixtures place Mario
on the actual warp pipes; they do **not** prove full 4-2 branch traversal.
Reproduce with `warp_entry_test.py --output <fresh output>`.

7-1 first strict attempt `strict71-a` passed states/events/APU/audio/artifacts
but failed images (562 pixels each frame): missing snow scenery palette.
Corrected extraction now applies the ROM's AreaStyle 2 snow packet. Retest and
8-1 strict results are pending; failed evidence remains preserved.

`warp_entry_case.py` freezes all runtime/assets/tools before the shared GPU
wait and runs the standard comparison case with 41 observations (origin plus
40 right-input frames). `run_case` owns the lock; there is no nested lock.
