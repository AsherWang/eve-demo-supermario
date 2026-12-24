# Super Mario Bros. — EVEngine

Personal-study, ROM-data-driven reconstruction in EVEngine. All **32/32** stages
(`1-1` through `8-4`) are playable and have passed formal **6-gate zero-tolerance
whole-level acceptance** against the original NES ROM (`python tools/parity/level_acceptance.py --fail-on-pending`
exits `0` with **32 complete, 0 pending, 32 total**), including full stage transitions,
bonus/warp/maze-recovery branches, and the Final Princess Peach Ending.
Continuous controller-only end-to-end campaign replays (supplementary gameplay proofs,
not replacing per-level strict ROM parity) cover all three continuous runs with zero deaths:
the **Warpless 32-Stage Sequential** `1-1 -> ... -> 8-4 -> Princess Peach` run (`75,099` frames,
0 warps, 4 lives retained), the classic NES **Warp-Zone** `1-1 -> 1-2 -> 4-1 -> 4-2 -> 8-1 -> 8-2 -> 8-3 -> 8-4 -> Princess Peach`
run (`20,680` frames, 3 lives retained), and the **World 1** `1-1 -> 1-2 -> 1-3 -> 1-4 -> 2-1`
run (`8,804` frames, 3 lives retained).
Full 32/32 acceptance details are documented in
[`docs/FULL_32_ACCEPTANCE.md`](docs/FULL_32_ACCEPTANCE.md),
[`docs/LEVEL_ACCEPTANCE.md`](docs/LEVEL_ACCEPTANCE.md), and
[`docs/ROADMAP.md`](docs/ROADMAP.md).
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

- **All 32 Stages (Worlds 1–8, `1-1` through `8-4`)**: decoded from original ROM terrain, scenery, and enemy streams across overworld, underground, underwater (`2-2`, `7-2`, `8-4`), treetop/mushroom/scale-lift bridges, night/snow, and castle courses
- **Original Physics, Items & Branching Routes**: Small, Super, and Fire Mario with original integer movement tables, item-bearing blocks (hidden 1UP, multi-coin brick, star brick), enterable pipes, underground bonus coin rooms, climbable vine/cloud sky branches, working Warp Zones (`1-2` -> Worlds 2/3/4, `4-2` -> Worlds 5/6/7/8), castle mazes (`4-4`, `7-4`, `8-4`), flagpole/fireworks/time bonus, ROM 8×8 HUD, halfway checkpoints, and the `8-4` Princess Peach final ending
- **Complete NES Enemy & Hazard Roster**: Goombas, Koopa Troopas & shells, Piranha Plants, Paratroopas, Cheep-Cheeps, Bloopers, Buzzy Beetles, Lakitu & Spinies, Bullet Bill cannons, Hammer Bros., Podoboos, firebars, and Hammer-Throwing Bowser (`6-4` through `8-4`)
- **Cartridge Loop & Second Quest**: Boot-to-Title startup, gameplay Pause (`Enter` with original `$00FA` pause chime), `A + Start` Continue from the reached world after Game Over, idle World 1-1 Attract Demo, `HardWorldFlag` B-button world-select unlock, and authentic NES Second Quest (`PrimaryHardMode` after clearing `8-4`: Goombas replaced by fireproof Buzzy Beetles, 1.5× enemy speeds, 32 px narrow moving platforms, and `SecondaryHardMode` enabled across Worlds 1–5)
- **Authentic NES `2 PLAYER GAME` (Mario & Luigi)**: Title screen `Select` toggles `1 PLAYER GAME` / `2 PLAYER GAME` with independent per-player World/Stage, halfway checkpoint, score, coins, lives, and Second Quest state; ROM-extracted PRG `$85dc` Luigi sprites & 8×8 OAM priority cells, `LUIGI` HUD / intermediate lives screen, and `"THANK YOU LUIGI!"` castle rescue text
- **Gamepad & Pixel-Perfect Display Scaling**: Dual-backend Gamepad (`XInput` + SDL `Pad`) with 2-controller P1/P2 routing (falling back to Pad 0 + Keyboard when 0–1 pads are connected), plus pixel-perfect `1×`/`2×`/`3×`/`4×` windowed integer scale and borderless fullscreen display switching with pure-black letterboxing
- **Real-Time C++ 2A03 APU 4-Channel Chip Synthesizer & Hardware Channel Stealing** (default `audioBackend = "apu"`): independent Windows native plugin (`mario_audio.dll`) running a 4-channel NES 2A03 synthesizer (Square 1, Square 2, Triangle, Noise) with exact 2A03 nonlinear DAC mixing, `$4011` DMC level compression, `$00FA` 4-step pause chime, and authentic Square 1 / Square 2 / Noise hardware channel stealing, driven by a 1,773-byte compact sound-table header (`native/audio/SmbAudioTables.h`, zero ROM bundling; provenance in `assets/audio/apu-tables-manifest.json`), with live `F10` `apu <-> wav` runtime switching to the offline ROM/Mesen-captured 48 kHz stereo WAV fallback
- **Automated Regression & Parity Tooling**: startup/headless regression suites (`tools/run_world1_regressions.py`, `tests/parity/`) and deterministic ROM-vs-remake parity verification harnesses

World 1-2 implementation and its comparison coverage are documented in
[`docs/WORLD_1_2_PLAN.md`](docs/WORLD_1_2_PLAN.md); full 32/32 stage acceptance
evidence is summarized in [`docs/FULL_32_ACCEPTANCE.md`](docs/FULL_32_ACCEPTANCE.md).

The overall milestones, current gaps, and acceptance criteria are tracked in
[`docs/ROADMAP.md`](docs/ROADMAP.md).

For isolated parallel development, see
[`docs/WORKTREE_DEVELOPMENT.md`](docs/WORKTREE_DEVELOPMENT.md).
Whole-level acceptance evidence for all 32 stages is tracked using
[`docs/LEVEL_ACCEPTANCE.md`](docs/LEVEL_ACCEPTANCE.md).

## Controls

- Move: arrow keys, `A`/`D`, or Gamepad D-pad / Left Stick
- Run / fireball (B button): `X`, `Left Shift`, or Gamepad `B` / `X`
- Jump (A button): `Z`, `Space`, or Gamepad `A`
- Enter pipe: `Down` while standing on an enterable pipe
- Select (`1 PLAYER GAME` / `2 PLAYER GAME` on title screen): `Tab`, `Right Shift`, or Gamepad `Back` / `Select`
- Start / Pause: `Enter` or Gamepad `Start` (starts a game from the title screen; pauses/resumes during gameplay)
- Gamepad (`XInput` + SDL): plug-and-play dual-backend support (XInput 0..3 + SDL `Pad`); in `2 PLAYER GAME`, Pad 1 automatically controls Luigi when 2+ controllers are connected (falling back to Pad 0 + keyboard otherwise)
- Audio Backend Toggle: `F10` switches live between the default real-time C++ 2A03 APU synthesizer (`apu`) and offline ROM-captured WAV playback (`wav`); configurable via `config.audioBackend` (`"apu"` / `"wav"`)
- Display Scaling & Fullscreen:
  - `F6` / `F7` / `F8` / `F9` or `Alt + 1`..`4`: pixel-perfect windowed integer scale (`1×` 256×240, `2×` 512×480, `3×` 768×720, `4×` 1024×960)
  - `F11` or `Alt + Enter`: toggle borderless fullscreen (largest centered integer scale with pure-black letterboxing)
- Continue after Game Over (NES `A + Start`): hold Jump (`Z`/`Space`/Gamepad `A`) and press `Enter`/Gamepad `Start` on the title screen to continue from the first stage of the world where Game Over occurred
- World Select after clearing `8-4` (`HardWorldFlag`): press Run (`X`/`Left Shift`/Gamepad `B`, NES B button) on the title screen to cycle starting worlds `1`–`8`
- Quick Reset: `R`
- Development stage shortcuts: `F2` (`1-2`), `F3` (`1-3`), `F4` (`1-4`), `F5` (`2-1`)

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

The interactive runtime now defaults to the independent C++ **2A03 APU 4-channel chip synthesizer** (`audioBackend = "apu"`, live `F10` toggle to `wav`) inside `native/bin/mario_audio.dll`, reproducing Square 1/2/Triangle/Noise synthesis, exact 2A03 nonlinear DAC mixing, `$4011` DMC compression, `$00FA` pause chime, and hardware Square 1/2/Noise channel stealing from a 1,773-byte compact sound-table header (`native/audio/SmbAudioTables.h`, zero ROM bundling). `tools/check_apu_audio.py --all` verifies live APU synthesis across all scenarios (zero underruns, zero clipping), while `tools/check_native_audio.py` continues to verify the offline WAV fallback against the 10-second idle reference (`sample_exact=true`). The emulator core stays a local test oracle and is not embedded in the game.

The CPU-cycle carrier is deliberately treated as reference-only evidence, not
as part of the remake. Run `tools/parity/analyze_apu_cycles.py` to reproduce the
current ambiguity measurement: across the original five-movie analysis set, 187 of 404 identical
per-frame APU address/value templates occur on multiple absolute CPU schedules,
and 73 even use different spacing between writes. Values and order alone are
therefore insufficient to infer cycle-exact audio timing.

## Cartridge Loop & Second Quest

- **Boot-to-Title, `2 PLAYER GAME` & Attract Demo**: Interactive startup opens on the original-art title screen (`1 PLAYER GAME` / `2 PLAYER GAME`, `TOP` high score). Press `Tab`, `Right Shift`, or Gamepad `Back`/`Select` to toggle between `1 PLAYER GAME` and `2 PLAYER GAME` (alternating Mario & Luigi turns on death/Game Over with independent stages, checkpoints, scores, coins, lives, ROM PRG `$85dc` Luigi sprites/OAM cells, `LUIGI` HUD, and `"THANK YOU LUIGI!"` rescue text). Leaving the title screen idle launches the classic World 1-1 Attract Demo; pressing `Enter` or Gamepad `Start` starts immediately.
- **Pause (`Enter`)**: Pressing `Enter` during active gameplay freezes simulation, silences background music, and plays the original `$00FA` 4-step pause chime (synthesized natively in `apu` mode or via `assets/audio/pause.wav` in `wav` mode); pressing `Enter` again resumes.
- **`A + Start` Continue**: After Game Over returns to the title screen, holding Jump (`Z`/`Space`) while pressing `Enter` starts a new 3-life attempt at `X-1` of the world reached (score reset, progress preserved per original NES rules).
- **Second Quest (`PrimaryHardMode`)**: Clearing `8-4` and rescuing Princess Peach unlocks both the B-button (`X`/`Left Shift`) world selector (`HardWorldFlag`) and the authentic NES Second Quest (`PrimaryHardMode = 1`) across all 32 stages (`1-1`–`8-4`):
  - Single Goombas and Goomba groups are replaced by fireproof Buzzy Beetles;
  - Ground, water, and air enemies run at hard-mode speeds (1.5x ground walk speed `12/16` px/frame, aggressive Bloopers, faster Cheep-Cheeps and Spinies);
  - Moving platforms/lifts narrow from 48 px to 32 px in both collision and rendering;
  - `SecondaryHardMode` (`$06cc`) is enabled from World 1-1 onward (bit-6 Bullet Bill frenzies in `1-3`, extra castle firebars/Podoboos in `1-4`–`4-4`, hard-mode cannons/Lakitu/Hammer Bros.).
