// Backtest of the TGK rules (tgk.js) — development = gold 2004-14, everything else unseen.
//   node research/tgk_test.js
const E = require('../engine'), T = require('../tgk'), D = require('./data'), fs = require('fs'), path = require('path');
const SP = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 };
function markets() {
  const g = D.weekdays(D.goldHF('1h')), M = [];
  M.push({ name: 'Gold 2004-14', sym: 'XAUUSD', h: g.filter(x => x.t < Date.UTC(2015, 0, 1)) });
  M.push({ name: 'Gold 2015-25', sym: 'XAUUSD', h: g.filter(x => x.t >= Date.UTC(2014, 6, 1)) });
  for (const n of ['US500', 'NAS100']) M.push({ name: `${n} 2021-26`, sym: n, h: D.weekdays(E.resample(D.idx15(n), 36e5)) });
  for (const [n, ds] of [['XAUUSD', 'frxXAUUSD'], ['US500', 'OTC_SPC'], ['NAS100', 'OTC_NDX']]) M.push({ name: `Deriv ${n}`, sym: n, h: D.weekdays(D.deriv(ds, 3600)) });
  return M;
}
const avg = a => a.length ? a.reduce((x, y) => x + y, 0) / a.length : NaN;
const fmt = rs => { const f = rs.filter(s => s.status === 'closed'); return f.length ? `${avg(f.map(s => s.r)) >= 0 ? '+' : ''}${avg(f.map(s => s.r)).toFixed(3)} x${f.length} w${Math.round(100 * f.filter(s => s.r > 0).length / f.length)}%` : '–'; };
module.exports = { markets, SP, fmt, avg };
if (require.main === module) {
  const M = markets(), out = [], say = s => { out.push(s); console.log(s); };
  const opt = JSON.parse(process.argv[2] || '{}');
  say('avg R per closed trade after spread, trades, win%   (opt ' + JSON.stringify(opt) + ')');
  say('kind'.padEnd(10) + M.map(m => m.name.padStart(22)).join(''));
  const res = M.map(m => { const t0 = Date.now(); const r = T.tgk(m.h, { spread: SP[m.sym], ...opt }); process.stderr.write(`${m.name} ${((Date.now() - t0) / 1000).toFixed(1)}s ${r.signals.length} signals\n`); return r.signals; });
  for (const k of ['medium', 'inner', 'extension', 'reeval', 'h4', 'h4re', 'h4ext', 'nonStd', 'small', 'reentry', 'sweep', 'ALL limit', 'ALL']) {
    const f = s => k === 'ALL' ? true : k === 'ALL limit' ? !s.market : s.kind === k;
    say(k.padEnd(10) + res.map(rs => fmt(rs.filter(f)).padStart(22)).join(''));
  }
  say('fill rate (limit orders): ' + res.map(rs => { const l = rs.filter(s => !s.market && s.status !== 'pending'); return `${Math.round(100 * l.filter(s => s.status === 'closed' || s.status === 'filled').length / (l.length || 1))}% of ${l.length}`; }).join(' | '));
  if (!process.argv[2]) fs.writeFileSync(path.join(__dirname, 'tgk_test_output.txt'), out.join('\n') + '\n');
  if (!process.argv[2]) {
    const J = {};
    M.forEach((m, i) => { J[m.name] = {}; for (const k of ['medium', 'inner', 'extension', 'reeval', 'h4', 'h4re', 'h4ext', 'nonStd', 'small', 'reentry', 'sweep']) { const f = res[i].filter(s => s.kind === k && s.status === 'closed'); J[m.name][k] = { n: f.length, avg: f.length ? +avg(f.map(s => s.r)).toFixed(3) : null, win: f.length ? Math.round(100 * f.filter(s => s.r > 0).length / f.length) : null }; } });
    fs.writeFileSync(path.join(__dirname, 'tgk_results.json'), JSON.stringify(J, null, 1) + '\n');
  }
}
