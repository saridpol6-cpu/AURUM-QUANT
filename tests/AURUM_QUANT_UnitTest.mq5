//+------------------------------------------------------------------+
//|                                      AURUM_QUANT_UnitTest.mq5    |
//|         AURUM QUANT AI — Native MQL5 Compile & Smoke Test Script |
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#property copyright "Copyright 2026, AURUM-QUANT"
#property version   "1.00"
#property strict

#include <AurumQuant/AQ_Types.mqh>
#include <AurumQuant/AQ_SymbolAdapter.mqh>
#include <AurumQuant/AQ_StateStore.mqh>
#include <AurumQuant/AQ_RegimeDetector.mqh>
#include <AurumQuant/AQ_RiskGuardian.mqh>
#include <AurumQuant/AQ_ExecutionEngine.mqh>
#include <AurumQuant/AQ_PositionManager.mqh>

int g_pass = 0;
int g_fail = 0;

void Check(const bool cond, const string label)
  {
   if(cond)
     {
      g_pass++;
      Print("[PASS] ", label);
     }
   else
     {
      g_fail++;
      Print("[FAIL] ", label);
     }
  }

void OnStart()
  {
   CAQSymbolAdapter sym;
   string err = "";
   bool ok = sym.Initialize("", err);
   Check(ok, "SymbolAdapter auto-detect XAUUSD: " + (ok ? sym.Symbol() : err));

   if(ok)
     {
      AQ_SymbolSpec spec = sym.Spec();
      Check(spec.volume_min > 0.0 && spec.volume_step > 0.0, "Broker volume specs valid");
      double floored = sym.FloorVolume(spec.volume_min * 0.5);
      Check(floored == 0.0, "FloorVolume below min lot returns 0 (never rounds up)");
      double floored_step = sym.FloorVolume(spec.volume_min + spec.volume_step * 1.9);
      Check(floored_step <= spec.volume_min + spec.volume_step + AQ_EPS, "FloorVolume floors to step");
     }

   CAQRiskGuardian risk;
   AQ_PersistedState st;
   ZeroMemory(st);
   st.day_start_equity = 3000.0;
   st.equity_hwm       = 3200.0;
   Check(MathAbs(risk.ComputeDailyDrawdownPct(st, 2940.0) - 2.0) < 1e-6, "Daily DD calculation exact (2.0%)");
   Check(MathAbs(risk.ComputeTotalDrawdownPct(st, 3008.0) - 6.0) < 1e-6, "Total DD calculation exact (6.0%)");

   CAQRegimeDetector det;
   AQ_StructureSnapshot s;
   AQ_FactorSnapshot f;
   ZeroMemory(s);
   ZeroMemory(f);
   s.valid = true;
   f.valid = true;
   f.atr_m5 = 2.0;
   f.adx_m5 = 28.0;
   f.ema20_m5 = 2655.0;
   f.ema50_m5 = 2650.0;
   f.ema200_m5 = 2640.0;
   AQ_RegimeSnapshot reg = det.Classify(s, f);
   Check(reg.regime == AQ_REGIME_TREND, "RegimeDetector classifies bullish TREND");

   f.adx_m5 = 14.0;
   f.bb_width_m5 = 0.005;
   f.bb_width_avg_m5 = 0.006;
   reg = det.Classify(s, f);
   Check(reg.regime == AQ_REGIME_RANGE_REVERSION, "RegimeDetector classifies RANGE_REVERSION");

   // Regression: retcode string mapping
   Check(AQ_RetcodeToString(TRADE_RETCODE_DONE_PARTIAL) == "DONE_PARTIAL", "Retcode DONE_PARTIAL label");
   Check(AQ_RetcodeToString(TRADE_RETCODE_INVALID_FILL) == "INVALID_FILL", "Retcode INVALID_FILL label");
   Check(AQ_RetcodeToString(TRADE_RETCODE_FROZEN) == "FROZEN", "Retcode FROZEN label");

   // Regression: PositionManager persist/restore initial_r_price & partial_done across restart
   ulong test_login = 99999999;
   ulong test_magic = 88888888;
   ulong test_pos_id = 77771234;
   CAQPositionManager pm1;
   pm1.InitializeForKey(test_login, "TESTXAU", test_magic);
   Check(pm1.RegisterOpenedPosition(test_pos_id, 2650.00, 2647.50), "PositionManager persists initial R");
   Check(!pm1.HasPartialDone(test_pos_id), "partial_done defaults to false");
   Check(pm1.MarkPartialDone(test_pos_id), "PositionManager persists partial_done=true");

   // Duplicate register must NOT overwrite initial R
   pm1.RegisterOpenedPosition(test_pos_id, 2655.00, 2640.00);
   CAQPositionManager pm2;
   pm2.InitializeForKey(test_login, "TESTXAU", test_magic);
   Check(MathAbs(pm2.GetInitialR(test_pos_id) - 2.50) < 1e-6, "PositionManager restores exact initial R after restart");
   Check(pm2.HasPartialDone(test_pos_id), "PositionManager restores partial_done=true (blocks duplicate partial close)");

   // Cleanup test file
   FileDelete(pm1.MetaFile(), FILE_COMMON);

   // Regression: StateStore DD Lock lifecycle (sticky, restart, new day, Total DD persists, identity mismatch, corrupt)
   ulong dd_login = 77700001;
   ulong dd_magic = 77700002;
   string dd_sym  = "TESTDDXAU";
   CAQStateStore ss1;
   ss1.InitializeForKey(dd_login, dd_sym, dd_magic, false);
   FileDelete(ss1.StateFile(), FILE_COMMON);
   ss1.InitializeForKey(dd_login, dd_sym, dd_magic, false);
   Check(!ss1.State().daily_dd_locked && !ss1.State().total_dd_locked, "DD Lock fresh state unlocked");

   datetime day1 = D'2026.12.13 10:00:00';
   ss1.UpdateEquityAnchors(3000.0, day1);
   ss1.SetDailyDDLocked(true, day1);
   Check(ss1.State().daily_dd_locked && ss1.State().lock_reason == "DAILY_DD_STOP", "Daily DD Lock activates with reason");

   // Same server day lower DD must NOT unlock
   ss1.UpdateEquityAnchors(2980.0, day1 + 3600);
   Check(ss1.State().daily_dd_locked, "Daily DD Lock remains sticky on same server day");

   // Restart during locked day preserves lock
   CAQStateStore ss2;
   ss2.InitializeForKey(dd_login, dd_sym, dd_magic, false);
   Check(ss2.State().daily_dd_locked && ss2.State().daily_dd_lock_time > 0, "Daily DD Lock + lock_time survive restart");

   // Identity mismatch must be rejected
   string mismatch_reason = "";
   Check(!ss2.Load(dd_login + 1, dd_sym, dd_magic, mismatch_reason) && StringFind(mismatch_reason, "IDENTITY_MISMATCH") >= 0,
         "StateStore rejects mismatched Account Login");

   // Total DD Lock must NOT clear on new server day; Daily DD Lock MUST clear on new server day
   ss2.SetTotalDDLocked(true, day1 + 7200);
   datetime day2 = D'2026.12.14 00:05:00';
   ss2.UpdateEquityAnchors(2990.0, day2);
   Check(!ss2.State().daily_dd_locked, "New server day resets Daily DD Lock");
   Check(ss2.State().total_dd_locked && ss2.State().lock_reason == "TOTAL_DD_STOP", "Total DD Lock persists across new server day");

   FileDelete(ss1.StateFile(), FILE_COMMON);

   PrintFormat("=== UNIT TEST SUMMARY: PASS=%d FAIL=%d ===", g_pass, g_fail);
  }
//+------------------------------------------------------------------+
