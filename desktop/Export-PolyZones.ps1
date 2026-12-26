param(
    [string]$Root = "$env:LOCALAPPDATA\AmericasLauncher\sources\vodka\target\release",
    [switch]$Once,
    [string]$OutputDirectory = [Environment]::GetFolderPath([Environment+SpecialFolder]::DesktopDirectory)
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath (Join-Path $Root 'scripts') -PathType Container)) {
    $Root = Read-Host 'Enter the active VISE release folder (contains scripts and vise.ini)'
    $Root = $Root.Trim('"')
}
$Root = (Resolve-Path -LiteralPath $Root).Path
if (-not (Test-Path -LiteralPath (Join-Path $Root 'scripts') -PathType Container)) { throw 'No scripts folder at this location.' }
$storage = Join-Path $Root 'scripts\.data\rtz_polyzones_runtime.json'
if (-not $OutputDirectory -or -not (Test-Path -LiteralPath $OutputDirectory -PathType Container)) { throw 'Desktop export folder unavailable.' }
$desktop = (Resolve-Path -LiteralPath $OutputDirectory).ProviderPath
$dest = Join-Path $desktop 'Created PolyZones.lua'
$header = '-- RTZ PolyZones generated export v1'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$culture = [Globalization.CultureInfo]::InvariantCulture
function Num($value) {
    if ($null -eq $value -or $value -is [string] -or $value -is [bool]) { throw 'Non-numeric coordinate in storage.' }
    $n = [double]$value
    if ([double]::IsNaN($n) -or [double]::IsInfinity($n)) { throw 'Non-finite coordinate in storage.' }
    return $n.ToString('0.########', $culture)
}
function Quote-Lua([string]$value) {
    if ($value -match '[\x00-\x1f\x7f]') { throw 'Control character in stored string.' }
    return '"' + $value.Replace('\','\\').Replace('"','\"') + '"'
}
function Zone-Export([string]$json) {
    $data = ConvertFrom-Json -InputObject $json
    $rec = $data.polyzones_v1
    if ($null -eq $rec -or $rec.schema -ne 1 -or $null -eq $rec.zones) { throw 'Unsupported or missing RTZ PolyZones data.' }
    if ($rec.zones -is [System.Management.Automation.PSCustomObject]) {
        if (@($rec.zones.PSObject.Properties).Count -ne 0) { throw 'Invalid zone array.' }
        $zones = @()
    } else { $zones = @($rec.zones) }
    if ($zones.Count -gt 16) { throw 'Too many zones.' }
    $lines = New-Object 'System.Collections.Generic.List[string]'
    $lines.Add($header)
    $lines.Add('-- Coordinates and dimensions use game-world metres. Generated automatically; do not edit.')
    $lines.Add('return { schema = 1, zones = {')
    foreach ($z in $zones) {
        if ($z.name -notmatch '^[a-zA-Z0-9_.-]{1,32}$') { throw 'Invalid zone name.' }
        $pts = @($z.points)
        if ($pts.Count -lt 3 -or $pts.Count -gt 12) { throw 'Invalid corner count.' }
        $minX = [double]::PositiveInfinity; $minY = $minX
        $maxX = [double]::NegativeInfinity; $maxY = $maxX
        $area=0.0; $perimeter=0.0
        $ox=[double]$pts[0].x; $oy=[double]$pts[0].y
        $lines.Add('    {')
        $lines.Add(('        name = {0}, label = {1}, event = {2},' -f (Quote-Lua $z.name),(Quote-Lua $z.label),(Quote-Lua $z.event)))
        $lines.Add(('        minZ = {0}, maxZ = {1}, range = {2},' -f (Num $z.minZ),(Num $z.maxZ),(Num $z.range)))
        $lines.Add('        points = {')
        for ($i=0; $i -lt $pts.Count; $i++) {
            $p=$pts[$i]; $q=$pts[($i+1)%$pts.Count]
            $lines.Add(('            {{ x = {0}, y = {1}, z = {2} }},' -f (Num $p.x),(Num $p.y),(Num $p.z)))
            $x=[double]$p.x; $y=[double]$p.y; $qx=[double]$q.x; $qy=[double]$q.y
            $minX=[math]::Min($minX,$x);$maxX=[math]::Max($maxX,$x)
            $minY=[math]::Min($minY,$y);$maxY=[math]::Max($maxY,$y)
            $area+=($x-$ox)*($qy-$oy)-($y-$oy)*($qx-$ox)
            $perimeter+=[math]::Sqrt([math]::Pow($qx-$x,2)+[math]::Pow($qy-$y,2))
        }
        $lines.Add('        },')
        $lines.Add(('        size = {{ width = {0}, length = {1}, height = {2}, area = {3}, perimeter = {4} }},' -f (Num ($maxX-$minX)),(Num ($maxY-$minY)),(Num ([double]$z.maxZ-[double]$z.minZ)),(Num ([math]::Abs($area)/2)),(Num $perimeter)))
        $lines.Add(('        center = {{ x = {0}, y = {1}, z = {2} }},' -f (Num (($minX+$maxX)/2)),(Num (($minY+$maxY)/2)),(Num (([double]$z.minZ+[double]$z.maxZ)/2))))
        $lines.Add('    },')
    }
    $lines.Add('} }')
    return ($lines -join "`r`n") + "`r`n"
}
function Write-Export([string]$content) {
    $replaceExisting = Test-Path -LiteralPath $dest -PathType Leaf
    if ($replaceExisting) {
        $first = Get-Content -LiteralPath $dest -TotalCount 1
        if ($first -ne $header) { throw "Refusing to overwrite unrelated file: $dest. Rename it before retrying." }
        if ([IO.File]::ReadAllText($dest) -ceq $content) { return }
    }
    $temp = Join-Path $desktop ('.rtz-pz-' + [Guid]::NewGuid().ToString('N') + '.tmp')
    try {
        [IO.File]::WriteAllText($temp,$content,$utf8)
        # A plain PowerShell $null becomes an invalid empty backup path.
        # NullString passes an actual null string to File.Replace on Windows.
        if ($replaceExisting) { [IO.File]::Replace($temp,$dest,[NullString]::Value) }
        else { [IO.File]::Move($temp,$dest) }
    } finally {
        if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -ErrorAction SilentlyContinue }
    }
}
Write-Host 'RTZ PolyZones Desktop Export | 0.1.2' -ForegroundColor Cyan
Write-Host "Reading: $storage"
Write-Host "Writing: $dest"
Write-Host 'Leave this window open while creating zones. Ctrl+C stops the watcher.'
$last = $null; $lastError = ''; $waiting = $false
do {
    try {
        if (Test-Path -LiteralPath $storage -PathType Leaf) {
            $json = [IO.File]::ReadAllText($storage)
            if ($json -cne $last -or -not (Test-Path -LiteralPath $dest)) {
                $content = Zone-Export $json
                Write-Export $content
                $last = $json; $lastError = ''
                Write-Host ('['+(Get-Date -Format HH:mm:ss)+'] Exported Created PolyZones.lua') -ForegroundColor Green
            }
        } elseif (-not $waiting) {
            Write-Host 'Waiting for first saved zone or /pzexport...' -ForegroundColor Yellow
            $waiting=$true
        }
    } catch {
        if ($_.Exception.Message -ne $lastError) { $lastError=$_.Exception.Message; Write-Warning $lastError }
        if ($Once) { exit 1 }
    }
    if (-not $Once) { Start-Sleep -Milliseconds 750 }
} while (-not $Once)
if ($Once -and $null -eq $last) { exit 1 }
