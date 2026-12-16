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
  patternMode: 'tag', // 'off' | 'tag' (label only) | 'confirm' (need a supporting pattern) | 'veto' (skip if a pattern points the other way)
  patternLookbackH: 36, // patterns confirmed in the last N hours count
  newsFn: null,       // (t) => true when a high-impact news window blocks new setups
  biasMode: 'both',   // 'both' = Daily and 4H agree (original plan) | 'h4' = intraday (4H decides) | 'd1' = swing (Daily decides)
  model: 'sweep',     // 'sweep' = liquidity sweep then BOS (original plan) | 'poi' = any BOS in trend, order at the 50% of its order block (set in advance)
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

// ================= chart patterns + reversal signals =================
// Not part of the plan's entry rules: an extra confirmation layer.
// Every pattern is reported at the bar where it is CONFIRMED (neckline or
// breakout close), using only swings that were already confirmed then.
// {type, name, dir (+1 bull / -1 bear), kind 'reversal'|'continuation',
//  i (confirm bar), t, avail (time it is known = confirm bar close), level, target, pts:[[t,p]...]}
const PDEF = { zzPivot: 3, tolAtr: 0.6, minDepthAtr: 2, maxSpan: 90, flagPoleAtr: 3, flagPoleBars: 12, flagMin: 4, flagMax: 20, rsiLen: 14, divMinRsi: 3, geoMinSpan: 10, cupMinSpan: 20, cupDepthAtr: 3 };

function rsi(c, n = 14) {
  const out = new Array(c.length).fill(null); let g = 0, l = 0;
  for (let i = 1; i < c.length; i++) {
    const d = c[i].c - c[i - 1].c, up = Math.max(d, 0), dn = Math.max(-d, 0);
    if (i <= n) { g += up; l += dn; if (i === n) { g /= n; l /= n; out[i] = l === 0 ? 100 : 100 - 100 / (1 + g / l); } }
    else { g = (g * (n - 1) + up) / n; l = (l * (n - 1) + dn) / n; out[i] = l === 0 ? 100 : 100 - 100 / (1 + g / l); }
  }
  return out;
}

function patterns(c, opt = {}) {
  const o = { ...PDEF, ...opt };
  if (c.length < 30) return [];
  const A = atr(c), R = rsi(c, o.rsiLen), { ph, pl } = pivots(c, o.zzPivot);
  let dur = o.dur; if (!dur) { dur = Infinity; for (let i = 1; i < Math.min(c.length, 40); i++) dur = Math.min(dur, c[i].t - c[i - 1].t); }
  const piv = [...ph.map(x => ({ ...x, hi: true })), ...pl.map(x => ({ ...x, hi: false }))].sort((a, b) => a.conf - b.conf || a.i - b.i);
  const out = [], armed = [], Z = [];
  let k = 0, lastFlag = { 1: -99, '-1': -99 }, trend = 0, lastH = null, lastL = null;
  const ev = (i, x) => out.push({ ...x, i, t: c[i].t, avail: c[i].t + dur });
  const P = z => [c[z.i].t, z.p];
  const arm = q => { for (let j = armed.length - 1; j >= 0; j--) if (armed[j].type === q.type && armed[j].dir === q.dir) armed.splice(j, 1); armed.push(q); };

  for (let i = 0; i < c.length; i++) {
    const a = A[i]; if (a === null) continue;
    // 1) add newly confirmed swings to the zigzag (alternating highs/lows)
    while (k < piv.length && piv[k].conf <= i) {
      const z = piv[k++], last = Z[Z.length - 1];
      if (last && last.hi === z.hi) { if (z.hi ? z.p > last.p : z.p < last.p) Z[Z.length - 1] = z; else continue; }
      else Z.push(z);
      if (Z.length > 12) Z.shift();
      const n = Z.length, tol = Math.max(o.tolAtr * a, c[i].c * 0.0012);
      // swing structure (HH/HL vs LH/LL): a break against it = CHoCH (handled below)
      if (z.hi) lastH = z; else lastL = z;
      // RSI divergence between the last two swing highs / lows
      if (n >= 3) {
        const prev = Z[n - 3];
        if (prev.hi === z.hi && R[z.i] !== null && R[prev.i] !== null && z.i - prev.i <= o.maxSpan) {
          if (z.hi && z.p > prev.p && R[z.i] < R[prev.i] - o.divMinRsi) ev(i, { type: 'bearDiv', name: 'Bearish RSI divergence', dir: -1, kind: 'reversal', level: z.p, target: null, pts: [P(prev), P(z)] });
          if (!z.hi && z.p < prev.p && R[z.i] > R[prev.i] + o.divMinRsi) ev(i, { type: 'bullDiv', name: 'Bullish RSI divergence', dir: 1, kind: 'reversal', level: z.p, target: null, pts: [P(prev), P(z)] });
        }
      }
      // triple top / triple bottom: X1, T1, X2, T2, X3 at about the same level, neckline = the outer trough
      let triple = false;
      if (n >= 6) {
        const [p0, x1, t1, x2, t2, x3] = Z.slice(-6), d = z.hi ? -1 : 1, xs = [x1.p, x2.p, x3.p];
        const ext = d < 0 ? Math.max(...xs) : Math.min(...xs), neckP = d < 0 ? Math.min(t1.p, t2.p) : Math.max(t1.p, t2.p);
        const depth = d < 0 ? Math.min(...xs) - neckP : neckP - Math.max(...xs);
        if (Math.max(...xs) - Math.min(...xs) <= tol && depth >= o.minDepthAtr * a && x3.i - x1.i <= 2 * o.maxSpan && (d < 0 ? p0.p < neckP : p0.p > neckP)) {
          triple = true;
          arm({ type: d < 0 ? 'tripleTop' : 'tripleBottom', name: d < 0 ? 'Triple top' : 'Triple bottom', dir: d, kind: 'reversal', neck: () => neckP, inval: ext, target: neckP + d * depth, until: i + (x3.i - x1.i) / 2 + 10, pts: [P(p0), P(x1), P(t1), P(x2), P(t2), P(x3)] });
        }
      }
      // triangles, wedges and rectangles: two boundary lines through the last 5 swings (3 touches + 2)
      if (n >= 5) {
        const w = Z.slice(-5), H = w.filter(x => x.hi), L = w.filter(x => !x.hi), span = w[4].i - w[0].i;
        const line = (A2, B2) => { const sl = (B2.p - A2.p) / (B2.i - A2.i); return j => A2.p + sl * (j - A2.i); };
        if (span >= o.geoMinSpan && span <= 2 * o.maxSpan) {
          const up = line(H[0], H.at(-1)), dn = line(L[0], L.at(-1));
          const fit = H.every(x => Math.abs(x.p - up(x.i)) <= tol) && L.every(x => Math.abs(x.p - dn(x.i)) <= tol);
          const i0 = w[0].i, i1 = w[4].i, dU = up(i1) - up(i0), dD = dn(i1) - dn(i0), h0 = up(i0) - dn(i0), h1 = up(i1) - dn(i1);
          const flatU = Math.abs(dU) <= tol, flatD = Math.abs(dD) <= tol;
          if (fit && h0 >= o.minDepthAtr * a && h1 > 0) {
            let kind = null;
            if (flatU && flatD) kind = 'rect';
            else if (h1 < 0.85 * h0) {
              if (flatU && dD > tol) kind = 'asc';
              else if (flatD && dU < -tol) kind = 'desc';
              else if (dU < -tol && dD > tol) kind = 'sym';
              else if (dU < -tol && dD < -tol) kind = 'fallW';
              else if (dU > tol && dD > tol) kind = 'riseW';
            }
            const pts = w.map(P), until = i + Math.max(10, Math.round(span * 0.75));
            const mk = (type, name, d, kd) => arm({ type, name, dir: d, kind: kd, neck: d > 0 ? up : dn, inval: d > 0 ? dn : up, target: null, height: h0, until, pts });
            if (kind === 'rect') { mk('rectUp', 'Rectangle breakout up', 1, 'continuation'); mk('rectDown', 'Rectangle breakout down', -1, 'continuation'); }
            if (kind === 'asc') mk('ascTriangle', 'Ascending triangle', 1, 'continuation');
            if (kind === 'desc') mk('descTriangle', 'Descending triangle', -1, 'continuation');
            if (kind === 'sym') { mk('symTriUp', 'Symmetrical triangle (break up)', 1, 'continuation'); mk('symTriDown', 'Symmetrical triangle (break down)', -1, 'continuation'); }
            if (kind === 'fallW') mk('fallingWedge', 'Falling wedge', 1, 'reversal');
            if (kind === 'riseW') mk('risingWedge', 'Rising wedge', -1, 'reversal');
          }
        }
      }
      // cup and handle / inverse: two rims at about the same level around a rounded base, then a shallow handle
      if (n >= 6) {
        const hd = z, d = z.hi ? -1 : 1, rimR = Z[n - 2];
        for (let q = n - 6; q >= 0; q--) {
          const rimL = Z[q]; if (rimL.hi === hd.hi) continue;
          const inside = Z.slice(q + 1, n - 2); if (inside.length < 3) continue;
          const bottom = d > 0 ? Math.min(...inside.map(x => x.p)) : Math.max(...inside.map(x => x.p)), bi = inside.find(x => x.p === bottom).i;
          const rim = d > 0 ? Math.min(rimL.p, rimR.p) : Math.max(rimL.p, rimR.p), depth = d * (rim - bottom), span = rimR.i - rimL.i;
          if (depth < o.cupDepthAtr * a || span < o.cupMinSpan || span > 2 * o.maxSpan) continue;
          if (Math.abs(rimL.p - rimR.p) > Math.max(tol, 0.15 * depth)) continue;
          if (inside.some(x => d * (x.p - rim) > 0)) continue;           // nothing pokes above the rims
          if ((bi - rimL.i) / span < 0.25 || (bi - rimL.i) / span > 0.75) continue; // rounded, centred base
          const hDepth = d * (rimR.p - hd.p);
          if (hDepth < 0.3 * a || hDepth > 0.5 * depth || hd.i - rimR.i > span / 2) continue;
          const neckP = d > 0 ? Math.max(rimL.p, rimR.p) : Math.min(rimL.p, rimR.p);
          arm({ type: d > 0 ? 'cupHandle' : 'invCupHandle', name: d > 0 ? 'Cup and handle' : 'Inverse cup and handle', dir: d, kind: 'continuation', neck: () => neckP, inval: hd.p, target: neckP + d * depth, until: i + Math.round(span / 2), pts: [P(rimL), P(inside.find(x => x.p === bottom)), P(rimR), P(hd)] });
          break;
        }
      }
      // double top (M) / double bottom (W): X1, T, X2 with X1 ~ X2, preceded by a trend into X1
      if (n >= 4 && !triple) {
        const [p0, x1, t, x2] = Z.slice(-4), d = z.hi ? -1 : 1;
        const depth = d < 0 ? Math.min(x1.p, x2.p) - t.p : t.p - Math.max(x1.p, x2.p);
        const trendIn = d < 0 ? p0.p < t.p : p0.p > t.p;
        if (Math.abs(x1.p - x2.p) <= tol && depth >= o.minDepthAtr * a && x2.i - x1.i >= 6 && x2.i - x1.i <= o.maxSpan && trendIn) {
          const ext = d < 0 ? Math.max(x1.p, x2.p) : Math.min(x1.p, x2.p);
          armed.push({ type: d < 0 ? 'doubleTop' : 'doubleBottom', name: d < 0 ? 'Double top (M)' : 'Double bottom (W)', dir: d, kind: 'reversal', neck: () => t.p, inval: ext, target: t.p + d * depth, until: i + (x2.i - x1.i) + 10, pts: [P(p0), P(x1), P(t), P(x2)] });
        }
      }
      // head and shoulders / inverse: S1, N1, H, N2, S2
      if (n >= 6) {
        const [p0, s1, n1, h, n2, s2] = Z.slice(-6), d = z.hi ? -1 : 1;
        const headOk = d < 0 ? h.p > s1.p + 0.5 * a && h.p > s2.p + 0.5 * a : h.p < s1.p - 0.5 * a && h.p < s2.p - 0.5 * a;
        const height = Math.abs(h.p - (n1.p + n2.p) / 2);
        const shouldersOk = Math.abs(s1.p - s2.p) <= Math.max(1.5 * a, 0.4 * height);
        const neckOk = Math.abs(n1.p - n2.p) <= 0.5 * height && (d < 0 ? Math.min(s1.p, s2.p) > Math.max(n1.p, n2.p) : Math.max(s1.p, s2.p) < Math.min(n1.p, n2.p));
        const trendIn = d < 0 ? p0.p < n1.p : p0.p > n1.p;
        if (headOk && shouldersOk && neckOk && trendIn && height >= o.minDepthAtr * a && s2.i - s1.i <= 2 * o.maxSpan) {
          const sl = (n2.p - n1.p) / (n2.i - n1.i), neck = j => n1.p + sl * (j - n1.i);
          armed.push({ type: d < 0 ? 'headShoulders' : 'invHeadShoulders', name: d < 0 ? 'Head and shoulders' : 'Inverse head and shoulders', dir: d, kind: 'reversal', neck, inval: s2.p, height, until: i + (s2.i - s1.i), pts: [P(p0), P(s1), P(n1), P(h), P(n2), P(s2)] });
        }
      }
    }
    const b = c[i];
    // 2) armed M/W/H&S: confirmed on a close through the neckline, cancelled beyond the last extreme
    for (let j = armed.length - 1; j >= 0; j--) {
      const q = armed[j]; if (!q) continue;
      const nk = q.neck(i), iv = typeof q.inval === 'function' ? q.inval(i) : q.inval;
      if (q.dir < 0 ? b.c < nk : b.c > nk) {
        ev(i, { type: q.type, name: q.name, dir: q.dir, kind: q.kind, level: nk, target: q.target ?? nk + q.dir * q.height, inval: iv, pts: [...q.pts, [b.t, nk]] });
        for (let k2 = armed.length - 1; k2 >= 0; k2--) if (armed[k2] === q || armed[k2].pts === q.pts) armed.splice(k2, 1); // the other side of a range/triangle goes too
        j = Math.min(j, armed.length);
      } else if ((q.dir < 0 ? b.c > iv : b.c < iv) || i > q.until) armed.splice(j, 1);
    }
    // 3) CHoCH: first close against the swing structure
    if (lastH && lastL) {
      if (trend >= 0 && b.c < lastL.p && lastL.i < i) { if (trend > 0) ev(i, { type: 'chochBear', name: 'Change of character (bearish)', dir: -1, kind: 'reversal', level: lastL.p, target: null, pts: [P(lastL), [b.t, lastL.p]] }); trend = -1; }
      else if (trend <= 0 && b.c > lastH.p && lastH.i < i) { if (trend < 0) ev(i, { type: 'chochBull', name: 'Change of character (bullish)', dir: 1, kind: 'reversal', level: lastH.p, target: null, pts: [P(lastH), [b.t, lastH.p]] }); trend = 1; }
    }
    // 4) flags and pennants: impulse pole, tight counter-drift, breakout close
    for (const d of [1, -1]) {
      if (i - lastFlag[d] < 6) continue;
      let hi = -Infinity, lo = Infinity;
      for (let m = 1; m <= o.flagMax && i - m - 1 >= o.flagPoleBars; m++) {
        const cb = c[i - m]; hi = Math.max(hi, cb.h); lo = Math.min(lo, cb.l);
        if (m < o.flagMin) continue;
        const e = i - m - 1, top = d > 0 ? c[e].h : c[e].l, ae = A[e]; if (ae === null) continue;
        if (d > 0 ? hi > top + 0.1 * ae : lo < top - 0.1 * ae) continue; // flag must stay inside the pole's end
        let base = top, bi = e;
        for (let q = e; q >= e - o.flagPoleBars; q--) { const v = d > 0 ? c[q].l : c[q].h; if (d > 0 ? v < base : v > base) { base = v; bi = q; } }
        const pole = d * (top - base);
        if (pole < o.flagPoleAtr * ae || e - bi < 2) continue;
        const retr = d > 0 ? (top - lo) / pole : (hi - top) / pole;
        if (retr > 0.5 || hi - lo > 0.6 * pole) continue;
        if (!(d > 0 ? b.c > hi : b.c < lo)) break; // the smallest valid flag decides
        // shape: pennant if highs fall and lows rise, else flag
        let sx = 0, sh = 0, slw = 0, sxx = 0; const n0 = m;
        for (let q = 0; q < n0; q++) { const x = q - (n0 - 1) / 2, cq = c[i - n0 + q]; sx += x; sh += x * cq.h; slw += x * cq.l; sxx += x * x; }
        const pen = sh / sxx < 0 && slw / sxx > 0;
        const nm = (d > 0 ? 'Bull ' : 'Bear ') + (pen ? 'pennant' : 'flag');
        ev(i, { type: (d > 0 ? 'bull' : 'bear') + (pen ? 'Pennant' : 'Flag'), name: nm, dir: d, kind: 'continuation', level: d > 0 ? hi : lo, target: b.c + d * pole, pts: [[c[bi].t, base], [c[e].t, top], [c[i - m].t, d > 0 ? hi : lo], [b.t, b.c]] });
        lastFlag[d] = i; break;
      }
    }
  }
  return out;
}

// what the patterns say around time t (ms): recent events on the entry TF and 4H
function patternRead(events, t, lookbackMs) {
  const rec = events.filter(e => e.avail <= t && e.avail > t - lookbackMs);
  const bull = rec.filter(e => e.dir > 0), bear = rec.filter(e => e.dir < 0);
  return { rec, bull, bear };
}

function run(entry, opt = {}, htfBase = entry) {
  const o = { ...DEF, ...opt };
  const H4 = htfStructure(resample(htfBase, 4 * 36e5), o.htfPivot);
  const D1 = htfStructure(resample(htfBase, 864e5), o.htfPivot);
  const sw = pivots(entry, o.swingPivot), mi = pivots(entry, o.minorPivot);
  const A = atr(entry);
  const barMs = entry.length > 1 ? Math.min(...entry.slice(1, 40).map((b, k) => b.t - entry[k].t)) : 36e5;
  let PE = [];
  if (o.patternMode && o.patternMode !== 'off') {
    PE = [...patterns(entry, { dur: barMs }).map(e => ({ ...e, tf: 'entry' })), ...patterns(resample(htfBase, 4 * 36e5), { dur: 4 * 36e5 }).map(e => ({ ...e, tf: '4H' }))]
      .filter(e => !e.type.startsWith('choch')).sort((a, b) => a.avail - b.avail);
  }
  const inSession = o.sessionFn || inSessionUTC;
  const trades = [], signals = [];
  let ctx = null;
  const F = { sweeps: 0, bos: 0, biasOk: 0, free: 0, session: 0, notBlocked: 0, news: 0, retrace: 0, discount: 0, target: 0, pattern: 0, filled: 0 };

  let swH = [], swL = [], inH = [], inL = [], minH = null, minL = null, ia = 0, ib = 0, ic = 0, id = 0;
  // pending sweep per side
  let bullSweep = null, bearSweep = null, order = null, pos = null, brokeH = -1, brokeL = -1;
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
    const bias = o.biasMode === 'h4' ? d4.trend : o.biasMode === 'd1' ? dd.trend : (d4.trend === dd.trend ? d4.trend : 0);
    ctx = { t: b.t, price: b.c, d: dd.trend, h4: d4.trend, bias, hi4: d4.hi, lo4: d4.lo, atr: A[i], bullSweep: bullSweep && { ...bullSweep }, bearSweep: bearSweep && { ...bearSweep } };

    const cand = [];
    if (o.model === 'poi') {
      // every break of an internal swing in either direction; the order block is the leg's origin
      if (minH && minH.i < i - 1 && minH.i !== brokeH && b.c > minH.p) { brokeH = minH.i; let lo = Infinity, li = i; for (let j = minH.i; j <= i; j++) if (entry[j].l < lo) { lo = entry[j].l; li = j; } cand.push([1, { lowI: li, low: lo, bos: minH.p, kind: 'Structure' }]); }
      if (minL && minL.i < i - 1 && minL.i !== brokeL && b.c < minL.p) { brokeL = minL.i; let hi = -Infinity, hj = i; for (let j = minL.i; j <= i; j++) if (entry[j].h > hi) { hi = entry[j].h; hj = j; } cand.push([-1, { highI: hj, high: hi, bos: minL.p, kind: 'Structure' }]); }
    } else for (const dir of [1, -1]) {
      const sp = dir > 0 ? bullSweep : bearSweep;
      if (!sp || sp.bos === null) continue;
      if (!(dir > 0 ? b.c > sp.bos : b.c < sp.bos)) continue;
      if (dir > 0) bullSweep = null; else bearSweep = null;
      cand.push([dir, sp]);
    }
    for (const [dir, sp] of cand) {
      F.bos++;
      const C = o.collectAll; // research mode: record every setup with its context, place no orders
      if (!C && !o._nobias && bias !== dir) continue;       // must align with D + 4H
      F.biasOk++;
      if (!C && (pos || order)) continue;
      F.free++;
      if (!C && !inSession(b.t, o.sessions)) continue;      // no illiquid-session setups
      F.session++;
      if (!C && blocked()) continue;
      F.notBlocked++;
      if (!C && o.newsFn && o.newsFn(b.t + barMs)) continue;
      F.news++;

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
      const ent = o.entryMode === 'edge' ? (dir > 0 ? zone.top : zone.bot) : (zone.top + zone.bot) / 2;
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
      if (o.tpMode === 'fixed') tp = ent + dir * o.minRR * risk;
      if (tp === null) continue;
      F.target++;
      let pat = null;
      if (PE.length) {
        const now = b.t + barMs, r = patternRead(PE, now, o.patternLookbackH * 36e5);
        const nm = e => e.name + (e.tf === '4H' ? ' (4H)' : '');
        const uniq = l => [...new Set(l.map(nm))];
        pat = { for: uniq(dir > 0 ? r.bull : r.bear), against: uniq(dir > 0 ? r.bear : r.bull) };
        if (!C && o.patternMode === 'confirm' && !pat.for.length) continue;
        if (!C && o.patternMode === 'veto' && pat.against.length) continue;
      }
      F.pattern++;
      const rr = dir * (tp - ent) / risk;
      const sess = new Date(b.t).getUTCHours() < 12 ? 'London' : 'New York';
      order = { dir, entry: ent, sl, tp, risk, rr, bosI: i, bosT: b.t, src, status: 'pending', validUntil: b.t + (o.orderValidBars + 1) * (b.t - entry[i - 1].t), zoneTop: zone.top, zoneBot: zone.bot, sweepT: entry[k].t, ext, hasFvg: !!fvg, session: sess,
        sweepKind: sp.kind, patterns: pat, tag: sp.kind === 'Structure' ? `BOS + ${src} 50%${fvg ? ' + FVG' : ''}` : `${sp.kind} sweep + BOS + ${src} 50%${fvg ? ' + FVG' : ''}` };
      if (C) { Object.assign(order, { status: 'cand', i, d1: dd.trend, h4: d4.trend, atr: A[i], hi4: d4.hi, lo4: d4.lo, hiD: dd.hi, loD: dd.lo, inSess: inSession(b.t, o.sessions), close: b.c, bosLvl: sp.bos }); signals.push(order); order = null; continue; }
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

// ================= next-24h forecast features (shared by research/forecast.js and the site)
// Made once a day at the close of the 06:00 UTC 1H bar (07:00 UTC = 09:00 South Africa).
// h1 = 1H bars (weekdays), dl = daily bars with .end (default: built from h1).
function forecastSeries(h1, dl) {
  dl = dl || resample(h1, 864e5);
  const ema = (v, n) => { const k = 2 / (n + 1), o = []; let e = v[0]; for (const x of v) { e = x * k + e * (1 - k); o.push(e); } return o; };
  const dA = atr(dl), dC = dl.map(x => x.c), dE20 = ema(dC, 20), dE50 = ema(dC, 50);
  const dR2 = rsi(dl, 2), dR14 = rsi(dl, 14), H4 = htfStructure(resample(h1, 4 * 36e5), 3), D1 = htfStructure(dl, 3);
  const hE200 = ema(h1.map(x => x.c), 200), hR14 = rsi(h1, 14);
  const pats = [...patterns(h1, { dur: 36e5 }), ...patterns(resample(h1, 4 * 36e5), { dur: 4 * 36e5 })].sort((a, b) => a.avail - b.avail);
  const lastIdx = (arr, t) => { let lo = 0, hi = arr.length - 1, a = -1; while (lo <= hi) { const md = (lo + hi) >> 1; if (arr[md].end <= t) { a = md; lo = md + 1; } else hi = md - 1; } return a; };
  return function at(i) {
    if (i < 480) return null;
    const t = h1[i].t + 36e5, di = lastIdx(dl, t); if (di < 60 || !dA[di]) return null;
    const a = dA[di], c = h1[i].c, k4 = lastIdx(H4, t), h4 = k4 >= 0 ? H4[k4] : null, dd = D1[di], pd = dl[di];
    const rng = dl.slice(di - 19, di + 1), hi20 = Math.max(...rng.map(x => x.h)), lo20 = Math.min(...rng.map(x => x.l));
    let ps = 0; for (const e of pats) if (e.avail <= t && e.avail > t - 36 * 36e5) ps += e.dir;
    let sw = 0; for (let j = i - 23; j <= i; j++) { if (h1[j].l < pd.l && h1[j].c > pd.l) sw = 1; if (h1[j].h > pd.h && h1[j].c < pd.h) sw = -1; }
    const avgA = dA.slice(Math.max(1, di - 99), di + 1).filter(Boolean), volR = a / (avgA.reduce((s, x) => s + x, 0) / avgA.length);
    const x = [dd.trend, h4 ? h4.trend : 0, (c - h1[i - 24].c) / a, (c - h1[i - 120].c) / a, (c - h1[i - 480].c) / a,
      (c - hE200[i]) / a, (c - dE20[di]) / a, (dE50[di] - dE50[di - 5]) / a,
      (hR14[i] ?? 50) / 50 - 1, (dR2[di] ?? 50) / 50 - 1, (dR14[di] ?? 50) / 50 - 1,
      (c - pd.l) / Math.max(1e-9, pd.h - pd.l) - 0.5, (c - lo20) / Math.max(1e-9, hi20 - lo20) - 0.5,
      Math.max(-3, Math.min(3, ps)), sw, volR - 1];
    return { x, a, c, t };
  };
}
// model = research/forecast_model.json. Returns the raw model output and the measured
// hit-rate of that output band on unseen years (calibrated), which is what the site shows.
function forecastApply(model, x) {
  const z = x.reduce((s, v, j) => s + Math.max(-5, Math.min(5, (v - model.mu[j]) / model.sd[j])) * model.w[j], model.b), p = 1 / (1 + Math.exp(-z));
  const band = model.calib.find(c => p >= c.lo && p < c.hi) || model.calib.at(-1);
  return { raw: p, up: band.actual, n: band.n };
}

// ================= Daily trend swing (validated in research/grid2.js + trend_swing.js)
// Once a day at 07:00 UTC (09:00 South Africa): if the Daily and 4H structure agree and price is
// on the trend side of the daily EMA20, enter at market in that direction.
// Stop 1.5 x daily ATR, target 3 x daily ATR (2R), close after 5 days if neither is hit.
// One trade at a time per market. Returns all trades and the one still open (if any).
// the daily decision bar: the first 1H bar of the UTC day that starts at or after hourUTC-1
// (= the 06:00 bar on 24-hour data; on a feed that opens at 07:00 it is the 07:00 bar)
function weekdayHoursAfter(t, n) { let u = t; while (n > 0) { u += 36e5; const wd = new Date(u - 1).getUTCDay(); if (wd >= 1 && wd <= 5) n--; } return u; }
function decisionBar(h1, i, hourUTC) {
  const hr = new Date(h1[i].t).getUTCHours(); if (hr < hourUTC - 1) return false;
  const p = h1[i - 1]; return !p || Math.floor(p.t / 864e5) !== Math.floor(h1[i].t / 864e5) || new Date(p.t).getUTCHours() < hourUTC - 1;
}
const TSDEF = { hourUTC: 7, sA: 1.5, tA: 4.5, maxBars: 240, spread: 0 }; // 3R target, 10 trading days (research/swing_exits.js)
function trendSwing(h1, dl, opt = {}) {
  const o = { ...TSDEF, ...opt };
  dl = dl || resample(h1, 864e5);
  const k2 = 2 / 21, e20 = []; let e = dl.length ? dl[0].c : 0; for (const x of dl) { e = x.c * k2 + e * (1 - k2); e20.push(e); }
  const dA = atr(dl), DS = htfStructure(dl, 3), H4 = htfStructure(resample(h1, 4 * 36e5), 3);
  const last = (arr, t) => { let lo = 0, hi = arr.length - 1, a = -1; while (lo <= hi) { const md = (lo + hi) >> 1; if (arr[md].end <= t) { a = md; lo = md + 1; } else hi = md - 1; } return a; };
  const trades = []; let pos = null;
  for (let i = 1; i < h1.length; i++) {
    const b = h1[i];
    if (pos) {
      const d = pos.dir; let ex = null, why = '';
      if (d > 0 ? b.l <= pos.sl : b.h >= pos.sl) { ex = pos.sl; why = 'SL'; } else if (d > 0 ? b.h >= pos.tp : b.l <= pos.tp) { ex = pos.tp; why = 'TP'; } else if (b.t >= pos.until - 36e5) { ex = b.c; why = 'time'; } // 5 trading days by the clock
      if (ex !== null) { trades.push({ ...pos, exit: ex, exitT: b.t, why, r: d * (ex - pos.entry) / pos.risk - o.spread / pos.risk }); pos = null; }
      continue;
    }
    if (!decisionBar(h1, i, o.hourUTC)) continue;
    const t = b.t + 36e5, k = last(dl, t), k4 = last(H4, t); if (k < 30 || !dA[k] || k4 < 0) continue;
    const tr = DS[k].trend;
    if (!tr || tr !== H4[k4].trend || !(tr > 0 ? b.c > e20[k] : b.c < e20[k])) continue;
    const risk = o.sA * dA[k];
    const until = weekdayHoursAfter(t, o.maxBars);
    pos = { dir: tr, i, t, entry: b.c, risk, sl: b.c - tr * risk, tp: b.c + tr * o.tA * dA[k], rr: o.tA / o.sA, until, atrD: dA[k] };
  }
  return { trades, open: pos };
}

const SMC = { DEF, PDEF, run, stats, resample, pivots, htfStructure, patterns, patternRead, rsi, atr, forecastSeries, forecastApply, trendSwing, TSDEF, decisionBar, weekdayHoursAfter };
if (typeof module !== 'undefined' && module.exports) module.exports = SMC; else self.SMC = SMC;
})();
