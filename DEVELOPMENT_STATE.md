# Development State

**Product:** AURUM QUANT AI  
**Version:** `1.0.0` (Hardening Audit)  
**Updated:** `2026-12-13 11:52:27 +07:00`  
**Repository:** `https://github.com/saridpol6-cpu/AURUM-QUANT`  
**Active Branch:** `hardening/v1.0.0-audit` (branched from `main` at `5a97572`; PR pending review, **not merged**)  
**Live Trading Status:** **LOCKED** (`InpAllowLiveTrading=false`, requires explicit `ENABLE_LIVE_TRADING_AURUM` on Real accounts)

## Completed Work
- V1.0.0 initial implementation on `main` (`5a97572`).
- Audit & Hardening on `hardening/v1.0.0-audit`:
  - `CAQPositionManager`: `FILE_COMMON` persist/restore for `initial_r_price` and `partial_done` scoped by `Account + Symbol + Magic + Position ID/Ticket`, duplicate-registration guard, and closed-track pruning.
  - `CAQExecutionEngine`: `ResolvePositionTicket` via `DEAL_POSITION_ID` for Hedging & Netting, `RunOrderCheckWithFillingFallback` for both `OpenMarket` & `PartialClose`, `IsWithinFreezeLevel` and min-stop checks, `AQ_RetcodeToString`, and `partial_fill` tracking.
  - `CAQRiskGuardian`: commission-adjusted `EstimateOpenRiskPct` and safer tick-value fallback guards.
  - `AURUM_QUANT_AI.mq5`: integrated `g_posmgr.Initialize`, `RegisterOpenedPosition`, `SaveTracks`, and `DEAL_POSITION_ID` transaction logging.
  - Added regression coverage in `tests/AURUM_QUANT_UnitTest.mq5` and `tests/test_hardening_regression.ps1`.

## Build & Test Status
- `AURUM_QUANT_AI.mq5` compile (`MetaEditor64 5.0.0.6410`): **PASS** (`0 errors, 0 warnings`, SHA256 `B8F585D9A31E00AEAC451CBF8639CA83FDD90881B8C609B055F7BF50BAD1C7BB`)
- `AURUM_QUANT_UnitTest.mq5` compile (`MetaEditor64 5.0.0.6410`): **PASS** (`0 errors, 0 warnings`, SHA256 `1BD6D8545637817EC8181585F8EDB0987FD16511983FBB87E58A98A41A632040`)
- Static source checks (`tests/static_checks.ps1`): **PASS** (`12/12`)
- Independent risk math (`tests/test_risk_math.ps1`): **PASS** (`9/9`)
- Hardening regression suite (`tests/test_hardening_regression.ps1`): **PASS** (`16/16`)
- Runtime MQL5 UnitTest on MT5 chart: **NOT RUN**
- MT5 Strategy Tester (Real ticks / OOS / Walk-forward): **NOT RUN**
- Exness Demo forward test: **NOT RUN**

## Remaining Checks Required on Exness Demo
1. Verify `AURUM_QUANT_UnitTest.ex5` runs on XAUUSD/XAUUSDm and logs all `[PASS]` lines.
2. Open a Demo position, restart MT5, and confirm `posmeta.ini` restores exact `initial_r_price` and `partial_done` without triggering duplicate partial closes.
3. Verify partial fill, `INVALID_FILL` fallback, stop/freeze level handling, and `DEAL_POSITION_ID` logging against actual Exness Demo execution.
4. Run Strategy Tester (real ticks, spread + commission + slippage) across IS/Validation/OOS windows before approving any PR merge or live deployment.
