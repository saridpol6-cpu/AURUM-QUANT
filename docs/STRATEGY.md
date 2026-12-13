# Strategy Specification — AURUM QUANT AI v1.0.0

## Instrument & Timeframes
- **Instrument:** XAUUSD (auto-detected with broker suffix support, e.g. `XAUUSD`, `XAUUSDm`, `XAUUSD.a`).
- **Analysis:** `D1 → H4 → H1 → M15 → M5` using **closed bars only** (zero look-ahead).
- **Entry:** `M5` bar close evaluation.
- **Style:** Hybrid Intraday + Swing.

## Objective Structure Rules (`AQ_MarketStructure.mqh`)
- **Confirmed Swing High/Low:** Bar whose high/low exceeds `InpSwingLookback` bars (default `3`, range `2..5`) on both left and right sides; confirmed only after right-side bars close.
- **Bias:** `HH + HL` = Bullish, `LH + LL` = Bearish; else close relative to last confirmed swing.
- **BOS / CHoCH:** Closed bar `1` breaks beyond confirmed swing high/low relative to prior closed bar `2`.
- **Liquidity Sweep:** Wick beyond confirmed swing level with close back inside within the last 2 closed bars.
- **Fair Value Gap (FVG):** Three-candle gap (`low[1] > high[3]` or `high[1] < low[3]`) >= 15% of bar-2 range.
- **Order Block (OB):** Last opposing candle prior to a displacement candle (`body > 1.3 × prior body`).

## Regimes (`AQ_RegimeDetector.mqh`)
1. **`LIQ_SWEEP`:** M5/M15 liquidity sweep with RSI stretch (`<42` bullish / `>58` bearish).
2. **`VOL_BREAK`:** Bollinger width > `1.25×` 20-bar average, close outside BB, tick volume z-score > `0.8`, ADX >= `20`.
3. **`TREND`:** ADX >= `22` with aligned M5 EMA(20/50/200) stack.
4. **`RANGE_REV`:** ADX < `19` with normal/compressed Bollinger width.
5. **`NO_TRADE`:** Transitional or invalid upstream snapshots.

## NEXUS Orchestration (`AQ_NexusEngine.mqh`)
- Combines MTF structural alignment (`D1: 0.25, H4: 0.25, H1: 0.22, M15: 0.16, M5: 0.12`), M5/M15 structure events, and quantitative factor momentum (EMA, H1 EMA, ADX DI, ROC, session VWAP).
- Applies a `-0.25` conflict penalty when D1/H4 macro bias directly opposes M5 bias.
- Requires `|conviction| >= InpMinConviction` (default `0.55`). Otherwise emits **`NO_TRADE`**.

## Exits & Hybrid Take-Profit
- **Initial SL:** Anchored to `1.4 × ATR(M5)` (or swing extreme for liquidity sweeps), bounded by broker stop/freeze levels and capped at `3.5 × ATR(M5)`.
- **Hybrid TP Mode (default):** Partial close `50%` at `TP1 = 1.5R` (when both closed and remaining volumes >= `volume_min`), runner target `TP2 = 2.8R`.
- **Break-Even:** Move SL to entry ± `InpBreakEvenOffsetPts` at `0.8R`.
- **ATR Trailing:** Activate at `1.2R`, trailing by `1.0 × ATR(M5)`. SL may **only tighten**, never widen or disappear.
