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
$installedFfmpeg = Get-Command ffmpeg.exe -ErrorAction SilentlyContinue
if ($installedFfmpeg -and !(Test-Path -LiteralPath (Join-Path $runtimeRoot 'ffmpeg.exe'))) {
    Copy-Item -LiteralPath $installedFfmpeg.Source -Destination (Join-Path $runtimeRoot 'ffmpeg.exe')
    $ffprobePath = Join-Path (Split-Path -Parent $installedFfmpeg.Source) 'ffprobe.exe'
    if (Test-Path -LiteralPath $ffprobePath) { Copy-Item -LiteralPath $ffprobePath -Destination (Join-Path $runtimeRoot 'ffprobe.exe') }
}
if (!(Test-Path -LiteralPath (Join-Path $runtimeRoot 'ffmpeg.exe'))) {
    $ffmpegZip = Join-Path $runtimeRoot 'ffmpeg-release-essentials.zip'
    $ffmpegExtract = Join-Path $runtimeRoot 'ffmpeg-download'
    Write-Output 'Downloading FFmpeg from the provider linked by ffmpeg.org...'
    Invoke-WebRequest -Uri 'https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip' -OutFile $ffmpegZip
    $hashResponse = Invoke-WebRequest -Uri 'https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip.sha256' -UseBasicParsing
    $publishedHash = if ($hashResponse.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($hashResponse.Content) } else { [string]$hashResponse.Content }
    $hashMatch = [regex]::Match($publishedHash,'[a-fA-F0-9]{64}')
    if (!$hashMatch.Success -or (Get-FileHash -LiteralPath $ffmpegZip -Algorithm SHA256).Hash -ne $hashMatch.Value) { throw 'FFmpeg archive checksum failed.' }
    Expand-Archive -LiteralPath $ffmpegZip -DestinationPath $ffmpegExtract -Force
    $ffmpegFile = Get-ChildItem -LiteralPath $ffmpegExtract -Filter ffmpeg.exe -Recurse | Select-Object -First 1
    if (!$ffmpegFile) { throw 'FFmpeg download did not contain the encoder.' }
    Copy-Item -LiteralPath $ffmpegFile.FullName -Destination (Join-Path $runtimeRoot 'ffmpeg.exe')
    $ffprobeFile = Join-Path $ffmpegFile.DirectoryName 'ffprobe.exe'
    if (Test-Path -LiteralPath $ffprobeFile) { Copy-Item -LiteralPath $ffprobeFile -Destination (Join-Path $runtimeRoot 'ffprobe.exe') }
}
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
