<#
.SYNOPSIS
  Static audit checks for AURUM QUANT AI MQL5 source files.
#>
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$Files = @()
$Files += Get-ChildItem (Join-Path $RepoRoot "mql5") -Recurse -Include "*.mq5","*.mqh"
$Files += Get-ChildItem (Join-Path $RepoRoot "tests") -Recurse -Include "*.mq5"

$pass = 0
$fail = 0

function Check-Result {
  param([bool]$Cond, [string]$Msg)
  if ($Cond) {
    $script:pass++
    Write-Host "[PASS] $Msg" -ForegroundColor Green
  } else {
    $script:fail++
    Write-Host "[FAIL] $Msg" -ForegroundColor Red
  }
}

$allContent = ($Files | ForEach-Object { Get-Content $_.FullName -Raw }) -join "`n"
$codeOnly = ($Files | ForEach-Object {
  Get-Content $_.FullName | Where-Object {
    $_ -notmatch "^\s*//" -and
    $_ -notmatch "^\s*#property\s+description" -and
    $_ -notmatch "^\s*input\s+group\s+"
  }
}) -join "`n"

Check-Result ($Files.Count -ge 13) "Found $($Files.Count) MQL5 source/header files (>=13)"
Check-Result ($codeOnly -notmatch "(?i)\b(martingale|grid_recovery|averaging_down)\b") "No martingale/grid/averaging-down identifiers in code"
Check-Result ($allContent -notmatch "(?i)C:\\Users\\|E:\\AntigravityEA\\") "No hard-coded local absolute paths in MQL5"
Check-Result ($allContent -notmatch "(?i)(password|api_key|secret_key|investor_password)\s*=\s*""[^""]+""") "No hardcoded secrets in MQL5"
Check-Result ($allContent -match "AQ_LIVE_AUTH_PHRASE") "Explicit live-account authorization phrase present"
Check-Result ($allContent -match "OrderCalcProfit") "Broker-aware OrderCalcProfit sizing present"
Check-Result ($allContent -match "OrderCalcMargin") "Pre-trade OrderCalcMargin check present"
Check-Result ($allContent -match "OrderCheck") "Pre-send OrderCheck present"
Check-Result ($allContent -match "OnTradeTransaction") "OnTradeTransaction reconciliation present"
Check-Result ($allContent -match "IndicatorRelease") "IndicatorRelease cleanup present"
Check-Result ($allContent -match "FLOOR|FloorVolume") "Volume floor rounding (never increases risk) present"
Check-Result ($allContent -match "FILE_COMMON") "Portable FILE_COMMON state persistence used"

Write-Host "`n=== STATIC CHECK SUMMARY: PASS=$pass FAIL=$fail ==="
if ($fail -gt 0) { exit 1 }
exit 0
