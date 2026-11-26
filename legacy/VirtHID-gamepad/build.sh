#!/bin/bash
# Build the virtual gamepad kext without Xcode (Command Line Tools only).
# Obsolete: kept for reference. Kexts cannot run on Apple Silicon and require
# kext signing / modified SIP on Intel.
set -euo pipefail

if [ "$(uname -m)" != "x86_64" ]; then
  echo "Error: the legacy kext is Intel-only and cannot be built on $(uname -m)." >&2
  echo "Use the supported userspace universal driver instead." >&2
  exit 1
fi

HERE="$(cd "$(dirname "$0")" && pwd)"
SDK="$(xcrun --show-sdk-path)"
KHDR="$SDK/System/Library/Frameworks/Kernel.framework/Headers"
BUILD="$HERE/build/VirtHIDGamepad.kext"
OBJ="$HERE/.build-obj"
mkdir -p "$BUILD/Contents/MacOS" "$OBJ"

# The kernel header IOHIDDescriptorParser.h includes <MacTypes.h> when
# __has_include is true, which breaks kernel types. Force __has_include(x)=0
# (known workaround).
CFLAGS=(
  -arch x86_64 -target x86_64-apple-darwin
  -DKERNEL -D__KERNEL__ -ffreestanding -fno-builtin
  -fno-exceptions -fno-rtti -nostdinc++
  -isystem "$KHDR"
  -U__has_include -D'__has_include(x)=0'
  -Wno-deprecated-declarations -Wno-builtin-macro-redefined
  -O2
)

SRC=(VirtHID.cpp VirtHID_Device.cpp VirtHID_UserClient.cpp)
OBJS=()
for f in "${SRC[@]}"; do
  o="$OBJ/${f%.cpp}.o"
  xcrun clang++ "${CFLAGS[@]}" -c "$HERE/$f" -o "$o"
  OBJS+=("$o")
done

xcrun ld -kext -arch x86_64 -o "$BUILD/Contents/MacOS/VirtHIDGamepad" "${OBJS[@]}"
cp "$HERE/Info.plist" "$BUILD/Contents/Info.plist"
plutil -lint "$BUILD/Contents/Info.plist"
echo "Kext ready: $BUILD"
file "$BUILD/Contents/MacOS/VirtHIDGamepad"
