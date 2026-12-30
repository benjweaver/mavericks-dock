# Mavericks Dock for Cyanide

`mavericks-dock.js` is the shelf of Mavericks Dock as a JavaScript tweak for
[Cyanide Terminus](https://github.com/kolbicz/Cyanide-terminus), for people
without a jailbreak. It draws the Mavericks or the iOS 6 shelf, with
reflections that follow the icons. Running lights, app labels, and banner
bounces need code inside SpringBoard and are not included. The Mavericks style
was checked on an iPhone 14 Pro Max with iOS 27.0.1, the iOS 6 style and
turning it off only in the iOS 27.0 simulator. iPad is untested.

To install it, add this source in Cyanide's Sources tab, then install Mavericks
Dock from it:

```text
https://cyanide.benjweaver.dev/source.json
```

Or open `mavericks-dock.js` in Cyanide's QuickLoader.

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
