"""Offline World 6-1 fixture; game runtime never reads or writes emulator RAM."""


def build_world61_origin_lua(checkpoint_page: int = 0) -> str:
    if not 0 <= checkpoint_page <= 13:
        raise ValueError("checkpoint outside World 6-1")
    return f'''
local selected=false
local found=false
local frame=0
emu.addEventCallback(function()
  local ram=emu.memType.nesInternalRam
  if not selected and emu.read(0x0770,ram)==1 and emu.read(0x000e,ram)==8 then
    selected=true
    emu.write(0x075f,5,ram) -- WorldNumber: world 6
    emu.write(0x075c,0,ram) -- LevelNumber: stage 1
    emu.write(0x0760,0,ram) -- AreaNumber: first area
    emu.write(0x0750,0x2e,ram) -- World6Areas[0]
    emu.write(0x0752,0,ram)
    emu.write(0x075b,{checkpoint_page},ram)
    emu.write(0x0757,1,ram)
    emu.write(0x0769,1,ram)
    emu.write(0x0772,0,ram)
  elseif selected and not found and emu.read(0x075f,ram)==5
     and emu.read(0x075c,ram)==0
     and emu.read(0x00e7,ram)==0x5d and emu.read(0x00e8,ram)==0xa9
     and emu.read(0x0770,ram)==1 and emu.read(0x0772,ram)==3
     and emu.read(0x000e,ram)==8 and emu.read(0x0774,ram)==0 then
    found=true
    emu.log("PARITY_ORIGIN frame="..frame.." world=6 level=1")
  end
  frame=frame+1
end,emu.eventType.endFrame)
'''
