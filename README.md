# Rusa

**Rusa — a MongoDB database client, for desktop and mobile.**

[![Linux packages](https://github.com/kodebineri/rusa-community/actions/workflows/build-linux-packages.yml/badge.svg)](https://github.com/kodebineri/rusa-community/actions/workflows/build-linux-packages.yml)
[![Windows build](https://github.com/kodebineri/rusa-community/actions/workflows/build-windows.yml/badge.svg)](https://github.com/kodebineri/rusa-community/actions/workflows/build-windows.yml)
[![Google Play](https://img.shields.io/badge/Google_Play-Rusa-3DDC84?logo=googleplay&logoColor=white)][play]

Rusa is an independent, open-source GUI client for MongoDB, built with
[Flutter](https://flutter.dev). Browse and edit documents, build aggregation
pipelines, analyse schemas, manage indexes, and run a mongosh-style shell —
from a Linux, Windows or macOS desktop, an Android phone, or a tablet.

Out of the box, Rusa runs fully offline against a built-in local database
engine seeded with sample data, so you can explore every feature without a
server. When you are ready for live data, connect with a standard
`mongodb://` or `mongodb+srv://` URI — self-hosted deployments, replica sets,
and MongoDB Atlas are all supported.

**Private by design:** no account, no ads, no analytics, no telemetry. Saved
connection profiles are kept in your device's encrypted platform storage
(libsecret on Linux, DPAPI on Windows, Keychain on macOS and iOS, Keystore on
Android), and your data only ever travels between your device and the server you
point it at.

Rusa is free software under the **GPL-3.0** licence.

---

## Contents

- [About Rusa](#about-rusa) — features and platform support
- [Installing](#installing) — Linux (APT / pacman / DNF), Windows, Android, iOS, macOS, and from source
- [Verifying packages](#verifying-packages) — the repository signing key
- [Documentation](#documentation)
- [Licence and trademark](#licence-and-trademark)

## About Rusa

### Features

**Connect**

- `mongodb://` and `mongodb+srv://` connection strings
- Self-hosted MongoDB, replica sets, and MongoDB Atlas
- Authentication Database field (`authSource`, defaults to `admin`) so Docker
  root users connect without editing the URI
- Optional SSH tunnel through a bastion host (password or private-key auth)
  for servers that are not directly reachable
- Save connection profiles in encrypted platform storage and reuse them after
  a restart

**Browse and query**

- Databases and collections in a searchable sidebar
- Documents as a tree, formatted JSON, or a table
- Filter, project, sort, skip, and limit — queries only run when you press
  **Find**, so large result sets are never fetched by accident

**Aggregation pipelines**

- Visual pipeline builder with raw JSON editing
- `$match`, `$group`, `$sort`, `$project`, `$limit`, `$skip`, `$unwind`,
  `$count`, and `$lookup` stages
- Stage presets, enable/disable toggles, and paginated previews
- Save a pipeline as a view

**Schema and indexes**

- Schema analysis: field types, distributions, distinct counts, missing
  values, min/max
- Create and drop indexes, including unique indexes
- The protected `_id_` index is clearly marked

**Documents and data**

- Insert, edit, clone, and delete documents
- Import and export JSON and CSV — clipboard or file
- Inspect a view's DDL, update the view, or copy its pipeline to Aggregations

**Shell**

- mongosh-style terminal with command history and Tab completion
- Destructive operations ask for confirmation before they run

**Look and feel**

- Eight themes across dark and light palettes (Rain Forest Night, Dracula,
  Tokyo Night, Night Owl, and their light variants)
- Responsive layouts for desktop, tablet, and phone, with finger-sized touch
  targets

### Platform support

| Platform | Status | How to get it |
| --- | --- | --- |
| Linux — Debian, Ubuntu, Mint… | Supported | APT repository or `.deb` (see below) |
| Linux — Arch Linux | Supported | pacman repository or `.pkg.tar.zst` (see below) |
| Linux — Fedora, RHEL, CentOS… | Supported | DNF repository or `.rpm` (see below) |
| Windows 10/11 (x64) | Unsigned | `.exe` installer or portable `.zip` from [releases] |
| Windows 11 (Arm64) | Unsigned | `.exe` installer or portable `.zip` from [releases] |
| Android 7.0+ | Supported | [Google Play][play] or sideload an APK |
| iOS | Source builds only | Build with Flutter + Xcode (needs macOS) |
| macOS 12+ (Intel / Apple Silicon) | Unsigned | DMG from [releases], or source build |

All Linux repositories publish both `x86_64`/`amd64` and `aarch64`/`arm64`
builds. Every release is also attached to the [releases page][releases] as
plain `.deb`, `.pkg.tar.zst`, and `.rpm` files if you prefer one-off
downloads.

[releases]: https://github.com/kodebineri/rusa-community/releases/latest
[play]: https://play.google.com/store/apps/details?id=com.kodebineri.rusa

## Installing

All Linux packages are published to a single signed repository at
<https://kodebineri.github.io/rusa-community/>, and install the package
`rusa-community`. After installing, launch **Rusa Community** from your
application menu, or run `rusa` in a terminal (the `rusa-community` command
is also available).

### Debian, Ubuntu, Mint… (APT)

```bash
# 1. Install the repository signing key
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://kodebineri.github.io/rusa-community/KEY.gpg \
  | sudo gpg --dearmor -o /etc/apt/keyrings/rusa-community.gpg

# 2. Add the repository
echo "deb [signed-by=/etc/apt/keyrings/rusa-community.gpg] https://kodebineri.github.io/rusa-community/apt/ stable main" \
  | sudo tee /etc/apt/sources.list.d/rusa-community.list

# 3. Install
sudo apt update
sudo apt install rusa-community
```

> **Note for early adopters:** the very first `.deb` release (`v1.0.0-1`)
> shipped a broken launcher symlink. If you have it installed, remove it
> (`sudo apt remove rusa-community`) before following the steps above.

### Arch Linux (pacman)

```bash
# 1. Add the repository to /etc/pacman.conf
sudo tee -a /etc/pacman.conf <<'EOF'

[rusa]
Server = https://kodebineri.github.io/rusa-community/arch/$arch
EOF

# 2. Trust the signing key
curl -fsSLO https://kodebineri.github.io/rusa-community/arch/KEY.gpg
sudo pacman-key --add KEY.gpg
sudo pacman-key --lsign-key 278621A8B4A4EDFD
rm KEY.gpg

# 3. Install
sudo pacman -Syu rusa-community
```

The repository database is named `rusa.db`, so the `pacman.conf` section is
`[rusa]` even though the package is `rusa-community`.

To install without adding the repository, download the `.pkg.tar.zst` for
your architecture from the [releases page][releases] and run
`sudo pacman -U <file>`.

### Fedora, RHEL, CentOS… (DNF)

```bash
# Fedora 41+ / CentOS Stream 10
sudo dnf config-manager addrepo \
  --from-repofile=https://kodebineri.github.io/rusa-community/rpm/rusa-community.repo

# Fedora 40 and older / RHEL 8–9
sudo dnf config-manager --add-repo \
  https://kodebineri.github.io/rusa-community/rpm/rusa-community.repo

sudo dnf install rusa-community
```

The `.repo` file enables both package and repository metadata signature
checks, so `dnf` verifies everything automatically.

### Windows

Rusa's Windows builds are currently **unsigned**, so Windows SmartScreen may
warn on first run. Each release ships two downloads for both x64 (Intel/AMD)
and Arm64 (Snapdragon / Copilot+ PCs):

- `rusa-community_<version>_windows_<arch>_setup.exe` — per-user installer
  (no admin rights). Installs to `%LOCALAPPDATA%\Programs\Rusa`, adds Start
  menu (and optional desktop) shortcuts, and registers an uninstaller under
  **Settings › Apps**.
- `rusa-community_<version>_windows_<arch>.zip` — portable bundle.

1. Download the `_setup.exe` installer, or the `.zip` for a portable install,
   for your architecture from the [latest release][releases].
2. **Installer:** run it and follow the wizard — no administrator rights are
   needed. **Portable:** extract the `.zip` anywhere (for example
   `C:\Tools\Rusa`) and run `rusa.exe`; no installer, no registry entries.
3. If SmartScreen shows **“Windows protected your PC”**, click **More info**
   and then **Run anyway**. If the file is marked as blocked, right-click it
   → **Properties** → check **Unblock** → **Apply**.
4. Launch **Rusa** (installer) or run `rusa.exe` (portable).

A Microsoft Store listing is also prepared; the Store package is MSIX (signed by
Microsoft), separate from the downloads above. See
[`docs/microsoft-store-listing.md`](docs/microsoft-store-listing.md).

### Android

Rusa runs on Android 7.0 (API 24) or later. Install it from [Google Play][play].

To sideload the APK instead, build it from source:

```bash
flutter build apk --release
adb install build/app/outputs/flutter-apk/app-release.apk
```

### iOS

Rusa is not yet distributed on the App Store, but the iOS platform is part of
the source tree. With a Mac running Xcode:

```bash
flutter pub get
open ios/Runner.xcworkspace   # then pick your signing team and run
```

### macOS

macOS builds are currently **unsigned** (ad-hoc signed, not notarized) and are
published as DMGs on the [latest release][releases]. Rusa is not on the Mac App
Store, so macOS Gatekeeper will warn you on first launch.

1. Download the right DMG:
   - `rusa-community_<version>_macos_universal.dmg` — Intel and Apple Silicon
   - `rusa-community_<version>_macos_arm64.dmg` — Apple Silicon only
2. Open the DMG and drag `Rusa.app` to **Applications**.
3. First launch: **Control-click** (or right-click) `Rusa.app` in Applications,
   choose **Open**, then **Open** again in the warning dialog. Alternatively,
   open **System Settings → Privacy & Security**, scroll to the blocked Rusa
   message, and click **Open Anyway**.
4. If macOS says `Rusa.app` is damaged and cannot be opened, remove the download
   quarantine flag from the official app, then open it normally:

   ```bash
   xattr -dr com.apple.quarantine /Applications/Rusa.app
   ```

Only do this for the release linked above. A Developer ID signature and
notarization will be added in a future release.

To build from source with a Mac running Xcode:

```bash
flutter pub get
open macos/Runner.xcworkspace   # then pick your signing team and run
```

To build local DMGs instead (requires `create-dmg` from Homebrew):

```bash
./mac-create-dmg.sh          # version defaults to 0.0.0-dev
./mac-create-dmg.sh 1.2.3    # or pass an explicit version
# → dist/rusa-community_<version>_macos_universal.dmg  (x86_64 + arm64)
# → dist/rusa-community_<version>_macos_arm64.dmg      (arm64 only)
```

The version is the first command-line argument; a leading `v` is stripped.

CI builds the same two DMGs: pushing a `v*` tag runs
`.github/workflows/build-macos.yml`, which builds each variant on `macos-latest`,
checks the binary architectures with `lipo`, and attaches both DMGs to the GitHub
release. Workflow runs, an existing release, and these local builds all use the
same `rusa-community_<version>_macos_<arch>.dmg` names. Pushing the moving
`latest` tag rebuilds the current tree and publishes it to a separate `latest`
release, where the same files carry a `_latest_` name
(`rusa-community_latest_macos_universal.dmg`) so a stable download link never
changes while the versioned release keeps its own assets.

### Any OS — build from source

Requirements: the [Flutter SDK](https://docs.flutter.dev/get-started/install)
(3.24 or newer) and the platform toolchains (Visual Studio + Windows SDK on
Windows, Xcode on macOS, or the packages below on Linux).

```bash
git clone https://github.com/kodebineri/rusa-community.git
cd rusa-community
flutter pub get
flutter run                 # first available device
flutter run -d windows      # or: -d linux, -d macos, -d <android-device-id>
```

Linux build prerequisites (Debian/Ubuntu package names):

```bash
sudo apt install clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev libsecret-1-dev
```

Release builds:

```bash
flutter build linux --release      # → build/linux/*/release/bundle/
flutter build windows --release    # → build/windows/x64/runner/Release/ (or arm64)
flutter build macos --release      # → build/macos/Build/Products/Release/
flutter build apk --release        # → build/app/outputs/flutter-apk/
flutter build appbundle --release  # → build/app/outputs/bundle/release/
```

The Windows target architecture follows the host: an Arm64 build needs an
Arm64 Windows machine **and** a Flutter SDK checked out from git rather than the
stable archive (Flutter does not publish a Windows Arm64 SDK archive yet; the
tool then downloads the Arm64 Dart SDK itself). See the `arm64` leg of
`.github/workflows/build-windows.yml` for the exact CI steps.

Contributions should keep `flutter analyze` clean and `flutter test` green.

## Verifying packages

Everything published to the package repositories is signed with one GPG key:

```text
fingerprint: 5095 052B 9918 4D54 6C18 096E 2786 21A8 B4A4 EDFD
key id:      278621A8B4A4EDFD
uid:         Rusa Community <kodebineri@gmail.com>
```

The public key is available at
<https://kodebineri.github.io/rusa-community/KEY.gpg>.

- **APT** — the `Release` files are signed; the key is installed by the
  `signed-by` step above.
- **pacman** — the database and packages carry detached signatures.
- **RPM** — packages and `repomd.xml` are signed, and the `.repo` file
  enables `gpgcheck` and `repo_gpgcheck`.

## Documentation

| Document | Contents |
| --- | --- |
| [`docs/architecture.md`](docs/architecture.md) | App shell, state, navigation, modal orchestration |
| [`docs/engine.md`](docs/engine.md) | Query/aggregation engine, models, connecting |
| [`docs/ui.md`](docs/ui.md) | Widgets, themes, icons |
| [`docs/testing.md`](docs/testing.md) | Test suite and patterns |

The in-app end-user licence agreement ([`EULA.md`](EULA.md)) and privacy policy
([`PRIVACY.md`](PRIVACY.md)) also live in this repository.

## Licence and trademark

Rusa is © Kodebineri Software and licensed under the
[GNU General Public License v3](LICENSE).

Rusa is an independent, unofficial client. It is not affiliated with,
endorsed by, or sponsored by MongoDB, Inc. "MongoDB" is a trademark of
MongoDB, Inc., used here only to describe compatibility. Rusa does not use
the MongoDB leaf logo.

Bugs and feedback: <https://github.com/kodebineri/rusa-community/issues>.
