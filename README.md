# Tempus

A macOS screen saver: a minimalist analog or digital clock that floats slowly
across all of your displays.

Light ticks and hands on black, with a Swiss Red second hand that sweeps
smoothly. Or a digital clock in Helvetica Light, Regular or Bold, with the
seconds in Swiss Red.
With more than one display, the clock drifts from one to the next wherever
they meet, and bounces off any edge with no screen beyond it, so it never
disappears into an area no display shows.

![The Tempus clock face](Resources/Saver/thumbnail@2x.png)

## Install

1. Download `Tempus-<version>.zip` from the
   [latest release](../../releases/latest) and unzip it.
2. Double-click **Tempus.saver**. System Settings asks whether to install it
   for you or for all users.
3. In System Settings › Screen Saver, choose **Tempus**. Click **Options…**
   to change it.

Releases are signed with a Developer ID and notarized by Apple. Tempus needs
macOS 14 Sonoma or later and runs natively on Apple silicon and Intel Macs. To
remove it, Control-click it in the screen saver list and choose
**Delete "Tempus"**.

### Updating

Screen savers don't update themselves. When a newer version is out, the
Options sheet shows a **Version x.y.z is available** link to the download;
install it the same way, and it replaces the old one. Then quit and reopen
System Settings so the new version loads.

If the old version still shows, log out and back in (or restart your Mac).
macOS keeps a screen saver loaded in the background, and quitting System
Settings doesn't always unload it.

To get an email for each new release, click **Watch › Custom › Releases** at
the top of this page (you need a GitHub account).

## Options

| Option | Choices |
| --- | --- |
| Style | **Analog** (the default) or **Digital** |
| Weight | Digital clock only. **Light** (the default), **Regular** or **Bold** Helvetica |
| Use AM/PM | Digital clock only. On: 12-hour time with AM or PM, such as 9:41:07 PM. Off: 24-hour time, such as 21:41:07 |
| Clock size | From **Small** to **Large**. The analog clock defaults to a third of the height of your shortest display, and the digital clock is sized to match |
| Speed | From **Slow** to **Fast**, measured in clock widths so the float looks the same at any size |

Each time Options opens, it asks GitHub for the latest release. The request
carries nothing but Tempus's version number, and the screen saver never checks
while it's running.

## Features

- **A clean face:** 60 ticks with longer marks at the hours, hour and minute
  hands with short tails, and a thin Swiss Red (#E30613) second hand over a
  matching center dot, drawn as vectors so it stays sharp at any size.
- **Smooth sweep:** every hand moves continuously, paced by each display's own
  refresh rate, including ProMotion.
- **A digital option:** hours, minutes and seconds in Helvetica Light,
  Regular or Bold, with the seconds in the same Swiss Red as the second hand. The colons are raised to sit
  centered on the digits, and the clock keeps the same width as the time
  changes, so it bounces at the same edges all day.
- **Across every display:** the clock floats across your whole display
  arrangement as one desktop, crossing between displays wherever they meet.
  Each display draws its own part of the clock, so a clock straddling two
  displays lines up at the edge.
- **Never lost:** where displays differ in size or are offset, the clock
  bounces off any edge with no screen beyond it.
- **A new path each day:** the path starts each midnight in the middle of the
  main display and heads off in a direction chosen for that day.
- **Gentle on displays:** only the area around the clock is redrawn each frame,
  and the constant motion keeps any one spot from staying lit.

## Building from source

Needs Xcode 16 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`).

```sh
scripts/build.sh            # Debug build of Tempus.saver and Tempus Preview.app
scripts/build.sh Release    # universal (Apple silicon + Intel) build
scripts/install.sh          # build and copy Tempus.saver to ~/Library/Screen Savers
scripts/test.sh             # run the tests
```

After reinstalling, quit and reopen System Settings so the new version loads.

### Making a release

```sh
scripts/release.sh                  # universal build, Developer ID signature, notarization
scripts/release.sh --skip-notarize  # signed only, for a quick check
```

The release goes to `build/dist/Tempus-<version>.zip` with its SHA-256.
The version comes from `MARKETING_VERSION` in `project.yml`.

#### Signing and notarization setup

Releases need two things on the Mac that builds them, set up once:

1. **A Developer ID Application certificate** in your login keychain. Create
   it at [developer.apple.com](https://developer.apple.com/account/resources/certificates/list)
   or in Xcode › Settings › Accounts › Manage Certificates. Check it with:

   ```sh
   security find-identity -v -p codesigning | grep "Developer ID Application"
   ```

2. **A `tempus-notary` keychain profile** for Apple's notary service. Create an
   app-specific password at [account.apple.com](https://account.apple.com) ›
   Sign-In and Security › App-Specific Passwords, then run this in Terminal
   (it prompts for the password):

   ```sh
   xcrun notarytool store-credentials tempus-notary --apple-id <you@example.com> --team-id <TEAMID>
   ```

   `notarytool` checks the credentials with Apple before saving them. To
   confirm the profile works later:

   ```sh
   xcrun notarytool history --keychain-profile tempus-notary
   ```

The credentials live only in your keychain. Nothing in this repository holds
them, and `scripts/release.sh` refers to the profile by name only. Set
`TEMPUS_SIGNING_IDENTITY` or `TEMPUS_NOTARY_PROFILE` to use a different
certificate or profile.

## Preview app

`Tempus Preview.app` runs the same clock in a window, which is faster for
development than going through System Settings.

| Shortcut | Action |
| --- | --- |
| ⌘1 | Desktop layout: every display drawn to scale, with the clock crossing between them |
| ⌘2 | Single screen: the window is the whole world, like the preview in System Settings |
| ⌘] | Fast forward the float 20× (on/off); the hands keep the real time |
| ⌘P | Play on all displays, full screen, as the screen saver does. Any key or click ends it |
| ⌘, | Options |
| ⌃⌘F | Full screen |

In desktop layout, the window title shows which display the clock is on.

The app can also render a single frame to a PNG without opening a window:

```sh
preview="build/Debug/Tempus Preview.app/Contents/MacOS/Tempus Preview"
"$preview" --snapshot face.png --time 10:08:36 --size 1280x720 --scale 2
"$preview" --snapshot desk.png --desktop --after 41000   # your displays, 41,000 s after midnight
"$preview" --snapshot big.png --clock-size 0.6           # a larger clock
"$preview" --snapshot digital.png --style digital --weight bold --ampm --time 21:41:07
```

`Resources/Saver/thumbnail.png` and `thumbnail@2x.png` were made this way, with
`--size 90x58 --clock-size 0.86 --time 10:08:36` and `--scale 1` or `--scale 2`.

## Project layout

| Path | Contents |
| --- | --- |
| `project.yml` | XcodeGen spec; generates `Tempus.xcodeproj` |
| `Sources/Shared` | Analog and digital faces, path and bounces, layout, settings, clock view, Options sheet, update check |
| `Resources/Saver` | Thumbnail for System Settings' screen saver list |
| `Sources/Saver` | `ScreenSaverView` subclass |
| `Sources/Preview` | Preview app, desktop layout view and snapshot mode |
| `Tests` | Tests for the path, layout, digital time, settings and update check |
| `scripts` | Build, install, test and release scripts |

### How the displays stay in step

macOS gives each display its own screen saver view, and the views share
nothing. Each one works out the same path on its own: the path is a pure
function of the display arrangement, the settings and the wall clock, starting
from midnight. Every view simulates the same bounces in desktop coordinates and
draws whatever part of the clock lands on its own display.

The area the clock's center may travel is the bounding box of all displays,
shrunk by half the clock's width and height, minus every area no display
covers, grown by the same amount. The tests run a full day of motion on
mismatched layouts, for both the round analog clock and the wide digital one,
and check that the whole clock stays on real screen area the entire time.

### Notes on the macOS screen saver host

Third-party screen savers run inside Apple's `legacyScreenSaver` process,
which has long-standing bugs. Tempus works around them:

- `stopAnimation()` is often not called when the screen saver ends. Tempus
  also listens for the `com.apple.screensaver.willstop` notification and stops drawing.
- Old view instances are never released, and each session adds more. When a
  new instance starts on a display, older ones on that display stop drawing.

## License

MIT; see [LICENSE](LICENSE).
