# World 4-2 underground warp5 strict evidence

Accepted route: `tests/parity/movies/world-4-2-warp-5.json`, unchanged fixed
normal-entrance input, 2354 frames. This document accepts only underground-5;
the parent owns the overall World 4-2 checklist and packaging.

`local-parity/world42-warp5-canonical-010` passed all six gates:
artifacts, frames, states, events, APU and audio. All 2354 images match exactly;
missing frames, failed frames, channel tolerance and permitted mismatched pixels
are all zero. The route auditor additionally passed canonical movie/ROM identity,
normal origin, loaded-area topology, uninterrupted traces and destination control.

Loaded original area sequence: `$a834` at frame 0, `$acda` at frame 335,
then real World 5-1 `$a83d` at frame 2114. Both traces retain three lives without
death. Frames 2314–2353 are normal 5-1 gameplay (engine 8, task 3), with held-right
movement from X=75 to X=133. No checkpoint, teleport or test-state entry is used.

Machine-readable proof and report hashes:
`tests/fixtures/world42_warp5_evidence.json`.
Full reports: `local-parity/world42-warp5-canonical-010/capture/reports/world-4-2-warp-5/index.html`.
Route audit: `local-parity/world42-warp5-canonical-010/route-audit.json`.
Frozen runtime commit: `9b7f5d9`; the fixture records its full hash and frozen
manifest digest. Every frozen file was checked against the working tree before
this evidence was written.

The final run reused the byte-identical original capture from canonical-003.
It used `world4_run_case.py`, one shared capture lock with a 1800-second wait,
the main repository's EVE/Mesen tools and ROM, and process-local
`VK_LOADER_LAYERS_DISABLE=~implicit~`. `SDL_VULKAN_LIBRARY` was unset.
Earlier Vulkan startup failures are retained as diagnostics and are not evidence
of gate passes. Canonical-008 reached five passes with only frame 1943 differing;
canonical-010 independently recaptured the complete host route after the final fix.

Integration order after the parent's already-integrated warp/OAM changes:

1. `8b5df3a` — retain both prepared and DMA plant pages at warp activation.
2. `9b7f5d9` — shared drawing hook for those two presentation transfers.
3. This evidence commit.

The final fix changes only plant presentation after retirement; it does not
advance plant motion/collision or change route inputs or comparison thresholds.
