# Mavericks Dock for Cyanide

`mavericks-dock.js` is the shelf of Mavericks Dock as a JavaScript tweak for
[Cyanide Terminus](https://github.com/kolbicz/Cyanide-terminus), for people
without a jailbreak. It has the options of the jailbreak tweak: both shelves,
reflections, running lights, app names, and icons that bounce for banners. A Dock
at the side of the screen gets a flat glass panel.

Version 1.0.0 of the script was checked on an iPhone 14 Pro Max with iOS 27.0.1.
This one was checked there too, before it had the switches for running lights,
and in the simulator: iPhone with iOS 27.0, and iPad and a foldable iPhone with
27.3.

To install it, add this source in Cyanide's Sources tab, then install Mavericks
Dock from it:

```text
https://cyanide.benjweaver.dev/source.json
```

Or open `mavericks-dock.js` in Cyanide's QuickLoader.

- **Dark Mavericks Shelf** makes the pale glass dark. With **Dark Only in Dark
  Mode** on as well, the shelf follows the system, also while Cyanide is closed.
  The iOS 6 shelf is always dark.
- **Dark Only with Dark Icons** follows the look of your icons instead of the
  system, if both are on.
- **Glassy Mavericks Shelf** makes the shelf see-through, before dark or pale. It
  takes the color of tinted icons. With **Glassy Only with Glass Icons**, it shows
  only while your icons are Clear or Tinted.
- Each style has its own switch for app names in the Dock. **iOS 6 Font for All
  Icons** changes the names everywhere: Home Screen, folders, App Library, and
  Dock. Apply again after changing the system's text size.
- There are no names on a Dock at the side, or with less than 15 points below the
  icons, as on a foldable iPhone.
- A second row of icons needs a tweak that makes room for it. If there is none
  below the icons, the Dock gets the flat panel.
- Coming from version 1.1.0, respring once before applying this one.
- To turn it off, switch **Show the Shelf** off and apply again, or respring.
  Turning the whole tweak off in Cyanide doesn't undo it until a respring.
- You can close Cyanide once the shelf shows. Cyanide keeps itself open for any
  script, but this one runs once and is done. SpringBoard keeps the shelf up to
  date by itself. It goes away with a respring or restart.
- A Cyanide build with its own Mavericks Dock has the same shelf. The two take
  each other's place.
- On iPad and on a foldable iPhone, turn off Cyanide's Hide Dock Background first.
  The script says so if it is on.
- Each style also has its own switch for running lights. It is off for iOS 6.
- Cyanide stops a script after 15 seconds. This one took 4.5 on the iPhone 14 Pro
  Max with every option on. Leave **Tweak apply speed** on Fastest: the slower
  settings wait after every message.

The source is in [cyanide-source](https://github.com/benjweaver/cyanide-source).
After changing the script, copy it there and raise its `version`.

## Changing it

`mavericks-dock.js` is made from `source/` and from the built-in version of the same
tweak in [this Cyanide fork](https://github.com/benjweaver/Cyanide-terminus), so
the two do the same. Change those, then run this with the folder of the fork:

```sh
./build.py ../../Cyanide-terminus
```

`build.py` also draws the glass with `Tweak/Glass.h` (through `images.sh`).
