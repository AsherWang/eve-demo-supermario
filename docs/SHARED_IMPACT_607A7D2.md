# Shared-runtime impact audit: 4f50b19 to 607a7d2

## Result

The five existing fixed movies produced **11944 state rows and 939 event rows identical to their prior native captures**, comparing every parsed JSON field and record in order. All strict CPU state/event comparators passed. The added ground-landing and World 3-2 loader branches had **zero hits**, including initialization before frame 0.

| Fixed movie | State rows | Event rows | Full state/events equal | New branch hits | New capture required for this delta |
| --- | ---: | ---: | --- | ---: | --- |
| world-2-2-strict-clear | 3800 | 336 | Yes | 0 | No |
| world-2-3-strict-clear | 2132 | 183 | Yes | 0 | No |
| world-3-2-original-clear | 2218 | 158 | Yes | 0 | No |
| world-3-3-original-candidate | 1973 | 191 | Yes | 0 | No |
| world-3-4-original-clear | 1821 | 71 | Yes | 0 | No |

## Impact analysis

- Render changes to floating-score origin/OAM priority, bump backgrounds, the castle-flag early return, and transition blanking are effective only for World 3-1. The non-3-1 floating-score Y arithmetic remains unchanged.
- Full recorded paths are 2-2 -> 2-3, 2-3 -> 2-4, 3-2 -> 3-3, 3-3 -> 3-4, and 3-4 -> 4-1. None enters 3-1, sky, or a vine/areaReload route; transition tails were included.
- World 3-2 enables ground runtime, so the capability check alone cannot exclude the enemy change. Logging confirmed no added landing or loader branch execution in its fixed movie, including initialization. Its standalone parity origin does not pass through the continuous 3-1 -> 3-2 loader.
- Sky scrolling, vine exit height, and sky-entry blanking changes have no reachable changed path in these five movies.

This supports retaining the existing native evidence for these fixed routes. It is not a new native six-gate run on 607a7d2, and does not change the captures' original revision provenance or whole-level acceptance.

## Evidence and hashes

Tracked machine-readable evidence: [shared-impact-607a7d2.json](evidence/shared-impact-607a7d2.json). It records full source commits, original movie hashes, both raw trace hashes, a shared canonical-JSON hash for each equal trace pair, replay/log/report hashes, branch counts, exact stage frame ranges, and the archived runtime-manifest hash. Canonical JSON uses sorted keys, compact separators and UTF-8; raw hashes preserve each file's original formatting.

Evidence JSON SHA256: `82283c9f97a116e1f484b29cbf46357ac4b30eb36a8159ca3ffe5173fb741fd5`.

Archive in the `world33-development` worktree: `local-parity/shared-impact-607a7d2-20261209/`. It retains the full frozen snapshot, generated replay scripts, original engine logs, traces, comparison reports, original summary and runtime manifest. Copying from the temporary audit directory was verified byte-for-byte. The archived replay scripts retain their original temporary output-path literals for provenance; the CPU audit does not use native capture output.

The snapshot was exported from commit 607a7d2. Only three print-only insertions were made to its simulation source to log the added branches; reversing those insertions was checked against the exact committed source, and other runtime Squirrel files were verified against that commit. Every engine invocation was `run --no-window`; no GPU capture or lock was used. This archival task reran equality/hash verification, not simulation.

## Follow-up boundary

World 2-4 is excluded: its known 2800-frame pixel failure and repair remain with the separate owner. Any subsequent 2-4 repair that changes shared runtime/render paths requires a new impact audit before extending this conclusion. Production files, movies, references, tolerances and acceptance registrations were not changed by this audit or archival task.
