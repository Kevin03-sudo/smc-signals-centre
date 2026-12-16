// Daily-scale search built from the plan's pieces, decided once a day at London open (07:00 UTC).
// direction rule x condition x exit = 120 versions. Ranked ONLY on development data
// (gold 2004-2014); then shown on unseen data. A version is "validated" only if it makes
// money on development AND on every unseen long data set (gold 2015-25, US500, NAS100).
//   node research/grid2.js
const E = require('../engine'), D = require('./data'), fs = require('fs'), path = require('path');
const { markets, days } = require('./hypotheses');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
const ema = (v, n) => { const k = 2 / (n + 1), o = []; let e = v[0]; for (const x of v) { e = x * k + e * (1 - k); o.push(e); } return o; };
function trade(h, i, dir, sA, tA, atr, maxBars, cost) {
  const ent = h[i].c, sl = ent - dir * sA * atr, tp = ent + dir * tA * atr, R = sA * atr;
  for (let j = i + 1; j <= Math.min(h.length - 1, i + maxBars); j++) {
    if (dir > 0 ? h[j].l <= sl : h[j].h >= sl) return -1 - cost / R;
    if (dir > 0 ? h[j].h >= tp : h[j].l <= tp) return tA / sA - cost / R;
  }
  const j = Math.min(h.length - 1, i + maxBars); return dir * (h[j].c - ent) / R - cost / R;
}
const DIRS = { long: c => 1, short: c => -1, followD1: c => c.d1, followH4: c => c.h4, bothAgree: c => c.d1 === c.h4 ? c.d1 : 0 };
const CONDS = {
  none: () => true,
  'yesterday swept against, closed back': (c, d) => d > 0 ? c.ySweptLow : c.ySweptHigh,
  'yesterday closed in its far 25%': (c, d) => d > 0 ? c.yPos < 0.25 : c.yPos > 0.75,
  'discount (below daily EMA20 for buys)': (c, d) => d > 0 ? c.px < c.e20 : c.px > c.e20,
  'premium/momentum (above EMA20 for buys)': (c, d) => d > 0 ? c.px > c.e20 : c.px < c.e20,
  'yesterday closed beyond prior high/low': (c, d) => d > 0 ? c.yBrokeHigh : c.yBrokeLow,
};
const EXITS = { 'SL1/TP1 24h': [1, 1, 24], 'SL0.5/TP1 24h': [0.5, 1, 24], 'SL1/TP2 48h': [1, 2, 48], 'SL1.5/TP3 5d': [1.5, 3, 120] };
const res = {};
for (const m of markets()) {
  const h = m.h, dl = E.resample(h, 864e5), dA = E.atr(dl), DS = E.htfStructure(dl, 3), H4 = E.htfStructure(E.resample(h, 4 * 36e5), 3), e20 = ema(dl.map(x => x.c), 20);
  const idx = new Map(h.map((b, i) => [b.t, i]));
  const last = (arr, t) => { let lo = 0, hi = arr.length - 1, a = -1; while (lo <= hi) { const md = (lo + hi) >> 1; if (arr[md].end <= t) { a = md; lo = md + 1; } else hi = md - 1; } return a; };
  const ctxs = [];
  for (const dd of days(h)) {
    const b = dd.bars.find(x => new Date(x.t).getUTCHours() === 6); if (!b) continue; // 06:00 bar closes at 07:00
    const t = b.t + 36e5, k = last(dl, t); if (k < 30 || !dA[k]) continue;
    const y = dl[k], y2 = dl[k - 1], k4 = last(H4, t);
    ctxs.push({ i: idx.get(b.t), a: dA[k], px: b.c, d1: DS[k].trend, h4: k4 >= 0 ? H4[k4].trend : 0, e20: e20[k], yPos: (y.c - y.l) / Math.max(1e-9, y.h - y.l),
      ySweptLow: y.l < y2.l && y.c > y2.l, ySweptHigh: y.h > y2.h && y.c < y2.h, yBrokeHigh: y.c > y2.h, yBrokeLow: y.c < y2.l });
  }
  for (const [dn, df] of Object.entries(DIRS)) for (const [cn, cf] of Object.entries(CONDS)) for (const [xn, [sA, tA, mb]] of Object.entries(EXITS)) {
    const rs = []; for (const c of ctxs) { const d = df(c); if (!d || !cf(c, d)) continue; rs.push(trade(h, c.i, d, sA, tA, c.a, mb, SP[m.sym])); }
    const key = `${dn} | ${cn} | ${xn}`; (res[key] ||= {})[m.name] = { grp: m.grp, n: rs.length, R: rs.reduce((s, v) => s + v, 0) };
  }
}
const out = [], say = s => { out.push(s); console.log(s); };
const names = Object.keys(Object.values(res)[0]), LONG = ['Gold 2015-25', 'US500 2021-26', 'NAS100 2021-26'];
const rows = Object.entries(res).map(([k, v]) => ({ k, v, dev: v['Gold 2004-14'] })).filter(r => r.dev.n >= 100).sort((a, b) => b.dev.R / b.dev.n - a.dev.R / a.dev.n);
const cell = x => x && x.n ? `${(x.R / x.n >= 0 ? '+' : '') + (x.R / x.n).toFixed(3)} (${x.n})` : '–';
say(`${Object.keys(res).length} versions, ranked by development (gold 2004-14) average R per trade after spread.`);
say('version'.padEnd(84) + names.map(n => n.padStart(16)).join(''));
rows.slice(0, 20).forEach(r => say(r.k.padEnd(84) + names.map(n => cell(r.v[n]).padStart(16)).join('')));
const valid = rows.filter(r => r.dev.R > 0 && LONG.every(n => r.v[n].R > 0));
say(`\nValidated (positive on development AND on all three unseen long data sets): ${valid.length} of ${rows.length}`);
valid.forEach(r => say('  ' + r.k.padEnd(82) + names.map(n => cell(r.v[n]).padStart(16)).join('')));
fs.writeFileSync(path.join(__dirname, 'grid2_output.txt'), out.join('\n') + '\n');
