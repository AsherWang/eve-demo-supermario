// Actual original route: no teleport, invulnerability, terrain or enemy patches.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
dofile("tests/fixtures/hammer_bros_contact.nut");
local g=createGame();startLevel(g,3,1);initializeWorld31Parity(g);
g.player.parityOriginFriction=true;parityInitialize(g);
for(local f=0;f<HAMMER_BROS_CONTACT_MASKS.len();f+=1) {
    parityApplyMask(g,HAMMER_BROS_CONTACT_MASKS[f]);
    if(f==0) g.nesFrameCounter=(g.nesFrameCounter+1)&255;
    else simulateFixed(g,FIXED_DT);
    g.input.jumpQueued=false;g.input.fireQueued=false;g.input.resetQueued=false;
    requireSelfTest(g.player.dead==(f==1198),"original first contact/death frame "+f);
    if(f in HAMMER_BROS_CONTACT_CHECKS) {
        local expected=HAMMER_BROS_CONTACT_CHECKS[f],actor=null;
        foreach(e in g.goombas) if(e.alive && e.awake && e.slot==1) actor=e;
        requireSelfTest(actor!=null,"slot 1 present "+f);
        local origin=actor.y-(actor.kind=="goomba"?10:0);
        local actual=[floor(actor.x).tointeger(),floor((actor.x-floor(actor.x))*256).tointeger(),
            origin,actor.nesYSpeed,actor.nesYMoveForce,actor.nesYDummy];
        for(local i=0;i<actual.len();i+=1)
            requireSelfTest(actual[i]==expected[i],"slot reuse RAM frame "+f+" register "+i);
    }
}
requireSelfTest(g.player.x==2967 && g.player.y==109 && g.player.nesXSpeed==0 &&
    g.player.nesYSpeed==-4,"original lethal overlap position and velocity");
print("HAMMER_BROS_CONTACT_OK frames=1199 death=1198\n");
