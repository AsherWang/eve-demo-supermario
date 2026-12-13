// Component checks complement, but never replace, strict whole-route captures.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path){return path;};loadAssets();loadWorld42Assets();PARITY_MOVIE_ENABLED=false;
local g=createGame();startWorld42(g);buildWorld42Area(g,"underground");
g.bump.slotYDummies <- [224,112];buildWorld42Area(g,"bonus");
requireSelfTest(g.bump.slotYDummies[0]==0 && g.bump.slotYDummies[1]==0,"Area initialization clears block gravity fractions");
initializeWorld42Transition(g,"return","rise");g.world42Transition.phase="done";g.world42Transition.risePass <- true;
requireSelfTest(!updateWorld42Transition(g) && !g.world42Transition.risePass,"Returning to normal control clears rise sprite priority");
g.state="playing";preparePlayerPresentation(g);preparePlayerPresentation(g);
requireSelfTest(!g.player.displayBehindBackground,"Mario must render in front of terrain after pipe emergence");
g.player.grounded=true;g.player.entranceFalling=false;g.player.nesXSpeed=0;g.player.skidding=false;g.player.crouching=false;g.player.playerAnimCtrl=1;g.player.playerAnimTimer=0;g.player.playerAnimTimerSet=4;
g.state="timeBonus";updatePlayerAnimationState(g,true,true);
requireSelfTest(g.player.animationFrame==1 && g.player.playerAnimCtrl==2 && g.player.playerAnimTimer==4,"Castle collision retains the forced-right walking graphics pass");
print("WORLD42_PRESENTATION_OK\n");
