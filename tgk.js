(function (root) {
// TGK (The Golden Knowledge) strategy as code. Rules: research/tgk/TGK_RULES.md (codes like [M3] refer to it).
// Runs on 1H candles {t,o,h,l,c}; H4 and Daily are built from them. No look-ahead: a swing is used only
// once confirmed, a POI only from the close of the candle that completes it, a 4H/Daily candle only once closed.
const E = typeof module !== 'undefined' && module.exports ? require('./engine') : root.SMC;

// Measurement choices. The videos give no numbers for these (TGK_RULES.md section 9).
// They are NOT TGK rules; research/tgk_test.js checks how sensitive results are to them.
const TGKDEF = {
  h1Piv: 3,            // H1 swing = high/low with 3 lower highs / higher lows each side
  poiPiv: 2,           // "around the exact turn": shadow/hidden/liquidity-grab candles sit on a 2-bar swing
  wickRatio: 1.5,      // "short" vs "taller/long" wick: one is at least 1.5x the other
  lgWickX: 2.5,        // "longer than usual": wick >= 2.5x the average wick of the last 20 candles
  robMin: 3, robMax: 8, robAtr: 1.0, // range order block: 3-8 candles inside 1 ATR ("packed tightly")
  moveAtr: 0.5,        // "price moves in the intended direction": close 0.5 ATR beyond the block within 3 candles
  brkRun: 2,           // breaker: run of at least 2 selling candles
  obBigAtr: 1.5, obSeries: 3, // order block: next candle body >= 1.5 ATR ("big"), or 3 buy candles in a row ("series")
  nsAtr: 8, nsBars: 16, nsCandleAtr: 3, // non-standard: leg >= 8 H1-ATR within 16 bars, or one candle >= 3 ATR [M8]
  slBufAtr: 0.1,       // stop a little beyond its level
  stopMode: 'structure', // 'structure' = beyond the level whose break ends the TGK idea: previous medium counter low [M6],
                       // previous H4 counter low [H5] (else the H4 / Daily swing); 'poi' = just beyond the POI
  minRR: 2,            // the user's plan: at least 2R
  entryPct: 0.5,       // the user's plan: entry at 50% of the POI (FVG: its edge, TGK [POI table #6])
  orderBars: 120,      // a limit order lives at most 120 H1 bars (5 trading days)
  maxBars: 240,        // a trade is closed after 240 H1 bars (10 trading days) if neither SL nor TP is hit
  spread: 0,
  smallEntries: true,  // flag-sweep entries in small counters [E-FS], exited when a medium counter starts [M5]
  tpZones: 'all',      // TP candidates (user plan: 'next zone'): 'all' = H1/H4/D1 opposite POIs + counter high, 'htf' = H4/D1 POIs + counter high
  prevStructure: true, // a medium counter's POI must come from PREVIOUS structure [P3.1 1:32] [P3.3 0:26]: formed before the current H4 trend began
  turnOnly: true,
  oppStructure: true,  // ...and be formed while that timeframe was trending the OTHER way ("where sellers found value when price was in a selling trend" [P3.3 0:33])      // H4/D1 POIs that start a counter must sit at a swing turn of that timeframe
  edgeTypes: ['fvg', 'shadow', 'hidden', 'liqGrab', 'rangeOB'], // TGK [P2 1:56-2:07]: the retracement comes back to JUST ABOVE these, not into them -> entry at the near edge
  h4Piv: 3,            // H4 swing = 3 bars each side (4H flag sweeps [P2 3:17], H4 pullback sweeps [M9.4])
  h4Slight: 0.25,      // H4 counter option 2 "slightly above the lowest point": within 25% of the bounce above the low (choice; no number in the video)
  reentry: true,       // [E-RE] a swept POI is a re-entry
  sweepEntries: true,  // [E-SW] a sweep of a previous low inside the desired zone is an entry
  fsH4: true,          // [P2 3:17] flag sweeps spotted on the 4H too
  opt2: true, opt3: true, opt4: true, h4opt2: true, h4opt3: true, // [M9] options 2-4 after a medium counter, [H4] options 2-3 of the H4 counter
  // ---- exits and trade management. The videos (Parts 1-3) give none; these are the user's plan options [TGK_RULES 9],
  // tested in research/tgk_improve.js. Defaults = the plan as first coded.
  tpMode: 'zone',      // where price may turn back (TP), nearest that pays >= minRR: 'zone' = any opposite 1H/4H/Daily POI or the counter's target;
                       // 'htf' = opposite 4H/Daily POIs or the target; 'turn' = only POIs that would START a counter [P2 3:41] (previous structure, at a turn), or the target;
                       // 'target' = the counter's own target (e.g. the medium counter high), else 'zone'; 'R' = fixed tpR (not strategy-based, for comparison)
  tpR: 3,
  beAt: 0,             // move the stop to the entry once price is this many R in profit (0 = off)
  partAt: 0, partPct: 0.5, // take partPct of the position off at partAt R (0 = off)
  trailAt: 0,          // from this many R in profit, trail the stop behind each new confirmed 1H swing (0 = off)
  oppBos: false,
  poiExit: true,        // close a limit-order trade when a candle of the POI's timeframe closes through it (the POI was liquidated; a sweep is not an exit: it is a re-entry [P2 3:07])       // close when a 1H candle closes past the last swing made after the entry (plan: "close on an opposing BOS")
  minRiskSpread: 6,    // skip trades whose stop distance is under 6 spreads: the spread would eat them (research/tgk_improve_output.txt)
  control: false,      // research only: true = replace the POI entry with a random price in the same desired zone (same stop, same rules)
  // ---- the timeframe stack. The rules are the same on every stack; only the candles change.
  // "Every timeframe has its own pro, counter, pro" [P1 0:10] [D2]. Names in the rules (H1, H4, Daily) are ROLES:
  //   swing    = 1H entries, 4H counters, Daily direction (the stack the videos use)
  //   intraday = 15M entries, 1H counters, 4H direction (the same rules one timeframe down; a choice, see TGK_RULES 9)
  bar: 36e5, mid: 4 * 36e5, top: 864e5, // candle length of the entry / counter / direction timeframe, in ms
  sessions: null,      // e.g. [[7,11],[12,16]] = only fill/enter in these UTC hours (user plan: no Asian middle hours)
};

const CACHE = new WeakMap();
let seed = 7; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const bull = b => b.c > b.o, bear = b => b.c < b.o;
const lowWick = b => Math.min(b.o, b.c) - b.l, upWick = b => b.h - Math.max(b.o, b.c);

// ---------- sweeps [P3.2 2:45-3:20]. d=+1: a sweep of a LOW (buy side), d=-1: a sweep of a HIGH.
// direct: candle k goes beyond lvl and closes back (visible wick). indirect: candle k-1 went beyond and CLOSED beyond,
// candle k goes beyond k-1's extreme and closes back over it. takeout: candle k covers all of k-1 and closes at or back over lvl.
function sweptAt(c, k, lvl, d) {
  const b = c[k], p = c[k - 1]; if (!b || lvl == null) return null;
  const ex = x => d > 0 ? x.l : x.h, past = (x, y) => d * (x - y) < 0;
  if (past(ex(b), lvl) && d * (b.c - lvl) > 0) return 'direct';
  if (p && past(ex(p), lvl) && past(p.c, lvl)) {
    if (past(ex(b), ex(p)) && d * (b.c - ex(p)) > 0) return 'indirect';
    if (b.h >= p.h && b.l <= p.l && d * (b.c - lvl) >= 0) return 'takeout';
  }
  return null;
}

// ---------- POI formations [POI table]. dir +1 = buy POI (at a low), -1 = sell POI (at a high).
function findPOIs(c, tf, o) {
  const A = E.atr(c), out = [], n = c.length, piv = E.pivots(c, o.poiPiv);
  const end = i => c[i].end || (c[i].t + o.bar); // the entry candles carry no end: one entry bar after the open
  const avgW = (i, f) => { let s = 0, k = 0; for (let j = Math.max(0, i - 20); j < i; j++) { s += f(c[j]); k++; } return k ? s / k : 0; };
  const add = (p) => { if (p.top > p.bot && p.i < n) out.push({ tf, ...p }); };
  // shadow block / hidden POI / liquidity grab on 2-bar swings
  for (const [list, d] of [[piv.pl, 1], [piv.ph, -1]]) for (const pv of list) {
    const j = pv.i; if (j < 21 || pv.conf >= n) continue;
    const W = d > 0 ? lowWick : upWick, ext = b => d > 0 ? b.l : b.h, body = b => d > 0 ? Math.min(b.o, b.c) : Math.max(b.o, b.c);
    const prevExt = d > 0 ? Math.min(...c.slice(j - 10, j - 1).map(b => b.l)) : Math.max(...c.slice(j - 10, j - 1).map(b => b.h));
    const usual = avgW(j, W), av = end(pv.conf);
    // shadow: first short wick (j-1), second taller wick (j) that reaches further [POI #2]
    const a = c[j - 1], b = c[j];
    if (W(b) >= o.wickRatio * W(a) && W(b) > 0 && d * (ext(a) - ext(b)) > 0) {
      const lg = W(b) >= o.lgWickX * usual && d * (prevExt - ext(b)) > 0;
      add({ type: lg ? 'liqGrab' : 'shadow', dir: d, i: j, t: b.t, avail: av, top: d > 0 ? body(b) : ext(b), bot: d > 0 ? ext(b) : body(b) });
    }
    // hidden: first long wick (j, the turn), second short wick (j+1); zone = gap between wick tips [POI #3]
    const h2 = c[j + 1];
    if (h2 && W(b) >= o.wickRatio * W(h2) && W(b) > 0 && d * (ext(h2) - ext(b)) > 0) {
      const lg = W(b) >= o.lgWickX * usual && d * (prevExt - ext(b)) > 0;
      add({ type: lg ? 'liqGrab' : 'hidden', dir: d, i: j, t: b.t, avail: av, top: d > 0 ? ext(h2) : ext(b), bot: d > 0 ? ext(b) : ext(h2) });
    }
  }
  for (let i = 25; i < n - 1; i++) {
    const a = A[i]; if (!a) continue;
    // range order block: candles packed tightly, then price moves away [POI #1]
    for (let k = o.robMin; k <= o.robMax; k++) {
      const s = i - k + 1; if (s < 1) break;
      let hi = -Infinity, lo = Infinity; for (let j = s; j <= i; j++) { hi = Math.max(hi, c[j].h); lo = Math.min(lo, c[j].l); }
      if (hi - lo > o.robAtr * a) break;
      if (k < o.robMin) continue;
      let done = false;
      for (let j = i + 1; j <= Math.min(n - 1, i + 3); j++) {
        if (c[j].c > hi + o.moveAtr * a) { add({ type: 'rangeOB', dir: 1, i: s, t: c[s].t, avail: end(j), top: hi, bot: lo }); done = true; break; }
        if (c[j].c < lo - o.moveAtr * a) { add({ type: 'rangeOB', dir: -1, i: s, t: c[s].t, avail: end(j), top: hi, bot: lo }); done = true; break; }
      }
      if (done) { i += 0; break; }
    }
    // breaker block: run of selling candles, then an aggressive buy above where the selling started [POI #5]
    for (const d of [1, -1]) {
      const opp = d > 0 ? bear : bull, same = d > 0 ? bull : bear;
      if (!opp(c[i]) || opp(c[i - 1])) continue; // i = first candle of the run
      let e = i; while (e + 1 < n && opp(c[e + 1])) e++;
      if (e - i + 1 < o.brkRun) continue;
      for (let j = e + 1; j <= Math.min(n - 1, e + 3); j++) if (same(c[j]) && d * (c[j].c - c[i].o) > 0) { add({ type: 'breaker', dir: d, i, t: c[i].t, avail: end(j), top: c[i].h, bot: c[i].l }); break; }
    }
    // order block: a single opposite candle, then a big candle or a series in the trend direction [POI #8]
    for (const d of [1, -1]) {
      const opp = d > 0 ? bear : bull, same = d > 0 ? bull : bear;
      if (!opp(c[i]) || opp(c[i - 1]) || !c[i + 1]) continue;
      let ok = -1;
      if (same(c[i + 1]) && Math.abs(c[i + 1].c - c[i + 1].o) >= o.obBigAtr * a) ok = i + 1;
      else { let j = i + 1; while (j < n && j <= i + o.obSeries && same(c[j])) j++; if (j - i - 1 >= o.obSeries && d * (c[j - 1].c - (d > 0 ? c[i].h : c[i].l)) > 0) ok = j - 1; }
      if (ok > 0) add({ type: 'orderBlock', dir: d, i, t: c[i].t, avail: end(ok), top: c[i].h, bot: c[i].l });
    }
  }
  // fair value gap: the ONLY imbalance of a pro-trend leg; legs with 2+ imbalances have none [POI #6]
  const L = E.pivots(c, 3), sw = [...L.ph.map(x => ({ ...x, hi: 1 })), ...L.pl.map(x => ({ ...x, hi: 0 }))].sort((x, y) => x.i - y.i);
  for (let q = 1; q < sw.length; q++) {
    const s0 = sw[q - 1], s1 = sw[q]; if (s0.hi === s1.hi || s1.conf >= n) continue;
    const d = s1.hi ? 1 : -1, gaps = [];
    for (let m = s0.i + 1; m < s1.i; m++) { if (d > 0 && c[m + 1].l > c[m - 1].h) gaps.push([c[m - 1].h, c[m + 1].l, m]); if (d < 0 && c[m + 1].h < c[m - 1].l) gaps.push([c[m + 1].h, c[m - 1].l, m]); }
    if (gaps.length === 1) add({ type: 'fvg', dir: d, i: gaps[0][2], t: c[gaps[0][2]].t, avail: end(s1.conf), bot: gaps[0][0], top: gaps[0][1] });
  }
  // is the POI at a turn of this timeframe's structure (3-bar swing of the same side, within 2 bars)? [P2 0:31] [P3.3 0:26]
  const T3 = E.pivots(c, 3);
  for (const p of out) p.turn = (p.dir > 0 ? T3.pl : T3.ph).some(x => Math.abs(x.i - p.i) <= 2);
  // life of a POI: from avail until a candle of its own timeframe closes through its far side (it was liquidated)
  // A close through it followed by an indirect sweep / takeout on the next candle is a sweep, not a liquidation [P3.2 2:59].
  // Sweeps of the far side are kept: every POI can be swept for a re-entry [P2 3:07].
  for (const p of out) {
    p.dead = Infinity; p.sweeps = [];
    const far = p.dir > 0 ? p.bot : p.top;
    let j = p.i + 1; while (j < n && end(j) <= p.avail) j++;
    for (; j < n; j++) {
      if (sweptAt(c, j, far, p.dir)) p.sweeps.push(end(j));
      if (p.dir > 0 ? c[j].c < p.bot : c[j].c > p.top) {
        if (j + 1 >= n) break;                                     // not known yet
        if (sweptAt(c, j + 1, far, p.dir)) continue;               // swept back on the next candle
        p.dead = end(j + 1); break;
      }
    }
  }
  return out.sort((x, y) => x.avail - y.avail);
}

// ---------- the TGK engine, in the order of the videos:
// Part 1 direction -> Part 2 POIs + structure -> Part 3.1 small/medium counters, price first -> 3.2 standard/non-standard,
// the four options after a medium counter, sweeps -> 3.3 the H4 counter and its options.
function tgk(h1, opt = {}) {
  const o = { ...TGKDEF, ...opt };
  const ck = JSON.stringify([o.bar, o.mid, o.top, o.h1Piv, o.poiPiv, o.wickRatio, o.lgWickX, o.robMin, o.robMax, o.robAtr, o.moveAtr, o.brkRun, o.obBigAtr, o.obSeries, h1.length, h1[h1.length - 1].t]);
  let C = CACHE.get(h1); if (!C || C.k !== ck) {   // POIs depend only on the candles and the measurement choices: reuse them between runs
    const h4 = E.resample(h1, o.mid), dl = E.resample(h1, o.top), S4 = E.htfStructure(h4, 3), SD = E.htfStructure(dl, 3);
    const P1 = findPOIs(h1, 'H1', o), P4 = findPOIs(h4, 'H4', o), PD = findPOIs(dl, 'D1', o);
    P4.forEach(p => p.trendAt = S4[p.i] ? S4[p.i].trend : 0); PD.forEach(p => p.trendAt = SD[p.i] ? SD[p.i].trend : 0);
    C = { k: ck, h4, dl, S4, SD, P1, P4, PD, A: E.atr(h1) }; CACHE.set(h1, C);
  }
  const { h4, dl, S4, SD, P1, P4, PD, A } = C;
  const htf = [...P4, ...PD], entryP = [...P1, ...P4];
  const { ph, pl } = E.pivots(h1, o.h1Piv), V4 = E.pivots(h4, o.h4Piv);
  const last = (arr, t) => { let lo = 0, hi = arr.length - 1, a = -1; while (lo <= hi) { const m = (lo + hi) >> 1; if (arr[m].end <= t) { a = m; lo = m + 1; } else hi = m - 1; } return a; };
  const live = (p, t) => p.avail <= t && t < p.dead;
  const inSess = t => !o.sessions || o.sessions.some(([a, b]) => { const hr = new Date(t).getUTCHours(); return hr >= a && hr < b; });
  const touched = (p, d, sw) => d > 0 ? sw.p >= p.bot && h1[sw.i].c <= p.top : sw.p <= p.top && h1[sw.i].c >= p.bot; // a buy-side swing high reached a sell POI
  const signals = [];
  let act = []; const add = x => { signals.push(x); act.push(x); };
  let a = 0, b = 0, Hs = [], Ls = [], a4 = 0, b4 = 0, H4s = [], L4s = [];
  let dirPrev = 0, phasePrev = null;
  let med = null, prevMedLow = null, lastMedLow = null; // medium counters [M6]
  let h4c = null, prevH4cLow = null;                     // H4 counters [H5]
  let ctx = null, h4Start = 0, lastFS = { 1: -1, '-1': -1 }, stat = { swings: 0, medium: 0, turns: [] };
  // a previous-structure 4H/Daily POI of the other side: where a medium counter (and the H4 counter) starts [P2 3:41] [P3.1 0:31] [P3.3 0:26]
  const medPOI = (p, d, t) => p.dir === -d && (!o.prevStructure || p.avail <= h4Start) && (!o.turnOnly || p.turn) && (!o.oppStructure || p.trendAt === -d) && live(p, t);
  const tpFor = (d, entry, risk, t, cands) => { // user plan: TP at the next zone that pays >= 2R
    const z = [...cands.filter(v => v != null), ...htf.filter(p => p.dir === -d && live(p, t)).map(p => d > 0 ? p.bot : p.top), ...(o.tpZones === 'all' ? P1.filter(p => p.dir === -d && live(p, t)).map(p => d > 0 ? p.bot : p.top) : [])]
      .filter(v => d * (v - entry) >= o.minRR * risk).sort((x, y) => d * (x - y));
    return z.length ? z[0] : null;
  };
  const tpPick = (d, entry, risk, t, cands) => {
    if (o.tpMode === 'R') return entry + d * o.tpR * risk;
    if (o.tpMode === 'target' && cands[0] != null && d * (cands[0] - entry) >= o.minRR * risk) return cands[0];
    if (o.tpMode === 'htf' || o.tpMode === 'turn') {
      const z = [...cands.filter(v => v != null), ...htf.filter(p => (o.tpMode === 'turn' ? medPOI(p, d, t) : p.dir === -d && live(p, t))).map(p => d > 0 ? p.bot : p.top)]
        .filter(v => d * (v - entry) >= o.minRR * risk).sort((x, y) => d * (x - y));
      return z.length ? z[0] : null;
    }
    return tpFor(d, entry, risk, t, cands);
  };
  // limit order at the first live POI of the desired zone ("price first": at or below zoneHi, above the floor) [M3] [M4]
  const makeLimit = (i, d, kind, zoneHi, floor, tf, why, cands, stopLvl, meta = {}) => {
    const t = h1[i].t + o.bar, at = A[i], { kill, ...rest } = meta;
    if (zoneHi == null) return false;
    const entryOf = p => o.edgeTypes.includes(p.type) ? (d > 0 ? p.top : p.bot) : p.bot + (p.top - p.bot) * o.entryPct;
    // price first: the ENTRY must be at or below the value price, and the POI above the floor
    const pool = (tf === 'H4' ? P4 : entryP).filter(p => p.dir === d && live(p, t) && d * (entryOf(p) - zoneHi) <= 0 && (floor == null || (d > 0 ? p.bot > floor : p.top < floor)));
    pool.sort((x, y) => d * (entryOf(y) - entryOf(x))); // the first POI price reaches
    for (const p of pool) {
      let entry = entryOf(p);
      if (o.control) { const lo = floor != null ? floor : (stopLvl != null ? stopLvl : p.bot - (zoneHi - p.bot)); entry = lo + (zoneHi - lo) * rnd(); }
      if (d * (h1[i].c - entry) <= 0) continue;     // price already through it
      const lvl = o.stopMode === 'structure' && stopLvl != null && d * (stopLvl - (d > 0 ? p.bot : p.top)) < 0 ? stopLvl : (d > 0 ? p.bot : p.top);
      const sl = lvl - d * o.slBufAtr * at, risk = Math.abs(entry - sl);
      if (!(risk > 0)) continue;
      if (o.spread && risk < o.minRiskSpread * o.spread) continue;
      const tp = tpPick(d, entry, risk, t, cands); if (tp == null) continue;
      add({ ...rest, kind, dir: d, entry, sl, tp, risk, rr: Math.abs(tp - entry) / risk, poi: p, why, i, bosT: t, validUntil: t + o.orderBars * o.bar, status: 'pending', zoneHi, floor, killAbove: kill !== undefined ? kill : cands[0] });
      return true;
    }
    return false;
  };
  const market = (i, d, kind, sl, cands, why, meta = {}) => { // enter at the close of candle i
    const t = h1[i].t + o.bar, px = h1[i].c, risk = Math.abs(px - sl);
    if (!(risk > 0) || d * (px - sl) <= 0 || !inSess(t) || (o.spread && risk < o.minRiskSpread * o.spread)) return false;
    const tp = tpPick(d, px, risk, t, cands); if (tp == null) return false;
    add({ ...meta, kind, dir: d, entry: px, sl, tp, risk, rr: Math.abs(tp - px) / risk, poi: meta.poi || null, why, i, bosT: t, fillT: t, fillI: i, status: 'filled', market: true });
    return true;
  };
  function close(s, i, px, why) { s.status = 'closed'; s.result = why; s.exit = px; s.exitT = h1[i].t; s.exitI = i; const r = s.dir * (px - s.entry) / s.risk; s.r = (s.partDone ? o.partPct * o.partAt + (1 - o.partPct) * r : r) - o.spread / s.risk; }

  for (let i = 30; i < h1.length; i++) {
    const bar = h1[i], t = bar.t + o.bar;
    // ---- manage open signals with this bar (orders were placed before it)
    act = act.filter(s => s.status === 'pending' || s.status === 'filled' || (s.status === 'closed' && s.result === 'SL' && i - s.exitI <= 2));
    for (const s of act) {
      if (s.status === 'pending') {
        const d = s.dir;
        if (s.killAbove != null && d * ((d > 0 ? bar.h : bar.l) - s.killAbove) >= 0) { s.status = 'expired'; s.why2 = 'counter ended before the entry'; continue; }
        if (bar.t >= s.validUntil || s.poi.dead <= bar.t) { s.status = 'expired'; continue; }
        if ((d > 0 ? bar.l <= s.entry : bar.h >= s.entry) && inSess(bar.t)) { s.status = 'filled'; s.fillT = bar.t; s.fillI = i;
          if (d > 0 ? bar.l <= s.sl : bar.h >= s.sl) close(s, i, s.sl, 'SL'); }
        continue;
      }
      if (s.status !== 'filled' || s.fillI === i) continue;
      const d = s.dir, stop = s.stop != null ? s.stop : s.sl, fav = d > 0 ? bar.h : bar.l, Rof = x => d * (x - s.entry) / s.risk;
      if (d > 0 ? bar.l <= stop : bar.h >= stop) { close(s, i, stop, s.stop != null ? s.stopWhy : 'SL'); continue; }
      if (o.partAt && !s.partDone && Rof(fav) >= o.partAt) s.partDone = true;                  // plan: partials
      s.mfe = Math.max(s.mfe || 0, Rof(fav));
      const after = (d > 0 ? Ls : Hs).filter(x => x.i > s.fillI), lastOpp = after[after.length - 1];
      if (d > 0 ? bar.h >= s.tp : bar.l <= s.tp) close(s, i, s.tp, 'TP');
      else if (o.poiExit && !s.market && s.poi && s.poi.dead <= t) close(s, i, bar.c, 'POI liquidated');
      else if (o.oppBos && lastOpp && d * (bar.c - lastOpp.p) < 0) close(s, i, bar.c, 'opposing BOS');      // plan: close on an opposing BOS
      // [M5] small-counter entries are exited the moment a medium counter starts: price reaches a previous-structure 4H/Daily POI
      else if (s.kind === 'small' && htf.some(p => medPOI(p, d, t) && (d > 0 ? bar.h >= p.bot : bar.l <= p.top))) close(s, i, bar.c, 'medium counter started');
      else if (i - s.fillI >= o.maxBars) close(s, i, bar.c, 'time');
      if (s.status === 'filled') {                                                                  // stop moves, used from the next candle
        if (o.beAt && s.mfe >= o.beAt && d * (s.entry - stop) > 0) { s.stop = s.entry; s.stopWhy = 'break-even'; }
        if (o.trailAt && s.mfe >= o.trailAt && lastOpp) { const L = lastOpp.p - d * o.slBufAtr * A[i]; if (d * (L - (s.stop != null ? s.stop : s.sl)) > 0 && d * (bar.c - L) > 0) { s.stop = L; s.stopWhy = 'trailing stop'; } }
      }
    }
    // ---- [E-RE] every POI can be swept for a re-entry, because the first entry gets taken out [P2 3:07]
    if (o.reentry) for (const s of [...act]) {
      if (s.market || !s.poi || s.reent || !(s.status === 'filled' || (s.status === 'closed' && s.result === 'SL' && i - s.exitI <= 2)) || !s.poi.sweeps.includes(t)) continue;
      s.reent = true; const d = s.dir;
      const sl = s.status === 'filled' ? s.sl : (d > 0 ? Math.min(bar.l, h1[i - 1].l) : Math.max(bar.h, h1[i - 1].h)) - d * o.slBufAtr * A[i];
      market(i, d, 'reentry', sl, [s.tp], `re-entry: the ${s.poi.tf} ${s.poi.type} was swept`, { from: s.from || s.poi, of: s.kind, poi: s.poi });
    }
    // ---- [E-SW] sweeps of previous lows are entries too [P2 3:14]: a previous H1 low inside the desired zone of a waiting order gets swept
    if (o.sweepEntries) for (const s of [...act]) {
      if (s.status !== 'pending' || s.market) continue;
      const d = s.dir, lows = d > 0 ? Ls : Hs;
      const x = lows.find(x => x.conf < i - 1 && d * (x.p - s.zoneHi) <= 0 && d * (x.p - s.entry) > 0 && (s.floor == null || d * (x.p - s.floor) > 0) && h1.slice(x.i + 1, i - 1).every(k => d > 0 ? k.l > x.p : k.h < x.p) && sweptAt(h1, i, x.p, d));
      if (!x) continue;
      const sl = o.stopMode === 'structure' ? s.sl : (d > 0 ? Math.min(bar.l, h1[i - 1].l) : Math.max(bar.h, h1[i - 1].h)) - d * o.slBufAtr * A[i];
      if (market(i, d, 'sweep', sl, [s.killAbove], `sweep of the previous ${d > 0 ? 'low' : 'high'} ${x.p} inside the zone`, { from: s.from, of: s.kind, zoneHi: s.zoneHi })) { s.status = 'expired'; s.why2 = 'replaced by the sweep entry'; }
    }
    // ---- structure at the close of this bar
    while (a < ph.length && ph[a].conf <= i) { Hs.push(ph[a++]); if (Hs.length > 50) Hs.shift(); }
    while (b < pl.length && pl[b].conf <= i) { Ls.push(pl[b++]); if (Ls.length > 50) Ls.shift(); }
    const kD = last(dl, t), k4 = last(h4, t); if (kD < 20 || k4 < 20) continue;
    const h4Close = h4[k4].end === t;
    while (a4 < V4.ph.length && V4.ph[a4].conf <= k4) { H4s.push(V4.ph[a4++]); if (H4s.length > 30) H4s.shift(); }
    while (b4 < V4.pl.length && V4.pl[b4].conf <= k4) { L4s.push(V4.pl[b4++]); if (L4s.length > 30) L4s.shift(); }
    // Part 1: direction = the Daily pro-trend; the H4 is either with it (pro) or in its counter [D1-D3]
    const dir = SD[kD].trend, at = A[i]; if (!dir || !at) { dirPrev = dir; continue; }
    const phase = S4[k4].trend === dir ? 'pro' : 'counter';
    if (k4 > 0 && S4[k4].trend !== S4[k4 - 1].trend) h4Start = h4[k4].end; // the current H4 trend began here
    if (dir !== dirPrev) { med = null; prevMedLow = null; lastMedLow = null; h4c = null; prevH4cLow = null; }
    const W = dir > 0 ? { hi: 'high', lo: 'low', buy: 'buy', buyers: 'buyers' } : { hi: 'low', lo: 'high', buy: 'sell', buyers: 'sellers' };
    const ext = x => dir > 0 ? x.l : x.h, beyond = (x, y) => dir * (x - y) < 0; // beyond(x,y): x further against the trend than y
    const floorMed = z => prevMedLow != null && dir * (prevMedLow - z) < 0 ? prevMedLow : null;               // [M6]
    const stopMed = f => f != null ? f : (dir > 0 ? S4[k4].lo : S4[k4].hi);
    const stopH4 = () => prevH4cLow != null ? prevH4cLow : (dir > 0 ? SD[kD].lo : SD[kD].hi);              // [H5]
    const SW = dir > 0 ? Hs : Ls, SWo = dir > 0 ? Ls : Hs, top = SW[SW.length - 1], newTop = top && top.conf === i;
    const SW4 = dir > 0 ? H4s : L4s, SWo4 = dir > 0 ? L4s : H4s;

    // ================= Part 3.3: the H4 counter [H1-H6]
    if (phase === 'counter') {
      if (!h4c || phasePrev !== 'counter') {
        if (med) { lastMedLow = med.low; med = null; }  // the medium counter low is where buyers found value last time [H1]
        const hiP = dir > 0 ? Math.max(...h1.slice(Math.max(0, i - 120), i + 1).map(x => x.h)) : Math.min(...h1.slice(Math.max(0, i - 120), i + 1).map(x => x.l));
        h4c = { start: i, high: hiP, low: ext(bar), lowI: i, target: lastMedLow, placed: false, reached: false };
      }
      if (beyond(ext(bar), h4c.low)) { h4c.low = ext(bar); h4c.lowI = i; }
      if (!h4c.reached && h4c.target != null && dir * (ext(bar) - h4c.target) <= 0) { h4c.reached = true; h4c.reachI = i; }
      // option 1: price reaches the medium counter low; buying before it is "suicide"; only an H4 POI ends the H4 counter [H1-H4.1]
      if (!h4c.placed && h4c.target != null) {
        h4c.placed = makeLimit(i, dir, 'h4', h4c.target, prevH4cLow, 'H4', `H4 counter: ${W.buyers} found value at the medium counter ${W.lo} ${h4c.target}`, [h4c.high], stopH4());
        if (!h4c.placed && i - h4c.start > 240) h4c.placed = true;
      }
      // option 2: it bought from the low but failed below the H4 counter high at an H4 (or H1) POI -> POIs slightly above the low, or below it [H4.2]
      if (o.h4opt2 && h4c.reached && !h4c.o2 && newTop && top.i > h4c.reachI && dir * (top.p - h4c.high) < 0
          && [...P4, ...P1].some(p => p.dir === -dir && p.avail <= h1[top.i].t && p.dead > h1[top.i].t && touched(p, dir, top))) {
        h4c.o2 = top.i;
        makeLimit(i, dir, 'h4re', h4c.low + dir * o.h4Slight * Math.abs(top.p - h4c.low), prevH4cLow, 'any', `H4 counter option 2: price failed before the H4 counter ${W.hi}; ${W.buyers} found value near the H4 counter ${W.lo} ${h4c.low}`, [top.p, h4c.high], stopH4(), { kill: h4c.high });
      }
      // option 3: the H4 counter high is swept, then the extension to the H4 counter low: a complex H4 counter [H4.3]
      if (o.h4opt3 && !h4c.ext && sweptAt(h1, i, h4c.high, -dir)) {
        const sx = dir > 0 ? Math.max(bar.h, h1[i - 1].h) : Math.min(bar.l, h1[i - 1].l);
        h4c.ext = makeLimit(i, dir, 'h4ext', h4c.low, prevH4cLow, 'H4', `H4 counter ${W.hi} ${h4c.high} swept: extension to the H4 counter ${W.lo} ${h4c.low}`, [sx], stopH4(), { kill: sx }) || 'tried';
      }
    } else if (phasePrev === 'counter' && h4c) { prevH4cLow = h4c.low; h4c = null; med = null; prevMedLow = null; } // [H5] the next H4 counter cannot go below this low

    // ================= Part 3.1 / 3.2: medium counters inside the H4 pro-trend
    if (phase === 'pro') {
      if (med) {
        if (beyond(ext(bar), med.low)) { med.low = ext(bar); med.lowI = i; }
        if (!med.reached && med.value != null && dir * (ext(bar) - med.value) <= 0) { med.reached = true; med.reachI = i; } // price came to where buyers found value
        // option 3: the medium counter high is swept (direct, indirect or takeout) -> confirmation, else extension [M9.3]
        const sw = med.reached ? sweptAt(h1, i, med.high, -dir) : null;
        if (sw) {
          med.brk = null; const sx = dir > 0 ? Math.max(bar.h, h1[i - 1].h) : Math.min(bar.l, h1[i - 1].l);
          if (o.opt3 && !med.ext) med.ext = makeLimit(i, dir, 'extension', med.low, floorMed(med.low), 'any', `medium counter ${W.hi} ${med.high} swept; if the confirmation fails, the extension re-evaluates the medium counter ${W.lo} ${med.low}`, [sx], stopMed(floorMed(med.low)), { kill: sx, from: med.poi }) || 'tried';
        } else if (med.brk != null) { lastMedLow = med.low; prevMedLow = med.low; med = null; }     // broke the high: the minor pro-trend is made
        else if (dir * (bar.c - med.high) > 0) med.brk = i;                                         // closed beyond: the next candle decides (indirect sweep / takeout)
      }
      // option 4: an H4 reaction before the medium counter high (an H4 pullback made while selling swept on the H4) -> trade at the medium counter low [M9.4]
      if (o.opt4 && med && med.reached && !med.o4 && h4Close) {
        const pb = SW4.find(x => h4[x.i].t >= h1[med.start].t && h4[x.i].end <= h1[med.lowI].t + o.bar && x.conf < k4 && sweptAt(h4, k4, x.p, -dir));
        if (pb) med.o4 = makeLimit(i, dir, 'reeval', med.low, floorMed(med.low), 'any', `H4 reaction (the 4H pullback ${pb.p} was swept) before the medium counter ${W.hi}: re-evaluating the medium counter ${W.lo} ${med.low}`, [h4[k4][dir > 0 ? 'h' : 'l']], stopMed(floorMed(med.low)), { kill: med.high, from: med.poi }) || 'tried';
      }
      if (newTop) {
        stat.swings++;
        const reacted = htf.find(p => medPOI(p, dir, h1[top.i].t) && touched(p, dir, top));
        if (o.recordTurns) { const lw = SWo.filter(x => x.i < top.i), v = lw[lw.length - 1]; if (v) stat.turns.push({ i, top: top.p, ti: top.i, value: v.p, dir, medium: !!reacted }); }
        if (med) {
          // [H6] no medium counter inside a medium counter: this swing is part of its minor pro-trend
          if (med.reached && top.i > med.reachI && dir * (top.p - med.high) < 0) {
            const h4r = P4.find(p => p.dir === -dir && p.avail <= h1[top.i].t && p.dead > h1[top.i].t && touched(p, dir, top));
            if (o.opt4 && h4r && !med.o4) {      // option 4 via a 4H POI reaction
              med.o4 = makeLimit(i, dir, 'reeval', med.low, floorMed(med.low), 'any', `H4 reaction at a 4H ${h4r.type} before the medium counter ${W.hi}: re-evaluating the medium counter ${W.lo} ${med.low}`, [top.p], stopMed(floorMed(med.low)), { kill: med.high, from: med.poi }) || 'tried';
            } else if (o.opt2) {                 // option 2: inner structure - failed to buy above the small counter high -> wait for the small counter low
              const prevTop = [...SW].reverse().find(x => x.i < top.i && x.i > med.reachI), sc = prevTop && [...SWo].reverse().find(x => x.i > prevTop.i && x.i < top.i);
              if (prevTop && sc && dir * (top.p - prevTop.p) < 0 && med.inner !== sc.i) {
                med.inner = sc.i;
                makeLimit(i, dir, 'inner', sc.p, floorMed(sc.p), 'any', `inner structure: price failed to ${W.buy} beyond the small counter ${W.hi} ${prevTop.p}; waiting for its ${W.lo} ${sc.p} (re-evaluation)`, [prevTop.p, med.high], stopMed(floorMed(sc.p)), { kill: prevTop.p, from: med.poi });
              }
            }
          }
        } else if (reacted) {
          // a medium counter starts: it reacted to a previous 4H/Daily POI [P2 3:41]; it targets the previous small counter [M1]
          stat.medium++;
          const lows = SWo.filter(x => x.i < top.i), value = lows.length ? lows[lows.length - 1] : null; // price first: where buyers found value [M3]
          med = { start: top.i, high: top.p, low: ext(bar), lowI: i, poi: reacted, value: value ? value.p : null, reached: false };
          if (value) {
            const legBars = top.i - value.i, legSize = Math.abs(top.p - value.p) / at;
            let big = false; for (let j = value.i + 1; j <= top.i; j++) if (Math.abs(h1[j].c - h1[j].o) >= o.nsCandleAtr * at) big = true;
            med.nonStd = big || (legSize >= o.nsAtr && legBars <= o.nsBars);                                      // [M7] [M8]
            if (med.nonStd) { med.reached = true; med.reachI = top.i; }
            else makeLimit(i, dir, 'medium', value.p, floorMed(value.p), 'any', `medium counter from ${reacted.tf} ${reacted.type}; ${W.buyers} found value at ${value.p}`, [top.p], stopMed(floorMed(value.p)), { from: reacted });
          } else med.reached = true;
        }
      }
      // ---- flag sweeps [E-FS] with any sweep type: non-standard medium counters [M8], small counters in the minor pro-trend [M9.1] [M9.3.1]
      if (i - lastFS[dir] > 3) {
        const lw = SWo.filter(x => x.conf <= i), Lw = lw[lw.length - 1];
        const hiAfter = Lw && SW.some(x => x.i > Lw.i && x.conf <= i);                       // retraced, then bought again
        const sw = Lw && hiAfter ? sweptAt(h1, i, Lw.p, dir) : null;
        if (sw) {
          const ns = med && med.nonStd && Lw.i > med.start;
          if (ns || (o.smallEntries && (!med || (med.reached && Lw.i >= med.reachI - o.h1Piv)))) {
            const sl = (dir > 0 ? Math.min(bar.l, sw === 'direct' ? bar.l : h1[i - 1].l) : Math.max(bar.h, sw === 'direct' ? bar.h : h1[i - 1].h)) - dir * o.slBufAtr * at;
            if (market(i, dir, ns ? 'nonStd' : 'small', sl, ns ? [med.high] : med ? [med.high] : [], ns ? 'flag sweep after a fast move into the H4 POI' : `flag sweep (${sw}) in a small counter`, { tf: 'H1' })) lastFS[dir] = i;
          }
        }
      }
      // ---- 4H flag sweeps [P2 3:17]
      if (o.fsH4 && h4Close && o.smallEntries && (!med || med.reached) && i - lastFS[dir] > 3) {
        const Lw4 = SWo4[SWo4.length - 1], hiAfter4 = Lw4 && SW4.some(x => x.i > Lw4.i);
        const sw4 = Lw4 && hiAfter4 && Lw4.conf < k4 ? sweptAt(h4, k4, Lw4.p, dir) : null;
        if (sw4) {
          const hb = h4[k4], sl = (dir > 0 ? Math.min(hb.l, sw4 === 'direct' ? hb.l : h4[k4 - 1].l) : Math.max(hb.h, sw4 === 'direct' ? hb.h : h4[k4 - 1].h)) - dir * o.slBufAtr * at;
          if (market(i, dir, 'small', sl, med ? [med.high] : [], `4H flag sweep (${sw4}) in a small counter`, { tf: 'H4' })) lastFS[dir] = i;
        }
      }
    }
    ctx = { dir, phase, med, lastMedLow, prevMedLow, h4c, prevH4cLow, t };
    dirPrev = dir; phasePrev = phase;
  }
  return { signals, ctx, stat, pois: { H1: P1, H4: P4, D1: PD }, struct: { h4, dl, S4, SD } }; // struct: read-only, for the price-action view
}

// Per-market measurement choices (research/tgk_round6.js): NASDAQ 100 swing only, chosen on NASDAQ 2021-23, passed on 2023-26
// and the chance test (research/tgk_round6_check.js). Gold and US 500 keep the defaults (their tuned settings did not hold).
const MARKET_OPT = {
  NAS100: { minRR: 4, slBufAtr: 1, tpZones: 'htf', h4Slight: 0, maxBars: 120, poiPiv: 3, orderBars: 24, wickRatio: 3,
            nsCandleAtr: 2, sessions: [[7, 17]], moveAtr: 1, h4Piv: 5, obSeries: 2 },
};
const TGK = { TGKDEF, MARKET_OPT, findPOIs, sweptAt, tgk };
if (typeof module !== 'undefined' && module.exports) module.exports = TGK; else root.TGK = TGK;
})(typeof self !== 'undefined' ? self : this);
