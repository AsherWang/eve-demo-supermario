// 4-1 entrance dependency only: not a World 4 gameplay acceptance test.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
foreach(power in [0,1,2]) {
 local g=createGame();startLevel(g,3,4);g.player.big=power>0;g.player.fire=power==2;g.player.height=power>0?32.0:16.0;
 g.score=12300;g.coins=21;beginWorld41Load(g);
 for(local f=0;f<170 && g.state=="nextStageLoad";f+=1) simulateFixed(g,FIXED_DT);
 requireSelfTest(g.world==4 && g.level==1 && g.state=="playing" && g.time==400 && g.areaWidth==240 && g.player.x==40 && g.player.big==(power>0) && g.player.fire==(power==2) && g.score==12300 && g.coins==21,"3-4 loading must restore real 4-1 entrance and powers");
 g.input.right=true;for(local f=0;f<12;f+=1) simulateFixed(g,FIXED_DT);
 requireSelfTest(g.player.x>40 && !g.player.dead,"4-1 entrance accepts movement");
}
print("WORLD41_ENTRY_OK\n");
