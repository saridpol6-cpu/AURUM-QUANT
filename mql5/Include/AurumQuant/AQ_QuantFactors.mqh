//+------------------------------------------------------------------+
//|                                              AQ_QuantFactors.mqh |
//|                AURUM QUANT AI — Quantitative Factors & Indicators|
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#ifndef __AQ_QUANT_FACTORS_MQH__
#define __AQ_QUANT_FACTORS_MQH__

#property strict

#include "AQ_Types.mqh"

class CAQQuantFactors
  {
private:
   string            m_symbol;
   int               m_h_ema20_m5;
   int               m_h_ema50_m5;
   int               m_h_ema200_m5;
   int               m_h_ema50_h1;
   int               m_h_ema200_h1;
   int               m_h_adx_m5;
   int               m_h_rsi_m5;
   int               m_h_atr_m5;
   int               m_h_atr_h1;
   int               m_h_bb_m5;

   bool ReadSingle(const int handle, const int buffer, const int shift, double &val) const
     {
      val = 0.0;
      if(handle == INVALID_HANDLE)
         return false;
      double buf[1];
      if(CopyBuffer(handle, buffer, shift, 1, buf) != 1)
         return false;
      if(!MathIsValidNumber(buf[0]))
         return false;
      val = buf[0];
      return true;
     }

   double ComputeSessionVWAP(const string symbol) const
     {
      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      int copied = CopyRates(symbol, PERIOD_M5, 1, 96, rates);
      if(copied < 10)
         return 0.0;

      MqlDateTime d0;
      TimeToStruct(rates[0].time, d0);
      int target_day = d0.day_of_year;
      int target_yr  = d0.year;

      double sum_pv = 0.0;
      double sum_v  = 0.0;
      for(int i = 0; i < copied; i++)
        {
         MqlDateTime di;
         TimeToStruct(rates[i].time, di);
         if(di.year != target_yr || di.day_of_year != target_day)
            break;
         double tp = (rates[i].high + rates[i].low + rates[i].close) / 3.0;
         double tv = (double)rates[i].tick_volume;
         if(tv > 0.0)
           {
            sum_pv += tp * tv;
            sum_v  += tv;
           }
        }
      if(sum_v <= 0.0)
         return 0.0;
      return sum_pv / sum_v;
     }

   double ComputeTickVolZ(const string symbol, double &last_tv) const
     {
      last_tv = 0.0;
      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      int copied = CopyRates(symbol, PERIOD_M5, 1, 30, rates);
      if(copied < 20)
         return 0.0;
      last_tv = (double)rates[0].tick_volume;
      double sum = 0.0;
      for(int i = 1; i < copied; i++)
         sum += (double)rates[i].tick_volume;
      double mean = sum / (double)(copied - 1);
      double var = 0.0;
      for(int i = 1; i < copied; i++)
        {
         double diff = (double)rates[i].tick_volume - mean;
         var += diff * diff;
        }
      double sd = MathSqrt(var / (double)(copied - 1));
      if(sd <= AQ_EPS)
         return 0.0;
      return (last_tv - mean) / sd;
     }

public:
                     CAQQuantFactors()
     {
      m_symbol      = "";
      m_h_ema20_m5  = INVALID_HANDLE;
      m_h_ema50_m5  = INVALID_HANDLE;
      m_h_ema200_m5 = INVALID_HANDLE;
      m_h_ema50_h1  = INVALID_HANDLE;
      m_h_ema200_h1 = INVALID_HANDLE;
      m_h_adx_m5    = INVALID_HANDLE;
      m_h_rsi_m5    = INVALID_HANDLE;
      m_h_atr_m5    = INVALID_HANDLE;
      m_h_atr_h1    = INVALID_HANDLE;
      m_h_bb_m5     = INVALID_HANDLE;
     }

   bool              Initialize(const string symbol, string &error_msg)
     {
      Deinitialize();
      m_symbol  = symbol;
      error_msg = "";

      m_h_ema20_m5  = iMA(symbol, PERIOD_M5, 20,  0, MODE_EMA, PRICE_CLOSE);
      m_h_ema50_m5  = iMA(symbol, PERIOD_M5, 50,  0, MODE_EMA, PRICE_CLOSE);
      m_h_ema200_m5 = iMA(symbol, PERIOD_M5, 200, 0, MODE_EMA, PRICE_CLOSE);
      m_h_ema50_h1  = iMA(symbol, PERIOD_H1, 50,  0, MODE_EMA, PRICE_CLOSE);
      m_h_ema200_h1 = iMA(symbol, PERIOD_H1, 200, 0, MODE_EMA, PRICE_CLOSE);
      m_h_adx_m5    = iADX(symbol, PERIOD_M5, 14);
      m_h_rsi_m5    = iRSI(symbol, PERIOD_M5, 14, PRICE_CLOSE);
      m_h_atr_m5    = iATR(symbol, PERIOD_M5, 14);
      m_h_atr_h1    = iATR(symbol, PERIOD_H1, 14);
      m_h_bb_m5     = iBands(symbol, PERIOD_M5, 20, 0, 2.0, PRICE_CLOSE);

      if(m_h_ema20_m5 == INVALID_HANDLE || m_h_ema50_m5 == INVALID_HANDLE || m_h_ema200_m5 == INVALID_HANDLE ||
         m_h_ema50_h1 == INVALID_HANDLE || m_h_ema200_h1 == INVALID_HANDLE || m_h_adx_m5 == INVALID_HANDLE ||
         m_h_rsi_m5 == INVALID_HANDLE || m_h_atr_m5 == INVALID_HANDLE || m_h_atr_h1 == INVALID_HANDLE ||
         m_h_bb_m5 == INVALID_HANDLE)
        {
         error_msg = "Failed to create one or more indicator handles for " + symbol;
         Deinitialize();
         return false;
        }
      return true;
     }

   void              Deinitialize()
     {
      if(m_h_ema20_m5  != INVALID_HANDLE) { IndicatorRelease(m_h_ema20_m5);  m_h_ema20_m5  = INVALID_HANDLE; }
      if(m_h_ema50_m5  != INVALID_HANDLE) { IndicatorRelease(m_h_ema50_m5);  m_h_ema50_m5  = INVALID_HANDLE; }
      if(m_h_ema200_m5 != INVALID_HANDLE) { IndicatorRelease(m_h_ema200_m5); m_h_ema200_m5 = INVALID_HANDLE; }
      if(m_h_ema50_h1  != INVALID_HANDLE) { IndicatorRelease(m_h_ema50_h1);  m_h_ema50_h1  = INVALID_HANDLE; }
      if(m_h_ema200_h1 != INVALID_HANDLE) { IndicatorRelease(m_h_ema200_h1); m_h_ema200_h1 = INVALID_HANDLE; }
      if(m_h_adx_m5    != INVALID_HANDLE) { IndicatorRelease(m_h_adx_m5);    m_h_adx_m5    = INVALID_HANDLE; }
      if(m_h_rsi_m5    != INVALID_HANDLE) { IndicatorRelease(m_h_rsi_m5);    m_h_rsi_m5    = INVALID_HANDLE; }
      if(m_h_atr_m5    != INVALID_HANDLE) { IndicatorRelease(m_h_atr_m5);    m_h_atr_m5    = INVALID_HANDLE; }
      if(m_h_atr_h1    != INVALID_HANDLE) { IndicatorRelease(m_h_atr_h1);    m_h_atr_h1    = INVALID_HANDLE; }
      if(m_h_bb_m5     != INVALID_HANDLE) { IndicatorRelease(m_h_bb_m5);     m_h_bb_m5     = INVALID_HANDLE; }
     }

   double            GetCurrentAtrM5() const
     {
      double atr = 0.0;
      if(!ReadSingle(m_h_atr_m5, 0, 1, atr))
         return 0.0;
      return atr;
     }

   AQ_FactorSnapshot Evaluate(const double spread_points, const double point_size) const
     {
      AQ_FactorSnapshot f;
      ZeroMemory(f);

      MqlRates r[];
      ArraySetAsSeries(r, true);
      if(CopyRates(m_symbol, PERIOD_M5, 1, 15, r) < 12)
         return f;

      f.bar_time_m5 = r[0].time;
      f.close_m5    = r[0].close;

      if(!ReadSingle(m_h_ema20_m5,  0, 1, f.ema20_m5))  return f;
      if(!ReadSingle(m_h_ema50_m5,  0, 1, f.ema50_m5))  return f;
      if(!ReadSingle(m_h_ema200_m5, 0, 1, f.ema200_m5)) return f;
      if(!ReadSingle(m_h_ema50_h1,  0, 1, f.ema50_h1))  return f;
      if(!ReadSingle(m_h_ema200_h1, 0, 1, f.ema200_h1)) return f;
      if(!ReadSingle(m_h_adx_m5,    0, 1, f.adx_m5))    return f;
      if(!ReadSingle(m_h_adx_m5,    1, 1, f.plus_di_m5))  return f;
      if(!ReadSingle(m_h_adx_m5,    2, 1, f.minus_di_m5)) return f;
      if(!ReadSingle(m_h_rsi_m5,    0, 1, f.rsi_m5))    return f;
      if(!ReadSingle(m_h_atr_m5,    0, 1, f.atr_m5))    return f;
      if(!ReadSingle(m_h_atr_h1,    0, 1, f.atr_h1))    return f;

      // ROC (10 closed bars)
      if(r[10].close > AQ_EPS)
         f.roc_m5 = (r[0].close - r[10].close) / r[10].close * 100.0;

      // Bollinger Bands & width vs 20-bar average width
      double bb_m[], bb_u[], bb_l[];
      ArraySetAsSeries(bb_m, true);
      ArraySetAsSeries(bb_u, true);
      ArraySetAsSeries(bb_l, true);
      if(CopyBuffer(m_h_bb_m5, 0, 1, 20, bb_m) != 20 ||
         CopyBuffer(m_h_bb_m5, 1, 1, 20, bb_u) != 20 ||
         CopyBuffer(m_h_bb_m5, 2, 1, 20, bb_l) != 20)
         return f;

      f.bb_mid_m5   = bb_m[0];
      f.bb_upper_m5 = bb_u[0];
      f.bb_lower_m5 = bb_l[0];
      if(f.bb_mid_m5 > AQ_EPS)
         f.bb_width_m5 = (f.bb_upper_m5 - f.bb_lower_m5) / f.bb_mid_m5;

      double w_sum = 0.0;
      for(int i = 0; i < 20; i++)
        {
         if(bb_m[i] > AQ_EPS)
            w_sum += (bb_u[i] - bb_l[i]) / bb_m[i];
        }
      f.bb_width_avg_m5 = w_sum / 20.0;

      f.tick_vol_z_m5    = ComputeTickVolZ(m_symbol, f.tick_vol_m5);
      f.vwap_m5          = ComputeSessionVWAP(m_symbol);
      f.spread_points    = spread_points;
      if(f.atr_m5 > AQ_EPS && point_size > 0.0)
         f.spread_atr_ratio = (spread_points * point_size) / f.atr_m5;

      f.valid = (f.atr_m5 > AQ_EPS && f.ema20_m5 > 0.0 && f.ema200_h1 > 0.0);
      return f;
     }
  };

#endif // __AQ_QUANT_FACTORS_MQH__
//+------------------------------------------------------------------+
