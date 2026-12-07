param(
    [string]$OutputPath = ""
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$sourceBehavior = Join-Path $repoRoot "behavior_pack"
$sourceResource = Join-Path $repoRoot "resource_pack"
if ([string]::IsNullOrWhiteSpace($OutputPath)) {
    $OutputPath = Join-Path (Split-Path -Parent $repoRoot) "medieval_glass_1.1.3.mcaddon"
}

foreach ($requiredPath in @($sourceBehavior, $sourceResource)) {
    if (-not (Test-Path -LiteralPath $requiredPath -PathType Container)) {
        throw "Missing pack directory: $requiredPath"
    }
}
if (-not (Test-Path -LiteralPath (Join-Path $sourceResource "textures") -PathType Container) -and
    -not (Test-Path -LiteralPath (Join-Path $sourceResource "shader") -PathType Container)) {
    throw "The resource pack must contain textures or shader."
}

$outputFullPath = [System.IO.Path]::GetFullPath($OutputPath)
$outputParent = Split-Path -Parent $outputFullPath
if ($outputParent) {
    New-Item -ItemType Directory -Force -Path $outputParent | Out-Null
}

$stagingRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("medieval_glass_mcaddon_" + [guid]::NewGuid().ToString("N"))
try {
    New-Item -ItemType Directory -Force -Path $stagingRoot | Out-Null
    Copy-Item -LiteralPath $sourceBehavior -Destination (Join-Path $stagingRoot "behavior_pack") -Recurse
    Copy-Item -LiteralPath $sourceResource -Destination (Join-Path $stagingRoot "resource_pack") -Recurse

    if (Test-Path -LiteralPath $outputFullPath) {
        Remove-Item -LiteralPath $outputFullPath -Force
    }
    $archivePath = Join-Path $stagingRoot "package.zip"
    Compress-Archive -Path (Join-Path $stagingRoot "behavior_pack"), (Join-Path $stagingRoot "resource_pack") `
        -DestinationPath $archivePath -CompressionLevel Optimal
    Move-Item -LiteralPath $archivePath -Destination $outputFullPath

    Add-Type -AssemblyName System.IO.Compression
    $archive = [System.IO.Compression.ZipFile]::OpenRead($outputFullPath)
    try {
        foreach ($entry in $archive.Entries) {
            if ($entry.FullName -notmatch '^(behavior_pack|resource_pack)[/\\]') {
                throw "Unexpected root entry in mcaddon: $($entry.FullName)"
            }
        }
    } finally {
        $archive.Dispose()
    }
} finally {
    if (Test-Path -LiteralPath $stagingRoot) {
        Remove-Item -LiteralPath $stagingRoot -Recurse -Force
    }
}

$size = (Get-Item -LiteralPath $outputFullPath).Length
Write-Output "Created $outputFullPath ($size bytes). Archive root contains only behavior_pack/ and resource_pack/."
