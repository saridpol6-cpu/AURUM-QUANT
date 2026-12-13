//+------------------------------------------------------------------+
//|                                              AQ_MacroContext.mqh |
//|                 AURUM QUANT AI — Native Macro & Session Context  |
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#ifndef __AQ_MACRO_CONTEXT_MQH__
#define __AQ_MACRO_CONTEXT_MQH__

#property strict

#include "AQ_Types.mqh"

class CAQMacroContext
  {
public:
   AQ_MacroSnapshot Evaluate(const AQ_Config &cfg) const
     {
      AQ_MacroSnapshot snap;
      ZeroMemory(snap);

      datetime now_srv = TimeCurrent();
      if(now_srv <= 0)
        {
         snap.valid = false;
         snap.state = AQ_MACRO_UNKNOWN;
         snap.external_news_available = false;
         snap.note = "SERVER_TIME_UNAVAILABLE";
         return snap;
        }

      MqlDateTime dt;
      TimeToStruct(now_srv, dt);

      snap.valid                   = true;
      snap.external_news_available = false; // No external news/macro API in native-only mode
      snap.server_hour             = dt.hour;
      snap.server_dow              = dt.day_of_week;

      // Rollover window check (handles wrap-around midnight)
      bool in_rollover = false;
      if(cfg.block_rollover_window)
        {
         if(cfg.rollover_start_hour <= cfg.rollover_end_hour)
            in_rollover = (dt.hour >= cfg.rollover_start_hour && dt.hour < cfg.rollover_end_hour);
         else
            in_rollover = (dt.hour >= cfg.rollover_start_hour || dt.hour < cfg.rollover_end_hour);
        }
      snap.in_rollover_window = in_rollover;
      snap.is_friday_late     = (dt.day_of_week == 5 && dt.hour >= 21);

      if(in_rollover)
        {
         snap.state = AQ_MACRO_ROLLOVER_WINDOW;
         snap.note  = "ROLLOVER_WINDOW_EXT_NEWS_UNKNOWN";
        }
      else if(snap.is_friday_late)
        {
         snap.state = AQ_MACRO_WEEKEND_CAUTION;
         snap.note  = "FRIDAY_LATE_EXT_NEWS_UNKNOWN";
        }
      else
        {
         // Honestly report UNKNOWN external macro while session window is open
         snap.state = AQ_MACRO_UNKNOWN;
         snap.note  = "EXT_MACRO_FEED_UNAVAILABLE";
        }

      return snap;
     }
  };

#endif // __AQ_MACRO_CONTEXT_MQH__
//+------------------------------------------------------------------+
