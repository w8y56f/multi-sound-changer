# Release and update Multi Sound Changer

Release keeps the bundle identifier `com.stone.multisoundchanger`. The app reads
`https://raw.githubusercontent.com/w8y56f/multi-sound-changer/appcast/appcast.xml`.
The `appcast` branch holds the published feed. Each enclosure points to an
immutable, versioned GitHub Releases DMG.

1. Set `MARKETING_VERSION` to the intended release and increase
   `CURRENT_PROJECT_VERSION` in the Xcode project. Use an integer greater than
   every build in the production appcast.
2. Get the `bin` directory from the pinned Sparkle 2.10.1 release and set
   `SPARKLE_BIN` to its absolute path. The production signing key is in the
   release operator's Keychain under Sparkle account `multi-sound-changer-release`.
   Confirm that `generate_keys --account multi-sound-changer-release -p`
   prints the Release public key from the project. Authorize `sign_update` when
   macOS prompts for access to that Keychain item. Keep the private key in the
   Keychain and back it up securely for future releases.
3. Write UTF-8 plain-text release notes. For ad hoc releases, state that Apple
   has not notarized the application. Sparkle uses Ed25519 to authenticate the
   feed and the exact DMG bytes before extraction. Apple notarization is a
   separate distribution step.
4. Build with `bash scripts/package-dmg.sh`. It checks both executable slices,
   verifies the disk image, and mounts it to verify the nested code signatures.
   Push the Git tag for the source used to build the release before uploading.
5. Run the following steps with the same DMG and notes file. The upload step
   creates or reuses the GitHub Release and verifies SHA-256 using the public
   asset URL. The feed step downloads and verifies the asset again, adds the
   signed item, preserves older compatible entries, and verifies the exact
   public URL used by the app.

   ```sh
   bash scripts/publish-update.sh upload build/MultiSoundChanger-1.1.0-universal.dmg /path/to/release-notes.txt
   bash scripts/publish-update.sh feed build/MultiSoundChanger-1.1.0-universal.dmg /path/to/release-notes.txt
   ```

   If signing, feed publishing, or CDN verification fails, rerun only the
   `feed` command with the original files. The script compares the exact
   fixed URL without a query string and retries while GitHub's CDN catches up.
   An existing release asset with a different hash stops publication. An
   existing feed entry for the same build must match before it can be reused.

Users of versions without an updater must quit the old app and replace it in
Applications with 1.1.0 from GitHub Releases. The production bundle identifier
lets the replacement read their existing preferences.

## Local updater testing

Debug uses `com.stone.multisoundchanger.debug`, the
`multi-sound-changer-debug` Keychain account, and the signed loopback feed at
`http://127.0.0.1:8765/appcast.xml`. For a different development machine, generate
a local key with `generate_keys --account multi-sound-changer-debug` and supply
its public key to both builds with the `UPDATE_PUBLIC_KEY=…` Xcode build setting.

```sh
bash scripts/package-dmg.sh --debug CURRENT_PROJECT_VERSION=101 MARKETING_VERSION=1.1.0
bash scripts/package-dmg.sh --debug CURRENT_PROJECT_VERSION=102 MARKETING_VERSION=1.1.1
mkdir -p build/update-test/feed
cp build/MultiSoundChanger-debug-1.1.1-102-universal.dmg build/update-test/feed/
python3 scripts/make-appcast.py \
  --info "build/Build/Products/Debug/Multi Sound Changer Debug.app/Contents/Info.plist" \
  --archive build/update-test/feed/MultiSoundChanger-debug-1.1.1-102-universal.dmg \
  --notes /path/to/test-notes.txt --output build/update-test/feed/appcast.xml \
  --url http://127.0.0.1:8765/MultiSoundChanger-debug-1.1.1-102-universal.dmg \
  --release-url http://127.0.0.1:8765/ --account multi-sound-changer-debug \
  --sign-update "$SPARKLE_BIN/sign_update"
python3 -m http.server 8765 --bind 127.0.0.1 --directory build/update-test/feed
```

Copy build 101 from its DMG to a writable test directory, eject the DMG,
and launch the copy. Test from About, including disabling auto-checks in the
offer and choosing Later. Check again, install, and confirm that a new process
launches from the same path with build 102 and the previous settings. Check the
server log across rapid restarts to verify scheduling. To exercise failures,
stop the loopback server, edit a signed feed without re-signing, or re-sign
test feeds with a missing enclosure, an invalid enclosure signature, or a
minimum system version above the test Mac's. Keep these fixtures in the
isolated local feed.
