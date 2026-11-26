# PSX/PS2 → USB Adapter on macOS and FreeBSD (experimental)

Use a cheap **Xtreme X-94393 / XTHEME PSX→USB adapter** with a PlayStation 1/2
DualShock controller on modern macOS or FreeBSD — entirely in **user space**,
with **no kernel extension**.

> The adapter identifies itself as `Twin USB Joystick`, VID `0x0810`, PID
> `0x0001`. This project turns its raw 8-byte HID reports into a standard
> virtual gamepad that SDL-based applications and emulators can use.

> **FreeBSD support has been added (experimental).** The port is a userspace
> `libusb20` → `uinput/evdev` bridge under [`freebsd/`](freebsd/), with setup
> notes in [`README-FREEBSD.md`](README-FREEBSD.md).
>
> **Platform support: macOS (universal `x86_64` + `arm64`) and FreeBSD
> (experimental).** The macOS driver path and all locally built tools are
> universal and support Intel and Apple Silicon. Windows and Linux are not
> supported.

---

## How it works

```
PS1/PS2 pad ──USB──> X-94393 adapter (0810:0001)
                          │  raw 8-byte HID reports (125 Hz)
                          ▼
                  OpenJoystickDriver (OJD) — signed, notarized, user space
                  - claims the physical device
                  - remaps it to a virtual "SDL-compatible" Xbox pad
                          │
                          ▼
              SDL / Game Controller → RetroArch, Steam, emulators, ...
```

The virtual pad uses the **`sdl-compatible`** profile (an Xbox Adaptive
Controller, VID `045E:0B0C`), which is the correct profile for SDL-based
applications. The `game-controller-compatible` profile exists only for Apple's
GameController framework and does not expose the pad to SDL.

The old kext experiment under [`legacy/VirtHID-gamepad/`](legacy/VirtHID-gamepad/)
is kept for reference only. Kernel extensions cannot run on Apple Silicon and
require SIP changes and a paid signing identity, so that path was abandoned.

---

## Features

- Userspace driver: no kext, SIP and AMFI stay enabled.
- **Universal macOS support (`x86_64` + `arm64`)**: the same OJD profile and
  scripts work on Intel and Apple Silicon; HIDTester and the Swift probes are
  built as universal binaries.
- Reusable OJD virtual-device profile matching `0810:0001`.
- **Automatic driver startup at login** through a launchd LaunchAgent.
- Helper scripts for setup, startup, uninstall, rebuilding HIDTester, and
  regenerating the local `.pkg`.
- Documented HID protocol: report layout, button map, rest values, and a
  rumble hypothesis.

---

## Platform support

| Platform | Status |
|---|---|
| macOS `x86_64` (Intel) | ✅ Supported and verified (macOS 26 / Darwin 25) |
| macOS `arm64` (Apple Silicon) | ✅ Supported through universal OJD/HIDTester binaries |
| Windows, Linux, other OS | ❌ Not supported |
| FreeBSD | ⚠️ Experimental userspace driver in [`freebsd/`](freebsd/); see [`README-FREEBSD.md`](README-FREEBSD.md) |

The OJD virtual-device profile, the HIDTester build script, the universal Swift
probes, the `.pkg` installer, the automatic-startup agent, and the System
Settings permissions are macOS-specific. FreeBSD uses the separate
`libusb20` → `uinput/evdev` port. Universal binaries can be checked locally with
`scripts/check-arch.sh`; an end-to-end input test still requires the physical
adapter.

---

## Requirements

| Item | Notes |
|---|---|
| macOS 12 or newer, `x86_64` or `arm64` | Universal; tested on macOS 26 (Darwin 25) |
| X-94393 / XTHEME adapter | Must enumerate as `0810:0001` |
| PS1/PS2 DualShock controller | Analog sticks recommended |
| [OpenJoystickDriver](https://github.com/xsyetopz/OpenJoystickDriver) | Free, signed and notarized universal app; `0.6.0-alpha.3` used here |
| [HIDTester](https://github.com/rhunecke/HIDTester) | Optional but recommended for verifying raw input |
| CMake + Xcode Command Line Tools | Only needed to rebuild HIDTester and the universal Swift probes |

No Apple Developer Program membership is required.

---

## Quick start

1. Install [OpenJoystickDriver](https://github.com/xsyetopz/OpenJoystickDriver)
   (use the official signed release) and, optionally, HIDTester.
2. Grant the macOS permissions described in
   [`docs/QUICK-START.md`](docs/QUICK-START.md): **Input Monitoring** and
   **Accessibility** for OpenJoystickDriver, plus **Input Monitoring** for
   HIDTester if prompted.
3. Apply the bundled OJD profile:

   ```bash
   ojd service start
   ojd controller claim 0810:0001
   ojd virtual set sdl-compatible 0810:0001
   ojd status
   ```

4. Plug in the adapter with a controller attached, move the sticks, and check
   the input in HIDTester or with:

   ```bash
   ojd controller watch 0810:0001 --duration 10
   ```

5. (Optional) Install the login-time startup agent:

   ```bash
   scripts/install-startup.sh
   ```

See [`docs/QUICK-START.md`](docs/QUICK-START.md) for the full walkthrough and
[`docs/TECHNICAL-REPORT.md`](docs/TECHNICAL-REPORT.md) for the reverse-engineered
protocol details.

---

## Repository layout

```text
PS2-Controller-Mac-Universal/
├── README.md                     <- this file
├── README-FREEBSD.md             <- experimental FreeBSD userspace port
├── LICENSE                       <- MIT license for the project's own work
├── .gitignore                    <- excludes local build output; universal probes are tracked
├── docs/
│   ├── QUICK-START.md            <- installation, permissions, startup
│   ├── TECHNICAL-REPORT.md       <- hardware, HID protocol, verification status
│   ├── BUILDING.md               <- universal builds and the local .pkg
│   └── THIRD-PARTY-NOTICES.md    <- licenses of upstream components
├── freebsd/
│   └── ps2uinput.c               <- libusb20 -> uinput/evdev bridge
├── scripts/
│   ├── setup.sh                  <- start OJD, claim, profile, permission panes
│   ├── start-driver.sh           <- restore service, claim and profile
│   ├── install-startup.sh        <- install the login-time LaunchAgent
│   ├── uninstall.sh              <- remove apps, CLI, docs, receipt, agent
│   ├── build-hidtester.sh        <- build a universal HIDTester.app
│   ├── build-probes.sh           <- build universal Swift probes
│   ├── check-arch.sh             <- verify universal slices and profile
│   ├── create-pkg.sh             <- build a local unsigned universal installer
│   └── install.command           <- double-click installer helper
├── config/
│   └── 0810-0001.plist           <- OJD "sdl-compatible" virtual device profile
├── build/
│   └── Probes/                   <- tracked universal macOS binaries (x86_64 + arm64)
├── src/
│   ├── README.md                 <- notes on the Swift probes
│   ├── probe.swift               <- raw HID report sniffer
│   ├── monitor.swift             <- human-readable report decoder
│   ├── vhid-test.swift           <- IOHIDUserDevice entitlement experiment
│   ├── virtclient.swift          <- client for the legacy kext
│   └── test-virt.swift           <- legacy kext report test
└── legacy/
    └── VirtHID-gamepad/          <- obsolete Intel-only kext (reference only)
```

---

## Automatic startup at login

macOS does not always apply OJD's own `launchAtLogin` setting. This repository
provides a small launchd agent that restores the driver after every login:

```bash
scripts/install-startup.sh
```

It installs `~/Library/LaunchAgents/com.ps2controller.driver.start.plist` with
`RunAtLoad`, so on each login it runs `scripts/start-driver.sh`, which:

- starts the OJD service;
- re-applies the `0810:0001` controller claim (avoiding `native-pass-through`);
- restores the `sdl-compatible` virtual profile;
- exits without launching any application.

Logs go to `~/Library/Logs/PS2Controller-Mac.log` and
`~/Library/Logs/PS2Controller-Mac.error.log`.

To remove the driver:

```bash
scripts/uninstall-startup.sh
```

The driver must still be granted **Input Monitoring** and **Accessibility**
once in System Settings; the agent cannot grant TCC permissions itself.

---

## Building and packaging

Everything can be rebuilt locally with the scripts in `scripts/`:

```bash
chmod +x scripts/*.sh scripts/*.command

scripts/build-hidtester.sh   # universal HIDTester.app (x86_64 + arm64)
scripts/build-probes.sh      # universal Swift probes (x86_64 + arm64)
scripts/check-arch.sh        # verify all universal slices
scripts/create-pkg.sh        # local universal PS2ControllerMac-1.0.0.pkg
```

All builds run on either Intel or Apple Silicon hosts; the probes are compiled
once per architecture and joined with `lipo`. The generated `.pkg` is
**unsigned and notarization-free**; it is a local convenience package, not an
Apple-notarized distribution. Details, including
how to obtain the signed upstream apps, are in [`docs/BUILDING.md`](docs/BUILDING.md).

---

## Permissions (TCC)

These cannot be granted from a terminal; use System Settings:

- System Settings → Privacy & Security → **Input Monitoring**:
  enable **OpenJoystickDriver** (and **HIDTester** if prompted).
- System Settings → Privacy & Security → **Accessibility**:
  enable **OpenJoystickDriver** so it can publish the virtual pad system-wide.

`GCController.controllers()` may still report `0` virtual controllers. Apple
filters virtual HID devices from the GameController framework. This is
expected and **does not affect SDL**, which sees the virtual pad directly.

---

## Limitations and known issues

- **Platforms**: macOS is universal (`x86_64` + `arm64`); the obsolete kext is
  Intel-only and unsupported. FreeBSD support is experimental via the userspace
  driver in [`freebsd/`](freebsd/). No support for Windows or Linux.
- Universal builds are verified locally with `scripts/check-arch.sh`; the
  physical adapter is still needed for end-to-end input verification.
- Rumble is documented but **not verified**; it is disabled by default.
- The 12 physical button assignments come from libretro autoconfigs and were
  not all verified one-by-one against a real pad.
- `launchAtLogin` for OJD may fail on macOS with:
  `macOS did not apply launchAtLogin`. Approve OpenJoystickDriver under
  System Settings → General → Login Items & Extensions, or use the script
  described above.
- After a reboot OJD can revert to `native-pass-through`; the claim must be
  re-applied (`scripts/start-driver.sh` does this).
- The legacy kext does not work on Apple Silicon and is not part of the
  supported setup.

---

## Uninstall

```bash
scripts/uninstall-startup.sh
sudo scripts/uninstall.sh
```

Then remove the permissions you granted in System Settings.

---

## Credits and references

- [OpenJoystickDriver](https://github.com/xsyetopz/OpenJoystickDriver) — the
  signed userspace driver that makes this possible (MPL-2.0).
- [HIDTester](https://github.com/rhunecke/HIDTester) — HID testing app
  (GPL-3.0).
- [Dear ImGui](https://github.com/ocornut/imgui) (MIT) and
  [SDL3](https://github.com/libsdl-org/SDL) (zlib) — used to build HIDTester.
- Linux [`hid-pl.c`](https://github.com/torvalds/linux/blob/master/drivers/hid/hid-pl.c)
  and [libretro joypad autoconfigs](https://github.com/libretro/retroarch-joypad-autoconfig)
  — protocol references.

See [`docs/THIRD-PARTY-NOTICES.md`](docs/THIRD-PARTY-NOTICES.md) for the full
list of third-party licenses.

---

## License
The project's own scripts, documentation, and configuration are MIT licensed
(see [`LICENSE`](LICENSE)). Third-party components keep their original
licenses. This project is provided "as is", without warranty of any kind.
