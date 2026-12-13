# EA Development Factory Workflow

## Worker roles

1. **Research Analyst** — turns a market idea into falsifiable hypotheses and cites data/source limitations.
2. **Strategy Architect** — defines exact entry/exit, regime, invalidation, time and cost rules.
3. **MQL5 Engineer** — implements native MQL5 modules and broker-aware execution.
4. **Risk Engineer** — independently reviews exposure, sizing, stops, drawdown and failure modes.
5. **Quant Validator** — designs data splits, baselines, out-of-sample and robustness tests.
6. **Build & Release Engineer** — compiles, runs tester, packages `.mq5`, `.mqh`, `.ex5`, `.set`, reports and manifest.

One agent may fill multiple roles in a small project, but the Risk Engineer and Quant Validator must review independently of the strategy author.

## Stage 0 — Intake and baseline preservation

Deliverables: `PROJECT_BRIEF.md`, baseline inventory, environment manifest.

Capture:
- Broker/server and account type (demo/real), base currency and leverage.
- Exact symbol name(s), contract size, tick size/value, digits, volume min/max/step, stops/freeze levels, execution/filling modes, swaps, commission and trading sessions.
- MT5 terminal build, MetaEditor version/path, Windows version, VPS RAM/CPU/storage.
- Timeframes, strategy style, risk budget, max positions/exposure, allowed order types.
- Whether Python/ML is allowed at runtime or only offline training.
- Explicit execution authorization: read-only / paper / demo / live.

Do not ask for or store passwords in project documents.

## Stage 1 — Research

Deliverables: `RESEARCH.md`, source log, hypothesis table.

- Define market inefficiency hypothesis, expected mechanism, market regime and invalidation.
- Convert SMC/ICT/price-action terms into objective, reproducible rules.
- Separate facts, assumptions and hypotheses.
- Check if data exists at the required granularity and includes costs.
- Establish naive and simple non-ML baselines before adding complexity.
- Estimate trade frequency, payoff, spread sensitivity and sample-size needs.

## Stage 2 — Strategy specification

Deliverable: `STRATEGY_SPEC.md`.

Every rule must be deterministic:
- Symbol and timeframe; higher-timeframe data alignment.
- Signal bar definition and whether entries occur on bar close or intrabar.
- Long and short entry conditions.
- Stop placement and invalidation.
- Exit/partial exit/trailing/break-even rules.
- Position sizing and portfolio constraints.
- Trading sessions, news policy and spread/volatility constraints.
- Duplicate-signal handling, cooldown and max concurrent positions.
- Restart behavior and state recovery.
- Expected behavior under gaps, requotes, rejected orders and disconnects.

No coding starts while critical rules are ambiguous.

## Stage 3 — Design

Deliverables: `ARCHITECTURE.md`, interfaces and state diagrams.

Required separation:
- `MarketData` / symbol specification adapter
- `SignalEngine`
- `RiskEngine`
- `ExecutionEngine`
- `PositionManager`
- `Session/Regime` filters
- `Persistence`
- `Telemetry/Diagnostics`
- optional `MLInference` adapter

Define module contracts and ownership. Avoid cyclic dependencies.

## Stage 4 — Implementation

Deliverables: `.mq5`, `.mqh`, tests, changelog.

- Use MQL5 Standard Library where appropriate.
- Create/release indicator handles correctly.
- Validate all `CopyBuffer`/`CopyRates` counts and array orientation.
- Use `_Symbol`/configured symbols safely; do not hardcode broker suffixes.
- Use symbol properties and account currency conversion for risk.
- Normalize volume to broker step **without increasing risk**.
- Check `OrderCheck`, request results, retcodes, fill/partial fill and actual position state.
- Make trade operations idempotent where practical.
- Use `OnTradeTransaction` for execution-state reconciliation where appropriate.
- Keep logging actionable and bounded.

## Stage 5 — Build verification

Deliverables: compile log and `.ex5`.

- Compile exact release source with target MetaEditor.
- Require 0 errors, 0 warnings.
- Verify expected `.ex5` exists and timestamp/hash matches source build.
- Inspect include paths and runtime dependencies.
- Run static checks and unit tests.
- No successful compile claim without a real compiler result.

## Stage 6 — Backtest and optimization

Deliverables: `.set`, tester config, raw reports, trade list, analysis.

- Use real ticks where available and suitable; document model quality.
- Include spread, commission, swap and slippage assumptions.
- Run in-sample, validation and untouched out-of-sample periods.
- Use walk-forward and parameter stability tests.
- Test multiple market regimes and broker symbol variants.
- Compare to no-trade and simple baseline strategies.
- Do not select parameters solely by net profit or profit factor.

## Stage 7 — Demo forward test

Deliverables: forward log and reconciliation report.

- Run on the target broker demo account.
- Verify actual spread, fills, slippage, stop-distance behavior, session time, reconnects, restarts and VPS resource use.
- Compare live signals and order decisions to expected strategy specification.
- Define minimum duration/trade count before starting; do not stop early because results look good.

## Stage 8 — Release

Deliverables: release bundle and signed-off evidence report.

Release only when every mandatory gate passes. Live enablement is a separate decision requiring explicit approval, account confirmation, a rollback plan and operational monitoring.
