# SMC Signals EA for MetaTrader 5

The site's strategy, running inside MetaTrader 5 and placing the trades itself. It covers:

- your strategy on its two stacks: swing (Daily direction, 4H counters, 1H entries) and intraday (4H direction, 1H counters, 15M entries);
- the Daily trend swing.

It sends alerts to the MetaTrader 5 app on your phone.

**Start on a demo account.** The test results at the end of this page show that the swing and intraday stacks have lost money on past prices. Read them before you put real money on it.

## Files

| File | What it is |
|---|---|
| `SMC_Signals_EA.mq5` | The EA: reads prices, runs the strategy, places and manages trades, sends alerts, draws the panel |
| `SMC_Core.mqh` | The strategy engine: the site's `tgk.js` and the Daily trend swing, rewritten in MQL5 |

## What you need

- MetaTrader 5 for Windows or Mac, running while you want it to trade. An EA cannot run in the iPhone app. The phone gets the alerts.
- If your computer isn't on all day, use a VPS. MetaQuotes rents one from inside MT5: right-click your account in Navigator > Register a virtual server.
- An account whose symbols include gold, US 500 and NASDAQ 100. Deriv MT5 works.
- A **hedging** account is best. On a netting account the EA holds one trade per market.

## Install

1. In MetaTrader 5: **File > Open Data Folder**, then open `MQL5`, then `Experts`.
2. Make a folder called `SMC` there and copy both files into it.
3. Open MetaEditor (**F4** in MT5), open `Experts/SMC/SMC_Signals_EA.mq5` and press **Compile** (F7).
   - It should say "0 errors". I could not compile MQL5 where I built this: see "How it was tested".
   - If MetaEditor shows any error, send me the error lines and I'll fix them.
4. Back in MT5, right-click **Expert Advisors** in Navigator and choose **Refresh**.
5. Open one chart for each market: gold, US 500, NASDAQ 100. Any timeframe works, because the EA loads 15M and 1H itself.
6. Drag **SMC_Signals_EA** onto each chart.
   - On the **Common** tab, tick **Allow Algo Trading**.
   - On the **Inputs** tab, check the settings below, then press OK.
7. Press **Algo Trading** in the toolbar so it turns green.
   - The panel at the top left of each chart says "auto trading on".
   - The **Experts** tab at the bottom shows one line per market starting with "SMC:". It names the broker clock it found.

### Phone alerts

1. In the MT5 app on your iPhone: **Settings > Messages**. Copy your **MetaQuotes ID**.
2. In MT5 on the computer: **Tools > Options > Notifications**.
   - Tick **Enable Push Notifications** and paste the ID.
   - Press **Test**.

The EA then pushes:

- orders placed and filled;
- trades opened at market;
- trades closed (stop loss, take profit, or the strategy's own exits);
- orders it deleted, and why;
- plan limits reached;
- "stand aside" when the stacks disagree.

For a stack set to **Alerts only**, it pushes the site's "Order" and "Enter now" messages so you can trade by hand.

## What it does, step by step

Each time a 15-minute candle closes, the EA reloads closed candles from your broker:

- 2,600 1H candles and 2,600 15M candles, as the site loads;
- about 300 days of 1H candles, made into UTC daily candles, for the Daily trend swing.

It converts the candle times to UTC, as the site uses, and runs the strategy on each stack. Then, on every price change, it does the following.

1. **One signal per market, as the site shows it.** Each stack's newest signal is either:
   - **waiting**: a limit order not yet reached;
   - **live**: enter now;
   - **expired**.

   A signal you didn't take expires at the first of these:
   - price runs 0.3R past the entry;
   - 2 entry candles pass after price reached the entry (2 hours on swing, 30 minutes on intraday);
   - the stop or target is hit.

   The EA keeps this memory in MT5 global variables, so a restart doesn't bring an old signal back.
2. **Stand aside.** If two stacks point opposite ways, the EA:
   - takes nothing new;
   - deletes its waiting orders on that market.

   Open trades carry on.
3. **Waiting signal:** a limit order at the entry, with the stop and target.
   - It expires when the strategy's order time runs out (120 entry candles).
   - The EA deletes it sooner if the setup is cancelled, a newer signal replaces it, or a plan limit is reached.
4. **Live signal:** a market order, but only inside the entry window and before price runs 0.3R past the entry.
5. **Size:** risk % of your balance (default 1%) at the strategy's stop, rounded down to the lot step.
   - The EA uses your broker's contract size for this.
   - If even the smallest lot would risk more, it skips the trade and tells you.
6. **Exits:**
   - The stop and target sit at the broker.
   - The EA also closes a trade when the strategy does: the POI was liquidated, a medium counter started (small-counter trades), or the time limit passed (240 entry candles, or 10 trading days for the Daily trend swing).
7. **Your plan's limits.** These are counted from this account's history of EA trades on all markets, on your clock (UTC+2):
   - 5 trades a day;
   - 3 losses in a row ends the day;
   - −3% in a day;
   - −5% in a week.

   When a limit is reached, the EA takes nothing new and deletes its waiting orders.

### Safety rules that are not on the site

The site shows signals; it does not know which trades you hold. The EA does, so it adds these rules:

| Rule | Default | What it means |
|---|---|---|
| One trade per stack per market | on | A stack's new signal is skipped while that stack already has a trade or order on the market |
| Max per market | 3 | At most one per stack |
| No opposite trades | on | Never open a sell while the EA holds a buy on that market, or the other way round |
| US 500 and NASDAQ 100 together | Take only the first one | The site warns that they move almost together. Other choices: "Take the second at half size", "Take both" |

## Settings

| Setting | Default | Notes |
|---|---|---|
| Swing / Intraday / Daily trend swing | Trade it | Or "Alerts only" (push, no trades) or "Off" |
| Place limit orders | true | false = enter only when a signal is live |
| Risk per trade | 1% | of balance |
| Plan limits | 5 trades, 3 losses, 3% day, 5% week | as in your plan and the site's Settings |
| Your clock | UTC+2 | for "today" and "this week" |
| Broker server time | find automatically | GMT+0 (Deriv) or GMT+2/+3 (most brokers). The Strategy Tester can't measure it, so it assumes GMT+0 on Deriv and GMT+2/+3 elsewhere. Set it if your broker differs |
| Typical spread | as the site (gold 0.30, US 500 0.5, NASDAQ 1.5) | trades whose stop is under 6 spreads are skipped, as on the site |
| Measurement choices | the site's values | the numbers the videos don't give. Leave them unless you are testing |

## Differences from the site you should know about

- **Prices come from your broker, not Deriv's web feed.** Signals can differ a little from the site, more so with a broker other than Deriv.
- **Buy limits fill on the ask price.** The candles use the bid. A buy limit therefore fills slightly later than the strategy assumes.
- **Some site parts are not in the EA**, because none of them makes signals:
  - the optional advance-order scanner (off by default on the site);
  - the original-plan check shown on signals;
  - the chart-pattern layer;
  - the 24-hour forecast;
  - news.

## How it was tested

**The engine matches the site exactly.** `SMC_Core.mqh` also compiles as C++ (`research/mt5_check`). I ran it next to the site's `tgk.js` and `trendSwing` on 29 data sets:

- gold 2004-25, US 500 and NASDAQ 100 2021-26, and Deriv's own prices;
- swing, intraday and the Daily trend swing;
- with and without spread.

All 29 gave the same signals, over 30,000 in all, with the same entries, stops, targets, exits and results. A second run with array bounds checking found no errors.

**The EA was run with a simulated broker.** I converted the EA to C++ and ran it on 15M candles. The simulated broker fills limit orders and stops and checks the account history. The runs:

| Data | Trades | Same result as the engine |
|---|---|---|
| Gold, 3 months 2023-24 | 54 | 50 within 0.15R |
| Deriv gold, 4 months 2026 | 102 | 95 within 0.15R |

The trades that differ have these causes:

- the 2,600-candle history window gave slightly different targets (the site has the same window);
- a candle that hit both the stop and the target;
- an entry at market a little after the strategy's price.

A broker clock of GMT+2/+3 gave exactly the same trades as GMT+0.

**Not tested here:** compiling in MetaEditor, and real broker behaviour:

- requotes;
- minimum stop distances;
- market hours;
- order expiry rules.

Try it on a demo account and in MT5's Strategy Tester first. In the Tester, use "Every tick based on real ticks".

## Results on past prices (in R and in rand)

R is the amount risked on one trade. At 1% of a R90,000 balance, **1R = R900**.

| | Trades | Per trade | Per year | In rand per year at R900 per R |
|---|---|---|---|---|
| Swing stack, gold 2004-14 | 1,408 (about 140 a year) | −0.062R | −8.3R | about −R7,500 |
| Swing stack, gold 2015-25 | 1,697 (about 150 a year) | −0.052R | −7.8R | about −R7,000 |
| Swing stack, US 500 2021-26 | 788 | +0.020R | +3.2R | about +R2,900 |
| Swing stack, NASDAQ 100 2021-26 | 761 | −0.049R | −7.5R | about −R6,750 |
| Daily trend swing, gold 2004-14 | 270 (about 26 a year) | +0.079R | +2.0R | about +R1,800 |
| Daily trend swing, gold 2015-25 | 267 | +0.086R | +2.0R | about +R1,800 |
| Daily trend swing, US 500 2021-26 | 136 | +0.089R | +2.4R | about +R2,150 |
| Daily trend swing, NASDAQ 100 2021-26 | 130 | +0.078R | +2.0R | about +R1,800 |

All figures are after spread.

**Tuning didn't fix it.** In December 2026 I searched the measurement choices the videos leave open: 47 single changes, then 8 combinations of the best ones. I chose on gold 2004-14 only, then checked on the six other histories (`research/tgk_round3_*.txt`):

- the best combinations turned gold 2004-14 positive (+0.05R a trade);
- every one of them made gold 2015-25 worse (−0.07 to −0.11R).

That is curve-fitting, so the EA keeps the site's values.

So far, the Daily trend swing is the only part that made money on every long history. If you want only that traded, set Swing and Intraday to "Alerts only".
