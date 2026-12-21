# Super Mario Bros. — EVEngine

Personal-study, ROM-data-driven reconstruction in EVEngine. Worlds 1–8 are
playable through their stage transitions up to the Final Princess Peach Ending.
World 8 has passed all 9 required main, underground bonus, power-up, underwater
sub-area, wrong-pipe recovery, and loopback recovery routes: 28,701 frames with
all six strict original-ROM comparison gates passing (formal inventory: **27/32**
levels complete, `2-2..8-4`, with `1-1..2-1` pending whole-level acceptance).
World 7 passed all 9 required routes (24,469 frames), World 6 passed all 11
required routes (26,526 frames), World 5 passed all 9 required routes (19,332
frames), and World 4 passed all 17 required routes (43,116 frames).
Playable coverage and strict original-ROM acceptance are tracked separately in
[`docs/ROADMAP.md`](docs/ROADMAP.md),
[`docs/WORLD_3_INTEGRATION.md`](docs/WORLD_3_INTEGRATION.md),
[`docs/WORLD_4_INTEGRATION.md`](docs/WORLD_4_INTEGRATION.md),
[`docs/WORLD_5_INTEGRATION.md`](docs/WORLD_5_INTEGRATION.md),
[`docs/WORLD_6_INTEGRATION.md`](docs/WORLD_6_INTEGRATION.md),
[`docs/WORLD_7_INTEGRATION.md`](docs/WORLD_7_INTEGRATION.md), and
[`docs/WORLD_8_INTEGRATION.md`](docs/WORLD_8_INTEGRATION.md).
The packaged game does not include a ROM. Runtime assets were extracted locally
from a user-provided ROM for this study build.

The user-supplied ROM for local extraction and parity tests is kept at
`roms/Super Mario Bros. (World).nes`; see [`roms/README.md`](roms/README.md) for
its SHA-256 and usage. It is not included in packaged game releases.

This is a vibe coding project, developed through AI-assisted, iterative
experimentation and verification against the original game.

This is an unofficial, non-commercial study project and is not affiliated with
or endorsed by Nintendo.

## Included

- Full World 1-1 foreground, scenery and enemy streams decoded from the ROM
- Small, Super and Fire Mario with original integer movement tables
- Original item-bearing blocks, hidden 1UP, multi-coin brick and star brick
- Goombas, green Koopa shell lifecycle, fireballs and block-hit enemy flips
- Enterable pipe, ROM-defined underground coin room and main-area return pipe
- Flag slide, automatic castle walk, time bonus, fireworks and course completion
- ROM 8×8 HUD font, 400 timer, lives, halfway checkpoint and Game Over
- Offline ROM/Mesen-captured 48 kHz stereo music and sound effects
- Independent Windows PCM playback through a native EVEngine plugin
- Development/parity startup regression suite covering layout, objects, movement and state changes
- World 1-2 underground map and coin room from the original ROM parser's metatiles
- World 1-2 entrance, pipe return, surface exit, lifts, piranha plants and roof route
- Playable World 1-3 and World 1-4, including stage transitions and the castle ending
- World 2-1 with underground coins, climbable vines and a moving-cloud sky branch
- World 2-2 underwater gameplay, World 2-3 flying fish and World 2-4 castle
- World 3-1 night/snow course and bonus routes, World 3-2, World 3-3 platforms,
  and World 3-4 castle, including Hammer Bros. and continuous stage transitions

World 1-2 implementation and its current comparison coverage are documented in
[`docs/WORLD_1_2_PLAN.md`](docs/WORLD_1_2_PLAN.md). Warp Zone destinations beyond
World 1 are not implemented; selecting one ends at a destination screen.

The overall milestones, current gaps, and acceptance criteria are tracked in
[`docs/ROADMAP.md`](docs/ROADMAP.md).

For isolated parallel development, see
[`docs/WORKTREE_DEVELOPMENT.md`](docs/WORKTREE_DEVELOPMENT.md).
Whole-level acceptance evidence for all 32 stages is tracked using
[`docs/LEVEL_ACCEPTANCE.md`](docs/LEVEL_ACCEPTANCE.md).

## Controls

- Move: arrow keys or A/D
- Run / fireball: X or Left Shift
- Jump: Z or Space
- Enter pipe: Down while standing on the World 1-1 warp pipe
- Reset (or restart after Game Over): R
- Start a new single-player game from the returned title screen: Enter (or R)
- Start World 1-2 at its entrance: F2 (or finish World 1-1)
- Start World 1-3 / World 1-4: F3 / F4
- Start World 2-1: F5

For development, add `startWorld = 8` and set `startLevel = 1` in `config.nut`
to start World 8-1 directly (or `startWorld = 7` / `6` / `5` / `4` / `3` for World 7-1 / 6-1 / 5-1 / 4-1 / 3-1). For World 1-2, set `startLevel = 2` in `config.nut`; `startArea` accepts
`intro`, `underground`, `bonus`, or `exit` to inspect that World 1-2 area.

On Windows, visual/audio parity captures (`tools/parity/run_actual.py`,
`tools/check_native_audio.py`) and startup checks (`tools/check_windows_startup.py`)
use `tools/parity/window_guard.py` by default to prevent EVEngine windows from
stealing foreground focus (set `SMB_ALLOW_WINDOW_FOCUS=1` to opt out).

## Run from source

Project layout and local development data are documented in
[`docs/PROJECT_LAYOUT.md`](docs/PROJECT_LAYOUT.md). Builds use `build/` and
standalone Windows packages use `dist/` inside this project.

On Windows x64, install Python 3.12+ (available as `python` on PATH) and Visual
Studio 2022 C++ Build Tools with Desktop development with C++ and CMake tools.
PowerShell 7 is recommended. Then run from the project root:

```powershell
./tools/setup_windows.ps1
./tools/package_windows.ps1
```

Setup downloads checksum-pinned EVEngine v0.6.0 and Mesen agent v0.1.0 into
ignored `.tools/`, and installs `requirements.txt` into `.venv/`. Open the newest
`dist/super-mario-<timestamp>-win64/SuperMario.exe` to play. To run editable source:

```powershell
./tools/build_native_audio.ps1
& ./.tools/evengine/eve-sdk/win32/bin/eve.exe run .
```

## Rebuild local audio

Generate the origin state first; a fresh clone contains no emulator save states:

```powershell
.\.venv\Scripts\python.exe tools/parity/run_reference.py `
  --rom 'roms/Super Mario Bros. (World).nes' `
  --movie tests/parity/movies/world-1-1-idle-opening-10s.json `
  --output local-parity/reference/world-1-1-idle-opening-10s

.\.venv\Scripts\python.exe tools/render_reference_audio_assets.py `
  --rom 'roms/Super Mario Bros. (World).nes' `
  --origin-state local-parity/reference/world-1-1-idle-opening-10s/origin.mss
```

This offline renderer uses the verified ROM's sound queues and the Mesen 2A03
output. It records provenance in `oracle-audio-manifest.json`. The older
`generate_audio.py` and `render_smb_rom_music.py` are historical synthesis
experiments; they do not produce the current runtime assets.

The native playback design, actual-game PCM verification and remaining
shared-channel limitations are documented in [`native/audio/README.md`](native/audio/README.md).
The engine integration change record (Chinese), including the unchanged engine
boundary, build instructions and verification evidence, is in
[`docs/ENGINE_AUDIO_CHANGES.md`](docs/ENGINE_AUDIO_CHANGES.md).

The exact-vs-approximate boundary and automatic comparison inventory are in
[`ORIGINAL_PARITY_CHECKLIST.md`](ORIGINAL_PARITY_CHECKLIST.md).
The source-of-truth rules and ordered path to frame/cycle accuracy are in
[`REPRODUCTION_METHOD.md`](REPRODUCTION_METHOD.md).
The executable ROM-vs-remake regression plan and local commands are in
[`PARITY_TEST_PLAN.md`](PARITY_TEST_PLAN.md).
The versioned movie and artifact contract is in
[`PARITY_ARTIFACT_SPEC.md`](PARITY_ARTIFACT_SPEC.md).

## Deterministic ROM parity suite

The ROM is used only by the local Mesen reference runner. It is never linked
into the EVEngine executable or copied into `dist/`.

```powershell
.\.venv\Scripts\python.exe tools\parity\run_suite.py `
  --rom 'roms\Super Mario Bros. (World).nes'
```

The first run generates all reference captures. Add `--reuse-reference` only
after a successful first run. For a quick first check, add `--cases walk-right-smoke`.
See [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md) for tool overrides and verification.

Open `local-parity/reports/index.html` for artifact, frame, state, event, APU,
strict PCM and runtime-WAV quality results. The current seven movies pass the artifact contract, all
4,260 compared semantic-state frames, all semantic events, every sampled RGB
frame, and the complete per-frame `$4000-$4017` APU write stream (controller
and DMA registers excluded). The APU model is seeded from reference frame 0,
then driven only by the remake's events and state. Strict comparison PCM is
also sample-exact: the ROM/Mesen replay supplies the original CPU-cycle
schedule and 2A03 mixer, while every injected APU register value comes from
the independent remake-side model.

The interactive runtime now uses an independent Windows PCM worker and
offline oracle-captured clips. `tools/check_native_audio.py` verifies the actual
game's submitted PCM against the 10-second idle reference, including underrun
and clipping checks. The suite's event-based WAV renderer remains an offline
approximation, not a recording of the running game. Shared APU channel stealing
and nonlinear music/SFX mixing are still not reproduced in the runtime.
The emulator core stays a local test oracle and is not embedded in the game.

The CPU-cycle carrier is deliberately treated as reference-only evidence, not
as part of the remake. Run `tools/parity/analyze_apu_cycles.py` to reproduce the
current ambiguity measurement: across the original five-movie analysis set, 187 of 404 identical
per-frame APU address/value templates occur on multiple absolute CPU schedules,
and 73 even use different spacing between writes. Values and order alone are
therefore insufficient to infer cycle-exact audio timing.


World 2-1 development entry: F5 starts its main-route prototype. The source build
also transitions from the World 1-4 credits into World 2-1 while preserving
score, coins, lives and powers. Its column-103 pipe now enters the nineteen-coin
underground room and returns at page seven. A checkpoint-origin 900-frame
enter/collect/return replay passes every captured image, state, semantic event,
modeled APU write and modeled PCM comparison. This is branch evidence, not a
normal-entrance whole-level acceptance. The vine/sky round trip is also connected:
a checkpoint-origin 2400-frame replay passes every captured image, selected
state field, event and modeled audio comparison. After World 2-1 Game Over,
the source build returns
to its original-art single-player title; Enter starts a fresh World 1-1 game.
The idle demo, two-player selection and A+Start continue are pending.
World 2-2 is not implemented. These features are not
in the published 0.0.7 package.


Source validation through 2026-11-26 closes the known image differences in the
1601-frame held-jump/stomp diagnostic and the 3116-frame death/title diagnostic:
both pass every frame and all six gates. Underground/sky branch regressions and
the sampled title-to-new-game replay also pass. These are diagnostic and branch
routes. A new 2398-frame fixed-input normal-entry movie independently clears
2-1 in the ROM with three lives and reaches 2-2. The remake now also reaches
settlement with three lives: selected state fields match through frame 2396.
The final frame still lacks the 2-2 transition/silence event. Block-bump,
map-tail, HUD, sprite-priority, star-palette and flag fixes reduce failed images from 1208 to zero;
all 2398 images now pass at zero tolerance. Model APU/audio and artifact gates pass. Whole-level
acceptance and playable World 2-2 remain pending.
The older 3210-frame death diagnostic now passes all six gates, with its former
242 failed images reduced to zero. See the latest [World 2-1 evidence](docs/WORLD_2_1_PLAN.md).
