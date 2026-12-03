param([string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference = 'Stop'
$source = Join-Path $ProjectRoot 'assets\share\page.html'
$target = Join-Path $ProjectRoot 'src\sharepage_html.inc'
# This is a build-time source generator. The native executable embeds the page
# and does not load HTML files, Python, a browser engine or network assets.
$lines = [IO.File]::ReadAllLines($source,[Text.Encoding]::UTF8)
$parts = foreach ($line in $lines) { "'" + $line.Replace("'","''") + "'+#10" }
$content = "const SharePageTemplate =`n" + ($parts -join "+`n") + ";`n"
if (!(Test-Path -LiteralPath $target) -or [IO.File]::ReadAllText($target,[Text.Encoding]::UTF8) -cne $content) {
    [IO.File]::WriteAllText($target,$content,[Text.UTF8Encoding]::new($false))
}
