// Shared dispatch regression; synthetic next-stage loaders are fixtures only.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
foreach(camera in [1535.0,1536.0,2000.0]) {
 local g=createGame();startLevel(g,3,1);g.cameraX=camera;
 g.score=19200;g.coins=21;g.player.big=true;g.player.fire=true;g.player.height=32;
 finishPlayerDeath(g);for(local i=0;i<166;i+=1) updateDeathReload(g);
 local page=camera>=1536?6:0;
 requireSelfTest(g.world==3 && g.level==1 && g.checkpointPage==page &&
  g.cameraX==page*256 && g.player.x==page*256+40 && !g.player.big && !g.player.fire &&
  g.lives==2 && g.score==19200 && g.coins==21,"3-1 death reload must stay in World 3 and use its ROM checkpoint");
 resetRound(g);requireSelfTest(g.world==3 && g.level==1 && g.areaWidth==ROM_WORLD_3_1_METATILES.len(),"R restart must preserve the world");
}
local g=createGame();startLevel(g,3,1);g.state="levelComplete";
simulateFixed(g,FIXED_DT);
requireSelfTest(g.world==3 && (g.state=="levelComplete" || g.state=="nextStageLoad"),"unimplemented stage cannot fall back to World 1");
local savedDefinitions=clone LEVEL_DATA;
for(local i=LEVEL_DATA.len()-1;i>=0;i-=1)
 if(LEVEL_DATA[i].world==3 && LEVEL_DATA[i].stage==2) LEVEL_DATA.remove(i);
local originalCount=LEVEL_DATA.len();
foreach(limit in [300,400]) {
 LEVEL_DATA.append({world=3,stage=2,load=function(game){startWorld31(game);game.world=3;game.level=2;game.time=limit;}});
 local t=createGame();startLevel(t,3,1);t.score=12300;t.coins=7;t.player.big=true;t.player.fire=true;t.player.height=32;t.state="levelComplete";
 simulateFixed(t,FIXED_DT);for(local i=0;i<166;i+=1) simulateFixed(t,FIXED_DT);
 requireSelfTest(t.world==3 && t.level==2 && t.state=="playing" && t.time==limit && t.score==12300 && t.coins==7 && t.player.big && t.player.fire,
  "next-stage loading uses stage time and preserves powers/progress");
 LEVEL_DATA.resize(originalCount);
}
LEVEL_DATA=savedDefinitions;
print("WORLD3_FLOW_OK\n");
