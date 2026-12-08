# World 2-4 continuous capture diagnosis, 2026-12-09

No runtime or asset changes were needed. A fresh native replay of the failed
interval passes with the runtime matching main `bb0d582`. The original failure
is consistent with a stale presented/captured framebuffer; the logs do not prove
whether minimization, occlusion, or another host presentation condition caused it.

## Original evidence

Main repository evidence: `local-parity/world24-final-world3-20261208`, frozen
`f9ea074ffc2a366f0a20602506cd4b7f12fa7a5a`, case `world-2-4-original-clear`.
Artifacts, states, events, APU and audio pass. Pixels fail on 1564..2799 (1236
frames), initially 874 pixels. Actual normalized RGB hashes are identical for
**every frame 1436..2799**, including all 1563..2799:

`0cde0e88e41ee95213224fbda6097cbfe1988f1986ade61f79833a6acf8404b3`

The saved image shows only THANK YOU MARIO while the state trace advances into
World 3-1. The reference adds the next rescue message at 1564, which explains
why the first mismatch occurs later than the start of the repeated image.

Compared the actual runtime snapshot against the passing 4f50b19 World2 snapshot
in the `world33-development` worktree under
`local-parity/world2-main4f50b19-regression/actual/world-2-4-original-clear/runtime-project`.
All 3220 PNG assets are byte-identical. Asset metadata differences are line endings
only. Substantive script differences are render, simulation, world21, world21_sky
and world31; world24 and main are unchanged after newline normalization. The
asset-overwrite hypothesis is unsupported by the frozen files.

## Fresh targeted native verification

Evidence root in the `world3-hammer-bros` worktree:
`local-parity/world24-continuous-diagnosis-20261209/`.

- Source merge `184c925f29a46b6383578689efd43d27dd6d27d7`; runtime files match
  main `bb0d582`. Snapshot: `frozen-bb0d582-native/`.
- Original movie inputs and all other movie fields retained; only capture_frames
  changed to frame 0 plus 1430..2799. Simulation still executes all 2800 frames.
- Native plugin copied from the original frozen actual runtime; provenance and
  SHA256 of every snapshot file are recorded in `freeze-bb0d582-native.json`.
  Post-run verification confirmed the snapshot remained unchanged.
- Capture: `actual-tail-bb0d582-native/`. The common capture_lock was held around
  run_actual and released when capture finished. No nested run_case lock.
- `reports-tail-bb0d582-native/report.json`: **1371 frames PASS**, zero mismatched
  or missing frames, channel tolerance and allowed mismatch count both zero.
  This includes every original failing frame. It is not a new complete six-gate run.
- `reports-tail-bb0d582-native/state-report.json`: **2800 frames PASS**.
- New actual correctly displays the second message at 1564 and World 3-1 at
  1974, 2200 and 2799. No runtime errors were reported.
- Initial attempts remain preserved: `actual-tail-bb0d582` failed Vulkan startup
  with VK_INCOMPLETE; `actual-tail-bb0d582-retry` exposed the missing worktree
  native audio plugin. Neither produced validation evidence.

SHA256 anchors:

| File | SHA256 |
| --- | --- |
| freeze-bb0d582-native.json | 8f00a75012eaac38e29b47fcda834ea00aa20706c4625e27edf3f2c8fc3ceba8 |
| reports-tail-bb0d582-native/report.json | f31e91ac705f9becd15976bffd58b69b5c7ba5584854ad70957f3be7fb596993 |
| reports-tail-bb0d582-native/state-report.json | 43442ce3fed21f055f7994b3851c4fbf146b89e2452a4d425bbd9945ec842efd |

Parent owns the final main `9cc78c3` full capture. This worker has released the
GPU and will not launch another capture. No shared runtime changes or other
level recaptures are required by this diagnosis.

## Final parent full capture

`local-parity/world24-final-world3-retry-20261209`, frozen `9cc78c3`, passes all six gates over the complete 2800-frame original movie, including the continuous 3-1 tail. No runtime patch was required. The failed capture remains preserved. Delivery hashes are in `docs/evidence/world3-delivery-20261209.json`.
