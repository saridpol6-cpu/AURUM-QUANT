//+------------------------------------------------------------------+
//|                                           AQ_PositionManager.mqh |
//|         AURUM QUANT AI — Independent Position Protection Manager |
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#ifndef __AQ_POSITION_MANAGER_MQH__
#define __AQ_POSITION_MANAGER_MQH__

#property strict

#include "AQ_Types.mqh"
#include "AQ_SymbolAdapter.mqh"
#include "AQ_ExecutionEngine.mqh"
#include "AQ_Telemetry.mqh"

struct AQ_PosRiskTrack
  {
   ulong             ticket;
   double            initial_r_price;
   bool              partial_done;
  };

class CAQPositionManager
  {
private:
   AQ_PosRiskTrack   m_tracks[32];
   int               m_track_count;

   int FindOrAddTrack(const ulong ticket, const double open_p, const double sl_p, const double atr_m5)
     {
      for(int i = 0; i < m_track_count; i++)
        {
         if(m_tracks[i].ticket == ticket)
            return i;
        }
      if(m_track_count >= 32)
         return -1;
      int idx = m_track_count;
      m_tracks[idx].ticket = ticket;
      double r_dist = (sl_p > 0.0) ? MathAbs(open_p - sl_p) : (atr_m5 * 1.4);
      m_tracks[idx].initial_r_price = MathMax(r_dist, AQ_EPS);
      m_tracks[idx].partial_done    = false;
      m_track_count++;
      return idx;
     }

   void PruneClosedTracks()
     {
      for(int i = m_track_count - 1; i >= 0; i--)
        {
         if(!PositionSelectByTicket(m_tracks[i].ticket))
           {
            for(int j = i; j < m_track_count - 1; j++)
               m_tracks[j] = m_tracks[j + 1];
            m_track_count--;
           }
        }
     }

public:
                     CAQPositionManager()
     {
      m_track_count = 0;
      ZeroMemory(m_tracks);
     }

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

         ENUM_POSITION_TYPE ptype = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
         double open_p = PositionGetDouble(POSITION_PRICE_OPEN);
         double cur_sl = PositionGetDouble(POSITION_SL);
         double cur_tp = PositionGetDouble(POSITION_TP);
         double vol    = PositionGetDouble(POSITION_VOLUME);

         int tidx = FindOrAddTrack(ticket, open_p, cur_sl, atr_m5);
         if(tidx < 0)
            continue;
         double one_r = m_tracks[tidx].initial_r_price;
         if(one_r <= AQ_EPS)
            continue;

         double current_price = (ptype == POSITION_TYPE_BUY) ? tick.bid : tick.ask;
         double fav_move = (ptype == POSITION_TYPE_BUY) ? (current_price - open_p) : (open_p - current_price);
         double r_now = fav_move / one_r;

         // 1. Hybrid TP partial close at TP1 (only if remaining >= volume_min)
         if(cfg.tp_mode == AQ_TP_HYBRID_PARTIAL && !m_tracks[tidx].partial_done && r_now >= cfg.tp1_r_multiple)
           {
            double close_v = sym.FloorVolume(vol * (cfg.partial_close_pct / 100.0));
            double remain_v = vol - close_v;
            if(close_v >= spec.volume_min && remain_v >= spec.volume_min)
              {
               AQ_TradeExecResult pres = exec.PartialClose(cfg, sym, ticket, ptype, close_v);
               if(pres.success)
                 {
                  m_tracks[tidx].partial_done = true;
                  tel.Log("INFO", StringFormat("TP1 partial close OK ticket=%I64u closed=%.2f at %.2fR", ticket, pres.executed_volume, r_now));
                 }
               else
                 {
                  tel.Log("WARN", StringFormat("TP1 partial close failed ticket=%I64u rc=%u %s", ticket, pres.retcode, pres.comment));
                 }
              }
            else
              {
               // Cannot split safely below broker min lot; mark done and rely on BE/trail
               m_tracks[tidx].partial_done = true;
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
            AQ_TradeExecResult mres = exec.ModifyStops(sym, ticket, cfg.magic_number, target_sl, cur_tp);
            if(mres.success)
               tel.Log("INFO", StringFormat("SL tightened ticket=%I64u new_sl=%.5f (r=%.2f)", ticket, target_sl, r_now));
            else
               tel.Log("WARN", StringFormat("SL modify failed ticket=%I64u rc=%u %s", ticket, mres.retcode, mres.comment));
           }
        }
     }
  };

#endif // __AQ_POSITION_MANAGER_MQH__
//+------------------------------------------------------------------+
