param([string]$Version = '2.0.1', [switch]$SkipBuild)
$ErrorActionPreference = 'Stop'
if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw '版本格式需要为 2.0.0 这样的数字。' }
Push-Location $PSScriptRoot
try {
    if (!$SkipBuild) { & '.\build.ps1' -Test }
    $releasePath = Join-Path $PSScriptRoot ('dist\v' + $Version)
    $stagePath = Join-Path $releasePath ('windows-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $stagePath -Force | Out-Null
    Copy-Item -LiteralPath '.\bin\OffWorkCountdown.exe' -Destination $stagePath
    Copy-Item -LiteralPath '.\docs\使用说明.html' -Destination $stagePath
    $quickStart = @'
桌面倒计时与收入 · Windows 版

1. 先把 ZIP 全部解压，再双击 OffWorkCountdown.exe。
2. 打开“使用说明.html”，可离线查看带布局配图的操作教程。
3. 设置中填写开始、结束、午休开始和休息时长、日薪与工作日。
4. 右键托盘时钟图标可打开设置、调整位置或退出。
5. 调整模式中拖动卡片，右键卡片打开浮动面板，调透明度后点“保存”。
6. 浮动面板标题和空白处也可以拖动；靠近屏幕边缘会自动向内展开。

金额前缀和所有标签都可以在“文字”页面修改或清空。
本包仅适用于 Windows 64 位。
'@
    Set-Content -LiteralPath (Join-Path $stagePath '先看这里.txt') -Value $quickStart -Encoding utf8
    $hashes = foreach ($name in @('OffWorkCountdown.exe','使用说明.html','先看这里.txt')) {
        $digest = (Get-FileHash -LiteralPath (Join-Path $stagePath $name) -Algorithm SHA256).Hash.ToLowerInvariant()
        $digest + '  ' + $name
    }
    Set-Content -LiteralPath (Join-Path $stagePath 'SHA256SUMS.txt') -Value $hashes -Encoding utf8
    $zipPath = Join-Path $releasePath ('OffWorkCountdown-' + $Version + '-windows-x64.zip')
    Compress-Archive -Path (Join-Path $stagePath '*') -DestinationPath $zipPath -CompressionLevel Optimal -Force
    Copy-Item -LiteralPath (Join-Path $stagePath 'OffWorkCountdown.exe') -Destination $releasePath -Force
    Copy-Item -LiteralPath (Join-Path $stagePath '使用说明.html') -Destination $releasePath -Force
    Write-Output $zipPath
} finally { Pop-Location }
