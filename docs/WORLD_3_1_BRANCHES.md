# World 3-1 branch roundtrips

Working tree: `codex/world32-development`, integrated with main's pipe-rim
validation `4f50b19`. Descriptor/fixture correction committed separately as
`7e7dcfd` (main cherry-pick `174ff22`). No comparison tolerance is changed.

## Acceptance scope

Both branches require controller-only entry from the normal main-course
entrance, traversal, and return, plus all six original comparison gates.
Parser captures and injected branch fixtures are map/unit evidence only.
Underground has passed all six gates on the parent's frozen `17c025c`
runtime, registered by main `6f08d25`: 857/857 exact images, artifact/state/
event/APU/audio gates all pass. Main evidence is
`local-parity/reports/world-3-1-branch-underground/summary.json` and capture
root `local-parity/world31-underground-final-20261208`. Sky also passes all
six gates on frozen `21c272c`: 2332/2332 exact images, no missing frames.
Canonical evidence: `local-parity/reports/world-3-1-branch-sky/summary.json`.
The diagnostic sections below retain their original failed/pending stages;
the final review below supersedes those historical acceptance statuses.

Latest integration includes shared fix `2690029`. The unchanged 857-frame
movie now passes all selected state fields in
`local-parity/world31-branch-pipe-comparison-014/state-report.json` against
reference-007. CPU-014 enters at 475 and returns at 748, three lives, no death.
The earlier 108-frame and page-coordinate differences below are historical,
resolved by that shared fix. `world31-branch-pipe-six-013` is the frozen
post-state-fix six-gate run: five gates passed, with only six uniform
night-blanking images failing (434-436, 650-652). The parent subsequently
fixed those in `17c025c` and completed the passing capture cited above.

The completed pre-fix `world31-branch-pipe-six-012` preserves all six failures:
857 image pairs, 622 exact matches; first pixel mismatch is 434. Its artifact
failure is APU replay write mismatch, not missing images. Run 009 failed to
load the missing native audio DLL; restored main's existing native/bin before
012. The wrapper now checks that prerequisite before freezing or waiting.

## Underground

The actual entrance is column **38**, row **9**, metatiles `$10/$11`.
Column 32, row 10 is an ordinary `$12/$13` pipe and cannot be entered.
The return is page 4, pipe column 67.

`tests/parity/movies/world-3-1-branch-underground.json` now contains the 857-frame
normal-controller route from `local-parity/world31-branch-pipe-search-007`.
Movie SHA256: `f2046a1730e7ad8e909f35c7e8b6b0eb0d7c4e34adba1643379066e6fe4965cf`.

- Original `world31-branch-pipe-reference-007`: entered control frame 475,
  returned frame 748, three lives, no death. Continuous video reproduces all
  857 states and comparison APU writes.
- Host `world31-branch-pipe-cpu-007`: entered 475, returned 856, x1080, three
  lives, no death. CPU evidence is not six-gate acceptance.
- `world31-branch-pipe-comparison-007/state-report.json`: original camera is
  1024 from frame 434, host camera 0; original player x1048 at frame 458,
  host x24. These are page-coordinate differences, not permission to relax
  state comparison.
- Both started the side pipe on frame 574 in this historical capture. Original begins reload at 626;
  host at 734 (108 frames late). First horizontal acceleration difference
  is frame 575. These shared-runtime findings are reported to the parent;
  the branch worker does not edit shared implementation files.

## Sky

Vine brick: column 131, row 5. Lower access ledge: row 8. Return: page 10.
Normal-entry controller approach search is ongoing. Waypoint movies in
`world31-branch-vine-*` are not accepted branch routes. Acceptance requires
reaching x1328 (column 83, after the far cloud floor) while in normal sky
control before returning; an immediate fall near the entrance is rejected.

## Tools and evidence preservation

`world31_branch_search.py` searches copied states but exports only controller
inputs. Every candidate is replayed from a fresh normal entrance. Stride,
search target, and optional best-waypoint export affect search only.
`WAYPOINT_ONLY` is not a successful route.

`world31_branch_replay.py` records CPU states, events, branch milestones,
lives and death. It never claims image/audio gates.

`world31_branch_reference.py` uses standard original capture and continuous
video proof under `world23_capture_lock.capture_lock`. It checks actual area
bases (`$a61b`, `$ad7b`, `$abd9`), normal control, traversal, return and death.
`test_world31_branch_verifier.py` uses explicitly synthetic RAM to test
acceptance rejection rules; it is not gameplay evidence.

`world31_branch_case.py` freezes runtime/assets/tools/movie and writes a hash
manifest before waiting for GPU availability. It invokes standard `run_case`
without nesting its lock, retaining all standard six-gate thresholds.
`world31-branch-pipe-six-008` preserves the 120-second lock-acquisition
failure; `world31-branch-pipe-six-009` is the subsequent frozen case.

## Superseded failures: not a collision-order finding

The old 711-frame candidate in `world31-branch-pipe-{cpu,reference,comparison}-002`
died on original frame 238 because the host descriptor incorrectly allowed
the ordinary column-32 pipe. The prior suspicion of shared collision ordering
is withdrawn. Original frame-238 block buffers `$580/$581` contain `$12/$13`.

The old 747-frame candidate did not enter on original (`reference-003`).
Holding down longer (`reference-005`) and aligning x520 (`reference-006`)
also failed to enter that ordinary pipe. Their complete evidence remains.
The old input is additionally retained as
`local-parity/world31-branch-pipe-old-movie-747.json`.

No ROM is committed. Failed captures, searches and comparisons are retained
in their original directories.

## Sky normal-controller route (2332 frames)

Committed candidate: `tests/parity/movies/world-3-1-branch-sky.json`,
SHA256 `cf9c9cf3a396b3b7e58cf83c80f03df7c0f2f7224c78ade8216bb005a1bf6c6b`.
Host CPU-028 and original reference-028 both enter normal sky control at 1595
and return to main x2600 at 2331, three lives and no death. Original reaches
x1489, host is incorrectly clamped at x1359; both traverse beyond the far
cloud floor. Reference continuous-video proof passes all 2332 states and APU
writes against the restored original capture, not against the host.

The 1100-frame vine-growth prefix reference/cpu/comparison-022 passes selected
state comparison. Full comparison-028 still fails: engine subroutine at 1183,
snow palette packet at 1275, and early sky scroll clamp from 2086. On original
frame 2137 parser column 100 is consumed, `$0723` becomes 1, and camera stops
at 1250 after that frame's scroll. Do not hard-code the observed final camera
position or relax comparison. Parent owns these shared fixes and descriptor
boundaries. `world31_branch_sky_shared_differences.json` records exact rows.

Route search reaches the lower ledge from the right with a held run/jump
suffix (probe-021), triggers the vine (grow-022), settles on the lower rim
(edge-025), then jumps and attaches (probe-027). All prefixes are replayed
from the normal entrance; copied search states never become replay fixtures.
Final roundtrip-028 exports only controller inputs. Native six-gate capture
awaits the parent's shared-state fixes; this is not strict acceptance yet.

## Sky native baseline and tail correction

`world31-branch-sky-six-029` preserves a Vulkan window-creation failure.
The successful capture in `world31-branch-sky-six-030` runs all 2332 frames:
artifact, selected state, events, APU and audio pass; images fail only at
1254-1257 and 2089-2281 (197 total). No threshold changed.

The tail correction restores columns 86-101 from the original 102-column
map capture whose SHA256 already matches the committed manifest:
`e42f5aca3d9df74d4bf2ca21944d92e818758ee52b9f936ed4266e117c0cbbcd`.
Existing columns 0-85 remain identical. Only columns 86/87 contain additional
coins; the rest are empty. Main and underground maps are unchanged.
`world31_branch_restore_map.py --columns <original sky/columns.jsonl>` checks
that hash and the complete existing prefix before restoring the full export.
After regenerating with the older capture tool, run this restoration step.
The original evidence is retained in main's
`local-parity/world3-development-20261203/branch-maps/sky/columns.jsonl`.

Sky-return blanking is black for World 3-1 at 2279-2281; the branch worker
changes only that return condition. Parent handles the separate entry
frames 1254-1257. CPU-031/comparison-031 still pass every selected state
field after the map extension. Three-power branch regressions assert all
three tail coins. Final native verification remains pending integration.

## Final sky review (2026-12-09)

`world31-branch-sky-six-032` passes artifacts, frames, states, events, APU,
and audio with unchanged comparison tolerances. The frozen runtime is
`21c272ca832da0eca44a82ee7b0398547973a792`; movie SHA256 is
`cf9c9cf3a396b3b7e58cf83c80f03df7c0f2f7224c78ade8216bb005a1bf6c6b`.
The original reference028 and its continuous-video provenance are reused;
no successful capture was repeated for registration. Failed029/030 remain.

The full normal-controller route retains three lives without death: sky
control1595, maximum sky x1489, main return2331 at x2600. Reviewed native
screenshots (and matching original frame hashes) are recorded in
`tests/fixtures/world31_branch_sky_native.json`:

| Frame | Visual review |
| --- | --- |
| 0 | Normal 3-1 castle entrance and snow course |
| 1183 | Mario attached to the grown vine above the brick ledge |
| 1595 | Vine emerging through the cloud floor, sky control restored |
| 1800 | Mario traversing cloud floor below coins and moving platform |
| 2180 | Cloud floor ends; the restored tail coins remain visible during departure |
| 2331 | Mario back above the main snow course after branch return |

Canonical evidence is archived in the main repository under
`local-parity/{reference,actual,reports}/world-3-1-branch-sky`.
All 4698 reference, 5705 actual and 14 report files were SHA256-checked
against032. The canonical actual directory also carries
`branch-frozen-manifest.json`; reports carry `review-contact-sheet.png`.
The fixture records screenshot file hashes, summary/manifest hashes,
roundtrip verification and all six gate results. `branch_review` now includes
both required roundtrips; `world3_strict_evidence.json` includes the sky case.
This registration changes no runtime, movie, comparator or tolerance and
performs no new main-route or 2-4 capture.

The canonical inventory check now reports **7/32 complete, 25 pending**,
including all four World 3 levels. The check used main canonical artifacts
and this worktree's updated inventory; full output is retained at
`local-parity/world31-branch-sky-six-032/level-acceptance.json`.
The earlier CPU fixture retains x1359 and its false six-gate flag as historical
pre-fix data, explicitly superseded by `world31_branch_sky_native.json`.
