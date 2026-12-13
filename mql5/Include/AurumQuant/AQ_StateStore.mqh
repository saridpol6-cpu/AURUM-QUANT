//+------------------------------------------------------------------+
//|                                                AQ_StateStore.mqh |
//|                    AURUM QUANT AI — Persistence & Trade Journal  |
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#ifndef __AQ_STATE_STORE_MQH__
#define __AQ_STATE_STORE_MQH__

#property strict

#include "AQ_Types.mqh"

#define AQ_STATE_SCHEMA_VERSION 2

class CAQStateStore
  {
private:
   string            m_state_file;
   string            m_journal_file;
   bool              m_enable_journal;
   string            m_last_init_msg;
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

   string BuildLine() const
     {
      return StringFormat(
         "schema=%d\nlogin=%I64u\nsymbol=%s\nmagic=%I64u\nday_anchor=%I64d\nday_start_equity=%.6f\nequity_hwm=%.6f\ndaily_dd_locked=%d\ndaily_dd_lock_time=%I64d\ntotal_dd_locked=%d\ntotal_dd_lock_time=%I64d\nlock_reason=%s\nlast_entry_bar=%I64d\nlast_setup_id=%s\ntotal_decisions=%d\ntotal_trades_sent=%d\ntotal_trades_rejected=%d\nupdated_at=%I64d\n",
         m_state.schema_version,
         m_state.account_login,
         m_state.symbol,
         m_state.magic,
         (long)m_state.day_anchor,
         m_state.day_start_equity,
         m_state.equity_hwm,
         m_state.daily_dd_locked ? 1 : 0,
         (long)m_state.daily_dd_lock_time,
         m_state.total_dd_locked ? 1 : 0,
         (long)m_state.total_dd_lock_time,
         (StringLen(m_state.lock_reason) > 0 ? m_state.lock_reason : "NONE"),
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

   void RefreshLockReason()
     {
      if(m_state.total_dd_locked)
         m_state.lock_reason = "TOTAL_DD_STOP";
      else if(m_state.daily_dd_locked)
         m_state.lock_reason = "DAILY_DD_STOP";
      else
         m_state.lock_reason = "NONE";
     }

public:
                     CAQStateStore()
     {
      m_enable_journal = true;
      m_last_init_msg  = "UNINITIALIZED";
      ZeroMemory(m_state);
     }

   datetime          ServerDayAnchor(const datetime t) const
     {
      if(t <= 0)
         return 0;
      MqlDateTime dt;
      TimeToStruct(t, dt);
      dt.hour = 0;
      dt.min  = 0;
      dt.sec  = 0;
      return StructToTime(dt);
     }

   datetime          NextDailyResetTime(const datetime now_srv) const
     {
      datetime anchor = (m_state.day_anchor > 0) ? m_state.day_anchor : ServerDayAnchor(now_srv);
      if(anchor <= 0)
         return 0;
      return anchor + 86400;
     }

   bool              Initialize(const string symbol, const ulong magic, const bool enable_journal)
     {
      ulong login = (ulong)AccountInfoInteger(ACCOUNT_LOGIN);
      return InitializeForKey(login, symbol, magic, enable_journal);
     }

   // Explicit identity initializer (also used by unit/regression tests)
   bool              InitializeForKey(const ulong login, const string symbol, const ulong magic, const bool enable_journal)
     {
      m_enable_journal = enable_journal;
      string sym_tok = SanitizeToken(symbol);
      string scope = (MQLInfoInteger(MQL_TESTER) != 0) ? "aq_tester_" : "aq_";
      string base = StringFormat("AURUM_QUANT\\%s%I64u_%s_%I64u", scope, login, sym_tok, magic);
      m_state_file   = base + "_state.ini";
      m_journal_file = base + "_journal.csv";

      ZeroMemory(m_state);
      m_state.schema_version = AQ_STATE_SCHEMA_VERSION;
      m_state.account_login  = login;
      m_state.symbol         = symbol;
      m_state.magic          = magic;
      m_state.lock_reason    = "NONE";

      string load_reason = "";
      bool is_tester = (MQLInfoInteger(MQL_TESTER) != 0);
      bool loaded = false;
      if(is_tester)
        {
         // Each Strategy Tester run starts fresh so prior runs (including future dates) never poison locks/anchors.
         FileDelete(m_state_file, FILE_COMMON);
         load_reason = "TESTER_FRESH_START";
        }
      else
        {
         loaded = Load(login, symbol, magic, load_reason);
        }
      double eq = AccountInfoDouble(ACCOUNT_EQUITY);
      datetime now_srv = TimeCurrent();
      datetime today = ServerDayAnchor(now_srv);

      if(!loaded)
        {
         m_state.schema_version   = AQ_STATE_SCHEMA_VERSION;
         m_state.account_login    = login;
         m_state.symbol           = symbol;
         m_state.magic            = magic;
         m_state.day_anchor       = today;
         m_state.day_start_equity = eq;
         m_state.equity_hwm       = eq;
         m_state.daily_dd_locked  = false;
         m_state.daily_dd_lock_time = 0;
         m_state.total_dd_locked  = false;
         m_state.total_dd_lock_time = 0;
         m_state.lock_reason      = "NONE";
         m_state.updated_at       = now_srv;
         m_last_init_msg = "STATE_INIT_FRESH: " + load_reason;
         Save();
        }
      else
        {
         // Migrate schema v1 -> v2 without clearing any existing lock!
         if(m_state.schema_version != AQ_STATE_SCHEMA_VERSION)
           {
            m_state.schema_version = AQ_STATE_SCHEMA_VERSION;
            if(m_state.daily_dd_locked && m_state.daily_dd_lock_time <= 0)
               m_state.daily_dd_lock_time = m_state.updated_at;
            if(m_state.total_dd_locked && m_state.total_dd_lock_time <= 0)
               m_state.total_dd_lock_time = m_state.updated_at;
            RefreshLockReason();
            Save();
            load_reason += " MIGRATED_V1_TO_V2";
           }
         m_last_init_msg = "STATE_LOADED: " + load_reason;
         UpdateEquityAnchors(eq, now_srv);
        }

      return true;
     }

   bool              Load(const ulong expected_login, const string expected_symbol, const ulong expected_magic, string &reason)
     {
      reason = "";
      if(!FileIsExist(m_state_file, FILE_COMMON))
        {
         reason = "FILE_NOT_FOUND";
         return false;
        }

      int h = FileOpen(m_state_file, FILE_READ | FILE_TXT | FILE_COMMON | FILE_ANSI);
      if(h == INVALID_HANDLE)
        {
         reason = "FILE_OPEN_FAILED";
         return false;
        }

      AQ_PersistedState tmp;
      ZeroMemory(tmp);
      tmp.lock_reason = "NONE";
      bool has_login = false, has_symbol = false, has_magic = false, has_schema = false;

      while(!FileIsEnding(h))
        {
         string line = FileReadString(h);
         StringTrimLeft(line);
         StringTrimRight(line);
         if(StringLen(line) == 0)
            continue;
         int pos = StringFind(line, "=");
         if(pos <= 0)
            continue;
         string key = StringSubstr(line, 0, pos);
         string val = StringSubstr(line, pos + 1);

         if(key == "schema")                    { tmp.schema_version        = (int)StringToInteger(val); has_schema = true; }
         else if(key == "login")                { tmp.account_login         = (ulong)StringToInteger(val); has_login = true; }
         else if(key == "symbol")               { tmp.symbol                = val; has_symbol = true; }
         else if(key == "magic")                { tmp.magic                 = (ulong)StringToInteger(val); has_magic = true; }
         else if(key == "day_anchor")           tmp.day_anchor              = (datetime)StringToInteger(val);
         else if(key == "day_start_equity")     tmp.day_start_equity        = StringToDouble(val);
         else if(key == "equity_hwm")           tmp.equity_hwm              = StringToDouble(val);
         else if(key == "daily_dd_locked")      tmp.daily_dd_locked         = (StringToInteger(val) != 0);
         else if(key == "daily_dd_lock_time")   tmp.daily_dd_lock_time      = (datetime)StringToInteger(val);
         else if(key == "total_dd_locked")      tmp.total_dd_locked         = (StringToInteger(val) != 0);
         else if(key == "total_dd_lock_time")   tmp.total_dd_lock_time      = (datetime)StringToInteger(val);
         else if(key == "lock_reason")          tmp.lock_reason             = val;
         else if(key == "last_entry_bar")       tmp.last_entry_bar_time     = (datetime)StringToInteger(val);
         else if(key == "last_setup_id")        tmp.last_setup_id           = val;
         else if(key == "total_decisions")      tmp.total_decisions         = (int)StringToInteger(val);
         else if(key == "total_trades_sent")    tmp.total_trades_sent       = (int)StringToInteger(val);
         else if(key == "total_trades_rejected")tmp.total_trades_rejected   = (int)StringToInteger(val);
         else if(key == "updated_at")           tmp.updated_at              = (datetime)StringToInteger(val);
        }
      FileClose(h);

      // 1. Validate schema (accept v1 for safe migration and v2)
      if(!has_schema || (tmp.schema_version != 1 && tmp.schema_version != AQ_STATE_SCHEMA_VERSION))
        {
         reason = StringFormat("INVALID_SCHEMA(%d)", tmp.schema_version);
         return false;
        }

      // 2. Validate strict identity scoping (Account + Symbol + Magic)
      if(!has_login || !has_symbol || !has_magic ||
         tmp.account_login != expected_login ||
         tmp.symbol != expected_symbol ||
         tmp.magic != expected_magic)
        {
         reason = StringFormat("IDENTITY_MISMATCH(file=%I64u/%s/%I64u exp=%I64u/%s/%I64u)",
                               tmp.account_login, tmp.symbol, tmp.magic,
                               expected_login, expected_symbol, expected_magic);
         return false;
        }

      // 3. Validate numeric consistency
      if(!MathIsValidNumber(tmp.day_start_equity) || !MathIsValidNumber(tmp.equity_hwm) ||
         tmp.day_start_equity <= 0.0 || tmp.equity_hwm <= 0.0 || tmp.day_anchor <= 0)
        {
         reason = "CORRUPT_NUMERIC_ANCHORS";
         return false;
        }

      m_state = tmp;
      RefreshLockReason();
      reason = StringFormat("OK daily_lock=%d total_lock=%d anchor=%s",
                            m_state.daily_dd_locked ? 1 : 0,
                            m_state.total_dd_locked ? 1 : 0,
                            TimeToString(m_state.day_anchor, TIME_DATE));
      return true;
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
      if(current_equity <= 0.0 || now_srv <= 0)
         return;

      bool dirty = false;
      datetime today = ServerDayAnchor(now_srv);

      // New broker server day: reset ONLY Daily DD lock and anchor. NEVER clear Total DD lock.
      if(today > m_state.day_anchor)
        {
         m_state.day_anchor         = today;
         m_state.day_start_equity   = current_equity;
         m_state.daily_dd_locked    = false;
         m_state.daily_dd_lock_time = 0;
         RefreshLockReason();
         dirty = true;
         m_last_init_msg = "NEW_SERVER_DAY_DAILY_LOCK_RESET";
        }

      if(current_equity > m_state.equity_hwm)
        {
         m_state.equity_hwm = current_equity;
         dirty = true;
        }

      if(dirty)
         Save();
     }

   void              SetDailyDDLocked(const bool locked, const datetime now_srv = 0)
     {
      if(m_state.daily_dd_locked != locked)
        {
         m_state.daily_dd_locked    = locked;
         m_state.daily_dd_lock_time = locked ? ((now_srv > 0) ? now_srv : TimeCurrent()) : 0;
         RefreshLockReason();
         Save();
        }
     }

   void              SetTotalDDLocked(const bool locked, const datetime now_srv = 0)
     {
      if(m_state.total_dd_locked != locked)
        {
         m_state.total_dd_locked    = locked;
         m_state.total_dd_lock_time = locked ? ((now_srv > 0) ? now_srv : TimeCurrent()) : 0;
         RefreshLockReason();
         Save();
        }
     }

   // Explicit, deliberate DEMO-only reset for Daily DD Lock. Never resets Total DD Lock.
   bool              ManualDemoResetDailyLock(const bool is_demo_account,
                                              const bool user_confirmed,
                                              const double current_equity,
                                              string &log_msg)
     {
      if(!is_demo_account)
        {
         log_msg = "REFUSED: Manual Daily DD reset is strictly prohibited on REAL accounts.";
         return false;
        }
      if(!user_confirmed)
        {
         log_msg = "REFUSED: Confirmation phrase missing or invalid.";
         return false;
        }
      if(m_state.total_dd_locked)
        {
         log_msg = "REFUSED: TOTAL_DD_STOP is active and cannot be cleared by daily reset.";
         return false;
        }

      string old_state = StringFormat("old_daily_lock=%d old_anchor=%.2f old_lock_time=%s",
                                      m_state.daily_dd_locked ? 1 : 0,
                                      m_state.day_start_equity,
                                      TimeToString(m_state.daily_dd_lock_time, TIME_DATE | TIME_SECONDS));
      m_state.daily_dd_locked    = false;
      m_state.daily_dd_lock_time = 0;
      if(current_equity > 0.0)
         m_state.day_start_equity = current_equity;
      RefreshLockReason();
      Save();

      log_msg = StringFormat("DEMO_DAILY_DD_RESET_OK (%s -> new_daily_lock=0 new_anchor=%.2f)",
                             old_state, m_state.day_start_equity);
      return true;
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
         FileWriteString(h, "server_time,event,symbol,regime,dir,conviction,volume,entry,sl,tp,reason,detail\n");
      else
         FileSeek(h, 0, SEEK_END);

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
   string            LastInitMessage() const { return m_last_init_msg; }
  };

#endif // __AQ_STATE_STORE_MQH__
//+------------------------------------------------------------------+
