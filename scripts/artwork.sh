#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
clang -Wall -Wextra -Werror -fobjc-arc -framework AppKit -framework CoreGraphics Artwork/render.m -o build/render
build/render
