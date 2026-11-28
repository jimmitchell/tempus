# Tempus

A macOS screensaver: a minimalist analog clock that floats slowly across all
of your displays.

- Light ticks and hands on black, with a red second hand that sweeps smoothly.
- The clock crosses from one monitor to the next where they touch, and bounces
  off any edge that has no screen beyond it, so it never drifts into areas no
  display shows.
- **Options** in System Settings has sliders for:
  - **Clock size:** the default is one-third of your shortest screen's height.
  - **Speed:** set in clock radii per second (the default is 0.3), so the
    float looks the same at any clock size.

## Download

1. Download **Tempus-x.y.zip** from the
   [latest release](https://github.com/jimmitchell/tempus/releases/latest).
2. Unzip it and double-click **Tempus.saver**. macOS asks whether to install
   it for you only or for all users.
3. Choose **Tempus** in System Settings > Screen Saver, and click **Options**
   to set the clock's size and speed.

Tempus is signed with Developer ID and notarized by Apple, and runs on macOS 13
or later on Apple silicon and Intel Macs.

## Build and install

Requires Xcode. `make project` also requires [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
make install     # build a universal Release, copy to ~/Library/Screen Savers
make test        # run the motion tests
make preview     # run it full-screen on every display; any key or click quits
make project     # regenerate Tempus.xcodeproj after editing project.yml
make uninstall
```

Then choose **Tempus** in System Settings > Screen Saver.

## Release

Releases are signed and notarized on a Mac that has the Developer ID
certificate and a notarytool keychain profile:

```sh
# Bump MARKETING_VERSION in project.yml and commit, then:
make release NOTARY_PROFILE=<profile>   # build, sign, notarize, tag, publish
make dist NOTARY_PROFILE=<profile>      # same, but stop before tagging and publishing
```

`scripts/release.sh` checks the signature, staples the notarization ticket,
and uploads `Tempus-<version>.zip` to a new GitHub release.

`make install` restarts `legacyScreenSaver` because macOS otherwise keeps
running an older build it has already loaded.

## How it works

macOS creates a separate screensaver view for each display, and those views
don't share state. To keep them in agreement, the clock's path is
deterministic. Every view starts from midnight with a direction seeded from
the date, simulates the same bounces in global desktop coordinates, and draws
only the part of the clock that lands on its own screen.

| File | Role |
| --- | --- |
| `Tempus/TempusView.swift` | The `ScreenSaverView`: timing, coordinates, drawing only what changed |
| `Tempus/Drift.swift` | The travel region built from screen frames, plus bounce simulation |
| `Tempus/ClockFace.swift` | Draws the face; proportions measured from the reference image |
| `Tempus/ClockLayout.swift` | Clock radius and speed for a set of screens |
| `Tempus/Preferences.swift`, `ConfigureSheet.swift` | Size and speed settings, and the Options sheet |
| `Tools/preview.swift` | The `make preview` tool: hosts the screensaver full-screen on every display |
