// How did price move after each chart pattern / reversal signal was confirmed?
// Measures the move over the next N bars in the pattern's direction, in ATR units,
// and how often the measured-move target was hit before the pattern's own invalidation.
// Usage: node pattern_study.js [gold1h|gold15m|deriv:<sym>:<g>|idx:<name>:<tfMinutes>] [fromYear]
const E = require('../engine'), D = require('./data');
const src = process.argv[2] || 'gold1h', from = Date.UTC(+(process.argv[3] || 2020), 0, 1);
let c;
if (src === 'gold1h') c = D.goldHF('1h'); else if (src === 'gold15m') c = D.goldHF('15m');
else if (src.startsWith('deriv:')) { const [, s, g] = src.split(':'); c = D.deriv(s, +g); }
else if (src.startsWith('idx:')) { const [, n, m] = src.split(':'); c = D.idx15(n); if (+m > 15) c = E.resample(c, +m * 6e4); }
c = D.weekdays(c).filter(b => b.t >= from);
const A = E.atr(c), ev = E.patterns(c), H = [12, 24, 48];
const idx = new Map(c.map((b, i) => [b.t, i]));
const by = {};
for (const e of ev) {
  const i = e.i, a = A[i]; if (!a) continue;
  const r = by[e.name] ||= { n: 0, dir: e.dir, kind: e.kind, mv: H.map(() => []), tgt: 0, tgtN: 0 };
  r.n++;
  H.forEach((h, k) => { if (c[i + h]) r.mv[k].push(e.dir * (c[i + h].c - c[i].c) / a); });
  if (e.target != null) { // target before a 1x-pattern-height adverse move (or 96 bars)
    const risk = Math.abs(e.target - c[i].c); let hit = null;
    for (let j = i + 1; j < Math.min(c.length, i + 97); j++) {
      if (e.dir > 0 ? c[j].h >= e.target : c[j].l <= e.target) { hit = true; break; }
      if (e.dir > 0 ? c[j].l <= c[i].c - risk : c[j].h >= c[i].c + risk) { hit = false; break; }
    }
    if (hit !== null) { r.tgtN++; if (hit) r.tgt++; }
  }
}
// baseline: any bar, random direction-free drift (mean |move| for scale)
const base = H.map(h => { const v = []; for (let i = 20; i + h < c.length; i += 7) if (A[i]) v.push((c[i + h].c - c[i].c) / A[i]); return v; });
const avg = v => v.reduce((s, x) => s + x, 0) / (v.length || 1), pos = v => v.filter(x => x > 0).length / (v.length || 1);
console.log(`${src}: ${c.length} bars ${new Date(c[0].t).toISOString().slice(0, 10)} -> ${new Date(c.at(-1).t).toISOString().slice(0, 10)}`);
console.log('pattern'.padEnd(34) + 'n'.padStart(5) + H.map(h => `  +${h}b avg / %right`.padStart(20)).join('') + '   target-first');
for (const [k, r] of Object.entries(by).sort((a, b) => b[1].n - a[1].n))
  console.log(k.padEnd(34) + String(r.n).padStart(5) + r.mv.map(v => `${avg(v).toFixed(2).padStart(7)} ATR / ${(pos(v) * 100).toFixed(0).padStart(3)}%`.padStart(20)).join('') + (r.tgtN ? `   ${(r.tgt / r.tgtN * 100).toFixed(0)}% of ${r.tgtN}` : ''));
console.log('baseline (all bars, long)'.padEnd(34) + '     ' + base.map(v => `${avg(v).toFixed(2).padStart(7)} ATR / ${(pos(v) * 100).toFixed(0).padStart(3)}%`.padStart(20)).join(''));
