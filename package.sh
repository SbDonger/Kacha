#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="build/咔嚓.app"
if [[ ! -d "$app" ]] || ! cmp -s Info.plist "$app/Contents/Info.plist"; then
  echo "请先用 bash build.sh 构建当前版本。" >&2
  exit 1
fi
codesign --verify --strict "$app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
[[ $version =~ ^[0-9]+(\.[0-9]+){1,2}$ ]] || { echo "版本号无效。" >&2; exit 1; }
name="咔嚓-$version.dmg"
stage=$(mktemp -d "$PWD/build/package.XXXXXX")
# Only the directory created by this invocation is disposable.
trap 'rm -rf -- "$stage"' EXIT
mkdir "$stage/volume"
ditto "$app" "$stage/volume/咔嚓.app"
ln -s /Applications "$stage/volume/Applications"
hdiutil create -quiet -volname "咔嚓 $version" -srcfolder "$stage/volume" -format UDZO "$stage/$name"
[[ -s "$stage/$name" ]]
hdiutil verify "$stage/$name"
# The old release remains intact until verification succeeds.
mv -f "$stage/$name" "build/$name"
shasum -a 256 "build/$name"
