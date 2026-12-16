# SMC Signals Centre

A free website that scans **gold (XAUUSD), US 500 and NASDAQ 100** with live prices, applies your Smart Money Concepts plan, and shows each signal as a ready-to-place order: **entry, stop loss, take profit, lot size, and risk/profit in rand**. A second page logs the trades you take.

Live site: https://kevin03-sudo.github.io/smc-signals-centre/

## What you see
- **Signals**
  - One card per market, with a live price that updates every second.
  - The Daily and 4H trend, and any signal with entry, stop loss and take profit.
  - What chart patterns say, and a reversal warning when patterns point against the trend.
  - Upcoming **high-impact US news** only, with why each event matters and a link to the source.
- **My trades**
  - Tap *I took this trade* on a signal, then *TP hit*, *SL hit* or the price you closed at.
  - Shows your balance in rand, this week's result, win rate, and the plan's daily limits: 5 trades, 3 losses in a row, 3% a day, 5% a week.
- **Settings (⚙)**
  - Your balance in rand and risk %.
  - The dollar-to-rand rate, automatic or typed in.
  - Which signals to show (your plan, or intraday + swing), advance orders, and the news pause.
- **How it works (?)**: the rules in plain words and the full backtest table.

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

## Data sources
- **Prices:** Deriv's public WebSocket feed (`wss://api.derivws.com/trading/v1/options/ws/public`). No account or key needed, with live ticks. OANDA is optional (Settings → Advanced).
- **News:** `news.json`, refreshed every 4 hours by `.github/workflows/news.yml` from Forex Factory's weekly calendar. It keeps high-impact USD events only.
- **USD/ZAR:** open.er-api.com (Rates By Exchange Rate API), updated daily, or typed in by hand.
- **Your trades:** stored only in your browser. Use Settings → *Back up my trades* to move them.

## Files
- `index.html` + `engine.js`: the website (GitHub Pages, branch `main`, folder `/`).
- `research/`: backtests (`full_backtest.js`, `holdout.js`, `tweak_grid.js`, `pattern_study.js`). Data files are not in the repo; `research/data.js` says where they go.
- `tradingview/SMC_Signals_Centre.pine`: a TradingView version of the original rules with alerts.
