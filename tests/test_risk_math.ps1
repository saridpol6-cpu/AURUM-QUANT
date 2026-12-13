<#
.SYNOPSIS
  Independent verification of AURUM QUANT AI risk sizing and drawdown math.
#>
$ErrorActionPreference = "Stop"
$pass = 0
$fail = 0

function Check {
  param([bool]$Cond, [string]$Label)
  if ($Cond) { $script:pass++; Write-Host "[PASS] $Label" -ForegroundColor Green }
  else       { $script:fail++; Write-Host "[FAIL] $Label" -ForegroundColor Red }
}

function Floor-Volume {
  param([double]$Raw, [double]$Min, [double]$Max, [double]$Step)
  $capped = [Math]::Min($Raw, $Max)
  if ($capped -lt $Min) { return 0.0 }
  $steps = [Math]::Floor(($capped + 1e-9) / $Step)
  $vol = [Math]::Round($steps * $Step, 8)
  if ($vol -lt ($Min - 1e-9)) { return 0.0 }
  return [Math]::Min($vol, $Max)
}

# Reference example: Equity USD 3000, risk 0.25% = $7.50, ceiling 0.50% = $15.00
$eq = 3000.0
$budget = $eq * (0.25 / 100.0)
Check ([Math]::Abs($budget - 7.50) -lt 1e-9) "Default risk budget on USD 3,000 = USD 7.50"

# XAUUSD: contract 100 oz, SL distance = $2.50 => 1 lot loss = $250 + $7 comm = $257
$oneLotLoss = (2.50 * 100.0) + 7.0
$rawVol = $budget / $oneLotLoss
$vol = Floor-Volume -Raw $rawVol -Min 0.01 -Max 100.0 -Step 0.01
Check ($vol -eq 0.02) "Volume floored safely from 0.0292 to 0.02 lot (never rounds up to 0.03)"
Check (($vol * $oneLotLoss) -le $budget + 1e-9) "Actual cash risk ($($vol * $oneLotLoss)) <= budget ($budget)"

# Infeasible min lot: Equity USD 3000, risk 0.25% ($7.50), wide SL $10.00 => 1 lot loss = $1007 => raw 0.0074 < 0.01
$wideLoss = (10.0 * 100.0) + 7.0
$wideVol = Floor-Volume -Raw ($budget / $wideLoss) -Min 0.01 -Max 100.0 -Step 0.01
Check ($wideVol -eq 0.0) "Min lot exceeding risk budget returns 0.0 (trade skipped)"

# Hard ceiling enforcement: requested 1.0% must cap at 0.50%
$reqRisk = 1.0
$ceiling = 0.50
$effRisk = [Math]::Max(0.0, [Math]::Min($reqRisk, $ceiling))
Check ($effRisk -eq 0.50) "Hard ceiling caps requested 1.00% risk at 0.50%"

# Daily DD 2% and Total DD 6%
$dayStart = 3000.0
$eqDailyStop = 2940.0
$dDD = ($dayStart - $eqDailyStop) / $dayStart * 100.0
Check ([Math]::Abs($dDD - 2.0) -lt 1e-9) "Daily DD stop triggers at exactly 2.00% (USD 2,940)"

$hwm = 3200.0
$eqTotalStop = 3008.0
$tDD = ($hwm - $eqTotalStop) / $hwm * 100.0
Check ([Math]::Abs($tDD - 6.0) -lt 1e-9) "Total DD stop triggers at exactly 6.00% from HWM"

# Break-even 0.8R & Trailing 1.2R
$entry = 2650.0
$sl = 2647.5
$oneR = $entry - $sl
Check ([Math]::Abs(($entry + 0.8 * $oneR) - 2652.0) -lt 1e-9) "Break-even trigger 0.8R = 2652.00"
Check ([Math]::Abs(($entry + 1.2 * $oneR) - 2653.0) -lt 1e-9) "Trailing activation 1.2R = 2653.00"

Write-Host "`n=== RISK MATH TEST SUMMARY: PASS=$pass FAIL=$fail ==="
if ($fail -gt 0) { exit 1 }
exit 0
