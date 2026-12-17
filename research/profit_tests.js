// Profit tests, round 4 (Dec 2026). User: "make it profitable". Nothing here changes a strategy rule: it only tests
// WHICH of the strategy's own signals the EA should trade by itself, using the support layers already on the site.
// Decided BEFORE running: a version is kept only if, against trading every signal,
//   (1) it is better on the development set (gold 2004-14), and
//   (2) its average R per trade after spread is above zero on EVERY unseen long set (gold 2015-25, US 500, NASDAQ 100).
// The Deriv year is shown too, but it is short, so it does not decide.
// Filters (each a support layer, not a rule):
//   trend  = the Daily trend swing's direction test agrees: Daily and 4H structure both point the signal's way and the
//            last Daily close is on that side of the Daily EMA20 (as engine.js trendSwing), read when the signal is made.
//   ema    = only the EMA20 side part of that.
//   plan   = the original plan (sweep + BOS) found a setup the same way in the 24 entry candles before (tgk_intraday.js).
//   node research/profit_tests.js   -> research/profit_tests_output.txt
const E = require('../engine'), T = require('../tgk'), D = require('./data'), fs = require('fs'), path = require('path');
const { STACK, WIN } = require('./tgk_intraday');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
const ema = (v, n) => { const k = 2 / (n + 1), o = []; let e = v[0]; for (const x of v) { e = x * k + e * (1 - k); o.push(e); } return o; };
const last = (arr, t) => { let lo = 0, hi = arr.length - 1, a = -1; while (lo <= hi) { const md = (lo + hi) >> 1; if (arr[md].end <= t) { a = md; lo = md + 1; } else hi = md - 1; } return a; };
function trendReader(h) {
  const dl = E.resample(h, 864e5), DS = E.htfStructure(dl, 3), H4 = E.htfStructure(E.resample(h, 4 * 36e5), 3), e20 = ema(dl.map(x => x.c), 20);
  return t => {
    const k = last(dl, t), k4 = last(H4, t); if (k < 30 || k4 < 0) return { ema: 0, trend: 0 };
    const side = dl[k].c > e20[k] ? 1 : dl[k].c < e20[k] ? -1 : 0;
    const tr = DS[k].trend && DS[k].trend === H4[k4].trend && DS[k].trend === side ? side : 0;
    return { ema: side, trend: tr };
  };
}
function markets() {
  const g15 = D.weekdays(D.goldHF('15m')), g1 = D.weekdays(D.goldHF('1h')), M = [];
  const cut = Date.UTC(2015, 0, 1), warm = Date.UTC(2014, 6, 1);
  M.push({ name: 'Gold 2004-14 (dev)', sym: 'XAUUSD', swing: g1.filter(x => x.t < cut), intraday: g15.filter(x => x.t < cut) });
  M.push({ name: 'Gold 2015-25', sym: 'XAUUSD', swing: g1.filter(x => x.t >= warm), intraday: g15.filter(x => x.t >= warm) });
  for (const n of ['US500', 'NAS100']) { const m15 = D.weekdays(D.idx15(n)); M.push({ name: `${n} 2021-26`, sym: n, swing: D.weekdays(E.resample(m15, 36e5)), intraday: m15 }); }
  for (const [n, ds] of [['XAUUSD', 'frxXAUUSD'], ['US500', 'OTC_SPC'], ['NAS100', 'OTC_NDX']]) M.push({ name: `Deriv ${n}`, sym: n, swing: D.weekdays(D.deriv(ds, 3600)), intraday: D.weekdays(D.deriv(ds, 900)) });
  return M;
}
const avg = a => a.length ? a.reduce((x, y) => x + y, 0) / a.length : NaN;
const res = rs => { const f = rs.filter(s => s.status === 'closed'); return { n: f.length, avg: avg(f.map(s => s.r)), tot: f.reduce((a, s) => a + s.r, 0) }; };
const fmt = x => x.n ? `${x.avg >= 0 ? '+' : ''}${x.avg.toFixed(3)} x${x.n}` : '–';
const FILTERS = { all: () => true, trend: s => s.tr.trend === s.dir, ema: s => s.tr.ema === s.dir, plan: s => s.plan === 'agrees', 'trend+plan': s => s.tr.trend === s.dir && s.plan === 'agrees' };
if (require.main === module) {
  const out = [], say = s => { out.push(s); console.log(s); }, R = {};
  const M = markets();
  for (const m of M) {
    R[m.name] = {};
    for (const hz of ['swing', 'intraday']) {
      const h = m[hz], t0 = Date.now(), rd = trendReader(hz === 'swing' ? h : E.resample(h, 36e5));
      const sig = T.tgk(h, { spread: SP[m.sym], ...STACK[hz] }).signals;
      const plan = E.run(h, { biasMode: hz === 'swing' ? 'both' : 'h4', patternMode: 'off', maxTradesDay: 99, maxConsecLossesDay: 99, maxDailyLossR: 99, maxWeeklyLossR: 99, orderValidBars: 8, sweepToBosBars: 12 }, hz === 'swing' ? h : E.resample(h, 36e5)).signals;
      const ms = STACK[hz].bar;
      for (const s of sig) {
        s.tr = rd(s.bosT);
        const near = plan.filter(p => p.bosT <= s.bosT && p.bosT > s.bosT - WIN * ms);
        s.plan = near.some(p => p.dir === s.dir) ? 'agrees' : near.some(p => p.dir !== s.dir) ? 'against' : 'none';
      }
      for (const [k, f] of Object.entries(FILTERS)) R[m.name][`${hz} ${k}`] = res(sig.filter(f));
      process.stderr.write(`${m.name} ${hz} ${((Date.now() - t0) / 1000).toFixed(0)}s\n`);
    }
  }
  say('Average R per closed trade after spread, and trades. Rows: stack + which signals are traded.');
  say('row'.padEnd(22) + M.map(m => m.name.padStart(21)).join(''));
  const rows = Object.keys(R[M[0].name]);
  for (const r of rows) say(r.padEnd(22) + M.map(m => fmt(R[m.name][r]).padStart(21)).join(''));
  say('\nVerdict (kept = better than "all" on gold 2004-14 AND above zero on gold 2015-25, US 500 and NASDAQ 100):');
  for (const r of rows) {
    if (r.endsWith(' all')) continue;
    const base = r.split(' ')[0] + ' all', dev = R[M[0].name][r], b = R[M[0].name][base];
    const ok = dev.n > 0 && dev.avg > b.avg && [1, 2, 3].every(i => R[M[i].name][r].n > 0 && R[M[i].name][r].avg > 0);
    say(`  ${r.padEnd(20)} ${ok ? 'KEPT' : 'not kept'}`);
  }
  fs.writeFileSync(path.join(__dirname, 'profit_tests_output.txt'), out.join('\n') + '\n');
  fs.writeFileSync(path.join(__dirname, 'profit_tests_results.json'), JSON.stringify(R, null, 1) + '\n');
}
