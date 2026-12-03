param([string]$Version='2.3.0-srs-dev',[switch]$LighttpdOnly)
$ErrorActionPreference = 'Stop'
if ($Version -notmatch '^\d+\.\d+\.\d+([-.][0-9A-Za-z.-]+)?$') { throw 'Invalid component version.' }
$projectRoot = Split-Path -Parent $PSScriptRoot
$runtimeRoot = Join-Path $projectRoot 'runtime\live'
$releaseRoot = Join-Path $projectRoot ('dist\v'+$Version)
$stageRoot = Join-Path $releaseRoot ('live-stage-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stageRoot -Force | Out-Null
$manifestPath = Join-Path $PSScriptRoot 'live-runtime.json'
$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
$lightStage=Join-Path $releaseRoot ('lighttpd-stage-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $lightStage -Force | Out-Null
foreach($filename in @('lighttpd.exe','lighttpd-LICENSE.txt')) { Copy-Item -LiteralPath (Join-Path $runtimeRoot $filename) -Destination $lightStage }
if((Get-FileHash -LiteralPath (Join-Path $lightStage 'lighttpd.exe')).Hash -ne $manifest.lighttpd.exeSha256){throw 'Unexpected lighttpd binary.'}
$lightZip=Join-Path $releaseRoot 'lighttpd-native-windows-x64.zip'
Compress-Archive -Path (Join-Path $lightStage '*') -DestinationPath $lightZip -CompressionLevel Optimal -Force
New-Item -ItemType Directory -Force -Path (Join-Path $projectRoot 'components') | Out-Null
Copy-Item -LiteralPath $lightZip -Destination (Join-Path $projectRoot 'components\lighttpd-native-windows-x64.zip') -Force
$manifest.lighttpd | Add-Member -MemberType NoteProperty -Name offlineFile -Value 'lighttpd-native-windows-x64.zip' -Force
$manifest.lighttpd | Add-Member -MemberType NoteProperty -Name offlineSha256 -Value (Get-FileHash -LiteralPath $lightZip).Hash.ToLowerInvariant() -Force
$manifest.lighttpd.PSObject.Properties.Remove('url')
$manifest.lighttpd.PSObject.Properties.Remove('sha256')
if($LighttpdOnly){$manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding utf8;Write-Output $lightZip;return}
foreach ($filename in @('lighttpd.exe','lighttpd-LICENSE.txt','srs.exe','SRS-LICENSE.txt')) {
    Copy-Item -LiteralPath (Join-Path $runtimeRoot $filename) -Destination $stageRoot
}
if((Get-FileHash -LiteralPath (Join-Path $stageRoot 'srs.exe')).Hash -ne $manifest.srs.exeSha256){throw 'Unexpected SRS binary.'}
$metadata = @{ lighttpdSourceCommit = $manifest.lighttpd.sourceCommit; srsVersion = $manifest.srs.version; srsPrerelease = $manifest.srs.prerelease; nativeWindows = $true }
$metadata | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $stageRoot 'versions.json') -Encoding utf8
$zipPath = Join-Path $releaseRoot 'live-runtime-windows-x64.zip'
Compress-Archive -Path (Join-Path $stageRoot '*') -DestinationPath $zipPath -CompressionLevel Optimal -Force
$offline = @{ filename = 'live-runtime-windows-x64.zip'; version = $Version; sha256 = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant() }
$manifest | Add-Member -MemberType NoteProperty -Name offline -Value $offline -Force
$manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding utf8
Write-Output $zipPath
