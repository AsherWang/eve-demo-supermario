"""Normal World 6-2 origin selection, before the ROM area loader runs."""


def build_world62_origin_lua():
    return build_world62_map_origin_lua(0x23, 0, False)


def build_world62_map_origin_lua(pointer, page=0, cloud=False):
    # Non-main selections are offline map extraction only, never route evidence.
    return f'''local selected=false
local found=false
local frame=0
emu.addEventCallback(function()
 local ram=emu.memType.nesInternalRam
 if not selected and emu.read(0x0770,ram)==1 and emu.read(0x000e,ram)==8 then
  selected=true
  emu.write(0x075f,5,ram)
  emu.write(0x075c,1,ram)
  emu.write(0x0760,1,ram)
  emu.write(0x0750,{pointer},ram)
  emu.write(0x0752,0,ram)
  emu.write(0x075b,{page},ram)
  emu.write(0x0751,{page},ram)
  emu.write(0x0743,{int(cloud)},ram)
  emu.write(0x0757,1,ram)
  emu.write(0x0769,1,ram)
  emu.write(0x0772,0,ram)
 elseif selected and not found and emu.read(0x075f,ram)==5 and emu.read(0x075c,ram)==1
  and emu.read(0x00e7,ram)==0x8c and emu.read(0x00e8,ram)==0xa5
  and emu.read(0x0770,ram)==1 and emu.read(0x0772,ram)==3
  and emu.read(0x000e,ram)==8 and emu.read(0x0774,ram)==0 then
  found=true;emu.log("PARITY_ORIGIN frame="..frame.." world=6 level=2")
 end
 frame=frame+1
end,emu.eventType.endFrame)
'''
