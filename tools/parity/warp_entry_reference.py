"""Offline warp destination fixture; game runtime never reads or writes emulator RAM."""
def build_warp_entry_origin_lua(world: int, checkpoint_page: int=0) -> str:
    from extract_warp_entries import POINTERS, streams, read_rom
    # Verified CPU addresses, also checked by the extractor against ROM tables.
    bases={6:0xa95d,7:0xab80,8:0xaa01}
    if world not in bases: raise ValueError('Unsupported entrance')
    base=bases[world]
    if not 0<=checkpoint_page<=15: raise ValueError('checkpoint outside warp destination')
    return f'''
local selected=false
local found=false
local frame=0
emu.addEventCallback(function()
  local ram=emu.memType.nesInternalRam
  if not selected and emu.read(0x0770,ram)==1 and emu.read(0x000e,ram)==8 then
    selected=true
    emu.write(0x075f,{world-1},ram) -- WorldNumber: world 4
    emu.write(0x075c,0,ram) -- LevelNumber: stage 1
    emu.write(0x0760,0,ram) -- AreaNumber: first area
    emu.write(0x0750,{POINTERS[world]},ram) -- World5Areas[0]
    emu.write(0x0752,0,ram)
    emu.write(0x075b,{checkpoint_page},ram)
    emu.write(0x0757,1,ram)
    emu.write(0x0769,1,ram)
    emu.write(0x0772,0,ram)
  elseif selected and not found and emu.read(0x075f,ram)=={world-1}
     and emu.read(0x075c,ram)==0
     -- The destination pointer can already select a bonus link at checkpoints.
     -- Match the active selected area object-data base instead.
     and emu.read(0x00e7,ram)=={base & 255} and emu.read(0x00e8,ram)=={base >> 8}
     and emu.read(0x0770,ram)==1 and emu.read(0x0772,ram)==3
     and emu.read(0x000e,ram)==8 and emu.read(0x0774,ram)==0 then
    found=true
    emu.log("PARITY_ORIGIN frame="..frame.." world={world} level=1")
  end
  frame=frame+1
end,emu.eventType.endFrame)
'''
