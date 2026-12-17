// Round 3 of "make it profitable without changing the rules": the MEASUREMENT choices the videos give no number for
// (TGK_RULES.md section 9), plus the plan's "at least 2R" and the order/trade life. Rounds 1-2 (tgk_improve.js) tried exits.
// Protocol: every choice is made on the development set (Gold 2004-14) only; the other 6 sets are never used for choosing.
//   node research/tgk_round3.js oat            -> one change at a time on the development set (tgk_round3_oat.txt)
//   node research/tgk_round3.js check '<json>' -> named option sets on all 7 sets (tgk_round3_check.txt)
const fs = require('fs'), path = require('path');
const { markets } = require('./tgk_test');
const { evalSet, show } = require('./tgk_improve');
const OAT = [
  ['h1Piv', [2, 4, 5]], ['poiPiv', [1, 3]], ['wickRatio', [1.25, 2, 3]], ['lgWickX', [2, 3]],
  ['robAtr', [0.75, 1.5]], ['robMax', [5, 12]], ['moveAtr', [0.3, 1]], ['brkRun', [3]], ['obBigAtr', [1, 2]], ['obSeries', [2, 4]],
  ['nsAtr', [6, 10]], ['nsCandleAtr', [2, 4]], ['slBufAtr', [0, 0.25, 0.5, 1]], ['entryPct', [0.25, 0.75]],
  ['minRR', [2.5, 3, 4]], ['orderBars', [24, 48, 72]], ['maxBars', [48, 120]], ['h4Piv', [2, 5]], ['h4Slight', [0, 0.5]],
  ['sessions', [[[7, 17]], [[0, 21]], [[12, 21]]]], ['tpZones', ['htf']],
];
if (require.main === module) {
  const M = markets(), mode = process.argv[2] || 'oat', out = [], say = s => { out.push(s); console.log(s); };
  if (mode === 'oat') {
    const dev = M[0], base = evalSet(dev, {}, false);
    say(`Development set only (${dev.name}): one measurement choice changed at a time. avg R/trade after spread, trades, R/yr, max drawdown, profit factor.`);
    say(`${'as now'.padEnd(34)} ${show(base)}`);
    for (const [k, vals] of OAT) for (const v of vals) { const m = evalSet(dev, { [k]: v }, false); say(`${(k + '=' + JSON.stringify(v)).padEnd(34)} ${show(m)}  ${m.n ? (m.avg - base.avg >= 0 ? '+' : '') + (m.avg - base.avg).toFixed(3) : ''}`); }
    fs.writeFileSync(path.join(__dirname, 'tgk_round3_oat.txt'), out.join('\n') + '\n');
  } else {
    const sets = JSON.parse(process.argv[3]);
    say('avg R/trade after spread, trades, R/yr, max drawdown, profit factor. Gold 2004-14 = development set (chosen on); the other 6 were never used for choosing.');
    for (const { name, opt } of sets) { say(`\n== ${name}: ${JSON.stringify(opt)}`); for (const mk of M) say(`  ${mk.name.padEnd(16)} ${show(evalSet(mk, opt, false))}`); }
    fs.appendFileSync(path.join(__dirname, 'tgk_round3_check.txt'), out.join('\n') + '\n');
  }
}
