# World 3-1 slot reuse and lethal contact

The original `world31-reference-first` route dies on frame 1198. The missed
contact was not a falling-state filter or an undersized collision box.
Hammer Bros were retired using `x + 56 < camera`, retaining the wrong final
slot fractions. The subsequent Goomba and jumping Koopa inherited those
registers; the ordinary Koopa at stream offset 44 was then one pixel too far
right at the start of the lethal collision pass.

`game/platforms.asm:sub_offscreen_bounds_check` compares the enemy ID against
Hammer Bro, then executes `ADC #$38; SBC #$48`, including the carry from that
comparison and the low-byte addition. Hammer Bro and Piranha use exactly the
same branch. Reuse `world21PlantLeftBound`, and pass the projected camera from
`updateGoombas`: original ScrollHandler has already run before enemy dispatch.
No collision rectangle or falling-state rule was changed.

Original ROM SHA256:
`f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de`.
RAM evidence is the parent's `local-parity/world3-development-20261203/world31-reference-first/ram-trace.jsonl`.
Slot 1 registers are X `$6f:$88`, X fraction `$0402`, Y `$d0`, Y speed `$a1`,
Y force `$0435`, Y dummy `$0418`.

The committed fixture preserves the first 1199 inputs of the failing original
route (full movie SHA256 `73018feb88c680812290e91033b84c577140bbf2e5e44716b1f1d01f4303443e`).
Its checkpoints assert original slot registers across reuse, without scene
patches. The frame-1138 Koopa now inherits X fraction 0 and Y dummy 236;
frame 1198 dies at canonical X2967/Y93 with X speed 0 and Y speed -4.
Every player field in `compare_states.FIELD_SPECS` matches frames 0–1198.
This is a death reproduction, not a successful whole-route acceptance claim.

## Related World 3-3 corrections

- Scope the legacy World 1-3 defeated-Goomba extra pass to world 1; frame 254
  now exposes the erased enemy in World 3-3.
- Original `handler_initialize_fireworks` sets timer 8, graphics 0;
  `handler_run_fireworks` advances graphics every eight decrements and awards
  500 on graphics 3. There is no stage-specific duration table. In the 3-3 RAM
  trace, the first explosion is created at 1568 with timer 8, has timer 7 at
  1569, and expires at 1592. The host queues its burst at 1569, so its remaining
  countdown must be 23 (as already used by the integrated World 2-2 adapter),
  not 24. World 3 now uses that remaining count. Legacy World 1 rendering and
  timing are unchanged. No renderer was edited; visual/OAM acceptance remains
  separate from this CPU check.

## Validation

- `python -m unittest discover -s tests/parity -p test_hammer_bros.py`: 4 passed,
  including original route/register/death regression and existing Hammer tests.
- Native `tools/regression/world3_clear_timers.nut`: passed, including explosion
  score timing and World 1-3 versus World 3-3 erase behavior.
- World 3-3 original clear: 1973 states, only the previously identified 87
  `player.grounded` serializer differences remain. All three score differences
  and the enemy-active difference are gone; next control remains frame 1912.
- World 3-2: 2218 states unchanged from the previous fix. World 3-4: 1821 states
  unchanged from the previously exact replay.
- World 2-2/2-3/2-4 strict CPU replays: all compared fields unchanged across
  3800/2132/2800 states. Parent has separately fixed the stale World 1 self-test
  assertion and World 3-2 frame-counter serializer; neither parent file edited.

No golden files, runtime test-data reads, collision exemptions, or route
workarounds were introduced. GPU capture was not needed or performed.
