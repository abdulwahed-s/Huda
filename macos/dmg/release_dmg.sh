#!/bin/bash
# Turns a built Huda app into the DMG people download from GitHub: re-signs a
# copy with the Developer ID certificate, has Apple notarize it, packs it with
# build_dmg.sh, then signs and notarizes the DMG too.
#
#   macos/dmg/release_dmg.sh <path/to/huda.app> <out.dmg>
#
# Needs the "Developer ID Application" certificate in the keychain, and:
#   APP_PROFILE, WIDGET_PROFILE              Developer ID provisioning profiles
#   NOTARY_KEY, NOTARY_KEY_ID, NOTARY_ISSUER App Store Connect API key (.p8 path)
# SKIP_NOTARIZATION=1 tries everything else locally. Never publish that DMG.
set -euo pipefail
if [[ $# -ne 2 || ! -d "$1/Contents" ]]; then
  echo "usage: $0 <path/to/huda.app> <out.dmg>" >&2
  exit 1
fi
: "${APP_PROFILE:?}" "${WIDGET_PROFILE:?}"
if [[ "${SKIP_NOTARIZATION:-}" != 1 ]]; then
  : "${NOTARY_KEY:?}" "${NOTARY_KEY_ID:?}" "${NOTARY_ISSUER:?}"
fi

here="$(cd "$(dirname "$0")" && pwd)"
out="$2"
work="$(mktemp -d)"
mount="$work/mount"
cleanup() {
  if [[ -d "$mount" ]]; then hdiutil detach "$mount" -force >/dev/null 2>&1 || true; fi
  rm -rf "$work"
}
trap cleanup EXIT

identity="$(security find-identity -v -p codesigning \
  | awk '/"Developer ID Application: /{print $2; exit}')"
if [[ -z "$identity" ]]; then
  echo "::error::No valid Developer ID Application certificate in the keychain" >&2
  exit 1
fi

# Apple's timestamp server fails now and then.
sign() {
  local attempt
  for attempt in 1 2 3; do
    if codesign --force --timestamp --sign "$identity" "$@"; then return 0; fi
    echo "codesign failed (attempt $attempt)" >&2
    sleep $((attempt * 5))
  done
  return 1
}

notarize() {
  if [[ "${SKIP_NOTARIZATION:-}" == 1 ]]; then
    echo "Skipping notarization of $(basename "$1")"
    return 0
  fi
  local key=(--key "$NOTARY_KEY" --key-id "$NOTARY_KEY_ID" --issuer "$NOTARY_ISSUER")
  local result="$work/notary.json" status id
  # The status decides, not the exit code: a rejected file can still exit 0.
  xcrun notarytool submit "$1" "${key[@]}" --wait --timeout 45m \
    --output-format json > "$result" || true
  status="$(plutil -extract status raw -o - "$result" 2>/dev/null || true)"
  id="$(plutil -extract id raw -o - "$result" 2>/dev/null || true)"
  echo "Notarization of $(basename "$1"): ${status:-no answer} ${id:-}"
  if [[ "$status" != Accepted ]]; then
    cat "$result" >&2
    if [[ -n "$id" ]]; then xcrun notarytool log "$id" "${key[@]}" >&2 || true; fi
    echo "::error::Apple did not notarize $(basename "$1")" >&2
    return 1
  fi
}

staple() {
  if [[ "${SKIP_NOTARIZATION:-}" == 1 ]]; then return 0; fi
  xcrun stapler staple "$1"
}

check_app() {
  codesign --verify --deep --strict --verbose=1 "$1"
  if [[ "${SKIP_NOTARIZATION:-}" != 1 ]]; then
    xcrun stapler validate "$1"
    spctl --assess --type execute --verbose=2 "$1"
  fi
}

app="$work/Huda.app"
widget="$app/Contents/PlugIns/HudaMacWidgetExtension.appex"
ditto "$1" "$app"
xattr -cr "$app"

python3 "$here/check_profile.py" "$app" "$APP_PROFILE" "$identity" "$work/app.plist"
python3 "$here/check_profile.py" "$widget" "$WIDGET_PROFILE" "$identity" "$work/widget.plist"
cp "$APP_PROFILE" "$app/Contents/embedded.provisionprofile"
cp "$WIDGET_PROFILE" "$widget/Contents/embedded.provisionprofile"

# Inside out: whatever contains signed code is signed after it.
while IFS= read -r -d '' nested; do
  sign --options runtime "$nested"
done < <(find "$app/Contents" -depth \( -name '*.framework' -o -name '*.dylib' \) -print0)
sign --options runtime --entitlements "$work/widget.plist" "$widget"
sign --options runtime --entitlements "$work/app.plist" "$app"
codesign --verify --deep --strict "$app"

# The app gets its own ticket, so it still opens offline once it is copied out.
ditto -c -k --keepParent "$app" "$work/Huda.zip"
notarize "$work/Huda.zip"
staple "$app"
check_app "$app"

rm -f "$out"
"$here/build_dmg.sh" "$app" "$out"
sign "$out"
notarize "$out"
staple "$out"

# Check what people will get, not just what went in.
codesign --verify --strict "$out"
mkdir "$mount"
hdiutil attach "$out" -nobrowse -readonly -mountpoint "$mount" >/dev/null
check_app "$mount/Huda.app"
if [[ "${SKIP_NOTARIZATION:-}" != 1 ]]; then
  xcrun stapler validate "$out"
  spctl --assess --type open --context context:primary-signature --verbose=2 "$out"
fi
echo "Ready: $out"
