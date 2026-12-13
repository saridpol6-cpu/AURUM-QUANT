# AURUM QUANT AI

**Version:** `1.0.0` | **Status:** Compiled (`0 errors, 0 warnings` on MetaEditor64 `5.0.0.6380`) — Demo Validation Pending | **Instrument:** XAUUSD | **Platform:** Native MetaTrader 5 (MQL5)

> **Important Disclaimer / คำเตือนสำคัญ:**  
> Backtest results do **not** guarantee live trading performance. Live-account execution is **hard-locked by default** and requires explicit user authorization.  
> ผลการทดสอบย้อนหลัง (Backtest) **ไม่ได้**รับประกันผลกำไรในการเทรดจริง ระบบจะ **ล็อกบัญชีจริง (Real Account) ไว้โดยค่าเริ่มต้น** และต้องได้รับคำสั่งเปิดใช้งานอย่างชัดเจนจากผู้ใช้เท่านั้น

---

## English Documentation

### Overview
**AURUM QUANT AI** is a production-oriented, deterministic-first native MQL5 Expert Advisor for **XAUUSD** (Gold) designed for MetaTrader 5. It requires **no** Python service, web dashboard, cloud API, or external runtime dependency.

- **Trading Style:** Hybrid Intraday + Swing
- **Analysis Timeframes:** `D1 → H4 → H1 → M15 → M5` (closed-bar, zero look-ahead)
- **Entry Timeframe:** `M5`
- **Forbidden Strategies:** **NO Martingale, NO Grid, NO averaging down, NO recovery lot escalation**
- **Valid Outcome:** `NO TRADE` is a first-class decision; the EA never forces trades to meet a daily target.
- **Target VPS:** Low-CPU/RAM footprint suitable for Windows Server 2016 VPS.

### Architecture
Modular `.mq5` / `.mqh` architecture under `mql5/`:
- `mql5/Experts/AURUM_QUANT_AI.mq5` — Main EA lifecycle (`OnInit`, `OnDeinit`, `OnTick`, `OnTimer`, `OnTradeTransaction`).
- `AQ_Types.mqh` — Shared enums, data contracts, reason codes, and configuration struct.
- `AQ_SymbolAdapter.mqh` — Automatic XAUUSD symbol/suffix detection (e.g. `XAUUSD`, `XAUUSDm`, `XAUUSD.a`), dynamic tick/volume/stop/filling normalization, hedging/netting and demo/real detection.
- `AQ_StateStore.mqh` — Restart-safe persistence (`FILE_COMMON`) for daily/HWM equity anchors, DD lockouts, idempotency keys, and rotating CSV trade journal.
- `AQ_Telemetry.mqh` — Bounded structured logging with reason codes and compact on-chart status panel.
- `AQ_MacroContext.mqh` — Native server-time/rollover/weekend context. Honestly reports `UNKNOWN` when external macro/news feeds are unavailable.
- `AQ_MarketStructure.mqh` — Objective closed-bar swing highs/lows, BOS, CHoCH, liquidity sweeps, 3-candle FVG, order blocks, and S/R across D1→H4→H1→M15→M5.
- `AQ_QuantFactors.mqh` — EMA(20/50/200), ADX, RSI, ROC, ATR, Bollinger bandwidth/deviation, tick volume z-score, session VWAP, and spread/ATR ratio.
- `AQ_RegimeDetector.mqh` — Classifies `TREND`, `RANGE_REVERSION`, `LIQ_SWEEP`, `VOL_BREAK`, or `NO_TRADE`.
- `AQ_NexusEngine.mqh` — Reliability-weighted specialist orchestration with MTF conflict penalties and Hybrid TP sizing.
- `AQ_RiskGuardian.mqh` — Independent mandatory hard gate before every new order (risk cap, DD stops, spread, stops/freeze, duplicate/cooldown, margin, live-account lock).
- `AQ_ExecutionEngine.mqh` — Native `MqlTradeRequest` + `OrderCheck` + `OrderSend` with filling-mode fallback and retcode inspection.
- `AQ_PositionManager.mqh` — Independent protective management (BE `0.8R`, ATR trailing `1.2R` × `1.0 ATR`, Hybrid TP partial close at `1.5R`, runner to `2.8R`). Never loosens or removes SL.

### Default Risk Settings (Configurable Test Defaults)
- Risk per trade: **0.25%** of live equity (hard ceiling **0.50%**)
- Daily drawdown stop: **2.00%**
- Total drawdown stop: **6.00%** (from persisted high-water mark)
- Maximum simultaneous positions: **2** (hedging) / **1** (netting)
- Break-even trigger: **0.8R**
- Trailing activation: **1.2R** (ATR multiplier **1.0**)
- Hybrid TP: **50%** partial close at **1.5R**, runner target **2.8R**
- Reference capital (`USD 3,000`) is used in documentation examples only; live sizing always uses actual account equity and `OrderCalcProfit`.

### Requirements
- Windows 10/11 or Windows Server 2016+
- MetaTrader 5 & MetaEditor64 (verified on build `5.0.0.6380`)
- Exness or any compatible MT5 broker offering XAUUSD (hedging or netting)
- PowerShell 5.1+ (for build/check scripts)

### Clone, Compile & Install on a New Windows PC
```powershell
git clone https://github.com/saridpol6-cpu/AURUM-QUANT.git
cd AURUM-QUANT
powershell -ExecutionPolicy Bypass -File .\scripts\build.ps1
```
Build outputs are placed in `build\`:
- `build\AURUM_QUANT_AI.ex5`
- `build\AURUM_QUANT_UnitTest.ex5`
- `build\compile_ea.log`
- `build\compile_unittest.log`

To install in MT5:
1. Open MT5 → `File → Open Data Folder`.
2. Copy `build\AURUM_QUANT_AI.ex5` into `MQL5\Experts\` (or copy `mql5\Include\AurumQuant` into `MQL5\Include\` and compile in MetaEditor).
3. Copy `presets\AURUM_QUANT_AI_Demo_Default.set` into `MQL5\Presets\`.
4. Restart MT5 or refresh Navigator, attach `AURUM_QUANT_AI` to an **XAUUSD M5** chart, load the `.set` preset, and enable Algo Trading on a **Demo** account.

### Live-Account Safeguard
On any `ACCOUNT_TRADE_MODE_REAL` account, new order entries are **blocked** (`LIVE_LOCKED`) unless **both** of the following are explicitly set by the user:
1. `InpAllowLiveTrading = true`
2. `InpLiveAuthPhrase = ENABLE_LIVE_TRADING_AURUM`

Protective SL/TP management of any already-open positions remains active even while new entries are locked.

### Troubleshooting
- **`LIVE_LOCKED` on chart panel:** Expected on Real accounts until explicitly authorized. Use a Demo account for validation.
- **`SYMBOL_UNSUPPORTED`:** Set `InpPreferredSymbol` explicitly to your broker's exact Gold symbol name (e.g. `XAUUSDm`).
- **`MIN_LOT_EXCEEDS_RISK`:** Stop distance or equity makes even the broker's minimum lot exceed the risk budget. Trade is safely skipped rather than increasing risk.
- **No external macro/news feed:** Native-only mode marks external macro state as `UNKNOWN` (`EXT_MACRO_FEED_UNAVAILABLE`) and never fabricates news data.

### Documentation & Presets
- `CHANGELOG.md` — English change log with `Asia/Bangkok (+07:00)` timestamps
- `DEVELOPMENT_STATE.md` — Current build/test state & continuation guide
- `docs/ARCHITECTURE.md` · `docs/STRATEGY.md` · `docs/RISK_MANAGEMENT.md` · `docs/TEST_PLAN.md`
- `tests/TEST_REPORT.md` — Verified compile, static check, and risk math evidence
- `presets/AURUM_QUANT_AI_Demo_Default.set` · `presets/AURUM_QUANT_AI_Demo_Conservative.set` · `presets/AURUM_QUANT_AI_XAUUSDm_2000_Optimized.set`

---

## เอกสารภาษาไทย

### ภาพรวม
**AURUM QUANT AI** คือ Expert Advisor (EA) สำหรับ **XAUUSD (ทองคำ)** ที่พัฒนาด้วย **MQL5 แบบ Native** สำหรับ MetaTrader 5 โดย**ไม่พึ่งพา** Python service, Web dashboard, Cloud API หรือ runtime ภายนอกใด ๆ

- **รูปแบบการเทรด:** Hybrid Intraday + Swing
- **Timeframe ที่ใช้วิเคราะห์:** `D1 → H4 → H1 → M15 → M5` (ใช้แท่งปิดแล้วเท่านั้น ไม่มี look-ahead bias)
- **Timeframe ที่เข้าออเดอร์:** `M5`
- **ข้อห้ามเด็ดขาด:** **ห้ามใช้ Martingale, ห้าม Grid, ห้ามเฉลี่ยไม้ขาดทุน (averaging down), ห้ามเร่งล็อตเพื่อทบทุน**
- **ผลลัพธ์ `NO TRADE` เป็นผลลัพธ์ที่ถูกต้อง:** ระบบจะไม่ฝืนเปิดออเดอร์เพื่อทำเป้ารายวัน
- **เหมาะกับ VPS:** ใช้ CPU/RAM ต่ำ รองรับ Windows Server 2016 VPS

### ค่าเริ่มต้นด้านความเสี่ยง (ค่าทดสอบที่ปรับแต่งได้)
- ความเสี่ยงต่อไม้: **0.25%** ของ Equity (เพดานแข็งสูงสุด **0.50%**)
- หยุดเทรดรายวันเมื่อ Drawdown ถึง: **2.00%**
- หยุดเทรดทั้งหมดเมื่อ Drawdown จาก High-Water Mark ถึง: **6.00%**
- จำนวนออเดอร์พร้อมกันสูงสุด: **2** (Hedging) / **1** (Netting)
- เลื่อน SL บังทุน (Break-Even): **0.8R**
- เปิดใช้งาน ATR Trailing Stop: **1.2R** (ตัวคูณ **1.0 × ATR(M5)**)
- Hybrid Take-Profit: ปิดบางส่วน **50%** ที่ **1.5R** และปล่อย runner ไปที่ **2.8R**
- ทุนอ้างอิง `USD 3,000` ใช้เพื่อเป็นตัวอย่างเท่านั้น การคำนวณจริงใช้ Equity และ `OrderCalcProfit` ของโบรกเกอร์เสมอ

### วิธี Clone, Compile และติดตั้งบนเครื่อง Windows ใหม่
```powershell
git clone https://github.com/saridpol6-cpu/AURUM-QUANT.git
cd AURUM-QUANT
powershell -ExecutionPolicy Bypass -File .\scripts\build.ps1
```
ไฟล์ผลลัพธ์จะอยู่ที่ `build\`:
- `build\AURUM_QUANT_AI.ex5`
- `build\AURUM_QUANT_UnitTest.ex5`
- `build\compile_ea.log` และ `build\compile_unittest.log`

ขั้นตอนติดตั้งบน MT5:
1. เปิด MT5 → `File → Open Data Folder`
2. คัดลอก `build\AURUM_QUANT_AI.ex5` ไปวางที่ `MQL5\Experts\`
3. คัดลอก `presets\AURUM_QUANT_AI_Demo_Default.set` ไปวางที่ `MQL5\Presets\`
4. รีสตาร์ต MT5 หรือกด Refresh ใน Navigator → ลาก `AURUM_QUANT_AI` ลงกราฟ **XAUUSD M5** → โหลด `.set` preset → เปิด Algo Trading บนบัญชี **Demo**

### ระบบป้องกันการเทรดบัญชีจริง (Live-Account Lock)
หากติดตั้งบนบัญชีจริง (`ACCOUNT_TRADE_MODE_REAL`) ระบบจะ**ล็อกการเปิดออเดอร์ใหม่ (`LIVE_LOCKED`)** โดยอัตโนมัติ จนกว่าผู้ใช้จะตั้งค่าครบ**ทั้งสองข้อ**:
1. `InpAllowLiveTrading = true`
2. `InpLiveAuthPhrase = ENABLE_LIVE_TRADING_AURUM`

ทั้งนี้ ระบบดูแล SL/TP และป้องกันออเดอร์ที่เปิดอยู่แล้วจะยังคงทำงานตามปกติ

### ข้อจำกัดที่ทราบ
- โหมด Native ไม่มีฟีดข่าว/Macro ภายนอก ระบบจึงระบุสถานะ Macro ภายนอกเป็น `UNKNOWN` อย่างตรงไปตรงมา
- การทดสอบ Strategy Tester และ Demo forward test ยังต้องดำเนินการบนเครื่อง/บัญชี Demo ที่มีประวัติแท่งเทียนและ Tick จริงของโบรกเกอร์ (ดูรายละเอียดใน `tests/TEST_REPORT.md`)
