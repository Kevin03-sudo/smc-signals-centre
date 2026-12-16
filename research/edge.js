// Where does the plan's edge come from (or not)?  No assumptions: every SMC setup the
// engine finds is recorded with its context, then played out on the bars that follow.
//   node research/edge.js
// Each setup is simulated on its own (no one-trade-at-a-time limit) so the samples are large.
// DEVELOPMENT data = gold 2004-2014. Everything else is VALIDATION and is only used to
// confirm (or reject) rules chosen on the development data.
const E = require('../engine'), D = require('./data'), fs = require('fs'), path = require('path');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
const H1x = { orderValidBars: 8, sweepToBosBars: 12 };

function sets() {
  const g1 = D.weekdays(D.goldHF('1h')), g15 = D.weekdays(D.goldHF('15m')), S = [];
  const gold = (a, b, grp) => { const f = Date.UTC(a, 0, 1), t = Date.UTC(b + 1, 0, 1), h = g1.filter(x => x.t >= f - 150 * 864e5 && x.t < t);
    S.push({ name: `Gold 1H ${a}-${b}`, grp, sym: 'XAUUSD', tf: '1H', e: h.filter(x => x.t >= f), h, x: H1x });
    S.push({ name: `Gold 15M ${a}-${b}`, grp, sym: 'XAUUSD', tf: '15M', e: g15.filter(x => x.t >= f && x.t < t), h, x: {} }); };
  gold(2004, 2009, 'dev'); gold(2010, 2014, 'dev'); gold(2015, 2019, 'val'); gold(2020, 2025, 'val');
  for (const n of ['US500', 'NAS100']) { const m = D.weekdays(D.idx15(n)), h = E.resample(m, 36e5), f = m[0].t + 150 * 864e5;
    S.push({ name: `${n} 1H 2021-26`, grp: 'val', sym: n, tf: '1H', e: h.filter(x => x.t >= f), h, x: H1x });
    S.push({ name: `${n} 15M 2021-26`, grp: 'val', sym: n, tf: '15M', e: m.filter(x => x.t >= f), h, x: {} }); }
  for (const [n, ds] of [['XAUUSD', 'frxXAUUSD'], ['US500', 'OTC_SPC'], ['NAS100', 'OTC_NDX']]) { const h = D.weekdays(D.deriv(ds, 3600)), m = D.weekdays(D.deriv(ds, 900));
    S.push({ name: `Deriv ${n} 15M`, grp: 'val', sym: n, tf: '15M', e: m.filter(x => x.t >= h[0].t + 60 * 864e5), h, x: {} }); }
  return S;
}

// play one setup forward: fill (limit), then stop / targets. Same-bar stop = loss (worst case).
function play(e, s, validBars, spread, market = false) {
  const d = s.dir, risk = s.risk, end = Math.min(e.length - 1, s.i + validBars);
  let f = market ? s.i : -1;
  if (!market) for (let j = s.i + 1; j <= end; j++) {
    if (d > 0 ? e[j].h >= s.tp : e[j].l <= s.tp) return { filled: false, why: 'ranAway' };
    if (d > 0 ? e[j].l <= s.entry : e[j].h >= s.entry) { f = j; break; }
  }
  if (f < 0) return { filled: false, why: 'expired' };
  let mfe = 0, hitSL = false, bars = 0, res = {};
  const T = { r1: 1, r1_5: 1.5, r2: 2, r3: 3, liq: s.rr };
  for (let j = f + (market ? 1 : 0); j < Math.min(e.length, f + 400); j++) {
    const b = e[j], adv = d > 0 ? (s.entry - b.l) / risk : (b.h - s.entry) / risk, fav = d > 0 ? (b.h - s.entry) / risk : (s.entry - b.l) / risk;
    if (adv >= 1) { hitSL = true; bars = j - f; for (const k in T) if (res[k] === undefined) res[k] = -1; break; }
    if (j > f || true) { mfe = Math.max(mfe, j === f ? Math.max(0, d > 0 ? (b.c - s.entry) / risk : (s.entry - b.c) / risk) : fav); }
    for (const k in T) if (res[k] === undefined && mfe >= T[k]) res[k] = T[k];
    if (Object.keys(res).length === 5) { bars = j - f; break; }
  }
  for (const k in T) if (res[k] === undefined) res[k] = 0; // still open after 400 bars: count as scratch
  const c = spread / risk;
  for (const k in res) res[k] -= c;
  return { filled: true, mfe, hitSL, bars, res, fillT: e[f].t, cost: c };
}

function collect(S) {
  const rows = [];
  for (const st of S) {
    const r = E.run(st.e, { spread: 0, patternMode: 'tag', collectAll: true, ...st.x }, st.h);
    const valid = (st.x.orderValidBars || E.DEF.orderValidBars);
    for (const s of r.signals) {
      const p = play(st.e, s, valid, SP[st.sym]);
      const hr = new Date(s.bosT).getUTCHours();
      const pos4 = s.hi4 != null && s.lo4 != null && s.hi4 > s.lo4 ? (s.entry - s.lo4) / (s.hi4 - s.lo4) : null;
      const posD = s.hiD != null && s.loD != null && s.hiD > s.loD ? (s.entry - s.loD) / (s.hiD - s.loD) : null;
      rows.push({ set: st.name, grp: st.grp, sym: st.sym, tf: st.tf, dir: s.dir, kind: s.sweepKind, fvg: s.hasFvg, d1: s.d1, h4: s.h4,
        biasBoth: s.d1 === s.dir && s.h4 === s.dir, h4ok: s.h4 === s.dir, d1ok: s.d1 === s.dir, against: s.d1 === -s.dir && s.h4 === -s.dir,
        inSess: s.inSess, hr, stopAtr: s.risk / s.atr, rr: s.rr, pd4: pos4 == null ? null : (s.dir > 0 ? pos4 : 1 - pos4), pdD: posD == null ? null : (s.dir > 0 ? posD : 1 - posD),
        patFor: s.patterns ? s.patterns.for.length : 0, patAg: s.patterns ? s.patterns.against.length : 0, dispAtr: Math.abs(s.close - s.bosLvl) / s.atr, ...p });
    }
    process.stderr.write(`${st.name}: ${r.signals.length} setups\n`);
  }
  return rows;
}

const avg = a => a.length ? a.reduce((x, y) => x + y, 0) / a.length : NaN;
function row(label, rs, key = 'liq') {
  const f = rs.filter(r => r.filled), R = f.map(r => r.res[key]);
  return `${label.padEnd(34)} setups ${String(rs.length).padStart(5)} | fill ${(100 * f.length / (rs.length || 1)).toFixed(0).padStart(3)}% | 1R first ${(100 * avg(f.map(r => r.res.r1 > 0 ? 1 : 0))).toFixed(0).padStart(3)}% | 2R first ${(100 * avg(f.map(r => r.res.r2 > 0 ? 1 : 0))).toFixed(0).padStart(3)}% | avg ${key} ${avg(R).toFixed(3).padStart(6)}R | total ${R.reduce((a, b) => a + b, 0).toFixed(0).padStart(5)}R`;
}
if (require.main === module) {
  const rows = collect(sets());
  fs.writeFileSync(path.join(D.DIR, 'edge_rows.json'), JSON.stringify(rows));
  const out = [];
  const say = s => { out.push(s); console.log(s); };
  for (const g of ['dev', 'val']) {
    const G = rows.filter(r => r.grp === g);
    say(`\n===== ${g === 'dev' ? 'DEVELOPMENT (gold 2004-2014)' : 'VALIDATION (gold 2015-2025, US500, NAS100, Deriv)'} — every setup, played out on its own`);
    say(row('ALL setups (no filters)', G));
    say(row('Plan: D1+4H agree, in session', G.filter(r => r.biasBoth && r.inSess)));
    say(row('Against both D1 and 4H', G.filter(r => r.against)));
    say(row('4H agrees only', G.filter(r => r.h4ok)));
    say(row('Daily agrees only', G.filter(r => r.d1ok)));
    say(row('Liquidity sweep', G.filter(r => r.kind === 'Liquidity')));
    say(row('Inducement sweep', G.filter(r => r.kind === 'Inducement')));
    say(row('With FVG', G.filter(r => r.fvg)));
    say(row('No FVG', G.filter(r => !r.fvg)));
    say(row('In session (London/NY)', G.filter(r => r.inSess)));
    say(row('Out of session', G.filter(r => !r.inSess)));
    for (const [a, b] of [[0, 1.01], [1.01, 1.5], [1.5, 2.5], [2.5, 99]]) say(row(`Stop ${a}-${b} ATR`, G.filter(r => r.stopAtr >= a && r.stopAtr < b)));
    for (const [a, b] of [[2, 3], [3, 5], [5, 99]]) say(row(`Target ${a}-${b}R`, G.filter(r => r.rr >= a && r.rr < b)));
    for (const [a, b] of [[-9, 0.5], [0.5, 9]]) say(row(`4H range: ${a < 0 ? 'discount (buy low/sell high)' : 'premium (chasing)'}`, G.filter(r => r.pd4 != null && r.pd4 >= a && r.pd4 < b)));
    for (const [a, b] of [[-9, 0.5], [0.5, 9]]) say(row(`Daily range: ${a < 0 ? 'discount' : 'premium'}`, G.filter(r => r.pdD != null && r.pdD >= a && r.pdD < b)));
    say(row('Pattern agrees', G.filter(r => r.patFor > 0)));
    say(row('Pattern against', G.filter(r => r.patAg > 0)));
    say(row('Buys', G.filter(r => r.dir > 0)));
    say(row('Sells', G.filter(r => r.dir < 0)));
    say('  -- same plan setups, different exits (avg R per filled trade):');
    const P = G.filter(r => r.biasBoth && r.inSess);
    for (const k of ['r1', 'r1_5', 'r2', 'r3', 'liq']) say(row(`   exit ${k}`, P, k));
  }
  fs.writeFileSync(path.join(__dirname, 'edge_output.txt'), out.join('\n') + '\n');
}
module.exports = { sets, play, collect };
