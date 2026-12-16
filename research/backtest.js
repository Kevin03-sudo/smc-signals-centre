// Usage: node backtest.js <twelvedata-15min.json> <twelvedata-1h.json> [spread]
const fs = require('fs');
const E = require('../engine');
const load = f => JSON.parse(fs.readFileSync(f)).values.reverse().map(v => ({ t: Date.parse(v.datetime.replace(' ', 'T') + 'Z'), o: +v.open, h: +v.high, l: +v.low, c: +v.close }));
const m15 = load(process.argv[2]), h1 = load(process.argv[3]);
const spread = +(process.argv[4] || 0);
const fmt = s => s.n ? `${String(s.n).padStart(3)} trades | win ${(s.winRate*100).toFixed(0).padStart(3)}% | net ${s.netR.toFixed(1).padStart(6)}R | avg ${s.avgR.toFixed(2).padStart(5)}R | PF ${s.pf.toFixed(2).padStart(5)} | maxDD ${s.maxDDR.toFixed(1)}R | worst streak ${s.maxLossStreak}` : '  0 trades';
const variants = {
  'Plan default (OB 50%, next liquidity >=2R)': {},
  'Entry at FVG 50%': { entryMode: 'FVG' },
  'Strict TP (next level must be >=2R)': { tpMode: 'strict' },
  'Partial 50% at 1R + SL to BE': { partialR: 1 },
  'Partial 50% at 2R + SL to BE': { partialR: 2 },
  'No opposing-BOS exit': { exitOnOpposingBos: false },
  'Discount/premium filter on 4H': { requireDiscount: true },
  'Walk away after a win': { stopAfterWin: true },
  'Sessions 07-16 UTC continuous': { sessions: [[7, 16]] },
  'No session filter (control)': { sessions: [[0, 24]] },
};
for (const [tf, data] of [['15M entries', m15], ['1H entries', h1]]) {
  console.log(`\n=== ${tf}: ${new Date(data[0].t).toISOString().slice(0,10)} -> ${new Date(data.at(-1).t).toISOString().slice(0,10)} (spread ${spread})`);
  for (const [name, v] of Object.entries(variants)) {
    const opt = { spread, ...v };
    if (tf === '1H entries') Object.assign(opt, { orderValidBars: 8, sweepToBosBars: 12 });
    const { trades } = E.run(data, opt, h1);
    console.log(name.padEnd(46), fmt(E.stats(trades)));
  }
}
if (process.env.LIST) { const { trades } = E.run(m15, { spread }, h1); for (const t of trades) console.log(new Date(t.fillT).toISOString().slice(0,16), t.dir>0?'BUY ':'SELL', t.entry.toFixed(5), 'sl', t.sl.toFixed(5), 'tp', t.tp.toFixed(5), 'rr', t.rr.toFixed(1), t.why.padEnd(7), t.r.toFixed(2)+'R', t.tag); }
