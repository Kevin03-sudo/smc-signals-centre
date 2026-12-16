// Your plan's exit rules applied to the Daily trend swing (same entries as the site):
// partial at 1R + break-even, trailing stops, close on an opposing 4H BOS, wider targets.
// Chosen on DEVELOPMENT (gold 2004-14), kept only if better on every validation set too.
//   node research/swing_exits.js
const E = require('../engine'), D = require('./data'), fs = require('fs'), path = require('path');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
function markets() {
  const g = D.weekdays(D.goldHF('1h')), M = [];
  M.push({ name: 'Gold 2004-14', sym: 'XAUUSD', h: g.filter(x => x.t < Date.UTC(2015, 0, 1)) });
  M.push({ name: 'Gold 2015-25', sym: 'XAUUSD', h: g.filter(x => x.t >= Date.UTC(2014, 6, 1)) });
  for (const n of ['US500', 'NAS100']) M.push({ name: `${n} 2021-26`, sym: n, h: D.weekdays(E.resample(D.idx15(n), 36e5)) });
  for (const [n, ds] of [['XAUUSD', 'frxXAUUSD'], ['US500', 'OTC_SPC'], ['NAS100', 'OTC_NDX']]) M.push({ name: `Deriv ${n}`, sym: n, h: D.weekdays(D.deriv(ds, 3600)) });
  return M;
}
const ema = (v, n) => { const k = 2 / (n + 1), o = []; let e = v[0]; for (const x of v) { e = x * k + e * (1 - k); o.push(e); } return o; };
// exit variants. R = 1.5 daily ATR (the stop). Units below in R.
const V = {
  'base: SL 1R, TP 2R, 5 days (live rule)':            { tp: 2, days: 120 },
  'break-even at 1R, TP 2R, 5 days':                  { tp: 2, days: 120, be: 1 },
  'half off at 1R + break-even, rest TP 2R, 5 days':  { tp: 2, days: 120, part: 1 },
  'half off at 1R + BE, rest TP 3R, 10 days':         { tp: 3, days: 240, part: 1 },
  'half off at 1R, trail rest 1R behind best, 10 days': { tp: 99, days: 240, part: 1, trail: 1 },
  'trail 1R behind best from the start, 10 days':     { tp: 99, days: 240, trail: 1 },
  'TP 2R, also close on opposing 4H BOS, 5 days':     { tp: 2, days: 120, bos4: true },
  'TP 3R, 10 days':                                   { tp: 3, days: 240 },
  'TP 1.5R, 5 days':                                  { tp: 1.5, days: 120 },
};
function run(h, v, spread) {
  const dl = E.resample(h, 864e5), dA = E.atr(dl), DS = E.htfStructure(dl, 3), h4 = E.resample(h, 4 * 36e5), H4 = E.htfStructure(h4, 3), e20 = ema(dl.map(x => x.c), 20);
  const { ph, pl } = E.pivots(h4, 3);
  const last = (arr, t) => { let lo = 0, hi = arr.length - 1, a = -1; while (lo <= hi) { const md = (lo + hi) >> 1; if (arr[md].end <= t) { a = md; lo = md + 1; } else hi = md - 1; } return a; };
  const swingBefore = (P, t) => { let r = null; for (const x of P) { if (h4[x.conf].end > t) break; r = x; } return r; };
  const T = []; let pos = null;
  for (let i = 1; i < h.length; i++) {
    const b = h[i];
    if (pos) {
      const d = pos.dir, R = pos.R; let done = false;
      const adv = d > 0 ? b.l : b.h, fav = d > 0 ? b.h : b.l;
      // stop first (worst case)
      if (d > 0 ? adv <= pos.sl : adv >= pos.sl) { pos.bank += pos.size * d * (pos.sl - pos.e) / R; done = true; }
      else {
        if (v.part && !pos.parted && d * (fav - pos.e) >= v.part * R) { pos.bank += 0.5 * v.part; pos.size = 0.5; pos.parted = true; pos.sl = Math.max(d * pos.sl, d * pos.e) * d; }
        if (v.be && d * (fav - pos.e) >= v.be * R) pos.sl = d > 0 ? Math.max(pos.sl, pos.e) : Math.min(pos.sl, pos.e);
        if (d > 0 ? fav >= pos.tp : fav <= pos.tp) { pos.bank += pos.size * d * (pos.tp - pos.e) / R; done = true; }
        else {
          pos.best = d > 0 ? Math.max(pos.best, b.c) : Math.min(pos.best, b.c);
          if (v.trail && (!v.part || pos.parted)) { const ts = pos.best - d * v.trail * R; pos.sl = d > 0 ? Math.max(pos.sl, ts) : Math.min(pos.sl, ts); }
          if (v.bos4) { const sw = d > 0 ? swingBefore(pl, b.t + 36e5) : swingBefore(ph, b.t + 36e5); if (sw && h4[sw.i].t > pos.t && (d > 0 ? b.c < sw.p : b.c > sw.p)) { pos.bank += pos.size * d * (b.c - pos.e) / R; done = true; } }
          if (!done && b.t >= pos.until - 36e5) { pos.bank += pos.size * d * (b.c - pos.e) / R; done = true; }
        }
      }
      if (done) { T.push({ t: pos.t, r: pos.bank - pos.cost / R }); pos = null; }
      continue;
    }
    if (!E.decisionBar(h, i, 7)) continue;
    const t = b.t + 36e5, k = last(dl, t), k4 = last(H4, t); if (k < 30 || !dA[k] || k4 < 0) continue;
    let dir = 0;
    if (DS[k].trend && DS[k].trend === H4[k4].trend && (DS[k].trend > 0 ? b.c > e20[k] : b.c < e20[k])) dir = DS[k].trend;
    if (!dir) continue;
    const R = 1.5 * dA[k];
    pos = { dir, t, until: E.weekdayHoursAfter(t, v.days), e: b.c, R, sl: b.c - dir * R, tp: b.c + dir * v.tp * R, cost: spread, bank: 0, size: 1, best: b.c };
  }
  return T;
}
const st = T => { let eq = 0, pk = 0, dd = 0; for (const x of T) { eq += x.r; pk = Math.max(pk, eq); dd = Math.max(dd, pk - eq); } return { n: T.length, avg: eq / (T.length || 1), R: eq, dd, win: T.filter(x => x.r > 0).length / (T.length || 1) }; };
const out = [], say = s => { out.push(s); console.log(s); }, M = markets(), res = {};
say('Average R per trade after spread (trades) | total R | worst drawdown R. Gold 2004-14 = development, the rest is unseen.');
say('exit'.padEnd(52) + M.map(m => m.name.padStart(24)).join(''));
for (const [vn, v] of Object.entries(V)) {
  res[vn] = {};
  say(vn.padEnd(52) + M.map(m => { const s = st(run(m.h, v, SP[m.sym])); res[vn][m.name] = s; return `${s.avg >= 0 ? '+' : ''}${s.avg.toFixed(3)} x${s.n} dd${s.dd.toFixed(0)}`.padStart(24); }).join(''));
}
// check: base variant must equal the engine's trendSwing
for (const m of M) { const a = run(m.h, V['base: SL 1R, TP 2R, 5 days (live rule)'], SP[m.sym]), b = E.trendSwing(m.h, null, { spread: SP[m.sym] }).trades; say(`engine check ${m.name}: ${a.length === b.length && a.every((x, i) => Math.abs(x.r - b[i].r) < 1e-9) ? 'identical' : 'DIFFERENT'}`); }
fs.writeFileSync(path.join(__dirname, 'swing_exits_output.txt'), out.join('\n') + '\n');
fs.writeFileSync(path.join(__dirname, 'swing_exits_results.json'), JSON.stringify(res, null, 1));
