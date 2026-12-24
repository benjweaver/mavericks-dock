---
name: verify
description: Build and check the Mavericks Dock package, compile its UIKit fixture, and list the checks that need a device. Use before committing a code change, and when asked to verify a change to this project.
---

# Verify Mavericks Dock

This is a Theos tweak for SpringBoard, not an Xcode app. "Verified" means the package
builds with no warnings and passes its checks, the UIKit fixture passes in a Simulator,
and hooked behavior has been seen on a jailbroken test device.

## Build and check

Needs Xcode, Theos with an iOS 16.5 SDK or compatible headers (`$THEOS`, or
`$HOME/theos`), `ldid`, `dpkg`, `xz`, and `shellcheck`. Run from the repository root.

1. `./scripts/build-packages.sh`
   Proves the tweak and preference bundle compile for arm64 and arm64e with `-Werror`,
   and writes a rootless package to `packages/rootless/`. Also read the output for
   linker warnings, which `-Werror` does not catch.
2. `./scripts/check-package.sh`
   Proves the package's control fields, architectures, minimum iOS, code directories,
   injection filter, bundle version, icons, and preference files.
3. `shellcheck scripts/*.sh`
4. `mkdir -p build && xcrun --sdk iphonesimulator clang -target arm64-apple-ios15.0-simulator -fobjc-arc -Wall -Wextra -Werror -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore Tests/UIKit.m -o build/DockFixture`
   Proves the renderer and motion handlers still compile against the fixture.
5. When a Simulator may be used, boot one and run
   `SIMULATOR_ID=<its UDID> ./scripts/test-ui.sh`. It installs a temporary fixture app,
   runs it, and requires a `PASS UIKit` line. Remove the app afterward. This exercises
   drawing and motion with stand-in icons, not Logos hooks or SpringBoard's views.

Run `scripts/artwork.sh` first if the change touches artwork.

## Checks that need a real run

Only on a jailbroken test device the owner has approved for this package, never a
personal daily device. Ask before installing anything. Know how to reach the
jailbreak's safe mode and remove the package first (see the README).

- Both styles, labels on and off, and the main switch restoring the stock Dock with the
  same tap targets.
- A banner bounce, Reduce Motion, icon editing, dragging, and context menus.
- Folders, layout changes, lock and unlock, and reflections with Graviboard if present.
- The Settings page with VoiceOver and larger text, in light and dark, with text
  contrast of at least 4.5:1.

Don't run `scripts/release.sh` or `scripts/stage-sites.sh` to verify a change: they
publish or edit other repositories.

## Report

Say which commands ran and whether each passed, whether there were warnings, whether
the fixture ran or only compiled, which device and iOS version any live check used, and
what was not run. A package check says nothing about device trust or injection.
