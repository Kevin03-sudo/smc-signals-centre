// Gold backtest of the SMC plan on public XAUUSD history (broker time = New York + 7h).
// Usage: node gold_backtest.js <XAU_15m_data.jsonl> <XAU_1h_data.jsonl>
const fs = require('fs'), E = require('../engine');
const nthSunday = (y, m, n) => { const d = new Date(Date.UTC(y, m, 1)); const first = (7 - d.getUTCDay()) % 7; return Date.UTC(y, m, 1 + first + 7 * (n - 1)); };
const nyOffset = ms => { const y = new Date(ms).getUTCFullYear(); const s = nthSunday(y, 2, 2) + 2 * 36e5, e = nthSunday(y, 10, 1) + 2 * 36e5; return ms >= s && ms < e ? 4 : 5; };
const load = (f, from) => fs.readFileSync(f, 'utf8').trim().split('\n').map(l => JSON.parse(l)).map(d => {
  const [a, b] = d.Date.split(' '); const [Y, M, D] = a.split('.').map(Number); const [h, m] = b.split(':').map(Number);
  const nyWall = Date.UTC(Y, M - 1, D, h, m) - 7 * 36e5;           // broker clock -> New York wall clock
  return { t: nyWall + nyOffset(nyWall) * 36e5, o: d.Open, h: d.High, l: d.Low, c: d.Close };  // -> UTC
}).filter(c => c.t >= from);
const from = Date.UTC(2020, 0, 1);
const m15 = load(process.argv[2], from), h1 = load(process.argv[3], from - 120 * 864e5);
const fmt = s => s.n ? `${String(s.n).padStart(4)} trades | win ${(s.winRate*100).toFixed(0).padStart(3)}% | net ${s.netR.toFixed(1).padStart(6)}R | avg ${s.avgR.toFixed(2).padStart(5)}R | PF ${s.pf.toFixed(2).padStart(5)} | maxDD ${s.maxDDR.toFixed(1).padStart(5)}R | worst streak ${s.maxLossStreak}` : '   0 trades';
const base = { spread: 0.30 };
const variants = {
  'PLAN DEFAULT (OB 50%, >=2R, partial 2R, kill zones)': {},
  'No partial (full position to target)': { partialR: 0 },
  'Entry at FVG 50%': { entryMode: 'FVG' },
  'Strict TP (next level itself >=2R)': { tpMode: 'strict' },
  'Discount/premium filter (4H)': { requireDiscount: true },
  'Major liquidity sweeps only (no inducement)': { sweepInducement: false },
  'No opposing-BOS exit': { exitOnOpposingBos: false },
  'Walk away after a win': { stopAfterWin: true },
  'Min RR 3': { minRR: 3 },
  'CONTROL: no D+4H bias filter': { _nobias: true },
  'CONTROL: no session filter': { sessions: [[0, 24]] },
};
const years = [2020, 2021, 2022, 2023, 2024, 2025];
for (const [tf, data, extra] of [['15M entries', m15, {}], ['1H entries', h1.filter(c => c.t >= from), { orderValidBars: 8, sweepToBosBars: 12 }]]) {
  console.log(`\n=== GOLD ${tf}  ${new Date(data[0].t).toISOString().slice(0,10)} -> ${new Date(data.at(-1).t).toISOString().slice(0,10)}  (spread $0.30)`);
  for (const [name, v] of Object.entries(variants)) {
    const opt = { ...base, ...extra, ...v };
    const { trades } = E.run(data, opt, h1);
    console.log(name.padEnd(52), fmt(E.stats(trades)));
    if (name.startsWith('PLAN')) {
      for (const y of years) { const ty = trades.filter(t => new Date(t.fillT).getUTCFullYear() === y); console.log(`   ${y}`.padEnd(52), fmt(E.stats(ty))); }
      const by = k => { const m = {}; for (const t of trades) (m[t[k]] ||= []).push(t); return Object.entries(m).map(([g, ts]) => `${g}: ${fmt(E.stats(ts))}`).join('\n      '); };
      console.log('   by session\n      ' + by('session')); console.log('   by sweep type\n      ' + by('sweepKind'));
      console.log('   by exit\n      ' + by('why'));
    }
  }
}
