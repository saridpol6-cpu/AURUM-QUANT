# Test Plan — AURUM QUANT AI v1.0.0

## Completed Automated Checks
1. **Clean MetaEditor64 Build (`scripts/build.ps1`)** — `AURUM_QUANT_AI.mq5` and `AURUM_QUANT_UnitTest.mq5` must compile with `0 errors, 0 warnings`. (**PASS**)
2. **Static Source Audit (`tests/static_checks.ps1`)** — verify forbidden patterns absent, no hardcoded local paths/secrets, required broker/risk/cleanup APIs present. (**PASS 12/12**)
3. **Independent Risk & DD Math (`tests/test_risk_math.ps1`)** — verify USD 3,000 example sizing, floor rounding, min-lot skip, ceiling cap, daily/total DD stops, BE `0.8R`, trailing `1.2R`. (**PASS 9/9**)

## Pending Terminal / Broker Validation (MUST run before live approval)
1. **Runtime Unit Test:** Execute `build/AURUM_QUANT_UnitTest.ex5` on an MT5 XAUUSD chart and verify all `[PASS]` entries in the Experts tab.
2. **Strategy Tester (In-Sample / Validation / Out-of-Sample):**
   - Model: *Every tick based on real ticks* (Exness XAUUSD/XAUUSDm history).
   - Realistic spread, round-turn commission (`$7/lot` or actual account spec), swap, and slippage stress.
   - Verify no look-ahead bias, parameter neighborhood stability, and comparison against a no-trade/simple baseline.
   - Record date ranges, modelling quality, trade count, net/gross profit, profit factor, expectancy (R), max equity/balance DD, and recovery factor.
3. **Functional Edge-Case Verification:**
   - Auto-detection of symbol suffixes (`XAUUSDm`, `XAUUSD.a`, etc.)
   - Real-account `LIVE_LOCKED` block verification
   - Min-lot infeasible skip (`MIN_LOT_EXCEEDS_RISK`)
   - Duplicate tick/signal suppression & M5 cooldown
   - MT5/VPS restart recovery of DD anchors & lockouts
   - Hedging vs netting account behavior
   - Partial close at TP1 (`1.5R`), BE (`0.8R`), and ATR trailing (`1.2R`)
4. **Demo Forward Test:** Run on target Exness Demo account with `presets/AURUM_QUANT_AI_Demo_Default.set` for a pre-defined duration/sample size before considering live authorization.
