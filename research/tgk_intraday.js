// Swing and intraday with the SAME strategy rules (tgk.js), and the original plan (sweep + BOS) as a support layer.
//   node research/tgk_intraday.js            (writes tgk_intraday_output.txt and tgk_intraday_results.json)
// Swing    = 1H entries, 4H counters, Daily direction (the stack the videos use).
// Intraday = 15M entries, 1H counters, 4H direction (every rule unchanged, one timeframe down).
// Original plan layer: a strategy signal "agrees" when the original plan (liquidity sweep then break of structure,
// Daily and 4H agree for swing / 4H decides for intraday) found a setup the same way in the 24 entry candles
// before it, "against" when it found one the other way, else "none". The window is a choice, not a rule.
// Gold 2004-14 is the development sample; everything else is unseen.
const E = require('../engine'), T = require('../tgk'), D = require('./data'), fs = require('fs'), path = require('path');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
const STACK = { swing: { bar: 36e5, mid: 4 * 36e5, top: 864e5 }, intraday: { bar: 9e5, mid: 36e5, top: 4 * 36e5 } };
const WIN = 24;
function markets() {
  const g15 = D.weekdays(D.goldHF('15m')), g1 = D.weekdays(D.goldHF('1h')), M = [];
  const cut = Date.UTC(2015, 0, 1), warm = Date.UTC(2014, 6, 1);
  M.push({ name: 'Gold 2004-14', sym: 'XAUUSD', swing: g1.filter(x => x.t < cut), intraday: g15.filter(x => x.t < cut) });
  M.push({ name: 'Gold 2015-25', sym: 'XAUUSD', swing: g1.filter(x => x.t >= warm), intraday: g15.filter(x => x.t >= warm) });
  for (const n of ['US500', 'NAS100']) { const m15 = D.weekdays(D.idx15(n)); M.push({ name: `${n} 2021-26`, sym: n, swing: D.weekdays(E.resample(m15, 36e5)), intraday: m15 }); }
  for (const [n, ds] of [['XAUUSD', 'frxXAUUSD'], ['US500', 'OTC_SPC'], ['NAS100', 'OTC_NDX']]) M.push({ name: `Deriv ${n}`, sym: n, swing: D.weekdays(D.deriv(ds, 3600)), intraday: D.weekdays(D.deriv(ds, 900)) });
  return M;
}
const avg = a => a.length ? a.reduce((x, y) => x + y, 0) / a.length : NaN;
const closed = rs => rs.filter(s => s.status === 'closed');
const fmt = rs => { const f = closed(rs); if (!f.length) return '–'; const a = avg(f.map(s => s.r)); return `${a >= 0 ? '+' : ''}${a.toFixed(3)} x${f.length} w${Math.round(100 * f.filter(s => s.r > 0).length / f.length)}%`; };
const years = (rs, h) => { const f = closed(rs); if (!f.length) return '–'; const span = (h.at(-1).t - h[0].t) / (365.25 * 864e5); const tot = f.reduce((x, s) => x + s.r, 0); return `${tot >= 0 ? '+' : ''}${(tot / span).toFixed(1)}R/yr`; };

if (require.main === module) {
  const out = [], say = s => { out.push(s); console.log(s); }, J = {};
  say('Average R per closed trade after spread, trades, win%. Same rules on both stacks.');
  for (const m of markets()) {
    J[m.name] = {};
    say(`\n== ${m.name}`);
    for (const hz of ['swing', 'intraday']) {
      const h = m[hz], t0 = Date.now();
      const r = T.tgk(h, { spread: SP[m.sym], ...STACK[hz] });
      const plan = E.run(h, { biasMode: hz === 'swing' ? 'both' : 'h4', patternMode: 'off', maxTradesDay: 99, maxConsecLossesDay: 99, maxDailyLossR: 99, maxWeeklyLossR: 99, orderValidBars: 8, sweepToBosBars: 12 }, hz === 'swing' ? h : E.resample(h, 36e5)).signals;
      const ms = STACK[hz].bar, tag = s => { const near = plan.filter(p => p.bosT <= s.bosT && p.bosT > s.bosT - WIN * ms); return near.some(p => p.dir === s.dir) ? 'agrees' : near.some(p => p.dir !== s.dir) ? 'against' : 'none'; };
      const sig = r.signals.map(s => ({ ...s, plan: tag(s) }));
      process.stderr.write(`${m.name} ${hz} ${((Date.now() - t0) / 1000).toFixed(0)}s ${h.length} bars ${sig.length} signals\n`);
      const row = (k, rs) => say(`  ${hz.padEnd(9)}${k.padEnd(18)}${fmt(rs).padStart(22)}  ${years(rs, h).padStart(10)}`);
      row('all', sig); row('limit orders', sig.filter(s => !s.market)); row('market entries', sig.filter(s => s.market));
      for (const k of ['agrees', 'none', 'against']) row('plan ' + k, sig.filter(s => s.plan === k));
      J[m.name][hz] = { all: fmt(sig), perYear: years(sig, h), agrees: fmt(sig.filter(s => s.plan === 'agrees')), none: fmt(sig.filter(s => s.plan === 'none')), against: fmt(sig.filter(s => s.plan === 'against')) };
    }
  }
  fs.writeFileSync(path.join(__dirname, 'tgk_intraday_output.txt'), out.join('\n') + '\n');
  fs.writeFileSync(path.join(__dirname, 'tgk_intraday_results.json'), JSON.stringify(J, null, 1) + '\n');
}
module.exports = { STACK, WIN };
