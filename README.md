# SMC Signals Centre

A free website that scans **gold (XAUUSD), US 500 and NASDAQ 100** with live prices, applies your Smart Money Concepts plan, and shows each signal as a ready-to-place order: **entry, stop loss, take profit, lot size, and risk/profit in rand**. A second page logs the trades you take.

Live site: https://kevin03-sudo.github.io/smc-signals-centre/

## What you see
- **Signals**
  - One card per market, with a live price that updates every second.
  - The Daily and 4H trend, and any signal with entry, stop loss and take profit.
  - What chart patterns say, and a reversal warning when patterns point against the trend.
  - Upcoming **high-impact US news** only, with why each event matters and a link to the source.
  - Under each signal's levels, a **price ladder**: stop on the left, take profit on the right, the entry as a gold tick and the live price moving along it (in R).
- **Price action**
  - What the scanner sees on each market, from the same structure and zones the signals use: Daily and 4H trend with their last swing high and low (and the close that would flip each), where price sits in the 4H range, the strategy's current step, today's move against a normal day, whether yesterday's high and low were swept or broken, recent chart patterns, and the untouched zones near price.
  - A 1H or 4H chart with buy zones (green), sell zones (red) and the key levels labelled, updating live.
- **My trades**
  - Tap *I took this trade* on a signal, then *TP hit*, *SL hit* or the price you closed at.
  - Shows your balance in rand, this week's result, win rate, and the plan's daily limits: 5 trades, 3 losses in a row, 3% a day, 5% a week.
- **Settings** (gear icon)
  - Your balance in rand and risk %.
  - The dollar-to-rand rate, automatic or typed in.
  - The Daily trend swing, advance orders, chart-pattern mode and the news pause. (Swing and intraday always run together.)
- **How it works** (question-mark icon): the rules in plain words and the full backtest table.

## Design (Dec 2026)
The interface follows [unslop](https://github.com/heydamir/unslop) by Damir Sokolovsky (@heydamir, CC BY 4.0). The top of every page is a night scene drawn in code (sky, mountains, mist) with the headline on its calm side and a live market card: price, change vs today's open, a 3-day line and the Daily trend, 4H trend and signal. Below it the content sits on dark navy surfaces that continue the scene (user asked for no white, Dec 2026): navy cards with hairlines, one teal accent (mint inside the scene), green and red only for gain and loss, Geist and Geist Mono at weights 400 to 600, lucide-style line icons, sentence case, radius by size (controls 8 to 10, cards 16), one easing curve and no looping motion. The signature is the price ladder on each signal: stop, entry and take profit on one rail with the live price moving along it.

![Signals](screenshots/v8-signals-desktop.png)
![Price action](screenshots/v8-price-action.png)

## Swing and intraday: one strategy, two timeframe stacks (Dec 2026)

The three "Which signals" options were merged into one strategy. Every rule runs unchanged on two stacks:

| | Direction | Counters | Entries | Order lives | Enter-now window |
| --- | --- | --- | --- | --- | --- |
| Swing | Daily | 4H | 1H | 120 bars (5 days) | 2 hours |
| Intraday | 4H | 1H | 15M | 120 bars (30 hours) | 30 minutes |

Both show limit orders and enter-now signals, with alerts. Each signal is labelled Swing or Intraday and names its own
timeframes. If swing and intraday point the same way, the card shows both in full; if they point opposite ways it says
stand aside. The original plan (sweep + break of structure) is now a check on each signal: agrees / against / no setup.

Backtest (`node research/tgk_intraday.js`, output in `research/tgk_intraday_output.txt`), average R per trade after spread:

| Test | Swing | Intraday | Intraday, original plan agrees |
| --- | --- | --- | --- |
| Gold 2004-14 (tuned on) | −0.062 (1408) | −0.058 (4133) | +0.012 (468) |
| Gold 2015-25 | −0.052 (1697) | −0.062 (6063) | +0.026 (660) |
| US 500 2021-26 | +0.020 (788) | −0.068 (3015) | −0.081 (466) |
| NASDAQ 100 2021-26 | −0.049 (761) | −0.098 (3587) | −0.017 (546) |
| Deriv gold (about a year) | −0.007 (118) | −0.108 (709) | −0.028 (80) |
| Deriv US 500 | +0.112 (88) | −0.028 (407) | +0.372 (81) |
| Deriv NASDAQ 100 | +0.234 (97) | −0.002 (444) | −0.122 (70) |

![A card with a swing and an intraday order](screenshots/v9-swing-and-intraday.png)

Intraday gives about 4x the trades and does about the same per trade as swing on gold, worse on the indices
(the spread eats more of a small stop). Neither is a proven profit: demo first.

## TGK strategy: the default signals (Dec 2026)

The signals follow the user's TGK videos (Market Direction, POIs and Structure, Entries 3.1-3.3). The rules are
written down, with the video and time for each, in `research/tgk/TGK_RULES.md`. Section 8 of that file maps every
rule, in video order, to the code in `tgk.js`. Word-for-word transcripts are in `research/tgk/transcripts/`.
Chart patterns, the forecast and the trend swing are support layers only.

Backtest (`node research/tgk_test.js`): average R per closed trade after spread, all signal kinds together
(without the plan's daily limits; with them the results are a little better, see below).

| Set | Trades | Avg R |
|---|---|---|
| Gold 2004-14 (development) | 1408 | -0.062 |
| Gold 2015-25 | 1697 | -0.052 |
| US500 2021-26 | 788 | +0.020 |
| NAS100 2021-26 | 761 | -0.049 |
| Deriv XAUUSD (last year) | 118 | -0.007 |
| Deriv US500 (last year) | 88 | +0.112 |
| Deriv NAS100 (last year) | 97 | +0.234 |

- Results by kind are in `research/tgk_test_output.txt`. Switching each rule off in turn (`research/tgk_ablation_output.txt`) changes results only within noise.
- POI limit entries beat random entry levels in the same zone on 3 of the 4 long sets.
- No long-run edge is proven. Stop loss, take profit and management are not in Parts 1-3; the user's plan is used until Part 4 (Market Approach) is supplied.

### Improving the results without changing the video rules (Dec 2026)

`node research/tgk_improve.js` tests only what the videos leave open: where the stop and take profit go, the plan's
management (break-even, partials, trailing, close on an opposing BOS), the plan's limits (5 trades a day, stop after
3 losses in a row, -3R a day, -5R a week) and costs. Choices were made on gold 2004-14 only, then checked on the rest
(`research/tgk_improve_grid1.txt`, `tgk_improve_grid2.txt`, `tgk_improve_output*.txt`).

- Before costs the strategy is about breakeven on gold 2004-14 (+0.02R a trade); the spread costs about 0.1R a trade, mostly on flag sweeps with tiny stops.
- Kept (now the default): skip trades whose stop is under 6 spreads; close a limit-order trade when a candle closes through its point of interest (it was liquidated; a sweep is a re-entry, not an exit); the plan's limits.
  With the limits: gold 2004-14 -0.092 → -0.049, gold 2015-25 -0.059 → -0.048, US500 -0.003 → +0.021, NAS100 -0.039 → -0.041, Deriv year about the same (+0.03 / +0.14 / +0.23).
- Not kept, because they did not hold on the unseen sets: take profit only at 4H/Daily zones, only at zones that would start a counter, or at a fixed R; break-even, partials, trailing and closing on an opposing BOS; London/New York hours only; shorter order life.

## The rules (engine.js)
- **Direction:** Daily and 4H structure must agree (higher highs and higher lows, or lower highs and lower lows).
  - Optional intraday: the 4H trend alone decides, with 1H or 15M entries.
  - Optional swing: the Daily trend alone decides, with 1H entries.
- **Setup:** a liquidity or inducement sweep, then a break of structure on a candle close.
- **Entry:** a limit order at 50% of the order block.
  - Optional advance orders: placed right after any break of structure, at the edge of the order block.
- **Stop loss:** beyond the sweep, at least 1 ATR away.
- **Take profit:** the next untouched liquidity paying at least 2R.
- **Trade management:** half off at 2R and stop moved to entry. Exit if structure breaks the other way. Flat before the weekend.
- **When:** London and New York sessions only, with no new setups 30 minutes before high-impact US news.
- **Chart patterns:** head and shoulders (and inverse), double top (M), double bottom (W), bull and bear flags and pennants, RSI divergence and change of character, on 1H and 4H. They are shown on every signal and can optionally be used as a filter.

## Backtest results (honest summary)
`node research/full_backtest.js` runs every style on every data set, with spreads included. The full output is in `research/full_backtest_output.txt`.

**Data sets:**
- **Deriv:** 1 year of 1H and 15M candles. That's as far back as Deriv's free feed goes.
- **Gold:** 2020–2025.
- **US 500 and NASDAQ 100:** 2021–2026, built from Dukascopy tick data.

**Results:**

| Style (all markets combined) | Orders filled | Winners | Result |
|---|---|---|---|
| Your plan (Daily+4H agree) | 30% | 31% | −91.7R over 596 trades |
| Intraday (4H direction) | 29% | 29% | −231.6R over 999 trades |
| Swing (Daily direction) | 24% | 29% | −40.4R over 176 trades |
| Advance orders (BOS, OB edge)* | 42% | 36% | +20.4R over 363 trades |
| Your plan + pattern must agree | 30% | 30% | −88.2R over 513 trades |

\* The advance-order settings were chosen with these same 1H tests. On data they were not chosen on (gold 2010–2019 and all 15M data, `research/holdout.js`), they lost money on 7 of 10 tests. So this is **not** a proven edge.

**Bottom line:**
- No version is reliably profitable.
- Your original plan on the 1H chart loses the least, and gold 1H 2020–2025 (+6.2R) is its best result.
- No order type comes close to a 95% fill rate. About 3 to 4 in 10 limit orders get filled.
- Trade it on demo, log every trade, and judge it by your own numbers after 20+ trades.

## Does the strategy have an edge? Forecasting (Dec 2026)

Everything below was measured on years and markets the rules were not tuned on. Nothing was assumed.

| Test | Script | Result |
|---|---|---|
| Every setup the rules found since 2004 (~24,000), each played out on its own | `research/edge.js` | Loses about 0.25R per filled trade after spread. Before spread it is close to zero. |
| The same setups compared with random orders of the same size and direction | `research/edge_control.js` | The SMC setups did **not** beat the random orders. Your plan's filters: −0.14R real vs −0.11R random (unseen data). |
| 192 versions of the open choices (trend filter, sweep type, session, minimum stop, exit), ranked on gold 2004–2014 only | `research/search.js` | No version made money on the development years. The best one lost on unseen data too, so the rules were left unchanged. |
| Plan wording "confirmation close" at the 50% level, instead of a blind limit order | `research/confirm.js` | No better than the limit order or than random orders. |
| Session/daily SMC ideas: Asian-range sweep, PDH/PDL sweep, PDH/PDL break, daily pullback | `research/hypotheses.js` | All within ±0.05R per trade on gold. Nothing held up on both the development and the unseen data. |
| Plan applied on the Daily chart (BOS entry, structure stop, exit on opposing BOS) | `research/swing.js` | +0.04R to +0.07R on gold, about zero on the indices. The same as random entry days. |
| Next-24h **direction** model (16 readings, walk-forward by year) | `research/forecast.js` | Right 52% of the time on unseen years, 53% on the Deriv year. Only slightly better than a coin flip. |
| Next-24h **range** (high/low from 09:00 SA time, in daily ATR) | `research/forecast.js` | 80% lines held on 79–82% of unseen days, and on about 66–86% of the Deriv year. |

| 120 daily-scale versions built from the plan's pieces (direction, sweep of yesterday's high or low, discount/premium, pullback), decided at London open | `research/grid2.js` | 22 made money on development **and** on all three unseen long sets. |
| Realistic check of those (one trade at a time, spread, entry at 07:00 / 08:00 / 13:00 UTC) | `research/trend_swing.js` | **Daily trend swing** (Daily + 4H agree, price on the trend side of the daily EMA20, SL 1.5 × daily ATR, TP 3 × daily ATR, 5-day limit): positive on all 4 long sets at all 3 entry hours, and on 2 of 3 Deriv sets. About +0.02R to +0.06R per trade, +1R to +2R a year per market, drawdowns of 10R to 12R. A buys-only version did better on history but lost on the last year of gold. |
| Your plan's exits on the trend swing: partial at 1R + break-even, trailing stops, opposing 4H BOS, other targets and time limits | `research/swing_exits.js` | **Letting winners run did best:** target 3R (4.5 × daily ATR) and a 10-trading-day limit. Development +0.079R per trade (was +0.034); unseen: gold 2015-25 +0.086 (was +0.047), US500 +0.089 (+0.047), NAS100 +0.078 (+0.026). Neighbouring settings (2.5R–4R, 7–15 days) and entry hours 08:00 and 13:00 UTC also beat the old exit, so it is a plateau, not a lucky spot. Half off at 1R + trailing came close; closing on an opposing 4H BOS was worse on the indices. **This is the live rule since Dec 2026.** Fewer trades (about 26 a year per market), drawdowns still about 10–12R, losing runs up to 9. |

What the site shows because of this:

- The **Daily trend swing** is on by default (`SMC.trendSwing` in `engine.js`, checked against the research script trade by trade). Each weekday morning it shows an **ENTER NOW** market signal: 09:00 SA time for gold, and 10:00 for the indices, because Deriv's index prices start at 07:00 UTC. The decision bar is the first 1H bar of the day at or after 06:00 UTC.
- A signal you didn't take **expires** at the first of: price moving 0.3R past the entry in the trade's direction (checked on every tick and on the candles, so a reload can't bring it back), 2 hours after price first reached the entry, or the stop or target being hit. Live cards show the exact expiry price and time.
- Each market shows one thing: ENTER NOW, then a limit order, then nothing. Other setups are tucked away; if two point opposite ways, the card says stand aside. A live signal raises a banner, three beeps, a notification and a flashing tab title.

- Each card has a **Next 24 hours** box. It shows the chance that price ends higher, with that model's real accuracy printed next to it. It also shows the typical high and low for today, and the band price stays inside on 8 in 10 days. It flags a take profit that sits beyond that band.
- Each signal says what history says about setups like it: fill rate, how often take profit was reached, and the average result. These numbers come from `research/signal_stats.json`.

## Chart patterns as an extra layer (Dec 2026)

`engine.js` now finds every pattern from the classic chart-pattern sheet on the 1H and 4H charts: symmetrical,
ascending and descending triangles, rising and falling wedges, rectangles, bull/bear flags and pennants, head and
shoulders (and inverse), cup and handle (and inverse), double and triple tops/bottoms, plus RSI divergence and
change of character. A pattern is reported only on the candle that **closes through its breakout line**, using swings
that were already confirmed then (no look-ahead).

`research/patterns_layer.js` tags every trade of both baselines with the patterns confirmed just before it and
compares the groups (output: `patterns_layer_output.txt`):

| Daily trend swing, avg R per trade | Gold 04-14 (dev) | Gold 15-25 | US500 | NAS100 |
|---|---|---|---|---|
| all trades | +0.034 | +0.047 | +0.047 | +0.026 |
| a pattern agrees (12h/24h) | +0.076 | −0.005 | +0.080 | −0.071 |
| a pattern points against | +0.218 | +0.106 | +0.019 | +0.067 |
| 24h forecast agrees | +0.071 | −0.039 | +0.215 | +0.115 |
| forecast + pattern agree | +0.063 | −0.058 | +0.293 | −0.013 |

- No pattern filter (require agreement, skip when against, by family, longer or shorter look-back) helped on every
  unseen set; the sign flips between markets. Same for the SMC zone setups.
- On their own, a few patterns looked good on 1H in both halves (inverse head and shoulders, cup and handle), but
  with 24 patterns × 2 timeframes that is what chance alone produces; the forecast model even gives patterns a
  slightly negative weight.
- So patterns are shown on each card (✓ agrees, ⚠ against) as support for your judgement. They never create,
  block or change a signal. The forecast model was retrained because one of its inputs counts patterns.

## Data sources
- **Prices:** Deriv's public WebSocket feed (`wss://api.derivws.com/trading/v1/options/ws/public`). No account or key needed, with live ticks. OANDA is optional (Settings → Advanced).
- **When Deriv does not answer** (an outage on their side, like 17 Dec 2026 when every request came back as Deriv's own "RequestTimeout"):
  the page retries each request (3 tries), replaces a connection that has gone quiet (a ping every 30 s, a new connection after 75 s with no reply),
  asks for live prices again when they stop, and tries the whole load again every 20 s. It keeps the last prices that loaded in this browser
  (up to 14 days old), so a reload still shows prices and signals, with a note saying when they are from. It never shows old prices as live.
- **Gold backup:** while Deriv is not answering, gold switches to PAXG on Binance (a token backed by one troy ounce of gold), from Binance's
  public market-data mirror (`data-api.binance.vision`, `data-stream.binance.vision`, no account or key). Only Deriv's gold hours are kept
  (Monday 00:00 to Friday 21:00 UTC), and prices are moved by PAXG's median gap to Deriv's gold over the last 48 hours both have.
  Measured over about 1,300 hours (Dec 2026): after that shift the two are typically within $2.50, 90% of hours within $7, 99% within $13.
  The card, the top price and any alert say "backup". It switches back as soon as Deriv answers, and backup prices are never saved.
  US 500 and NASDAQ 100 have no keyless backup.
- **News:** `news.json`, refreshed every 4 hours by `.github/workflows/news.yml` from Forex Factory's weekly calendar. It keeps high-impact USD events only.
- **USD/ZAR:** open.er-api.com (Rates By Exchange Rate API), updated daily, or typed in by hand.
- **Your trades:** stored only in your browser. Use Settings → *Back up my trades* to move them.

## Files
- `index.html` + `engine.js`: the website (GitHub Pages, branch `main`, folder `/`).
- `research/`: backtests (`full_backtest.js`, `holdout.js`, `tweak_grid.js`, `pattern_study.js`). Data files are not in the repo; `research/data.js` says where they go.
- `tradingview/SMC_Signals_Centre.pine`: a TradingView version of the original rules with alerts.

## MetaTrader 5 EA (Dec 2026)

`mt5/` holds an Expert Advisor for MetaTrader 5. Version 3 trades the parts of the strategy that held up in long price tests (sweeps of the previous day's low on US indices, and the strategy's own gold buys in an uptrend), plus an index momentum rule (`research/edge2`, `mt5/SMC_Edge.mqh`). The site's signals with their original stops and targets are alerts only, unless you set them to trade. It covers the swing and intraday stacks and the Daily trend swing, and it acts on each signal the way the site shows it:

- waiting order, enter now, or expired;
- stand aside when the stacks disagree;
- 1% lots;
- your plan's limits.

It also draws the site's price-action analysis on each chart (black chart, green up candles, red down candles): the summary, trends, zones, key levels, today's facts and chart patterns, in a panel with one page at a time. It sends push alerts to the MT5 phone app. Step-by-step install: `mt5/INSTALL.md`. Settings, tests and results: `mt5/README.md`.

`mt5/SMC_Core.mqh` is checked against `tgk.js` and `trendSwing` signal by signal (`research/mt5_check/compare.js`): identical on 29 data sets. `mt5/SMC_Patterns.mqh` is checked against `engine.js` patterns: identical on 14 sets. `research/mt5_check/sim.cpp` runs the EA itself on past 15M candles with a simulated broker.

Search for better measurement choices, round 3 (`research/tgk_round3.js`, `tgk_round3_oat.txt`, `tgk_round3_check.txt`):

- 47 single changes, chosen on gold 2004-14, then 8 combinations checked on the 6 other histories;
- every combination that helped gold 2004-14 made gold 2015-25 worse;
- the defaults stay.

`tgk.js` fix in the same change: the entry candles carry no `end`, so a POI's start time now uses one entry candle (`o.bar`). Before, it used the gap between the first two candles, which is wrong when the history starts across a weekend. Results on the 7 swing test sets are unchanged (`tgk_test_output.txt`).

Profit tests, round 4 (`research/profit_tests.js`, `profit_tests_output.txt`): which of the strategy's own signals to trade,
using the support layers (Daily trend swing direction, Daily EMA20 side, original plan agrees). Rule set before running:
better than trading every signal on gold 2004-14, and above zero on gold 2015-25, US 500 and NASDAQ 100.

- None of the 8 versions passed.
- Closest: swing signals where the trend swing and the original plan both agree: +0.077 / +0.101 / +0.185 on the
  three unseen sets, but worse on gold 2004-14 (−0.070 vs −0.062), so it is not kept (picking it now would be fitting to the results).
- Intraday loses on all four long sets with every filter.
- What has tested positive on development and all unseen long sets is still only the Daily trend swing.

## Market study (Dec 2026)

`node research/market_study.js` (output `research/market_study_output.txt`). How the three markets move, and the strategy's trades split by conditions.

- Day after day: a day closes the same way as the day before 48-50% of the time. There is no day-to-day memory to trade.
- Daily trend: over the next 5 days price goes with the Daily structure trend 49% of the time on gold (no follow-through), 53-56% on the indices (their upward drift).
- Hours: most movement is 12:00-16:00 UTC (14:00-18:00 South African time), when New York opens: 1H candles there are 1.6-2.2 times the average. 02:00-05:00 UTC is the quietest.
- Sweeps of yesterday's high or low (wick past, close back inside on the 1H): price reaches the middle of yesterday's range before going back past the wick only 30-36% of the time. Most sweeps do not turn into reversals.
- The strategy's trades by direction, session, volatility, stop size and Daily trend: no group is better than the rest on every set. The groups picked on gold 2004-14 by a rule fixed in advance (swing: buys in New York hours; intraday: calm markets) did not hold on gold 2015-25 or NASDAQ 100.
- Earlier, `research/tgk_claims.js` found that price reaches the strategy's value levels about as often as it does on random walks.

## Zone study: trading every zone (Dec 2026)

`node research/zone_trades.js` (output `research/zone_trades_output.txt`). Every zone the strategy finds (order block, breaker,
range order block, shadow block, hidden POI, liquidity grab, fair value gap; on H1, H4 and Daily) traded once: the strategy's entry for
that zone type, stop 0.1 ATR beyond the far edge, target 2R, spread paid. Rule fixed before running: add a zone group only if it makes money
on gold 2004-14 and on gold 2015-25, US 500 and NASDAQ 100.

- The strategy trades about 2% of the zones it finds; price comes back to 45-88% of them.
- Trading every zone: −0.15R to −0.29R per trade on every set (21,000-28,000 trades on gold). The strategy's own picks lose about −0.05R.
- No zone type on any timeframe passed. Fair value gaps traded inside the gap were the worst (−0.40R to −0.69R), as the videos warn
  ("the retracement comes back to just above the gap, not into it"). Daily order blocks and breakers were above zero on some sets, but on too few trades
  and not on all of them.
- So the extra zone trades are not added: they would add trades and losses.

Round 5 of the settings search (`research/tgk_round5.js`, `tgk_round5_output.txt`): the measurement choices picked on the first half of all
three markets together (gold 2004-14, US 500 and NASDAQ 100 2021-23) instead of gold alone. Picked: target at least 4R, orders live 24 candles,
"big candle" 1 ATR. Unseen halves: US 500 +0.078 → +0.097, NASDAQ 100 +0.011 → +0.064, but gold 2015-25 −0.052 → −0.057. Fails the rule; not applied.

## Round 6: settings per market (Dec 2026)

`node research/tgk_round6.js <XAUUSD|US500|NAS100>` (outputs `research/tgk_round6_<market>.txt`), then
`node research/tgk_round6_check.js` (luck check, `research/tgk_round6_check_<market>.txt`). Round 5 showed the markets want
different settings, so each market got its own, chosen on its own earlier years only. Same measurement choices as before; no rule changes.
Rule fixed before running: the chosen settings must beat the defaults on the market's later, unseen years, stay above zero, with profit
factor at least 1.05 and 100+ trades; then they must beat at least 90% of 200 random bundles of settings on those same years.

| Market | Earlier years: defaults → chosen | Unseen years: defaults → chosen | Luck check | Used |
|---|---|---|---|---|
| Gold | −0.062 → +0.076 (2004-14) | −0.052 → −0.096 (2015-25) | not run | no |
| US 500 | +0.015 → +0.186 (2021-23) | +0.078 → +0.084 (2023-26) | beats 59%: luck | no (defaults stay) |
| NASDAQ 100 | −0.077 → +0.404 (2021-23) | +0.011 → **+0.229** (2023-26, 173 trades, profit factor 1.39) | beats 96% | **yes, swing stack** |

Shown, not deciding: the NASDAQ settings on US 500 2023-26 +0.386 (191 trades) but on US 500 2021-23 −0.124; on Deriv's NASDAQ year
+0.148 on 36 trades (defaults +0.234 on 97). So they look good from 2023 on, not in 2022's falling market. They trade about half as often.
The settings (target at least 4R, stop 1 ATR past its level, targets only at 4H/Daily zones, orders live 24 candles, trades closed after
120, entries 07:00-17:00 UTC, and six zone measurements) are in `tgk.js` `MARKET_OPT.NAS100` and the EA's `NasdaqPreset`, used on the NASDAQ
swing stack only. The EA input "NASDAQ 100 swing stack: use the settings tested for NASDAQ" turns them off.

## Volatility indices test (Dec 2026)

Your strategy, every rule unchanged, on three Deriv volatility indices with low margin and low volatility:
Volatility 10, Volatility 10 (1s) and Volatility 15 (1s). The data is from Deriv's public feed, which only gives the last year
(17 Dec 2025 to 17 Dec 2026). Cost is Deriv's published minimum spread. Swaps are not included.
Scripts: `research/vol_indices.js` and `research/vol_randomwalk.js` (it runs the same rules on simulated random walks with the same volatility).

| Index | Swing (avg R, trades) | Intraday (avg R, trades) | Swing, random entries | Random walks, swing (12 simulated years) |
| --- | --- | --- | --- | --- |
| Volatility 10 | −0.011 x254 | −0.090 x1265 | +0.001 | −0.20 to +0.21 |
| Volatility 10 (1s) | +0.033 x286 | −0.099 x1249 | +0.076 | −0.25 to +0.23 |
| Volatility 15 (1s) | +0.102 x243 | −0.172 x1329 | +0.009 | −0.21 to +0.15 |

Finding: intraday loses on all three, by more than spread alone explains. Swing results sit inside the range that pure random walks
give the same rules, so one year cannot show an edge. Volatility 15 (1s) swing was positive in both halves of the year
(t = 1.0, not significant). Do not trade these with real money on this evidence.
