#!/bin/sh
set -e

SRC=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
LOG=${LOG:-/dev/null}

addline() {
	f="$1"; l="$2"
	grep -qFx "$l" "$f" 2>/dev/null || printf '%s\n' "$l" >> "$f"
}

printf '=== ps2uinput install %s ===\n' "$(date)" >> "$LOG"

make -C "$SRC" clean all >> "$LOG" 2>&1
install -m 0755 "$SRC/ps2uinput" /usr/local/sbin/ps2uinput
install -d /usr/local/etc/devd /usr/local/etc/rc.d
install -m 0644 "$SRC/devd-ps2uinput.conf" /usr/local/etc/devd/ps2uinput.conf
install -m 0755 "$SRC/rc.d-ps2uinput" /usr/local/etc/rc.d/ps2uinput

addline /etc/rc.conf 'ps2uinput_enable="YES"'
addline /etc/devfs.rules "add path 'uinput' mode 0660 group operator"
addline /etc/devfs.rules "add path 'input/event*' mode 0660 group operator"

printf 'ps2uinput installed; start with: service ps2uinput start\n' >> "$LOG"
