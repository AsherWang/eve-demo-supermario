# World 3-1 powerup slot reuse and flag timing

Baseline: parent `d1e4584`, merged without changing its World 3-3 presentation.
Only `scripts/simulation.nut` changes production behavior. Shared world21,
render and parity files are untouched.

## Original mechanism and fix

`game/objects/dynamic.asm:loc_setup_power_up_object` and
`handler_initialize_power_up_object` replace slot 5 ID, position and state,
but preserve its horizontal speed and vertical speed/force/dummy. The end of
emergence sets horizontal speed to `$10`, without clearing vertical motion.
Previously the host created every powerup with zero vertical registers.

Additionally, `sub_offscreen_bounds_check` runs after ScrollHandler. Powerups
were using the old camera edge while normal enemies used the pending scroll.
Both now use `projectedEnemyCameraX`. Slot 5 saves its motion registers on each
powerup pass, including the final pass before offscreen retirement, and the
next powerup inherits those registers. Newly exposed `item.nesXSpeed` retains
the raw horizontal register during emergence, then follows movement normally.

Original successful route movie SHA256:
`5ff8959e33a7537e90cf3573c1dd158c1ab69b90a956a0251d7fec221f8d8bd7`.
Reference: parent `local-parity/world3-development-20261203/world31-contact-route-reference`.
Verified ROM SHA256:
`f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de`.

The star retires on frame 668 with Y speed -3, force 224, dummy 252.
The mushroom spawned on frame 1008 retains those values and X speed 16.
Its subsequent falling motion leaves Y dummy 33 for the flag. In
`sub_flagpole_routine`, adding `$ff` to that dummy eventually produces a pass
without carry: flag Y is 169 at frame 1352, 171 at 1353, and the next pass
awards 400 and selects engine task 5 on frame 1354. No flag thresholds,
physics constants, movie frames or comparison rules were changed.

The final loading difference was a missing night-snow palette packet entering
3-2. The existing screen-task palette request for 3-1 now also applies to 3-2,
whose descriptor has `palette="night-snow"`. Original packet index 10 is
`off_night_snow_palette_packet` in `system/boot_and_frame.asm`.

## Parent-owned serializer follow-up

`scripts/parity.nut` currently forces emerging powerup X speed to zero. Replace
that value expression with the raw runtime register when available:

```squirrel
("nesXSpeed" in item ? item.nesXSpeed :
    (item.emerging ? 0 : floor(item.vx / NES_FRAME_RATE * 16.0)))
```

This is an actual retained register, not a reference-derived value. The
unmodified parent serializer otherwise leaves 66 X-speed mismatches beginning
at frame 1008. No other comparison differences remain.

## Validation

- Committed `world31_slot5` native regression replays all 2193 original inputs,
  checks RAM/state checkpoints across star retirement, mushroom reuse, flag
  carry/award, and snow loading; no scene patch or invulnerability. Lives stay
  3 and control reaches 3-2 on frame 2122.
- Original `compare_states.py` with every gate unchanged: **PASS, 2193 frames,
  zero missing frames and zero mismatches**. For this check only, an ignored
  local copy of the serializer reads `item.nesXSpeed` using the expression
  above; the tracked parity file remains parent-owned and unchanged.
  Evidence: `local-parity/world31-flag/strict-report/state-report.json` and
  `strict-state.jsonl`. Render, video and audio acceptance remain separate.
- World 3-2 / 3-3 / 3-4 original CPU replays: zero field differences across
  2218 / 1973 / 1821 frames, respectively (3-4 compared to the prior exact
  integrated trace). World 2-2 / 2-3 / 2-4 strict reference traces: zero field
  differences across 3800 / 2132 / 2800 frames.
- Native regression suites passed: world1 (includes world21), world31_branches,
  world3_flow, world2_flow, world3_clear_timers including presentation assertions,
  hammer_bros, hammer_bros_contact, and world31_slot5.

No parent renderer/presentation changes were overwritten, no golden data was
changed, and no GPU capture was performed.
