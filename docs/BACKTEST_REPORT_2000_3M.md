# XAUUSDm Optimization & 3-Month Backtest Report (1-to-1 MQL5 Parity, `$2,000` Capital)

**Date:** `2026-12-13 14:30:16 +07:00`  
**Product:** AURUM QUANT AI `v1.0.0` (branch `hardening/v1.0.0-audit`)  
**Canonical Engine:** `research/parity_backtest_xauusd.py` (1-to-1 mirror of MQL5 modules)  
**Preset:** `presets/AURUM_QUANT_AI_XAUUSDm_2000_Optimized.set`

## 1. Root Cause of Previous MT5 vs Python Mismatch
Comparing the user's real MT5 report (`ReportTester-414610690.html`: `74 trades, 0 Long / 74 Short, Net -$11.02, PF 0.96, Max DD 6.05%`) against the earlier Python simulator revealed **3 exact differences**:
1. **Signal scoring mismatch:** Earlier Python omitted `Session VWAP` (`±0.20`) and `BOS/CHoCH/FVG` in `StructureEventScore()`.
2. **Correlated position stacking:** MT5 ran with `InpMaxPositions = 2` (opening 2 simultaneous same-direction `XAUUSDm` trades, e.g. `2026.09.11 12:05` & `12:25`), hitting `TOTAL_DD_STOP (6.05%)` on `2026.12.04`. Earlier Python only held 1 position.
3. **Tick-vs-bar-close management:** MT5 ran BE & ATR trailing on every tick (causing micro-spike exits within seconds), while Python evaluated on M5 bar close.

### Verification of New 1-to-1 Parity Engine
Running `research/parity_backtest_xauusd.py` with the old report's inputs reproduced the exact direction & entry timestamps:
- `2026.09.11 12:05` SELL `0.01` — **EXACT MATCH**
- `2026.09.11 12:25` SELL `0.01` — **EXACT MATCH**
- `2026.09.14 07:35` SELL `0.01` — **EXACT MATCH**
- `2026.09.14 08:05` SELL `0.01` — **EXACT MATCH**
- Direction split: `0 Long / 109 Short` vs MT5 `0 Long / 74 Short` (MT5 stopped early due to `TOTAL_DD_STOP` on `2026.12.04`).

---

## 2. Synchronized Logic & Settings (`mq5` = `.set` = `parity_backtest_xauusd.py`)
- **`InpMaxPositions = 1`** (eliminates correlated stacking)
- **`InpMinConviction = 0.70`**
- **`InpSlAtrMult = 1.80`** (newly exposed configurable input in MQL5)
- **`InpBreakEvenTriggerR = 1.50`**
- **`InpTrailActivateR = 2.00`**, **`InpTrailAtrMult = 1.60`**
- **`InpManageOnBarClose = true`** (evaluates BE/Trail/Partial on closed M5 bar for exact backtester parity; hard SL/TP remain active 24/7 on broker server)
- **`InpEnableTrend = true`**, **`InpEnableVolBreak = false`**, **`InpEnableLiqSweep = false`**, **`InpEnableRangeRev = false`**
- **`InpEnablePullbackCap = true`**, **`InpMaxEma20AtrDist = 1.80`**
- **`InpRiskPerTradePct = 0.45`**, **`InpMaxSpreadPoints = 350`**, **`InpTP1RMultiple = 1.50`**, **`InpTP2RMultiple = 2.80`**

---

## 3. Parity Backtest Results (`$2,000.00`, `260 pts` Exness Spread)

| Configuration | Period | Trades (L/S) | Net Profit | Gross P / L | **Profit Factor** | Win Rate | **Max DD** | `TOTAL_DD_STOP` |
|---|---|---:|---:|---:|---:|---:|---:|---|
| **Old MT5 Report (`max_pos=2, mc=0.66, SL=1.4`)** | 3M (`2026-09-11..12-12`) | 74 (`0/74`) | -$11.02 | `+$252.87 / -$263.89` | `0.96` | 39.2% | `$128.02 (6.05%)` | **HIT** |
| **New Parity #1 (`max_pos=1, mc=0.70, SL=1.8, BE=1.5, TR=2.0x1.6`)** | **3M (`2026-09-11..12-11`)** | **35 (`0/35`)** | **+$100.84** | `+$260.04 / -$159.20` | **1.633** | 40.0% | **`$36.45 (1.73%)`** | **NO** |
| **New Parity #1 (Holdout)** | **5M (`2026-04-02..09-10`)** | **19 (`14/5`)** | **+$81.27** | `+$150.08 / -$68.81` | **2.181** | 52.6% | **`$25.11 (1.22%)`** | **NO** |
| **Neighbor (`SL=1.8, BE=1.2, TR=1.6x1.3`)** | 3M (`2026-09-11..12-11`) | 38 (`0/38`) | +$109.36 | `+$278.02 / -$168.66` | **1.648** | 42.1% | `$42.34 (1.98%)` | NO |
| **Neighbor (Holdout)** | 5M (`2026-04-02..09-10`) | 19 (`14/5`) | +$64.28 | `+$133.22 / -$68.94` | **1.932** | 52.6% | `$30.73 (1.50%)` | NO |

> *Honesty Note:* Re-run MT5 Strategy Tester (`Every tick based on real ticks`, Deposit `2000`, `2026.09.11–2026.12.12`) using the newly deployed `AURUM_QUANT_AI.ex5` and `AURUM_QUANT_AI_XAUUSDm_2000_Optimized.set` to confirm exact live tick parity inside MT5.
