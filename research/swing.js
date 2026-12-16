// Your plan applied on the DAILY chart, exactly as written, no tuning:
//   bias = Daily structure (HH/HL after a close above the last swing high = bullish, mirror for bearish)
//   entry = the Daily BOS (close beyond the last swing), or a later pullback into the BOS candle's 50%
//   stop  = beyond the last opposite swing (the low that made the higher low), at least 1 ATR
//   exit  = opposing BOS (close beyond the latest swing the other way) = structure trailing stop
// Compared with random entry days that use the same stop and exit rules (control).
//   node research/swing.js
const E = require('../engine'), D = require('./data'), fs = require('fs'), path = require('path');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
function markets() {
  const g = D.weekdays(D.goldHF('1h')), M = [];
  M.push({ name: 'Gold 2004-14', grp: 'dev', sym: 'XAUUSD', h: g.filter(x => x.t < Date.UTC(2015, 0, 1)) });
  M.push({ name: 'Gold 2015-25', grp: 'val', sym: 'XAUUSD', h: g.filter(x => x.t >= Date.UTC(2014, 3, 1)), from: Date.UTC(2015, 0, 1) });
  for (const n of ['US500', 'NAS100']) M.push({ name: `${n} 2021-26`, grp: 'val', sym: n, h: D.weekdays(E.resample(D.idx15(n), 36e5)) });
  for (const [n, ds] of [['XAUUSD', 'frxXAUUSD'], ['US500', 'OTC_SPC'], ['NAS100', 'OTC_NDX']]) M.push({ name: `Deriv ${n}`, grp: 'val', sym: n, h: D.weekdays(D.deriv(ds, 3600)) });
  return M;
}
// walk the daily bars; returns trades [{dir, entry, sl, exit, r, t0, t1}]
function swing(dl, opt = {}) {
  const o = { piv: 3, mode: 'bos', minStopAtr: 1, buf: 0.2, cost: 0, from: 0, randomDays: null, ...opt };
  const A = E.atr(dl), { ph, pl } = E.pivots(dl, o.piv);
  let hi = null, lo = null, a = 0, b = 0, trend = 0, pos = null, pend = null, bH = -1, bL = -1, prevTrend = 0;
  const flipped = d => { const f = d !== prevTrend; prevTrend = d; return f; };
  const T = [];
  for (let i = 1; i < dl.length; i++) {
    const x = dl[i];
    // manage open trade first (stop = structure trail, checked intrabar on the day's range)
    if (pos) {
      if (pos.dir > 0 ? x.l <= pos.sl : x.h >= pos.sl) { const px = pos.dir > 0 ? Math.min(pos.sl, x.o) : Math.max(pos.sl, x.o); T.push({ ...pos, exit: px, t1: x.t, r: pos.dir * (px - pos.entry) / pos.risk - o.cost / pos.risk }); pos = null; }
    }
    if (pend && !pos) { // pullback limit order into the BOS candle 50%
      if (i - pend.i > 5 || (pend.dir > 0 ? x.l <= pend.sl : x.h >= pend.sl)) pend = null;
      else if (pend.dir > 0 ? x.l <= pend.entry : x.h >= pend.entry) { pos = { dir: pend.dir, entry: pend.entry, sl: pend.sl, risk: Math.abs(pend.entry - pend.sl), t0: x.t }; pend = null;
        if (pos.dir > 0 ? x.l <= pos.sl : x.h >= pos.sl) { T.push({ ...pos, exit: pos.sl, t1: x.t, r: -1 - o.cost / pos.risk }); pos = null; } }
    }
    while (a < ph.length && ph[a].conf <= i) hi = ph[a++];
    while (b < pl.length && pl[b].conf <= i) lo = pl[b++];
    // trail: stop follows the newest confirmed opposite swing
    if (pos) { if (pos.dir > 0 && lo && lo.p - o.buf * A[i] > pos.sl) pos.sl = lo.p - o.buf * A[i]; if (pos.dir < 0 && hi && hi.p + o.buf * A[i] < pos.sl) pos.sl = hi.p + o.buf * A[i]; }
    let bos = 0; // every close beyond an unbroken swing is a BOS (trend change or continuation)
    if (hi && x.c > hi.p && hi.i !== bH) { bH = hi.i; trend = 1; bos = 1; } else if (lo && x.c < lo.p && lo.i !== bL) { bL = lo.i; trend = -1; bos = -1; }
    if (o.flipOnly && bos && !flipped(bos)) bos = 0;
    // opposing BOS closes the trade at the close
    if (pos && bos && bos !== pos.dir) { T.push({ ...pos, exit: x.c, t1: x.t, r: pos.dir * (x.c - pos.entry) / pos.risk - o.cost / pos.risk }); pos = null; }
    if (x.t < o.from || !A[i]) continue;
    let sig = 0;
    if (o.randomDays) { if (o.randomDays.has(i) && trend) sig = trend; } else sig = bos;
    if (sig && !pos && !pend) {
      const ext = sig > 0 ? (lo ? lo.p : x.l) : (hi ? hi.p : x.h);
      let sl = ext - sig * o.buf * A[i];
      if (o.mode === 'bos' || o.randomDays) { const ent = x.c; if (sig * (ent - sl) < o.minStopAtr * A[i]) sl = ent - sig * o.minStopAtr * A[i]; if (sig * (ent - sl) > 6 * A[i]) continue; pos = { dir: sig, entry: ent, sl, risk: sig * (ent - sl), t0: x.t }; }
      else { const ent = (x.h + x.l) / 2; if (sig * (ent - sl) < o.minStopAtr * A[i]) sl = ent - sig * o.minStopAtr * A[i]; if (sig * (ent - sl) > 6 * A[i]) continue; pend = { dir: sig, entry: ent, sl, i }; }
    }
  }
  return T;
}
const st = T => { const n = T.length, w = T.filter(t => t.r > 0).length, R = T.reduce((s, t) => s + t.r, 0); let pk = 0, eq = 0, dd = 0; for (const t of T) { eq += t.r; pk = Math.max(pk, eq); dd = Math.max(dd, pk - eq); }
  const days = n ? T.reduce((s, t) => s + (t.t1 - t.t0) / 864e5, 0) / n : 0; return { n, win: n ? w / n : 0, R, avg: n ? R / n : 0, dd, days, best: n ? Math.max(...T.map(t => t.r)) : 0 }; };
module.exports = { swing, markets, st };
if (require.main === module) {
  const out = [], say = s => { out.push(s); console.log(s); };
  const fmt = s => `${String(s.n).padStart(3)} trades | win ${(100 * s.win).toFixed(0).padStart(2)}% | ${s.avg.toFixed(2).padStart(5)}R avg | ${s.R.toFixed(1).padStart(6)}R total | worst drawdown ${s.dd.toFixed(1).padStart(4)}R | held ${s.days.toFixed(0).padStart(2)} days avg | best ${s.best.toFixed(1)}R`;
  let seed = 3; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  for (const m of markets()) {
    const dl = E.resample(m.h, 864e5), cost = SP[m.sym], from = m.from || 0;
    say(`\n=== ${m.name} (${m.grp === 'dev' ? 'development' : 'unseen'})`);
    say('  Daily BOS entry        ' + fmt(st(swing(dl, { cost, from }))));
    say('  Trend-change BOS only  ' + fmt(st(swing(dl, { cost, from, flipOnly: true }))));
    say('  Pullback to BOS 50%    ' + fmt(st(swing(dl, { cost, from, mode: 'pullback' }))));
    for (const p of [2, 5]) say(`  Daily BOS, swing ${p}     ` + fmt(st(swing(dl, { cost, from, piv: p }))));
    const ctl = []; for (let k = 0; k < 20; k++) { const rd = new Set(); for (let i = 0; i < dl.length; i++) if (rnd() < 0.05) rd.add(i); ctl.push(st(swing(dl, { cost, from, randomDays: rd }))); }
    const cn = ctl.reduce((s, x) => s + x.n, 0);
    say(`  Random days, same rules (20 runs): ${(ctl.reduce((s, x) => s + x.R, 0) / cn).toFixed(2)}R avg per trade, ${(cn / 20).toFixed(0)} trades per run`);
    const bh = (dl.at(-1).c - dl.find(x => x.t >= from).c) / (E.atr(dl).filter(Boolean).slice(-250).reduce((s, v, _, a) => s + v / a.length, 0));
    say(`  (buy and hold over the same span: ${bh.toFixed(1)} daily-ATRs)`);
  }
  fs.writeFileSync(path.join(__dirname, 'swing_output.txt'), out.join('\n') + '\n');
}
