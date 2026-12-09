# Package ETE and its two graphical dependencies (Windows PowerShell 5.1 / PowerShell 7).
# Keep all source PNGs in assets/graphics; only the published ZIPs are split.
[CmdletBinding()]
param(
    [Alias('SourceDirectory')]
    [ValidateSet('mod','assets','core-assets','resonance','assets-resonance')]
    [string]$Only,
    [Alias('Output')]
    [string]$OutputDirectory = 'dist'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = (Resolve-Path -LiteralPath $PSScriptRoot).ProviderPath
if (-not [IO.Path]::IsPathRooted($OutputDirectory)) { $OutputDirectory = Join-Path $root $OutputDirectory }
$OutputDirectory = [IO.Path]::GetFullPath($OutputDirectory)
$sep = [IO.Path]::DirectorySeparatorChar
$destPrefix = $OutputDirectory.TrimEnd([char[]]@('\','/')) + $sep
foreach ($dir in @('mod','assets','assets-resonance')) {
    $prefix = (Join-Path $root $dir).TrimEnd([char[]]@('\','/')) + $sep
    if ($destPrefix.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { throw 'Output cannot be inside a source package.' }
}
$portalLimit = 262100000L  # Conservative decimal-byte limit, not 262.1 MiB.
$mainName = 'experimental-thruster-engine-ering'
$assetName = "$mainName-assets"
$resonanceName = "$assetName-r3"
$assetRoot = Join-Path $root 'assets'
$resonanceRoot = Join-Path $root 'assets-resonance'
$atlasDir = 'graphics/thruster-appearance/complete/'
$families = @('vulcanus','fulgora','gleba','aquilo','afterburner','adaptive-combustion','thermal-overdrive','bioelectromagnetic-cruise','superconductive-acceleration','propellant-recovery')
$expected = @()
$r3Names = @()
foreach ($f in $families) {
    foreach ($i in 1,2) {
        $expected += "$atlasDir$f-light-$i.png"
        $expected += "$atlasDir$f-overlay-$i.png"
    }
}
foreach ($f in ($families + @('resonance'))) {
    foreach ($i in 1,2) { $r3Names += "$atlasDir$f-r3-light-$i.png" }
}
$expected += $r3Names
$expected += @("${atlasDir}resonance-r3-overlay-1.png", "${atlasDir}resonance-r3-overlay-2.png")
if ($expected.Count -ne 64 -or $r3Names.Count -ne 22) { throw 'Internal atlas manifest error.' }
function Get-Meta([string]$Directory, [string]$ExpectedName) {
    $info = Get-Content -LiteralPath (Join-Path $Directory 'info.json') -Raw | ConvertFrom-Json
    if ($info.name -cne $ExpectedName -or $info.version -cnotmatch '^\d+\.\d+\.\d+$') { throw "Invalid metadata: $Directory" }
    if ($info.name.Length -gt 50 -or $info.title.Length -gt 50) { throw "Mod name or title exceeds 50 characters: $Directory" }
    return $info
}
$mainMeta = Get-Meta (Join-Path $root 'mod') $mainName
$coreMeta = Get-Meta $assetRoot $assetName
$resMeta = Get-Meta $resonanceRoot $resonanceName
foreach ($dependency in @("$assetName = $($coreMeta.version)", "$resonanceName = $($resMeta.version)")) {
    if ($mainMeta.dependencies -cnotcontains $dependency) { throw "Missing or mismatched main mod dependency: $dependency" }
}
function Get-Entries([string]$Directory) {
    $base = (Resolve-Path -LiteralPath $Directory).ProviderPath.TrimEnd([char[]]@('\','/')) + $sep
    foreach ($f in Get-ChildItem -LiteralPath $Directory -File -Recurse -Force) {
        $name = $f.FullName.Substring($base.Length).Replace('\','/')
        if ($name -match '(^|/)(\.git|\.github|docs|tests|__pycache__|\.venv|\.vs)(/|$)' -or
            $f.Name -match '^(\.gitignore|\.gitattributes|\.DS_Store|Thumbs\.db)$' -or
            $f.Extension -in @('.zip','.tmp','.pyc')) { continue }
        [PSCustomObject]@{ Name=$name; Source=$f.FullName; Length=$f.Length }
    }
}
function Test-LfsPointer($Entry) {
    if ($Entry.Length -le 1024) {
        $s = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($Entry.Source))
        if ($s.StartsWith('version https://git-lfs.github.com/spec/v1',[StringComparison]::Ordinal)) { throw "Unresolved Git LFS pointer: $($Entry.Source). Run git lfs pull." }
    }
}
function Write-Package($Meta, [object[]]$Entries) {
    $prefix = "$($Meta.name)_$($Meta.version)"
    $dest = Join-Path $OutputDirectory "$prefix.zip"
    $temp = "$dest.$([Guid]::NewGuid().ToString('N')).tmp"
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($e in $Entries) {
        if (-not $seen.Add($e.Name)) { throw "Duplicate package path: $($e.Name)" }
        Test-LfsPointer $e
    }
    if (-not $seen.Contains('info.json') -or -not $seen.Contains('thumbnail.png')) { throw "Incomplete package: $prefix" }
    try {
        $zip = [IO.Compression.ZipFile]::Open($temp, [IO.Compression.ZipArchiveMode]::Create)
        try {
            foreach ($e in ($Entries | Sort-Object Name)) {
                [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$e.Source,"$prefix/$($e.Name)",[IO.Compression.CompressionLevel]::Optimal)
            }
        } finally { $zip.Dispose() }
        if ((Get-Item -LiteralPath $temp).Length -gt $portalLimit) { throw "Portal size limit exceeded: $prefix. Previous ZIP left untouched." }
        $check = [IO.Compression.ZipFile]::OpenRead($temp)
        try {
            if ($check.Entries.Count -ne $Entries.Count) { throw 'ZIP entry count mismatch.' }
            foreach ($e in $Entries) {
                $entry = $check.GetEntry("$prefix/$($e.Name)")
                if ($null -eq $entry -or $entry.Length -ne $e.Length) { throw "ZIP entry mismatch: $($e.Name)" }
                $sourceHash = (Get-FileHash -LiteralPath $e.Source -Algorithm SHA256).Hash
                $stream = $entry.Open()
                try { $zipHash = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash }
                finally { $stream.Dispose() }
                if ($sourceHash -cne $zipHash) { throw "ZIP content mismatch: $($e.Name)" }
            }
        } finally { $check.Dispose() }
        if (Test-Path -LiteralPath $dest) {
            $backup = "$dest.$([Guid]::NewGuid().ToString('N')).bak"
            [IO.File]::Replace($temp,$dest,$backup)
            Remove-Item -LiteralPath $backup -Force
        }
        else { [IO.File]::Move($temp,$dest) }
        Write-Host ('Built {0}: {1:N2} MB' -f $dest, ((Get-Item -LiteralPath $dest).Length / 1000000.0))
    } finally { if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force } }
}
[void](New-Item -ItemType Directory -Path $OutputDirectory -Force)
if (-not $Only -or $Only -ne 'mod') {
    $allAssets = @(Get-Entries $assetRoot)
    $allNames = @($allAssets | ForEach-Object { $_.Name })
    foreach ($n in $expected) { if ($allNames -cnotcontains $n) { throw "Missing animation atlas: $n" } }
    $actualAtlases = @($allAssets | Where-Object { $_.Name -cmatch '^graphics/thruster-appearance/complete/[^/]+-(light|overlay)-[12]\.png$' })
    if ($actualAtlases.Count -ne $expected.Count) { throw 'Unexpected animation atlas set; update the routing manifest before packaging.' }
    $core = @($allAssets | Where-Object { $r3Names -cnotcontains $_.Name })
    $r3 = @($allAssets | Where-Object { $r3Names -ccontains $_.Name })
    $resMetadata = @(Get-Entries $resonanceRoot)
    if ($r3.Count -ne 22 -or $core.Count + $r3.Count -ne $allAssets.Count) { throw 'Incomplete graphics partition.' }
    if (@($resMetadata | Where-Object { $_.Name -like 'graphics/*' }).Count -ne 0) { throw 'Keep all PNG sources in assets/graphics; assets-resonance is metadata only.' }
    if (-not $Only -or $Only -in @('assets','core-assets')) { Write-Package $coreMeta $core }
    if (-not $Only -or $Only -in @('assets','resonance','assets-resonance')) { Write-Package $resMeta ($resMetadata + $r3) }
}
if (-not $Only -or $Only -eq 'mod') { Write-Package $mainMeta @(Get-Entries (Join-Path $root 'mod')) }
