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

## Evidence so far

Controller-only replay of the existing 5-2 main movie matches original RAM at
frames 0..824: all six cannon records/timers, offset, seven RNG bytes, and all
eleven observed bullet fields, including spawn-frame stale slot registers.
There are 90 occupied bullet frames in this prefix; no tolerance or alignment.
At frame 825 the original whole-game trace repeats player/RNG state while the
host advances. This is a real full-route failure, not excluded from acceptance.
CPU prefix success is not a six-gate result. OAM/background priority and expanded
ROM routine diagnostics are being completed in follow-up commits.

The 5-1 original death at frame 370 is a Piranha Plant (`$0d` at x824/y148).
All cannon records are zero then. It is not evidence of a missing cannon shot.

`cannon_replay.py` produces isolated runtime copies and state/RAM-like records.
`cannon_compare.py` compares the exact timeline and reports mismatches.
`cannon_original.py` executes verified original ROM routines with py65 and
extracts CHR/OAM assets; no ROM or emulator is used by normal gameplay.
