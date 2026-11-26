# ps2input-freebsd (experimental support)

The FreeBSD port of the daemon that turns the `0810:0001` (`Twin USB Joystick`)
PSX/PS2 USB adapter into two `evdev/uinput` virtual gamepads, one per port.

The original macOS code (OpenJoystickDriver, the plist profile, the LaunchAgent,
and the legacy kext) cannot be reused on FreeBSD. This directory contains only
the userspace implementation based on `libusb20`, a native base-system API.

## License and credits

The upstream project is **PS2-Controller-Mac**, distributed under the MIT
license. The original license text is kept in `LICENSE`. The report layout and button map come from
`docs/TECHNICAL-REPORT.md`, which cites the Linux `hid-pl.c` driver and the
libretro joypad autoconfigs. Upstream credits are preserved.

## Requirements

- FreeBSD 15.x amd64 with `root` access.
- An adapter enumerating as VID `0x0810`, PID `0x0001`.
- `uinput`, `evdev`, and `libusb20` are already in the `GENERIC` kernel and the
  base userspace: no extra modules or packages are needed to build.
- `cc` (clang) and `make`, both included in the FreeBSD base system.
- The user who will use the gamepad must belong to the `operator` group.

## Installation

Clone this repository, then from the repository root:

```sh
cd PS2-Controller-Mac
sh freebsd/install.sh
service devfs restart
service devd restart
service ps2uinput start
```

`freebsd/install.sh` is idempotent and:

- builds `freebsd/ps2uinput.c` with clang;
- installs `/usr/local/sbin/ps2uinput`;
- installs `/usr/local/etc/rc.d/ps2uinput`;
- installs `/usr/local/etc/devd/ps2uinput.conf`;
- adds `ps2uinput_enable="YES"` to `/etc/rc.conf` if absent, plus the rules for
  `uinput` and `input/event*` to `/etc/devfs.rules`.

The script does not start the service: that is done by
`service ps2uinput start` or by the `devd` rule when the adapter is plugged in.
The `devd` rule also handles detach and reattach.

To grant access to the input devices:

```sh
pw groupmod operator -m "$USER"
service devfs restart
```

## Verification

```sh
usbconfig list | grep -i 0810
service ps2uinput status
ls -l /dev/uinput /dev/input/event*
```

With `evtest` installed, press buttons and check the events on the virtual
gamepads. The daemon creates two devices with virtual VID/PID `045e:0b0c` (a
known SDL profile), 12 buttons, 4 axes, and a hat. The expected resting values
are `01 80 80 80 5f 2f 00 00` for port 1 and `02 7f 7f 7f 7f 0f 00 00` for
port 2.

## Notes and limitations

- The daemon checks the pidfile at startup: a second instance exits immediately.
  This avoids double starts when `rc.d` and `devd` run together.
- On some kernel versions `hgame(4)` attaches the device as generic HID. The
  daemon detaches the kernel driver before opening the interrupt endpoint.
- Rumble is not implemented: the protocol is not documented well enough in the
  upstream sources.
- No prebuilt binaries are included: always build from the supplied source.

## Layout

```
freebsd/Makefile              builds ps2uinput.c
freebsd/ps2uinput.c           libusb20 -> uinput/evdev bridge daemon
freebsd/rc.d-ps2uinput        rc.d script
freebsd/devd-ps2uinput.conf   USB attach/detach rules
freebsd/install.sh            idempotent installer
docs/TECHNICAL-REPORT.md      protocol and upstream credits
LICENSE                       original MIT license
```
