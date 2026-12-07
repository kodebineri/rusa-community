#!/usr/bin/env bash
# Copy release files into <dest> with the version replaced by "latest" in each
# filename, so a build of 1.1.3 yields the "latest" release's asset names:
#
#   rusa-community_1.1.3_amd64.deb            -> rusa-community_latest_amd64.deb
#   rusa-community-1.1.3-1-x86_64.pkg.tar.zst -> rusa-community-latest-1-x86_64.pkg.tar.zst
#   rusa-community_1.1.3_windows_x64.zip      -> rusa-community_latest_windows_x64.zip
#   KEY.gpg                                   -> KEY.gpg (no version in the name)
#
# Only the filename changes: the bytes, and therefore the package metadata
# inside (control, RPM header, .PKGINFO), are untouched. A `.sig` next to a
# package is renamed the same way and stays valid because its content does not
# change.
#
# Usage: tool/stage_latest_assets.sh <version> <dest> <file>...
# Missing files are skipped; the script fails only if nothing matched.
set -euo pipefail

if [ "$#" -lt 3 ]; then
  echo "usage: $0 <version> <dest> <file>..." >&2
  exit 2
fi

version="$1"
dest="$2"
shift 2

case "$version" in
  ''|latest)
    echo "stage_latest_assets: refusing to stage with version '${version}'." >&2
    exit 1
    ;;
esac

mkdir -p "$dest"
staged=0
for src in "$@"; do
  [ -f "$src" ] || continue
  base="$(basename "$src")"
  name="${base//"$version"/latest}"
  cp -f "$src" "${dest}/${name}"
  printf '%s -> %s\n' "$base" "$name"
  staged=$((staged + 1))
done

if [ "$staged" -eq 0 ]; then
  echo "stage_latest_assets: no input files matched." >&2
  exit 1
fi

echo "stage_latest_assets: staged ${staged} file(s) in ${dest}."
