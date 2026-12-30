#!/bin/sh
# Populate local checkouts only. Never push or publish.
set -eu
: "${APT_ROOT:?Set APT_ROOT to the apt checkout}"
: "${SITE_ROOT:?Set SITE_ROOT to the portfolio checkout}"
cd "$(dirname "$0")/.."
id=dev.benjweaver.mavericksdock
version=$(awk '/^Version:/{print $2}' control)
deb=${id}_${version}_iphoneos-arm64.deb
test -f "$APT_ROOT/scripts/build.mjs"
test -f "$SITE_ROOT/src/data/projects.ts"
scripts/check-package.sh
if test -e "$APT_ROOT/debs/$deb"; then
    cmp "packages/rootless/$deb" "$APT_ROOT/debs/$deb"
fi
mkdir -p "$APT_ROOT/packages/$id" "$APT_ROOT/public/art/$id"
cp "packages/rootless/$deb" "$APT_ROOT/debs/"
cp Depiction/changelog.md Depiction/package.json "$APT_ROOT/packages/$id/"
mkdir -p "$APT_ROOT/public/screenshots"
cp Depiction/screenshots/* "$APT_ROOT/public/screenshots/"
cp Depiction/art/*.png "$APT_ROOT/public/art/$id/"
cp Artwork/icon.png "$APT_ROOT/public/icons/$id.png"
(cd "$APT_ROOT" && npm run build)
cp "$APT_ROOT/dist/depictions/$id/sileo.json" Depiction/
grep -q "^Package: $id$" "$APT_ROOT/dist/Packages"
cp Site/mavericks-dock.astro "$SITE_ROOT/src/pages/projects/"
cp Artwork/icon.png "$SITE_ROOT/src/assets/projects/mavericks-dock.png"
cp Site/mavericks.png "$SITE_ROOT/src/assets/projects/mavericks-dock-glass.png"
cp Site/classic.png "$SITE_ROOT/src/assets/projects/mavericks-dock-classic.png"
cp Site/unlabeled.png "$SITE_ROOT/src/assets/projects/mavericks-dock-unlabeled.png"
cp Site/dark.png "$SITE_ROOT/src/assets/projects/mavericks-dock-dark.png"
cp Site/glassy.png "$SITE_ROOT/src/assets/projects/mavericks-dock-glassy.png"
cp Site/tinted.png "$SITE_ROOT/src/assets/projects/mavericks-dock-tinted.png"
cp Site/labels.png "$SITE_ROOT/src/assets/projects/mavericks-dock-labels.png"
cd "$SITE_ROOT"
python3 - <<'PY'
from pathlib import Path
p = Path('src/data/projects.ts')
s = p.read_text()
if "name: 'Mavericks Dock'" not in s:
    start = s.index("  {\n    name: 'Graviboard'")
    s = s[:start] + """  {
    name: 'Mavericks Dock',
    summary:
      'Bring the frosted Mavericks shelf or the dark iOS 6 Dock to your Home Screen, with moving reflections and a bounce when a notification banner arrives.',
    href: '/projects/mavericks-dock',
    icon: mavericksDockIcon,
    repo: 'https://github.com/benjweaver/mavericks-dock',
    tags: ['Objective-C', 'Theos', 'iOS', 'Jailbreak'],
    label: [
      { ask: 'required', text: 'A rootless jailbroken device on iOS 15 or later' },
      { ask: 'none', text: 'No networking code' },
      { ask: 'none', text: 'No account or telemetry' },
    ],
    era: 'current',
  },
""" + s[start:]
    p.write_text(s.replace("import native3dTouchIcon", "import mavericksDockIcon from '../assets/projects/mavericks-dock.png'\nimport native3dTouchIcon"))
PY
node_modules/.bin/prettier --write src/pages/projects/mavericks-dock.astro
npm run images
npm run check
