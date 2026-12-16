#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="build/咔嚓.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Info.plist "$app/Contents/"
if [[ ! -e build/Kacha.icns || Icon.swift -nt build/Kacha.icns ]]; then
  swift Icon.swift
  iconutil -c icns build/Kacha.iconset
fi
cp build/Kacha.icns "$app/Contents/Resources/"
swiftc -swift-version 5 -target arm64-apple-macos14 -O -whole-module-optimization Sources/*.swift -o "$app/Contents/MacOS/Kacha"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
