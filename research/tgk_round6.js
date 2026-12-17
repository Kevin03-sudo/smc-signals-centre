// Round 6 (Dec 2026): learn from rounds 3-5. Round 5 showed the markets want different settings (the indices
// gained from a 4R target, gold lost). So here each market gets its own settings, chosen on its own first part only.
// Same measurement choices as before (TGK_RULES.md section 9; no rule changes).
//   development = gold 2004-14 | US 500 first half | NASDAQ 100 first half
//   unseen      = gold 2015-25 | US 500 second half | NASDAQ 100 second half (never used for choosing)
// Fixed before running:
//   1. one change at a time on that market's development set; score = avg R per trade (swing stack, after spread), >= 150 trades
//   2. greedy: add the changes that raised the score, best first, keeping each only if it still rises by >= 0.01
//   3. a market PASSES only if its chosen settings beat the defaults AND are above zero on its unseen set,
//      with profit factor >= 1.05 and >= 100 unseen trades. Only passing markets get new settings.
//   node research/tgk_round6.js <XAUUSD|US500|NAS100>   -> research/tgk_round6_<market>.txt
const E = require('../engine'), D = require('./data'), fs = require('fs'), path = require('path');
const { evalSet, show } = require('./tgk_improve');
const { OAT } = require('./tgk_round3_opts');
const M = process.argv[2] || 'XAUUSD';
const out = [], say = s => { out.push(s); console.log(s); };
let dev, test;
if (M === 'XAUUSD') {
  const g = D.weekdays(D.goldHF('1h'));
  dev = { name: 'Gold 2004-14', sym: M, h: g.filter(x => x.t < Date.UTC(2015, 0, 1)) };
  test = { name: 'Gold 2015-25', sym: M, h: g.filter(x => x.t >= Date.UTC(2014, 6, 1)) };
} else {
  const h = D.weekdays(E.resample(D.idx15(M), 36e5)), mid = h[Math.floor(h.length / 2)].t;
  dev = { name: `${M} 1st half`, sym: M, h: h.filter(x => x.t < mid) };
  test = { name: `${M} 2nd half`, sym: M, h: h.filter(x => x.t >= mid - 180 * 864e5) };
}
const score = opt => { const r = evalSet(dev, opt, false); return { s: r.n >= 150 ? r.avg : -9, r }; };
const base = score({});
say(`Market ${M}. Development: ${dev.name}. Score = avg R per trade (min 150 trades).`);
say(`${'as now'.padEnd(34)} ${base.s.toFixed(4)}  ${show(base.r)}`);
const gains = [];
for (const [k, vals] of OAT) for (const v of vals) {
  const x = score({ [k]: v }); gains.push({ k, v, d: x.s - base.s });
  say(`${(k + '=' + JSON.stringify(v)).padEnd(34)} ${x.s.toFixed(4)} (${x.s - base.s >= 0 ? '+' : ''}${(x.s - base.s).toFixed(4)})  n=${x.r.n}`);
}
gains.sort((a, b) => b.d - a.d);
let opt = {}, cur = base.s;
for (const g1 of gains.filter(x => x.d > 0)) {
  if (g1.k in opt) continue;
  const t = { ...opt, [g1.k]: g1.v }, x = score(t);
  if (x.s >= cur + 0.01) { opt = t; cur = x.s; say(`  kept ${g1.k}=${JSON.stringify(g1.v)} -> ${cur.toFixed(4)}`); }
}
say(`\nChosen on development: ${JSON.stringify(opt)} (${base.s.toFixed(4)} -> ${cur.toFixed(4)})`);
const a = evalSet(test, {}, false), b = evalSet(test, opt, false);
say(`Unseen ${test.name}: defaults ${show(a)}`);
say(`Unseen ${test.name}: chosen   ${show(b)}`);
const pass = Object.keys(opt).length > 0 && b.n >= 100 && b.avg > a.avg && b.avg > 0 && b.pf >= 1.05;
say(`\nVERDICT ${M}: ${pass ? 'PASS' : 'FAIL'} (rule: beats defaults, above zero, profit factor >= 1.05, >= 100 trades, on the unseen set)`);
fs.writeFileSync(path.join(__dirname, `tgk_round6_${M}.txt`), out.join('\n') + '\n');
