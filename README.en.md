# Multi Sound Changer

[简体中文](README.md)

Multi Sound Changer is a macOS menu bar app for switching the default microphone and speakers and adjusting each supported member of a Multi-Output Device independently.

## Run

Requires macOS 13 or later and Xcode. Open `MultiSoundChanger.xcodeproj`, select the `MultiSoundChanger` scheme, and press **⌘R**. Click the speaker icon in the menu bar.

## Use

- Choose the macOS default devices under **Output** and **Input**.
- To record through BlackHole, create a Multi-Output Device with BlackHole and your speakers in **Audio MIDI Setup**, then select it under **Output**.
- Adjust your speakers under **Output Members**. Each speaker with a writable volume control gets its own slider. BlackHole is marked **Recording · Protected**, and the app leaves its volume alone. Devices without a writable volume control show **Volume unavailable**.
- Click the gear in the menu bar panel and use **Settings → General** to configure launch at login. Move the app to **Applications** before enabling **Open at Login**.
- Click **About** in the menu bar panel or open **Settings → About** to see the version and build-time Git commit ID. Uncommitted changes add a `-dirty` suffix.

To check your setup in OBS, play a steady audio source and watch the BlackHole meter while moving the speaker slider.

Current version **1.1.0**. Powered by Stone Wang.

## In-app updates

Choose **Check for Updates…** in the menu bar panel or **Check Now** in **Settings → About**. Automatic checks are on by default and can be changed in About. When an update is available, review the notes before downloading and installing it. If you use 1.0.0 or earlier, quit the old app and replace it in Applications with 1.1.0 from GitHub Releases. Your settings carry over.

[GitHub Releases](https://github.com/w8y56f/multi-sound-changer/releases)

## Package

Run `bash scripts/package-dmg.sh` from the project root. It creates `build/MultiSoundChanger-<version>-universal.dmg` with Apple Silicon and Intel slices.

See the [release guide](docs/releases.md) for signing, publishing the appcast, and local testing.

From the project root, run `bash scripts/build-release.sh` to build Release, then run `open "build/Build/Products/Release/Multi Sound Changer.app"`. DMG packaging uses the same Release app.

In **Settings → General**, choose **Appearance** (System, Light, Dark, default System) and **Language** (System, English, or 中文, default System). Use **Menu Bar Icon** to choose from four styles. The default is the speaker with a cutout M. These preferences apply immediately and persist across launches.

## Volume shortcuts

Open **Settings → General → Volume Shortcuts** to record up to two sets of Increase Volume / Decrease Volume shortcuts. On a fresh install, Group 1 uses ⌃⌥⇧⌘↑ / ⌃⌥⇧⌘↓, and Group 2 uses ⌃⇧↑ / ⌃⇧↓. Each shortcut can be set independently. Both groups share the same step size. Include Command, Control or Option; Escape cancels and × clears. Bindings persist and registration conflicts are reported. Step defaults to 5 percentage points (range 1–20).

Shortcuts follow the current default output and adjust its writable members, skipping BlackHole and unsupported devices. Every participating device receives the same delta; the entire group stops when any member reaches either boundary. For example, 50% / 30% becomes 55% / 35%, with an upper limit of 100% / 80%. Manual slider edits establish a new balance. Levels belong to physical devices and are not reset when switching groups.

Optional feedback displays each device's actual level without taking focus. It stays visible during consecutive adjustments and dismisses 1.2 seconds after the last one. Feedback Position offers Center, Lower Center (default), and Bottom. Configure BetterAndBetter to send the same shortcuts; synthetic-key compatibility needs local testing. The app must remain running. Failed group writes trigger best-effort rollback and display freshly read levels.

Boundary tests: `swiftc -module-cache-path /tmp/msc-module-cache MultiSoundChanger/LinkedVolume.swift Tests/LinkedVolumeTests.swift -o /tmp/msc-tests && /tmp/msc-tests`.
