//+------------------------------------------------------------------+
//|                                            AQ_RegimeDetector.mqh |
//|                    AURUM QUANT AI — Market Regime Classifier     |
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#ifndef __AQ_REGIME_DETECTOR_MQH__
#define __AQ_REGIME_DETECTOR_MQH__

#property strict

#include "AQ_Types.mqh"

class CAQRegimeDetector
  {
public:
   AQ_RegimeSnapshot Classify(const AQ_StructureSnapshot &st, const AQ_FactorSnapshot &f) const
     {
      AQ_RegimeSnapshot out;
      ZeroMemory(out);

      if(!st.valid || !f.valid || f.atr_m5 <= AQ_EPS)
        {
         out.valid     = false;
         out.regime    = AQ_REGIME_NO_TRADE;
         out.rationale = "INVALID_INPUT_SNAPSHOT";
         return out;
        }

      out.valid = true;

      // 1. Liquidity sweep reversal takes priority when sweep occurs at M5/M15 extreme
      bool sweep_bull = (st.m5.bull_liq_sweep || st.m15.bull_liq_sweep) && (f.rsi_m5 < 42.0);
      bool sweep_bear = (st.m5.bear_liq_sweep || st.m15.bear_liq_sweep) && (f.rsi_m5 > 58.0);
      if(sweep_bull || sweep_bear)
        {
         out.regime     = AQ_REGIME_LIQ_SWEEP_REV;
         out.confidence = (st.m5.bull_liq_sweep && st.m15.bull_liq_sweep) || (st.m5.bear_liq_sweep && st.m15.bear_liq_sweep) ? 0.85 : 0.72;
         out.rationale  = sweep_bull ? "BULL_LIQ_SWEEP_EXTREME" : "BEAR_LIQ_SWEEP_EXTREME";
         return out;
        }

      // 2. Volatility breakout (Bollinger expansion + elevated tick volume + close outside bands)
      bool bb_expand = (f.bb_width_avg_m5 > AQ_EPS) && (f.bb_width_m5 > f.bb_width_avg_m5 * 1.25);
      bool outside_bb = (f.close_m5 > f.bb_upper_m5 || f.close_m5 < f.bb_lower_m5);
      if(bb_expand && outside_bb && f.tick_vol_z_m5 > 0.8 && f.adx_m5 >= 20.0)
        {
         out.regime     = AQ_REGIME_VOL_BREAKOUT;
         out.confidence = MathMin(0.90, 0.65 + 0.08 * f.tick_vol_z_m5);
         out.rationale  = "BB_EXPANSION_VOL_BREAKOUT";
         return out;
        }

      // 3. Trend regime (ADX strong + EMA stack aligned + H1 EMA bias)
      bool bull_stack = (f.ema20_m5 > f.ema50_m5 && f.ema50_m5 > f.ema200_m5);
      bool bear_stack = (f.ema20_m5 < f.ema50_m5 && f.ema50_m5 < f.ema200_m5);
      if(f.adx_m5 >= 22.0 && (bull_stack || bear_stack))
        {
         out.regime     = AQ_REGIME_TREND;
         out.confidence = MathMin(0.92, 0.60 + (f.adx_m5 - 22.0) / 50.0);
         out.rationale  = bull_stack ? "BULL_TREND_STACK" : "BEAR_TREND_STACK";
         return out;
        }

      // 4. Range / mean-reversion (low ADX, compressed/normal BB width)
      bool bb_normal = (f.bb_width_avg_m5 <= AQ_EPS) || (f.bb_width_m5 <= f.bb_width_avg_m5 * 1.15);
      if(f.adx_m5 < 19.0 && bb_normal)
        {
         out.regime     = AQ_REGIME_RANGE_REVERSION;
         out.confidence = MathMin(0.80, 0.58 + (19.0 - f.adx_m5) / 40.0);
         out.rationale  = "LOW_ADX_RANGE_MEAN_REV";
         return out;
        }

      // 5. Ambiguous transition -> NO_TRADE
      out.regime     = AQ_REGIME_NO_TRADE;
      out.confidence = 0.0;
      out.rationale  = "TRANSITION_NO_CLEAR_REGIME";
      return out;
     }
  };

#endif // __AQ_REGIME_DETECTOR_MQH__
//+------------------------------------------------------------------+
