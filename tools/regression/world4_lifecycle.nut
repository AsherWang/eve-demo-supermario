// Lifecycle regression only; not a controller-route acceptance claim.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
foreach(spec in [[1,0,0],[1,1792,6],[2,0,0],[2,1792,6],[3,0,0],[3,1792,4],[4,0,0],[4,1792,0]]) {
 local stage=spec[0],camera=spec[1],page=spec[2];
 local g=createGame();g.player.big=true;g.player.fire=true;g.score=12300;g.coins=17;startLevel(g,4,stage);
 for(local n=0;n<600 && g.state!="playing";n+=1) simulateFixed(g,FIXED_DT);
 requireSelfTest(g.player.big && g.player.fire,"World4 entry must preserve Fire Mario stage="+stage);
 g.cameraX=camera;g.displayCameraX=camera;g.player.x=camera+40;
 g.soundEvents.clear();finishPlayerDeath(g);
 for(local n=0;n<600 && !(g.state=="playing" && !g.player.dead && g.lives==2);n+=1) simulateFixed(g,FIXED_DT);
 requireSelfTest(g.soundEvents.find("resume_music")!=null,"World4 new life must resume background music stage="+stage);
 requireSelfTest(g.checkpointPage==page && g.cameraX==page*256 && g.player.x==page*256+40,
     "World4 respawn must load the original halfway page stage="+stage+" checkpoint="+page);
 if(stage==2) {
     requireSelfTest(g.stage=="underground" && g.area=="underground" && g.world42Transition.phase=="done",
         "World42 new life must reload underground without replaying the surface intro");
     requireSelfTest(g.player.y==(page==0?48:192),"World42 start drops from the ceiling; checkpoint stands on the floor");
     local future=0;
     foreach(e in g.goombas) if(e.alive && e.x>=g.cameraX+255) future+=1;
     requireSelfTest(future>0,"World42 respawn must retain future enemy commands");
 }
 print("LIFE checkpoint="+page+" stage="+stage+" state="+g.state+" lives="+g.lives+" big="+g.player.big+" fire="+g.player.fire+" score="+g.score+" coins="+g.coins+"\n");
 requireSelfTest(g.lives==2 && !g.player.dead && !g.player.big && !g.player.fire && g.score==12300 && g.coins==17,"World4 new life must restore small Mario and preserve progress stage="+stage);
}
print("WORLD4_LIFECYCLE_OK\n");
