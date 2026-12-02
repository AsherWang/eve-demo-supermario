"""Temporary, explicit integration of 3-2 without editing shared runtime files.

This is CPU gameplay evidence only, not a strict parity adapter. The wrappers
below are the hooks the parent integration must provide in the real runtime.
"""
PRELUDE = '''
eve_init <- function() {};eve_update <- function(dt) {};
eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};
dofile("scripts/world32.nut");
loadAssets();loadWorld13Assets();loadWorld14Assets();loadWorld21Assets();loadWorld32Assets();
PARITY_MOVIE_ENABLED=false;
LEVEL_DATA.append({world=3,stage=2,load=function(g){startWorld32(g);}});
local originalGroundPredicate=isWorld21;
isWorld21=function(g){return originalGroundPredicate(g) || isWorld32(g);};
local originalPipe=tryWorld21BonusPipe;
tryWorld21BonusPipe=function(g){return isWorld32(g)?false:originalPipe(g);};
local originalDeath=updateDeathReload;
updateDeathReload=function(g){if(isWorld32(g)) updateWorld32DeathReload(g);else originalDeath(g);};
// Diagnostic register retention only; original gameplay movement is untouched.
local originalEnterShell=enterKoopaShell;
enterKoopaShell=function(e){rememberWorld32ShellSpeed(e);originalEnterShell(e);};
local originalStopShell=stopKoopaShell;
stopKoopaShell=function(e){rememberWorld32ShellSpeed(e);originalStopShell(e);};
local originalCourseClear=updateCourseClear;
updateCourseClear=function(g,dt){
    local previous=g.state;
    originalCourseClear(g,dt);
    if(isWorld32(g) && previous!="postClearDelay" && g.state=="postClearDelay")
        g.clearDelayFrames=world32CourseClearDelay(g);
};
local originalSimulation=simulateFixed;
simulateFixed=function(g,dt){
    // Keep the accepted endpoint at 3-2 settlement, without fabricating 3-3.
    if(isWorld32(g) && g.state=="levelComplete") return;
    originalSimulation(g,dt);
};
'''
