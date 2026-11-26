#!/bin/bash
set -euo pipefail

# Restore the OpenJoystickDriver service and the virtual-device profile for the
# PS2 adapter. Intended to run automatically at login (see install-startup.sh).
# It does not launch any application.

OJD="ojd"
if ! command -v ojd >/dev/null 2>&1; then
  if [ -x /Applications/OpenJoystickDriver.app/Contents/MacOS/OpenJoystickDriver ]; then
    OJD=/Applications/OpenJoystickDriver.app/Contents/MacOS/OpenJoystickDriver
  else
    echo "Error: the ojd CLI was not found. Install OpenJoystickDriver first." >&2
    exit 1
  fi
fi

OJD_PATH="$(command -v "$OJD" 2>/dev/null || true)"
[ -n "$OJD_PATH" ] || OJD_PATH="$OJD"
HOST_ARCH="$(uname -m)"
OJD_ARCHS="$(lipo -archs "$OJD_PATH" 2>/dev/null || file -b "$OJD_PATH")"
case " $OJD_ARCHS " in
  *" $HOST_ARCH "*) ;;
  *) echo "Warning: $OJD_PATH has no $HOST_ARCH slice ($OJD_ARCHS). Use a universal OpenJoystickDriver build." >&2 ;;
esac

echo "==> Starting the OJD service"
"$OJD" service start || true
sleep 2

if "$OJD" controller list 2>&1 | grep -q '0810:0001'; then
  echo "==> Claiming the device (avoids native-pass-through)"
  "$OJD" controller claim 0810:0001 || true
  echo "==> Applying the SDL-compatible virtual profile"
  "$OJD" virtual set sdl-compatible 0810:0001 || true
else
  echo "Note: controller 0810:0001 not connected; profile not applied."
fi

echo "==> OJD status"
"$OJD" status 2>&1 | head -30
echo "Driver startup complete."
