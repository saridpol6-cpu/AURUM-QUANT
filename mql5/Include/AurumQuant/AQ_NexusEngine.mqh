//+------------------------------------------------------------------+
//|                                               AQ_NexusEngine.mqh |
//|          AURUM QUANT AI — NEXUS Reliability-Weighted Orchestrator|
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#ifndef __AQ_NEXUS_ENGINE_MQH__
#define __AQ_NEXUS_ENGINE_MQH__

#property strict

#include "AQ_Types.mqh"
#include "AQ_SymbolAdapter.mqh"

class CAQNexusEngine
  {
private:
   // Reliability-weighted directional score in [-1, +1]
   // Positive = Bullish evidence, Negative = Bearish evidence
   double MtfAlignmentScore(const AQ_StructureSnapshot &st, double &conflict_penalty) const
     {
      conflict_penalty = 0.0;
      double w_d1 = 0.25, w_h4 = 0.25, w_h1 = 0.22, w_m15 = 0.16, w_m5 = 0.12;
      double score = w_d1 * (double)st.d1.bias
                   + w_h4 * (double)st.h4.bias
                   + w_h1 * (double)st.h1.bias
                   + w_m15 * (double)st.m15.bias
                   + w_m5 * (double)st.m5.bias;

      // Penalize direct conflict between D1/H4 macro bias and M5 execution bias
      int htf = (int)st.d1.bias + (int)st.h4.bias;
      if((htf >= 2 && st.m5.bias == AQ_BIAS_BEARISH) || (htf <= -2 && st.m5.bias == AQ_BIAS_BULLISH))
         conflict_penalty = 0.25;

      return score;
     }

   double StructureEventScore(const AQ_TimeframeStructure &tf) const
     {
      double s = 0.0;
      if(tf.bull_bos)       s += 0.35;
      if(tf.bear_bos)       s -= 0.35;
      if(tf.bull_choch)     s += 0.25;
      if(tf.bear_choch)     s -= 0.25;
      if(tf.bull_fvg)       s += 0.20;
      if(tf.bear_fvg)       s -= 0.20;
      if(tf.bull_liq_sweep) s += 0.30;
      if(tf.bear_liq_sweep) s -= 0.30;
      return MathMax(-1.0, MathMin(1.0, s));
     }

   double FactorMomentumScore(const AQ_FactorSnapshot &f) const
     {
      double s = 0.0;
      if(f.ema20_m5 > f.ema50_m5) s += 0.25; else if(f.ema20_m5 < f.ema50_m5) s -= 0.25;
      if(f.ema50_h1 > f.ema200_h1) s += 0.25; else if(f.ema50_h1 < f.ema200_h1) s -= 0.25;
      if(f.plus_di_m5 > f.minus_di_m5) s += 0.15; else if(f.minus_di_m5 > f.plus_di_m5) s -= 0.15;
      if(f.roc_m5 > 0.02) s += 0.15; else if(f.roc_m5 < -0.02) s -= 0.15;
      if(f.vwap_m5 > 0.0)
        {
         if(f.close_m5 > f.vwap_m5) s += 0.20;
         else if(f.close_m5 < f.vwap_m5) s -= 0.20;
        }
      return MathMax(-1.0, MathMin(1.0, s));
     }

public:
   AQ_SignalCandidate Decide(const AQ_Config &cfg,
                             const CAQSymbolAdapter &sym,
                             const MqlTick &tick,
                             const AQ_MacroSnapshot &macro,
                             const AQ_StructureSnapshot &st,
                             const AQ_FactorSnapshot &f,
                             const AQ_RegimeSnapshot &reg) const
     {
      AQ_SignalCandidate sig;
      ZeroMemory(sig);
      sig.direction       = AQ_DIR_NONE;
      sig.regime          = reg.regime;
      sig.signal_bar_time = f.bar_time_m5;
      sig.reject_reason   = AQ_REASON_NO_SIGNAL;

      if(!macro.valid || !st.valid || !f.valid || !reg.valid)
        {
         sig.reject_reason = AQ_REASON_STALE_DATA;
         sig.rationale     = "INVALID_UPSTREAM_SNAPSHOT";
         return sig;
        }

      if(macro.in_rollover_window)
        {
         sig.reject_reason = AQ_REASON_MARKET_CLOSED;
         sig.rationale     = "BLOCKED_ROLLOVER_WINDOW";
         return sig;
        }

      if(reg.regime == AQ_REGIME_NO_TRADE || reg.regime == AQ_REGIME_UNKNOWN)
        {
         sig.reject_reason = AQ_REASON_REGIME_NO_TRADE;
         sig.rationale     = reg.rationale;
         return sig;
        }

      // Regime enable filter
      bool reg_enabled = false;
      if(reg.regime == AQ_REGIME_TREND)                reg_enabled = cfg.enable_trend;
      else if(reg.regime == AQ_REGIME_VOL_BREAKOUT)    reg_enabled = cfg.enable_vol_break;
      else if(reg.regime == AQ_REGIME_LIQ_SWEEP_REV)   reg_enabled = cfg.enable_liq_sweep;
      else if(reg.regime == AQ_REGIME_RANGE_REVERSION) reg_enabled = cfg.enable_range_rev;

      if(!reg_enabled)
        {
         sig.reject_reason = AQ_REASON_REGIME_NO_TRADE;
         sig.rationale     = "REGIME_DISABLED_" + AQ_RegimeToString(reg.regime);
         return sig;
        }

      double conflict_penalty = 0.0;
      double mtf_score    = MtfAlignmentScore(st, conflict_penalty);
      double struct_score = 0.55 * StructureEventScore(st.m5) + 0.45 * StructureEventScore(st.m15);
      double quant_score  = FactorMomentumScore(f);

      double combined = 0.0;
      ENUM_AQ_DIRECTION dir = AQ_DIR_NONE;

      // Regime-aware evidence weighting
      if(reg.regime == AQ_REGIME_TREND)
        {
         combined = 0.42 * mtf_score + 0.28 * quant_score + 0.30 * struct_score;
         if(combined > 0.0) combined -= conflict_penalty;
         else               combined += conflict_penalty;

         if(combined >= cfg.min_conviction && st.h1.bias != AQ_BIAS_BEARISH && f.rsi_m5 < 72.0)
            dir = AQ_DIR_BUY;
         else if(combined <= -cfg.min_conviction && st.h1.bias != AQ_BIAS_BULLISH && f.rsi_m5 > 28.0)
            dir = AQ_DIR_SELL;
        }
      else if(reg.regime == AQ_REGIME_VOL_BREAKOUT)
        {
         combined = 0.35 * quant_score + 0.35 * struct_score + 0.30 * mtf_score;
         if(f.close_m5 > f.bb_upper_m5 && combined >= cfg.min_conviction)
            dir = AQ_DIR_BUY;
         else if(f.close_m5 < f.bb_lower_m5 && combined <= -cfg.min_conviction)
            dir = AQ_DIR_SELL;
        }
      else if(reg.regime == AQ_REGIME_LIQ_SWEEP_REV)
        {
         // Counter-move after sweep, weighted heavily on M5/M15 sweep + RSI stretch
         if((st.m5.bull_liq_sweep || st.m15.bull_liq_sweep) && f.rsi_m5 < 42.0 && !macro.is_friday_late)
           {
            dir = AQ_DIR_BUY;
            combined = MathMax(0.62, reg.confidence - 0.10 * (st.h4.bias == AQ_BIAS_BEARISH ? 1.0 : 0.0));
           }
         else if((st.m5.bear_liq_sweep || st.m15.bear_liq_sweep) && f.rsi_m5 > 58.0 && !macro.is_friday_late)
           {
            dir = AQ_DIR_SELL;
            combined = -MathMax(0.62, reg.confidence - 0.10 * (st.h4.bias == AQ_BIAS_BULLISH ? 1.0 : 0.0));
           }
        }
      else if(reg.regime == AQ_REGIME_RANGE_REVERSION)
        {
         // Mean reversion toward BB mid / VWAP only in low-ADX range
         if(f.close_m5 <= f.bb_lower_m5 && f.rsi_m5 < 34.0 && st.h4.bias != AQ_BIAS_BEARISH)
           {
            dir = AQ_DIR_BUY;
            combined = 0.60;
           }
         else if(f.close_m5 >= f.bb_upper_m5 && f.rsi_m5 > 66.0 && st.h4.bias != AQ_BIAS_BULLISH)
           {
            dir = AQ_DIR_SELL;
            combined = -0.60;
           }
        }

      double abs_conv = MathAbs(combined);
      sig.conviction  = MathMin(1.0, abs_conv);

      if(dir == AQ_DIR_NONE)
        {
         sig.reject_reason = (conflict_penalty > 0.0) ? AQ_REASON_MTF_CONFLICT : AQ_REASON_LOW_CONVICTION;
         sig.rationale     = StringFormat("NO_TRADE conv=%.2f reg=%s mtf=%.2f st=%.2f q=%.2f",
                                          combined, AQ_RegimeToString(reg.regime), mtf_score, struct_score, quant_score);
         return sig;
        }

      if(abs_conv < cfg.min_conviction)
        {
         sig.reject_reason = AQ_REASON_LOW_CONVICTION;
         sig.rationale     = StringFormat("LOW_CONV %.2f < %.2f", abs_conv, cfg.min_conviction);
         return sig;
        }

      // Optional H1 EMA(50/200) & M5 EMA(20) alignment filter
      if(cfg.require_h1_ema_align)
        {
         bool h1_ok = (dir == AQ_DIR_BUY)
                      ? (f.ema50_h1 > f.ema200_h1 && f.close_m5 > f.ema20_m5)
                      : (f.ema50_h1 < f.ema200_h1 && f.close_m5 < f.ema20_m5);
         if(!h1_ok)
           {
            sig.reject_reason = AQ_REASON_MTF_CONFLICT;
            sig.rationale     = "H1_EMA_ALIGN_MISMATCH";
            return sig;
           }
        }

      // Anti-chasing filter: skip entries overextended from M5 EMA20
      if(cfg.enable_pullback_cap && cfg.max_ema20_atr_dist > 0.0 && f.atr_m5 > AQ_EPS)
        {
         double dist_atr = MathAbs(f.close_m5 - f.ema20_m5) / f.atr_m5;
         if(dist_atr > cfg.max_ema20_atr_dist)
           {
            sig.reject_reason = AQ_REASON_VOLATILITY_ABNORMAL;
            sig.rationale     = StringFormat("OVEREXTENDED_FROM_EMA20 %.2f > %.2f ATR", dist_atr, cfg.max_ema20_atr_dist);
            return sig;
           }
        }

      // Compute deterministic SL / Hybrid TP anchored to ATR(M5) and structure
      double entry = (dir == AQ_DIR_BUY) ? tick.ask : tick.bid;
      double atr_buf = f.atr_m5 * MathMax(0.8, cfg.sl_atr_mult);
      double min_stop = MathMax(sym.MinStopDistancePrice(), f.atr_m5 * 0.9);
      double sl_dist = MathMax(atr_buf, min_stop);

      if(reg.regime == AQ_REGIME_LIQ_SWEEP_REV)
        {
         if(dir == AQ_DIR_BUY && st.m5.last_swing_low > 0.0 && st.m5.last_swing_low < entry)
            sl_dist = MathMax(min_stop, (entry - st.m5.last_swing_low) + f.atr_m5 * 0.35);
         else if(dir == AQ_DIR_SELL && st.m5.last_swing_high > 0.0 && st.m5.last_swing_high > entry)
            sl_dist = MathMax(min_stop, (st.m5.last_swing_high - entry) + f.atr_m5 * 0.35);
        }

      // Cap extreme SL distance to 3.5 * ATR(M5) to avoid distorted risk
      sl_dist = MathMin(sl_dist, f.atr_m5 * 3.5);

      double sl  = sym.NormalizePrice((dir == AQ_DIR_BUY) ? (entry - sl_dist) : (entry + sl_dist));
      double tp1 = sym.NormalizePrice((dir == AQ_DIR_BUY) ? (entry + sl_dist * cfg.tp1_r_multiple) : (entry - sl_dist * cfg.tp1_r_multiple));
      double tp2 = sym.NormalizePrice((dir == AQ_DIR_BUY) ? (entry + sl_dist * cfg.tp2_r_multiple) : (entry - sl_dist * cfg.tp2_r_multiple));
      double actual_sl_dist = MathAbs(entry - sl);
      double tp_target = (cfg.tp_mode == AQ_TP_HYBRID_PARTIAL) ? tp2 : tp1;
      double rr = (actual_sl_dist > AQ_EPS) ? (MathAbs(tp_target - entry) / actual_sl_dist) : 0.0;

      sig.valid         = true;
      sig.direction     = dir;
      sig.entry_price   = entry;
      sig.sl_price      = sl;
      sig.tp1_price     = tp1;
      sig.tp2_price     = tp2;
      sig.rr_ratio      = rr;
      sig.reject_reason = AQ_REASON_SIGNAL_APPROVED;
      sig.setup_id      = StringFormat("%s_%s_%s_%I64d",
                                       sym.Symbol(),
                                       AQ_RegimeToString(reg.regime),
                                       AQ_DirectionToString(dir),
                                       (long)f.bar_time_m5);
      sig.rationale     = StringFormat("%s %s conv=%.2f rr=%.2f mtf=%.2f st=%.2f q=%.2f",
                                       AQ_RegimeToString(reg.regime),
                                       AQ_DirectionToString(dir),
                                       sig.conviction, rr, mtf_score, struct_score, quant_score);
      return sig;
     }
  };

#endif // __AQ_NEXUS_ENGINE_MQH__
//+------------------------------------------------------------------+
