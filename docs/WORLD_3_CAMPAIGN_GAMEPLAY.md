# World 3 continuous host campaign

## Result

PASS: one fixed 8064-frame controller movie starts at normal 3-1 entrance, clears 3-1/3-2/3-3/3-4 in sequence, restores 4-1 control, and moves right for another40 frames. Minimum3lives, zero death frames. No stage reset, player-state patch, parity-origin initializer, invincibility, teleport or runtime-dependent input selection is used by the independent replay. Only initial `createGame(); startLevel(g,3,1)` selects the normal campaign origin.

This is a CPU host gameplay supplement, not original-ROM image/state/APU/audio acceptance and not a substitute for any strict gate. Alternate branches and death/checkpoint paths are outside this movie.

| Stage | First control frame | Entry X |
|---|---:|---:|
| 3-1 | 0 | 40 |
| 3-2 | 2142 | 40 |
| 3-3 | 4326 | 40 |
| 3-4 | 6239 | 40 |
| 4-1 | 8024 | 40 |

At frame8064, world4/level1/stateplaying, playerX84, playerY192, lives3. Frames in the replay report count completed input steps: frame0 is the initial state, so8064 inputs produce8065 state rows.

## Reproduction

```powershell
$env:EVE_EXE='D:/workspace/eve-demos/super-mario/.tools/evengine/eve-sdk/win32/bin/eve.exe'
python tools/parity/run_world3_campaign.py --movie tests/parity/movies/world-3-campaign-gameplay.json --output local-parity/world3-campaign-NEW
```

The validator requires contiguous frames, exact stage order, ordinary gameplay in each stage, no death/life loss, and control plus measurable rightward movement in4-1. It reuses run_gameplay_route's fresh game and fixed-mask replay, without calling the candidate builder. Production sources are not modified.

## Construction and retained diagnostics

The optional `--build` mode selects existing source masks on observed stage transitions and records every controller mask, including neutral loading waits. Its output is a candidate only; the fixed movie must then pass the separate command above. `--sources` accepts four source movies in stage order; `--source-skips` adjusts each source's initial input index (negative values insert neutral waits). No in-route state writes are used by construction either.

Direct reuse of world-3-1-contact-clear (LF SHA c563d9aa6232555e73feb1a771bd451d81fcbcf04c0a8241b43c9a161fae1a6e) from the ordinary host entrance failed at input220, including a trial skipping its first mask. Logs/candidate inputs remain in local-parity/world3-campaign-build-01 and -02. The normal host entrance is distinct from initializeWorld31Parity's fixture register values; no production fix was attempted here.

A fresh pure-controller search used the existing tool:

```powershell
python tools/parity/search_world31_route.py --normal-start --output local-parity/world3-campaign-search31 --beam 40 --steps 220
```

Its search copies are exploration only. The resulting input sequence was replayed from a fresh normal entrance in the campaign. Later trials -03/-04 failed in3-2 when using the original-route input phase. Trial -05 cleared3-1,3-2,3-3 but failed early in3-4 when using its original-route input. Trial -06 used the existing normal host routes for3-2 and3-4 and succeeded. All six trial directories are retained. The final fixed movie contains the entire successful input stream, so replay does not depend on these ignored source/search artifacts.

Successful construction sources (all source skips0):

- `local-parity/world3-campaign-search31/movie.json`: SHA256 `fecd4c81570c9b1d6fba685cd8122e3dabaae48279c58eecdf67976b7fbd6ab9`.
- `tests/parity/movies/world-3-2-integrated-gameplay-clear.json`: SHA256 `d0fa2acd8adbeb3e8f6388e71aceb0db1a39d0d3f19e7d1d4fb99feb78fadd0c`.
- `tests/parity/movies/world-3-3-original-clear.json`: SHA256 `412d8595ce18e19fff2e7d2202b0f1d57ffa34d0bdfd0e9db654e559ebc57909`.
- `tests/parity/movies/world-3-4-host-route.json`: SHA256 `1cace3da4587d9656747693ae8413e859b61149f9bd7bb28ba87ad8ab6b61e49`.

Independent fixed replays: local-parity/world3-campaign-fixed-01 (before subsequent shared fixes), world3-campaign-fixed-latest (after merge), and world3-campaign-final (final validator). All pass the same unchanged movie. The final evidence is summary.json, state.jsonl, replay.nut and engine.log in local-parity/world3-campaign-final. Only the fixed replay is success evidence; the adaptive build is not.

## Provenance

- Replay source checkout: `7462487ccc770b4b83051989ce4d2da82a5dbe0a`; merge parents `3d9ec1061da8214ba39de7d2f63dbefd28bd280e d6d21cecfb695e28a78bdcbedd26fb68dd1a873d`.
- movie_sha256: `086c20d0daacd13afab260e308db8025ed5af0357b142969afe5e91576ca31e3`.
- runtime_sources_sha256: `b81358c0e92cbe5151f542b5bdd72de2837696d8671b89bb38c4bde0627237d9`.
- runner_sha256: `7aaa5e4b89229628d73510980afd5f2efe87cdd543708fe6510c6e19497d809f`.
- campaign_validator_sha256: `45561417bb47952aca419529287ac68664113ba03e64c7aa7d661dbabf95a77f`.
- replay_sha256: `038e42f4200a23e30058c3f7bcddfd4c5126215baed823f678be13528c92ceeb`.
- Final summary SHA256: `2786d08551607eb4a57344d92ef942ead1562ae98743f19b91c3777e1948a1f5`.

## Main integration replay (2026-12-08)

After integration at0aec501, the same fixed8064-input movie passed from normal3-1 to4-1 with three lives and no death. Evidence: local-parity/world3-campaign-main-20261208/summary.json. Runtime source SHA256:00865087409a36b2c794b96bf35c314d7eea135d215652dee591cab97003484d. This remains host gameplay coverage, not strict ROM parity.
