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

Package: MSIX (x64 and Arm64), full-trust desktop app. It requires the
internetClient capability because it connects to a user-configured MongoDB
server; nothing is contacted unless the user configures one. There is no
telemetry, analytics, or update check.

The app writes only to its per-user AppData package location; no machine-wide
changes and no admin rights are needed. Uninstall is handled by the Store.
```

### Silent install: verified working (EXE path, no longer used)

Kept as a record. The EXE submission was rejected under policy 10.2.9 for being unsigned, so
the Store package is MSIX and none of this applies to the current submission. `/S` does work
if the EXE path is ever revisited — verified on 2026-12-05 against
`rusa-community_1.1.3_windows_x64_setup.exe`.

Note this matters: **silent install was not the failure.** The only rejection reason was
signing. If a certificate is ever purchased, the EXE path becomes viable with no installer
changes at all.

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

## Packaging: which submission path

> **Status (2026-12-06): the EXE submission was rejected.** Certification failed policy 10.2.9
> because the NSIS installer was unsigned. Of the two available paths, **MSIX is now the
> one being used**; the EXE notes are kept only so the earlier decision and its cost are
> recorded.

Microsoft supports two submissions for a Win32 desktop app:

| | **MSIX (chosen)** | EXE / MSI |
|---|---|---|
| Package | Rebuild the Flutter bundle as MSIX | Keep the NSIS installer |
| Code signing | **Microsoft signs it** — no certificate needed | **You must buy a CA-chained certificate** and sign the setup EXE *and every PE file in it* |
| Cost | None | Roughly $200–500/year, plus yearly re-verification |
| Auto-update | Store-managed | Your own update path |
| Effort | `msix` dev dependency + one workflow | `signtool` over each DLL in CI, then re-sign the payload and outer EXE |

### Why the EXE path failed

Policy 10.2.9 requires that the installer binary **and all of its Portable Executable files**
be signed with a certificate chaining to the Microsoft Trusted Root Program. Rusa's bundle
contains five PE files that would all need signing — `rusa.exe`, `flutter_windows.dll`, and
the four plugin DLLs (`file_selector_windows`, `flutter_secure_storage_windows`,
`share_plus`, `url_launcher_windows`) — plus the NSIS payload and the outer setup EXE.

Microsoft recommends **Trusted Signing** for this. Two constraints matter:

- Public Trust certificates are available to organizations in the US, Canada, EU, UK,
  Australia, NZ, Japan, South Korea, Singapore, Switzerland, Norway and Israel; **individual
  developers only in the US or Canada**. As a **PT in Indonesia**, only an *organization*
  identity validation qualifies — and the organization address on the certificate must be a
  real, verifiable Indonesian business address.
- Organization identity validation takes 1–30 business days, and a wrong address means
  starting over.

That is achievable but slow and paid. MSIX avoids all of it.

### The MSIX path (implemented)

From the MSIX certification documentation:

> **You don't need to provide your own code signing certificate for Store distribution—the
> Store handles this automatically.**

Configuration lives in `pubspec.yaml` under `msix_config`, and the package is built by
`.github/workflows/build-windows-msix.yml`:

```bash
dart run msix:create --store      # → dist/rusa-community.msix
```

Verified locally on 2026-12-06: the package is produced (17.3 MB), contains `rusa.exe`,
`flutter_windows.dll` and a generated `AppxManifest.xml` declaring
`ProcessorArchitecture="x64"`, `runFullTrust` + `internetClient`, and the identity above.

**Four values must come from Partner Center** and match byte-for-byte, or the package will
not register:

| Partner Center location | `msix_config` key | Workflow variable | This account |
|---|---|---|---|
| Reserved product name | `display_name` | `MSIX_DISPLAY_NAME` | `Rusa for MongoDB` |
| Package/Identity/Name | `identity_name` | `MSIX_IDENTITY_NAME` | *from Product identity* |
| Package/Identity/Publisher (`CN=<GUID>`) | `publisher` | `MSIX_PUBLISHER` | *from Product identity* |
| Package/Properties/PublisherDisplayName | `publisher_display_name` | `MSIX_PUBLISHER_DISPLAY` | `Kodebineri Software` |

The `publisher` value is still a placeholder (`CN=00000000-…`). The workflow refuses to build
if any of the required variables is unset, and its verification step fails the build if the
placeholder survives into the manifest.

### `display_name` must be a *reserved* name

This is the one that bites after the identity checks pass. Microsoft rejected the first MSIX
with:

> This package's manifest (Package/Properties/DisplayName) uses a display name that you have
> not reserved: **Rusa**

The package declared `Rusa`, but only `Rusa for MongoDB` was reserved. `msix_config.display_name`
is copied verbatim into three places in `AppxManifest.xml`:

```xml
<Properties><DisplayName>…</DisplayName></Properties>
<uap:VisualElements DisplayName="…">
<uap:DefaultTile ShortName="…">
```

All three must be a name you have reserved. Two ways to get a short name:

1. **Reserve the short form too.** Partner Center lets you hold several reservations for one
   product; reserving `Rusa` alongside `Rusa for MongoDB` lets `display_name: Rusa` validate.
   This keeps the Start-menu tile one word.
2. **Use the reserved string as-is.** What is configured now: `Rusa for MongoDB`. The Start
   menu and tile show the full name.

Also note the two names are independent:

- **Product name** (Store listing) is chosen per language in the *Store listings* step and is
  not validated against the manifest.
- **`display_name`** (manifest) is what Windows shows on the tile and in the app list.

Keep them the same unless you deliberately want them to differ. For the listing copy itself,
`Rusa for MongoDB` is the better Store title anyway: policy 10.1.1 requires a unique, non-
descriptive name, and `Rusa: MongoDB Database Client` would read as descriptive text.


### Publisher name: settled

Confirmed from **Partner Center → Account settings → Legal info → Contact info → Public info**:

```text
Publisher name:  Kodebineri Software
Account type:    Company
Seller ID:       97815690
DUNS number:     781406778
Legal entity:    PT Kodebineri Algoritma Inovasi (registered business)
```

**"Kodebineri Software" is already the verified Publisher name**, so it is the correct value
for `publisher_display_name` and needs no account change. The legal entity is a PT, which is
what the account was verified against; the publisher name is the trade name it publishes
under. That is the normal, supported arrangement.

Three fields get called "publisher", and they are not interchangeable:

| Field | Value | Chosen by |
|---|---|---|
| `publisher` (`CN=<GUID>`) | *Product identity* | Partner Center, not editable |
| `publisher_display_name` | `Kodebineri Software` | Account-level Publisher name, verified |
| "Developed by" (listing) | `Kodebineri Software` | Free text |

Because the publisher name is already the brand, no reconciliation is needed between the
manifest, the listing and the account. The repo has been aligned to the same string
(`CompanyName` in `windows/runner/Runner.rc`, `APP_PUBLISHER` in `windows/installer.nsi`, the
macOS copyright, and the Linux `Maintainer`/`packager` fields) so the Windows file properties,
Add/Remove Programs entry and Store listing all name the same publisher.

Never put a value in the manifest that differs from Partner Center — that is the
`PublisherDisplayName does not match` certification failure, and it is caught at submission,
not at install.


### Moving from the Win32 app to MSIX

Microsoft's rejection message says it directly: to reuse the same name you must **delete the
app name from the existing Win32 app** in Partner Center, then reserve it under a new MSIX
product. Do the reservation *before* deleting, so the name is not lost to another developer.

The submission screens also change. The earlier EXE attempt used the **EXE or MSI app** flow
(*Packages* asked for a package URL, installer parameters, return codes). The MSIX flow is a
different set of pages:

| MSIX flow page | What it asks for | Rusa's answer |
|---|---|---|
| **Packages** | Upload `.msix` / `.msixupload` / `.msixbundle` | The `.msix` from `build-windows-msix.yml` |
| **Pricing and availability** | Free/paid, markets, discoverability | Free, all markets |
| **Properties** | Category, privacy policy, support info, declarations | Developer tools; `PRIVACY.md` URL |
| **Age ratings** | IARC questionnaire | Developer tool, no UGC |
| **Store listings** | Description, **1 screenshot**, optional extras | Copy is in this doc |

There is no package URL and no NSIS in the MSIX flow, so the "keep the binary behind the URL
stable" rule from 10.2.9 no longer applies.

### Consequences to communicate

- **Saved connection profiles do not migrate.** A packaged app writes `AppData` into a
  per-package location, so existing portable/NSIS users re-enter their profiles once. Add
  this to the release notes rather than letting it look like data loss.
- **Updates come through the Store.** The MSIX distributed via the Store is updated by the
  Store; keep shipping the NSIS installer and portable zip from
  `build-windows.yml` for users who prefer them. The two channels are independent.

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
| Developed by | `Kodebineri Software` | Same verified Publisher name; needs no change |
| Age rating | Complete the questionnaire | A developer tool with no user-generated content rates low; answer honestly |
| Accessibility declaration | **Leave unticked** | Microsoft explicitly warns against claiming accessibility without testing it. Rusa has not been through an accessibility audit |

## Graphic assets

I previously overstated this. The box-art/poster requirements quoted in the pack-a-Win32-
listing rejection message are **game** requirements; for an MSIX **app** the rules are:

| Asset | Requirement | Status |
|---|---|---|
| Screenshots | **Only one required** (desktop, 1366 × 768 or larger, PNG, ≤50 MB). 4+ recommended, 10 max | **Missing** |
| Store logos | Optional for apps. The Store falls back to the package images | Not needed — `msix:create` already generates `StoreLogo`, `Square150x150Logo`, `Square44x44Logo`, tiles and splash from `assets/icon/icon.png` |
| 1:1 app tile icon (300 × 300) | Optional, "strongly recommended". Only overrides the package icon | Optional |
| 2:3 poster / 16:9 super hero art | Games only (super hero art matters if you upload trailers) | Not required |

So the single hard blocker is **one desktop screenshot**. Everything else in the listing is
text you already have.

Suggested screenshot set, desktop-specific (same order logic as Play — shot 1 sells, the rest
answer objections). All six are worth shipping, but shot 1 is the only truly required one:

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
- **Delete the Win32 app name in Partner Center**, then reserve it for a new **MSIX** product
  (reserve before deleting). Set `MSIX_IDENTITY_NAME`, `MSIX_PUBLISHER` and
  `MSIX_PUBLISHER_DISPLAY` (`Kodebineri Software`) as repository variables.
- **Build the MSIX**: `dart run msix:create --store`, or let
  `.github/workflows/build-windows-msix.yml` do it on a `v*` tag.
- **Upload the `.msix`**, not the setup EXE. No certificate is needed — the Store signs it.
- **Capture at least one desktop screenshot** (1366 × 768+, PNG). Everything else visual is
  optional for an app.
- **Submit x64 and Arm64 as separate packages** in one submission so Partner Center serves
  the right build per device (`build-windows-msix.yml` produces both).
- **Paste the notes for certification** verbatim; they close the "no server configured"
  objection before a tester opens a ticket. The MSIX version of those notes is below.
- **Keep `PRIVACY.md`** reachable at the listed URL and identical to the bundled asset.
- **Publish updates** by uploading a new `.msix` with a higher `msix_version` (the fourth
  field stays `0`). Never overwrite a package already submitted.
- **Do not claim accessibility** in this listing unless the app has been tested for it.
- Consider emailing `trademark@mongodb.com` for written approval of the title, as with Play.
