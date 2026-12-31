#!/bin/bash
# Packs a built Huda app into the Mac install window.
#
#   pip install dmgbuild==2.0.0
#   macos/dmg/build_dmg.sh build/macos/Build/Products/Release/huda.app Huda.dmg
#
# The app goes in exactly as given. For a public download use release_dmg.sh,
# which also signs and notarizes.
set -euo pipefail
if [[ $# -ne 2 || ! -d "$1/Contents" ]]; then
  echo "usage: $0 <path/to/huda.app> <out.dmg>" >&2
  exit 1
fi
here="$(cd "$(dirname "$0")" && pwd)"
defines=(-D "here=$here" -D "app=${1%/}")
for candidate in "$1/Contents/Resources/AppIcon.icns" "$1/Contents/Resources/huda_icon.icns"; do
  if [[ -f "$candidate" ]]; then
    defines+=(-D "icon=$candidate")
    break
  fi
done
"${DMGBUILD:-dmgbuild}" -s "$here/settings.py" "${defines[@]}" Huda "$2"
