<#
.SYNOPSIS
    Checks FNIRSI's websites for FNAC-28 downloads this archive hasn't seen yet.

.DESCRIPTION
    Reads two sources:

      fnirsi.com  The JSON feed behind the international "Manuals & Firmwares"
                  page. Lists FNAC-28 firmware, manuals and the PC software.
      fnirsi.cn   FNIRSI's Chinese firmware list, which has carried releases for
                  its other testers before the international site. Every entry
                  whose title or model list mentions the FNAC-28 is kept.

    The result is compared with tools/fnirsi-watch.json, the snapshot of what
    was listed when the archive was last brought up to date. Anything added,
    removed or changed is reported as Markdown.

    Exit codes: 0 nothing new, 10 changes found, 1 a source failed or looked
    wrong (so a site redesign can't silently blind the watcher).

    Works in Windows PowerShell 5.1 and PowerShell 7 on any OS.

.PARAMETER Update
    Save the current listings as the new snapshot. Run it after adding the
    new files to the archive.

.PARAMETER ReportPath
    Also write the Markdown report to this file.

.PARAMETER ChangesPath
    When something changed, also write the differences and the full current
    listings to this file as JSON, for tools/Import-Release.ps1.

.EXAMPLE
    ./tools/Watch-Fnirsi.ps1
    Reports anything new since the snapshot.

.EXAMPLE
    ./tools/Watch-Fnirsi.ps1 -Update
    Accepts the current listings once the archive has caught up.
#>
[CmdletBinding()]
param(
    [switch]$Update,
    [string]$ReportPath,
    [string]$ChangesPath,
    [string]$ApiUrl = 'https://fnirsi-product-data-feishu-api.fnirsi001.workers.dev/api/download',
    [string]$CnBaseUrl = 'https://www.fnirsi.cn',
    [string]$SnapshotPath,
    [int]$MaxCnPages = 20
)

$ErrorActionPreference = 'Stop'
# Not a parameter default: Windows PowerShell 5.1 leaves $PSScriptRoot empty there with -File.
if (-not $SnapshotPath) { $SnapshotPath = Join-Path $PSScriptRoot 'fnirsi-watch.json' }
$ProgressPreference = 'SilentlyContinue'
$Model = 'FNAC-28'
$ModelPattern = 'FNAC-?28'   # FNIRSI also writes FNAC28
$UserAgent = 'Mozilla/5.0 (compatible; fnac28-archive-watcher)'
# From PowerShell 7.4, -TimeoutSec only covers connecting. Without this, a
# download that stalls halfway hangs forever instead of being retried.
$StallTimeout = @{}
if ((Get-Command Invoke-WebRequest).Parameters.ContainsKey('OperationTimeoutSeconds')) { $StallTimeout.OperationTimeoutSeconds = 30 }

# Keep this file ASCII: Windows PowerShell 5.1 reads BOM-less UTF-8 as ANSI.
# Chinese page text is matched with regex \u escapes instead.
$CnDownloadButton = '\u70b9\u51fb\u4e0b\u8f7d'   # "click to download"
$CnVersionLabel = '^\u7248\u672c'                 # "version"
$IconWarning = [char]::ConvertFromUtf32(0x26A0) + [char]0xFE0F
$IconNew = [char]::ConvertFromUtf32(0x1F195)

function Get-Url([string]$Url) {
    # Returns the body as UTF-8 text, or $null on a 404. Retries other failures,
    # because fnirsi.cn resets connections now and then.
    $delay = 5
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        try {
            $r = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 60 -UserAgent $UserAgent @StallTimeout
            return [System.Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray())
        } catch {
            $status = $null
            if ($_.Exception.Response) { $status = [int]$_.Exception.Response.StatusCode }
            if ($status -eq 404) { return $null }
            if ($attempt -eq 5) { throw "Couldn't fetch $Url after 5 attempts: $($_.Exception.Message)" }
            Write-Verbose "Attempt $attempt for $Url failed: $($_.Exception.Message). Retrying in $delay s."
            Start-Sleep -Seconds $delay
            $delay *= 2
        }
    }
}

function Get-Version([string]$Text) {
    if ($Text -match '[Vv]\s*(\d+(?:\.\d+)+)') { return $Matches[1] }
    return ''
}

function Get-CleanUrl([string]$Url) {
    # Shopify adds ?v=<timestamp> that changes without the file changing.
    return ($Url -split '\?')[0]
}

function ConvertTo-PlainText([string]$Html) {
    $t = $Html -replace '(?s)<script.*?</script>', ' ' -replace '<[^>]+>', "`n"
    $t = [System.Net.WebUtility]::HtmlDecode($t)
    return @($t -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

function Find-ModelEntry($Node) {
    if ($null -eq $Node) { return $null }
    if ($Node -is [System.Array]) {
        foreach ($item in $Node) { $hit = Find-ModelEntry $item; if ($hit) { return $hit } }
        return $null
    }
    if ($Node -is [System.Management.Automation.PSCustomObject]) {
        if ($Node.PSObject.Properties['model'] -and $Node.model -match "^$ModelPattern$") { return $Node }
        foreach ($p in $Node.PSObject.Properties) { $hit = Find-ModelEntry $p.Value; if ($hit) { return $hit } }
    }
    return $null
}

function Get-GlobalListings {
    $json = Get-Url $ApiUrl
    if (-not $json) { throw "fnirsi.com feed returned nothing ($ApiUrl)" }
    $entry = Find-ModelEntry ($json | ConvertFrom-Json)
    if (-not $entry) { throw "fnirsi.com feed has no $Model entry. The feed format may have changed." }

    $out = @()
    foreach ($kind in 'firmwares', 'manuals', 'updateTool', 'updateTutorial') {
        if (-not $entry.PSObject.Properties[$kind]) { continue }
        foreach ($f in @($entry.$kind)) {
            if (-not $f.url) { continue }
            $out += [pscustomobject]@{
                Source  = 'fnirsi.com'
                Kind    = $kind
                Name    = [string]$f.name
                Version = Get-Version ([string]$f.name)
                Url     = Get-CleanUrl ([string]$f.url)
            }
        }
    }
    if (-not ($out | Where-Object Kind -eq 'firmwares')) {
        throw "fnirsi.com feed lists no $Model firmware. The feed format may have changed."
    }
    return $out
}

function Get-ChinaListings {
    $out = @()
    $seen = @{}
    for ($page = 1; $page -le $MaxCnPages; $page++) {
        $url = if ($page -eq 1) { "$CnBaseUrl/firmware.html" } else { "$CnBaseUrl/firmware/p/$page.html" }
        $html = Get-Url $url
        if (-not $html) { break }

        $blocks = @([regex]::Split($html, '<[a-z]+[^>]*class="public_details_item_li[^"]*"[^>]*>') | Select-Object -Skip 1)
        if ($blocks.Count -eq 0) { break }

        $newOnPage = 0
        foreach ($block in $blocks) {
            if ($block -notmatch 'href="([^"]*/uploads/[^"]+)"') { continue }
            $link = $Matches[1]
            if ($link -notmatch '^https?://') { $link = $CnBaseUrl + '/' + $link.TrimStart('/') }
            $link = Get-CleanUrl $link
            if ($seen.ContainsKey($link)) { continue }
            $seen[$link] = $true
            $newOnPage++

            # Only the header matters: title, models, date, version. Stop at the
            # download button so changelog text can't cause false matches.
            $lines = ConvertTo-PlainText (($block -split $CnDownloadButton)[0])
            if ($lines.Count -eq 0) { continue }
            $header = $lines -join ' '
            if ($header -notmatch $ModelPattern) { continue }

            $versionLine = $lines | Where-Object { $_ -match $CnVersionLabel } | Select-Object -First 1
            $out += [pscustomobject]@{
                Source  = 'fnirsi.cn'
                Kind    = 'firmware list'
                Name    = $lines[0]
                Version = Get-Version ([string]$versionLine)
                Url     = $link
            }
        }
        if ($newOnPage -eq 0) { break }
    }
    if ($out.Count -eq 0) {
        throw "fnirsi.cn firmware list has no $Model entries. The page layout may have changed."
    }
    return $out
}

function Get-Key($Item) { return "$($Item.Source)|$($Item.Url)" }

function Format-Item($Item) {
    $v = if ($Item.Version) { " (v$($Item.Version))" } else { '' }
    return "**$($Item.Name)**$v on $($Item.Source): $($Item.Url)"
}

# --- Gather -----------------------------------------------------------------

$errors = @()
$current = @()
foreach ($source in 'Get-GlobalListings', 'Get-ChinaListings') {
    try { $current += & $source } catch { $errors += $_.Exception.Message }
}

if ($errors.Count -gt 0) {
    $report = "## $IconWarning FNIRSI watcher couldn't read a source`n`n" + (($errors | ForEach-Object { "- $_" }) -join "`n") +
        "`n`nThe watcher can't see new releases until this is fixed. Check whether the site is down or its layout changed.`n"
    Write-Output $report
    if ($ReportPath) { [System.IO.File]::WriteAllText($ReportPath, $report, (New-Object System.Text.UTF8Encoding($false))) }
    exit 1
}

$current = @($current | Sort-Object Source, Kind, Url)

if ($Update) {
    $json = ConvertTo-Json -InputObject @($current) -Depth 3
    [System.IO.File]::WriteAllText($SnapshotPath, ($json -replace "`r`n", "`n") + "`n", (New-Object System.Text.UTF8Encoding($false)))
    Write-Output "Saved $($current.Count) $Model listings to $SnapshotPath."
    exit 0
}

# --- Compare ----------------------------------------------------------------

$known = @{}
if (Test-Path -LiteralPath $SnapshotPath) {
    # Assign first: Windows PowerShell 5.1 emits a JSON array as one object.
    $snapshot = [System.IO.File]::ReadAllText($SnapshotPath) | ConvertFrom-Json
    foreach ($item in $snapshot) { $known[(Get-Key $item)] = $item }
}
$now = @{}
foreach ($item in $current) { $now[(Get-Key $item)] = $item }

$added = @($current | Where-Object { -not $known.ContainsKey((Get-Key $_)) })
$removed = @($known.Values | Where-Object { -not $now.ContainsKey((Get-Key $_)) } | Sort-Object Source, Kind, Url)
$changed = @($current | Where-Object {
    $old = $known[(Get-Key $_)]
    $old -and ($old.Name -ne $_.Name -or $old.Version -ne $_.Version)
})

if (($added.Count + $removed.Count + $changed.Count) -eq 0) {
    Write-Output "No changes. FNIRSI lists the same $($current.Count) $Model downloads as the snapshot."
    exit 0
}

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("## $IconNew FNIRSI $Model listings changed")
[void]$sb.AppendLine()
if ($added.Count) {
    [void]$sb.AppendLine('### New')
    foreach ($i in $added) { [void]$sb.AppendLine("- $(Format-Item $i)") }
    [void]$sb.AppendLine()
}
if ($changed.Count) {
    [void]$sb.AppendLine('### Changed')
    foreach ($i in $changed) {
        $old = $known[(Get-Key $i)]
        [void]$sb.AppendLine("- $(Format-Item $i)  _(was: $($old.Name), v$($old.Version))_")
    }
    [void]$sb.AppendLine()
}
if ($removed.Count) {
    [void]$sb.AppendLine('### No longer listed')
    foreach ($i in $removed) { [void]$sb.AppendLine("- $(Format-Item $i)") }
    [void]$sb.AppendLine()
}
[void]$sb.AppendLine('### To update the archive by hand')
[void]$sb.AppendLine('1. Download the new files and add them in the usual layout.')
[void]$sb.AppendLine('2. Run `./tools/Update-Checksums.ps1` and update the README tables.')
[void]$sb.AppendLine('3. Run `./tools/Watch-Fnirsi.ps1 -Update` to accept the new listings, and commit everything together.')

$report = $sb.ToString()
Write-Output $report
if ($ReportPath) { [System.IO.File]::WriteAllText($ReportPath, $report, (New-Object System.Text.UTF8Encoding($false))) }
if ($ChangesPath) {
    # The Id names this exact set of changes, so a rerun can tell it's the same one.
    $parts = @($added + $changed | ForEach-Object { "+$(Get-Key $_)|$($_.Name)|$($_.Version)" }) +
        @($removed | ForEach-Object { "-$(Get-Key $_)" })
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $hash = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes(($parts -join "`n")))
    $changes = [pscustomobject]@{
        Id      = -join ($hash[0..4] | ForEach-Object { $_.ToString('x2') })
        Added   = $added
        Changed = $changed
        Removed = $removed
        Current = $current
    }
    [System.IO.File]::WriteAllText($ChangesPath, (ConvertTo-Json -InputObject $changes -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
}
exit 10
