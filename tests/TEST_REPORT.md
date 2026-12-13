# Test & Build Evidence Report — Hardening Audit

**Date:** `2026-12-13 11:52:27 +07:00`  
**Product:** AURUM QUANT AI `v1.0.0` (Audit & Hardening)  
**Branch:** `hardening/v1.0.0-audit`  
**Compiler:** `C:\Program Files\MetaTrader 5 EXNESS\MetaEditor64.exe` (`5.0.0.6410`)

## Summary Matrix

| Check / Gate | Status | Evidence |
|---|---|---|
| Compile `AURUM_QUANT_AI.mq5` | **PASS** | `Result: 0 errors, 0 warnings, 3324 ms elapsed, cpu='X64 Regular'` — `build/AURUM_QUANT_AI.ex5` SHA256 `B8F585D9A31E00AEAC451CBF8639CA83FDD90881B8C609B055F7BF50BAD1C7BB` |
| Compile `AURUM_QUANT_UnitTest.mq5` | **PASS** | `Result: 0 errors, 0 warnings, 1801 ms elapsed, cpu='X64 Regular'` — `build/AURUM_QUANT_UnitTest.ex5` SHA256 `1BD6D8545637817EC8181585F8EDB0987FD16511983FBB87E58A98A41A632040` |
| Static Source Audit (`tests/static_checks.ps1`) | **PASS** | `PASS=12 FAIL=0` |
| Independent Risk & DD Math (`tests/test_risk_math.ps1`) | **PASS** | `PASS=9 FAIL=0` |
| Hardening Regression Tests (`tests/test_hardening_regression.ps1`) | **PASS** | `PASS=16 FAIL=0` (restart `posmeta.ini`, duplicate partial close guard, `DEAL_POSITION_ID` mapping, partial fill detection, `OrderCheck` filling fallback, freeze/stop levels, commission-adjusted open risk, non-0.01 volume step) |
| Runtime MQL5 Unit Test (`AURUM_QUANT_UnitTest.ex5`) | **NOT RUN** | Requires executing script inside a logged-in MT5 terminal with XAUUSD symbol specs |
| MT5 Strategy Tester (Real Ticks / OOS / Walk-forward) | **NOT RUN** | `%APPDATA%\MetaQuotes\Terminal` broker history is not accessible from this isolated build environment |
| Exness Demo Forward Test | **NOT RUN** | Requires live connection to an Exness Demo account |
| Live Real-Account Trading | **LOCKED / NOT APPLICABLE** | Hard-locked by default (`InpAllowLiveTrading=false` + auth phrase required) |

## Exact Commands Executed
```powershell
powershell -ExecutionPolicy Bypass -File "E:\AntigravityEA\AURUM-QUANT\scripts\build.ps1"
powershell -ExecutionPolicy Bypass -File "E:\AntigravityEA\AURUM-QUANT\tests\static_checks.ps1"
powershell -ExecutionPolicy Bypass -File "E:\AntigravityEA\AURUM-QUANT\tests\test_risk_math.ps1"
powershell -ExecutionPolicy Bypass -File "E:\AntigravityEA\AURUM-QUANT\tests\test_hardening_regression.ps1"
```
