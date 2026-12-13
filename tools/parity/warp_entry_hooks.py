"""Reviewable minimal integration hooks; apply ONLY to a frozen test snapshot.

The parent integrates these changes in its own commit. This worker never edits
main/load/LEVEL_DATA/render/simulation in another worker's checkout.
"""
from pathlib import Path

def replace(path, before, after):
    source=path.read_text(encoding='utf-8')
    if before not in source:
        raise ValueError(f'Integration anchor missing: {path}: {before}')
    path.write_text(source.replace(before,after,1),encoding='utf-8',newline='\n')

def apply(folder):
    root=Path(folder)
    replace(root/'main.nut','dofile("scripts/world44_entry51.nut");',
        'dofile("scripts/world44_entry51.nut");\ndofile("scripts/warp_entries.nut");')
    registrations=''.join(f'    {{world={w},stage=1,checkpointPage=0,entryOnly=true,load=function(g) {{startWarpDestination(g,{w});}}}},\n' for w in (6,7,8))
    replace(root/'scripts/level_data.nut','LEVEL_DATA <- [','LEVEL_DATA <- [\n'+registrations)
    replace(root/'scripts/render.nut','function drawBackground(g) {',
        'function drawBackground(g) {\n    if(isWarpDestinationEntry(g)) {drawWarpDestinationBackground(g);return;}')
    replace(root/'scripts/render.nut','local texture=isWorld41(g)?world41TileTexture',
        'local texture=isWarpDestinationEntry(g)?warpDestinationTileTexture(g,tx,ty,tile):isWorld41(g)?world41TileTexture')
    replace(root/'scripts/render.nut','local original=isWorld41(g)?world41TileTexture',
        'local original=isWarpDestinationEntry(g)?warpDestinationTileTexture(g,tx,ty,g.bump.tile):isWorld41(g)?world41TileTexture')
    replace(root/'scripts/render.nut','function drawEnemy(g, e) {',
        'function drawEnemy(g, e) {\n    if(isWarpEntryBeetle(e)) {drawWarpEntryBeetle(g,e);return;}')
    replace(root/'scripts/render.nut','(isWorld41(g) || isWorld51(g)) && "loadingWorldTransition"',
        '(isWorld41(g) || isWorld51(g) || isWarpDestinationEntry(g)) && "loadingWorldTransition"')
    replace(root/'scripts/simulation.nut','function simulateFixed(g, dt) {',
        'function simulateFixed(g, dt) {\n    if(isWarpDestinationEntry(g) && "warpEntryRandom" in g) hammerBrosAdvanceRandom(g.warpEntryRandom);')
    replace(root/'scripts/simulation.nut','if(enemy.kind=="hammerBro") continue;',
        'if(enemy.kind=="hammerBro" || isWarpEntryBeetle(enemy)) continue;')
    replace(root/'scripts/simulation.nut','enemyBoxHeight=13.0;enemyBoxX=floor(e.x)+2.0;enemyBoxWidth=13.0;',
        'enemyBoxHeight=13.0;enemyBoxX=floor(e.x)+2.0;enemyBoxWidth=13.0;\n            if(isWarpEntryBeetle(e)) {enemyBoxY+=4;enemyBoxHeight=9;}')

def parity(folder):
    root=Path(folder)
    with (root/'scripts/parity.nut').open('a',encoding='utf-8') as file:
        file.write('\n// Offline normal-entry fixture; never campaign initialization.\n'
            'function initializeWarpEntryParity(g) {\n'
            '    initializeWorld21Parity(g);\n'
            '    initializeWorld21Checkpoint(g,0,(g.nesFrameCounter+255)&255);\n'
            '}\n')
    replace(root/'tools/parity/common.py','world==4 and stage in (1,3,4)',
        'world in (6,7,8) and stage==1 or world==4 and stage in (1,3,4)')
    replace(root/'tools/parity/run_reference.py','def build_movie_origin_lua(movie: dict) -> str:',
        'def build_movie_origin_lua(movie: dict) -> str:\n    if movie.get("world") in (6,7,8) and movie.get("level")==1:\n        from warp_entry_reference import build_warp_entry_origin_lua\n        return build_warp_entry_origin_lua(movie["world"])')
    replace(root/'main.nut','    if(config.previewScenario=="world23-route")',
        '    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD>=6) {\n        startLevel(game,PARITY_START_WORLD,1);\n        initializeWarpEntryParity(game);\n    }\n    if(config.previewScenario=="world23-route")')
    replace(root/'tools/parity/run_case.py',"capture_lock('strict-six-gate-case')", "capture_lock('warp-entry-six-gate',wait_seconds=1800)")
