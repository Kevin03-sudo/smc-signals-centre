// Full backtest of the plan on every data set we have, with and without the
// chart-pattern confirmation layer.
//   node research/full_backtest.js            (all sets that are present)
// Data (not in the repo, see research/data.js):
//   Deriv public feed: 1 year of 1H and 15M candles (its history limit) for frxXAUUSD, OTC_SPC, OTC_NDX
//   Gold 2020 -> Sep 2025: Hugging Face ZombitX64 XAUUSD 1H / 15M
//   US500 / NAS100 May 2021 -> May 2026: Dukascopy tick data (Hugging Face CarlosSilva1) -> 15M bars
const E = require('../engine'), D = require('./data'), fs = require('fs'), path = require('path');
const has = f => fs.existsSync(path.join(D.DIR, f));
const SPREAD = { XAUUSD: 0.30, US500: 0.5, NAS100: 1.5 }; // typical CFD broker spreads (price units)
const H1x = { orderValidBars: 8, sweepToBosBars: 12 };
const sets = [];
const add = (name, sym, entry, htf, extra = {}) => sets.push({ name, sym, entry: D.weekdays(entry), htf: D.weekdays(htf), extra });
if (has('deriv/frxXAUUSD_3600.json')) for (const [sym, ds] of [['XAUUSD', 'frxXAUUSD'], ['US500', 'OTC_SPC'], ['NAS100', 'OTC_NDX']]) {
  const h = D.deriv(ds, 3600), m = D.deriv(ds, 900);
  add(`Deriv ${sym} 1H (1 year)`, sym, h, h, H1x);
  add(`Deriv ${sym} 15M (1 year)`, sym, m.filter(b => b.t >= h[0].t + 60 * 864e5), h);
}
if (has('gold/XAU_1h_data.jsonl')) {
  const from = Date.UTC(2020, 0, 1), h = D.goldHF('1h').filter(b => b.t >= from - 120 * 864e5), m = D.goldHF('15m').filter(b => b.t >= from);
  add('Gold 1H 2020-2025', 'XAUUSD', h.filter(b => b.t >= from), h, H1x);
  add('Gold 15M 2020-2025', 'XAUUSD', m, h);
}
for (const n of ['US500', 'NAS100']) if (has(`idx/${n}_15m.csv`)) {
  const m = D.idx15(n), h = E.resample(m, 36e5), from = m[0].t + 120 * 864e5;
  add(`${n} 1H 2021-2026`, n, h.filter(b => b.t >= from), h, H1x);
  add(`${n} 15M 2021-2026`, n, m.filter(b => b.t >= from), h);
}
// Styles: same principles, different direction filter and entry timing.
const STYLES = {
  'Original plan (Daily+4H, sweep)': { biasMode: 'both', model: 'sweep' },
  'Intraday (4H direction, sweep)': { biasMode: 'h4', model: 'sweep' },
  'Swing (Daily direction, sweep)': { biasMode: 'd1', model: 'sweep', only1H: true },
  'Advance orders (Daily+4H, BOS, OB edge)': { biasMode: 'both', model: 'poi', entryMode: 'edge', exitOnOpposingBos: false, only1H: true },
  'Original + pattern must agree': { biasMode: 'both', model: 'sweep', patternMode: 'confirm' },
};
const fmt = s => s.n ? `${String(s.n).padStart(4)} | fill ${String(Math.round(s.fill * 100)).padStart(3)}% | win ${(s.winRate * 100).toFixed(0).padStart(3)}% | ${s.netR.toFixed(1).padStart(6)}R | PF ${s.pf.toFixed(2).padStart(4)} | DD ${s.maxDDR.toFixed(1).padStart(4)}R` : '   0 trades';
const out = {};
for (const st of sets) {
  const span = `${new Date(st.entry[0].t).toISOString().slice(0, 10)} -> ${new Date(st.entry.at(-1).t).toISOString().slice(0, 10)}`;
  console.log(`\n=== ${st.name}  (${span}, spread ${SPREAD[st.sym]})`);
  out[st.name] = { span, sym: st.sym, tf: / 1H /.test(st.name) ? '1H' : '15M' };
  for (const [label, sty] of Object.entries(STYLES)) {
    if (sty.only1H && !/ 1H /.test(st.name)) continue;
    const { only1H, ...opt } = sty;
    const r = E.run(st.entry, { spread: SPREAD[st.sym], patternMode: 'off', ...st.extra, ...opt }, st.htf), s = E.stats(r.trades);
    const decided = r.signals.filter(x => x.status !== 'pending');
    s.fill = decided.length ? decided.filter(x => x.fillT).length / decided.length : 0; s.orders = decided.length;
    out[st.name][label] = s;
    console.log(label.padEnd(36) + fmt(s));
  }
}
fs.writeFileSync(path.join(__dirname, 'full_backtest_results.json'), JSON.stringify(out, null, 1));
