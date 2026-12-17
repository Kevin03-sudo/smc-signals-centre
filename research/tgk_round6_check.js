// Round 6 check (Dec 2026): is the chosen market setting real or luck? Fixed before running:
//   1. chance test: 200 random bundles of the same number of settings (drawn from the same list) on the same unseen set.
//      The chosen bundle counts only if it beats >= 90% of the random bundles.
//   2. shown, not deciding: the bundle on the other index's unseen half, and on Deriv's own year.
//   node research/tgk_round6_check.js <US500|NAS100> '<json settings>'
const E = require('../engine'), D = require('./data'), fs = require('fs'), path = require('path');
const { evalSet, show } = require('./tgk_improve');
const { OAT } = require('./tgk_round3_opts');
const M = process.argv[2], opt = JSON.parse(process.argv[3]), K = Object.keys(opt).length;
const out = [], say = s => { out.push(s); console.log(s); };
const half = n => { const h = D.weekdays(E.resample(D.idx15(n), 36e5)), mid = h[Math.floor(h.length / 2)].t; return { name: `${n} 2nd half`, sym: n, h: h.filter(x => x.t >= mid - 180 * 864e5) }; };
const test = half(M), other = half(M === 'US500' ? 'NAS100' : 'US500');
const ds = { US500: 'OTC_SPC', NAS100: 'OTC_NDX' };
const dv = { name: `Deriv ${M}`, sym: M, deriv: true, h: D.weekdays(D.deriv(ds[M], 3600)) };
const a = evalSet(test, {}, false), b = evalSet(test, opt, false);
say(`${M} settings ${JSON.stringify(opt)}`);
say(`unseen ${test.name}: defaults ${show(a)} | chosen ${show(b)}`);
let rng = 12345; const rnd = () => (rng = (rng * 1103515245 + 12345) % 2147483648) / 2147483648;
const R = [];
for (let i = 0; i < 200; i++) {
  const keys = OAT.map(x => x).sort(() => rnd() - 0.5).slice(0, K), o = {};
  for (const [k, vals] of keys) o[k] = vals[Math.floor(rnd() * vals.length)];
  const x = evalSet(test, o, false); R.push(x.n >= 100 ? x.avg : -9); process.stderr.write('.');
}
R.sort((p, q) => p - q);
const beat = R.filter(x => x < b.avg).length / R.length;
say(`chance test: random bundles of ${K} settings on ${test.name}: median ${R[100].toFixed(3)}, 90th pct ${R[180].toFixed(3)}; chosen beats ${(beat * 100).toFixed(0)}%`);
say(`VERDICT chance test: ${beat >= 0.9 ? 'PASS' : 'FAIL'}`);
const c = evalSet(other, {}, false), d = evalSet(other, opt, false);
say(`shown: on ${other.name}: defaults ${show(c)} | chosen ${show(d)}`);
const e = evalSet(dv, {}, false), f = evalSet(dv, opt, false);
say(`shown: on ${dv.name}: defaults ${show(e)} | chosen ${show(f)}`);
fs.writeFileSync(path.join(__dirname, `tgk_round6_check_${M}.txt`), out.join('\n') + '\n');
