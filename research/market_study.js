// Market study (Dec 2026). User: "study the market thoroughly, how it moves, so we can improve my strategy".
// Part A: how the three markets move, on their own (no strategy):
//   A1 day-to-day: share of days that close the same way as the day before (50% = no memory)
//   A2 Daily structure: after a Daily close sets the trend, share of next-5-day moves that go with it
//   A3 hours: average absolute 1H move and average signed 1H move by UTC hour (where the movement happens)
//   A4 sweeps of yesterday's high / low: a direct sweep (trade beyond, close back inside on the 1H) - how often does
//      price reach yesterday's opposite half next, versus going back through the swept level first
// Part B: the strategy's own trades, split by what was true when they were taken (no rule is changed):
//   direction (buys / sells), UTC hour of the fill, volatility (1H ATR vs its 100-bar average), stop size in ATR.
// Gold 2004-14 is the only set used to pick anything. The pick is written in PICK below before the unseen sets are read.
//   node research/market_study.js   -> research/market_study_output.txt
const E = require('../engine'), T = require('../tgk'), D = require('./data'), fs = require('fs'), path = require('path');
const { STACK } = require('./tgk_intraday');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
const out = [], say = s => { out.push(s); console.log(s); };
const pct = x => `${(100 * x).toFixed(1)}%`, f3 = x => (x >= 0 ? '+' : '') + x.toFixed(3);
function markets() {
  const g15 = D.weekdays(D.goldHF('15m')), g1 = D.weekdays(D.goldHF('1h')), M = [];
  const cut = Date.UTC(2015, 0, 1), warm = Date.UTC(2014, 6, 1);
  M.push({ name: 'Gold 2004-14 (dev)', sym: 'XAUUSD', swing: g1.filter(x => x.t < cut), intraday: g15.filter(x => x.t < cut) });
  M.push({ name: 'Gold 2015-25', sym: 'XAUUSD', swing: g1.filter(x => x.t >= warm), intraday: g15.filter(x => x.t >= warm) });
  for (const n of ['US500', 'NAS100']) { const m15 = D.weekdays(D.idx15(n)); M.push({ name: `${n} 2021-26`, sym: n, swing: D.weekdays(E.resample(m15, 36e5)), intraday: m15 }); }
  for (const [n, ds] of [['XAUUSD', 'frxXAUUSD'], ['US500', 'OTC_SPC'], ['NAS100', 'OTC_NDX']]) M.push({ name: `Deriv ${n}`, sym: n, swing: D.weekdays(D.deriv(ds, 3600)), intraday: D.weekdays(D.deriv(ds, 900)) });
  return M;
}
const M = markets();
// ---------- Part A
say('PART A: how the markets move (no strategy)');
for (const m of M) {
  const h = m.swing, dl = E.resample(h, 864e5).filter(d => d.c !== d.o), ds = E.htfStructure(dl, 3);
  let same = 0, nn = 0; for (let i = 1; i < dl.length; i++) { const a = Math.sign(dl[i - 1].c - dl[i - 1].o), b = Math.sign(dl[i].c - dl[i].o); if (a && b) { nn++; if (a === b) same++; } }
  let w = 0, wn = 0; for (let i = 30; i + 5 < dl.length; i++) { const t = ds[i].trend; if (!t) continue; wn++; if (t * (dl[i + 5].c - dl[i].c) > 0) w++; }
  const up = dl.filter(d => d.c > d.o).length / dl.length;
  say(`  ${m.name.padEnd(19)} A1 day follows day ${pct(same / nn)} (${nn})   A2 next 5 days go with the Daily trend ${pct(w / wn)} (${wn})   up days ${pct(up)}`);
}
say('\n  A3 by UTC hour: average size of a 1H candle as a share of the day\'s average, and the average close-to-close drift in basis points');
for (const m of M.slice(0, 4)) {
  const h = m.swing, by = Array.from({ length: 24 }, () => ({ a: 0, s: 0, n: 0 }));
  for (let i = 1; i < h.length; i++) { const r = (h[i].c - h[i - 1].c) / h[i - 1].c, hr = new Date(h[i].t).getUTCHours(); by[hr].a += Math.abs(r); by[hr].s += r; by[hr].n++; }
  const avgA = by.reduce((x, b) => x + b.a, 0) / by.reduce((x, b) => x + b.n, 0);
  say(`  ${m.name}`);
  say('    size  ' + by.map((b, k) => `${String(k).padStart(2, '0')}:${b.n ? (b.a / b.n / avgA).toFixed(1) : '-'}`).join(' '));
  say('    drift ' + by.map((b, k) => `${String(k).padStart(2, '0')}:${b.n ? (1e4 * b.s / b.n).toFixed(1) : '-'}`).join(' '));
}
say('\n  A4 direct sweep of yesterday\'s high or low on the 1H (wick beyond, close back inside), first one each day:');
say('     "reverse" = price then reaches the middle of yesterday\'s range before trading back beyond the sweep wick');
for (const m of M) {
  const h = m.swing, dl = E.resample(h, 864e5); let rev = 0, n = 0, rh = 0, nh = 0, rl = 0, nl = 0;
  const dayIdx = new Map(dl.map((d, k) => [d.t, k]));
  let i = 0;
  while (i < h.length) {
    const dk = Math.floor(h[i].t / 864e5) * 864e5, k = dayIdx.get(dk); if (k === undefined || k < 1) { i++; continue; }
    const y = dl[k - 1], mid = (y.h + y.l) / 2; let j = i, done = false;
    while (j < h.length && Math.floor(h[j].t / 864e5) * 864e5 === dk) {
      const b = h[j];
      if (!done) {
        const d = b.h > y.h && b.c < y.h ? -1 : b.l < y.l && b.c > y.l ? 1 : 0;
        if (d) {
          done = true; const wick = d < 0 ? b.h : b.l; let res = 0;
          for (let q = j + 1; q < Math.min(h.length, j + 48); q++) { const c = h[q]; const hitMid = d < 0 ? c.l <= mid : c.h >= mid, back = d < 0 ? c.h > wick : c.l < wick; if (back && hitMid) { res = 0; break; } if (back) { res = -1; break; } if (hitMid) { res = 1; break; } }
          if (res) { n++; if (res > 0) rev++; if (d < 0) { nh++; if (res > 0) rh++; } else { nl++; if (res > 0) rl++; } }
        }
      }
      j++;
    }
    i = j;
  }
  say(`  ${m.name.padEnd(19)} reverse ${pct(rev / n)} of ${n}  (high swept: ${pct(rh / nh)} of ${nh}, low swept: ${pct(rl / nl)} of ${nl})`);
}
// ---------- Part B
say('\nPART B: the strategy\'s own trades, split by what was true when they were filled (avg R after spread, trades)');
const atrRatio = h => { const a = E.atr(h), r = []; let s = 0; const q = []; for (let i = 0; i < h.length; i++) { const v = a[i] || 0; q.push(v); s += v; if (q.length > 100) s -= q.shift(); r.push(q.length >= 50 && s > 0 ? v / (s / q.length) : NaN); } return { a, r }; };
const groups = {
  'buys': s => s.dir > 0, 'sells': s => s.dir < 0,
  'Asia 00-07': s => s.hr < 7, 'London 07-12': s => s.hr >= 7 && s.hr < 12, 'New York 12-17': s => s.hr >= 12 && s.hr < 17, 'late 17-24': s => s.hr >= 17,
  'calm (ATR < 0.8 avg)': s => s.vr < 0.8, 'normal (0.8-1.2)': s => s.vr >= 0.8 && s.vr <= 1.2, 'busy (ATR > 1.2 avg)': s => s.vr > 1.2,
  'stop < 1 ATR': s => s.sa < 1, 'stop 1-2 ATR': s => s.sa >= 1 && s.sa < 2, 'stop >= 2 ATR': s => s.sa >= 2,
  'with Daily trend': s => s.dt === s.dir, 'Daily trend against or none': s => s.dt !== s.dir,
};
const RES = {};
for (const hz of ['swing', 'intraday']) {
  for (const m of M) {
    const h = m[hz], sig = T.tgk(h, { spread: SP[m.sym], ...STACK[hz] }).signals.filter(s => s.status === 'closed');
    const { a, r } = atrRatio(h), dl = E.resample(hz === 'swing' ? h : E.resample(h, 36e5), 864e5), ds = E.htfStructure(dl, 3);
    const lastD = t => { let lo = 0, hi = dl.length - 1, x = -1; while (lo <= hi) { const md = (lo + hi) >> 1; if (dl[md].end <= t) { x = md; lo = md + 1; } else hi = md - 1; } return x; };
    for (const s of sig) { const i = s.fillI ?? s.i; s.hr = new Date(s.fillT).getUTCHours(); s.vr = r[i]; s.sa = a[i] ? s.risk / a[i] : NaN; const k = lastD(s.fillT); s.dt = k >= 0 ? ds[k].trend : 0; }
    RES[`${hz}|${m.name}`] = Object.fromEntries(Object.entries(groups).map(([g, fn]) => { const f = sig.filter(fn); return [g, { n: f.length, avg: f.length ? f.reduce((x, s) => x + s.r, 0) / f.length : NaN }]; }));
    RES[`${hz}|${m.name}`].all = { n: sig.length, avg: sig.reduce((x, s) => x + s.r, 0) / sig.length };
    process.stderr.write(`${hz} ${m.name}\n`);
  }
  say(`\n  ${hz}`);
  say('  ' + 'group'.padEnd(28) + M.map(m => m.name.padStart(20)).join(''));
  for (const g of ['all', ...Object.keys(groups)]) say('  ' + g.padEnd(28) + M.map(m => { const x = RES[`${hz}|${m.name}`][g]; return (x.n ? `${f3(x.avg)} x${x.n}` : '–').padStart(20); }).join(''));
}
// ---------- the pick: made from the development set only, by a fixed rule:
// for each stack, a group is kept if on gold 2004-14 it has >= 150 trades and its average beats the stack's average by
// at least 0.05R. Kept groups of the same kind (e.g. two hour groups) are joined with OR; different kinds with AND.
say('\nPICK (gold 2004-14 only; then the unseen sets):');
const KIND = g => g.includes('ATR <') || g.includes('ATR >') || g.includes('0.8-1.2') ? 'vol' : g.startsWith('stop') ? 'stop' : /\d\d-\d\d/.test(g) ? 'hour' : g.includes('Daily') ? 'trend' : 'dir';
for (const hz of ['swing', 'intraday']) {
  const dev = RES[`${hz}|${M[0].name}`], base = dev.all.avg;
  const kept = Object.keys(groups).filter(g => dev[g].n >= 150 && dev[g].avg >= base + 0.05);
  say(`  ${hz}: kept groups on gold 2004-14: ${kept.length ? kept.join(', ') : 'none'}`);
  if (!kept.length) continue;
  const byKind = {}; for (const g of kept) (byKind[KIND(g)] ||= []).push(groups[g]);
  const fn = s => Object.values(byKind).every(fs => fs.some(f => f(s)));
  for (const m of M) {
    const h = m[hz], sig = T.tgk(h, { spread: SP[m.sym], ...STACK[hz] }).signals.filter(s => s.status === 'closed');
    const { a, r } = atrRatio(h), dl = E.resample(hz === 'swing' ? h : E.resample(h, 36e5), 864e5), ds = E.htfStructure(dl, 3);
    const lastD = t => { let lo = 0, hi = dl.length - 1, x = -1; while (lo <= hi) { const md = (lo + hi) >> 1; if (dl[md].end <= t) { x = md; lo = md + 1; } else hi = md - 1; } return x; };
    for (const s of sig) { const i = s.fillI ?? s.i; s.hr = new Date(s.fillT).getUTCHours(); s.vr = r[i]; s.sa = a[i] ? s.risk / a[i] : NaN; const k = lastD(s.fillT); s.dt = k >= 0 ? ds[k].trend : 0; }
    const f = sig.filter(fn), all = sig.reduce((x, s) => x + s.r, 0) / sig.length;
    say(`    ${m.name.padEnd(19)} picked ${f.length ? f3(f.reduce((x, s) => x + s.r, 0) / f.length) : '–'} x${f.length}   (every trade ${f3(all)} x${sig.length})`);
  }
}
fs.writeFileSync(path.join(__dirname, 'market_study_output.txt'), out.join('\n') + '\n');
