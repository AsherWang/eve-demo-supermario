"""Offline World 5-3 fixture; game runtime never reads or writes emulator RAM."""
def build_world53_origin_lua(checkpoint_page: int=0) -> str:
    if not 0<=checkpoint_page<=9: raise ValueError('checkpoint outside World 5-3')
    return f'''
local selected=false
local found=false
local frame=0
emu.addEventCallback(function()
  local ram=emu.memType.nesInternalRam
  if not selected and emu.read(0x0770,ram)==1 and emu.read(0x000e,ram)==8 then
    selected=true
    emu.write(0x075f,4,ram) -- WorldNumber: world 5
    emu.write(0x075c,2,ram) -- LevelNumber: stage 3
    emu.write(0x0760,2,ram) -- AreaNumber: tree area
    emu.write(0x0750,0x26,ram) -- World5Areas[2]
    emu.write(0x0752,0,ram)
    emu.write(0x075b,{checkpoint_page},ram)
    emu.write(0x0757,1,ram)
    emu.write(0x0769,1,ram)
    emu.write(0x0772,0,ram)
  elseif selected and not found and emu.read(0x075f,ram)==4
     and emu.read(0x075c,ram)==2
     -- The destination pointer can already select a bonus link at checkpoints.
     -- Match the active L_GroundArea7 object-data base instead.
     and emu.read(0x00e7,ram)==0xf5 and emu.read(0x00e8,ram)==0xa6
     and emu.read(0x0770,ram)==1 and emu.read(0x0772,ram)==3
     and emu.read(0x000e,ram)==8 and emu.read(0x0774,ram)==0 then
    found=true
    emu.log("PARITY_ORIGIN frame="..frame.." world=5 level=3")
  end
  frame=frame+1
end,emu.eventType.endFrame)
'''


