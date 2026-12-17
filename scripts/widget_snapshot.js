// Snapshot for the iPhone widget: your strategy (tgk.js, every rule) on Deriv's public feed, swing and intraday,
// with the same "what to show" rules as the site. Run by .github/workflows/widget.yml every 10 minutes; the result is
// pushed to the branch widget-data as signals.json, which the widget reads.
//   node scripts/widget_snapshot.js out.json      (needs the npm package ws)
const fs = require('fs'), path = require('path'), WebSocket = require('ws');
const TGK = require(path.join(__dirname, '..', 'tgk.js'));
const OUT = process.argv[2] || 'signals.json';
const MK = [
  {sym: 'XAUUSD', dv: 'frxXAUUSD', name: 'Gold', d: 2, spread: 0.30},
  {sym: 'US500', dv: 'OTC_SPC', name: 'US 500', d: 1, spread: 0.5},
  {sym: 'NAS100', dv: 'OTC_NDX', name: 'NASDAQ 100', d: 1, spread: 1.5},
];
// the same two stacks as the site: swing = 1H entries (4H, Daily), intraday = 15M entries (1H, 4H)
const STACK = {swing: {bar: 36e5, mid: 4 * 36e5, top: 864e5}, intraday: {bar: 9e5, mid: 36e5, top: 4 * 36e5}};
const LIVE_R = 0.3, WIN_BARS = 2; // as on the site: enter-now lasts 2 entry candles and ends 0.3R past the entry

function feed() {
  const opt = {origin: 'https://kevin03-sudo.github.io'};
  if (process.env.HTTPS_PROXY) { const {HttpsProxyAgent} = require('https-proxy-agent'); const ca = fs.readFileSync('/root/.ccr/ca-bundle.crt'); Object.assign(opt, {agent: new HttpsProxyAgent(process.env.HTTPS_PROXY, {ca}), ca}); }
  const w = new WebSocket('wss://api.derivws.com/trading/v1/options/ws/public', opt);
  let id = 1; const P = new Map();
  w.on('message', d => { const m = JSON.parse(d); const p = P.get(m.req_id); if (p) { P.delete(m.req_id); p(m); } });
  const raw = o => new Promise((res, rej) => { const i = id++; const t = setTimeout(() => { P.delete(i); rej(new Error('no reply')); }, 20000);
    P.set(i, m => { clearTimeout(t); m.error ? rej(Object.assign(new Error(m.error.message), {code: m.error.code})) : res(m); }); w.send(JSON.stringify({...o, req_id: i})); });
  const req = async o => { for (let k = 0; ; k++) { try { return await raw(o); } catch (e) { if (k >= 2 || (e.code && !/Timeout|InternalServerError|RateLimit/.test(e.code))) throw e; await new Promise(r => setTimeout(r, 3000 * (k + 1))); } } };
  return new Promise((res, rej) => { w.on('open', () => res({req, close: () => w.close()})); w.on('error', rej); });
}
async function candles(req, dv, g, count) {
  let got = [], end = 'latest';
  for (let k = 0; k < 3 && got.length < count; k++) {
    const m = await req({ticks_history: dv, style: 'candles', granularity: g, count: Math.min(5000, count - got.length), end, adjust_start_time: 1});
    const c = (m.candles || []).filter(x => x.epoch % g === 0 && (!got.length || x.epoch < got[0].epoch)); if (!c.length) break;
    got = c.concat(got); end = c[0].epoch - 1; if (c.length < 500) break;
  }
  const now = Date.now() / 1000;
  return got.map(x => ({t: x.epoch * 1000, o: +x.open, h: +x.high, l: +x.low, c: +x.close, done: x.epoch + g <= now}));
}
// the site's stateOf(), without memory: 'live' (enter now), 'order' (limit order waiting) or null (nothing to do)
function stateOf(s, px, cs, bar, now) {
  const d = s.dir, risk = Math.abs(s.entry - s.sl), run = s.entry + d * LIVE_R * risk;
  if (!(risk > 0) || !isFinite(px)) return null;
  if (d > 0 ? px <= s.sl : px >= s.sl) return null;            // stop hit
  if (d > 0 ? px >= s.tp : px <= s.tp) return null;            // target reached
  let t0;
  if (s.status === 'pending') { if (d > 0 ? px > s.entry : px < s.entry) return {st: 'order', until: s.validUntil}; t0 = now; }
  else t0 = s.market ? s.bosT : s.fillT;
  if (now > t0 + WIN_BARS * bar) return null;                   // entry window over
  if (d * (px - run) >= 0) return null;                         // ran 0.3R past the entry
  if (cs.some(c => c.t > t0 && (d > 0 ? c.h >= run : c.l <= run))) return null;
  return {st: 'live', until: t0 + WIN_BARS * bar};
}
(async () => {
  const {req, close} = await feed(), now = Date.now();
  const act = await req({active_symbols: 'brief'}).catch(() => ({active_symbols: []}));
  const out = {v: 1, at: now, markets: []};
  for (const k of MK) {
    const info = (act.active_symbols || []).find(s => (s.underlying_symbol || s.symbol) === k.dv);
    const H1 = await candles(req, k.dv, 3600, 2600), M15 = await candles(req, k.dv, 900, 2600);
    const px = M15.at(-1).c, h1 = H1.filter(c => c.done), m15 = M15.filter(c => c.done);
    const sw = TGK.tgk(h1, {spread: k.spread, ...STACK.swing}), it = TGK.tgk(m15, {spread: k.spread, ...STACK.intraday});
    const sigs = [];
    for (const [hz, r, cs, bar] of [['Swing', sw, M15, 36e5], ['Intraday', it, M15, 9e5]]) {
      const s = r.signals.at(-1); if (!s || !(s.status === 'pending' || s.status === 'filled')) continue;
      const st = stateOf(s, px, cs, bar, now); if (!st) continue;
      sigs.push({hz, dir: s.dir, state: st.st, until: st.until, entry: +s.entry.toFixed(k.d), sl: +s.sl.toFixed(k.d), tp: +s.tp.toFixed(k.d), rr: +(Math.abs(s.tp - s.entry) / Math.abs(s.entry - s.sl)).toFixed(1), at: s.bosT});
    }
    sigs.sort((a, b) => (a.state === 'live' ? 0 : 1) - (b.state === 'live' ? 0 : 1) || b.at - a.at);
    const dayOpen = sw.struct?.dl?.at(-1)?.o;
    out.markets.push({sym: k.sym, name: k.name, d: k.d, price: +px.toFixed(k.d), dayOpen: dayOpen ? +dayOpen.toFixed(k.d) : null,
      open: info ? !!info.exchange_is_open : null, daily: sw.ctx?.dir || 0, h4: it.ctx?.dir || 0,
      signal: sigs[0] || null, clash: new Set(sigs.map(s => s.dir)).size > 1,
      spark: H1.slice(-48).map(c => +c.c.toFixed(k.d))});
  }
  close();
  fs.writeFileSync(OUT, JSON.stringify(out));
  console.log(out.markets.map(m => `${m.sym} ${m.price} open=${m.open} daily=${m.daily} ${m.signal ? m.signal.hz + ' ' + (m.signal.dir > 0 ? 'buy' : 'sell') + ' ' + m.signal.state + ' @' + m.signal.entry : 'no signal'}`).join('\n'));
})().catch(e => { console.error('snapshot failed:', e.message); process.exit(1); });
