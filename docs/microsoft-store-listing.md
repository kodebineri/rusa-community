# Microsoft Store listing — Rusa

Ready-to-paste metadata for the Windows listing. Character limits come from
Microsoft's Partner Center reference for EXE/MSI submissions
([Store listings fields](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msi/create-app-submission)).
Counts next to each field were measured, not estimated.

## Positioning

Microsoft Store shoppers are not the same audience as Play shoppers. They arrive from
Start-menu search, from "install an app" habit, and they expect to be told what the thing
*does* in the first line. They are not browsing for a novelty.

So the Play positioning is inverted here:

> **The MongoDB client, without the Electron tax.**

One sentence, one claim, and it is the one thing a Windows user can verify in ten seconds:
Rusa's Windows release bundle is **~29.85 MB** and idles at **~253 MB** working set, while
MongoDB Compass 1.53.x installs at **~190 MB** and idles at **~723 MB** summed across six
processes (measured, 3 runs each — see `docs/performance-benchmarks.md`).

Two supporting rules:

1. **Lead with the job, not the platform.** "MongoDB GUI client" is the search phrase. Say it
   plainly in the short description, then spend the description on what a developer actually
   does: browse, query, aggregate, index, shell.
2. **Do not name a competitor in the listing.** The benchmark is your internal spine, not your
   copy. Store reviewers read listings for disparagement, and a comparison table reads as
   marketing rather than fact. Put the numbers on the website, where they can be sourced.

Do not repeat the Play line *"the tool you use on your laptop, in your hand."* On the Store,
the user is already on the laptop and no longer needs convincing that a desktop client is a
good idea.

## Product name

```text
Rusa for MongoDB
```

Reserve this in Partner Center first — names are unique per Store and held for 3 months
([reserve a name](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msi/reserve-your-apps-name)).
Store titles can be long but are truncated in places, and Microsoft's own guidance is to keep
them short and avoid trailing differentiators.

Keep the same trademark discipline as Play: `for MongoDB` describes compatibility, `Rusa`
stays the brand, and there is no combined mark. If the name is taken or review objects, the
fallback ladder is the same as the Play doc: `Rusa for MongoDB - GUI Client`, then
`Rusa: Database Client`.

Never: `MongoDB GUI`, `MongoDBClient`, or anything implying this is MongoDB, Inc.'s app.

## Short description (max 1000; this copy is 140)

Unlike Play's 80-character cap, the Store allows 1000 — but Partner Center truncates this in
search results, so treat the first ~120 characters as the whole budget.

```text
MongoDB GUI client for Windows: browse documents, build aggregation pipelines, manage indexes, and run a mongosh-style shell. Works offline.
```

Front-loads `MongoDB GUI client` (the search phrase), then four concrete actions, then the
line that removes the biggest objection — *Works offline* — because a Store shopper has no
server and no URI to hand.

## Description (max 10,000; this copy is 2997)

```text
Rusa is an independent MongoDB GUI client for Windows - browse collections, run queries, build aggregation pipelines, inspect schemas, manage indexes, and use a mongosh-style shell in a fast native desktop app.

Open it and start exploring immediately. Rusa ships with bundled sample databases, so there is no server, no account, and no sign-up before you can open a document tree, build a pipeline, or run a shell command. Connect to your own deployment when you are ready.

CONNECT
* mongodb:// and mongodb+srv:// connection strings
* Self-hosted MongoDB, replica sets, and MongoDB Atlas
* Authentication Database (authSource) field, so Docker root users connect without editing the URI
* Optional SSH tunnel through a bastion host, with password or private-key authentication
* Saved connection profiles in Windows' encrypted credential storage

BROWSE AND QUERY
* Searchable sidebar of databases and collections
* Documents as a tree, formatted JSON, or a table
* Filter, project, sort, skip, and limit
* Queries only run when you press Find, so a large collection is never fetched by accident

AGGREGATION PIPELINES
* Visual pipeline builder with raw JSON editing
* $match, $group, $sort, $project, $limit, $skip, $unwind, $count, and $lookup
* Stage presets, enable/disable toggles, and paginated previews
* Save a pipeline as a view

SCHEMA AND INDEXES
* Field types, distributions, distinct counts, missing values, and min/max
* Create and drop indexes, including unique indexes
* The protected _id_ index is clearly marked

DATA
* Insert, edit, clone, and delete documents
* Import and export JSON and CSV, from a file or the clipboard
* Export the current query or the entire collection, streamed to disk with progress and cancellation, so a large collection is never held in memory
* Inspect a view's DDL, update the view, or copy its pipeline to Aggregations

SHELL
* mongosh-style terminal with command history and Tab completion
* Destructive operations ask for confirmation before they run

BUILT FOR WINDOWS
* Native desktop layout: resizable sidebar, dockable shell, keyboard-friendly controls
* Eight dark and light themes, including Rain Forest Night, Dracula, Tokyo Night, and Monokai
* Select and copy any document value, table cell, or shell output
* Runs on Windows 10 and 11 on x64, and Windows 11 on Arm64

PRIVATE BY DESIGN
* No account, no ads, no analytics, no telemetry
* Saved profiles stay in your device's encrypted platform storage, never on our servers
* Your data only ever travels between your device and the server you point it at

FREE AND OPEN SOURCE
* GPL-3.0 licensed; the full source is on GitHub

ABOUT
Rusa is an independent, unofficial client. It is not affiliated with, endorsed by, or sponsored by MongoDB, Inc. "MongoDB" is a trademark of MongoDB, Inc., used here only to describe compatibility.

Rusa requires Windows 10 or later. Live connections need a MongoDB server. Bundled sample data is included so you can explore every feature without one.
```

Note the one line that is genuinely new since the Play copy: **streamed export with progress
and cancellation**. It is in the description because it is a real differentiator (it is the
reason a 2 GB collection exports on a laptop with 4 GB free), and it belongs in the *first*
Store release rather than a "What's new" nobody reads.

## App features (20 max, 200 characters each — all 16 are well under)

Partner Center shows these as a scannable bullet list above the description. This is the
highest-value real estate in the listing, so each entry is one concrete capability, not a
category name.

```text
Browse documents as a tree, formatted JSON, or a table
Filter, project, sort, skip, and limit queries
Visual aggregation pipeline builder with raw JSON editing
Schema analysis: types, distributions, and distinct counts
Create and drop indexes, including unique indexes
Insert, edit, clone, and delete documents
Import and export JSON and CSV
Export the current query or the entire collection
Streamed exports with progress and cancellation
mongosh-style shell with history and Tab completion
Optional SSH tunnel through a bastion host
Encrypted, reusable connection profiles
Eight dark and light themes
Works offline with bundled sample data
No account, no ads, no analytics, no telemetry
GPL-3.0 open source
```

## What's new (max 1500; this copy is 493)

Draft for the first Store release. Replace it on the next update — a stale "What's new" is a
credibility leak.

```text
First release on the Microsoft Store.

* Choose what to export: the current query, or the entire collection
* Large exports stream to disk with a progress bar and a Cancel action
* Export the whole collection even when the tab is filtered
* Import and export JSON and CSV
* Visual aggregation pipeline builder with raw JSON editing
* Schema analysis, index management, and a mongosh-style shell
* Eight themes and a resizable desktop layout
* Bundled sample data - no server required to try it
```

## Keywords (7 terms max, 40 characters each, 21 unique words total)

```text
mongodb client
mongodb gui
database client
aggregation pipeline
mongosh
nosql
mongo viewer
```

Seven terms, 10 unique words — half the 21-word budget is still free, so there is room to add
`mongo compass alternative` later if you decide to compete on that query directly. Do so only
if the trademark review is comfortable with a competitor's name inside a keyword (it usually
is, for keywords, but it is a judgement call and not a recommendation).

## Copyright and trademark info (max 200; this copy is 174)

```text
Rusa is an independent client. Not affiliated with, endorsed by, or sponsored by MongoDB, Inc. "MongoDB" is a trademark of MongoDB, Inc., used only to describe compatibility.
```

## Notes for certification (max 2000; this copy is 1004)

This field is the difference between a clean certification and a three-day round trip. Store
testers will not have a MongoDB server, and by default the app boots into a connection dialog
— say so explicitly, and say exactly how to dismiss it.

```text
No account or login is required to review this app.

1. Launch Rusa. The first-run welcome tour explains the bundled sample data.
2. Accept the EULA to reach the workspace. The app then shows an empty workspace
   with a Connect dialog; close it to browse the sample data offline.
3. The bundled library and social_networks databases work without any server,
   so every screen (documents, aggregations, schema, indexes) can be reviewed.
4. A live connection is optional. Connect accepts a standard mongodb:// or
   mongodb+srv:// URI. No credentials are bundled and none are needed to pass
   certification.

Installer: NSIS, per-user, no administrator rights. Silent switches: /S
(install) and /S (uninstall); /D=<path> overrides the directory. The
installer writes only to HKCU and %LOCALAPPDATA%\Programs\Rusa, and
registers an uninstaller under Settings > Apps.

The app makes no network calls unless the user configures a MongoDB server;
there is no telemetry, analytics, or update check.
```

### Silent install: verified working

`/S` already works — no installer change is needed. Verified on 2026-12-05 against
`rusa-community_1.1.3_windows_x64_setup.exe`:

```powershell
# silent install into a throwaway directory
.\rusa-community_1.1.3_windows_x64_setup.exe /S /D=C:\Temp\rusa-silent-test
# -> exit code 0, ~2.0 s, no window, full bundle + uninstall.exe installed

# silent uninstall
C:\Temp\rusa-silent-test\uninstall.exe /S
# -> exit code 0, install directory gone, HKCU uninstall key gone
```

Both halves of the certification's silent-install check therefore pass as-is:

| Certification check | Result |
|---|---|
| Installs silently, no UI, using the supplied parameter | `/S`, exit 0 |
| Installs as a standard user (no elevation) | `RequestExecutionLevel user`, per-user `$LOCALAPPDATA` target |
| Creates a Start-menu / Programs entry | `$SMPROGRAMS\Rusa\Rusa.lnk` |
| Add/Remove Programs shows ProductName / Publisher / Version | `DisplayName`, `Publisher`, `DisplayVersion`, `EstimatedSize` all written |
| Uninstalls cleanly, no file or registry remnants | Verified above |
| Standalone installer, not a downloader | Payload is embedded (`File /r`) |
| No bundleware / third-party installs | None |

The `MUI_PAGE_*` macros do **not** need guarding: NSIS skips the wizard pages entirely under
`/S`, which is why the default (non-`SilentInstall`) behaviour is already silent. Adding
`SilentInstall silent` would only change behaviour when someone double-clicks the installer,
and is not required by the Store.

Enter `/S` in Partner Center's **Installer parameters** field. Use `/S` and not `-s` or
`/silent`; `/D=` is supported but the Store supplies the directory itself, so leave it out.

## Packaging: which submission path

Microsoft supports two submissions for a Win32 desktop app. Rusa fits the second cleanly:

| | MSIX | **EXE (recommended here)** |
|---|---|---|
| Package | Rebuild as MSIX, sandboxed | Keep the NSIS installer you already ship |
| Auto-update | Store-managed | **You keep your own update path** (and can ship from GitHub too) |
| Code signing | Store re-signs | **Unsigned is accepted**; signing is "highly recommended", not required |
| Effort | New packaging pipeline, new identity, sandbox entitlement work | Upload the existing artifact; `/S` already works |

The EXE/MSI path also lets the same build be published on GitHub and in the Store without
forking the release pipeline, which matters because `build-windows.yml` already publishes
`rusa-community_<version>_windows_<arch>_setup.exe`.

Requirements for that path, from Microsoft's docs:

- A **secure, versioned URL** to a standalone installer hosted on your CDN
  (`https://github.com/kodebineri/rusa-community/releases/download/v1.1.3/rusa-community_1.1.3_windows_x64_setup.exe`
  satisfies both the HTTPS and versioned-URL rules).
- **Not a downloader** — the installer must contain the payload. The NSIS installer does.
- A **silent switch** — `/S` (verified above).
- **Architecture** per package: submit the x64 installer, and the Arm64 one as a second
  package. Partner Center serves the right one per device.
- The installer must write `ProductName`, `Publisher`, version, and an Add/Remove Programs
  entry. NSIS already writes `DisplayName`, `DisplayVersion`, `Publisher`, `DisplayIcon`,
  `InstallLocation`, `UninstallString`, and `QuietUninstallString`.

## Store settings

| Setting | Value | Note |
|---|---|---|
| Product name | `Rusa for MongoDB` | Reserve before submitting |
| Category | **Developer tools** | Primary category; this is where the audience is |
| Subcategory | **Databases** if offered | Otherwise leave blank |
| Pricing | **Free** | No trial needed for a free app |
| Discoverability | Available in Microsoft Store | Public listing |
| Markets | All | No regional restrictions |
| License terms | **GPL-3.0** (required field) | Paste the GPL-3.0 text, or a link to `LICENSE` — Partner Center requires *text* here |
| Privacy policy URL | `https://github.com/kodebineri/rusa-community/blob/main/PRIVACY.md` | Required because the app can access user data (documents, credentials) |
| Website | `https://github.com/kodebineri/rusa-community` | Optional |
| Support contact | `support@deveditortools.com` | Same monitored address as Play |
| Developed by | `kodebineri` | Must match the publisher name you control |
| Age rating | Complete the questionnaire | A developer tool with no user-generated content rates low; answer honestly |
| Accessibility declaration | **Leave unticked** | Microsoft explicitly warns against claiming accessibility without testing it. Rusa has not been through an accessibility audit |

## Graphic assets

| Asset | Requirement | Status |
|---|---|---|
| **Box art 1:1** | Required. 300 × 300 px minimum; PNG recommended | **Missing** — `flutter_launcher_icons` generates `windows/runner/resources/app_icon.ico`, not Store art |
| **Poster art 2:3** | Recommended. 720 × 1080 | **Missing** |
| Screenshots | Required: 1; recommended: 4+; max 10. 1366 × 768 or larger, 16:9 | **Missing** |
| Feature/promo images | Optional | Skip for v1 |

This is the real blocker, and it is worth being blunt: the Play doc has a full screenshot
table because Play rewards it, but the Store listing is *required* to have a 1:1 box art and
at least one screenshot. Neither exists in the repo.

Suggested screenshot set, desktop-specific (same order logic as Play — shot 1 sells, the rest
answer objections):

| # | What the frame must show | Why it sells |
|---|---|---|
| 1 | Documents tab, tree view, sidebar visible, real `_id` values, dark theme | The whole product in one frame |
| 2 | Export dialog with **Documents to Export** and the progress bar mid-run | The differentiator, and nobody else shows it |
| 3 | Aggregation builder with stage cards | The "this is a real MongoDB tool" moment |
| 4 | Schema analysis: type bars, distinct counts | Readable to a non-specialist evaluator |
| 5 | Shell with a command, output, and Tab completion | Credibility for the target user |
| 6 | The **offline** sample data open with the Connect dialog dismissed | Kills "I have no server to try it with" |

Rules for the frames:

- **Desktop chrome, not a floating mockup.** Store shoppers are comparing this to the desktop
  tool they already tolerate; show the real window.
- **Real Mongo data**, from the seeded `library` / `social_networks` documents.
- **One light theme in shots 3–6.** Themes are a visual, not a bullet point.
- **Leave the SSH tunnel and `authSource` out of the art.** Real value, enterprise-sounding on
  a store page. Keep them in the description.
- **Rusa's mark must stay more prominent than any MongoDB reference.** Same rule as Play.

## Release checklist

- **Reserve the name first.** It is held for 3 months; publishing late loses it.
- **Installer is ready as-is.** `/S` silent install and silent uninstall both verified
  (exit 0, no UI, no leftovers) — just enter `/S` as the installer parameter.
- **Produce box art and screenshots**; nothing can be submitted without them.
- **Tag a release** so `build-windows.yml` publishes both
  `rusa-community_<version>_windows_x64_setup.exe` and the Arm64 setup, then use those
  release URLs as the package URLs. Never overwrite an asset that has been submitted — the
  binary on a package URL must not change after submission.
- **Submit x64 and Arm64 as separate packages** in one submission so Partner Center serves
  the right build per device.
- **Paste the notes for certification** verbatim; they close the "no server configured"
  objection before a tester opens a ticket.
- **Keep `PRIVACY.md`** reachable at the listed URL and identical to the bundled asset.
- **Publish updates** by amending the package URL (a new submission), or by shipping through
  your own update path — the Store does not force updates for EXE apps.
- **Do not claim accessibility** in this listing unless the app has been tested for it.
- Consider emailing `trademark@mongodb.com` for written approval of the title, as with Play.
