param([string]$CMake='cmake')
$ErrorActionPreference='Stop'
$projectRoot=Split-Path -Parent $PSScriptRoot
$sourceRoot=Join-Path $projectRoot 'native/quirc'
$sourceManifest=Get-Content -LiteralPath (Join-Path $sourceRoot 'upstream.json') -Raw | ConvertFrom-Json
foreach($item in $sourceManifest.files) {
    $actual=(Get-FileHash -LiteralPath (Join-Path $sourceRoot ('upstream/'+$item.path)) -Algorithm SHA256).Hash.ToLowerInvariant()
    if($actual -ne $item.sha256) { throw ('Pinned quirc source differs: '+$item.path) }
}
$buildRoot=Join-Path $projectRoot 'lib/qr-native/build'
$runtimeRoot=Join-Path $projectRoot 'runtime/qr'
$binRoot=Join-Path $projectRoot 'bin'
New-Item -ItemType Directory -Force -Path $buildRoot,$runtimeRoot,$binRoot | Out-Null
& $CMake -S $sourceRoot -B $buildRoot -G 'Visual Studio 17 2022' -A x64 '-DCMAKE_BUILD_TYPE=Release'
if($LASTEXITCODE -ne 0) { throw 'QRCodeNative configure failed.' }
& $CMake --build $buildRoot --config Release --target QRCodeNative --parallel 4
if($LASTEXITCODE -ne 0) { throw 'QRCodeNative build failed.' }
$outputDLL=Join-Path $runtimeRoot 'QRCodeNative.dll'
Copy-Item -LiteralPath (Join-Path $buildRoot 'Release/QRCodeNative.dll') -Destination $outputDLL -Force
Copy-Item -LiteralPath $outputDLL -Destination (Join-Path $binRoot 'QRCodeNative.dll') -Force
Copy-Item -LiteralPath (Join-Path $sourceRoot 'upstream/LICENSE') -Destination (Join-Path $runtimeRoot 'quirc-LICENSE.txt') -Force
[ordered]@{
    source=$sourceManifest.source;commit=$sourceManifest.commit;license='ISC';staticCRT=$true;architecture='x64';abiVersion=1;maxRegions=65534
    dllSHA256=(Get-FileHash -LiteralPath $outputDLL -Algorithm SHA256).Hash.ToLowerInvariant()
    bytes=(Get-Item -LiteralPath $outputDLL).Length
} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $runtimeRoot 'quirc-build.json') -Encoding utf8
Write-Output ('Portable QR decoder built: '+$outputDLL+' ('+(Get-Item -LiteralPath $outputDLL).Length+' bytes)')
