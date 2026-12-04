# Google Play listing — Rusa

Ready-to-paste store metadata. Character limits are shown next to each field.

Live listing: <https://play.google.com/store/apps/details?id=com.kodebineri.rusa>
(package `com.kodebineri.rusa`).

## Positioning

One sentence drives every field, caption, and screenshot:

> **The MongoDB tool you already use on your laptop, working on the phone in your hand.**

Do not sell "a database client with many features". Sell that claim, and let the feature list prove
it. Two supporting rules:

1. **"No server, no account, just open it" is the hook, not a footnote.** A developer browsing
   Play has no URI on their phone and will not paste credentials into an unknown app. Bundled
   sample data is the strongest conversion asset the app has — it belongs in the first two
   screenshots and the first paragraph, not last.
2. **Features that are table stakes (import/export, clone, view DDL, eight themes) stay in the
   full description.** They prove completeness to someone already scrolling; they never win the
   first two screenshots.

## App name (max 30)

```text
Rusa for MongoDB - DB Client
```

28 characters. Keep this — it is the live listing, `Rusa` stays the brand, and `for MongoDB`
mirrors the pattern MongoDB's Trademark Standards explicitly permit ("services for MongoDB"), so
the mark describes compatibility rather than becoming part of the product name. `DB Client`
supplies the category keyword. Keep the non-affiliation disclaimer in the full description. A
title change buys almost nothing and re-opens trademark review, so leave it.

Alternatives, in order of preference if the title ever has to change:

```text
Rusa for MongoDB - GUI Client
```

27 characters, swaps `DB` for the keyword devs actually type when hunting a non-CLI tool.

```text
Rusa for MongoDB
```

16 characters, the purest permitted form, but it drops the category keyword entirely.

```text
Rusa: Database Client
```

21 characters and mark-free, if MongoDB, Inc. or Play review ever objects.

Never: `MongoDBClient`, `MongoDB GUI`, or anything that reads as the official app.

## Short description (max 80)

```text
MongoDB client & viewer: browse, query, aggregate, run shell.
```

61 characters (19 spare). Front-loads both search terms (`client`, `viewer`) and then four
concrete actions, so the line is legible in the search results where it does the most work.
`viewer` is doing real labour here — people search "mongodb viewer" when they just want to look.

Spare-character options if you want a warmer tone:

```text
MongoDB client for your phone: browse, query, aggregate, shell.
```

63 characters. Slightly friendlier, loses `viewer`.

```text
A viewer and client for MongoDB: browse, query, aggregate, manage.
```

66 characters, the previous copy. Accurate but reads like a spec sheet.

## Full description (max 4000; this copy is 2616 characters)

```text
Rusa is an independent MongoDB client for Android — a real database GUI for your phone and tablet, not a read-only viewer.

Open it and start exploring immediately: Rusa ships with bundled sample databases, so there is no server, no account, and no sign-up before you can open a document tree, build a pipeline, or run a shell command. Point it at your own server when you are ready.

CONNECT
• mongodb:// and mongodb+srv:// connection strings
• Self-hosted MongoDB, replica sets, and MongoDB Atlas
• Save connection profiles in encrypted device storage and reuse them after a restart
• Optional SSH tunnel through a bastion host, with password or private-key auth
• Authentication Database field, so Docker root users connect without hand-editing the URI

BROWSE AND QUERY
• Searchable sidebar of databases and collections
• Documents as a tree, formatted JSON, or a table
• Filter, project, sort, skip, and limit
• Queries run only when you press Find, so a large collection is never fetched by accident

AGGREGATION PIPELINES
• Build pipelines visually or edit the raw JSON
• $match, $group, $sort, $project, $limit, $skip, $unwind, $count, and $lookup
• Stage presets, enable/disable toggles, and paginated previews
• Save a pipeline as a view

SCHEMA AND INDEXES
• Field types, distributions, distinct counts, missing values, and min/max
• Create and drop indexes, including unique indexes
• The protected _id_ index is clearly marked

DATA
• Insert, edit, clone, and delete documents
• Import and export JSON and CSV, from a file or the clipboard
• Inspect a view's DDL, update the view, or copy its pipeline to Aggregations

SHELL
• mongosh-style terminal with command history and Tab completion
• Destructive operations ask for confirmation before they run

BUILT FOR SMALL SCREENS
• Responsive phone and tablet layouts with finger-sized touch targets
• Eight dark and light themes, including Rain Forest Night, Dracula, Tokyo Night, and Monokai
• Select and copy any document value, table cell, or shell output

PRIVATE BY DESIGN
• No account, no ads, no analytics, no telemetry
• Saved profiles stay in your device's encrypted platform storage, never on our servers
• Your data only ever travels between your device and the server you point it at

ABOUT
Rusa is an independent, unofficial client. It is not affiliated with, endorsed by, or sponsored by MongoDB, Inc. "MongoDB" is a trademark of MongoDB, Inc., used here only to describe compatibility.

Rusa requires Android 7.0 or later. Live connections need a MongoDB server. Bundled sample data is included so you can explore every feature without one.
```

## What's new (max 500; this copy is 442 characters)

```text
Initial release.
• Connect to MongoDB and Atlas with mongodb:// or mongodb+srv://
• Browse documents as tree, JSON, or table
• Build aggregation pipelines visually or in raw JSON
• Analyze schemas and manage indexes
• Insert, edit, clone, and delete documents
• Import and export JSON
• mongosh-style shell with history and Tab completion
• Eight themes and responsive phone/tablet layouts
• Bundled sample data — no server required to try it
```

## Store settings

| Setting | Value |
|---|---|
| App name | `Rusa for MongoDB - DB Client` (28 / 30) |
| Short description | `MongoDB client & viewer: browse, query, aggregate, run shell.` (61 / 80) |
| Category | **Productivity** (the live listing's category; Tools is the alternative) |
| Tags | Developer tools, Database, Productivity |
| Contact email | `support@deveditortools.com` (monitored) |
| Privacy policy URL | `https://github.com/kodebineri/rusa-community/blob/main/PRIVACY.md` |
| Website | Optional: `https://github.com/kodebineri/rusa-community` |
| Ads | No |
| In-app purchases | No |
| Target audience | **18+** (developer tool; keeps it out of Families) |
| Content rating | **Rated for 3+** (questionnaire complete) |
| App access | No account. Reviewers can use the bundled sample data; live connections need a MongoDB URI |
| Data safety | No data collected or shared; saved profiles stay on-device in encrypted platform storage; no analytics or telemetry. Credentials go only to the server the user configures |
| Government app | No |
| News app | No |

### App access instructions for reviewers

```text
No account or login is required.

1. Open the app. The first-run welcome screen explains the bundled sample data.
2. Choose the sample data to explore library and social_networks offline.
3. To test a live connection, open Connect and enter a MongoDB URI
   (mongodb:// or mongodb+srv://). No credentials are bundled.
4. All main screens — documents, aggregations, schema, and indexes — work
   against the bundled sample data without a server.
```

## Graphic assets

| Asset | Requirement |
|---|---|
| App icon | 512 × 512 PNG, 32-bit, ≤ 1 MB |
| Feature graphic | 1024 × 500 PNG or JPEG, no alpha |
| Phone screenshots | 2–8 images, 16:9 or 9:16, shortest side ≥ 320 px, longest side ≤ 3840 px |
| 7-inch tablet screenshots | Recommended (the touch layout is tested) |
| 10-inch tablet screenshots | Recommended |
| Promo video | Optional YouTube URL, 30 s–2 min |

Suggested screenshot captions, in order. Play clips captions at roughly 30 characters, so the
caption carries the pitch and the frame carries the proof.

| # | Caption | What the frame must show | Why it sells |
|---|---|---|---|
| 1 | `Your MongoDB, in your pocket` | Documents tab, tree view, real `_id` values, sidebar peeking | The whole pitch in one image |
| 2 | `No server. No account. Just open.` | Bundled sample data picker or a sample document open | Kills the "I can't try this" objection before it forms |
| 3 | `Tree, JSON, or table` | The three view modes, ideally both visible | Instantly understood, hard to fake |
| 4 | `Build pipelines by tapping` | Aggregation builder with stage cards | The "wait, on a phone?" moment |
| 5 | `See what's in your data` | Schema analysis: types, distribution bars, distinct counts | Readable to non-developers too |
| 6 | `A shell that fits your thumb` | Shell with a command, output, and Tab completion | Credibility signal for the target user |
| 7 | `Indexes, in a few taps` | Indexes tab, a unique index, `_id_` marked | Completeness: it really is the whole tool |
| 8 | `No account. No ads. No tracking.` | Quiet theme/permission-free settings shot | Trust close; last frame answers a different objection |

Rules for the assets:

- **Shots 1 and 2 decide the install.** Most people never scroll past them, so each must stand
  alone. Everything from 3 onward is for the person who did scroll.
- **Real data, not placeholder text.** Use the seeded library / social network documents, with
  Mongo-shaped `$oid` and dates. Fake data reads as a fake app.
- **Show the app's own chrome, not a floating mockup on a gradient.** Devs trust shots that look
  like the device they will get.
- **Density is the claim.** The differentiator is *this much tool on a small screen*; a sparse
  screenshot undersells it. Fill the frame.
- **Themes are a visual, not a caption.** Show a light theme inside shots 3–8; do not spend a slot
  on "eight themes".
- **Leave SSH tunnel and `authSource` out of the images.** Real value, enterprise-sounding on a
  store page. Full description only.
- **Ship 7-inch and 10-inch tablet sets too.** The touch layout is tested; tablet shots are free
  credibility and Play recommends them.
- **Captions phrase what *you do*, never whose official app this is.** `Your MongoDB, in your
  pocket` is safe; `The MongoDB client` drifts toward implied endorsement and undercuts the
  disclaimer in the description.

## Release checklist

- The live listing still shows the previous title, short description, and full description.
  Paste the copy above into Play Console — metadata updates ship without a new build.
- **Release signing is configured** through `android/key.properties` (keystore path and
  passwords, kept out of Git) and `signingConfigs.release` in
  `android/app/build.gradle.kts`. Verify both are present before building.
- Bump `version:` in `pubspec.yaml` **and** `AppInfo` in `lib/app_info.dart` together — a test
  asserts they match. The build number after `+` is the Play version code, so it must increase
  for every upload; for example the next build is `1.0.2+4`. Play rejects a duplicate version
  code.
- Build the bundle with `flutter build appbundle --release`, then upload
  `build/app/outputs/bundle/release/app-release.aab`.
- Confirm the current Play target-API requirement against the Flutter SDK's
  `targetSdkVersion`; update the Flutter/Android toolchain if needed.
- `PRIVACY.md` is hosted at the URL in the table above; keep that page reachable and its text
  identical to the bundled asset.
- Make the Data safety answers match `PRIVACY.md`: no collection, no sharing, no analytics,
  no ads, no account.
- Upload the 512 × 512 Play icon separately — `flutter_launcher_icons` only generates the
  in-app launcher assets.
- Test each build on the **Internal testing** track (first-run tour, connection flow,
  phone/tablet layouts) before promoting it to production.
- Verify the package name stays `com.kodebineri.rusa`; it cannot change after the first
  upload.
- Do not use the MongoDB leaf logo or imply endorsement. The word "MongoDB" is used
  descriptively only, in the `for MongoDB` pattern (never `MongoDBClient` or a combined mark).
- Consider emailing `trademark@mongodb.com` for written approval of the title. MongoDB's
  standards invite the question, and a written yes removes the remaining ambiguity.
- Keep `Rusa` the more prominent mark in the icon and feature graphic; MongoDB's standards ask
  that a third party's name and logo never outshine theirs.
