// Makes the calls of the big program inside SpringBoard. "pool" is the list of
// everything made so far, and objects are named by their place in it.
const loader = `{{loader}}`;

const NIL = "0x0";
const MEMORY = 1 << 16, SLOT = 64, MOST_ICONS = 128;

const fail = problem => { throw new Error(problem + " Nothing was changed."); };
const some = (pointer, what) => pointer && pointer !== NIL ? pointer : fail("This iOS version has no " + what + ".");
// Cyanide keeps only so many of these, and looking one up again takes three calls.
const selectors = {};
const selectorNamed = name => selectors[name] = selectors[name] || r_sel(name);
const isYes = result => (BigInt(result) & 255n) !== 0n;
const plus = (pointer, bytes) => "0x" + (BigInt(pointer) + BigInt(bytes)).toString(16);

// --- Memory in SpringBoard ---

const pool = some(r_msg2(r_class("NSMutableArray"), "new"), "NSMutableArray");
let count = 0;          // of the objects in the pool
const pointers = {};    // of those made one by one, by their place

function keep(object, what) {
  r_msg2(pool, "addObject:", some(object, what));
  pointers[count++] = object;
  return object;
}

// The same for several of them, in fewer calls.
function keepAll(objects, whats) {
  if (objects.length < 12) return objects.forEach((object, i) => keep(object, whats[i]));
  objects.forEach((object, i) => { pointers[count++] = some(object, whats[i]); });
  const list = r_msg2(r_class("NSArray"), "arrayWithObjects:count:", newBytes(packed(objects)), objects.length);
  r_msg2(pool, "addObjectsFromArray:", some(list, "list"));
}

// For what alloc, new, and r_nsstr return: the pool is its only owner.
function own(object, what) {
  keep(object, what);
  r_msg2(object, "release");
  return object;
}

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

// These bytes and strings are there until freeBytes().
const temporary = [];

function newData(bytes) {
  const text = some(r_nsstr(typeof bytes === "string" ? bytes : base64(bytes)), "string");
  const data = r_msg2(r_msg2(r_class("NSData"), "alloc"), "initWithBase64EncodedString:options:", text, 0);
  r_msg2(text, "release");
  temporary.push(some(data, "data"));
  return data;
}

function split(text, separator) {
  const whole = some(r_nsstr(text), "string"), between = some(r_nsstr(separator), "string");
  temporary.push(whole, between);
  return some(r_msg2(whole, "componentsSeparatedByString:", between), "list");
}

const newBytes = bytes => some(r_msg2(newData(bytes), "bytes"), "memory");
const freeBytes = () => temporary.splice(0).forEach(object => r_msg2(object, "release"));

// Every argument is 8 bytes, or several numbers of 8 bytes.
function packed(values, isDouble) {
  const view = new DataView(new ArrayBuffer(8 * values.length));
  values.forEach((value, i) => isDouble ? view.setFloat64(8 * i, value, true)
                                        : view.setBigUint64(8 * i, BigInt.asUintN(64, BigInt(value)), true));
  return [...new Uint8Array(view.buffer)];
}

const memory = some(r_msg2(own(r_msg2(r_msg2(r_class("NSMutableData"), "alloc"), "initWithLength:", MEMORY),
                               "memory"), "mutableBytes"), "memory");
let used = 0;

function newSlot(type) {
  used += SLOT;
  if (used > MEMORY) fail("The program is too long.");
  return { type, slot: plus(memory, used - SLOT) };
}

// --- The compiler ---
//
// A value is { type, slot }, or { type: "@", place } for an object in the pool.
// Calls and arrays get their places when they are made. Until then, they are
// NEW_CALL and NEW_ARRAY plus their number among the new ones.

const NEW_CALL = 1 << 20, NEW_ARRAY = 1 << 21;
const encodings = { p: "@", "^": "^v", P: "{CGPoint=dd}", V: "{?=ddd}", R: "{CGRect={CGPoint=dd}{CGSize=dd}}", T: "{CGAffineTransform=dddddd}" };
const encoding = type => encodings[type] || type;

const values = { pool: { type: "@", place: -1 } };    // until it is in itself
pointers[-1] = pool;
const signatures = {};
let calls = [], arrays = [], section = [], loaded = null;

const valueNamed = name => values[name] || fail("Unknown name " + name + ".");

function nameObject(object, name) {
  keep(object, name);
  values[name] = { type: "@", place: count - 1 };
}

function addCall(selector, types, target) {
  const call = { selector, types, place: NEW_CALL + calls.length, args: {} };
  if (target !== undefined) call.args[0] = { place: target };
  calls.push(call);
  return call;
}

function addCopy(slot, index, call) {
  const copy = addCall("setArgument:atIndex:", "v@:^vq", call.place);
  copy.args[2] = { bytes: packed([slot]) };
  copy.args[3] = { bytes: packed([index]) };
  section.push(copy.place);
}

// Adds "target selector arguments" to the section, and the storing of its result.
function addCallOf(selector, targetName, args, result) {
  const target = valueNamed(targetName), output = result && valueNamed(result);
  let types = (output ? encoding(output.type) : "v") + "@:";
  const call = addCall(selector, "", target.place);
  if (target.slot) addCopy(target.slot, 0, call);
  args.forEach((arg, i) => {
    let type = "@", constant = { bytes: packed([0]) };
    if (arg[0] === "(") {
      const numbers = arg.slice(1, -1).split(",").map(Number);
      type = { 2: "P", 4: "R", 6: "T" }[numbers.length];
      constant = { bytes: packed(numbers, true) };
    } else if (arg[0] === ":") {
      type = ":";
      constant = { selector: arg.slice(1) };
    } else if (arg === "YES" || arg === "NO") {
      type = "B";
      constant = { bytes: packed([arg === "YES" ? 1 : 0]) };
    } else if (/^[-\d]/.test(arg)) {
      type = arg.includes(".") ? "d" : "q";
      constant = { bytes: packed([arg.includes(".") ? Number(arg) : arg], type === "d") };
    } else if (arg.endsWith("&")) {
      // where the value is, for a method that sets it
      type = "^";
      constant = { bytes: packed([valueNamed(arg.split(":")[0]).slot]) };
    } else if (arg !== "nil") {
      // name, or name:type to read the same bytes as another type
      const [name, other] = arg[0] === "'" ? [arg] : [arg.split(":")[0], arg.slice(arg.split(":")[0].length + 1)];
      const value = valueNamed(name);
      type = other || value.type;
      if (value.slot) {
        types += encoding(type);
        return addCopy(value.slot, i + 2, call);
      }
      constant = { place: value.place };
    }
    types += encoding(type);
    call.args[i + 2] = constant;
  });
  call.types = types;
  section.push(call.place);
  if (output) {
    const store = addCall("getReturnValue:", "v@:^v", call.place);
    store.args[2] = { bytes: packed([output.slot]) };
    section.push(store.place);
  }
}

const addArray = places => NEW_ARRAY + arrays.push(places) - 1;

function addLine(line, once) {
  let [first, ...words] = line.split(" ");
  if (first === "do") {
    const [name, index] = words[0].replace("]", "").split("[");
    if (index) addCallOf("objectAtIndex:", name, [index + ":q"], "section");
    return addCallOf("makeObjectsPerformSelector:", index ? "section" : name, [":invoke"]);
  }
  if (first === "each") {
    // An array that holds the section many times. Rounds after the last icon
    // find nil and do nothing.
    const many = words[0] + "*";
    values[many] = values[many] || { type: "@", place: addArray(Array(MOST_ICONS).fill(valueNamed(words[0]).place)) };
    return addCallOf("makeObjectsPerformSelector:withObject:", many, [":makeObjectsPerformSelector:", ":invoke"]);
  }
  let result;
  if (words[0] === "=") {
    result = first.split(":")[0];
    [, first, ...words] = words;
    if (first === "pick") {
      values[result] = { type: "@", place: addArray(words.map(name => valueNamed(name).place)) };
      return;
    }
  }
  const [selector, ...args] = words;
  addCallOf(selector, first, args, result);
  if (once && result && values[result].type === "@") {
    addCallOf("addObject:", "pool", [result]);
    // The pool is the only owner of what new and init return.
    if (selector === "new" || selector.startsWith("init")) addCallOf("release", result, []);
  }
}

// Lines whose settings are off are gone after this.
function linesOf(text, settings) {
  for (const name of Object.keys(settings).sort((a, b) => b.length - a.length)) {
    const value = settings[name];
    text = text.split("$" + name).join(value === true ? "YES" : value === false ? "NO" : value);
  }
  return text.split("\n").map(line => {
    for (let match; (match = /^([+-])(\w+) /.exec(line));) {
      if (!(match[2] in settings)) fail("Unknown setting " + match[2] + ".");
      line = settings[match[2]] === (match[1] === "+") ? line.slice(match[0].length) : "";
    }
    return line;
  }).filter(line => line && line[0] !== "#");
}

// Slots for all results, because a section can use what a later one sets. Then
// the classes and strings, which have to be in the pool before a batch. All
// strings go over as one, which SpringBoard splits.
function prepare(lines) {
  const strings = [], classes = [];
  for (const name of ["section", "scanner"]) values[name] = values[name] || newSlot("p");
  for (const words of lines.map(line => line.split(" "))) {
    if (words[1] === "=" && words[2] !== "pick") {
      const name = words[0].split(":")[0], type = words[0][name.length + 1];
      values[name] = values[name] || newSlot("@");
      if (type) values[name].type = type;
    }
    for (const word of words) {
      if (values[word]) continue;
      if (word.endsWith("&")) {
        const [name, type] = word.split(":");
        values[name] = values[name] || newSlot(type[0]);
        continue;
      }
      if (word[0] === "@") {
        values[word] = { type: "@", place: count + classes.length };
        classes.push(word);
      }
      if (word[0] === "'") {
        values[word] = { type: "@", place: 0 };
        strings.push(word);
      }
    }
  }
  keepAll(classes.map(word => r_class(word.slice(1))), classes);
  if (!strings.length) return;
  r_msg2(pool, "addObjectsFromArray:", split(strings.map(word => word.slice(1, -1)).join("\n"), "\n"));
  for (const word of strings) values[word].place = count++;
}

function compile(text, settings) {
  const lines = linesOf(text, settings);
  prepare(lines);
  let name, once;
  for (const line of [...lines, "[]"]) {
    if (line[0] !== "[") {
      addLine(line, once);
      continue;
    }
    if (name) {
      if (values[name]) fail("Two things are named " + name + ".");
      const place = addArray(section);
      const run = addCall("makeObjectsPerformSelector:", "v@::", place);
      run.args[2] = { selector: "invoke" };
      values[name] = { type: "@", place };
      values[name + "!"] = { type: "@", place: run.place };
      if (once) runOnce(name);
    }
    [name, once] = line.slice(1, -1).split(" ");
    section = [];
  }
  make();
}

function runOnce(name) {
  // The objects it sets, in the order it adds them to the pool.
  const bySlot = {};
  for (const key in values) if (values[key].slot && values[key].type === "@") bySlot[packed([values[key].slot])] = key;
  const set = section.map(place => calls[place - NEW_CALL])
    .filter(call => call.selector === "getReturnValue:")
    .map(call => bySlot[call.args[2].bytes]).filter(key => key);
  make();
  r_msg2_main(objectAt(values[name + "!"].place), "invoke");
  for (const key of set) values[key] = { type: "@", place: count++ };
}

const objectAt = place => pointers[place] || some(r_msg2(pool, "objectAtIndex:", place), "answer");

// --- Making the calls ---

// Makes everything that is only planned so far.
function make() {
  if (!calls.length) return;
  const types = [...new Set(calls.map(call => call.types))].filter(type => !(type in signatures));
  types.forEach((type, i) => { signatures[type] = count + i; });
  const firstCall = count + types.length, firstArray = firstCall + calls.length;
  const final = place => place >= NEW_ARRAY ? place - NEW_ARRAY + firstArray
                       : place >= NEW_CALL ? place - NEW_CALL + firstCall : place;
  for (const key in values) if (values[key].place !== undefined) values[key].place = final(values[key].place);
  (loaded ? makeInSpringBoard : makeFromHere)(types, final);
  count = firstArray + arrays.length;
  calls = [];
  arrays = [];
}

// All arguments of the calls: { call, index, place }, { call, index, selector },
// or { call, index, at }, with "at" counting from the start of the bytes.
function allArguments(final) {
  const constants = [], list = [];
  for (const call of calls) {
    for (const index in call.args) {
      const { place, bytes, selector } = call.args[index];
      if (selector) list.push({ call: final(call.place), index, selector });
      else if (bytes) list.push({ call: final(call.place), index, at: constants.length }) && constants.push(...bytes);
      else list.push({ call: final(call.place), index, place: final(place) });
    }
  }
  return { constants, list };
}

function makeFromHere(types, final) {
  const made = [], add = (object, place) => { made.push(pointers[place] = some(object, "NSInvocation")); };
  const texts = newBytes([...types.join("\0")].map(letter => letter.charCodeAt(0)).concat(0));
  let at = 0;
  for (const type of types) {
    add(r_msg2(r_class("NSMethodSignature"), "signatureWithObjCTypes:", plus(texts, at)), signatures[type]);
    at += type.length + 1;
  }
  for (const call of calls) {
    add(r_msg2(r_class("NSInvocation"), "invocationWithMethodSignature:", pointers[signatures[call.types]]), final(call.place));
    r_msg2(made[made.length - 1], "setSelector:", selectorNamed(call.selector));
  }
  // The members of all arrays, one after the other. The last one is what is made here.
  const members = newBytes(packed([...arrays.flat().map(place => pointers[final(place)]), ...made]));
  at = 0;
  const array = length => some(r_msg2(r_class("NSMutableArray"), "arrayWithObjects:count:", plus(members, 8 * (at += length) - 8 * length), length), "list");
  arrays.forEach((places, i) => add(array(places.length), final(NEW_ARRAY + i)));
  r_msg2(pool, "addObjectsFromArray:", array(types.length + calls.length));
  arrays.forEach((places, i) => r_msg2(pool, "addObject:", pointers[final(NEW_ARRAY + i)]));

  const { constants, list } = allArguments(final);
  for (const argument of list) {
    if (argument.at !== undefined) continue;
    argument.at = constants.length;
    constants.push(...packed([argument.selector ? selectorNamed(argument.selector) : pointers[argument.place]]));
  }
  const base = newBytes(constants);
  for (const { call, index, at } of list) r_msg2(pointers[call], "setArgument:atIndex:", plus(base, at), index);
}

// The same through the loader: one string goes over, and SpringBoard does the rest.
function makeInSpringBoard(types, final) {
  const { constants, list } = allArguments(final), base = newBytes(constants);
  // Arguments refer to calls and arrays by their places, so those come first.
  run([
    ["signature", types.map(type => [type])],
    ["call", calls.map(call => [signatures[call.types], call.selector])],
    ["array", arrays.map(() => [])],
    ["argument", list.filter(one => !one.selector).map(({ call, index, at, place }) =>
      [call, place || 0, BigInt(at === undefined ? loaded.object : plus(base, at)), index])],
    ["choice", list.filter(one => one.selector).map(({ call, index, selector }) => [call, selector, index])],
    ["member", arrays.flatMap((places, i) => places.map(place => [final(NEW_ARRAY + i), final(place)]))],
  ]);
}

// Runs these sections of the loader once for each of their lists of words.
function run(steps) {
  const words = some(r_nsstr(steps.flatMap(([, rounds]) => rounds.flat()).join(" ")), "string");
  const scanner = some(r_msg2(r_msg2(r_class("NSScanner"), "alloc"), "initWithString:", words), "NSScanner");
  temporary.push(words, scanner);
  r_msg2(newData(packed([scanner])), "getBytes:length:", loaded.scanner, 8);
  // Each section many times, doubled until it is long enough.
  const all = some(r_msg2(r_class("NSMutableArray"), "array"), "list");
  for (const [name, { length }] of steps) {
    if (!length) continue;
    const step = loaded.steps[name];
    for (; step.length < length; step.length *= 2) r_msg2(step.list, "addObjectsFromArray:", step.list);
    r_msg2(all, "addObjectsFromArray:", some(r_msg2(step.list, "subarrayWithRange:", 0, length), "list"));
  }
  r_msg2_main(all, "makeObjectsPerformSelector:", selectorNamed("invoke"));
}

function load() {
  if (!has("NSFunctionExpression", "selector")) fail("This iOS version has no way to look up names.");
  // Objects with their own retain and release are autoreleased by a function that
  // reads the code it returns to. After r_msg2 there is none: that read looks like
  // the end of the call, and the result is junk.
  nameObject(r_msg2_main(r_class("NSCharacterSet"), "whitespaceCharacterSet"), "spaces");
  nameObject(r_msg2(r_class("NSArray"), "array"), "none");
  nameObject(r_msg2(r_class("NSMutableString"), "string"), "found");
  nameObject(r_msg2(r_class("NSExpression"), "expressionForEvaluatedObject"), "anything");
  compile(loader, {});
  const steps = {}, names = ["signature", "call", "array", "argument", "choice", "member", "check"], length = 64;
  const rounds = newBytes(packed(names.flatMap(name => Array(length).fill(objectAt(values[name + "!"].place)))));
  names.forEach((name, i) => {
    const list = r_msg2(r_class("NSMutableArray"), "arrayWithObjects:count:", plus(rounds, 8 * length * i), length);
    steps[name] = { list: keep(list, "list"), length };
  });
  loaded = { object: values.object.slot, scanner: values.scanner.slot, steps };
}

// --- What this iOS version has ---

const known = {};

function has(name, ...methods) {
  const type = r_class(name);
  return type !== NIL && methods.every(method => {
    const key = name + " " + method;
    if (!(key in known)) known[key] = isYes(r_msg2(type, "instancesRespondToSelector:", selectorNamed(method)));
    return known[key];
  });
}

// Looks up many methods at once, for has(): { class: "method method" }.
function lookUp(classes) {
  const found = pointers[values.found.place], questions = [], types = [], first = count;
  for (const name in classes) {
    const type = r_class(name), exists = type !== NIL;
    for (const method of classes[name].split(" ")) {
      known[name + " " + method] = false;
      if (exists) questions.push([first + types.length, method, name]);
    }
    if (exists) types.push(type);
  }
  keepAll(types, types);
  run([["check", questions.map(([place, method]) => [place, method])]]);
  // Digits, read as numbers of 15 digits.
  for (let at = 0; at < questions.length; at += 15) {
    const length = Math.min(15, questions.length - at);
    const digits = String(Number(r_msg2(some(r_msg2(found, "substringWithRange:", at, length), "answer"), "longLongValue"))).padStart(length, "0");
    [...digits].forEach((digit, i) => {
      const [, method, name] = questions[at + i];
      known[name + " " + method] = digit === "1";
    });
  }
}

// --- The Home Screens ---

// The 8 bytes of a slot, as a pointer.
let pointerType;
function peek(name) {
  pointerType = pointerType || newBytes([0x5E, 0x76, 0]);     // "^v"
  return r_msg2(some(r_msg2(r_class("NSValue"), "valueWithBytes:objCType:", values[name].slot, pointerType), "value"), "pointerValue");
}

function peekNumber(name) {
  const view = new DataView(new ArrayBuffer(8));
  view.setBigUint64(0, BigInt(peek(name)));
  return view.getFloat64(0);
}

// A foldable iPhone has a Home Screen on each display, the outer one first:
// SBIconController only knows that one, and the other belongs to its window
// scene. On such an iPhone and on iPad, the Dock floats above the Home Screen.
// Cyanide's iPad Dock hides the usual one, and stays around when that one is back.
const finder = `
[findScreens]
object = @SBIconController sharedInstance
manager1 = object iconManager
+scenes object = @UIApplication sharedApplication
+scenes object = object windowSceneManager
+scenes object = object connectedWindowScenes
+scenes object = object allObjects
+scenes object = object valueForKeyPath: '@unionOfObjects.homeScreenController.iconManager'
+scenes others = @NSMutableArray arrayWithArray: object
+scenes others removeObject: manager1
+scenes manager2 = others lastObject
object = @UIDevice currentDevice
idiom:q = object userInterfaceIdiom
object = manager1 rootFolderController
root1 = object rootFolderView
window = root1 window
top1:R = window safeAreaInsets
+floats object = manager1 floatingDockViewController
+floats float1 = object dockView
+floats object = root1 dockListView
+floats holder1 = object superview
+floats away1:B = holder1 isHidden
+scenes object = manager2 rootFolderController
+scenes root2 = object rootFolderView
+scenes window = root2 window
+scenes top2:R = window safeAreaInsets
+scenes object = manager2 floatingDockViewController
+scenes float2 = object dockView
+scenes object = root2 dockListView
+scenes holder2 = object superview
+scenes away2:B = holder2 isHidden
`;
const finderMethods = {
  SBHIconManager: "floatingDockViewController", SBFloatingDockViewController: "dockView", SpringBoard: "windowSceneManager",
  SBWindowSceneManager: "connectedWindowScenes", SBWindowScene: "homeScreenController", SBHomeScreenController: "iconManager",
};

// Names root1, manager1, and float1 for the program, and the same with 2. "more"
// can find other things on the way: a property read by itself takes 15 calls.
function findHomeScreens(floats, more = "", settings = {}) {
  const scenes = floats && Object.keys(finderMethods).every(name => has(name, finderMethods[name]));
  compile(finder + more, { floats, scenes, ...settings });
  r_msg2_main(objectAt(values["findScreens!"].place), "invoke");
  const isPhone = BigInt(peek("idiom")) === 0n;
  const screens = (scenes && isPhone ? [1, 2] : [1]).map(i => ({
    manager: peek("manager" + i), root: peek("root" + i), top: peekNumber("top" + i),
    float: floats && (peek("holder" + i) === NIL || isYes(peek("away" + i))) ? peek("float" + i) : NIL,
  })).filter(({ root }) => root !== NIL);
  if (!screens.length) fail("The Home Screen was not found.");
  // Both need the same calls.
  if (screens[1] && (screens[0].float === NIL) !== (screens[1].float === NIL)) screens.pop();
  screens.forEach(({ manager, root, float }, i) => {
    nameObject(root, "root" + (i + 1));
    nameObject(manager, "manager" + (i + 1));
    if (float !== NIL) nameObject(float, "float" + (i + 1));
  });
  return screens;
}

