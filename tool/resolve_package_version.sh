#!/usr/bin/env bash
# Resolve the package version for a git ref.
#
#   ref            version
#   tag v1.2.3     1.2.3                  the tag names the release
#   tag latest     newest versioned one   e.g. 1.1.3 (see below)
#   other tag      pubspec.yaml           a tag that is not a version
#   no tag         0.0.0-dev              manual dispatch / branch build
#
# Why `latest` needs this: it is a moving tag, not a version, so building it
# used to emit `rusa-community_latest_amd64.deb` — and dpkg-deb, rpmbuild and
# pacman all reject a version that does not start with a digit.
#
# IMPORTANT: the lookup scans `/releases` and keeps the newest tag that looks
# like a version. It deliberately does NOT use `/releases/latest`: this
# workflow creates a release tagged `latest`, that release becomes GitHub's
# "latest release" (highest tag precedence, not a prerelease), and the endpoint
# then answers `latest` — a ref name, not a version — which fails the build.
# Filtering the list is stable no matter which release GitHub currently flags.
#
# Usage: tool/resolve_package_version.sh [ref-name] [ref-type]
# Ref arguments default to GITHUB_REF_NAME / GITHUB_REF_TYPE.
#
# For the GitHub lookup, pass GITHUB_TOKEN (Actions supplies
# `secrets.GITHUB_TOKEN`) and GITHUB_REPOSITORY. Without them, or when the repo
# has no versioned release yet, this falls back to pubspec.yaml.
#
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

# The newest versioned release tag, e.g. v1.1.3 -> 1.1.3. Empty when no release
# resolves or no repository is known.
#
# Deliberately NOT `/releases/latest`: the `latest` release is published by
# this very workflow and (as the highest-precedence, non-prerelease release)
# becomes GitHub's "latest release", so that endpoint would answer `latest` -
# a ref name, not a version - and the build would fail. Scanning the release
# list and keeping only version-looking tags is stable no matter which release
# GitHub currently flags.
github_latest_version() {
  if [ -z "${GITHUB_REPOSITORY:-}" ]; then
    return 0
  fi
  local api="${GITHUB_API_URL:-https://api.github.com}"
  local json=''
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    json="$(curl -fsSL --max-time 15 \
      -H "Authorization: Bearer ${GITHUB_TOKEN}" \
      -H 'Accept: application/vnd.github+json' \
      "${api}/repos/${GITHUB_REPOSITORY}/releases?per_page=30" 2>/dev/null || true)"
  else
    # Public repository: the endpoint answers unauthenticated too.
    json="$(curl -fsSL --max-time 15 \
      -H 'Accept: application/vnd.github+json' \
      "${api}/repos/${GITHUB_REPOSITORY}/releases?per_page=30" 2>/dev/null || true)"
  fi
  [ -n "$json" ] || return 0
  printf '%s' "$json" \
    | grep -o '"tag_name"[[:space:]]*:[[:space:]]*"[^"]*"' \
    | sed -e 's/.*"\([^"]*\)"$/\1/' -e 's/^v//' \
    | grep -E '^[0-9][0-9A-Za-z.+~-]*$' \
    | head -n 1 \
    || true
}

source_of_version=''
case "$ref_type" in
  tag)
    tag_version="${ref_name#v}"
    case "$tag_version" in
      [0-9]*)
        version="$tag_version"
        source_of_version="tag ${ref_name}"
        ;;
      latest)
        # The moving tag: take the newest versioned release.
        version="$(github_latest_version)"
        if [ -n "$version" ]; then
          source_of_version="newest versioned release"
          # The moving tag is expected to sit on the released commit. If the
          # tree has moved on, the package will still carry the released
          # version (that is what "latest" means here) — but say so, because
          # its contents are then newer than the version implies.
          tree_version="$(resolve_pubspec_version)"
          if [ -n "$tree_version" ] && [ "$tree_version" != "$version" ]; then
            echo "resolve_package_version: warning: this tree is ${tree_version} but" \
                 "the newest versioned release is ${version}; packaging as ${version}." >&2
            echo "resolve_package_version: warning: bump and tag the release if these" \
                 "should match." >&2
          fi
        else
          version="$(resolve_pubspec_version)"
          source_of_version="pubspec.yaml (no versioned release found)"
        fi
        ;;
      *)
        # A tag that is neither a version nor `latest`: package the tree's own
        # version rather than adopting an unrelated release's number.
        version="$(resolve_pubspec_version)"
        source_of_version="pubspec.yaml (tag ${ref_name} is not a version)"
        ;;
    esac
    ;;
  *)
    version="0.0.0-dev"
    source_of_version="development build (no tag)"
    ;;
esac

if ! printf '%s' "$version" | grep -Eq '^[0-9][0-9A-Za-z.+~-]*$'; then
  echo "resolve_package_version: no usable version for ref '${ref_name}' (${ref_type})." >&2
  echo "resolve_package_version: source: ${source_of_version:-none}, value: '${version:-empty}'." >&2
  echo "resolve_package_version: dpkg, rpm and pacman all require a version that starts with a digit." >&2
  exit 1
fi

echo "resolve_package_version: ${version} (from ${source_of_version})" >&2
printf '%s\n' "$version"
