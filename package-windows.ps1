param([string]$Version = '2.2.0', [switch]$SkipBuild)
& (Join-Path $PSScriptRoot 'package-release.ps1') -Version $Version -SkipBuild:$SkipBuild
