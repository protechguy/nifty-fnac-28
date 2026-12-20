<#
.SYNOPSIS
    Rebuilds SHA256SUMS and the checksum list in README.md.

.DESCRIPTION
    Finds every firmware image (FNAC-28-firmware-v*/*.ufn), UsbMeter zip
    (UsbMeter-software-v*.zip) and manual (FNAC-28-manual-v*.pdf), hashes
    them with SHA-256 and writes SHA256SUMS, newest version first in each
    group. The block between the sha256sums markers in README.md is
    replaced with the same list so the two never drift apart.

    The output uses the standard "hash  path" format with LF line endings,
    so sha256sum -c and shasum -a 256 -c can read it.

    Works in Windows PowerShell 5.1 and PowerShell 7 on any OS.

.PARAMETER Check
    Change nothing. Exit 1 if SHA256SUMS or the README list is out of date,
    or if any listed file's hash doesn't match. Use it before committing or
    in CI.

.EXAMPLE
    ./tools/Update-Checksums.ps1
    Rebuilds SHA256SUMS and the README list after adding new files.

.EXAMPLE
    ./tools/Update-Checksums.ps1 -Check
    Verifies everything is current without writing anything.
#>
[CmdletBinding()]
param(
    [switch]$Check
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$sumsPath = Join-Path $root 'SHA256SUMS'
$readmePath = Join-Path $root 'README.md'
$startMarker = '<!-- sha256sums:start -->'
$endMarker = '<!-- sha256sums:end -->'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Get-VersionKey([string]$Text) {
    # Pulls "0.94" out of "FNAC-28-firmware-v0.94" or "0.0.7" out of "UsbMeter-software-v0.0.7.zip".
    if ($Text -match 'v(\d+(?:\.\d+)+)') { return [version]$Matches[1] }
    return [version]'0.0'
}

function Get-RelativePath([string]$FullName) {
    $rel = $FullName.Substring($root.Length).TrimStart('\', '/')
    return $rel -replace '\\', '/'
}

# Each group is listed newest first; groups appear in this order.
$groups = @(
    @{ Files = @(Get-ChildItem -Path $root -Directory -Filter 'FNAC-28-firmware-v*' |
                 ForEach-Object { Get-ChildItem -Path $_.FullName -File -Filter '*.ufn' }); Key = { Get-VersionKey $_.Directory.Name } },
    @{ Files = @(Get-ChildItem -Path $root -File -Filter 'UsbMeter-software-v*.zip'); Key = { Get-VersionKey $_.Name } },
    @{ Files = @(Get-ChildItem -Path $root -File -Filter 'FNAC-28-manual-v*.pdf'); Key = { Get-VersionKey $_.Name } }
)

$lines = New-Object System.Collections.Generic.List[string]
foreach ($group in $groups) {
    foreach ($file in ($group.Files | Sort-Object -Property @{ Expression = $group.Key; Descending = $true })) {
        $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $file.FullName).Hash.ToLowerInvariant()
        $lines.Add("$hash  $(Get-RelativePath $file.FullName)")
    }
}

if ($lines.Count -eq 0) { throw "No release files found under $root" }

$sumsText = ($lines -join "`n") + "`n"
$blockText = "$startMarker`n" + '```text' + "`n$sumsText" + '```' + "`n$endMarker"

$readme = [System.IO.File]::ReadAllText($readmePath).Replace("`r`n", "`n")
$pattern = [regex]::Escape($startMarker) + '[\s\S]*?' + [regex]::Escape($endMarker)
if (-not [regex]::IsMatch($readme, $pattern)) {
    throw "README.md is missing the $startMarker / $endMarker markers"
}
$newReadme = [regex]::Replace($readme, $pattern, { param($m) $blockText })

$currentSums = ''
if (Test-Path -LiteralPath $sumsPath) {
    $currentSums = [System.IO.File]::ReadAllText($sumsPath).Replace("`r`n", "`n")
}

$sumsChanged = $currentSums -ne $sumsText
$readmeChanged = $readme -ne $newReadme

if ($Check) {
    $ok = $true
    if ($sumsChanged) { Write-Host 'SHA256SUMS is out of date. Run ./tools/Update-Checksums.ps1' -ForegroundColor Red; $ok = $false }
    if ($readmeChanged) { Write-Host 'README.md checksum list is out of date. Run ./tools/Update-Checksums.ps1' -ForegroundColor Red; $ok = $false }
    if ($ok) { Write-Host "All $($lines.Count) checksums are current." -ForegroundColor Green; exit 0 }
    exit 1
}

if ($sumsChanged) { [System.IO.File]::WriteAllText($sumsPath, $sumsText, $utf8NoBom) }
if ($readmeChanged) { [System.IO.File]::WriteAllText($readmePath, $newReadme, $utf8NoBom) }

$updated = @()
if ($sumsChanged) { $updated += 'SHA256SUMS' }
if ($readmeChanged) { $updated += 'README.md' }

if ($updated.Count -gt 0) {
    Write-Host "Updated $($updated -join ' and ') ($($lines.Count) files)." -ForegroundColor Green
} else {
    Write-Host "Nothing to update. All $($lines.Count) checksums are current." -ForegroundColor Green
}
