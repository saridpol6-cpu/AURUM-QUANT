//+------------------------------------------------------------------+
//|                                             AQ_SymbolAdapter.mqh |
//|                     AURUM QUANT AI — Broker Symbol & Spec Adapter|
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#ifndef __AQ_SYMBOL_ADAPTER_MQH__
#define __AQ_SYMBOL_ADAPTER_MQH__

#property strict

#include "AQ_Types.mqh"

class CAQSymbolAdapter
  {
private:
   AQ_SymbolSpec     m_spec;

   ENUM_ORDER_TYPE_FILLING ResolveFillingMode(const long flags) const
     {
      if((flags & SYMBOL_FILLING_FOK) != 0)
         return ORDER_FILLING_FOK;
      if((flags & SYMBOL_FILLING_IOC) != 0)
         return ORDER_FILLING_IOC;
      return ORDER_FILLING_RETURN;
     }

   bool IsGoldCandidate(const string name) const
     {
      string upper = name;
      StringToUpper(upper);
      if(StringFind(upper, "XAUUSD") >= 0)
         return true;
      if(StringFind(upper, "GOLD") >= 0 && StringFind(upper, "USD") >= 0)
         return true;
      return false;
     }

   string AutoDetectGoldSymbol() const
     {
      // 1. Prefer current chart symbol if it matches XAUUSD/GOLD
      if(IsGoldCandidate(_Symbol))
         return _Symbol;

      // 2. Check common exact/suffixed names in Market Watch first
      string candidates[] = {"XAUUSD", "XAUUSDm", "XAUUSDc", "XAUUSD.a", "XAUUSDpro", "XAUUSD.", "XAUUSD_i", "XAUUSDraw"};
      int total_cand = ArraySize(candidates);
      for(int i = 0; i < total_cand; i++)
        {
         if(SymbolSelect(candidates[i], true))
           {
            long tm = 0;
            if(SymbolInfoInteger(candidates[i], SYMBOL_TRADE_MODE, tm) && tm != SYMBOL_TRADE_MODE_DISABLED)
               return candidates[i];
           }
        }

      // 3. Scan visible Market Watch symbols
      int total_mw = SymbolsTotal(true);
      for(int i = 0; i < total_mw; i++)
        {
         string s = SymbolName(i, true);
         if(IsGoldCandidate(s))
           {
            long tm = 0;
            if(SymbolInfoInteger(s, SYMBOL_TRADE_MODE, tm) && tm != SYMBOL_TRADE_MODE_DISABLED)
               return s;
           }
        }

      // 4. Scan all broker symbols
      int total_all = SymbolsTotal(false);
      for(int i = 0; i < total_all; i++)
        {
         string s = SymbolName(i, false);
         if(IsGoldCandidate(s))
           {
            if(SymbolSelect(s, true))
              {
               long tm = 0;
               if(SymbolInfoInteger(s, SYMBOL_TRADE_MODE, tm) && tm != SYMBOL_TRADE_MODE_DISABLED)
                  return s;
              }
           }
        }

      return "";
     }

public:
                     CAQSymbolAdapter()
     {
      ZeroMemory(m_spec);
     }

   bool              Initialize(const string preferred_symbol, string &error_msg)
     {
      ZeroMemory(m_spec);
      error_msg = "";

      string target = preferred_symbol;
      StringTrimLeft(target);
      StringTrimRight(target);

      if(StringLen(target) == 0)
         target = AutoDetectGoldSymbol();

      if(StringLen(target) == 0)
        {
         error_msg = "Could not auto-detect XAUUSD symbol on this broker.";
         return false;
        }

      if(!SymbolSelect(target, true))
        {
         error_msg = "SymbolSelect failed for " + target;
         return false;
        }

      if(!RefreshSpec(target, error_msg))
         return false;

      return true;
     }

   bool              RefreshSpec(const string sym, string &error_msg)
     {
      error_msg = "";
      m_spec.symbol           = sym;
      m_spec.currency_profit  = SymbolInfoString(sym, SYMBOL_CURRENCY_PROFIT);
      m_spec.currency_base    = SymbolInfoString(sym, SYMBOL_CURRENCY_BASE);
      m_spec.currency_account = AccountInfoString(ACCOUNT_CURRENCY);
      m_spec.digits           = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
      m_spec.point            = SymbolInfoDouble(sym, SYMBOL_POINT);
      m_spec.tick_size        = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_SIZE);
      m_spec.tick_value       = SymbolInfoDouble(sym, SYMBOL_TRADE_TICK_VALUE);
      m_spec.contract_size    = SymbolInfoDouble(sym, SYMBOL_TRADE_CONTRACT_SIZE);
      m_spec.volume_min       = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
      m_spec.volume_max       = SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX);
      m_spec.volume_step      = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
      m_spec.stops_level      = SymbolInfoInteger(sym, SYMBOL_TRADE_STOPS_LEVEL);
      m_spec.freeze_level     = SymbolInfoInteger(sym, SYMBOL_TRADE_FREEZE_LEVEL);
      m_spec.trade_mode       = SymbolInfoInteger(sym, SYMBOL_TRADE_MODE);
      m_spec.filling_flags    = SymbolInfoInteger(sym, SYMBOL_FILLING_MODE);
      m_spec.preferred_filling= ResolveFillingMode(m_spec.filling_flags);

      m_spec.margin_mode      = AccountInfoInteger(ACCOUNT_MARGIN_MODE);
      m_spec.is_hedging       = (m_spec.margin_mode == ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);

      long acc_trade_mode     = AccountInfoInteger(ACCOUNT_TRADE_MODE);
      m_spec.is_demo          = (acc_trade_mode == ACCOUNT_TRADE_MODE_DEMO || acc_trade_mode == ACCOUNT_TRADE_MODE_CONTEST);
      m_spec.is_real          = (acc_trade_mode == ACCOUNT_TRADE_MODE_REAL);

      if(m_spec.point <= 0.0 || m_spec.tick_size <= 0.0 || m_spec.volume_min <= 0.0 || m_spec.volume_step <= 0.0)
        {
         error_msg = "Invalid broker symbol specs (point/tick_size/volume_min/volume_step <= 0) for " + sym;
         m_spec.valid = false;
         return false;
        }

      m_spec.valid = true;
      return true;
     }

   AQ_SymbolSpec     Spec() const { return m_spec; }
   string            Symbol() const { return m_spec.symbol; }
   bool              IsValid() const { return m_spec.valid; }

   double            NormalizePrice(const double price) const
     {
      if(!m_spec.valid || m_spec.tick_size <= 0.0)
         return price;
      double ticks = MathRound(price / m_spec.tick_size);
      return NormalizeDouble(ticks * m_spec.tick_size, m_spec.digits);
     }

   // Floor volume to broker step so rounding NEVER increases risk
   double            FloorVolume(const double raw_vol) const
     {
      if(!m_spec.valid || m_spec.volume_step <= 0.0)
         return 0.0;
      double capped = MathMin(raw_vol, m_spec.volume_max);
      if(capped < m_spec.volume_min)
         return 0.0;
      double steps = MathFloor((capped + AQ_EPS) / m_spec.volume_step);
      double vol = steps * m_spec.volume_step;
      int vol_digits = VolumeDigits();
      vol = NormalizeDouble(vol, vol_digits);
      if(vol < m_spec.volume_min - AQ_EPS)
         return 0.0;
      return MathMin(vol, m_spec.volume_max);
     }

   int               VolumeDigits() const
     {
      double step = m_spec.volume_step;
      if(step <= 0.0)
         return 2;
      int digits = 0;
      while(step < 1.0 - AQ_EPS && digits < 8)
        {
         step *= 10.0;
         digits++;
        }
      return digits;
     }

   bool              GetLiveQuote(MqlTick &tick, const int max_age_sec) const
     {
      ZeroMemory(tick);
      if(!m_spec.valid)
         return false;
      if(!SymbolInfoTick(m_spec.symbol, tick))
         return false;
      if(tick.bid <= 0.0 || tick.ask <= 0.0 || tick.ask < tick.bid)
         return false;
      if(max_age_sec > 0)
        {
         datetime now_srv = TimeCurrent();
         if(now_srv > 0 && (now_srv - tick.time) > max_age_sec)
            return false;
        }
      return true;
     }

   double            GetSpreadPoints(const MqlTick &tick) const
     {
      if(!m_spec.valid || m_spec.point <= 0.0)
         return 0.0;
      return (tick.ask - tick.bid) / m_spec.point;
     }

   bool              IsMarketTradeable() const
     {
      if(!m_spec.valid)
         return false;
      long tm = 0;
      if(!SymbolInfoInteger(m_spec.symbol, SYMBOL_TRADE_MODE, tm))
         return false;
      if(tm != SYMBOL_TRADE_MODE_FULL)
         return false;
      return true;
     }

   double            MinStopDistancePrice() const
     {
      if(!m_spec.valid)
         return 0.0;
      long stops = SymbolInfoInteger(m_spec.symbol, SYMBOL_TRADE_STOPS_LEVEL);
      long freeze = SymbolInfoInteger(m_spec.symbol, SYMBOL_TRADE_FREEZE_LEVEL);
      long lvl = (long)MathMax((double)stops, (double)freeze);
      return (double)lvl * m_spec.point;
     }
  };

#endif // __AQ_SYMBOL_ADAPTER_MQH__
//+------------------------------------------------------------------+
