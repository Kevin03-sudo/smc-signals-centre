// Do the chart patterns (the 20 classic ones plus RSI divergence) add anything on top of the
// SMC setups and the Daily trend swing?  No assumptions: every trade of each baseline is tagged
// with the patterns confirmed shortly before it (same direction = "agrees", opposite = "against"),
// and the results of the groups are compared. Rules are chosen on DEVELOPMENT data (gold 2004-14)
// and only kept if they also hold on every VALIDATION set.
//   node research/patterns_layer.js
const E = require('../engine'), fs = require('fs'), path = require('path');
const { sets, play } = require('./edge');
const D = require('./data');
function markets() { // same sets as hypotheses.js
  const g = D.weekdays(D.goldHF('1h')), M = [];
  M.push({ name: 'Gold 2004-14', grp: 'dev', sym: 'XAUUSD', h: g.filter(x => x.t < Date.UTC(2015, 0, 1)) });
  M.push({ name: 'Gold 2015-25', grp: 'val', sym: 'XAUUSD', h: g.filter(x => x.t >= Date.UTC(2014, 6, 1)) });
  for (const n of ['US500', 'NAS100']) M.push({ name: `${n} 2021-26`, grp: 'val', sym: n, h: D.weekdays(E.resample(D.idx15(n), 36e5)) });
  for (const [n, ds] of [['XAUUSD', 'frxXAUUSD'], ['US500', 'OTC_SPC'], ['NAS100', 'OTC_NDX']]) M.push({ name: `Deriv ${n}`, grp: 'val', sym: n, h: D.weekdays(D.deriv(ds, 3600)) });
  return M;
}
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
const out = [], say = s => { out.push(s); console.log(s); };
const avg = a => a.length ? a.reduce((x, y) => x + y, 0) / a.length : NaN;
const fam = t => t.replace(/(Up|Down)$/, '').replace(/^(bull|bear)(Flag|Pennant)$/, 'flag').replace(/^(bull|bear)Div$/, 'rsiDiv')
  .replace(/^inv/, '').replace(/^(double|triple)(Top|Bottom)$/, '$1').replace(/^(asc|desc|symTri).*$/, 'triangle').replace(/^(falling|rising)Wedge$/, 'wedge')
  .replace(/^HeadShoulders$/, 'headShoulders').replace(/^CupHandle$/, 'cupHandle');

// ---------- part 1: each pattern on its own, move after confirmation vs the market's drift
function alone() {
  say('=== 1. Each pattern on its own: average move 24 bars after it is confirmed, in its direction, minus the normal drift (ATR units)');
  const M = markets().filter(m => !m.name.startsWith('Deriv'));
  const res = {};
  for (const m of M) for (const [tf, h] of [['1H', m.h], ['4H', E.resample(m.h, 4 * 36e5)]]) {
    const A = E.atr(h), ev = E.patterns(h, { dur: tf === '1H' ? 36e5 : 4 * 36e5 }), N = 24;
    const drift = avg(h.map((b, i) => (i > 20 && h[i + N] && A[i]) ? (h[i + N].c - b.c) / A[i] : null).filter(x => x !== null));
    for (const e of ev) { if (!h[e.i + N] || !A[e.i]) continue; const r = (res[e.name] ||= {}), k = (m.grp === 'dev' ? 'dev' : 'val') + tf;
      (r[k] ||= []).push(e.dir * ((h[e.i + N].c - h[e.i].c) / A[e.i] - drift)); }
  }
  say('pattern'.padEnd(36) + ['dev 1H', 'val 1H', 'dev 4H', 'val 4H'].map(s => s.padStart(16)).join(''));
  for (const [nm, r] of Object.entries(res).sort()) say(nm.padEnd(36) + ['dev1H', 'val1H', 'dev4H', 'val4H'].map(k => r[k] ? `${avg(r[k]) >= 0 ? '+' : ''}${avg(r[k]).toFixed(2)} (${r[k].length})`.padStart(16) : '–'.padStart(16)).join(''));
  return res;
}

// ---------- tag a trade with the patterns before it
function tagger(h) {
  const ev = [...E.patterns(h, { dur: 36e5 }).map(e => ({ ...e, tf: '1H' })), ...E.patterns(E.resample(h, 4 * 36e5), { dur: 4 * 36e5 }).map(e => ({ ...e, tf: '4H' }))]
    .filter(e => !e.type.startsWith('choch')).sort((a, b) => a.avail - b.avail);
  return (t, dir, lb1, lb4) => { const f = [], a = [];
    for (const e of ev) { if (e.avail > t) break; if (e.avail <= t - (e.tf === '1H' ? lb1 : lb4) * 36e5) continue; (e.dir === dir ? f : a).push(e); }
    return { f, a }; };
}
const groups = (rows, label) => {
  const cut = { 'all': rows, 'pattern agrees': rows.filter(r => r.f.length), 'no pattern either way': rows.filter(r => !r.f.length && !r.a.length), 'pattern against': rows.filter(r => r.a.length),
    'agrees, none against': rows.filter(r => r.f.length && !r.a.length), 'skip if against': rows.filter(r => !r.a.length) };
  return Object.fromEntries(Object.entries(cut).map(([k, v]) => [k, { n: v.length, avg: avg(v.map(x => x.r)), tot: v.reduce((s, x) => s + x.r, 0) }]));
};
function table(title, bySet) {
  say(`\n${title}`);
  const names = Object.keys(bySet), keys = Object.keys(Object.values(bySet)[0]);
  say(''.padEnd(24) + names.map(n => n.slice(0, 15).padStart(17)).join(''));
  for (const k of keys) say(k.padEnd(24) + names.map(n => { const g = bySet[n][k]; return g.n ? `${g.avg >= 0 ? '+' : ''}${g.avg.toFixed(3)} x${g.n}`.padStart(17) : '–'.padStart(17); }).join(''));
}
function famTable(title, rowsBySet) {
  say(`  ${title} — by pattern family that AGREES (avg R x trades)`);
  const F = new Set(); for (const rs of Object.values(rowsBySet)) for (const r of rs) for (const e of r.f) F.add(fam(e.type));
  for (const f of [...F].sort()) say('   ' + f.padEnd(21) + Object.entries(rowsBySet).map(([, rs]) => { const v = rs.filter(r => r.f.some(e => fam(e.type) === f)); return v.length ? `${avg(v.map(x => x.r)) >= 0 ? '+' : ''}${avg(v.map(x => x.r)).toFixed(3)} x${v.length}`.padStart(17) : '–'.padStart(17); }).join(''));
  say(`  ... and by pattern family pointing AGAINST`);
  const G = new Set(); for (const rs of Object.values(rowsBySet)) for (const r of rs) for (const e of r.a) G.add(fam(e.type));
  for (const f of [...G].sort()) say('   ' + f.padEnd(21) + Object.entries(rowsBySet).map(([, rs]) => { const v = rs.filter(r => r.a.some(e => fam(e.type) === f)); return v.length ? `${avg(v.map(x => x.r)) >= 0 ? '+' : ''}${avg(v.map(x => x.r)).toFixed(3)} x${v.length}`.padStart(17) : '–'.padStart(17); }).join(''));
}

// ---------- part 2: SMC plan setups (Daily+4H agree, in session), each played out on its own
function smc() {
  const bySet = {}, rowsBySet = {};
  const S = sets().filter(s => s.tf === '1H' || s.name.startsWith('Deriv'));
  const merge = { 'Gold 1H 2004-2009': 'Gold dev 2004-14', 'Gold 1H 2010-2014': 'Gold dev 2004-14', 'Gold 1H 2015-2019': 'Gold 2015-25', 'Gold 1H 2020-2025': 'Gold 2015-25' };
  for (const st of S) {
    const r = E.run(st.e, { spread: 0, patternMode: 'off', collectAll: true, ...st.x }, st.h), tag = tagger(st.h), valid = st.x.orderValidBars || E.DEF.orderValidBars;
    const nm = merge[st.name] || st.name.replace(' 1H', '');
    for (const s of r.signals) { if (!(s.d1 === s.dir && s.h4 === s.dir && s.inSess)) continue;
      const p = play(st.e, s, valid, SP[st.sym]); if (!p.filled) continue;
      const tg = tag(st.e[s.i].t + (st.tf === '1H' ? 36e5 : 9e5), s.dir, 36, 120);
      (rowsBySet[nm] ||= []).push({ r: p.res.liq, ...tg }); }
    process.stderr.write(`${st.name} done\n`);
  }
  for (const [k, v] of Object.entries(rowsBySet)) bySet[k] = groups(v);
  table('=== 2. SMC plan setups (Daily+4H agree, sweep, BOS, limit at the zone), avg R per filled trade after spread', bySet);
  famTable('SMC setups', rowsBySet);
  return { bySet, rowsBySet };
}

// ---------- part 3: Daily trend swing trades
function wfForecast() { // walk-forward forecast for every day: model for year Y trained only on years before Y
  const F = require('./forecast'), all = []; for (const m of F.markets()) all.push(...F.build(m));
  const hist = all.filter(r => !r.src.startsWith('Deriv')), deriv = all.filter(r => r.src.startsWith('Deriv')), P = new Map();
  const key = (deriv, sym, t) => `${deriv ? 'D' : 'H'}|${sym}|${Math.floor(t / 864e5)}`;
  for (const Y of [...new Set(hist.map(r => r.year))].sort().filter(y => y >= 2008)) { const tr = hist.filter(r => r.year < Y); if (tr.length < 500) continue; const M = F.fitLR(tr); for (const r of hist.filter(r => r.year === Y)) P.set(key(false, r.sym, r.t), M.pred(r.x)); }
  const dS = Math.min(...deriv.map(d => d.t)), fM = F.fitLR(hist.filter(r => r.t < dS)); for (const r of deriv) P.set(key(true, r.sym, r.t), fM.pred(r.x));
  return (m, t) => P.get(key(m.name.startsWith('Deriv'), m.sym, t));
}
function swing() {
  const bySet = {}, rowsBySet = {}, fc = wfForecast(), short = {}, combo = {};
  for (const m of markets()) {
    const tr = E.trendSwing(m.h, null, { spread: SP[m.sym] }).trades, tag = tagger(m.h);
    rowsBySet[m.name] = tr.map(x => ({ r: x.r, ...tag(x.t, x.dir, 48, 120) }));
    const rs = tr.map(x => { const p = fc(m, x.t), sh = tag(x.t, x.dir, 12, 24); return { r: x.r, f: sh.f, a: sh.a, p, fcFor: p == null ? null : (x.dir > 0 ? p > 0.5 : p < 0.5) }; });
    short[m.name] = groups(rs);
    const g = (l, v) => [l, { n: v.length, avg: avg(v.map(x => x.r)), tot: v.reduce((s, x) => s + x.r, 0) }];
    const hasP = rs.filter(r => r.p != null);
    combo[m.name] = Object.fromEntries([g('all (with a forecast)', hasP), g('forecast agrees', hasP.filter(r => r.fcFor)), g('forecast against', hasP.filter(r => !r.fcFor)),
      g('forecast agrees by 3+ pts', hasP.filter(r => (r.p - 0.5) * (r.fcFor ? 1 : -1) >= 0.03 && r.fcFor)),
      g('forecast + pattern agree', hasP.filter(r => r.fcFor && r.f.length && !r.a.length)), g('forecast agrees, no pattern against', hasP.filter(r => r.fcFor && !r.a.length))]);
  }
  table('=== 3b. Same swing trades, only patterns from the last 12h (1H) / 24h (4H) count', short);
  table('=== 4. Everything combined: swing trades split by the 24h forecast (walk-forward, never trained on the day it predicts) and patterns (12h/24h)', combo);
  for (const [k, v] of Object.entries(rowsBySet)) bySet[k] = groups(v);
  table('=== 3. Daily trend swing trades (SL 1.5 / TP 3 daily ATR, 5 days), avg R per trade after spread', bySet);
  famTable('Trend swing', rowsBySet);
  return { bySet, rowsBySet };
}

const a = alone(), b = smc(), c = swing();
if (0) {}
fs.writeFileSync(path.join(__dirname, 'patterns_layer_output.txt'), out.join('\n') + '\n');
fs.writeFileSync(path.join(__dirname, 'patterns_layer_results.json'), JSON.stringify({ smc: b.bySet, swing: c.bySet }, null, 1));
