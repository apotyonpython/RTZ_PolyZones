param([string]$Root = "$env:LOCALAPPDATA\AmericasLauncher\sources\vodka\target\release")
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath (Join-Path $Root 'scripts\rtz_target.luau') -PathType Leaf)) {
    $Root = (Read-Host 'Enter your active VISE release folder containing RTZ_Target v0.1.5').Trim('"')
}
$Root = (Resolve-Path -LiteralPath $Root).Path
foreach ($item in @('scripts\rtz_target.luau','scripts\lib\rtz_target_config.luau','plugins\vise-luau.asi','vise_core.dll')) {
    if (-not (Test-Path -LiteralPath (Join-Path $Root $item) -PathType Leaf)) {
        throw "Missing $item. Select the active VISE 1.0.1 release folder with RTZ_Target v0.1.5 installed."
    }
}
function Get-PolyZoneHash([string]$Path) {
    if ($Path.EndsWith('.asi')) {return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash}
    $text=[IO.File]::ReadAllText($Path).Replace([Environment]::NewLine,[string][char]10)
    $sha=[Security.Cryptography.SHA256]::Create()
    try {return ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text))).Replace('-',''))}
    finally {$sha.Dispose()}
}
$prior = @{
    'scripts\rtz_target.luau' = '5D619098391CBCEDDF76E989E174EA97E5AEFA2F7234FF6774A8319378BDC038'
    'scripts\rtz_pz_creator.luau' = @('B884330A5779E2883AAD2BA7909D4785A01AD91CFF8DCC5E30AABA622BA96EA2','A1B0E2CD808508FA43BC786B4F721E3F82F3867607F37F4CA243D65F6A15E0EE')
}
$files = @('plugins\rtz-pz-cursor.asi','scripts\lib\rtz_pz_geometry.luau','scripts\rtz_polyzones_runtime.luau','scripts\rtz_target.luau','scripts\rtz_pz_creator.luau')
$changes = @()
$backupRoot=Join-Path $Root 'RTZ-PZCreationTool-backup'
foreach ($rel in $files) {
    $src = Join-Path $PSScriptRoot $rel
    $dest = Join-Path $Root $rel
    if (-not (Test-Path -LiteralPath $src -PathType Leaf)) {throw "Package incomplete. Extract the entire ZIP. Missing $rel"}
    $desired = Get-PolyZoneHash $src
    $backup = $null
    $oldHash = $null
    if (Test-Path -LiteralPath $dest) {
        $oldHash = Get-PolyZoneHash $dest
        if ($oldHash -eq $desired) {continue}
        if ($oldHash -notin @($prior[$rel])) {throw "Unrecognized existing file $rel. No files changed. Merge custom changes manually."}
        $name = if ($rel -eq 'scripts\rtz_target.luau') {'rtz_target-v0.1.5.luau.bak'} elseif ($oldHash -eq 'A1B0E2CD808508FA43BC786B4F721E3F82F3867607F37F4CA243D65F6A15E0EE') {'rtz_pz_creator-v0.1.1.luau.bak'} else {'rtz_pz_creator-v0.1.0.luau.bak'}
        $backup = Join-Path $backupRoot $name
        if ((Test-Path -LiteralPath $backup) -and (Get-PolyZoneHash $backup) -ne $oldHash) {
            throw "Existing backup differs. No files changed. Check $backup"
        }
    }
    $changes += [PSCustomObject]@{Name=$rel;Src=$src;Dest=$dest;Backup=$backup;Old=$oldHash;Desired=$desired}
}
if (-not $changes.Count) {Write-Host 'RTZ PolyZones 0.1.2 is already installed.' -ForegroundColor Green;return}
Write-Host 'Close the game and launcher before continuing.' -ForegroundColor Yellow
Write-Host "RTZ PolyZones 0.1.2  |  $Root"
foreach ($item in $changes) {Write-Host "  $($item.Name)"}
if ((Read-Host 'Type YES to install') -cne 'YES') {Write-Host 'Cancelled. No files changed.';return}
if (Get-Process -Name 'vodka','game_scarlett_master' -ErrorAction SilentlyContinue) {
    throw 'Close the game first. No files changed.'
}
foreach ($item in $changes) {
    if ($item.Backup) {
        [IO.Directory]::CreateDirectory($backupRoot) | Out-Null
        if (-not (Test-Path -LiteralPath $item.Backup)) { [IO.File]::Copy($item.Dest,$item.Backup,$false) }
        if ((Get-PolyZoneHash $item.Backup) -ne $item.Old) {throw 'Could not verify the backup. Installation stopped.'}
    }
}
$written=@()
try {
    foreach ($item in $changes) {
        if ($item.Backup) {
            if ((Get-PolyZoneHash $item.Dest) -ne $item.Old) {throw "File changed during installation: $($item.Name)"}
            $written += $item
            [IO.File]::Copy($item.Src,$item.Dest,$true)
        } else {
            [IO.File]::Copy($item.Src,$item.Dest,$false)
            $written += $item
        }
        if ((Get-PolyZoneHash $item.Dest) -ne $item.Desired) {throw "Verification failed: $($item.Name)"}
    }
} catch {
    $problem=$_.Exception.Message
    foreach ($item in $written) {
        try {
            if ($item.Backup) {[IO.File]::Copy($item.Backup,$item.Dest,$true)}
            elseif ((Get-PolyZoneHash $item.Dest) -eq $item.Desired) {Remove-Item -LiteralPath $item.Dest}
        } catch {Write-Warning "Could not restore $($item.Name). Check $backupRoot"}
    }
    throw "Install failed. $problem"
}
Write-Host 'Installed RTZ PolyZones 0.1.2. Saved zones, QuickCMD, RTZ wheel and config were preserved.' -ForegroundColor Green
Write-Host 'Restart the game. Use /pzcreate or Ctrl+Shift+F6. Click each corner, then press F8 to save.'
