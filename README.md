# AURUM QUANT AI

**Version:** `1.0.0` (Hardened & XAUUSDm `$2,000` Optimized) | **Branch:** `hardening/v1.0.0-audit` (PR to `main` pending review)  
**Compile Status:** `0 errors, 0 warnings` (MetaEditor64 `5.0.0.6410`) | **Instrument:** XAUUSD / XAUUSDm | **Platform:** Native MetaTrader 5 (MQL5)

> **Important Disclaimer / คำเตือนสำคัญ:**  
> Backtest results (including Python closed-bar simulations) do **not** guarantee live trading performance. Live-account execution is **hard-locked by default** and requires explicit user authorization.  
> ผลการทดสอบย้อนหลัง (รวมถึง Python Closed-Bar Simulation) **ไม่ได้**รับประกันผลกำไรในการเทรดจริง ระบบจะ **ล็อกบัญชีจริง (Real Account) ไว้โดยค่าเริ่มต้น** และต้องได้รับคำสั่งเปิดใช้งานอย่างชัดเจนจากผู้ใช้เท่านั้น

---

## English Documentation

### Overview
**AURUM QUANT AI** is a production-oriented, deterministic-first native MQL5 Expert Advisor for **XAUUSD / XAUUSDm** (Gold) designed for MetaTrader 5. It requires **no** Python service, web dashboard, cloud API, or external runtime dependency.

- **Trading Style:** Hybrid Intraday + Swing
- **Analysis Timeframes:** `D1 → H4 → H1 → M15 → M5` (closed-bar, zero look-ahead)
- **Entry Timeframe:** `M5`
- **Forbidden Strategies:** **NO Martingale, NO Grid, NO averaging down, NO recovery lot escalation**
- **Valid Outcome:** `NO TRADE` is a first-class decision; the EA never forces trades to meet a daily target.
- **Target VPS:** Low-CPU/RAM footprint suitable for Windows Server 2016+ VPS.

### Key Features & Hardening (Latest)
- **Modular Native MQL5 Architecture (`mql5/`):**
  - `mql5/Experts/AURUM_QUANT_AI.mq5` — Main EA lifecycle (`OnInit`, `OnDeinit`, `OnTick`, `OnTimer`, `OnTradeTransaction`).
  - `AQ_Types.mqh` — Shared enums, data contracts, reason codes, retcode labels (`AQ_RetcodeToString`), and `AQ_Config`.
  - `AQ_SymbolAdapter.mqh` — Auto-detects XAUUSD broker symbol/suffix (`XAUUSD`, `XAUUSDm`, `XAUUSD.a`, etc.), normalizes price/volume safely (`FloorVolume` never increases risk), detects Demo/Real and Hedging/Netting.
  - `AQ_StateStore.mqh` — **Schema v2** restart-safe persistence (`FILE_COMMON`) with strict `Account + Symbol + Magic` identity validation, numeric sanity checks, safe v1→v2 migration preserving locks, sticky Daily DD Lock (resets at next broker server day), persistent Total DD Lock (never auto-cleared), and explicit Demo-only `ManualDemoResetDailyLock()`.
  - `AQ_PositionManager.mqh` — Independent protective management (BE trigger, ATR trailing, Hybrid TP partial close) with **persistent `initial_r_price` and `partial_done`** (`posmeta.ini`) scoped by `Account + Symbol + Magic + Position ID/Ticket` to prevent duplicate partial closes across MT5 restarts.
  - `AQ_ExecutionEngine.mqh` — Native `MqlTradeRequest` + `OrderCheck` + filling-mode fallback (`FOK`/`IOC`/`RETURN`) for both `OpenMarket` and `PartialClose`, `DEAL_POSITION_ID` mapping for Hedging & Netting, `SYMBOL_TRADE_FREEZE_LEVEL` and min-stop enforcement, and `partial_fill` detection.
  - `AQ_RiskGuardian.mqh` — Independent mandatory hard gate before every new order (risk cap, DD stops, commission-adjusted aggregate open risk, spread/ATR guard, duplicate/cooldown, margin, kill switch, and explicit live-account lock).
  - `AQ_NexusEngine.mqh` — Reliability-weighted specialist orchestration with **per-regime enable toggles** (`TREND`, `VOL_BREAK`, `LIQ_SWEEP`, `RANGE_REV`), optional H1 EMA50/200 alignment filter, and **anti-chase EMA20 ATR pullback cap**.
  - `AQ_MarketStructure.mqh`, `AQ_QuantFactors.mqh`, `AQ_RegimeDetector.mqh`, `AQ_MacroContext.mqh`, `AQ_Telemetry.mqh`.
- **Strategy Tester Isolation:** When `MQLInfoInteger(MQL_TESTER) != 0`, `StateStore` and `PositionManager` use `aq_tester_*` paths and **start fresh on every tester run** so prior runs (including future dates) never lock or overwrite live/Demo chart state.
- **Enhanced On-Chart Dashboard:** Displays `State`, `Risk`, `DAILY DD: X.XX% / Y.YY% [LOCKED/UNLOCKED]`, `TOTAL DD: X.XX% / Y.YY% [LOCKED/UNLOCKED]`, `Lock Reason`, `Lock Time`, `Next Reset (server)`, `Server Time`, and sticky-lock explanation.

### Presets Included (`presets/`)
| Preset | Purpose | Risk / Trade | Regimes Enabled | BE / Trail |
|---|---|---:|---|---|
| `AURUM_QUANT_AI_Demo_Default.set` | Safe general Demo default | `0.25%` (cap `0.50%`) | `TREND + VOL_BREAK` | `0.80R` / `1.20R × 1.0 ATR` |
| `AURUM_QUANT_AI_Demo_Conservative.set` | Lower risk, H1 EMA aligned | `0.15%` (cap `0.50%`) | `TREND` only | `0.80R` / `1.20R × 1.0 ATR` |
| `AURUM_QUANT_AI_XAUUSDm_2000_Optimized.set` | Exness `XAUUSDm` `$2,000` optimized | `0.45%` (cap `0.50%`) | `TREND + VOL_BREAK` + Pullback Cap (`1.8 ATR`) | `1.10R` / `1.50R × 1.2 ATR` |

See `docs/BACKTEST_REPORT_2000_3M.md` for full 3-month (`PF=1.683`, Net `+$122.02`, Max DD `2.27%`), 5-month holdout (`PF=1.799`), and combined 8.5-month (`PF=1.823`) Python closed-bar simulation metrics (MT5 Strategy Tester native tick verification remains pending).

### Requirements
- Windows 10/11 or Windows Server 2016+
- MetaTrader 5 & MetaEditor64 (verified on build `5.0.0.6410`)
- Exness or any compatible MT5 broker offering XAUUSD (hedging or netting)
- Git + PowerShell 5.1+

### Clone, Build, Test & Continue Development on Another Windows PC
```powershell
git clone https://github.com/saridpol6-cpu/AURUM-QUANT.git
cd AURUM-QUANT

# Checkout the latest hardened working branch (before PR merge into main)
git fetch origin
git checkout hardening/v1.0.0-audit

# Compile EA and MQL5 Unit Test with MetaEditor64
powershell -ExecutionPolicy Bypass -File .\scripts\build.ps1

# Run all automated verification suites
powershell -ExecutionPolicy Bypass -File .\tests\static_checks.ps1
powershell -ExecutionPolicy Bypass -File .\tests\test_risk_math.ps1
powershell -ExecutionPolicy Bypass -File .\tests\test_hardening_regression.ps1
powershell -ExecutionPolicy Bypass -File .\tests\test_dd_lock_regression.ps1
```
Build outputs in `build/`:
- `build/AURUM_QUANT_AI.ex5` (SHA256: `720F73C8671D84A81EB4476273F1C19D8951A5E668D5ED889D92791746A26DFF`)
- `build/AURUM_QUANT_UnitTest.ex5` (SHA256: `B6861A77C610C400A17EE1A10B37BDB9B8905E894C1558ED56DFF304C77698E0`)

### Install in MetaTrader 5 (Demo / Strategy Tester)
1. Open MT5 → `File → Open Data Folder`.
2. Copy `build\AURUM_QUANT_AI.ex5` (and optionally `mql5\Experts\AURUM_QUANT_AI.mq5` + `mql5\Include\AurumQuant\`) into `MQL5\Experts\` and `MQL5\Include\`.
3. Copy `build\AURUM_QUANT_UnitTest.ex5` into `MQL5\Scripts\`.
4. Copy `presets\*.set` into `MQL5\Presets\` and `MQL5\Profiles\Tester\`.
5. Refresh Navigator in MT5, attach `AURUM_QUANT_AI` to an **XAUUSD / XAUUSDm M5** chart, load a `.set` preset, and enable Algo Trading on a **Demo** account.
6. For Strategy Tester: choose `XAUUSDm`, `M5`, Deposit `2000`, Model `Every tick based on real ticks`, load `AURUM_QUANT_AI_XAUUSDm_2000_Optimized.set`, and click **Start**.

### Live-Account & Manual Demo Reset Safeguards
- **Real-Account Hard Lock:** On any `ACCOUNT_TRADE_MODE_REAL` account, new entries are blocked (`LIVE_LOCKED`) unless the user explicitly sets **both** `InpAllowLiveTrading = true` **and** `InpLiveAuthPhrase = ENABLE_LIVE_TRADING_AURUM`.
- **Manual Demo Daily DD Reset (Optional):** On **DEMO** accounts only, `InpManualDemoResetDailyDD = true` + `InpDemoResetConfirmPhrase = RESET_DEMO_DAILY_DD` clears a sticky Daily DD Lock (never clears `TOTAL_DD_STOP` and is strictly refused on Real accounts).

### Repository Structure & Docs
- `CHANGELOG.md` — English change log with `Asia/Bangkok (+07:00)` timestamps
- `DEVELOPMENT_STATE.md` — Current branch, latest build/SHA256, and continuation checklist
- `docs/ARCHITECTURE.md` · `docs/STRATEGY.md` · `docs/RISK_MANAGEMENT.md` · `docs/TEST_PLAN.md` · `docs/BACKTEST_REPORT_2000_3M.md`
- `tests/TEST_REPORT.md` — Honest `PASS` / `FAIL` / `NOT RUN` evidence report
- `quality/RELEASE_GATES.md` · `quality/TEST_MATRIX.md`
- `AGENTS.md` · `.agents/skills/` · `factory/` — Project engineering rules & skill library

---

## เอกสารภาษาไทย

### ภาพรวม
**AURUM QUANT AI** คือ Expert Advisor (EA) สำหรับ **XAUUSD / XAUUSDm (ทองคำ)** ที่พัฒนาด้วย **MQL5 แบบ Native** สำหรับ MetaTrader 5 โดย**ไม่พึ่งพา** Python service, Web dashboard, Cloud API หรือ runtime ภายนอกใด ๆ

- **รูปแบบการเทรด:** Hybrid Intraday + Swing (`D1 → H4 → H1 → M15 → M5`, เข้าออร์เดอร์ที่ `M5` แท่งปิดเท่านั้น)
- **ข้อห้ามเด็ดขาด:** **ห้ามใช้ Martingale, ห้าม Grid, ห้าม averaging down, ห้ามเร่งล็อตทบทุน**
- **`NO TRADE` คือผลลัพธ์ที่ถูกต้อง:** ระบบไม่ฝืนเปิดไม้เพื่อทำเป้ารายวัน
- **เหมาะกับ VPS:** ใช้ CPU/RAM ต่ำ รองรับ Windows Server 2016+

### ฟีเจอร์หลักและการปรับปรุงล่าสุด
- **ความเสถียรระดับ Production:**
  - `AQ_PositionManager.mqh`: บันทึกและกู้คืนค่า `initial_r_price` และ `partial_done` ข้ามการรีสตาร์ต MT5 (`posmeta.ini`) ผูกกับ `Account + Symbol + Magic + Position ID/Ticket` ป้องกันการปิด partial ซ้ำ
  - `AQ_ExecutionEngine.mqh`: แมพ `DEAL_POSITION_ID` รองรับทั้ง **Hedging / Netting**, ตรวจ `OrderCheck` พร้อม fallback filling mode (`FOK`/`IOC`/`RETURN`) ทั้งตอนเปิดไม้และ `PartialClose`, ตรวจ `SYMBOL_TRADE_FREEZE_LEVEL` และ min stop distance, และตรวจจับ `partial_fill`
  - `AQ_RiskGuardian.mqh`: hard gate อิสระ คำนวณความเสี่ยงด้วย `OrderCalcProfit` + ค่าคอมมิชชัน ปัดล็อตลงเท่านั้น (`FloorVolume`) ไม่เพิ่มความเสี่ยงเกินเพดาน `0.50%`
  - `AQ_StateStore.mqh`: **schema v2** ตรวจ `Account + Symbol + Magic` อย่างเข้มงวด, ตรวจไฟล์เสียหาย, คง Sticky Daily DD Lock จนขึ้นวันใหม่ของเซิร์ฟเวอร์โบรกเกอร์, และไม่ล้าง `TOTAL_DD_STOP` อัตโนมัติ
- **แยกและรีเซ็ต State ใน Strategy Tester:** เมื่อรันใน `MQL_TESTER` จะใช้ไฟล์ `aq_tester_*` และ **เริ่มใหม่สะอาดทุกครั้งที่กด Start** เพื่อไม่ให้ผล Tester รอบเก่า (เช่นวันที่ในอนาคต) มาล็อกออร์เดอร์หรือทับไฟล์บัญชีจริง/Demo
- **ปรับปรุง Logic การเทรด:** เพิ่มตัวเลือกเปิด/ปิด Regime แยก (`TREND`, `VOL_BREAK`, `LIQ_SWEEP`, `RANGE_REV`), ตัวเลือก `InpRequireH1EmaAlign`, และ **Anti-Chase Pullback Cap** (`|Close - EMA20| <= 1.80 × ATR(M5)`)
- **Dashboard ใหม่บนกราฟ:** แสดง `DAILY DD` / `TOTAL DD` เทียบเพดาน, สถานะ `[LOCKED/UNLOCKED]`, `Lock Reason`, `Lock Time`, `Next Reset (server)`, `Server Time`, และคำอธิบาย Sticky Lock โดยไม่ตัดข้อความ

### ไฟล์ Preset ที่เตรียมไว้ (`presets/`)
- `AURUM_QUANT_AI_Demo_Default.set` — ค่า Demo ทั่วไป (`0.25%` risk, `TREND + VOL_BREAK`)
- `AURUM_QUANT_AI_Demo_Conservative.set` — ค่าเสี่ยงต่ำ (`0.15%` risk, `TREND` เท่านั้น + H1 EMA align)
- `AURUM_QUANT_AI_XAUUSDm_2000_Optimized.set` — ค่าที่ Optimize สำหรับทุน `$2,000` บน Exness `XAUUSDm` (`0.45%` risk, `BE=1.10R`, `Trail=1.50R × 1.2 ATR`, `MinConv=0.66`, `PullbackCap=1.80 ATR`) — ดูผลใน `docs/BACKTEST_REPORT_2000_3M.md`

### วิธีดาวน์โหลด Compile ทดสอบ และพัฒนาต่อบนคอมพิวเตอร์เครื่องอื่น
```powershell
git clone https://github.com/saridpol6-cpu/AURUM-QUANT.git
cd AURUM-QUANT

# สลับไปยัง Branch ล่าสุดที่ผ่านการ Audit & Hardening (ก่อน Merge เข้า main)
git fetch origin
git checkout hardening/v1.0.0-audit

# Compile EA และ MQL5 Unit Test ด้วย MetaEditor64
powershell -ExecutionPolicy Bypass -File .\scripts\build.ps1

# รันชุดทดสอบอัตโนมัติทั้งหมด
powershell -ExecutionPolicy Bypass -File .\tests\static_checks.ps1
powershell -ExecutionPolicy Bypass -File .\tests\test_risk_math.ps1
powershell -ExecutionPolicy Bypass -File .\tests\test_hardening_regression.ps1
powershell -ExecutionPolicy Bypass -File .\tests\test_dd_lock_regression.ps1
```
ไฟล์ผลลัพธ์ใน `build/`:
- `build/AURUM_QUANT_AI.ex5` (SHA256: `720F73C8671D84A81EB4476273F1C19D8951A5E668D5ED889D92791746A26DFF`)
- `build/AURUM_QUANT_UnitTest.ex5` (SHA256: `B6861A77C610C400A17EE1A10B37BDB9B8905E894C1558ED56DFF304C77698E0`)

### ขั้นตอนติดตั้งบน MT5 (บัญชี Demo / Strategy Tester)
1. เปิด MT5 → `File → Open Data Folder`
2. คัดลอก `build\AURUM_QUANT_AI.ex5` (และ `mql5\Experts\AURUM_QUANT_AI.mq5` + `mql5\Include\AurumQuant\` หากต้องการแก้ไขโค้ดใน MetaEditor) ไปยัง `MQL5\Experts\` และ `MQL5\Include\`
3. คัดลอก `build\AURUM_QUANT_UnitTest.ex5` ไปยัง `MQL5\Scripts\`
4. คัดลอก `presets\*.set` ไปยัง `MQL5\Presets\` และ `MQL5\Profiles\Tester\`
5. กด Refresh Navigator ใน MT5 → แนบ `AURUM_QUANT_AI` บนกราฟ **XAUUSD / XAUUSDm M5** → โหลด `.set` preset → เปิด Algo Trading บนบัญชี **Demo**
6. สำหรับ Strategy Tester: เลือก `XAUUSDm`, `M5`, Deposit `2000`, Model `Every tick based on real ticks`, โหลด `AURUM_QUANT_AI_XAUUSDm_2000_Optimized.set` แล้วกด **Start**

### ระบบป้องกันบัญชีจริงและการ Reset บน Demo
- **ล็อกบัญชีจริง:** บัญชี `REAL` จะขึ้น `LIVE_LOCKED` จนกว่าจะตั้งค่า `InpAllowLiveTrading = true` **และ** `InpLiveAuthPhrase = ENABLE_LIVE_TRADING_AURUM` ด้วยตนเองทั้งสองค่า
- **รีเซ็ต Daily DD Lock บน Demo (ทางเลือก):** ตั้งค่า `InpManualDemoResetDailyDD = true` และ `InpDemoResetConfirmPhrase = RESET_DEMO_DAILY_DD` (ใช้ได้เฉพาะบัญชี **DEMO** เท่านั้น และไม่ล้าง `TOTAL_DD_STOP`)
