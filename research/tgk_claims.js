// Fact-check of the TGK claims on our data, and of how tgk.js classifies counters.
// Claim [M1/M3]: a MEDIUM counter goes back to the low of the previous small counter (where buyers found value)
// before the pro-trend continues; a SMALL counter "retraces slightly, then price moves on" [P2 3:51].
// Measured: after each H1 turn in an H4 pro-trend, does price reach the previous swing low (value) before it
// breaks the turn's high (pro-trend continues)?  node research/tgk_claims.js
const T = require('../tgk'), { markets, SP } = require('./tgk_test');
const out = [], say = s => { out.push(s); console.log(s); };
const variants = { 'as coded': {}, 'h1 swings 5 bars': { h1Piv: 5 }, 'any HTF POI (no turn / previous-structure check)': { turnOnly: false, prevStructure: false } };
for (const [vn, v] of Object.entries(variants)) {
  say(`\n${vn}: share of turns where price reached the value level before breaking the turn's high`);
  for (const m of markets()) {
    const r = T.tgk(m.h, { spread: SP[m.sym], recordTurns: true, ...v }), h = m.h, res = { medium: [0, 0, 0], small: [0, 0, 0] };
    for (const x of r.stat.turns) {
      let hit = null;
      for (let j = x.i + 1; j < Math.min(h.length, x.i + 500); j++) {
        if (x.dir > 0 ? h[j].l <= x.value : h[j].h >= x.value) { hit = 1; break; }
        if (x.dir > 0 ? h[j].h > x.top : h[j].l < x.top) { hit = 0; break; }
      }
      if (hit === null) continue; const k = x.medium ? 'medium' : 'small', P = h[x.i].c, exp = Math.min(1, Math.max(0, (x.top - P) / (x.top - x.value)));
      res[k][0] += hit; res[k][1]++; res[k][2] += x.dir > 0 ? exp : Math.min(1, Math.max(0, (P - x.top) / (x.value - x.top)));
    }
    const f = k => `${(100 * res[k][0] / res[k][1]).toFixed(0)}% (random walk ${(100 * res[k][2] / res[k][1]).toFixed(0)}%, edge ${(100 * (res[k][0] - res[k][2]) / res[k][1]) >= 0 ? '+' : ''}${(100 * (res[k][0] - res[k][2]) / res[k][1]).toFixed(1)} pts) of ${res[k][1]}`;
    say(`  ${m.name.padEnd(16)} medium ${f('medium')} | small ${f('small')}`);
  }
}
require('fs').writeFileSync(__dirname + '/tgk_claims_output.txt', out.join('\n') + '\n');
