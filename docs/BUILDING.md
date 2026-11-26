# Building from source

The signed OpenJoystickDriver app is **not rebuilt here**. This document covers
the parts you can build locally: the HIDTester diagnostic app, the Swift probes,
and the optional installer package. Every build produces universal `x86_64 +
arm64` artifacts and can be run from either Intel or Apple Silicon hosts.

---

## 1. HIDTester (recommended, no Developer account needed)

`scripts/build-hidtester.sh` clones HIDTester and Dear ImGui if they are not
present, downloads the universal SDL3 framework, builds a `x86_64 + arm64`
binary, assembles `HIDTester.app`, fixes the rpath, signs it ad hoc, and copies
it to `/Applications`.

### Automatic

```bash
chmod +x scripts/*.sh scripts/*.command
scripts/build-hidtester.sh
```

By default the script uses:

- source checkout: `third_party/HIDTester` (cloned from
  https://github.com/rhunecke/HIDTester if missing)
- ImGui: `third_party/HIDTester/thirdparty/imgui` (cloned if missing)
- SDL3 DMG: `.cache/SDL3-3.4.20.dmg` (downloaded if missing)
- output app: `build/HIDTester.app`, then installed to `/Applications/HIDTester.app`

You can override any of these with the environment variables documented at the
top of the script (`HIDTESTER_SRC`, `SDL_DMG`, `APP`).

Expected result:

```text
Mach-O universal binary with 2 architectures: [x86_64] [arm64]
```

The script verifies both slices before assembling the bundle and exits with an
error if either one is missing.

### Equivalent manual commands

```bash
git clone --depth 1 https://github.com/rhunecke/HIDTester.git third_party/HIDTester
cd third_party/HIDTester
git clone --depth 1 https://github.com/ocornut/imgui.git thirdparty/imgui

curl -L --fail -o ../../.cache/SDL3-3.4.20.dmg \
  https://github.com/libsdl-org/SDL/releases/download/release-3.4.20/SDL3-3.4.20.dmg
hdiutil attach -nobrowse -readonly ../../.cache/SDL3-3.4.20.dmg

cmake -S . -B build \
  -DCMAKE_PREFIX_PATH=/Volumes/SDL3 \
  -DCMAKE_OSX_ARCHITECTURES="x86_64;arm64" \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_TESTING=OFF \
  -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON \
  -DCMAKE_INSTALL_RPATH="@executable_path/../Frameworks"

cmake --build build --config Release -j"$(sysctl -n hw.ncpu)"
```

Then assemble the bundle: copy the binary and `SDL3.framework` into
`HIDTester.app/Contents/{MacOS,Frameworks}`, add an `Info.plist`, set the rpath
to `@executable_path/../Frameworks`, and run
`codesign --force --deep --sign - HIDTester.app`.

---

## 2. Regenerating the local `.pkg`

After you have the apps available under `build/Apps/` (or set `APPS_DIR`), run:

```bash
scripts/create-pkg.sh
```

It creates `PS2ControllerMac-1.0.0.pkg` in the repository root and prints its
SHA256. The package declares `hostArchitectures="x86_64,arm64"` and fails if
either bundled app is missing a slice. The package installs:

- the two apps into `/Applications`;
- the documentation, helper scripts, and `config/0810-0001.plist` into
  `/Users/Shared/PS2Controller-Mac/`;
- a `postinstall` script that symlinks `/usr/local/bin/ojd` and copies the
  virtual-device profile into the console user's OJD data directory.

> The `.pkg` is unsigned and not notarized. It is a local convenience package
> for personal use, not an Apple-notarized distribution. See
> [`docs/QUICK-START.md`](QUICK-START.md#installation) for how to install it.

---

## 3. OpenJoystickDriver from source (important note)

Official source: https://github.com/xsyetopz/OpenJoystickDriver

Documented build:

```bash
git clone https://github.com/xsyetopz/OpenJoystickDriver.git
cd OpenJoystickDriver
just setup
just build-dev
```

or open `OpenJoystickDriver.xcodeproj` and choose the `OpenJoystickDriverApp`
scheme.

### Why you should not replace the installed OJD with a local build

Creating a **virtual gamepad** requires the entitlement:

```text
com.apple.developer.hid.virtual.device
```

This needs an Apple provisioning profile with that entitlement, which is only
available with a Developer account authorized by Apple. With a free account:

- the code compiles;
- but `IOHIDUserDevice` fails and no virtual controller is published.

The Xbox driver extension also requires restricted DriverKit USB entitlements.
Therefore, **use the official signed/notarized OJD build** for the driver
component. Rebuilding OJD only makes sense once you have the required
entitlement.

---

## 4. Protocol sniffing tools

[`src/probe.swift`](../src/probe.swift) and
[`src/monitor.swift`](../src/monitor.swift) are plain Swift and run without
compilation:

```bash
cd src
swift probe.swift 8
swift monitor.swift 20
```

To produce universal standalone binaries for all four probes:

```bash
scripts/build-probes.sh
scripts/check-arch.sh
```

The script compiles each probe for `x86_64` and `arm64` with
`swiftc -target <arch>-apple-macos12.0`, then joins the slices with `lipo`.
Results land in `build/Probes/`. Single-architecture builds still work with
plain `swiftc -O <file>.swift -o <name>`.

---

## 5. Architecture verification

```bash
scripts/check-arch.sh
```

The script reports the host architecture, checks that HIDTester and all local
probes contain both `x86_64` and `arm64`, checks that the installed `ojd` CLI
supports the host architecture, and lints the virtual-device profile. Missing
optional artifacts are reported as `MISSING`; incomplete universal binaries
and an invalid profile cause a non-zero exit status.

---

## 6. Legacy kext (obsolete)

[`legacy/VirtHID-gamepad/`](../legacy/VirtHID-gamepad/) contains the adapted
kext and its `build.sh`. It is historical reference only:

- does not work on Apple Silicon;
- requires kext signing / modified SIP;
- has been replaced by OpenJoystickDriver.

Do not use it for the supported setup.
