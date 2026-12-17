# Checks for the MetaTrader 5 EA

Run these from this folder; set `S` to any scratch folder first.

1. Check the engine (`mt5/SMC_Core.mqh`) against `tgk.js` and `trendSwing`, signal by signal, on all 29 test sets:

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

   The run prints every alert, the trade list, each trade next to the engine's signal, and the chart panel.

`shim.h` and `mt5mock.h` let the MQL5 code compile as C++. They check the logic, not MQL5 syntax: compile the EA in MetaEditor too.
