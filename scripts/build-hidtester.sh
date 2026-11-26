#!/bin/bash
set -euo pipefail

# Build HIDTester as a universal binary (x86_64 + arm64) and install it.
# Upstream sources and the SDL3 framework are downloaded automatically.

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

HIDTESTER_SRC="${HIDTESTER_SRC:-$REPO_ROOT/third_party/HIDTester}"
SDL_DMG="${SDL_DMG:-$REPO_ROOT/.cache/SDL3-3.4.20.dmg}"
APP="${APP:-$REPO_ROOT/build/HIDTester.app}"
SDL_VERSION="3.4.20"

echo "==> Repository root: $REPO_ROOT"

command -v cmake >/dev/null 2>&1 || {
  echo "Error: cmake not found. Install CMake or the Xcode Command Line Tools." >&2
  exit 1
}

# Get the HIDTester source and its ImGui dependency if needed.
if [ ! -d "$HIDTESTER_SRC" ]; then
  echo "==> Cloning HIDTester"
  mkdir -p "$(dirname "$HIDTESTER_SRC")"
  git clone --depth 1 https://github.com/rhunecke/HIDTester.git "$HIDTESTER_SRC"
fi

if [ ! -d "$HIDTESTER_SRC/thirdparty/imgui" ]; then
  echo "==> Cloning Dear ImGui"
  mkdir -p "$HIDTESTER_SRC/thirdparty"
  git clone --depth 1 https://github.com/ocornut/imgui.git "$HIDTESTER_SRC/thirdparty/imgui"
fi

# Universal SDL3 framework (build-time dependency only).
if [ ! -f "$SDL_DMG" ]; then
  echo "==> Downloading SDL3 $SDL_VERSION"
  mkdir -p "$(dirname "$SDL_DMG")"
  curl -L --fail --silent --show-error \
    -o "$SDL_DMG" \
    "https://github.com/libsdl-org/SDL/releases/download/release-${SDL_VERSION}/SDL3-${SDL_VERSION}.dmg"
fi

echo "==> Mounting SDL3"
MOUNT="$(hdiutil attach -nobrowse -readonly "$SDL_DMG" | awk '/\/Volumes\// { print $3; exit }')"
trap 'hdiutil detach "$MOUNT" >/dev/null 2>&1 || true' EXIT

if [ ! -d "$MOUNT/SDL3.xcframework/macos-arm64_x86_64/SDL3.framework" ]; then
  echo "Error: SDL3.framework not found in $MOUNT" >&2
  exit 1
fi

echo "==> Configuring CMake (universal)"
# Start from a clean build directory so no stale paths from another machine remain.
rm -rf "$HIDTESTER_SRC/build"
cmake -S "$HIDTESTER_SRC" -B "$HIDTESTER_SRC/build" \
  -DCMAKE_PREFIX_PATH="$MOUNT" \
  -DCMAKE_OSX_ARCHITECTURES="x86_64;arm64" \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=12.0 \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_TESTING=OFF \
  -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON \
  -DCMAKE_INSTALL_RPATH="@executable_path/../Frameworks"

echo "==> Building"
cmake --build "$HIDTESTER_SRC/build" --config Release -j"$(sysctl -n hw.ncpu)"

BUILT_BIN="$HIDTESTER_SRC/build/HIDTester"
echo "==> Verifying universal slices: $(lipo -archs "$BUILT_BIN")"
for arch in x86_64 arm64; do
  if ! lipo -archs "$BUILT_BIN" 2>/dev/null | grep -qw "$arch"; then
    echo "Error: HIDTester is missing the $arch slice." >&2
    exit 1
  fi
done

echo "==> Assembling the universal app bundle"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Frameworks"
cp "$HIDTESTER_SRC/build/HIDTester" "$APP/Contents/MacOS/HIDTester"
cp -R "$MOUNT/SDL3.xcframework/macos-arm64_x86_64/SDL3.framework" "$APP/Contents/Frameworks/"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleName</key>
	<string>HIDTester</string>
	<key>CFBundleIdentifier</key>
	<string>io.github.rhunecke.HIDTester</string>
	<key>CFBundleExecutable</key>
	<string>HIDTester</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>1.4.2</string>
	<key>LSMinimumSystemVersion</key>
	<string>12.0</string>
	<key>NSHighResolutionCapable</key>
	<true/>
</dict>
</plist>
PLIST

BIN="$APP/Contents/MacOS/HIDTester"
for rp in $(otool -l "$BIN" | awk '/path / { print $2 }'); do
  if [ "$rp" != "@executable_path/../Frameworks" ]; then
    install_name_tool -delete_rpath "$rp" "$BIN" 2>/dev/null || true
  fi
done
install_name_tool -add_rpath "@executable_path/../Frameworks" "$BIN" 2>/dev/null || true

codesign --force --deep --sign - "$APP"

echo "==> Installing to /Applications"
rm -rf /Applications/HIDTester.app
cp -R "$APP" /Applications/

echo
echo "OK: universal HIDTester built."
file "$APP/Contents/MacOS/HIDTester"
