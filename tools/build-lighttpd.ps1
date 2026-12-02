param([string]$CMake = 'cmake')
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$projectRoot = Split-Path -Parent $PSScriptRoot
$sourceCommit = '2ddc51389a139d2b08daf310596c951c1d53dc8d'
$sourceParent = Join-Path $projectRoot 'lib\lighttpd-source'
$sourceRoot = Join-Path $sourceParent ('lighttpd1.4-' + $sourceCommit)
$buildRoot = Join-Path $projectRoot 'lib\lighttpd-native'
$runtimeRoot = Join-Path $projectRoot 'runtime\live'
New-Item -ItemType Directory -Path $sourceParent,$runtimeRoot -Force | Out-Null
if (!(Test-Path -LiteralPath (Join-Path $sourceRoot 'CMakeLists.txt'))) {
    $archivePath = Join-Path $sourceParent 'source.tar.gz'
    Invoke-WebRequest -Uri ('https://github.com/lighttpd/lighttpd1.4/archive/' + $sourceCommit + '.tar.gz') -OutFile $archivePath
    & tar -xf $archivePath -C $sourceParent
    if ($LASTEXITCODE -ne 0) { throw 'lighttpd source extraction failed.' }
}
& $CMake -S $sourceRoot -B $buildRoot -G 'Visual Studio 17 2022' -A x64 '-DCMAKE_BUILD_TYPE=Release' '-DBUILD_STATIC=ON' '-DWITH_PCRE2=OFF' '-DWITH_PCRE=OFF' '-DWITH_ZLIB=OFF' '-DBUILD_TESTING=OFF' '-DCMAKE_POLICY_DEFAULT_CMP0091=NEW' '-DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded'
if ($LASTEXITCODE -ne 0) { throw 'lighttpd configure failed.' }
@('PLUGIN_INIT(mod_access)','PLUGIN_INIT(mod_proxy)','PLUGIN_INIT(mod_indexfile)','PLUGIN_INIT(mod_staticfile)') | Set-Content -LiteralPath (Join-Path $buildRoot 'build\plugin-static.h') -Encoding ascii
& $CMake --build $buildRoot --config Release --target lemon --parallel 4
if ($LASTEXITCODE -ne 0) { throw 'lighttpd parser generator failed.' }
& $CMake --build $buildRoot --config Release --target lighttpd --parallel 4
if ($LASTEXITCODE -ne 0) { throw 'lighttpd native build failed.' }
Copy-Item -LiteralPath (Join-Path $buildRoot 'build\Release\lighttpd.exe') -Destination (Join-Path $runtimeRoot 'lighttpd.exe') -Force
Copy-Item -LiteralPath (Join-Path $sourceRoot 'COPYING') -Destination (Join-Path $runtimeRoot 'lighttpd-LICENSE.txt') -Force
[ordered]@{ source = 'https://github.com/lighttpd/lighttpd1.4'; commit = $sourceCommit; nativeWindows = $true; staticCRT = $true; modules = @('mod_access','mod_proxy','mod_indexfile','mod_staticfile') } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $runtimeRoot 'lighttpd-build.json') -Encoding utf8
Write-Output ('Native lighttpd built: ' + $runtimeRoot)
