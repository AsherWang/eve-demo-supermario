// Controller route search. Branch copies are planning states only; exported movies
// always replay continuously from startWorld53 with no state injection.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path) {return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
loadWorld53Assets();
function world53SearchCopy(v,seen) {
    local t=typeof v;
    if(t!="table" && t!="array") return v;
    if(v in seen) return seen[v];
    local out=t=="array"?clone v:{};seen[v]<-out;
    if(t=="array") foreach(i,a in v) {
        if(typeof a=="table" || typeof a=="array") out[i]=world53SearchCopy(a,seen);
    } else foreach(k,a in v) {
        if(k=="world13Metatiles" || k=="world13Blocks" || k=="world13BaseTiles") out[k]<-a;
        else out[k]<-world53SearchCopy(a,seen);
    }
    return out;
}
local g=createGame();startLevel(g,5,3);parityInitialize(g);
// Match the observation-only normal entrance used by parityAdvanceOneFrame.
parityApplyMask(g,0);g.player.parityOriginFriction=true;
g.nesFrameCounter=(g.nesFrameCounter+1)&255;
local needPower=("WORLD53_SEARCH_POWERUP" in getroottable()) && WORLD53_SEARCH_POWERUP;
local needCoins=("WORLD53_SEARCH_ALL_COINS" in getroottable()) && WORLD53_SEARCH_ALL_COINS;
local frontier=[{g=g,masks=[0],value=0.0,collected=false}],best=0.0;
for(local depth=0;depth<(needCoins?480:260);depth+=1) {
    local next=[],seen={};
    foreach(node in frontier) foreach(mask in (needCoins?[130,131,2,3,66,67,128,129,64,65,0,1]:[130,131,2,3,66,67])) {
        local h=world53SearchCopy(node.g,{}),masks=clone node.masks;
        local collected=node.collected;
        for(local step=0;step<8;step+=1) {
            local input=h.state=="playing"?mask:0;
            masks.append(input);parityApplyMask(h,input);simulateFixed(h,FIXED_DT);
            h.input.jumpQueued=false;h.input.fireQueued=false;h.input.resetQueued=false;
            if(h.player.big) collected=true;
            if(h.player.dead || h.lives!=3) break;
        }
        if(h.player.dead || h.lives!=3 || h.player.y>240 || (needPower && collected && !h.player.big)) continue;
        local remainingCoins=0,coinKey="",nextCoin=null;
        foreach(c in h.levelCoins) {
            coinKey+=c.active?"1":"0";
            if(c.active) {remainingCoins+=1;if(nextCoin==null) nextCoin=c;}
        }
        if((h.state=="flagSlide" || h.state=="endLevel" || h.state=="levelComplete") && (!needPower || collected) && (!needCoins || remainingCoins==0)) {
            for(local tail=0;tail<1200 && h.state!="levelComplete";tail+=1) {
                masks.append(0);parityApplyMask(h,0);simulateFixed(h,FIXED_DT);
                h.input.jumpQueued=false;h.input.fireQueued=false;h.input.resetQueued=false;
            }
            if(h.state=="levelComplete") {
                print("WORLD53_SEARCH_SUCCESS depth="+depth+" frames="+masks.len()+" x="+h.player.x+"\n");
                print("MASKS [");foreach(i,m in masks) {if(i) print(",");print(m);}print("]\n");return;
            }
        }
        local p=h.player;
        local key=floor(p.x/8)+":"+floor(p.y/8)+":"+p.grounded+":"+p.nesYSpeed+":"+floor(p.nesXSpeed/8)+":"+h.input.jumpDown+":"+collected+":"+getTile(h,59,10)+(needCoins?":"+coinKey:"");
        if(key in seen) continue;seen[key]<-true;
        local value=p.x-0.1*fabs(p.y-100.0);
        if(needCoins && nextCoin!=null) {
            local targetY=nextCoin.y-(p.big?8:16);
            value=(h.levelCoins.len()-remainingCoins)*1000 + nextCoin.x - fabs(p.x-nextCoin.x)
                - (p.x>nextCoin.x-96?fabs(p.y-targetY)*0.8:0);
        }
        if(needPower && (!needCoins || (nextCoin!=null && nextCoin.x>=944 && !collected))) {
            if(collected) value+=2500;
            else if(getTile(h,59,10)!=TILE_POWERUP_BLOCK) {
                value=1200-fabs(p.x-956)*0.5-fabs(p.y-192)*0.25;
                foreach(item in h.powerups) if(item.active)
                    value=1200-fabs(p.x-item.x)-fabs(p.y-item.y)*0.6;
            } else if(p.x>876) value=1000-fabs(p.x-944)-fabs(p.y-192)*0.5;
        }
        next.append({g=h,masks=masks,value=value,collected=collected});
        if(p.x>best) best=p.x;
    }
    next.sort(function(a,b) {return a.value>b.value?-1:a.value<b.value?1:0;});
    local beam=needCoins?128:72;
    if(next.len()>beam) next.resize(beam);
    frontier=next;
    if(depth%10==0) print("SEARCH depth="+depth+" best="+best+" nodes="+frontier.len()+"\n");
    if(frontier.len()==0) break;
}
throw "No successful route; best="+best;
