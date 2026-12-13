---
name: mql5-ea-engineering
description: Native MQL5 Expert Advisor engineering for MetaTrader 5: architecture, trading operations, broker compatibility, compile/debug and release.
---

# MQL5 EA Engineering

## Objective

Build deterministic, maintainable MQL5 EAs that compile and behave correctly on the target MT5 terminal and broker.

## Required workflow

1. Confirm MT5 build, MetaEditor path, broker symbol and account properties.
2. Read official MQL5 documentation for uncertain API details; validate against compiler.
3. Write module interfaces before implementation.
4. Implement with strict types, explicit state and clear ownership.
5. Compile with 0 errors/0 warnings.
6. Run unit/smoke tests and Strategy Tester.
7. Inspect Experts and Journal logs for runtime/trade errors.

## Architecture

Prefer these separable modules:
- `CSymbolSpec`: point, digits, tick size/value, contract size, volume limits/step, stops/freeze levels, filling/execution modes.
- `CMarketData`: rates, ticks, indicator handles, timeframe alignment.
- `CSignalEngine`: pure signal decisions; no order side effects.
- `CRiskEngine`: cash risk, volume calculation, exposure and drawdown gates.
- `CExecutionEngine`: request construction, pre-check, send, retcode and fill reconciliation.
- `CPositionManager`: SL/TP, break-even, trailing, partial exits and restart recovery.
- `CStateStore`: durable state with versioning and validation.
- `CTelemetry`: bounded diagnostic logging and optional alerts.

Small EAs may combine modules, but preserve separation of responsibilities.

## MQL5 correctness checklist

- Use `#property strict`.
- Use correct MQL5 event handlers (`OnInit`, `OnDeinit`, `OnTick`, `OnTimer`, `OnTradeTransaction`, as needed).
- Create indicator handles once; check `INVALID_HANDLE`; release with `IndicatorRelease`.
- Check `CopyBuffer` and `CopyRates` return counts before using arrays.
- Explicitly manage series orientation; do not assume index 0 means the same thing in every array.
- Avoid look-ahead: a closed-bar signal normally reads shift 1, not the forming bar at shift 0.
- Use `SymbolInfo*` and `AccountInfo*` properties; never assume 5 digits, 0.01 lot, 100,000 contract size or USD account currency.
- Respect `SYMBOL_TRADE_STOPS_LEVEL`, `SYMBOL_TRADE_FREEZE_LEVEL`, tick size and allowed filling mode.
- Normalize price to tick size, not merely decimal digits.
- Normalize volume to `SYMBOL_VOLUME_STEP`; never round upward if that breaches risk. If minimum volume exceeds risk budget, skip the trade and log why.
- Check `OrderCheck` where appropriate; inspect `MqlTradeResult.retcode`, `comment`, `deal`, `order`, filled volume and resulting position.
- A `true` return from a wrapper is not proof of server acceptance or execution.
- Handle netting and hedging account semantics explicitly.
- Use a stable `MagicNumber`; filter positions/orders by symbol and magic.
- Make repeated ticks/signals idempotent; prevent duplicate submissions.
- Reconcile state after restart and after `OnTradeTransaction`.
- Handle partial fills, requotes, market closed, invalid stops, insufficient margin, off quotes and connection loss.
- Avoid blocking network calls or long loops in `OnTick`.
- Bound arrays, logs, retries and timer frequency.

## Broker compatibility

At initialization, record a symbol specification snapshot. Reject unsupported configurations with a clear reason. For suffix/prefix symbols, resolve only from an explicit configured symbol or a safe mapping; do not blindly append `m`, `.a`, `pro`, etc.

Test at least:
- minimum and maximum volume;
- unusual tick size/digits;
- non-USD deposit currency;
- stop/freeze constraints;
- netting and hedging semantics if both are claimed;
- market execution and allowed fill policies;
- weekend/closed market and reconnect behavior.

## Debugging

When a defect appears:
1. Reproduce with a minimal case.
2. Capture compiler diagnostic or exact retcode and request fields.
3. Identify whether the defect is signal, sizing, request construction, broker constraint, execution or state reconciliation.
4. Add a regression test.
5. Recompile and rerun the relevant test.

Never silence errors by removing risk checks or widening stops without approval.

## Output

Deliver `.mq5`, `.mqh`, compile log, test evidence, input documentation and release manifest. Use `quality/RELEASE_GATES.md`.
