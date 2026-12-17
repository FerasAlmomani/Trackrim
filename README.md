# Trackrim

Turn the four edges of your MacBook trackpad into sliders.

| Edge | Slide | Tap |
| --- | --- | --- |
| Right | Volume | Mute / unmute |
| Left | Screen brightness | – |
| Bottom | Keyboard backlight | – |
| Top | Seek video (left / right) | Play / pause |

Free, local, no account, no network access. Six colour themes (Classic, Vivid, Sunset, Ocean, Forest, Graphite).

## Compatibility

One Universal 2 build runs natively on **Intel** (x86_64, for example a MacBook Pro with a Core i9) and on **Apple silicon** (M1, M2, M3, M4, M5). It needs macOS 13 or later and a MacBook trackpad (an external Magic Trackpad also works).

Built and run on an Intel Core i9 MacBook Pro. The arm64 half of the Universal build compiles and is code-signed but has not yet been tested on Apple silicon hardware by the author. Reports are welcome in the issues.

## Install

1. Download the ZIP from the Releases page and unzip it.
2. Move `Trackrim.app` to Applications.
3. The build is ad-hoc signed and not notarized, so the first launch needs: right-click the app, choose **Open**, then **Open** again. If macOS still blocks it, run `xattr -dr com.apple.quarantine /Applications/Trackrim.app`.
4. Grant **Accessibility** access when asked (System Settings → Privacy & Security → Accessibility). It is used for the seek and play/pause keys and to keep the pointer still while you slide. Volume, brightness and keyboard light work without it.

Trackrim lives in the menu bar. Open **Settings…** to choose which edges are active, the theme, edge width, sensitivity, the palm guard, the on-screen indicator and launch at login.

## How it works

- Raw finger positions come from the private `MultitouchSupport` framework.
- A gesture only starts when one finger lands inside an edge zone, so normal pointing, scrolling and multi-finger gestures are not affected. A second finger cancels it.
- **Palm guard:** edges are ignored for 0.8 s after any key press, and a key press during a gesture cancels it. The app only asks the system how long ago the last key was pressed; it never sees which key.
- Volume uses CoreAudio. Brightness uses `DisplayServices`. Keyboard light uses `CoreBrightness`. Play/pause is the media key and seek sends the arrow keys.
- Hardened Runtime, no network code. Because it relies on private frameworks it cannot be sold through the Mac App Store, and a future macOS release may change them.

## Build the app

Needs Xcode command-line tools.

```sh
./scripts/test.sh                 # gesture engine tests
./app/build.sh                    # builds build/Trackrim.app (arm64 + x86_64)
./scripts/package.sh              # builds dist/Trackrim-<version>.zip and its SHA-256
```

## Website

The site in `web/` is a zero-dependency static generator. Every text, page, FAQ entry, theme colour and menu link lives in `web/content/*.json`, so editing the site means editing JSON and rebuilding. See [docs/EDITING.md](docs/EDITING.md).

```sh
node web/build.mjs               # writes site/
node scripts/preview.mjs         # preview at http://localhost:8765 with the production CSP headers
```

It has 10 pages (home, features, how it works, compatibility, privacy, download, FAQ, troubleshooting, changelog, about), light, dark and automatic appearance, and six colour themes. Netlify runs `node web/build.mjs` and publishes `site/` (see `netlify.toml`). The canonical URL, sitemap and social tags use Netlify's `URL` variable automatically, so no custom domain is required.

© 2026 SDE Feras Almomani. All rights reserved.
