$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$bitmap = [System.Drawing.Bitmap]::new(64, 64)
$graphics = [System.Drawing.Graphics]::FromImage($bitmap)
$graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$graphics.Clear([System.Drawing.Color]::Transparent)
$brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(22, 28, 38))
$graphics.FillEllipse($brush, 1, 1, 62, 62)
$pen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(151, 233, 182), 4)
$graphics.DrawEllipse($pen, 12, 12, 40, 40)
$pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
$pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
$graphics.DrawLine($pen, 32, 20, 32, 33)
$graphics.DrawLine($pen, 32, 33, 41, 38)
$icon = [System.Drawing.Icon]::FromHandle($bitmap.GetHicon())
$stream = [System.IO.File]::Create((Join-Path $PSScriptRoot 'clock.ico'))
try { $icon.Save($stream) } finally { $stream.Dispose() }
$bitmap.Save((Join-Path $PSScriptRoot 'clock.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$icon.Dispose()
$pen.Dispose()
$brush.Dispose()
$graphics.Dispose()
$bitmap.Dispose()
