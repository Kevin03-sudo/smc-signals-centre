// Control test: are SMC setups better than RANDOM limit orders with the same geometry?
// For every real setup we place a twin at a random other bar of the same data set, same
// direction, same entry distance from price, same stop and target in ATR units.
const E = require('../engine'), D = require('./data'), { sets, play } = require('./edge');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
let seed = 7; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const avg = a => a.reduce((x, y) => x + y, 0) / (a.length || 1);
const agg = {};
for (const st of sets()) {
  const r = E.run(st.e, { spread: 0, patternMode: 'off', collectAll: true, ...st.x }, st.h), A = E.atr(st.e), valid = st.x.orderValidBars || E.DEF.orderValidBars;
  const plan = r.signals.filter(s => s.d1 === s.dir && s.h4 === s.dir && s.inSess);
  for (const [lab, L] of [['all', r.signals], ['plan', plan]]) {
    const real = [], ctl = [], realG = [], ctlG = [];
    for (const s of L) {
      const p = play(st.e, s, valid, SP[st.sym]); if (p.filled) { real.push(p.res.liq); realG.push(p.res.liq + p.cost); }
      for (let k = 0; k < 3; k++) {
        let j; do { j = 200 + Math.floor(rnd() * (st.e.length - 700)); } while (!A[j]);
        const a = A[j] / s.atr, c = st.e[j].c, dir = s.dir;
        const tw = { i: j, dir, entry: c - (s.close - s.entry) * a, risk: s.risk * a, rr: s.rr };
        tw.sl = tw.entry - dir * tw.risk; tw.tp = tw.entry + dir * tw.rr * tw.risk;
        const q = play(st.e, tw, valid, SP[st.sym]); if (q.filled) { ctl.push(q.res.liq); ctlG.push(q.res.liq + q.cost); }
      }
    }
    const k = `${st.grp}|${lab}`; agg[k] = agg[k] || { real: [], ctl: [], realG: [], ctlG: [] };
    agg[k].real.push(...real); agg[k].ctl.push(...ctl); agg[k].realG.push(...realG); agg[k].ctlG.push(...ctlG);
    if (lab === 'plan') console.log(`${st.name.padEnd(20)} plan setups: real ${avg(real).toFixed(3)}R (gross ${avg(realG).toFixed(3)}) n=${real.length} | random twins ${avg(ctl).toFixed(3)}R (gross ${avg(ctlG).toFixed(3)}) n=${ctl.length}`);
  }
}
console.log('');
for (const [k, v] of Object.entries(agg)) console.log(`${k.padEnd(9)} real ${avg(v.real).toFixed(3)}R net / ${avg(v.realG).toFixed(3)}R before costs (n=${v.real.length}) | random ${avg(v.ctl).toFixed(3)}R net / ${avg(v.ctlG).toFixed(3)}R before costs (n=${v.ctl.length})`);
