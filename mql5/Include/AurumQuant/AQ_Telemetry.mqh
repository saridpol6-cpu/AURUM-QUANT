//+------------------------------------------------------------------+
//|                                                 AQ_Telemetry.mqh |
//|                    AURUM QUANT AI — Logging & On-Chart Panel     |
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#ifndef __AQ_TELEMETRY_MQH__
#define __AQ_TELEMETRY_MQH__

#property strict

#include "AQ_Types.mqh"

#define AQ_PANEL_PREFIX "AQ_PANEL_"

class CAQTelemetry
  {
private:
   bool              m_show_panel;
   bool              m_debug_logs;
   datetime          m_last_log_time;
   int               m_logs_in_minute;
   string            m_last_panel_hash;

   void CreateRect(const string name, const int x, const int y, const int w, const int h, const color bg, const color border) const
     {
      if(ObjectFind(0, name) < 0)
         ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
      ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
      ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
      ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
      ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, name, OBJPROP_COLOR, border);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
     }

   void CreateLabel(const string name, const int x, const int y, const string text, const color clr, const int font_size) const
     {
      if(ObjectFind(0, name) < 0)
         ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
      ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE, font_size);
      ObjectSetString(0, name, OBJPROP_FONT, "Consolas");
      ObjectSetString(0, name, OBJPROP_TEXT, text);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
     }

public:
                     CAQTelemetry()
     {
      m_show_panel     = true;
      m_debug_logs     = false;
      m_last_log_time  = 0;
      m_logs_in_minute = 0;
      m_last_panel_hash= "";
     }

   void              Initialize(const bool show_panel, const bool debug_logs)
     {
      m_show_panel = show_panel;
      m_debug_logs = debug_logs;
     }

   void              Log(const string level, const string msg)
     {
      datetime now = TimeCurrent();
      if(now - m_last_log_time >= 60)
        {
         m_last_log_time  = now;
         m_logs_in_minute = 0;
        }
      if(level == "DEBUG" && !m_debug_logs)
         return;
      if(m_logs_in_minute >= 60 && level != "ERROR")
         return;
      m_logs_in_minute++;
      PrintFormat("[%s][%s v%s] %s", level, AQ_PRODUCT_NAME, AQ_VERSION, msg);
     }

   void              UpdatePanel(const string trading_state,
                                 const string symbol,
                                 const string account_mode,
                                 const ENUM_AQ_REGIME regime,
                                 const string risk_status,
                                 const double daily_dd_pct,
                                 const double daily_dd_limit,
                                 const bool   daily_locked,
                                 const datetime daily_lock_time,
                                 const double total_dd_pct,
                                 const double total_dd_limit,
                                 const bool   total_locked,
                                 const datetime total_lock_time,
                                 const string lock_reason,
                                 const datetime next_reset_srv,
                                 const datetime now_srv,
                                 const int open_pos,
                                 const double spread_pts,
                                 const string last_decision)
     {
      if(!m_show_panel)
         return;

      string srv_str = (now_srv > 0) ? TimeToString(now_srv, TIME_DATE | TIME_MINUTES) : "UNKNOWN";
      string hash = StringFormat("%s|%s|%s|%d|%s|%.2f|%d|%.2f|%d|%s|%I64d|%s|%d|%.1f|%s",
                                 trading_state, symbol, account_mode, (int)regime,
                                 risk_status, daily_dd_pct, daily_locked ? 1 : 0,
                                 total_dd_pct, total_locked ? 1 : 0, lock_reason,
                                 (long)next_reset_srv, srv_str, open_pos, spread_pts, last_decision);
      if(hash == m_last_panel_hash)
         return;
      m_last_panel_hash = hash;

      const int x = 14;
      const int y = 24;
      const int w = 415;
      const int h = 232;

      CreateRect(AQ_PANEL_PREFIX + "BG", x, y, w, h, C'18,22,30', C'65,80,105');

      color state_clr = (StringFind(trading_state, "ACTIVE") >= 0) ? clrLimeGreen : clrOrange;
      if(daily_locked || total_locked) state_clr = clrTomato;
      color risk_clr  = (StringFind(risk_status, "OK") >= 0) ? clrPaleGreen : clrTomato;

      string lock_time_str = "-";
      if(total_locked && total_lock_time > 0)
         lock_time_str = TimeToString(total_lock_time, TIME_DATE | TIME_MINUTES);
      else if(daily_locked && daily_lock_time > 0)
         lock_time_str = TimeToString(daily_lock_time, TIME_DATE | TIME_MINUTES);

      string reset_str = (next_reset_srv > 0) ? TimeToString(next_reset_srv, TIME_DATE | TIME_MINUTES) : "-";

      string sticky_note = "";
      if(total_locked)
         sticky_note = "TOTAL DD LOCKED - Manual review required.";
      else if(daily_locked && daily_dd_pct < daily_dd_limit)
         sticky_note = "STICKY DAILY LOCK - Earlier event; resets next server day.";
      else if(daily_locked)
         sticky_note = "DAILY DD LOCKED - Loss limit hit; resets next server day.";

      CreateLabel(AQ_PANEL_PREFIX + "TITLE",  x + 10, y + 8,   AQ_PRODUCT_NAME + " v" + AQ_VERSION, clrGold, 9);
      CreateLabel(AQ_PANEL_PREFIX + "STATE",  x + 10, y + 28,  "State      : " + trading_state + " | Risk: " + risk_status, state_clr, 8);
      CreateLabel(AQ_PANEL_PREFIX + "SYM",    x + 10, y + 46,  "Symbol     : " + symbol + " [" + account_mode + "]", clrWhiteSmoke, 8);
      CreateLabel(AQ_PANEL_PREFIX + "REG",    x + 10, y + 64,  "Regime     : " + AQ_RegimeToString(regime) + StringFormat(" | Pos: %d | Spr: %.1f", open_pos, spread_pts), clrDeepSkyBlue, 8);
      CreateLabel(AQ_PANEL_PREFIX + "DDD",    x + 10, y + 84,  StringFormat("DAILY DD   : %.2f%% / %.2f%% [%s]", daily_dd_pct, daily_dd_limit, daily_locked ? "LOCKED" : "UNLOCKED"), daily_locked ? clrTomato : clrPaleGreen, 8);
      CreateLabel(AQ_PANEL_PREFIX + "TDD",    x + 10, y + 102, StringFormat("TOTAL DD   : %.2f%% / %.2f%% [%s]", total_dd_pct, total_dd_limit, total_locked ? "LOCKED" : "UNLOCKED"), total_locked ? clrTomato : clrPaleGreen, 8);
      CreateLabel(AQ_PANEL_PREFIX + "LRSN",   x + 10, y + 120, "Lock Reason: " + lock_reason, (daily_locked || total_locked) ? clrOrange : clrLightGray, 8);
      CreateLabel(AQ_PANEL_PREFIX + "LTIME",  x + 10, y + 138, "Lock Time  : " + lock_time_str, clrLightGray, 8);
      CreateLabel(AQ_PANEL_PREFIX + "RESET",  x + 10, y + 156, "Next Reset : " + reset_str + " (server)", clrLightGray, 8);
      CreateLabel(AQ_PANEL_PREFIX + "SRV",    x + 10, y + 174, "Server Time: " + srv_str, clrLightGray, 8);
      CreateLabel(AQ_PANEL_PREFIX + "DEC",    x + 10, y + 192, "Last       : " + StringSubstr(last_decision, 0, 42), risk_clr, 8);
      CreateLabel(AQ_PANEL_PREFIX + "NOTE",   x + 10, y + 210, StringSubstr(sticky_note, 0, 56), clrGold, 8);
     }

   void              DestroyPanel() const
     {
      int total = ObjectsTotal(0, 0, -1);
      for(int i = total - 1; i >= 0; i--)
        {
         string name = ObjectName(0, i, 0, -1);
         if(StringFind(name, AQ_PANEL_PREFIX) == 0)
            ObjectDelete(0, name);
        }
     }
  };

#endif // __AQ_TELEMETRY_MQH__
//+------------------------------------------------------------------+
