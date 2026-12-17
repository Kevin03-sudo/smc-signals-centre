// Round 5 (Dec 2026): the same measurement choices as round 3 (TGK_RULES.md section 9; no rule changes), but chosen on
// ALL THREE markets at once instead of gold alone, split by time:
//   development = gold 2004-14, US 500 and NASDAQ 100 from 2021 to the middle of their data
//   unseen      = gold 2015-25, US 500 and NASDAQ 100 from the middle to 2026 (never used for choosing)
// Fixed before running:
//   1. one change at a time; score = the average of the three development sets' avg R per trade (swing stack, after spread)
//   2. greedy: add the changes that raised the score, best first, keeping each only if the score still rises by >= 0.01
//   3. PASS only if the final set is better than the defaults on all three unseen sets AND above zero on all three
//   node research/tgk_round5.js   -> research/tgk_round5_output.txt
const E = require('../engine'), D = require('./data'), fs = require('fs'), path = require('path');
const { evalSet, show } = require('./tgk_improve');
const { OAT } = require('./tgk_round3_opts');
const out = [], say = s => { out.push(s); console.log(s); };
const g = D.weekdays(D.goldHF('1h')), dev = [], test = [];
dev.push({ name: 'Gold 2004-14', sym: 'XAUUSD', h: g.filter(x => x.t < Date.UTC(2015, 0, 1)) });
test.push({ name: 'Gold 2015-25', sym: 'XAUUSD', h: g.filter(x => x.t >= Date.UTC(2014, 6, 1)) });
for (const n of ['US500', 'NAS100']) {
  const h = D.weekdays(E.resample(D.idx15(n), 36e5)), mid = h[Math.floor(h.length / 2)].t;
  dev.push({ name: `${n} 1st half`, sym: n, h: h.filter(x => x.t < mid) });
  test.push({ name: `${n} 2nd half`, sym: n, h: h.filter(x => x.t >= mid - 180 * 864e5) }); // 6 months of warm-up, as gold
}
const score = opt => { const r = dev.map(m => evalSet(m, opt, false)); return { s: r.reduce((a, x) => a + (x.n ? x.avg : 0), 0) / r.length, r }; };
const base = score({});
say(`Development: ${dev.map(m => m.name).join(', ')}. Score = mean avg R per trade.`);
say(`${'as now'.padEnd(34)} score ${base.s.toFixed(4)}  ${base.r.map(show).join(' | ')}`);
const gains = [];
for (const [k, vals] of OAT) for (const v of vals) {
  const x = score({ [k]: v }); gains.push({ k, v, d: x.s - base.s });
  say(`${(k + '=' + JSON.stringify(v)).padEnd(34)} score ${x.s.toFixed(4)} (${x.s - base.s >= 0 ? '+' : ''}${(x.s - base.s).toFixed(4)})`);
  process.stderr.write('.');
}
gains.sort((a, b) => b.d - a.d);
let opt = {}, cur = base.s;
for (const g1 of gains.filter(x => x.d > 0)) {
  if (g1.k in opt) continue;
  const t = { ...opt, [g1.k]: g1.v }, x = score(t);
  if (x.s >= cur + 0.01) { opt = t; cur = x.s; say(`  kept ${g1.k}=${JSON.stringify(g1.v)} -> score ${cur.toFixed(4)}`); }
}
say(`\nChosen on development: ${JSON.stringify(opt)} (score ${base.s.toFixed(4)} -> ${cur.toFixed(4)})`);
say('\nUnseen sets: defaults vs chosen');
let pass = Object.keys(opt).length > 0;
for (const m of test) {
  const a = evalSet(m, {}, false), b = evalSet(m, opt, false);
  if (!(b.n && b.avg > a.avg && b.avg > 0)) pass = false;
  say(`  ${m.name.padEnd(16)} defaults ${show(a)}   chosen ${show(b)}`);
}
say(`\nVERDICT: ${pass ? 'PASS' : 'FAIL'} (rule: better than the defaults and above zero on all three unseen sets)`);
fs.writeFileSync(path.join(__dirname, 'tgk_round5_output.txt'), out.join('\n') + '\n');
