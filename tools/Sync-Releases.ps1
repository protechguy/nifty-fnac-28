<#
.SYNOPSIS
    Publishes a GitHub release for every FNAC-28 firmware folder that doesn't have one yet.

.DESCRIPTION
    Each FNAC-28-firmware-vX.YY folder becomes release vX.YY with its .ufn file attached
    and its changelog entry as the release notes. Before anything is uploaded, the .ufn
    is checked against SHA256SUMS. After upload, and on every run for releases that
    already exist, the asset's SHA-256 digest on GitHub is checked against SHA256SUMS too.

    The highest firmware version is marked as the latest release. Releases that already
    exist keep their notes; only a missing .ufn asset is uploaded again.

    Needs the GitHub CLI (gh), signed in with permission to write releases.
    Works in Windows PowerShell 5.1 and PowerShell 7 on any OS.

.PARAMETER DryRun
    Show what would be published, without changing anything on GitHub.

.PARAMETER Repo
    owner/name of the repository. Defaults to GITHUB_REPOSITORY, then the origin remote.

.PARAMETER Target
    Commit that new release tags point at. Defaults to GITHUB_SHA, then HEAD.

.EXAMPLE
    ./tools/Sync-Releases.ps1 -DryRun
#>
[CmdletBinding()]
param(
    [switch]$DryRun,
    [string]$Repo = $env:GITHUB_REPOSITORY,
    [string]$Target = $env:GITHUB_SHA
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Invoke-Gh {
    # Runs gh and returns stdout as one string. Throws when gh fails.
    $output = & gh @args
    if ($LASTEXITCODE -ne 0) { throw "gh $($args -join ' ') failed with exit code $LASTEXITCODE." }
    return ($output -join "`n")
}

function Get-VersionKey([string]$Version) {
    # Digits only: "0.94" -> "094". FNIRSI once wrote the FNB58's V1.03 as V1.0.3.
    return ($Version -replace '[^0-9]', '')
}

function Get-ChangelogEntry([string]$Path, [string]$Key) {
    # Finds the "* V0.94_20260316" block for one version in a FNIRSI Readme.txt.
    # Other FNIRSI changelogs write the header as "* V1.20  2026-12-04".
    $lines = [System.IO.File]::ReadAllText($Path, $utf8NoBom) -split "`r?`n"
    $header = '^\s*\*\s*V(\d+(?:\.\d+)+)(?:[_\s]*(\d{4})-?(\d{1,2})-?(\d{1,2})(?!\d))?'
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $m = [regex]::Match($lines[$i], $header)
        if (-not $m.Success -or (Get-VersionKey $m.Groups[1].Value) -ne $Key) { continue }

        $date = $null
        if ($m.Groups[2].Success) {
            $date = '{0}-{1:D2}-{2:D2}' -f $m.Groups[2].Value, [int]$m.Groups[3].Value, [int]$m.Groups[4].Value
        }
        $items = @()
        for ($j = $i + 1; $j -lt $lines.Count; $j++) {
            if ($lines[$j] -match '^\s*\*{5,}' -or $lines[$j] -match $header) { break }
            $item = [regex]::Match($lines[$j], '^\s*\*?\s*\d+\s*-\s*(.+?)\s*$')
            if ($item.Success) { $items += $item.Groups[1].Value }
        }
        if ($items.Count -gt 0) { return [pscustomobject]@{ Date = $date; Items = $items } }
    }
    return $null
}

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw 'The GitHub CLI (gh) is not installed. Get it from https://cli.github.com/'
}
if (-not $Repo) {
    $remote = (& git -C $root remote get-url origin) -join ''
    $m = [regex]::Match($remote, 'github\.com[:/](.+?)(?:\.git)?$')
    if (-not $m.Success) { throw "Can't tell the GitHub repository from remote '$remote'. Pass -Repo owner/name." }
    $Repo = $m.Groups[1].Value
}
if (-not $Target) { $Target = ((& git -C $root rev-parse HEAD) -join '').Trim() }

# Checksums: "hash  path", one per line.
$sums = @{}
foreach ($line in [System.IO.File]::ReadAllLines((Join-Path $root 'SHA256SUMS'))) {
    $m = [regex]::Match($line, '^([0-9a-fA-F]{64}) [ *](.+)$')
    if ($m.Success) { $sums[$m.Groups[2].Value] = $m.Groups[1].Value.ToLowerInvariant() }
}

# Firmware folders, oldest first, so the newest release is created last.
$firmware = @()
foreach ($dir in Get-ChildItem -LiteralPath $root -Directory) {
    $m = [regex]::Match($dir.Name, '^FNAC-28-firmware-v(\d+\.\d+)$')
    if (-not $m.Success) { continue }
    $ufn = @(Get-ChildItem -LiteralPath $dir.FullName -File -Filter '*.ufn')
    if ($ufn.Count -ne 1) { throw "$($dir.Name) should hold exactly one .ufn file, found $($ufn.Count)." }
    $firmware += [pscustomobject]@{
        Version = $m.Groups[1].Value
        Tag     = 'v' + $m.Groups[1].Value
        Folder  = $dir
        Ufn     = $ufn[0]
        SumPath = "$($dir.Name)/$($ufn[0].Name)"
    }
}
if ($firmware.Count -eq 0) { throw "No FNAC-28-firmware-vX.YY folders found in $root." }
$firmware = @($firmware | Sort-Object { [version]$_.Version })
$newest = $firmware[-1].Tag

# Changelog sources: each folder's own Readme.txt first, then the newest ones,
# in case FNIRSI's Readme.txt lists earlier versions too, as the FNB58's does.
$readmes = @($firmware | Sort-Object { [version]$_.Version } -Descending |
    ForEach-Object { Join-Path $_.Folder.FullName 'Readme.txt' } |
    Where-Object { Test-Path -LiteralPath $_ })

# Existing releases, all pages.
$existing = @{}
for ($page = 1; ; $page++) {
    $text = Invoke-Gh api "repos/$Repo/releases?per_page=100&page=$page"
    $batch = ConvertFrom-Json $text
    $count = 0
    foreach ($r in $batch) { $existing[$r.tag_name] = $r; $count++ }
    if ($count -lt 100) { break }
}

$created = 0; $checked = 0; $repaired = 0
foreach ($fw in $firmware) {
    $expected = $sums[$fw.SumPath]
    if (-not $expected) { throw "$($fw.SumPath) is not in SHA256SUMS. Run ./tools/Update-Checksums.ps1 first." }
    $actual = (Get-FileHash -LiteralPath $fw.Ufn.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $expected) { throw "$($fw.SumPath) doesn't match SHA256SUMS. Refusing to publish it." }

    $release = $existing[$fw.Tag]
    if (-not $release) {
        $key = Get-VersionKey $fw.Version
        $own = Join-Path $fw.Folder.FullName 'Readme.txt'
        $entry = $null
        foreach ($path in @($own) + $readmes) {
            if (-not (Test-Path -LiteralPath $path)) { continue }
            $entry = Get-ChangelogEntry $path $key
            if ($entry) { break }
        }

        $notes = New-Object System.Text.StringBuilder
        $released = if ($entry -and $entry.Date) { ", released $($entry.Date)" } else { '' }
        [void]$notes.AppendLine("FNIRSI FNAC-28 firmware **$($fw.Tag)**$released.").AppendLine()
        [void]$notes.AppendLine('### What changed')
        if ($entry) {
            foreach ($item in $entry.Items) { [void]$notes.AppendLine("- $item") }
        } else {
            [void]$notes.AppendLine("FNIRSI didn't publish a changelog entry for this version.")
        }
        [void]$notes.AppendLine().AppendLine('### Install')
        [void]$notes.AppendLine("Flash ``$($fw.Ufn.Name)`` with FNIRSI's UsbMeter app. The steps are in the [upgrade guide](https://github.com/$Repo#-upgrade-guide).")
        $what = if (Get-ChildItem -LiteralPath $fw.Folder.FullName -File -Filter '*.txt') { 'The same file and the full changelog are' } else { 'The same file is' }
        [void]$notes.AppendLine().AppendLine('### Verify')
        [void]$notes.AppendLine("SHA-256 ``$expected``, identical to FNIRSI's official download. $what in [``$($fw.Folder.Name)``](https://github.com/$Repo/tree/main/$($fw.Folder.Name)).")

        $latest = if ($fw.Tag -eq $newest) { 'true' } else { 'false' }
        $label = if ($latest -eq 'true') { ' (latest)' } else { '' }
        if ($DryRun) {
            Write-Host "Would create $($fw.Tag)$label with $($fw.Ufn.Name):" -ForegroundColor Cyan
            Write-Host (($notes.ToString().TrimEnd() -split "`r?`n" | ForEach-Object { "    $_" }) -join "`n")
            $created++
            continue
        }

        $notesFile = [System.IO.Path]::GetTempFileName()
        try {
            [System.IO.File]::WriteAllText($notesFile, $notes.ToString(), $utf8NoBom)
            [void](Invoke-Gh release create $fw.Tag $fw.Ufn.FullName --repo $Repo --target $Target `
                --title "FNAC-28 firmware $($fw.Tag)" --notes-file $notesFile "--latest=$latest")
        } finally {
            Remove-Item -LiteralPath $notesFile -ErrorAction SilentlyContinue
        }
        Write-Host "Created $($fw.Tag)$label." -ForegroundColor Green
        $created++
    } else {
        $asset = @($release.assets | Where-Object { $_.name -eq $fw.Ufn.Name })
        if ($asset.Count -eq 0) {
            if ($DryRun) {
                Write-Host "Would upload the missing $($fw.Ufn.Name) to $($fw.Tag)." -ForegroundColor Cyan
                $repaired++
                continue
            }
            [void](Invoke-Gh release upload $fw.Tag $fw.Ufn.FullName --repo $Repo)
            Write-Host "Uploaded the missing $($fw.Ufn.Name) to $($fw.Tag)." -ForegroundColor Green
            $repaired++
        }
    }

    # Check what GitHub serves against SHA256SUMS.
    $served = ConvertFrom-Json (Invoke-Gh api "repos/$Repo/releases/tags/$($fw.Tag)")
    $asset = @($served.assets | Where-Object { $_.name -eq $fw.Ufn.Name })
    if ($asset.Count -ne 1) { throw "$($fw.Tag) has no $($fw.Ufn.Name) asset after publishing." }
    $digest = $null
    if ($asset[0].PSObject.Properties['digest']) { $digest = $asset[0].digest }
    if (-not $digest) {
        Write-Warning "GitHub reports no digest for $($fw.Tag)/$($fw.Ufn.Name), so it couldn't be checked."
    } elseif ($digest.ToLowerInvariant() -ne "sha256:$expected") {
        throw "$($fw.Tag)/$($fw.Ufn.Name) on GitHub has digest $digest, but SHA256SUMS says $expected."
    } else {
        $checked++
    }
}

$verb = if ($DryRun) { 'Would create' } else { 'Created' }
$summary = "$verb $created release(s); $checked published asset(s) match SHA256SUMS."
if ($repaired) { $summary += " Re-uploaded $repaired missing asset(s)." }
Write-Host $summary -ForegroundColor Green
