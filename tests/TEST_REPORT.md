# Test & Build Evidence Report

**Date:** `2026-12-13 11:34:15 +07:00`  
**Product:** AURUM QUANT AI `v1.0.0`  
**Compiler:** `C:\Program Files\MetaTrader 5 EXNESS\MetaEditor64.exe` (`5.0.0.6380`)

## Summary Matrix

| Check / Gate | Status | Evidence |
|---|---|---|
| Compile `AURUM_QUANT_AI.mq5` | **PASS** | `Result: 0 errors, 0 warnings, 3636 ms elapsed, cpu='X64 Regular'` — `build/AURUM_QUANT_AI.ex5` SHA256 `D48E9EE7CF23C1B00053E68D90F68D1ABC0225621428D603F38991AEC013BFAF` |
| Compile `AURUM_QUANT_UnitTest.mq5` | **PASS** | `Result: 0 errors, 0 warnings, 1204 ms elapsed, cpu='X64 Regular'` — `build/AURUM_QUANT_UnitTest.ex5` SHA256 `9EF1FE3895573FE82E4187BB437BD1250FBD5F1D408A2E84E18D610F81CF3924` |
| Static Source Audit (`tests/static_checks.ps1`) | **PASS** | `PASS=12 FAIL=0` (file count, forbidden patterns, no hardcoded paths/secrets, live lock, `OrderCalcProfit`, `OrderCalcMargin`, `OrderCheck`, `OnTradeTransaction`, `IndicatorRelease`, `FloorVolume`, `FILE_COMMON`) |
| Independent Risk & DD Math (`tests/test_risk_math.ps1`) | **PASS** | `PASS=9 FAIL=0` (USD 3,000 example budget `$7.50`, floor `0.02` lot, min-lot skip, `0.50%` hard ceiling, `2.0%` daily DD, `6.0%` total DD, `0.8R` BE, `1.2R` trail) |
| Runtime MQL5 Unit Test (`AURUM_QUANT_UnitTest.ex5`) | **NOT RUN** | Requires executing script inside a logged-in MT5 terminal with XAUUSD symbol specs |
| MT5 Strategy Tester (Real Ticks / OOS / Walk-forward) | **NOT RUN** | `%APPDATA%\MetaQuotes\Terminal` broker history is not accessible from the isolated build environment |
| Demo Forward Test (Target Broker) | **NOT RUN** | Requires live connection to an Exness Demo account |
| Live Real-Account Trading | **LOCKED / NOT APPLICABLE** | Hard-locked by default (`InpAllowLiveTrading=false` + auth phrase required) |

## Exact Commands Executed
```powershell
powershell -ExecutionPolicy Bypass -File "E:\AntigravityEA\AURUM-QUANT\scripts\build.ps1"
powershell -ExecutionPolicy Bypass -File "E:\AntigravityEA\AURUM-QUANT\tests\static_checks.ps1"
powershell -ExecutionPolicy Bypass -File "E:\AntigravityEA\AURUM-QUANT\tests\test_risk_math.ps1"
```
