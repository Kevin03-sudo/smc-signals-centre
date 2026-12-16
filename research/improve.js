// Full-engine check (one trade at a time, daily limits, spread) of the changes that looked
// better on BOTH development and validation in edge.js / search.js. Development = gold 2004-14.
//   node research/improve.js
const E = require('../engine'), { sets } = require('./edge'), fs = require('fs'), path = require('path');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
const V = {
  'Original plan': {},
  'Stop at least 2 ATR': { minStopAtr: 2 },
  'Real liquidity sweeps only': { sweepInducement: false },
  'Both changes': { minStopAtr: 2, sweepInducement: false },
  'Both + 4H bias only': { minStopAtr: 2, sweepInducement: false, biasMode: 'h4' },
};
const out = [], say = s => { out.push(s); console.log(s); }, tot = {};
const f = s => s.n ? `${String(s.n).padStart(4)} tr ${(s.winRate * 100).toFixed(0).padStart(2)}% ${s.netR.toFixed(1).padStart(6)}R` : '   0 trades       ';
say('set'.padEnd(20) + Object.keys(V).map(k => k.slice(0, 22).padStart(24)).join(''));
for (const st of sets()) {
  const cells = [];
  for (const [k, v] of Object.entries(V)) {
    const s = E.stats(E.run(st.e, { spread: SP[st.sym], patternMode: 'off', ...st.x, ...v }, st.h).trades);
    const key = st.grp + '|' + k; tot[key] = tot[key] || { n: 0, R: 0, pos: 0, sets: 0 }; tot[key].n += s.n || 0; tot[key].R += s.netR || 0; tot[key].sets++; if ((s.netR || 0) > 0) tot[key].pos++;
    cells.push(f(s).padStart(24));
  }
  say(`${st.name.padEnd(20)}${cells.join('')}  ${st.grp}`);
}
say('');
for (const [k, v] of Object.entries(tot)) say(`${k.padEnd(36)} ${String(v.n).padStart(5)} trades ${v.R.toFixed(1).padStart(7)}R  ${(v.R / v.n).toFixed(3)}R/trade  positive on ${v.pos}/${v.sets} sets`);
fs.writeFileSync(path.join(__dirname, 'improve_output.txt'), out.join('\n') + '\n');
