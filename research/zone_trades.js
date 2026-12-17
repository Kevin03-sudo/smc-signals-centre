// Zone study (Dec 2026). User: "check why trades aren't executed at the different zones (order block and all the others),
// check what happens when trades are executed there, and add it if it is profitable."
// Every zone (POI) the strategy finds, all 7 types on H1, H4 and Daily, is traded once by the same entry/stop/target
// conventions the EA already uses; nothing else decides:
//   entry  = the strategy's entry for that zone type (near edge for FVG, shadow, hidden, liquidity grab, range OB; else 50%)
//   stop   = 0.1 1H-ATR beyond the zone's far edge;  target = 2R (your plan's minimum);  spread paid
//   order  = placed when the zone is complete, cancelled when the zone is liquidated or after 120 1H candles
//   trade  = closed at stop, target, or after 240 1H candles;  if a candle touches entry and stop, it counts as a loss
//   skipped: stops under 6 spreads (as the EA)
// Also counted: how many zones price came back to, and how many the strategy itself traded.
// Fixed BEFORE running: a group (zone type x timeframe, all of them or only those with the Daily trend) is worth adding
// only if its average R after spread is above zero on gold 2004-14 (>= 100 trades) AND on each of gold 2015-25,
// US 500 2021-26 and NASDAQ 100 2021-26 (>= 30 trades each). The Deriv year is shown, not used.
//   node research/zone_trades.js   -> research/zone_trades_output.txt
const E = require('../engine'), T = require('../tgk'), fs = require('fs'), path = require('path');
const { markets, SP } = require('./tgk_test');
const out = [], say = s => { out.push(s); console.log(s); };
const TYPES = ['orderBlock', 'breaker', 'rangeOB', 'shadow', 'hidden', 'liqGrab', 'fvg'];
const NAME = { orderBlock: 'Order block', breaker: 'Breaker block', rangeOB: 'Range order block', shadow: 'Shadow block', hidden: 'Hidden POI', liqGrab: 'Liquidity grab', fvg: 'Fair value gap' };
const EDGE = new Set(T.TGKDEF.edgeTypes);
const last = (arr, t) => { let lo = 0, hi = arr.length - 1, a = -1; while (lo <= hi) { const m = (lo + hi) >> 1; if (arr[m].end <= t) { a = m; lo = m + 1; } else hi = m - 1; } return a; };
function study(m) {
  const h = m.h, sp = SP[m.sym], A = E.atr(h), r = T.tgk(h, { spread: sp });
  const used = new Set(r.signals.filter(s => s.poi && s.status !== 'pending').map(s => s.poi));
  const { dl, SD } = r.struct, rows = [];
  const idxAt = t => { let lo = 0, hi = h.length - 1, a = h.length; while (lo <= hi) { const md = (lo + hi) >> 1; if (h[md].t >= t) { a = md; hi = md - 1; } else lo = md + 1; } return a; };
  for (const [tf, list] of [['H1', r.pois.H1], ['H4', r.pois.H4], ['D1', r.pois.D1]]) for (const p of list) {
    const i0 = idxAt(p.avail); if (i0 >= h.length - 1 || !A[i0]) continue;
    const d = p.dir, far = d > 0 ? p.bot : p.top;
    const entry = EDGE.has(p.type) ? (d > 0 ? p.top : p.bot) : p.bot + (p.top - p.bot) * 0.5;
    const sl = far - d * 0.1 * A[i0], risk = Math.abs(entry - sl), tp = entry + d * 2 * risk;
    const row = { tf, type: p.type, dir: d, used: used.has(p), touched: false, res: null };
    rows.push(row);
    if (risk < 6 * sp || risk <= 0) { row.skip = true; continue; }
    let fi = -1;
    for (let j = i0; j < Math.min(h.length, i0 + 120); j++) {
      if (h[j].t >= p.dead) break;
      if (d > 0 ? h[j].l <= entry : h[j].h >= entry) { fi = j; break; }
    }
    if (fi < 0) continue;
    row.touched = true;
    const k = last(dl, h[fi].t); row.withTrend = k >= 0 && SD[k].trend === d;
    let ex = null, j = fi;
    if (d > 0 ? h[fi].l <= sl : h[fi].h >= sl) ex = sl;
    for (j = fi + 1; ex === null && j < h.length; j++) {
      const b = h[j];
      if (d > 0 ? b.l <= sl : b.h >= sl) ex = sl;
      else if (d > 0 ? b.h >= tp : b.l <= tp) ex = tp;
      else if (j - fi >= 240) ex = b.c;
    }
    if (ex === null) continue;
    row.res = d * (ex - entry) / risk - sp / risk;
  }
  return rows;
}
const M = markets(), R = M.map(m => { const t0 = Date.now(), x = study(m); process.stderr.write(`${m.name} ${((Date.now() - t0) / 1000).toFixed(0)}s\n`); return x; });
const pct = (a, b) => b ? `${Math.round(100 * a / b)}%` : '–';
say('1) Why most zones are not traded: how many zones there were, how many price came back to, and how many the strategy traded');
say('   ' + 'set'.padEnd(20) + 'zones'.padStart(8) + 'came back'.padStart(12) + 'strategy traded'.padStart(18));
M.forEach((m, k) => { const z = R[k]; say('   ' + m.name.padEnd(20) + String(z.length).padStart(8) + pct(z.filter(x => x.touched).length, z.length).padStart(12) + pct(z.filter(x => x.used).length, z.length).padStart(18)); });
say('\n2) Trading every zone once (entry, stop, 2R target as above). Avg R per trade after spread, trades, win %');
const fmt = a => a.length ? `${(a.reduce((x, y) => x + y, 0) / a.length >= 0 ? '+' : '')}${(a.reduce((x, y) => x + y, 0) / a.length).toFixed(3)} x${a.length} w${Math.round(100 * a.filter(x => x > 0).length / a.length)}%` : '–';
const groups = [];
for (const tf of ['H1', 'H4', 'D1']) for (const ty of TYPES) for (const tr of [false, true]) groups.push({ name: `${tf} ${NAME[ty]}${tr ? ', with Daily trend' : ''}`, f: x => x.tf === tf && x.type === ty && (!tr || x.withTrend) });
groups.unshift({ name: 'every zone', f: () => true }, { name: 'every zone, with Daily trend', f: x => x.withTrend });
say('   ' + 'zones traded'.padEnd(40) + M.map(m => m.name.padStart(24)).join(''));
const verdict = [];
for (const g of groups) {
  const res = R.map(z => z.filter(x => x.res !== null && g.f(x)).map(x => x.res));
  say('   ' + g.name.padEnd(40) + res.map(a => fmt(a).padStart(24)).join(''));
  const av = a => a.reduce((x, y) => x + y, 0) / a.length;
  const ok = res[0].length >= 100 && av(res[0]) > 0 && [1, 2, 3].every(k => res[k].length >= 30 && av(res[k]) > 0);
  if (ok) verdict.push(g.name);
}
say('\n3) Worth adding (rule fixed before running: above zero on gold 2004-14 with 100+ trades AND on gold 2015-25, US 500, NASDAQ 100 with 30+ each):');
say(verdict.length ? verdict.map(v => '   ' + v).join('\n') : '   none');
fs.writeFileSync(path.join(__dirname, 'zone_trades_output.txt'), out.join('\n') + '\n');
