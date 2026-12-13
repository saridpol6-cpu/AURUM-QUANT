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

   bool RunOrderCheckWithFillingFallback(MqlTradeRequest &req, MqlTradeCheckResult &chk) const
     {
      ZeroMemory(chk);
      bool checked = OrderCheck(req, chk);
      if(!checked && chk.retcode == TRADE_RETCODE_INVALID_FILL)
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
      return checked;
     }

   // Authoritative position ID / ticket mapping for BOTH Hedging and Netting
   ulong ResolvePositionTicket(const AQ_SymbolSpec &spec, const ulong magic, const ulong deal_ticket, const ulong order_ticket) const
     {
      // 1. Prefer DEAL_POSITION_ID from deal history (works on Hedging and Netting)
      if(deal_ticket > 0 && HistoryDealSelect(deal_ticket))
        {
         ulong pos_id = (ulong)HistoryDealGetInteger(deal_ticket, DEAL_POSITION_ID);
         if(pos_id > 0)
            return pos_id;
        }

      // 2. For Netting accounts, position ticket is the single open symbol position
      if(!spec.is_hedging)
        {
         if(PositionSelect(spec.symbol))
           {
            ulong pt = (ulong)PositionGetInteger(POSITION_TICKET);
            if(pt > 0)
               return pt;
           }
        }

      // 3. Scan open positions matching symbol + magic
      int total = PositionsTotal();
      for(int i = total - 1; i >= 0; i--)
        {
         ulong pt = PositionGetTicket(i);
         if(pt == 0)
            continue;
         if(PositionGetString(POSITION_SYMBOL) == spec.symbol &&
            (ulong)PositionGetInteger(POSITION_MAGIC) == magic)
           {
            if(order_ticket > 0 && (ulong)PositionGetInteger(POSITION_IDENTIFIER) == order_ticket)
               return pt;
           }
        }

      // 4. Fallback to order ticket
      return order_ticket;
     }

public:
   // Check if current price is within SYMBOL_TRADE_FREEZE_LEVEL of existing SL or TP
   bool IsWithinFreezeLevel(const CAQSymbolAdapter &sym,
                            const ENUM_POSITION_TYPE pos_type,
                            const MqlTick &tick,
                            const double sl_price,
                            const double tp_price) const
     {
      AQ_SymbolSpec spec = sym.Spec();
      long freeze_pts = SymbolInfoInteger(spec.symbol, SYMBOL_TRADE_FREEZE_LEVEL);
      if(freeze_pts <= 0)
         return false;
      double freeze_dist = (double)freeze_pts * spec.point;
      double ref_price = (pos_type == POSITION_TYPE_BUY) ? tick.bid : tick.ask;

      if(sl_price > 0.0 && MathAbs(ref_price - sl_price) <= freeze_dist + AQ_EPS)
         return true;
      if(tp_price > 0.0 && MathAbs(ref_price - tp_price) <= freeze_dist + AQ_EPS)
         return true;
      return false;
     }

   AQ_TradeExecResult OpenMarket(const AQ_Config &cfg,
                                 const CAQSymbolAdapter &sym,
                                 const AQ_SignalCandidate &sig,
                                 const double volume) const
     {
      AQ_TradeExecResult out;
      ZeroMemory(out);
      out.requested_volume = volume;

      AQ_SymbolSpec spec = sym.Spec();
      if(!spec.valid || !sig.valid || volume <= 0.0)
        {
         out.comment = "INVALID_ORDER_ARGS";
         return out;
        }

      if(volume < spec.volume_min - AQ_EPS || volume > spec.volume_max + AQ_EPS)
        {
         out.retcode = TRADE_RETCODE_INVALID_VOLUME;
         out.comment = "VOLUME_OUT_OF_BROKER_LIMITS";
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

      if(!RunOrderCheckWithFillingFallback(req, chk))
        {
         out.retcode = chk.retcode;
         out.comment = StringFormat("OrderCheck failed [%s]: %s", AQ_RetcodeToString(chk.retcode), chk.comment);
         return out;
        }

      // Single idempotent submission; never blindly retry unknown state
      ResetLastError();
      bool sent = OrderSend(req, res);
      out.retcode         = res.retcode;
      out.order_ticket    = res.order;
      out.deal_ticket     = res.deal;
      out.executed_volume = res.volume;
      out.executed_price  = res.price;
      out.partial_fill    = (res.retcode == TRADE_RETCODE_DONE_PARTIAL || (res.volume > 0.0 && res.volume < volume - AQ_EPS));
      out.comment         = StringFormat("[%s] %s", AQ_RetcodeToString(res.retcode), res.comment);
      out.success         = (sent && IsFilledRetcode(res.retcode));

      if(out.success)
         out.position_ticket = ResolvePositionTicket(spec, cfg.magic_number, res.deal, res.order);

      return out;
     }

   AQ_TradeExecResult ModifyStops(const CAQSymbolAdapter &sym,
                                  const ulong position_ticket,
                                  const ulong magic,
                                  const ENUM_POSITION_TYPE pos_type,
                                  const MqlTick &tick,
                                  const double cur_sl,
                                  const double cur_tp,
                                  const double new_sl,
                                  const double new_tp) const
     {
      AQ_TradeExecResult out;
      ZeroMemory(out);

      AQ_SymbolSpec spec = sym.Spec();
      if(IsWithinFreezeLevel(sym, pos_type, tick, cur_sl, cur_tp))
        {
         out.retcode = TRADE_RETCODE_FROZEN;
         out.comment = "FREEZE_LEVEL_ACTIVE";
         return out;
        }

      double norm_sl = sym.NormalizePrice(new_sl);
      double norm_tp = sym.NormalizePrice(new_tp);
      double min_stop = sym.MinStopDistancePrice();
      double ref_price = (pos_type == POSITION_TYPE_BUY) ? tick.bid : tick.ask;

      if(norm_sl > 0.0 && MathAbs(ref_price - norm_sl) < min_stop - AQ_EPS)
        {
         out.retcode = TRADE_RETCODE_INVALID_STOPS;
         out.comment = "NEW_SL_TOO_CLOSE_TO_MARKET";
         return out;
        }

      MqlTradeRequest req;
      MqlTradeCheckResult chk;
      MqlTradeResult res;
      ZeroMemory(req);
      ZeroMemory(chk);
      ZeroMemory(res);

      req.action   = TRADE_ACTION_SLTP;
      req.position = position_ticket;
      req.symbol   = spec.symbol;
      req.magic    = magic;
      req.sl       = norm_sl;
      req.tp       = norm_tp;

      if(!OrderCheck(req, chk))
        {
         out.retcode = chk.retcode;
         out.comment = StringFormat("Modify OrderCheck failed [%s]: %s", AQ_RetcodeToString(chk.retcode), chk.comment);
         return out;
        }

      ResetLastError();
      bool sent = OrderSend(req, res);
      out.retcode = res.retcode;
      out.comment = StringFormat("[%s] %s", AQ_RetcodeToString(res.retcode), res.comment);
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
      out.requested_volume = vol;
      if(vol <= 0.0 || vol < spec.volume_min - AQ_EPS)
        {
         out.retcode = TRADE_RETCODE_INVALID_VOLUME;
         out.comment = "PARTIAL_VOL_BELOW_MIN";
         return out;
        }

      MqlTick tick;
      if(!sym.GetLiveQuote(tick, cfg.stale_tick_seconds))
        {
         out.comment = "STALE_QUOTE_PARTIAL";
         return out;
        }

      if(IsWithinFreezeLevel(sym, pos_type, tick,
                             PositionSelectByTicket(position_ticket) ? PositionGetDouble(POSITION_SL) : 0.0,
                             PositionSelectByTicket(position_ticket) ? PositionGetDouble(POSITION_TP) : 0.0))
        {
         out.retcode = TRADE_RETCODE_FROZEN;
         out.comment = "FREEZE_LEVEL_BLOCKS_PARTIAL";
         return out;
        }

      MqlTradeRequest req;
      MqlTradeCheckResult chk;
      MqlTradeResult res;
      ZeroMemory(req);
      ZeroMemory(chk);
      ZeroMemory(res);

      req.action       = TRADE_ACTION_DEAL;
      req.position     = spec.is_hedging ? position_ticket : 0;
      req.symbol       = spec.symbol;
      req.volume       = vol;
      req.type         = (pos_type == POSITION_TYPE_BUY) ? ORDER_TYPE_SELL : ORDER_TYPE_BUY;
      req.price        = sym.NormalizePrice((pos_type == POSITION_TYPE_BUY) ? tick.bid : tick.ask);
      req.deviation    = cfg.deviation_points;
      req.magic        = cfg.magic_number;
      req.type_filling = spec.preferred_filling;
      req.comment      = "AQ_TP1_PARTIAL";

      if(!RunOrderCheckWithFillingFallback(req, chk))
        {
         out.retcode = chk.retcode;
         out.comment = StringFormat("Partial OrderCheck failed [%s]: %s", AQ_RetcodeToString(chk.retcode), chk.comment);
         return out;
        }

      ResetLastError();
      bool sent = OrderSend(req, res);
      out.retcode         = res.retcode;
      out.order_ticket    = res.order;
      out.deal_ticket     = res.deal;
      out.executed_volume = res.volume;
      out.executed_price  = res.price;
      out.partial_fill    = (res.retcode == TRADE_RETCODE_DONE_PARTIAL || (res.volume > 0.0 && res.volume < vol - AQ_EPS));
      out.comment         = StringFormat("[%s] %s", AQ_RetcodeToString(res.retcode), res.comment);
      out.success         = (sent && IsFilledRetcode(res.retcode));
      out.position_ticket = position_ticket;
      return out;
     }
  };

#endif // __AQ_EXECUTION_ENGINE_MQH__
//+------------------------------------------------------------------+
