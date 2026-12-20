"""World 6-4 normal entrance selector, used only before comparison frame zero."""
from run_reference import build_origin_lua


def build_world64_origin_lua(checkpoint_page=0):
    if checkpoint_page != 0:
        raise ValueError('World 6-4 has no midpoint')
    source = build_origin_lua(4)
    source = source.replace(
        'selected = true',
        'selected = true\n    emu.write(0x075f, 5, emu.memType.nesInternalRam)',
    )
    source = source.replace('emu.write(0x0760, 4,', 'emu.write(0x0760, 3,')
    return source.replace('World 1-4', 'World 6-4')
