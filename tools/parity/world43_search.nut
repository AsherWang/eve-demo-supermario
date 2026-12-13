// Controller route search. Branch copies are planning states only; exported movies
// always replay continuously from startWorld43 with no state injection.
eve_init <- function() {};eve_update <- function(dt) {};eve_render <- function() {};eve_quit <- function() {};
dofile("main.nut");loadTexture=function(path) {return path;};loadAssets();PARITY_MOVIE_ENABLED=false;
loadWorld43Assets();
function world43SearchCopy(v,seen) {
    local t=typeof v;
    if(t!="table" && t!="array") return v;
    if(v in seen) return seen[v];
    local out=t=="array"?clone v:{};seen[v]<-out;
    if(t=="array") foreach(i,a in v) {
        if(typeof a=="table" || typeof a=="array") out[i]=world43SearchCopy(a,seen);
    } else foreach(k,a in v) {
        if(k=="world13Metatiles" || k=="world13Blocks" || k=="world13BaseTiles") out[k]<-a;
        else out[k]<-world43SearchCopy(a,seen);
    }
    return out;
}
local g=createGame();startLevel(g,4,3);parityInitialize(g);
parityApplyMask(g,0);simulateFixed(g,FIXED_DT);
local frontier=[{g=g,masks=[0],value=0.0}],best=0.0;
for(local depth=0;depth<260;depth+=1) {
    local next=[],seen={};
    foreach(node in frontier) foreach(mask in [130,131,2,3,66,67]) {
        local h=world43SearchCopy(node.g,{}),masks=clone node.masks;
        for(local step=0;step<8;step+=1) {
            local input=h.state=="playing"?mask:0;
            masks.append(input);parityApplyMask(h,input);simulateFixed(h,FIXED_DT);
            h.input.jumpQueued=false;h.input.fireQueued=false;h.input.resetQueued=false;
            if(h.player.dead || h.lives!=3) break;
        }
        if(h.player.dead || h.lives!=3 || h.player.y>240) continue;
        if(h.state!="playing") {
            for(local tail=0;tail<1200 && h.state!="levelComplete";tail+=1) {
                masks.append(0);parityApplyMask(h,0);simulateFixed(h,FIXED_DT);
                h.input.jumpQueued=false;h.input.fireQueued=false;h.input.resetQueued=false;
            }
            if(h.state=="levelComplete") {
                print("WORLD43_SEARCH_SUCCESS depth="+depth+" frames="+masks.len()+" x="+h.player.x+"\n");
                print("MASKS [");foreach(i,m in masks) {if(i) print(",");print(m);}print("]\n");return;
            }
        }
        local p=h.player;
        local key=floor(p.x/8)+":"+floor(p.y/8)+":"+p.grounded+":"+p.nesYSpeed+":"+floor(p.nesXSpeed/8)+":"+h.input.jumpDown;
        if(key in seen) continue;seen[key]<-true;
        local value=p.x-0.1*fabs(p.y-100.0);
        next.append({g=h,masks=masks,value=value});
        if(p.x>best) best=p.x;
    }
    next.sort(function(a,b) {return a.value>b.value?-1:a.value<b.value?1:0;});
    if(next.len()>72) next.resize(72);
    frontier=next;
    if(depth%10==0) print("SEARCH depth="+depth+" best="+best+" nodes="+frontier.len()+"\n");
    if(frontier.len()==0) break;
}
throw "No successful route; best="+best;
