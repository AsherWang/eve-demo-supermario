// Controller-only beam search for World 7-2 (0x29 intro -> 0x01 water -> 0x25 exit -> 7-3 + 40f).
// Branch copies are planning states only; exported movies replay continuously from normal entrance.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path) {return path;};loadAssets();loadWorld13Assets();loadWorld14Assets();loadWorld21Assets();loadWorld22Assets();loadWorld23Assets();loadWorld24Assets();loadWorld73Assets();PARITY_MOVIE_ENABLED=false;

function world72SearchCopy(v,seen) {
    local t=typeof v;
    if(t!="table" && t!="array") return v;
    if(v in seen) return seen[v];
    local out=t=="array"?clone v:{};seen[v]<-out;
    if(t=="array") foreach(i,a in v) {
        if(typeof a=="table" || typeof a=="array") out[i]=world72SearchCopy(a,seen);
    } else foreach(k,a in v) {
        if(k=="tiles" || k=="world12BaseTiles" || k=="world12Metatiles" ||
           k=="frenzyCommands" || k=="spawns" || k=="whirlpools" ||
           k=="world73Metatiles" || k=="world73Blocks" ||
           k=="goombas" || k=="platforms" || k=="enterablePipes") out[k]<-a;
        else out[k]<-world72SearchCopy(a,seen);
    }
    return out;
}

function stepOne(h, masks, mask) {
    masks.append(mask);
    parityApplyMask(h, mask);
    simulateFixed(h, FIXED_DT);
    h.input.jumpQueued=false;h.input.fireQueued=false;h.input.resetQueued=false;
}

local g=createGame();initializeWorld72Parity(g);parityInitialize(g);
local startMasks=[0];
// Advance through 0x29 intro auto-walk + 0x01 water drop with 0 input until water control starts.
while(!(g.state=="playing" && g.area=="water") && startMasks.len()<500) {
    stepOne(g, startMasks, 0);
}
print("WATER_CONTROL_START frame="+startMasks.len()+" x="+g.player.x+" y="+g.player.y+"\n");

// Phase 1: Beam search through 0x01 water to side-pipe exit at x=189*16=3024 (mouth y=112..144).
local frontier=[{g=g,masks=startMasks,value=0.0}], best=0.0, lastImprove=0;
local exitNode=null;

for(local depth=0;depth<700 && exitNode==null;depth+=1) {
    local next=[],seen={};
    local stepLen=8;
    foreach(node in frontier) {
        // Water actions:
        // 0: coast/sink, 1: swim tap, 128: right sink, 129: right + 1 tap, 385: right + 2 taps
        local actions=[128,129,385,1,0];
        foreach(act in actions) {
            local h=world72SearchCopy(node.g,{}),masks=clone node.masks;
            local dead=false;
            for(local s=0;s<stepLen;s+=1) {
                local input=0;
                if(h.state=="playing" && h.area=="water") {
                    if(act==385) input=(s==0 || s==4)?129:128;
                    else if(act==129) input=(s==0)?129:128;
                    else if(act==1) input=(s==0)?1:0;
                    else input=act;
                }
                stepOne(h, masks, input);
                if(h.player.dead || h.lives!=3) {dead=true;break;}
                if(h.world22Transition.phase=="exitPipe") break;
            }
            if(dead || h.player.y>228.0) continue;
            if(h.world22Transition.phase=="exitPipe") {
                // Auto-advance through exit pipe load + rise onto 0x25 page 11 surface!
                for(local t=0;t<400 && !(h.area=="main" && h.state=="playing");t+=1)
                    stepOne(h, masks, 0);
                if(h.area=="main" && h.state=="playing" && !h.player.dead && h.lives==3) {
                    print("REACHED_SURFACE frame="+masks.len()+" x="+h.player.x+" y="+h.player.y+"\n");
                    exitNode={g=h,masks=masks};
                    break;
                }
                continue;
            }
            local p=h.player;
            local key=floor(p.x/8)+":"+floor(p.y/8)+":"+p.grounded+":"+floor(p.nesYSpeed)+":"+floor(p.nesXSpeed/4);
            if(key in seen) continue;seen[key]<-true;
            // Prefer moving right, staying in mid-water away from ceiling/pit, and lining up with exit pipe near x=3024.
            local value=p.x;
            if(p.x>=2960.0) value+=150.0-fabs(p.y-128.0)*2.0+(p.grounded && p.y>=112 && p.y<=128?80.0:0.0);
            else {
                // Penalize being too low near whirlpools or too high near ceiling
                if(p.y>180.0) value-=(p.y-180.0)*1.5;
                if(p.y<40.0) value-=(40.0-p.y)*0.8;
            }
            next.append({g=h,masks=masks,value=value,bx=floor(p.x/40).tointeger()*4+floor(p.y/56).tointeger()});
            if(p.x>best+1.0) {best=p.x;lastImprove=depth;}
        }
        if(exitNode!=null) break;
    }
    if(exitNode!=null) break;
    next.sort(function(a,b) {return a.value>b.value?-1:a.value<b.value?1:0;});
    local pruned=[],buckets={};
    foreach(item in next) {
        local bk=item.bx;
        local cnt=(bk in buckets)?buckets[bk]:0;
        if(cnt>=5) continue;
        buckets[bk] <- cnt+1;
        pruned.append(item);
        if(pruned.len()>=28) break;
    }
    frontier=pruned;
    if(depth%20==0) print("WATER depth="+depth+" best="+best+" nodes="+frontier.len()+"\n");
    if(frontier.len()==0 || depth-lastImprove>90) break;
}

if(exitNode==null) throw "Water search failed; best="+best;

// Phase 2: Beam search on 0x25 page 11 surface to flagpole -> castle -> 7-3 + 40 controlled right frames!
frontier=[{g=exitNode.g,masks=exitNode.masks,value=exitNode.g.player.x}];
best=exitNode.g.player.x;lastImprove=0;

for(local depth=0;depth<180;depth+=1) {
    local next=[],seen={};
    local stepLen=4;
    foreach(node in frontier) {
        local actions=[130,131,387,128,129,0];
        foreach(rawMask in actions) {
            local h=world72SearchCopy(node.g,{}),masks=clone node.masks;
            local rejump=(rawMask>=256);
            local mask=rawMask&255;
            local dead=false;
            for(local s=0;s<stepLen;s+=1) {
                local input=h.state=="playing"?((rejump && s==0)?(mask&254):mask):0;
                stepOne(h, masks, input);
                if(h.player.dead || h.lives!=3) {dead=true;break;}
                if(h.state=="flagSlide") break;
            }
            if(dead || h.player.y>224.0) continue;
            if(h.state=="flagSlide" || h.state=="endLevel" || h.state=="levelComplete") {
                for(local tail=0;tail<1500 && !(h.world==7 && h.level==3 && h.state=="playing");tail+=1) {
                    stepOne(h, masks, 0);
                }
                if(h.world==7 && h.level==3 && h.state=="playing") {
                    local x73=h.player.x;
                    for(local m=0;m<40;m+=1) stepOne(h, masks, 128);
                    if(!h.player.dead && h.lives==3 && h.world==7 && h.level==3 && h.state=="playing" && h.player.x>x73) {
                        print("WORLD72_SEARCH_SUCCESS frames="+masks.len()+" x="+h.player.x+" x73_start="+x73+" world="+h.world+" level="+h.level+"\n");
                        print("MASKS [");foreach(i,m in masks) {if(i) print(",");print(m);}print("]\n");
                        return;
                    }
                }
            }
            local p=h.player;
            local key=floor(p.x/6)+":"+floor(p.y/8)+":"+p.grounded+":"+floor(p.nesYSpeed)+":"+floor(p.nesXSpeed/6)+":"+h.input.jumpDown;
            if(key in seen) continue;seen[key]<-true;
            local value=p.x+(p.grounded?15.0:0.0)+p.nesXSpeed*0.5-0.25*p.y;
            next.append({g=h,masks=masks,value=value,bx=floor(p.x/32).tointeger()*4+floor(p.y/64).tointeger()});
            if(p.x>best+1.0) {best=p.x;lastImprove=depth;}
        }
    }
    next.sort(function(a,b) {return a.value>b.value?-1:a.value<b.value?1:0;});
    local pruned=[],buckets={};
    foreach(item in next) {
        local bk=item.bx;
        local cnt=(bk in buckets)?buckets[bk]:0;
        if(cnt>=12) continue;
        buckets[bk] <- cnt+1;
        pruned.append(item);
        if(pruned.len()>=64) break;
    }
    frontier=pruned;
    if(depth%10==0) print("SURFACE depth="+depth+" best="+best+" nodes="+frontier.len()+"\n");
    if(frontier.len()==0 || depth-lastImprove>50) break;
}
throw "Surface search failed; best="+best;
