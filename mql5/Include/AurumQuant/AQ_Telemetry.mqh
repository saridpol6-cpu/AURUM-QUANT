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
                                 const double total_dd_pct,
                                 const int open_pos,
                                 const double spread_pts,
                                 const string last_decision)
     {
      if(!m_show_panel)
         return;

      string hash = StringFormat("%s|%s|%s|%d|%s|%.2f|%.2f|%d|%.1f|%s",
                                 trading_state, symbol, account_mode, (int)regime,
                                 risk_status, daily_dd_pct, total_dd_pct, open_pos, spread_pts, last_decision);
      if(hash == m_last_panel_hash)
         return;
      m_last_panel_hash = hash;

      const int x = 14;
      const int y = 24;
      const int w = 310;
      const int h = 158;

      CreateRect(AQ_PANEL_PREFIX + "BG", x, y, w, h, C'18,22,30', C'65,80,105');

      color state_clr = (StringFind(trading_state, "ACTIVE") >= 0) ? clrLimeGreen : clrOrange;
      color risk_clr  = (StringFind(risk_status, "OK") >= 0) ? clrPaleGreen : clrTomato;

      CreateLabel(AQ_PANEL_PREFIX + "TITLE", x + 10, y + 8,  AQ_PRODUCT_NAME + " v" + AQ_VERSION, clrGold, 9);
      CreateLabel(AQ_PANEL_PREFIX + "STATE", x + 10, y + 28, "State   : " + trading_state, state_clr, 8);
      CreateLabel(AQ_PANEL_PREFIX + "SYM",   x + 10, y + 46, "Symbol  : " + symbol + " [" + account_mode + "]", clrWhiteSmoke, 8);
      CreateLabel(AQ_PANEL_PREFIX + "REG",   x + 10, y + 64, "Regime  : " + AQ_RegimeToString(regime), clrDeepSkyBlue, 8);
      CreateLabel(AQ_PANEL_PREFIX + "RISK",  x + 10, y + 82, "Risk    : " + risk_status, risk_clr, 8);
      CreateLabel(AQ_PANEL_PREFIX + "DD",    x + 10, y + 100,StringFormat("DD D/T  : %.2f%% / %.2f%% | Pos: %d", daily_dd_pct, total_dd_pct, open_pos), clrLightGray, 8);
      CreateLabel(AQ_PANEL_PREFIX + "SPR",   x + 10, y + 118,StringFormat("Spread  : %.1f pts", spread_pts), clrLightGray, 8);
      CreateLabel(AQ_PANEL_PREFIX + "DEC",   x + 10, y + 136,"Last    : " + StringSubstr(last_decision, 0, 32), clrWheat, 8);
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
