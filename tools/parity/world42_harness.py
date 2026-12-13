"""Explicit local hooks until parent integrates 4-2; CPU diagnostics only."""
PRELUDE='''
eve_init <- function() {};eve_update <- function(dt) {};
eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};
dofile("scripts/world42.nut");dofile("scripts/world42_transition.nut");
loadAssets();loadWorld13Assets();loadWorld14Assets();loadWorld21Assets();loadWorld42Assets();
PARITY_MOVIE_ENABLED=false;
LEVEL_DATA.append({world=4,stage=2,load=function(g){startWorld42(g);}});
local transition=updateWorld12Transition;
updateWorld12Transition=function(g){return isWorld42(g)?updateWorld42Transition(g):transition(g);};
local pipes=tryWorld21BonusPipe;
tryWorld21BonusPipe=function(g){return isWorld42(g)?tryWorld42Pipe(g):pipes(g);};
local climb=updateWorld21Climbing;
updateWorld21Climbing=function(g){return isWorld42(g)?updateWorld42Climbing(g,climb):climb(g);};
local actors=updateWorld21Actors;
updateWorld21Actors=function(g){
    actors(g);
    if(isWorld42(g)) {
        local boundary=floor(g.cameraX/32).tointeger()*2+22;
        local warpColumn=g.stage=="underground"?230:(g.stage=="vineWarp"?70:100000);
        if(boundary>=warpColumn) {
            g.world42.warpActive=true;
            foreach(plant in g.plants) {plant.active=false;plant.retired=true;}
        }
    }
};
local parsePlants=parseWorld21PlantColumn;
parseWorld21PlantColumn=function(g,task){
    if(!isWorld42(g)) return parsePlants(g,task);
    local area=g.area;g.area="main";parsePlants(g,task);g.area=area;
};
'''
