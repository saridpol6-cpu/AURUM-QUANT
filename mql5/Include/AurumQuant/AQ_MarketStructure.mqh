//+------------------------------------------------------------------+
//|                                           AQ_MarketStructure.mqh |
//|           AURUM QUANT AI — Objective Closed-Bar Market Structure |
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#ifndef __AQ_MARKET_STRUCTURE_MQH__
#define __AQ_MARKET_STRUCTURE_MQH__

#property strict

#include "AQ_Types.mqh"

class CAQMarketStructure
  {
private:
   bool IsSwingHigh(const MqlRates &rates[], const int idx, const int total, const int lb) const
     {
      if(idx - lb < 1 || idx + lb >= total)
         return false;
      double h = rates[idx].high;
      for(int k = 1; k <= lb; k++)
        {
         if(rates[idx - k].high >= h || rates[idx + k].high > h)
            return false;
        }
      return true;
     }

   bool IsSwingLow(const MqlRates &rates[], const int idx, const int total, const int lb) const
     {
      if(idx - lb < 1 || idx + lb >= total)
         return false;
      double l = rates[idx].low;
      for(int k = 1; k <= lb; k++)
        {
         if(rates[idx - k].low <= l || rates[idx + k].low < l)
            return false;
        }
      return true;
     }

   AQ_TimeframeStructure AnalyzeTF(const string symbol, const ENUM_TIMEFRAMES tf, const int lb) const
     {
      AQ_TimeframeStructure out;
      ZeroMemory(out);
      out.tf   = tf;
      out.bias = AQ_BIAS_NEUTRAL;

      int lookback = MathMax(2, MathMin(5, lb));
      int bars_needed = 100;
      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      int copied = CopyRates(symbol, tf, 0, bars_needed, rates);
      if(copied < (lookback * 2 + 20))
         return out;

      out.valid    = true;
      out.bar_time = rates[1].time; // Last fully closed bar

      // Find two most recent confirmed swing highs and lows (strictly closed bars)
      int sh_found = 0, sl_found = 0;
      int sh_idx[2]; sh_idx[0] = -1; sh_idx[1] = -1;
      int sl_idx[2]; sl_idx[0] = -1; sl_idx[1] = -1;

      for(int i = 1 + lookback; i < copied - lookback; i++)
        {
         if(sh_found < 2 && IsSwingHigh(rates, i, copied, lookback))
           {
            sh_idx[sh_found] = i;
            sh_found++;
           }
         if(sl_found < 2 && IsSwingLow(rates, i, copied, lookback))
           {
            sl_idx[sl_found] = i;
            sl_found++;
           }
         if(sh_found >= 2 && sl_found >= 2)
            break;
        }

      if(sh_found >= 1) out.last_swing_high = rates[sh_idx[0]].high;
      if(sh_found >= 2) out.prev_swing_high = rates[sh_idx[1]].high;
      if(sl_found >= 1) out.last_swing_low  = rates[sl_idx[0]].low;
      if(sl_found >= 2) out.prev_swing_low  = rates[sl_idx[1]].low;

      out.nearest_resistance = out.last_swing_high;
      out.nearest_support    = out.last_swing_low;

      // Objective structural bias: HH+HL = bullish, LH+LL = bearish
      bool hh = (sh_found >= 2 && out.last_swing_high > out.prev_swing_high);
      bool hl = (sl_found >= 2 && out.last_swing_low  > out.prev_swing_low);
      bool lh = (sh_found >= 2 && out.last_swing_high < out.prev_swing_high);
      bool ll = (sl_found >= 2 && out.last_swing_low  < out.prev_swing_low);

      double c1 = rates[1].close;
      double c2 = rates[2].close;

      if(hh && hl)
         out.bias = AQ_BIAS_BULLISH;
      else if(lh && ll)
         out.bias = AQ_BIAS_BEARISH;
      else if(out.last_swing_high > 0.0 && c1 > out.last_swing_high)
         out.bias = AQ_BIAS_BULLISH;
      else if(out.last_swing_low > 0.0 && c1 < out.last_swing_low)
         out.bias = AQ_BIAS_BEARISH;

      // BOS / CHoCH on last closed bar (shift 1) relative to confirmed swing
      if(out.last_swing_high > 0.0 && c1 > out.last_swing_high && c2 <= out.last_swing_high)
        {
         if(out.bias == AQ_BIAS_BULLISH) out.bull_bos = true;
         else out.bull_choch = true;
        }
      if(out.last_swing_low > 0.0 && c1 < out.last_swing_low && c2 >= out.last_swing_low)
        {
         if(out.bias == AQ_BIAS_BEARISH) out.bear_bos = true;
         else out.bear_choch = true;
        }

      // Liquidity sweep on last 2 closed bars: wick beyond confirmed swing, close back inside
      if(out.last_swing_low > 0.0)
        {
         bool swept_low = (rates[1].low < out.last_swing_low && rates[1].close > out.last_swing_low) ||
                          (rates[2].low < out.last_swing_low && rates[2].close > out.last_swing_low && rates[1].close > out.last_swing_low);
         out.bull_liq_sweep = swept_low;
        }
      if(out.last_swing_high > 0.0)
        {
         bool swept_high = (rates[1].high > out.last_swing_high && rates[1].close < out.last_swing_high) ||
                           (rates[2].high > out.last_swing_high && rates[2].close < out.last_swing_high && rates[1].close < out.last_swing_high);
         out.bear_liq_sweep = swept_high;
        }

      // Objective 3-candle Fair Value Gap (FVG) on closed bars [1,2,3]
      double min_gap = MathMax(rates[2].high - rates[2].low, AQ_EPS) * 0.15;
      if(rates[1].low > rates[3].high && (rates[1].low - rates[3].high) >= min_gap)
         out.bull_fvg = true;
      if(rates[1].high < rates[3].low && (rates[3].low - rates[1].high) >= min_gap)
         out.bear_fvg = true;

      // Simple Order Block: last opposing candle immediately before displacement candle
      for(int j = 2; j <= 10 && j + 1 < copied; j++)
        {
         bool bull_disp = (rates[j - 1].close > rates[j - 1].open) &&
                          ((rates[j - 1].close - rates[j - 1].open) > MathAbs(rates[j].close - rates[j].open) * 1.3);
         if(out.bull_ob_high == 0.0 && rates[j].close < rates[j].open && bull_disp)
           {
            out.bull_ob_low  = rates[j].low;
            out.bull_ob_high = rates[j].high;
           }

         bool bear_disp = (rates[j - 1].close < rates[j - 1].open) &&
                          ((rates[j - 1].open - rates[j - 1].close) > MathAbs(rates[j].close - rates[j].open) * 1.3);
         if(out.bear_ob_high == 0.0 && rates[j].close > rates[j].open && bear_disp)
           {
            out.bear_ob_low  = rates[j].low;
            out.bear_ob_high = rates[j].high;
           }
         if(out.bull_ob_high > 0.0 && out.bear_ob_high > 0.0)
            break;
        }

      return out;
     }

public:
   AQ_StructureSnapshot Analyze(const string symbol, const int swing_lookback) const
     {
      AQ_StructureSnapshot snap;
      ZeroMemory(snap);

      snap.d1  = AnalyzeTF(symbol, PERIOD_D1,  swing_lookback);
      snap.h4  = AnalyzeTF(symbol, PERIOD_H4,  swing_lookback);
      snap.h1  = AnalyzeTF(symbol, PERIOD_H1,  swing_lookback);
      snap.m15 = AnalyzeTF(symbol, PERIOD_M15, swing_lookback);
      snap.m5  = AnalyzeTF(symbol, PERIOD_M5,  swing_lookback);

      snap.valid = (snap.d1.valid && snap.h4.valid && snap.h1.valid && snap.m15.valid && snap.m5.valid);
      return snap;
     }
  };

#endif // __AQ_MARKET_STRUCTURE_MQH__
//+------------------------------------------------------------------+
