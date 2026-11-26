# Third-party notices

This project's documentation and scripts reference or rebuild software from
other projects. Respect their respective licenses.

| Component | License | Source |
|---|---|---|
| OpenJoystickDriver 0.6.0-alpha.3 | MPL-2.0 | https://github.com/xsyetopz/OpenJoystickDriver |
| HIDTester 1.4.2 | GPL-3.0 | https://github.com/rhunecke/HIDTester |
| Dear ImGui (used to build HIDTester) | MIT | https://github.com/ocornut/imgui |
| SDL3 3.4.20 (framework used to build HIDTester) | zlib | https://github.com/libsdl-org/SDL |
| VirtHID-macOS (basis of the legacy kext) | GPL-3.0 | https://github.com/kotleni/VirtHID-macOS |

Full license texts are available in the upstream repositories. No signed
third-party binaries, DMGs, ZIPs, or compiled apps are included in this
repository; the scripts download or build them locally.

The additional code written for this project (scripts, documentation,
configuration, and Swift probes) is provided **"as is"**, without warranty,
under the MIT license (see [`LICENSE`](../LICENSE)).

The legacy kext under `legacy/VirtHID-gamepad/` is a derivative of
`kotleni/VirtHID-macOS` (GPL-3.0). Its upstream authorship notices are
preserved in the source files as required by that license. See
[`legacy/VirtHID-gamepad/README.md`](../legacy/VirtHID-gamepad/README.md).

The locally generated `.pkg` is **unsigned / not notarized**: it is a personal
installation package, not an Apple-notarized distribution.
