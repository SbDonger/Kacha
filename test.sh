#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p build
swiftc -D TESTING -swift-version 5 -target arm64-apple-macos14 Sources/*.swift -o build/KachaTest
build/KachaTest --test
sips -Z 800 build/Preview.png --out build/Small.png >/dev/null
