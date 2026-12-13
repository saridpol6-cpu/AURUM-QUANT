//+------------------------------------------------------------------+
//|                                                     AQ_Types.mqh |
//|                                   AURUM QUANT AI — Core Contracts|
//|                                  Copyright 2026, AURUM-QUANT     |
//+------------------------------------------------------------------+
#ifndef __AQ_TYPES_MQH__
#define __AQ_TYPES_MQH__

#property strict

#define AQ_PRODUCT_NAME       "AURUM QUANT AI"
#define AQ_VERSION            "1.0.0"
#define AQ_LIVE_AUTH_PHRASE   "ENABLE_LIVE_TRADING_AURUM"
#define AQ_DEMO_RESET_PHRASE  "RESET_DEMO_DAILY_DD"
#define AQ_MAX_JOURNAL_BYTES  (2 * 1024 * 1024)
#define AQ_EPS                1e-9

//+------------------------------------------------------------------+
//| Enums                                                            |
//+------------------------------------------------------------------+
enum ENUM_AQ_DIRECTION
  {
   AQ_DIR_NONE  = 0,
   AQ_DIR_BUY   = 1,
   AQ_DIR_SELL  = -1
  };

enum ENUM_AQ_REGIME
  {
   AQ_REGIME_UNKNOWN          = 0,
   AQ_REGIME_NO_TRADE         = 1,
   AQ_REGIME_TREND            = 2,
   AQ_REGIME_RANGE_REVERSION  = 3,
   AQ_REGIME_LIQ_SWEEP_REV    = 4,
   AQ_REGIME_VOL_BREAKOUT     = 5
  };

enum ENUM_AQ_STRUCTURE_BIAS
  {
   AQ_BIAS_NEUTRAL = 0,
   AQ_BIAS_BULLISH = 1,
   AQ_BIAS_BEARISH = -1
  };

enum ENUM_AQ_TP_MODE
  {
   AQ_TP_HYBRID_PARTIAL = 0, // Partial close at TP1 + runner to TP2 with ATR trailing
   AQ_TP_SINGLE_TARGET  = 1  // Single TP target with break-even & ATR trailing
  };

enum ENUM_AQ_REASON
  {
   AQ_REASON_NONE = 0,
   AQ_REASON_SIGNAL_APPROVED,
   AQ_REASON_NO_SIGNAL,
   AQ_REASON_LIVE_LOCKED,
   AQ_REASON_SYMBOL_UNSUPPORTED,
   AQ_REASON_MARKET_CLOSED,
   AQ_REASON_STALE_DATA,
   AQ_REASON_INSUFFICIENT_HISTORY,
   AQ_REASON_SPREAD_TOO_HIGH,
   AQ_REASON_VOLATILITY_ABNORMAL,
   AQ_REASON_REGIME_NO_TRADE,
   AQ_REASON_MTF_CONFLICT,
   AQ_REASON_LOW_CONVICTION,
   AQ_REASON_DAILY_DD_STOP,
   AQ_REASON_TOTAL_DD_STOP,
   AQ_REASON_MAX_POSITIONS,
   AQ_REASON_AGG_RISK_EXCEEDED,
   AQ_REASON_DUPLICATE_SETUP,
   AQ_REASON_COOLDOWN_ACTIVE,
   AQ_REASON_INVALID_STOPS,
   AQ_REASON_RR_TOO_LOW,
   AQ_REASON_MIN_LOT_EXCEEDS_RISK,
   AQ_REASON_VOLUME_INVALID,
   AQ_REASON_MARGIN_INSUFFICIENT,
   AQ_REASON_ORDER_CHECK_FAILED,
   AQ_REASON_ORDER_SEND_FAILED,
   AQ_REASON_TRADING_DISABLED,
   AQ_REASON_KILL_SWITCH,
   AQ_REASON_MACRO_UNKNOWN_CAUTION,
   AQ_REASON_MODULE_ERROR
  };

enum ENUM_AQ_MACRO_STATE
  {
   AQ_MACRO_UNKNOWN = 0,
   AQ_MACRO_NORMAL  = 1,
   AQ_MACRO_ROLLOVER_WINDOW = 2,
   AQ_MACRO_WEEKEND_CAUTION = 3
  };

//+------------------------------------------------------------------+
//| Helper string formatters                                         |
//+------------------------------------------------------------------+
string AQ_RegimeToString(const ENUM_AQ_REGIME regime)
  {
   switch(regime)
     {
      case AQ_REGIME_TREND:           return "TREND";
      case AQ_REGIME_RANGE_REVERSION: return "RANGE_REV";
      case AQ_REGIME_LIQ_SWEEP_REV:   return "LIQ_SWEEP";
      case AQ_REGIME_VOL_BREAKOUT:    return "VOL_BREAK";
      case AQ_REGIME_NO_TRADE:        return "NO_TRADE";
      default:                        return "UNKNOWN";
     }
  }

string AQ_DirectionToString(const ENUM_AQ_DIRECTION dir)
  {
   switch(dir)
     {
      case AQ_DIR_BUY:  return "BUY";
      case AQ_DIR_SELL: return "SELL";
      default:          return "NONE";
     }
  }

string AQ_BiasToString(const ENUM_AQ_STRUCTURE_BIAS bias)
  {
   switch(bias)
     {
      case AQ_BIAS_BULLISH: return "BULL";
      case AQ_BIAS_BEARISH: return "BEAR";
      default:              return "NEUT";
     }
  }

string AQ_ReasonToString(const ENUM_AQ_REASON reason)
  {
   switch(reason)
     {
      case AQ_REASON_NONE:                 return "NONE";
      case AQ_REASON_SIGNAL_APPROVED:      return "SIGNAL_APPROVED";
      case AQ_REASON_NO_SIGNAL:            return "NO_SIGNAL";
      case AQ_REASON_LIVE_LOCKED:          return "LIVE_LOCKED";
      case AQ_REASON_SYMBOL_UNSUPPORTED:   return "SYMBOL_UNSUPPORTED";
      case AQ_REASON_MARKET_CLOSED:        return "MARKET_CLOSED";
      case AQ_REASON_STALE_DATA:           return "STALE_DATA";
      case AQ_REASON_INSUFFICIENT_HISTORY: return "INSUFFICIENT_HISTORY";
      case AQ_REASON_SPREAD_TOO_HIGH:      return "SPREAD_TOO_HIGH";
      case AQ_REASON_VOLATILITY_ABNORMAL:  return "VOLATILITY_ABNORMAL";
      case AQ_REASON_REGIME_NO_TRADE:      return "REGIME_NO_TRADE";
      case AQ_REASON_MTF_CONFLICT:         return "MTF_CONFLICT";
      case AQ_REASON_LOW_CONVICTION:       return "LOW_CONVICTION";
      case AQ_REASON_DAILY_DD_STOP:        return "DAILY_DD_STOP";
      case AQ_REASON_TOTAL_DD_STOP:        return "TOTAL_DD_STOP";
      case AQ_REASON_MAX_POSITIONS:        return "MAX_POSITIONS";
      case AQ_REASON_AGG_RISK_EXCEEDED:    return "AGG_RISK_EXCEEDED";
      case AQ_REASON_DUPLICATE_SETUP:      return "DUPLICATE_SETUP";
      case AQ_REASON_COOLDOWN_ACTIVE:      return "COOLDOWN_ACTIVE";
      case AQ_REASON_INVALID_STOPS:        return "INVALID_STOPS";
      case AQ_REASON_RR_TOO_LOW:           return "RR_TOO_LOW";
      case AQ_REASON_MIN_LOT_EXCEEDS_RISK: return "MIN_LOT_EXCEEDS_RISK";
      case AQ_REASON_VOLUME_INVALID:       return "VOLUME_INVALID";
      case AQ_REASON_MARGIN_INSUFFICIENT:  return "MARGIN_INSUFFICIENT";
      case AQ_REASON_ORDER_CHECK_FAILED:   return "ORDER_CHECK_FAILED";
      case AQ_REASON_ORDER_SEND_FAILED:    return "ORDER_SEND_FAILED";
      case AQ_REASON_TRADING_DISABLED:     return "TRADING_DISABLED";
      case AQ_REASON_KILL_SWITCH:          return "KILL_SWITCH";
      case AQ_REASON_MACRO_UNKNOWN_CAUTION:return "MACRO_UNKNOWN_CAUTION";
      case AQ_REASON_MODULE_ERROR:         return "MODULE_ERROR";
      default:                             return "UNKNOWN_REASON";
     }
  }

string AQ_MacroToString(const ENUM_AQ_MACRO_STATE state)
  {
   switch(state)
     {
      case AQ_MACRO_NORMAL:          return "NORMAL";
      case AQ_MACRO_ROLLOVER_WINDOW: return "ROLLOVER";
      case AQ_MACRO_WEEKEND_CAUTION: return "WEEKEND_CAUTION";
      default:                       return "UNKNOWN";
     }
  }

string AQ_RetcodeToString(const uint rc)
  {
   switch(rc)
     {
      case TRADE_RETCODE_DONE:               return "DONE";
      case TRADE_RETCODE_DONE_PARTIAL:       return "DONE_PARTIAL";
      case TRADE_RETCODE_PLACED:             return "PLACED";
      case TRADE_RETCODE_REQUOTE:            return "REQUOTE";
      case TRADE_RETCODE_REJECT:             return "REJECT";
      case TRADE_RETCODE_CANCEL:             return "CANCEL";
      case TRADE_RETCODE_ERROR:              return "ERROR";
      case TRADE_RETCODE_TIMEOUT:            return "TIMEOUT";
      case TRADE_RETCODE_INVALID:            return "INVALID";
      case TRADE_RETCODE_INVALID_VOLUME:     return "INVALID_VOLUME";
      case TRADE_RETCODE_INVALID_PRICE:      return "INVALID_PRICE";
      case TRADE_RETCODE_INVALID_STOPS:      return "INVALID_STOPS";
      case TRADE_RETCODE_TRADE_DISABLED:     return "TRADE_DISABLED";
      case TRADE_RETCODE_MARKET_CLOSED:      return "MARKET_CLOSED";
      case TRADE_RETCODE_NO_MONEY:           return "NO_MONEY";
      case TRADE_RETCODE_PRICE_CHANGED:      return "PRICE_CHANGED";
      case TRADE_RETCODE_PRICE_OFF:          return "PRICE_OFF";
      case TRADE_RETCODE_INVALID_EXPIRATION: return "INVALID_EXPIRATION";
      case TRADE_RETCODE_INVALID_FILL:       return "INVALID_FILL";
      case TRADE_RETCODE_CONNECTION:         return "CONNECTION";
      case TRADE_RETCODE_FROZEN:             return "FROZEN";
      case TRADE_RETCODE_TOO_MANY_REQUESTS:  return "TOO_MANY_REQUESTS";
      case TRADE_RETCODE_NO_CHANGES:         return "NO_CHANGES";
      default:                               return StringFormat("RC_%u", rc);
     }
  }

//+------------------------------------------------------------------+
//| Configuration struct                                             |
//+------------------------------------------------------------------+
struct AQ_Config
  {
   string            preferred_symbol;     // Empty = auto-detect XAUUSD variant
   ulong             magic_number;
   bool              allow_live_trading;
   string            live_auth_phrase;
   bool              kill_switch;

   // Risk defaults (hard-capped inside RiskGuardian)
   double            risk_per_trade_pct;   // Default 0.25, ceiling 0.50
   double            risk_hard_ceiling_pct;// Default 0.50
   double            daily_dd_stop_pct;    // Default 2.0
   double            total_dd_stop_pct;    // Default 6.0
   double            max_agg_risk_pct;     // Default 0.75
   int               max_positions;        // Default 2
   double            min_rr_ratio;         // Default 1.5
   double            commission_per_lot_rt;// Estimated round-turn commission in account currency
   double            slippage_buffer_pts;  // Slippage buffer in points for risk sizing

   // Execution & guards
   int               max_spread_points;    // Max allowed spread in points (0 = use ATR-based only)
   double            max_spread_atr_ratio; // Max spread / M5 ATR
   ulong             deviation_points;     // Slippage deviation in points
   int               cooldown_bars_m5;     // Bars to wait after a trade entry
   int               stale_tick_seconds;   // Max age of latest tick
   bool              block_rollover_window;
   int               rollover_start_hour;  // Server hour
   int               rollover_end_hour;    // Server hour

   // Position management
   double            sl_atr_mult;          // Initial SL distance in M5 ATR (default 1.80)
   double            be_trigger_r;         // Default 0.8R
   double            be_offset_pts;        // Buffer above/below entry
   double            trail_activate_r;     // Default 1.2R
   double            trail_atr_mult;       // Default 1.0 * ATR(M5)
   bool              manage_on_bar_close;  // Evaluate BE/Trail/Partial on closed M5 bar (parity w/ backtester)
   ENUM_AQ_TP_MODE   tp_mode;              // Hybrid partial or single target
   double            tp1_r_multiple;       // Default 1.5R
   double            tp2_r_multiple;       // Default 2.8R
   double            partial_close_pct;    // Default 50.0%

   // Strategy / structure
   int               swing_lookback;       // Confirmed swing bars left/right
   double            min_conviction;       // Minimum weighted NEXUS score [0..1]
   bool              enable_trend;
   bool              enable_vol_break;
   bool              enable_liq_sweep;
   bool              enable_range_rev;
   bool              require_h1_ema_align;
   bool              enable_pullback_cap;
   double            max_ema20_atr_dist;
   bool              show_panel;           // Compact chart panel
   bool              enable_journal;       // CSV decision/trade journal
   bool              enable_debug_logs;
  };

//+------------------------------------------------------------------+
//| Module output contracts                                          |
//+------------------------------------------------------------------+
struct AQ_SymbolSpec
  {
   bool              valid;
   string            symbol;
   string            currency_profit;
   string            currency_base;
   string            currency_account;
   int               digits;
   double            point;
   double            tick_size;
   double            tick_value;
   double            contract_size;
   double            volume_min;
   double            volume_max;
   double            volume_step;
   long              stops_level;
   long              freeze_level;
   long              trade_mode;
   long              filling_flags;
   ENUM_ORDER_TYPE_FILLING preferred_filling;
   long              margin_mode;
   bool              is_hedging;
   bool              is_demo;
   bool              is_real;
  };

struct AQ_MacroSnapshot
  {
   bool              valid;
   ENUM_AQ_MACRO_STATE state;
   bool              external_news_available; // Always false in native-only mode
   bool              in_rollover_window;
   bool              is_friday_late;
   int               server_hour;
   int               server_dow;
   string            note;
  };

struct AQ_TimeframeStructure
  {
   ENUM_TIMEFRAMES          tf;
   bool                     valid;
   datetime                 bar_time;
   ENUM_AQ_STRUCTURE_BIAS   bias;
   double                   last_swing_high;
   double                   last_swing_low;
   double                   prev_swing_high;
   double                   prev_swing_low;
   bool                     bull_bos;
   bool                     bear_bos;
   bool                     bull_choch;
   bool                     bear_choch;
   bool                     bull_liq_sweep;
   bool                     bear_liq_sweep;
   bool                     bull_fvg;
   bool                     bear_fvg;
   double                   bull_ob_low;
   double                   bull_ob_high;
   double                   bear_ob_low;
   double                   bear_ob_high;
   double                   nearest_support;
   double                   nearest_resistance;
  };

struct AQ_StructureSnapshot
  {
   bool                  valid;
   AQ_TimeframeStructure d1;
   AQ_TimeframeStructure h4;
   AQ_TimeframeStructure h1;
   AQ_TimeframeStructure m15;
   AQ_TimeframeStructure m5;
  };

struct AQ_FactorSnapshot
  {
   bool              valid;
   datetime          bar_time_m5;
   double            close_m5;
   double            ema20_m5;
   double            ema50_m5;
   double            ema200_m5;
   double            ema50_h1;
   double            ema200_h1;
   double            adx_m5;
   double            plus_di_m5;
   double            minus_di_m5;
   double            rsi_m5;
   double            roc_m5;
   double            atr_m5;
   double            atr_h1;
   double            bb_upper_m5;
   double            bb_mid_m5;
   double            bb_lower_m5;
   double            bb_width_m5;
   double            bb_width_avg_m5;
   double            tick_vol_m5;
   double            tick_vol_z_m5;
   double            vwap_m5;
   double            spread_points;
   double            spread_atr_ratio;
  };

struct AQ_RegimeSnapshot
  {
   bool              valid;
   ENUM_AQ_REGIME    regime;
   double            confidence;     // [0..1]
   string            rationale;
  };

struct AQ_SignalCandidate
  {
   bool              valid;
   ENUM_AQ_DIRECTION direction;
   ENUM_AQ_REGIME    regime;
   double            conviction;     // [0..1]
   double            entry_price;
   double            sl_price;
   double            tp1_price;
   double            tp2_price;
   double            rr_ratio;
   datetime          signal_bar_time;
   string            setup_id;       // Idempotency key
   string            rationale;
   ENUM_AQ_REASON    reject_reason;
  };

struct AQ_RiskApproval
  {
   bool              approved;
   double            volume;
   double            risk_pct_actual;
   double            risk_cash_actual;
   double            agg_open_risk_pct;
   ENUM_AQ_REASON    reason;
   string            detail;
  };

struct AQ_PersistedState
  {
   int               schema_version;
   ulong             account_login;
   string            symbol;
   ulong             magic;
   datetime          day_anchor;          // Server midnight
   double            day_start_equity;
   double            equity_hwm;          // High-water mark for total DD
   bool              daily_dd_locked;
   datetime          daily_dd_lock_time;  // Server time when daily DD lock triggered
   bool              total_dd_locked;
   datetime          total_dd_lock_time;  // Server time when total DD lock triggered
   string            lock_reason;         // DAILY_DD_STOP / TOTAL_DD_STOP / NONE
   datetime          last_entry_bar_time;
   string            last_setup_id;
   int               total_decisions;
   int               total_trades_sent;
   int               total_trades_rejected;
   datetime          updated_at;
  };

struct AQ_TradeExecResult
  {
   bool              success;
   bool              partial_fill;
   uint              retcode;
   ulong             order_ticket;
   ulong             deal_ticket;
   ulong             position_ticket;
   double            requested_volume;
   double            executed_volume;
   double            executed_price;
   string            comment;
  };

#endif // __AQ_TYPES_MQH__
//+------------------------------------------------------------------+
