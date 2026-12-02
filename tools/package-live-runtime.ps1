$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$runtimeRoot = Join-Path $projectRoot 'runtime\live'
$releaseRoot = Join-Path $projectRoot 'dist\v2.2.0'
$stageRoot = Join-Path $releaseRoot ('live-stage-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stageRoot -Force | Out-Null
foreach ($filename in @('lighttpd.exe','lighttpd-LICENSE.txt','mediamtx.exe','MediaMTX-LICENSE.txt')) {
    Copy-Item -LiteralPath (Join-Path $runtimeRoot $filename) -Destination $stageRoot
}
$metadata = @{ lighttpdSourceCommit = '2ddc51389a139d2b08daf310596c951c1d53dc8d'; mediamtxVersion = 'v1.22.0'; nativeWindows = $true }
$metadata | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $stageRoot 'versions.json') -Encoding utf8
$zipPath = Join-Path $releaseRoot 'live-runtime-windows-x64.zip'
Compress-Archive -Path (Join-Path $stageRoot '*') -DestinationPath $zipPath -CompressionLevel Optimal -Force
$manifest = @{ version = '2.2.0'; url = 'https://github.com/ohnobug/OffWorkCountdown/releases/download/v2.2.0/live-runtime-windows-x64.zip'; sha256 = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant() }
$manifest | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'live-runtime.json') -Encoding utf8
Write-Output $zipPath
