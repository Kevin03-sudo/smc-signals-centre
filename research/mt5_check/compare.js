// Checks mt5/SMC_Core.mqh against tgk.js / engine.js trendSwing, signal by signal.
// Build first: g++ -O2 -std=c++17 -o <bin> harness.cpp ; then: node compare.js <bin>
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const T = require('../../tgk'), E = require('../../engine'), D = require('../data'), { markets, SP } = require('../tgk_test');
const BIN = process.argv[2], TMP = process.env.TMPDIR || '/tmp';
const g = v => v == null ? 'null' : (+v.toPrecision(8)).toString();
const bars = a => a.length + '\n' + a.map(b => `${b.t} ${b.o} ${b.h} ${b.l} ${b.c}`).join('\n') + '\n';
const fmtJS = (r) => r.signals.map(s => `${s.kind} ${s.dir} ${s.status} ${s.status === 'closed' ? s.result : ''} ${s.bosT} ${g(s.entry)} ${g(s.sl)} ${g(s.tp)} ${s.fillT || 0} ${s.exitT || 0} ${g(s.status === 'closed' ? s.exit : null)} ${g(s.status === 'closed' ? s.r : null)} ${g(s.killAbove)}`)
  .concat([`ctx ${r.ctx ? r.ctx.dir : 0} ${r.ctx ? (r.ctx.phase === 'pro' ? 1 : -1) : 0} ${g(r.ctx && r.ctx.lastMedLow)} ${g(r.ctx && r.ctx.prevMedLow)} ${g(r.ctx && r.ctx.prevH4cLow)} ${r.ctx ? r.ctx.t : 0}`]);
const norm = l => l.trim().split(/\s+/).map(w => w === '-0' ? '0' : w).map(w => /^-?[\d.e+-]+$/.test(w) && w.includes('.') ? (+(+w).toPrecision(7)).toString() : w).join(' ');
let bad = 0;
function cmp(name, js, cpp) {
  const n = Math.max(js.length, cpp.length); let diff = 0, first = -1;
  for (let k = 0; k < n; k++) if (norm(js[k] || '') !== norm(cpp[k] || '')) { diff++; if (first < 0) first = k; }
  console.log(`${name.padEnd(34)} JS ${String(js.length - 1).padStart(5)} signals  MQL5 ${String(cpp.length - 1).padStart(5)}  ${diff ? 'DIFFERENT lines: ' + diff : 'identical'}`);
  if (diff) { bad++; console.log('  first difference at line ' + first + '\n  JS:   ' + js[first] + '\n  MQL5: ' + cpp[first]); }
}
function run(name, h, stack, spread, nas) {
  const f = path.join(TMP, 'mt5chk.txt'); fs.writeFileSync(f, bars(h));
  const opt = { spread, ...(nas ? T.MARKET_OPT.NAS100 : {}) }; if (stack === 'intraday') Object.assign(opt, { bar: 9e5, mid: 36e5, top: 4 * 36e5 });
  const js = fmtJS(T.tgk(h, opt));
  const cpp = execFileSync(BIN, [f, stack, String(spread), ...(nas ? ['nas'] : [])], { maxBuffer: 1 << 28 }).toString().trim().split('\n');
  cmp(`${name} (${stack}${nas ? ', NASDAQ settings' : ''})`, js, cpp);
}
function runTS(name, h, spread) {
  const dl = E.resample(h, 864e5), f = path.join(TMP, 'mt5chk.txt'); fs.writeFileSync(f, bars(h) + bars(dl));
  const r = E.trendSwing(h, dl.map(x => ({ ...x, end: x.t + 864e5 })), { spread });
  const js = r.trades.map(x => `${x.dir} ${x.t} ${g(x.entry)} ${g(x.sl)} ${g(x.tp)} ${x.exitT} ${g(x.exit)} ${g(x.r)}`);
  if (r.open) js.push(`open ${r.open.dir} ${r.open.t} ${g(r.open.entry)} ${g(r.open.sl)} ${g(r.open.tp)} ${r.open.until}`);
  js.push('end');
  const cpp = execFileSync(BIN, [f, 'swing', String(spread), 'ts']).toString().trim().split('\n'); cpp.push('end');
  cmp(`${name} (daily trend swing)`, js, cpp);
}
function runPat(name, h, dur) {
  const f = path.join(TMP, 'mt5chk.txt'); fs.writeFileSync(f, bars(h));
  const js = E.patterns(h, { dur }).map(e => `${e.name} ${e.dir} ${e.kind === 'reversal' ? 0 : 1} ${e.i} ${e.avail} ${g(e.level)} ${g(e.target)}`); js.push('end');
  const cpp = execFileSync(BIN, [f, 'swing', '0', 'pat', String(dur)], { maxBuffer: 1 << 28 }).toString().trim().split('\n').filter(x => x); cpp.push('end');
  cmp(`${name} (chart patterns ${dur / 36e5}H)`, js, cpp);
}
const M = markets();
for (const m of M) run(m.name, m.h, 'swing', SP[m.sym]);
for (const m of M) run(m.name + ' no spread', m.h, 'swing', 0);
for (const m of M) if (m.sym === 'NAS100') run(m.name, m.h, 'swing', SP[m.sym], true);
const g15 = D.weekdays(D.goldHF('15m'));
run('Gold 15M 2019-21', g15.filter(x => x.t >= Date.UTC(2019, 0, 1) && x.t < Date.UTC(2021, 0, 1)), 'intraday', SP.XAUUSD);
run('Gold 15M 2023-25', g15.filter(x => x.t >= Date.UTC(2023, 0, 1)), 'intraday', SP.XAUUSD);
for (const n of ['US500', 'NAS100']) run(`${n} 15M`, D.weekdays(D.idx15(n)), 'intraday', SP[n]);
for (const [n, ds] of [['XAUUSD', 'frxXAUUSD'], ['US500', 'OTC_SPC'], ['NAS100', 'OTC_NDX']]) { try { run(`Deriv ${n} 15M`, D.weekdays(D.deriv(ds, 900)), 'intraday', SP[n]); } catch (e) { console.log(`Deriv ${n} 15M: no data (${e.message.slice(0, 60)})`); } }
for (const m of M) runTS(m.name, m.h, SP[m.sym]);
for (const m of M) { runPat(m.name, m.h, 36e5); runPat(m.name, E.resample(m.h, 4 * 36e5), 4 * 36e5); }
console.log(bad ? `${bad} set(s) differ` : 'ALL SETS IDENTICAL');
process.exit(bad ? 1 : 0);
