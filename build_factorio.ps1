# Build and validate independent Factorio mod archives.
# Windows PowerShell 5.1 / PowerShell 7. No Python or 7-Zip required.
# Run from the repository root, next to mod/ and assets/.
# Without -Only, builds assets first and then mod.
[CmdletBinding()]
param(
    [Alias('SourceDirectory')]
    [ValidateSet('mod', 'assets')]
    [string]$Only,

    [Alias('Output')]
    [string]$OutputDirectory = 'dist'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Validate the output against both packages, even when building just one.
$repoRoot = (Resolve-Path -LiteralPath $PSScriptRoot).ProviderPath
if ([string]::IsNullOrWhiteSpace($OutputDirectory)) { $OutputDirectory = 'dist' }
if (-not [System.IO.Path]::IsPathRooted($OutputDirectory)) {
    $OutputDirectory = Join-Path $repoRoot $OutputDirectory
}
$OutputDirectory = [System.IO.Path]::GetFullPath($OutputDirectory)
$sep = [System.IO.Path]::DirectorySeparatorChar
$targetPrefix = $OutputDirectory.TrimEnd([char[]]@('\', '/')) + $sep
foreach ($kind in @('mod', 'assets')) {
    $packagePrefix = (Join-Path $repoRoot $kind).TrimEnd([char[]]@('\', '/')) + $sep
    if ($targetPrefix.StartsWith($packagePrefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'La carpeta de salida no puede estar dentro de mod/ ni assets/.'
    }
}

if (-not $PSBoundParameters.ContainsKey('Only')) {
    & $PSCommandPath -Only assets -OutputDirectory $OutputDirectory
    & $PSCommandPath -Only mod -OutputDirectory $OutputDirectory
    return
}
$SourceDirectory = $Only.ToLowerInvariant()

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$repository = (Resolve-Path -LiteralPath $PSScriptRoot).ProviderPath
$separator = [System.IO.Path]::DirectorySeparatorChar
$repositoryPrefix = $repository.TrimEnd([char[]]@('\', '/')) + $separator
if (-not [System.IO.Path]::IsPathRooted($SourceDirectory)) {
    $SourceDirectory = Join-Path $repository $SourceDirectory
}
$source = (Resolve-Path -LiteralPath $SourceDirectory).ProviderPath
$prefix = $source.TrimEnd([char[]]@('\', '/')) + $separator
if (-not $prefix.StartsWith($repositoryPrefix, [StringComparison]::OrdinalIgnoreCase) -or
    $prefix.Equals($repositoryPrefix, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'La carpeta de origen debe ser una subcarpeta del repositorio.'
}
# Reject links in the source path, including any ancestor below the repository.
$dir = Get-Item -LiteralPath $source -Force
if (-not $dir.PSIsContainer) { throw 'El origen debe ser un directorio.' }
while ($null -ne $dir -and $dir.FullName.TrimEnd([char[]]@('\', '/')) -ne $repository.TrimEnd([char[]]@('\', '/'))) {
    if ($dir.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
        throw "Directorio enlazado no admitido: $($dir.FullName)"
    }
    $dir = $dir.Parent
}
$infoPath = Join-Path $source 'info.json'
if (-not (Test-Path -LiteralPath $infoPath -PathType Leaf)) {
    throw "No se encuentra info.json en: $source"
}
$info = Get-Content -LiteralPath $infoPath -Raw -Encoding UTF8 | ConvertFrom-Json
$name = [string]$info.name
$version = [string]$info.version
if ($name -notmatch '^[A-Za-z0-9_-]+$' -or $version -notmatch '^\d+\.\d+\.\d+$') {
    throw 'info.json debe contener un nombre valido y una version X.Y.Z.'
}
$packageName = "${name}_${version}"
# Require the complete generated atlas set when packaging the graphics mod.
if ($Only -eq 'assets') {
    $families = @('vulcanus','fulgora','gleba','aquilo','afterburner','adaptive-combustion','thermal-overdrive','bioelectromagnetic-cruise','superconductive-acceleration','propellant-recovery')
    $models = @($families) + @($families | ForEach-Object { "$_-r3" }) + @('resonance-r3')
    foreach ($model in $models) {
        foreach ($part in 1,2) {
            $asset = Join-Path $source "graphics/thruster-appearance/complete/$model-light-$part.png"
            if (-not (Test-Path -LiteralPath $asset -PathType Leaf)) { throw "Missing generated atlas: $asset" }
        }
    }
    foreach ($model in (@($families) + @('resonance-r3'))) {
        foreach ($part in 1,2) {
            $asset = Join-Path $source "graphics/thruster-appearance/complete/$model-overlay-$part.png"
            if (-not (Test-Path -LiteralPath $asset -PathType Leaf)) { throw "Missing generated atlas: $asset" }
        }
    }
}

if ([string]::IsNullOrWhiteSpace($OutputDirectory)) { $OutputDirectory = 'dist' }
if (-not [System.IO.Path]::IsPathRooted($OutputDirectory)) {
    $OutputDirectory = Join-Path $repository $OutputDirectory
}
$output = [System.IO.Path]::GetFullPath($OutputDirectory)
$outputPrefix = $output.TrimEnd([char[]]@('\', '/')) + $separator
if ($outputPrefix.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'La carpeta de salida no puede estar dentro de la carpeta del mod.'
}
$null = New-Item -ItemType Directory -Path $output -Force
$output = (Resolve-Path -LiteralPath $output).ProviderPath
# Reject linked output paths to avoid writing into the source through a link.
$dir = Get-Item -LiteralPath $output -Force
while ($null -ne $dir) {
    if ($dir.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
        throw "Directorio de salida enlazado no admitido: $($dir.FullName)"
    }
    $dir = $dir.Parent
}
$destination = Join-Path $output "$packageName.zip"
$tempZip = Join-Path $output (".{0}.{1}.tmp" -f $packageName, [guid]::NewGuid().ToString('N'))

# Include every file, including hidden files. No exclusion rules.
function Get-ModFiles([string]$Directory) {
    foreach ($item in Get-ChildItem -LiteralPath $Directory -Force) {
        if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
            throw "Archivo o directorio enlazado no admitido: $($item.FullName)"
        }
        if ($item.PSIsContainer) {
            Get-ModFiles -Directory $item.FullName
        } else {
            $item
        }
    }
}

$files = @(Get-ModFiles -Directory $source | Sort-Object FullName)
# Git LFS pointers are small text files. Never distribute them as real assets.
foreach ($file in $files) {
    if ($file.Length -le 1024) {
        $header = [System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes($file.FullName))
        if ($header.StartsWith('version https://git-lfs.github.com/spec/v1', [StringComparison]::Ordinal)) {
            throw "Git LFS pointer sin descargar: $($file.FullName). Ejecuta git lfs pull y vuelve a compilar."
        }
    }
}

$expectedEntries = @($files | ForEach-Object {
    $relative = $_.FullName.Substring($prefix.Length).Replace('\', '/')
    "$packageName/$relative"
})
if ($expectedEntries -cnotcontains "$packageName/info.json") {
    throw 'info.json no forma parte del paquete.'
}

Write-Host "Empaquetando $packageName ($($files.Count) archivos)..."
try {
    $archive = [System.IO.Compression.ZipFile]::Open($tempZip, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($file in $files) {
            $relative = $file.FullName.Substring($prefix.Length).Replace('\', '/')
            $null = [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $archive, $file.FullName, "$packageName/$relative",
                [System.IO.Compression.CompressionLevel]::Optimal
            )
        }
    } finally { $archive.Dispose() }

    # Verify the archive structure and read all compressed entries.
    $check = [System.IO.Compression.ZipFile]::OpenRead($tempZip)
    try {
        $actualEntries = @($check.Entries | ForEach-Object { $_.FullName })
        if ($actualEntries.Count -ne $expectedEntries.Count -or
            @(Compare-Object -ReferenceObject $expectedEntries -DifferenceObject $actualEntries -CaseSensitive).Count -ne 0) {
            throw 'El contenido del ZIP no coincide con los archivos seleccionados.'
        }
        $entry = $check.GetEntry("$packageName/info.json")
        if ($null -eq $entry) { throw 'Estructura ZIP incorrecta: falta info.json.' }
        $reader = [System.IO.StreamReader]::new($entry.Open())
        try { $packedInfo = $reader.ReadToEnd() | ConvertFrom-Json }
        finally { $reader.Dispose() }
        if ($packedInfo.name -cne $name -or $packedInfo.version -cne $version) {
            throw 'Los metadatos del ZIP no coinciden con su nombre.'
        }
        # Compare each decompressed file to its source, not just the ZIP listing.
        for ($i = 0; $i -lt $files.Count; $i++) {
            $entry = $check.GetEntry($expectedEntries[$i])
            if ($null -eq $entry -or $entry.Length -ne $files[$i].Length) {
                throw "Entrada ZIP incorrecta: $($expectedEntries[$i])"
            }
            $sourceHash = (Get-FileHash -LiteralPath $files[$i].FullName -Algorithm SHA256).Hash
            $stream = $entry.Open()
            try { $entryHash = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash }
            finally { $stream.Dispose() }
            if ($entryHash -cne $sourceHash) {
                throw "Contenido ZIP incorrecto: $($entry.FullName)"
            }
        }
    } finally { $check.Dispose() }

    # Windows resolves paths case-insensitively. A File.Replace can retain the
    # old spelling, so move the previous file away before creating the final name.
    $expectedFileName = "$packageName.zip"
    $existing = @(Get-ChildItem -LiteralPath $output -Force | Where-Object {
        [string]::Equals($_.Name, $expectedFileName, [StringComparison]::OrdinalIgnoreCase)
    })
    if ($existing.Count -gt 1) {
        throw 'Hay varios archivos que solo se diferencian en mayusculas/minusculas.'
    }
    $backup = $null
    $originalPath = $null
    $published = $false
    try {
        if ($existing.Count -eq 1) {
            if ($existing[0].PSIsContainer -or
                ($existing[0].Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
                throw 'El destino existe y no es un archivo normal.'
            }
            $originalPath = $existing[0].FullName
            $backup = "$tempZip.bak"
            [System.IO.File]::Move($originalPath, $backup)
        }
        [System.IO.File]::Move($tempZip, $destination)
        $published = $true

        # Enumerate the directory to verify the real on-disk spelling, not just
        # whether a case-insensitive lookup of the expected path succeeds.
        $actual = @(Get-ChildItem -LiteralPath $output -Force -File | Where-Object {
            [string]::Equals($_.Name, $expectedFileName, [StringComparison]::OrdinalIgnoreCase)
        })
        if ($actual.Count -ne 1 -or
            -not [string]::Equals($actual[0].Name, $expectedFileName, [StringComparison]::Ordinal)) {
            throw "El nombre real del ZIP no coincide exactamente con $expectedFileName."
        }
    } catch {
        if ($published -and [System.IO.File]::Exists($destination)) {
            [System.IO.File]::Delete($destination)
        }
        if ($null -ne $backup -and [System.IO.File]::Exists($backup)) {
            [System.IO.File]::Move($backup, $originalPath)
        }
        throw
    }
    if ($null -ne $backup -and [System.IO.File]::Exists($backup)) {
        Remove-Item -LiteralPath $backup -Force -ErrorAction Continue
    }
    $size = (Get-Item -LiteralPath $destination).Length / 1MB
    Write-Host ('ZIP generado: {0} ({1:N2} MiB)' -f $destination, $size) -ForegroundColor Green
} finally {
    if (Test-Path -LiteralPath $tempZip) { Remove-Item -LiteralPath $tempZip -Force }
}
