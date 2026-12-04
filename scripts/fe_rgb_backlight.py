"""Read Momentum's saved RGB LCD backlight settings.

Momentum keeps the RGB screen backlight separately from the LP5562 status LED.
The file is a saved_struct (magic 0x15, version 6) containing three RGB colors
and the rainbow settings from Momentum-Firmware mntm-012.
"""
import colorsys
import struct

MAGIC = 0x15
VERSION = 6
HEADER = struct.Struct("<BBBBI")
PAYLOAD_SIZE = 28


def decode(data):
    """Return the RGB-backlight settings, or None for a missing/invalid file."""
    if len(data) != HEADER.size + PAYLOAD_SIZE:
        return None
    magic, version, checksum, _flags, _timestamp = HEADER.unpack_from(data)
    payload = data[HEADER.size:]
    if (magic != MAGIC or version != VERSION
            or sum(payload) & 0xFF != checksum):
        return None

    colors = tuple(tuple(payload[i:i + 3]) for i in (0, 3, 6))
    mode = struct.unpack_from("<I", payload, 12)[0]
    speed = payload[16]
    interval = struct.unpack_from("<I", payload, 20)[0]
    saturation = struct.unpack_from("<I", payload, 24)[0]
    if mode not in (0, 1, 2) or interval < 100 or saturation > 255:
        return None
    return {
        "colors": colors,
        "rainbow_mode": mode,
        "rainbow_speed": speed,
        "rainbow_interval": interval,
        "rainbow_saturation": saturation,
    }


def screen_rgb(settings, phase):
    """Mean RGB tint of Momentum's three physical LCD backlight emitters."""
    colors = settings["colors"]
    mode = settings["rainbow_mode"]
    if mode:
        count = 3 if mode == 1 else 1
        colors = tuple(
            tuple(round(channel * 255) for channel in colorsys.hsv_to_rgb(
                ((phase + (50 * i if mode == 1 else 0)) & 0xFF) / 255.0,
                settings["rainbow_saturation"] / 255.0, 1.0))
            for i in range(count))
    n = len(colors)
    mean = tuple(sum(c[channel] for c in colors) // n for channel in range(3))
    return (mean[0] << 16) | (mean[1] << 8) | mean[2]
