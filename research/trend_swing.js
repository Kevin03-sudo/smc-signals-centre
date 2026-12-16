// Realistic check of the versions that passed grid2.js: one trade at a time per market,
// spread paid, no overlapping positions. Also run at other entry hours as a robustness check
// (the rule was found at 07:00 UTC; it should not depend on that exact hour).
//   node research/trend_swing.js
const E = require('../engine'), fs = require('fs'), path = require('path');
const { markets } = require('./hypotheses');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
const ema = (v, n) => { const k = 2 / (n + 1), o = []; let e = v[0]; for (const x of v) { e = x * k + e * (1 - k); o.push(e); } return o; };
const RULES = {
  'Trend swing: D1+4H agree, price on trend side of EMA20, SL1/TP2, 48h': { dir: 'both', sA: 1, tA: 2, mb: 48 },
  'Same, SL1.5/TP3, 5 days': { dir: 'both', sA: 1.5, tA: 3, mb: 120 },
  'Live rule (Dec 2026): SL1.5/TP4.5 (3R), 10 days': { dir: 'both', sA: 1.5, tA: 4.5, mb: 240 },
  'Buys only: price above EMA20, SL1.5/TP3, 5 days': { dir: 'long', sA: 1.5, tA: 3, mb: 120 },
};
function runRule(h, r, hourUTC, spread = 0) {
  const dl = E.resample(h, 864e5), dA = E.atr(dl), DS = E.htfStructure(dl, 3), H4 = E.htfStructure(E.resample(h, 4 * 36e5), 3), e20 = ema(dl.map(x => x.c), 20);
  const last = (arr, t) => { let lo = 0, hi = arr.length - 1, a = -1; while (lo <= hi) { const md = (lo + hi) >> 1; if (arr[md].end <= t) { a = md; lo = md + 1; } else hi = md - 1; } return a; };
  const T = []; let pos = null;
  for (let i = 1; i < h.length; i++) {
    const b = h[i];
    if (pos) {
      const d = pos.dir; let ex = null;
      if (d > 0 ? b.l <= pos.sl : b.h >= pos.sl) ex = pos.sl; else if (d > 0 ? b.h >= pos.tp : b.l <= pos.tp) ex = pos.tp; else if (b.t >= pos.until - 36e5) ex = b.c; // r.mb trading hours by the clock
      if (ex !== null) { T.push({ t: pos.t, r: d * (ex - pos.e) / pos.R - pos.cost / pos.R }); pos = null; }
      continue;
    }
    if (!E.decisionBar(h, i, hourUTC)) continue; // first bar of the day at/after hourUTC-1
    const t = b.t + 36e5, k = last(dl, t), k4 = last(H4, t); if (k < 30 || !dA[k] || k4 < 0) continue;
    let dir = 0;
    if (r.dir === 'long') dir = b.c > e20[k] ? 1 : 0;
    else if (DS[k].trend && DS[k].trend === H4[k4].trend && (DS[k].trend > 0 ? b.c > e20[k] : b.c < e20[k])) dir = DS[k].trend;
    if (!dir) continue;
    const R = r.sA * dA[k]; pos = { dir, i, t, until: E.weekdayHoursAfter(t, r.mb), e: b.c, R, sl: b.c - dir * R, tp: b.c + dir * r.tA * dA[k], cost: spread };
  }
  return T;
}
const st = T => { const n = T.length; if (!n) return null; let eq = 0, pk = 0, dd = 0, ls = 0, mls = 0; for (const x of T) { eq += x.r; pk = Math.max(pk, eq); dd = Math.max(dd, pk - eq); ls = x.r < 0 ? ls + 1 : 0; mls = Math.max(mls, ls); }
  const yrs = (T.at(-1).t - T[0].t) / (365.25 * 864e5) || 1; return { n, win: T.filter(x => x.r > 0).length / n, R: eq, avg: eq / n, dd, mls, perYear: n / yrs, Ryear: eq / yrs }; };
const out = [], say = s => { out.push(s); console.log(s); }, results = {};
const M = markets();
for (const [rn, r] of Object.entries(RULES)) {
  say(`\n=== ${rn}`);
  for (const hr of [7, 8, 13]) {
    let line = `  entry ${String(hr).padStart(2, '0')}:00 UTC | `;
    for (const m of M) { const s = st(runRule(m.h, r, hr, SP[m.sym])); line += s ? `${m.name} ${s.avg >= 0 ? '+' : ''}${s.avg.toFixed(3)}R x${s.n} | ` : `${m.name} – | `; if (hr === 7 && s) (results[rn] ||= {})[m.name] = s; }
    say(line);
  }
  for (const [mn, s] of Object.entries(results[rn])) say(`    07:00 ${mn.padEnd(15)} ${String(s.n).padStart(4)} trades (${s.perYear.toFixed(0)}/yr) win ${(s.win * 100).toFixed(0)}% total ${s.R.toFixed(1).padStart(6)}R (${s.Ryear.toFixed(1)}R/yr) worst drawdown ${s.dd.toFixed(1)}R, longest losing run ${s.mls}`);
}
fs.writeFileSync(path.join(__dirname, 'trend_swing_output.txt'), out.join('\n') + '\n');
fs.writeFileSync(path.join(__dirname, 'trend_swing_results.json'), JSON.stringify(results, null, 1));
module.exports = { runRule, RULES, st };
// cross-check: the engine version the site runs must give the same trades as this script
if (require.main === module) {
  for (const m of markets()) {
    const a = runRule(m.h, RULES['Live rule (Dec 2026): SL1.5/TP4.5 (3R), 10 days'], 7, SP[m.sym]), b = E.trendSwing(m.h, null, { spread: SP[m.sym] }).trades;
    const same = a.length === b.length && a.every((x, i) => Math.abs(x.r - b[i].r) < 1e-9);
    console.log(`engine check ${m.name}: ${same ? 'identical' : 'DIFFERENT'} (${a.length} vs ${b.length})`);
  }
}
