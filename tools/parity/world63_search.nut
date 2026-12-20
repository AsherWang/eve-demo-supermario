// Controller route search for World 6-3 (main and powerup routes).
// Branch copies are planning states only; exported movies replay continuously
// from startWorld63 with no state injection.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path) {return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
loadWorld63Assets();

function world63SearchCopy(v,seen) {
    local t=typeof v;
    if(t!="table" && t!="array") return v;
    if(v in seen) return seen[v];
    local out=t=="array"?clone v:{};seen[v]<-out;
    if(t=="array") foreach(i,a in v) {
        if(typeof a=="table" || typeof a=="array") out[i]=world63SearchCopy(a,seen);
    } else foreach(k,a in v) {
        if(k=="world13Metatiles" || k=="world13Blocks" || k=="world13BaseTiles") out[k]<-a;
        else out[k]<-world63SearchCopy(a,seen);
    }
    return out;
}

local g=createGame();startLevel(g,6,3);parityInitialize(g);
parityApplyMask(g,0);g.player.parityOriginFriction=true;
g.nesFrameCounter=(g.nesFrameCounter+1)&255;

local needPower=("WORLD63_SEARCH_POWERUP" in getroottable()) && WORLD63_SEARCH_POWERUP;
local frontier=[{g=g,masks=[0],value=0.0,collected=false}],best=0.0,lastImprove=0;

for(local depth=0;depth<700;depth+=1) {
    local next=[],seen={};
    local stepLen=4;
    foreach(node in frontier) {
        local onSpring=world63SpringControl(node.g)>0;
        // Include a "release-A-then-jump" macro (256+mask) so Mario can immediately
        // re-jump off narrow 32px platforms without losing momentum.
        local actions=onSpring?[131,130,3,2,387]:[130,131,387,2,3,66];
        foreach(rawMask in actions) {
            local h=world63SearchCopy(node.g,{}),masks=clone node.masks;
            local collected=node.collected;
            local steps=stepLen;
            local rejump=(rawMask>=256);
            local mask=rawMask&255;
            for(local step=0;step<steps;step+=1) {
                local input=h.state=="playing"?((rejump && step==0)?(mask&254):mask):0;
                masks.append(input);parityApplyMask(h,input);simulateFixed(h,FIXED_DT);
                h.input.jumpQueued=false;h.input.fireQueued=false;h.input.resetQueued=false;
                if(h.player.big) collected=true;
                if(h.player.dead || h.lives!=3) break;
            }
            if(h.player.dead || h.lives!=3 || h.player.y>224 || (needPower && collected && !h.player.big)) continue;
            if((h.state=="flagSlide" || h.state=="endLevel" || h.state=="levelComplete") && (!needPower || collected)) {
                for(local tail=0;tail<1500 && !(h.world==6 && h.level==4 && h.state=="playing");tail+=1) {
                    masks.append(0);parityApplyMask(h,0);simulateFixed(h,FIXED_DT);
                    h.input.jumpQueued=false;h.input.fireQueued=false;h.input.resetQueued=false;
                }
                if(h.world==6 && h.level==4 && h.state=="playing") {
                    for(local m=0;m<40;m+=1) {
                        masks.append(128);parityApplyMask(h,128);simulateFixed(h,FIXED_DT);
                        h.input.jumpQueued=false;h.input.fireQueued=false;h.input.resetQueued=false;
                    }
                    if(!h.player.dead && h.lives==3) {
                        print("WORLD63_SEARCH_SUCCESS depth="+depth+" frames="+masks.len()+" x="+h.player.x+" world="+h.world+" level="+h.level+"\n");
                        print("MASKS [");foreach(i,m in masks) {if(i) print(",");print(m);}print("]\n");
                        return;
                    }
                }
            }
            local p=h.player;
            local spCtrl=world63SpringControl(h);
            local key=floor(p.x/8)+":"+floor(p.y/8)+":"+p.grounded+":"+p.nesYSpeed+":"+floor(p.nesXSpeed/8)+":"+h.input.jumpDown+":"+spCtrl+":"+collected+":"+getTile(h,55,3);
            if(key in seen) continue;seen[key]<-true;
            local value=p.x+(p.grounded?20.0:0.0)+p.nesXSpeed*0.5+(spCtrl>0?60.0:0.0)-(p.y>180 && !p.grounded?90.0:0.0)-0.35*p.y;
            if(needPower) {
                if(collected) value+=2500.0;
                else if(getTile(h,55,3)!=TILE_POWERUP_BLOCK) {
                    value=1500.0-fabs(p.x-880.0)*0.5-fabs(p.y-64.0)*0.5;
                    foreach(item in h.powerups) if(item.active)
                        value=1800.0-fabs(p.x-item.x)-fabs(p.y-item.y)*0.8;
                } else if(p.x>720.0) {
                    value=1200.0-fabs(p.x-880.0)-fabs(p.y-72.0)*1.2+(p.grounded?24.0:0.0);
                }
            }
            next.append({g=h,masks=masks,value=value,collected=collected,bx=floor(p.x/48).tointeger()*4+floor(p.y/64).tointeger()});
            if(p.x>best+1.0) {best=p.x;lastImprove=depth;}
        }
    }
    next.sort(function(a,b) {return a.value>b.value?-1:a.value<b.value?1:0;});
    local pruned=[],buckets={};
    local beam=needPower?120:96;
    local perBucket=16;
    foreach(item in next) {
        local bk=item.bx+(item.collected?1000:0);
        local cnt=(bk in buckets)?buckets[bk]:0;
        if(cnt>=perBucket) continue;
        buckets[bk] <- cnt+1;
        pruned.append(item);
        if(pruned.len()>=beam) break;
    }
    frontier=pruned;
    if(depth%20==0) print("SEARCH depth="+depth+" best="+best+" nodes="+frontier.len()+"\n");
    if(frontier.len()==0 || depth-lastImprove>90) break;
}
throw "No successful route; best="+best;
