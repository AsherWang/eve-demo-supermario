// Diagnostic input authoring policy. Reads runtime; never writes game state.
local routeStep=0,jumpFrames=0,jumped=false,lastStep=-1,policyFrames=0,vinePhase=0,warpDrop=false;
local steps=[
    {x=1059,row=9,col=66,kind="reveal"},
    {x=1081,kind="walk"},
    {x=1059,y=128,kind="land"},
    {x=1043,row=8,col=65,kind="reveal"},
    {x=1081,kind="walk"},
    {x=1059,y=128,kind="land"},
    {x=1043,y=112,kind="land"},
    {x=1027,row=7,col=64,kind="reveal",launchY=112},
    {x=1081,kind="walk"},
    {x=1059,y=128,kind="land"},
    {x=1043,y=112,kind="land"},
    {x=1027,y=96,kind="land"},
    {x=1027,kind="vine"}
];
function steerWorld42Input(p,target) {
    local d=target-p.x,v=p.nesXSpeed/16.0;
    if(abs(d)<2 && abs(v)<0.25) return 0;
    if(d*v>0 && abs(d)<v*v/0.148+1) return v>0?64:128;
    return d>0?128:64;
}
function world42RouteControl(g) {
    if(g.state!="playing") return 0;
    if(g.stage=="vineWarp") {
        if(!g.world42.warpActive) return -1;
        local target=808,p=g.player;
        if(!warpDrop) {if(p.y>=144) warpDrop=true;else return steerWorld42Input(p,971);}
        local mask=steerWorld42Input(p,target);
        if(p.grounded && p.x>target+10 && !g.input.jumpDown) {jumpFrames=30;}
        if(jumpFrames>0) {jumpFrames-=1;mask=mask|1;}
        return abs(p.x-target)<4 && p.grounded && p.y<=144?32:mask;
    }
    if(g.stage!="underground") return -1;
    local p=g.player;policyFrames+=1;
    if(policyFrames%120==0) print("TILES "+routeStep+" "+p.x+" "+p.y+" "+getTile(g,64,7)+" "+TILE_USED+"\n");
    if("vineClimbing" in p && p.vineClimbing) return 16;
    if(g.world42.vines.len()>0) {
        if(vinePhase==0) {
            if(p.grounded && p.x>=1079) {vinePhase=1;jumpFrames=0;return 0;}
            return steerWorld42Input(p,1081);
        }
        if(vinePhase==1) {
            if(p.grounded && p.y<=128) {vinePhase=2;return 0;}
            if(p.grounded && !g.input.jumpDown) jumpFrames=35;
            local mask=steerWorld42Input(p,1064);
            if(jumpFrames>0) {jumpFrames-=1;mask=mask|1;}
            return mask;
        }
        if(vinePhase==2) {
            if(abs(p.x-1067)<2 && abs(p.nesXSpeed)<4) {vinePhase=3;jumpFrames=35;return 0;}
            return steerWorld42Input(p,1067);
        }
        if(vinePhase==3) {
            if(p.y<=76) vinePhase=4;
            if(p.grounded && g.input.jumpDown) return 0;
            return 1;
        }
        if(vinePhase==4) {
            local mask=steerWorld42Input(p,1031)|1;
            if(p.grounded && p.y<=64) {vinePhase=5;return 0;}
            return mask;
        }
        return steerWorld42Input(p,1031)|16|(p.grounded && !g.input.jumpDown?1:0);
    }

    if(routeStep>=steps.len()) return 16;
    local step=steps[routeStep],mask=steerWorld42Input(p,step.x);
    if(routeStep!=lastStep) {print("POLICY "+routeStep+" "+p.x+" "+p.y+"\n");lastStep=routeStep;}
    if(jumpFrames>0) {jumpFrames-=1;return mask|1;}
    if(jumped) {
        if(!p.grounded) return mask;
        jumped=false;
        if(step.kind=="land" && p.y<=step.y && abs(p.x-step.x)<10) {
            routeStep+=1;return 0;
        }
    }
    if(step.kind=="land") {
        if(p.grounded && !g.input.jumpDown) {jumpFrames=35;jumped=true;return mask|1;}
        return mask;
    }
    if(step.kind=="reveal" && getTile(g,step.col,step.row)==TILE_USED) {routeStep+=1;return 0;}
    if(step.kind=="reveal" && "launchY" in step && p.grounded && p.y<=step.launchY && !g.input.jumpDown) {jumpFrames=35;jumped=true;return mask|1;}
    if(abs(p.x-step.x)>=2 || abs(p.nesXSpeed)>3) return mask;
    if(step.kind=="walk" || (step.kind=="reveal" && getTile(g,step.col,step.row)==TILE_USED)) {
        routeStep+=1;return 0;
    }
    if(p.grounded && !g.input.jumpDown) {jumpFrames=35;jumped=true;return 1;}
    return 0;
}
