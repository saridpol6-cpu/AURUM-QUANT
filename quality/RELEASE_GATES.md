# Mandatory Release Gates

A release cannot be marked production-ready unless all mandatory gates are PASS with evidence.

| Gate | Acceptance criterion | Evidence |
|---|---|---|
| G0 Requirements | Approved `PROJECT_BRIEF.md` and deterministic `STRATEGY_SPEC.md` | Signed-off files |
| G1 Source integrity | Baseline preserved; diff reviewed; no secrets | Git diff, secret scan |
| G2 MQL5 correctness | Native MQL5; APIs verified; no unresolved TODO/stubs | Source review |
| G3 Risk correctness | Independent cash-risk math; broker minimum volume does not increase risk; portfolio limits work | Risk tests and logs |
| G4 Compile | Target MetaEditor compile: 0 errors, 0 warnings; fresh `.ex5` exists | Compiler log, file hash |
| G5 Functional tests | Entry/exit, invalid stops, min volume, partial fills, duplicate signal, restart, disconnect, market closed | Test logs |
| G6 Backtest | Correct dates/data/model; costs included; report and logs inspected | Tester report/config/log |
| G7 Robustness | OOS + walk-forward + cost stress + parameter stability + sample-size review | Validation report |
| G8 Demo forward | Target broker demo; actual fills/spread/slippage/reconnect/restart tested | Forward log |
| G9 Operations | Resource use, logs, alerting, emergency stop and rollback tested | Operations checklist |
| G10 Release package | `.mq5`, `.mqh`, `.ex5`, `.set`, manifest, reports, notes and known limitations | Release bundle |

## Status definitions

- **PASS:** test actually executed and acceptance criterion met.
- **FAIL:** test executed and criterion not met.
- **NOT RUN:** environment/tool/data unavailable or test not executed.
- **NOT APPLICABLE:** only when the gate genuinely does not apply and rationale is recorded.

`NOT RUN` is never equivalent to `PASS`. A successful compile is not proof of strategy validity. A successful backtest is not proof of live profitability.
