eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
local g=createGame();startLevel(g,5,2);parityInitialize(g);loadWorld52Water(g);resetPlayerForArea(g,40,32);initializeWorld52Swimmer(g);
for(local f=0;f<200;f+=1) {parityApplyMask(g,(f%20<10)?129:128);simulateFixed(g,FIXED_DT);g.input.jumpQueued=false;}
print("WATER_COMPONENT_PASS x="+g.player.x+" y="+g.player.y+"\n");
startLevel(g,5,2);loadWorld52Sky(g);restoreWorld52Main(g,8);requireSelfTest(g.area=="main" && g.world==5 && g.level==2,"5-2 sky restores identity");
print("BRANCH_COMPONENT_PASS\n");
