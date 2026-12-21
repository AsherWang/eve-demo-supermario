// World 7-2 water runtime; shares the ROM 0x29 intro, 0x01 water area, and
// 0x25 surface exit with World 2-2, with SecondaryHardMode=1 and WorldNumber=6.
function startWorld72(g) {
    loadWorld22Assets();
    startWorld12(g,"intro");
    g.world=7;g.romBackgroundCollision=false;
    initializeWorld22Transition(g);
    if("nesRandom" in g) g.world22Transition.random=g.nesRandom;
}

function initializeWorld72Parity(g) {
    startLevel(g,7,2);
    // Reference origin is the first completed automatic entrance-control pass.
    // Only origin registers are seeded; subsequent tasks use the source rules.
    g.intervalTimerControl=3;
    updateWorld22Transition(g);
    updatePlayerAnimationState(g);preparePlayerPresentation(g);
    g.world22Transition.random=[145,90,120,204,61,165,222];
}

function finishWorld72NextStageLoad(g,frameCounter) {
    g.state="world12Intro";g.stageLoadFrames=167;
    g.nesFrameCounter=(frameCounter+255)&255;
    g.time=0;g.displayTime=0;
    g.world22Transition.hudTimeReady=false;
    g.player.displayVisible <- false;g.player.preparedVisible <- true;
}
