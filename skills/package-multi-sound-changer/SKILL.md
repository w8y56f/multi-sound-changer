---
name: package-multi-sound-changer
description: Build the Multi Sound Changer universal macOS DMG and publish it with a signed Sparkle appcast. Use for packaging, DMG creation, or a GitHub release.
---

# Package Multi Sound Changer

Use the packaging steps for local DMG requests. For a GitHub release, also follow the release steps below.

## Packaging

1. From the project root, run `git status --short --untracked-files=normal` before packaging. If status is clean, proceed. If Git status cannot be read, report that the preflight check failed and ask whether to package the current files anyway.
2. If there are staged, unstaged, or untracked changes, summarize them and ask whether to **commit and push the intended changes before packaging** or **package the current working tree directly**. Wait for the answer unless the request already makes that choice. If the user authorized only one of commit or push, ask before performing the other.
3. If the user chooses commit and push, review the changes, commit only the intended files, and verify the push to the configured remote branch before building. If the push fails, report it and ask before proceeding with a local-only build. If the user chooses to package directly, leave the Git state as is and note that the build revision may show `-dirty`.
4. Run `bash scripts/package-dmg.sh`. The script reads the app version and writes `build/MultiSoundChanger-<version>-universal.dmg`. It checks the app signature, the `arm64` and `x86_64` slices, and the DMG checksum before replacing any existing output for that version.
5. Report the DMG path and actual verification results. Running on Intel requires an Intel Mac. The local build uses ad hoc signing.

## GitHub release

1. Before packaging, follow [the release guide](../../docs/releases.md) to check the [production appcast](https://raw.githubusercontent.com/w8y56f/multi-sound-changer/appcast/appcast.xml) and existing GitHub Releases and tags. For a new release, set `MARKETING_VERSION` to the intended new version and set `CURRENT_PROJECT_VERSION` to an integer greater than the current project build and every `sparkle:version` in the production appcast. Update both Xcode configurations in `MultiSoundChanger.xcodeproj/project.pbxproj`. Resolve any failure to read the feed before choosing the build number.
2. Include the version changes in the release commit and build the DMG from that commit using the packaging steps above. Verify that the app inside the DMG has the intended `CFBundleShortVersionString` and `CFBundleVersion`. Push the matching `v<version>` tag for that commit before uploading the DMG.
3. Prepare UTF-8 plain-text release notes and set `SPARKLE_BIN` to the Sparkle tools directory specified in the release guide. Use the existing `multi-sound-changer-release` signing key. Run both commands with the same DMG and notes.

   ```sh
   bash scripts/publish-update.sh upload "$DMG" "$NOTES"
   bash scripts/publish-update.sh feed "$DMG" "$NOTES"
   ```

4. Wait for `Verified public appcast for v<version>`. Confirm that the signed appcast on the `appcast` branch is visible at the app's fixed URL and that its release entry has the expected `sparkle:shortVersionString`, `sparkle:version`, and DMG download URL. Report the Release link, version, build number, and feed verification result.
5. If the upload succeeded and the feed step failed, retry only `feed` with the original DMG and notes. If it still fails, report that the GitHub download is available and app update detection is pending.
