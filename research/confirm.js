// Your plan says: sweep -> retrace into the OB/FVG 50% -> BOS -> CONFIRMATION CLOSE.
// The engine so far filled a blind limit order at the 50% level. Here we test the plan's
// actual wording: wait for price to reach the 50% level, then enter only when a candle
// closes back in the trade direction (close beyond the previous candle's high for buys /
// low for sells). Stop stays beyond the sweep extreme. Compared with the blind limit and
// with random twins that use the same rules. Definition fixed in advance, not tuned.
const E = require('../engine'), { sets, play } = require('./edge');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
function playConfirm(e, s, valid, spread, maxWait = 8) {
  const d = s.dir, end = Math.min(e.length - 1, s.i + valid);
  let touch = -1;
  for (let j = s.i + 1; j <= end; j++) {
    if (d > 0 ? e[j].h >= s.tp : e[j].l <= s.tp) return { filled: false };
    if (d > 0 ? e[j].l <= s.entry : e[j].h >= s.entry) { touch = j; break; }
  }
  if (touch < 0) return { filled: false };
  for (let j = touch; j <= Math.min(e.length - 2, touch + maxWait); j++) {
    if (d > 0 ? e[j].l <= s.sl : e[j].h >= s.sl) return { filled: false, why: 'stopped before confirmation' };
    const ok = j > touch - 1 && (d > 0 ? e[j].c > e[j - 1].h : e[j].c < e[j - 1].l);
    if (ok) {
      const ent = e[j].c, risk = d * (ent - s.sl); if (!(risk > 0)) return { filled: false };
      const rr = d * (s.tp - ent) / risk; if (rr < 1) return { filled: false, why: 'too late' };
      const t = { ...s, i: j - 1, entry: ent, risk, rr };
      // enter at the close of bar j: emulate by a limit at that price that fills on bar j+1 open region
      return play(e, { ...t, i: j, entry: ent }, 1, spread, true);
    }
  }
  return { filled: false };
}
module.exports = { playConfirm };
if (require.main === module) {
  let seed = 11; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  const avg = a => a.reduce((x, y) => x + y, 0) / (a.length || 1), agg = {};
  for (const st of sets()) {
    const r = E.run(st.e, { spread: 0, patternMode: 'off', collectAll: true, ...st.x }, st.h), A = E.atr(st.e), valid = st.x.orderValidBars || E.DEF.orderValidBars;
    for (const [lab, L] of [['every setup', r.signals], ['plan filters (D1+4H, killzones)', r.signals.filter(s => s.d1 === s.dir && s.h4 === s.dir && s.inSess)]]) {
      const lim = [], con = [], ctl = [];
      for (const s of L) {
        const p = play(st.e, s, valid, SP[st.sym]); if (p.filled) lim.push(p.res.liq);
        const q = playConfirm(st.e, s, valid, SP[st.sym]); if (q.filled) con.push(q.res.liq);
        for (let k = 0; k < 3; k++) { let j; do { j = 200 + Math.floor(rnd() * (st.e.length - 700)); } while (!A[j]);
          const a = A[j] / s.atr, c = st.e[j].c, tw = { i: j, dir: s.dir, entry: c - (s.close - s.entry) * a, risk: s.risk * a };
          tw.sl = tw.entry - s.dir * tw.risk; tw.tp = tw.entry + s.dir * s.rr * tw.risk; tw.rr = s.rr;
          const z = playConfirm(st.e, tw, valid, SP[st.sym]); if (z.filled) ctl.push(z.res.liq); }
      }
      const k = `${st.grp} | ${lab}`; agg[k] = agg[k] || { lim: [], con: [], ctl: [] }; agg[k].lim.push(...lim); agg[k].con.push(...con); agg[k].ctl.push(...ctl);
      if (lab !== 'every setup') console.log(`${st.name.padEnd(20)} limit ${avg(lim).toFixed(3)}R (${lim.length}) | confirmation close ${avg(con).toFixed(3)}R (${con.length}) | random twins with confirmation ${avg(ctl).toFixed(3)}R (${ctl.length})`);
    }
  }
  for (const [k, v] of Object.entries(agg)) console.log(`${k.padEnd(42)} limit ${avg(v.lim).toFixed(3)}R (${v.lim.length}) | confirmation ${avg(v.con).toFixed(3)}R (${v.con.length}) | random+confirmation ${avg(v.ctl).toFixed(3)}R (${v.ctl.length})`);
}
