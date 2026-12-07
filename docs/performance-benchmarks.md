# Performance & size benchmarks (Windows)

Measured to validate (or correct) the marketing claims for Rusa on Windows. This document
records **actual measurements**, the **methodology**, and how the published copy maps to them.

> **Scope:** one Windows machine, measured 2026-12-07 against Rusa **1.1.3+8** and MongoDB
> Compass **1.53.3**. Numbers are a direction, not a guarantee — hardware, OS build, GPU
> driver, power plan and background load all move them.

## Superseded numbers

The previous revision of this document recorded Rusa **1.0.1+3** at ~253 MB working set and
~2.03 s launch. Both figures are **superseded** by the measurements below. The 1.1.x line
starts with the welcome tour and idles at the connection dialog, which changes the resident
set, so the old numbers are not comparable and must not be quoted any more.

## Environment

| Item | Value |
|---|---|
| OS | Windows 11 Pro 10.0.26300 (build 26300) |
| CPU | 13th Gen Intel Core i7-13620H — 10 cores / 16 threads |
| RAM | 15.7 GB |
| Disk | WD PC SN5000S 512 GB (NVMe SSD) |
| GPU | Intel UHD Graphics (integrated) |
| Display | 1920×1200 |
| Power plan | Balanced |
| Elevated | No (standard user) |
| Background | Normal desktop: browser, IDE and agent processes left running |

## Binaries

| Item | Path / version | Notes |
|---|---|---|
| Rusa | `%LOCALAPPDATA%\Programs\Rusa\rusa.exe` | Per-user install from the 1.1.3+8 release; Flutter Windows release bundle (`rusa.exe` reports `1.1.3+8`). |
| MongoDB Compass | `%LOCALAPPDATA%\MongoDBCompass\MongoDBCompass.exe` | Installed 1.53.3 (payload dir `app-1.53.3`). |

## Methodology

Harness: [`tool/measure_windows_benchmark.ps1`](../tool/measure_windows_benchmark.ps1).
The script is the source of truth for these numbers; re-run it to reproduce. The raw
machine-readable output for this run is committed alongside this document as
[`benchmark-2026-12-07-windows.json`](benchmark-2026-12-07-windows.json).

- **Runs:** 9 measured runs per app, plus one **discarded warm-up** run per app so run #1 is
  not systematically different from the rest.
- **Interleaved:** Rusa, Compass, Rusa, Compass … — slow drift in machine load hits both apps
  equally instead of penalising whichever ran second.
- **Between runs:** every process of the app is killed and waited on, then a stabilisation
  pause (0.8 s before launch, 1.2 s after teardown).
- **Launch time:** `Start-Process` → first non-zero `MainWindowHandle`, sampled every 25 ms.
  This is *launch to window handle*, **not** time to fully interactive or first meaningful
  paint.
- **Idle memory:** sampled **12 s** after the window handle appears, with **no user
  interaction**. Working Set and Private Bytes are **summed across the whole process tree**,
  which matters for Compass (7 processes) and not for Rusa (1).
- **Launch type:** **warm.** The OS file cache is not dropped between runs; dropping the
  standby list needs RAMMap and administrator rights, which this harness does not require.
  These are therefore *not* cold starts and must not be described as such.
- **App state at sample:** each app is left on whatever screen it opens with —
  Rusa on its connect dialog (returning user, welcome tour already completed) and Compass on
  its Welcome tab. Neither has a database selected. This is the honest "just opened it" state,
  not a loaded workspace.

## Results

### Launch to window handle (ms)

| App | n | min | p25 | median | p75 | max | mean | SD |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Rusa 1.1.3+8 | 9 | 610 | 758 | **1,189** | 1,218 | 1,282 | 1,005 | 277 |
| Compass 1.53.3 | 9 | 3,757 | 3,790 | **3,849** | 3,952 | 4,695 | 3,945 | 292 |

Rusa's distribution is **bimodal**: five runs landed at 610–809 ms and four at
1,189–1,282 ms. Compass was tightly clustered around 3.8 s. Because Rusa's mean sits between
its two modes, **the median is the honest headline** (1.19 s); quoting the 610 ms best case
would overstate it.

### Idle memory at 12 s (MB)

| App | Processes | Working Set (mean) | WS median | WS range | Private Bytes (mean) |
|---|---:|---:|---:|---|---:|
| Rusa 1.1.3+8 | **1** | 214.0 | 213.6 | 211.6 – 218.2 | 235.7 |
| Compass 1.53.3 | **7** | 820.4 | 822.1 | 813.9 – 826.0 | 623.6 |

Rusa's working set is very stable (±2.5 MB SD). Compass's is stable too, but summed across
seven processes.

### Ratios

| Metric | Rusa | Compass | Ratio |
|---|---:|---:|---|
| Launch to window (median) | 1,189 ms | 3,849 ms | **Compass 3.2× slower** |
| Launch to window (mean) | 1,005 ms | 3,945 ms | Compass 3.9× slower |
| Idle Working Set | 214 MB | 820 MB | **Compass 3.8× higher** |
| Idle Private Bytes | 236 MB | 624 MB | Compass 2.6× higher |
| Processes at idle | 1 | 7 | — |

Rounded for copy: **~1.2 s vs ~3.8 s to window**, **~214 MB vs ~820 MB**, **1 process vs 7**.

## Package / install size

| Item | Size | How measured |
|---|---:|---|
| Rusa installed folder (`%LOCALAPPDATA%\Programs\Rusa`) | **31.48 MB** | Sum of all 28 files, including `uninstall.exe` |
| Rusa Windows release bundle (from source) | 31.40 MB | `build\windows\x64\runner\Release`, 28 files |
| Compass payload `app-1.53.3` | **506.78 MB** | Sum of all 355 files in the active versioned payload |
| Compass installed folder (all versions) | 1,192.59 MB | Includes the retained `app-1.53.2` payload as well |
| Compass folder, excluding superseded payloads | ~506.78 MB | Only `app-1.53.3` + shared dirs |
| Rusa Android APK / AAB | 51.84 / 50.81 MB | Last recorded local build artifacts (1.0.x line) |

> **On the 29.85 MB claim:** that was the 1.0.x release folder. The 1.1.3 installed footprint is
> **31.48 MB** and the build bundle is 31.40 MB. Published copy should say **~31 MB**, and must
> not compare it to the 190 MB Compass *installer* — compare like with like.

## What the website should say

Safe to publish (all backed by the table above):

- Idle memory: **~214 MB vs ~820 MB** — roughly **3.8× lower**, measured on one laptop.
- Launch to window: **~1.2 s vs ~3.8 s** (medians) — roughly **3× faster**.
- Processes: **1 vs 7**.
- Install footprint on Windows: **~31 MB vs ~507 MB** for the active Compass payload.

Do **not** publish:

- "Cold start" — these are warm launches.
- "Time to interactive" — this measures window-handle availability only.
- Any universal claim about "Electron apps"; the comparison is Compass 1.53.3 specifically.
- Sub-1-second startup. The median is 1.19 s; the fastest run (610 ms) is a real outlier.

## Reproducibility notes & caveats

- Single machine, single session; hardware recorded above, but GPU/driver and background load
  were not pinned.
- Compass was measured with 7 saved connections and Rusa with 2 — connection list length is
  not known to affect idle memory materially, but it is not controlled for.
- Rusa was measured **on its connect dialog**, not with a collection open. A loaded workspace
  will use more memory.
- The 1.1.x launch includes rendering the connect dialog; 1.0.x numbers are not comparable.
- To extend this: run `tool\measure_windows_benchmark.ps1 -Runs 15`, and for a true cold-start
  figure use RAMMap to empty the standby list between runs (requires administrator rights).

## Raw data (2026-12-07)

```text
Rusa 1.1.3+8, 9 runs, launch-to-window-handle (ms):
  610, 701, 758, 809, 1189, 1208, 1218, 1268, 1282
  median=1189  mean=1005  min=610  max=1282  sd=277

Rusa working set (MB): 213.83 213.57 211.89 218.06 212.67 211.64 211.68 218.16 214.74
  mean=214.03  sd=2.54
Rusa private bytes (MB): 236.49 245.00 227.34 245.05 227.93 227.07 227.02 243.59 241.93
  mean=235.71

MongoDB Compass 1.53.3, 9 runs, launch-to-window-handle (ms):
  3969, 3849, 3952, 3923, 3759, 4695, 3813, 3757, 3790
  median=3849  mean=3945  min=3757  max=4695  sd=292

Compass working set, summed across 7 processes (MB):
  826.04 818.19 822.44 815.66 825.65 823.07 822.09 816.05 813.93
  mean=820.35  sd=4.49
Compass private bytes, summed (MB):
  628.72 620.87 624.38 617.03 629.73 629.30 624.50 620.04 617.95
  mean=623.61

Sizes:
  Rusa installed folder: 31.48 MB (28 files)
  Rusa release bundle:   31.40 MB
  Compass app-1.53.3:    506.78 MB (355 files)
  Compass total folder:  1192.59 MB (two retained payloads)
```
