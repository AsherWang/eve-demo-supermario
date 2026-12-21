"""World 1-2 normal surface entrance; no in-route state injection."""


def build_world12_origin_lua() -> str:
    # The shared surface intro ($29) is identical to 2-2/4-2 before its
    # destination dispatch. Keep the setup before area initialization and
    # task-7 origin.
    from world22_reference import build_world22_entrance_origin_lua
    return (build_world22_entrance_origin_lua()
        .replace('emu.write(0x075f,1,ram)', 'emu.write(0x075f,0,ram)')
        .replace('emu.read(0x075f,ram)==1', 'emu.read(0x075f,ram)==0')
        .replace('World2Areas[1]', 'World1Areas[1]')
        .replace('world=2 level=2', 'world=1 level=2'))


def build_world12_map_origin_lua(pointer: int, page: int = 0) -> str:
    """Selected-area fixture for static parser output ONLY, never acceptance."""
    return f'''
local selected=false
emu.addEventCallback(function()
  local ram=emu.memType.nesInternalRam
  if not selected and emu.read(0x0770,ram)==1 and emu.read(0x000e,ram)==8 then
    selected=true
    emu.write(0x075f,0,ram)
    emu.write(0x075c,1,ram)
    emu.write(0x0760,2,ram)
    emu.write(0x0750,{pointer},ram)
    emu.write(0x0752,0,ram)
    emu.write(0x075b,{page},ram)
    emu.write(0x0757,1,ram)
    emu.write(0x0769,1,ram)
    emu.write(0x0772,0,ram)
  end
end,emu.eventType.endFrame)
'''
