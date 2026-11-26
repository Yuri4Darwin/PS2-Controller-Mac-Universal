# Development probes and legacy experiments

Small Swift programs written while investigating the adapter. They are not part
of the supported setup; use OpenJoystickDriver and the scripts at the repository
root for the working solution.

| File | Purpose |
|---|---|
| `probe.swift` | Raw HID report sniffer using IOKit in user space. Run `swift probe.swift 8`. |
| `monitor.swift` | Decodes the 8-byte reports into axes, hat, and button names. Run `swift monitor.swift 20`. |
| `vhid-test.swift` | Experiment with `IOHIDUserDevice`. It fails without the `com.apple.developer.hid.virtual.device` entitlement, which requires an authorized Apple Developer account. |
| `virtclient.swift`, `test-virt.swift` | Client and test for the obsolete VirtHID kext under `legacy/`. |

All scripts match VID `0x0810` / PID `0x0001` and need only the Xcode Command
Line Tools (`swift` from the command line). No kext, SIP change, or Developer
account is needed to run the sniffer and decoder.

Run `scripts/build-probes.sh` from the repository root to build all four probes
as universal `x86_64 + arm64` binaries in `build/Probes/`; `scripts/check-arch.sh`
verifies the result.
