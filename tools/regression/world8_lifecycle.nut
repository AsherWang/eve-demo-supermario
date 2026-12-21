// Lifecycle regression only; not a controller-route acceptance claim.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
foreach(spec in [[1,0,0],[1,1792,0],[1,2560,0],[2,0,0],[2,1792,0],[2,2560,0],[3,0,0],[3,1792,0],[3,2560,0],[4,0,0],[4,1792,0],[4,2560,0]]) {
 local stage=spec[0],camera=spec[1],page=spec[2];
 local g=createGame();g.player.big=true;g.player.fire=true;g.score=12300;g.coins=17;startLevel(g,8,stage);
 for(local n=0;n<600 && g.state!="playing";n+=1) simulateFixed(g,FIXED_DT);
 requireSelfTest(g.player.big && g.player.fire,"World8 entry must preserve Fire Mario stage="+stage);
 g.cameraX=camera;g.displayCameraX=camera;g.player.x=camera+40;
 g.soundEvents.clear();finishPlayerDeath(g);
 for(local n=0;n<600 && !(g.state=="playing" && !g.player.dead && g.lives==2);n+=1) simulateFixed(g,FIXED_DT);
 requireSelfTest(g.soundEvents.find("resume_music")!=null,"World8 new life must resume background music stage="+stage);
 requireSelfTest(g.checkpointPage==page && g.cameraX==page*256 && g.player.x==page*256+40,
     "World8 respawn must return to page 0 (no halfway checkpoints) stage="+stage+" camera="+camera+" gotPage="+g.checkpointPage+" gotCam="+g.cameraX);
 print("LIFE camera="+camera+" checkpoint="+page+" stage="+stage+" state="+g.state+" lives="+g.lives+" big="+g.player.big+" fire="+g.player.fire+" score="+g.score+" coins="+g.coins+"\n");
 requireSelfTest(g.lives==2 && !g.player.dead && !g.player.big && !g.player.fire && g.score==12300 && g.coins==17,"World8 new life must restore small Mario and preserve progress stage="+stage);
}
print("WORLD8_LIFECYCLE_OK\n");
