// World 4-2 data/interface foundation. No strict acceptance is claimed here.
dofile("scripts/generated/world42_data.nut");

function isWorld42(g) {return g.world==4 && g.level==2;}

function world42AreaDescriptor(stage) {
    local descriptors={
        intro={pointer=0x29,firstPage=0,width=24,
            area=ROM_WORLD_4_2_INTRO_AREA,enemies=ROM_WORLD_4_2_INTRO_ENEMIES},
        underground={pointer=0x41,firstPage=0,width=240,
            area=ROM_WORLD_4_2_UNDERGROUND_AREA,enemies=ROM_WORLD_4_2_UNDERGROUND_ENEMIES},
        bonus={pointer=0x42,firstPage=8,width=32,
            area=ROM_WORLD_4_2_BONUS_AREA,enemies=ROM_WORLD_4_2_BONUS_ENEMIES},
        vineWarp={pointer=0x2f,firstPage=0,width=80,
            area=ROM_WORLD_4_2_VINE_WARP_AREA,enemies=ROM_WORLD_4_2_VINE_WARP_ENEMIES},
        exit={pointer=0x25,firstPage=11,width=48,
            area=ROM_WORLD_4_2_EXIT_AREA,enemies=ROM_WORLD_4_2_EXIT_ENEMIES}
    };
    if(!(stage in descriptors)) throw "Unknown World 4-2 area";
    return descriptors[stage];
}

function world42EnemyStream(stage) {
    local descriptor=world42AreaDescriptor(stage),data=descriptor.enemies;
    local records=[],page=0,selected=false,cursor=0;
    while(cursor<data.len() && data[cursor]!=0xff) {
        local a=data[cursor],b=data[cursor+1],row=a&15;
        if((b&128)!=0 && !selected) {page+=1;selected=true;}
        if(row==15 && !selected) {page=b&63;selected=true;cursor+=2;continue;}
        local record={column=page*16+(a>>4),row=row,offset=cursor};
        if(row==14) {
            record.kind <- "areaLink";record.pointer <- b&127;
            record.world <- (data[cursor+2]>>5)+1;
            record.entryPage <- data[cursor+2]&31;cursor+=3;
        } else {
            record.kind <- "enemy";record.id <- b&63;
            record.hardOnly <- (b&64)!=0;cursor+=2;
        }
        records.append(record);selected=false;
    }
    return records;
}

function world42BranchMatrix() {
    return [
        {name="main",from="intro",via="underground",to="exit",destinationWorld=4,destinationStage=3},
        {name="coin-room",from="underground",column=84,row=10,to="bonus",entryPage=8,
            returnArea="underground",returnPage=8},
        {name="vine",from="underground",column=64,row=5,to="vineWarp",entryPage=0},
        {name="warp-5",from="underground",column=214,row=10,destinationWorld=5,destinationStage=1},
        {name="warp-8",from="vineWarp",column=50,row=10,destinationWorld=8,destinationStage=1},
        {name="warp-7",from="vineWarp",column=54,row=10,destinationWorld=7,destinationStage=1},
        {name="warp-6",from="vineWarp",column=58,row=10,destinationWorld=6,destinationStage=1}
    ];
}

// Integration must supply actual destination loaders; a selected warp is not
// an accepted completed route and must never silently load a different world.
function world42DestinationAvailable(world,stage) {
    foreach(definition in LEVEL_DATA)
        if(definition.world==world && definition.stage==stage) return true;
    return false;
}
