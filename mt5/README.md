# SMC Signals EA for MetaTrader 5

Version 3 trades your SMC strategy, improved by tests on 23 years of prices.

| | Markets | What it does | Default |
|---|---|---|---|
| **Liquidity sweep** (SMC) | US 500, NASDAQ 100, US 30 | Buys when a 1H candle goes below the previous day's low and closes back above it. Sells at the first strong New York close (above 60% of the session's range), or after 10 sessions | trades, 0.5% risk |
| **SMC trend buy** (SMC) | Gold | Takes your own swing and intraday **buys**, but only when gold is above its 200-day average. A trailing stop replaces the fixed target | trades, 1% risk |
| Index momentum (not SMC) | US 500, NASDAQ 100, Germany 40 | Every half hour of the stock-market session, follows price when it is unusually far from the open. Flat by the close | trades, 0.5% risk (Germany 40: 0.25%) |
| Swing, Intraday, Daily trend swing | gold, US 500, NASDAQ 100 | Your strategy with its original stops and targets, unchanged | alerts only |
| Index dip, Gold trend (not SMC) | | The other rules of version 2 | off |

**To trade SMC only,** set "Index momentum" to Off, or leave Germany 40 without the EA and do the same on the other charts.

It also shows the site's price-action analysis on each chart, and sends alerts to the MetaTrader 5 app on your phone.

**No EA can promise profit.** Read the results below, then run it on a demo account first. [INSTALL.md](INSTALL.md) walks through every step.

## What was wrong with the strategy, and what changed

I took every entry your strategy gave on gold, US 500 and NASDAQ 100 from 2003 to 2026 (over 38,000) and measured what price did next.

- **On average, price moved no better after an entry than after a random entry in the same direction.** With no edge in the entry, the spread and overnight interest turn it into a loss.
- **Sells lost most,** on all three markets.
- **Filters and new exits didn't rescue it on the indices:** 200-day trend, premium and discount, five kinds of exit, a Weekly/Daily/4H version.

Two parts of SMC did hold up, and those are what the EA now trades:

1. **The sweep of the previous day's low on US indices.** Your rules already count sweeps of previous highs and lows as entries. This one made money on all three US indices in all three periods tested (2003-14, 2015-20, 2021-26). It beat every one of 300 sets of random buys on NASDAQ 100 and US 500. US 30 wasn't used to find it, and it worked there too. It failed on six stock indices outside the US, on the US 2000 in recent years, and on gold. Sells after a sweep of the previous day's high lost.
2. **Your buys on gold, in an uptrend, with a trailing stop.** The profit here comes from the trend and the exit: random buys in the same uptrends did about as well. With about 10 trades a year, it could still be luck.

Your engine (`SMC_Core.mqh`) is unchanged, so the zones, signals and alerts still match the site.

## Results

These come from the EA's own code, run in a simulated broker on prices from 2003 (gold from 2006) to December 2026. Spread and overnight interest are taken off. R is the amount risked on one trade.

| | 2003-14, per trade | 2015-26, per trade | 2024-26, per trade |
|---|---|---|---|
| Liquidity sweep, NASDAQ 100 | +0.035R (731 trades) | +0.043R (798) | +0.026R (194) |
| Liquidity sweep, US 500 | +0.030R (796) | +0.035R (799) | +0.042R (196) |
| Liquidity sweep, US 30 | +0.020R (767) | +0.030R (792) | +0.072R (194) |
| SMC trend buy, gold | +0.160R (89) | +0.255R (114) | +0.728R (32) |
| Index momentum, NASDAQ 100 | +0.031R (1,596) | +0.057R (1,553) | +0.043R (390) |
| Index momentum, US 500 | +0.058R (1,668) | +0.034R (1,579) | +0.008R (416) |
| Index momentum, Germany 40 | +0.013R (2,077) | +0.016R (1,954) | +0.023R (485) |

About two sweep trades in three win. One in ten hits its stop.

All of it on one account since 2015, with the default risk and your plan's limits:

| | Trades a year | Average a year | Deepest fall | Losing years | 2022 | 2025 | 2026 |
|---|---|---|---|---|---|---|---|
| **Version 3 as set** | 568 | +13.1% | 12% | 0 of 12 | +4.5% | +21.6% | +8.1% |
| SMC rules only | 206 | +5.5% | 14% | 3 of 12 | **−9.2%** | +20.9% | +5.2% |
| SMC rules only, no gold | 197 | +3.2% | 12% | 2 of 12 | −9.1% | +5.1% | +3.7% |
| Version 3 without gold | 562 | +10.2% | 11% | 0 of 12 | +3.1% | +6.0% | +4.9% |
| Version 2.1 | 482 | +9.0% | 10% | 0 of 12 | | +4.7% | +1.9% |

These falls count closed trades only. With open trades counted they are deeper.

What to know before you trust it:

- **Expect less than this.** I chose the sweep rule after looking at the whole history, so there is no untouched period left to prove it on. Only new prices can do that.
- **The SMC part is the smaller half.** It made about 5.5% a year alone. Momentum is on because it earns at other times and carried the account through 2022.
- **The sweep loses when US indices fall for months.** 2018 and 2022 were its worst years on all three.
- **The edge per trade is thin and needs low costs.** At twice the tested index cost, sweeps on US 500 since 2021 made almost nothing (+0.004R). At over three times, they lost.
- **A few trades matter a lot.** Without the best 1% of trades, the whole account since 2015 makes 2% a year instead of 13%.
- **Much of 2025 came from gold's rise.** Gold has about 10 trades a year, so its result is the least certain.
- **The three US indices often sweep on the same day.** Together they can risk 1.5% at once.
- **Momentum needs a computer that is always on.** Entering 15 minutes late lost half to three quarters of its edge since 2015. The sweep rule doesn't mind being up to an hour late, but the EA must be running to see it: about half the sweeps come outside New York hours.

### Can your balance trade it?

The smallest lot decides. The EA reads the lot size and value from your broker, so micro accounts need no setting: 1 micro lot (0.01 of a normal lot) is sized as what it is.

On R90,000 (about $5,000):

| Rule | Trades when the smallest lot is at most |
|---|---|
| Liquidity sweep | $0.01 a point on NASDAQ 100 and US 30, $0.10 on US 500. At $0.10, NASDAQ 100 skips about four sweeps in five and US 30 skips all |
| Index momentum | $0.10 a point |
| SMC trend buy, gold | about 0.2 ounce. With 1 micro lot = 1 ounce, a smallest lot of 0.1 or 0.01 works and 1 doesn't |

When it starts, the EA prints what the smallest lot risks on your account (Experts tab and Signals page).

## Files

| File | What it is |
|---|---|
| `SMC_Signals_EA.mq5` | The EA: reads prices, runs the strategy, places and manages trades, sends alerts, draws the analysis and the panel |
| `SMC_Core.mqh` | The strategy engine: the site's `tgk.js` and the Daily trend swing, rewritten in MQL5 |
| `SMC_Edge.mqh` | The traded rules: the liquidity sweep, the gold trend and trailing stop, momentum, and the New York and Frankfurt calendars |
| `SMC_Patterns.mqh` | The site's chart patterns (`engine.js`), rewritten in MQL5. Shown as support only, never used to trade |
| `INSTALL.md` | Step-by-step install and connection guide |

## What you need

- MetaTrader 5 for Windows or Mac, running while you want it to trade. An EA cannot run in the iPhone app. The phone gets the alerts.
- If your computer isn't on all day, use a VPS. MetaQuotes rents one from inside MT5: right-click your account in Navigator > Register a virtual server.
- An account whose symbols include gold, US 500 and NASDAQ 100. Deriv MT5 works.
- A **hedging** account is best. On a netting account the EA holds one trade per market.

## Install

Follow [INSTALL.md](INSTALL.md). In short:

1. Copy the four files into `MQL5/Experts/SMC`.
2. Compile `SMC_Signals_EA.mq5` in MetaEditor.
3. Drag it onto one chart each of gold, US 500, NASDAQ 100, US 30 and Germany 40, with **Allow Algo Trading** ticked.
4. Press **Algo Trading** on the toolbar.
5. For phone alerts, enter your MetaQuotes ID under **Tools > Options > Notifications**.

## On the chart

The chart is set to black, with green candles going up and red candles going down. The lines and zones on the chart use bright colours that read on black. The panel is white with dark text, and it grows with Windows display scaling (125%, 150%...), so the box always covers every word. To keep your own colours, set "Black chart, green candles..." to false.

To keep the chart clear, the panel shows one page at a time, and **Hide** folds it away. Its pages hold everything on the site's Analysis page:

| Page | What it shows |
|---|---|
| Price action | The summary ("Buyers lead on the Daily, and the 4H is ..."). The Daily and 4H trend, each with its swing high and low and the close that would turn it. Where price is in the 4H range, with a bar and the premium or discount reading. The strategy step: the live signal or waiting order, or what the strategy is waiting for. A colour legend |
| Today | The move from today's open, and today's range against the 14-day average. Yesterday's high and low: swept, broken by a 1H close, or not reached, with the distance. The chart patterns of the last 2 days, each marked up or down |
| Zones | Every untouched zone near price, as on the site: up to 3 sell zones above, the zones price is inside, and up to 3 buy zones below. Each row shows timeframe, type, buy or sell, price range, distance from price, when it formed (your time) and how often it was swept |
| Signals | Each traded rule: its trade, or what it is waiting for, and what the smallest lot risks. Then each stack's state, the signal to act on with its pattern check, your plan's limits, and the EA's last action |

On the chart itself:

- up to 8 live zones (Daily, 4H and 1H) inside the visible price range, the newest first, each as a dark fill with a thin edge and its name. A zone that sits mostly inside one already drawn on the same side is left off, and a name that would sit on another name is skipped (hover for it). "Most zones drawn on the chart" sets the number.
- the Daily swing high and low (blue, dashed). The 4H swings and yesterday's high and low are on the panel, not the chart;
- where the strategy says buyers or sellers found value (teal): during a medium counter, "Value: buys at or below" and the counter's high; during a 4H counter, its target;
- on the timeframe you have open (15M, 1H, 4H, Daily...): the last swing points named HH, HL, LH or LL, the last 3 breaks of structure (a dotted line from the swing to the candle that closed past it, named BOS, or CHoCH when it turned the trend), and the last direct sweeps of a swing (wick past it, close back), one per swing;
- the main signal's entry, stop and target (gold, red, green) until the EA has an order for it.

Nothing is deleted and drawn again each second, so nothing flashes: each drawing stays and moves only when the chart changes. Every line is named at the right edge. Levels at the same price share one name. Hover over a zone or line for its details.

What it looks like, drawn by the checking simulator from real gold data (MT5's own fonts differ a little):

![Price action page on a gold H1 chart](preview.png)

![The Today, Zones and Signals pages](preview_pages.png)

With **Algo Trading off**, the EA only draws. It places no trades and sends no alerts. So you can keep watching the analysis in your own MT5 while a virtual server trades.

![The Signals page on a NASDAQ 100 chart](preview_signals.png)

## How the rules trade

- **Entries are at market,** with the stop at the broker from the first second. Liquidity sweep: 2 daily ATR. SMC trend buy: 2 daily ATR, moved up only. Index momentum: half a daily ATR.
- **They don't use a target.** The rule closes the trade.
- **A "day" for the sweep** ends at 17:00 New York (midnight or 23:00 in South Africa). It uses closed 1H candles, day and night.
- **A sweep trade lasts about two days** on average, so it pays overnight interest.
- **The SMC trend buy enters when your signal does:** at the close of the candle that gave it, or that reached a waiting order. Your zones, sweeps and direction rules decide the entry, as on the site.
- **Momentum skips** US holidays, early closes and days with missing candles.
- **They survive a restart.** Everything is worked out from the open trade and the candles.
- **Each rule holds one trade per market,** separate from trades of the original stacks. On a netting account, the EA holds one trade per market in all.
- **If you close a momentum trade by hand,** the EA may open it again at the next half hour.
- **Your plan's limits count these trades too.**

## What your strategy does, step by step

This applies to alerts, and to trades if you set a stack to "Trade it".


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
   - −3% in a day, counting losses on open trades;
   - −5% in a week, counting losses on open trades;
   - 20% below the EA's best result, which stops new trades until you raise the limit or move the start date.

   When a limit is reached, the EA takes nothing new and deletes its waiting orders.

### Safety rules that are not on the site

The site shows signals; it does not know which trades you hold. The EA does, so it adds these rules:

| Rule | Default | What it means |
|---|---|---|
| One trade per stack per market | on | A stack's new signal is skipped while that stack already has a trade or order on the market |
| Max per market | 3 | At most one per stack |
| No opposite trades | on | Never open a sell while the EA holds a buy on that market, or the other way round |
| US 500 and NASDAQ 100 together | Take only the first one | The site warns that they move almost together. Other choices: "Take the second at half size", "Take both" |

## Trade journal

With **Journal** on (the default), the EA appends one line per order placed, limit filled, market entry, order cancelled and exit to
`MQL5/Files/SMC_journal_<symbol>.csv`: time, UTC hour, stack, signal kind, side, planned entry, stop, target, price got, slippage, lots, spread,
Daily direction and phase, and on exits the result in R (profit ÷ the money risked) and in account money. `research/journal_report.js` turns the
files into a report by market, stack, kind, side, entry type, hour and exit reason, with average slippage and spread. Checked in the simulator:
83 exits written for 83 closed trades.

## Settings

| Setting | Default | Notes |
|---|---|---|
| Liquidity sweep / SMC trend buy | Trade it | Or "Alerts only" (push, no trades) or "Off" |
| Index momentum | Trade it | "Off" for SMC only |
| Index dip / Gold trend | Off | Version 2's other rules. The gold trend overlaps with the SMC trend buy, so don't run both |
| Risk of each rule | sweep 0.5%, SMC trend buy 1%, momentum 0.5% (Germany 40 0.25%) | The US indices often trade together, so sweeps can add up to 1.5% |
| When the smallest lot risks more | up to 1% | The EA still takes the smallest lot up to this risk |
| Widest spread to enter | sweep 4, momentum 1.5, gold 5 hundredths of a percent | 1.5 is about 4 points on NASDAQ 100 at 27,000 and 1.1 on US 500 at 7,400 |
| Stop at a drawdown | 20% | Counts only the EA's own trades, so deposits and withdrawals don't matter |
| Which market this chart is | from the symbol's name | Set it if your broker uses an unusual name |
| Swing / Intraday / Daily trend swing | Alerts only | Or "Trade it" or "Off" |
| Place limit orders | true | false = enter only when a signal is live |
| Your strategy: risk per trade | 1% | of balance |
| Plan limits | 5 trades, 3 losses, 3% day, 5% week | as in your plan and the site's Settings |
| Your clock | UTC+2 | for "today" and "this week" |
| Broker server time | find automatically | GMT+0 (Deriv) or GMT+2/+3 (most brokers). The Strategy Tester can't measure it, so it assumes GMT+0 on Deriv and GMT+2/+3 elsewhere. Set it if your broker differs |
| Typical spread | as the site (gold 0.30, US 500 0.5, NASDAQ 1.5) | trades whose stop is under 6 spreads are skipped, as on the site |
| Measurement choices | the site's values | the numbers the videos don't give. Leave them unless you are testing |
| Show the panel | true | the price-action panel at the top left |
| Black chart, green candles going up, red candles going down | true | false keeps your chart colours |
| Draw zones / Draw levels | true | the zones and lines on the chart |
| Most zones drawn on the chart | 8 | live zones on screen, newest first. The Zones page always lists all of them |
| NASDAQ 100 swing stack: use the settings tested for NASDAQ | true | research round 6 (main README). On NASDAQ it replaces the measurement choices for the swing stack; other markets and stacks are unchanged |

## Differences from the site you should know about

- **Prices come from your broker, not Deriv's web feed.** Signals can differ a little from the site, more so with a broker other than Deriv.
- **Buy limits fill on the ask price.** The candles use the bid. A buy limit therefore fills slightly later than the strategy assumes.
- **Some site parts are not in the EA**, because none of them makes signals:
  - the optional advance-order scanner (off by default on the site);
  - the original-plan check shown on signals;
  - the 24-hour forecast;
  - news.
- **The chart patterns are shown, as on the site,** on the Today and Signals pages. As on the site, they are support only and never decide a trade.
- **The analysis follows your chart's timeframe.** The site lets you switch between 1H and 4H candles. In MT5 you switch the chart's timeframe; the zones and levels stay where they are.

## New in version 3

- **It trades SMC again:** the liquidity sweep on US indices and your own gold buys in an uptrend.
- The index dip and the gold trend are off, because the two SMC rules now do their job.
- Momentum trades are the same as in 2.1.

## New in version 2.1

US 30 for the dip rule and Germany 40 for the momentum rule. The dip risk went from 0.5% to 0.35%, because three US indices now share it. Trades on the first three markets are the same as in 2.0. Your strategy stays off on the two new markets.

## Fixed in version 2

- **Trades you closed by hand, or that closed after a restart, were missing from the daily and weekly loss limits** and from the journal. They now count.
- **Open losses were ignored by the loss limits.** They now count.
- **Deriv's synthetic indices could be mistaken for real ones:** "Volatility 100" was read as NASDAQ 100 and "Boom 500" as US 500. So was FTSE 100. They are now left alone.
- **The Strategy Tester is faster:** without the visual mode, the EA skips the drawing, and your strategy's engines unless they trade.

## How it was tested

**The traded rules:** the EA's code was compiled as C++ and run on 23 years of candles in a simulated broker (`research/mt5_check/edge_sim.cpp`). More than 99% of its trades matched the separate Python research in direction and closing time. Restarting it every 7 hours, or changing the broker clock, gave the same trades. With 123 trades closed by hand, its count of profit still matched the account to the cent. The research is in `research/edge2`.

**Version 3:** 4,605 of the research's 4,754 sweep trades were matched by the EA, all but 5 with the same closing time, and its momentum trades are the same as in 2.1. Restarts every 7 hours and a GMT+2 broker clock gave the same trades on NASDAQ 100 and gold. With the drawing running, as it does live, the trades were the same as without it: 65 on NASDAQ 100 over four months, but only one on gold over three.

**The rest of this section is about your strategy's engine and the display.**

**The engine matches the site exactly.** `SMC_Core.mqh` also compiles as C++ (`research/mt5_check`). I ran it next to the site's `tgk.js` and `trendSwing` on 29 data sets:

- gold 2004-25, US 500 and NASDAQ 100 2021-26, and Deriv's own prices;
- swing, intraday and the Daily trend swing;
- with and without spread.

All 29 gave the same signals, over 30,000 in all, with the same entries, stops, targets, exits and results. A second run with array bounds checking found no errors.

**The chart patterns match the site exactly.** `SMC_Patterns.mqh` was run next to `engine.js` on the 1H and 4H candles of the same 7 histories: 14 sets, about 25,000 patterns, all identical.

**The price-action view was checked in the simulator.** The simulator printed every panel page, and `research/mt5_check/draw_chart.py` drew pictures of the chart from the EA's objects. That is how the layout was tuned to stay readable. MetaTrader's own fonts (Segoe UI on Windows) are slightly different from those pictures.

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

## Results of your strategy on past prices (in R and in rand)

In the December 2026 tests, with overnight interest also taken off and prices back to 2003, the swing stack lost on all three markets (−0.09 to −0.10R a trade). The Daily trend swing lost about 0.08R a trade on both indices and made +0.04R on gold, too little to tell from luck. The table below is from the earlier tests, on shorter index histories and before overnight interest.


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

The search did not change your strategy's rules. Its three parts, with their original stops and targets, are on "Alerts only" by default for this reason.
