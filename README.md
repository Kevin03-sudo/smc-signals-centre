# SMC Signals Centre

Kev's SMC trading plan turned into three working parts:

| Part | What it does | Where |
|---|---|---|
| **TradingView strategy** | Scans XAUUSD / US500 / NAS100 on 15M or 1H, draws sweeps, BOS, order blocks and levels, sends phone alerts, and backtests the plan in Strategy Tester | `tradingview/SMC_Signals_Centre.pine` |
| **Signals Centre website** | Scans live market data (Deriv by default, no account or key needed; OANDA optional) for gold, US500 and NAS100 with the plan's rules and shows signals with entry, SL, TP and lot size. Also has the "can I trade?" desk, signal checker, journal and weekly review | `index.html` + `engine.js` (GitHub Pages) |
| **Claude artifact version** | Same desk/journal without live scanning, synced through Claude | `app/index.html` |
| **Research engine** | The same rules in JavaScript; the website runs this exact file | `engine.js`, `research/*.js` |

## Daily workflow
1. **Before London (07:00 UK):** open the app → *Today*. Set the bias board (Daily + 4H for each instrument), add red-folder USD news, tick the checklist.
2. **TradingView alert arrives** → copy the alert text → app → *Check a signal* → *Fill from alert*. Confirm on the chart. The app checks every rule and gives the lot size.
3. **Take it only if it says "Take it".** Place the limit order with SL and TP at your broker, then *Log trade as taken*.
4. **When it closes:** *Journal* → close the trade, note emotion, mistakes and a screenshot.
5. **Weekend:** *Review* tab → write the weekend review.

## TradingView setup
1. Pine Editor → paste `SMC_Signals_Centre.pine` → *Add to chart*. If you see a compile error, send me the line number and message.
2. Chart: your broker's symbol (e.g. `OANDA:XAUUSD`, `OANDA:SPX500USD`, `OANDA:NAS100USD`), 15-minute.
3. Inputs: *Account balance used for risk* = 5053, and check *Units per 1.0 lot*.
4. Alert: Condition *SMC Signals Centre* → *alert() function calls only* → Notify in app. One alert per instrument.
5. **Backtest before trading it live:** open *Strategy Tester* on each instrument. Look at net profit, profit factor, max drawdown and number of trades. Fewer than ~50 trades is not enough to trust.

## Live signals on the website
1. Open the website and go to **Live signals**. It connects to Deriv's free public price feed by itself: no account, no key.
2. It checks gold, US500 and NAS100 every minute (1H by default; 15M can be chosen) and shows any setup with entry, SL, TP, R:R and lot size.
3. Turn on **Alerts** to get a sound and a browser notification when a new setup appears.
4. Before you place an order, check the levels on your broker's own chart. Deriv's prices can be slightly different from your broker's, especially on the US500 and NAS100 indices.

Optional: if you have an OANDA account, choose OANDA under **Change data source** and paste its API token.

An OANDA token, if you use one, is stored only in your browser and sent only to OANDA. The journal on the website is saved in that browser: use *Plan and settings → Back up* to move it between devices.

## Gold backtest (XAUUSD, public history 2012 to Sep 2025, $0.30 spread)
| Test | Trades | Win rate | Net | Profit factor |
|---|---|---|---|---|
| 15M entries, 2020–2025 | 140 | 28% | −35.9R | 0.66 |
| 1H entries, 2020–2025 | 25 | 52% | +5.2R | 1.43 |
| 1H entries, 2012–2019 (unseen) | 45 | 29% | −7.9R | 0.76 |

Verdict: coded as fixed rules, the plan has **no proven edge** on gold. 15M lost clearly. 1H is roughly breakeven over 70 trades. The website defaults to 1H. Forward-test on demo for 20+ trades before risking real money. Run it again with `node research/gold_backtest.js <XAU_15m.jsonl> <XAU_1h.jsonl>` (data: huggingface.co/datasets/ZombitX64/xauusd-gold-price-historical-data-2004-2025).

## Research so far (EUR/USD sanity check)
- The engine is built and runs without errors. Every rule in the plan is coded: D+4H bias, liquidity/inducement sweep, BOS on close, OB/FVG 50% entry, minimum 2R to the next liquidity, kill zones, 5 trades a day, 3 losses in a row, -3% day, -5% week.
- The only free intraday history available here was **EUR/USD** (Oct–Dec 2026 on 15M, May–Dec 2026 on 1H). Over that period the strict plan produced **only 2–5 filled trades**. That proves the plan is very selective, but **it is far too few to say whether it makes money**. No settings were tuned on it, to avoid fitting noise.
- A filter breakdown on 52 days of EUR/USD 15M: 1,041 sweeps → 148 BOS → 60 aligned with D+4H → 20 in a kill zone → 13 with a 2R target → 5 filled. Expect roughly **1–3 A+ setups per instrument per week**. That matches your "be patient" rule.
- One fix came out of testing: stops are kept at least 1× ATR away. Stops right at the sweep wick came out at 2–6 pips and are too easily wicked out by noise or the spread.
- **Real validation needs gold/index data:** run the TradingView Strategy Tester (step 5 above) or give a free Twelve Data API key and the engine can be run on 1–2 years of XAU/USD.

Nothing here guarantees profit. Use the backtest plus 20+ demo or small-size trades logged in the journal before you trust it with full risk.
