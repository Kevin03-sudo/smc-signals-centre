// Small, principled tweak search. A tweak only "works" if it helps on most data sets, not one.
const E = require('../engine'), D = require('./data');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 }, H1x = { orderValidBars: 8, sweepToBosBars: 12 };
const sets = [];
{ const from = Date.UTC(2020, 0, 1), h = D.weekdays(D.goldHF('1h')).filter(b => b.t >= from - 120 * 864e5); sets.push(['Gold 20-25', 'XAUUSD', h.filter(b => b.t >= from), h]); }
for (const n of ['US500', 'NAS100']) { const m = D.weekdays(D.idx15(n)), h = E.resample(m, 36e5), f = m[0].t + 120 * 864e5; sets.push([n + ' 21-26', n, h.filter(b => b.t >= f), h]); }
for (const [n, ds] of [['XAUUSD', 'frxXAUUSD'], ['US500', 'OTC_SPC'], ['NAS100', 'OTC_NDX']]) { const h = D.weekdays(D.deriv(ds, 3600)); sets.push(['Deriv ' + n, n, h, h]); }
const grid = [];
for (const biasMode of ['both', 'h4', 'd1']) for (const model of ['sweep', 'poi']) for (const entryMode of ['OB', 'edge']) for (const tpMode of ['nextLiquidity2R', 'fixed']) for (const partialR of [2, 0]) for (const exitOnOpposingBos of [true, false])
  grid.push({ biasMode, model, entryMode, tpMode, partialR, exitOnOpposingBos });
const rows = grid.map(g => {
  const per = sets.map(([n, sym, e, h]) => { const r = E.run(e, { spread: SP[sym], patternMode: 'off', ...H1x, ...g }, h); const s = E.stats(r.trades); const dec = r.signals.filter(x => x.status !== 'pending'); return { n: s.n || 0, r: s.netR || 0, fill: dec.length ? dec.filter(x => x.fillT).length / dec.length : 0 }; });
  return { g, per, tot: per.reduce((a, x) => a + x.r, 0), n: per.reduce((a, x) => a + x.n, 0), pos: per.filter(x => x.r > 0).length, fill: per.reduce((a, x) => a + x.fill, 0) / per.length };
}).sort((a, b) => b.pos - a.pos || b.tot - a.tot);
console.log('sets:', sets.map(s => s[0]).join(' | '));
for (const x of rows.slice(0, 12).concat(rows.filter(r => JSON.stringify(r.g) === JSON.stringify({ biasMode: 'both', model: 'sweep', entryMode: 'OB', tpMode: 'nextLiquidity2R', partialR: 2, exitOnOpposingBos: true })))) console.log(`${x.pos}/6 positive | total ${x.tot.toFixed(1).padStart(6)}R | ${String(x.n).padStart(4)} trades | fill ${(x.fill * 100).toFixed(0)}% | ${Object.values(x.g).join(' ')} | ${x.per.map(p => p.r.toFixed(1)).join(' ')}`);
