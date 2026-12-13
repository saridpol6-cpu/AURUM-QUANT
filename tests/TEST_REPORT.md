# Test & Build Evidence Report — XAUUSDm Optimization & Hardening

**Date:** `2026-12-13 13:27:11 +07:00`  
**Product:** AURUM QUANT AI `v1.0.0`  
**Branch:** `hardening/v1.0.0-audit` (base `main` at `5a97572`)  
**Compiler:** `C:\Program Files\MetaTrader 5 EXNESS\MetaEditor64.exe` (`5.0.0.6410`)  
**GitHub Actions:** `NOT CONFIGURED`

## Build Verification (Real MetaEditor64)

| Artifact | Status | Result & Evidence |
|---|---|---|
| `mql5/Experts/AURUM_QUANT_AI.mq5` | **PASS** | `Result: 0 errors, 0 warnings, 3938 ms elapsed, cpu='X64 Regular'` — `build/AURUM_QUANT_AI.ex5` SHA256 `1D36DC744F8478AAC1810EDF5CC6AB47142B2FC40783490DC7226F3B8A93978A` |
| `tests/AURUM_QUANT_UnitTest.mq5` | **PASS** | `Result: 0 errors, 0 warnings, 1747 ms elapsed, cpu='X64 Regular'` — `build/AURUM_QUANT_UnitTest.ex5` SHA256 `3146463DF18F961BF7CE7E0DD571A350E1784CD31957D88C577AF47F9C4D1BC0` |

## Tests Separated by Category

### 1. Static Source Tests
- `tests/static_checks.ps1`: **PASS** (`12/12`)
- `tests/test_dd_lock_regression.ps1` (`[STATIC]`): **PASS** (`7/7`)

### 2. Mathematical / Risk Tests
- `tests/test_risk_math.ps1`: **PASS** (`9/9`)
- `tests/test_dd_lock_regression.ps1` (`[MATH]`): **PASS** (`2/2`)

### 3. Functional Tests (Simulated Logic & Contract Checks)
- `tests/test_hardening_regression.ps1`: **PASS** (`19/19`, including `MQL_TESTER` isolation & regime/pullback filters)
- `tests/test_dd_lock_regression.ps1` (`[FUNC]`): **PASS** (`9/9`)

### 4. Quantitative Backtest (Python Closed-Bar Simulation on Live MT5 `XAUUSDm` Data, `$2,000` Capital)
- **3-Month Primary (`2026-09-11 → 2026-12-11`, `200 pts`):** **PASS (`PF >= 1.50`)** — `54 trades`, Net `+$122.02 (+6.10%)`, `PF=1.683`, Max DD `$48.68 (2.27%)`
- **Prior 5-Month Holdout (`2026-04-02 → 2026-09-10`, `200 pts`):** **PASS (`PF >= 1.50`)** — `42 trades`, Net `+$120.02 (+6.00%)`, `PF=1.799`, Max DD `$38.79 (1.85%)`
- **Full 8.5-Month Combined:** `99 trades`, Net `+$276.51 (+13.83%)`, `PF=1.823`, Max DD `$49.04 (2.15%)`
- See full breakdown in `docs/BACKTEST_REPORT_2000_3M.md`.

### 5. MT5 Runtime & Broker Demo Tests
- `build/AURUM_QUANT_UnitTest.ex5` execution inside MT5 chart: **NOT RUN**
- MT5 Strategy Tester (`Every tick based on real ticks`, `$2,000`, `2026.09.13–2026.12.13`): **NOT RUN** (open MT5 terminal PID `14372` was not interrupted; updated `.ex5` & `.set` were deployed to its Data Folder)
- Exness Demo `XAUUSDm` Forward Test: **NOT RUN**
- Live Real-Account Trading: **LOCKED / NOT APPLICABLE**
