#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

fail() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

[[ "$(uname -s)" == "Darwin" ]] || fail "This script must run on macOS."

for tool in flutter codesign create-dmg lipo; do
  command -v "$tool" >/dev/null 2>&1 || fail "Required tool not found: $tool"
done

APP_NAME="Rusa.app"
EXECUTABLE="Contents/MacOS/Rusa"
ENTITLEMENTS="macos/Runner/Release.entitlements"
BUILD_APP="build/macos/Build/Products/Release/$APP_NAME"
DIST_DIR="dist"
STAGE_DIR="build/macos/dmg-stage"

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  printf 'Usage: %s [version]\n\nBuilds both macOS DMGs. Defaults to version 0.0.0-dev.\n' "$0"
  exit 0
fi
(( $# <= 1 )) || fail "Usage: $0 [version]"

# Match the release-asset naming used by the existing workflows:
#   rusa-community_<version>_<os>_<arch>.<ext>
# Accept either `1.2.3` or `v1.2.3`; the leading v is not part of the filename.
VERSION="${1:-0.0.0-dev}"
VERSION="${VERSION#v}"
[[ -n "$VERSION" ]] || VERSION="0.0.0-dev"

arch_label() {
  case "$1" in
  universal) printf 'universal' ;;
  apple-silicon) printf 'arm64' ;;
  *) fail "unknown variant: $1" ;;
  esac
}

dmg_path() {
  printf '%s/rusa-community_%s_macos_%s.dmg' \
    "$DIST_DIR" "$VERSION" "$(arch_label "$1")"
}

# The script isolates Flutter's config so it can force each architecture without
# changing the user's global `flutter config`. Legacy ~/.flutter_settings wins
# over XDG_CONFIG_HOME, so refuse to run if it pins the flag we need to change.
if [[ -f "$HOME/.flutter_settings" ]] &&
  grep -q '"enable-macos-arm64-only"' "$HOME/.flutter_settings"; then
  fail "Legacy ~/.flutter_settings pins enable-macos-arm64-only. Move it to ~/.config/flutter/settings or remove that key."
fi

TMP_CONFIG="$(mktemp -d "${TMPDIR:-/tmp}/rusa-flutter-config.XXXXXX")"
trap 'rm -rf "$TMP_CONFIG"' EXIT

write_flutter_config() {
  local arm64_only="$1"
  printf '{\n  "enable-macos-desktop": true,\n  "enable-macos-arm64-only": %s\n}\n' \
    "$arm64_only" >"$TMP_CONFIG/settings"
}

# Do not inherit a conflicting FLUTTER_MACOS_ARM64_ONLY from the caller's shell.
write_flutter_config false
export XDG_CONFIG_HOME="$TMP_CONFIG"
unset FLUTTER_MACOS_ARM64_ONLY

flutter clean

rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR" "$DIST_DIR"

assert_archs() {
  local variant="$1"
  local archs
  archs="$(lipo -archs "$BUILD_APP/$EXECUTABLE")"
  printf '  architectures: %s\n' "$archs"

  case "$variant" in
  universal)
    grep -qw x86_64 <<<"$archs" && grep -qw arm64 <<<"$archs" ||
      fail "universal build is missing x86_64 and/or arm64 slices"
    ;;
  apple-silicon)
    [[ "$archs" == "arm64" ]] ||
      fail "Apple Silicon build must contain only arm64, got: $archs"
    ;;
  *) fail "unknown variant: $variant" ;;
  esac
}

build_and_stage() {
  local variant="$1"
  local arm64_only="$2"
  local stage_app="$STAGE_DIR/$variant/$APP_NAME"

  printf '\n==> Building %s\n' "$variant"
  write_flutter_config "$arm64_only"
  flutter build macos --release

  [[ -d "$BUILD_APP" ]] || fail "build output not found: $BUILD_APP"
  assert_archs "$variant"

  printf '==> Signing %s\n' "$variant"
  codesign --force --deep --sign - \
    --entitlements "$ENTITLEMENTS" \
    "$BUILD_APP"
  codesign --verify --deep --strict --verbose=2 "$BUILD_APP"

  mkdir -p "$(dirname "$stage_app")"
  rm -rf "$stage_app"
  cp -Rp "$BUILD_APP" "$stage_app"
}

create_dmg() {
  local variant="$1"
  local volname="$2"
  local source="$STAGE_DIR/$variant/$APP_NAME"
  local output
  output="$(dmg_path "$variant")"

  [[ -d "$source" ]] || fail "staged app not found: $source"

  printf '\n==> Creating %s\n' "$output"
  rm -rf "$DIST_DIR/dmg"
  create-dmg \
    --volname "$volname" \
    --window-pos 200 120 \
    --window-size 600 400 \
    --icon-size 100 \
    --icon "$APP_NAME" 175 190 \
    --hide-extension "$APP_NAME" \
    --app-drop-link 425 190 \
    --format UDZO \
    --overwrite \
    "$output" \
    "$source"
}

build_and_stage universal false
build_and_stage apple-silicon true

create_dmg universal "Rusa Universal"
create_dmg apple-silicon "Rusa Apple Silicon"

printf '\n==> DMGs ready:\n'
ls -lh "$(dmg_path universal)" "$(dmg_path apple-silicon)"
