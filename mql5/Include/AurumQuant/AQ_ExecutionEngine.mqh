//+------------------------------------------------------------------+
//|                                           AQ_ExecutionEngine.mqh |
//|           AURUM QUANT AI — Broker-Safe Order Execution Engine    |
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#ifndef __AQ_EXECUTION_ENGINE_MQH__
#define __AQ_EXECUTION_ENGINE_MQH__

#property strict

#include "AQ_Types.mqh"
#include "AQ_SymbolAdapter.mqh"

class CAQExecutionEngine
  {
private:
   bool IsFilledRetcode(const uint rc) const
     {
      return (rc == TRADE_RETCODE_DONE || rc == TRADE_RETCODE_DONE_PARTIAL || rc == TRADE_RETCODE_PLACED);
     }

   ENUM_ORDER_TYPE_FILLING NextFillingFallback(const ENUM_ORDER_TYPE_FILLING current) const
     {
      if(current == ORDER_FILLING_FOK) return ORDER_FILLING_IOC;
      if(current == ORDER_FILLING_IOC) return ORDER_FILLING_RETURN;
      return ORDER_FILLING_FOK;
     }

public:
   AQ_TradeExecResult OpenMarket(const AQ_Config &cfg,
                                 const CAQSymbolAdapter &sym,
                                 const AQ_SignalCandidate &sig,
                                 const double volume) const
     {
      AQ_TradeExecResult out;
      ZeroMemory(out);

      AQ_SymbolSpec spec = sym.Spec();
      if(!spec.valid || !sig.valid || volume <= 0.0)
        {
         out.comment = "INVALID_ORDER_ARGS";
         return out;
        }

      MqlTick tick;
      if(!sym.GetLiveQuote(tick, cfg.stale_tick_seconds))
        {
         out.comment = "STALE_QUOTE_PRE_SEND";
         return out;
        }

      double price = (sig.direction == AQ_DIR_BUY) ? tick.ask : tick.bid;
      double tp = (cfg.tp_mode == AQ_TP_HYBRID_PARTIAL) ? sig.tp2_price : sig.tp1_price;

      MqlTradeRequest req;
      MqlTradeCheckResult chk;
      MqlTradeResult res;
      ZeroMemory(req);
      ZeroMemory(chk);
      ZeroMemory(res);

      req.action       = TRADE_ACTION_DEAL;
      req.symbol       = spec.symbol;
      req.volume       = volume;
      req.type         = (sig.direction == AQ_DIR_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
      req.price        = sym.NormalizePrice(price);
      req.sl           = sym.NormalizePrice(sig.sl_price);
      req.tp           = sym.NormalizePrice(tp);
      req.deviation    = cfg.deviation_points;
      req.magic        = cfg.magic_number;
      req.type_filling = spec.preferred_filling;
      req.comment      = StringFormat("AQ_%s", AQ_RegimeToString(sig.regime));

      // Pre-check; if broker rejects filling mode, try compatible fallback
      bool checked = OrderCheck(req, chk);
      if(!checked && (chk.retcode == TRADE_RETCODE_INVALID_FILL))
        {
         for(int k = 0; k < 2; k++)
           {
            req.type_filling = NextFillingFallback(req.type_filling);
            ZeroMemory(chk);
            checked = OrderCheck(req, chk);
            if(checked || chk.retcode != TRADE_RETCODE_INVALID_FILL)
               break;
           }
        }

      if(!checked)
        {
         out.retcode = chk.retcode;
         out.comment = "OrderCheck failed: " + chk.comment;
         return out;
        }

      // Note: single idempotent submission; never blindly retry unknown state
      ResetLastError();
      bool sent = OrderSend(req, res);
      out.retcode         = res.retcode;
      out.order_ticket    = res.order;
      out.deal_ticket     = res.deal;
      out.executed_volume = res.volume;
      out.executed_price  = res.price;
      out.comment         = res.comment;
      out.success         = (sent && IsFilledRetcode(res.retcode));

      if(out.success && res.order > 0)
         out.position_ticket = res.order;

      return out;
     }

   AQ_TradeExecResult ModifyStops(const CAQSymbolAdapter &sym,
                                  const ulong position_ticket,
                                  const ulong magic,
                                  const double new_sl,
                                  const double new_tp) const
     {
      AQ_TradeExecResult out;
      ZeroMemory(out);

      AQ_SymbolSpec spec = sym.Spec();
      MqlTradeRequest req;
      MqlTradeResult res;
      ZeroMemory(req);
      ZeroMemory(res);

      req.action   = TRADE_ACTION_SLTP;
      req.position = position_ticket;
      req.symbol   = spec.symbol;
      req.magic    = magic;
      req.sl       = sym.NormalizePrice(new_sl);
      req.tp       = sym.NormalizePrice(new_tp);

      ResetLastError();
      bool sent = OrderSend(req, res);
      out.retcode = res.retcode;
      out.comment = res.comment;
      out.success = (sent && (res.retcode == TRADE_RETCODE_DONE));
      return out;
     }

   AQ_TradeExecResult PartialClose(const AQ_Config &cfg,
                                   const CAQSymbolAdapter &sym,
                                   const ulong position_ticket,
                                   const ENUM_POSITION_TYPE pos_type,
                                   const double close_vol) const
     {
      AQ_TradeExecResult out;
      ZeroMemory(out);

      AQ_SymbolSpec spec = sym.Spec();
      double vol = sym.FloorVolume(close_vol);
      if(vol <= 0.0)
        {
         out.comment = "PARTIAL_VOL_BELOW_MIN";
         return out;
        }

      MqlTick tick;
      if(!sym.GetLiveQuote(tick, cfg.stale_tick_seconds))
        {
         out.comment = "STALE_QUOTE_PARTIAL";
         return out;
        }

      MqlTradeRequest req;
      MqlTradeResult res;
      ZeroMemory(req);
      ZeroMemory(res);

      req.action       = TRADE_ACTION_DEAL;
      req.position     = position_ticket;
      req.symbol       = spec.symbol;
      req.volume       = vol;
      req.type         = (pos_type == POSITION_TYPE_BUY) ? ORDER_TYPE_SELL : ORDER_TYPE_BUY;
      req.price        = sym.NormalizePrice((pos_type == POSITION_TYPE_BUY) ? tick.bid : tick.ask);
      req.deviation    = cfg.deviation_points;
      req.magic        = cfg.magic_number;
      req.type_filling = spec.preferred_filling;
      req.comment      = "AQ_TP1_PARTIAL";

      ResetLastError();
      bool sent = OrderSend(req, res);
      out.retcode         = res.retcode;
      out.order_ticket    = res.order;
      out.deal_ticket     = res.deal;
      out.executed_volume = res.volume;
      out.executed_price  = res.price;
      out.comment         = res.comment;
      out.success         = (sent && IsFilledRetcode(res.retcode));
      return out;
     }
  };

#endif // __AQ_EXECUTION_ENGINE_MQH__
//+------------------------------------------------------------------+
