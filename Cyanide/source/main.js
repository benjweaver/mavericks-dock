// Mavericks Dock for Cyanide: the glass shelf of OS X Mavericks or iOS 6 under
// your Dock, with reflections, running lights, app names, and icons that bounce
// when a banner arrives. A Dock at the side gets a flat glass panel. It works
// until the next respring, also with Cyanide closed.
// Copyright (C) 2026 Ben Weaver. GPL-3.0-or-later.
//
// @param: switch | shelf | Show the Shelf | true
// @param: switch | classic | iOS 6 Style | false
// @param: switch | dark | Dark Mavericks Shelf | false
// @param: switch | auto | Dark Only in Dark Mode | false
// @param: switch | darkIcons | Dark Only with Dark Icons | false
// @param: switch | glassy | Glassy Mavericks Shelf | false
// @param: switch | glassIcons | Glassy Only with Glass Icons | false
// @param: switch | mavericksLabels | Mavericks Dock Labels | false
// @param: switch | labels | iOS 6 Dock Labels | true
// @param: switch | font | iOS 6 Font for All Icons | false
// @param: switch | reflections | Icon Reflections | true
// @param: switch | mavericksLights | Mavericks Running Lights | true
// @param: switch | classicLights | iOS 6 Running Lights | false
// @param: switch | bounces | Bounce on Banners | true
//
// To bring the Dock's own background back, switch "Show the Shelf" off and
// apply again, or respring.
//
// Cyanide can't put code into SpringBoard, but it can make NSInvocations there,
// and SpringBoard's own notifications can run them. So the whole tweak is the list
// of Objective-C calls in "shared", "part", and "end". This script turns it into
// NSInvocations, and once they are stored, nothing here is needed anymore.
// Cyanide stops a script after 15 seconds, so SpringBoard makes most of them
// itself, from one long string.

(() => {
"use strict";

// Drawn by images.sh with Tweak/Glass.h.
const images = {
{{images}}
};

{{language}}
// The part is for one Home Screen, with its number in place of each ~: a foldable
// iPhone has two.
const shared = `{{program mavericks_dock_program.h kMavericksDockShared}}`;
const part = `{{program mavericks_dock_program.h kMavericksDockPart}}`;
const end = `{{program mavericks_dock_program.h kMavericksDockEnd}}`;

{{engine}}
const KEY = "dev.benjweaver.mavericksdock";
const OLD_TAG = 0x4D444A53;     // on the shelf of version 1.1 and earlier

// --- SpringBoard ---

const floating = "mainPlatterView userIconListView recentIconListView utilitiesIconListView accessoryIconView isAccessoryIconViewVisible";
const optional = {
  SBIconView: "_iconImageView icon isEditing isDragging isShowingContextMenu", SBIcon: "isApplicationIcon",
  UIView: "registerForTraitChanges:withTarget:action: _background _setBackground:",
  SBRootFolderView: "dockView dockListView", SBDockView: "backgroundView dockListView dockEdge", SBFloatingDockView: floating + " dockEdge",
  SBFloatingDockPlatterView: "backgroundView shadowView", ...finderMethods,
  SBHIconManager: finderMethods.SBHIconManager + " iconImageAppearance listLayoutProvider",
  SBIconListView: "setIconViewConfigurationOptions: iconViewConfigurationOptions",
  _UIPortalView: "initWithSourceView:", SBApplicationIcon: "application applicationBundleID", SBApplication: "processState",
  SBApplicationProcessState: "isRunning", SpringBoard: finderMethods.SpringBoard + " notificationDispatcher",
  SBNCNotificationDispatcher: "bannerDestination", SBNotificationBannerDestination: "_presentedNotificationRequest",
  NCNotificationRequest: "sectionIdentifier notificationIdentifier", AXSettings: "reduceMotionEnabled",
};

// An earlier shelf's last section: it puts everything back and frees itself.
function remove() {
  const main = some(r_msg2_main(r_class("NSThread"), "mainThread"), "main thread");    // see load()
  const key = some(r_nsstr(KEY), "string");
  const off = r_msg2_main(some(r_msg2_main(main, "threadDictionary"), "dictionary"), "objectForKey:", key);
  r_msg2(key, "release");
  if (off === NIL) return false;
  r_msg2_main(off, "invoke");
  return true;
}

// How this Home Screen lays out the icons in one of its places, or NIL.
function layoutFor(manager, place) {
  if (!has("SBHIconManager", "listLayoutProvider")) return NIL;
  const provider = r_msg2_main(manager, "listLayoutProvider");
  if (provider === NIL || !r_responds(provider, "layoutForIconLocation:")) return NIL;
  return r_msg2_main(provider, "layoutForIconLocation:", own(r_nsstr(place), "string"));
}

// valueForKey: would end SpringBoard if a layout had no such dictionary.
function keepsFonts(manager) {
  const layout = layoutFor(manager, "SBIconLocationDock");
  return layout !== NIL && r_responds(layout, "labelFontForContentSizeCategory:options:") && r_responds(layout, "_ivarDescription") &&
    isYes(r_msg2(r_msg2_main(layout, "_ivarDescription"), "containsString:", own(r_nsstr("_labelFonts (NSMutableDictionary*)"), "string")));
}

// The program keeps this object, and a list can't keep nil.
function hasLabels(manager, place) {
  const layout = layoutFor(manager, place);
  const labels = layout !== NIL && r_responds(layout, "layoutConfiguration") ? r_msg2_main(layout, "layoutConfiguration") : NIL;
  return labels !== NIL && r_responds(labels, "setShowsLabels:") && r_responds(labels, "showsLabels");
}

// This one as well.
function hasBanners() {
  if (!has("SpringBoard", "notificationDispatcher") || !has("SBNCNotificationDispatcher", "bannerDestination") ||
      !has("SBNotificationBannerDestination", "_presentedNotificationRequest") ||
      !has("NCNotificationRequest", "sectionIdentifier", "notificationIdentifier") || !has("AXSettings", "reduceMotionEnabled")) return false;
  const app = r_msg2_main(r_class("UIApplication"), "sharedApplication");
  const dispatcher = app !== NIL ? r_msg2_main(app, "notificationDispatcher") : NIL;
  // In a new SpringBoard, the first call gives nil on a device. The program makes
  // its own when a banner arrives, where nil does no harm.
  r_msg2_main(r_class("AXSettings"), "sharedInstance");
  return dispatcher !== NIL && r_msg2_main(dispatcher, "bannerDestination") !== NIL;
}

// Which glass shows when: each one where those before it don't. "home" is the
// icon manager, and "pane" a view, which knows the system's mode.
function conditions(looks) {
  const never = "FALSEPREDICATE", always = "TRUEPREDICATE";
  const glassyIf = classic || !glassy ? never : glassIcons ? (looks ? "home.iconImageAppearance.hasGlass==1" : never) : always;
  let darkIf = classic || !dark ? never : darkIcons && looks ? "home.iconImageAppearance.dark==1"
    : darkIcons || auto ? "pane.traitCollection.userInterfaceStyle==2" : always;
  if (glassyIf === always) darkIf = never;
  return {
    classic, glassy: glassyIf !== never, tinted: glassyIf !== never && looks, dark: darkIf !== never,
    pale: !classic && glassyIf !== always && darkIf !== always,
    glassyIf, darkIf: "!(" + glassyIf + ")&&" + darkIf, paleIf: "!(" + glassyIf + ")&&!(" + darkIf + ")",
  };
}

// The program with lines at its start that draw these pictures.
function withImages(names, text) {
  const start = "[setup once]\n", lines = [];
  for (const name in names) {
    values[name + "Text"] = { type: "@", place: count };
    own(r_nsstr(images[names[name]]), "string");
    lines.push("raw:p = @NSData alloc", name + "Data = raw initWithBase64EncodedString:options: " + name + "Text 0",
      name + " = @UIImage imageWithData:scale: " + name + "Data 3.0");
  }
  return text.replace(start, () => start + lines.join("\n") + "\n");
}

// What the script itself needs to know about each Dock.
const facts = `
+usual myDock = root1 dockView
+usual myIcons = myDock dockListView
+usual myShelf = myDock viewWithTag: OLD
+floats myFloatIcons = float1 userIconListView
+floats myCrowd = myFloatIcons superview
+floats myPlate = float1 mainPlatterView
+floats gone1:B = myPlate isHidden
+scenes object = float2 mainPlatterView
+scenes gone2:B = object isHidden
+look myLook = manager1 iconImageAppearance
`.replace("OLD", OLD_TAG);

function install() {
  load();
  lookUp(optional);
  remove();
  const screens = findHomeScreens(has("SBHIconManager", "floatingDockViewController") && has("SBFloatingDockViewController", "dockView") &&
    has("SBFloatingDockView", ...floating.split(" ")) && has("SBRootFolderView", "dockListView"), facts, {
    usual: has("SBRootFolderView", "dockView") && has("SBDockView", "dockListView"),
    look: has("SBHIconManager", "iconImageAppearance") && r_class("SBSUITraitHomeScreenIconStyle") !== NIL,
  });
  const { float } = screens[0], floats = float !== NIL;
  const kind = floats ? "SBFloatingDockView" : "SBDockView";
  if (!has("SBIconView", "_iconImageView", "icon") || !has("SBIcon", "isApplicationIcon") ||
      !has("UIView", "registerForTraitChanges:withTarget:action:") ||
      !(floats || has("SBRootFolderView", "dockView") && has(kind, "backgroundView", "dockListView"))) fail("Cyanide doesn't know this Dock.");
  if (!floats) some(peek("myDock"), "Dock");
  some(peek(floats ? "myFloatIcons" : "myIcons"), "Dock icons");
  if (!floats && peek("myShelf") !== NIL) fail("An older version's shelf is still there. Respring once, then apply again.");
  // On the outer screen of a foldable iPhone, that hides what holds the shelf.
  if (floats && screens.some((_, i) => isYes(peek("gone" + (i + 1)))))
    fail("Hide Dock Background is on. Turn it off in Cyanide, then apply again.");
  keep(pool, "pool");     // in itself, so it stays until its program empties it
  values.pool.place = count - 1;

  const edges = has(kind, "dockEdge"), portals = has("_UIPortalView", "initWithSourceView:");
  const look = values.myLook ? peek("myLook") : NIL;
  const looks = look !== NIL && ["isDark", "hasGlass", "hasTintColor", "tintColor"].every(name => r_responds(look, name));
  const place = floats ? "SBIconLocationFloatingDock" : "SBIconLocationDock";
  const names = !!(classic ? labels : mavericksLabels) &&
    has("SBIconListView", "setIconViewConfigurationOptions:", "iconViewConfigurationOptions") &&
    screens.every(screen => hasLabels(screen.manager, place));
  const lit = classic ? classicLights : mavericksLights;
  const lamps = lit && has("SBApplicationIcon", "application") && has("SBApplication", "processState") &&
    has("SBApplicationProcessState", "isRunning");
  const bounce = bounces && hasBanners() && has("SBApplicationIcon", "applicationBundleID") &&
    has("SBIconView", "isEditing", "isDragging", "isShowingContextMenu");
  const glass = conditions(looks), mirror = reflections && portals, ink = names && portals && glass.pale;
  const settings = {
    ...glass, float: floats, second: screens.length > 1, edges, styles: looks, mirror, names, lamps, bounce, ink, strips: ink || mirror,
    font: font && screens.every(screen => keepsFonts(screen.manager)),
    // With Liquid Glass, the icon lists are in a view that groups their glass.
    group: floats && peek("myCrowd") !== peek("myPlate"),
    plate: floats && has("UIView", "_background", "_setBackground:"),
    matte: floats && has("SBFloatingDockPlatterView", "backgroundView"),
    shade: floats && has("SBFloatingDockPlatterView", "shadowView"),
    spare: floats,
    // The proportions of the original.
    above: classic ? "0.41" : "0.49", height: classic ? "0.76" : "0.83", rim: classic ? "2" : "3", art: classic ? "50" : "56",
    side: edges ? "edge==2||edge==8" : "dock.bounds.#size.height>dock.bounds.#size.width",
    toTheLeft: edges ? "edge==2" : "FALSEPREDICATE",
    // A floating Dock is as wide as its shelf. The other one is as wide as the screen.
    bottom: floats ? "shelf.bounds.#size.height" : "(dock.bounds.#size.height-shelf.frame.origin.y)",
    left: floats ? "0" : "0-shelf.frame.origin.x",
    width: floats ? "shelf.bounds.#size.width" : "dock.bounds.#size.width",
    inset: floats || classic ? "0" :
      "max({0,min({8,(dock.bounds.#size.width-(icons.@max.layer.position.x-icons.@min.layer.position.x+row.bounds.#size.width))/2-12})})",
    place,
  };

  const wanted = {};
  if (glass.classic) Object.assign(wanted, { classicArt: "classic", classicSideArt: "classicSide" });
  if (glass.pale) Object.assign(wanted, { paleArt: "mavericks", paleSideArt: "mavericksSide" });
  if (glass.dark) Object.assign(wanted, { darkArt: "darkMavericks", darkSideArt: "darkMavericksSide" });
  if (glass.glassy) Object.assign(wanted, { glassyArt: "glassyMavericks", glassySideArt: "glassyMavericksSide" });
  if (glass.tinted) Object.assign(wanted, { tintArt: "glassTint", tintSideArt: "glassTintSide" });
  if (mirror) wanted.fadeArt = classic ? "classicFade" : "mavericksFade";
  compile(withImages(wanted, shared) + screens.map((_, i) => part.replace(/~/g, i + 1)).join("") + end, settings);

  if (reflections && !mirror) log("This iOS version can't show the shelf's reflections.");
  if ((classic ? labels : mavericksLabels) && !names) log("This iOS version can't show the Dock's app labels.");
  if (font && !settings.font) log("This iOS version can't change the font of the app labels.");
  if (bounces && !bounce) log("This iOS version can't tell which app shows a banner.");
  if (lit && !lamps) log("This iOS version can't tell which apps are running.");
}

let done = false;
try {
  if (shelf) {
    install();
    log("The shelf is on. Cyanide can be closed.");
  } else {
    log(remove() ? "The shelf is off." : "The shelf was not on.");
  }
  done = shelf;
} catch (error) {
  log("The shelf could not be stored: " + error.message);
  throw error;
} finally {
  // An unfinished program is freed here, after SpringBoard has let go of it.
  if (!done) {
    remove();
    r_msg2_main(pool, "removeAllObjects");
  }
  freeBytes();
  r_msg2(pool, "release");
}
})();
