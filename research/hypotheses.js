// Event studies for SMC ideas at the session/daily level, measured (not assumed).
// For each idea: what happens next, in daily-ATR units, compared with an ordinary day.
// Development = gold 2004-2014; validation = gold 2015-2025, US500 + NAS100 2021-26, Deriv year.
//   node research/hypotheses.js
const E = require('../engine'), D = require('./data'), fs = require('fs'), path = require('path');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
function markets() {
  const g = D.weekdays(D.goldHF('1h')), M = [];
  M.push({ name: 'Gold 2004-14', grp: 'dev', sym: 'XAUUSD', h: g.filter(x => x.t < Date.UTC(2015, 0, 1)) });
  M.push({ name: 'Gold 2015-25', grp: 'val', sym: 'XAUUSD', h: g.filter(x => x.t >= Date.UTC(2014, 6, 1)) });
  for (const n of ['US500', 'NAS100']) M.push({ name: `${n} 2021-26`, grp: 'val', sym: n, h: D.weekdays(E.resample(D.idx15(n), 36e5)) });
  for (const [n, ds] of [['XAUUSD', 'frxXAUUSD'], ['US500', 'OTC_SPC'], ['NAS100', 'OTC_NDX']]) M.push({ name: `Deriv ${n}`, grp: 'val', sym: n, h: D.weekdays(D.deriv(ds, 3600)) });
  return M;
}
// group 1H bars into UTC days
function days(h) {
  const m = new Map();
  for (const b of h) { const k = Math.floor(b.t / 864e5); if (!m.has(k)) m.set(k, []); m.get(k).push(b); }
  return [...m.entries()].sort((a, b) => a[0] - b[0]).map(([k, bars]) => ({ k, bars, o: bars[0].o, h: Math.max(...bars.map(x => x.h)), l: Math.min(...bars.map(x => x.l)), c: bars.at(-1).c, t: bars[0].t }));
}
const hrOf = b => new Date(b.t).getUTCHours();
// trade simulator on 1H bars from bar index i (enter at close of bar i), fixed stop/target in ATR, exit at time limit
function trade(h, i, dir, stopA, tgtA, atr, maxBars, cost) {
  const ent = h[i].c, sl = ent - dir * stopA * atr, tp = ent + dir * tgtA * atr;
  for (let j = i + 1; j <= Math.min(h.length - 1, i + maxBars); j++) {
    if (dir > 0 ? h[j].l <= sl : h[j].h >= sl) return -1 - cost / (stopA * atr);
    if (dir > 0 ? h[j].h >= tp : h[j].l <= tp) return tgtA / stopA - cost / (stopA * atr);
  }
  const j = Math.min(h.length - 1, i + maxBars);
  return dir * (h[j].c - ent) / (stopA * atr) - cost / (stopA * atr);
}
const IDEAS = {};
// Each idea returns a list of events {i (1H index of entry bar close), dir}
// 1) London sweeps the Asian range (00-07 UTC) and closes back inside -> trade back the other way (ICT "Judas swing")
IDEAS['Asian range swept in London, then reversal'] = (h, ctx) => {
  const ev = [];
  for (const d of ctx.days) {
    const asia = d.bars.filter(b => hrOf(b) < 7); if (asia.length < 5) continue;
    const ah = Math.max(...asia.map(b => b.h)), al = Math.min(...asia.map(b => b.l));
    let done = false;
    for (const b of d.bars) { const hr = hrOf(b); if (hr < 7 || hr > 11 || done) continue;
      if (b.h > ah && b.c < ah) { ev.push({ i: ctx.idx.get(b.t), dir: -1 }); done = true; }
      else if (b.l < al && b.c > al) { ev.push({ i: ctx.idx.get(b.t), dir: 1 }); done = true; } }
  }
  return ev;
};
// 2) Previous day high/low swept during London/NY and closed back inside -> reversal
IDEAS['Previous-day high/low swept, then reversal'] = (h, ctx) => {
  const ev = [];
  ctx.days.forEach((d, q) => { if (!q) return; const p = ctx.days[q - 1]; let done = false;
    for (const b of d.bars) { const hr = hrOf(b); if (hr < 7 || hr > 16 || done) continue;
      if (b.h > p.h && b.c < p.h) { ev.push({ i: ctx.idx.get(b.t), dir: -1 }); done = true; }
      else if (b.l < p.l && b.c > p.l) { ev.push({ i: ctx.idx.get(b.t), dir: 1 }); done = true; } } });
  return ev;
};
// 3) same as 2 but only in the direction of the Daily structure (plan's bias)
IDEAS['PDH/PDL swept against bias -> join Daily bias'] = (h, ctx) => IDEAS['Previous-day high/low swept, then reversal'](h, ctx).filter(e => ctx.bias(h[e.i].t + 36e5) === e.dir);
// 4) Previous day high/low broken and held (close beyond) -> continuation
IDEAS['Previous-day high/low broken (close beyond), continuation'] = (h, ctx) => {
  const ev = [];
  ctx.days.forEach((d, q) => { if (!q) return; const p = ctx.days[q - 1]; let done = false;
    for (const b of d.bars) { const hr = hrOf(b); if (hr < 7 || hr > 16 || done) continue;
      if (b.c > p.h) { ev.push({ i: ctx.idx.get(b.t), dir: 1 }); done = true; } else if (b.c < p.l) { ev.push({ i: ctx.idx.get(b.t), dir: -1 }); done = true; } } });
  return ev;
};
IDEAS['PDH/PDL break with Daily bias, continuation'] = (h, ctx) => IDEAS['Previous-day high/low broken (close beyond), continuation'](h, ctx).filter(e => ctx.bias(h[e.i].t + 36e5) === e.dir);
// 5) Daily discount in a bullish Daily structure: yesterday closed in its lower quarter -> buy next London open (and mirror)
IDEAS['Daily pullback in bias (close in bottom/top 25%), enter London'] = (h, ctx) => {
  const ev = [];
  ctx.days.forEach((d, q) => { if (!q) return; const p = ctx.days[q - 1], pos = (p.c - p.l) / Math.max(1e-9, p.h - p.l);
    const b = d.bars.find(x => hrOf(x) === 7); if (!b) return; const bias = ctx.bias(b.t);
    if (bias > 0 && pos < 0.25) ev.push({ i: ctx.idx.get(b.t), dir: 1 }); if (bias < 0 && pos > 0.75) ev.push({ i: ctx.idx.get(b.t), dir: -1 }); });
  return ev;
};
// 6) Baseline: follow the Daily bias every day at London open (is the bias itself worth anything?)
IDEAS['Baseline: follow Daily bias every day at 07:00'] = (h, ctx) => ctx.days.map(d => d.bars.find(x => hrOf(x) === 7)).filter(Boolean).map(b => ({ i: ctx.idx.get(b.t), dir: ctx.bias(b.t) })).filter(e => e.dir);
IDEAS['Baseline: buy every day at 07:00'] = (h, ctx) => ctx.days.map(d => d.bars.find(x => hrOf(x) === 7)).filter(Boolean).map(b => ({ i: ctx.idx.get(b.t), dir: 1 }));

const EXITS = { 'stop 1 ATR / target 1 ATR / 24h': [1, 1, 24], 'stop 0.5 / target 1 / 24h': [0.5, 1, 24], 'stop 1 / target 2 / 48h': [1, 2, 48] };
const avg = a => a.length ? a.reduce((x, y) => x + y, 0) / a.length : NaN;
const R = {}, out = [], say = s => { out.push(s); console.log(s); };
for (const m of markets()) {
  const h = m.h, dl = E.resample(h, 864e5), dA = E.atr(dl), DS = E.htfStructure(dl, 3);
  const idx = new Map(h.map((b, i) => [b.t, i]));
  const atAt = t => { let lo = 0, hi = dl.length - 1, a = -1; while (lo <= hi) { const md = (lo + hi) >> 1; if (dl[md].end <= t) { a = md; lo = md + 1; } else hi = md - 1; } return a; };
  const ctx = { days: days(h), idx, bias: t => { const k = atAt(t); return k >= 0 ? DS[k].trend : 0; } };
  for (const [nm, fn] of Object.entries(IDEAS)) {
    const ev = fn(h, ctx).filter(e => e.i != null && e.i > 300);
    for (const [xn, [s, tg, mb]] of Object.entries(EXITS)) {
      const rs = ev.map(e => { const k = atAt(h[e.i].t + 36e5); const a = k >= 14 ? dA[k] : null; return a ? trade(h, e.i, e.dir, s, tg, a, mb, SP[m.sym]) : null; }).filter(x => x != null);
      const key = `${nm} || ${xn}`; R[key] = R[key] || {}; R[key][m.name] = { grp: m.grp, n: rs.length, avg: avg(rs), tot: rs.reduce((a, b) => a + b, 0) };
    }
  }
}
const names = Object.keys(Object.values(R)[0]);
say('Average R per trade after costs (stop/target in daily ATR). dev = gold 2004-14, the rest is unseen.');
say('idea || exit'.padEnd(92) + names.map(n => n.padStart(15)).join(''));
for (const [k, v] of Object.entries(R)) say(k.padEnd(92) + names.map(n => v[n] ? `${v[n].avg.toFixed(3)} (${v[n].n})`.padStart(15) : ''.padStart(15)).join(''));
fs.writeFileSync(path.join(__dirname, 'hypotheses_output.txt'), out.join('\n') + '\n');
module.exports = { markets, days };
