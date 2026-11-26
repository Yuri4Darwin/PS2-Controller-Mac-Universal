# Legacy VirtHID gamepad kext (obsolete — reference only)

This is an adapted version of the `VirtHID-macOS` kernel extension, modified to
present a virtual Xbox-style gamepad for the PS2 adapter. It was the original
approach investigated by this project before switching to a userspace driver.

**Do not use this for the supported setup.** Kernel extensions:

- cannot run on Apple Silicon;
- require SIP changes and a paid Apple kext signing identity on Intel;
- have been fully replaced by [OpenJoystickDriver](https://github.com/xsyetopz/OpenJoystickDriver).

The code is kept only to document the history of the investigation and the
`IOHIDUserDevice` / HID descriptor work.

## Provenance and license

- Upstream: [kotleni/VirtHID-macOS](https://github.com/kotleni/VirtHID-macOS)
  — GPL-3.0. Original file headers and authorship notices are preserved.
- Local adaptations: gamepad usage overrides, removal of the incorrect
  mouse/keyboard classification, and the
  `GameControllerSupportedHIDDevice` property.

This directory is therefore covered by the upstream GPL-3.0 license, **not** by
this repository's MIT license. See
[`docs/THIRD-PARTY-NOTICES.md`](../../docs/THIRD-PARTY-NOTICES.md).

## Building (historical)

```bash
./build.sh
```

Requires only the Xcode Command Line Tools on an `x86_64` host; `build.sh`
refuses to run on Apple Silicon. Produces `build/VirtHIDGamepad.kext`, which is
Intel-only and therefore not part of the universal macOS setup. Loading it
requires SIP/kext signing changes and is not supported on modern macOS
releases.
