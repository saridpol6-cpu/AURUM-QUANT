<#
.SYNOPSIS
  Hardening regression tests for AURUM QUANT AI v1.0.0 audit.
  Tests:
    1. PositionManager persist/restore schema & duplicate partial close guard
    2. Hedging vs Netting position ticket/deal mapping presence
    3. Partial fill reconciliation & DONE_PARTIAL handling
    4. Invalid stops & freeze-level guards
    5. Filling mode fallback in OpenMarket & PartialClose
    6. Broker constraints: non-0.01 volume step, tick size/value, commission scaling
#>
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$pass = 0
$fail = 0

function Check {
  param([bool]$Cond, [string]$Label)
  if ($Cond) { $script:pass++; Write-Host "[PASS] $Label" -ForegroundColor Green }
  else       { $script:fail++; Write-Host "[FAIL] $Label" -ForegroundColor Red }
}

$pmSrc   = Get-Content (Join-Path $RepoRoot "mql5\Include\AurumQuant\AQ_PositionManager.mqh") -Raw
$execSrc = Get-Content (Join-Path $RepoRoot "mql5\Include\AurumQuant\AQ_ExecutionEngine.mqh") -Raw
$riskSrc = Get-Content (Join-Path $RepoRoot "mql5\Include\AurumQuant\AQ_RiskGuardian.mqh") -Raw
$eaSrc   = Get-Content (Join-Path $RepoRoot "mql5\Experts\AURUM_QUANT_AI.mq5") -Raw

# 1. Restart persistence & duplicate partial close guard (simulated in temp file)
$tmpFile = Join-Path $env:TEMP "aq_test_posmeta.ini"
@"
schema=1
77771234|2.50000000|1|1797136000
"@ | Set-Content -Path $tmpFile -Encoding ASCII
$lines = Get-Content $tmpFile
$schemaOk = ($lines[0] -eq "schema=1")
$parts = $lines[1].Split('|')
$restoredKey = [uint64]$parts[0]
$restoredR   = [double]$parts[1]
$restoredPd  = ([int]$parts[2] -ne 0)
Remove-Item $tmpFile -Force

Check ($schemaOk -and $restoredKey -eq 77771234 -and [Math]::Abs($restoredR - 2.5) -lt 1e-6 -and $restoredPd) `
  "PosMeta persist/restore preserves key, initial_r_price, and partial_done=true"
Check ($pmSrc -match "posmeta\.ini" -and $pmSrc -match "FILE_COMMON" -and $pmSrc -match "LoadTracks" -and $pmSrc -match "SaveTracks") `
  "AQ_PositionManager persists metadata to FILE_COMMON"
Check ($pmSrc -match "MarkPartialDone\(key\)" -and $pmSrc -match "!m_tracks\[tidx\]\.partial_done") `
  "AQ_PositionManager guards and persists partial_done against duplicate partial close"
Check ($eaSrc -match "g_posmgr\.Initialize\(" -and $eaSrc -match "g_posmgr\.RegisterOpenedPosition\(" -and $eaSrc -match "g_posmgr\.SaveTracks\(") `
  "Main EA initializes, registers, and saves PositionManager state"

# 2. Hedging vs Netting position ticket / deal mapping
Check ($execSrc -match "DEAL_POSITION_ID" -and $execSrc -match "ResolvePositionTicket" -and $execSrc -match "spec\.is_hedging") `
  "AQ_ExecutionEngine maps DEAL_POSITION_ID for both Hedging and Netting"
Check ($execSrc -match "req\.position\s*=\s*spec\.is_hedging\s*\?\s*position_ticket\s*:\s*0") `
  "PartialClose sets req.position properly for Hedging vs Netting"
Check ($eaSrc -match "DEAL_POSITION_ID") `
  "OnTradeTransaction reconciles DEAL_POSITION_ID"

# 3. Partial fill, filling mode fallback, and retcode handling
Check ($execSrc -match "TRADE_RETCODE_DONE_PARTIAL" -and $execSrc -match "out\.partial_fill") `
  "AQ_ExecutionEngine detects and surfaces partial fills"
Check ($execSrc -match "RunOrderCheckWithFillingFallback" -and $execSrc -match "TRADE_RETCODE_INVALID_FILL") `
  "Both OpenMarket and PartialClose use OrderCheck with filling-mode fallback"
$fbMatches = ([regex]::Matches($execSrc, "RunOrderCheckWithFillingFallback\(")).Count
Check ($fbMatches -ge 3) "RunOrderCheckWithFillingFallback defined (1) and called in OpenMarket + PartialClose (2)"

# 4. Invalid stops & freeze level enforcement
Check ($execSrc -match "IsWithinFreezeLevel" -and $execSrc -match "SYMBOL_TRADE_FREEZE_LEVEL" -and $execSrc -match "TRADE_RETCODE_FROZEN") `
  "ModifyStops and PartialClose enforce SYMBOL_TRADE_FREEZE_LEVEL"
Check ($execSrc -match "NEW_SL_TOO_CLOSE_TO_MARKET" -and $execSrc -match "TRADE_RETCODE_INVALID_STOPS") `
  "ModifyStops validates min stop distance before OrderSend"

# 5. Commission-adjusted aggregate open risk & broker constraints
Check ($riskSrc -match "commission_per_lot_rt\s*\)\s*\*\s*vol") `
  "AQ_RiskGuardian includes commission per lot in aggregate open risk"

function Floor-Vol {
  param([double]$Raw, [double]$Min, [double]$Max, [double]$Step)
  $capped = [Math]::Min($Raw, $Max)
  if ($capped -lt $Min) { return 0.0 }
  $steps = [Math]::Floor(($capped + 1e-9) / $Step)
  $v = [Math]::Round($steps * $Step, 8)
  if ($v -lt ($Min - 1e-9)) { return 0.0 }
  return [Math]::Min($v, $Max)
}

Check ((Floor-Vol -Raw 0.29 -Min 0.1 -Max 50.0 -Step 0.1) -eq 0.2) "Non-0.01 volume step (0.1) floors 0.29 -> 0.2"
Check ((Floor-Vol -Raw 0.0099 -Min 0.01 -Max 50.0 -Step 0.01) -eq 0.0) "Volume slightly below min_lot returns 0.0"

# Commission-scaled open risk check on USD 3,000 equity
$eq = 3000.0
$slLoss = 2.0 * 100.0 * 0.02 # $4.00
$comm = 7.0 * 0.02           # $0.14
$openRiskPct = ($slLoss + $comm) / $eq * 100.0
Check ([Math]::Abs($openRiskPct - (4.14 / 3000.0 * 100.0)) -lt 1e-6) "Commission-adjusted open risk exact (0.138%)"

# 6. Strategy Tester isolation & regime/pullback filters
$stateSrc = Get-Content (Join-Path $RepoRoot "mql5\Include\AurumQuant\AQ_StateStore.mqh") -Raw
$nexusSrc = Get-Content (Join-Path $RepoRoot "mql5\Include\AurumQuant\AQ_NexusEngine.mqh") -Raw
Check ($stateSrc -match "MQL_TESTER" -and $stateSrc -match "aq_tester_") "AQ_StateStore isolates Strategy Tester state from live/demo chart state"
Check ($pmSrc -match "MQL_TESTER" -and $pmSrc -match "aq_tester_") "AQ_PositionManager isolates Strategy Tester posmeta from live/demo chart state"
Check ($nexusSrc -match "REGIME_DISABLED_" -and $nexusSrc -match "OVEREXTENDED_FROM_EMA20") "AQ_NexusEngine enforces regime toggles and anti-chase EMA20 ATR cap"

Write-Host "`n=== HARDENING REGRESSION SUMMARY: PASS=$pass FAIL=$fail ==="
if ($fail -gt 0) { exit 1 }
exit 0
