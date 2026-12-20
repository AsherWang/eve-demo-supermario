"""Reviewable minimal integration hooks; apply ONLY to a frozen test snapshot.

The parent integrates these changes in its own commit. This worker never edits
main/load/LEVEL_DATA/render/simulation in another worker's checkout.
"""
from pathlib import Path

def replace(path, before, after):
    source=path.read_text(encoding='utf-8')
    if after in source:
        return # Parent may already have integrated this exact runtime hook.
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
    if 'isWarpDestinationEntry(g)?warpDestinationTileTexture(g,tx,ty,tile)' not in (root/'scripts/render.nut').read_text(encoding='utf-8'):
        replace(root/'scripts/render.nut','local texture=isWorld42(g)?world42TileTexture',
            'local texture=isWarpDestinationEntry(g)?warpDestinationTileTexture(g,tx,ty,tile):isWorld42(g)?world42TileTexture')
    if 'isWarpDestinationEntry(g)?warpDestinationTileTexture(g,tx,ty,g.bump.tile)' not in (root/'scripts/render.nut').read_text(encoding='utf-8'):
        replace(root/'scripts/render.nut','local original=isWorld42(g)?world42TileTexture',
            'local original=isWarpDestinationEntry(g)?warpDestinationTileTexture(g,tx,ty,g.bump.tile):isWorld42(g)?world42TileTexture')
    replace(root/'scripts/render.nut','function drawEnemy(g, e) {',
        'function drawEnemy(g, e) {\n    if(isWarpEntryBeetle(e)) {drawWarpEntryBeetle(g,e);return;}')
    if 'isWarpDestinationEntry(g)) && "loadingWorldTransition"' not in (root/'scripts/render.nut').read_text(encoding='utf-8'):
        replace(root/'scripts/render.nut','(isWorld41(g) || isWorld51(g)) && "loadingWorldTransition"',
            '(isWorld41(g) || isWorld51(g) || isWarpDestinationEntry(g)) && "loadingWorldTransition"')
    if 'if(isWarpDestinationEntry(g)) drawWarpDestinationBackground(g)' not in (root/'scripts/render.nut').read_text(encoding='utf-8'):
        replace(root/'scripts/render.nut','if(g.stageLoadFrames>=162) screenRect(0,0,256,240,146.0/255,144.0/255,1.0);',
            'if(g.stageLoadFrames>=162) {if(isWarpDestinationEntry(g)) drawWarpDestinationBackground(g);else screenRect(0,0,256,240,146.0/255,144.0/255,1.0);}')
    replace(root/'scripts/simulation.nut','function simulateFixed(g, dt) {',
        'function simulateFixed(g, dt) {\n    if(isWarpDestinationEntry(g) && "warpEntryRandom" in g) hammerBrosAdvanceRandom(g.warpEntryRandom);')
    simulation=root/'scripts/simulation.nut'
    source=simulation.read_text(encoding='utf-8')
    obsolete='if(enemy.kind=="hammerBro" || isWarpEntryBeetle(enemy)) continue;'
    if obsolete in source:
        simulation.write_text(source.replace(obsolete,'if(enemy.kind=="hammerBro") continue;'),encoding='utf-8',newline='\n')
    if 'explodeFireball(fireball);break;}' not in source or 'if(isWarpEntryBeetle(enemy)' not in source:
        replace(simulation,'            launchDefeatedEnemy(g, enemy);',
            '            if(isWarpEntryBeetle(enemy)) {explodeFireball(fireball);break;}\n            launchDefeatedEnemy(g, enemy);')

def parity(folder):
    root=Path(folder)
    with (root/'scripts/parity.nut').open('a',encoding='utf-8') as file:
        file.write('\n// Offline normal-entry fixture; never campaign initialization.\n'
            'function initializeWarpEntryParity(g) {\n'
            '    initializeWorld21Parity(g);\n'
            '    initializeWorld21Checkpoint(g,0,(g.nesFrameCounter+255)&255);\n'
            '}\n')
        file.write('''
// Dedicated entrance evidence includes EVERY live normal enemy slot, including
// the Buzzy Beetle which the generic enemy0/Goomba state gate does not cover.
local warpEntryBaseStateJson=parityStateJson;
parityStateJson=function(g,frame) {
    local stateJson=warpEntryBaseStateJson(g,frame);
    if(!isWarpDestinationEntry(g)) return stateJson;
    local rows="[",sep="";
    for(local slot=0;slot<5;slot+=1) foreach(e in g.goombas) {
        if(!e.alive || !e.awake || e.slot!=slot) continue;
        local id=isWarpEntryBeetle(e)?2:(e.kind=="goomba"?6:("greenJump" in e && e.greenJump?14:0));
        local y=e.kind=="goomba"?e.y-10:e.y+e.height-24;
        local state=e.state=="walking"?0:(e.state=="falling"?1:(e.state=="flipped"?0x22:(e.state=="shellMoving"?0x84:4)));
        local speed=floor(e.vx/NES_FRAME_RATE*16).tointeger();
        if(isLakituEnemy(e)) {id=e.kind=="lakitu"?17:18;y=e.y;state=e.rawState;speed=e.xSpeed;}
        rows+=sep+"["+slot+","+id+","+floor(e.x).tointeger()+","+floor(y).tointeger()+","+speed+","+state+"]";sep=",";
    }
    return stateJson.slice(0,stateJson.len()-1)+",\\"entry_enemy_ram\\":"+rows+"]}";
};
''')
    replace(root/'tools/parity/common.py','world==4 and (stage in (1,3,4)',
        'world in (6,7,8) and stage==1 or world==4 and (stage in (1,3,4)')
    replace(root/'tools/parity/run_reference.py','def build_movie_origin_lua(movie: dict) -> str:',
        'def build_movie_origin_lua(movie: dict) -> str:\n    if movie.get("world") in (6,7,8) and movie.get("level")==1:\n        from warp_entry_reference import build_warp_entry_origin_lua\n        return build_warp_entry_origin_lua(movie["world"])')
    replace(root/'main.nut','    if(config.previewScenario=="world23-route")',
        '    if(parityIsEnabled() && "PARITY_START_WORLD" in getroottable() && PARITY_START_WORLD>=6) {\n        startLevel(game,PARITY_START_WORLD,1);\n        initializeWarpEntryParity(game);\n    }\n    if(config.previewScenario=="world23-route")')
    replace(root/'tools/parity/run_case.py',"capture_lock('strict-six-gate-case')", "capture_lock('warp-entry-six-gate',wait_seconds=1800)")
