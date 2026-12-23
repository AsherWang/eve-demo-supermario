// Shared ID2 drawing for warp entrances and World 4-2. Original OAM cells,
// including the shell-specific +2 / upside-down +1 origin adjustments.
dofile("scripts/generated/warp_entry_beetle_oam.nut");

function isBuzzyBeetle(e) {
    return ("buzzyBeetle" in e && e.buzzyBeetle) || ("beetle" in e && e.beetle);
}

function buzzyBeetlePoseKey(rawState,direction,frame,interval=0,stopped=0) {
    local state=rawState&31;
    if(state>=2) return state==4?"shell":"flipped";
    local phase=interval<5 && !(rawState&0xa0) && stopped==0 && (frame&8)==0?1:0;
    return "walk-"+direction+"-"+phase;
}

function buzzyBeetleOamRows(rawState,direction,frame,interval=0,stopped=0,x=64,y=80) {
    local pose=ROM_BEETLE_POSES[buzzyBeetlePoseKey(rawState,direction,frame,interval,stopped)],rows=[];
    foreach(cell in pose.cells)
        rows.append([(y+pose.yOffset+cell[0])&255,cell[1],cell[2],(x+cell[3])&255]);
    return rows;
}

function loadBuzzyBeetleAssets() {
    if("buzzyBeetle" in assets) return;
    local result={ground={},underground={}};
    foreach(name,pose in ROM_BEETLE_POSES) foreach(area,source in pose.textures) {
        local texture=loadTexture(source.path),cells=[];
        foreach(path in source.cells) cells.append(loadTexture(path));
        oamTextureCells[texture] <- {columns=2,rows=3,cells=cells};
        result[area][name] <- texture;
    }
    assets.buzzyBeetle <- result;
}

function buzzyBeetleDisplayPose(e) {
    if(e.displayState=="shell" || e.displayState=="shellMoving") return "shell";
    if(e.displayState=="flipped") return "flipped";
    return "walk-"+(e.displayFacing>0?1:2)+"-"+e.displayGfxFrame;
}

function drawBuzzyBeetle(g,e) {
    local visible=usesGroundObjectRuntime(g)?e.displayGraphicsVisible:(e.awake || e.displayGraphicsVisible);
    if(!visible || (!e.alive && e.erasedDisplayFrames<=0)) return;
    loadBuzzyBeetleAssets();
    local pose=buzzyBeetleDisplayPose(e);
    if(!usesGroundObjectRuntime(g) && !(g.world==1 && g.level==1) &&
       e.displayState!="shell" && e.displayState!="shellMoving" && e.displayState!="flipped") {
        local frame=((g.nesFrameCounter&8)==0)?1:0;
        pose="walk-"+(e.displayFacing>0?1:2)+"-"+frame;
    }
    local data=ROM_BEETLE_POSES[pose];
    local area=g.area=="underground"?"underground":"ground";
    local slot=e.slot>=0?e.slot:(e.erasedSlot>=0?e.erasedSlot:0);
    oamBase=world21OamOffset(g,slot);
    // Host shell bounds shorten by ten pixels; recover the invariant ROM
    // origin from the same buffered height, then apply the ROM GFX increment.
    local x=floor(e.displayX)-visualCameraX(g);
    local y=floor(e.displayY+e.displayHeight-24.0)+data.yOffset+1;
    screenOamTexture(assets.buzzyBeetle[area][pose],x,y,16,24,x);
}
