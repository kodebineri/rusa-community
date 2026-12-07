#!/usr/bin/env bash
# Resolve the Linux package version for a git ref.
#
#   ref            version
#   tag v1.2.3     1.2.3            the tag names the release
#   tag latest     latest release   the version of the release GitHub marks as
#                                   latest (falling back to pubspec.yaml)
#   anything else  0.0.0-dev        manual dispatch / branch build
#
# Why: `latest` is a moving tag, not a version, so building it used to emit
# `rusa-community_latest_amd64.deb` — and dpkg-deb, rpmbuild and pacman all
# reject a version that does not start with a digit. Instead the package is
# named after the release GitHub flags as latest, so pushing `latest` on top of
# the v1.1.3 release produces rusa-community_1.1.3_amd64.deb: same package, same
# version, rebuilt and re-published.
#
# Usage: tool/resolve_package_version.sh [ref-name] [ref-type]
# Ref arguments default to GITHUB_REF_NAME / GITHUB_REF_TYPE.
#
# For the GitHub lookup, pass GITHUB_TOKEN (Actions supplies
# `secrets.GITHUB_TOKEN`) and GITHUB_REPOSITORY. Without them, or when the repo
# has no release yet, this falls back to pubspec.yaml.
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

# The tag of the release GitHub flags as latest, e.g. v1.1.3 -> 1.1.3. Empty
# when there is no release, the API is unreachable, or no repository is known.
github_latest_version() {
  if [ -z "${GITHUB_REPOSITORY:-}" ]; then
    return 0
  fi
  local api="${GITHUB_API_URL:-https://api.github.com}"
  local json='' tag=''
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    json="$(curl -fsSL --max-time 15 \
      -H "Authorization: Bearer ${GITHUB_TOKEN}" \
      -H 'Accept: application/vnd.github+json' \
      "${api}/repos/${GITHUB_REPOSITORY}/releases/latest" 2>/dev/null || true)"
  else
    # Public repository: the endpoint answers unauthenticated too.
    json="$(curl -fsSL --max-time 15 \
      -H 'Accept: application/vnd.github+json' \
      "${api}/repos/${GITHUB_REPOSITORY}/releases/latest" 2>/dev/null || true)"
  fi
  [ -n "$json" ] || return 0
  tag="$(printf '%s' "$json" \
    | grep -o '"tag_name"[[:space:]]*:[[:space:]]*"[^"]*"' \
    | head -n 1 \
    | sed -e 's/.*"\([^"]*\)"$/\1/' -e 's/^v//' || true)"
  printf '%s' "$tag"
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
      *)
        version="$(github_latest_version)"
        if [ -n "$version" ]; then
          source_of_version="GitHub's latest release"
          # The moving tag is expected to sit on the released commit. If the
          # tree has moved on, the package will still carry the released
          # version (that is what "latest" means here) — but say so, because
          # its contents are then newer than the version implies.
          tree_version="$(resolve_pubspec_version)"
          if [ -n "$tree_version" ] && [ "$tree_version" != "$version" ]; then
            echo "resolve_package_version: warning: this tree is ${tree_version} but" \
                 "GitHub's latest release is ${version}; packaging as ${version}." >&2
            echo "resolve_package_version: warning: bump and tag the release if these" \
                 "should match." >&2
          fi
        else
          version="$(resolve_pubspec_version)"
          source_of_version="pubspec.yaml (no GitHub release resolved)"
        fi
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
