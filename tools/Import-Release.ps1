<#
.SYNOPSIS
    Adds the new FNAC-28 downloads that Watch-Fnirsi.ps1 found to this archive.

.DESCRIPTION
    Reads the JSON written by Watch-Fnirsi.ps1 -ChangesPath, downloads each new
    or changed listing and looks inside the zip to see what it is:

      Firmware   becomes FNAC-28-firmware-vX.YY/ with the .ufn and its changelog.
      UsbMeter   is saved unchanged as UsbMeter-software-vX.Y.Z.zip. A plain
                 .exe is put in a zip first, or compared with the one in that
                 version's zip if the archive has it.

    It then updates the README tables and download cards, SHA256SUMS and the snapshot
    in tools/fnirsi-watch.json, and writes a pull request description.

    It never overwrites a file that's already in the archive. If FNIRSI lists a
    version the archive already has, the bytes are compared and the result is
    reported. Anything it can't place (manuals, .rar files, a version it can't
    read, different bytes for a known version) is left out of the snapshot, so
    the watcher keeps reporting it until someone deals with it. An import that
    fails halfway is undone.

    Nothing that's downloaded is ever run.

    Works in Windows PowerShell 5.1 and PowerShell 7 on any OS.

.PARAMETER ChangesPath
    The JSON file from Watch-Fnirsi.ps1 -ChangesPath.

.PARAMETER OutDir
    Folder for the results: body.md (pull request description) and result.json
    (Title, Draft, Ready, Leftover).

.EXAMPLE
    ./tools/Watch-Fnirsi.ps1 -ChangesPath changes.json
    ./tools/Import-Release.ps1 -ChangesPath changes.json -OutDir out
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$ChangesPath,
    [Parameter(Mandatory = $true)][string]$OutDir,
    [string]$SnapshotPath,
    [string[]]$AllowedHosts = @('www.fnirsi.cn', 'cdn.shopify.com', 'drive.google.com')
)

$ErrorActionPreference = 'Stop'
# Not a parameter default: Windows PowerShell 5.1 leaves $PSScriptRoot empty there with -File.
if (-not $SnapshotPath) { $SnapshotPath = Join-Path $PSScriptRoot 'fnirsi-watch.json' }
$ProgressPreference = 'SilentlyContinue'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$root = Split-Path -Parent $PSScriptRoot
$readmePath = Join-Path $root 'README.md'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$invariant = [System.Globalization.CultureInfo]::InvariantCulture
$UserAgent = 'Mozilla/5.0 (compatible; fnac28-archive-watcher)'
# From PowerShell 7.4, -TimeoutSec only covers connecting. Without this, a
# download that stalls halfway hangs forever instead of being retried.
$StallTimeout = @{}
if ((Get-Command Invoke-WebRequest).Parameters.ContainsKey('OperationTimeoutSeconds')) { $StallTimeout.OperationTimeoutSeconds = 30 }

$MaxFileBytes = 95MB   # GitHub refuses files over 100 MB.
# Keep this file ASCII: Windows PowerShell 5.1 reads BOM-less UTF-8 as ANSI.
$CnChangelogName = -join [char[]](0x66F4, 0x65B0, 0x65E5, 0x5FD7) + '.txt'   # "changelog"
$NbHyphen = [string][char]0x2011                                             # README dates use it
$LatestBadge = ' ![latest](https://img.shields.io/badge/latest-2ea44f?style=flat-square)'

# --- Download and read archives ----------------------------------------------

function Save-Url([string]$Url, [string]$Path) {
    $uri = [uri]$Url
    if ($AllowedHosts -notcontains $uri.Host) { throw "it's on $($uri.Host), which isn't a known FNIRSI download host" }
    if ($uri.Host -eq 'drive.google.com') {
        $m = [regex]::Match($Url, '/file/d/([\w-]+)')
        if (-not $m.Success) { throw 'the Google Drive link has no file id' }
        $Url = "https://drive.usercontent.google.com/download?id=$($m.Groups[1].Value)&export=download&confirm=t"
    }
    $delay = 5
    for ($attempt = 1; ; $attempt++) {
        try {
            Invoke-WebRequest -Uri $Url -OutFile $Path -UseBasicParsing -TimeoutSec 60 -UserAgent $UserAgent @StallTimeout
            return
        } catch {
            if ($attempt -eq 5) { throw "the download failed 5 times ($($_.Exception.Message))" }
            Start-Sleep -Seconds $delay
            $delay *= 2
        }
    }
}

function Read-Entry($Entry, [int]$MaxBytes) {
    # Reads one zip entry into memory, whatever size the zip claims it is.
    $in = $Entry.Open()
    $out = New-Object System.IO.MemoryStream
    try {
        $buffer = New-Object byte[] 81920
        while (($n = $in.Read($buffer, 0, $buffer.Length)) -gt 0) {
            $out.Write($buffer, 0, $n)
            if ($out.Length -gt $MaxBytes) { throw "$($Entry.Name) is larger than $MaxBytes bytes" }
        }
        return , $out.ToArray()
    } finally { $in.Dispose(); $out.Dispose() }
}

function ConvertFrom-TextBytes([byte[]]$Bytes) {
    # FNIRSI's text files are UTF-8 or, in older archives, GBK.
    try { $text = (New-Object System.Text.UTF8Encoding($false, $true)).GetString($Bytes) }
    catch {
        try { $text = [System.Text.Encoding]::GetEncoding('gb18030').GetString($Bytes) }
        catch { $text = [System.Text.Encoding]::UTF8.GetString($Bytes) }
    }
    return $text.TrimStart([char]0xFEFF)
}

function Get-Sha256([byte[]]$Bytes) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { return -join ($sha.ComputeHash($Bytes) | ForEach-Object { $_.ToString('x2') }) } finally { $sha.Dispose() }
}

function Get-DateFromText([string]$Text) {
    # "20260316", "2026-12-04", or the same with Chinese year/month/day characters.
    $m = [regex]::Match($Text, '(?<!\d)(20\d\d)(\d\d)(\d\d)(?!\d)')
    if (-not $m.Success) { $m = [regex]::Match($Text, '(20\d\d)\D{1,2}(\d{1,2})\D{1,2}(\d{1,2})(?!\d)') }
    if (-not $m.Success) { return $null }
    try { return New-Object datetime ([int]$m.Groups[1].Value), ([int]$m.Groups[2].Value), ([int]$m.Groups[3].Value) }
    catch { return $null }
}

function Get-ChangelogEntry([string]$Text, [string]$Version) {
    # Finds one version's block in an English or Chinese FNIRSI changelog.
    # Digits only: FNIRSI once wrote the FNB58's V1.03 as V1.0.3.
    $key = $Version -replace '\D', ''
    $header = '^[\s*]*V(\d+(?:\.\d+)+)(?!\d)(.*)$'
    $items = @(); $date = $null; $inside = $false
    foreach ($line in ($Text -split "`r?`n")) {
        $m = [regex]::Match($line, $header, 'IgnoreCase')
        if ($m.Success) {
            if ($inside) { break }
            if (($m.Groups[1].Value -replace '\D', '') -eq $key) { $inside = $true; $date = Get-DateFromText $m.Groups[2].Value }
            continue
        }
        if (-not $inside) { continue }
        $item = [regex]::Match($line, '^[\s*]*\d+\s*[-.\u3001\uFF0E]\s*(.+?)\s*$')
        if ($item.Success) { $items += $item.Groups[1].Value }
    }
    if ($items.Count -eq 0 -and -not $date) { return $null }
    return [pscustomobject]@{ Date = $date; Items = $items }
}

function ConvertTo-SafeText([string]$Text) {
    # Text from FNIRSI goes into Markdown: drop anything with a meaning there.
    return (($Text -replace '[|<>`\[\]\\@\x00-\x1f]', ' ') -replace '\s+', ' ').Trim()
}

function Format-Date($Date) {
    if ($Date) { return $Date.ToString('yyyy-MM-dd', $invariant) }
    return 'unknown'
}

# --- README ------------------------------------------------------------------

function Edit-Readme([string]$What, [string]$Pattern, [scriptblock]$Replacement) {
    # Replaces the one match of Pattern. If the README was reworded and it isn't
    # there, that goes on the reviewer's list instead of failing silently.
    $found = [regex]::Matches($script:readme, $Pattern, 'Multiline')
    if ($found.Count -ne 1) {
        $script:todo += "Update the README's $What by hand. The script couldn't find it."
        $script:draft = $true
        return
    }
    $m = $found[0]
    $new = & $Replacement $m
    $script:readme = $script:readme.Substring(0, $m.Index) + $new + $script:readme.Substring($m.Index + $m.Length)
}

function Add-TableRow([string]$What, [string]$RowPattern, [string]$Version, [string]$Row) {
    # Inserts a row into a table that's sorted newest first. Group 1 of
    # RowPattern is the row's version.
    $rows = [regex]::Matches($script:readme, $RowPattern, 'Multiline')
    if ($rows.Count -eq 0) {
        $script:todo += "Add this row to the README's $What table by hand: ``$Row``"
        $script:draft = $true
        return
    }
    $at = $rows[$rows.Count - 1].Index + $rows[$rows.Count - 1].Length + 1
    foreach ($r in $rows) {
        if ([version]$r.Groups[1].Value -lt [version]$Version) { $at = $r.Index; break }
    }
    $script:readme = $script:readme.Insert([Math]::Min($at, $script:readme.Length), "$Row`n")
}

function Get-FirmwareVersions {
    return @(Get-ChildItem -LiteralPath $root -Directory |
        ForEach-Object { if ($_.Name -match '^FNAC-28-firmware-v(\d+\.\d+)$') { $Matches[1] } } |
        Sort-Object { [version]$_ } -Descending)
}

function Get-SoftwareVersions {
    return @(Get-ChildItem -LiteralPath $root -File |
        ForEach-Object { if ($_.Name -match '^UsbMeter-software-v(\d+\.\d+\.\d+)\.zip$') { $Matches[1] } } |
        Sort-Object { [version]$_ } -Descending)
}

# --- Import one download -----------------------------------------------------

function Import-Firmware($Item, $Ufn, $Texts) {
    # Fnac28V0.94.ufn on fnirsi.cn, APP_FNAC28_V0.94_20260316.ufn on fnirsi.com.
    $m = [regex]::Match($Ufn.Name, 'V(\d+\.\d+)(?:_\d{8})?\.ufn$', 'IgnoreCase')
    $version = if ($m.Success) { $m.Groups[1].Value } else { $Item.Version }
    if ($version -notmatch '^\d+\.\d+$') { throw "the firmware version can't be read from '$($Ufn.Name)'" }
    if ($Item.Version -and [version]$Item.Version -ne [version]$version) {
        throw "FNIRSI lists it as v$($Item.Version), but the file inside is $($Ufn.Name)"
    }

    $bytes = Read-Entry $Ufn 16MB
    if ($bytes.Length -lt 50KB) { throw "$($Ufn.Name) is only $($bytes.Length) bytes, too small to be firmware" }
    $folderName = "FNAC-28-firmware-v$version"
    $folder = Join-Path $root $folderName
    $ufnName = "Fnac28V$version.ufn"

    $english = @($Texts | Where-Object { $_.Name -match '^readme.*\.txt$' })[0]
    $chinese = @($Texts | Where-Object { $_.Name -match '[^\x00-\x7F]' })[0]

    if (Test-Path -LiteralPath $folder) {
        $have = Join-Path $folder $ufnName
        if (-not (Test-Path -LiteralPath $have) -or (Get-Sha256 ([System.IO.File]::ReadAllBytes($have))) -ne (Get-Sha256 $bytes)) {
            throw "it's firmware v$version, which the archive already has, but the bytes are different"
        }
        $script:done += "Firmware v$version is now listed on $($Item.Source) too. Its ``.ufn`` is byte-identical to the one in the archive."
        if ($script:added -notcontains "firmware v$version") {
            $script:todo += "Check the README notes about where v$version can be downloaded. It's now on $($Item.Source)."
            if ($english) { $script:todo += "This download has an English ``Readme.txt``. If the archive's copy in ``$folderName`` is a translation, consider replacing it with FNIRSI's own." }
        }
        return
    }

    $previous = @(Get-FirmwareVersions)
    $isNewest = $previous.Count -eq 0 -or [version]$version -gt [version]$previous[0]

    $script:created += $folder   # noted first, so a failed import can be undone
    [void](New-Item -ItemType Directory -Path $folder)
    [System.IO.File]::WriteAllBytes((Join-Path $folder $ufnName), $bytes)
    $log = $null
    if ($english) {
        $raw = Read-Entry $english 1MB
        [System.IO.File]::WriteAllBytes((Join-Path $folder 'Readme.txt'), $raw)
        $log = ConvertFrom-TextBytes $raw
    } elseif ($chinese) {
        $raw = Read-Entry $chinese 1MB
        [System.IO.File]::WriteAllBytes((Join-Path $folder $CnChangelogName), $raw)
        $log = ConvertFrom-TextBytes $raw
    }
    $entry = if ($log) { Get-ChangelogEntry $log $version } else { $null }
    $date = if ($entry) { $entry.Date } else { $null }
    $items = @(if ($entry) { $entry.Items | ForEach-Object { ConvertTo-SafeText $_ } })

    if ($english -and $items.Count) {
        $summary = ($items | ForEach-Object { $_.TrimEnd('.') }) -join '; '
        $script:todo += "Shorten the v$version row in the firmware table if it reads long. It's FNIRSI's own wording."
    } else {
        $summary = 'TODO: summarize the changelog'
        $script:draft = $true
        if ($english) {
            $script:todo += "The script found no v$version entry in ``Readme.txt``. Write the README's *What changed* text by hand."
        } elseif ($chinese) {
            $script:todo += "Add an English translation of ``$CnChangelogName`` as ``$folderName/Readme.txt``. The release notes come from it, in the form ``* V$version  $(Format-Date $date)`` followed by ``* 1- ...`` lines."
            $script:todo += "Replace the TODO in the v$version row of the firmware table."
        } else {
            $script:todo += "The download has no changelog. Write the README's *What changed* text by hand."
        }
    }
    if (-not $date) { $script:todo += "Fill in the v$version release date in the README."; $script:draft = $true }

    # README
    $shownDate = if ($date) { (Format-Date $date) -replace '-', $NbHyphen } else { 'TODO' }
    $badge = if ($isNewest) { $LatestBadge } else { '' }
    $rowPattern = '^\| \[\*\*v(\d+\.\d+)\*\*\]\(FNAC-28-firmware-v.*$'
    if ($isNewest) {
        $script:readme = [regex]::Replace($script:readme, $rowPattern, { param($m) $m.Value.Replace($LatestBadge, '') }, 'Multiline')
    }
    Add-TableRow 'firmware' $rowPattern $version "| [**v$version**]($folderName)$badge | $shownDate | $summary |"
    if ($isNewest) {
        $when = if ($date) { "latest $([char]0x00B7) " + $date.ToString('MMMM yyyy', $invariant) } else { 'latest' }
        Edit-Readme 'firmware download card' '<b>Firmware v[\d.]+</b><br><sub>latest[^<]*</sub><br><br><a href="[^"]+"><code>[^<]+</code></a>' {
            "<b>Firmware v$version</b><br><sub>$when</sub><br><br><a href=`"$folderName/$ufnName`"><code>$ufnName</code></a>" }
        Edit-Readme 'FAQ on which firmware to install' '^The latest, v\d+\.\d+\.' { "The latest, v$version." }
        Edit-Readme 'PowerShell hash example' '^Get-FileHash \.\\Fnac28V[\d.]+\.ufn' { "Get-FileHash .\$ufnName" }
        Edit-Readme 'sha256sum example' '^sha256sum Fnac28V[\d.]+\.ufn' { "sha256sum $ufnName" }
    }
    $script:todo += "Rewrite the note under the README's firmware table. It says which versions FNIRSI offers and what its files are called."

    $script:added += "firmware v$version"
    $script:done += "**Firmware v$version** from $($Item.Source), release date $(Format-Date $date): <$($Item.Url)>"
    if ($items.Count) {
        $script:notes += "### FNIRSI's v$version changelog`n`n``````text`n" + (($items | ForEach-Object { "- $_" }) -join "`n") + "`n``````"
    }
}

function Get-UsbMeterVersion([string]$Name) {
    $m = [regex]::Match($Name, 'UsbMeter[ _-]*V?(\d+)[._](\d+)[._](\d+)', 'IgnoreCase')
    if ($m.Success) { return "$($m.Groups[1].Value).$($m.Groups[2].Value).$($m.Groups[3].Value)" }
}

function Add-KnownSoftware($Item, [string]$Version, [string]$SameAs) {
    $script:done += "UsbMeter v$Version is now listed on $($Item.Source) too, byte-identical to $SameAs in the archive."
    if ($script:added -notcontains "UsbMeter v$Version") {
        $script:todo += "Check the README notes about where UsbMeter v$Version can be downloaded. It's now on $($Item.Source)."
    }
}

function Import-Software($Item, $Exe, $Entries, $Texts, [string]$ZipPath) {
    $version = $null
    foreach ($e in $Entries) {
        $version = Get-UsbMeterVersion $e.FullName
        if ($version) { break }
    }
    if (-not $version) { throw "the UsbMeter version can't be read from the file names inside" }

    $name = "UsbMeter-software-v$version.zip"
    $target = Join-Path $root $name
    if (Test-Path -LiteralPath $target) {
        if ((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $ZipPath -Algorithm SHA256).Hash) {
            throw "it's UsbMeter v$version, which the archive already has, but the zip is different. Compare the .exe files inside: this archive may have made its zip from a plain .exe"
        }
        Add-KnownSoftware $Item $version 'the zip'
        return
    }

    $script:created += $target   # noted first, so a failed import can be undone
    Copy-Item -LiteralPath $ZipPath -Destination $target
    $log = @($Texts | Where-Object { $_.Name -match '[^\x00-\x7F]|^readme' })[0]
    $logText = if ($log) { ConvertFrom-TextBytes (Read-Entry $log 1MB) } else { '' }
    $entry = Get-ChangelogEntry $logText $version
    $built = if ($entry -and $entry.Date) { $entry.Date } else { $Exe.LastWriteTime.DateTime }
    Add-SoftwareText $Item $version $built "saved unchanged as ``$name``"
    $lines = @($logText -split "`r?`n" | ForEach-Object { ConvertTo-SafeText $_ } | Where-Object { $_ } | Select-Object -First 40)
    if ($lines.Count) { $script:notes += "### FNIRSI's UsbMeter v$version changelog`n`n``````text`n" + ($lines -join "`n") + "`n``````" }
}

function Add-SoftwareText($Item, [string]$Version, $Built, [string]$HowSaved) {
    # Describes a UsbMeter zip that was just added, in the README and the pull request.
    $name = "UsbMeter-software-v$Version.zip"
    $previous = @(Get-SoftwareVersions | Where-Object { $_ -ne $Version })
    $isNewest = $previous.Count -eq 0 -or [version]$Version -gt [version]$previous[0]
    $badge = if ($isNewest) { $LatestBadge } else { '' }
    $rowPattern = '^\| (?:\*\*)?v(\d+\.\d+\.\d+)(?:\*\*)?.*\]\(UsbMeter-software-v.*$'
    if ($isNewest) {
        $script:readme = [regex]::Replace($script:readme, $rowPattern, { param($m) $m.Value.Replace($LatestBadge, '') }, 'Multiline')
    }
    $shownDate = if ($Built) { (Format-Date $Built) -replace '-', $NbHyphen } else { 'TODO' }
    Add-TableRow 'PC software' $rowPattern $version "| **v$version**$badge | $shownDate | [``$name``]($name) | TODO: describe this version |"
    if ($isNewest) {
        Edit-Readme 'UsbMeter download card' '<b>UsbMeter v[\d.]+</b>(<br><sub>[^<]*</sub><br><br>)<a href="[^"]+"><code>[^<]+</code></a>' {
            param($m) "<b>UsbMeter v$version</b>$($m.Groups[1].Value)<a href=`"$name`"><code>$name</code></a>" }
    }

    $script:draft = $true
    $script:todo += "Replace the TODO in the v$version row of the PC software table, and check its date."
    $script:todo += "Check that UsbMeter v$version really supports the FNAC-28, then rewrite the README's warning to stay on an older version and check the upgrade guide's steps."
    $script:added += "UsbMeter v$version"
    $script:done += "**UsbMeter v$version** from $($Item.Source), ${HowSaved}: <$($Item.Url)>"
}

function Import-SoftwareExe($Item, [string]$ExePath) {
    # FNIRSI sometimes lists the bare .exe. The archive keeps zips, so a new one
    # is put in a zip, and a version it has is compared with the one in there.
    $version = Get-UsbMeterVersion $Item.Name
    if (-not $version) { throw "the UsbMeter version can't be read from its name" }
    $target = Join-Path $root "UsbMeter-software-v$version.zip"
    if (-not (Test-Path -LiteralPath $target)) {
        # Google Drive can answer with a web page instead of the file.
        $stream = [System.IO.File]::OpenRead($ExePath)
        try { $isProgram = $stream.ReadByte() -eq 0x4D -and $stream.ReadByte() -eq 0x5A } finally { $stream.Dispose() }
        if (-not $isProgram) { throw "it's named .exe, but it isn't a Windows program" }
        if ($Item.Name -notmatch '^[A-Za-z0-9 _.()-]+\.exe\z') { throw 'its file name has characters that are not safe in a zip' }

        $script:created += $target   # noted first, so a failed import can be undone
        $zip = [System.IO.Compression.ZipFile]::Open($target, 'Create')
        try {
            $entry = $zip.CreateEntry($Item.Name, 'Optimal')
            # FNIRSI's date isn't known. A fixed one gives the same zip every time.
            $entry.LastWriteTime = New-Object DateTimeOffset 1980, 1, 1, 0, 0, 0, ([TimeSpan]::Zero)
            $in = [System.IO.File]::OpenRead($ExePath)
            $out = $entry.Open()
            try { $in.CopyTo($out) } finally { $out.Dispose(); $in.Dispose() }
        } finally { $zip.Dispose() }
        Add-SoftwareText $Item $version $null "a plain ``.exe``, saved unchanged inside ``UsbMeter-software-v$version.zip``"
        $script:todo += "Say in the README that this archive made the v$version zip. FNIRSI offers a plain ``.exe``, without a changelog."
        return
    }
    $zip = [System.IO.Compression.ZipFile]::OpenRead($target)
    try {
        $known = @($zip.Entries | Where-Object { $_.Name -match '\.exe$' } | ForEach-Object { Get-Sha256 (Read-Entry $_ $MaxFileBytes) })
    } finally { $zip.Dispose() }
    if ($known -notcontains (Get-Sha256 ([System.IO.File]::ReadAllBytes($ExePath)))) {
        throw "it's UsbMeter v$version, which the archive already has, but the .exe is different"
    }
    Add-KnownSoftware $Item $version 'the .exe in the zip'
}

function Import-Item($Item, [string]$WorkDir) {
    if ($Item.Kind -notin 'firmwares', 'firmware list', 'updateTool') { throw "$($Item.Kind) are added by hand" }
    $file = Join-Path $WorkDir ([guid]::NewGuid().ToString('N') + '.zip')
    Save-Url $Item.Url $file
    if ((Get-Item -LiteralPath $file).Length -gt $MaxFileBytes) { throw "it's too big for GitHub's 100 MB file limit" }
    if ($Item.Name -match 'UsbMeter.*\.exe$') { Import-SoftwareExe $Item $file; return }

    try { $zip = [System.IO.Compression.ZipFile]::OpenRead($file) } catch { throw "it isn't a zip file" }
    try {
        $entries = @($zip.Entries | Where-Object { $_.Name })
        $ufn = @($entries | Where-Object { $_.Name -match '\.ufn$' })
        $exe = @($entries | Where-Object { $_.Name -match 'UsbMeter.*\.exe$' })
        # fnirsi.cn's v0.94 zip has an empty changelog. Treat that as none.
        $texts = @($entries | Where-Object { $_.Name -match '\.txt$' -and $_.Length -gt 0 })
        if ($ufn.Count -eq 1 -and $ufn[0].Name -match 'FNAC-?28') { Import-Firmware $Item $ufn[0] $texts }
        elseif ($ufn.Count -eq 0 -and $exe.Count -ge 1) { Import-Software $Item $exe[0] $entries $texts $file }
        else { throw "it doesn't look like FNAC-28 firmware or UsbMeter ($($ufn.Count) .ufn files, $($exe.Count) UsbMeter .exe files)" }
    } finally { $zip.Dispose() }
}

# --- Main --------------------------------------------------------------------

$changes = [System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $ChangesPath).Path) | ConvertFrom-Json
$script:readme = [System.IO.File]::ReadAllText($readmePath).Replace("`r`n", "`n")
$script:added = @(); $script:done = @(); $script:todo = @(); $script:notes = @(); $script:draft = $false
$leftover = @()
$skipped = @{}

function Get-Key($Item) { return "$($Item.Source)|$($Item.Url)" }

$work = Join-Path ([System.IO.Path]::GetTempPath()) ('fnirsi-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $work)
try {
    # fnirsi.com first: when both sites have a version, its zip has the English
    # changelog. Then oldest first. A plain .exe goes last, so it's compared with
    # a zip of the same version that was added in this run.
    $queue = @(@($changes.Added) + @($changes.Changed) | Where-Object { $_ } |
        Sort-Object @{ Expression = { $_.Name -match '\.exe$' } }, @{ Expression = { $_.Source }; Descending = $true }, @{ Expression = { if ($_.Version) { [version]$_.Version } else { [version]'0.0' } } })
    foreach ($item in $queue) {
        $label = "$(ConvertTo-SafeText $item.Name) on $($item.Source)"
        $script:created = @()
        $before = @{
            readme = $script:readme; added = $script:added; done = $script:done
            todo = $script:todo; notes = $script:notes; draft = $script:draft
        }
        try {
            Import-Item $item $work
            Write-Host "Handled $label." -ForegroundColor Green
        } catch {
            Write-Host "Left $label for a person: $($_.Exception.Message)" -ForegroundColor Yellow
            $leftover += "**$label**: $(ConvertTo-SafeText $_.Exception.Message). <$($item.Url)>"
            $skipped[(Get-Key $item)] = $true
            # All or nothing: take back the files and text of a half-done import,
            # or they'd be committed with the downloads that worked. Only paths
            # this import created are listed. If one can't be removed, stop.
            foreach ($path in $script:created) {
                if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force }
            }
            foreach ($name in $before.Keys) { Set-Variable -Name $name -Scope Script -Value $before[$name] }
        }
    }
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

foreach ($item in @($changes.Removed) | Where-Object { $_ }) {
    $name = ConvertTo-SafeText $item.Name
    if ($item.Version -and (Test-Path -LiteralPath (Join-Path $root "FNAC-28-firmware-v$($item.Version)"))) {
        $script:done += "No longer listed on $($item.Source): $name. The archive keeps its copy."
    } else {
        # Manuals and UsbMeter can't be matched to a file by what FNIRSI calls them.
        $script:done += "No longer listed on $($item.Source): $name."
        $script:todo += "Check that the archive has a copy of $name. If it doesn't, save it now: the old link may still work for a while. <$($item.Url)>"
    }
    $script:todo += "Check whether the README says $name is still offered by FNIRSI."
}

$ready = $script:done.Count -gt 0
if ($ready) {
    [System.IO.File]::WriteAllText($readmePath, $script:readme, $utf8NoBom)
    & (Join-Path $PSScriptRoot 'Update-Checksums.ps1')

    # Accept what was handled. Anything left over keeps its old snapshot entry,
    # or none, so the watcher reports it again.
    $old = @{}
    if (Test-Path -LiteralPath $SnapshotPath) {
        $snapshot = [System.IO.File]::ReadAllText($SnapshotPath) | ConvertFrom-Json
        foreach ($item in $snapshot) { $old[(Get-Key $item)] = $item }
    }
    $accepted = @(foreach ($item in $changes.Current) {
        $key = Get-Key $item
        if (-not $skipped.ContainsKey($key)) { $item } elseif ($old.ContainsKey($key)) { $old[$key] }
    })
    $json = ConvertTo-Json -InputObject $accepted -Depth 3
    [System.IO.File]::WriteAllText($SnapshotPath, ($json -replace "`r`n", "`n") + "`n", $utf8NoBom)
}

$title = if ($script:added.Count) { 'Add ' + ($script:added -join ' and ') } else { 'Record changed FNIRSI listings' }
$body = @("The Watch FNIRSI workflow found these on FNIRSI's sites and prepared this pull request.")
$body += "## What's here`n`n" + (($script:done | ForEach-Object { "- $_" }) -join "`n")
if ($script:todo.Count) {
    $body += "## Before merging`n`n" + ((@($script:todo | Select-Object -Unique) | ForEach-Object { "- [ ] $_" }) -join "`n")
}
if ($leftover.Count) {
    $body += "## Not included`n`nThe script couldn't add these, so the watcher keeps reporting them:`n`n" + (($leftover | ForEach-Object { "- $_" }) -join "`n")
}
$body += $script:notes

[void](New-Item -ItemType Directory -Path $OutDir -Force)
$OutDir = (Resolve-Path -LiteralPath $OutDir).Path
[System.IO.File]::WriteAllText((Join-Path $OutDir 'body.md'), ($body -join "`n`n") + "`n", $utf8NoBom)
$result = [pscustomobject]@{ Title = $title; Draft = $script:draft; Ready = $ready; Leftover = $leftover.Count }
[System.IO.File]::WriteAllText((Join-Path $OutDir 'result.json'), (ConvertTo-Json -InputObject $result), $utf8NoBom)
Write-Host "$title (ready: $ready, draft: $($script:draft), left over: $($leftover.Count))"
exit 0
