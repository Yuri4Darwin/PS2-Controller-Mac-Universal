#!/bin/bash
set -e

echo "==> Starting the OpenJoystickDriver service"
ojd service start || true

echo "==> Claiming the adapter and applying the SDL virtual profile for 0810:0001"
ojd controller claim 0810:0001 || true
ojd virtual set sdl-compatible 0810:0001 || true

echo "==> OJD status"
ojd status || true

echo
echo "Now grant the required permissions in System Settings:"
echo "  - Input Monitoring: OpenJoystickDriver, HIDTester"
echo "  - Accessibility: OpenJoystickDriver"
echo
open "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
sleep 1
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
