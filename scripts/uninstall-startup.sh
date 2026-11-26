#!/bin/bash
set -euo pipefail

# Remove the login-time LaunchAgent installed by install-startup.sh.
# Run this as the normal user (not with sudo).

LABEL="com.ps2controller.driver.start"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

if [ -f "$PLIST" ]; then
  echo "==> Unloading $PLIST"
  UID_NUM="$(id -u)"
  launchctl bootout "gui/$UID_NUM" "$PLIST" 2>/dev/null || true
  rm -f "$PLIST"
  echo "Agent removed."
else
  echo "No startup agent installed."
fi

echo "Logs were left in ~/Library/Logs/PS2Controller-Mac*.log"
