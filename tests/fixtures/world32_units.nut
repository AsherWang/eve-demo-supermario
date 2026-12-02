// Explicit unit fixtures: direct hits/deaths/position setup are NOT movies.
local g=createGame();startLevel(g,3,2);
requireSelfTest(isWorld32(g) && usesGroundObjectRuntime(g) && groundObjectState(g)==g.world32,
    "integrated ground capability must resolve this course's own state");
requireSelfTest(g.time==300 && g.flagX==3344 && g.castleX==3408,"ROM timer and goal");
requireSelfTest(g.areaWidth==223 && g.enterablePipes.len()==0,"complete map and no bonus entrance");
requireSelfTest(getTile(g,60,6)==TILE_POWERUP_BLOCK,"original powerup block");
requireSelfTest(getTile(g,77,5)==TILE_BRICK_STAR,"original star block");
requireSelfTest(getTile(g,77,9)==TILE_BRICK_COIN,"original multi coin block");
requireSelfTest(g.goombas.len()>20,"original enemy groups must expand");
local origin=createGame();startLevel(origin,3,2);initializeWorld32Parity(origin);
requireSelfTest(origin.goombas[0].awake && origin.goombas[0].slot==0 &&
    origin.goombas[0].x==271 && origin.goombas[0].y==184,
    "reference first-control slot 0 must match ROM (271,184)");
foreach(speed in [-KOOPA_WALK_SPEED,KOOPA_WALK_SPEED,-3.0*NES_FRAME_RATE,3.0*NES_FRAME_RATE]) {
 local shell=makeEnemyAt(100,12,"koopa");shell.vx=speed;
 if(abs(speed)>KOOPA_WALK_SPEED) {shell.state="shellMoving";stopKoopaShell(shell);}
 else enterKoopaShell(shell);
 requireSelfTest(shell.vx==0 && shell.world32ShellXSpeed==floor(speed/NES_FRAME_RATE*16),
    "stopped shell retains ROM speed register independently of zero movement");
}
requireSelfTest(g.levelCoins.len()==7 && getTile(g,55,9)==TILE_EMPTY && getTile(g,169,6)==TILE_EMPTY,"seven original coins must not become solid terrain");
foreach(phase in [0,1,7,20]) {
 g.intervalTimerControl=phase;
 requireSelfTest(world32CourseClearDelay(g)==106+phase,"settlement waits on shared interval phase");
}
hitBlock(g,60,6);
requireSelfTest(getTile(g,60,6)==TILE_USED && g.powerups.len()==1 && g.powerups[0].kind=="mushroom","small powerup reveal");
local star=createGame();startLevel(star,3,2);hitBlock(star,77,5);
requireSelfTest(star.powerups.len()==1 && star.powerups[0].kind=="star","star reveal");
local coin=createGame();startLevel(coin,3,2);hitBlock(coin,77,9);
requireSelfTest(coin.coins==1 && getTile(coin,77,9)==TILE_BRICK_COIN,"multi coin first hit retains brick");
local other=createGame();startLevel(other,3,2);
requireSelfTest(getTile(other,60,6)==TILE_POWERUP_BLOCK && getTile(other,77,5)==TILE_BRICK_STAR,"fresh game cannot inherit modified terrain");
foreach(camera in [1535.0,1536.0,2800.0]) {
 local dead=createGame();startLevel(dead,3,2);dead.cameraX=camera;
 dead.state="deathReload";dead.deathReloadFrames=0;
 for(local f=0;f<250 && dead.state!="playing";f+=1) simulateFixed(dead,FIXED_DT);
 requireSelfTest(dead.world==3 && dead.level==2 && dead.state=="playing" && dead.lives==2,"death reload remains in 3-2");
 local page=camera>=1536?6:0;
 requireSelfTest(dead.checkpointPage==page && dead.player.x==page*256+40,"screen-left checkpoint boundary");
 requireSelfTest(dead.time==300 || dead.time==301,"respawn uses 300-second course");
 foreach(e in dead.goombas) if(e.alive) {
  local trigger=e.groupIndex>=0?e.groupCommandX:e.x;
  requireSelfTest(trigger>=page*256+255,"checkpoint must skip enemies behind initial right edge");
 }
}
print("WORLD32_UNITS_PASSED\n");
