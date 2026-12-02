# World 3-1 Hammer Bros integration

Base: `5568751a63e89a9e87a2616151cf48d9ebed8e79`. This change intentionally
does not edit shared simulation, rendering, level decoding, main, or tool registration.
It is a component ready for the parent's World 3 scheduler, not a standalone level.

## Required hooks

1. Load `scripts/hammer_bros.nut` after the shared definitions. Call
   `loadHammerBrosAssets()` after `loadAssets()` (once per asset lifetime).
2. After constructing World 3-1 terrain and ordinary `g.goombas`, call
   `initializeHammerBros(g, enemyStream)` with the **complete raw enemy byte stream**.
   It decodes ID5 at column 113,row7 and column116,row11 to origins (1808,120)
   and (1856,184). It adds `kind="hammerBro"` actors to `g.goombas` for shared
   five-slot allocation. Reinitialization removes only this module's old actors.
   Do not also create generic enemies for ID5.
3. Ordinary enemy updates, ordinary enemy pair collisions, generic fireball hit
   resolution and generic enemy rendering must **skip `kind=="hammerBro"`**.
   Otherwise generic code treats it as a Koopa, moves it twice or awards 200.
   Keep it in the shared occupancy scan and interval-timer decrement loop.
4. Call `updateHammerBros(g)` once per unfrozen 60 Hz gameplay pass, after shared
   fireball movement/terrain collision and before committing the displayed frame.
   It handles bro/player/fireball collisions before actor movement, then hammers.
   It does not increment `g.nesFrameCounter` or decrement `intervalTimer`.
   The existing shared 21-frame interval timer must own the latter exactly once.
   State/death/size-transform guards are included; do not call it during other
   master-timer pauses. Never run the test harness in the game.
5. In shared shell/block hit resolution, branch to
   `defeatHammerBro(g,e,"shell")` or `defeatHammerBro(g,e,"block")` and skip the
   generic `launchDefeatedEnemy`/score path. The function returns false for an
   already defeated actor. For shell-chain scoring, replace the newly appended
   floating score's `control` with the parent's shell-chain control (do not add
   a second award). Other defeats award control6 = 1000 through `awardStomp`.
6. Call `drawHammerBros(g,behind)` in both normal and OAM collection render passes.
   Only the foreground pass draws. Set `g.hammerBros.oamOffset=function(offset)`
   to the parent's current **display** SpriteShuffler mapping for an unshuffled
   byte offset. Defaults are enemies `$30+24*slot`, misc `$90+8*slot`.
   Textures register their own 8x8 cells, without modifying generated registries.
   Bros use six OAM sprites; each hammer uses exactly two at the ROM offsets.

## Shared state coordination

`g.hammerBros.random` is a seven-byte NES LFSR. To share World3 randomness, assign
the parent's array and set `externalRandom=true`; advance it once in the parent
at the original frame phase. The fallback advances a local LFSR seeded `$a5`.
That fallback is playable but does not reproduce an arbitrary whole-level RNG
history. `hard=false` matches first-quest 3-1; setting true changes walking,
throw and jump delays. Hard-only stream entries are excluded on initialization.

`miscAvailable(miscSlot, enemyAlias)` is an optional callback for jumping coins,
powerups and other misc users outside `g.goombas`. Return false if the candidate
misc slot or its OAM alias is busy. The built-in check reserves nine hammer slots
and rejects their aliases against awake/live `g.goombas`; aliases are 4,5,6 for
groups of three. The parent must include other actor families in its shared
`allocateEnemySlot` policy (as planned for World3). Failed allocation defers the
spawn; it never creates a sixth normal enemy slot.

Actors retain their slot while falling defeated and release it below Y256 or
when more than 56 pixels behind the camera. Hammer retirement uses screen bounds.
Module state is explicitly gated to world3/level1, and other levels cannot spawn
or update it. Reinitialize on level restart/checkpoint and entry to another area;
if a 3-1 bonus area uses the same world/level, set `enabled=false` there and restore
or reinitialize the surface state on exit.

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

## Remaining integration validation

No full-level playthrough or GPU/frame capture was performed. The CPU fixture
proves vertical integrator parity, not entire enemy AI/gameplay timing. Full-area
RNG phase, parser activation timing, shared misc ownership, player hitbox clipping,
display-buffer latency and shuffled OAM priority still require the parent's
integrated ROM trace comparison. Current bro contact uses the shared player's
body rectangle and the ROM `$0b` enemy box; exact PPU-edge clipping is not claimed.
Any GPU capture must acquire the parent's shared
`tools/parity/world23_capture_lock.py` lock. No whole-level invincibility,
teleport route, fixture-driven runtime or changes to shared files are included.
