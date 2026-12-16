// Honest strategy search. Every variant keeps the plan's principles (structure bias, liquidity
// sweep / BOS, order-block retrace, stop beyond the extreme) and only changes the choices
// the plan leaves open. Variants are RANKED on development data only (gold 2004-2014);
// the chosen one is then checked on data it never saw. Nothing is picked by looking at
// the validation numbers.
//   node research/search.js
const E = require('../engine'), { sets, play } = require('./edge'), fs = require('fs'), path = require('path');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
const S = sets(), data = [];
for (const st of S) {
  const r = E.run(st.e, { spread: 0, patternMode: 'off', collectAll: true, ...st.x }, st.h);
  data.push({ st, sig: r.signals, valid: st.x.orderValidBars || E.DEF.orderValidBars });
}
const BIAS = { plan: s => s.d1 === s.dir && s.h4 === s.dir, h4: s => s.h4 === s.dir, d1: s => s.d1 === s.dir, none: () => true };
const KIND = { any: () => true, liquidity: s => s.sweepKind === 'Liquidity' };
const SESS = { killzones: s => s.inSess, any: () => true };
const STOPS = [1, 1.5, 2], EXITS = ['r1', 'r1_5', 'r2', 'liq'];
const cache = new Map();
function outcomes(d, minStop) {
  const k = d.st.name + minStop; if (cache.has(k)) return cache.get(k);
  const v = d.sig.map(s => {
    let t = s;
    if (s.risk < minStop * s.atr) { const risk = minStop * s.atr, sl = s.entry - s.dir * risk; t = { ...s, risk, sl, rr: s.dir * (s.tp - s.entry) / risk }; }
    if (t.rr < 1) return null;
    return play(d.st.e, t, d.valid, SP[d.st.sym]);
  });
  cache.set(k, v); return v;
}
const res = [];
for (const [bn, bf] of Object.entries(BIAS)) for (const [kn, kf] of Object.entries(KIND)) for (const [sn, sf] of Object.entries(SESS)) for (const ms of STOPS) for (const ex of EXITS) {
  const per = {};
  for (const d of data) {
    const oc = outcomes(d, ms); let n = 0, R = 0;
    d.sig.forEach((s, q) => { if (!bf(s) || !kf(s) || !sf(s)) return; const p = oc[q]; if (!p || !p.filled) return; n++; R += p.res[ex]; });
    per[d.st.name] = { n, R, grp: d.st.grp };
  }
  const sum = g => Object.values(per).filter(x => x.grp === g).reduce((a, x) => ({ n: a.n + x.n, R: a.R + x.R }), { n: 0, R: 0 });
  const dv = sum('dev'), vl = sum('val');
  res.push({ name: `bias=${bn} sweep=${kn} session=${sn} minStop=${ms}ATR exit=${ex}`, dev: dv, val: vl, per, posVal: Object.values(per).filter(x => x.grp === 'val' && x.R > 0).length, nVal: Object.values(per).filter(x => x.grp === 'val').length });
}
const ok = res.filter(r => r.dev.n >= 150);
ok.sort((a, b) => b.dev.R / b.dev.n - a.dev.R / a.dev.n);
const f = x => `${String(x.n).padStart(5)} trades ${(x.R / x.n).toFixed(3).padStart(7)}R avg ${x.R.toFixed(0).padStart(5)}R`;
const out = [];
const say = s => { out.push(s); console.log(s); };
say(`${res.length} variants. Ranked by DEVELOPMENT average R (gold 2004-2014); validation shown alongside.`);
say('rank | variant'.padEnd(78) + '| development                 | validation (unseen)          | val sets positive');
ok.slice(0, 15).forEach((r, i) => say(`${String(i + 1).padStart(4)} | ${r.name.padEnd(71)}| ${f(r.dev)} | ${f(r.val)} | ${r.posVal}/${r.nVal}`));
say('...worst on development:');
ok.slice(-3).forEach(r => say(`     | ${r.name.padEnd(71)}| ${f(r.dev)} | ${f(r.val)} | ${r.posVal}/${r.nVal}`));
// does development ranking predict validation? (Spearman)
const rk = a => { const o = a.map((v, i) => [v, i]).sort((x, y) => x[0] - y[0]), r = []; o.forEach(([, i], k) => r[i] = k); return r; };
const a = rk(ok.map(r => r.dev.R / r.dev.n)), b = rk(ok.map(r => r.val.R / r.val.n)), n = a.length;
const rho = 1 - 6 * a.reduce((s, v, i) => s + (v - b[i]) ** 2, 0) / (n * (n * n - 1));
say(`\nRank correlation development vs validation over ${n} variants: ${rho.toFixed(2)} (1 = development ranking carries over perfectly, 0 = no relation)`);
const best = ok[0];
say(`\nChosen on development: ${best.name}`);
for (const [k, v] of Object.entries(best.per)) say(`  ${k.padEnd(20)} ${v.grp} ${String(v.n).padStart(4)} trades ${v.R.toFixed(1).padStart(6)}R`);
const valBest = [...res].filter(r => r.val.n >= 300).sort((x, y) => y.val.R / y.val.n - x.val.R / x.val.n)[0];
say(`\n(For reference only, NOT used to choose: best variant on validation = ${valBest.name}: ${f(valBest.val)}; on development it made ${f(valBest.dev)})`);
fs.writeFileSync(path.join(__dirname, 'search_output.txt'), out.join('\n') + '\n');
