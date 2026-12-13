---
name: forex-institutional-research
description: Evidence-based Forex market research and conversion of institutional market concepts into objective, testable strategy rules.
---

# Forex Strategy & Institutional Trading Research

## Objective

Convert market observations into falsifiable trading hypotheses. Do not imply access to institutional order flow or proprietary data unless the source is actually available.

## Research dimensions

- Market regime: trend, range, volatility expansion/contraction, transition.
- Structure: swing highs/lows, break of structure, change of character, range boundaries.
- Liquidity hypotheses: equal highs/lows, prior session extremes, stops clustered around obvious levels.
- Execution context: spread, depth if available, volatility, session, rollover and news.
- Multi-timeframe context: higher-timeframe bias, intermediate structure, execution timeframe.
- Costs: spread, commission, swaps, slippage, latency, rejected/partial fills.
- Macro/news: event calendar and instrument-specific drivers, only when verified.

## Operationalize concepts

Every term must have a measurable definition. Example:
- Swing high: a bar whose high exceeds the highs of N bars on both sides; confirm only after the right-side bars close.
- BOS: close beyond a previously confirmed swing level by a defined buffer.
- Liquidity sweep: price trades beyond a confirmed level and closes back inside within a specified number of bars.
- Displacement: candle body/range or ATR-normalized movement exceeds a predeclared threshold.
- Fair value gap: exact three-candle inequality and minimum size in ticks/ATR.
- Session: broker-server timestamps mapped to UTC with daylight-saving handling; do not hardcode local clock assumptions.

These are candidate definitions, not universal truths. Select parameters before testing and report sensitivity.

## Hypothesis protocol

For each hypothesis state:
1. Mechanism: why might the pattern persist after costs?
2. Prediction: what measurable outcome should occur?
3. Conditions: instrument, session, regime and timeframe.
4. Invalidation: what evidence would disprove it?
5. Baseline: no-trade and a simple conventional strategy.
6. Data: source, resolution, missingness, timezone and quality.
7. Costs: spread/commission/swap/slippage assumptions.
8. Sample: trade count and confidence interval expectations.

## Institutional terminology caution

- Public price charts do not reveal the full order book, dealer inventory, stop orders or actual institutional intent.
- Tick volume is not centralized FX volume.
- Open interest is venue/product-specific and often unavailable for OTC spot FX/CFDs.
- COT data is delayed and aggregated; it is not an intraday entry trigger by itself.
- SMC/ICT labels do not establish predictive value. Treat them as feature definitions to test.
- Do not infer a market maker's intent from a single candle or liquidity sweep.

## Strategy research output

Produce `RESEARCH.md` and a rule table with:
- feature name and formula;
- timeframe and bar alignment;
- signal timing;
- parameter chosen before test;
- expected direction/effect;
- failure modes;
- source/data lineage.

Do not optimize on all available history and then call it a backtest. Reserve unseen data.
