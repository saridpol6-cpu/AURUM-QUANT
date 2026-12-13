# Development State

**Product:** AURUM QUANT AI  
**Version:** `1.0.0`  
**Updated:** `2026-12-13 11:34:15 +07:00`  
**Repository:** `https://github.com/saridpol6-cpu/AURUM-QUANT`  
**Branch:** `main`  
**Live Trading Status:** **LOCKED** (`InpAllowLiveTrading=false`, requires explicit `ENABLE_LIVE_TRADING_AURUM` on Real accounts)

## Completed Work
- Full modular native MQL5 EA implemented under `mql5/Experts/AURUM_QUANT_AI.mq5` and `mql5/Include/AurumQuant/` (12 headers + 1 EA + 1 MQL5 unit test script).
- Portable MetaEditor64 CLI compiler script (`scripts/build.ps1`) verified on `C:\Program Files\MetaTrader 5 EXNESS\MetaEditor64.exe` (`5.0.0.6380`).
- Demo `.set` presets created under `presets/`.
- Static audit (`tests/static_checks.ps1`) passed `12/12`.
- Independent risk & DD math verification (`tests/test_risk_math.ps1`) passed `9/9`.
- Bilingual `README.md`, English `CHANGELOG.md`, and `docs/` (`ARCHITECTURE.md`, `STRATEGY.md`, `RISK_MANAGEMENT.md`, `TEST_PLAN.md`) completed.
- Evidence report recorded in `tests/TEST_REPORT.md`.

## Build & Test Status
- `AURUM_QUANT_AI.mq5` compile: **PASS** (`0 errors, 0 warnings`, SHA256 `D48E9EE7CF23C1B00053E68D90F68D1ABC0225621428D603F38991AEC013BFAF`)
- `AURUM_QUANT_UnitTest.mq5` compile: **PASS** (`0 errors, 0 warnings`, SHA256 `9EF1FE3895573FE82E4187BB437BD1250FBD5F1D408A2E84E18D610F81CF3924`)
- Static source checks: **PASS** (`12/12`)
- Independent risk math checks: **PASS** (`9/9`)
- MT5 Strategy Tester backtest: **NOT RUN** (sandboxed environment has no direct access to user `%APPDATA%\MetaQuotes\Terminal` broker history/login)
- Live/Demo forward test: **NOT RUN** (requires user MT5 Demo account session)

## Known Issues / Limitations
- External macro/news calendar data is unavailable in native-only mode; `AQ_MacroContext` honestly reports `UNKNOWN`.
- No ML model is bundled because no validated training dataset/pipeline exists in the repository; all decisions are deterministic and explainable.
- Partial close at TP1 requires `close_vol >= volume_min` and `remain_vol >= volume_min`; otherwise the EA safely skips partial close and relies on BE + ATR trailing.

## Next Actions (Continuation Guide)
1. Clone `https://github.com/saridpol6-cpu/AURUM-QUANT` on the target Windows MT5 PC.
2. Run `powershell -ExecutionPolicy Bypass -File .\scripts\build.ps1` to confirm clean build.
3. Run `AURUM_QUANT_UnitTest.ex5` on an XAUUSD chart and inspect the Experts log.
4. Run MT5 Strategy Tester (Every tick based on real ticks) across In-Sample, Validation, and untouched Out-of-Sample periods with realistic spread/commission/slippage.
5. Attach `AURUM_QUANT_AI.ex5` with `presets\AURUM_QUANT_AI_Demo_Default.set` to an Exness Demo XAUUSD M5 chart for forward validation.
6. Only consider live authorization after all Release Gates (`quality/RELEASE_GATES.md`) pass with evidence.
