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

   PrintFormat("=== UNIT TEST SUMMARY: PASS=%d FAIL=%d ===", g_pass, g_fail);
  }
//+------------------------------------------------------------------+
