//+------------------------------------------------------------------+
//|                                           AQ_PositionManager.mqh |
//|   AURUM QUANT AI — Persistent Position Protection Manager        |
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#ifndef __AQ_POSITION_MANAGER_MQH__
#define __AQ_POSITION_MANAGER_MQH__

#property strict

#include "AQ_Types.mqh"
#include "AQ_SymbolAdapter.mqh"
#include "AQ_ExecutionEngine.mqh"
#include "AQ_Telemetry.mqh"

#define AQ_POSMETA_SCHEMA 1
#define AQ_MAX_POS_TRACKS 32

struct AQ_PosRiskTrack
  {
   ulong             position_key;     // POSITION_IDENTIFIER (fallback ticket)
   double            initial_r_price;  // Initial 1R distance in price units
   bool              partial_done;     // Guard against duplicate TP1 partial close
   datetime          updated_at;
  };

class CAQPositionManager
  {
private:
   string            m_meta_file;
   ulong             m_login;
   string            m_symbol;
   ulong             m_magic;
   AQ_PosRiskTrack   m_tracks[AQ_MAX_POS_TRACKS];
   int               m_track_count;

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

   int FindTrack(const ulong key) const
     {
      for(int i = 0; i < m_track_count; i++)
        {
         if(m_tracks[i].position_key == key)
            return i;
        }
      return -1;
     }

   int FindOrAddTrack(const ulong key, const double open_p, const double sl_p, const double atr_m5, bool &added)
     {
      added = false;
      int existing = FindTrack(key);
      if(existing >= 0)
         return existing;
      if(m_track_count >= AQ_MAX_POS_TRACKS)
         return -1;
      int idx = m_track_count;
      double r_dist = (sl_p > 0.0) ? MathAbs(open_p - sl_p) : (atr_m5 * 1.4);
      m_tracks[idx].position_key    = key;
      m_tracks[idx].initial_r_price = MathMax(r_dist, AQ_EPS);
      m_tracks[idx].partial_done    = false;
      m_tracks[idx].updated_at      = TimeCurrent();
      m_track_count++;
      added = true;
      return idx;
     }

   bool IsPositionStillOpen(const ulong key) const
     {
      int total = PositionsTotal();
      for(int i = 0; i < total; i++)
        {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0)
            continue;
         if(PositionGetString(POSITION_SYMBOL) != m_symbol)
            continue;
         if((ulong)PositionGetInteger(POSITION_MAGIC) != m_magic)
            continue;
         ulong pid = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
         if(pid == key || ticket == key)
            return true;
        }
      return false;
     }

   void PruneClosedTracks()
     {
      bool dirty = false;
      for(int i = m_track_count - 1; i >= 0; i--)
        {
         if(!IsPositionStillOpen(m_tracks[i].position_key))
           {
            for(int j = i; j < m_track_count - 1; j++)
               m_tracks[j] = m_tracks[j + 1];
            m_track_count--;
            dirty = true;
           }
        }
      if(dirty)
         SaveTracks();
     }

public:
                     CAQPositionManager()
     {
      m_meta_file   = "";
      m_login       = 0;
      m_symbol      = "";
      m_magic       = 0;
      m_track_count = 0;
      ZeroMemory(m_tracks);
     }

   bool              Initialize(const string symbol, const ulong magic)
     {
      m_login       = (ulong)AccountInfoInteger(ACCOUNT_LOGIN);
      m_symbol      = symbol;
      m_magic       = magic;
      m_track_count = 0;
      ZeroMemory(m_tracks);

      string sym_tok = SanitizeToken(symbol);
      string scope = (MQLInfoInteger(MQL_TESTER) != 0) ? "aq_tester_" : "aq_";
      m_meta_file = StringFormat("AURUM_QUANT\\%s%I64u_%s_%I64u_posmeta.ini", scope, m_login, sym_tok, m_magic);
      if(MQLInfoInteger(MQL_TESTER) != 0)
        {
         FileDelete(m_meta_file, FILE_COMMON);
         return true;
        }
      return LoadTracks();
     }

   // Test-friendly initializer allowing explicit account login override
   bool              InitializeForKey(const ulong login, const string symbol, const ulong magic)
     {
      m_login       = login;
      m_symbol      = symbol;
      m_magic       = magic;
      m_track_count = 0;
      ZeroMemory(m_tracks);

      string sym_tok = SanitizeToken(symbol);
      string scope = (MQLInfoInteger(MQL_TESTER) != 0) ? "aq_tester_" : "aq_";
      m_meta_file = StringFormat("AURUM_QUANT\\%s%I64u_%s_%I64u_posmeta.ini", scope, m_login, sym_tok, m_magic);
      if(MQLInfoInteger(MQL_TESTER) != 0)
        {
         FileDelete(m_meta_file, FILE_COMMON);
         return true;
        }
      return LoadTracks();
     }

   bool              LoadTracks()
     {
      if(StringLen(m_meta_file) == 0)
         return false;
      int h = FileOpen(m_meta_file, FILE_READ | FILE_TXT | FILE_COMMON | FILE_ANSI);
      if(h == INVALID_HANDLE)
         return false;

      m_track_count = 0;
      ZeroMemory(m_tracks);
      bool schema_ok = false;

      while(!FileIsEnding(h))
        {
         string line = FileReadString(h);
         if(StringLen(line) == 0)
            continue;
         if(StringFind(line, "schema=") == 0)
           {
            schema_ok = ((int)StringToInteger(StringSubstr(line, 7)) == AQ_POSMETA_SCHEMA);
            continue;
           }
         if(!schema_ok)
            continue;

         string parts[];
         int n = StringSplit(line, '|', parts);
         if(n >= 4 && m_track_count < AQ_MAX_POS_TRACKS)
           {
            ulong key = (ulong)StringToInteger(parts[0]);
            double r  = StringToDouble(parts[1]);
            bool pd   = (StringToInteger(parts[2]) != 0);
            datetime ut = (datetime)StringToInteger(parts[3]);
            if(key > 0 && r > AQ_EPS)
              {
               m_tracks[m_track_count].position_key    = key;
               m_tracks[m_track_count].initial_r_price = r;
               m_tracks[m_track_count].partial_done    = pd;
               m_tracks[m_track_count].updated_at      = ut;
               m_track_count++;
              }
           }
        }
      FileClose(h);
      return schema_ok;
     }

   bool              SaveTracks() const
     {
      if(StringLen(m_meta_file) == 0)
         return false;
      int h = FileOpen(m_meta_file, FILE_WRITE | FILE_TXT | FILE_COMMON | FILE_ANSI);
      if(h == INVALID_HANDLE)
         return false;

      FileWriteString(h, StringFormat("schema=%d\n", AQ_POSMETA_SCHEMA));
      for(int i = 0; i < m_track_count; i++)
        {
         FileWriteString(h, StringFormat("%I64u|%.8f|%d|%I64d\n",
                         m_tracks[i].position_key,
                         m_tracks[i].initial_r_price,
                         m_tracks[i].partial_done ? 1 : 0,
                         (long)m_tracks[i].updated_at));
        }
      FileFlush(h);
      FileClose(h);
      return true;
     }

   // Immediately persist exact initial R when an order fills
   bool              RegisterOpenedPosition(const ulong position_key, const double entry_price, const double sl_price)
     {
      if(position_key == 0 || entry_price <= 0.0 || sl_price <= 0.0)
         return false;
      double r_dist = MathAbs(entry_price - sl_price);
      if(r_dist <= AQ_EPS)
         return false;

      int idx = FindTrack(position_key);
      if(idx < 0)
        {
         if(m_track_count >= AQ_MAX_POS_TRACKS)
            return false;
         idx = m_track_count++;
         m_tracks[idx].position_key = position_key;
         m_tracks[idx].partial_done = false;
        }
      // Do not overwrite an already-persisted non-zero initial R on restart/duplicate
      if(m_tracks[idx].initial_r_price <= AQ_EPS)
         m_tracks[idx].initial_r_price = r_dist;
      m_tracks[idx].updated_at = TimeCurrent();
      return SaveTracks();
     }

   bool              MarkPartialDone(const ulong position_key)
     {
      int idx = FindTrack(position_key);
      if(idx < 0)
         return false;
      m_tracks[idx].partial_done = true;
      m_tracks[idx].updated_at   = TimeCurrent();
      return SaveTracks();
     }

   bool              HasPartialDone(const ulong position_key) const
     {
      int idx = FindTrack(position_key);
      return (idx >= 0) ? m_tracks[idx].partial_done : false;
     }

   double            GetInitialR(const ulong position_key) const
     {
      int idx = FindTrack(position_key);
      return (idx >= 0) ? m_tracks[idx].initial_r_price : 0.0;
     }

   string            MetaFile() const { return m_meta_file; }

   // Runs independently of signal modules so protection ALWAYS stays active
   void              Manage(const AQ_Config &cfg,
                            const CAQSymbolAdapter &sym,
                            const CAQExecutionEngine &exec,
                            CAQTelemetry &tel,
                            const double atr_m5)
     {
      PruneClosedTracks();
      AQ_SymbolSpec spec = sym.Spec();
      if(!spec.valid)
         return;

      MqlTick tick;
      if(!sym.GetLiveQuote(tick, cfg.stale_tick_seconds))
         return;

      double min_stop = sym.MinStopDistancePrice();
      int total = PositionsTotal();

      for(int i = 0; i < total; i++)
        {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0)
            continue;
         if(PositionGetString(POSITION_SYMBOL) != spec.symbol)
            continue;
         if((ulong)PositionGetInteger(POSITION_MAGIC) != cfg.magic_number)
            continue;

         ulong pos_id = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
         ulong key    = (pos_id > 0) ? pos_id : ticket;

         ENUM_POSITION_TYPE ptype = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
         double open_p = PositionGetDouble(POSITION_PRICE_OPEN);
         double cur_sl = PositionGetDouble(POSITION_SL);
         double cur_tp = PositionGetDouble(POSITION_TP);
         double vol    = PositionGetDouble(POSITION_VOLUME);

         bool added = false;
         int tidx = FindOrAddTrack(key, open_p, cur_sl, atr_m5, added);
         if(tidx < 0)
            continue;
         if(added)
            SaveTracks();

         double one_r = m_tracks[tidx].initial_r_price;
         if(one_r <= AQ_EPS)
            continue;

         double current_price = (ptype == POSITION_TYPE_BUY) ? tick.bid : tick.ask;
         double fav_move = (ptype == POSITION_TYPE_BUY) ? (current_price - open_p) : (open_p - current_price);
         double r_now = fav_move / one_r;

         // 1. Hybrid TP partial close at TP1 (guarded by persisted partial_done)
         if(cfg.tp_mode == AQ_TP_HYBRID_PARTIAL && !m_tracks[tidx].partial_done && r_now >= cfg.tp1_r_multiple)
           {
            double close_v  = sym.FloorVolume(vol * (cfg.partial_close_pct / 100.0));
            double remain_v = vol - close_v;
            if(close_v >= spec.volume_min && remain_v >= spec.volume_min)
              {
               AQ_TradeExecResult pres = exec.PartialClose(cfg, sym, ticket, ptype, close_v);
               if(pres.success)
                 {
                  MarkPartialDone(key);
                  tel.Log("INFO", StringFormat("TP1 partial close OK key=%I64u ticket=%I64u closed=%.2f/%0.2f partial_fill=%d at %.2fR %s",
                          key, ticket, pres.executed_volume, close_v, pres.partial_fill ? 1 : 0, r_now, pres.comment));
                 }
               else
                 {
                  tel.Log("WARN", StringFormat("TP1 partial close failed key=%I64u ticket=%I64u rc=%u %s",
                          key, ticket, pres.retcode, pres.comment));
                 }
              }
            else
              {
               // Cannot split safely below broker min lot; persist guard and rely on BE/trail
               MarkPartialDone(key);
               tel.Log("INFO", StringFormat("TP1 partial close skipped (below min lot) key=%I64u vol=%.2f min=%.2f",
                       key, vol, spec.volume_min));
              }
           }

         // 2. Break-Even trigger (0.8R default) — NEVER loosen or remove SL
         double target_sl = cur_sl;
         if(r_now >= cfg.be_trigger_r)
           {
            double be_sl = (ptype == POSITION_TYPE_BUY)
                           ? sym.NormalizePrice(open_p + cfg.be_offset_pts * spec.point)
                           : sym.NormalizePrice(open_p - cfg.be_offset_pts * spec.point);

            if(ptype == POSITION_TYPE_BUY && (cur_sl <= 0.0 || be_sl > cur_sl + spec.tick_size))
               target_sl = be_sl;
            else if(ptype == POSITION_TYPE_SELL && (cur_sl <= 0.0 || be_sl < cur_sl - spec.tick_size))
               target_sl = be_sl;
           }

         // 3. ATR Trailing activation (1.2R default, mult 1.0 * ATR(M5))
         if(r_now >= cfg.trail_activate_r && atr_m5 > AQ_EPS)
           {
            double trail_dist = MathMax(atr_m5 * cfg.trail_atr_mult, min_stop + spec.tick_size);
            double tr_sl = (ptype == POSITION_TYPE_BUY)
                           ? sym.NormalizePrice(current_price - trail_dist)
                           : sym.NormalizePrice(current_price + trail_dist);

            if(ptype == POSITION_TYPE_BUY && (target_sl <= 0.0 || tr_sl > target_sl + spec.tick_size))
               target_sl = tr_sl;
            else if(ptype == POSITION_TYPE_SELL && (target_sl <= 0.0 || tr_sl < target_sl - spec.tick_size))
               target_sl = tr_sl;
           }

         // Enforce broker stop/freeze distance and only tighten SL
         bool tighten_buy  = (ptype == POSITION_TYPE_BUY)  && (target_sl > cur_sl + spec.tick_size) && (current_price - target_sl >= min_stop);
         bool tighten_sell = (ptype == POSITION_TYPE_SELL) && ((cur_sl <= 0.0) || target_sl < cur_sl - spec.tick_size) && (target_sl - current_price >= min_stop);

         if(tighten_buy || tighten_sell)
           {
            AQ_TradeExecResult mres = exec.ModifyStops(sym, ticket, cfg.magic_number, ptype, tick, cur_sl, cur_tp, target_sl, cur_tp);
            if(mres.success)
               tel.Log("INFO", StringFormat("SL tightened key=%I64u ticket=%I64u new_sl=%.5f (r=%.2f)", key, ticket, target_sl, r_now));
            else
               tel.Log("WARN", StringFormat("SL modify skipped/failed key=%I64u ticket=%I64u rc=%u %s", key, ticket, mres.retcode, mres.comment));
           }
        }
     }
  };

#endif // __AQ_POSITION_MANAGER_MQH__
//+------------------------------------------------------------------+
