#!/bin/bash
set -eu
cd "$(dirname "$0")"
stage=$(mktemp -d "$PWD/build/package.XXXXXX")
ditto build/咔嚓.app "$stage/咔嚓.app"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -volname '咔嚓 1.0.2' -srcfolder "$stage" -format UDZO -ov build/咔嚓-1.0.2.dmg
hdiutil verify build/咔嚓-1.0.2.dmg | tail -1
du -h build/咔嚓-1.0.2.dmg
