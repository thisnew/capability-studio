<#
  Package the capability layer (system + capabilities) into one zip.
  ASCII-only on purpose: Windows PowerShell 5.1 reads non-BOM scripts as ANSI,
  so Chinese literals inside .ps1 would be corrupted. Paths are matched by prefix.

  Usage:
    powershell -ExecutionPolicy Bypass -File .\00_系统\打包.ps1
    powershell -ExecutionPolicy Bypass -File .\00_系统\打包.ps1 -Out D:\pack.zip
#>
param(
  [string]$Out = ""
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$date = Get-Date -Format 'yyyyMMdd'
if (-not $Out) { $Out = Join-Path $root ("capability-pack_" + $date + ".zip") }

$sysDir = Get-ChildItem -LiteralPath $root -Directory | Where-Object { $_.Name -like '00_*' } | Select-Object -First 1
$capDir = Get-ChildItem -LiteralPath $root -Directory | Where-Object { $_.Name -like '10_*' } | Select-Object -First 1
if (-not $sysDir -or -not $capDir) { throw "Cannot locate 00_* or 10_* directories under $root" }

$stage = Join-Path ([System.IO.Path]::GetTempPath()) ("cap_" + $date + "_" + [guid]::NewGuid().ToString('N').Substring(0, 6))
New-Item -ItemType Directory -Force -Path $stage | Out-Null
Copy-Item -LiteralPath $sysDir.FullName -Destination $stage -Recurse -Force
Copy-Item -LiteralPath $capDir.FullName -Destination $stage -Recurse -Force

$manifestPath = Join-Path $sysDir.FullName 'manifest.json'
$manifest = Get-Content -Raw -Encoding UTF8 -LiteralPath $manifestPath | ConvertFrom-Json

$lines = @(
  "Capability Pack v$($manifest.version)"
  "Built: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
  "Modules: $($manifest.capabilities.Count)"
  "Entry: 00_*/02_*.md (startup protocol) or 00_*/03_*.md (cold-start prompt)"
)
[System.IO.File]::WriteAllLines((Join-Path $stage 'VERSION.txt'), $lines, (New-Object System.Text.UTF8Encoding($false)))

if (Test-Path -LiteralPath $Out) { Remove-Item -LiteralPath $Out -Force }
Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $Out -Force
Remove-Item -LiteralPath $stage -Recurse -Force

$size = (Get-Item -LiteralPath $Out).Length
Write-Host "OK -> $Out ($([math]::Round($size / 1KB, 1)) KB, $($manifest.capabilities.Count) modules)"
