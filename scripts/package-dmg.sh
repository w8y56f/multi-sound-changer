#!/bin/bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
build_dir="$root/build"
configuration=Release
product="Multi Sound Changer"
if [[ "${1:-}" == --debug ]]; then
    configuration=Debug
    product="Multi Sound Changer Debug"
    shift
fi
mkdir -p "$build_dir"
work_dir=$(mktemp -d "$build_dir/package.XXXXXXXX")
app="$build_dir/Build/Products/$configuration/$product.app"
mount="$work_dir/mount"
mounted=false
cleanup() {
    if $mounted; then
        hdiutil detach -quiet "$mount" || return
    fi
    rm -rf "$work_dir"
}
trap cleanup EXIT

if [[ "$configuration" == Debug ]]; then
    xcodebuild -quiet -project "$root/MultiSoundChanger.xcodeproj" \
        -scheme MultiSoundChanger -configuration Debug \
        -destination 'generic/platform=macOS' -derivedDataPath "$build_dir" \
        ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO "$@" build
else
    bash "$root/scripts/build-release.sh" "$@"
fi
info="$app/Contents/Info.plist"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$info")
executable=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$info")
[[ "$version" =~ ^[0-9]+(\.[0-9]+){1,2}$ ]] || { printf 'Invalid app version: %s\n' "$version" >&2; exit 1; }
xcrun lipo "$app/Contents/MacOS/$executable" -verify_arch arm64 x86_64
xcrun lipo "$app/Contents/MacOS/$executable" -archs
codesign --verify --deep --strict "$app"
test -s "$app/Contents/Resources/BuildRevision.txt"

payload="$work_dir/payload"
mkdir "$payload"
ditto "$app" "$payload/$(basename "$app")"
ln -s /Applications "$payload/Applications"

name="MultiSoundChanger-$version-universal.dmg"
if [[ "$configuration" == Debug ]]; then
    build=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$info")
    [[ "$build" =~ ^[0-9]+$ ]]
    name="MultiSoundChanger-debug-$version-$build-universal.dmg"
fi
hdiutil create -quiet -fs APFS -volname 'Multi Sound Changer' \
    -srcfolder "$payload" -format UDZO "$work_dir/$name"
hdiutil verify -quiet "$work_dir/$name"
mkdir "$mount"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$mount" "$work_dir/$name"
mounted=true
codesign --verify --deep --strict "$mount/$(basename "$app")"
hdiutil detach -quiet "$mount"
mounted=false
mv -f "$work_dir/$name" "$build_dir/$name"
printf '%s\n' "$build_dir/$name"
