# World 4-3 development

Based on bc24b4a. ROM SHA256 f61548fdf1670cffefcc4f0b7bdcdd9eaba0c226e3b74f8666071496988248de.

Stage index: World4Areas[3] = $2c. Area stream $a88f (103 bytes), enemy stream $9fa9 (37 bytes). Normal entrance selector sets WorldNumber=3, LevelNumber=2 and AreaNumber=3 before InitializeArea; no route-time writes.

The map is a continuous ROM parser extraction with separately verified goal continuation, 164 columns of 13 metatiles. Extraction uses an above-terrain fixture only for data generation and is not route acceptance evidence. Flag column 147, castle column 150, star flag column 154. Ground palette/daylight; mushroom area style. Five red Koopas, one vertical red Paratroopa, eight scale platforms (four linked pairs), three vertical platforms. No enemy row-$e bonus-area link exists. One power-up question block (43,2), 27 map coins. Full branch matrix: tests/fixtures/world43_branch_matrix.json.

The owned module reuses World 3-3 actor movement, platform contact and OAM helpers while owning World 4-3 loading, streams, terrain, textures and descriptor. Parent dispatch interfaces: startWorld43(g), isWorld43(g), updateWorld43Actors(g), drawWorld43Actors(g,behind), drawWorld43Background(g), world43TileTexture(g,x,y,tile), updateWorld43DeathReload(g), world43LevelDescriptor(). Reference entry: world43_reference.build_world43_origin_lua().

Status: data and module implementation only. Strict six-gate whole-route acceptance pending, including actual World 4-4 loader integration. No stub qualifies for acceptance.

Commands (run at C:/Users/ash/.codex/worktrees/world33-development/super-mario):

```powershell
./tools/setup_worktree.ps1 -SharedTools 'D:/workspace/eve-demos/super-mario/.tools'
./.venv/Scripts/python.exe tools/extract_world43.py --rom 'D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes'
$env:MESEN_AGENT='D:/workspace/eve-demos/super-mario/.tools/mesen/mesen-agent.exe'
./.venv/Scripts/python.exe tools/parity/world43_capture_map.py --rom 'D:/workspace/eve-demos/super-mario/roms/Super Mario Bros. (World).nes' --output local-parity/world43-map-01
./.venv/Scripts/python.exe -m unittest discover -s tests/parity -p test_world43_data.py
```
