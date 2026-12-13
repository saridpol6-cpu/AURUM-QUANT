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

## Current Status — AURUM QUANT AI `v1.0.0` (`hardening/v1.0.0-audit`, `2026-12-13 12:45:16 +07:00`)

| Gate | Status | Evidence / Blocker |
|---|---|---|
| G0 Requirements | **PASS** | Master prompt + `docs/STRATEGY.md` + `docs/RISK_MANAGEMENT.md` |
| G1 Source integrity | **PASS** | `hardening/v1.0.0-audit` isolated from `main`; `tests/static_checks.ps1` (`PASS=12 FAIL=0`) |
| G2 MQL5 correctness | **PASS** | Source review complete; no unresolved stubs; explicit error/retcode handling |
| G3 Risk correctness | **PASS** | `tests/test_risk_math.ps1` (`9/9`), `tests/test_dd_lock_regression.ps1` (`18/18`), `tests/test_hardening_regression.ps1` (`16/16`) |
| G4 Compile | **PASS** | MetaEditor64 `5.0.0.6410`: `AURUM_QUANT_AI.mq5` (`0 errors, 0 warnings`) & `AURUM_QUANT_UnitTest.mq5` (`0 errors, 0 warnings`) |
| G5 Functional tests (MT5 runtime) | **NOT RUN** | Requires running `AURUM_QUANT_UnitTest.ex5` and order scenarios inside live MT5 Demo |
| G6 Backtest | **NOT RUN** | `%APPDATA%\MetaQuotes\Terminal` broker history unavailable in build environment |
| G7 Robustness | **NOT RUN** | Depends on G6 Strategy Tester (IS / Val / OOS / Walk-forward) |
| G8 Demo forward | **NOT RUN** | Requires Exness Demo `XAUUSDm` live session |
| G9 Operations | **NOT RUN** | VPS CPU/RAM, reconnect, reboot, and kill-switch drill pending on target host |
| G10 Release package | **PASS (Source/Build Candidate)** | `.mq5`, `.mqh`, `.ex5`, `.set`, docs, scripts, and evidence report present on branch `hardening/v1.0.0-audit` (not approved for live trading) |

GitHub Actions CI: **NOT CONFIGURED** (no `.github/workflows` directory exists).
