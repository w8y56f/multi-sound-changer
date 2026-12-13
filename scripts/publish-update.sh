#!/bin/bash
set -euo pipefail

if [[ $# != 3 || ( "$1" != upload && "$1" != feed ) ]]; then
    echo "Usage: $0 {upload|feed} path/to/release.dmg path/to/release-notes.txt" >&2
    exit 2
fi
step=$1
dmg=$2
notes=$3
repo=w8y56f/multi-sound-changer
branch=appcast
feed_url="https://raw.githubusercontent.com/$repo/$branch/appcast.xml"
account=multi-sound-changer-release
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
mount="$work/mount"
mkdir "$mount"
mounted=false
cleanup() {
    if $mounted; then
        hdiutil detach -quiet "$mount" || return
    fi
    rm -rf "$work"
}
trap cleanup EXIT

hdiutil verify -quiet "$dmg"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$mount" "$dmg"
mounted=true
app="$mount/Multi Sound Changer.app"
codesign --verify --deep --strict "$app"
info="$work/Info.plist"
cp "$app/Contents/Info.plist" "$info"
hdiutil detach -quiet "$mount"
mounted=false
read_plist() { /usr/libexec/PlistBuddy -c "Print :$1" "$info"; }
version=$(read_plist CFBundleShortVersionString)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ $(read_plist CFBundleIdentifier) == com.stone.multisoundchanger ]]
[[ $(read_plist SUFeedURL) == "$feed_url" && $(read_plist SURequireSignedFeed) == true ]]
name="MultiSoundChanger-$version-universal.dmg"
[[ $(basename "$dmg") == "$name" ]]
[[ -s "$notes" ]]
tag="v$version"
release_url="https://github.com/$repo/releases/tag/$tag"
url="https://github.com/$repo/releases/download/$tag/$name"

if [[ "$step" == upload ]]; then
    if ! gh release view "$tag" --repo "$repo" >/dev/null 2>&1; then
        gh release create "$tag" "$dmg" --repo "$repo" --verify-tag \
            --title "Multi Sound Changer $version" --notes-file "$notes"
    else
        assets=$(gh release view "$tag" --repo "$repo" --json assets --jq '.assets[].name')
        if ! grep -Fxq "$name" <<<"$assets"; then
            gh release upload "$tag" "$dmg" --repo "$repo"
        fi
    fi
fi

# Read the same public download that Sparkle will use. Never replace a published
# asset when it differs from the original local artifact.
curl -fsSL --retry 5 --retry-all-errors --max-time 120 "$url" -o "$work/$name"
digest() { shasum -a 256 "$1" | cut -d ' ' -f 1; }
local_sha=$(digest "$dmg")
remote_sha=$(digest "$work/$name")
if [[ "$local_sha" != "$remote_sha" ]]; then
    echo "Release download SHA-256 mismatch (local $local_sha, GitHub $remote_sha)." >&2
    exit 1
fi
printf 'Verified GitHub download SHA-256 %s\n' "$remote_sha"
[[ "$step" == feed ]] || exit 0

: "${SPARKLE_BIN:?Set SPARKLE_BIN to the bin directory from Sparkle 2.10.1}"
[[ $("$SPARKLE_BIN/generate_keys" --account "$account" -p) == "$(read_plist SUPublicEDKey)" ]]
branches=$(gh api "repos/$repo/branches" --paginate --jq '.[].name')
branch_exists=false
previous=()
file_sha=()
if grep -Fxq "$branch" <<<"$branches"; then
    branch_exists=true
    tree=$(gh api "repos/$repo/git/trees/$branch" --jq '.tree[].path')
    if grep -Fxq appcast.xml <<<"$tree"; then
        gh api "repos/$repo/contents/appcast.xml?ref=$branch" > "$work/previous.json"
        jq -r .content "$work/previous.json" | base64 -D > "$work/previous.xml"
        previous=(--previous "$work/previous.xml")
        file_sha=(-f "sha=$(jq -er .sha "$work/previous.json")")
    fi
fi
python3 "$root/scripts/make-appcast.py" --info "$info" --archive "$work/$name" --notes "$notes" \
    --url "$url" --release-url "$release_url" --account "$account" \
    --sign-update "$SPARKLE_BIN/sign_update" --output "$work/appcast.xml" ${previous[@]+"${previous[@]}"}

if ! $branch_exists; then
    base=$(gh api "repos/$repo/git/ref/tags/$tag" --jq .object.sha)
    # The published tag may be annotated.
    if [[ $(gh api "repos/$repo/git/ref/tags/$tag" --jq .object.type) == tag ]]; then
        base=$(gh api "repos/$repo/git/tags/$base" --jq .object.sha)
    fi
    gh api --method POST "repos/$repo/git/refs" -f ref="refs/heads/$branch" -f sha="$base" >/dev/null
fi

if [[ ! -f "$work/previous.xml" ]] || ! cmp -s "$work/previous.xml" "$work/appcast.xml"; then
    gh api --method PUT "repos/$repo/contents/appcast.xml" -f branch="$branch" \
        -f message="Publish update for $tag" -f "content=$(base64 -i "$work/appcast.xml")" ${file_sha[@]+"${file_sha[@]}"} >/dev/null
fi

# Verify the exact fixed URL, without a cache-busting query string.
for ((attempt = 1; attempt <= 24; attempt++)); do
    if curl -fsSL --max-time 15 "$feed_url" -o "$work/public.xml" &&
        cmp -s "$work/appcast.xml" "$work/public.xml"; then
        "$SPARKLE_BIN/sign_update" --account "$account" --verify "$work/public.xml"
        printf 'Verified public appcast for %s\n' "$tag"
        exit 0
    fi
    sleep 10
done
echo "The fixed public feed has not caught up. Retry the feed step after GitHub CDN propagation." >&2
exit 1
