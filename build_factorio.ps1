# Build a Factorio Mod Portal ZIP (Windows PowerShell 5.1 / PowerShell 7).
# Place this script at the repository root. All runtime files go in mod/.
# No exclusion list: everything in the selected source directory is packaged.
[CmdletBinding()]
param(
    [string]$SourceDirectory = 'mod',
    [string]$OutputDirectory = 'dist'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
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
$expectedEntries = @($files | ForEach-Object {
    $relative = $_.FullName.Substring($prefix.Length).Replace('\', '/')
    "$packageName/$relative"
})
if ($expectedEntries -notcontains "$packageName/info.json") {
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
        foreach ($entry in $check.Entries) {
            $stream = $entry.Open()
            try { $stream.CopyTo([System.IO.Stream]::Null) }
            finally { $stream.Dispose() }
        }
    } finally { $check.Dispose() }

    # Replace an older build only after the new archive has been verified.
    if ([System.IO.File]::Exists($destination)) {
        $backup = "$tempZip.bak"
        [System.IO.File]::Replace($tempZip, $destination, $backup)
        Remove-Item -LiteralPath $backup -Force -ErrorAction Continue
    } else {
        [System.IO.File]::Move($tempZip, $destination)
    }
    $size = (Get-Item -LiteralPath $destination).Length / 1MB
    Write-Host ('ZIP generado: {0} ({1:N2} MiB)' -f $destination, $size) -ForegroundColor Green
} finally {
    if (Test-Path -LiteralPath $tempZip) { Remove-Item -LiteralPath $tempZip -Force }
}
