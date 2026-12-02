# World 3-1 Hammer Bro edge/OAM correction

Base: main d1e4584, merged into the existing world34-development worker. No World34 or shared simulation/world21 changes. Only the focused follow-up commit is intended for cherry-pick (not the worker merge commit).

## ROM behavior and fixes

- `GetEnemyOffscreenBits` shifts the horizontal mask right four bits; `MoveHammerBro` tests `$0c`. For an integer camera edge the admitted origin is relative X 1..247, not an entirely visible 16-pixel rectangle. Enemy processing uses the current scroll projection supplied by `updateGoombas`, not the preceding `g.cameraX`.
- `DrawHammer` uses successive ADCs for both cells. Absolute cell offsets are `(4,0),(4,8)` for poses 0/2 and `(0,4),(8,4)` for poses 1/3. Runtime OAM emission and offline composite extraction now agree.
- `DrawHammer` clears Misc_State and hides both cells when `Misc_OffscreenBits & $fc` is nonzero. Keeping an AABB-overlapping hammer alive left extra pixels and occupied misc slots. This uses the same horizontal boundary and vertical origin 0..223; the module computes the pending scroll for this later misc pass without changing shared simulation.

Verified local ROM SHA256: `f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de`.
Reconstructed source evidence: `rendering/positioning.asm`, `game/enemies/runtime.asm`, `game/objects/dynamic.asm`, `rendering/actors/misc.asm` under main's ignored `local-parity/reference-source/smb1_src/src`.

## Reference observations

Read-only reference: main `local-parity/world3-development-20261203/world31-contact-route-reference`.

| Frame | Misc slot | State | World x,y | Camera | Raw OAM (x,y) |
| --- | --- | --- | --- | --- | --- |
| 682 | 2 | 0x8f | 1813,104 | 1566 | (251,104), (251,112) |
| 698 | 6 | 0x8f | 1852,98 | 1606 | (250,98), (250,106) |
| 745 | 2 | 0x81 | 1761,124 | 1723 | (42,124), (42,132) |
| 746 | 2 | 0x81 | 1760,125 | 1726 | (34,129), (42,129) |

The native render API uses raw OAM Y+1. Isolated OAM assertions verify this explicitly.

## Validation and route impact

`tests/parity/test_hammer_bros.py`: six tests, including native scenarios, original lethal-contact regression, 384 CPU gravity vectors, extractor reproducibility for all runtime cells, corrected composite geometry, and 3076 direct py65 executions of the original horizontal-mask routine across page boundaries. Set SMB_ROM and EVE_EXE to the main repository's read-only resources; py65 is an offline test dependency.

New `hammer_bros_throw` fixture/regression replays controller input continuously from the normal parity origin for frames 0..1099 and checks all nine misc slots against original RAM (occupancy, state, x, y). The fixture was derived from the above reference and the new successful `world31-search-contact-prefix/movie.json`; it is not loaded by production. First throws at 682/698 match, no deaths, three lives. Unit-only camera/OAM cases are separate from this movie replay.

A separate complete 2193-frame CPU replay of that supplied movie reaches 3-2 with three lives. All 2193 player/camera/lives/death/world/level/state rows are unchanged versus d1e4584 with the same inputs. Other inputs can intentionally produce different hammer collisions because admission and retirement now match the ROM. This is not a full native six-gate acceptance claim.

Local evidence: worker `local-parity/hammer31-fix-01/` contains the runtime snapshot, baseline/fixed/final CPU logs, cropped 1100-frame movie, copied reference screenshots, captures and zero-tolerance pixel reports. Original movie/reference and comparison tools are unchanged. GPU capture uses the common-repository lock, wait600; failed comparison output is retained.

The first capture corrected spawn/shape and left 18 differing frames. Thirteen were hammer retirement; five later differences (987,990,1010..1012) were near the stomp floating score. The second capture validates the retirement correction (results recorded below).

## Asset ownership

The four checked-in combined `hammer-{0..3}.png` previews are legacy and are not loaded by the current per-cell OAM renderer. This task's explicit file scope excludes production assets, so they were not edited. The extractor now generates correct composites; the reproducibility test still requires every runtime sprite/cell and provenance file to match byte-for-byte, and separately checks all four regenerated composites against their two original cells. A future authorized asset refresh should regenerate these four previews with the corrected extractor. No ROM is committed.

## Final native result

Second capture `actual-02` / `comparison-02/report.json`: 1100 frames compared, 1095 exact, five mismatches, zero missing; channel tolerance and allowed mismatch count both zero. Frames 0..986 are entirely pixel-exact, including every Hammer Bro/hammer frame. Remaining differences are 987 (67 pixels), 990 (19), 1010 (1), 1011 (17), 1012 (41). They occur after all original hammer misc states are zero, around the shared Koopa stomp/floating-score region (e.g. frame987 box x109..124,y143..158). No shared score/render changes were made. Full screenshot parity therefore remains FAIL for this 1100-frame prefix, and whole-level six-gate acceptance was not run or claimed.

The common GPU lock was released normally after both captures. Corrected preview outputs are available locally at `local-parity/hammer31-fix-01/corrected-assets/`; they are not staged. All six regression tests were rerun successfully after the final OAM assertions.
