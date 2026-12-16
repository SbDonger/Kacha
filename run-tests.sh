#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
runner=build/KachaTests
swiftc -D TESTING -swift-version 5 -target arm64-apple-macos14 Sources/*.swift Tests/*.swift -o "$runner"
for suite in "$@"; do
  case "$suite" in
    basic)
      "$runner" --test -snap YES
      sips -Z 800 build/Preview.png --out build/Small.png >/dev/null ;;
    interactions) "$runner" --interactions -color 0 -font 20 ;;
    annotations)
      for size in 14 20 28 40; do
        "$runner" --annotation-test -font "$size" -color 0 -glass YES
      done ;;
    overlay) "$runner" --overlay-test ;;
    *) echo "Unknown test suite: $suite" >&2; exit 2 ;;
  esac
done
