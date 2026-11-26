# Technical report — X-94393 PSX/PS2 → USB adapter on macOS

- Verified systems: macOS 26 (Darwin 25.6.0, x86_64) for runtime input, and
  macOS 27 (Darwin 26, arm64) for the universal build and tooling. An end-to-end
  input test on Apple Silicon still requires the physical adapter.
- Goal: use the **Xtreme X-94393 / XTHEME PSX→USB** adapter with a PS1/PS2
  DualShock on macOS, in **user space**, without kexts and without disabling
  SIP/AMFI.

---

## 1. Final solution

1. **OpenJoystickDriver (OJD) 0.6.0-alpha.3** — free, signed and notarized app
   with entitlements:
   - `com.apple.developer.hid.virtual.device = true`
   - `com.apple.developer.system-extension.install = true`
   - macOS 12+, **Intel + Apple Silicon**
   - SIP and AMFI remain enabled.
2. **HIDTester 1.4.2** — open-source HID tester (GPL-3.0), built here as a
   **universal x86_64 + arm64** binary for live axis/button/hat inspection.
3. OJD virtual profile **`sdl-compatible`** for `0810:0001` (presented as an
   Xbox Adaptive Controller `045E:0B0C`), suitable for SDL, Steam, RetroArch,
   and emulators.

> The old kext approach in `legacy/VirtHID-gamepad/` is **obsolete**: kexts do
> not work on Apple Silicon and require SIP changes and kext signing. It is
> kept only as historical reference.

### Universal macOS builds

The driver is a signed upstream userspace app, so it is not rebuilt here.
Everything built locally is produced with both `x86_64` and `arm64` slices:

```bash
scripts/build-hidtester.sh   # CMake CMAKE_OSX_ARCHITECTURES="x86_64;arm64"
scripts/build-probes.sh      # swiftc -target per arch, joined with lipo
scripts/check-arch.sh        # verifies the slices and the local profile
```

A build can be started on either architecture. The local `.pkg` declares
`hostArchitectures="x86_64,arm64"` and refuses to package an app missing either
slice.

### Required macOS permissions

- **Input Monitoring** for `OpenJoystickDriver` (read physical HID reports).
- **Accessibility** for `OpenJoystickDriver` (publish the virtual pad
  system-wide).
- **Input Monitoring** for `HIDTester` (if prompted on first launch).

These are TCC permissions and cannot be granted from a terminal. Enable them
in:

```text
System Settings > Privacy & Security > Input Monitoring
System Settings > Privacy & Security > Accessibility
```

### Useful commands

```bash
# General status
ojd status

# Permissions
ojd permission list

# Start the OJD service
ojd service start

# Detected controllers
ojd controller list

# Controller details
ojd controller show 0810:0001

# Watch live input (10 seconds)
ojd controller watch 0810:0001 --duration 10

# Set the SDL virtual profile
ojd virtual set sdl-compatible 0810:0001
```

---

## 2. Identified hardware

From `ioreg -p IOUSB -l -w 0`:

| Field | Value |
|---|---|
| USB name | `Twin USB Joystick` |
| Vendor ID | `0x0810` (2064) — Gameron / PantherLord |
| Product ID | `0x0001` (1) — Dual PSX Adaptor / Twin USB Joystick |
| bcdDevice | `0x0106` |
| Interface class | HID (`bInterfaceClass = 3`) |
| Input report | 8 bytes, two Report IDs (`1` = port 1, `2` = port 2) |
| Output report | 5 bytes (rumble, not verified) |
| Interval | `8000` µs (~125 Hz) |

The VID/PID match the Linux `hid-pl.c` driver
(`USB_VENDOR_ID_GAMERON / GAMERON_DUAL_PSX_ADAPTOR`).

---

## 3. HID protocol

### 8-byte input layout

| Byte | Content |
|---|---|
| 0 | Report ID: `0x01` port 1, `0x02` port 2 |
| 1 | **Z** axis / right stick X |
| 2 | **Rz** axis / right stick Y |
| 3 | **X** axis / left stick X |
| 4 | **Y** axis / left stick Y |
| 5 | low nibble = hat (`0x0f` = center); high nibble = buttons 1–4 |
| 6 | buttons 5–12 |
| 7 | vendor byte (appears to always be `0x00`) |

Observed resting values:

```text
port 1: 01 80 80 80 5f 2f 00 00
port 2: 02 7f 7f 7f 7f 0f 00 00
```

### Button mapping (libretro reference, verify with the tester)

| HID button | PS2 |
|---|---|
| 1 | Triangle |
| 2 | Circle |
| 3 | Cross |
| 4 | Square |
| 5 | L2 |
| 6 | R2 |
| 7 | L1 |
| 8 | R1 |
| 9 | Select |
| 10 | Start |
| 11 | L3 |
| 12 | R3 |

### Rumble (hypothesis from `hid-pl.c`)

```text
[reportID] [0x00] [0x00] [strong] [weak]   // 0x00..0x7f
```

Needs experimental verification; rumble is disabled in the shipped profile.

---

## 4. Files in this repository

| File / folder | Purpose |
|---|---|
| [`README.md`](../README.md) | Project overview |
| [`docs/QUICK-START.md`](QUICK-START.md) | Installation, permissions, automatic startup |
| [`docs/BUILDING.md`](BUILDING.md) | Build instructions |
| [`scripts/`](../scripts/) | Setup, automatic startup, uninstall, universal builds, arch check, packaging |
| [`freebsd/`](../freebsd/) | Experimental `libusb20` → `uinput/evdev` port |
| [`config/0810-0001.plist`](../config/0810-0001.plist) | OJD `sdl-compatible` profile |
| [`src/probe.swift`](../src/probe.swift) | Raw HID report sniffer (IOKit userspace) |
| [`src/monitor.swift`](../src/monitor.swift) | Human-readable report decoder |
| [`src/vhid-test.swift`](../src/vhid-test.swift) | Failed `IOHIDUserDevice` test without entitlement |
| [`src/virtclient.swift`](../src/virtclient.swift), [`src/test-virt.swift`](../src/test-virt.swift) | Test clients for the legacy kext |
| [`legacy/VirtHID-gamepad/`](../legacy/VirtHID-gamepad/) | Adapted kext — **obsolete** |

---

## 5. Installation with the local `.pkg`

Build the package on your machine (signed third-party apps are not shipped in
this repository):

```bash
scripts/create-pkg.sh
```

It produces `PS2ControllerMac-1.0.0.pkg` and installs the items listed in
[`docs/QUICK-START.md`](QUICK-START.md#installation).

The `.pkg` is **unsigned and not notarized**, so Gatekeeper may block
double-clicking. Use:

```bash
sudo installer -pkg ./PS2ControllerMac-1.0.0.pkg -target /
```

or right-click → **Open**.

### After installation

1. Open **OpenJoystickDriver** and grant **Input Monitoring** + **Accessibility**.
2. Open **HIDTester** and grant **Input Monitoring** if prompted.
3. Run:

   ```bash
   ojd service start
   ojd controller claim 0810:0001
   ojd virtual set sdl-compatible 0810:0001
   ojd status
   ```

4. Confirm axes/buttons respond in HIDTester. To restore the driver
   automatically after every login, run `scripts/install-startup.sh`.

---

## 6. Uninstall

```bash
scripts/uninstall-startup.sh
sudo scripts/uninstall.sh
```

Then remove the permissions in System Settings.

---

## 7. Verification status

- [x] Device enumerates as a 2-port HID device
- [x] Input reports received and decoded
- [x] OJD detects `0810:0001 Twin USB Joystick`
- [x] Universal HIDTester built (Intel + Apple Silicon)
- [x] Universal Swift probes built and checked with `scripts/check-arch.sh`
- [x] `sdl-compatible` profile applied
- [ ] End-to-end input test on Apple Silicon hardware (adapter required)
- [ ] Login-time automatic startup (launchd agent provided, not yet verified)
- [ ] One-by-one physical verification of all 12 buttons with the tester
- [ ] Rumble verification

---

## 8. References

- OpenJoystickDriver: https://github.com/xsyetopz/OpenJoystickDriver
- OJD supported controllers / generic HID: https://github.com/xsyetopz/OpenJoystickDriver/wiki/Supported-Controllers
- OJD command reference: https://github.com/xsyetopz/OpenJoystickDriver/wiki/Command-Reference
- HIDTester: https://github.com/rhunecke/HIDTester
- Linux `hid-pl.c`: https://github.com/torvalds/linux/blob/master/drivers/hid/hid-pl.c
- Linux `hid-ids.h`: https://github.com/torvalds/linux/blob/master/drivers/hid/hid-ids.h
- libretro PS2/PSX autoconfig: https://github.com/libretro/retroarch-joypad-autoconfig/blob/master/hid/PS2-PSX_Controller_Adapter.cfg
- libretro Twin USB Joystick: https://github.com/libretro/retroarch-joypad-autoconfig/blob/master/udev/Twin_USB_Joystick.cfg
