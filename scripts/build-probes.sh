#!/bin/bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="${OUT_DIR:-$REPO_ROOT/build/Probes}"
SDK="$(xcrun --sdk macosx --show-sdk-path)"
ARCHS=(x86_64 arm64)

build_universal() {
  local name="$1"
  shift
  local sources=("$@")
  local slices=()
  local arch slice main_file

  if [ "${#sources[@]}" -gt 1 ]; then
    main_file="$OUT_DIR/.slices/$name-main.swift"
    cat "${sources[@]}" > "$main_file"
    sources=("$main_file")
  fi

  for arch in "${ARCHS[@]}"; do
    slice="$OUT_DIR/.slices/$name-$arch"
    swiftc -O -target "$arch-apple-macos12.0" -sdk "$SDK" "${sources[@]}" -o "$slice"
    slices+=("$slice")
  done

  lipo -create -output "$OUT_DIR/$name" "${slices[@]}"
  printf '==> %s (%s)\n' "$OUT_DIR/$name" "$(lipo -archs "$OUT_DIR/$name")"
}

mkdir -p "$OUT_DIR/.slices"
build_universal probe "$REPO_ROOT/src/probe.swift"
build_universal monitor "$REPO_ROOT/src/monitor.swift"
build_universal vhid-test "$REPO_ROOT/src/vhid-test.swift"
build_universal test-virt "$REPO_ROOT/src/virtclient.swift" "$REPO_ROOT/src/test-virt.swift"

printf 'OK: universal Swift probes built in %s\n' "$OUT_DIR"
