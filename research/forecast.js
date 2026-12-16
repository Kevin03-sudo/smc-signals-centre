// Next-24h forecast research: direction + expected range.
// Every weekday at 07:00 UTC (09:00 South Africa) predict for the next 24 hours:
//   - direction: P(price in 24h > price now)
//   - range: how far price travels up and down (in daily-ATR units)
// Walk-forward: the model for year Y is trained only on years before Y (markets pooled).
// The Deriv year (the live feed) is scored with a model trained on data before it.
// Features are computed by SMC.forecastSeries in engine.js - the same code the site runs.
//   node research/forecast.js
const E = require('../engine'), D = require('./data'), fs = require('fs'), path = require('path');
const HZ = 24, HOUR = 7;
const FEAT = ['D1 structure', '4H structure', '1-day move', '5-day move', '20-day move', 'vs 1H EMA200', 'vs daily EMA20', 'daily EMA50 slope', '1H RSI14', 'daily RSI2', 'daily RSI14', 'place in yesterday range', 'place in 20-day range', 'chart patterns (36h)', 'PDH/PDL sweep', 'volatility vs normal'];

function markets() {
  const out = [{ sym: 'XAUUSD', src: 'Gold 2004-2025', spread: 0.30, h1: D.weekdays(D.goldHF('1h')) }];
  for (const n of ['US500', 'NAS100']) out.push({ sym: n, src: `${n} 2021-2026`, spread: n === 'US500' ? 0.5 : 1.5, h1: D.weekdays(E.resample(D.idx15(n), 36e5)) });
  for (const [n, ds, sp] of [['XAUUSD', 'frxXAUUSD', 0.3], ['US500', 'OTC_SPC', 0.5], ['NAS100', 'OTC_NDX', 1.5]]) out.push({ sym: n, src: `Deriv ${n}`, spread: sp, deriv: true, h1: D.weekdays(D.deriv(ds, 3600)) });
  return out;
}
function build(m) {
  const h = m.h1, at = E.forecastSeries(h), rows = [];
  for (let i = 480; i < h.length - HZ; i++) {
    if (new Date(h[i].t).getUTCHours() !== HOUR - 1) continue;
    if (h[i + HZ].t - h[i].t > 4 * 864e5) continue; // holiday gaps
    const f = at(i); if (!f) continue;
    let up = -Infinity, dn = Infinity; for (let j = i + 1; j <= i + HZ; j++) { up = Math.max(up, h[j].h); dn = Math.min(dn, h[j].l); }
    rows.push({ t: f.t, year: new Date(f.t).getUTCFullYear(), x: f.x, y: h[i + HZ].c > f.c ? 1 : 0, ret: (h[i + HZ].c - f.c) / f.a, upA: (up - f.c) / f.a, dnA: (f.c - dn) / f.a, cost: m.spread / f.a, sym: m.sym, src: m.src });
  }
  return rows;
}
function fitLR(rows, lambda = 1, iters = 400, lr = 0.3) {
  const n = rows.length, k = rows[0].x.length, mu = Array(k).fill(0), sd = Array(k).fill(0);
  for (const r of rows) r.x.forEach((v, j) => mu[j] += v / n);
  for (const r of rows) r.x.forEach((v, j) => sd[j] += (v - mu[j]) ** 2 / n);
  sd.forEach((v, j) => sd[j] = Math.sqrt(v) || 1);
  const X = rows.map(r => r.x.map((v, j) => Math.max(-5, Math.min(5, (v - mu[j]) / sd[j]))));
  let w = Array(k).fill(0), b = 0;
  for (let it = 0; it < iters; it++) {
    const g = Array(k).fill(0); let gb = 0;
    for (let q = 0; q < n; q++) { const z = X[q].reduce((s, v, j) => s + v * w[j], b), e = 1 / (1 + Math.exp(-z)) - rows[q].y; gb += e; X[q].forEach((v, j) => g[j] += e * v); }
    w = w.map((v, j) => v - lr * (g[j] / n + lambda * v / n)); b -= lr * gb / n;
  }
  const model = { w, b, mu, sd, calib: [{ lo: 0, hi: 1, actual: 0.5, n: 0 }] };
  return { ...model, pred: x => E.forecastApply(model, x).raw };
}
module.exports = { build, fitLR, FEAT, markets };
if (require.main !== module) return;

const out = [], say = s => { out.push(s); console.log(s); };
const all = [];
for (const m of markets()) { const r = build(m); all.push(...r); say(`${m.src.padEnd(16)} ${r.length} forecast days`); }
const hist = all.filter(r => !r.src.startsWith('Deriv')), deriv = all.filter(r => r.src.startsWith('Deriv'));
const preds = [];
for (const Y of [...new Set(hist.map(r => r.year))].sort().filter(y => y >= 2008)) {
  const train = hist.filter(r => r.year < Y); if (train.length < 500) continue;
  const M = fitLR(train);
  for (const r of hist.filter(r => r.year === Y)) preds.push({ ...r, p: M.pred(r.x) });
}
const dStart = Math.min(...deriv.map(d => d.t)), finalM = fitLR(hist.filter(r => r.t < dStart));
for (const r of deriv) preds.push({ ...r, p: finalM.pred(r.x) });

const pct = v => (v * 100).toFixed(1) + '%', acc = rs => rs.filter(r => (r.p > 0.5) === !!r.y).length / rs.length;
const accuracy = {};
say('\nDIRECTION (next 24h), every prediction made on data the model had not seen:');
for (const s of [...new Set(preds.map(r => r.src))]) {
  const rs = preds.filter(r => r.src === s), base = rs.filter(r => r.y).length / rs.length, tr = rs.filter(r => r.x[0]), accT = tr.filter(r => (r.x[0] > 0) === !!r.y).length / tr.length;
  accuracy[s] = { n: rs.length, acc: +acc(rs).toFixed(3), upDays: +base.toFixed(3), followD1: +accT.toFixed(3) };
  say(`${s.padEnd(18)} n=${String(rs.length).padStart(4)} | model right ${pct(acc(rs))} | price was up on ${pct(base)} of days | simply following the Daily structure: ${pct(accT)}`);
}
say(`ALL history          model right ${pct(acc(preds.filter(r => !r.src.startsWith('Deriv'))))}`);
say(`ALL Deriv year       model right ${pct(acc(preds.filter(r => r.src.startsWith('Deriv'))))}`);
const BANDS = [[0, 0.45], [0.45, 0.5], [0.5, 0.55], [0.55, 1.01]], calib = [];
say('\nWhat the model output really meant (unseen data): model output -> share of days price went up');
for (const [lo, hi] of BANDS) { const g = preds.filter(r => r.p >= lo && r.p < hi); const a = g.filter(r => r.y).length / g.length; calib.push({ lo, hi, actual: +a.toFixed(3), n: g.length }); say(`  ${lo.toFixed(2)}-${Math.min(1, hi).toFixed(2)}: ${String(g.length).padStart(4)} days, up on ${pct(a)}`); }
say('\nWhat the final model leans on (standardized weights):');
FEAT.map((f, j) => [f, finalM.w[j]]).sort((a, b) => Math.abs(b[1]) - Math.abs(a[1])).forEach(([f, w]) => say('  ' + f.padEnd(26) + w.toFixed(3)));

const q = (arr, p) => { const s = [...arr].sort((a, b) => a - b); return s[Math.floor(p * (s.length - 1))]; };
say('\nRANGE (next 24h from 07:00 UTC), in daily-ATR units:');
const range = {};
for (const sym of ['XAUUSD', 'US500', 'NAS100']) {
  const H = hist.filter(r => r.sym === sym), Dv = deriv.filter(r => r.sym === sym);
  const mid = Dv[Math.floor(Dv.length / 2)].t, A = Dv.filter(r => r.t < mid), B = Dv.filter(r => r.t >= mid);
  const lv = rs => ({ up50: +q(rs.map(r => r.upA), .5).toFixed(3), dn50: +q(rs.map(r => r.dnA), .5).toFixed(3), up80: +q(rs.map(r => r.upA), .8).toFixed(3), dn80: +q(rs.map(r => r.dnA), .8).toFixed(3) });
  const hit = (L, rs) => ({ up80: +(rs.filter(r => r.upA <= L.up80).length / rs.length).toFixed(3), dn80: +(rs.filter(r => r.dnA <= L.dn80).length / rs.length).toFixed(3) });
  // history levels checked walk-forward: levels from years before Y applied to year Y
  const wf = { up: 0, dn: 0, n: 0 };
  for (const Y of [...new Set(H.map(r => r.year))].sort()) { const tr = H.filter(r => r.year < Y), te = H.filter(r => r.year === Y); if (tr.length < 250) continue; const L = lv(tr); te.forEach(r => { wf.n++; if (r.upA <= L.up80) wf.up++; if (r.dnA <= L.dn80) wf.dn++; }); }
  const LH = lv(H), LA = lv(A), LD = lv(Dv), hB = hit(LA, B);
  range[sym] = { ...LD, checkSecondHalf: hB, history: LH, historyWalkForward: { up80: +(wf.up / wf.n).toFixed(3), dn80: +(wf.dn / wf.n).toFixed(3) } };
  say(`${sym.padEnd(7)} history: on half the days the high gets ${LH.up50.toFixed(2)} ATR above the 07:00 price and the low ${LH.dn50.toFixed(2)} below; 80% lines +${LH.up80.toFixed(2)} / -${LH.dn80.toFixed(2)} held on ${pct(wf.up / wf.n)} / ${pct(wf.dn / wf.n)} of unseen days`);
  say(`        Deriv feed: median +${LD.up50.toFixed(2)} / -${LD.dn50.toFixed(2)}; 80% lines +${LD.up80.toFixed(2)} / -${LD.dn80.toFixed(2)}. Lines from its first half held on its second half: ${pct(hB.up80)} / ${pct(hB.dn80)}`);
}
fs.writeFileSync(path.join(__dirname, 'forecast_model.json'), JSON.stringify({ made: 'research/forecast.js', hourUTC: HOUR, horizonH: HZ, features: FEAT, w: finalM.w, b: finalM.b, mu: finalM.mu, sd: finalM.sd, calib, accuracy, range }, null, 1));
fs.writeFileSync(path.join(__dirname, 'forecast_output.txt'), out.join('\n') + '\n');
