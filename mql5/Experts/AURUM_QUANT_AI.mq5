//+------------------------------------------------------------------+
//|                                               AURUM_QUANT_AI.mq5 |
//|           AURUM QUANT AI — Production-Oriented XAUUSD MT5 EA     |
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#property copyright   "Copyright 2026, AURUM-QUANT"
#property version     "1.00"
#property description "AURUM QUANT AI: Deterministic Hybrid Intraday+Swing XAUUSD EA (NO Martingale/Grid)"
#property strict

#include <AurumQuant/AQ_Types.mqh>
#include <AurumQuant/AQ_SymbolAdapter.mqh>
#include <AurumQuant/AQ_StateStore.mqh>
#include <AurumQuant/AQ_Telemetry.mqh>
#include <AurumQuant/AQ_MacroContext.mqh>
#include <AurumQuant/AQ_MarketStructure.mqh>
#include <AurumQuant/AQ_QuantFactors.mqh>
#include <AurumQuant/AQ_RegimeDetector.mqh>
#include <AurumQuant/AQ_NexusEngine.mqh>
#include <AurumQuant/AQ_RiskGuardian.mqh>
#include <AurumQuant/AQ_ExecutionEngine.mqh>
#include <AurumQuant/AQ_PositionManager.mqh>

//+------------------------------------------------------------------+
//| Inputs (Safe Demo defaults; Live trading explicitly locked)      |
//+------------------------------------------------------------------+
input group "=== Identity & Authorization ==="
input string            InpPreferredSymbol      = "";                  // Symbol (empty = auto-detect XAUUSD)
input ulong             InpMagicNumber          = 2026121301;          // Unique Magic Number
input bool              InpAllowLiveTrading     = false;               // Explicit Live-Account Enable (default FALSE)
input string            InpLiveAuthPhrase       = "";                  // Required on Real: ENABLE_LIVE_TRADING_AURUM
input bool              InpKillSwitch           = false;               // Emergency Stop (blocks new orders)
input bool              InpManualDemoResetDailyDD = false;             // DEMO-ONLY Manual Daily DD Reset (default FALSE)
input string            InpDemoResetConfirmPhrase = "";                // Required for Demo Reset: RESET_DEMO_DAILY_DD

input group "=== Risk Management (NO Martingale / NO Grid) ==="
input double            InpRiskPerTradePct      = 0.25;                // Risk per trade (% equity, default 0.25)
input double            InpRiskHardCeilingPct   = 0.50;                // Hard ceiling per trade (% equity, default 0.50)
input double            InpDailyDDStopPct       = 2.00;                // Daily drawdown stop (%)
input double            InpTotalDDStopPct       = 6.00;                // Total drawdown stop (%)
input double            InpMaxAggRiskPct        = 0.75;                // Max aggregate open risk (%)
input int               InpMaxPositions         = 2;                   // Max simultaneous positions (hedging)
input double            InpMinRRRatio           = 1.50;                // Minimum Risk:Reward ratio
input double            InpCommissionPerLotRT   = 7.00;                // Estimated round-turn commission / lot
input double            InpSlippageBufferPts    = 20.0;                // Extra slippage buffer (points) for sizing

input group "=== Execution & Guards ==="
input int               InpMaxSpreadPoints      = 500;                 // Max spread in points (0 = ATR ratio only)
input double            InpMaxSpreadAtrRatio    = 0.25;                // Max spread / M5 ATR ratio
input ulong             InpDeviationPoints      = 30;                  // Max order deviation (points)
input int               InpCooldownBarsM5       = 3;                   // Cooldown bars (M5) after entry
input int               InpStaleTickSeconds     = 120;                 // Max quote age (seconds)
input bool              InpBlockRolloverWindow  = true;                // Block entries in rollover hour
input int               InpRolloverStartHour    = 23;                  // Rollover start (server hour)
input int               InpRolloverEndHour      = 1;                   // Rollover end (server hour)

input group "=== Position Management & Hybrid TP ==="
input double            InpSlAtrMult            = 1.80;                // Initial SL distance (M5 ATR mult)
input double            InpBreakEvenTriggerR    = 1.50;                // Break-even trigger (R)
input double            InpBreakEvenOffsetPts   = 20.0;                // Break-even offset (points)
input double            InpTrailActivateR       = 2.00;                // ATR trailing activation (R)
input double            InpTrailAtrMult         = 1.60;                // ATR trailing multiplier
input bool              InpManageOnBarClose     = true;                // Manage BE/Trail/Partial on closed M5 bar
input ENUM_AQ_TP_MODE   InpTPMode               = AQ_TP_HYBRID_PARTIAL;// Take-profit mode
input double            InpTP1RMultiple         = 1.50;                // TP1 / partial exit (R)
input double            InpTP2RMultiple         = 2.80;                // TP2 / runner target (R)
input double            InpPartialClosePct      = 50.0;                // Partial close % at TP1

input group "=== Strategy & UI ==="
input int               InpSwingLookback        = 3;                   // Confirmed swing bars L/R (2..5)
input double            InpMinConviction        = 0.66;                // NEXUS min conviction [0..1]
input bool              InpEnableTrend          = true;                // Enable TREND regime
input bool              InpEnableVolBreak       = true;                // Enable VOL_BREAKOUT regime
input bool              InpEnableLiqSweep       = false;               // Enable LIQ_SWEEP_REV regime
input bool              InpEnableRangeRev       = false;               // Enable RANGE_REVERSION regime
input bool              InpRequireH1EmaAlign    = false;               // Require H1 EMA50/200 + M5 EMA20 align
input bool              InpEnablePullbackCap    = true;                // Anti-chase cap vs M5 EMA20
input double            InpMaxEma20AtrDist      = 1.80;                // Max |Close - EMA20| in M5 ATR
input bool              InpShowPanel            = true;                // Show compact status panel
input bool              InpEnableJournal        = true;                // Write CSV decision journal
input bool              InpEnableDebugLogs      = false;               // Verbose debug logging

//+------------------------------------------------------------------+
//| Global module instances                                          |
//+------------------------------------------------------------------+
AQ_Config               g_cfg;
CAQSymbolAdapter        g_sym;
CAQStateStore           g_store;
CAQTelemetry            g_tel;
CAQMacroContext         g_macro;
CAQMarketStructure      g_struct;
CAQQuantFactors         g_factors;
CAQRegimeDetector       g_regime;
CAQNexusEngine          g_nexus;
CAQRiskGuardian         g_risk;
CAQExecutionEngine      g_exec;
CAQPositionManager      g_posmgr;

datetime                g_last_m5_bar_time = 0;
ENUM_AQ_REGIME          g_last_regime      = AQ_REGIME_UNKNOWN;
string                  g_last_decision    = "INIT";
string                  g_last_risk_status = "OK";

//+------------------------------------------------------------------+
//| Build config struct from inputs                                  |
//+------------------------------------------------------------------+
void LoadConfig()
  {
   g_cfg.preferred_symbol      = InpPreferredSymbol;
   g_cfg.magic_number          = InpMagicNumber;
   g_cfg.allow_live_trading    = InpAllowLiveTrading;
   g_cfg.live_auth_phrase      = InpLiveAuthPhrase;
   g_cfg.kill_switch           = InpKillSwitch;

   g_cfg.risk_per_trade_pct    = InpRiskPerTradePct;
   g_cfg.risk_hard_ceiling_pct = MathMin(0.50, MathMax(0.05, InpRiskHardCeilingPct));
   g_cfg.daily_dd_stop_pct     = MathMax(0.10, InpDailyDDStopPct);
   g_cfg.total_dd_stop_pct     = MathMax(0.50, InpTotalDDStopPct);
   g_cfg.max_agg_risk_pct      = MathMax(0.10, InpMaxAggRiskPct);
   g_cfg.max_positions         = MathMax(1, InpMaxPositions);
   g_cfg.min_rr_ratio          = MathMax(1.00, InpMinRRRatio);
   g_cfg.commission_per_lot_rt = MathMax(0.0, InpCommissionPerLotRT);
   g_cfg.slippage_buffer_pts   = MathMax(0.0, InpSlippageBufferPts);

   g_cfg.max_spread_points     = MathMax(0, InpMaxSpreadPoints);
   g_cfg.max_spread_atr_ratio  = MathMax(0.0, InpMaxSpreadAtrRatio);
   g_cfg.deviation_points      = InpDeviationPoints;
   g_cfg.cooldown_bars_m5      = MathMax(0, InpCooldownBarsM5);
   g_cfg.stale_tick_seconds    = MathMax(10, InpStaleTickSeconds);
   g_cfg.block_rollover_window = InpBlockRolloverWindow;
   g_cfg.rollover_start_hour   = MathMax(0, MathMin(23, InpRolloverStartHour));
   g_cfg.rollover_end_hour     = MathMax(0, MathMin(23, InpRolloverEndHour));

   g_cfg.sl_atr_mult           = MathMax(0.80, InpSlAtrMult);
   g_cfg.be_trigger_r          = MathMax(0.20, InpBreakEvenTriggerR);
   g_cfg.be_offset_pts         = MathMax(0.0, InpBreakEvenOffsetPts);
   g_cfg.trail_activate_r      = MathMax(0.50, InpTrailActivateR);
   g_cfg.trail_atr_mult        = MathMax(0.30, InpTrailAtrMult);
   g_cfg.manage_on_bar_close   = InpManageOnBarClose;
   g_cfg.tp_mode               = InpTPMode;
   g_cfg.tp1_r_multiple        = MathMax(0.50, InpTP1RMultiple);
   g_cfg.tp2_r_multiple        = MathMax(g_cfg.tp1_r_multiple, InpTP2RMultiple);
   g_cfg.partial_close_pct     = MathMax(10.0, MathMin(90.0, InpPartialClosePct));

   g_cfg.swing_lookback        = MathMax(2, MathMin(5, InpSwingLookback));
   g_cfg.min_conviction        = MathMax(0.35, MathMin(0.95, InpMinConviction));
   g_cfg.enable_trend          = InpEnableTrend;
   g_cfg.enable_vol_break      = InpEnableVolBreak;
   g_cfg.enable_liq_sweep      = InpEnableLiqSweep;
   g_cfg.enable_range_rev      = InpEnableRangeRev;
   g_cfg.require_h1_ema_align  = InpRequireH1EmaAlign;
   g_cfg.enable_pullback_cap   = InpEnablePullbackCap;
   g_cfg.max_ema20_atr_dist    = MathMax(0.50, InpMaxEma20AtrDist);
   g_cfg.show_panel            = InpShowPanel;
   g_cfg.enable_journal        = InpEnableJournal;
   g_cfg.enable_debug_logs     = InpEnableDebugLogs;
  }

//+------------------------------------------------------------------+
//| Refresh on-chart panel                                           |
//+------------------------------------------------------------------+
void RefreshUI(const double spread_pts)
  {
   AQ_SymbolSpec spec = g_sym.Spec();
   double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   AQ_PersistedState st = g_store.State();
   double d_dd = g_risk.ComputeDailyDrawdownPct(st, eq);
   double t_dd = g_risk.ComputeTotalDrawdownPct(st, eq);
   int open_pos = g_risk.CountOpenPositions(spec.symbol, g_cfg.magic_number);

   datetime now_srv = TimeCurrent();
   datetime next_reset = g_store.NextDailyResetTime(now_srv);
   string lock_reason = (StringLen(st.lock_reason) > 0) ? st.lock_reason : "NONE";

   string acc_mode = (spec.is_real ? "REAL" : "DEMO") + "/" + (spec.is_hedging ? "HEDG" : "NETT");
   string trade_state = "ACTIVE";
   if(g_cfg.kill_switch)
      trade_state = "KILL_SWITCH";
   else if(spec.is_real && (!g_cfg.allow_live_trading || g_cfg.live_auth_phrase != AQ_LIVE_AUTH_PHRASE))
      trade_state = "LIVE_LOCKED";
   else if(st.total_dd_locked)
      trade_state = "TOTAL_DD_LOCKED";
   else if(st.daily_dd_locked)
      trade_state = "DAILY_DD_LOCKED";

   g_tel.UpdatePanel(trade_state, spec.symbol, acc_mode, g_last_regime,
                     g_last_risk_status,
                     d_dd, g_cfg.daily_dd_stop_pct, st.daily_dd_locked, st.daily_dd_lock_time,
                     t_dd, g_cfg.total_dd_stop_pct, st.total_dd_locked, st.total_dd_lock_time,
                     lock_reason, next_reset, now_srv, open_pos, spread_pts, g_last_decision);
  }

//+------------------------------------------------------------------+
//| OnInit                                                           |
//+------------------------------------------------------------------+
int OnInit()
  {
   LoadConfig();
   g_tel.Initialize(g_cfg.show_panel, g_cfg.enable_debug_logs);

   string err = "";
   if(!g_sym.Initialize(g_cfg.preferred_symbol, err))
     {
      g_tel.Log("ERROR", "SymbolAdapter init failed: " + err);
      return INIT_FAILED;
     }

   AQ_SymbolSpec spec = g_sym.Spec();
   if(!g_factors.Initialize(spec.symbol, err))
     {
      g_tel.Log("ERROR", "QuantFactors init failed: " + err);
      return INIT_FAILED;
     }

   g_store.Initialize(spec.symbol, g_cfg.magic_number, g_cfg.enable_journal);
   g_tel.Log("INFO", "StateStore: " + g_store.LastInitMessage());

   if(InpManualDemoResetDailyDD)
     {
      string reset_msg = "";
      bool confirmed = (InpDemoResetConfirmPhrase == AQ_DEMO_RESET_PHRASE);
      bool ok = g_store.ManualDemoResetDailyLock(spec.is_demo, confirmed, AccountInfoDouble(ACCOUNT_EQUITY), reset_msg);
      g_tel.Log(ok ? "WARN" : "ERROR", "ManualDemoResetDailyDD: " + reset_msg);
     }

   g_posmgr.Initialize(spec.symbol, g_cfg.magic_number);

   if(spec.is_real && (!g_cfg.allow_live_trading || g_cfg.live_auth_phrase != AQ_LIVE_AUTH_PHRASE))
      g_tel.Log("WARN", "REAL account detected — NEW ENTRIES LOCKED pending explicit live authorization.");

   g_tel.Log("INFO", StringFormat("Initialized symbol=%s digits=%d tick_size=%.5f vol=[%.2f..%.2f step %.2f] mode=%s/%s fill=%d state=%s",
             spec.symbol, spec.digits, spec.tick_size, spec.volume_min, spec.volume_max, spec.volume_step,
             spec.is_real ? "REAL" : "DEMO",
             spec.is_hedging ? "HEDGING" : "NETTING",
             (int)spec.preferred_filling,
             g_store.StateFile()));

   EventSetTimer(10);
   RefreshUI(0.0);
   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
//| OnDeinit                                                         |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   EventKillTimer();
   g_factors.Deinitialize();
   g_store.Save();
   g_posmgr.SaveTracks();
   g_tel.DestroyPanel();
   g_tel.Log("INFO", StringFormat("Deinitialized reason=%d", reason));
  }

//+------------------------------------------------------------------+
//| OnTimer (periodic equity/DD anchor & UI refresh)                 |
//+------------------------------------------------------------------+
void OnTimer()
  {
   if(!g_sym.IsValid())
      return;
   double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   g_store.UpdateEquityAnchors(eq, TimeCurrent());
   MqlTick tick;
   double spr = g_sym.GetLiveQuote(tick, 0) ? g_sym.GetSpreadPoints(tick) : 0.0;
   RefreshUI(spr);
  }

//+------------------------------------------------------------------+
//| OnTradeTransaction (reconcile deals/fills/closures)              |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest &request,
                        const MqlTradeResult &result)
  {
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD)
      return;
   if(trans.symbol != g_sym.Symbol())
      return;

   if(HistoryDealSelect(trans.deal))
     {
      ulong d_magic = (ulong)HistoryDealGetInteger(trans.deal, DEAL_MAGIC);
      if(d_magic == g_cfg.magic_number)
        {
         double vol    = HistoryDealGetDouble(trans.deal, DEAL_VOLUME);
         double price  = HistoryDealGetDouble(trans.deal, DEAL_PRICE);
         double profit = HistoryDealGetDouble(trans.deal, DEAL_PROFIT);
         long entry    = HistoryDealGetInteger(trans.deal, DEAL_ENTRY);
         ulong pos_id  = (ulong)HistoryDealGetInteger(trans.deal, DEAL_POSITION_ID);
         g_tel.Log("INFO", StringFormat("Deal reconciled deal=%I64u pos_id=%I64u entry=%d vol=%.2f price=%.5f profit=%.2f",
                   trans.deal, pos_id, (int)entry, vol, price, profit));
         g_store.JournalEvent("DEAL", g_last_regime, AQ_DIR_NONE, 0.0, vol, price, 0.0, 0.0,
                              AQ_REASON_NONE, StringFormat("deal=%I64u pos_id=%I64u entry=%d profit=%.2f", trans.deal, pos_id, (int)entry, profit));
        }
     }
  }

//+------------------------------------------------------------------+
//| OnTick                                                           |
//+------------------------------------------------------------------+
void OnTick()
  {
   AQ_SymbolSpec spec = g_sym.Spec();
   if(!spec.valid)
      return;

   MqlTick tick;
   bool quote_ok = g_sym.GetLiveQuote(tick, g_cfg.stale_tick_seconds);
   double spread_pts = quote_ok ? g_sym.GetSpreadPoints(tick) : 0.0;

   // 1. Check new closed M5 bar
   datetime bar_time = iTime(spec.symbol, PERIOD_M5, 0);
   bool is_new_bar = (bar_time > 0 && bar_time != g_last_m5_bar_time);

   // 2. Position Protection runs independently of signal modules
   //    Hard SL/TP always remain active on the broker server; BE/Trail/Partial run on bar-close when parity mode is enabled.
   if(!g_cfg.manage_on_bar_close || is_new_bar)
     {
      double atr_m5 = g_factors.GetCurrentAtrM5();
      g_posmgr.Manage(g_cfg, g_sym, g_exec, g_tel, atr_m5);
     }

   // 3. Run expensive multi-timeframe signal analysis ONLY on new closed M5 bar
   if(!is_new_bar)
     {
      RefreshUI(spread_pts);
      return;
     }
   g_last_m5_bar_time = bar_time;

   if(!quote_ok)
     {
      g_last_decision    = "STALE_DATA";
      g_last_risk_status = "BLOCK";
      g_tel.Log("DEBUG", "Skipped new M5 bar due to stale/invalid quote");
      RefreshUI(spread_pts);
      return;
     }

   // 3. Gather specialist snapshots
   AQ_MacroSnapshot     macro   = g_macro.Evaluate(g_cfg);
   AQ_StructureSnapshot structS = g_struct.Analyze(spec.symbol, g_cfg.swing_lookback);
   AQ_FactorSnapshot    factors = g_factors.Evaluate(spread_pts, spec.point);
   AQ_RegimeSnapshot    reg     = g_regime.Classify(structS, factors);
   g_last_regime = reg.regime;

   // 4. NEXUS orchestration (may produce NO_TRADE)
   AQ_SignalCandidate sig = g_nexus.Decide(g_cfg, g_sym, tick, macro, structS, factors, reg);

   // 5. Independent Risk Guardian hard gate
   AQ_RiskApproval risk = g_risk.Evaluate(g_cfg, g_sym, g_store, tick, factors, sig);

   if(!risk.approved)
     {
      g_last_decision    = AQ_ReasonToString(risk.reason);
      g_last_risk_status = (risk.reason == AQ_REASON_NO_SIGNAL || risk.reason == AQ_REASON_REGIME_NO_TRADE ||
                            risk.reason == AQ_REASON_LOW_CONVICTION || risk.reason == AQ_REASON_MTF_CONFLICT) ? "OK" : "BLOCK";
      g_store.RecordDecision(false, false, sig.signal_bar_time, sig.setup_id);
      g_store.JournalEvent("REJECT", reg.regime, sig.direction, sig.conviction, 0.0,
                           sig.entry_price, sig.sl_price, sig.tp2_price, risk.reason, risk.detail);
      g_tel.Log("DEBUG", StringFormat("Decision NO_TRADE/REJECT reason=%s detail=%s", AQ_ReasonToString(risk.reason), risk.detail));
      RefreshUI(spread_pts);
      return;
     }

   // 6. Execute approved order
   g_last_risk_status = "OK";
   AQ_TradeExecResult eres = g_exec.OpenMarket(g_cfg, g_sym, sig, risk.volume);
   if(eres.success)
     {
      if(eres.position_ticket > 0)
         g_posmgr.RegisterOpenedPosition(eres.position_ticket, eres.executed_price > 0.0 ? eres.executed_price : sig.entry_price, sig.sl_price);
      g_last_decision = StringFormat("SENT %s %.2f%s", AQ_DirectionToString(sig.direction), eres.executed_volume, eres.partial_fill ? " (PF)" : "");
      g_store.RecordDecision(true, true, sig.signal_bar_time, sig.setup_id);
      g_store.JournalEvent("OPEN", reg.regime, sig.direction, sig.conviction, eres.executed_volume,
                           eres.executed_price, sig.sl_price,
                           (g_cfg.tp_mode == AQ_TP_HYBRID_PARTIAL ? sig.tp2_price : sig.tp1_price),
                           AQ_REASON_SIGNAL_APPROVED,
                           StringFormat("rc=%u order=%I64u deal=%I64u pos=%I64u pf=%d %s",
                                        eres.retcode, eres.order_ticket, eres.deal_ticket, eres.position_ticket,
                                        eres.partial_fill ? 1 : 0, sig.rationale));
      g_tel.Log("INFO", StringFormat("Order OPEN OK dir=%s vol=%.2f/%.2f pf=%d pos=%I64u price=%.5f sl=%.5f tp1=%.5f tp2=%.5f risk=%.2f%% %s",
                AQ_DirectionToString(sig.direction), eres.executed_volume, eres.requested_volume,
                eres.partial_fill ? 1 : 0, eres.position_ticket, eres.executed_price,
                sig.sl_price, sig.tp1_price, sig.tp2_price, risk.risk_pct_actual, eres.comment));
     }
   else
     {
      g_last_decision = StringFormat("EXEC_FAIL %u", eres.retcode);
      g_store.RecordDecision(true, false, sig.signal_bar_time, sig.setup_id);
      g_store.JournalEvent("EXEC_FAIL", reg.regime, sig.direction, sig.conviction, risk.volume,
                           sig.entry_price, sig.sl_price, sig.tp2_price,
                           AQ_REASON_ORDER_SEND_FAILED,
                           StringFormat("rc=%u %s", eres.retcode, eres.comment));
      g_tel.Log("ERROR", StringFormat("Order OPEN FAILED rc=%u %s", eres.retcode, eres.comment));
     }

   RefreshUI(spread_pts);
  }
//+------------------------------------------------------------------+
