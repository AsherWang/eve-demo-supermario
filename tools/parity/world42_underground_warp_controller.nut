// Controller authoring only; no runtime state writes.
local warpPhase=0,jumpFrames=0;
function world42WarpSteer(p,target) {
 local d=target-p.x,v=p.nesXSpeed/16.0;
 if(abs(d)<2 && abs(v)<0.25) return 0;
 if(d*v>0 && abs(d)<v*v/0.148+1) return v>0?64:128;
 return d>0?128:64;
}
function world42RouteControl(g) {
 if(g.state!="playing") return 0;
 if(g.world!=4 || g.level!=2) return 130;
 local p=g.player;
 if(warpPhase==0) {
  if(p.x>=3498) {warpPhase=1;return 0;}
  if(p.x>=2420 && p.x<2480 && p.grounded && !g.input.jumpDown) jumpFrames=32;
  if(jumpFrames>0) {jumpFrames-=1;return 131;}
  return 130;
 }
 if(warpPhase==1) {
  if(p.y>=144) warpPhase=2;
  return world42WarpSteer(p,3520);
 }
 local mask=world42WarpSteer(p,3432);
 if(p.grounded && p.y>144 && !g.input.jumpDown) jumpFrames=30;
 if(jumpFrames>0) {jumpFrames-=1;mask=mask|1;}
 return abs(p.x-3432)<4 && p.grounded && p.y<=144?32:mask;
}
