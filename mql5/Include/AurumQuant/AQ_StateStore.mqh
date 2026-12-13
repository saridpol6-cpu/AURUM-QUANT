//+------------------------------------------------------------------+
//|                                                AQ_StateStore.mqh |
//|                    AURUM QUANT AI — Persistence & Trade Journal  |
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#ifndef __AQ_STATE_STORE_MQH__
#define __AQ_STATE_STORE_MQH__

#property strict

#include "AQ_Types.mqh"

#define AQ_STATE_SCHEMA_VERSION 1

class CAQStateStore
  {
private:
   string            m_state_file;
   string            m_journal_file;
   bool              m_enable_journal;
   AQ_PersistedState m_state;

   string SanitizeToken(const string s) const
     {
      string out = s;
      StringReplace(out, ".", "_");
      StringReplace(out, "/", "_");
      StringReplace(out, "\\", "_");
      StringReplace(out, ":", "_");
      StringReplace(out, " ", "_");
      return out;
     }

   datetime ServerDayAnchor(const datetime t) const
     {
      MqlDateTime dt;
      TimeToStruct(t, dt);
      dt.hour = 0;
      dt.min  = 0;
      dt.sec  = 0;
      return StructToTime(dt);
     }

   string BuildLine() const
     {
      return StringFormat(
         "schema=%d\nlogin=%I64u\nsymbol=%s\nmagic=%I64u\nday_anchor=%I64d\nday_start_equity=%.6f\nequity_hwm=%.6f\ndaily_dd_locked=%d\ntotal_dd_locked=%d\nlast_entry_bar=%I64d\nlast_setup_id=%s\ntotal_decisions=%d\ntotal_trades_sent=%d\ntotal_trades_rejected=%d\nupdated_at=%I64d\n",
         m_state.schema_version,
         m_state.account_login,
         m_state.symbol,
         m_state.magic,
         (long)m_state.day_anchor,
         m_state.day_start_equity,
         m_state.equity_hwm,
         m_state.daily_dd_locked ? 1 : 0,
         m_state.total_dd_locked ? 1 : 0,
         (long)m_state.last_entry_bar_time,
         m_state.last_setup_id,
         m_state.total_decisions,
         m_state.total_trades_sent,
         m_state.total_trades_rejected,
         (long)m_state.updated_at
      );
     }

   void RotateJournalIfNeeded() const
     {
      if(!m_enable_journal)
         return;
      int h = FileOpen(m_journal_file, FILE_READ | FILE_BIN | FILE_COMMON);
      if(h == INVALID_HANDLE)
         return;
      ulong sz = FileSize(h);
      FileClose(h);
      if(sz >= AQ_MAX_JOURNAL_BYTES)
        {
         string backup = m_journal_file + ".bak";
         FileDelete(backup, FILE_COMMON);
         FileMove(m_journal_file, FILE_COMMON, backup, FILE_COMMON);
        }
     }

public:
                     CAQStateStore()
     {
      m_enable_journal = true;
      ZeroMemory(m_state);
     }

   bool              Initialize(const string symbol, const ulong magic, const bool enable_journal)
     {
      m_enable_journal = enable_journal;
      ulong login = (ulong)AccountInfoInteger(ACCOUNT_LOGIN);
      string sym_tok = SanitizeToken(symbol);
      string base = StringFormat("AURUM_QUANT\\aq_%I64u_%s_%I64u", login, sym_tok, magic);
      m_state_file   = base + "_state.ini";
      m_journal_file = base + "_journal.csv";

      ZeroMemory(m_state);
      m_state.schema_version = AQ_STATE_SCHEMA_VERSION;
      m_state.account_login  = login;
      m_state.symbol         = symbol;
      m_state.magic          = magic;

      bool loaded = Load();
      double eq = AccountInfoDouble(ACCOUNT_EQUITY);
      datetime today = ServerDayAnchor(TimeCurrent());

      if(!loaded || m_state.day_start_equity <= 0.0 || m_state.equity_hwm <= 0.0)
        {
         m_state.day_anchor       = today;
         m_state.day_start_equity = eq;
         m_state.equity_hwm       = eq;
         m_state.daily_dd_locked  = false;
         m_state.total_dd_locked  = false;
         m_state.updated_at       = TimeCurrent();
         Save();
        }
      else
        {
         UpdateEquityAnchors(eq, TimeCurrent());
        }

      return true;
     }

   bool              Load()
     {
      int h = FileOpen(m_state_file, FILE_READ | FILE_TXT | FILE_COMMON | FILE_ANSI);
      if(h == INVALID_HANDLE)
         return false;

      while(!FileIsEnding(h))
        {
         string line = FileReadString(h);
         int pos = StringFind(line, "=");
         if(pos <= 0)
            continue;
         string key = StringSubstr(line, 0, pos);
         string val = StringSubstr(line, pos + 1);
         if(key == "schema")                 m_state.schema_version        = (int)StringToInteger(val);
         else if(key == "day_anchor")        m_state.day_anchor            = (datetime)StringToInteger(val);
         else if(key == "day_start_equity")  m_state.day_start_equity      = StringToDouble(val);
         else if(key == "equity_hwm")        m_state.equity_hwm            = StringToDouble(val);
         else if(key == "daily_dd_locked")   m_state.daily_dd_locked       = (StringToInteger(val) != 0);
         else if(key == "total_dd_locked")   m_state.total_dd_locked       = (StringToInteger(val) != 0);
         else if(key == "last_entry_bar")    m_state.last_entry_bar_time   = (datetime)StringToInteger(val);
         else if(key == "last_setup_id")     m_state.last_setup_id         = val;
         else if(key == "total_decisions")   m_state.total_decisions       = (int)StringToInteger(val);
         else if(key == "total_trades_sent") m_state.total_trades_sent     = (int)StringToInteger(val);
         else if(key == "total_trades_rejected") m_state.total_trades_rejected = (int)StringToInteger(val);
         else if(key == "updated_at")        m_state.updated_at            = (datetime)StringToInteger(val);
        }
      FileClose(h);

      return (m_state.schema_version == AQ_STATE_SCHEMA_VERSION);
     }

   bool              Save()
     {
      m_state.updated_at = TimeCurrent();
      int h = FileOpen(m_state_file, FILE_WRITE | FILE_TXT | FILE_COMMON | FILE_ANSI);
      if(h == INVALID_HANDLE)
         return false;
      FileWriteString(h, BuildLine());
      FileFlush(h);
      FileClose(h);
      return true;
     }

   void              UpdateEquityAnchors(const double current_equity, const datetime now_srv)
     {
      if(current_equity <= 0.0)
         return;

      bool dirty = false;
      datetime today = ServerDayAnchor(now_srv);

      if(today > m_state.day_anchor)
        {
         m_state.day_anchor       = today;
         m_state.day_start_equity = current_equity;
         m_state.daily_dd_locked  = false;
         dirty = true;
        }

      if(current_equity > m_state.equity_hwm)
        {
         m_state.equity_hwm = current_equity;
         dirty = true;
        }

      if(dirty)
         Save();
     }

   void              SetDailyDDLocked(const bool locked)
     {
      if(m_state.daily_dd_locked != locked)
        {
         m_state.daily_dd_locked = locked;
         Save();
        }
     }

   void              SetTotalDDLocked(const bool locked)
     {
      if(m_state.total_dd_locked != locked)
        {
         m_state.total_dd_locked = locked;
         Save();
        }
     }

   void              RecordDecision(const bool approved, const bool sent, const datetime bar_time, const string setup_id)
     {
      m_state.total_decisions++;
      if(sent)
        {
         m_state.total_trades_sent++;
         m_state.last_entry_bar_time = bar_time;
         m_state.last_setup_id       = setup_id;
        }
      else if(!approved)
        {
         m_state.total_trades_rejected++;
        }
      Save();
     }

   void              JournalEvent(const string event_type,
                                  const ENUM_AQ_REGIME regime,
                                  const ENUM_AQ_DIRECTION dir,
                                  const double conviction,
                                  const double volume,
                                  const double entry,
                                  const double sl,
                                  const double tp,
                                  const ENUM_AQ_REASON reason,
                                  const string detail) const
     {
      if(!m_enable_journal)
         return;

      RotateJournalIfNeeded();

      bool exists = FileIsExist(m_journal_file, FILE_COMMON);
      int h = FileOpen(m_journal_file, FILE_READ | FILE_WRITE | FILE_TXT | FILE_COMMON | FILE_ANSI);
      if(h == INVALID_HANDLE)
         return;

      if(!exists || FileSize(h) == 0)
        {
         FileWriteString(h, "server_time,event,symbol,regime,dir,conviction,volume,entry,sl,tp,reason,detail\n");
        }
      else
        {
         FileSeek(h, 0, SEEK_END);
        }

      string safe_detail = detail;
      StringReplace(safe_detail, ",", ";");
      StringReplace(safe_detail, "\n", " ");
      StringReplace(safe_detail, "\r", " ");

      string row = StringFormat("%s,%s,%s,%s,%s,%.3f,%.4f,%.5f,%.5f,%.5f,%s,%s\n",
                                TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS),
                                event_type,
                                m_state.symbol,
                                AQ_RegimeToString(regime),
                                AQ_DirectionToString(dir),
                                conviction,
                                volume,
                                entry,
                                sl,
                                tp,
                                AQ_ReasonToString(reason),
                                safe_detail);
      FileWriteString(h, row);
      FileClose(h);
     }

   AQ_PersistedState State() const { return m_state; }
   string            StateFile() const { return m_state_file; }
   string            JournalFile() const { return m_journal_file; }
  };

#endif // __AQ_STATE_STORE_MQH__
//+------------------------------------------------------------------+
