// Stage entry definitions. Loaders own their existing area builders; mutable
// tiles/entities stay in the game state, never in this shared registry.
LEVEL_DATA <- [
    {world=5,stage=2,checkpointPage=6,load=function(g) {startWorld52(g);}},
    {world=5,stage=3,checkpointPage=4,load=function(g) {startWorld53(g);}},
    {world=5,stage=4,checkpointPage=0,load=function(g) {startWorld54(g);}},
    {world=6,stage=1,checkpointPage=6,load=function(g) {startWorld61(g);}},
    {world=6,stage=2,checkpointPage=6,load=function(g) {startWorld62(g);}},
    {world=6,stage=3,checkpointPage=6,load=function(g) {startWorld63(g);}},
    {world=6,stage=4,checkpointPage=0,load=function(g) {startWorld64(g);}},
    {world=7,stage=1,checkpointPage=6,load=function(g) {startWorld71(g);}},
    {world=7,stage=4,checkpointPage=0,load=function(g) {startWorld74(g);}},
    {world=7,stage=2,checkpointPage=5,load=function(g) {startWorld72(g);}},
    {world=7,stage=3,checkpointPage=7,load=function(g) {startWorld73(g);}},
    {world=8,stage=1,checkpointPage=0,load=function(g) {startWorld81(g);}},
    {world=8,stage=2,checkpointPage=0,load=function(g) {startWorld82(g);}},
    {world=8,stage=3,checkpointPage=0,load=function(g) {startWorld83(g);}},
    {world=8,stage=4,checkpointPage=0,load=function(g) {startWorld84(g);}},

    {world=1, stage=1, load=function(g) {
        if(isPrimaryHardMode(g)) buildLevel(g);
        resetPlayerForArea(g,40,176);
        g.soundEvents.append("resume_music");
    }},
    {world=1, stage=2, load=function(g) {startWorld12Strict(g);}},
    {world=1, stage=3, load=function(g) {startWorld13(g);}},
    {world=1, stage=4, load=function(g) {startWorld14(g);}},
    {world=2, stage=1, load=function(g) {startWorld21(g);}},
    {world=2, stage=2, load=function(g) {startWorld22(g);}},
    {world=2, stage=3, load=function(g) {startWorld23(g);}},
    {world=2, stage=4, load=function(g) {startWorld24(g);}},
    {world=3, stage=1, checkpointPage=6, load=function(g) {startWorld31(g);}},
    {world=3, stage=2, checkpointPage=6, load=function(g) {startWorld32(g);}},
    {world=3, stage=3, checkpointPage=4, load=function(g) {startWorld33(g);}},
    {world=3, stage=4, checkpointPage=0, load=function(g) {startWorld34(g);}},
    {world=4, stage=1, checkpointPage=6, load=function(g) {startWorld41(g);}},
    {world=4, stage=2, checkpointPage=6, load=function(g) {startWorld42(g);}},
    {world=4, stage=3, checkpointPage=4, load=function(g) {startWorld43(g);}},
    {world=4, stage=4, checkpointPage=0, load=function(g) {startWorld44(g);}},
    {world=5, stage=1, checkpointPage=6, load=function(g) {startWorld51(g);}}
];

function getLevelData(world, stage) {
    foreach(definition in LEVEL_DATA)
        if(definition.world==world && definition.stage==stage) return definition;
    throw "Unsupported world/stage";
}
