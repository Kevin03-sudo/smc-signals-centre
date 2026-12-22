# Tested rules for the MT5 EA (December 2026)

Research behind `mt5/SMC_Edge.mqh`. The dip, momentum and gold trend rules are separate from the user's strategy. The liquidity sweep and the SMC trend buy (version 3) come from it. The engine's own rules (`mt5/SMC_Core.mqh`) were not changed.

**Method.** Rules were picked on prices up to 2014 and checked on 2015-2026. Costs: 1.5/100 of a percent spread and slippage on the indices, 0.30 on gold, and overnight interest of the US rate plus 3% a year on buys (2025-26 rates approximate). Prices: OANDA candles from Hugging Face (`bunqi/*`), 2003 (gold 2006) to December 2026.

One caution: 2015-2026 was looked at for several ideas, so it is not a perfectly untouched test. Expect live results below these.

| File | What it does |
|---|---|
| `dl.py`, `build.py`, `m15.py` | download the prices, clean them, make 15M candles |
| `base.py` | the user's swing stack and Daily trend swing on the same prices (needs `mt5_check/harness`) |
| `dip.py`, `mom.py`, `gold.py` | the three rules, with one-at-a-time changes |
| `grid_dip.py`, `grid_mom.py` | every combination of settings |
| `port.py` | the three together with the plan's limits |
| `control.py` | against random entries, higher costs, best trades removed: `control_and_stress_output.txt` |
| `late.py` | what a late entry costs: `late_entry_output.txt` |
| `feed3.py` | the same rules on other brokers' prices: `second_feed_output.txt` |
| `more_markets.py`, `more_markets_checks.py`, `more_markets_portfolio.py` | the same rules on 16 other markets, and looser settings: `more_markets_output.txt` |
| `ea_v21.py` | version 2.1 (US 30 and Germany 40 added), from the EA's own trades: `ea_v21_output.txt` |
| `../mt5_check/smc_entries.cpp`, `smcsig.py`, `smcfeat.py`, `smcsim.py`, `smc1.py`, `smc2.py`, `smc3.py` | every entry of the strategy's engine since 2003, against random entries, with filters and other exits, a Weekly/Daily/4H version, and other SMC ideas: `smc_study_output.txt` |
| `sweep.py`, `sweep2.py` | the liquidity sweep: one-at-a-time changes, other markets, random entries, the strategy's Daily direction; gold buys in an uptrend; accounts: `sweep_choices_output.txt` |
| `sweep3.py` | the sweep at higher costs, entered late, best trades removed, by year, and on other brokers' prices: `sweep_stress_output.txt` |
| `ea_v30_match.py`, `ea_v30.py` | version 3 from the EA's own trades: `ea_v30_output.txt` |
| `match.py`, `portea.py` | the EA's own trades (`mt5_check/edge_sim.cpp`) against this research: `ea_vs_research_output.txt`, `ea_portfolio_output.txt` |

Set `EDGE2` to a working folder that has `data/` and `run/`, and run the scripts from that folder. The downloaded prices are not in the repository.

**Version 3 was not picked blind.** The sweep was found and varied while looking at all three periods, so none of them is an untouched test. US 30 was not used to find it. The 2 ATR trail on gold is also a choice made on all periods; 3 ATR was positive in every period too, 4 ATR was flat in 2015-20.

**Tried and dropped (SMC):** all original entries with their own exits, sells of every kind, trend and premium/discount filters on index entries, a Weekly/Daily/4H stack, index entries in the direction of an intraday breakout (too few), sweeps of the previous day's high (sells), and the sweep on Germany 40, France 40, Europe 50, UK 100, Japan 225, Australia 200, US 2000 and gold.

**Tried and dropped (other):** both index rules on 7 other stock indices, 4 currency pairs, silver, oil and Bitcoin (losses, or too thin or too short a history), looser entry settings (more trades, about the same or less profit), opening-range breakouts, last-half-hour momentum, holding overnight only, turn of the month, momentum and dip buying on gold, gold sells, the trend rule on indices, and trend following across 30 markets.
