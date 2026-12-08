# Independent World 2 regression against main 4f50b19

Scope: fixed canonical whole-route movies for World 2-2, 2-3 and 2-4. No production changes, reference updates or tolerance changes.

The existing `codex/world33-development` checkout was clean at `49a2d30`. Merge `363941a` integrates main `4f50b19e7f863c2d7202af44f3ca36b73c4647f1`; its tree matches main exactly. The campaign document add/add conflict was resolved by retaining main's complete version.

Evidence root: `local-parity/world2-main4f50b19-regression/` in this worktree. `freeze.json` records the merged commit and SHA256 of frozen files. Runtime, movies and parity tools were frozen before GPU lock acquisition. `canonical-*.json` records the original main-repository canonical paths and every reference file hash. Reference copies are used for extraction so canonical references remain untouched.

| Case | Frames | Movie SHA256 | CPU states | CPU events |
| --- | ---: | --- | --- | --- |
| world-2-2-strict-clear | 3800 | 846e681bd4f756093cb0a0de6c9f13fd90ea11e988bf3211e92e50aac5e680c9 | PASS | PASS |
| world-2-3-strict-clear | 2132 | bbcfa206ce376ac475dacb48ca0b9c5ad33dfdad13401d8fa6e2113db539af2e | PASS | PASS |
| world-2-4-original-clear | 2800 | 71e117e31349a1e0e8856b87de5816c3331ef12296bf3862bee21db91323a849 | PASS | PASS |

CPU evidence: `cpu-summary.json`, plus `cpu/<case>/diagnostic.json` and `cpu/<case>/reports/{state,event}-report.json`. CPU success alone is not six-gate acceptance.

Native runner: `python tools/parity/run_world2_main4f50b19_regression.py native --case <case>`. Each invocation acquires `world23_capture_lock.capture_lock(wait_seconds=1200)` once, uses frozen `run_actual.py`, imports frozen `run_case.main` with `--skip-runs`, and releases the lock before another level starts. It does not invoke the nested-lock `run_case.__main__` entry point.

## Native six-gate results

| Case | Frames | artifacts | frames | states | events | APU | PCM |
| --- | ---: | --- | --- | --- | --- | --- | --- |
| 2-2 | 3800 | PASS | PASS | PASS | PASS | PASS | PASS |
| 2-3 | 2132 | PASS | PASS | PASS | PASS | PASS | PASS |
| 2-4 | 2800 | PASS | PASS | PASS | PASS | PASS | PASS |

All 8732 frames have zero missing or differing frames. Frame channel/pixel and event timing tolerances remain zero. All PCM comparisons are byte-exact. Every level acquired and released the shared GPU lock separately.

Final integrity verification confirmed all 3580 frozen files unchanged, all three runtime snapshots identical to the frozen runtime excluding generated replay adapters, and every canonical reference file and local reference copy unchanged. `docs/evidence/world2-main4f50b19-regression.json` records per-case hashes, gates, PCM hashes and provenance. Native HTML reports: `reports/<case>/index.html` under the evidence root.

No production changes were made. This is strict fixed-route coverage on main 4f50b19, not every possible input or a native revalidation of newer main commits.

## Follow-up shared simulation condition audit

The newer main `scripts/simulation.nut` (SHA256 `933c3004cf1573b2ed232395696621d9bb064cff6742bbb716d60b3713cc94a4`) changes landing-frame wall response only when `usesGroundObjectRuntime(g)` is true and adds enemy updates at loader frames 165/166 only for `isWorld32(g)`.

The capability is false for World 2-2/2-3/2-4, but checking only starting stages would be insufficient: the 2-4 canonical movie enters 3-1 at frame 1807 and plays there from frame 1974 through 2799. The 2-2 movie enters 2-3 at frame 3597; the 2-3 movie enters 2-4 at frame 2103. No movie reaches 3-2.

An independent diagnostic snapshot overlays only current main simulation on the frozen baseline, with print-only instrumentation for the new landing condition and both loader branches. All three full movies again pass strict CPU states/events, and all three report zero conditional hits, including the 3-1 tail of 2-4. Thus these specific simulation changes do not affect these fixed routes. This does not claim native validation of all newer main changes, including render changes.

Evidence: `sharedsimulation-condition-audit/summary.json` and per-case logs/reports. Reproduction helper: `tools/parity/audit_world2_main4f50b19_conditions.py`. The original native capture snapshot is untouched.
