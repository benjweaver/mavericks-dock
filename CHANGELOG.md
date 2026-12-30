# Changelog

## 1.2.0 - 2026-12-30

### Added

- A Dock at the side of the screen, as on a foldable iPhone, gets a flat glass panel like the one of a side Dock in OS X Mavericks. Its running lights are at the outer edge, and icons bounce toward the middle of the screen.
- A Dock with several rows or columns of icons keeps its shelf. The shelf is under the lowest row, which has the reflections and names; the other rows have running lights.
- A Dock without room below its icons gets the panel instead of no shelf.
- **Mavericks Running Lights** turns the lights of the Mavericks shelf off, and **iOS 6 Running Lights** adds them to the iOS 6 shelf.

### Fixed

- On a foldable iPhone, the shelf follows the icon style of the display it is on.

### Compatibility

We tried the switches for the running lights with both shelves on a jailbroken iPhone 11 running iOS 27.4 beta. The other changes were checked in SpringBoard in the iOS 27.3 simulator (foldable iPhone and iPad) and with UIKit tests. They haven't been tested on a foldable iPhone, or on a jailbroken iPad.

## 1.1.0 - 2026-12-30

### Added

- **Dark Mavericks Shelf** makes the Mavericks glass dark. With **Dark Only in Dark Mode**, it is pale in light mode and dark in dark mode. With **Dark Only with Dark Icons**, it follows the look of your icons instead of the system.
- **Glassy Mavericks Shelf** makes the shelf see-through. With tinted icons, it takes their color. With **Glassy Only with Glass Icons**, it shows while your icons are Clear or Tinted, and the dark or pale shelf shows otherwise.
- **Mavericks Dock Labels** shows app names on the Mavericks shelf, beside the running lights: black on pale glass and white on dark or glassy.
- **iOS 6 Font for All Icons** uses Helvetica Neue Bold for app names on the Home Screen, in folders, in App Library, and in the Dock.

### Changed

- App names in the Dock now use the same font and size as your other icons. For the bold names of earlier versions, turn on iOS 6 Font for All Icons.
- **Show iOS 6 App Labels** is now called **iOS 6 Dock Labels**. Your setting is kept.

### Fixed

- On iOS 27, the system Dock background no longer comes back behind the shelf when the phone switches between light and dark mode.
- Clear and tinted icons are reflected in their own colors, not in red.
- Reflections change along with the icons when these turn light, dark, clear, or tinted.

### Compatibility

We checked the new options in the iOS 27.0 simulator, in light and dark mode and with every icon style. The glassy, tinted, and dark-icon options were also tried on a jailbroken iPhone 11 running iOS 27.4 beta. They haven't been tested on a jailbroken iPad.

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
