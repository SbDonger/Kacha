#!/bin/bash
# These negative cases must never replace a good build or touch a signing key.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d "$PWD/build/signing-test.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
cp build.sh Icon.swift Info.plist "$work"
mkdir "$work/docs"
cp docs/IconSource.png docs/StatusIcon.png docs/StatusIcon@2x.png "$work/docs/"
ditto Sources "$work/Sources"
mkdir "$work/build"
ditto build/咔嚓.app "$work/build/咔嚓.app"
cd "$work"
app=build/咔嚓.app
before=$(shasum -a 256 "$app/Contents/MacOS/Kacha")
export KACHA_PREVIOUS_APP="$work/$app"
if KACHA_REQUIRE_IDENTITY=1 KACHA_SIGN_IDENTITY=- bash build.sh >log 2>&1; then
  echo "FAIL: mandatory identity check ignored" >&2; exit 1
fi
grep -q KACHA_SIGN_IDENTITY log
if KACHA_SIGN_IDENTITY="absent-$(uuidgen)" bash build.sh >log 2>&1; then
  echo "FAIL: unexpected certificate fallback" >&2; exit 1
fi
grep -q 'absent-' log
[[ $(shasum -a 256 "$app/Contents/MacOS/Kacha") == "$before" ]]
codesign --verify --strict "$app"
echo "PASS: mandatory and missing identity failures leave the last build intact"
