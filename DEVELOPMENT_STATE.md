# Development State

**Product:** AURUM QUANT AI  
**Version:** `1.0.0` (Optimized XAUUSDm + Hardening)  
**Updated:** `2026-12-13 13:27:11 +07:00`  
**Repository:** `https://github.com/saridpol6-cpu/AURUM-QUANT`  
**Active Branch:** `hardening/v1.0.0-audit` (base `main` at `5a97572`; prior commits `00d0ef1`, `9091561`)  
**GitHub Actions:** `NOT CONFIGURED`  
**Live Trading Status:** **LOCKED** (`InpAllowLiveTrading=false`, requires explicit `ENABLE_LIVE_TRADING_AURUM` on Real accounts)

## Completed Work
- Pulled live `XAUUSDm` specs (`spread=200 pts`, `digits=3`, `vol=[0.01..200.0]`) and 50,000 M5 + M15/H1/H4/D1 bars from the open Exness Demo MT5 terminal.
- Diagnosed real journal CSV (`aq_414610690_XAUUSDm_2026121301_journal.csv`) and confirmed Strategy Tester runs were sharing `FILE_COMMON` files with chart runs, plus `LIQ_SWEEP` / `RANGE_REV` regimes caused negative expectancy.
- Isolated Strategy Tester `FILE_COMMON` paths (`aq_tester_...`) via `MQLInfoInteger(MQL_TESTER)` in `AQ_StateStore.mqh` and `AQ_PositionManager.mqh`.
- Added per-regime toggles, optional H1 EMA50/200 alignment filter, and anti-chase EMA20 ATR cap (`1.80 ATR`) in `AQ_NexusEngine.mqh` and `AURUM_QUANT_AI.mq5`.
- Created `presets/AURUM_QUANT_AI_XAUUSDm_2000_Optimized.set` and recorded full 3-month (`$2,000` capital) + 5-month holdout + stress + Monte Carlo report in `docs/BACKTEST_REPORT_2000_3M.md`.
- Deployed compiled `.ex5` and `.set` files to local MT5 Data Folder (`53785E099C927DB68A545C249CDBCE06`) for immediate MT5 Strategy Tester verification.

## Build & Test Status
- `AURUM_QUANT_AI.mq5` (`MetaEditor64 5.0.0.6410`): **PASS** (`0 errors, 0 warnings`, SHA256 `1D36DC744F8478AAC1810EDF5CC6AB47142B2FC40783490DC7226F3B8A93978A`)
- `AURUM_QUANT_UnitTest.mq5` (`MetaEditor64 5.0.0.6410`): **PASS** (`0 errors, 0 warnings`, SHA256 `3146463DF18F961BF7CE7E0DD571A350E1784CD31957D88C577AF47F9C4D1BC0`)
- Python 3M Backtest (`$2,000`, `200 pts` spread): **PASS** (`PF=1.683 >= 1.50`, Net `+$122.02`, Max DD `$48.68 / 2.27%`)
- Python 5M Prior Holdout (`$2,000`, `200 pts` spread): **PASS** (`PF=1.799 >= 1.50`, Net `+$120.02`, Max DD `$38.79 / 1.85%`)
- Static / Risk Math / Hardening / DD Lock PowerShell suites: **PASS**
- MT5 Strategy Tester native tick backtest & Exness Demo forward test: **NOT RUN**
