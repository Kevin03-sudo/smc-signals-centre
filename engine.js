(function () {
// SMC signal engine: Kevin's trading plan written as exact, testable rules.
// The same rules are implemented in ../tradingview/SMC_Signals_Centre.pine.
//
// Candles: {t: ms UTC (bar open), o, h, l, c}


const DEF = {
  htfPivot: 3,        // swing length on Daily / 4H (bars each side)
  swingPivot: 5,      // external liquidity swings on the entry timeframe
  minorPivot: 2,      // internal swings used for BOS on the entry timeframe
  sweepInducement: true, // also count sweeps of minor (internal) swings = inducement
  sweepToBosBars: 24, // BOS must come within N bars of the sweep
  orderValidBars: 16, // limit order lives N bars after BOS
  entryMode: 'OB',    // 'OB' = 50% of order block, 'FVG' = 50% of FVG (falls back to OB)
  minRR: 2,
  tpMode: 'nextLiquidity2R', // first unswept liquidity that pays >= minRR
  slBufferAtr: 0.2,
  minStopAtr: 1.0,    // stop at least 1x ATR from entry (no razor-thin stops)
  partialR: 2,        // 0 = no partial; else close part at this R and move SL to entry (Pine default: 2)
  partialPct: 0.5,
  exitOnOpposingBos: true,
  requireDiscount: false, // longs only below 50% of 4H range (shorts above)
  sessions: [[7, 11], [12, 16]], // UTC hours [from, to) London + NY kill zones
  maxTradesDay: 5,
  maxConsecLossesDay: 3,
  maxDailyLossR: 3,   // 3% at 1% risk
  maxWeeklyLossR: 5,  // 5% at 1% risk
  stopAfterWin: false,
  spread: 0,          // price units, paid once per trade
  closeFriday: true,  // flat before the weekend (Fri 20:00 UTC)
};

function resample(c, ms, offset = 0) {
  const out = [];
  let cur = null;
  for (const b of c) {
    const k = Math.floor((b.t - offset) / ms) * ms + offset;
    if (!cur || cur.t !== k) { if (cur) out.push(cur); cur = { t: k, o: b.o, h: b.h, l: b.l, c: b.c, end: k + ms }; }
    else { cur.h = Math.max(cur.h, b.h); cur.l = Math.min(cur.l, b.l); cur.c = b.c; }
  }
  if (cur) out.push(cur);
  return out;
}

// pivot at i confirmed at i+n (no look-ahead: only usable from bar i+n on)
function pivots(c, n) {
  const ph = [], pl = [];
  for (let i = n; i < c.length - n; i++) {
    let hi = true, lo = true;
    for (let j = i - n; j <= i + n; j++) {
      if (j === i) continue;
      if (c[j].h >= c[i].h) hi = false;
      if (c[j].l <= c[i].l) lo = false;
    }
    if (hi) ph.push({ i, p: c[i].h, conf: i + n });
    if (lo) pl.push({ i, p: c[i].l, conf: i + n });
  }
  return { ph, pl };
}

// Structure on a higher timeframe: +1 after a close above the last swing high
// (HH/HL trend), -1 after a close below the last swing low. Also tracks the
// dealing range (last swing low .. last swing high) for premium/discount.
function htfStructure(c, n) {
  const { ph, pl } = pivots(c, n);
  const res = new Array(c.length);
  let trend = 0, hi = null, lo = null, a = 0, b = 0;
  for (let i = 0; i < c.length; i++) {
    while (a < ph.length && ph[a].conf <= i) hi = ph[a++].p;
    while (b < pl.length && pl[b].conf <= i) lo = pl[b++].p;
    if (hi !== null && c[i].c > hi) trend = 1;
    if (lo !== null && c[i].c < lo) trend = -1;
    res[i] = { trend, hi, lo, end: c[i].end };
  }
  return res;
}

// value of the last HTF bar that had CLOSED by time t
function htfAt(htf, t) {
  let lo = 0, hi = htf.length - 1, ans = null;
  while (lo <= hi) { const m = (lo + hi) >> 1; if (htf[m].end <= t) { ans = htf[m]; lo = m + 1; } else hi = m - 1; }
  return ans;
}

function atr(c, n = 14) {
  const out = new Array(c.length).fill(null);
  let s = 0;
  for (let i = 1; i < c.length; i++) {
    const tr = Math.max(c[i].h - c[i].l, Math.abs(c[i].h - c[i - 1].c), Math.abs(c[i].l - c[i - 1].c));
    s = i <= n ? s + tr : s - s / n + tr;
    if (i >= n) out[i] = i === n ? s / n : s / n;
  }
  return out;
}

const inSessionUTC = (t, sessions) => { const d = new Date(t), h = d.getUTCHours(), w = d.getUTCDay(); return w >= 1 && w <= 5 && sessions.some(([a, b]) => h >= a && h < b); };
const dayKey = t => Math.floor(t / 864e5);
const weekKey = t => Math.floor((t / 864e5 + 3) / 7); // weeks start Monday

function run(entry, opt = {}, htfBase = entry) {
  const o = { ...DEF, ...opt };
  const H4 = htfStructure(resample(htfBase, 4 * 36e5), o.htfPivot);
  const D1 = htfStructure(resample(htfBase, 864e5), o.htfPivot);
  const sw = pivots(entry, o.swingPivot), mi = pivots(entry, o.minorPivot);
  const A = atr(entry);
  const inSession = o.sessionFn || inSessionUTC;
  const trades = [], signals = [];
  let ctx = null;
  const F = { sweeps: 0, bos: 0, biasOk: 0, free: 0, session: 0, notBlocked: 0, retrace: 0, discount: 0, target: 0, filled: 0 };

  let swH = [], swL = [], inH = [], inL = [], minH = null, minL = null, ia = 0, ib = 0, ic = 0, id = 0;
  // pending sweep per side
  let bullSweep = null, bearSweep = null, order = null, pos = null;
  let day = -1, week = -1, dayTrades = 0, dayLossStreak = 0, dayR = 0, weekR = 0, dayWin = false;

  const blocked = () => dayTrades >= o.maxTradesDay || dayLossStreak >= o.maxConsecLossesDay ||
    dayR <= -o.maxDailyLossR || weekR <= -o.maxWeeklyLossR || (o.stopAfterWin && dayWin);

  const closePos = (i, price, why) => {
    const dir = pos.dir, risk = pos.risk;
    let r = dir * (price - pos.entry) / risk * pos.size + pos.banked;
    r -= o.spread / risk;
    trades.push({ ...pos, sig: undefined, exitT: entry[i].t, exit: price, why, r });
    Object.assign(pos.sig, { status: 'closed', result: why, r, exit: price, exitT: entry[i].t });
    dayR += r; weekR += r;
    if (r < 0) dayLossStreak++; else { dayLossStreak = 0; if (r > 0) dayWin = true; }
    pos = null;
  };

  for (let i = 0; i < entry.length; i++) {
    const b = entry[i];
    const dk = dayKey(b.t), wk = weekKey(b.t);
    if (dk !== day) { day = dk; dayTrades = 0; dayLossStreak = 0; dayR = 0; dayWin = false; }
    if (wk !== week) { week = wk; weekR = 0; }

    // newly confirmed swings
    while (ia < sw.ph.length && sw.ph[ia].conf <= i) swH.push({ ...sw.ph[ia++], swept: false });
    while (ib < sw.pl.length && sw.pl[ib].conf <= i) swL.push({ ...sw.pl[ib++], swept: false });
    while (ic < mi.ph.length && mi.ph[ic].conf <= i) { minH = mi.ph[ic++]; inH.push({ ...minH, swept: false }); }
    while (id < mi.pl.length && mi.pl[id].conf <= i) { minL = mi.pl[id++]; inL.push({ ...minL, swept: false }); }
    if (inH.length > 30) inH = inH.slice(-30);
    if (inL.length > 30) inL = inL.slice(-30);
    if (swH.length > 60) swH = swH.slice(-60);
    if (swL.length > 60) swL = swL.slice(-60);

    // ---- manage open position
    if (pos) {
      const d = pos.dir;
      const hitSL = d > 0 ? b.l <= pos.sl : b.h >= pos.sl;
      const hitTP = d > 0 ? b.h >= pos.tp : b.l <= pos.tp;
      if (hitSL) closePos(i, pos.sl, pos.sl === pos.entry ? 'BE' : 'SL');
      else if (hitTP) closePos(i, pos.tp, 'TP');
      else {
        if (o.partialR > 0 && !pos.partDone) {
          const lvl = pos.entry + d * pos.risk * o.partialR;
          if (d > 0 ? b.h >= lvl : b.l <= lvl) { pos.banked += o.partialPct * o.partialR; pos.size -= o.partialPct; pos.sl = pos.entry; pos.partDone = true; }
        }
        // opposing BOS on the entry timeframe (structure formed after entry)
        if (pos && o.exitOnOpposingBos) {
          if (d > 0 && minL && minL.i > pos.fillI && b.c < minL.p) closePos(i, b.c, 'oppBOS');
          else if (d < 0 && minH && minH.i > pos.fillI && b.c > minH.p) closePos(i, b.c, 'oppBOS');
        }
        if (pos && o.closeFriday) { const dt = new Date(b.t); if (dt.getUTCDay() === 5 && dt.getUTCHours() >= 20) closePos(i, b.c, 'weekend'); }
      }
    }

    // ---- pending limit order
    if (order && !pos) {
      const d = order.dir;
      if (i - order.bosI > o.orderValidBars) { order.status = 'expired'; order = null; }
      else if (d > 0 ? b.h >= order.tp : b.l <= order.tp) { order.status = 'ranAway'; order = null; } // ran away to target
      else if (d > 0 ? b.l <= order.entry : b.h >= order.entry) {
        if (blocked() || !inSession(b.t, o.sessions)) { order.status = 'cancelled'; order = null; }
        else {
          order.status = 'filled'; order.fillT = b.t;
          pos = { ...order, sig: order, fillI: i, fillT: b.t, size: 1, banked: 0, partDone: false };
          order = null; dayTrades++; F.filled++;
          // same-bar stop: assume the worst
          if (d > 0 ? b.l <= pos.sl : b.h >= pos.sl) closePos(i, pos.sl, 'SL');
        }
      }
    }

    // ---- liquidity sweeps (wick through an unswept swing, close back inside)
    const sweepScan = (list, kind) => {
      for (const s of list) {
        if (!s.swept && b.l < s.p && list.isLow) { s.swept = true; if (b.c > s.p && s.i < i - 1) F.sweeps++, bullSweep = { i, low: b.l, lowI: i, bos: minH && minH.i < i ? minH.p : null, level: s.p, kind }; }
        if (!s.swept && b.h > s.p && !list.isLow) { s.swept = true; if (b.c < s.p && s.i < i - 1) F.sweeps++, bearSweep = { i, high: b.h, highI: i, bos: minL && minL.i < i ? minL.p : null, level: s.p, kind }; }
      }
    };
    swL.isLow = true; inL.isLow = true; swH.isLow = false; inH.isLow = false;
    if (o.sweepInducement) { sweepScan(inL, 'Inducement'); sweepScan(inH, 'Inducement'); }
    sweepScan(swL, 'Liquidity'); sweepScan(swH, 'Liquidity');
    if (bullSweep && b.l < bullSweep.low) { bullSweep.low = b.l; bullSweep.lowI = i; }
    if (bearSweep && b.h > bearSweep.high) { bearSweep.high = b.h; bearSweep.highI = i; }
    if (bullSweep && i - bullSweep.i > o.sweepToBosBars) bullSweep = null;
    if (bearSweep && i - bearSweep.i > o.sweepToBosBars) bearSweep = null;

    // ---- BOS after sweep -> build the setup
    const d4 = htfAt(H4, b.t), dd = htfAt(D1, b.t);
    if (!d4 || !dd || A[i] === null) continue;
    const bias = d4.trend === dd.trend ? d4.trend : 0;
    ctx = { t: b.t, price: b.c, d: dd.trend, h4: d4.trend, bias, hi4: d4.hi, lo4: d4.lo, atr: A[i], bullSweep: bullSweep && { ...bullSweep }, bearSweep: bearSweep && { ...bearSweep } };

    for (const dir of [1, -1]) {
      const sp = dir > 0 ? bullSweep : bearSweep;
      if (!sp || sp.bos === null) continue;
      if (!(dir > 0 ? b.c > sp.bos : b.c < sp.bos)) continue;
      if (dir > 0) bullSweep = null; else bearSweep = null;
      F.bos++;
      if (!o._nobias && bias !== dir) continue;       // must align with D + 4H
      F.biasOk++;
      if (pos || order) continue;
      F.free++;
      if (!inSession(b.t, o.sessions)) continue;      // no illiquid-session setups
      F.session++;
      if (blocked()) continue;
      F.notBlocked++;

      const k = dir > 0 ? sp.lowI : sp.highI;
      const ext = dir > 0 ? sp.low : sp.high;
      // order block: last opposite candle at/just before the extreme
      let ob = null;
      for (let j = k; j >= Math.max(0, k - 5); j--) { const cj = entry[j]; if (dir > 0 ? cj.c < cj.o : cj.c > cj.o) { ob = cj; break; } }
      if (!ob) ob = entry[k];
      // FVG inside the displacement leg
      let fvg = null;
      for (let j = k + 1; j < i; j++) {
        if (dir > 0 && entry[j + 1] && entry[j + 1].l > entry[j - 1].h) { fvg = { top: entry[j + 1].l, bot: entry[j - 1].h }; break; }
        if (dir < 0 && entry[j + 1] && entry[j + 1].h < entry[j - 1].l) { fvg = { top: entry[j - 1].l, bot: entry[j + 1].h }; break; }
      }
      let zone = { top: ob.h, bot: ob.l }, src = 'OB';
      if (o.entryMode === 'FVG' && fvg) { zone = fvg; src = 'FVG'; }
      const ent = (zone.top + zone.bot) / 2;
      let sl = ext - dir * o.slBufferAtr * A[i];
      if (dir * (ent - sl) < o.minStopAtr * A[i]) sl = ent - dir * o.minStopAtr * A[i];
      const risk = dir * (ent - sl);
      if (!(risk > 0)) continue;
      if (dir > 0 ? ent >= b.c : ent <= b.c) continue; // must be a retrace
      F.retrace++;

      if (o.requireDiscount && d4.hi !== null && d4.lo !== null) {
        const mid = (d4.hi + d4.lo) / 2;
        if (dir > 0 ? ent > mid : ent < mid) continue;
      }
      F.discount++;
      // target: unswept liquidity beyond the BOS, nearest one paying >= minRR
      const pool = (dir > 0 ? swH : swL).filter(s => !s.swept && (dir > 0 ? s.p > b.c : s.p < b.c)).map(s => s.p);
      if (d4.hi !== null && dir > 0 && d4.hi > b.c) pool.push(d4.hi);
      if (d4.lo !== null && dir < 0 && d4.lo < b.c) pool.push(d4.lo);
      pool.sort((x, y) => dir * (x - y));
      let tp = null;
      for (const p of pool) {
        const rr = dir * (p - ent) / risk;
        if (o.tpMode === 'strict') { if (rr >= o.minRR) tp = p; break; }
        if (rr >= o.minRR) { tp = p; break; }
      }
      if (tp === null) continue;
      F.target++;
      const rr = dir * (tp - ent) / risk;
      const sess = new Date(b.t).getUTCHours() < 12 ? 'London' : 'New York';
      order = { dir, entry: ent, sl, tp, risk, rr, bosI: i, bosT: b.t, src, status: 'pending', validUntil: b.t + (o.orderValidBars + 1) * (b.t - entry[i - 1].t), zoneTop: zone.top, zoneBot: zone.bot, sweepT: entry[k].t, ext, hasFvg: !!fvg, session: sess,
        sweepKind: sp.kind, tag: `${sp.kind} sweep + BOS + ${src} 50%${fvg ? ' + FVG' : ''}` };
      signals.push(order);
    }
  }
  return { trades, signals, funnel: F, ctx };
}

function stats(trades) {
  const n = trades.length;
  if (!n) return { n: 0 };
  const wins = trades.filter(t => t.r > 0), losses = trades.filter(t => t.r <= 0);
  const net = trades.reduce((s, t) => s + t.r, 0);
  const gw = wins.reduce((s, t) => s + t.r, 0), gl = -losses.reduce((s, t) => s + t.r, 0);
  let peak = 0, eq = 0, dd = 0, streak = 0, maxStreak = 0;
  for (const t of trades) { eq += t.r; peak = Math.max(peak, eq); dd = Math.max(dd, peak - eq); streak = t.r <= 0 ? streak + 1 : 0; maxStreak = Math.max(maxStreak, streak); }
  return { n, winRate: wins.length / n, netR: net, avgR: net / n, pf: gl ? gw / gl : Infinity, maxDDR: dd, maxLossStreak: maxStreak };
}

const SMC = { DEF, run, stats, resample, pivots, htfStructure };
if (typeof module !== 'undefined' && module.exports) module.exports = SMC; else self.SMC = SMC;
})();
