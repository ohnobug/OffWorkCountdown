param([string]$LazarusDir='D:\lazarus',[string]$PythonExe='')
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$output=Join-Path $repo 'lib\tray-icon-aa'
$compiler=Join-Path $LazarusDir 'fpc\3.2.2\bin\x86_64-win64'
if (!$PythonExe) { $PythonExe=Join-Path $repo 'runtime\python\python.exe' }
Push-Location $repo
try {
    New-Item -ItemType Directory -Force -Path $output,(Join-Path $output 'units'),(Join-Path $output 'bin') | Out-Null
    # Regenerate only ignored test output. Production assets are read-only.
    & (Join-Path $repo 'assets\generate-icon.ps1') -OutputDirectory (Join-Path $output 'generated') -DiagnosticsDirectory (Join-Path $output 'frames') | Out-Null
    foreach ($name in @('clock.ico','clock.png')) {
        if ((Get-FileHash -LiteralPath (Join-Path $repo ('assets\'+$name))).Hash -ne (Get-FileHash -LiteralPath (Join-Path $output ('generated\'+$name))).Hash) {
            throw ('Generated resource differs from checked-in asset: '+$name)
        }
    }
    $resource='TRAYTEST ICON "'+(Join-Path $repo 'assets\clock.ico').Replace('\','/')+'"'
    [IO.File]::WriteAllText((Join-Path $output 'tray-test.rc'),$resource,[Text.UTF8Encoding]::new($false))
    & (Join-Path $compiler 'windres.exe') ('--preprocessor='+(Join-Path $compiler 'cpp.exe')) -i (Join-Path $output 'tray-test.rc') -o (Join-Path $output 'tray-test.res') -O res
    if ($LASTEXITCODE -ne 0) { throw 'Test icon resource compilation failed.' }
    $arguments=@('-B','-Mobjfpc','-Sh','-dOWC_TRAY_TEST_RESOURCE','-Fusrc','-Futests',
        ('-Fu'+(Join-Path $LazarusDir 'lcl\units\x86_64-win64')),('-Fu'+(Join-Path $LazarusDir 'lcl\units\x86_64-win64\win32')),
        ('-Fu'+(Join-Path $LazarusDir 'components\lazutils\lib\x86_64-win64')),('-FU'+(Join-Path $output 'units')),('-FE'+(Join-Path $output 'bin')),'tests\tray_icon_tests.lpr')
    & (Join-Path $compiler 'fpc.exe') @arguments *> (Join-Path $output 'lcl-build.log')
    if ($LASTEXITCODE -ne 0) { Get-Content -LiteralPath (Join-Path $output 'lcl-build.log') -Tail 15;throw 'LCL icon test compilation failed.' }
    & (Join-Path $output 'bin\tray_icon_tests.exe') *> (Join-Path $output 'lcl-tests.log')
    if ($LASTEXITCODE -ne 0) { Get-Content -LiteralPath (Join-Path $output 'lcl-tests.log') -Tail 15;throw 'LCL icon test failed.' }
    & $PythonExe 'tests\tray_icon_tests.py' *> (Join-Path $output 'native-tests.log')
    if ($LASTEXITCODE -ne 0) { Get-Content -LiteralPath (Join-Path $output 'native-tests.log') -Tail 15;throw 'Native DrawIconEx test failed.' }
    Get-Content -LiteralPath (Join-Path $output 'lcl-tests.log') -Tail 1
    Get-Content -LiteralPath (Join-Path $output 'native-tests.log') -Tail 1
    Write-Output 'PASS deterministic generation; production assets unchanged; no tray created.'
} finally { Pop-Location }
