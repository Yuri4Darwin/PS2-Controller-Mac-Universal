#!/bin/bash
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOST_ARCH="$(uname -m)"
REQUIRED=(x86_64 arm64)
status=0

printf 'Host architecture: %s\n' "$HOST_ARCH"

check_universal() {
  local label="$1" path="$2" archs arch

  if [ ! -e "$path" ]; then
    printf 'MISSING    %-16s %s\n' "$label" "$path"
    return
  fi

  archs="$(lipo -archs "$path" 2>/dev/null || file -b "$path")"
  for arch in "${REQUIRED[@]}"; do
    case " $archs " in
      *" $arch "*) ;;
      *)
        printf 'FAIL       %-16s %s (%s)\n' "$label" "$path" "$archs"
        status=1
        return
        ;;
    esac
  done
  printf 'OK         %-16s %s (%s)\n' "$label" "$path" "$archs"
}

check_universal HIDTester "${HIDTESTER_APP:-/Applications/HIDTester.app/Contents/MacOS/HIDTester}"
for probe in probe monitor vhid-test test-virt; do
  check_universal "$probe" "$REPO_ROOT/build/Probes/$probe"
done

if command -v ojd >/dev/null 2>&1; then
  OJD_BIN="$(command -v ojd)"
  OJD_ARCHS="$(lipo -archs "$OJD_BIN" 2>/dev/null || file -b "$OJD_BIN")"
  case " $OJD_ARCHS " in
    *" $HOST_ARCH "*) printf 'OK         %-16s %s (%s)\n' ojd "$OJD_BIN" "$OJD_ARCHS" ;;
    *) printf 'WARN       %-16s %s lacks %s (%s)\n' ojd "$OJD_BIN" "$HOST_ARCH" "$OJD_ARCHS" ;;
  esac
else
  printf 'MISSING    %-16s install OpenJoystickDriver to check the CLI\n' ojd
fi

if [ -f "$REPO_ROOT/scripts/create-pkg.sh" ]; then
  if grep -q 'hostArchitectures="x86_64,arm64"' "$REPO_ROOT/scripts/create-pkg.sh"; then
    printf 'OK         %-16s x86_64,arm64\n' pkg-architectures
  else
    printf 'FAIL       %-16s hostArchitectures is not universal\n' pkg-architectures
    status=1
  fi
fi

if [ -f "$REPO_ROOT/config/0810-0001.plist" ]; then
  if plutil -lint "$REPO_ROOT/config/0810-0001.plist" >/dev/null 2>&1; then
    printf 'OK         %-16s %s\n' profile "$REPO_ROOT/config/0810-0001.plist"
  else
    printf 'FAIL       %-16s %s\n' profile "$REPO_ROOT/config/0810-0001.plist"
    status=1
  fi
fi

exit "$status"
