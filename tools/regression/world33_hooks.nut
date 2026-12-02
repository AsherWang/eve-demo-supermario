// Isolated dispatch adapter. No route-time player/state patches.
dofile("scripts/world33.nut");
LEVEL_DATA.append({world=3,stage=3,load=function(g) {startWorld33(g);}});
local oldActors=updateWorld13Actors;
updateWorld13Actors=function(g) {if(isWorld33(g)) updateWorld33Actors(g);else oldActors(g);};
local oldDeath=updateWorld1StageDeath;
updateWorld1StageDeath=function(g) {if(isWorld33(g)) updateWorld33DeathReload(g);else oldDeath(g);};
function initializeWorld33Diagnostic(g) {startLevel(g,3,3);parityInitialize(g);}
