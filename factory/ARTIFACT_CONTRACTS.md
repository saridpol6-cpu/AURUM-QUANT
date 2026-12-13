# Artifact Contracts

Each stage must produce the listed artifacts. Use exact names so downstream workers can locate them.

| Artifact | Required contents |
|---|---|
| `PROJECT_BRIEF.md` | Target broker/account, symbol, timeframe, environment, execution mode, resource limits, constraints |
| `RESEARCH.md` | Hypotheses, evidence, citations, data limits, baselines, assumptions |
| `STRATEGY_SPEC.md` | Deterministic entry/exit/risk/session rules and edge cases |
| `ARCHITECTURE.md` | Modules, interfaces, data flow, state lifecycle, dependencies |
| `RISK_REVIEW.md` | Per-trade risk, portfolio risk, worst-case exposure, failure modes |
| `TEST_PLAN.md` | Test periods, data model, cost assumptions, baselines, acceptance thresholds |
| `BUILD_MANIFEST.json` | Source hash, terminal build, MetaEditor version, compile command/result, output hashes |
| `BACKTEST_REPORT.md` | Raw report references, metrics, trade count, costs, caveats, OOS/walk-forward results |
| `FORWARD_TEST.md` | Demo account environment, run dates, fills, slippage, runtime errors, restarts |
| `RELEASE_NOTES.md` | Version, changes, known limitations, install/rollback steps |
| `RELEASE_EVIDENCE.md` | Gate-by-gate PASS/FAIL/NOT RUN with evidence paths |

A worker must not silently rewrite an upstream artifact. Propose a change, record the reason and update the version/changelog.
