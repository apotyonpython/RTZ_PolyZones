# Run with Windows PowerShell 5.1 or PowerShell 7. All fixtures live in a new test directory.
param([string]$Scratch = [IO.Path]::GetTempPath())
$ErrorActionPreference = 'Stop'
$here = Join-Path $Scratch ('RTZ export tests ' + [Guid]::NewGuid().ToString('N'))
$root = Join-Path $here 'test release'
$desktop = Join-Path $here 'test desktop'
$data = Join-Path $root 'scripts\.data'
[void][IO.Directory]::CreateDirectory($data)
[void][IO.Directory]::CreateDirectory($desktop)
$store = Join-Path $data 'rtz_polyzones_runtime.json'
$dest = Join-Path $desktop 'Created PolyZones.lua'
$exporter = Join-Path (Split-Path -Parent $PSScriptRoot) 'desktop\Export-PolyZones.ps1'
$shell = (Get-Process -Id $PID).Path
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Invoke-ExportTest([string]$Json, [string]$ExpectedError = '') {
    [IO.File]::WriteAllText($store,$Json,$utf8)
    $oldHash=(Get-FileHash -LiteralPath $store).Hash
    $log=(& $shell -NoProfile -ExecutionPolicy Bypass -File $exporter -Root $root -OutputDirectory $desktop -Once | Out-String)
    $status=$LASTEXITCODE
    if ($ExpectedError) {
        if ($status -eq 0 -or $log -notmatch $ExpectedError) { throw "Incorrect error handling. $log" }
    } elseif ($status -ne 0 -or $log -notmatch 'Exported Created PolyZones.lua' -or $log -match 'WARNING:') { throw "Failed to export. $log" }
    if ((Get-FileHash -LiteralPath $store).Hash -ne $oldHash) {throw 'Storage changed.'}
    if (@(Get-ChildItem -LiteralPath $desktop -Filter '*.tmp' -Force).Count) {throw 'Temporary file left behind.'}
}
$empty='{"polyzones_v1":{"schema":1,"revision":4,"zones":{}}}'
$zone='{"polyzones_v1":{"schema":1,"revision":5,"zones":[{"name":"garage","label":"Garage","event":"rtz.polyzone.selected","range":4.5,"minZ":1,"maxZ":4,"points":[{"x":1,"y":0,"z":1},{"x":5,"y":0,"z":1},{"x":5,"y":4,"z":1},{"x":1,"y":4,"z":1}]}]}}'
Invoke-ExportTest $empty
if (-not [IO.File]::ReadAllText($dest).StartsWith('-- RTZ PolyZones generated export v1')) {throw 'Missing header.'}
Invoke-ExportTest $zone
$lua = [IO.File]::ReadAllText($dest)
if (-not $lua.Contains('name = "garage"') -or -not $lua.Contains('area = 16, perimeter = 16')) {throw 'Missing zone or incorrect metrics.'}
$stamp = [IO.File]::GetLastWriteTimeUtc($dest)
Invoke-ExportTest $zone
if ($stamp -ne [IO.File]::GetLastWriteTimeUtc($dest)) {throw 'Unchanged file rewritten.'}
$edited = $zone.Replace('"garage"','"edited"').Replace('"maxZ":4','"maxZ":6')
Invoke-ExportTest $edited
$lua = [IO.File]::ReadAllText($dest)
if (-not $lua.Contains('name = "edited"') -or -not $lua.Contains('height = 5')) {throw 'Edit was lost.'}
Invoke-ExportTest '{"polyzones_v1":{}}' 'Unsupported or missing'
if ($lua -cne [IO.File]::ReadAllText($dest)) {throw 'Bad storage replaced the export.'}
Invoke-ExportTest $empty
if ([IO.File]::ReadAllText($dest).Contains('name =')) {throw 'Deleted zone was retained.'}
[IO.File]::WriteAllText($dest,'unrelated content',$utf8)
Invoke-ExportTest $zone 'Refusing to overwrite unrelated file'
if ([IO.File]::ReadAllText($dest) -cne 'unrelated content') {throw 'Unrelated file overwritten.'}
Write-Output "PASS PowerShell $($PSVersionTable.PSVersion) - create, update, unchanged, edit, malformed input, delete and unrelated file protection"
