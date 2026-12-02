# World 3-1 branch roundtrips

Worker baseline main 5b50ad7, isolated codex/world32-development worktree.
No shared simulation, world21, parity, hammer, or World 3-2 files are edited.

## Routes and evidence scope

Both branches must use controller-only traversal from the normal main-course
entrance. A page-6 halfway fixture may supplement this but cannot replace
normal-entry evidence, and no fixture inserts Mario directly into a bonus.
The optional-room parser captures already exist; they are map evidence only.

- Underground: main pipe column 32, row 10; return page 4, pipe column 67.
  Candidate `tests/parity/movies/world-3-1-branch-underground.json` has 747
  frames. Fresh integrated CPU replay enters underground control at 365 and
  returns at 746, x1080, three lives, no death. Original capture is pending.
- Sky: vine brick column 131, row 5; lower access ledge row 8; return page 10.
  Controller approach search is ongoing. The sky route must traverse its
  course, not merely fall out immediately after entering.

## Tools

`world31_branch_search.py` searches controller sequences in copied candidate
states, then exports only inputs. Explicit garbage collection bounds search
memory. Waypoint candidates are not gameplay acceptance. Prefix inputs are
replayed from the same normal entrance; no state file jumps to the waypoint.

`world31_branch_replay.py` replays each exported movie from a fresh integrated
runtime snapshot and records states, semantic events, branch milestones,
lives, and death. It reports CPU scope and never claims image/audio gates.

`world31_branch_reference.py` uses standard run_reference and continuous-video
proof under the shared capture_lock with wait_seconds=1200. It additionally
checks actual area-data bases ($a61b main, $ad7b underground, $abd9 sky), normal
control, return, lives and death. Continuous-video provenance passing alone
is not proof that the route succeeded.

## Shared collision counterexample (reported to parent)

Retained `local-parity/world31-branch-pipe-{cpu,reference,comparison}-002`
uses the earlier 711-frame candidate. Host returns successfully, but original
Mario dies at frame 238 while the plant at x520 still has Y142. Player core
state agrees until that collision; host starts pipeDown and bypasses the
fatal contact. This suggests shared entrance/collision ordering. Worker does
not patch the shared simulation. The revised search rejects pipe entry while
the plant is exposed, seeking a route valid in both implementations without
changing collision tolerance or adding immunity.

No branch has passed all six gates yet. Original failures and search logs are
preserved in separate output directories. No ROM is committed.
