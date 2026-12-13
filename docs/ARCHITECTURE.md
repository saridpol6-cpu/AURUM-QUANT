# Architecture — AURUM QUANT AI v1.0.0

## Design Principles
- **Native MQL5 only:** zero mandatory Python services, web dashboards, or external APIs.
- **Strict separation of concerns:** signal generation, risk approval, order execution, position protection, persistence, and telemetry are isolated modules with explicit struct contracts (`AQ_Types.mqh`).
- **Fail-safe defaults:** invalid/stale data, module errors, or unknown macro feeds result in `NO TRADE` or blocked new entries. Protective SL/TP management runs on every tick independently of signal modules.
- **Low VPS footprint:** expensive D1→H4→H1→M15→M5 analysis runs only on new closed `M5` bars. Indicator handles are created once in `OnInit` and released in `OnDeinit`.

## Data Flow
```
OnTick()
  ├─► CAQPositionManager.Manage()          [Always active — independent of signals]
  └─► New M5 Bar?
        ├─► CAQMacroContext.Evaluate()     [Server time/rollover; external news = UNKNOWN]
        ├─► CAQMarketStructure.Analyze()   [Closed-bar D1, H4, H1, M15, M5]
        ├─► CAQQuantFactors.Evaluate()     [EMA, ADX, RSI, ROC, ATR, BB, VWAP, TV-Z, Spread/ATR]
        ├─► CAQRegimeDetector.Classify()   [TREND / VOL_BREAK / LIQ_SWEEP / RANGE_REV / NO_TRADE]
        ├─► CAQNexusEngine.Decide()        [Reliability-weighted orchestration; may emit NO_TRADE]
        ├─► CAQRiskGuardian.Evaluate()     [Independent hard gate; OrderCalcProfit sizing]
        └─► CAQExecutionEngine.OpenMarket()[OrderCheck + OrderSend + filling fallback]
```

## Module Ownership
| Module | Responsibility |
|---|---|
| `AQ_Types.mqh` | Shared enums, structs, reason codes, `AQ_Config` |
| `AQ_SymbolAdapter.mqh` | Broker XAUUSD auto-detection, dynamic specs, tick/volume floor normalization |
| `AQ_StateStore.mqh` | `FILE_COMMON` persistence for DD anchors, lockouts, idempotency, rotating CSV journal |
| `AQ_Telemetry.mqh` | Rate-limited structured logs & compact on-chart status panel |
| `AQ_MacroContext.mqh` | Rollover/Friday-late context; honest `UNKNOWN` external macro flag |
| `AQ_MarketStructure.mqh` | Confirmed swing highs/lows, BOS, CHoCH, liquidity sweeps, FVG, OB, S/R |
| `AQ_QuantFactors.mqh` | Indicator handles lifecycle & normalized quantitative factor snapshot |
| `AQ_RegimeDetector.mqh` | Deterministic 4-regime + `NO_TRADE` classifier |
| `AQ_NexusEngine.mqh` | Weighted specialist synthesis, conflict penalty, SL/Hybrid TP construction |
| `AQ_RiskGuardian.mqh` | Mandatory pre-trade hard gate & live-account authorization lock |
| `AQ_ExecutionEngine.mqh` | Broker-safe `OrderCheck`/`OrderSend`, retcode inspection, partial close, SL/TP modify |
| `AQ_PositionManager.mqh` | Hybrid TP partial close, 0.8R break-even, 1.2R ATR trailing (never loosens SL) |
