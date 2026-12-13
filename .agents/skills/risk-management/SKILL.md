---
name: risk-management
description: Broker-aware cash risk, position sizing, portfolio exposure, drawdown controls and safe order execution for leveraged trading.
---

# Risk Management

## Objective

Bound intended risk, detect when the risk budget is infeasible and stop trading safely when limits are reached.

## Position sizing

Preferred method:
1. Define account-currency cash risk budget.
2. Determine entry and stop prices on valid tick increments.
3. Use broker tick size/value and profit calculation in account currency (e.g. `OrderCalcProfit`) to estimate loss for one lot from entry to stop.
4. Divide cash risk by one-lot loss.
5. Apply volume step/min/max constraints without increasing risk.
6. Recalculate risk at normalized volume.
7. Include commission and plausible slippage buffer.
8. If minimum lot exceeds risk budget, skip trade.

Do not assume pip value, contract size, tick value, account currency or leverage.

## Risk gates

- Per-trade risk cap.
- Aggregate open risk across all symbols and correlated positions.
- Maximum daily loss based on a clearly defined equity/balance baseline.
- Maximum total drawdown and equity floor.
- Maximum open positions, lots, margin usage and symbol concentration.
- Spread/volatility/news/market-closed execution guards.
- Loss-streak or cooldown controls only if specified and tested.
- Emergency stop and manual kill switch.

## Drawdown measurement

Specify:
- baseline (start-of-day equity, balance or high-water mark);
- realized vs floating P/L;
- deposits/withdrawals treatment;
- server-day boundary and timezone;
- whether commissions/swaps are included;
- hard halt behavior and reset conditions.

## Portfolio risk

Do not sum independent per-trade percentages when positions are correlated. Track scenario exposure and common-factor concentration (USD, rates, risk-on/off, crypto beta). Define maximum combined risk before enabling simultaneous symbols.

## Execution safety

- A stop loss is not a guaranteed maximum loss; gaps and slippage can exceed it.
- Verify stop distance and freeze level.
- Do not retry non-idempotent order submissions blindly.
- Reconcile actual fills and open positions before retry.
- On unknown order state, pause and query terminal state rather than duplicate.
- Keep risk controls independent of the signal engine.

## Forbidden defaults

No martingale, grid recovery, averaging down, hidden multiplier, unbounded hedge or automatic risk escalation. Any exception requires explicit specification and separate risk approval; this library defaults to rejection.
