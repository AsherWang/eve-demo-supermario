"""Offline World 8-2 fixture; game runtime never reads or writes emulator RAM."""


def build_world82_origin_lua(checkpoint_page: int = 0) -> str:
    if not 0 <= checkpoint_page <= 14:
        raise ValueError("checkpoint outside World 8-2")
    return f'''
local selected=false
local found=false
local frame=0
emu.addEventCallback(function()
  local ram=emu.memType.nesInternalRam
  if not selected and emu.read(0x0770,ram)==1 and emu.read(0x000e,ram)==8 then
    selected=true
    emu.write(0x075f,7,ram) -- WorldNumber: world 8
    emu.write(0x075c,1,ram) -- LevelNumber: stage 2
    emu.write(0x0760,1,ram) -- AreaNumber: second area
    emu.write(0x0750,0x32,ram) -- World8Areas[1]
    emu.write(0x0752,0,ram)
    emu.write(0x075b,{checkpoint_page},ram)
    emu.write(0x0751,{checkpoint_page},ram)
    emu.write(0x0757,1,ram)
    emu.write(0x0769,1,ram)
    emu.write(0x0772,0,ram)
  elseif selected and not found and emu.read(0x075f,ram)==7
     and emu.read(0x075c,ram)==1
     and emu.read(0x00e7,ram)==0x07 and emu.read(0x00e8,ram)==0xab
     and emu.read(0x0770,ram)==1 and emu.read(0x0772,ram)==3
     and emu.read(0x000e,ram)==8 and emu.read(0x0774,ram)==0 then
    found=true
    emu.log("PARITY_ORIGIN frame="..frame.." world=8 level=2")
  end
  frame=frame+1
end,emu.eventType.endFrame)
'''
