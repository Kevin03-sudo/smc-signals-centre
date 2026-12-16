// Improving results WITHOUT changing the video rules: only exits/management (the user's plan; the videos give none),
// the plan's daily/weekly limits, and a cost filter. Chosen on gold 2004-14 only, then checked on the unseen sets.
//   node research/tgk_improve.js grid      -> research/tgk_improve_grid.txt   (development set only)
//   node research/tgk_improve.js check '<json list of option sets>' -> research/tgk_improve_output.txt
const T = require('../tgk'), fs = require('fs'), path = require('path');
const { markets, SP } = require('./tgk_test');
const PLAN = { maxDay: 5, streak: 3, dayR: 3, weekR: 5 };      // user plan: 5 trades a day, stop after 3 losses in a row, 3% day, 5% week (1% = 1R)
function limits(sig, L) {   // take trades in fill order; skip what the plan's limits would block at that moment
  const tr = sig.filter(s => s.status === 'closed').sort((a, b) => a.fillT - b.fillT), taken = [];
  const D = t => Math.floor(t / 864e5), W = t => Math.floor((t / 864e5 + 3) / 7);
  for (const s of tr) {
    const d = D(s.fillT), w = W(s.fillT);
    if (taken.filter(x => D(x.fillT) === d).length >= L.maxDay) continue;
    const done = taken.filter(x => x.exitT <= s.fillT), today = done.filter(x => D(x.exitT) === d).sort((a, b) => a.exitT - b.exitT);
    if (today.reduce((a, x) => a + x.r, 0) <= -L.dayR) continue;
    if (done.filter(x => W(x.exitT) === w).reduce((a, x) => a + x.r, 0) <= -L.weekR) continue;
    if (today.length >= L.streak && today.slice(-L.streak).every(x => x.r < 0)) continue;
    taken.push(s);
  }
  return taken;
}
function metrics(tr, years) {
  const r = tr.map(s => s.r), n = r.length; if (!n) return { n: 0 };
  let eq = 0, pk = 0, dd = 0; for (const s of [...tr].sort((a, b) => a.exitT - b.exitT)) { eq += s.r; pk = Math.max(pk, eq); dd = Math.max(dd, pk - eq); }
  const tot = r.reduce((a, b) => a + b, 0), gw = r.filter(x => x > 0).reduce((a, b) => a + b, 0), gl = -r.filter(x => x < 0).reduce((a, b) => a + b, 0);
  return { n, avg: tot / n, tot, perYr: tot / years, dd, pf: gl ? gw / gl : Infinity, win: r.filter(x => x > 0).length / n };
}
const f = (x, d = 3) => x == null || !isFinite(x) ? '–' : (x >= 0 ? '+' : '') + x.toFixed(d);
const show = m => m.n ? `${f(m.avg)} x${m.n} ${f(m.perYr, 1)}R/yr dd${m.dd.toFixed(0)} pf${m.pf.toFixed(2)}` : '–';
function evalSet(mk, opt, lim) {
  const r = T.tgk(mk.h, { spread: SP[mk.sym], ...opt });
  const yrs = (mk.h[mk.h.length - 1].t - mk.h[0].t) / 3.156e10;
  const cl = r.signals.filter(s => s.status === 'closed');
  return metrics(lim ? limits(cl, PLAN) : cl, yrs);
}
module.exports = { limits, metrics, evalSet, show, PLAN };
if (require.main === module) {
  const M = markets(), mode = process.argv[2] || 'grid', out = [], say = s => { out.push(s); console.log(s); };
  if (mode === 'grid') {
    const dev = M[0], rows = [], stage = process.argv[3] || '1';
    const run = opt => { for (const lim of [false, true]) rows.push({ opt, lim, m: evalSet(dev, opt, lim) }); process.stderr.write('.'); };
    if (stage === '1') {   // stage 1: where the stop and the take profit go (strategy-based levels vs fixed R)
      const tps = [{ tpMode: 'zone' }, { tpMode: 'htf' }, { tpMode: 'turn' }, { tpMode: 'target' }, { tpMode: 'R', tpR: 2 }, { tpMode: 'R', tpR: 3 }, { tpMode: 'R', tpR: 4 }];
      const sls = [{ stopMode: 'structure' }, { stopMode: 'poi' }, { stopMode: 'structure', poiExit: true }, { stopMode: 'poi', poiExit: true }];
      for (const tp of tps) for (const sl of sls) run({ ...tp, ...sl });
    } else {               // stage 2: the plan's management on top of the given stage-1 choice
      const base = JSON.parse(stage);
      for (const beAt of [0, 1, 1.5]) for (const partAt of [0, 1, 2]) for (const trailAt of [0, 1, 2]) for (const oppBos of [false, true]) run({ ...base, beAt, partAt, trailAt, oppBos });
    }
    rows.sort((a, b) => b.m.avg - a.m.avg);
    say(`Development set only (${dev.name}), ${rows.length} versions, sorted by avg R per trade after spread. lim = the plan's daily/weekly limits.`);
    for (const x of rows) say(`${show(x.m).padEnd(44)} lim:${x.lim ? 'y' : 'n'} ${JSON.stringify(x.opt)}`);
    fs.writeFileSync(path.join(__dirname, `tgk_improve_grid${stage === '1' ? '1' : '2'}.txt`), out.join('\n') + '\n');
  } else {
    const sets = JSON.parse(process.argv[3]);
    say('avg R/trade after spread, trades, R per year, max drawdown (R), profit factor. First column = development set (chosen on); the rest were never used for choosing.');
    for (const { name, opt, lim } of sets) {
      say(`\n== ${name}: ${JSON.stringify(opt)}${lim ? ' + plan limits' : ''}`);
      for (const mk of M) say(`  ${mk.name.padEnd(16)} ${show(evalSet(mk, opt, lim))}`);
    }
    fs.writeFileSync(path.join(__dirname, 'tgk_improve_output.txt'), out.join('\n') + '\n');
  }
}
