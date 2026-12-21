// Controller-only beam search for World 1-2 Warp Zone routes (warp-4, warp-3, warp-2).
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

function searchUnderground(startNode,goalFn,scoreFn,actions,stepLen=8,maxDepth=350,beamWidth=24) {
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
                local key=floor(p.x/6)+":"+floor(p.y/8)+":"+p.grounded+":"+floor(p.nesYSpeed)+":"+floor(p.nesXSpeed/6)+":"+s.input.jumpDown+":"+s.world42.warpActive;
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
local ugStart={g=g0,masks=baseMasks};

// Phase A: get onto the roof past col 176 (x >= 2832, y <= 32).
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
print("ROOF_REACHED frame="+onRoof.masks.len()+" x="+onRoof.g.player.x+" y="+onRoof.g.player.y+" cam="+onRoof.g.cameraX+" warpActive="+onRoof.g.world42.warpActive+"\n");

// Phase B: walk right on the roof, drop down the hole at cols 187..189 (x=2992..3039) into the Warp Zone!
print("=== Searching WARP-DROP ===\n");
local warpZone=searchUnderground(onRoof,
    function(s){return s.stage=="underground" && s.world42.warpActive && s.player.y>=112.0 && s.player.grounded;},
    function(s){
        local p=s.player;
        local v=0.0;
        if(p.y<=48.0) {
            // Walk gently toward the hole at x=2996 without overshooting into col 190
            v=200.0-fabs(p.x-2996.0)*2.0;
        } else {
            v=600.0+p.y*2.0+(s.world42.warpActive?400.0:0.0)-(p.x>3012.0?(p.x-3012.0)*10.0:0.0);
        }
        return v;
    },
    [128,64,0],4,120,20);
if(warpZone==null) throw "WARP-DROP search failed";
print("WARP_ZONE_REACHED frame="+warpZone.masks.len()+" x="+warpZone.g.player.x+" y="+warpZone.g.player.y+" big="+warpZone.g.player.big+" cam="+warpZone.g.cameraX+" lock="+warpZone.g.world42.scrollLocked+" warpActive="+warpZone.g.world42.warpActive+" state="+warpZone.g.state+"\n");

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
    print("  "+spec.name+" entered pipe at frame="+entered.masks.len()+"\n");
    if(!advanceAuto(entered.g,entered.masks,function(x){return x.world==spec.world && x.level==1 && x.state=="playing";},600))
        throw spec.name+" destination load failed";
    local xDest=entered.g.player.x;
    for(local m=0;m<40;m+=1) stepOne(entered.g,entered.masks,128);
    if(entered.g.player.dead || entered.g.lives!=3 || entered.g.world!=spec.world || entered.g.level!=1 || entered.g.state!="playing" || entered.g.player.x<=xDest)
        throw spec.name+" 40-frame tail failed";
    emitRoute(spec.name,entered.masks);
}
print("WORLD12_WARP_SEARCH_OK\n");
