#!/usr/bin/env python3
"""Publish the `latest` release as a renamed copy of the newest versioned release.

Nothing is built here. The script:

  1. finds the newest release whose tag looks like a version (v1.1.3),
     ignoring `latest` and the `v0.0.0-dev` prerelease;
  2. downloads every asset of that release;
  3. renames each file, replacing the version in the name with `latest`
     (rusa-community_1.1.3_amd64.deb -> rusa-community_latest_amd64.deb);
  4. recreates the `latest` release from those renamed files.

The bytes are never modified, so package metadata inside each file and any
detached signature stay valid - only the download name changes.

Usage:
  tool/publish_latest_release.py [--dry-run]

Environment:
  GITHUB_TOKEN       required; needs `contents: write` to create the release
  GITHUB_REPOSITORY  owner/repo (Actions provides it)
  GITHUB_API_URL     optional, defaults to https://api.github.com
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

LATEST_TAG = "latest"
VERSION_RE = re.compile(r"^[0-9][0-9A-Za-z.+~-]*$")


def env(name: str, default: str | None = None) -> str:
    value = os.environ.get(name, default)
    if value is None:
        sys.exit(f"publish_latest_release: {name} is not set.")
    return value


def api_request(method: str, url: str, token: str = "", data: bytes | None = None,
                content_type: str = "application/json",
                accept: str = "application/vnd.github+json") -> tuple[int, bytes]:
    req = urllib.request.Request(url, data=data, method=method)
    # A public repository answers reads anonymously, so an empty token is
    # allowed for a dry run; writes still require one.
    if token:
        req.add_header("Authorization", f"Bearer {token}")
    req.add_header("Accept", accept)
    if data is not None:
        req.add_header("Content-Type", content_type)
    try:
        with urllib.request.urlopen(req, timeout=300) as resp:
            return resp.status, resp.read()
    except urllib.error.HTTPError as exc:
        return exc.code, exc.read()


def api_json(method: str, url: str, token: str = "", payload: dict | None = None) -> dict:
    body = json.dumps(payload).encode() if payload is not None else None
    status, raw = api_request(method, url, token, body)
    if status >= 300:
        sys.exit(f"publish_latest_release: {method} {url} -> {status}: {raw[:400]!r}")
    return json.loads(raw) if raw else {}


def newest_versioned_release(api: str, repo: str, token: str) -> dict:
    """The newest non-prerelease release whose tag is a version."""
    releases = api_json("GET", f"{api}/repos/{repo}/releases?per_page=100", token)
    for rel in releases:
        tag = (rel.get("tag_name") or "").removeprefix("v")
        if rel.get("draft") or rel.get("prerelease"):
            continue
        if tag == LATEST_TAG:
            continue
        if VERSION_RE.match(tag):
            return rel
    sys.exit("publish_latest_release: no versioned release found to copy.")


def renamed(name: str, version: str) -> str:
    return name.replace(version, "latest")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dry-run", action="store_true",
                        help="resolve and rename only; no API writes")
    parser.add_argument("--repo",
                        help="owner/repo (defaults to GITHUB_REPOSITORY); lets you "
                             "preview locally without exporting anything")
    args = parser.parse_args()

    # Reads work anonymously, so a dry run needs neither a token nor Actions.
    repo = args.repo or os.environ.get("GITHUB_REPOSITORY", "")
    if not repo:
        sys.exit("publish_latest_release: pass --repo owner/repo or set GITHUB_REPOSITORY.")
    token = os.environ.get("GITHUB_TOKEN", "")
    if not args.dry_run and not token:
        sys.exit("publish_latest_release: GITHUB_TOKEN is required to publish.")
    api = os.environ.get("GITHUB_API_URL", "https://api.github.com").rstrip("/")

    source = newest_versioned_release(api, repo, token)
    version = source["tag_name"].removeprefix("v")
    assets = source.get("assets") or []
    if not assets:
        sys.exit(f"publish_latest_release: release {source['tag_name']} has no assets.")

    print(f"Source release: {source['tag_name']} ({len(assets)} assets)")
    for asset in assets:
        print(f"  {asset['name']} -> {renamed(asset['name'], version)}")
    if args.dry_run:
        print("Dry run: no changes made.")
        return 0

    workdir = os.path.join(os.environ.get("RUNNER_TEMP", "build"), "latest-assets")
    os.makedirs(workdir, exist_ok=True)

    # 1. Download and rename every asset.
    #    The asset endpoint returns the file only with the binary Accept
    #    header; the JSON media type yields metadata instead, which would
    #    silently publish 1 KB stubs in place of the real packages.
    downloaded = []
    for asset in assets:
        name = renamed(asset["name"], version)
        target = os.path.join(workdir, name)
        print(f"Downloading {asset['name']} ({asset['size']} bytes)")
        status, raw = api_request(
            "GET", asset["url"], token,
            accept="application/octet-stream",
            content_type="application/octet-stream")
        if status >= 300:
            sys.exit(f"publish_latest_release: download {asset['name']} -> {status}")
        if len(raw) != asset["size"]:
            sys.exit(f"publish_latest_release: {asset['name']} downloaded "
                     f"{len(raw)} bytes, expected {asset['size']}.")
        with open(target, "wb") as fh:
            fh.write(raw)
        downloaded.append((name, target))

    # 2. Drop the previous `latest` release so it cannot keep stale assets.
    status, _ = api_request("GET", f"{api}/repos/{repo}/releases/tags/{LATEST_TAG}", token)
    if status == 200:
        rel = api_json("GET", f"{api}/repos/{repo}/releases/tags/{LATEST_TAG}", token)
        print(f"Deleting previous {LATEST_TAG} release {rel['id']}")
        api_json("DELETE", f"{api}/repos/{repo}/releases/{rel['id']}", token)
    elif status != 404:
        sys.exit(f"publish_latest_release: lookup of {LATEST_TAG} -> {status}")

    # 3. Create the release. `make_latest: false` keeps GitHub's "Latest"
    #    badge on the versioned release this mirrors.
    release = api_json("POST", f"{api}/repos/{repo}/releases", token, {
        "tag_name": LATEST_TAG,
        "name": f"Latest Build (v{version})",
        "body": (f"Rolling copy of [v{version}]"
                 f"(https://github.com/{repo}/releases/tag/v{version}).\n\n"
                 "Identical files under `_latest_` names for a stable download "
                 "link. The versioned release is the canonical one."),
        "prerelease": False,
        "make_latest": "false",
    })
    print(f"Created {LATEST_TAG} release {release['id']}")

    # 4. Upload every renamed file.
    upload_url = release["upload_url"].split("{")[0]
    for name, path in downloaded:
        with open(path, "rb") as fh:
            payload = fh.read()
        status, raw = api_request(
            "POST", f"{upload_url}?name={urllib.parse.quote(name)}", token,
            payload, content_type="application/octet-stream")
        if status >= 300:
            sys.exit(f"publish_latest_release: upload {name} -> {status}: {raw[:300]!r}")
        print(f"Uploaded {name} ({len(payload)} bytes)")

    print(f"Done: {len(downloaded)} asset(s) on the {LATEST_TAG} release.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
