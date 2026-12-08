# Independent final World 3 CPU regression on f9ea074

PASS: the existing fixed 8064-input normal-entry World 3 campaign and all eight requested shared-runtime regression entry points passed. No runtime, movie, fixture, or test logic was changed for these runs.

## Source and scope

- Requested main revision: `f9ea074ffc2a366f0a20602506cd4b7f12fa7a5a`.
- Worktree merge used for execution: `b4ed70db6b54df1b9b96948ee2149a9860ea283c`; its entire tracked tree was verified identical to the requested revision before and after execution.
- The two merge conflicts were earlier versions of the World 3-1 render test and its fixture. Resolution retained main's complete versions, including its ROM flag-animation assertions.
- Every engine invocation used `run --no-window`; there was no native frame capture, capture-lock acquisition, ROM emulator run, or APU/audio capture.
- Campaign evidence is continuous fixed-controller host gameplay, not strict ROM six-gate evidence. The other eight entries are isolated/synthetic runtime regressions; `world23` and `world33` retain their checked-in diagnostic dispatch adapters.

## Campaign

| Stage | First control frame | X |
|---|---:|---:|
| 3-1 | 0 | 40 |
| 3-2 | 2142 | 40 |
| 3-3 | 4326 | 40 |
| 3-4 | 6239 | 40 |
| 4-1 | 8024 | 40 |

8064 input steps produced 8065 contiguous state rows, including initial frame 0. Minimum lives: 3. Death frames: 0. Final state: World 4-1, `playing`, X=84, Y=192, lives=3. The final 40 control steps move Mario from X=40 to X=84. The existing movie was replayed directly; candidate construction and parity-origin initialization were not used.

## Shared-runtime results

| Entry point | Exit | Result / completion evidence |
|---|---:|---|
| `world1.nut` | 0 | PASS — `WORLD1_REGRESSION_OK` |
| `world2_flow.nut` | 0 | PASS — `WORLD2_FLOW_OK` |
| `world22.nut` | 0 | PASS — `WORLD22_REGRESSION_OK frames=1800` |
| `world23.nut` | 0 | PASS — `WORLD23_REGRESSION_OK` |
| `world3_flow.nut` | 0 | PASS — `WORLD3_FLOW_OK` |
| `world33.nut` | 0 | PASS — `WORLD33_REGRESSION_OK` |
| `world41_entry.nut` | 0 | PASS — `WORLD41_ENTRY_OK` |
| `hammer_bros.nut` | 0 | PASS — `HAMMER_BROS_INTEGRATION_OK; HAMMER_BROS_REGRESSION_OK cpu_frames=384; HAMMER_BROS_OAM_EDGE_OK` |

`world1` additionally reported simulation, world12/13/14/21, stage-flow, Koopa-bounce, powerup-gap, shell-defeat and release-flow passes. `world22` reported its interaction checks and 1800 motion frames; `hammer_bros` reported 384 CPU gravity frames, integration and OAM edge checks. No runtime error markers were found.

## Reproduce

```powershell
$env:EVE_EXE='D:/workspace/eve-demos/super-mario/.tools/evengine/eve-sdk/win32/bin/eve.exe'
python tools/parity/run_world3_campaign.py --movie tests/parity/movies/world-3-campaign-gameplay.json --output local-parity/world3-final-NEW/campaign
foreach ($case in @('world1','world2_flow','world22','world23','world3_flow','world33','world41_entry','hammer_bros')) {
    & $env:EVE_EXE run --no-window -r "tools/regression/$case.nut"
    if ($LASTEXITCODE -ne 0) { throw "Regression failed: $case" }
}
```

## Retained evidence

`local-parity/world3-final-independent-f9ea074-20261208/` in the world3-hammer-bros worktree contains:

- `campaign/summary.json`, `state.jsonl`, `engine.log` and generated fixed-input `replay.nut`.
- Eight individual `<entry>.log` files and `regressions.json` with exact commands, success markers, exit codes, script/log SHA256 values and durations.
- `source-manifest.json` with per-file runtime hashes, plus `verification.json` recording that all runtime files were unchanged after both jobs.

| Artifact | SHA256 |
|---|---|
| Fixed movie | `086c20d0daacd13afab260e308db8025ed5af0357b142969afe5e91576ca31e3` |
| Runtime aggregate (runner definition) | `1e600595f7dfa48365cfe4a78e4bc58a475df9cbf5f09cea86f18797af472070` |
| Campaign summary | `ebd8e67cddc8b7ccdbeac1aec60ee5d464310970b8ec66a5323d3d4a95d3e1a3` |
| Regression summary | `862f19dcca9e3b3546efbf90021bf965ce3367f4944eceb78917b5c6d361a6d4` |
| Source manifest | `b569a88b22187a576056aa447c5817f18e23c251a32dc39979d24c26b95da145` |

No failed cases require a runtime handoff. This document records this independent run only; it does not replace the separately collected 3-1 or other level strict six-gate reports.
