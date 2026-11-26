#!/bin/bash
set -euo pipefail

# Install a launchd LaunchAgent that starts the OJD driver at every login.
# Run this as the normal user (not with sudo).

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$REPO_ROOT/scripts/start-driver.sh"
LABEL="com.ps2controller.driver.start"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG_OUT="$HOME/Library/Logs/PS2Controller-Mac.log"
LOG_ERR="$HOME/Library/Logs/PS2Controller-Mac.error.log"

if [ ! -f "$SCRIPT" ]; then
  echo "Error: $SCRIPT not found." >&2
  exit 1
fi

xml_escape() {
  printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'
}

mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"

echo "==> Writing $PLIST"
cat > "$PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$LABEL</string>
    <key>ProgramArguments</key>
    <array>
        <string>/bin/bash</string>
        <string>$(xml_escape "$SCRIPT")</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>StandardOutPath</key>
    <string>$(xml_escape "$LOG_OUT")</string>
    <key>StandardErrorPath</key>
    <string>$(xml_escape "$LOG_ERR")</string>
</dict>
</plist>
PLIST

plutil -lint "$PLIST" >/dev/null

UID_NUM="$(id -u)"
launchctl bootout "gui/$UID_NUM" "$PLIST" 2>/dev/null || true
echo "==> Loading the agent"
if ! launchctl bootstrap "gui/$UID_NUM" "$PLIST" 2>/dev/null; then
  launchctl load -w "$PLIST"
fi

echo "OK: the driver will start at every login."
echo "Logs: $LOG_OUT"
echo "To remove it: scripts/uninstall-startup.sh"
