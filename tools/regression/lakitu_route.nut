// Normal-entry original movie. This intentional death is diagnostic, not clear evidence.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path) {return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
if(!("LAKITU_ROUTE" in getroottable())) dofile("tests/fixtures/lakitu_opening.nut");
local g=createGame();startLevel(g,4,1);initializeWorld41Parity(g);g.player.parityOriginFriction=true;
local cellMetadata={};
foreach(entry in LAKITU_ROUTE.graphics) foreach(n,cell in entry[1])
    cellMetadata["assets/lakitu/"+entry[0]+"-cell-"+n+".png"] <- cell;
foreach(f,mask in LAKITU_ROUTE.masks) {
    parityApplyMask(g,mask);
    if(f==0) g.nesFrameCounter=(g.nesFrameCounter+1)&255;else simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
    local expected=LAKITU_ROUTE.rows[f];
    foreach(slot,row in expected[0]) {
        local e=lakituSlotActor(g,slot);
        requireSelfTest((e==null)==(row==null),"route actor occupancy frame="+f+" slot="+slot);
        if(e==null) continue;
        local actual=lakituRamRow(e);
        foreach(n,v in actual) requireSelfTest(v==row[n],"route actor frame="+f+" slot="+slot+" field="+n+" actual="+v+" expected="+row[n]);
    }
    local state=[g.lakitu.frenzy,g.lakitu.timer,g.lakitu.reappear];
    foreach(n,v in state) requireSelfTest(v==expected[1][n],"route frenzy frame="+f+" field="+n+" actual="+v+" expected="+expected[1][n]);
    foreach(n,v in g.nesRandom) requireSelfTest(v==expected[2][n],"route RNG frame="+f+" byte="+n);
    local parser=[g.world41.enemyOffset,g.world41.enemyPage,g.world41.enemyPageSelected?1:0];
    foreach(n,v in parser) requireSelfTest(v==expected[3][n],"route parser frame="+f+" field="+n+" actual="+v+" expected="+expected[3][n]);
    requireSelfTest(g.cameraX==expected[4],"route camera frame="+f);
    requireSelfTest(((g.nesFrameCounter+255)&255)==expected[5],"route frame counter "+f);
    requireSelfTest(g.player.dead==(expected[6][4]==11),"route death frame="+f);
    // RAM $0200 is the OAM page just prepared by the engine, not the PPU's
    // currently displayed DMA page. Use the existing presentation queue's
    // prepared values, leaving live state and renderer unchanged.
    local view=clone g;view.world41=clone g.world41;view.displayCameraX=g.cameraX;
    view.world41.displayOamPhase <- "preparedOamPhase" in g.world41?g.world41.preparedOamPhase:0;
    foreach(slot,row in expected[0]) if(row!=null) {
        local e=clone lakituSlotActor(g,slot);
        e.displayX=e.preparedX;e.displayY=e.preparedY;e.displayFacing=e.preparedFacing;
        e.displayState=e.preparedState;e.displayGfxFrame=e.preparedGfxFrame;
        e.displayGraphicsVisible=e.preparedGraphicsVisible;
        oamCollecting=true;oamEntries={};drawLakituEnemy(view,e);oamCollecting=false;
        local reference=expected[7][slot],offset=reference[0],cells=reference[1];
        requireSelfTest(world21OamOffset(view,slot)==offset,"route OAM shuffle "+f+" slot="+slot);
        for(local n=0;n<6;n+=1) {
            local key=(offset+n*4)&255,visible=cells[n*4]<239;
            requireSelfTest((key in oamEntries)==visible,"route OAM visibility "+f+" slot="+slot+" cell="+n);
            if(!visible) continue;
            local actual=oamEntries[key],metadata=cellMetadata[actual.texture];
            requireSelfTest(actual.x==cells[n*4+3] && actual.y==cells[n*4]+1 &&
                metadata[1]==cells[n*4+1] && metadata[2]==cells[n*4+2],
                "route OAM bytes "+f+" slot="+slot+" cell="+n);
        }
    }
}
print("LAKITU_NORMAL_ENTRY_RAM_OK frames="+LAKITU_ROUTE.rows.len()+"\n");
print("LAKITU_NORMAL_ENTRY_OAM_OK frames="+LAKITU_ROUTE.rows.len()+"\n");
