# EA Test Matrix

## Functional and broker tests

- [ ] Initialization with valid symbol and account.
- [ ] Initialization with unavailable/invalid symbol.
- [ ] Symbol suffix/prefix and nonstandard digits/tick size.
- [ ] Minimum lot exceeds risk budget → trade skipped.
- [ ] Volume step rounding does not increase risk.
- [ ] Stop/freeze-level rejection handled.
- [ ] Invalid filling mode handled.
- [ ] Insufficient margin handled.
- [ ] Market closed / off quotes / requote / connection loss.
- [ ] Partial fill and actual volume reconciliation.
- [ ] Duplicate tick/signal does not duplicate order.
- [ ] Netting vs hedging behavior matches specification.
- [ ] EA restart restores state safely.
- [ ] Manual position intervention handled according to policy.
- [ ] Daily loss and max drawdown gates halt new entries.
- [ ] Emergency stop blocks new trades and handles open risk per specification.
- [ ] Indicator handle failure and insufficient history handled.
- [ ] Missing/stale/invalid ML inference triggers safe fallback.

## Quant tests

- [ ] No-trade and simple strategy baseline.
- [ ] In-sample / validation / untouched out-of-sample.
- [ ] Realistic spread, commission, swap and slippage.
- [ ] Cost stress scenarios.
- [ ] Walk-forward.
- [ ] Parameter neighborhood stability.
- [ ] Regime and time-block breakdown.
- [ ] Monte Carlo or block bootstrap with method disclosed.
- [ ] Multiple-testing/selection-bias disclosure.
- [ ] Python-vs-MQL5 signal parity (if Python research is used).
- [ ] Report trade list reconciles with summary statistics.

## Operations tests

- [ ] VPS CPU/RAM/disk use measured during peak test.
- [ ] No unbounded logs, loops, retries or memory growth.
- [ ] Terminal reconnect and Windows reboot behavior tested.
- [ ] Telegram/API outage does not block trade/risk logic.
- [ ] Credentials absent from source, logs and Git history.
- [ ] Backup, rollback and kill switch tested.
