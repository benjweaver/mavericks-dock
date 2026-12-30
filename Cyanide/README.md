# Mavericks Dock for Cyanide

`mavericks-dock.js` is the shelf of Mavericks Dock as a JavaScript tweak for
[Cyanide Terminus](https://github.com/kolbicz/Cyanide-terminus), for people
without a jailbreak. It draws the Mavericks or the iOS 6 shelf, with
reflections that follow the icons. Running lights and banner bounces need code
inside SpringBoard and are not included. Version 1.0.0 of the script was checked
on an iPhone 14 Pro Max with iOS 27.0.1. The options added in 1.1.0, the iOS 6
style, and turning it off were checked in the iOS 27.0 simulator. iPad is
untested.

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
- To turn it off, switch **Show the Shelf** off and apply again, or respring.
  Turning the whole tweak off in Cyanide doesn't undo it until a respring.
- You can close Cyanide once the shelf shows. Cyanide keeps itself open for any
  script, but this one runs once and is done. The shelf goes away with a
  respring or restart.
- Don't use it together with a Cyanide build that has its own Mavericks Dock.
- Cyanide stops a script after 15 seconds. Leave **Tweak apply speed** on
  Fastest: the slower settings wait after every message.

The source is in [cyanide-source](https://github.com/benjweaver/cyanide-source).
After changing the script, copy it there and raise its `version`.

The glass pictures in the script come from `Tweak/Glass.h`. After changing
that file, run `./images.sh` and paste its output over them.
