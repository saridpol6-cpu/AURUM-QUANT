//+------------------------------------------------------------------+
//|                                              AQ_RiskGuardian.mqh |
//|           AURUM QUANT AI — Independent Mandatory Risk Hard Gate  |
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#ifndef __AQ_RISK_GUARDIAN_MQH__
#define __AQ_RISK_GUARDIAN_MQH__

#property strict

#include "AQ_Types.mqh"
#include "AQ_SymbolAdapter.mqh"
#include "AQ_StateStore.mqh"

class CAQRiskGuardian
  {
public:
   double ComputeDailyDrawdownPct(const AQ_PersistedState &state, const double equity) const
     {
      if(state.day_start_equity <= AQ_EPS)
         return 0.0;
      double dd = (state.day_start_equity - equity) / state.day_start_equity * 100.0;
      return MathMax(0.0, dd);
     }

   double ComputeTotalDrawdownPct(const AQ_PersistedState &state, const double equity) const
     {
      if(state.equity_hwm <= AQ_EPS)
         return 0.0;
      double dd = (state.equity_hwm - equity) / state.equity_hwm * 100.0;
      return MathMax(0.0, dd);
     }

   int CountOpenPositions(const string symbol, const ulong magic) const
     {
      int count = 0;
      int total = PositionsTotal();
      for(int i = 0; i < total; i++)
        {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0)
            continue;
         if(PositionGetString(POSITION_SYMBOL) == symbol && (ulong)PositionGetInteger(POSITION_MAGIC) == magic)
            count++;
        }
      return count;
     }

   double EstimateOpenRiskPct(const CAQSymbolAdapter &sym, const ulong magic, const double equity, const double commission_per_lot_rt = 0.0) const
     {
      if(equity <= AQ_EPS)
         return 100.0;
      double total_risk_cash = 0.0;
      int total = PositionsTotal();
      for(int i = 0; i < total; i++)
        {
         ulong ticket = PositionGetTicket(i);
         if(ticket == 0)
            continue;
         if((ulong)PositionGetInteger(POSITION_MAGIC) != magic)
            continue;
         string psym = PositionGetString(POSITION_SYMBOL);
         double vol  = PositionGetDouble(POSITION_VOLUME);
         double open_p = PositionGetDouble(POSITION_PRICE_OPEN);
         double sl_p   = PositionGetDouble(POSITION_SL);
         long ptype    = PositionGetInteger(POSITION_TYPE);

         if(sl_p <= 0.0)
           {
            // Missing SL is treated as elevated risk
            total_risk_cash += equity * 0.01;
            continue;
           }

         ENUM_ORDER_TYPE otype = (ptype == POSITION_TYPE_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
         double loss = 0.0;
         if(OrderCalcProfit(otype, psym, vol, open_p, sl_p, loss))
           {
            if(loss < 0.0)
               total_risk_cash += MathAbs(loss) + MathMax(0.0, commission_per_lot_rt) * vol;
           }
         else if(psym == sym.Symbol())
           {
            AQ_SymbolSpec spec = sym.Spec();
            if(spec.tick_size > AQ_EPS && spec.tick_value > AQ_EPS)
              {
               double ticks = MathAbs(open_p - sl_p) / spec.tick_size;
               total_risk_cash += ticks * spec.tick_value * vol + MathMax(0.0, commission_per_lot_rt) * vol;
              }
           }
        }
      return total_risk_cash / equity * 100.0;
     }

   bool EstimateOneLotLoss(const CAQSymbolAdapter &sym,
                           const ENUM_AQ_DIRECTION dir,
                           const double entry,
                           const double sl,
                           const double slippage_pts,
                           const double commission_rt,
                           double &one_lot_loss) const
     {
      one_lot_loss = 0.0;
      AQ_SymbolSpec spec = sym.Spec();
      if(!spec.valid || entry <= 0.0 || sl <= 0.0)
         return false;

      double adj_sl = (dir == AQ_DIR_BUY) ? (sl - slippage_pts * spec.point) : (sl + slippage_pts * spec.point);
      ENUM_ORDER_TYPE otype = (dir == AQ_DIR_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;

      double profit = 0.0;
      if(OrderCalcProfit(otype, spec.symbol, 1.0, entry, adj_sl, profit))
        {
         one_lot_loss = MathAbs(profit) + MathMax(0.0, commission_rt);
         return (one_lot_loss > AQ_EPS);
        }

      // Fallback using broker tick size/value
      if(spec.tick_size > AQ_EPS && spec.tick_value > AQ_EPS)
        {
         double ticks = MathAbs(entry - adj_sl) / spec.tick_size;
         one_lot_loss = ticks * spec.tick_value + MathMax(0.0, commission_rt);
         return (one_lot_loss > AQ_EPS);
        }

      return false;
     }

   AQ_RiskApproval Evaluate(const AQ_Config &cfg,
                            const CAQSymbolAdapter &sym,
                            CAQStateStore &store,
                            const MqlTick &tick,
                            const AQ_FactorSnapshot &factors,
                            const AQ_SignalCandidate &sig) const
     {
      AQ_RiskApproval res;
      ZeroMemory(res);
      res.approved = false;
      res.reason   = AQ_REASON_MODULE_ERROR;

      AQ_SymbolSpec spec = sym.Spec();
      if(!spec.valid)
        {
         res.reason = AQ_REASON_SYMBOL_UNSUPPORTED;
         res.detail = "Invalid symbol specification";
         return res;
        }

      // 1. Kill switch
      if(cfg.kill_switch)
        {
         res.reason = AQ_REASON_KILL_SWITCH;
         res.detail = "Manual kill switch enabled";
         return res;
        }

      // 2. Explicit Live-Account Lock (must never silently enable live trading)
      if(spec.is_real && (!cfg.allow_live_trading || cfg.live_auth_phrase != AQ_LIVE_AUTH_PHRASE))
        {
         res.reason = AQ_REASON_LIVE_LOCKED;
         res.detail = "Real account detected; set allow_live_trading=true and exact auth phrase to unlock";
         return res;
        }

      // 3. Terminal/account trading permissions & market availability
      if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) || !AccountInfoInteger(ACCOUNT_TRADE_ALLOWED) || !MQLInfoInteger(MQL_TRADE_ALLOWED))
        {
         res.reason = AQ_REASON_TRADING_DISABLED;
         res.detail = "Automated trading disabled in terminal or account";
         return res;
        }
      if(!sym.IsMarketTradeable())
        {
         res.reason = AQ_REASON_MARKET_CLOSED;
         res.detail = "Symbol trade mode is not FULL";
         return res;
        }

      // 4. Equity & Drawdown Gates (Daily 2%, Total 6%)
      double equity = AccountInfoDouble(ACCOUNT_EQUITY);
      if(equity <= AQ_EPS)
        {
         res.reason = AQ_REASON_MODULE_ERROR;
         res.detail = "Account equity <= 0";
         return res;
        }

      datetime now_srv = TimeCurrent();
      store.UpdateEquityAnchors(equity, now_srv);
      AQ_PersistedState st = store.State();

      double daily_dd = ComputeDailyDrawdownPct(st, equity);
      if(st.daily_dd_locked || daily_dd >= cfg.daily_dd_stop_pct)
        {
         bool newly_locked = !st.daily_dd_locked;
         store.SetDailyDDLocked(true, now_srv);
         datetime next_reset = store.NextDailyResetTime(now_srv);
         res.reason = AQ_REASON_DAILY_DD_STOP;
         if(!newly_locked && daily_dd < cfg.daily_dd_stop_pct)
            res.detail = StringFormat("Sticky DAILY_DD_STOP (now %.2f%% < %.2f%%); resets %s",
                                      daily_dd, cfg.daily_dd_stop_pct, TimeToString(next_reset, TIME_DATE | TIME_MINUTES));
         else
            res.detail = StringFormat("Daily DD %.2f%% >= %.2f%%; resets %s",
                                      daily_dd, cfg.daily_dd_stop_pct, TimeToString(next_reset, TIME_DATE | TIME_MINUTES));
         return res;
        }

      double total_dd = ComputeTotalDrawdownPct(st, equity);
      if(st.total_dd_locked || total_dd >= cfg.total_dd_stop_pct)
        {
         bool newly_total = !st.total_dd_locked;
         store.SetTotalDDLocked(true, now_srv);
         res.reason = AQ_REASON_TOTAL_DD_STOP;
         if(!newly_total && total_dd < cfg.total_dd_stop_pct)
            res.detail = StringFormat("Sticky TOTAL_DD_STOP (now %.2f%% < %.2f%%); manual review required",
                                      total_dd, cfg.total_dd_stop_pct);
         else
            res.detail = StringFormat("Total DD %.2f%% >= %.2f%%; manual review required",
                                      total_dd, cfg.total_dd_stop_pct);
         return res;
        }

      // 5. Signal validity
      if(!sig.valid || sig.direction == AQ_DIR_NONE)
        {
         res.reason = sig.reject_reason;
         res.detail = sig.rationale;
         return res;
        }

      // 6. Spread / volatility guards
      double spread_pts = sym.GetSpreadPoints(tick);
      if(cfg.max_spread_points > 0 && spread_pts > (double)cfg.max_spread_points)
        {
         res.reason = AQ_REASON_SPREAD_TOO_HIGH;
         res.detail = StringFormat("Spread %.1f > max %d pts", spread_pts, cfg.max_spread_points);
         return res;
        }
      if(factors.atr_m5 > AQ_EPS && cfg.max_spread_atr_ratio > 0.0 && factors.spread_atr_ratio > cfg.max_spread_atr_ratio)
        {
         res.reason = AQ_REASON_SPREAD_TOO_HIGH;
         res.detail = StringFormat("Spread/ATR %.3f > %.3f", factors.spread_atr_ratio, cfg.max_spread_atr_ratio);
         return res;
        }

      // 7. Duplicate setup & cooldown
      if(sig.setup_id == st.last_setup_id && StringLen(sig.setup_id) > 0)
        {
         res.reason = AQ_REASON_DUPLICATE_SETUP;
         res.detail = "Duplicate setup_id blocked";
         return res;
        }
      if(st.last_entry_bar_time > 0 && cfg.cooldown_bars_m5 > 0)
        {
         long sec_since = (long)(sig.signal_bar_time - st.last_entry_bar_time);
         if(sec_since >= 0 && sec_since < (long)cfg.cooldown_bars_m5 * 300)
           {
            res.reason = AQ_REASON_COOLDOWN_ACTIVE;
            res.detail = StringFormat("Cooldown active (%I64d sec < %d sec)", sec_since, cfg.cooldown_bars_m5 * 300);
            return res;
           }
        }

      // 8. Max simultaneous positions (respect netting: max 1 directional position at a time)
      int open_pos = CountOpenPositions(spec.symbol, cfg.magic_number);
      int effective_max = spec.is_hedging ? cfg.max_positions : MathMin(1, cfg.max_positions);
      if(open_pos >= effective_max)
        {
         res.reason = AQ_REASON_MAX_POSITIONS;
         res.detail = StringFormat("Open positions %d >= max %d", open_pos, effective_max);
         return res;
        }

      // 9. Validate SL/TP and minimum broker stop/freeze levels
      double min_stop = sym.MinStopDistancePrice();
      double sl_dist  = MathAbs(sig.entry_price - sig.sl_price);
      double tp_ref   = (cfg.tp_mode == AQ_TP_HYBRID_PARTIAL) ? sig.tp2_price : sig.tp1_price;
      double tp_dist  = MathAbs(tp_ref - sig.entry_price);

      if(sig.direction == AQ_DIR_BUY && (sig.sl_price >= tick.bid || tp_ref <= tick.ask))
        {
         res.reason = AQ_REASON_INVALID_STOPS;
         res.detail = "BUY SL/TP on wrong side of market";
         return res;
        }
      if(sig.direction == AQ_DIR_SELL && (sig.sl_price <= tick.ask || tp_ref >= tick.bid))
        {
         res.reason = AQ_REASON_INVALID_STOPS;
         res.detail = "SELL SL/TP on wrong side of market";
         return res;
        }
      if(sl_dist < min_stop || tp_dist < min_stop)
        {
         res.reason = AQ_REASON_INVALID_STOPS;
         res.detail = StringFormat("SL/TP below broker min stop distance %.5f", min_stop);
         return res;
        }
      if(sig.rr_ratio < cfg.min_rr_ratio - AQ_EPS)
        {
         res.reason = AQ_REASON_RR_TOO_LOW;
         res.detail = StringFormat("R:R %.2f < min %.2f", sig.rr_ratio, cfg.min_rr_ratio);
         return res;
        }

      // 10. Hard-capped cash risk calculation & broker-safe volume flooring
      double effective_risk_pct = MathMax(0.0, MathMin(cfg.risk_per_trade_pct, cfg.risk_hard_ceiling_pct));
      double cash_budget = equity * (effective_risk_pct / 100.0);

      double one_lot_loss = 0.0;
      if(!EstimateOneLotLoss(sym, sig.direction, sig.entry_price, sig.sl_price, cfg.slippage_buffer_pts, cfg.commission_per_lot_rt, one_lot_loss))
        {
         res.reason = AQ_REASON_VOLUME_INVALID;
         res.detail = "Unable to calculate 1-lot risk loss";
         return res;
        }

      double raw_vol = cash_budget / one_lot_loss;
      double vol = sym.FloorVolume(raw_vol);
      if(vol <= 0.0)
        {
         res.reason = AQ_REASON_MIN_LOT_EXCEEDS_RISK;
         res.detail = StringFormat("Min lot %.2f exceeds risk budget %.2f (raw=%.4f)", spec.volume_min, cash_budget, raw_vol);
         return res;
        }

      double actual_cash_risk = vol * one_lot_loss;
      double actual_risk_pct  = actual_cash_risk / equity * 100.0;
      if(actual_risk_pct > cfg.risk_hard_ceiling_pct + 0.001)
        {
         res.reason = AQ_REASON_MIN_LOT_EXCEEDS_RISK;
         res.detail = StringFormat("Actual risk %.3f%% > ceiling %.3f%%", actual_risk_pct, cfg.risk_hard_ceiling_pct);
         return res;
        }

      // 11. Aggregate open risk check across all positions with this magic (including commission)
      double open_risk_pct = EstimateOpenRiskPct(sym, cfg.magic_number, equity, cfg.commission_per_lot_rt);
      if((open_risk_pct + actual_risk_pct) > cfg.max_agg_risk_pct + 0.001)
        {
         res.reason = AQ_REASON_AGG_RISK_EXCEEDED;
         res.detail = StringFormat("Agg risk %.2f%% + %.2f%% > %.2f%%", open_risk_pct, actual_risk_pct, cfg.max_agg_risk_pct);
         return res;
        }

      // 12. Margin check
      ENUM_ORDER_TYPE otype = (sig.direction == AQ_DIR_BUY) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
      double req_margin = 0.0;
      double free_margin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
      if(OrderCalcMargin(otype, spec.symbol, vol, sig.entry_price, req_margin))
        {
         if(req_margin > free_margin * 0.85)
           {
            res.reason = AQ_REASON_MARGIN_INSUFFICIENT;
            res.detail = StringFormat("Margin %.2f > 85%% free margin %.2f", req_margin, free_margin);
            return res;
           }
        }

      res.approved          = true;
      res.volume            = vol;
      res.risk_cash_actual  = actual_cash_risk;
      res.risk_pct_actual   = actual_risk_pct;
      res.agg_open_risk_pct = open_risk_pct + actual_risk_pct;
      res.reason            = AQ_REASON_SIGNAL_APPROVED;
      res.detail            = StringFormat("OK vol=%.2f risk=%.2f%% agg=%.2f%%", vol, actual_risk_pct, res.agg_open_risk_pct);
      return res;
     }
  };

#endif // __AQ_RISK_GUARDIAN_MQH__
//+------------------------------------------------------------------+
