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
Render the 3-2 sky black and use its own metatile table, not 3-1 snow tiles.
Draw shared plants using the ground actor path. World-aware reset, death and
next-stage dispatch must precede legacy `g.level==2` routes to 1-2.
Next-stage loading must use descriptor time 300 rather than world-wide 400.

## Original data audit

Verified ROM SHA256:
`f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de`.
World3Areas = `$24,$35,$20,$63`; 3-2 uses GroundArea22.
Area stream `$ac02`, length 51; enemy stream `$a0b3`, length 37.
Header `$96,$31` selects nighttime ground with 300 seconds.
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
- Full normal route, regression results and retained evidence will be added
  after execution; partial maps and local probes are not whole-level passes.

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
castle flag 1860. Evidence `local-parity/world32-route-final-001/` includes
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
is retained. Original-ROM route result is pending at this checkpoint.
