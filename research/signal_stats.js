// Per-market numbers shown on each signal card: out of all setups like this one (all data,
// each setup played out on its own), how many filled, how many of those reached take profit,
// and the average result after spread. Reads the rows written by edge.js.
//   node research/edge.js && node research/signal_stats.js
const D = require('./data'), fs = require('fs'), path = require('path');
const rows = JSON.parse(fs.readFileSync(path.join(D.DIR, 'edge_rows.json')));
const KIND = { plan: r => r.biasBoth && r.inSess, h4: r => r.h4ok && r.inSess, d1: r => r.d1ok && r.inSess };
const out = {};
for (const sym of ['XAUUSD', 'US500', 'NAS100']) for (const tf of ['1H', '15M']) for (const [k, f] of Object.entries(KIND)) {
  const g = rows.filter(r => r.sym === sym && r.tf === tf && f(r)), fl = g.filter(r => r.filled);
  if (!g.length) continue;
  out[`${sym}|${tf}|${k}`] = { setups: g.length, fill: +(fl.length / g.length).toFixed(3), tp: +(fl.filter(r => r.res.liq > 0).length / (fl.length || 1)).toFixed(3), avgR: +(fl.reduce((s, r) => s + r.res.liq, 0) / (fl.length || 1)).toFixed(3), from: [...new Set(g.map(r => r.set))] };
}
fs.writeFileSync(path.join(__dirname, 'signal_stats.json'), JSON.stringify(out, null, 1));
for (const [k, v] of Object.entries(out)) console.log(k.padEnd(18), `${v.setups} setups, filled ${(v.fill * 100).toFixed(0)}%, TP hit on ${(v.tp * 100).toFixed(0)}% of filled, avg ${v.avgR}R`);
