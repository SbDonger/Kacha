#!/bin/bash
# Exercise the real packager with a failing disk image utility in a disposable copy.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d "$PWD/build/package-test.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/bin" "$work/build"
ditto build/咔嚓.app "$work/build/咔嚓.app"
cp package.sh Info.plist "$work"
cd "$work"
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
artifact="build/咔嚓-$version.dmg"
echo previous > "$artifact"
cat > bin/hdiutil <<'MOCK'
#!/bin/bash
set -eu
echo "$1" >> calls
case "$1" in
  create)
    [[ $FAILURE != create ]] || exit 23
    echo unverified > "${!#}" ;;
  verify)
    echo "simulated verification"
    [[ $FAILURE != verify ]] || exit 42 ;;
  *) exit 24 ;;
esac
MOCK
chmod +x bin/hdiutil
export PATH="$PWD/bin:$PATH"
for failure in verify create; do
  : >calls
  if FAILURE=$failure bash package.sh >log 2>&1; then
    echo "FAIL: ignored $failure failure" >&2; exit 1
  fi
  grep -qx "$failure" calls
  grep -qx previous "$artifact"
  echo "PASS: $failure failure rejected, previous DMG preserved"
done
: >calls
echo invalid >> build/咔嚓.app/Contents/Resources/Kacha.icns
if FAILURE=none bash package.sh >log 2>&1; then
  echo "FAIL: damaged signature accepted" >&2; exit 1
fi
[[ ! -s calls ]]
grep -qx previous "$artifact"
echo "PASS: rejected modified app before packaging"
