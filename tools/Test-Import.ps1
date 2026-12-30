<#
.SYNOPSIS
    Tests Import-Release.ps1 by replaying the newest releases in this archive.

.DESCRIPTION
    Copies the archive to a temporary folder and rolls the copy back to before
    its newest firmware and newest UsbMeter. Then it runs the watcher and the
    importer against FNIRSI's live sites and checks that they rebuild the same
    files, byte for byte. Your own copy isn't touched.

    It also imports the plain UsbMeter .exe that FNIRSI lists as a new version.

    Works in Windows PowerShell 5.1 and PowerShell 7 on any OS.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
Add-Type -AssemblyName System.IO.Compression.FileSystem
$copy = Join-Path ([System.IO.Path]::GetTempPath()) ('fnac28-replay-' + [guid]::NewGuid().ToString('N'))
$script:failed = 0

function Assert([bool]$Ok, [string]$What) {
    if ($Ok) { Write-Host "ok    $What" -ForegroundColor Green }
    else { Write-Host "FAIL  $What" -ForegroundColor Red; $script:failed++ }
}
function Read-Lf([string]$Path) { return [System.IO.File]::ReadAllText($Path).Replace("`r`n", "`n") }
function Get-Newest([string]$Pattern) {
    return @(Get-ChildItem -LiteralPath $root | ForEach-Object { if ($_.Name -match $Pattern) { $Matches[1] } } |
        Sort-Object { [version]$_ } -Descending)[0]
}

try {
    [void](New-Item -ItemType Directory -Path $copy)
    # Only what the scripts use. A clone can also hold node_modules and the like.
    Get-ChildItem -LiteralPath $root | Where-Object { $_.Name -notin '.git', 'docs', 'tests' } | Copy-Item -Destination $copy -Recurse

    # Roll the copy back.
    $fw = Get-Newest '^FNAC-28-firmware-v(\d+\.\d+)$'
    $sw = Get-Newest '^UsbMeter-software-v(\d+\.\d+\.\d+)\.zip$'
    $gone = "FNAC-28-firmware-v$fw", "UsbMeter-software-v$sw.zip"
    Write-Host "Replaying firmware v$fw and UsbMeter v$sw."
    foreach ($name in $gone) { Remove-Item -LiteralPath (Join-Path $copy $name) -Recurse -Force }
    $snapshotPath = Join-Path $copy 'tools/fnirsi-watch.json'
    $snapshot = [System.IO.File]::ReadAllText($snapshotPath) | ConvertFrom-Json
    # A UsbMeter version that isn't in the archive was left out on purpose, so its
    # listing stays. FNIRSI listed v0.0.7 without a version.
    $isReplayed = { $_.Kind -eq 'updateTool' -and $_.Version -in '', $sw }
    $kept = @($snapshot | Where-Object { -not (& $isReplayed) -and $_.Version -ne $fw })
    # Two downloads FNIRSI never had, so the watcher reports them as removed.
    $kept += [pscustomobject]@{ Source = 'fnirsi.com'; Kind = 'manuals'; Name = 'Replay manual.pdf'; Version = ''; Url = 'https://example.com/replay-manual.pdf' }
    $kept += [pscustomobject]@{ Source = 'fnirsi.com'; Kind = 'firmwares'; Name = 'Replay firmware.zip'; Version = $fw; Url = 'https://example.com/replay-firmware.zip' }
    [System.IO.File]::WriteAllText($snapshotPath, (ConvertTo-Json -InputObject $kept), $utf8NoBom)

    # The README gets stand-ins for the previous releases, v0.01 and v0.0.1,
    # because FNIRSI has published only one version of each so far.
    $readmePath = Join-Path $copy 'README.md'
    $original = (Read-Lf (Join-Path $root 'README.md')) -split "`n"
    $fwRe = [regex]::Escape($fw); $swRe = [regex]::Escape($sw)
    $replayedRows = "^\| \[\*\*v$fwRe\*\*\]|^\| \*\*v$swRe\*\*"
    $rolled = $original | ForEach-Object {
        if ($_ -match "^\| \[\*\*v$fwRe\*\*\]|<b>Firmware v|^The latest, v|^Get-FileHash \.|^sha256sum Fnac") { $_ -replace $fwRe, '0.01' }
        elseif ($_ -match "^\| \*\*v$swRe\*\*|<b>UsbMeter v") { $_ -replace $swRe, '0.0.1' }
        else { $_ }
    }
    [System.IO.File]::WriteAllText($readmePath, ($rolled -join "`n"), $utf8NoBom)
    & (Join-Path $copy 'tools/Update-Checksums.ps1') | Out-Null   # drops the removed files

    # Watch, then import.
    $changesPath = Join-Path $copy 'changes.json'
    & (Join-Path $copy 'tools/Watch-Fnirsi.ps1') -ChangesPath $changesPath | Out-Null
    Assert ($LASTEXITCODE -eq 10) 'the watcher notices the missing releases'
    if ($LASTEXITCODE -ne 10) { throw "The watcher exited with $LASTEXITCODE, so there's nothing to import." }
    # FNIRSI's FNAC-28 downloads no longer list UsbMeter v0.0.7, but its old link
    # still works and is on https://www.fnirsi.com/pages/software-downloads. Put the
    # old listing back, so the import of a UsbMeter zip is still tested.
    $changes = [System.IO.File]::ReadAllText($changesPath) | ConvertFrom-Json
    if ($sw -eq '0.0.7' -and -not @($changes.Current | Where-Object $isReplayed)) {
        $listing = [pscustomobject]@{ Source = 'fnirsi.com'; Kind = 'updateTool'; Name = 'UsbMeter Software.zip'; Version = ''; Url = 'https://drive.google.com/file/d/1chruZRAY4vDUBlaVWP2WfCTC4F2iocrL/view' }
        $changes.Added = @($changes.Added | Where-Object { $_ }) + $listing
        $changes.Current = @($changes.Current) + $listing
        [System.IO.File]::WriteAllText($changesPath, (ConvertTo-Json -InputObject $changes -Depth 4), $utf8NoBom)
    }
    $out = Join-Path $copy 'out'
    & (Join-Path $copy 'tools/Import-Release.ps1') -ChangesPath $changesPath -OutDir $out

    # Same bytes as the files in the archive.
    $files = @(foreach ($name in $gone) { Get-ChildItem -LiteralPath (Join-Path $root $name) -Recurse -File })
    foreach ($file in $files) {
        $rel = $file.FullName.Substring($root.Length + 1) -replace '\\', '/'
        $made = Join-Path $copy $rel
        $same = (Test-Path -LiteralPath $made) -and
            (Get-FileHash -LiteralPath $made).Hash -eq (Get-FileHash -LiteralPath $file.FullName).Hash
        Assert $same "$rel is rebuilt byte for byte"
    }
    Assert ((Read-Lf (Join-Path $copy 'SHA256SUMS')) -eq (Read-Lf (Join-Path $root 'SHA256SUMS'))) 'SHA256SUMS matches'

    # Everything in the README comes back except the wording of the new rows.
    $result = (Read-Lf $readmePath) -split "`n"
    $lost = @($original | Where-Object { $_ -notmatch $replayedRows -and $result -cnotcontains $_ })
    Assert ($lost.Count -eq 0) "README lines are restored$(if ($lost.Count) { ': missing ' + ($lost -join ' // ') })"
    # Version, badge and date, plus the download link for UsbMeter.
    foreach ($row in @($original | Where-Object { $_ -match $replayedRows })) {
        $cells = if ($row -match '^\| \[') { 3 } else { 4 }
        $start = (($row -split '\|')[0..($cells - 1)] -join '|') + '|'
        Assert (@($result | Where-Object { $_.StartsWith($start, [StringComparison]::Ordinal) }).Count -eq 1) "README row starts with $start"
    }
    $rowVersion = '^\| \[?\*{0,2}v([\d.]+)\*{0,2}.*\((?:FNAC-28-firmware|UsbMeter-software)'
    $order = @($result | ForEach-Object { if ($_ -match $rowVersion) { $Matches[1] } } | Where-Object { $_ -notin '0.01', '0.0.1' })
    $expected = @($original | ForEach-Object { if ($_ -match $rowVersion) { $Matches[1] } })
    Assert (($order -join ' ') -eq ($expected -join ' ')) "README rows are in order ($($order -join ' '))"
    $latest = @($result | Where-Object { $_ -match '^\|.*!\[latest\]' })
    Assert ($latest.Count -eq 3) 'one latest badge per table'

    $info = [System.IO.File]::ReadAllText((Join-Path $out 'result.json')) | ConvertFrom-Json
    Assert ($info.Ready -and $info.Draft) 'a new UsbMeter makes the pull request a draft'

    $body = Read-Lf (Join-Path $out 'body.md')
    Assert ($body -match 'Replay firmware\.zip\. The archive keeps its copy\.') 'removed firmware that the archive has is described as kept'
    Assert ($body -notmatch 'Replay manual\.pdf\. The archive keeps' -and $body.Contains('<https://example.com/replay-manual.pdf>')) 'a removed manual asks you to check for a copy'

    if ($info.Leftover -eq 0) {
        # What the watcher compares, without fetching FNIRSI's pages again.
        $list = { param($Items) (@($Items | ForEach-Object { "$($_.Source)|$($_.Url)|$($_.Name)|$($_.Version)" }) | Sort-Object) -join "`n" }
        $saved = [System.IO.File]::ReadAllText($snapshotPath) | ConvertFrom-Json
        $listed = ([System.IO.File]::ReadAllText($changesPath) | ConvertFrom-Json).Current
        Assert ((& $list $saved) -ceq (& $list $listed)) 'the new snapshot matches what FNIRSI lists'
    } else { Write-Host "note  $($info.Leftover) current listing(s) need a person" -ForegroundColor Yellow }

    # Import a plain UsbMeter .exe as if its version were new. The one FNIRSI lists
    # now stands in for it. A zip that's only named .exe has to be refused.
    $current = @(([System.IO.File]::ReadAllText($changesPath) | ConvertFrom-Json).Current)
    $bare = @($current | Where-Object { $_.Kind -eq 'updateTool' -and $_.Name -match '\.exe$' -and $_.Version })[0]
    $notExe = @($current | Where-Object { $_.Kind -like 'firmware*' -and $_.Url -match '\.zip(\?|$)' })[0]
    if ($bare -and $notExe) {
        $v = $bare.Version
        $zipName = "UsbMeter-software-v$v.zip"
        $zipPath = Join-Path $copy $zipName
        if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath }
        $row = "^\| \*\*v$([regex]::Escape($v))\*\*"
        [System.IO.File]::WriteAllText($readmePath, (@($rolled | Where-Object { $_ -notmatch $row }) -join "`n"), $utf8NoBom)
        $fake = [pscustomobject]@{ Source = 'fnirsi.com'; Kind = 'updateTool'; Name = 'FnirsiUsbMeter_V9.9.9_x64.exe'; Version = '9.9.9'; Url = $notExe.Url }
        $changes = [pscustomobject]@{ Added = @($bare, $fake); Changed = @(); Removed = @(); Current = $current }
        [System.IO.File]::WriteAllText($changesPath, (ConvertTo-Json -InputObject $changes -Depth 4), $utf8NoBom)
        & (Join-Path $copy 'tools/Import-Release.ps1') -ChangesPath $changesPath -OutDir $out

        $made = @()
        if (Test-Path -LiteralPath $zipPath) {
            $zip = [System.IO.Compression.ZipFile]::OpenRead($zipPath)
            try { $made = @($zip.Entries | ForEach-Object { $_.FullName }) } finally { $zip.Dispose() }
        }
        Assert (($made -join '|') -ceq $bare.Name) "a new plain .exe is saved in $zipName"
        $info = [System.IO.File]::ReadAllText((Join-Path $out 'result.json')) | ConvertFrom-Json
        Assert ($info.Title -ceq "Add UsbMeter v$v" -and $info.Draft) 'a new plain .exe makes a draft pull request'
        $result = (Read-Lf $readmePath) -split "`n"
        Assert (@($result | Where-Object { $_ -match $row -and $_.Contains("($zipName)") }).Count -eq 1) "a new plain .exe gets a README row"
        $body = Read-Lf (Join-Path $out 'body.md')
        if (-not @(Get-ChildItem -LiteralPath $copy -Filter 'UsbMeter-software-v*.zip' | Where-Object { $_.Name -match 'v([\d.]+)\.zip$' -and [version]$Matches[1] -gt [version]$v })) {
            Assert (@($result | Where-Object { $_.Contains("<b>UsbMeter v$v</b>") -and $_.Contains("href=`"$zipName`"") }).Count -eq 1 -and
                -not $body.Contains("The script couldn't find it")) 'a new plain .exe updates the README download link'
        }
        Assert ($info.Leftover -eq 1 -and $body.Contains("it isn't a Windows program") -and
            -not (Test-Path -LiteralPath (Join-Path $copy 'UsbMeter-software-v9.9.9.zip'))) 'a file only named .exe is left for a person'

        # Import it again: FNIRSI's file has to match the one that was just zipped.
        $changes.Added = @($bare)
        [System.IO.File]::WriteAllText($changesPath, (ConvertTo-Json -InputObject $changes -Depth 4), $utf8NoBom)
        & (Join-Path $copy 'tools/Import-Release.ps1') -ChangesPath $changesPath -OutDir $out
        $body = Read-Lf (Join-Path $out 'body.md')
        Assert ($body.Contains("UsbMeter v$v is now listed on $($bare.Source) too, byte-identical to the .exe in the zip")) 'the .exe in the new zip is unchanged'
    } else { Write-Host 'note  FNIRSI lists no plain UsbMeter .exe, so importing one is not tested' -ForegroundColor Yellow }
} finally {
    Remove-Item -LiteralPath $copy -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:failed) { Write-Host "$($script:failed) check(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All checks passed.' -ForegroundColor Green
exit 0
