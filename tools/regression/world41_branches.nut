// Targeted branch fixtures; these are not normal-input whole-course acceptance.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
foreach(power in [0,1,2]) {
 requireSelfTest(ROM_WORLD_4_1_METATILES[116][7]==0x12 && ROM_WORLD_4_1_METATILES[132][7]==0x10,"ROM distinguishes decorative and enterable pipe tops");
 local g=createGame();startLevel(g,4,1);g.goombas=[];g.plants=[];
 g.score=12300;g.coins=8;g.time=321;g.player.big=power>0;g.player.fire=power==2;g.player.height=power>0?32.0:16.0;
 // Even a stale descriptor must not turn a decorative pipe into an entrance.
 g.world41.descriptor.bonusPipeColumn=116;g.world41.descriptor.bonusPipeRow=9;
 g.player.x=116*16+10.0;g.player.y=9*16-g.player.height;g.player.grounded=true;g.input.down=true;
 requireSelfTest(!tryStartAreaTransition(g) && g.state=="playing","ordinary 0x12/0x13 pipe rejects down even with stale descriptor");
 g.world41.descriptor.bonusPipeColumn=132;g.world41.descriptor.bonusPipeRow=9;
 setTile(g,16,9,TILE_EMPTY);
 g.player.x=132*16+10.0;g.player.y=9*16-g.player.height;g.player.grounded=true;g.input.down=true;
 requireSelfTest(tryStartAreaTransition(g) && g.state=="pipeDown","4-1 pipe entry");g.input.down=false;
 for(local i=0;i<250 && !(g.area=="underground" && g.state=="playing");i+=1) simulateFixed(g,FIXED_DT);
 requireSelfTest(g.area=="underground" && g.state=="playing" && g.levelCoins.len()>0 && g.world==4 && g.player.big==(power>0),"4-1 underground initialization");
 requireSelfTest(g.cameraX==1536 && g.areaWidth==112 && g.sidePipeX==109,"4-1 underground preserves ROM entrance page six");
 local coin=g.levelCoins[0];g.player.x=coin.x;g.player.y=coin.y-(power>0?4:2);updateLevelCoins(g);updateLevelCoins(g);
 requireSelfTest(g.coins==9 && g.score==12500,"bonus coin awards once");
 g.player.x=g.sidePipeX*16-28;g.player.y=208-g.player.height;g.player.grounded=true;g.player.facing=1;g.input.right=true;
 for(local i=0;i<80 && g.state=="playing";i+=1) simulateFixed(g,FIXED_DT);
 requireSelfTest(g.state=="pipeSide","bonus exit is reachable by walking");g.input.right=false;
 local exitCoins=g.coins,exitScore=g.score;
 for(local i=0;i<350 && !(g.area=="main" && g.state=="playing");i+=1) simulateFixed(g,FIXED_DT);
 requireSelfTest(g.area=="main" && g.state=="playing" && g.player.x==10*256+56 && g.areaWidth==240 && g.coins==exitCoins && g.score==exitScore && g.player.big==(power>0) && g.player.fire==(power==2) && getTile(g,16,9)==TILE_EMPTY && !("world41Main" in g),"4-1 return page ten and persistent terrain/progress");
}
print("WORLD41_BRANCHES_OK\n");
