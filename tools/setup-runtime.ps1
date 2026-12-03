param([ValidateSet('All','OCR','Recording','Live')][string]$Component='All',[switch]$SkipOcr)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$projectRoot = Split-Path -Parent $PSScriptRoot
$runtimeRoot = Join-Path $projectRoot 'runtime'
$pythonRoot = Join-Path $runtimeRoot 'python'
New-Item -ItemType Directory -Path $runtimeRoot -Force | Out-Null
$needOcr = !$SkipOcr -and $Component -in @('All','OCR')
$needEncoder = $Component -in @('All','Recording','Live')
$needLive = $Component -in @('All','Live')
if ($needOcr) {
New-Item -ItemType Directory -Path $pythonRoot -Force | Out-Null
$pythonExe = Join-Path $pythonRoot 'python.exe'
if (!(Test-Path -LiteralPath $pythonExe)) {
    $pythonZip = Join-Path $runtimeRoot 'python-3.12.10-embed-amd64.zip'
    Write-Output 'Downloading portable Python 3.12.10 from python.org...'
    Invoke-WebRequest -Uri 'https://www.python.org/ftp/python/3.12.10/python-3.12.10-embed-amd64.zip' -OutFile $pythonZip
    Expand-Archive -LiteralPath $pythonZip -DestinationPath $pythonRoot -Force
}
@('python312.zip', '.', 'Lib\site-packages', 'import site') | Set-Content -LiteralPath (Join-Path $pythonRoot 'python312._pth') -Encoding ascii
if ($needOcr) {
    if (!(Test-Path -LiteralPath (Join-Path $pythonRoot 'Lib\site-packages\pip'))) {
        $pipScript = Join-Path $runtimeRoot 'get-pip.py'
        Invoke-WebRequest -Uri 'https://bootstrap.pypa.io/get-pip.py' -OutFile $pipScript
        & $pythonExe -I -s $pipScript --disable-pip-version-check
        if ($LASTEXITCODE -ne 0) { throw 'pip installation failed.' }
    }
    & $pythonExe -I -s -m pip --isolated install --disable-pip-version-check -r (Join-Path $PSScriptRoot 'requirements-ocr.txt')
    if ($LASTEXITCODE -ne 0) { throw 'Offline PP-OCR dependencies failed to install.' }
}
}
if ($needEncoder) {
    $mediaFoundation = Join-Path $env:SystemRoot 'System32\mfreadwrite.dll'
    if (!(Test-Path -LiteralPath $mediaFoundation)) {
        Write-Output 'Windows Media Foundation is missing. Add Media Feature Pack under Optional features (Windows N).'
        Start-Process 'ms-settings:optionalfeatures'
        throw 'Media Feature Pack must be enabled in Windows before recording or streaming.'
    }
    Write-Output 'Recording uses Windows Media Foundation; no external encoder is required.'
}
if ($needLive) {
$liveRoot = Join-Path $runtimeRoot 'live'
if (!(Test-Path -LiteralPath (Join-Path $liveRoot 'lighttpd.exe')) -or !(Test-Path -LiteralPath (Join-Path $liveRoot 'mediamtx.exe'))) {
    $manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'live-runtime.json') -Raw | ConvertFrom-Json
    $liveZip = Join-Path $runtimeRoot 'live-runtime-windows-x64.zip'
    Write-Output 'Downloading native lighttpd and MediaMTX components...'
    $offlineZip = @((Join-Path $projectRoot 'components\live-runtime-windows-x64.zip'),(Join-Path $projectRoot 'live-runtime-windows-x64.zip')) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if ($offlineZip) { Copy-Item -LiteralPath $offlineZip -Destination $liveZip }
    else { Invoke-WebRequest -Uri $manifest.url -OutFile $liveZip }
    if ((Get-FileHash -LiteralPath $liveZip -Algorithm SHA256).Hash -ne $manifest.sha256) { throw 'Live component archive checksum failed.' }
    Expand-Archive -LiteralPath $liveZip -DestinationPath $liveRoot -Force
}
}
Write-Output ('Runtime ready: ' + $runtimeRoot)
