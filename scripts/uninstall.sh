#!/bin/bash
set -e

if [ "$(id -u)" -ne 0 ]; then
  echo "Run with sudo: sudo $0"
  exit 1
fi

echo "Removing apps, CLI, and documentation..."
rm -rf /Applications/OpenJoystickDriver.app \
       /Applications/HIDTester.app \
       /usr/local/bin/ojd \
       /Users/Shared/PS2Controller-Mac

echo "Removing the package receipt..."
pkgutil --forget com.ps2controller.mac.driver 2>/dev/null || true

# Remove the login-time LaunchAgent for the console user.
CONSOLE_USER=$(stat -f%Su /dev/console 2>/dev/null || true)
if [ -n "$CONSOLE_USER" ] && [ "$CONSOLE_USER" != "root" ]; then
  CONSOLE_UID=$(id -u "$CONSOLE_USER")
  CONSOLE_HOME=$(dscl . -read /Users/"$CONSOLE_USER" NFSHomeDirectory 2>/dev/null | awk '{print $2}' || true)
  AGENT="$CONSOLE_HOME/Library/LaunchAgents/com.ps2controller.driver.start.plist"
  if [ -n "$CONSOLE_HOME" ] && [ -f "$AGENT" ]; then
    launchctl bootout "gui/$CONSOLE_UID" "$AGENT" 2>/dev/null || true
    rm -f "$AGENT"
  fi
fi

echo "Done. Remember to revoke the permissions in System Settings."
