# Checks for the MetaTrader 5 EA

Run these from this folder; set `S` to any scratch folder first.

1. Check the engine (`mt5/SMC_Core.mqh`) against `tgk.js` and `trendSwing`, signal by signal, on all 29 test sets. The same run checks the chart patterns (`mt5/SMC_Patterns.mqh`) against `engine.js`, pattern by pattern, on 14 sets:

   ```bash
   g++ -O2 -std=c++17 -o $S/harness harness.cpp
   node compare.js $S/harness
   ```

   For a bounds-checked run, add `-D_GLIBCXX_DEBUG` to the compile.

2. Run the EA itself on 15M candles with a simulated broker:

   ```bash
   python3 ea_to_cpp.py ../../mt5/SMC_Signals_EA.mq5 ea_gen.cpp
   g++ -O2 -std=c++17 -o $S/sim sim.cpp
   $S/sim <m15.txt> <months> <0|2>
   ```

   The input file is `n`, then `n` lines of `t o h l c`, with `t` in UTC milliseconds. The last argument is the broker clock: 0 for GMT+0, 2 for GMT+2/+3.

   The run prints every alert, the trade list, each trade next to the engine's signal, and each page of the chart panel.

   `sim` tests the site's strategy: it sets the three stacks to trade and turns the tested rules off. `SIM_MODES=1` keeps the EA's defaults and `SIM_SYMBOL=US100` changes the market.

   Run the tested rules (`mt5/SMC_Edge.mqh`) over many years, with spread and overnight interest:

   ```bash
   g++ -O2 -std=c++17 -o $S/edge_sim edge_sim.cpp
   $S/edge_sim <m15.txt> US100 1.499 100000 2003 2026 $S/trades.csv
   ```

3. Draw a picture of the chart as the EA leaves it: candles, zones, levels and the panel.

   ```bash
   SIM_PAGE=0 SIM_CHART_JSON=$S/chart.json $S/sim <m15.txt> <months> 0 quiet
   python3 draw_chart.py $S/chart.json $S/chart.png
   ```

   `SIM_PAGE` picks the panel page: 0 price action, 1 today, 2 zones, 3 signals. The fonts are not MetaTrader's, so text widths are close, not exact.

`shim.h` and `mt5mock.h` let the MQL5 code compile as C++. They check the logic, not MQL5 syntax: compile the EA in MetaEditor too.
