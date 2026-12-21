// PPU sprite evaluation for the runtime's native 8x8 OAM cells. Transparent
// cells still occupy one of the eight sprite slots on each visible scanline.
// Other actor renderers retain their existing paths; this is not a PPU core.
oamCollecting <- false;
oamMasking <- false;
oamBase <- 0;
oamEntries <- {};
oamLineMasks <- {};
if (!("oamTexturePaths" in getroottable())) oamTexturePaths <- {};
if (!("oamMaskedTextures" in getroottable())) oamMaskedTextures <- {};

function world21ShuffledOamOffset(g,baseOffset) {
    local phase=usesGroundObjectRuntime(g)?
        ("displayOamPhase" in groundObjectState(g)?groundObjectState(g).displayOamPhase:0):
        ("world11DisplayOamPhase" in g?g.world11DisplayOamPhase:0);
    local amounts=[0,0x58,0xa0];
    local offset=baseOffset+amounts[phase];
    return offset>=256?(offset+0x28)&255:offset;
}

function world21OamOffset(g,slot) {
    return world21ShuffledOamOffset(g,0x30+slot*24);
}

if (!("oamOcclusionCache" in getroottable())) oamOcclusionCache <- {};
function occludedOamTexture(texture,cover,dx,dy,leftMask=255,rightMask=255) {
    if(cover!=null && (dx>=16 || dx<=-16 || dy>=8 || dy<=-16)) cover=null;
    if(cover==null && leftMask==255 && rightMask==255) return texture;
    if(!(texture in oamOcclusionCache)) oamOcclusionCache[texture] <- {};
    local cache=oamOcclusionCache[texture];
    local key=(cover==null?"none":oamTexturePaths[cover])+":"+dx+":"+dy+
        ":"+leftMask+":"+rightMask;
    if(key in cache) return cache[key];
    // Image resources are cached; clone before changing a variant's alpha.
    local pixels=eve.Image().newImageDataFromFile(oamTexturePaths[texture])["clone"]();
    local mask=cover==null?null:eve.Image().newImageDataFromFile(oamTexturePaths[cover]);
    for(local y=0;y<pixels.getHeight();y+=1)
        for(local x=0;x<pixels.getWidth();x+=1) {
            local cx=x-dx,cy=y-dy;
            local hidden=((x<8?leftMask:rightMask)&(1<<y))==0;
            if(mask!=null && cx>=0 && cy>=0 && cx<mask.getWidth() &&
               cy<mask.getHeight() && mask.getPixelA(cx,cy)>0) hidden=true;
            if(hidden) pixels.setPixel(x,y,0.0,0.0,0.0,0.0);
        }
    local clipped=gfx.newTexture(pixels,false,false);
    gfx.setTextureSampler(clipped,"nearest","none",1.0,0.0);
    cache[key] <- clipped;
    return clipped;
}

function evaluateOamScanlines(entries) {
    local keys=[],counts=array(240,0),masks={};
    foreach(key,entry in entries) keys.append(key);
    keys.sort();
    foreach(key in keys) {
        local mask=0;
        for(local row=0;row<8;row+=1) {
            local y=entries[key].y+row;
            // The viewport already clips these pixels. Retain their texels
            // rather than creating an unnecessary partially empty GPU texture.
            if(y<0 || y>=240) {mask=mask | (1<<row);continue;}
            if(counts[y]<8) mask=mask | (1<<row);
            counts[y]+=1;
        }
        masks[key] <- mask;
    }
    return masks;
}

function maskedOamCell(texture,mask) {
    if(mask==255) return texture;
    if(mask==0) return null;
    if(!(texture in oamMaskedTextures)) oamMaskedTextures[texture] <- {};
    local variants=oamMaskedTextures[texture];
    if(mask in variants) return variants[mask];
    // The public SDK has no texture-region draw call. Create and cache only
    // the rare clipped 8x8 variants, preserving the checked-in source pixels.
    // Image resources are cached; clone before changing a variant's alpha.
    local pixels=eve.Image().newImageDataFromFile(oamTexturePaths[texture])["clone"]();
    for(local row=0;row<8;row+=1) if((mask & (1<<row))==0)
        for(local x=0;x<8;x+=1) pixels.setPixel(x,row,0.0,0.0,0.0,0.0);
    local clipped=gfx.newTexture(pixels,false,false);
    gfx.setTextureSampler(clipped,"nearest","none",1.0,0.0);
    variants[mask] <- clipped;
    return clipped;
}

if (!("oamPriorityTextures" in getroottable())) oamPriorityTextures <- {};
// PPU sprite selection precedes background priority. An opaque lower-index
// sprite blocks later sprites even when that first sprite is behind a pipe.
function priorityMaskedOamCell(texture,key,x,y) {
    local mask=key in oamLineMasks?oamLineMasks[key]:255;
    if(mask==0) return null;
    local keys=[];
    foreach(other,entry in oamEntries)
        if(other<key && "texture" in entry && entry.x<x+8 && entry.x+8>x &&
           entry.y<y+8 && entry.y+8>y) keys.append(other);
    if(keys.len()==0) return maskedOamCell(texture,mask);
    keys.sort();
    local covers=[],variant=""+mask;
    foreach(other in keys) {
        local entry=oamEntries[other];
        local rows=other in oamLineMasks?oamLineMasks[other]:255;
        if(rows==0) continue;
        local dx=entry.x-x,dy=entry.y-y;
        covers.append({pixels=eve.Image().newImageDataFromFile(oamTexturePaths[entry.texture]),
            dx=dx,dy=dy,rows=rows});
        variant+=":"+oamTexturePaths[entry.texture]+":"+dx+":"+dy+":"+rows;
    }
    if(covers.len()==0) return maskedOamCell(texture,mask);
    if(!(texture in oamPriorityTextures)) oamPriorityTextures[texture] <- {};
    local cache=oamPriorityTextures[texture];
    if(variant in cache) return cache[variant];
    local pixels=eve.Image().newImageDataFromFile(oamTexturePaths[texture])["clone"]();
    for(local row=0;row<8;row+=1) for(local column=0;column<8;column+=1) {
        local hidden=(mask&(1<<row))==0;
        foreach(cover in covers) {
            local cx=column-cover.dx,cy=row-cover.dy;
            if(cx>=0 && cx<8 && cy>=0 && cy<8 && (cover.rows&(1<<cy))!=0 &&
               cover.pixels.getPixelA(cx,cy)>0) {hidden=true;break;}
        }
        if(hidden) pixels.setPixel(column,row,0.0,0.0,0.0,0.0);
    }
    local clipped=gfx.newTexture(pixels,false,false);
    gfx.setTextureSampler(clipped,"nearest","none",1.0,0.0);
    cache[variant] <- clipped;
    return clipped;
}

function runOamScanlineSelfTest() {
    local entries={};
    for(local i=0;i<9;i+=1) entries[i*4] <- {y=10};
    local masks=evaluateOamScanlines(entries);
    requireSelfTest(masks[28]==255 && masks[32]==0,
        "the ninth OAM cell must be hidden even if preceding tiles are transparent");
    entries[32].y=14;masks=evaluateOamScanlines(entries);
    requireSelfTest(masks[32]==0xf0,
        "sprite overflow must mask individual scanlines, not the entire 8x8 cell");
    entries={};entries[0x80] <- {y=238};entries[0x04] <- {y=238};
    masks=evaluateOamScanlines(entries);
    requireSelfTest(masks[4]==255 && masks[0x80]==255,
        "viewport clipping must not be mistaken for sprite overflow");
}
