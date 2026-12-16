// Shared data loaders for the research scripts. Data files are not in the repo (see README).
const fs = require('fs'), path = require('path');
const DIR = process.env.SMC_DATA || path.join(__dirname, 'data'); // put gold/, deriv/, idx/ here
const nthSunday = (y, m, n) => { const d = new Date(Date.UTC(y, m, 1)); return Date.UTC(y, m, 1 + (7 - d.getUTCDay()) % 7 + 7 * (n - 1)); };
const nyOffset = ms => { const y = new Date(ms).getUTCFullYear(); return ms >= nthSunday(y, 2, 2) + 72e5 && ms < nthSunday(y, 10, 1) + 72e5 ? 4 : 5; };
// HF ZombitX64 gold (broker clock = New York + 7h) -> UTC
function goldHF(tf) {
  const f = path.join(DIR, 'gold', `XAU_${tf}_data.jsonl`);
  return fs.readFileSync(f, 'utf8').trim().split('\n').map(l => JSON.parse(l)).map(d => {
    const [a, b] = d.Date.split(' '); const [Y, M, D] = a.split('.').map(Number); const [h, m] = b.split(':').map(Number);
    const w = Date.UTC(Y, M - 1, D, h, m) - 7 * 36e5; return { t: w + nyOffset(w) * 36e5, o: d.Open, h: d.High, l: d.Low, c: d.Close };
  });
}
// Deriv candles downloaded with research tools: [[epoch, o, h, l, c], ...]
function deriv(sym, g) { const f = path.join(DIR, 'deriv', `${sym}_${g}.json`); return JSON.parse(fs.readFileSync(f)).map(([e, o, h, l, c]) => ({ t: e * 1000, o, h, l, c })); }
// 15-minute bars built from Dukascopy tick data (CarlosSilva1 on Hugging Face): CSV time,o,h,l,c (UTC)
function idx15(name) {
  const f = path.join(DIR, 'idx', `${name}_15m.csv`);
  const m = new Map();
  for (const l of fs.readFileSync(f, 'utf8').trim().split('\n')) { const [ts, o, h, lo, c] = l.split(','); const t = Date.parse(ts.replace(' ', 'T') + 'Z'); m.set(t, { t, o: +o, h: +h, l: +lo, c: +c }); }
  return [...m.values()].sort((a, b) => a.t - b.t);
}
const weekdays = c => c.filter(b => { const w = new Date(b.t).getUTCDay(); return w >= 1 && w <= 5; });
module.exports = { DIR, goldHF, deriv, idx15, weekdays };
