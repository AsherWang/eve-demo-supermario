// Targeted branch fixtures; these are not normal-input whole-course acceptance.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
foreach(power in [0,1,2]) {
 requireSelfTest(ROM_WORLD_3_1_METATILES[32][8]==0x12 && ROM_WORLD_3_1_METATILES[38][7]==0x10,"ROM distinguishes decorative and enterable pipe tops");
 local g=createGame();startLevel(g,3,1);g.goombas=[];g.plants=[];
 g.score=12300;g.coins=8;g.time=321;g.player.big=power>0;g.player.fire=power==2;g.player.height=power>0?32.0:16.0;
 // Even a stale descriptor must not turn a decorative pipe into an entrance.
 g.world31.descriptor.bonusPipeColumn=32;g.world31.descriptor.bonusPipeRow=10;
 g.player.x=32*16+10.0;g.player.y=10*16-g.player.height;g.player.grounded=true;g.input.down=true;
 requireSelfTest(!tryStartAreaTransition(g) && g.state=="playing","ordinary 0x12/0x13 pipe rejects down even with stale descriptor");
 g.world31.descriptor.bonusPipeColumn=38;g.world31.descriptor.bonusPipeRow=9;
 setTile(g,16,9,TILE_EMPTY);
 g.player.x=38*16+10.0;g.player.y=9*16-g.player.height;g.player.grounded=true;g.input.down=true;
 requireSelfTest(tryStartAreaTransition(g) && g.state=="pipeDown","3-1 pipe entry");g.input.down=false;
 for(local i=0;i<250 && !(g.area=="underground" && g.state=="playing");i+=1) simulateFixed(g,FIXED_DT);
 requireSelfTest(g.area=="underground" && g.state=="playing" && g.levelCoins.len()>0 && g.world==3 && g.player.big==(power>0),"3-1 underground initialization");
 requireSelfTest(g.cameraX==1024 && g.areaWidth==80 && g.sidePipeX==77,"3-1 underground preserves ROM entrance page four");
 local coin=g.levelCoins[0];g.player.x=coin.x;g.player.y=coin.y-(power>0?4:2);updateLevelCoins(g);updateLevelCoins(g);
 requireSelfTest(g.coins==9 && g.score==12500,"bonus coin awards once");
 g.player.x=g.sidePipeX*16-28;g.player.y=208-g.player.height;g.player.grounded=true;g.player.facing=1;g.input.right=true;
 for(local i=0;i<80 && g.state=="playing";i+=1) simulateFixed(g,FIXED_DT);
 requireSelfTest(g.state=="pipeSide","bonus exit is reachable by walking");g.input.right=false;
 for(local i=0;i<350 && !(g.area=="main" && g.state=="playing");i+=1) simulateFixed(g,FIXED_DT);
 requireSelfTest(g.area=="main" && g.state=="playing" && g.player.x==4*256+56 && g.areaWidth==214 && g.coins==9 && g.score==12500 && g.player.big==(power>0) && g.player.fire==(power==2) && getTile(g,16,9)==TILE_EMPTY && !("world31Main" in g),"3-1 return page four and persistent terrain/progress");
 local sky=createGame();startLevel(sky,3,1);sky.goombas=[];sky.plants=[];sky.areaReloadTarget="sky";sky.areaReloadFrames=0;sky.state="areaReload";
 for(local i=0;i<400 && !(sky.area=="sky" && sky.state=="playing");i+=1) simulateFixed(sky,FIXED_DT);
 requireSelfTest(sky.area=="sky" && sky.state=="playing" && sky.areaWidth==102,"cloud entrance releases control");
 local tailCoins=0;foreach(coin in sky.levelCoins) if(coin.y==176 && coin.x>=85*16 && coin.x<=87*16) tailCoins+=1;
 requireSelfTest(tailCoins==3,"complete sky tail retains the original three coins");
 beginWorld21SkyReturn(sky);
 for(local i=0;i<200 && !(sky.area=="main" && sky.state=="playing");i+=1) simulateFixed(sky,FIXED_DT);
 requireSelfTest(sky.area=="main" && sky.state=="playing" && sky.player.x==10*256+40 && !("world31Main" in sky),"cloud return page ten");
}
print("WORLD31_BRANCHES_OK\n");
