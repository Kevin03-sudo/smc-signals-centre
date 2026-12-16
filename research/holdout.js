// Out-of-sample check of the tweak chosen by tweak_grid.js, on data it was NOT chosen on.
const E = require('../engine'), D = require('./data');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 }, H1x = { orderValidBars: 8, sweepToBosBars: 12 };
const PICK = { biasMode: 'both', model: 'poi', entryMode: 'edge', tpMode: 'nextLiquidity2R', partialR: 2, exitOnOpposingBos: false };
const ORIG = { biasMode: 'both', model: 'sweep' };
const g1 = D.weekdays(D.goldHF('1h')), g15 = D.weekdays(D.goldHF('15m'));
const sets = [];
for (const [a, b] of [[2010, 2014], [2015, 2019]]) { const f = Date.UTC(a, 0, 1), t = Date.UTC(b + 1, 0, 1), h = g1.filter(x => x.t >= f - 120 * 864e5 && x.t < t); sets.push([`Gold 1H ${a}-${b}`, 'XAUUSD', h.filter(x => x.t >= f), h, H1x]); sets.push([`Gold 15M ${a}-${b}`, 'XAUUSD', g15.filter(x => x.t >= f && x.t < t), h, {}]); }
{ const f = Date.UTC(2020, 0, 1), h = g1.filter(x => x.t >= f - 120 * 864e5); sets.push(['Gold 15M 2020-2025', 'XAUUSD', g15.filter(x => x.t >= f), h, {}]); }
for (const n of ['US500', 'NAS100']) { const m = D.weekdays(D.idx15(n)), h = E.resample(m, 36e5), f = m[0].t + 120 * 864e5; sets.push([`${n} 15M 2021-2026`, n, m.filter(x => x.t >= f), h, {}]); }
for (const [n, ds] of [['XAUUSD', 'frxXAUUSD'], ['US500', 'OTC_SPC'], ['NAS100', 'OTC_NDX']]) { const h = D.weekdays(D.deriv(ds, 3600)), m = D.weekdays(D.deriv(ds, 900)); sets.push([`Deriv ${n} 15M`, n, m.filter(x => x.t >= h[0].t + 60 * 864e5), h, {}]); }
const f = s => s.n ? `${String(s.n).padStart(4)} trades, win ${(s.winRate * 100).toFixed(0).padStart(2)}%, ${s.netR.toFixed(1).padStart(6)}R, PF ${s.pf.toFixed(2)}` : '0 trades';
let tp = 0, to = 0, pp = 0;
for (const [n, sym, e, h, x] of sets) {
  const a = E.stats(E.run(e, { spread: SP[sym], patternMode: 'off', ...x, ...ORIG }, h).trades), b = E.stats(E.run(e, { spread: SP[sym], patternMode: 'off', ...x, ...PICK }, h).trades);
  to += a.netR || 0; tp += b.netR || 0; if ((b.netR || 0) > 0) pp++;
  console.log(n.padEnd(22), '| original:', f(a).padEnd(44), '| tweaked:', f(b));
}
console.log(`\nTotals: original ${to.toFixed(1)}R, tweaked ${tp.toFixed(1)}R; tweaked positive on ${pp} of ${sets.length} held-out sets`);
