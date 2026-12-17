// Your strategy (tgk.js, every rule unchanged) on three Deriv volatility indices, swing and intraday.
//   node research/vol_indices.js     (data: research/data/vol/<symbol>_<seconds>.json from Deriv's public feed)
// Cost: Deriv's published MINIMUM spread for each index (deriv.com trading specifications, Dec 2026), and 2x it.
// Control: the same rules with the entry at a random price in the same zone (tgk.js `control`), 5 runs.
// These indices trade 24/7, so weekends are kept. Swaps are not included (Deriv lists them per lot per day).
const T = require('../tgk'), fs = require('fs'), path = require('path');
const DIR = path.join(__dirname, 'data', 'vol');
const IDX = [
  { sym: 'R_10', name: 'Volatility 10', minLot: 0.5, margin: '0.02%', lev: '1:5000', spread: 0.188 },
  { sym: '1HZ10V', name: 'Volatility 10 (1s)', minLot: 0.5, margin: '0.02%', lev: '1:5000', spread: 0.38 },
  { sym: '1HZ15V', name: 'Volatility 15 (1s)', minLot: 0.2, margin: '0.03%', lev: '1:3000', spread: 0.919 },
];
const STACK = { swing: { bar: 36e5, mid: 4 * 36e5, top: 864e5, g: 3600 }, intraday: { bar: 9e5, mid: 36e5, top: 4 * 36e5, g: 900 } };
const load = (s, g) => JSON.parse(fs.readFileSync(path.join(DIR, `${s}_${g}.json`))).map(([e, o, h, l, c]) => ({ t: e * 1000, o, h, l, c }));
const avg = a => a.length ? a.reduce((x, y) => x + y, 0) / a.length : NaN;
function stats(sig, h) {
  const f = sig.filter(s => s.status === 'closed'); if (!f.length) return { n: 0 };
  const yrs = (h.at(-1).t - h[0].t) / (365.25 * 864e5); let eq = 0, pk = 0, dd = 0;
  for (const s of [...f].sort((a, b) => a.exitT - b.exitT)) { eq += s.r; pk = Math.max(pk, eq); dd = Math.max(dd, pk - eq); }
  return { n: f.length, avg: avg(f.map(s => s.r)), win: f.filter(s => s.r > 0).length / f.length, perYr: f.reduce((x, s) => x + s.r, 0) / yrs, maxDD: dd,
    hold: avg(f.map(s => (s.exitT - (s.fillT || s.bosT)) / 36e5)), stopPct: avg(f.map(s => s.risk / s.entry * 100)) };
}
const fmt = x => !x.n ? '–' : `${x.avg >= 0 ? '+' : ''}${x.avg.toFixed(3)}R x${x.n} w${Math.round(100 * x.win)}% ${x.perYr >= 0 ? '+' : ''}${x.perYr.toFixed(1)}R/yr dd${x.maxDD.toFixed(0)}R`;

if (require.main === module) {
  const out = [], say = s => { out.push(s); console.log(s); }, J = {};
  say('Your strategy on Deriv volatility indices. Average R per closed trade after spread, trades, win %, R per year, max drawdown.');
  for (const ix of IDX) {
    J[ix.name] = { spec: ix };
    say(`\n== ${ix.name} (${ix.sym})  min lot ${ix.minLot}, margin ${ix.margin}, leverage up to ${ix.lev}, min spread ${ix.spread}`);
    for (const hz of ['swing', 'intraday']) {
      const st = STACK[hz]; let h; try { h = load(ix.sym, st.g); } catch (e) { say(`  ${hz}: no data`); continue; }
      const span = `${new Date(h[0].t).toISOString().slice(0, 10)} to ${new Date(h.at(-1).t).toISOString().slice(0, 10)}, ${h.length} candles`;
      const run = o => T.tgk(h, { bar: st.bar, mid: st.mid, top: st.top, ...o }).signals;
      const base = run({ spread: ix.spread }), s1 = stats(base, h);
      const s0 = stats(run({ spread: 0 }), h), s2 = stats(run({ spread: 2 * ix.spread }), h);
      const half = h[Math.floor(h.length / 2)].t, a = stats(base.filter(s => s.bosT < half), h.filter(c => c.t < half)), b = stats(base.filter(s => s.bosT >= half), h.filter(c => c.t >= half));
      const ctl = []; for (let k = 0; k < 5; k++) { const r = stats(run({ spread: ix.spread, control: true }), h); if (r.n) ctl.push(r.avg); }
      say(`  ${hz.toUpperCase()}  (${span})`);
      say(`    min spread        ${fmt(s1)}   typical stop ${s1.stopPct?.toFixed(3)}% of price, held ${s1.hold?.toFixed(1)} h`);
      say(`    no spread         ${fmt(s0)}`);
      say(`    2x spread         ${fmt(s2)}`);
      say(`    first half        ${fmt(a)}`);
      say(`    second half       ${fmt(b)}`);
      say(`    random entries    ${ctl.length ? (avg(ctl) >= 0 ? '+' : '') + avg(ctl).toFixed(3) + 'R avg of ' + ctl.length + ' runs (' + ctl.map(x => x.toFixed(3)).join(', ') + ')' : '–'}`);
      const kinds = {}; for (const s of base.filter(x => x.status === 'closed')) (kinds[s.kind] ||= []).push(s.r);
      say('    by kind           ' + Object.entries(kinds).sort((x, y) => y[1].length - x[1].length).map(([k, r]) => `${k} ${avg(r) >= 0 ? '+' : ''}${avg(r).toFixed(2)} x${r.length}`).join(' · '));
      J[ix.name][hz] = { span, minSpread: s1, noSpread: s0, twoSpread: s2, firstHalf: a, secondHalf: b, random: avg(ctl) };
    }
  }
  fs.writeFileSync(path.join(__dirname, 'vol_indices_output.txt'), out.join('\n') + '\n');
  fs.writeFileSync(path.join(__dirname, 'vol_indices_results.json'), JSON.stringify(J, null, 1) + '\n');
}
