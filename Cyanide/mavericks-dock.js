// Mavericks Dock for Cyanide: the shelf of the Mavericks Dock tweak, with live
// reflections. Its running lights, labels, and bounces need a jailbreak.
// Copyright (C) 2026 Ben Weaver. GPL-3.0-or-later.
//
// @param: switch | shelf | Show the Shelf | true
// @param: switch | classic | iOS 6 Style | false
//
// To bring the Dock's own background back, switch "Show the Shelf" off and
// apply again, or respring.
//
// Cyanide's r_msg2 passes whole numbers only, so frames and transforms travel
// inside NSInvocations. The script makes and sizes its views first and then has
// the main thread run one list of calls: the Dock changes in a single step, or
// not at all if this iOS version lacks a method or ignores a size. It also keeps
// the number of remote calls low, because Cyanide stops a script after 15
// seconds.

(() => {
"use strict";

// Drawn by images.sh with Tweak/Glass.h.
const images = {
  mavericks: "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",
  classic: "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",
  mavericksFade: "iVBORw0KGgoAAAANSUhEUgAAAAMAAAA8CAYAAACjBADHAAAAAXNSR0IArs4c6QAAAERlWElmTU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAAA6ADAAQAAAABAAAAPAAAAAB0r3EOAAAARElEQVQoFWNkYGAIBGIwYAGS/6FsBhDnHzIHRQaFMyDKUFzwF6dDB8Rt1LUUxafUNZq6plEcC/TwKTMwqTDCkguIAwcAxlo58JoHvbsAAAAASUVORK5CYII=",
  classicFade: "iVBORw0KGgoAAAANSUhEUgAAAAMAAAA8CAYAAACjBADHAAAAAXNSR0IArs4c6QAAAERlWElmTU0AKgAAAAgAAYdpAAQAAAABAAAAGgAAAAAAA6ABAAMAAAABAAEAAKACAAQAAAABAAAAA6ADAAQAAAABAAAAPAAAAAB0r3EOAAAAMklEQVQoFWNkYGCwBWIwYAGS/6FshiHF+TckXT00wxq3qwdRLDADEwQjLFFgcGASqDQAU/A37a62pSkAAAAASUVORK5CYII=",
};

const NIL = "0x0";
const TAG = 0x4D444A53;     // "MDJS"

function some(pointer, what) {
  if (!pointer || pointer === NIL) throw new Error("This iOS version has no " + what + ". Nothing was changed.");
  return pointer;
}

// --- Memory: everything made here is in one array, released at the end ---

const kept = some(r_msg2(r_class("NSMutableArray"), "new"), "NSMutableArray");

function keep(object, what) {
  r_msg2(kept, "addObject:", some(object, what));
  return object;
}

// For what alloc, new, and r_nsstr return: the array is its only owner.
function own(object, what) {
  keep(object, what);
  r_msg2(object, "release");
  return object;
}

const newView = name => own(r_msg2_main(some(r_class(name), name), "new"), name);

const after = (pointer, bytes) => "0x" + (BigInt(pointer) + BigInt(bytes)).toString(16);

function base64(bytes) {
  const digits = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  let text = "";
  for (let i = 0; i < bytes.length; i += 3) {
    const n = bytes[i] << 16 | (bytes[i + 1] || 0) << 8 | (bytes[i + 2] || 0);
    text += digits[n >> 18] + digits[n >> 12 & 63]
      + (i + 1 < bytes.length ? digits[n >> 6 & 63] : "=")
      + (i + 2 < bytes.length ? digits[n & 63] : "=");
  }
  return text;
}

function newData(text) {
  const data = r_msg2(r_class("NSData"), "alloc");
  return own(r_msg2(data, "initWithBase64EncodedString:options:", own(r_nsstr(text), "string"), 0), "data");
}

const newBytes = bytes => some(r_msg2(newData(base64(bytes)), "bytes"), "memory");

const pointerType = newBytes([0x5E, 0x76, 0]);      // "^v"
const result = some(r_msg2(own(r_msg2(r_msg2(r_class("NSMutableData"), "alloc"), "initWithLength:", 64),
                               "buffer"), "mutableBytes"), "memory");

function readWord(address) {
  const value = r_msg2(r_class("NSValue"), "valueWithBytes:objCType:", address, pointerType);
  return r_msg2(some(value, "value"), "pointerValue");
}

function toDouble(word) {
  const view = new DataView(new ArrayBuffer(8));
  view.setBigUint64(0, BigInt(word));
  return view.getFloat64(0);
}

// --- Calls with any arguments ---

const doubles = (...values) => ({ doubles: values });
const signatures = {};

// calls: [target, selector, argument…], an argument being a pointer, a whole
// number, or doubles(). Returns their NSInvocations, not yet run.
function prepare(calls) {
  const words = calls.flatMap(([, , ...args]) => args.flatMap(arg => arg.doubles ? arg.doubles.map(doubles) : [arg]));
  const block = new DataView(new ArrayBuffer(8 * (words.length + 1)));
  words.forEach((word, i) => {
    if (word.doubles) block.setFloat64(8 * i, word.doubles[0], true);
    else block.setBigUint64(8 * i, BigInt(word), true);
  });
  let next = newBytes(new Uint8Array(block.buffer));

  return calls.map(([target, selector, ...args]) => {
    const sel = r_sel(selector);
    signatures[selector] = signatures[selector]
      || keep(r_msg2(some(target, "object for " + selector), "methodSignatureForSelector:", sel), selector);
    const call = keep(r_msg2(r_class("NSInvocation"), "invocationWithMethodSignature:", signatures[selector]), "NSInvocation");
    r_msg2(call, "setTarget:", some(target, "object for " + selector));
    r_msg2(call, "setSelector:", sel);
    args.forEach((arg, i) => {
      r_msg2(call, "setArgument:atIndex:", next, i + 2);
      next = after(next, 8 * (arg.doubles ? arg.doubles.length : 1));
    });
    return call;
  });
}

// Runs all of them in one turn of the main thread.
function invokeOnMain(prepared) {
  const list = own(r_msg2(r_class("NSMutableArray"), "new"), "NSMutableArray");
  for (const call of prepared) r_msg2(list, "addObject:", call);
  r_msg2_main(list, "makeObjectsPerformSelector:", r_sel("invoke"));
  return prepared;
}

const runOnMain = calls => invokeOnMain(prepare(calls));

// Only for what is safe away from the main thread, such as UIImage.
function runHere(target, selector, ...args) {
  const [call] = prepare([[target, selector, ...args]]);
  r_msg2(call, "invoke");
  r_msg2(call, "getReturnValue:", result);
  return keep(readWord(result), selector);
}

function returnedWord(call) {
  r_msg2(call, "getReturnValue:", result);
  return readWord(result);
}

// The numbers at these places of a returned CGRect: 0 x, 1 y, 2 width, 3 height.
function returnedDoubles(call, ...places) {
  r_msg2(call, "getReturnValue:", result);
  return places.map(place => toDouble(readWord(after(result, 8 * place))));
}

// Cyanide holds SpringBoard's main thread while a script runs. This lets its run
// loop go on for a moment. Where Cyanide uses a thread of its own instead, that
// one has nothing to run and this returns at once.
function letMainRun(seconds) {
  const loop = some(r_msg2(r_class("NSRunLoop"), "currentRunLoop"), "run loop");
  r_msg2(loop, "runUntilDate:", runHere(r_class("NSDate"), "dateWithTimeIntervalSinceNow:", doubles(seconds)));
}

// frames: [view, x, y, width, height]. iOS 27 ignores some new sizes while its
// main thread is held, without an error (seen on an iPhone 14 Pro Max with
// 27.0.1), so each frame is read back and sent again after a pause.
function setFrames(frames) {
  const sets = prepare(frames.map(([view, ...rect]) => [view, "setFrame:", doubles(...rect)]));
  const gets = prepare(frames.map(([view]) => [view, "frame"]));
  let missing = frames.map((_, i) => i);
  for (const pause of [0, .25, .25, .25, .25, .5, .5, 1]) {
    if (pause) letMainRun(pause);
    invokeOnMain(missing.flatMap(i => [sets[i], gets[i]]));
    missing = missing.filter(i => returnedDoubles(gets[i], 0, 1, 2, 3)
      .some((value, k) => !(Math.abs(value - frames[i][k + 1]) < .5)));
    if (!missing.length) return;
  }
  throw new Error("iOS ignored the size of " + missing.length + " views. Nothing was changed.");
}

// --- The Dock ---

function findDock() {
  let object = r_class("SBIconController");
  for (const step of ["sharedInstance", "iconManager", "rootFolderController", "rootFolderView", "dockView"]) {
    if (!r_responds(some(object, "Home Screen"), step)) some(NIL, step);
    object = r_msg2_main(object, step);
  }
  for (const part of ["backgroundView", "dockListView"]) if (!r_responds(some(object, "Dock"), part)) some(NIL, part);
  return object;
}

function findPictures(icons) {
  const views = some(r_msg2_main(icons, "subviews"), "Dock icons");
  const iconView = some(r_class("SBIconView"), "SBIconView");
  const pictures = [];
  const count = Number(r_msg2(views, "count"));
  for (let i = 0; i < count; i++) {
    const view = r_msg2(views, "objectAtIndex:", i);
    if (!(Number(r_msg2(view, "isKindOfClass:", iconView)) & 1)) continue;
    if (!pictures.length && !r_responds(view, "_iconImageView")) some(NIL, "_iconImageView");
    pictures.push(some(r_msg2_main(view, "_iconImageView"), "icon picture"));
  }
  return pictures;
}

const newImage = (text, scale) =>
  runHere(r_class("UIImage"), "imageWithData:scale:", newData(text), doubles(scale));

function apply() {
  const dock = findDock();
  const glass = some(r_msg2_main(dock, "backgroundView"), "Dock background");
  const icons = some(r_msg2_main(dock, "dockListView"), "Dock icon list");
  const pictures = shelfWanted ? findPictures(icons) : [];
  if (shelfWanted && !pictures.length) {
    log("The Dock has no icons to put a shelf under.");
    return;
  }

  // Everything below is in the coordinates of the glass view, because the
  // Dock lays its icon list out in those.
  const reads = runOnMain([
    [dock, "viewWithTag:", TAG],
    [glass, "frame"],
    [dock, "bounds"],
    [icons, "frame"],
    ...pictures.slice(0, 1).map(picture => [picture, "bounds"]),
  ]);
  const old = returnedWord(reads[0]);
  const takeAway = old === NIL ? [] : [[glass, "addSubview:", icons], [old, "removeFromSuperview"]];
  if (!shelfWanted) {
    if (old !== NIL) runOnMain([...takeAway, [glass, "setHidden:", 0], [dock, "setNeedsLayout"]]);
    log(old === NIL ? "The shelf is already off." : "The Dock has its own background again.");
    return;
  }

  const [glassX, glassY, glassWidth, glassHeight] = returnedDoubles(reads[1], 0, 1, 2, 3);
  const [dockWidth, dockHeight] = returnedDoubles(reads[2], 2, 3);
  const [listX, listY, listWidth, listHeight] = returnedDoubles(reads[3], 0, 1, 2, 3);
  const [iconWidth, iconHeight] = returnedDoubles(reads[4], 2, 3);
  const corners = runOnMain(pictures.map(picture =>
    [picture, "convertRect:toView:", doubles(0, 0, iconWidth, iconHeight), glass]))
    .map(call => returnedDoubles(call, 0, 1));
  const lefts = corners.map(([x]) => x);
  const rowWidth = Math.max(...lefts) + iconWidth - Math.min(...lefts);
  const base = Math.max(...corners.map(([, y]) => y)) + iconHeight;

  // The proportions of the original.
  const top = base - iconHeight * (classicWanted ? .41 : .49);
  const height = Math.min(dockHeight - glassY - top, iconHeight * (classicWanted ? .76 : .83));
  const margin = classicWanted ? 0 : Math.max(0, Math.min(8, (dockWidth - rowWidth) / 2 - 12));
  const width = dockWidth - 2 * margin;
  const left = margin - glassX;
  const depth = height - (base - top) - (classicWanted ? 2 : 3);
  if (!(iconHeight > 0 && depth > 3 && dockWidth > dockHeight)) {
    log("The Dock has no room for a shelf below its icons.");
    return;
  }

  let picture = newImage(classicWanted ? images.classic : images.mavericks, (classicWanted ? 150 : 168) / height);
  if (!classicWanted) {
    // Keeps the slanted ends as they are and stretches the glass between them.
    const end = height * 34 / 56;
    picture = runHere(picture, "resizableImageWithCapInsets:resizingMode:", doubles(0, end, 0, end), 1);
  }
  const fade = newImage(classicWanted ? images.classicFade : images.mavericksFade, 3);

  const shelf = newView("UIView"), clip = newView("UIView");
  const shelfPicture = newView("UIImageView"), clipFade = newView("UIImageView");
  // The reflections: the icon list again, upside down below its base. The
  // render server draws them, so they follow the icons by themselves. The mirror
  // gets its source when it is made: given to it later, but before it is on
  // screen, the same iPhone left it empty.
  const Portal = some(r_class("_UIPortalView"), "_UIPortalView");
  if (!(Number(r_msg2(Portal, "instancesRespondToSelector:", r_sel("initWithSourceView:"))) & 1)) some(NIL, "initWithSourceView:");
  const mirror = own(r_msg2_main(r_msg2_main(Portal, "alloc"), "initWithSourceView:", icons), "_UIPortalView");

  setFrames([
    [shelf, glassX, glassY, glassWidth, glassHeight],
    [shelfPicture, left, top, width, height],
    [clip, left, base, width, depth],
    [clipFade, 0, 0, width, depth],
    [mirror, listX - left, base - listY - listHeight, listWidth, listHeight],
  ]);
  runOnMain([
    ...takeAway,
    [shelf, "setTag:", TAG],
    [shelfPicture, "setImage:", picture],
    [clip, "setClipsToBounds:", 1],
    [clip, "setUserInteractionEnabled:", 0],
    [clip, "setAccessibilityElementsHidden:", 1],
    [clipFade, "setImage:", fade],
    [clip, "setMaskView:", clipFade],
    [mirror, "setTransform:", doubles(1, 0, 0, -1, 0, 0)],
    [clip, "addSubview:", mirror],
    // The mirror has to come after the icons, or it stays empty.
    [shelf, "addSubview:", shelfPicture],
    [shelf, "addSubview:", icons],
    [shelf, "addSubview:", clip],
    [dock, "insertSubview:aboveSubview:", shelf, glass],
    // Hidden, not removed: iOS can give it new glass and it still won't show.
    [glass, "setHidden:", 1],
  ]);
  if (r_msg2_main(icons, "superview") !== shelf) throw new Error("The Dock didn't take the shelf.");
  log((classicWanted ? "iOS 6" : "Mavericks") + " shelf on, with " + pictures.length + " icons.");
}

const shelfWanted = !!r_pref_bool("shelf"), classicWanted = !!r_pref_bool("classic");
try {
  apply();
} finally {
  // On the main thread, where views have to be deallocated.
  r_msg2(kept, "performSelectorOnMainThread:withObject:waitUntilDone:", r_sel("release"), 0, 1);
}
})();
