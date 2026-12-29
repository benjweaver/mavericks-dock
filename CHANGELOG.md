# Changelog

## 1.0.2 - 2026-12-29

### Fixed

- Both the Mavericks and iOS 6 shelves now fit the floating iPad Dock as recent apps change or you rotate the screen. The divider and App Library stay in place, including when you bring up the Dock over an app.
- Turning off the tweak restores the iPad Dock’s original background and shadow.

### Compatibility

We checked both styles in the iPadOS 27.0 simulator and tested the older Dock layout with a UIKit fixture. iPad support is experimental until tested on a jailbroken iPad.

## 1.0.1 - 2026-12-14

- Full iOS 26 and iOS 27 Liquid Glass Dock compatibility: detect when `SBDockView.backgroundView` (`_glassView`) contains `SBDockIconListView`, place the shelf below it instead of hiding the container (which hid all Dock icons), clear the Liquid Glass effect via `_setBackground:nil`, hook `-[SBDockView _applyGlass]` to prevent glass re-appearing on appearance changes, and restore the stock Liquid Glass cleanly when disabled.
- Verified live on iOS 27.0 SpringBoard (both Mavericks and iOS 6 Classic styles plus stock restore) and on an iPhone XS Max running iOS 18.7 with ElleKit 1.2 and Graviboard 0.1.2.

## 1.0.0 - 2026-12-12

Mavericks Dock gives the iOS Home Screen a frosted OS X Mavericks shelf or a dark iOS 6 shelf. Open **Settings → Mavericks Dock** after installing and respringing.

- See which apps are running with the Mavericks light bars, or show localized app names on the iOS 6 shelf.
- Switch reflections and notification banner bounces on or off independently. Reduce Motion disables bouncing.
- With Graviboard 0.1.1, moving app and folder icons can reflect as they cross the shelf, even when the Dock stays still.
- Restore the system Dock with the main switch. The tweak runs locally without telemetry or asset downloads.

### Compatibility

Requires iOS 15 or later, a standard rootless jailbreak with Substrate-compatible injection, and PreferenceLoader. The package includes arm64 and arm64e.

Both styles and label settings were checked on an iPhone XS Max running iOS 18.7 with ElleKit 1.2. UIKit tests on iOS 17 and 27 exercised 24 moving icons. Live notification delivery and Graviboard motion still need device verification. Other jailbreaks, iOS versions, and floating iPad Docks are experimental.
