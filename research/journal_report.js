// Reads the EA's trade journal(s) (MQL5/Files/SMC_journal_<symbol>.csv) and reports real results by what was true at
// the time: stack, signal kind, side, UTC hour, entry type, and the costs paid (spread and slippage).
//   node research/journal_report.js <file.csv> [more.csv ...]
const fs = require('fs');
const rows = [];
for (const f of process.argv.slice(2)) {
  const [head, ...lines] = fs.readFileSync(f, 'utf8').trim().split(/\r?\n/), H = head.split(',');
  for (const l of lines) { const v = l.split(','), o = {}; H.forEach((k, i) => o[k] = v[i]); rows.push(o); }
}
if (!rows.length) { console.log('usage: node research/journal_report.js <SMC_journal_XAUUSD.csv> ...'); process.exit(); }
const fills = new Map(); for (const r of rows) if (r.event === 'limit filled' || r.event === 'market entry') fills.set(r.symbol + r.ticket, r);
const ex = rows.filter(r => r.event === 'exit' && r.result_R !== '').map(r => ({ ...r, R: +r.result_R, fill: fills.get(r.symbol + r.ticket) }));
const placed = rows.filter(r => r.event === 'order placed').length, filled = rows.filter(r => r.event === 'limit filled').length;
const f3 = x => (x >= 0 ? '+' : '') + x.toFixed(3);
const line = (name, a) => { if (!a.length) return; const tot = a.reduce((s, r) => s + r.R, 0); let eq = 0, pk = 0, dd = 0; for (const r of a) { eq += r.R; pk = Math.max(pk, eq); dd = Math.max(dd, pk - eq); }
  console.log(`  ${name.padEnd(30)} ${String(a.length).padStart(5)} trades  win ${String(Math.round(100 * a.filter(r => r.R > 0).length / a.length)).padStart(3)}%  avg ${f3(tot / a.length)}R  total ${f3(tot)}R  worst drawdown ${dd.toFixed(1)}R`); };
const by = (title, key) => { console.log(`\n${title}`); const g = {}; for (const r of ex) (g[key(r)] ||= []).push(r); for (const k of Object.keys(g).sort()) line(k, g[k]); };
console.log(`Closed trades: ${ex.length}. Limit orders placed ${placed}, filled ${filled} (${placed ? Math.round(100 * filled / placed) : 0}%).`);
line('all', ex);
by('By market', r => r.symbol);
by('By stack', r => r.stack);
by('By signal kind', r => `${r.stack} ${r.kind}`);
by('By side', r => r.side);
by('By entry type', r => r.fill ? r.fill.event : 'unknown');
by('By UTC hour of the entry', r => r.fill ? `${String(r.fill.utc_hour).padStart(2, '0')}:00` : 'unknown');
by('By how it ended', r => r.note);
const sl = ex.filter(r => r.fill && r.fill.slippage !== '').map(r => +r.fill.slippage), spr = ex.filter(r => r.fill).map(r => +r.fill.spread);
if (sl.length) console.log(`\nCosts at entry: average slippage ${(sl.reduce((a, b) => a + b, 0) / sl.length).toFixed(3)} (negative = worse than planned), average spread ${(spr.reduce((a, b) => a + b, 0) / spr.length).toFixed(3)}`);
