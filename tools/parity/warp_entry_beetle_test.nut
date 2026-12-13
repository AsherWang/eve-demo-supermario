eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
dofile("tests/fixtures/warp_entry_beetle_oam.nut");
local count=0;
foreach(vector in ROM_BEETLE_OAM_FIXTURES) {
    local a=vector[0],expected=vector[1],actual=buzzyBeetleOamRows(a[0],a[1],a[2],a[3],a[4]);
    for(local row=0;row<6;row+=1) for(local field=0;field<4;field+=1)
        requireSelfTest(actual[row][field]==expected[row][field],
            "original beetle OAM vector="+count+" cell="+row+" field="+field);
    count+=1;
}
loadBuzzyBeetleAssets();
local calls=[];
screenOamTexture=function(texture,x,y,w,h,clipX=null,lowerRowCarry=0,hiddenRows=0) {
    calls.append([texture,x,y,w,h,clipX]);
};
foreach(area in ["main","underground"]) {
    local g=createGame();g.area=area;g.cameraX=0;g.displayCameraX=0;
    local e=makeEnemyAt(64,0,"koopa");e.beetle <- true;e.y=80;e.awake=true;e.slot=0;e.displayGraphicsVisible=true;
    e.displayX=64;e.displayY=80;e.displayHeight=24;e.displayFacing=-1;e.displayGfxFrame=0;e.displayState="walking";
    requireSelfTest(isBuzzyBeetle(e) && isWarpEntryBeetle(e),"both callers recognize World 4-2 marker");
    drawBuzzyBeetle(g,e);local call=calls.top();
    requireSelfTest(call[1]==64 && call[2]==81,"walking uses buffered original origin + PPU scanline");
    requireSelfTest(call[0].find(area=="underground"?"assets/world42/beetle-0-left":"assets/warp_entries/81/beetle-left-0")!=null,
        "reuse existing walking textures with the area's actual palette");
    enterKoopaShell(e);e.displayState=e.state;e.displayY=e.y;e.displayHeight=e.height;
    drawBuzzyBeetle(g,e);call=calls.top();
    requireSelfTest(call[2]==83 && call[0].find("shell")!=null,"shell retains canonical origin and both ROM Y increments");
    kickKoopaShell(g,e);e.displayState=e.state;drawBuzzyBeetle(g,e);
    requireSelfTest(calls.top()[2]==83 && e.state=="shellMoving","kicked shell keeps right-side-up OAM");
    stopKoopaShell(e);reviveKoopa(e,0);e.displayState=e.state;e.displayY=e.y;e.displayHeight=e.height;
    drawBuzzyBeetle(g,e);requireSelfTest(calls.top()[2]==81 && e.height==24,"revival restores walking origin");
    launchDefeatedEnemy(g,e);e.displayState=e.state;e.displayY=e.y;e.displayHeight=e.height;
    drawBuzzyBeetle(g,e);call=calls.top();
    requireSelfTest(call[2]==80 && call[0].find("flipped")!=null,"flipped origin includes defeat -2 then GFX +1 and PPU +1");
}
foreach(marker in ["beetle","buzzyBeetle"]) {
    local g=createGame();g.tiles=array(TILE_STRIDE*LEVEL_HEIGHT,TILE_EMPTY);g.goombas=[];
    local e=makeEnemyAt(128,0,"koopa");e[marker] <- true;e.y=80;e.awake=true;e.slot=0;g.goombas.append(e);
    local fireball={x=128.0,y=88.0,width=8.0,height=8.0,vx=0.0,vy=0.0,nesYSpeed=0,
        nesYMoveForce=0,nesYDummy=0,bouncing=false,active=true,exploding=false,explosionFrames=0};
    g.fireballs=[fireball];local score=g.score;updateFireballs(g,FIXED_DT);
    requireSelfTest(fireball.exploding && fireball.explosionFrames==6 && e.alive && e.state=="walking" && g.score==score,
        "fireball collision must explode without killing beetle or awarding points");
}
print("WARP_BEETLE_OAM_OK vectors="+count+" draw-states=10 fire-immunity=2\n");
