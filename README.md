# Flipper Zero Emulator

This project boots the real Flipper Zero firmware in a full-system QEMU machine model of
the STM32WB55. It is not a screenshot or menu mock-up. The QEMU board implementation,
device models, firmware loader, debugger, virtual LCD, input handling, and Qt 6 front panel
are in this repository. The Windows control panel is C++20/Qt 6; QEMU and the emulated
Flipper window run in WSL2/WSLg because the selected QEMU machine and its firmware
peripherals are built for Linux.

## Run the emulator in a browser with GitHub Codespaces

The browser front panel is a live web client for the real QEMU machine, not a static
mock-up. Open this repository on GitHub, choose **Code > Codespaces > Create codespace on
main**, and wait for the container setup to finish. Codespaces opens the forwarded
**FlipperEmu Browser Lab** port in a browser tab. Press **Start firmware** to build the
QEMU backend on first launch and boot the bundled Momentum firmware. Use the on-screen
buttons or arrow keys, Enter and Backspace. A compatible firmware file can be selected
in the web panel.

Codespaces runs the emulator server while that Codespace is active; it is not a permanent
public hosting service. The forwarded port is configured **private** by default. Stop the
Codespace when finished to stop the virtual device and its compute session. QEMU downloads
its pinned source archive and compiles it on first boot, which can take several minutes.

The virtual LCD uses an amber-orange backlight matching the QEMU LCD model. When
Momentum's RGB-backlight option is enabled, its emulated LED output still controls the
screen color. The Windows app, taskbar, shortcuts, and Linux desktop entry use the same
pixel-art Flipper icon.

The emulator core and machine model are based on [FlipperZeroEmu](https://github.com/KaraZajac/FlipperZeroEmu),
licensed under BSD-3-Clause; see [LICENSE](LICENSE), [RESEARCH.md](RESEARCH.md), and
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). It uses QEMU 11.1.3 and models the
Cortex-M4F, 1 MiB flash, SRAM, NVIC, timers, GPIO, DMA, SPI, I2C, UART, USB, LCD and
Flipper-specific peripherals. The emulator's radio and tag devices are virtual models;
they do not transmit over real hardware.

## Windows 10/11 setup

1. In Administrator PowerShell, install WSL2 and a Linux distribution with `wsl --install -d Debian`,
   then restart Windows if requested. WSL requires Windows 10 version 2004 (build 19041)
   or later, or Windows 11; see [Microsoft's installation steps](https://learn.microsoft.com/en-us/windows/wsl/install).
   Launch Debian once to finish its first-run setup. Ubuntu also works; the emulator needs
   a WSL2 Linux distribution because its QEMU machine backend is built for Linux. WSLg is included with current Windows
   11; on Windows 10 use an up-to-date WSL package with GUI support.
2. Launch Debian once and finish its username/password setup. Make Debian the default
   WSL distribution with `wsl --set-default Debian`. The EXE installs missing Debian
   build, SD-card and audio packages automatically through WSL on first launch.
3. Keep this checkout on a Windows drive (for example `E:\emu_zero`). The first launch
   builds QEMU and installs the Python front-panel dependencies into the WSL Linux cache
   (`~/.cache/FlipperEmu`); this can take several minutes. QEMU builds, Python packages,
   device images and Unix sockets stay in that cache because `/mnt/<drive>` does not
   support the emulator's Unix-domain sockets. Windows must be able to access the
   checkout from WSL at `/mnt/<drive>/...`.
4. Build the Windows controller with Qt 6.4+ and a C++20 compiler. A build script is
   included for Visual Studio 2022 and 2026. Install Qt using the matching MSVC kit, then
   set `QT6_ROOT` to its kit directory:

   ```powershell
   $env:QT6_ROOT = "C:\Qt\6.x\msvc2022_64"
   .\windows\build_windows.ps1
   .\build-windows\Release\FlipperZeroEmu.exe
   ```

   The build script copies Qt's runtime DLLs and plugins beside the EXE, and creates the
   portable directory `dist/FlipperZeroEmu-Bundle` plus `dist/FlipperZeroEmu-Windows.zip`. The
   app controller opens in Windows; the emulated Flipper's own window opens separately
   through WSLg. The first
   emulator boot also needs network access from WSL to fetch the pinned QEMU source and
   Python packages.

   To make the single-file Windows installer after building the portable package, run
   `powershell -ExecutionPolicy Bypass -File windows/build_installer.ps1`. It creates
   `dist/FlipperZeroEmu-Setup.exe`; running it installs under your user profile and adds
   Start menu and desktop shortcuts. Uninstall it from **Installed apps** or run the
   installed `Uninstall.ps1`; emulator data in WSL is kept.

## Boot firmware

The EXE contains Momentum Firmware `mntm-012`, selects it and boots it automatically.
It checks/installs WSL build dependencies first, then validates and programs virtual
flash. The Flipper's Qt window opens through WSLg. Click its buttons or use arrows,
Enter/Space for OK, and Backspace/Esc for Back. Pause, Resume, Reset and Stop operate
on QEMU. To use a different firmware, choose it from **FIRMWARE** and press **Boot**.

The backend accepts `.dfu`, `.elf`, `.bin`, update archives (`.tgz`, `.tar.gz`, `.tar`),
and `.zip` containers. A ZIP must contain one identifiable firmware payload: an update
archive or a `.dfu`, `.elf`, or flash `.bin` image. Firmware-named files and update
archives take priority; radio/stack `.bin` files are ignored. If multiple equally
likely firmware images are present, loading stops with an ambiguity error instead of
choosing one silently. ZIP members larger than 64 MiB are rejected. A separate
`resources*.tgz` alongside a DFU is retained for populating the virtual microSD card.
It also accepts Intel HEX `.hex` files when records have valid checksums, address data
starts at `0x08000000`, and all bytes fit in the STM32WB55's 1 MiB flash. Unsupported
segment-addressing records, images mapped elsewhere, malformed files, and out-of-range
data are rejected before programming. `.hex` conversion preserves the flash addresses
and fills sparse gaps with erased-flash bytes. For a standard official firmware release,
the update `.tgz` is recommended because it includes the firmware resources used to
populate the emulated microSD card.

You can also run the backend directly in WSL after the first build:

```sh
./flipperemu run -f firmware-update.tgz
./flipperemu run -f firmware.elf
```

## 64-bit Debian and antiX package

`linux/build-deb.sh` produces `dist/flipper-zero-emulator_0.1.2_amd64.deb`. Build it
on 64-bit Debian (or WSL Debian) with `bash linux/build-deb.sh`, then install it on
a 64-bit Debian or antiX system with:

```sh
sudo apt install ./flipper-zero-emulator_0.1.2_amd64.deb
flipper-zero-emu
```

The package contains Momentum `mntm-012`, the FlipperEmu QEMU machine source,
and the live Qt front panel. Debian's PyQt6 is adapted to the front panel's
PySide6 import interface; the first launch downloads the pinned QEMU source and
compiles it for the host in `~/.cache/FlipperEmu`. Flash, SD-card and settings data live in
`~/.local/share/FlipperZeroEmu`. The first boot needs network access only if the
bundled QEMU source archive is missing or package dependencies were not fetched
by apt. The QEMU build uses Python's `venv` support (`python3-venv`); this is now
declared as a package dependency. Internet access is required on the first launch
to fetch QEMU; the launcher does not use pip or modify system Python.

QEMU 11 requires a 64-bit x86 host, so 32-bit i386 Linux installations are not
supported. A 64-bit-capable CPU running a 32-bit OS must be reinstalled with a
64-bit OS before this package can run. On systems with less than 3 GiB of RAM,
the first QEMU build is limited to one compiler job to reduce memory pressure;
on a 2 GiB Atom netbook it will still be very slow and may need swap space.

## Architecture and development

- `qemu/hw/arm/flipper/`: STM32WB55 SoC, board wiring and Flipper peripheral models.
- `scripts/`: QEMU setup, firmware fetching, virtual device controls and verification
  scripts supplied by the upstream emulator.
- `scripts/fe_gui*.py`: Qt 6 front panel with the live 128x64 LCD and button input.
- `windows/qt_launcher/`: Windows C++20/Qt 6 controller.
- `windows/hex_to_bin.py`: strict Intel HEX validation and conversion for the backend's
  flash loader.
- `assets/fonts/`: bundled Press Start 2P bitmap-style UI typeface and its SIL OFL 1.1
  license. The firmware LCD itself is still drawn from the QEMU panel's real 128×64
  framebuffer.
- `docs/ARCHITECTURE.md`: memory map, peripherals, interrupt and device wiring.
- `PLAN.md` and `RESEARCH.md`: known limitations and the emulator design rationale.

The machine models peripheral behavior needed by the supported firmware; it is not a
cycle-perfect STM32WB55 hardware clone. Current backend validation results and known
limitations are documented in [the backend README](docs/UPSTREAM_README.md),
[PLAN.md](PLAN.md), and [RESEARCH.md](RESEARCH.md). The reference source attribution and
license are kept with the project.

## Interface style

The desktop control panel uses a light white/orange palette with translucent glass-style
panels, restrained shadows, compact left navigation, and pixel icons. The virtual device
uses Momentum's saved Shell Color setting to select a matching virtual black, white or
transparent case. The LCD color follows Momentum's settings at **MNTM > Misc > Screen >
RGB Settings**: enable **RGB Backlight**, then choose **LCD LED 1/2/3** colors or a
**Rainbow LCD** mode. The emulator reads Momentum's separate RGB backlight settings
and applies their three-color blend or rainbow mode to the live monochrome framebuffer.
The status indicator remains driven by the emulated LP5562 LED output and can display a
different color. RGB screen lighting is simulated; the real device needs a physical
backlight mod for these Momentum options. Momentum's speaker PWM tone is played through
the WSLg audio output. See [third-party
notices](docs/THIRD_PARTY_NOTICES.md) for the embedded firmware version, GPL-3.0 license
and corresponding source.
