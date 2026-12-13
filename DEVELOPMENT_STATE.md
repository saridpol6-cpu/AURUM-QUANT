# Development State

**Product:** AURUM QUANT AI  
**Version:** `1.0.0` (Release Readiness, Hardening & DD Lock Correction)  
**Updated:** `2026-12-13 12:45:16 +07:00`  
**Repository:** `https://github.com/saridpol6-cpu/AURUM-QUANT`  
**Active Branch:** `hardening/v1.0.0-audit` (base `main` at `5a97572`; prior hardening commit `00d0ef1`)  
**GitHub Actions:** `NOT CONFIGURED`  
**Live Trading Status:** **LOCKED** (`InpAllowLiveTrading=false`, requires explicit `ENABLE_LIVE_TRADING_AURUM` on Real accounts)

## Completed Work
- Initial V1.0.0 implementation on `main` (`5a97572`).
- Hardening pass (`00d0ef1`): `CAQPositionManager` persistence, `CAQExecutionEngine` `DEAL_POSITION_ID` mapping + `OrderCheck` filling fallback + freeze-level checks, `CAQRiskGuardian` commission-adjusted risk, regression suite.
- DD Lock & Release Readiness pass (`hardening/v1.0.0-audit`):
  - Root cause confirmed: sticky `daily_dd_locked` persists across same server day & restarts by design; previous `AQ_StateStore::Load()` lacked identity validation (`login`/`symbol`/`magic`), numeric sanity validation, lock timestamps, and lock-reason persistence; old dashboard only displayed generic `DD_LOCKED`.
  - Upgraded `AQ_StateStore` to schema v2 (safe v1→v2 migration preserving locks), strict identity scoping, corrupt-state validation, `NextDailyResetTime()`, `now_srv <= 0` guard, and explicit Demo-only `ManualDemoResetDailyLock()`.
  - Upgraded `AQ_Telemetry` dashboard to show `DAILY DD: X.XX% / Y.YY% [LOCKED/UNLOCKED]`, `TOTAL DD: X.XX% / Y.YY% [LOCKED/UNLOCKED]`, Lock Reason, Lock Time, Next Reset (server time), Server Date/Time, and explicit sticky-lock note.
  - Added DD Lock lifecycle tests in `AURUM_QUANT_UnitTest.mq5` and `tests/test_dd_lock_regression.ps1`.
  - Updated `quality/RELEASE_GATES.md` with honest V1.0.0 statuses.

## Build & Test Status
- `AURUM_QUANT_AI.mq5` (`MetaEditor64 5.0.0.6410`): **PASS** (`0 errors, 0 warnings, 5066 ms`, SHA256 `F88C24677BD1653F32B0400380C925F275B623D8257212F3AD594A31266E4AA2`)
- `AURUM_QUANT_UnitTest.mq5` (`MetaEditor64 5.0.0.6410`): **PASS** (`0 errors, 0 warnings, 1921 ms`, SHA256 `0650B8927C20259099CEFD969FC1BC15E41E19BC70343876718BC97D81C55865`)
- Static Source Tests (`static_checks.ps1` + DD Lock `[STATIC]`): **PASS**
- Mathematical/Risk Tests (`test_risk_math.ps1` + DD Lock `[MATH]`): **PASS**
- Functional Tests (`test_hardening_regression.ps1` + DD Lock `[FUNC]`): **PASS**
- MT5 Runtime Tests (`AURUM_QUANT_UnitTest.ex5` on terminal): **NOT RUN**
- Strategy Tester (Real ticks / IS / Val / OOS / Walk-forward): **NOT RUN**
- Exness Demo Broker Tests (`XAUUSDm`): **NOT RUN**

## Next Actions (Exness Demo Validation)
1. Deploy `build/AURUM_QUANT_AI.ex5` and `build/AURUM_QUANT_UnitTest.ex5` to MT5 Exness Demo (`MQL5\Experts\` and `MQL5\Scripts\`).
2. Run `AURUM_QUANT_UnitTest.ex5` on `XAUUSDm` M5 and inspect Experts tab for all `[PASS]`.
3. Verify the enhanced dashboard on `XAUUSDm` M5 shows accurate `DAILY DD`, `TOTAL DD`, `Lock Reason`, `Lock Time`, `Next Reset`, and `Server Time`.
4. Confirm sticky Daily DD Lock survives MT5 restart on the same server day and clears only at next broker server day while Total DD Lock persists.
5. Run Strategy Tester (*Every tick based on real ticks*) across IS, Validation, and untouched OOS windows with realistic spread, commission, and slippage.
6. Keep PR unmerged until review and Demo validation complete. Live trading remains **LOCKED**.
