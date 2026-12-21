<p align="center">
  <img src="web/static/assets/icon.png" width="128" height="128" alt="Trackrim icon">
</p>

<h1 align="center">Trackrim</h1>

<p align="center">
  <strong>Turn the four edges of your MacBook trackpad into sliders for volume, brightness, keyboard light and video.</strong>
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/platform-macOS%2013%2B-black?logo=apple">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-5-F05138?logo=swift&logoColor=white">
  <img alt="Universal 2" src="https://img.shields.io/badge/Universal%202-Intel%20%7C%20Apple%20silicon-555">
  <a href="https://github.com/FerasAlmomani/Trackrim/releases/latest"><img alt="Release" src="https://img.shields.io/github/v/release/FerasAlmomani/Trackrim"></a>
  <img alt="License" src="https://img.shields.io/badge/license-all%20rights%20reserved-lightgrey">
</p>

<p align="center">
  <a href="https://trackrim.netlify.app">Website</a> ·
  <a href="https://github.com/FerasAlmomani/Trackrim/releases/latest">Download</a> ·
  <a href="docs/EDITING.md">Editing the site</a>
</p>

---

## Features

Each control can go on **any edge**. This is the default layout:

| Edge | Slide | Tap |
| --- | --- | --- |
| Right | Volume | Mute / unmute |
| Left | Screen brightness | – |
| Bottom | Keyboard backlight | – |
| Top | Seek video (left / right) | Play / pause |

- **Menu bar app**: no Dock icon, no window in the way.
- **Doesn't interfere with normal use**: a gesture only starts when a single finger lands inside an edge zone. Pointing, scrolling and multi-finger gestures behave as usual, and a second finger cancels the gesture.
- **Palm guard**: edges are ignored for 0.8 s after any key press, and typing during a gesture cancels it.
- **On-screen indicator** (HUD) while you slide, with six colour themes: Classic, Vivid, Sunset, Ocean, Forest, Graphite.
- **Configurable**: put any control on any edge (or switch an edge off), adjust edge width and sensitivity, toggle taps, the cursor freeze, the HUD and launch at login, from Settings or the menu bar.
- **Free and local**: no account, no telemetry, no network code.

## Compatibility

- macOS 13 Ventura or later
- MacBook built-in trackpad or an external Magic Trackpad
- One Universal 2 build runs natively on **Intel** (x86_64) and **Apple silicon** (arm64)

Developed and tested on an Intel Core i9 MacBook Pro. The arm64 slice compiles and is code-signed but has not yet been tested on Apple silicon hardware. Reports are welcome in the [issues](https://github.com/FerasAlmomani/Trackrim/issues).

## Install

1. Download the ZIP from the [latest release](https://github.com/FerasAlmomani/Trackrim/releases/latest) and unzip it.
2. Move `Trackrim.app` to **Applications**.
3. The build is ad-hoc signed and not notarized, so on first launch right-click the app, choose **Open**, then **Open** again. If macOS still blocks it:
   ```sh
   xattr -dr com.apple.quarantine /Applications/Trackrim.app
   ```
4. Grant **Accessibility** access when asked (System Settings → Privacy & Security → Accessibility). It is used for the seek and play/pause keys and to keep the pointer still while you slide. Volume, brightness and keyboard light work without it.

Trackrim lives in the menu bar. Click its icon, then **Edges**, to put volume, brightness, keyboard light or seek on any edge (or switch an edge off), and to flip the options and theme. **Settings…** has the same choices in four tabs: Edges, Gestures (tap actions, edge width, sensitivity, palm guard, pointer freeze), Appearance (theme, on-screen indicator) and General (launch at login, status).

## Build from source

Requires the Xcode command-line tools.

```sh
./scripts/test.sh      # gesture engine unit tests
./app/build.sh         # builds build/Trackrim.app (arm64 + x86_64)
./scripts/package.sh   # builds dist/Trackrim-<version>.zip and its SHA-256
```

## Architecture

```
app/
  main.swift           app delegate, menu bar item, wiring
  Multitouch.swift     bridge to the private MultitouchSupport framework (raw finger positions)
  GestureEngine.swift  pure state machine: touches -> began / slid / tapped / ended events
  InputGuard.swift     palm guard (time since last key press) and cursor freeze
  SystemControls.swift CoreAudio volume, DisplayServices brightness, CoreBrightness keyboard light
  Actions.swift        maps gesture events to system controls and media / arrow keys
  HUD.swift            on-screen slider indicator
  SettingsView.swift   SwiftUI settings window
  Preferences.swift    UserDefaults-backed settings, thread-safe snapshot for the touch thread
  Theme.swift          colour themes
tests/main.swift       gesture engine tests (no Xcode project needed)
web/                   zero-dependency static site generator for trackrim.netlify.app
```

`GestureEngine` has no AppKit dependencies, so it is unit tested directly with `swiftc`.

Because Trackrim relies on private frameworks (`MultitouchSupport`, `DisplayServices`, `CoreBrightness`) it cannot be distributed through the Mac App Store, and a future macOS release may change them. The app is built with the Hardened Runtime.

## Privacy

- No network code, no analytics, no account.
- The palm guard asks the system only *how long ago* the last key was pressed. It never sees which key.
- Settings are stored locally in `UserDefaults`.

## Website

The site in `web/` is a zero-dependency static generator. All text, pages, FAQ entries, theme colours and menu links live in `web/content/*.json`. See [docs/EDITING.md](docs/EDITING.md).

```sh
node web/build.mjs           # writes site/
node scripts/preview.mjs     # preview at http://localhost:8765 with the production CSP headers
```

Netlify runs `node web/build.mjs` and publishes `site/` (see `netlify.toml`).

## Roadmap

- Verify and tune on Apple silicon hardware
- Developer ID signing and notarization

## Author

Built by [Feras Almomani](https://github.com/FerasAlmomani).

© 2026 Feras Almomani. All rights reserved.
