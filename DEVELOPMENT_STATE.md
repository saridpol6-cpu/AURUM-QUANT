# Development State

**Product:** AURUM QUANT AI  
**Version:** `1.0.0` (Hardened, Fresh-Tester Fix & XAUUSDm `$2,000` Optimized)  
**Updated:** `2026-12-13 14:19:49 +07:00`  
**Repository:** `https://github.com/saridpol6-cpu/AURUM-QUANT`  
**Active Branch:** `hardening/v1.0.0-audit` (base `main` at `5a97572`; commits `00d0ef1`, `9091561`, `288a101`, `eeca138`)  
**GitHub Actions:** `NOT CONFIGURED`  
**Pull Request:** https://github.com/saridpol6-cpu/AURUM-QUANT/pull/new/hardening/v1.0.0-audit (not merged)  
**Live Trading Status:** **LOCKED** (`InpAllowLiveTrading=false`, requires explicit `ENABLE_LIVE_TRADING_AURUM` on Real accounts)

## Completed Work
- Modular native MQL5 EA (`mql5/Experts/AURUM_QUANT_AI.mq5` + 12 headers under `mql5/Include/AurumQuant/`).
- Hardening (`00d0ef1`): `CAQPositionManager` persistent `initial_r_price` & `partial_done`, `DEAL_POSITION_ID` hedging/netting mapping, `OrderCheck` + filling-mode fallback in `OpenMarket` & `PartialClose`, `SYMBOL_TRADE_FREEZE_LEVEL`, commission-adjusted aggregate risk, and regression suite.
- DD Lock audit (`9091561`): `CAQStateStore` schema v2 with strict `Account + Symbol + Magic` identity validation, numeric sanity checks, lock timestamps, `NextDailyResetTime()`, Demo-only `ManualDemoResetDailyLock()`, enhanced dashboard, and `tests/test_dd_lock_regression.ps1`.
- XAUUSDm `$2,000` optimization (`288a101`): per-regime enable toggles, optional H1 EMA align, anti-chase EMA20 ATR cap (`1.80 ATR`), `presets/AURUM_QUANT_AI_XAUUSDm_2000_Optimized.set`, and `docs/BACKTEST_REPORT_2000_3M.md`.
- Strategy Tester fresh-state fix (`eeca138`): `MQL_TESTER` clears prior `aq_tester_*` files and starts fresh on every tester run (prevents stale future-date DD locks blocking 0-trade backtests), plus fixed sticky-note clipping on dashboard.
- Documentation sync: updated bilingual `README.md`, `CHANGELOG.md`, and `DEVELOPMENT_STATE.md` for seamless handoff to another Windows PC.

## Build & Test Status
- `AURUM_QUANT_AI.mq5` (`MetaEditor64 5.0.0.6410`): **PASS** (`0 errors, 0 warnings`, SHA256 `720F73C8671D84A81EB4476273F1C19D8951A5E668D5ED889D92791746A26DFF`)
- `AURUM_QUANT_UnitTest.mq5` (`MetaEditor64 5.0.0.6410`): **PASS** (`0 errors, 0 warnings`, SHA256 `B6861A77C610C400A17EE1A10B37BDB9B8905E894C1558ED56DFF304C77698E0`)
- `static_checks.ps1`: **PASS (`12/12`)**
- `test_risk_math.ps1`: **PASS (`9/9`)**
- `test_hardening_regression.ps1`: **PASS (`19/19`)**
- `test_dd_lock_regression.ps1`: **PASS (`18/18`)**
- Python closed-bar backtest (`$2,000`, `XAUUSDm`, `200 pts` spread): 3M `PF=1.683`, 5M holdout `PF=1.799`, 8.5M `PF=1.823`
- MT5 Strategy Tester native tick run & Exness Demo forward test: **PENDING / NOT RUN** (ready for user execution in MT5)

## Continue on Another Windows PC
```powershell
git clone https://github.com/saridpol6-cpu/AURUM-QUANT.git
cd AURUM-QUANT
git checkout hardening/v1.0.0-audit
powershell -ExecutionPolicy Bypass -File .\scripts\build.ps1
```
Then copy `build\AURUM_QUANT_AI.ex5` → `MQL5\Experts\` and `presets\AURUM_QUANT_AI_XAUUSDm_2000_Optimized.set` → `MQL5\Presets\` / `MQL5\Profiles\Tester\`, refresh Navigator, and run Strategy Tester (`XAUUSDm`, `M5`, Deposit `2000`, `Every tick based on real ticks`) or Demo forward test.
