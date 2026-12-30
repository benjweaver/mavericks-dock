#!/bin/sh
# Prints the "images" entries of mavericks-dock.js. Run it after changing
# Tweak/Glass.h and paste the result over the old entries.
set -eu
cd "$(dirname "$0")"
out="$(mktemp -d)"
trap 'rm -rf "$out"' EXIT
clang -fobjc-arc -Wall -Wextra -Werror -framework Foundation -framework CoreGraphics -framework ImageIO images.m -o "$out/images"
"$out/images"
