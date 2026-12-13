# Test & Build Evidence Report — Release Readiness & DD Lock

**Date:** `2026-12-13 12:45:16 +07:00`  
**Product:** AURUM QUANT AI `v1.0.0`  
**Branch:** `hardening/v1.0.0-audit` (base `main` at `5a97572`)  
**Compiler:** `C:\Program Files\MetaTrader 5 EXNESS\MetaEditor64.exe` (`5.0.0.6410`)  
**GitHub Actions:** `NOT CONFIGURED`

## Build Verification (Real MetaEditor64)

| Artifact | Status | Result & Evidence |
|---|---|---|
| `mql5/Experts/AURUM_QUANT_AI.mq5` | **PASS** | `Result: 0 errors, 0 warnings, 5066 ms elapsed, cpu='X64 Regular'` — `build/AURUM_QUANT_AI.ex5` SHA256 `F88C24677BD1653F32B0400380C925F275B623D8257212F3AD594A31266E4AA2` |
| `tests/AURUM_QUANT_UnitTest.mq5` | **PASS** | `Result: 0 errors, 0 warnings, 1921 ms elapsed, cpu='X64 Regular'` — `build/AURUM_QUANT_UnitTest.ex5` SHA256 `0650B8927C20259099CEFD969FC1BC15E41E19BC70343876718BC97D81C55865` |

## Tests Separated by Category

### 1. Static Source Tests
| Suite | Status | Result |
|---|---|---|
| `tests/static_checks.ps1` | **PASS** | `PASS=12 FAIL=0` |
| `tests/test_dd_lock_regression.ps1` (`[STATIC]`) | **PASS** | `PASS=7 FAIL=0` |

### 2. Mathematical / Risk Tests
| Suite | Status | Result |
|---|---|---|
| `tests/test_risk_math.ps1` | **PASS** | `PASS=9 FAIL=0` |
| `tests/test_dd_lock_regression.ps1` (`[MATH]`) | **PASS** | `PASS=2 FAIL=0` |

### 3. Functional Tests (Simulated Logic & Contract Checks)
| Suite | Status | Result |
|---|---|---|
| `tests/test_hardening_regression.ps1` | **PASS** | `PASS=16 FAIL=0` |
| `tests/test_dd_lock_regression.ps1` (`[FUNC]`) | **PASS** | `PASS=9 FAIL=0` |

> **Honesty Note:** Static, Mathematical, and Functional PowerShell tests do **not** prove live MT5/Exness execution.

### 4. MT5 Runtime Tests
| Test | Status | Reason |
|---|---|---|
| `build/AURUM_QUANT_UnitTest.ex5` on MT5 chart | **NOT RUN** | Requires executing script inside a logged-in MT5 terminal with XAUUSDm symbol specs |

### 5. Broker Demo & Strategy Tester Tests
| Test | Status | Reason |
|---|---|---|
| Strategy Tester (Real ticks / IS / Val / OOS / Walk-forward) | **NOT RUN** | `%APPDATA%\MetaQuotes\Terminal` broker history is inaccessible from this isolated environment |
| Exness Demo `XAUUSDm` Forward Test | **NOT RUN** | Requires live Exness Demo terminal session |
| Live Real-Account Trading | **LOCKED / NOT APPLICABLE** | Hard-locked by default (`InpAllowLiveTrading=false` + auth phrase required) |
