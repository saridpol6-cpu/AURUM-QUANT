---
name: backtesting-validation
description: MT5 Strategy Tester and quantitative validation: realistic costs, chronological splits, walk-forward, Monte Carlo and reproducible reports.
---

# Backtesting & Optimization

## Objective

Determine whether a strategy has robust evidence of positive expectancy after realistic trading costs. Backtests are diagnostic evidence, not guarantees.

## Test design

- Freeze strategy rules before the final out-of-sample test.
- Use chronological train/validation/test splits; never random-shuffle time-series labels.
- Use real ticks when available and relevant; record tester model and data quality.
- Record symbol specification, spread model, commission, swap, slippage assumptions, deposit, leverage, execution mode and date range.
- Include warm-up periods and avoid using future bars in features.
- Use identical signal definitions between Python research and MQL5 EA; test parity.

## Required comparisons

- No-trade baseline.
- Simple non-optimized baseline.
- Candidate strategy.
- Cost-stress scenarios (higher spread, commission, slippage).
- Regime/time-block slices.
- Parameter neighborhood / stability analysis.

## Metrics

Report at minimum:
- net and gross profit;
- profit factor and payoff ratio;
- expectancy per trade and in R;
- trade count and exposure/time in market;
- max equity drawdown and max balance drawdown;
- recovery factor;
- average win/loss and largest loss;
- consecutive losses;
- monthly/quarterly return dispersion;
- spread/commission/swap contribution;
- long/short and session/regime breakdown.

Do not use win rate alone. A high profit factor on a tiny sample is not persuasive.

## Validation methods

- Holdout out-of-sample period untouched during tuning.
- Walk-forward: optimize only on each training window, evaluate on the next unseen window.
- Monte Carlo: resample trade sequence or block returns while preserving relevant dependence; state method and assumptions.
- Parameter stability: prefer broad stable regions over a sharp isolated optimum.
- Multiple testing: disclose number of configurations/trials and control selection bias.
- Sensitivity: stress spread, slippage, delay, missed fills and broker symbol properties.

## Optimization policy

- Define parameter ranges and rationale before running.
- Prefer a small, interpretable search space.
- Do not maximize net profit only.
- Use constraints on drawdown, sample size, stability and cost robustness.
- Do not report in-sample optimization results as expected live performance.
- Keep final test data sealed until model/parameters are frozen.

## MT5-specific verification

- Verify test dates and symbol history actually loaded.
- Inspect tester Journal and EA Experts logs.
- Confirm order counts and trade list reconcile with the report.
- Check whether the EA uses current-bar values, spread assumptions and execution behavior consistently.
- Re-run selected candidate on exact release `.mq5` and `.set`.
- Archive HTML/XML report, journal, set file, tester config and source hash.

## Report language

Use: `passed under specified test conditions`, `not validated`, `insufficient sample`, or `evidence inconclusive`. Never say “profitable” as a guarantee.
