// ROM pipe-entry metatiles are distinct from ordinary identical-looking rims.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
foreach(world in [2,3]) {
 local g=createGame();startLevel(g,world,1);g.goombas=[];g.plants=[];
 local d=groundObjectState(g).descriptor;
 requireSelfTest(d.bonusPipeColumn==(world==3?38:103) && d.bonusPipeRow==9,
  "ground level descriptor must select the original enterable pipe");
 // A mistaken descriptor must not turn an ordinary pipe into an entrance.
 if(world==3) {d.bonusPipeColumn=32;d.bonusPipeRow=10;}
 else {
  for(local x=0;x<d.metatiles.len();x+=1) {
   local found=false;
   for(local y=0;y<d.metatiles[x].len();y+=1) if(d.metatiles[x][y]==0x12) {
    d.bonusPipeColumn=x;d.bonusPipeRow=y+2;found=true;break;
   }
   if(found) break;
  }
 }
 g.player.x=d.bonusPipeColumn*16+10.0;g.player.y=d.bonusPipeRow*16-g.player.height;
 g.player.grounded=true;g.input.down=true;
 requireSelfTest(!tryWorld21BonusPipe(g) && g.state=="playing","ordinary pipe rim must reject entry");
 d.bonusPipeColumn=world==3?38:103;d.bonusPipeRow=9;
 g.player.x=d.bonusPipeColumn*16+10.0;g.player.y=144-g.player.height;
 requireSelfTest(tryWorld21BonusPipe(g) && g.state=="pipeDown","ROM entrance rims must accept centered Down");
}
print("GROUND_PIPE_RIMS_OK\n");
