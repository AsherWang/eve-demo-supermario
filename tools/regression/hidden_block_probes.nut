// Original first-nonzero metatile selection; component regression, not route acceptance.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
local g=createGame();startLevel(g,5,1);local p=g.player;
p.x=8;p.y=112;p.height=16;p.grounded=false;p.vy=60;p.nesYSpeed=1;
setTile(g,0,8,TILE_HIDDEN_ONEUP);setTile(g,1,8,TILE_SOLID);
requireSelfTest(!playerHasFootSupport(g,p),"Hidden left foot must suppress solid right foot");
movePlayerY(g,p,FIXED_DT,true);
requireSelfTest(!p.grounded && abs(p.y-113)<0.01,"Falling across hidden-left/solid-right pair must not snap upward");
p.y=112;setTile(g,0,8,TILE_SOLID);setTile(g,1,8,TILE_HIDDEN_ONEUP);
requireSelfTest(playerHasFootSupport(g,p),"Solid left foot remains support despite hidden right foot");
p.y=128;p.nesXSpeed=24;p.vx=90;p.sidePipeCollision=false;p.deepFootCollision=false;
setTile(g,0,8,TILE_HIDDEN_ONEUP);setTile(g,1,8,TILE_SOLID);
handlePlayerBackgroundSides(g,p);
requireSelfTest(p.x==8 && p.nesXSpeed==24,"Hidden left side terminates the side check before right obstruction");
print("HIDDEN_BLOCK_PROBES_OK\n");

