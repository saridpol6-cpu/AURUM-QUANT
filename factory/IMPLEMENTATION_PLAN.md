# Implementation Plan

## Phase 1 — Library bootstrap

- Add this folder to the EA factory project.
- Add `AGENTS.md` to the project root or merge its rules into existing agent instructions.
- Pin upstream reference repositories to reviewed commit SHAs in a project-specific source manifest.
- Create the intake and environment manifest.
- Do not install optional MCP servers until OS, MT5 paths, runtime versions and permissions are confirmed.

## Phase 2 — Local MT5 toolchain

Recommended initial toolchain on Windows:
- MetaTrader 5 terminal and MetaEditor64.
- Python 3.10+ for research/test orchestration where needed.
- Git and a reproducible virtual environment.
- Optional local MCP build/test harness such as `PHUICMT/mcp-mt5`.
- Optional experiment registry/backtest MCP such as `FanYueee/MetaTrader5-MCP`, only after license and security review.

For a constrained VPS (e.g. 1 GB RAM), keep ML training and heavy optimization off the VPS. Run the terminal/EA only; train offline and deploy a small ONNX model or a lightweight local inference component only if measured memory/latency allow it.

## Phase 3 — Skill-driven EA project

- Create module-specific prompts and assign worker roles.
- Freeze the strategy specification.
- Implement the minimum viable EA with deterministic rules first.
- Add AI/ML only after a rule-based baseline has been validated.
- Run compile, functional tests, MT5 Strategy Tester, OOS/walk-forward and demo forward test.

## Phase 4 — Continuous improvement

- Keep all research, decisions, source hashes, test reports and known defects in Git.
- Each change must state hypothesis, expected effect, risk and test plan.
- Re-run regression and release gates after any strategy, risk, broker adapter or execution change.
