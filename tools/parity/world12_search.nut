// Controller-only beam search for all 5 World 1-2 routes:
//   main: intro -> underground -> side-pipe col=166 -> exit -> flagpole -> 1-3 + 40f
//   coin-room: intro -> underground -> down-pipe col=103 -> bonus -> return page 7 -> exit -> 1-3 + 40f
//   warp-4: intro -> underground -> roof -> warp pipe col=178 -> 4-1 + 40f
//   warp-3: intro -> underground -> roof -> warp pipe col=182 -> 3-1 + 40f
//   warp-2: intro -> underground -> roof -> warp pipe col=186 -> 2-1 + 40f
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");
loadTexture=function(path) {return path;};
loadAssets();loadWorld13Assets();loadWorld14Assets();loadWorld21Assets();loadWorld23Assets();loadWorld24Assets();loadWorld42Assets();
PARITY_MOVIE_ENABLED=false;

function world12Copy(v,seen) {
    local t=typeof v;
    if(t!="table" && t!="array") return v;
    if(v in seen) return seen[v];
    local out=t=="array"?clone v:{};seen[v]<-out;
    if(t=="array") {
        if(v.len()>0 && (typeof v[0]=="table" || typeof v[0]=="array")) {
            foreach(i,a in v) if(typeof a=="table" || typeof a=="array") out[i]=world12Copy(a,seen);
        }
    } else foreach(k,a in v) {
        if(k=="descriptor" || k=="baseTiles" || k=="world12BaseTiles" || k=="world12Metatiles" ||
           k=="metatiles" || k=="blocks" || k=="enterablePipes") out[k]<-a;
        else if(k=="tiles") out[k]<-clone a;
        else out[k]<-world12Copy(a,seen);
    }
    return out;
}

function stepOne(h,masks,mask) {
    masks.append(mask);
    parityApplyMask(h,mask);
    simulateFixed(h,FIXED_DT);
    h.input.jumpQueued=false;h.input.fireQueued=false;h.input.resetQueued=false;
}

function advanceAuto(h,masks,condFn,maxFrames=1600) {
    for(local i=0;i<maxFrames;i+=1) {
        if(condFn(h)) return true;
        stepOne(h,masks,0);
        if(h.player.dead || h.lives!=3) return false;
    }
    return condFn(h);
}

function finishExitTo13(h,masks) {
    // From surface exit (0x25 page 11), beam search to flagpole -> 1-3 + 40f right.
    local frontier=[{g=h,masks=masks,value=h.player.x}];
    for(local depth=0;depth<160;depth+=1) {
        local next=[],seen={};
        foreach(node in frontier) {
            foreach(rawMask in [130,131,387,128,129,0]) {
                local s=world12Copy(node.g,{}),sm=clone node.masks;
                local rejump=(rawMask>=256),mask=rawMask&255,dead=false;
                for(local k=0;k<4;k+=1) {
                    local inp=s.state=="playing"?((rejump && k==0)?(mask&254):mask):0;
                    stepOne(s,sm,inp);
                    if(s.player.dead || s.lives!=3) {dead=true;break;}
                    if(s.state=="flagSlide") break;
                }
                if(dead || s.player.y>224.0) continue;
                if(s.state=="flagSlide" || s.state=="endLevel" || s.state=="levelComplete") {
                    if(advanceAuto(s,sm,function(x){return x.world==1 && x.level==3 && x.state=="playing";},1600)) {
                        local x13=s.player.x;
                        for(local m=0;m<40;m+=1) stepOne(s,sm,128);
                        if(!s.player.dead && s.lives==3 && s.world==1 && s.level==3 && s.state=="playing" && s.player.x>x13)
                            return {g=s,masks=sm};
                    }
                    continue;
                }
                local p=s.player;
                local key=floor(p.x/6)+":"+floor(p.y/8)+":"+p.grounded+":"+floor(p.nesYSpeed)+":"+floor(p.nesXSpeed/6)+":"+s.input.jumpDown;
                if(key in seen) continue;seen[key]<-true;
                next.append({g=s,masks=sm,value=p.x+(p.grounded?15.0:0.0)+p.nesXSpeed*0.5-0.25*p.y,bx=floor(p.x/32).tointeger()});
            }
        }
        next.sort(function(a,b){return a.value>b.value?-1:a.value<b.value?1:0;});
        local pruned=[],buckets={};
        foreach(item in next) {
            local cnt=(item.bx in buckets)?buckets[item.bx]:0;
            if(cnt>=6) continue;buckets[item.bx]<-cnt+1;
            pruned.append(item);if(pruned.len()>=24) break;
        }
        frontier=pruned;
        if(frontier.len()==0) break;
    }
    return null;
}

function searchUnderground(startNode,goalFn,scoreFn,actions,stepLen=6,maxDepth=400,beamWidth=32) {
    local frontier=[{g=startNode.g,masks=startNode.masks,value=0.0}];
    local best=-1e9,lastImprove=0;
    for(local depth=0;depth<maxDepth;depth+=1) {
        local next=[],seen={};
        foreach(node in frontier) {
            foreach(rawMask in actions) {
                local s=world12Copy(node.g,{}),sm=clone node.masks;
                local rejump=(rawMask>=256),mask=rawMask&255,dead=false,hit=false;
                for(local k=0;k<stepLen;k+=1) {
                    local inp=s.state=="playing"?((rejump && k==0)?(mask&254):mask):0;
                    stepOne(s,sm,inp);
                    if(s.player.dead || s.lives!=3) {dead=true;break;}
                    if(goalFn(s)) {hit=true;break;}
                }
                if(dead || s.player.y>228.0) continue;
                if(hit) return {g=s,masks=sm};
                local p=s.player;
                local key=floor(p.x/6)+":"+floor(p.y/8)+":"+p.grounded+":"+floor(p.nesYSpeed)+":"+floor(p.nesXSpeed/6)+":"+s.input.jumpDown+":"+s.stage;
                if(key in seen) continue;seen[key]<-true;
                local val=scoreFn(s);
                next.append({g=s,masks=sm,value=val,bx=floor(p.x/32).tointeger()*4+floor(p.y/64).tointeger()});
                if(val>best+1.0) {best=val;lastImprove=depth;}
            }
        }
        next.sort(function(a,b){return a.value>b.value?-1:a.value<b.value?1:0;});
        local pruned=[],buckets={};
        foreach(item in next) {
            local cnt=(item.bx in buckets)?buckets[item.bx]:0;
            if(cnt>=5) continue;buckets[item.bx]<-cnt+1;
            pruned.append(item);if(pruned.len()>=beamWidth) break;
        }
        frontier=pruned;
        if(depth%40==0) print("  depth="+depth+" best="+best+" nodes="+frontier.len()+"\n");
        if(frontier.len()==0 || depth-lastImprove>90) break;
    }
    return null;
}

function emitRoute(name,masks) {
    print("ROUTE_SUCCESS "+name+" frames="+masks.len()+"\n");
    print("MASKS_"+name+" [");
    foreach(i,m in masks) {if(i) print(",");print(m);}
    print("]\n");
}

local g0=createGame();initializeWorld12StrictParity(g0);parityInitialize(g0);
local baseMasks=[0];
if(!advanceAuto(g0,baseMasks,function(x){return x.state=="playing" && x.stage=="underground";},400))
    throw "Failed to reach underground control";
print("UNDERGROUND_START frame="+baseMasks.len()+" x="+g0.player.x+" y="+g0.player.y+"\n");
local ugStart={g=g0,masks=baseMasks};

// 1. MAIN ROUTE: underground -> side-pipe col=166 -> exit -> flagpole -> 1-3 + 40f
print("=== Searching MAIN ===\n");
local mainSide=searchUnderground(ugStart,
    function(s){return s.state=="world12Pipe" && s.world12Target=="exit";},
    function(s){
        local p=s.player,v=p.x+(p.grounded?12.0:0.0)+p.nesXSpeed*0.4;
        if(p.x>=800.0 && p.x<1220.0) v+=(p.y>=160.0?120.0:-150.0);
        if(p.x>=2480.0) v+=(p.y>=120.0?80.0:-120.0);
        return v;
    },
    [130,131,387,128,129,0,64],8,350,24);
if(mainSide==null) throw "MAIN side pipe search failed";
if(!advanceAuto(mainSide.g,mainSide.masks,function(x){return x.state=="playing" && x.stage=="exit";},400))
    throw "MAIN exit rise failed";
local mainDone=finishExitTo13(mainSide.g,mainSide.masks);
if(mainDone==null) throw "MAIN flagpole search failed";
emitRoute("main",mainDone.masks);

// 2. COIN ROOM ROUTE: underground -> col=103 down-pipe -> bonus -> return page 7 -> exit -> 1-3 + 40f
print("=== Searching COIN-ROOM ===\n");
local coinPipe=searchUnderground(ugStart,
    function(s){return s.state=="world12Pipe" && s.world12Target=="bonus";},
    function(s){
        local p=s.player,v=p.x+(p.grounded?12.0:0.0);
        if(p.x>=800.0 && p.x<1220.0) v+=(p.y>=160.0?120.0:-150.0);
        if(p.x>=1600.0 && p.x<=1690.0) v+=200.0-fabs(p.x-1656.0)*3.0+(p.grounded && p.y+p.height==160.0?120.0:0.0);
        if(p.x>1690.0) v-= (p.x-1690.0)*5.0;
        return v;
    },
    [130,131,387,128,129,32,64,0],8,260,24);
if(coinPipe==null) throw "COIN-ROOM down-pipe search failed";
if(!advanceAuto(coinPipe.g,coinPipe.masks,function(x){return x.state=="playing" && x.stage=="bonus";},300))
    throw "COIN-ROOM bonus load failed";
print("BONUS_START frame="+coinPipe.masks.len()+" x="+coinPipe.g.player.x+" y="+coinPipe.g.player.y+"\n");
local coinReturn=searchUnderground(coinPipe,
    function(s){return s.state=="world12Pipe" && s.world12Target=="return";},
    function(s){return s.player.x+(s.player.grounded?10.0:0.0);},
    [130,131,387,128,129,0],6,200,24);
if(coinReturn==null) throw "COIN-ROOM return pipe search failed";
if(!advanceAuto(coinReturn.g,coinReturn.masks,function(x){return x.state=="playing" && x.stage=="underground";},400))
    throw "COIN-ROOM return rise failed";
print("BONUS_RETURN frame="+coinReturn.masks.len()+" x="+coinReturn.g.player.x+" y="+coinReturn.g.player.y+"\n");
local coinSide=searchUnderground(coinReturn,
    function(s){return s.state=="world12Pipe" && s.world12Target=="exit";},
    function(s){
        local p=s.player,v=p.x+(p.grounded?12.0:0.0)+p.nesXSpeed*0.4;
        if(p.x>=2480.0) v+=(p.y>=120.0?80.0:-120.0);
        return v;
    },
    [130,131,387,128,129,0,64],8,260,24);
if(coinSide==null) throw "COIN-ROOM exit side-pipe search failed";
if(!advanceAuto(coinSide.g,coinSide.masks,function(x){return x.state=="playing" && x.stage=="exit";},400))
    throw "COIN-ROOM exit rise failed";
local coinDone=finishExitTo13(coinSide.g,coinSide.masks);
if(coinDone==null) throw "COIN-ROOM flagpole search failed";
emitRoute("coin-room",coinDone.masks);

// 3. WARP ZONE PREFIX: underground -> roof over col=166 -> warpActive in Warp Zone!
print("=== Searching ROOF ===\n");
local onRoof=searchUnderground(ugStart,
    function(s){return s.stage=="underground" && s.player.x>=2832.0 && s.player.y<=32.0;},
    function(s){
        local p=s.player,v=p.x+(p.grounded?10.0:0.0);
        if(p.x>=800.0 && p.x<1220.0) v+=(p.y>=160.0?120.0:-150.0);
        if(p.x>=2440.0 && p.x<2600.0) {
            if(p.y<=32.0) v+=600.0;
            else v+=(208.0-p.y)*3.0;
        }
        if(p.x>=2600.0) v+=(p.y<=32.0?900.0:-300.0);
        return v;
    },
    [130,131,387,128,129,1,64,0],8,320,24);
if(onRoof==null) throw "ROOF search failed";
print("ROOF_REACHED frame="+onRoof.masks.len()+" x="+onRoof.g.player.x+" y="+onRoof.g.player.y+"\n");

print("=== Searching WARP-DROP ===\n");
local warpZone=searchUnderground(onRoof,
    function(s){return s.stage=="underground" && s.world42.warpActive && s.player.y>=112.0 && s.player.grounded;},
    function(s){
        local p=s.player;
        if(p.y<=48.0) return 200.0-fabs(p.x-2996.0)*2.0;
        return 600.0+p.y*2.0+(s.world42.warpActive?400.0:0.0)-(p.x>3012.0?(p.x-3012.0)*10.0:0.0);
    },
    [128,64,0],4,120,20);
if(warpZone==null) throw "WARP-DROP search failed";
print("WARP_ZONE_REACHED frame="+warpZone.masks.len()+" x="+warpZone.g.player.x+" y="+warpZone.g.player.y+" warpActive="+warpZone.g.world42.warpActive+"\n");

foreach(spec in [{name="warp-2",col=186,world=2},{name="warp-3",col=182,world=3},{name="warp-4",col=178,world=4}]) {
    print("=== Searching "+spec.name+" ===\n");
    local tx=spec.col*16.0+8.0;
    local entered=searchUnderground(warpZone,
        function(s){return s.state=="world12Pipe" && s.world12Target=="warp" && s.warpWorld==spec.world;},
        function(s){
            local p=s.player;
            local dist=fabs(p.x-tx);
            return 500.0-dist*3.0+(p.grounded && p.y+p.height==160.0?150.0:0.0);
        },
        [128,129,385,64,65,321,66,67,323,32,0],4,180,28);
    if(entered==null) throw spec.name+" pipe entry failed";
    if(!advanceAuto(entered.g,entered.masks,function(x){return x.world==spec.world && x.level==1 && x.state=="playing";},600))
        throw spec.name+" destination load failed";
    local xDest=entered.g.player.x;
    for(local m=0;m<40;m+=1) stepOne(entered.g,entered.masks,128);
    if(entered.g.player.dead || entered.g.lives!=3 || entered.g.world!=spec.world || entered.g.level!=1 || entered.g.state!="playing" || entered.g.player.x<=xDest)
        throw spec.name+" 40-frame tail failed";
    emitRoute(spec.name,entered.masks);
}
print("WORLD12_ALL_SEARCH_OK\n");
