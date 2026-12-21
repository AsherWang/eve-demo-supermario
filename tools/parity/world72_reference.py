"""Offline World 7-2 normal surface entrance fixture; no in-route state injection."""


def build_world72_origin_lua() -> str:
    """Select only World 7-2 normal intro area before initialization.

    World7Areas = [0x33, 0x29, 0x01, 0x27, 0x64].
    AreaNumber 1 (ptr 0x29) is the normal surface auto-walk pipe introduction,
    identical to 2-2/4-2 before loading water area 0x01 with SecondaryHardMode=1.
    """
    from world22_reference import build_world22_entrance_origin_lua
    return (build_world22_entrance_origin_lua()
        .replace('emu.write(0x075f,1,ram)', 'emu.write(0x075f,6,ram)')
        .replace('emu.read(0x075f,ram)==1', 'emu.read(0x075f,ram)==6')
        .replace('World2Areas[1]', 'World7Areas[1]')
        .replace('world=2 level=2', 'world=7 level=2'))
