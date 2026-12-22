# Installing the SMC Signals EA: every step

This guide starts from nothing and ends with the EA trading on a demo account, its analysis on your charts, and alerts on your phone. Do the steps in order. Each one says what you should see when it worked.

**Use a demo account first.** The EA trades the parts of your SMC strategy that made money on past prices, plus an index momentum rule. Your original stops and targets lost money in the tests, so those signals only send alerts. Read the results in [README.md](README.md).

## What you need

- **A Windows PC or a Mac.** The EA runs in MetaTrader 5 on a computer. The iPhone app can't run an EA, but it gets the alerts and shows the trades.
- **A computer that stays on while you want it to trade.** If yours goes to sleep or gets switched off, use a virtual server (step 12).
- **An MT5 account with gold, US 500, NASDAQ 100, US 30 and Germany 40.** You can leave one out; the EA then trades less. Deriv's MT5 has the first three, and it's the feed the site uses.

## 1. Open a Deriv MT5 demo account

1. Go to deriv.com and log in.
2. Open **Trader's Hub** and switch it to **Demo**.
3. Under **CFDs**, add an **MT5** account. Pick the account type whose list includes commodities and stock indices. Deriv's names for its account types change, so read the list of markets under each one.
4. Set the MT5 password it asks for and write it down.
5. Deriv now shows three things. Write all three down:
   - the **login** (a number);
   - the **password** you just set;
   - the **server** name (for a demo, a name like `Deriv-Demo`).

## 2. Install MetaTrader 5

1. On the same Deriv page, use the link to download MetaTrader 5 for Windows or Mac. You can also get it from metatrader5.com.
2. Install it and open it.

## 3. Log in to your account in MT5

1. In MT5: **File > Login to Trade Account**.
2. Enter the login, the password and the server from step 1. Tick **Save password**, then press **OK**.
3. **You should see** your balance in the **Toolbox** at the bottom (**View > Toolbox** if it's hidden). The bottom-right corner shows the connection speed, not "No connection".

## 4. Show the three markets

1. Open **Market Watch** with **View > Market Watch** or **Ctrl+M**.
2. Right-click inside it and choose **Symbols**.
3. Search for each market. Select it and press **Show Symbol**:
   - gold: `XAUUSD`;
   - US 500: search `500`;
   - NASDAQ 100: search `100` or `Tech`;
   - US 30: search `30` or `Wall Street`;
   - Germany 40: search `40`, `GER` or `DAX`.

   On a micro account, pick the micro version of each symbol.
4. Close the window. **You should see** all three in Market Watch with moving prices (on weekdays).

The EA recognises these markets by name: XAU or GOLD; SPX, US500 or SP500; NAS, NDX, USTEC, TECH or US100. If your broker uses another name, set "Which market this chart is" in the EA's settings.

## 5. Download the EA's files

You need four files from the `mt5` folder of the project on GitHub:

| File | What it is |
|---|---|
| `SMC_Signals_EA.mq5` | the EA |
| `SMC_Core.mqh` | the strategy engine |
| `SMC_Edge.mqh` | the rules it trades |
| `SMC_Patterns.mqh` | the chart patterns |

1. Open github.com/Kevin03-sudo/smc-signals-centre.
2. Open the `mt5` folder.
3. Download each of the four files: click the file, then the **Download raw file** button (a down arrow, top right of the file).

Or press the green **Code** button, then **Download ZIP**, unzip it, and take the four files from its `mt5` folder.

### If you already use an older version

Replace the old files with the four new ones and compile again. **Then on each chart press F7, open Inputs and press Reset.** MT5 keeps the old settings on charts that already have the EA, so without Reset the old rules would carry on. Version 3 still manages any trade an older version opened, and it deletes version 1's waiting orders once the original stacks are on alerts only.

## 6. Put the files where MT5 looks for them

1. In MT5: **File > Open Data Folder**. A file window opens.
2. Open `MQL5`, then `Experts`.
3. Make a new folder there called `SMC`.
4. Copy the four files into `MQL5/Experts/SMC`.

All four must sit in the same folder.

## 7. Compile the EA

1. In MT5 press **F4**. MetaEditor opens.
2. On its left, open **Experts > SMC > SMC_Signals_EA.mq5**.
3. Press **Compile** (or **F7**).
4. **You should see** "0 errors" at the bottom. Warnings are fine.

I couldn't compile MQL5 where I built this (see "How it was tested" in the README). If MetaEditor shows any **error**, copy the error lines and send them to me. I'll fix them.

## 8. Allow EAs to trade

1. In MT5: **Tools > Options > Expert Advisors**.
2. Tick **Allow algorithmic trading**.
3. Leave DLL imports and WebRequest off. The EA needs neither.
4. Press **OK**.

## 9. Open one chart per market

1. In Market Watch, right-click `XAUUSD` and choose **Chart Window**. Do the same for US 500, NASDAQ 100, US 30 and Germany 40.
2. Set each chart to **H1**, the 1-hour candles, with the buttons on the toolbar. This is the best timeframe for reading the zones. Any timeframe works for trading, because the EA loads the 15M and 1H candles itself.
3. To get enough history, press **Home** on each chart, or scroll back a few months. Your strategy needs at least 300 1H candles and uses 2,600, the same as the site. The index rules need about 40 New York sessions of 15M candles (4,000) and use 10,000. The gold trend rule needs 200 days of 1H candles (about 5,000).

## 10. Attach the EA to each chart

1. In **Navigator** (**Ctrl+N**), right-click **Expert Advisors** and choose **Refresh**.
2. Open **Expert Advisors > SMC** and drag **SMC_Signals_EA** onto the gold chart.
3. In the window that opens:
   - on the **Common** tab, tick **Allow Algo Trading**;
   - on the **Inputs** tab, leave the defaults to start with (they are listed in the README);
   - press **OK**.
4. Repeat for the US 500, NASDAQ 100, US 30 and Germany 40 charts.
5. Press the **Algo Trading** button on the toolbar so it turns **green**.

### What you should see on each chart

- **The chart turns black,** with **green candles going up and red candles going down.** To keep your own colours, set the input "Black chart, green candles..." to false.
- **The EA's hat icon** at the top right of the chart is blue. Grey means Algo Trading is off.
- **A panel at the top left** with five buttons:
  - **Price action:** the site's reading of the market. It shows the summary, the Daily and 4H trend with the closes that would turn them, where price sits in the 4H range (with a bar), and the strategy step (the live signal, or what the strategy is waiting for).
  - **Today:** the move from today's open and how big today's range is next to a normal day. Then yesterday's high and low (swept, broken or not reached) and the chart patterns of the last 2 days.
  - **Zones:** every untouched zone near price, as on the site. Sell zones above are listed first, then the zones price is in, then buy zones below. Each row shows the timeframe, type, price range, distance, the time it formed (your time) and how often it was swept.
  - **Signals:** what each stack is doing, the signal to act on, the chart-pattern check for that signal, your plan's limits for today and this week, and the EA's last action.
  - **Hide:** folds the panel down to its buttons, so you see only the chart. Press **Show** to bring it back. The EA remembers your choice for each market.
- **On the chart itself:**
  - the nearest buy zone (dark green) and sell zone (dark red), each with its name;
  - dashed blue lines: the Daily swing high and low;
  - dotted violet lines: the 4H swing high and low;
  - grey dash-dot lines: yesterday's high and low;
  - gold, red and green dashed lines: a signal's entry, stop and target. These show only when the EA has no order for it yet. Once it does, MT5 draws its own order lines.

  Each line is named at the right edge. Hover over a zone or line to see its details.
- **In the Toolbox, Experts tab:** a line starting `SMC:` for each market, with the broker clock it found (GMT+0 on Deriv) and the risk per trade.

### Make other charts look the same (optional)

Right-click the chart, then **Templates > Save Template**, and call it `SMC`. On any other chart: right-click, then **Templates > SMC**. To make every new chart open in these colours, save the template under the name `default`.

Then save the whole layout with **File > Profiles > Save As**, so the five charts and their EAs come back after a restart.

## 11. Get the alerts on your iPhone

1. Install **MetaTrader 5** from the App Store and open it.
2. Find your **MetaQuotes ID**: **Settings > Messages**. The ID is shown there (about 8 letters and digits). Copy it.
3. On the computer, in MT5: **Tools > Options > Notifications**.
   - Tick **Enable Push Notifications**.
   - Paste the ID into **MetaQuotes ID**.
   - Press **Test**. **You should see** a test message arrive on the phone within a few seconds.
   - Press **OK**.
4. To see the EA's trades on the phone as well, log the phone app into the same account: **Settings > New Account**, search `Deriv`, then use the login, password and server from step 1.

The EA's alerts start with `SMC Gold:`, `SMC US 500:`, `SMC NASDAQ 100:`, `SMC US 30:` or `SMC Germany 40:`. It sends them when it:

- places, fills or deletes an order;
- opens a trade at market;
- closes a trade;
- reaches a plan limit;
- stands aside because swing and intraday disagree.

A stack set to "Alerts only" sends the site's "Order" and "Enter now" messages instead of trading.

## 12. Keep it running

The EA only works while MT5 is open and connected.

**On your own computer:** set Windows to never sleep while plugged in. Use **Settings > System > Power** and set **Sleep** to **Never**. Leave MT5 open.

**On a virtual server**, if the computer can't stay on:

1. In Navigator, right-click your account and choose **Register a Virtual Server**. Pick a plan. It's paid monthly from your MQL5 account.
2. Once it is running, right-click the server in Navigator and choose **Synchronize Experts, Indicators**. This copies your charts, the EAs and their settings to the server.
3. **Then turn off Algo Trading in your own MT5.** If the EA runs in both places, it places every order twice.

On the virtual server you can't see the panel. Look at the charts in your own MT5 with Algo Trading off: the EA still draws the analysis there and doesn't trade. Use the phone for alerts and trades.

## 13. Check it with the Strategy Tester (optional)

1. **View > Strategy Tester**.
2. Set it up:
   - Expert: **SMC\SMC_Signals_EA**;
   - Symbol: your NASDAQ 100 or US 500 symbol for the index rules, XAUUSD for the gold trend rule;
   - Modelling: **Every tick based on real ticks**;
   - a date range of at least a year.
3. Press **Start**.

The Tester can't measure the broker clock. It assumes GMT+0 on Deriv. Set **Broker server time** in the inputs if your broker differs.

## 14. Send me the trade journal (for analysing real results)

The EA writes every order, fill, cancel and exit to a file, one per market: `SMC_journal_XAUUSD.csv` and so on.
Each line has the time, the stack and signal kind, the planned entry, stop and target, the price you really got, the slippage,
the spread, the Daily direction, and on exits the result in R and in rand.

1. In MT5, click **File > Open Data Folder**.
2. Open **MQL5**, then **Files**.
3. Send me the `SMC_journal_...csv` files after a few weeks on the demo account.

I run `node research/journal_report.js` on them. It shows real results by market, stack, signal kind, side, entry type
and hour, and what the spread and slippage cost. This is the evidence to change the strategy with, instead of past prices only.
To stop writing the file, set **Journal** to false.

## Stopping it

- **To pause all trading,** press **Algo Trading** so it turns grey. The panel and the chart drawing keep working.
- **To remove it from a chart,** right-click the chart and choose **Expert list**, then **Remove**.

Neither one closes open trades or deletes orders. Do that in the Toolbox, **Trade** tab.

## If something is wrong

| What you see | What to do |
|---|---|
| Compile errors in MetaEditor | Send me the error lines |
| The EA isn't in Navigator | Check that the four files are in `MQL5/Experts/SMC`, then right-click Expert Advisors and choose Refresh |
| "ALGO TRADING OFF: drawing only" on the Signals page | Press Algo Trading on the toolbar. Also check that Allow Algo Trading is ticked on the EA's Common tab (press F7 on the chart) |
| "Waiting for 1H history" or "Waiting for 15M history" | Press Home on the chart, or set the chart to H1 and M15 once, so MT5 downloads more candles |
| No panel | The input "Show the panel" is false, or the panel is hidden: press Show |
| No zones or lines | The inputs for zones or levels are off. Or no zone is near price: the Zones page then says so |
| The test push doesn't arrive | Check the MetaQuotes ID. Allow notifications for MetaTrader 5 in the iPhone's Settings |
| "the smallest lot risks ...% of the balance" | Your balance is too small for that rule. The trade is skipped on purpose |
| "waiting to buy, the spread is too wide" | Normal for a moment. If it happens every day, your broker's spread is too wide for that rule |
| "not taking it: even the smallest lot risks more than 1%" | The stop is too far for your balance at 1% risk. The trade is skipped on purpose |
| "this is a netting account: one trade per market" | Normal on netting accounts. A hedging account allows one trade per stack |
| The EA says it doesn't know a market | Press F7, open Inputs and set "Which market this chart is". Send me the symbol's exact name too |
| Panel text runs outside the white box | Remove the EA and attach it again from the newest files. If it still happens, send me a screenshot and your Windows display scale (Settings > Display > Scale) |
