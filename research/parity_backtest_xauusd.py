"""
AURUM QUANT AI v1.0.0 — 1-to-1 MQL5-Parity Backtester & Optimizer for XAUUSDm.
Mirrors AQ_MarketStructure.mqh, AQ_QuantFactors.mqh, AQ_RegimeDetector.mqh,
AQ_NexusEngine.mqh, AQ_RiskGuardian.mqh, and AQ_PositionManager.mqh exactly.
"""
import os
import json
import math
import numpy as np
import pandas as pd
import MetaTrader5 as mt5

SYMBOL = "XAUUSDm"
OUT_DIR = os.path.dirname(os.path.abspath(__file__))

def floor_vol(raw, vmin=0.01, vmax=200.0, vstep=0.01):
    capped = min(raw, vmax)
    if capped < vmin:
        return 0.0
    steps = math.floor((capped + 1e-9) / vstep)
    vol = round(steps * vstep, 8)
    return 0.0 if vol < vmin - 1e-9 else min(vol, vmax)

def mt5_ema(arr, n):
    # Matches iMA(..., MODE_EMA, PRICE_CLOSE)
    return pd.Series(arr).ewm(span=n, adjust=False).mean().to_numpy()

def mt5_sma(arr, n):
    return pd.Series(arr).rolling(n).mean().to_numpy()

def mt5_std_pop(arr, n):
    # MT5 iBands uses population std (ddof=0)
    return pd.Series(arr).rolling(n).std(ddof=0).to_numpy()

def mt5_atr(df, n=14):
    # Matches iATR (SMA/SMMA smoothing)
    h = df["high"].to_numpy(); l = df["low"].to_numpy(); c = df["close"].to_numpy()
    pc = np.roll(c, 1); pc[0] = c[0]
    tr = np.maximum(h - l, np.maximum(np.abs(h - pc), np.abs(l - pc)))
    return pd.Series(tr).ewm(alpha=1.0/n, adjust=False).mean().to_numpy()

def mt5_rsi(close, n=14):
    d = np.diff(close, prepend=close[0])
    gain = np.where(d > 0, d, 0.0)
    loss = np.where(d < 0, -d, 0.0)
    ag = pd.Series(gain).ewm(alpha=1.0/n, adjust=False).mean().to_numpy()
    al = pd.Series(loss).ewm(alpha=1.0/n, adjust=False).mean().to_numpy()
    out = np.full_like(close, 50.0, dtype=float)
    mask = al > 1e-12
    out[mask] = 100.0 - (100.0 / (1.0 + ag[mask] / al[mask]))
    out[(~mask) & (ag > 1e-12)] = 100.0
    return out

def mt5_adx(df, n=14):
    h = df["high"].to_numpy(); l = df["low"].to_numpy(); c = df["close"].to_numpy()
    ph = np.roll(h, 1); ph[0] = h[0]
    pl = np.roll(l, 1); pl[0] = l[0]
    pc = np.roll(c, 1); pc[0] = c[0]
    up = h - ph; dn = pl - l
    pdm = np.where((up > dn) & (up > 0), up, 0.0)
    ndm = np.where((dn > up) & (dn > 0), dn, 0.0)
    tr = np.maximum(h - l, np.maximum(np.abs(h - pc), np.abs(l - pc)))
    # MT5 iADX uses EMA(2/(n+1)) on PDI/NDI/DX
    alpha = 2.0 / (n + 1.0)
    atr_s = pd.Series(tr).ewm(alpha=alpha, adjust=False).mean().to_numpy()
    pdi = 100.0 * pd.Series(pdm).ewm(alpha=alpha, adjust=False).mean().to_numpy() / np.maximum(atr_s, 1e-12)
    ndi = 100.0 * pd.Series(ndm).ewm(alpha=alpha, adjust=False).mean().to_numpy() / np.maximum(atr_s, 1e-12)
    dx = 100.0 * np.abs(pdi - ndi) / np.maximum(pdi + ndi, 1e-12)
    adx = pd.Series(dx).ewm(alpha=alpha, adjust=False).mean().to_numpy()
    return adx, pdi, ndi

def compute_mql5_structure(df, lb=3):
    """Exact mirror of AQ_MarketStructure.mqh::AnalyzeTF using closed bars [1..99]."""
    h = df["high"].to_numpy()
    l = df["low"].to_numpy()
    c = df["close"].to_numpy()
    n = len(df)
    bias = np.zeros(n, dtype=np.int8)
    bull_bos = np.zeros(n, dtype=bool)
    bear_bos = np.zeros(n, dtype=bool)
    bull_choch = np.zeros(n, dtype=bool)
    bear_choch = np.zeros(n, dtype=bool)
    bull_sweep = np.zeros(n, dtype=bool)
    bear_sweep = np.zeros(n, dtype=bool)
    bull_fvg = np.zeros(n, dtype=bool)
    bear_fvg = np.zeros(n, dtype=bool)
    last_sh_arr = np.zeros(n, dtype=float)
    last_sl_arr = np.zeros(n, dtype=float)

    # Precompute exact MQL5 swing-high / swing-low flags once in O(n)
    is_sh = np.zeros(n, dtype=bool)
    is_sl = np.zeros(n, dtype=bool)
    for idx in range(lb, n - lb):
        hv = h[idx]
        ok_h = True
        lv = l[idx]
        ok_l = True
        for k in range(1, lb + 1):
            if h[idx + k] >= hv or h[idx - k] > hv:
                ok_h = False
            if l[idx + k] <= lv or l[idx - k] < lv:
                ok_l = False
            if not ok_h and not ok_l:
                break
        is_sh[idx] = ok_h
        is_sl[idx] = ok_l

    sh1 = sh2 = sl1 = sl2 = 0.0
    sh_found = sl_found = 0
    for i in range(2 * lb + 2, n):
        p = i - lb
        if is_sh[p]:
            sh2 = sh1; sh1 = h[p]; sh_found += 1
        if is_sl[p]:
            sl2 = sl1; sl1 = l[p]; sl_found += 1
        if i < 2 * lb + 20:
            continue

        last_sh_arr[i] = sh1
        last_sl_arr[i] = sl1
        hh = (sh_found >= 2 and sh1 > sh2)
        hl = (sl_found >= 2 and sl1 > sl2)
        lh = (sh_found >= 2 and sh1 < sh2)
        ll = (sl_found >= 2 and sl1 < sl2)
        c1 = c[i]; c2 = c[i - 1]
        b = 0
        if hh and hl: b = 1
        elif lh and ll: b = -1
        elif sh1 > 0 and c1 > sh1: b = 1
        elif sl1 > 0 and c1 < sl1: b = -1
        bias[i] = b

        if sh1 > 0 and c1 > sh1 and c2 <= sh1:
            if b == 1: bull_bos[i] = True
            else: bull_choch[i] = True
        if sl1 > 0 and c1 < sl1 and c2 >= sl1:
            if b == -1: bear_bos[i] = True
            else: bear_choch[i] = True

        if sl1 > 0:
            if (l[i] < sl1 and c[i] > sl1) or (l[i - 1] < sl1 and c[i - 1] > sl1 and c[i] > sl1):
                bull_sweep[i] = True
        if sh1 > 0:
            if (h[i] > sh1 and c[i] < sh1) or (h[i - 1] > sh1 and c[i - 1] < sh1 and c[i] < sh1):
                bear_sweep[i] = True

        min_gap = max(h[i - 1] - l[i - 1], 1e-9) * 0.15
        if l[i] > h[i - 2] and (l[i] - h[i - 2]) >= min_gap:
            bull_fvg[i] = True
        if h[i] < l[i - 2] and (l[i - 2] - h[i]) >= min_gap:
            bear_fvg[i] = True

    return bias, bull_bos, bear_bos, bull_choch, bear_choch, bull_sweep, bear_sweep, bull_fvg, bear_fvg, last_sh_arr, last_sl_arr

def compute_session_vwap(df):
    """Exact mirror of AQ_QuantFactors.mqh::ComputeSessionVWAP (resets each UTC/server day)."""
    tp = ((df["high"] + df["low"] + df["close"]) / 3.0).to_numpy()
    tv = df["tick_volume"].to_numpy(dtype=float)
    days = df["time"].dt.dayofyear.to_numpy()
    years = df["time"].dt.year.to_numpy()
    n = len(df)
    vwap = np.zeros(n, dtype=float)
    spv = 0.0; sv = 0.0
    for i in range(n):
        if i == 0 or days[i] != days[i - 1] or years[i] != years[i - 1]:
            spv = 0.0; sv = 0.0
        if tv[i] > 0:
            spv += tp[i] * tv[i]
            sv += tv[i]
        vwap[i] = spv / sv if sv > 0 else 0.0
    return vwap

def load_mt5_data():
    if not mt5.initialize():
        raise RuntimeError(f"MT5 init failed: {mt5.last_error()}")
    mt5.symbol_select(SYMBOL, True)
    si = mt5.symbol_info(SYMBOL)
    dfs = {}
    for name, tf, count in [
        ("M5", mt5.TIMEFRAME_M5, 50000),
        ("M15", mt5.TIMEFRAME_M15, 25000),
        ("H1", mt5.TIMEFRAME_H1, 10000),
        ("H4", mt5.TIMEFRAME_H4, 3500),
        ("D1", mt5.TIMEFRAME_D1, 1000),
    ]:
        rates = mt5.copy_rates_from_pos(SYMBOL, tf, 0, count)
        df = pd.DataFrame(rates)
        df["time"] = pd.to_datetime(df["time"], unit="s", utc=True)
        dfs[name] = df.iloc[:-1].reset_index(drop=True)
    mt5.shutdown()
    return si, dfs

def build_features(dfs, lb=3):
    m5 = dfs["M5"].copy()
    for name, sec, prefix in [("D1", 86400, "d1"), ("H4", 14400, "h4"), ("H1", 3600, "h1"), ("M15", 900, "m15")]:
        df = dfs[name].copy()
        b, bbos, sbos, bch, sch, bsw, ssw, bfvg, sfvg, lsh, lsl = compute_mql5_structure(df, lb=lb)
        df[f"{prefix}_bias"] = b
        df[f"{prefix}_bbos"] = bbos; df[f"{prefix}_sbos"] = sbos
        df[f"{prefix}_bch"] = bch;   df[f"{prefix}_sch"] = sch
        df[f"{prefix}_bsw"] = bsw;   df[f"{prefix}_ssw"] = ssw
        df[f"{prefix}_bfvg"] = bfvg; df[f"{prefix}_sfvg"] = sfvg
        cols = ["avail_time", f"{prefix}_bias", f"{prefix}_bbos", f"{prefix}_sbos", f"{prefix}_bch", f"{prefix}_sch", f"{prefix}_bsw", f"{prefix}_ssw", f"{prefix}_bfvg", f"{prefix}_sfvg"]
        if prefix == "h1":
            df["h1_ema50"] = mt5_ema(df["close"].to_numpy(), 50)
            df["h1_ema200"] = mt5_ema(df["close"].to_numpy(), 200)
            cols += ["h1_ema50", "h1_ema200"]
        df["avail_time"] = df["time"] + pd.to_timedelta(sec, unit="s")
        m5 = pd.merge_asof(m5.sort_values("time"), df[cols].sort_values("avail_time"),
                           left_on="time", right_on="avail_time", direction="backward")
        m5.drop(columns=["avail_time"], inplace=True)

    b, bbos, sbos, bch, sch, bsw, ssw, bfvg, sfvg, lsh, lsl = compute_mql5_structure(m5, lb=lb)
    m5["m5_bias"] = b
    m5["m5_bbos"] = bbos; m5["m5_sbos"] = sbos
    m5["m5_bch"] = bch;   m5["m5_sch"] = sch
    m5["m5_bsw"] = bsw;   m5["m5_ssw"] = ssw
    m5["m5_bfvg"] = bfvg; m5["m5_sfvg"] = sfvg
    m5["m5_lsh"] = lsh;   m5["m5_lsl"] = lsl

    cl = m5["close"].to_numpy()
    m5["ema20"] = mt5_ema(cl, 20)
    m5["ema50"] = mt5_ema(cl, 50)
    m5["ema200"] = mt5_ema(cl, 200)
    m5["atr"] = mt5_atr(m5, 14)
    m5["rsi"] = mt5_rsi(cl, 14)
    adx, pdi, ndi = mt5_adx(m5, 14)
    m5["adx"] = adx; m5["pdi"] = pdi; m5["ndi"] = ndi
    m5["roc"] = pd.Series(cl).pct_change(10).to_numpy() * 100.0

    sma = mt5_sma(cl, 20)
    sd = mt5_std_pop(cl, 20)
    m5["bb_u"] = sma + 2.0 * sd
    m5["bb_l"] = sma - 2.0 * sd
    m5["bb_w"] = (m5["bb_u"] - m5["bb_l"]) / np.maximum(sma, 1e-9)
    m5["bb_w_avg"] = pd.Series(m5["bb_w"]).rolling(20).mean().to_numpy()

    tv = m5["tick_volume"].to_numpy(dtype=float)
    m5["tv_z"] = (tv - pd.Series(tv).rolling(29).mean().shift(1).to_numpy()) / np.maximum(pd.Series(tv).rolling(29).std(ddof=0).shift(1).to_numpy(), 1e-9)
    m5["vwap"] = compute_session_vwap(m5)
    m5["hour"] = m5["time"].dt.hour
    m5["dow"] = m5["time"].dt.dayofweek
    m5["in_rollover"] = (m5["hour"] >= 23) | (m5["hour"] < 1)
    m5["friday_late"] = (m5["dow"] == 4) & (m5["hour"] >= 21)

    for col in m5.columns:
        if col.endswith("_bias"):
            m5[col] = m5[col].fillna(0).astype(np.int8)
        elif col.endswith(("_bbos","_sbos","_bch","_sch","_bsw","_ssw","_bfvg","_sfvg")):
            m5[col] = m5[col].fillna(False).astype(bool)

    # Exact AQ_RegimeDetector::Classify
    sw_b = (m5["m5_bsw"] | m5["m15_bsw"]) & (m5["rsi"] < 42.0)
    sw_s = (m5["m5_ssw"] | m5["m15_ssw"]) & (m5["rsi"] > 58.0)
    bb_exp = (m5["bb_w_avg"] > 1e-9) & (m5["bb_w"] > m5["bb_w_avg"] * 1.25)
    out_bb = (m5["close"] > m5["bb_u"]) | (m5["close"] < m5["bb_l"])
    is_vb = bb_exp & out_bb & (m5["tv_z"] > 0.8) & (m5["adx"] >= 20.0)
    bull_st = (m5["ema20"] > m5["ema50"]) & (m5["ema50"] > m5["ema200"])
    bear_st = (m5["ema20"] < m5["ema50"]) & (m5["ema50"] < m5["ema200"])
    is_tr = (m5["adx"] >= 22.0) & (bull_st | bear_st)
    bb_norm = (m5["bb_w_avg"] <= 1e-9) | (m5["bb_w"] <= m5["bb_w_avg"] * 1.15)
    is_rg = (m5["adx"] < 19.0) & bb_norm

    reg = np.zeros(len(m5), dtype=np.int8)
    reg = np.where(is_rg, 4, reg)
    reg = np.where(is_tr, 1, reg)
    reg = np.where(is_vb, 2, reg)
    reg = np.where(sw_b | sw_s, 3, reg)
    m5["regime"] = reg

    # Exact AQ_NexusEngine scoring components
    def se(prefix):
        s = (
            m5[f"{prefix}_bbos"].astype(float)*0.35 - m5[f"{prefix}_sbos"].astype(float)*0.35 +
            m5[f"{prefix}_bch"].astype(float)*0.25  - m5[f"{prefix}_sch"].astype(float)*0.25 +
            m5[f"{prefix}_bfvg"].astype(float)*0.20 - m5[f"{prefix}_sfvg"].astype(float)*0.20 +
            m5[f"{prefix}_bsw"].astype(float)*0.30  - m5[f"{prefix}_ssw"].astype(float)*0.30
        )
        return np.clip(s.to_numpy(), -1.0, 1.0)

    m5["mtf"] = (0.25*m5["d1_bias"] + 0.25*m5["h4_bias"] + 0.22*m5["h1_bias"] + 0.16*m5["m15_bias"] + 0.12*m5["m5_bias"]).to_numpy()
    htf = (m5["d1_bias"] + m5["h4_bias"]).to_numpy()
    m5["conflict"] = np.where(((htf >= 2) & (m5["m5_bias"] == -1)) | ((htf <= -2) & (m5["m5_bias"] == 1)), 0.25, 0.0)
    m5["struct_s"] = 0.55 * se("m5") + 0.45 * se("m15")
    q = (
        np.where(m5["ema20"] > m5["ema50"], 0.25, np.where(m5["ema20"] < m5["ema50"], -0.25, 0.0)) +
        np.where(m5["h1_ema50"] > m5["h1_ema200"], 0.25, np.where(m5["h1_ema50"] < m5["h1_ema200"], -0.25, 0.0)) +
        np.where(m5["pdi"] > m5["ndi"], 0.15, np.where(m5["ndi"] > m5["pdi"], -0.15, 0.0)) +
        np.where(m5["roc"] > 0.02, 0.15, np.where(m5["roc"] < -0.02, -0.15, 0.0)) +
        np.where((m5["vwap"] > 0) & (m5["close"] > m5["vwap"]), 0.20, np.where((m5["vwap"] > 0) & (m5["close"] < m5["vwap"]), -0.20, 0.0))
    )
    m5["quant"] = np.clip(q, -1.0, 1.0)
    return m5.iloc[300:].reset_index(drop=True)

def backtest_parity(df, start_idx, end_idx, cfg, initial_cap=2000.0, spread_price=0.20, comm_per_lot=0.0):
    op = df["open"].to_numpy(); hi = df["high"].to_numpy(); lo = df["low"].to_numpy(); cl = df["close"].to_numpy()
    tm = df["time"].to_numpy()
    at = df["atr"].to_numpy(); reg = df["regime"].to_numpy()
    mtf = df["mtf"].to_numpy(); cnf = df["conflict"].to_numpy()
    qnt = df["quant"].to_numpy(); sts = df["struct_s"].to_numpy()
    h1b = df["h1_bias"].to_numpy(); h4b = df["h4_bias"].to_numpy()
    h1e50 = df["h1_ema50"].to_numpy(); h1e200 = df["h1_ema200"].to_numpy()
    rsi_a = df["rsi"].to_numpy(); bb_u = df["bb_u"].to_numpy(); bb_l = df["bb_l"].to_numpy()
    ema20 = df["ema20"].to_numpy(); roll = df["in_rollover"].to_numpy()
    vwap = df["vwap"].to_numpy()

    risk_pct = min(cfg["risk_pct"], 0.50)
    max_pos = cfg["max_positions"]
    allowed = cfg["allowed_regs"]
    mc = cfg["min_conviction"]
    sl_atr = cfg.get("sl_atr_mult", 1.4)
    be_r = cfg["be_trigger_r"]
    tr_r = cfg["trail_activate_r"]
    tr_atr = cfg["trail_atr_mult"]
    tp1_r = cfg["tp1_r"]
    tp2_r = cfg["tp2_r"]
    cooldown = cfg["cooldown"]
    pb_cap = cfg.get("max_ema20_atr_dist", 1.80)
    req_h1 = cfg.get("require_h1_ema_align", False)
    req_vwap = cfg.get("require_vwap_align", False)
    max_agg_risk = cfg.get("max_agg_risk_pct", 0.75)

    eq = initial_cap; hwm = initial_cap
    max_dd_u = 0.0; max_dd_p = 0.0
    day_start = initial_cap; cur_day = None
    d_lock = False; t_lock = False
    last_entry_i = -9999
    open_pos = [] # list of dicts
    closed = []
    half_sp = spread_price * 0.5

    for i in range(start_idx, end_idx):
        bar_day = pd.Timestamp(tm[i]).date()
        if cur_day is None or bar_day > cur_day:
            cur_day = bar_day; day_start = eq; d_lock = False

        # Manage open positions on bar i
        still_open = []
        for p in open_pos:
            d = p["dir"]
            bh = hi[i] - (half_sp if d == 1 else -half_sp)
            bl = lo[i] - (half_sp if d == 1 else -half_sp)
            bc = cl[i] - (half_sp if d == 1 else -half_sp)
            closed_now = False

            if (d == 1 and bl <= p["sl"]) or (d == -1 and bh >= p["sl"]):
                pnl = p["rem_vol"] * (p["sl"] - p["entry"]) * d * 100.0 - comm_per_lot * p["orig_vol"]
                p["realized"] += pnl
                eq += pnl
                closed.append({"time": p["open_time"], "dir": "BUY" if d==1 else "SELL", "vol": p["orig_vol"], "pnl": p["realized"], "reg": p["reg"]})
                closed_now = True
            else:
                if not p["pd"] and ((d == 1 and bh >= p["tp1"]) or (d == -1 and bl <= p["tp1"])):
                    cv = floor_vol(p["rem_vol"] * 0.5)
                    if cv >= 0.01 and (p["rem_vol"] - cv) >= 0.01:
                        pnl = cv * (p["tp1"] - p["entry"]) * d * 100.0
                        p["realized"] += pnl; eq += pnl
                        p["rem_vol"] = round(p["rem_vol"] - cv, 2)
                    p["pd"] = True

                if (d == 1 and bh >= p["tp2"]) or (d == -1 and bl <= p["tp2"]):
                    pnl = p["rem_vol"] * (p["tp2"] - p["entry"]) * d * 100.0 - comm_per_lot * p["orig_vol"]
                    p["realized"] += pnl; eq += pnl
                    closed.append({"time": p["open_time"], "dir": "BUY" if d==1 else "SELL", "vol": p["orig_vol"], "pnl": p["realized"], "reg": p["reg"]})
                    closed_now = True
                else:
                    fav_r = (bc - p["entry"]) * d / p["one_r"]
                    if fav_r >= be_r:
                        be_sl = p["entry"] + d * 0.02
                        if (d == 1 and be_sl > p["sl"]) or (d == -1 and be_sl < p["sl"]):
                            p["sl"] = be_sl
                    if fav_r >= tr_r:
                        tr_sl = bc - d * (at[i] * tr_atr)
                        if (d == 1 and tr_sl > p["sl"]) or (d == -1 and tr_sl < p["sl"]):
                            p["sl"] = tr_sl

            if not closed_now:
                still_open.append(p)
        open_pos = still_open

        if eq > hwm: hwm = eq
        dd_u = hwm - eq; dd_p = dd_u / max(hwm, 1e-9) * 100.0
        if dd_u > max_dd_u: max_dd_u = dd_u
        if dd_p > max_dd_p: max_dd_p = dd_p

        if (day_start - eq) / max(day_start, 1e-9) * 100.0 >= 2.0: d_lock = True
        if dd_p >= 6.0: t_lock = True
        if d_lock or t_lock or len(open_pos) >= max_pos: continue
        if i >= end_idx - 1 or roll[i] or (i - last_entry_i < cooldown) or at[i] <= 0.1: continue
        if spread_price / at[i] > 0.25: continue
        r_code = int(reg[i])
        if r_code == 0 or r_code not in allowed: continue

        d = 0; conv = 0.0
        if r_code == 1:
            comb = 0.42*mtf[i] + 0.28*qnt[i] + 0.30*sts[i]
            comb = (comb - cnf[i]) if comb > 0 else (comb + cnf[i])
            if comb >= mc and h1b[i] != -1 and rsi_a[i] < 72.0:
                d = 1; conv = comb
            elif comb <= -mc and h1b[i] != 1 and rsi_a[i] > 28.0:
                d = -1; conv = -comb
        elif r_code == 2:
            comb = 0.35*qnt[i] + 0.35*sts[i] + 0.30*mtf[i]
            if cl[i] > bb_u[i] and comb >= mc: d = 1; conv = comb
            elif cl[i] < bb_l[i] and comb <= -mc: d = -1; conv = -comb
        if d == 0 or conv < mc: continue

        if req_h1:
            if d == 1 and not (h1e50[i] > h1e200[i] and cl[i] > ema20[i]): continue
            if d == -1 and not (h1e50[i] < h1e200[i] and cl[i] < ema20[i]): continue
        if req_vwap and vwap[i] > 0:
            if d == 1 and cl[i] <= vwap[i]: continue
            if d == -1 and cl[i] >= vwap[i]: continue
        if pb_cap > 0 and abs(cl[i] - ema20[i]) / at[i] > pb_cap: continue

        entry = op[i + 1] + (half_sp if d == 1 else -half_sp)
        one_r = max(at[i] * sl_atr, spread_price * 3.0)
        one_lot_loss = (one_r + 0.02) * 100.0 + comm_per_lot
        vol = floor_vol((eq * risk_pct / 100.0) / one_lot_loss)
        if vol <= 0.0: continue
        act_risk = vol * one_lot_loss / eq * 100.0
        open_risk = sum(p["risk_pct"] for p in open_pos)
        if open_risk + act_risk > max_agg_risk + 0.001: continue

        open_pos.append({
            "dir": d, "entry": entry, "sl": entry - d * one_r,
            "tp1": entry + d * one_r * tp1_r, "tp2": entry + d * one_r * tp2_r,
            "one_r": one_r, "orig_vol": vol, "rem_vol": vol,
            "pd": False, "realized": 0.0, "risk_pct": act_risk,
            "open_time": str(pd.Timestamp(tm[i + 1])), "reg": r_code
        })
        last_entry_i = i

    arr = np.array([t["pnl"] for t in closed]) if closed else np.array([0.0])
    wins = arr[arr > 0]; losses = arr[arr < 0]
    gp = float(wins.sum()) if len(wins) else 0.0
    gl = float(abs(losses.sum())) if len(losses) else 0.0
    net = round(eq - initial_cap, 2)
    pf = round(gp / gl, 3) if gl > 1e-9 else 0.0
    return {
        "n": len(closed), "longs": sum(1 for t in closed if t["dir"]=="BUY"),
        "shorts": sum(1 for t in closed if t["dir"]=="SELL"),
        "net": net, "gp": round(gp, 2), "gl": round(-gl, 2),
        "pf": pf, "wr": round(float((arr > 0).mean()*100.0), 1) if closed else 0.0,
        "dd_usd": round(max_dd_u, 2), "dd_pct": round(max_dd_p, 2),
        "t_lock": t_lock, "first5": closed[:5]
    }

def main():
    si, dfs = load_mt5_data()
    df = build_features(dfs, lb=3)
    cutoff = pd.Timestamp("2026-09-11 00:00:00", tz="UTC")
    i3m = int(df[df["time"] >= cutoff].index[0])
    n = len(df)
    sp = 0.26 # Match actual MT5 Exness-MT5Trial6 avg spread (~260 pts seen on screenshot!)

    # 1. Verify exact parity against user's ReportTester-414610690.html
    rep_cfg = {
        "risk_pct": 0.45, "max_positions": 2, "allowed_regs": {1, 2},
        "min_conviction": 0.66, "sl_atr_mult": 1.4, "be_trigger_r": 1.10,
        "trail_activate_r": 1.50, "trail_atr_mult": 1.20, "tp1_r": 1.50, "tp2_r": 2.80,
        "cooldown": 3, "max_ema20_atr_dist": 1.80, "require_h1_ema_align": False, "max_agg_risk_pct": 0.75
    }
    p3m = backtest_parity(df, i3m, n, rep_cfg, 2000.0, sp)
    print("=== PARITY CHECK vs MT5 ReportTester (74 trades, 0L/74S, Net -$11.02, PF 0.96, DD 6.05%) ===")
    print(json.dumps(p3m, indent=2))

    # 2. Compact parity optimization (3M + 5M holdout) — max_positions=1, NO correlated stacking!
    print("\n=== SEARCHING MQL5-PARITY CONFIGS (PF >= 1.50 on 3M AND >1.0 on 5M Holdout) ===")
    found = []
    for regs_name, regs in [("TREND", {1}), ("TREND+VB", {1, 2})]:
        for max_pos in [1]:
            for req_h1 in [False, True]:
                for req_vwap in [False]:
                    for pb in [1.4, 1.8]:
                        for mc in [0.58, 0.64, 0.70]:
                            for sl_m in [1.4, 1.8, 2.2]:
                                for be_r, tr_r, tr_a in [(0.9, 1.3, 1.1), (1.2, 1.6, 1.3), (1.5, 2.0, 1.6)]:
                                    for cd in [3]:
                                        cfg = {
                                            "risk_pct": 0.45, "max_positions": max_pos, "allowed_regs": regs,
                                            "min_conviction": mc, "sl_atr_mult": sl_m, "be_trigger_r": be_r,
                                            "trail_activate_r": tr_r, "trail_atr_mult": tr_a, "tp1_r": 1.50, "tp2_r": 2.80,
                                            "cooldown": cd, "max_ema20_atr_dist": pb,
                                            "require_h1_ema_align": req_h1, "require_vwap_align": req_vwap,
                                            "max_agg_risk_pct": 0.75
                                        }
                                        r3 = backtest_parity(df, i3m, n, cfg, 2000.0, sp)
                                        if r3["n"] >= 18 and r3["pf"] >= 1.50 and not r3["t_lock"]:
                                            r5 = backtest_parity(df, 0, i3m, cfg, 2000.0, sp)
                                            if r5["pf"] >= 1.10:
                                                found.append({
                                                    "cfg": {k: (list(v) if isinstance(v, set) else v) for k, v in cfg.items()},
                                                    "m3": {k: v for k, v in r3.items() if k != "first5"},
                                                    "m5": {k: v for k, v in r5.items() if k != "first5"},
                                                })
    found.sort(key=lambda x: (x["m3"]["pf"] >= 1.6 and x["m5"]["pf"] >= 1.3, x["m3"]["net"] + x["m5"]["net"]), reverse=True)
    print(f"Found {len(found)} MQL5-parity candidates passing 3M PF>=1.50 & 5M PF>=1.10:")
    for item in found[:8]:
        print(json.dumps(item))

    with open(os.path.join(OUT_DIR, "parity_opt_results.json"), "w") as f:
        json.dump({"parity_check": p3m, "top": found[:10]}, f, indent=2)

if __name__ == "__main__":
    main()
