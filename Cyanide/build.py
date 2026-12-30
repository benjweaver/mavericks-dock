#!/usr/bin/env python3
"""Makes the script from source/ and from the program that the built-in version of Cyanide has.

Usage: ./build.py <folder of a Cyanide-terminus checkout with that version>
"""
import pathlib, re, subprocess, sys

here = pathlib.Path(__file__).resolve().parent
tweaks = pathlib.Path(sys.argv[1]) / "Cyanide" / "tweaks"

# Only the scripts ask SpringBoard whether it has a method this way.
CHECK = """
[check]
do nextMade
do find
answer:B = made instancesRespondToSelector: selector
object = @NSNumber numberWithBool: answer
object = object stringValue
found appendString: object
"""

def program(file, name):
    text = (tweaks / file).read_text()
    return re.search(name + r' = @?R"PROGRAM\((.*?)\)PROGRAM"', text, re.S).group(1)

def language():
    text = (tweaks / "remote_program.h").read_text()
    lines = text[text.index("//  A line is one call"):].split("//\n")[0].rstrip("\n")
    return re.sub(r"(?m)^//  ", "// ", lines)

def part(match):
    kind, *names = match[1].split()
    if kind == "engine": return fill((here / "source" / "engine.js").read_text().rstrip("\n"))
    if kind == "language": return language()
    if kind == "loader": return program("remote_program.m", "kRPLoader") + CHECK
    if kind == "program": return program(*names)
    if kind == "images": return subprocess.run([here / "images.sh"], check=True, capture_output=True, text=True).stdout.rstrip("\n")
    raise SystemExit("What is " + match[0] + "?")

def fill(text):
    return re.sub(r"\{\{(\w.*?)\}\}", part, text)

[out] = here.glob("*.js")
out.write_text(fill((here / "source" / "main.js").read_text()))
print("Made", out.name)
