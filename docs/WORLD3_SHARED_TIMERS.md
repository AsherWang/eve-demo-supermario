# Shared flag physics and settlement timer correction

Base main `3f0cabf`; scoped production changes are in `scripts/simulation.nut`.

Original NTSC `boot_and_frame.asm` decrements RunningTimer ($0783) in the frame
timer bank, including flag slide/climbing passes that bypass PlayerPhysicsSub.
On the successful 3-3 reference, it is 10 at flag contact1128 and zero at1138.
The host previously kept10 until leaving the pole, selecting run friction and
first disagreeing at1219. The decrement now belongs to shared frame timing;
horizontal physics still reloads it when running, but no longer ticks it.

`RaiseFlagSetoffFWorks` writes EnemyIntervalTimer=6 as soon as the last firework
has been allocated, not when that explosion disappears. This is the next shared
divider edge plus five full21-frame intervals. All fixed stage-specific clear
delays are replaced by `5*21+intervalTimerControl+1`; the countdown overlaps the
last explosion. 3-3 reference: last spawn1632, timer6/task4 at1633, sixth tick1745,
LevelNumber increment1746. No route frame is consulted by runtime.

`PlayerEndLevel` still runs AutoControlPlayer and background collision on the
LevelNumber-increment pass. The host called physics with state `levelComplete`,
but its castle-side collision filter omitted that state. Including it repairs
the final speed-zero/nudge in both 3-2 and3-3; the final physics pass is retained.

## Evidence and reproduction

Reference33: worker `world33-development/super-mario/local-parity/world33-reference-rider/`
(`ram-trace.jsonl`, `state.jsonl`); unchanged original controller movie in
`tests/parity/movies/world-3-3-original-clear.json`.

Use the integrated runner with `--normal-start` for33: its loader supplies
pre-first-pass GameTimerControl=24 and IntervalTimerControl=2. The default
skip-frame0 adapter leaves these one tick late and even selects the wrong
firework count (254 instead of253 at flag contact). 32/34 use their existing
default adapters.

```
python tools/parity/run_world3_simulation.py --movie tests/parity/movies/world-3-3-original-clear.json --output local-parity/world33-clear-fixed --normal-start --require-clear
python tools/parity/run_world3_simulation.py --movie tests/parity/movies/world-3-2-original-clear.json --output local-parity/world32-clear-fixed --require-clear
eve run --no-window -r tools/regression/world3_clear_timers.nut
```

The isolated regression covers all21 divider phases, RunningTimer during flag
slide, last-explosion/delay overlap and final castle collision. It passes.

* 33: selected player X/Y, speeds, acceleration/position fractions, vertical
  force/dummy, time and world/level match through all1973 reference frames.
  Transition1746; next control1912. Remaining unrelated differences:87 grounded
  observations during pole attachment, three one-frame firework score delays
  (1592/1624/1656), one enemy0-active observation254. No whole-state or six-gate
  acceptance claim.
* 32: all2218 observations match existing compare_states field specs except
  frame_counter at1998/1999 (reference232/233, serializer233/234). Parent owns
  parity serializer: its `loadingRenderLevel==2` observation adjustment also
  matches3-2; it needs the intended world qualification. No tolerance changed.
* 34: all1821 observations unchanged from parent's already-exact CPU replay.
* World2 original strict references:2-2 3800,2-3 2132,2-4 2800 frames, **zero
  compare_states field mismatches** after this change. CPU only; no GPU/audio
  gates rerun. Reference files are in the parent's `local-parity/reference/`.

## Required parent update to an embedded legacy assertion

No `scripts/level.nut` edits were made because that shared file is outside this
worker's ownership. `runSimulationSelfTest` currently asserts a hardcoded126
frames **after** draining the explosion. That stale assertion now fails the
world1 umbrella suite (and startup self-tests). Update the test to save
`clearTest.clearDelayFrames` immediately after last-firework creation; after the
next `updateCourseClear`, assert that it is the saved value minus1, then advance
by that remaining value. Its24 direct `updateFireworks` calls do not advance the
shared timer, so do not subtract24 there. The new isolated regression exercises
the actual overlap and every divider phase. Do not retain the old126 behavior
in runtime just to satisfy this obsolete test.
