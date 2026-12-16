#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p build
swiftc -D TESTING -swift-version 5 -target arm64-apple-macos14 Sources/*.swift -o build/AnnotationTest
for size in 14 20 28 40; do
  build/AnnotationTest --annotation-test -font "$size" -color 0 -glass YES
done
