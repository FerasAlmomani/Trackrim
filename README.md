# Trackrim

Turn the four edges of your MacBook trackpad into sliders.

| Edge | Slide | Tap |
| --- | --- | --- |
| Right | Volume | Mute / unmute |
| Left | Screen brightness | – |
| Bottom | Keyboard backlight | – |
| Top | Seek video (left / right) | Play / pause |

Free, local, no account, no network access.

## Compatibility

One Universal 2 build runs natively on **Intel** (x86_64, for example MacBook Pro with Core i9) and on **Apple silicon** (M1, M2, M3, M4, M5 and later). It needs macOS 13 or later and a MacBook trackpad (an external Magic Trackpad also works).

## Install

1. Download the ZIP from the Releases page and unzip it.
2. Move `Trackrim.app` to Applications.
3. The build is ad-hoc signed and not notarized, so the first launch needs: right-click the app, choose **Open**, then **Open** again. If macOS still blocks it, run `xattr -dr com.apple.quarantine /Applications/Trackrim.app`.
4. Grant **Accessibility** access when asked (System Settings → Privacy & Security → Accessibility). It is used for the seek and play/pause keys and to keep the pointer still while you slide. Volume, brightness and keyboard light work without it.

Trackrim lives in the menu bar. Open **Settings…** to choose which edges are active, edge width, sensitivity, the on-screen indicator and launch at login.

## How it works

- Raw finger positions come from the private `MultitouchSupport` framework.
- A gesture only starts when one finger lands inside an edge zone, so normal pointing, scrolling and multi-finger gestures are not affected. A second finger cancels it.
- Volume uses CoreAudio. Brightness uses `DisplayServices`. Keyboard light uses `CoreBrightness`. Play/pause is the media key and seek sends the arrow keys.
- Because it relies on private frameworks it cannot be sold through the Mac App Store, and a future macOS release may change them.

## Build

Needs Xcode command-line tools.

```sh
./scripts/test.sh                 # gesture engine tests
./app/build.sh                    # builds build/Trackrim.app (arm64 + x86_64)
./scripts/package.sh              # builds dist/Trackrim-<version>.zip and its SHA-256
```

© 2026 SDE Feras Almomani. All rights reserved.
