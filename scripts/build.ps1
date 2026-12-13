<#
.SYNOPSIS
  Portable MetaEditor64 CLI build script for AURUM QUANT AI.
.DESCRIPTION
  Compiles AURUM_QUANT_AI.mq5 and AURUM_QUANT_UnitTest.mq5 using the local
  MetaEditor64 compiler. Never fabricates .ex5 files.
#>
param(
  [string]$MetaEditorPath = "",
  [string]$OutDir = "build"
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$MqlRoot = Join-Path $RepoRoot "mql5"
$EaSource = Join-Path $MqlRoot "Experts\AURUM_QUANT_AI.mq5"
$TestSource = Join-Path $RepoRoot "tests\AURUM_QUANT_UnitTest.mq5"
$BuildDir = Join-Path $RepoRoot $OutDir

if (-not (Test-Path $BuildDir)) {
  New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null
}

# Auto-detect MetaEditor64 if not provided
if ([string]::IsNullOrWhiteSpace($MetaEditorPath)) {
  $candidates = @(
    "C:\Program Files\MetaTrader 5 EXNESS\MetaEditor64.exe",
    "C:\Program Files\MetaTrader 5\MetaEditor64.exe",
    "C:\Program Files (x86)\MetaTrader 5\MetaEditor64.exe"
  )
  foreach ($c in $candidates) {
    if (Test-Path $c) { $MetaEditorPath = $c; break }
  }
}

if ([string]::IsNullOrWhiteSpace($MetaEditorPath) -or -not (Test-Path $MetaEditorPath)) {
  Write-Host "ERROR: MetaEditor64.exe not found. Pass -MetaEditorPath explicitly." -ForegroundColor Red
  exit 1
}

$meVer = (Get-Item $MetaEditorPath).VersionInfo.ProductVersion
Write-Host "MetaEditor64: $MetaEditorPath (v$meVer)" -ForegroundColor Cyan

function Invoke-MqlCompile {
  param(
    [string]$Source,
    [string]$LogName
  )
  $logPath = Join-Path $BuildDir $LogName
  if (Test-Path $logPath) { Remove-Item $logPath -Force }
  $ex5Path = [System.IO.Path]::ChangeExtension($Source, ".ex5")
  if (Test-Path $ex5Path) { Remove-Item $ex5Path -Force }

  Write-Host "Compiling: $Source"
  $proc = Start-Process -FilePath $MetaEditorPath `
    -ArgumentList "/compile:`"$Source`"", "/include:`"$MqlRoot`"", "/log:`"$logPath`"" `
    -Wait -PassThru -NoNewWindow

  Start-Sleep -Milliseconds 300
  if (-not (Test-Path $logPath)) {
    Write-Host "ERROR: Compile log was not created: $logPath" -ForegroundColor Red
    return 1
  }

  $logText = Get-Content $logPath -Raw -Encoding Unicode
  if ([string]::IsNullOrWhiteSpace($logText)) {
    $logText = Get-Content $logPath -Raw
  }
  Write-Host "--- $LogName ---"
  Write-Host $logText

  if (Test-Path $ex5Path) {
    $destEx5 = Join-Path $BuildDir (Split-Path -Leaf $ex5Path)
    Copy-Item $ex5Path $destEx5 -Force
    $hash = (Get-FileHash $destEx5 -Algorithm SHA256).Hash
    Write-Host "[PASS] Built $destEx5 (SHA256: $hash)" -ForegroundColor Green
  } else {
    Write-Host "[FAIL] .ex5 not generated for $Source" -ForegroundColor Red
    return 1
  }

  if ($logText -match "Result:\s*0 errors,\s*0 warnings") {
    return 0
  } elseif ($logText -match "Result:\s*0 errors") {
    Write-Host "[WARN] Compiled with warnings." -ForegroundColor Yellow
    return 0
  } else {
    Write-Host "[FAIL] Compile errors detected." -ForegroundColor Red
    return 1
  }
}

$rc1 = Invoke-MqlCompile -Source $EaSource -LogName "compile_ea.log"
$rc2 = Invoke-MqlCompile -Source $TestSource -LogName "compile_unittest.log"

if ($rc1 -ne 0 -or $rc2 -ne 0) {
  exit 1
}
Write-Host "All builds completed." -ForegroundColor Green
exit 0
