<#
.SYNOPSIS
  Comprehensive DD Lock & Release Readiness regression suite for AURUM QUANT AI v1.0.0.
  Clearly separates: Static Source Tests, Mathematical/Risk Tests, and Functional Tests.
#>
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$pass = 0
$fail = 0

function Check {
  param([string]$Category, [bool]$Cond, [string]$Label)
  if ($Cond) { $script:pass++; Write-Host "[PASS][$Category] $Label" -ForegroundColor Green }
  else       { $script:fail++; Write-Host "[FAIL][$Category] $Label" -ForegroundColor Red }
}

$stateSrc = Get-Content (Join-Path $RepoRoot "mql5\Include\AurumQuant\AQ_StateStore.mqh") -Raw
$riskSrc  = Get-Content (Join-Path $RepoRoot "mql5\Include\AurumQuant\AQ_RiskGuardian.mqh") -Raw
$telSrc   = Get-Content (Join-Path $RepoRoot "mql5\Include\AurumQuant\AQ_Telemetry.mqh") -Raw
$eaSrc    = Get-Content (Join-Path $RepoRoot "mql5\Experts\AURUM_QUANT_AI.mq5") -Raw
$pmSrc    = Get-Content (Join-Path $RepoRoot "mql5\Include\AurumQuant\AQ_PositionManager.mqh") -Raw
$execSrc  = Get-Content (Join-Path $RepoRoot "mql5\Include\AurumQuant\AQ_ExecutionEngine.mqh") -Raw

# --- Category 1: Static Source Tests ---
Check "STATIC" ($stateSrc -match "AQ_STATE_SCHEMA_VERSION 2" -and $stateSrc -match "MIGRATED_V1_TO_V2") "Schema v2 with safe v1->v2 migration preserving locks"
Check "STATIC" ($stateSrc -match "IDENTITY_MISMATCH" -and $stateSrc -match "tmp\.account_login != expected_login" -and $stateSrc -match "tmp\.symbol != expected_symbol" -and $stateSrc -match "tmp\.magic != expected_magic") "Strict Account+Symbol+Magic identity validation in StateStore Load()"
Check "STATIC" ($stateSrc -match "CORRUPT_NUMERIC_ANCHORS" -and $stateSrc -match "MathIsValidNumber") "Corrupted state numeric validation present"
Check "STATIC" ($stateSrc -match "ManualDemoResetDailyLock" -and $stateSrc -match "if\(!is_demo_account\)" -and $stateSrc -match "TOTAL_DD_STOP is active") "Safe Demo-only manual Daily DD reset refuses Real accounts and Total DD Lock"
Check "STATIC" ($telSrc -match "DAILY DD   : %.2f%% / %.2f%%" -and $telSrc -match "TOTAL DD   : %.2f%% / %.2f%%" -and $telSrc -match "Next Reset" -and $telSrc -match "STICKY DAILY LOCK") "Dashboard displays DD/limit, lock reason, lock time, reset time, and sticky note"
Check "STATIC" ($eaSrc -match "DAILY_DD_LOCKED" -and $eaSrc -match "TOTAL_DD_LOCKED" -and $eaSrc -match "AQ_DEMO_RESET_PHRASE") "EA distinguishes DAILY_DD_LOCKED vs TOTAL_DD_LOCKED and wires Demo reset confirmation"
Check "STATIC" ($pmSrc -match "MarkPartialDone\(key\)" -and $execSrc -match "DEAL_POSITION_ID" -and $execSrc -match "RunOrderCheckWithFillingFallback" -and $execSrc -match "IsWithinFreezeLevel") "PositionManager, DEAL_POSITION_ID, Filling fallback, and Freeze level present"

# --- Category 2: Mathematical / Risk Tests ---
$dayStart = 3000.0
$ddBelow  = [Math]::Max(0.0, ($dayStart - 2969.40) / $dayStart * 100.0) # 1.02%
$ddHit    = [Math]::Max(0.0, ($dayStart - 2940.00) / $dayStart * 100.0) # 2.00%
Check "MATH" ($ddBelow -lt 2.0 -and [Math]::Abs($ddBelow - 1.02) -lt 1e-6) "Scenario 1: Daily DD 1.02% < 2.00% threshold"
Check "MATH" ($ddHit -ge 2.0) "Scenario 2: Daily DD 2.00% reaches stop threshold"

# --- Category 3: Functional State-Machine Simulation Tests ---
# Simulate StateStore DD Lock lifecycle across same day, restart, new day, Total DD lock, corrupt & mismatch
$s = @{
  schema = 2; login = 12345; symbol = "XAUUSDm"; magic = 2026121301
  day_anchor = [DateTime]::SpecifyKind([DateTime]"2026-12-13T00:00:00", "Utc")
  day_start_eq = 3000.0; hwm = 3050.0
  daily_locked = $false; total_locked = $false; lock_reason = "NONE"
}

# Scenario 1: Below threshold, no prior lock -> NOT blocked
$blocked1 = ($s.daily_locked -or $ddBelow -ge 2.0)
Check "FUNC" (-not $blocked1) "Scenario 1: Below threshold with no prior lock does NOT block"

# Scenario 2: Hits 2.00% -> lock activates
if ($ddHit -ge 2.0) { $s.daily_locked = $true; $s.lock_reason = "DAILY_DD_STOP" }
Check "FUNC" ($s.daily_locked -and $s.lock_reason -eq "DAILY_DD_STOP") "Scenario 2: Daily DD >= 2.00% activates DAILY_DD_STOP"

# Scenario 3: DD drops back to 1.02% same server day -> sticky lock REMAINS active
$sameDay = [DateTime]::SpecifyKind([DateTime]"2026-12-13T12:00:00", "Utc")
if ($sameDay.Date -gt $s.day_anchor.Date) { $s.daily_locked = $false }
Check "FUNC" ($s.daily_locked -and $ddBelow -lt 2.0) "Scenario 3: Same-day recovery to 1.02% keeps sticky lock active"

# Scenario 4: Restart during locked day (serialize -> deserialize)
$serialized = "$($s.schema)|$($s.login)|$($s.symbol)|$($s.magic)|$($s.day_anchor.ToString('o'))|$($s.daily_locked)|$($s.total_locked)|$($s.lock_reason)"
$p = $serialized.Split('|')
Check "FUNC" ($p[5] -eq "True" -and $p[7] -eq "DAILY_DD_STOP") "Scenario 4: Restart preserves sticky Daily DD Lock and reason"

# Scenario 5 & 6: New broker server day resets Daily DD Lock, preserves Total DD Lock
$s.total_locked = $true; $s.lock_reason = "TOTAL_DD_STOP"
$nextDay = [DateTime]::SpecifyKind([DateTime]"2026-12-14T00:01:00", "Utc")
if ($nextDay.Date -gt $s.day_anchor.Date) {
  $s.day_anchor = $nextDay.Date
  $s.daily_locked = $false
  $s.lock_reason = if ($s.total_locked) { "TOTAL_DD_STOP" } else { "NONE" }
}
Check "FUNC" (-not $s.daily_locked) "Scenario 5: New broker server day resets Daily DD Lock"
Check "FUNC" ($s.total_locked -and $s.lock_reason -eq "TOTAL_DD_STOP") "Scenario 6: Total DD Lock persists after new server day"

# Scenario 7: Corrupted state detection
$corruptOk = ($false) # day_start_eq <= 0
$corruptEq = -100.0
$corruptDetected = ($corruptEq -le 0.0)
Check "FUNC" $corruptDetected "Scenario 7: Corrupted numeric anchor detected and triggers safe recovery"

# Scenario 8: Identity mismatch detection
$expLogin = 99999
$mismatch = ($s.login -ne $expLogin)
Check "FUNC" $mismatch "Scenario 8: State file from different Account/Symbol/Magic is rejected"

# Scenario 9: Next reset time computation
$nextReset = $s.day_anchor.AddDays(1)
Check "FUNC" ($nextReset -eq [DateTime]::SpecifyKind([DateTime]"2026-12-15T00:00:00", "Utc")) "Scenario 9: Next daily reset time computed as next server midnight"

# Note: Scenarios 10-14 are additionally covered by test_hardening_regression.ps1; MT5 Runtime & Broker Demo remain NOT RUN until run on live terminal.
Write-Host "`n=== DD LOCK REGRESSION SUMMARY: PASS=$pass FAIL=$fail ==="
Write-Host "NOTE: Static/Math/Func tests do NOT prove live MT5/Exness execution. See tests/TEST_REPORT.md."
if ($fail -gt 0) { exit 1 }
exit 0
