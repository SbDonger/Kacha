#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p build
swiftc -D TESTING -swift-version 5 -target arm64-apple-macos14 Sources/*.swift -o build/OverlayTest
build/OverlayTest --overlay-test
