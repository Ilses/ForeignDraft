@echo off
rem Foreign Draft updater: downloads the newest release from github.com/Ilses/ForeignDraft and replaces
rem mods\ForeignDraft next to this file. It never touches mods\ForeignDraftSave (your progress).
cd /d "%~dp0"
set "FD_BAT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "Invoke-Expression ((Get-Content -LiteralPath $env:FD_BAT -Raw) -split '#POWERSHELL#\r?\n', 2)[1]"
echo.
pause
exit /b
#POWERSHELL#
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$repo = 'Ilses/ForeignDraft'
$mod = Join-Path (Get-Location).Path 'mods\ForeignDraft'
$vdf = Join-Path $mod 'mod.vdf'
if (-not (Test-Path -LiteralPath $vdf)) {
    Write-Host "Can't find mods\ForeignDraft here. Put this file in your R5Reloaded folder (the one with the mods folder) and run it again."
    return
}
if (Get-Process -Name 'r5apex*' -ErrorAction SilentlyContinue) {
    Write-Host 'Close the game first, then run this again.'
    return
}
$have = [regex]::Match((Get-Content -LiteralPath $vdf -Raw), '"version"\s+"([^"]+)"').Groups[1].Value
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
try {
    $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers @{ 'User-Agent' = 'ForeignDraft-updater' }
} catch {
    Write-Host "Couldn't reach GitHub: $($_.Exception.Message)"
    return
}
$want = $rel.tag_name
if ($have -eq $want) {
    Write-Host "You already have the newest version ($have)."
    return
}
$asset = $rel.assets | Where-Object { $_.name -like '*-update.zip' } | Select-Object -First 1
if (-not $asset) {
    Write-Host "The newest release ($want) has no update zip yet. Try again later."
    return
}
Write-Host "Updating $have -> $want ..."
$tmp = Join-Path $env:TEMP ('ForeignDraft-update-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    $zip = Join-Path $tmp 'update.zip'
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zip -UseBasicParsing -Headers @{ 'User-Agent' = 'ForeignDraft-updater' }
    Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $tmp 'x')
    $new = Get-ChildItem -LiteralPath (Join-Path $tmp 'x') -Recurse -Directory |
        Where-Object { $_.Name -eq 'ForeignDraft' -and (Test-Path -LiteralPath (Join-Path $_.FullName 'mod.vdf')) } |
        Select-Object -First 1
    if (-not $new) { throw 'the download has no mods\ForeignDraft folder' }
    $staged = $mod + '.new'
    if (Test-Path -LiteralPath $staged) { Remove-Item -LiteralPath $staged -Recurse -Force }
    Copy-Item -LiteralPath $new.FullName -Destination $staged -Recurse
    Remove-Item -LiteralPath $mod -Recurse -Force
    Rename-Item -LiteralPath $staged -NewName 'ForeignDraft'
    Write-Host "Done: Foreign Draft $want is installed. Your save wasn't touched."
    if ($rel.body) { Write-Host ''; Write-Host $rel.body }
} catch {
    Write-Host "The update failed: $($_.Exception.Message)"
} finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
