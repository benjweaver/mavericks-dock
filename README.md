# Mavericks Dock

A SpringBoard tweak for standard rootless jailbreaks. Choose the pale, angled
OS X Mavericks shelf with running-app lights or the darker iOS 6 shelf with
app names. Both reflect the current icon images. The tweak draws its glass
locally, has no networking code or telemetry, and leaves SpringBoard in charge
of layout and hit testing.

Compare [Mavericks](Site/mavericks.png) and [iOS 6](Site/classic.png) on the
[XS Max Home Screen](Depiction/screenshots/mavericks-dock-home.jpg), or see the
[iOS 6 shelf without labels](Site/unlabeled.png). Visual references
include the [Mavericks comparison](https://www.iclarified.com/images/news/41384/183763/183763.png)
and [iPhone 5 Home Screen](https://www.ixbt.com/td/iphone-5-test/iphone5-screens/iphone5-screenshot.jpg).

## Install and test

Add [apt.benjweaver.dev](https://apt.benjweaver.dev/) in Sileo or Zebra,
install **Mavericks Dock**, and respring. You can also download the rootless
package from [GitHub Releases](https://github.com/benjweaver/mavericks-dock/releases).
Open **Settings → Mavericks Dock**. **Mavericks Dock Labels** and **iOS 6 Dock
Labels** show app names on each shelf, independently of reflections. **Dark
Mavericks Shelf** makes the pale glass dark, and **Dark Only in Dark Mode** lets
it follow the system. **Dark Only with Dark Icons** follows your icons instead.
**Glassy Mavericks Shelf** is see-through and takes the color of tinted icons;
**Glassy Only with Glass Icons** keeps it for Clear and Tinted icons. **iOS 6
Font for All Icons** changes the names everywhere. Each shelf has its own switch
for running lights, which is off for iOS 6. Changes apply when you return Home.
Disable the main switch to restore the original background. To remove the tweak, uninstall Mavericks Dock and respring.
If SpringBoard cannot stay up, disable tweak injection using the jailbreak’s
safe mode, remove dev.benjweaver.mavericksdock, and respring.

- Use a banner from an app with its own Dock icon. Only the request section
  identifier is used. A badge update, an app inside a folder, or a silent
  delivery does not trigger a bounce. Repeated banners during a bounce coalesce.
  Check Reduce Motion, icon editing, dragging, and context menus.
- With Graviboard 0.1.1, toggle **Include Dock Icons** and test both states.
  Start gravity during a bounce. Move a Dock icon across and away from the
  shelf, rotate it, then reset. Its reflection should fade and return. Check
  both animated and immediate resets, with Hide Icon Labels on and off.
- Try a layout change, opening a folder, locking, and returning Home.
  Confirm that disabling the tweak restores the original Dock and tap targets.
- On iPad, rotate the screen, open an app outside the Dock, and bring up the
  Dock over that app. The shelf should follow the width of the floating Dock
  as recent apps change. Check that the divider stays visible, App Library
  opens, and disabling the tweak restores the system background and shadow.

## Compatibility and limits

Targets iOS and iPadOS 15 through 27 with the standard /var/jb layout, arm64
and arm64e, Substrate-compatible injection, and PreferenceLoader. Other
bootstraps, injectors, and private API changes need device testing.
The package has a minimum firmware dependency of 15.0 and no upper bound.
The Dock’s appearance was checked live on iOS 27.0 SpringBoard (Mavericks,
iOS 6 Classic, and stock Liquid Glass restore) and on an iPhone XS Max running
iOS 18.7 with ElleKit 1.2 and Graviboard 0.1.2 installed. UIKit fixtures on
iOS 17 and 27 passed with 24 moving icons and iOS 26/27 Liquid Glass container
handling. Live banner delivery and Graviboard motion still need separate
confirmation.
Ben also tested Mavericks Dock on an iPhone 11 running iOS 27.2.1 on
2026-12-15 and reported that it worked. Individual style, banner, and
Graviboard interaction results were not recorded.

On iPad, the shelf follows the floating platter. SpringBoard keeps control of
pinned and recent apps, App Library, and gestures. Both styles, rotation,
the Dock over an app, and stock restoration were checked in the iPadOS 27.0
simulator’s SpringBoard. The older, separate background was tested with a
UIKit fixture. Installation and injection on a jailbroken iPad still need
device verification.

The iOS 18.7 22H20 SpringBoardHome, SpringBoard, and UserNotificationsKit
headers expose the Dock background, icon snapshot, process state, and banner
selectors used here. Logos groups are registered individually at runtime.
A Dock at the side of the screen, or one without room below its icons, gets a
flat glass panel with running lights, but no reflections or names. With several
rows of icons, the shelf is under the lowest row, and the other rows have running
lights only. Unsupported layouts keep the system Dock. Labels are omitted if the
available strip is too shallow.
Running lights reflect the system process state, including suspended apps.

Graviboard adds a sprite to GBPhysicsStageView immediately before setting
the source icon’s alpha to zero. Every app and folder icon that enters gravity
on the active page can reflect, even when the Dock itself stays still. Widgets
are excluded. The tweak matches the original center to the
sprite’s layer position, mirrors its presentation transform, and stops tracking
after reset. A missing match hides the reflection. No Graviboard code or
dependency is needed. A future change to its stage can break matching.

## Build and validation

Use Xcode, Theos with the iOS 16.5 SDK or compatible headers, ldid, dpkg, and
xz. The Preferences stub is link-only. The device supplies the framework.

```sh
./scripts/build-packages.sh
./scripts/check-package.sh
shellcheck scripts/*.sh
```

The package check inspects the control fields, both architectures, deployment
targets, ldid code directories, filter, bundle version, and preferences files.
It does not validate device trust or runtime injection.

Run scripts/test-ui.sh with SIMULATOR_ID set to a booted iPhone or iPad
simulator. This installs and launches a temporary UIKit fixture named
org.example.MavericksDockFixture. The fixture exercises the production
renderer and motion handlers with stand-in icons, sprites, and both floating
Dock layouts. It cannot test Logos injection, actual banner routing, or
SpringBoard’s private view hierarchy. Remove the test app after use.

Run scripts/artwork.sh on macOS to regenerate artwork before packaging.
To stage unpublished site changes, set APT_ROOT and SITE_ROOT to local checkouts
with dependencies installed and run scripts/stage-sites.sh. It refuses to
replace a different archive at an existing version. It builds the package index,
copies back the generated native depiction, and runs the portfolio checks.
After pushing the approved commit and tag, run scripts/release.sh with the
version tag to publish and verify the GitHub asset. Promote the identical
archive to APT only after the download matches.

## License

[GPL-3.0-or-later](LICENSE).
