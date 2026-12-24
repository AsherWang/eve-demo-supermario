#!/usr/bin/env python3
"""Offline extractor for compact SMB 2A03 sound data tables.

Reads a user-owned SMB iNES ROM via signature discovery (matching
tools/parity/model_apu_writes.py) and emits ONLY the numeric sound lookup
tables (music headers, score bytes, frequency/length/envelope tables) into
native/audio/SmbAudioTables.h plus provenance metadata in
assets/audio/apu-tables-manifest.json.  No ROM image or 6502 code is bundled.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJECT / "tools"))

from render_smb_rom_music import (  # noqa: E402
    SECTION_SIGNATURES,
    find_once,
    load_header,
    load_prg,
)


def format_cpp_array(name: str, data: bytes, indent: str = "    ") -> str:
    lines = [f"inline constexpr std::array<std::uint8_t, {len(data)}> {name} = {{"]
    for i in range(0, len(data), 16):
        chunk = data[i : i + 16]
        row = ", ".join(f"0x{b:02X}" for b in chunk)
        comma = "," if i + 16 < len(data) else ""
        lines.append(f"{indent}{row}{comma}")
    lines.append("};")
    return "\n".join(lines)


def verify_pause_sound_routine(prg: bytes) -> dict[str, int]:
    """Verify the ROM PauseSound routine parameters ($00FA / $07C6)."""
    # Match: LDA $07C6; BNE +6; LDA $FA; CMP #$01
    sig = bytes.fromhex("AD C6 07 D0 06 A5 FA C9 01")
    off = find_once(prg, sig, "PauseSound handler")
    # Inspect the chime length and 4-step note thresholds right after the header:
    #   +$2A: LDA #$2A; STA $07BB  (length = 0x2A)
    #   +$2F: LDA #$44             (note A = 0x44)
    #   +$36: CMP #$24             (step 2 threshold = 0x24)
    #   +$3A: CMP #$1E             (step 3 threshold = 0x1E)
    #   +$3E: CMP #$18             (step 4 threshold = 0x18)
    #   +$42: LDA #$64             (note B = 0x64)
    #   +$44: LDX #$84; LDY #$7F   (control = 0x84, sweep = 0x7F)
    window = prg[off : off + 0x60]
    length_idx = window.find(bytes.fromhex("A9 2A 8D BB 07"))
    if length_idx < 0:
        raise SystemExit("Unexpected PauseSound chime length sequence")
    chime_length = window[length_idx + 1]
    note_a = window[length_idx + 6]
    step2 = window[length_idx + 13]
    step3 = window[length_idx + 17]
    step4 = window[length_idx + 21]
    note_b = window[length_idx + 25]
    control = window[length_idx + 27]
    sweep = window[length_idx + 29]
    if (chime_length, note_a, note_b, step2, step3, step4, control, sweep) != (
        0x2A,
        0x44,
        0x64,
        0x24,
        0x1E,
        0x18,
        0x84,
        0x7F,
    ):
        raise SystemExit("PauseSound chime constants did not match expected SMB values")
    return {
        "chime_length": chime_length,
        "note_a": note_a,
        "note_b": note_b,
        "step2_threshold": step2,
        "step3_threshold": step3,
        "step4_threshold": step4,
        "control": control,
        "sweep": sweep,
    }


def extract_tables(rom_path: Path, header_out: Path, manifest_out: Path) -> None:
    prg, rom_sha256 = load_prg(rom_path)

    offsets = {
        name: find_once(prg, bytes.fromhex(signature), name)
        for name, signature in SECTION_SIGNATURES.items()
    }
    headers = {
        name: load_header(
            prg,
            name,
            offset,
            name == "star" or name.startswith("ground_"),
        )
        for name, offset in offsets.items()
    }

    header_base = headers["time_running_out"].header_offset - 49
    freq_offset = find_once(
        prg,
        bytes.fromhex("0088002f000002a60280025c023a021a01df01c401ab"),
        "frequency register table",
    )
    length_offset = find_once(
        prg,
        bytes.fromhex("050a1428501e3c02040810204018300c03060c1830122408"),
        "music length table",
    )
    envelope_offset = find_once(
        prg,
        bytes.fromhex("909494959596979890919292939393949494949494959595"),
        "music envelope tables",
    )
    pause_info = verify_pause_sound_routine(prg)

    # Compute exact header region bounds: from header_base - 1 through the last 6-byte header.
    max_header_end = 0
    min_music_cpu = 0xFFFF
    for y in range(1, 0x31):
        rel = prg[header_base - 1 + y]
        hdr_off = header_base + rel
        if hdr_off + 6 > max_header_end:
            max_header_end = hdr_off + 6
        ptr = prg[hdr_off + 1] | (prg[hdr_off + 2] << 8)
        if ptr < min_music_cpu:
            min_music_cpu = ptr

    header_data = prg[header_base - 1 : max_header_end]

    # Contiguous music score byte region: from min_music_cpu up to freq_offset (trimming trailing 0xFF padding).
    music_start_prg = min_music_cpu - 0x8000
    music_end_prg = freq_offset
    while music_end_prg > music_start_prg and prg[music_end_prg - 1] == 0xFF:
        music_end_prg -= 1
    music_data = prg[music_start_prg:music_end_prg]

    # Frequency register table: 102 bytes ($FF00..$FF65, covering note indices up to 0x64).
    freq_table = prg[freq_offset:length_offset]
    # Music length lookup table: 48 bytes ($FF66..$FF95).
    length_table = prg[length_offset : envelope_offset - 4]
    # Envelope table: preserve -4 (castle clear), +0 (normal), +8 (water/event, 41 entries 0..0x28).
    envelope_table = prg[envelope_offset - 4 : envelope_offset + 49]
    # Brick shatter envelopes (16 bytes) and Bowser flame envelopes (33 bytes, including -1 byte).
    brick_envelopes = prg[envelope_offset + 80 : envelope_offset + 96]
    flame_envelopes = prg[envelope_offset + 47 : envelope_offset + 80]

    assert len(freq_table) == 102, f"unexpected freq table size {len(freq_table)}"
    assert len(length_table) == 48, f"unexpected length table size {len(length_table)}"
    assert len(envelope_table) == 53, f"unexpected envelope table size {len(envelope_table)}"
    assert len(brick_envelopes) == 16
    assert len(flame_envelopes) == 33

    cpp = f"""#pragma once
// Auto-generated by tools/extract_apu_tables.py from compact SMB sound data tables.
// Contains ONLY numeric music headers, score bytes, and lookup tables (no 6502 code or ROM image).

#include <array>
#include <cstdint>

namespace mario::audio::tables {{

inline constexpr std::uint16_t kMusicDataCpuBase = 0x{min_music_cpu:04X};
inline constexpr std::size_t kEnvelopeCastleOffset = 0;
inline constexpr std::size_t kEnvelopeNormalOffset = 4;
inline constexpr std::size_t kEnvelopeWaterOffset = 12;

// PauseSound ($00FA / $07C6) 4-step Square 1 chime constants verified from ROM.
inline constexpr std::uint8_t kPauseChimeLength = 0x{pause_info["chime_length"]:02X};
inline constexpr std::uint8_t kPauseNoteA = 0x{pause_info["note_a"]:02X};
inline constexpr std::uint8_t kPauseNoteB = 0x{pause_info["note_b"]:02X};
inline constexpr std::uint8_t kPauseStep2Threshold = 0x{pause_info["step2_threshold"]:02X};
inline constexpr std::uint8_t kPauseStep3Threshold = 0x{pause_info["step3_threshold"]:02X};
inline constexpr std::uint8_t kPauseStep4Threshold = 0x{pause_info["step4_threshold"]:02X};
inline constexpr std::uint8_t kPauseControl = 0x{pause_info["control"]:02X};
inline constexpr std::uint8_t kPauseSweep = 0x{pause_info["sweep"]:02X};

{format_cpp_array("kHeaderData", header_data)}

{format_cpp_array("kMusicData", music_data)}

{format_cpp_array("kFreqTable", freq_table)}

{format_cpp_array("kLengthTable", length_table)}

{format_cpp_array("kEnvelopeTable", envelope_table)}

{format_cpp_array("kBrickEnvelopes", brick_envelopes)}

{format_cpp_array("kFlameEnvelopes", flame_envelopes)}

}}  // namespace mario::audio::tables
"""
    header_out.parent.mkdir(parents=True, exist_ok=True)
    header_out.write_text(cpp, encoding="utf-8")

    tables_meta = {
        "kHeaderData": {
            "bytes": len(header_data),
            "sha256": hashlib.sha256(header_data).hexdigest(),
        },
        "kMusicData": {
            "bytes": len(music_data),
            "cpu_base": f"0x{min_music_cpu:04X}",
            "sha256": hashlib.sha256(music_data).hexdigest(),
        },
        "kFreqTable": {
            "bytes": len(freq_table),
            "sha256": hashlib.sha256(freq_table).hexdigest(),
        },
        "kLengthTable": {
            "bytes": len(length_table),
            "sha256": hashlib.sha256(length_table).hexdigest(),
        },
        "kEnvelopeTable": {
            "bytes": len(envelope_table),
            "sha256": hashlib.sha256(envelope_table).hexdigest(),
        },
        "kBrickEnvelopes": {
            "bytes": len(brick_envelopes),
            "sha256": hashlib.sha256(brick_envelopes).hexdigest(),
        },
        "kFlameEnvelopes": {
            "bytes": len(flame_envelopes),
            "sha256": hashlib.sha256(flame_envelopes).hexdigest(),
        },
    }
    total_bytes = sum(t["bytes"] for t in tables_meta.values())
    manifest = {
        "schema": "smb-apu-tables-v1",
        "generator": "tools/extract_apu_tables.py",
        "rom_sha256": rom_sha256,
        "header_path": "native/audio/SmbAudioTables.h",
        "header_sha256": hashlib.sha256(header_out.read_bytes()).hexdigest(),
        "total_table_bytes": total_bytes,
        "pause_chime": pause_info,
        "tables": tables_meta,
    }
    manifest_out.parent.mkdir(parents=True, exist_ok=True)
    manifest_out.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"Extracted {total_bytes} bytes of SMB sound tables -> {header_out}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--rom",
        type=Path,
        default=PROJECT / "roms/Super Mario Bros. (World).nes",
    )
    parser.add_argument(
        "--header-out",
        type=Path,
        default=PROJECT / "native/audio/SmbAudioTables.h",
    )
    parser.add_argument(
        "--manifest-out",
        type=Path,
        default=PROJECT / "assets/audio/apu-tables-manifest.json",
    )
    args = parser.parse_args()
    extract_tables(args.rom.resolve(), args.header_out.resolve(), args.manifest_out.resolve())
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
