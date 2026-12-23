# Full 32/32 Level Acceptance & Continuous Campaign Summary

Date: 2026-12-23

## Executive Summary

All **32/32** Super Mario Bros. stages (`1-1` through `8-4`) have passed formal **6-gate zero-tolerance whole-level acceptance** against the original NES ROM on unified `main`, alongside unified `1-2` strict runtime (`startLevel(g, 1, 2)` -> `startWorld12Strict(g)`), complete single-player NES cartridge outer loop, authentic NES Second Quest (`PrimaryHardMode`), and warpless 32-stage continuous campaign verification:

- `python tools/parity/level_acceptance.py --fail-on-pending` exits `0` with **`32 complete, 0 pending, 32 total`**.
- Every required route is verified across all six strict gates:
  1. Artifact completeness & manifest/movie SHA-256 binding
  2. Full per-frame image comparison (`channel_tolerance = 0`, `max_mismatched_pixels = 0`, `failed_frames = 0`, `missing_frames = 0`)
  3. Per-frame state trace comparison
  4. Per-frame semantic audio/gameplay event comparison
  5. Ordered cycle-timed APU register write stream comparison
  6. Exact rendered 48 kHz PCM audio comparison (`max_abs_err = 0.0`, exact `pcm_sha256`)

## Final-Phase Stages Completed (`1-1` .. `2-1`)

All 14 newly accepted routes across `1-1`, `1-2`, `1-3`, `1-4`, and `2-1` were independently verified and re-verified 6/6 zero-tolerance on unified `main`:

| Stage | Required Routes | Frames | Destination / Endpoint | Evidence |
|---|---|---:|---|---|
| **1-1** | `world-1-1-main-complete`, `world-1-1-branch-underground` | 2,567 + 2,400 = 4,967 | Real `1-2` pipe intro -> `0xc0` underground control (`47..48` controlled frames) | `tests/fixtures/world11_evidence.json` |
| **1-2** | `world-1-2-main-complete`, `world-1-2-branch-coin-room`, `world-1-2-warp-4`, `world-1-2-warp-3`, `world-1-2-warp-2` | 2,859 + 3,071 + 2,081 + 2,039 + 1,997 = 12,047 | Real `1-3`, `4-1`, `3-1`, `2-1` restored control (`40+` controlled frames each) | `tests/fixtures/world12_evidence.json` |
| **1-3** | `world-1-3-main-complete`, `world-1-3-powerup-complete` | 2,015 + 1,927 = 3,942 | Real `1-4` castle restored control (`40` controlled frames, Super Mario preserved) | `tests/fixtures/world13_evidence.json` |
| **1-4** | `world-1-4-main-complete`, `world-1-4-powerup-complete` | 1,805 + 1,948 = 3,753 | Real `2-1` restored control (`40` controlled frames, Super Mario preserved) | `tests/fixtures/world14_evidence.json` |
| **2-1** | `world-2-1-main-complete`, `world-2-1-branch-underground`, `world-2-1-branch-sky` | 2,997 + 3,461 + 4,196 = 10,654 | Real `2-2` underwater restored control (`40` controlled frames each) | `tests/fixtures/world21_evidence.json` |

## Cross-World Regression, Cartridge Loop, Second Quest & Guardrail Verification on Unified `main`

- **7/7 `1-1` & `1-2` routes re-verified 6/6 zero-tolerance on unified `main`**:
  `world-1-1-main-complete`, `world-1-1-branch-underground`, `world-1-2-main-complete`, `world-1-2-branch-coin-room`, `world-1-2-warp-2`, `world-1-2-warp-3`, `world-1-2-warp-4` (with `startLevel(g, 1, 2)` and `F2` unified onto `startWorld12Strict(g)`).
- **Sampled cross-world regressions (`2-2..8-4`) PASS 6/6 zero-tolerance**:
  `world-2-2-strict-clear`, `world-4-2-main-complete`, `world-6-2-main-complete`, `world-8-4-main-complete` (0 pixel/state/event/APU/audio regressions).
- **7/7 default suite cases + runtime audio quality gate PASS**:
  `python tools/parity/run_suite.py --rom "roms/Super Mario Bros. (World).nes"` (`walk-right-smoke`, `first-goomba-jump`, `first-goomba-stomp`, `first-goomba-death-lifecycle`, `first-powerup-mushroom`, `world-1-1-tas`, `world-1-1-high-flag`, plus runtime audio quality gate).
- **Cartridge Outer Loop (`tests/parity/test_cartridge_loop.py`, `tools/regression/cartridge_loop.nut`) PASS**:
  Title boot (`bootToTitle = true`), persistent `TOP` high score, `A+Start` continue-world restore, Start pause with native music pause/resume (`assets/audio/pause.wav`), attract-mode demo playback, and post-`8-4` `B`-button world select.
- **Authentic NES Second Quest (`PrimaryHardMode`, `tests/parity/test_second_quest.py`, `tools/regression/second_quest.nut`) PASS**:
  Goomba-to-Buzzy-Beetle substitution, hard-mode enemy spawns, accelerated enemy/Lakitu/Bullet Bill speeds, narrower moving platforms, and extra castle firebars across all 32 stages.
- **Full Python Parity Unit Tests PASS**:
  `python -m unittest discover -s tests/parity -p "test_*.py" -v` -> **169 tests (`167 passed, 2 skipped, 0 failed`)**; CI stdlib-only `-S` checks -> **20/20 PASS**.
- **10/10 World 1 simulation regressions PASS**:
  `python tools/run_world1_regressions.py` (and `python -S`) -> `WORLD1_REGRESSION_OK`.
- **Native Audio CTest & PCM Check PASS**: `audio_mixer` (`1/1`), `tools/check_native_audio.py --use-game-assets` -> `sample_exact=true`, `underruns=0`, `clipped_samples=0`.

## Continuous Campaign Replays (Supplementary End-to-End Gameplay Proofs)

> **Scope note**: Continuous campaign replays are supplementary end-to-end controller-only host gameplay proofs demonstrating uninterrupted multi-stage progression without state patches. Formal zero-tolerance original-ROM parity is proven by all **32/32** whole-level 6-gate acceptance routes in `tests/parity/level_acceptance.json`.

1. **Warpless 32-Stage Continuous Campaign (`1-1` .. `8-4` -> Princess Peach)**:
   - Runner: `tools/parity/run_full_32stage_campaign.py`
   - Movie: `tests/parity/movies/full-32stage-campaign-gameplay.json` (`sha256: ddcc74a1fabe47be3ee0b9d1c66290cb033e4bf25bd9205e89b77b4829a33613`)
   - Evidence: `tests/fixtures/full_32stage_campaign_evidence.json`
   - Tests: `tests/parity/test_full_32stage_campaign.py`
   - Route: All 32 stages sequentially (`1-1` through `8-4`, 0 warps, traversing unified `startWorld12Strict(g)` on `1-2`) -> Princess Peach Final Ending
   - Result: **75,099 frames**, **0 warps**, **0 deaths**, **4 lives**, reaching `world84EndWorld` (`OperMode=2`, `OperMode_Task=4`, `WorldEndTimer=0`) at frame `75,040` with 60 ending tail frames (`75040..75099`).
2. **Full New-Game-to-Final-Ending Continuous Campaign (Classic NES Warp-Zone Route)**:
   - Runner: `tools/parity/run_full_campaign.py`
   - Movie: `tests/parity/movies/full-game-campaign-gameplay.json`
   - Evidence: `tests/fixtures/full_game_campaign_evidence.json`
   - Tests: `tests/parity/test_full_game_campaign.py`
   - Route: `1-1 -> 1-2 (Warp Zone col 178) -> 4-1 -> 4-2 (Warp Zone) -> 8-1 -> 8-2 -> 8-3 -> 8-4 -> Princess Peach Final Ending`
   - Result: **20,680 frames**, **0 deaths**, **3 lives retained**, `8-4` underwater sub-area traversed, reaching `world84EndWorld` (`OperMode=2`, `OperMode_Task=4`, `WorldEndTimer=0`) with 60 ending tail frames.
3. **World 1 Continuous 4-Stage Campaign**:
   - Runner: `tools/parity/run_world1_campaign.py`
   - Movie: `tests/parity/movies/world-1-campaign-gameplay.json` (`sha256: 3e6651cf27d3d4ab61ac1f01c4ba78f4f5b2ccf91dab45e8c927c5d8f2ba02bc`)
   - Evidence: `tests/fixtures/world1_campaign_gameplay_evidence.json`
   - Tests: `tests/parity/test_world1_campaign.py`
   - Route: `1-1 -> 1-2 -> 1-3 -> 1-4 -> 2-1` restored control
   - Result: **8,804 frames**, **0 deaths**, **3 lives retained**, `46` controlled `2-1` tail frames (`x: 40 -> 78`), completing per-world continuous campaign coverage across all Worlds 1–8.

## Windows Delivery Package

- Package directory: `dist/super-mario-complete-20261223-win64/SuperMario.exe`
- Archive: `dist/super-mario-complete-20261223-win64.zip`
- Default startup: Authentic NES Title Screen (`config.nut` `bootToTitle = true`, `hotReload = false`, `startupSelfTests = false`), native audio plugin + `assets/audio/pause.wav` included (`native/bin/mario_audio.dll`), zero ROM / Mesen / savestate / parity artifacts included.
- Verified with `python tools/check_windows_startup.py --package dist/super-mario-complete-20261223-win64 --report local-parity/windows-startup-complete.json` (non-focus-stealing via `tools/parity/window_guard.py`, `passed=true`).
