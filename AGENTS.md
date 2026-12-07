# AGENTS.md — Rusa (MongoDB database client)

Read this first. It is the index and the rulebook; **do not rescan the whole repo** —
open only the specific doc and file listed for your task.

## What this is

**Rusa** is a MongoDB database client written in Flutter (Dart) — an independent
re-implementation of the MongoDB Compass UI, ported from a React/TSX reference app. By default
it runs fully against an **in-memory local Mongo engine** seeded with sample data; connecting to
a **real MongoDB server** (via `mongo_dart`) swaps the global engine instance.

- Active product: `lib/` (Dart/Flutter) — this is what you modify.
- **State:** no Provider/Riverpod/Bloc; app state lives in `_CompassAppState` (`lib/main.dart`)
  and is updated with `setState`. Tabs are state, not routes.
- The React/TSX reference app it was ported from is **deleted from the repo** (commit
  `36cbc8d`; it lives only in git history). Dart comments saying "Converted from
  `src/components/X.tsx`" point at those deleted files — don't go looking for them in the tree.
- Platform dirs: `windows/`, `android/`, `ios/`, `linux/`, `macos/`. Linux ships signed packages,
  Windows ships unsigned portable zips **and** per-user NSIS installers
  (`windows/installer.nsi`), Android via Play; macOS ships unsigned, unnotarized DMGs
  from GitHub releases (no Mac App Store), built by `.github/workflows/build-macos.yml`;
  iOS is source-build only. The macOS
  Runner is preconfigured with the Rusa bundle id and icon set.
- Saved connection profiles live in platform secure storage (`flutter_secure_storage`;
  Android `minSdk 24`, Linux needs `libsecret-1-dev` to build); EULA/theme flags stay in
  `SharedPreferences`.
- Tests: ten files in `test/`, **207 tests** — widget tests in `test/widget_test.dart`
  plus `compass_density`, `json_auto_indent_formatter`, `mongo_json_parser`, `mongo_uri`,
  `mongosh_interpreter`, `mongosh_completer`, `terminal`, `ssh_tunnel`, `collection_exporter` (and the shared
  `support/modal_harness.dart` helper). Patterns live in `docs/testing.md`.
- Sample data sources of truth: `sample_library.json`, `sample_social_network.json` (repo root).
- Legal text: `EULA.md` and `PRIVACY.md` (repo root) — bundled as Flutter assets
  (`pubspec.yaml`) and rendered by `EulaModal` / `OnboardingModal` (its last slide) /
  `PrivacyPolicyModal` via `CompassMarkdownView`; edit the Markdown, not the widgets.
- `README.md` is the user-facing README (about + per-OS install instructions). Keep its
  commands, URLs, and GPG fingerprint in sync when the release pipeline, package names,
  Pages repo layout, or signing key change (`public.key` at the repo root is that signing
  key, published to the Pages site as `KEY.gpg`).
- **Branding:** the product name is **Rusa**, tagline "a MongoDB database client". User-visible
  strings must not say "Compass" and must not use the MongoDB leaf logo — the brand mark is
  `CompassSvgIcons.rusa` (placeholder deer mark). "MongoDB" appears only descriptively, and
  About / EULA / Privacy carry a non-affiliation disclaimer.
- **Launcher icon:** `assets/icon/icon.png` (1024×1024, no alpha) is the source of truth.
  `flutter_launcher_icons` (dev dependency; `flutter_launcher_icons:` in `pubspec.yaml` covers
  android, ios, windows and `macos: generate: true`) generates the Android mipmaps, both
  `AppIcon.appiconset`s (iOS and `macos/Runner/Assets.xcassets/`) and
  `windows/runner/resources/app_icon.ico`. After replacing the PNG run
  `dart run flutter_launcher_icons` — then check `ios/Runner.xcodeproj/project.pbxproj`:
  recent versions wrongly rewrite `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS`
  to `AppIcon` (it must stay `YES`).
- **Installer icon is separate:** `assets/icon/setup.png` (757×694, transparent) feeds the
  NSIS installer/uninstaller icon via `dart run tool/generate_installer_icon.dart`, which
  centres it on a square canvas and writes the multi-size
  `windows/runner/resources/setup_icon.ico` (16–256 px). `windows/installer.nsi`'s
  `!define ICONFILE` points at that file, **not** at `app_icon.ico`, so the installer is
  visually distinct from the app. Both Windows workflows run the generator, so a stale
  committed `.ico` can never reach a release; re-run it after replacing `setup.png`.
- **Identifiers:** OS app id is **`com.kodebineri.rusa`** (Android `applicationId`/`namespace`
  + `MainActivity` package, iOS `PRODUCT_BUNDLE_IDENTIFIER`; macOS
  `macos/Runner/Configs/AppInfo.xcconfig`, where `PRODUCT_NAME = Rusa`). Windows `Runner.rc`
  uses `CompanyName = kodebineri` / `ProductName = Rusa`. The **Dart package name is `rusa`**
  (`name:` in `pubspec.yaml`, so imports use `package:rusa/…`); the Linux package/repo is
  **`rusa-community`**.
- **Version:** `version:` in `pubspec.yaml` is duplicated in `lib/app_info.dart`
  (`AppInfo.version` / `buildNumber`); bump both or the
  `AboutModal.appVersion mirrors pubspec.yaml` test fails. Release workflows derive package
  versions from the pushed `v*` tag.

## Current status — read before you change anything

_Verified 2026-12-05 (Flutter 3.50.1 / Dart 3.14.0): tests 207/207;
`flutter analyze` exits 1 with 3 pre-existing deprecation infos — see below._

- **`flutter test` is 207/207 — keep it green.** The eleven `mobile:` tests guard the phone
  layouts (aggregations/schema/indexes at 320 px, the action sheet height cap, the
  connection-modal footer, the export format cards, the SSH tunnel form, and the keyboard
  inset above the Shell prompt).
- **The docked desktop sidebar is resizable.** `CompassSidebar.width` is controlled by
  `main._sidebarWidth`; `CompassSidebarResizeHandle` is a 6 px grip on the sidebar's right
  edge that reports clamped widths (180–480 px) via `onResize` / `onResizeEnd`. The final
  width is stored under `sidebar_width` in `SharedPreferences` and restored on launch.
  The touch drawer stays viewport-sized and has no grip.
- **Document values and Shell output are selectable/copyable.** `CompassSelectableText`
  (`lib/widgets/compass_selectable_text.dart`) is a read-only `EditableText` wired to the custom
  copy menu **and wrapped in a `TextSelectionGestureDetectorBuilder`** — the bare `EditableText`
  gives the I-beam cursor but no drag/long-press handlers, so the builder (as in Flutter's
  `SelectableText`) is what actually creates the highlight. The tree's `_id` badge and leaf
  values, the read-only JSON body, all table cells, and the Shell's command/output history use it
  (the command row via `.rich` so the prompt keeps its colour). The JSON body uses `.rich` with
  `buildJsonSyntaxSpan` so syntax colours survive. Property keys, type labels and collapsed
  summaries stay plain `Text` so their finders and dense layout are unchanged.
- **Credentials are scoped to an Authentication Database.** The connect dialog's Advanced
  section has an `Authentication Database` field (default `admin`); `appendAuthSource`
  (`lib/utils/mongo_uri.dart`) adds `authSource=<db>` to the URI when it has credentials and
  does not already name an `authSource`, so the URI field, saved profile and driver all
  agree. Clearing the field leaves `authSource` out (MongoDB then falls back to the URI's
  database path). This is what makes `MONGO_INITDB_ROOT_USERNAME` Docker users connect
  without hand-editing the URI — note `RealMongoService._ensureDbPath` adds `/test` to a
  path-less URI, which would otherwise become the default auth source.
- **SSH tunneling is optional per connection profile.** `SshTunnelConfig`
  (`lib/models/ssh_tunnel_config.dart`) rides along in `ConnectionProfile.sshTunnel`; the
  connect popup's Advanced section toggles it and accepts password or private-key auth.
  `SshTunnel` (`lib/services/ssh_tunnel.dart`, `dartssh2`) binds `127.0.0.1:0` and forwards
  each accepted socket to the URI's host:port; `RealMongoService.connect(uri, sshTunnel: …)`
  then drives the local port. Only direct `mongodb://host:port` URIs are supported (no SRV,
  no multi-host). **The bastion host key is pinned on first use**: `main._pinSshHostKey`
  stores the fingerprint on the saved profile, a changed key fails the connection, and the
  dialog's "Pinned host key → Clear" action re-trusts it.
- **`flutter analyze` is not clean on Flutter ≥3.47.** It reports 3 `deprecated_member_use`
  infos — `package:flutter/cupertino.dart` in `lib/utils/json_syntax_text_controller.dart` and
  `lib/widgets/compass_query_bar.dart`, plus `package:flutter/material.dart` in the latter —
  and exits 1. They are pre-existing, harmless core-type imports; CI does not run analyze, so
  don't assume you caused them. `analysis_options.yaml` excludes `build/` and all native
  platform dirs, so native-side edits are never analyzed.
- **Theme source of truth:** `rainForestNight` is the default (not Dracula), with eight
  variants (four dark / four light). If docs or comments drift again, trust
  `CompassThemeVariant` / `defaultVariant` and `OnboardingModal.previewVariants`.
- **A returning user boots into the connection popup** (`_isConnectModalOpen = true`, decided
  by `_loadPreferences`). Full-app widget tests must dismiss it first — use the
  `closeConnectionPopup(tester)` helper in `test/widget_test.dart`, or shell taps land on the
  modal backdrop. A first-time user boots into the welcome tour instead (see below).
- **Queries do not execute on type.** `CompassQueryBar` commits filter/options only on
  **Find** (`_executeWithCurrentFilter`); typing just validates. Tests must tap Find before
  asserting `onChangeOptions`.
- **First run is the welcome tour, which ends in EULA acceptance.** `OnboardingModal`
  (`lib/widgets/modals/onboarding_modal.dart`) covers the whole window with four slides —
  welcome → sample data → theme → terms — and its last slide is the only way past it (no
  close button, no backdrop dismiss; **Skip** jumps *to* the terms slide, never past it).
  The terms slide renders the **full `EULA.md` inline** and the primary action stays
  **disabled until the "I accept the End User License Agreement (EULA)." box is ticked**
  (first run only; a replay shows **Done** with no acceptance box).
  Accepting persists `eula_accepted`; the "don't show this again" box persists
  `onboarding_done`; the theme slide persists `theme_variant`. All three go through
  `AppPreferences` (`lib/services/app_preferences.dart`). The tour is shown when
  `!eula_accepted || !onboarding_done` (an absent `onboarding_done` means *done*, so
  upgrades never see it), and while it is shown the **connect popup does not auto-open**.
  Finishing the tour with no active connection opens the **connect popup over an empty
  workspace** (`_clearWorkspace`): the bundled sample data is never the implicit first view.
  Replaying the tour while connected keeps the workspace and does not reopen the popup.
  Re-open the tour from the header `⋮` menu / touch action sheet → **Show Welcome Screen**
  (above About).
  **Design language:** mirrors the reference `mongodb-compass-web-client` `OnboardingPage.tsx`
  (minimal header + `n / N` counter + Skip, one centered 448 px column, 12 px-radius cards with
  an accent border/ring when selected, quiet bottom bar). Keep new slides in that vocabulary
  (see `docs/ui.md` → `OnboardingModal`).
- **Collection export streams document-by-document.** `ImportExportModal` lets the user pick
  **Current query** (default; the tab's filter/projection/sort) or **Entire collection**
  (ignores them), then streams through `CollectionExporter` into an `ExportSink`
  (`lib/services/collection_exporter.dart`). Nothing is assembled in memory: `FileSink`
  writes straight to the chosen path on desktop, Android/iOS write a temp file (from
  `path_provider`) and open the OS share sheet (`share_plus`), and `MemoryExportSink` caps
  **Copy to Clipboard** at 8 MB. `RealMongoService.streamDocuments` reads a server cursor
  instead of the capped mirror, so "entire collection" is not truncated at
  `maxDocsWhenOpened`. The dialog shows a progress bar with **Cancel Export**.
- **Theme menu:** the header options menu and touch action sheet group the eight variants as
  `DARK THEMES` / `LIGHT THEMES`; the variant names are in invariant 11.
- **Releases:** pushing a `v*` tag triggers `.github/workflows/build-linux-packages.yml`.
  It builds Debian, Arch and Fedora packages for amd64/arm64 (native arm runners), then
  publishes one GitHub Pages site with `apt/`, `arch/` and `rpm/` subdirectories plus one
  GitHub release. **No CI runs analyze or tests.** The workflow also listens for the moving
  `latest` tag: that ref is not a version, so every job resolves the package version with
  `tool/resolve_package_version.sh` (the newest **versioned** release tag, falling back to
  `pubspec.yaml`, warning if the tree's pubspec disagrees). It must not use
  `/releases/latest`: the `latest` release built here becomes GitHub's "latest release", so
  that endpoint answers `latest` — a ref name, not a version — and the build dies. A `latest` push
  publishes to a **separate release tagged `latest`** ("Latest Build (v1.1.3)") whose assets
  are the same bytes as the versioned release but renamed `_latest_` via
  `tool/stage_latest_assets.sh` — `rusa-community_latest_amd64.deb`, not
  `rusa-community_1.1.3_amd64.deb`. The versioned release keeps its own names, its assets and
  GitHub's "Latest" badge; same-named assets on the `latest` release are replaced each run.
  A manual dispatch / branch run still produces the `v0.0.0-dev` prerelease. The same scripts
  feed the Windows, MSIX and macOS workflows (their `latest` pushes need the same treatment
  or only Linux would build). Never let a ref name reach `dpkg-deb`/`rpmbuild`/pacman
  directly — all three reject a version not starting with a digit. Windows is one workflow,
  `.github/workflows/build-windows.yml`, with an x64 + Arm64 matrix: the Arm64 leg runs on
  the native `windows-11-arm` runner (public repos only) and clones the SDK from git
  because Flutter ships no Windows Arm64 SDK archive yet; each leg asserts the built
  `rusa.exe` PE machine field (`0x8664` / `0xAA64`) before packaging. Each leg publishes
  **two** assets per architecture: the portable
  `rusa-community_<version>_windows_<arch>.zip` and a per-user NSIS installer
  `rusa-community_<version>_windows_<arch>_setup.exe` built from `windows/installer.nsi`
  (installs to `%LOCALAPPDATA%\Programs\Rusa`, writes only HKCU, registers an uninstaller;
  no admin rights). Keep both artifact names in sync with `README.md`. **Microsoft Store
  submissions use MSIX, not the NSIS EXE**: Store policy 10.2.9 requires every submitted
  EXE/MSI *and all its PE files* to be CA-signed, while a Store-submitted MSIX is signed by
  Microsoft. `pubspec.yaml` → `msix_config` and `.github/workflows/build-windows-msix.yml`
  build it (`dart run msix:create --store`, output
  `dist/rusa-community_<version>_windows_<arch>.msix`); `identity_name` / `publisher` /
  `publisher_display_name` come from Partner Center and must match byte-for-byte. macOS is
  `.github/workflows/build-macos.yml`: one `macos-latest` leg per variant
  (`universal` and `arm64`), each built with Flutter's `enable-macos-arm64-only` flag,
  ad-hoc signed with `macos/Runner/Release.entitlements`, and `lipo`-asserted before
  packaging (`universal` must hold both slices, `arm64` only arm64). It publishes
  `rusa-community_<version>_macos_universal.dmg` and
  `rusa-community_<version>_macos_arm64.dmg` — the same names and layout `mac-create-dmg.sh`
  produces locally, so keep the two in sync.

## Commands

| Task | Command |
|---|---|
| Static analysis | `flutter analyze` (3 pre-existing deprecation infos; see status) |
| Tests (207/207 — keep green) | `flutter test` |
| Run a single test file | `flutter test test/widget_test.dart` |
| Run one test by name | `flutter test test/widget_test.dart --plain-name "exact test name"` |
| Run desktop app (Windows) | `flutter run -d windows` |
| Run desktop app (Linux) | `flutter run -d linux` |
| Run desktop app (macOS) | `flutter run -d macos` (needs Xcode) |
| Run on Android | `flutter run -d <device>` (needs `INTERNET` — already in the main manifest) |
| Build Linux release | `flutter build linux --release` |
| Build Windows release | `flutter build windows --release` |
| Build macOS release | `flutter build macos --release` |
| Build macOS DMGs (local only) | `./mac-create-dmg.sh [version]` (defaults to `0.0.0-dev`) → `dist/rusa-community_<version>_macos_universal.dmg` + `dist/rusa-community_<version>_macos_arm64.dmg` (needs `create-dmg`); CI builds the same two DMGs (`.github/workflows/build-macos.yml`) |
| Build Android APK | `flutter build apk --release` |
| Regenerate launcher icons | `dart run flutter_launcher_icons` (after replacing `assets/icon/icon.png`) |
| Regenerate installer icon | `dart run tool/generate_installer_icon.dart` (after replacing `assets/icon/setup.png`) |
| Build Windows MSIX (Microsoft Store) | `dart run msix:create --store` → `dist/rusa-community.msix` (config in `pubspec.yaml` → `msix_config`) |

Run `flutter analyze` before `flutter test`; keep tests green and introduce no new analyze
issues (the 3 above are pre-existing). There is no JS/npm build step, codegen, or `build_runner`
in the repo — Flutter tooling only.

## Doc index

| Doc | Read when you need to… |
|---|---|
| `docs/architecture.md` | understand app shell, state fields, navigation, tabs, CRUD handlers, modal orchestration, `build()` layout, or edit `lib/main.dart` |
| `docs/engine.md` | touch data/query/aggregation behavior, seed data, indexes, models, or connect/real-server logic (`lib/services/*`, `lib/models/*`) |
| `docs/ui.md` | touch any widget: modals, document views, header/sidebar/query bar/tab bar/terminal, icons, or theme (`lib/widgets/*`, `lib/theme/*`, `lib/icons/*`) |
| `docs/testing.md` | write or fix tests in `test/widget_test.dart` |
| `docs/play-store-listing.md` | prepare Google Play metadata, screenshots, data-safety answers, or a release checklist |
| `docs/microsoft-store-listing.md` | prepare Microsoft Store listing copy, MSIX packaging, screenshots, or the Store release checklist |
| `docs/performance-benchmarks.md` | refresh/cite Windows startup, memory and binary-size numbers (one-off local measurements, 2026-11-12) |

## Hard invariants (do not break)

1. **No Material app.** No `MaterialApp`, `Scaffold`, `Navigator`, `Theme`, or `Icon` widgets
   (`pubspec.yaml` sets `uses-material-design: false`). Root is `AnnotatedRegion` →
   `CompassTheme` → manual `MediaQuery` → `Directionality` →
   `TapRegionSurface` → `Overlay(key: _overlayKey, initialEntries: [_shellEntry])`; the shell
   (`_buildShell`) is a `Stack` living inside that overlay (see `docs/architecture.md`). The
   `TapRegionSurface` + `Overlay` exist so bare `EditableText` fields get tap-outside dismissal
   for the custom copy/paste menu. `runApp(const DefaultTextEditingShortcuts(child: CompassApp()))`
   is **load-bearing** — `CompassInput` uses bare `EditableText`, which loses
   Backspace/arrows/Ctrl+C without it.
2. **No Atlas sample data.** Seed data comes only from the two root JSON files, mirrored as
   Dart literals inside `LocalMongoEngine.seedSampleData()`. Never reintroduce `sample_mflix`,
   `sample_airbnb`, `sample_restaurants`, etc.
3. **JSON files ⇄ Dart seed are hand-mirrored.** The JSON files are NOT loaded at runtime
   (not in pubspec assets). If you edit `sample_library.json` / `sample_social_network.json`,
   you must edit `seedSampleData()` in `lib/services/local_mongo_engine.dart` to match
   (normalization: `$oid` → 24-hex string; `$date` → ISO-8601 with `.000Z`).
4. **Engine access is only through the global `mongoEngine`** (`lib/services/mongo_engine.dart`):
   `LocalMongoEngine mongoEngine = LocalMongoEngine.instance;`. It is a mutable top-level
   global, swapped to a `RealMongoService` on connect and back on disconnect; call `setState`
   afterwards. All reads are synchronous during `build()` — never make the engine async.
5. **Closed modals render `SizedBox.shrink()`.** Every root-stack modal returns shrink when
   `!isOpen`, so closed modal children are constructed but **not mounted** (finders won't see
   them; no stray hit-testing). 14 of the 16 use `CompassModalShell`; `ConnectionModal` and
   `MongoshConfirmationModal` have their own `Positioned.fill` overlays. All 16 modals plus
   **two** `CompassActionSheet` overlays (header + query-bar) live permanently in the root
   `Stack` (`main.dart` ~L1319–L1597). `OnboardingModal` follows the same rule but is a
   full-window cover, not a `CompassModalShell` (root-stack child at ~L1591).
6. **`InsertDocumentModal.onInsert` returns `String?`**: `null` = success (modal closes
   itself), non-null = error message shown in the modal's `CompassErrorBanner`. The handler in
   `main.dart` (`_handleInsertDocument`) must NOT close the modal.
7. **Insert-vs-update guard:** update only when `_editingDoc != null && _clonedDoc == null`.
   A duplicate/clone (`_clonedDoc != null`) must always insert a new document (fresh `_id`).
8. **Exact unique-index error text** (engine throws, modal surfaces it):
   `Exception: E11000 duplicate key error collection: <db>.<coll> index: <indexName>`
9. **Never throw out of `build()`.** The engine's `findDocuments` returns an empty result on
   parse errors; UI input parsing uses `tolerantParse` inside try/catch. Keep it that way.
   `streamDocuments` follows the same rule: an invalid filter yields no documents instead of
   throwing into an export.
10. **Icons are `CompassSvg` + `CompassSvgIcons.<name>`** (inline SVG string constants in
    `lib/icons/compass_svg_icons.dart`), never Material `Icon`. 38 icons exist; add new ones
    as new `static const String` SVG literals.
11. **Theme:** colors come from `CompassTheme.of(context)` getters, which resolve the
    selected `CompassThemeVariant`'s `CompassPalette` (`lib/theme/compass_theme_presets.dart`:
    dark = `rainForestNight` (**default**), `dracula`, `tokyoNight`, `nightOwl`; light =
    `sunnyRainForest`, `monokaiLight`, `tokyoNightLight`, `materialLight`). The
    `CompassTheme` InheritedWidget carries the `variant`; `CompassColors` still holds semantic
    tokens (error/warning/info, `modalOverlay`, scrollbars). Styles come from
    `CompassTypography` factories. In `main.dart` State use
    `CompassTheme.palette(_themeVariant)` — the State's context sits *above* the provider, so
    `CompassTheme.of(context)` would silently fall back to the default. Users pick a theme from
    the header options menu (above Report Bug) or the touch action sheet; both call
    `onSelectTheme` → `setState(_themeVariant)`.
12. **State field names (easy to get wrong):** section = `_activeTab`
    (`documents|aggregations|schema|indexes|ddl`; `ddl` — the "Show DDL" tab — exists only for
    views), view mode = `_docViewMode` (`tree|json|table`), tab index = `_activeTabIndex`
    (`-1` = none sentinel). There is no `_activeSection` or `_activeTabId`.
13. **Touch layer (mobile/tablet):** metrics come from `CompassDensity.of(context)`
    (`lib/theme/compass_density.dart`; tap target 20 dp desktop / **44 dp** touch). The touch
    profile is used when the viewport is < 768 dp wide **or**
    `CompassDensity.isTouchPrimaryPlatform` is true (Android/iOS/Fuchsia, read from `dart:io`,
    so tests and macOS use the desktop profile) — this keeps 8-inch tablets in landscape
    finger-sized. The docked desktop layout switches at 1024 dp on touch platforms
    (`desktopBreakpointFor`). Icon-only controls use `CompassIconButton` (guarantees the hit
    area without changing the glyph size); hover/tap feedback uses `CompassHover` (builder
    API — the control paints its own hover fill); actions that do not fit go into
    `CompassActionSheet`, which is a root-`Stack` child like the modals. Never hard-code
    tap-target sizes. The OS text scale is clamped to **0.8–1.3** and the shell `Column` is
    wrapped in `SafeArea(top: false)` (both in `_CompassAppState.build`), so the dense layout
    survives an Android/iOS font-size setting and the bottom inset (nav bar / home indicator)
    — see `docs/ui.md` → "System insets and OS text scaling".
14. **Text selection is hand-rolled** (`lib/widgets/compass_text_menu.dart`). Material's
    `AdaptiveTextSelectionToolbar` needs `MaterialLocalizations`, so bare `EditableText`s get
    `contextMenuBuilder: compassTextContextMenuBuilderFor(link, density: …)` +
    `onTapOutside: compassHandleTapOutside`, and must be wrapped in a
    `CompositedTransformTarget(link: …)` carrying a matching `LayerLink` (otherwise the menu
    opens in the window corner). Copy/paste do nothing at all without this. A bare `EditableText`
    also has **no gesture handlers**: Flutter 3.50 puts tap/drag/long-press/right-click selection in
    `TextSelectionGestureDetectorBuilder`, so every editable field uses `CompassEditableText`
    (`lib/widgets/compass_editable_text.dart`) and the read-only values use `CompassSelectableText`;
    do not replace either with a bare `EditableText`. `CompassEditableText` supplies a default
    `theme.accent.withValues(alpha: 0.35)` selection highlight, so all inputs visibly highlight
    selected text. Fields that set
    `EditableText.selectionControls` must use a `TextSelectionHandleControls` variant —
    legacy `TextSelectionControls` makes Flutter ignore `contextMenuBuilder` (the query bar used
    to be broken this way). The query bar's filter / project / sort fields additionally use
    `JsonSyntaxTextController`
    (`lib/utils/json_syntax_text_controller.dart`) for JSON syntax colouring.

## Known dead-ends / no-op code (don't "fix" silently, don't rely on)

- `google_fonts` is in pubspec but never imported. The UI fonts **do** ship: `Inter`,
  `JetBrains Mono` and `Outfit` are declared under `flutter: fonts:` in `pubspec.yaml` and
  committed in `assets/fonts/` (see `docs/ui.md` → `CompassTypography`), so the same typefaces
  render on Windows, Android, iOS and Linux. Keep `CompassTypography` families/weights in sync
  with `pubspec.yaml`.
- `QueryFilterOptions.collation` / `maxTimeMS` are stored but never consumed by the engine.
- `CompassQueryBar._handleSkipChange` / `_handleLimitChange` are **intentional no-ops**
  ("do not execute on type"); the numeric fields commit only on blur/Find.
- `temp_test.txt` (repo root) is a tracked scratch copy of two tests that already live in
  `test/widget_test.dart`; nothing reads it — don't treat it as a source or bother updating it.
- The **sidebar search box works** — `_searchQuery` is mutable and filters the DB tree
  client-side (`compass_sidebar.dart`); don't add it to the dead list.

## Quick symbol map

| Symbol | File |
|---|---|
| `CompassApp`, `_CompassAppState`, `main()` | `lib/main.dart` |
| `mongoEngine` (global) | `lib/services/mongo_engine.dart` |
| `LocalMongoEngine` (seed, find, CRUD, agg) | `lib/services/local_mongo_engine.dart` |
| `RealMongoService` (live server) | `lib/services/real_mongo_service.dart` |
| `SshTunnel` (bastion port forward), `parseMongoUriTarget`, `rewriteMongoUriForLocalPort` | `lib/services/ssh_tunnel.dart` |
| `SshTunnelConfig` (per-profile SSH settings) | `lib/models/ssh_tunnel_config.dart` |
| `CollectionExporter`, `ExportSink` / `FileSink` / `MemoryExportSink`, `runExport` | `lib/services/collection_exporter.dart` |
| `appendAuthSource`, `authSourceFromUri` (Authentication Database → URI) | `lib/utils/mongo_uri.dart` |
| All models (`MongoDocument`, `QueryFilterOptions`, …) | `lib/models/mongo_models.dart` |
| `CollectionTab` | `lib/models/collection_tab.dart` |
| Modal primitives (`CompassModalShell`, `CompassInput`, buttons) | `lib/widgets/modals/compass_modal.dart` |
| `EulaModal` (renders the bundled `EULA.md`) | `lib/widgets/modals/eula_modal.dart` |
| `OnboardingModal` (first-run welcome tour + EULA acceptance) | `lib/widgets/modals/onboarding_modal.dart` |
| `PrivacyPolicyModal` (renders the bundled `PRIVACY.md`) | `lib/widgets/modals/privacy_policy_modal.dart` |
| `AboutModal` (logo, app name, version) | `lib/widgets/modals/about_modal.dart` |
| `appPreferences` (`shared_preferences` wrapper) | `lib/services/app_preferences.dart` |
| `AppInfo` (app version, mirror of `pubspec.yaml`) | `lib/app_info.dart` |
| `CompassMarkdownView` (dependency-free Markdown renderer) | `lib/widgets/compass_markdown_view.dart` |
| `CompassActionSheet` (touch overflow sheet) | `lib/widgets/modals/compass_action_sheet.dart` |
| `MongoshInterpreter` (terminal command table + single executor) | `lib/services/mongosh_interpreter.dart` |
| `MongoshCompleter` (Tab completion + `hasUnbalancedBrackets`) | `lib/services/mongosh_completer.dart` |
| `CompassTerminal` (docked Shell drawer) | `lib/widgets/compass_terminal.dart` |
| `CompassIconButton`, `CompassHover` | `lib/widgets/compass_icon_button.dart`, `lib/widgets/compass_hover.dart` |
| `CompassTheme`, `CompassThemeVariant` / `CompassPalette`, `CompassColors`, `CompassTypography`, `CompassDensity` | `lib/theme/` |
| `CompassSvg`, `CompassSvgIcons` | `lib/icons/compass_svg_icons.dart` |
| `CompassTextContextMenu`, `compassTextContextMenuBuilderFor`, `compassHandleTapOutside` | `lib/widgets/compass_text_menu.dart` |
| `CompassEditableText` (editable fields with selection gestures + custom menu) | `lib/widgets/compass_editable_text.dart` |
| `CompassSelectableText` (read-only, copyable document values + Shell log), `.rich`, `_SpanTextController` | `lib/widgets/compass_selectable_text.dart` |
| `JsonSyntaxTextController` (JSON syntax colouring) | `lib/utils/json_syntax_text_controller.dart` |
| Tests | `test/` (see `docs/testing.md`) |
