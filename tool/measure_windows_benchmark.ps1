<#
.SYNOPSIS
    Measures Windows launch time and idle memory for Rusa and MongoDB Compass.

.DESCRIPTION
    Reproducible benchmark harness. Reports, per application:
      * launch time from Start-Process until a non-zero MainWindowHandle appears
      * idle Working Set and Private Bytes, summed across every process in the
        application's process tree (Electron apps run several)
      * process count at the idle sample

    Runs are interleaved (A, B, A, B, ...) so slow drift in machine load affects
    both applications equally instead of penalising whichever ran second.

    IMPORTANT: OS file cache is not dropped between runs, so this measures a
    WARM launch (files already cached by a previous launch in the same boot
    session). Dropping the standby list requires RAMMap and administrator
    rights. Report results as "warm launch", never as cold start.

    No user interaction is performed after launch: the idle sample captures
    whatever screen the app opens with, which for both apps is a connection /
    welcome screen with the bundled sample data.

.PARAMETER Runs
    Number of measured runs per application. Minimum 5; default 7.

.PARAMETER IdleSeconds
    Seconds to wait after the window appears before sampling memory. Default 12.

.PARAMETER App
    Which application(s) to measure: rusa, compass, or both (default).

.PARAMETER OutDir
    Directory for the JSON result file. Defaults to the temp folder.

.EXAMPLE
    .\measure_windows_benchmark.ps1 -Runs 9
#>
[CmdletBinding()]
param(
    [ValidateRange(5, 50)][int]$Runs = 7,
    [ValidateRange(1, 120)][int]$IdleSeconds = 12,
    [ValidateSet('rusa', 'compass', 'both')][string]$App = 'both',
    [string]$OutDir = $env:TEMP
)

$ErrorActionPreference = 'Stop'

# --------------------------------------------------------------------------
# Targets
# --------------------------------------------------------------------------
$Targets = @{
    rusa = @{
        Label     = 'Rusa'
        Path      = Join-Path $env:LOCALAPPDATA 'Programs\Rusa\rusa.exe'
        ProcNames = @('rusa')
        TimeoutMs = 30000
    }
    compass = @{
        Label     = 'MongoDB Compass'
        Path      = Join-Path $env:LOCALAPPDATA 'MongoDBCompass\MongoDBCompass.exe'
        # Compass spawns several helper processes; all are matched by this prefix.
        ProcNames = @('MongoDBCompass')
        TimeoutMs = 60000
    }
}

$selected = switch ($App) {
    'both' { @('rusa', 'compass') }
    default { @($App) }
}

foreach ($key in $selected) {
    if (-not (Test-Path $Targets[$key].Path)) {
        throw "Executable not found for '$key': $($Targets[$key].Path)"
    }
}

# --------------------------------------------------------------------------
# Helpers
# --------------------------------------------------------------------------
function Get-AppProcesses {
    param([string]$Key)
    $names = $Targets[$key].ProcNames
    Get-Process -ErrorAction SilentlyContinue | Where-Object { $names -contains $_.Name }
}

function Stop-AppProcesses {
    param([string]$Key)
    $names = $Targets[$key].ProcNames
    $procs = Get-Process -ErrorAction SilentlyContinue | Where-Object { $names -contains $_.Name }
    foreach ($p in $procs) {
        try { $p.Kill() } catch { }
    }
    if ($procs) {
        try { $procs | Wait-Process -Timeout 15 -ErrorAction SilentlyContinue } catch { }
    }
}

function Get-SystemSnapshot {
    $os = Get-CimInstance Win32_OperatingSystem
    $mem = Get-CimInstance Win32_OperatingSystem
    [pscustomobject]@{
        FreeRamMb  = [math]::Round($os.FreePhysicalMemory / 1KB, 1)
        TotalRamMb = [math]::Round($os.TotalVisibleMemorySize / 1KB, 1)
        CpuLoadPct = (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
    }
}

function Measure-OneRun {
    param([string]$Key, [int]$RunNumber)

    $t = $Targets[$Key]

    # Baseline and teardown: any leftover instance would skew memory and window detection.
    Stop-AppProcesses -Key $Key
    Start-Sleep -Milliseconds 800

    $before = Get-SystemSnapshot

    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $null = Start-Process -FilePath $t.Path -PassThru
    $launchMs = $null
    while ($sw.ElapsedMilliseconds -lt $t.TimeoutMs) {
        $any = Get-AppProcesses -Key $Key | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
        if ($any) {
            $launchMs = $sw.ElapsedMilliseconds
            break
        }
        Start-Sleep -Milliseconds 25
    }
    $sw.Stop()

    if ($null -eq $launchMs) {
        Stop-AppProcesses -Key $Key
        return [pscustomobject]@{
            App = $t.Label; Run = $RunNumber; LaunchMs = $null; ProcCount = 0
            WorkingSetMb = $null; PrivateMb = $null; Note = 'window never appeared'
        }
    }

    # Idle sample: no interaction at all between launch and sampling.
    Start-Sleep -Seconds $IdleSeconds

    $procs = Get-AppProcesses -Key $Key
    $ws = ($procs | Measure-Object -Property WorkingSet64 -Sum).Sum
    $priv = ($procs | Measure-Object -Property PrivateMemorySize64 -Sum).Sum

    $after = Get-SystemSnapshot

    $result = [pscustomobject]@{
        App          = $t.Label
        Run          = $RunNumber
        LaunchMs     = [int]$launchMs
        ProcCount    = @($procs).Count
        WorkingSetMb = [math]::Round($ws / 1MB, 2)
        PrivateMb    = [math]::Round($priv / 1MB, 2)
        FreeRamMb    = $after.FreeRamMb
        CpuLoadPct   = $after.CpuLoadPct
        Note         = ''
    }

    Stop-AppProcesses -Key $Key
    Start-Sleep -Milliseconds 1200

    return $result
}

function Get-Stats {
    param([double[]]$Values)
    if (-not $Values -or $Values.Count -eq 0) { return $null }
    $sorted = $Values | Sort-Object
    $n = $sorted.Count
    $mean = ($sorted | Measure-Object -Average).Average
    $variance = if ($n -gt 1) {
        ($sorted | ForEach-Object { [math]::Pow($_ - $mean, 2) } | Measure-Object -Sum).Sum / ($n - 1)
    } else { 0 }
    $sd = [math]::Sqrt($variance)
    $median = if ($n % 2) { $sorted[[int][math]::Floor($n / 2)] } else {
        ($sorted[$n / 2 - 1] + $sorted[$n / 2]) / 2
    }
    [pscustomobject]@{
        N      = $n
        Mean   = [math]::Round($mean, 2)
        Median = [math]::Round($median, 2)
        Min    = [math]::Round($sorted[0], 2)
        Max    = [math]::Round($sorted[$n - 1], 2)
        StdDev = [math]::Round($sd, 2)
    }
}

# --------------------------------------------------------------------------
# Environment record
# --------------------------------------------------------------------------
$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$disk = Get-PhysicalDisk | Select-Object -First 1
$gpu = Get-CimInstance Win32_VideoController | Select-Object -First 1

$environment = [pscustomobject]@{
    MeasuredAt     = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss K')
    Os             = "$($os.Caption) $($os.Version) build $($os.BuildNumber)"
    Cpu            = $cpu.Name.Trim()
    CoresThreads   = "$($cpu.NumberOfCores)C / $($cpu.NumberOfLogicalProcessors)T"
    RamGb          = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    Disk           = "$($disk.FriendlyName) ($($disk.MediaType))"
    Gpu            = $gpu.Name
    Display        = "$($gpu.CurrentHorizontalResolution)x$($gpu.CurrentVerticalResolution)"
    PowerPlan      = (powercfg /getactivescheme) -replace '.*\((.*)\).*', '$1'
    Elevated       = (New-Object Security.Principal.WindowsPrincipal(
        [Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
    RunsPerApp     = $Runs
    IdleSeconds    = $IdleSeconds
    LaunchType     = 'warm (OS file cache retained; standby list not dropped)'
    Interleaved    = ($selected.Count -gt 1)
}

# --------------------------------------------------------------------------
# Versions and on-disk size
# --------------------------------------------------------------------------
function Get-InstallFact {
    param([string]$Key)
    $t = $Targets[$Key]
    if ($Key -eq 'rusa') {
        $dir = Split-Path $t.Path
        $files = Get-ChildItem $dir -Recurse -File -ErrorAction SilentlyContinue
    } else {
        # Compass keeps versioned payloads under app-<version>; measure the active one.
        $root = Split-Path $t.Path
        $versionDirs = Get-ChildItem $root -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like 'app-*' } | Sort-Object Name -Descending
        $files = if ($versionDirs) {
            Get-ChildItem $versionDirs[0].FullName -Recurse -File -ErrorAction SilentlyContinue
        } else {
            Get-ChildItem $root -Recurse -File -ErrorAction SilentlyContinue
        }
    }
    $exe = Get-Item $t.Path
    [pscustomobject]@{
        App        = $t.Label
        Exe        = $t.Path
        FileVersion = $exe.VersionInfo.FileVersion
        ExeMb      = [math]::Round($exe.Length / 1MB, 2)
        InstallDirMb = if ($files) { [math]::Round(($files | Measure-Object Length -Sum).Sum / 1MB, 2) } else { $null }
        InstallFiles = if ($files) { @($files).Count } else { 0 }
    }
}

# --------------------------------------------------------------------------
# Run
# --------------------------------------------------------------------------
Write-Host ''
Write-Host "Rusa Windows benchmark harness" -ForegroundColor Cyan
Write-Host "  $($environment.Os)"
Write-Host "  $($environment.Cpu) / $($environment.CoresThreads) / $($environment.RamGb) GB"
Write-Host "  $Runs runs per app, idle sample after ${IdleSeconds}s, interleaved=$($environment.Interleaved)"
Write-Host ''

$installFacts = foreach ($key in $selected) { Get-InstallFact -Key $key }
$results = New-Object System.Collections.Generic.List[object]

# Discarded warm-up per app: settles OS prefetch and any first-run state so run 1 is
# not systematically different from the rest. Not recorded.
Write-Host 'Warm-up (discarded)' -ForegroundColor DarkGray
foreach ($key in $selected) {
    Write-Host ("  {0} ... " -f $Targets[$key].Label) -NoNewline
    $w = Measure-OneRun -Key $key -RunNumber 0
    Write-Host ("{0} ms" -f $w.LaunchMs) -ForegroundColor DarkGray
}
Write-Host ''

for ($i = 1; $i -le $Runs; $i++) {
    foreach ($key in $selected) {
        $label = $Targets[$key].Label
        Write-Host ("  [{0}/{1}] {2} ... " -f $i, $Runs, $label) -NoNewline
        $r = Measure-OneRun -Key $key -RunNumber $i
        if ($r.LaunchMs) {
            Write-Host ("{0} ms  WS {1} MB  Priv {2} MB  procs {3}" -f `
                $r.LaunchMs, $r.WorkingSetMb, $r.PrivateMb, $r.ProcCount) -ForegroundColor Green
        } else {
            Write-Host $r.Note -ForegroundColor Red
        }
        $results.Add($r)
    }
}

# --------------------------------------------------------------------------
# Summarise
# --------------------------------------------------------------------------
Write-Host ''
Write-Host 'Summary (mean of runs; median and SD shown for launch time)' -ForegroundColor Cyan

$summary = foreach ($key in $selected) {
    $label = $Targets[$key].Label
    $rows = $results | Where-Object { $_.App -eq $label -and $null -ne $_.LaunchMs }
    $launch = Get-Stats -Values @($rows | ForEach-Object { [double]$_.LaunchMs })
    $ws = Get-Stats -Values @($rows | ForEach-Object { [double]$_.WorkingSetMb })
    $priv = Get-Stats -Values @($rows | ForEach-Object { [double]$_.PrivateMb })
    $procs = ($rows | Measure-Object -Property ProcCount -Maximum).Maximum

    [pscustomobject]@{
        App            = $label
        Runs           = $launch.N
        LaunchMeanMs   = $launch.Mean
        LaunchMedianMs = $launch.Median
        LaunchMinMs    = $launch.Min
        LaunchMaxMs    = $launch.Max
        LaunchSdMs     = $launch.StdDev
        WorkingSetMb   = $ws.Mean
        WorkingSetSdMb = $ws.StdDev
        PrivateMb      = $priv.Mean
        ProcessCount   = $procs
    }
}

$summary | Format-Table -AutoSize

# Raw runs
Write-Host 'Raw runs' -ForegroundColor Cyan
$results | Format-Table App, Run, LaunchMs, WorkingSetMb, PrivateMb, ProcCount -AutoSize

# Delta
if ($selected.Count -eq 2) {
    $a = $summary | Where-Object { $_.App -eq $Targets['rusa'].Label }
    $b = $summary | Where-Object { $_.App -eq $Targets['compass'].Label }
    if ($a -and $b) {
        Write-Host 'Comparison' -ForegroundColor Cyan
        "  Launch (mean) : {0} ms vs {1} ms  -> {2}x faster" -f $a.LaunchMeanMs, $b.LaunchMeanMs,
            [math]::Round($b.LaunchMeanMs / $a.LaunchMeanMs, 2) | Write-Host
        "  Working Set   : {0} MB vs {1} MB  -> {2}x lower" -f $a.WorkingSetMb, $b.WorkingSetMb,
            [math]::Round($b.WorkingSetMb / $a.WorkingSetMb, 2) | Write-Host
        "  Private Bytes : {0} MB vs {1} MB  -> {2}x lower" -f $a.PrivateMb, $b.PrivateMb,
            [math]::Round($b.PrivateMb / $a.PrivateMb, 2) | Write-Host
        "  Processes     : {0} vs {1}" -f $a.ProcessCount, $b.ProcessCount | Write-Host
    }
}

# --------------------------------------------------------------------------
# Persist
# --------------------------------------------------------------------------
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$outFile = Join-Path $OutDir "rusa-benchmark-$stamp.json"
[pscustomobject]@{
    environment = $environment
    install     = $installFacts
    summary     = $summary
    runs        = $results
} | ConvertTo-Json -Depth 6 | Set-Content -Path $outFile -Encoding UTF8

Write-Host ''
Write-Host "Written: $outFile" -ForegroundColor Cyan
