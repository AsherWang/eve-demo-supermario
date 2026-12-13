# Shared Buzzy Beetle OAM

`scripts/warp_entry_beetle.nut` accepts both `buzzyBeetle` (entrances) and
`beetle` (World 4-2). The integrated `drawEnemy` early dispatch through
`isWarpEntryBeetle` / `drawWarpEntryBeetle` now routes both to the shared
renderer. No changes to World 4-2's scripts, extractor or assets are required.

The renderer uses buffered position, height, direction, animation and state.
Its canonical ROM Y is `displayY + displayHeight - 24`. Original graphics
adds 2 for state $04/$84 shell, 1 for flipped low states $02/$03, then PPU
scanout adds one more line. Flipped graphics use the original vertical-flip
cell attributes. A kicked shell ($84) stays right-side up. Revival restores
the walking origin; the shell itself does not alternate to Koopa feet.

Ground walking images reuse the entrance atlas, with its previously reversed
left/right names corrected. Underground walking images reuse Hume's
`assets/world42/beetle-*` images byte for byte. New shell/flip images and
8×8 OAM cells live only under `assets/warp_entries/beetle-oam`. Palette
selection follows the actual area. Native OAM cells preserve sprite priority
and scanline evaluation through the existing `screenOamTexture` path.

`extract_warp_entry_beetle_oam.py --rom <ROM>` executes the original ID2
graphics routine using py65, with EnemyIntervalTimer at $0796 and
TimerControl at $0747. It records 704 vectors covering both directions,
frame phases, interval thresholds, stopped rendering and raw states
$00/$01/$02/$03/$04/$20/$22/$23/$80/$82/$84. The existing World 4-2 walking
images must equal the original CHR/OAM composition or extraction fails.
Runtime uses committed files and requires no ROM or emulator.

Reproduce CPU and GPU component checks:

```text
python tools/parity/warp_entry_beetle_test.py --output <fresh output>
python tools/parity/warp_entry_beetle_test.py --output <fresh output> --rom <ROM>
```

The CPU check compares every OAM byte for all 704 vectors, exercises ten
state/palette drawing calls, and verifies both beetle markers survive a
fireball hit while the fireball explodes and no score is awarded. The parent
already integrated that collision behavior; the snapshot helper preserves
it without injecting a second immunity hook. Existing Koopa/TallBBox and
movement/state mechanisms are retained.

CPU evidence: `local-parity/warp-entries/beetle-oam-unit-b/log.txt`;
18 entrance/handoff cases after this change:
`local-parity/warp-entries/beetle-integrated-handoff/summary.json`.
The optional GPU test draws twenty poses through the actual `drawEnemy`
dispatch and compares every pixel against separately executed original OAM.
It freezes its project and expected image before waiting on the shared
`capture_lock(wait_seconds=1800)`.

Final GPU evidence: `local-parity/warp-entries/beetle-oam-gpu-f/summary.json`
passes all twenty ground/underground poses with **zero mismatched pixels**.
The same run passes all 704 OAM vectors, ten drawing/state calls and two
fire-immunity checks. Compact hashes are committed in
`tests/fixtures/warp_entry_beetle_evidence.json`. Earlier attempts remain
preserved: a/b failed SDK `VK_INCOMPLETE`; c exposed missing test-only asset
initialization; d/e exposed the asynchronous screenshot polling contract.
The final fixture uses an absolute local screenshot path and polls until
`saveFramePng` reports completion. These fixture fixes do not change gameplay.

The integrated runtime also passes the six strict 8-1 entrance gates and the
41-frame all-enemy-slot comparison in
`local-parity/warp-entries/strict81-c/case/reports/warp-entry-81-right40`.

These are graphics, collision-immunity and entrance checks. They do not
certify a full original defeated-enemy flight trajectory, a complete 4-2
route, or complete worlds 6/7/8.
