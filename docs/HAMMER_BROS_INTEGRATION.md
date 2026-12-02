# World 3-1 Hammer Bros integration

Integration base: `ab901cf` (shared ground runtime) plus `706c576` (Hammer Bros).
This commit wires World31 into shared simulation/rendering and ground-area lifecycle.
World21 retains its original scheduler and behavior; its full regression passes.

## Parent's remaining include

Add this one line in `main.nut` before the `scripts/world31.nut` include:

```squirrel
dofile("scripts/hammer_bros.nut");
```

No separate simulation/render/asset call is needed. `loadWorld31Assets` loads
Hammer assets; `startWorld31` initializes actors and the scheduler. Do **not**
call the standalone `updateHammerBros` or `drawHammerBros` in addition to the
integrated hooks. Test wrappers explicitly include the module without editing main.

## Integrated scheduling and collisions

`initializeWorld31EnemySchedule` merges actors by their original enemy-stream
byte offsets, including group membership. `world31EnemyPass` is a lazy slot0..4
generator consumed inside `updateGoombas`: each yielded actor finishes its update
before the next slot is inspected. Empty slots consume the next stream command;
plants/springs reserve their existing shared slots. The parser honors task7,
ScreenRight through `(ScreenRight+$30)&~15`, and skips stale commands.
A newly initialized single enemy does not move on its allocation frame. Group
commands allocate from slot0 upward, consume omitted members when full, and allow
later slots to run on the same pass. Already visited slots never run twice.

`allocateEnemySlot` now accepts an optional requested slot; its default two-argument
behavior is unchanged. Hammer Bros remain in `g.goombas` for shared occupancy and
21-frame interval timers. Generic movement, body-pair collision, fireball hits
and drawing skip/delegate this kind. Blocks call `defeatHammerBro(...,"block")`;
shells pass their chain score as the fourth argument. No generic points/sound are
also awarded. Fireball and stomp defeats use the original 1000-point control.
Hammer movement is dispatched by `updateGoombas`; projectiles run once after the
enemy pass. Shared rendering delegates each bro within the shuffled slot draw
order and draws projectiles separately. Bro snapshots use the existing presentation
queue; hammer packets have their own prepared/display snapshots and two OAM cells.

## RNG, misc objects and lifecycle

`g.world31Random` starts at `[200,173,60,102,30,210,239]`, the seven bytes at
`$07a7..$07ad` in frame0 of the parent's verified 3-1 entrance RAM trace. It advances
once at `simulateFixed` entry, including loading/frozen frames. The 120-row RNG
fixture is extracted from that trace and includes its SHA256; the native regression
compares every subsequent idle frame. No runtime fixture or trace reads exist.
`initializeWorld31Parity` resets the origin seed; ordinary bonus/death loads retain
the root LFSR history. Campaign RNG before entering World31 is still an origin-seed
model, not a reconstruction of preceding worlds' NMI history.

`miscAvailable` checks coins' exact misc slot and the aliased enemy slot, including
plants/springs and slot5 powerup/vine ownership. `startJumpingCoin` assigns slots
8,7,6 on World31; when full, it replaces slot8 as the ROM does, including an old
hammer there. Other worlds keep their existing coin path. Existing coin rendering
is retained; only the new bro/hammer sprites gain cell-level OAM here.

Underground/cloud entry disables and clears hammers; returning reparses the main
stream at the destination page while retaining the LFSR. Death reload disables
old projectiles and the level loader rebuilds actors before checkpoint setup.
`isHammerBrosArea` requires world3/level1/main/enabled. Non-main areas and other
worlds cannot run or draw retained Hammer Bros state.

## Original rules and reproducible evidence

Verified ROM SHA256:
`f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de`.
`assets/hammer-bros/provenance.json` records source routines, CPU table addresses,
CHR tile numbers and palette bytes. Original source was read from the parent's
`local-parity/reference-source/smb1_src` (the ordinary NTSC tree, not SMB2/PAL).

* Walk speed ±`$04/16` px/frame, direction toggles at FrameCounter bit6;
  after `$80` interval ticks, chase Mario left at `-$08/16`.
* Jump speed -6 below Y128, otherwise -3 with original mid-screen random choice.
  EnemyFrameTimer `$20` suppresses platform landing; jump delay is random OR `$c0`.
  Side obstruction triggers the original -6 jump. Enemy gravity is `$3d/256`, max3.
* Throw delay `$30`; nine misc slots selected by the original random mask.
  State `$90` attaches to the owner at (+2,-10); phase2 releases with Y speed -2,
  X speed ±1, gravity `$10/256`, max4. Flight ignores terrain.
* Hammer collisions run on odd frames, reverse X speed on first contact, and
  honor the contact latch. Star Mario deflects without injury. `hurtPlayer`
  owns shrink/death and injury immunity. Body contacts run on even frames;
  descending Mario stomps, with original -3 bounce and zero initial enemy speed.
* Four bro frames, left/right variants and upside-down defeat poses come directly
  from CHR. Hammer rotation uses the seven contiguous DrawHammer tables.

Regenerate assets (no emulator/GPU required):

```powershell
python tools/extract_hammer_bros.py --rom 'path/to/Super Mario Bros. (World).nes'
```

Add `--fixture` with `py65` available to regenerate the checked-in JSON/NUT
fixtures. This executes the **original ROM ImposeGravity routine** at its detected
address, with synthetic initial RAM and a return sentinel, for four 96-frame
cases. Runtime never reads these files or the ROM. Only the offline extractor
needs py65; ordinary tests use the checked-in fixture.

```powershell
$env:EVE_EXE='D:/workspace/eve-demos/super-mario/.tools/evengine/eve-sdk/win32/bin/eve.exe'
$env:SMB_ROM='D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes'
python -m unittest discover -s tests/parity -p test_hammer_bros.py -v
```

Validated: three Python tests pass; native harness prints
`HAMMER_BROS_REGRESSION_OK cpu_frames=384`. Harness covers 128-frame walking,
both jump heights, chase, windup/release, hammer damage/contact latch, star and
injury immunity, actual shrink/death, stomp/fireball/star/block/shell defeat,
one-time scoring, five-slot exhaustion/reuse, misc alias conflict, offscreen
recycling, other-world isolation and 14 OAM entries for two bros plus a hammer.
Asset extraction is byte-for-byte reproducible including all sprite cells.
Integrated checks additionally cover actual byte-stream ordering, allocation-frame
immobility, next-frame motion, block/shell single scoring, misc arbitration, 120
reference RNG states, bonus/sky return and death reinitialization. Required suites
`world1` (including World21), `world31_branches`, and `world3_flow` all pass.

## Remaining integration validation

No full-level playthrough or GPU/frame capture was performed. The CPU fixture
proves vertical integrator parity, and the RAM fixture proves idle RNG evolution;
neither proves whole-course enemy/OAM parity. Pixel-edge hitbox clipping and exact
presentation latency still require integrated capture. Terrain-generated plants
and springs retain the shared ground runtime's existing update phase. Stream
commands are scheduled in original order for the enemy families decoded by this
course. Any GPU capture must acquire the parent's shared
`tools/parity/world23_capture_lock.py` lock. No whole-level invincibility,
teleport route or fixture-driven runtime is included.
