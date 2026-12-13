# Risk Management — AURUM QUANT AI v1.0.0

## Non-Negotiable Prohibitions
- **NO Martingale**
- **NO Grid recovery**
- **NO Averaging down**
- **NO Recovery lot escalation**
- **NO Unbounded hedging or automatic risk escalation**

## Position Sizing (`AQ_RiskGuardian.mqh`)
1. Effective risk percentage = `min(InpRiskPerTradePct, InpRiskHardCeilingPct)` (default `0.25%`, hard ceiling `0.50%`).
2. Cash risk budget = `AccountInfoDouble(ACCOUNT_EQUITY) × effective_risk_pct / 100`.
3. One-lot loss is calculated using broker `OrderCalcProfit` from entry to SL + `InpSlippageBufferPts` + `InpCommissionPerLotRT` (fallback: broker `tick_size`/`tick_value`).
4. Raw volume = `cash_budget / one_lot_loss`.
5. Volume is **floored** to `SYMBOL_VOLUME_STEP` (`CAQSymbolAdapter::FloorVolume`). Rounding **never increases risk**.
6. If floored volume `< SYMBOL_VOLUME_MIN` or exceeds `risk_hard_ceiling_pct`, the trade is **skipped** (`MIN_LOT_EXCEEDS_RISK`).

## Hard Pre-Trade Gates
Every new order must pass all gates sequentially:
1. Manual kill switch (`InpKillSwitch == false`)
2. Live-account authorization lock (`REAL` accounts require `InpAllowLiveTrading = true` **AND** exact phrase `ENABLE_LIVE_TRADING_AURUM`)
3. Terminal/account/EA automated trading permissions & `SYMBOL_TRADE_MODE_FULL`
4. Daily drawdown stop (`2.0%` from persisted server-day starting equity)
5. Total drawdown stop (`6.0%` from persisted equity high-water mark)
6. Signal validity & spread / `spread ÷ ATR(M5)` guards
7. Duplicate `setup_id` prevention & M5 cooldown (`3` bars default)
8. Maximum simultaneous positions (`2` hedging / `1` netting)
9. Stop/freeze level validation & minimum R:R (`1.5` default)
10. Hard-capped cash risk & broker-safe volume floor
11. Aggregate open risk cap (`0.75%` default)
12. `OrderCalcMargin` check (required margin <= 85% of free margin)

## Restart Safety
Daily and high-water-mark equity anchors, lockout flags, `last_setup_id`, and `last_entry_bar_time` are persisted to `FILE_COMMON\AURUM_QUANT\..._state.ini` scoped by account login, symbol, and Magic Number. Restarting MT5 or the VPS does **not** reset a triggered drawdown lockout.
