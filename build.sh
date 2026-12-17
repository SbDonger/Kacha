#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
identity=${KACHA_SIGN_IDENTITY:--}
previous=${KACHA_PREVIOUS_APP:-/Applications/咔嚓.app}

if [[ $identity == - ]]; then
  echo "本机临时签名。升级可能需要重新允许屏幕录制。" >&2
  if [[ ${KACHA_REQUIRE_IDENTITY:-0} == 1 ]]; then
    echo '构建要求固定签名，请设置 KACHA_SIGN_IDENTITY。' >&2
    exit 1
  fi
  if [[ -d "$previous" ]]; then
    signature=$(codesign -dv "$previous" 2>&1)
    if ! grep -q '^Signature=adhoc$' <<<"$signature"; then
      echo "已安装版本使用证书签名。请指定原签名身份，避免退回临时签名。" >&2
      exit 1
    fi
  fi
fi
stage=$(mktemp -d "$PWD/build/compile.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT
app="$stage/咔嚓.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Info.plist "$app/Contents/"
if [[ ! -e build/Kacha.icns || Icon.swift -nt build/Kacha.icns || docs/IconSource.svg -nt build/Kacha.icns ]]; then
  swift Icon.swift
  iconutil -c icns build/Kacha.iconset
fi
cp build/Kacha.icns "$app/Contents/Resources/"
cp docs/StatusIcon.png docs/StatusIcon@2x.png "$app/Contents/Resources/"
swiftc -swift-version 5 -target arm64-apple-macos14 -O -whole-module-optimization Sources/*.swift -o "$app/Contents/MacOS/Kacha"
# Never retry a failed certificate signature with an ad hoc signature.
codesign --force --sign "$identity" "$app"
codesign --verify --strict "$app"
if [[ -d "$previous" ]]; then
  requirement=$(codesign -dr - "$previous" 2>&1 | sed -n 's/^\(# \)\{0,1\}designated => //p')
  if [[ -n $requirement ]] && codesign --verify --strict -R="$requirement" "$app" 2>/dev/null; then
    echo "新构建符合已安装版本的签名身份要求。"
  else
    echo "新构建与已安装版本的签名身份不匹配。请在升级前保存贴图，升级后核对授权。" >&2
  fi
fi
# Do not touch a previously built app until the new signature verifies.
ditto "$app" build/咔嚓.app
codesign --verify --strict build/咔嚓.app
plutil -extract CFBundleShortVersionString raw build/咔嚓.app/Contents/Info.plist
