# Ground cannon integration

`scripts/cannons.nut` implements NTSC `$33` independently of the frenzy `$08` actor.
Call `initializeCannons(g, sharedRandom, metatiles, firstColumn=0)` after the
level's normal enemy initialization. It retains the seven-byte RNG array by
reference and parses the initial 24 columns from the requested entrance page.
Rebind `g.cannons.random` if a parity adapter replaces its RNG array.
Disable `g.cannons.enabled` on bonus entry; initialize again at main-area return.
Normal campaign callers must supply their persistent NMI RNG, never movie time.

The separate shared-wiring commit loads the module, skips ordinary dispatch for
`cannonBullet` actors, processes cannons after normal enemies, feeds parser tasks
7/3, ticks frame timers and stages rendering. `g.goombas` actors participate in
existing slot-occupancy checks without changes to level-specific dispatch.
World 5-2's existing `world52Random` advancement is retained. World 5-1's shared
hook advances the supplied cannon RNG once per `simulateFixed`, including bonus
and loading states. Do not also advance that same array elsewhere.

Generic `startLevel` disables the previous instance; the module also checks the
world/stage so an enabled instance cannot affect 5-3 or another course. For bonus
returns use the existing level-specific disable/reinitialize hooks above.

## Verification

`tests/parity/movies/cannon-world52-flight.json` is a 181-frame controller-only
normal-entrance probe. It moves onto the opening stairs then releases controls
to observe the cannon. All six standard gates pass: 181/181 exact full-screen
images (zero pixel/channel tolerance), states, events (zero frame tolerance),
APU writes, rendered audio and artifact integrity. The independent continuous
ROM replay also verifies identical states and APU writes to the saved-origin
replay. Dedicated cannon RAM comparison passes all 181 frames, with 128 occupied
bullet frames. This is subsystem evidence, not whole-level acceptance.

`cannon_routine_test.py` executes the verified original 6502 ProcessCannons for
2,762 deterministic cases and compares exact runtime outputs: normal/hard random
selection, slot order, timers, initialization, stale registers, horizontal and
vertical motion, freeze, near-player suppression, byte-wrapping collision boxes,
stomp, star and every horizontal edge position. It also executes 25 original
terrain-registration passes, covering six-slot wrap and retained cooldowns, and
checks fireball immunity, same-frame retired-slot reuse, empty-slot frame timers
and level/bonus lifecycle. All pass. Synthetic RAM is isolated routine evidence;
the separate movie/GPU test uses normal controller input exclusively.

Controller-only replay of the existing 5-2 main movie matches original RAM at
frames 0..824: all six cannon records/timers, offset, seven RNG bytes, and all
eleven observed bullet fields, including spawn-frame stale slot registers.
There are 90 occupied bullet frames in this prefix; no tolerance or alignment.
At frame 825 the original whole-game trace repeats player/RNG state while the
host advances. This is a real full-route failure, not excluded from acceptance.
CPU prefix success is not a whole-route result.

Read-only integration replay of the parent's second 5-1 route matches every
cannon RAM field through frame 1016 (77 occupied bullet frames), including
x1723/y168 in slot 0 at frame 740 and the two-member group admitted at frame 759.
The player's first divergence at frame 989 precedes cannon-table divergence;
the parent owns the hidden-block/route fixes and subsequent whole-level checks.

The 5-1 original death at frame 370 is a Piranha Plant (`$0d` at x824/y148).
All cannon records are zero then. It is not evidence of a missing cannon shot.

`cannon_replay.py` produces isolated runtime copies and state/RAM-like records.
`cannon_compare.py` compares the exact timeline and reports mismatches.
`cannon_original.py` executes verified original ROM routines with py65 and
extracts CHR/OAM assets; no ROM or emulator is used by normal gameplay.

Reproduce (set `EVE_EXE` and `MESEN_AGENT` to the SDK executables if needed):

```text
python tools/parity/cannon_routine_test.py --rom <verified-ROM> --output local-parity/cannon-routines
python tools/parity/cannon_capture.py --rom <verified-ROM> --native-bin <native/bin> --movie tests/parity/movies/cannon-world52-flight.json --output local-parity/cannon-six
```

The capture wrapper acquires `world23_capture_lock` with a 1800-second wait and
uses isolated snapshots. It never modifies the parent's worktree. The six-gate
audio report uses the repository's existing cycle-carried Mesen APU renderer;
it is not an assertion that host WAV mixing is sample-identical to the NES.
