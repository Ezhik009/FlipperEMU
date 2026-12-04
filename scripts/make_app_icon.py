#!/usr/bin/env python3
"""Render the Windows/Linux application icons from the live Flipper artwork."""
import os
import pathlib
import sys

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
ROOT = pathlib.Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

from PySide6 import QtGui, QtWidgets  # noqa: E402
from fe_gui_view import app_icon  # noqa: E402
from PIL import Image  # noqa: E402


def main():
    app = QtWidgets.QApplication.instance() or QtWidgets.QApplication([])
    folder = ROOT / "assets" / "icons"
    folder.mkdir(parents=True, exist_ok=True)
    pixmap = app_icon(256).pixmap(256, 256)
    png = folder / "FlipperZeroEmu.png"
    if not pixmap.save(str(png), "PNG"):
        raise SystemExit(f"Could not write {png}")
    image = Image.open(png).convert("RGBA")
    ico = folder / "FlipperZeroEmu.ico"
    image.save(ico, format="ICO", sizes=[(16, 16), (24, 24), (32, 32),
                                          (48, 48), (64, 64), (128, 128),
                                          (256, 256)])
    print(png)
    print(ico)
    app.quit()


if __name__ == "__main__":
    main()
