#!/usr/bin/env bash
# Resolve the package version for a git ref.
#
#   ref            version
#   tag v1.2.3     1.2.3          the tag names the release
#   other tag      pubspec.yaml   a tag that is not a version
#   no tag         0.0.0-dev      manual dispatch / branch build
#
# There is no `latest` case: the `latest` release is never built. It is
# assembled by .github/workflows/publish-latest-release.yml, which copies the
# newest versioned release's assets and renames them
# (rusa-community_1.1.3_amd64.deb -> rusa-community_latest_amd64.deb).
#
# Why a fallback to pubspec exists at all: dpkg-deb, rpmbuild and pacman all
# reject a version that does not start with a digit, so a tag that is not a
# version must never reach the package metadata.
#
# Usage: tool/resolve_package_version.sh [ref-name] [ref-type]
# Ref arguments default to GITHUB_REF_NAME / GITHUB_REF_TYPE.
# The resolved version is printed on stdout; diagnostics go to stderr.
set -euo pipefail

cd "$(dirname "$0")/.."

ref_name="${1:-${GITHUB_REF_NAME:-}}"
ref_type="${2:-${GITHUB_REF_TYPE:-}}"

# `1.1.3+8` -> `1.1.3`: the `+8` is a Flutter build number, not part of the
# package version.
pubspec_version=''
resolve_pubspec_version() {
  if [ -z "$pubspec_version" ]; then
    local full
    full="$(sed -n 's/^version:[[:space:]]*//p' pubspec.yaml | head -n 1 | tr -d '[:space:]')"
    pubspec_version="${full%%+*}"
  fi
  printf '%s' "$pubspec_version"
}

source_of_version=''
if [ "$ref_type" = "tag" ]; then
  tag_version="${ref_name#v}"
  case "$tag_version" in
    [0-9]*)
      version="$tag_version"
      source_of_version="tag ${ref_name}"
      ;;
    *)
      version="$(resolve_pubspec_version)"
      source_of_version="pubspec.yaml (tag ${ref_name} is not a version)"
      ;;
  esac
else
  version="0.0.0-dev"
  source_of_version="development build (no tag)"
fi

if ! printf '%s' "$version" | grep -Eq '^[0-9][0-9A-Za-z.+~-]*$'; then
  echo "resolve_package_version: no usable version for ref '${ref_name}' (${ref_type})." >&2
  echo "resolve_package_version: source: ${source_of_version:-none}, value: '${version:-empty}'." >&2
  echo "resolve_package_version: dpkg, rpm and pacman all require a version that starts with a digit." >&2
  exit 1
fi

echo "resolve_package_version: ${version} (from ${source_of_version})" >&2
printf '%s\n' "$version"
