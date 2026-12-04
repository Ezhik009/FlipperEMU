#!/usr/bin/env python3
"""Convert a checked Intel HEX image at 0x08000000 to the emulator's raw BIN format."""
import sys
from pathlib import Path

BASE = 0x08000000
LIMIT = 0x08100000  # STM32WB55RG: 1 MiB internal flash


def fail(message: str) -> None:
    raise SystemExit(f"Intel HEX rejected: {message}")


def convert(source: Path, destination: Path) -> None:
    memory: dict[int, int] = {}
    upper = 0
    eof = False
    for line_no, line in enumerate(source.read_text(encoding="ascii").splitlines(), 1):
        line = line.strip()
        if not line:
            continue
        if eof:
            fail(f"data after EOF record at line {line_no}")
        if not line.startswith(":"):
            fail(f"line {line_no} has no record marker")
        try:
            record = bytes.fromhex(line[1:])
        except ValueError:
            fail(f"line {line_no} contains non-hexadecimal data")
        if len(record) < 5 or record[0] != len(record) - 5 or sum(record) & 0xFF:
            fail(f"line {line_no} has an invalid length or checksum")
        count = record[0]
        address = (record[1] << 8) | record[2]
        kind = record[3]
        data = record[4:4 + count]
        if kind == 0:
            absolute = upper + address
            if absolute < BASE or absolute + count > LIMIT:
                fail(f"address 0x{absolute:08X} lies outside the 1 MiB MCU flash")
            for offset, byte in enumerate(data):
                at = absolute + offset
                if at in memory and memory[at] != byte:
                    fail(f"conflicting overlapping data at 0x{at:08X}")
                memory[at] = byte
        elif kind == 1:
            if count or address:
                fail(f"malformed EOF record at line {line_no}")
            eof = True
        elif kind == 4:
            if count != 2 or address != 0:
                fail(f"malformed extended linear address at line {line_no}")
            upper = int.from_bytes(data, "big") << 16
        elif kind in (2, 3):
            fail("segment addressing and start-address records are unsupported; use .dfu or .elf")
        else:
            fail(f"unsupported record type {kind} at line {line_no}")
    if not eof:
        fail("missing EOF record")
    if not memory:
        fail("no firmware bytes found")
    first, last = min(memory), max(memory)
    if first != BASE:
        fail(f"first byte is at 0x{first:08X}, expected 0x{BASE:08X} for BIN loading")
    image = bytearray(b"\xFF" * (last - first + 1))
    for address, byte in memory.items():
        image[address - first] = byte
    destination.write_bytes(image)
    print(f"Validated Intel HEX: {len(memory)} bytes in address range 0x{first:08X}-0x{last:08X}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("usage: hex_to_bin.py INPUT.hex OUTPUT.bin")
    try:
        convert(Path(sys.argv[1]), Path(sys.argv[2]))
    except (OSError, UnicodeError) as error:
        fail(str(error))
