#!/bin/bash
set -euo pipefail

# Build the local PS2ControllerMac-1.0.0.pkg from the apps and documentation
# available in this repository. Signed third-party apps are not included here.

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STAGE="${STAGE:-$REPO_ROOT/build/.stage}"
OUT="${OUT:-$REPO_ROOT/PS2ControllerMac-1.0.0.pkg}"
APPS_DIR="${APPS_DIR:-$REPO_ROOT/build/Apps}"

for app in OpenJoystickDriver.app HIDTester.app; do
  if [ ! -d "$APPS_DIR/$app" ]; then
    echo "Error: $APPS_DIR/$app not found." >&2
    echo "Copy the signed upstream apps into $APPS_DIR first (see docs/BUILDING.md)." >&2
    exit 1
  fi
  APP_BIN="$APPS_DIR/$app/Contents/MacOS/${app%.app}"
  printf '==> %s: %s\n' "$app" "$(lipo -archs "$APP_BIN" 2>/dev/null || echo 'unknown')"
  for arch in x86_64 arm64; do
    if ! lipo -archs "$APP_BIN" 2>/dev/null | grep -qw "$arch"; then
      echo "Error: $app is missing the $arch slice; the package must be universal." >&2
      exit 1
    fi
  done
done

echo "==> Preparing staging directory: $STAGE"
rm -rf "$STAGE"
mkdir -p "$STAGE/payload/Applications" \
         "$STAGE/payload/Users/Shared/PS2Controller-Mac/docs" \
         "$STAGE/payload/Users/Shared/PS2Controller-Mac/scripts" \
         "$STAGE/payload/Users/Shared/PS2Controller-Mac/Config" \
         "$STAGE/scripts"

cp -R "$APPS_DIR/OpenJoystickDriver.app" "$STAGE/payload/Applications/"
cp -R "$APPS_DIR/HIDTester.app" "$STAGE/payload/Applications/"

for f in QUICK-START.md TECHNICAL-REPORT.md BUILDING.md THIRD-PARTY-NOTICES.md; do
  cp "$REPO_ROOT/docs/$f" "$STAGE/payload/Users/Shared/PS2Controller-Mac/docs/"
done
for f in setup.sh start-driver.sh install-startup.sh uninstall-startup.sh uninstall.sh build-hidtester.sh build-probes.sh check-arch.sh create-pkg.sh; do
  cp "$REPO_ROOT/scripts/$f" "$STAGE/payload/Users/Shared/PS2Controller-Mac/scripts/"
done
cp "$REPO_ROOT/config/0810-0001.plist" "$STAGE/payload/Users/Shared/PS2Controller-Mac/Config/"
find "$STAGE/payload/Users/Shared/PS2Controller-Mac" -type f -name '*.sh' -exec chmod 755 {} +

cat > "$STAGE/scripts/postinstall" <<'POSTINSTALL'
#!/bin/bash
set -e

mkdir -p /usr/local/bin
ln -sf /Applications/OpenJoystickDriver.app/Contents/MacOS/OpenJoystickDriver /usr/local/bin/ojd

# Install the virtual-device profile into the console user's OJD data directory.
CONSOLE_USER=$(stat -f%Su /dev/console 2>/dev/null || true)
if [ -n "$CONSOLE_USER" ] && [ "$CONSOLE_USER" != "root" ]; then
  USER_HOME=$(dscl . -read /Users/"$CONSOLE_USER" NFSHomeDirectory 2>/dev/null | awk '{print $2}' || true)
  if [ -n "$USER_HOME" ]; then
    DEST="$USER_HOME/Library/Application Support/OpenJoystickDriver/VirtualDevices"
    mkdir -p "$DEST"
    cp -f "/Users/Shared/PS2Controller-Mac/Config/0810-0001.plist" "$DEST/0810-0001.plist"
    chown -R "$CONSOLE_USER:$(id -gn "$CONSOLE_USER")" "$DEST" 2>/dev/null || true
  fi
fi

exit 0
POSTINSTALL
chmod 755 "$STAGE/scripts/postinstall"

cat > "$STAGE/dist.xml" <<'DIST'
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="1">
    <title>PS2/PSX Controller Driver for macOS</title>
    <pkg-ref id="com.ps2controller.mac.driver"/>
    <options customize="never" require-scripts="true" hostArchitectures="x86_64,arm64"/>
    <choices-outline>
        <line choice="default">
            <line choice="com.ps2controller.mac.driver"/>
        </line>
    </choices-outline>
    <choice id="default"/>
    <choice id="com.ps2controller.mac.driver" visible="false">
        <pkg-ref id="com.ps2controller.mac.driver"/>
    </choice>
    <pkg-ref id="com.ps2controller.mac.driver" version="1.0.0" onConclusion="none">component.pkg</pkg-ref>
</installer-gui-script>
DIST

cd "$STAGE"

echo "==> Building the component package"
pkgbuild --root payload \
         --identifier com.ps2controller.mac.driver \
         --version 1.0.0 \
         --install-location / \
         --scripts scripts \
         --ownership recommended \
         component.pkg

echo "==> Building the product archive"
productbuild --distribution dist.xml --package-path "$STAGE" "$OUT"

echo
echo "OK: $OUT"
shasum -a 256 "$OUT"

rm -rf "$STAGE"
