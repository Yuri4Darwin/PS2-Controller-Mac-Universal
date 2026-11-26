# Quick start — PSX/PS2 → USB on macOS

## What you need

- macOS 12 or newer on Intel or Apple Silicon (universal `x86_64 + arm64`)
- An `0810:0001` adapter (`Twin USB Joystick`) with a PS1/PS2 DualShock

## Installation

The recommended path is to install the **official, signed**
[OpenJoystickDriver](https://github.com/xsyetopz/OpenJoystickDriver) release.
This repository optionally provides a local, unsigned `.pkg` that bundles the
apps and the profile — build it with `scripts/create-pkg.sh` if you want it.
Both the official OJD app and the locally built HIDTester are universal, so the
same instructions apply on Intel and Apple Silicon. Run `scripts/check-arch.sh`
to verify the slices on your machine.

### Option A — double-click

Open the generated `PS2ControllerMac-1.0.0.pkg` (it lives next to
`scripts/install.command` when you build it locally).

If macOS says the developer cannot be verified:

- right-click the `.pkg` → **Open**, or
- use the terminal command below.

### Option B — terminal

```bash
sudo installer -pkg ./PS2ControllerMac-1.0.0.pkg -target /
```

The package installs:

- `/Applications/OpenJoystickDriver.app`
- `/Applications/HIDTester.app` (if bundled)
- `/usr/local/bin/ojd` (symlink to the OJD CLI)
- `/Users/Shared/PS2Controller-Mac/` (docs, scripts, virtual-device profile)
- the `0810:0001` virtual profile in OJD's per-user data directory

## First launch

1. Open **OpenJoystickDriver** from `/Applications`.
2. In System Settings → Privacy & Security, enable **OpenJoystickDriver** in
   both **Input Monitoring** and **Accessibility**.
3. Open **HIDTester** and grant **Input Monitoring** if prompted.
4. In HIDTester, select **Twin USB Joystick** from the `Device` menu.
5. Move the sticks and press buttons — you should see axes, hat, and buttons
   change live.

You can also run:

```bash
./scripts/setup.sh
```

which starts the OJD service, applies the SDL profile, and opens the relevant
System Settings panes.

## Virtual device configuration

The OJD profile for `0810:0001` is in [`config/0810-0001.plist`](../config/0810-0001.plist).
To check the current state:

```bash
ojd status
ojd permission list
ojd virtual show
```

If the profile is not active:

```bash
ojd service start
ojd controller claim 0810:0001
ojd virtual set sdl-compatible 0810:0001
```

Verify that OJD publishes the virtual pad:

```bash
ojd virtual show
```

It should show `Twin USB Joystick  sdl-compatible`.

> Note: `GCController.controllers()` may remain `0`. Apple filters virtual HID
> devices from the GameController framework; this is normal and **does not**
> affect SDL, which reads the virtual pad directly.

## Automatic startup at login

macOS does not always apply OJD's own `launchAtLogin` setting, and after a
reboot OJD can revert to `native-pass-through`. Install the included launchd
agent to restore the driver at every login:

```bash
./scripts/install-startup.sh
```

It creates `~/Library/LaunchAgents/com.ps2controller.driver.start.plist` with
`RunAtLoad`, which runs `scripts/start-driver.sh`. That script:

- restarts the OJD service;
- re-applies the `0810:0001` controller claim (avoids `native-pass-through`);
- restores the `sdl-compatible` virtual profile;
- exits without launching any application.

Logs are written to `~/Library/Logs/PS2Controller-Mac.log` and
`~/Library/Logs/PS2Controller-Mac.error.log`.

To remove the agent:

```bash
./scripts/uninstall-startup.sh
```

The TCC permissions (Input Monitoring and Accessibility) must still be granted
once in System Settings; the agent cannot grant them itself.

## Terminal input test

```bash
ojd controller watch 0810:0001 --duration 10
```

## Physical button map

| PS2 button | HID button |
|---|---|
| Triangle | 1 |
| Circle | 2 |
| Cross | 3 |
| Square | 4 |
| L2 | 5 |
| R2 | 6 |
| L1 | 7 |
| R1 | 8 |
| Select | 9 |
| Start | 10 |
| L3 | 11 |
| R3 | 12 |

Axes: `Z/Rz` = right stick, `X/Y` = left stick. Hat: `0x0f` = center.

## Uninstall

```bash
./scripts/uninstall-startup.sh
sudo ./scripts/uninstall.sh
```

Then remove the permissions granted to OpenJoystickDriver and HIDTester in
System Settings.
