#!/usr/bin/env python3
"""Check Momentum mntm-012 RGB backlight decoding and tint math."""
import struct
import sys

from fe_rgb_backlight import HEADER, MAGIC, PAYLOAD_SIZE, VERSION, decode, screen_rgb


def saved(colors, mode=0, speed=5, interval=250, saturation=255):
    payload = bytearray(PAYLOAD_SIZE)
    for i, color in enumerate(colors):
        payload[i * 3:i * 3 + 3] = bytes(color)
    struct.pack_into("<I", payload, 12, mode)
    payload[16] = speed
    struct.pack_into("<I", payload, 20, interval)
    struct.pack_into("<I", payload, 24, saturation)
    header = HEADER.pack(MAGIC, VERSION, sum(payload) & 0xFF, 0, 0)
    return header + payload


def main():
    data = saved(((255, 0, 0), (0, 255, 0), (0, 0, 255)))
    settings = decode(data)
    assert settings is not None
    assert settings["colors"] == ((255, 0, 0), (0, 255, 0), (0, 0, 255))
    assert screen_rgb(settings, 0) == 0x555555
    rainbow = decode(saved(((0, 0, 0),) * 3, mode=2))
    assert rainbow is not None and screen_rgb(rainbow, 0) == 0xFF0000
    assert decode(data[:-1]) is None
    bad_checksum = bytearray(data)
    bad_checksum[2] ^= 1
    assert decode(bad_checksum) is None
    bad_version = bytearray(data)
    bad_version[1] += 1
    assert decode(bad_version) is None
    print("RGB backlight checks passed")


if __name__ == "__main__":
    try:
        main()
    except AssertionError:
        print("RGB backlight check failed", file=sys.stderr)
        raise
