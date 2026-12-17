# TGK (The Golden Knowledge) strategy: rules from the videos

**This is the main strategy for the signals.** Everything else (chart patterns, the 24h forecast, the
trend-swing research) is only a support layer.

Source: five videos supplied by the user (Dec 2026). The full words are in `transcripts/`, and chart stills
are in `frames/`. Each rule below cites its video and time, e.g. `[P2 1:41]`. Codes:

| Code | Video | Length |
|---|---|---|
| P1 | TGK Market Direction (Part 1) | 2:31 |
| P2 | TGK POIs and Structure (Part 2) | 5:24 |
| P3.1 | TGK Entries Part 3.1: Small, Medium and H4 Counters | 3:30 |
| P3.2 | TGK Entries Part 3.2: Medium Counters In Depth | 5:07 |
| P3.3 | TGK Entries Part 3.3: The H4 Counter | 2:55 |

How this file was made: the audio was transcribed word for word (Whisper medium.en), and the on-screen
labels were read from frames. A second check (Dec 2026) read the text of a frame every 2 seconds of every video
(OCR, 592 frames) and compared each on-screen label with this file: all of them are covered here. Only what the videos say or show is written here. Section 9 lists what the
videos do **not** define. Do not fill those gaps silently.

The videos explain everything with an **uptrend (buys)**. They state that a downtrend is the same in the
opposite direction `[P1 0:05] [P1 2:17] [P3.3 2:27]`. Rules are written for buys; mirror them for sells.

---

## 1. Price and direction

- D1. Price moves **pro, counter, pro**: pro-trend, then a counter-trend (retracement), then the pro-trend again `[P1 0:00]`.
- D2. Every timeframe has its own pro, counter, pro. The ones that matter most are the **H4 and the Daily** `[P1 0:10]`.
- D3. The Daily pro-trend is made of H4 pro, counter, pro moves. The Daily counter is just a retracement, "price taking a water break" before the pro-trend comes again `[P1 0:18]`.
- D4. "Direction is almost everything." Anything against the direction gets wiped out. If you can't tell in real time whether price is in a pro-trend or a counter-trend, you buy while price sells and sell while it buys `[P1 1:24-1:41]`.
- D5. **Price first.** "Pro, counter, pro without understanding price is incomplete" `[P1 2:24]`. "We check where the H1 and H4 points of interest are, but we check price first" `[P3.1 1:42]`.
- D5b. **Look left**: "the past is a clue to what price will do next" `[P1 1:19-1:22]` (frame: "LOOK LEFT - THE PAST").
- D6. The T-shirt example (selling trend), used throughout the videos `[P1 0:35-2:17]`:
  - Sellers sold at 45 (early sellers), then 30 (late sellers). 55 = nobody buys: price never trades there again in that structure.
  - For a new pro-trend sell, price returns to **where sellers found value** (around 30 up to 45, not 55). That return is the counter-trend.
  - When buyers and sellers agree on a price (47), price shifts back to the pro-trend and sells again. Part 2 labels 47 the **counter-trend peak** `[P2 0:04-0:10]`.
  - In an uptrend you are the buyer, "hunting for the lowest price".
- D7. When the Daily trend ends, the Daily counter-trend begins. Then the H4 pro, counter, pro runs in the counter's direction `[P2 4:21-4:33]`.

## 2. Points of interest (POIs) left in previous structure

- POI0. A POI is an area where price will find value again. Entries are taken **around** a POI, never at the exact turn. Example: price sold at 47, the POI was at 46, and that is where the entry is taken `[P2 0:14-0:31]`.
- POI0b. POIs are specific candlestick formations, usually around the exact turns `[P2 0:31-0:38]`. They can be found on the **H1, H4 or Daily** `[P2 3:17]`.

Written for a **buy** POI at a low; mirror for sells.

| # | Name | Definition from the video | POI zone |
|---|---|---|---|
| 1 | Range order block | A series of candles packed tightly between two price points; after them price moves in the intended direction `[P2 0:43]` | The tight range |
| 2 | Shadow block | Two candles: the first has a short wick, the second a taller wick (it "casts a shadow" over the first) `[P2 0:55]` | The whole shadow (second) wick `[P2 1:06]` |
| 3 | Hidden POI | The opposite of the shadow block: the first wick is long, the second short `[P2 1:09]` | The gap between the two wick tips `[P2 1:18]` |
| 4 | Liquidity grab | A shadow block or hidden POI whose long wick is **longer than usual**. The frame marks "usual wick" vs "longer than usual" below "previous lows" `[P2 1:23]` | The long wick |
| 5 | Breaker block | A run of selling candles, then price buys aggressively **above the point where the selling started** `[P2 1:33]` | The first selling candle `[P2 1:43]` |
| 6 | Fair value gap | A pro-trend should leave **only one imbalance** before a big retracement. If the next pro-trend leaves **two** imbalances, even apart, they are **not** FVGs `[P2 1:46, 2:12]` | The gap. The retracement comes back to **just above the gap, not into it**, because an FVG needs liquidity before it or it becomes the liquidity and gets swept `[P2 1:56]` |
| 7 | Institutional reversal | **On hold.** Consistency and occurrence have dropped over the years `[P2 2:20]` | Not used |
| 8 | Order block | In an uptrend, a single selling candle, followed by a big buying candle or a series of buying candles `[P2 2:29]` | That single sell candle `[P2 2:41]` |

- POI-L. The same liquidity rule as the FVG applies to shadow blocks, hidden POIs and range order blocks: they need liquidity before them or they become the liquidity and get swept `[P2 2:07]` (frame: "same rule: shadow block · hidden point of interest · range order block").

## 3. POIs in the current structure (entries)

- E-FS. **Flag sweep**: price is buying, retraces, then buys again. Then it comes back to where it retraced, goes **below** that point and **closes back above** it. That is an entry `[P2 2:54-3:05]`.
- E-RE. **Re-entry**: every POI can be swept for a re-entry, "because the first entry gets taken out" `[P2 3:07]`. The frame shows the POI swept, then a re-entry.
- E-SW. Sweeps of previous highs and lows are entries too `[P2 3:14]`.
- Sweep types `[P3.2 2:45-3:20]`:
  - **Direct sweep**: price goes above a previous high, then closes below it, leaving a visible wick.
  - **Indirect sweep**: price goes above and closes above, but the next candle reaches the high of the candle that failed and sweeps it.
  - **Takeout**: the first candle fails to sweep, and the next candle covers the entire failed candle and closes at or below the high.

## 4. Structure: three sizes of counter inside an H4 pro-trend

Inside the H4 pro-trend are smaller pro, counter, pro moves, and the counters are not all the same `[P2 3:29-3:41]`.

| Counter | Starts | Ends | Source |
|---|---|---|---|
| **Small** | Taps **no** previous structural POI. Retraces slightly, then price moves on. These are the "late sellers": their prices were set after the early prices | Needs no previous POI | `[P2 3:51] [P3.1 0:18]` |
| **Medium** | Must first **react to a previous POI on the H4 or Daily** | With a reaction to an **H1 or H4** POI | `[P2 3:41] [P3.1 0:31]` |
| **H4** | Reacts to a previous structural POI on the **H4 or Daily** | **Only** with an **H4** POI reaction. Only after that reaction do we spot POIs on the H4, as the pro-trend starts again | `[P2 3:58-4:15]` |

- S1. The cycle repeats until the overall trend ends `[P2 4:17]`.
- S2. The H4 counter has its own inner structure, with small and medium counters in the opposite direction, because it is a retracement `[P2 4:37-4:47]`. The frame shows "inner counters ▼ vs H4 counter ▲ = opposite direction".
- S3. **Simple vs complex** structure `[P2 4:51-5:11]`:
  - Simple: small counters are small, medium counters are medium, and the H4 counter is a little larger than a medium one.
  - Complex: a small counter looks like a medium one, a medium looks like an H4 counter, and the H4 counter is far bigger than usual.
- S4. "Minor pro-trend" = the pro-trend that restarts after a medium counter `[P3.1 2:27]`.

## 5. Entries: medium counters `[P3.1] [P3.2]`

- M1. **A medium counter targets the previous small counter** `[P3.1 0:42]`. The frame labels it "targets the small counter".
- M2. Worked example (buys) `[P3.1 0:51-2:27]`:
  - Price buys from 1 and leaves H1 range order blocks at 3 and 5.
  - It buys to 7, dips to 6, rises to 6.5, then drops to 5.5 doing a flag sweep. The move 7 → 5.5 is a **small counter** (no previous POI tapped).
  - Price buys to 13, into a previous **H4** structural POI (e.g. a shadow block) between 11 and 15.
  - It then drops: the **medium counter**.
- M3. **Check price first: where did buyers find value?** At **5.5** (the low of the small counter). Any POI **before (above) 5.5 is void**: price has a high probability of liquidating it, because those prices are still too high for buyers `[P3.1 1:50-2:08]`.
- M4. **Desired zone = 5.5 and below.** Look for POIs there. In the example an H1 range order block was used, and the entry was taken as price dropped to 4. Then price bought again and made the next (minor) pro-trend `[P3.1 2:08-2:27]`.
- M5. **All small-counter entries must be exited once a medium counter comes**, because the medium counter targets them. If not exited when the medium counter starts, all the profit is taken back `[P3.1 2:33-2:56]`. Frames: "exit small counter entries", "entry not exited".
- M6. Once a medium counter is made, **the next medium counter cannot come below the previous one's low**: "no one is willing to buy or sell at those prices again" (like the 55 price). This holds until an H4 counter comes, because the H4 counter targets medium counters `[P3.1 2:56-3:19]`. The frame marks the area below the previous medium counter low as "void".
- M7. **Standard conditions**: the buying structure was corrective, and price took a long time to reach the H4 POI (13). Then the medium counter drops back to where buyers found value (5.5) `[P3.2 0:10-0:26]`.
- M8. **Non-standard conditions**: after 5.5, a single huge candle (usually news), or a series of candles without a big retracement, goes straight to 13. Price covers a lot of prices in a short time. Most of the time the reaction to the H4 POI is then small, like a small counter. In that case we do **not** look for where buyers found value. **If price does a flag sweep after reacting to the H4 POI, the entry can be taken** `[P3.2 0:28-1:16]`.
- M9. **Four options after a medium counter** for the buying minor pro-trend `[P3.2 1:16-4:57]`:
  1. Small counter, buy, small counter, buy: the minor pro-trend keeps building one small counter at a time.
  2. A small counter, then price **fails** to buy above that small counter's high, maybe several times; the small counter can be big. **Wait** for price to come back to the **low of that small counter** (where sellers found value: a re-evaluation). This is **inner structure**, still inside the medium counter, because the medium counter high is not broken. "Don't panic." Trade from that low and below.
  3. Price reaches the **medium counter high and sweeps it** (directly or indirectly). Then either:
     - 3.1 **Confirmation** (the first assumption): price drops, reacts as a small counter and buys again.
     - 3.2 **Extension**, when the confirmation fails: price drops to the **low of the whole medium counter** (re-evaluating it). There, a reaction to an **H1 or H4** POI can start a new minor pro-trend. The whole move is then one **complex medium counter**.
  4. Before reaching the medium counter high, price reacts to an **H4 POI**, e.g. it sweeps an H4 pullback made while selling ("H4 reaction"). Then it goes for the **low of the medium counter**. **Start trading at that low and below.** POIs before the low are void and will be liquidated.

## 6. Entries: the H4 counter `[P3.3]`

- H1. **H4 counters target medium counters**: an H4 counter targets the **medium counter lows**, because that is where buyers found value last time `[P3.3 0:07-0:21]`.
- H2. An H4 counter does not come from nowhere: there has to be a **high on the previous H4 structure**, where sellers found value when price was selling. For sells to occur again, price must trade at that price or above `[P3.3 0:26-0:44]`. Frame: "previous H4 structure · where sellers found value", "trading at that price or above".
- H3. **Looking for buys before (above) the low of the medium counter is "suicide"**: prices are still too high for buyers, and price will keep dropping until it reaches that low `[P3.3 0:44-0:56]`.
- H4. Options once the H4 counter reaches the medium counter low `[P3.3 1:02-2:04]`:
  1. Price reacts to an **H4 POI** and buys again, making a pro-trend with medium counters and minor pro-trends.
  2. Price reacts to an H4 POI and buys, but **does not break the H4 counter high**: it reacts to an H4 (sometimes H1) POI and comes back down. Then it either reacts to POIs **slightly above the H4 counter low**, or **re-evaluates the whole H4 counter** (goes below its low, reacts to a POI, buys and makes a pro-trend). Frame: "don't assume the direction has changed". Not knowing this makes you assume a change of direction and get stopped out.
  3. **Extension**: like the medium counter, it can sweep the H4 counter high and extend. That is a **complex H4 counter**.
- H5. **An H4 counter cannot reach the lowest point of the previous H4 counter while the uptrend (the Daily pro-trend) continues.** The same applies in a downtrend `[P3.3 2:11-2:30]`. Frame: "void · not below the previous H4 counter low".
- H6. **No medium counter inside a medium counter, and no H4 counter inside an H4 counter** `[P3.3 2:30-2:36]`.

## 7. One-line summaries (from the videos' closing cards)

- "Price + points of interest + structure = entries" `[P3.3 end card]`.
- "A systematic approach to price, governed by a set of rules, is the key to consistency" `[P3.3 2:43]`. That is the topic of **Part 4 (Market Approach), which was not supplied.**

## 8. How the signals centre applies this, rule by rule, in the videos' order

The code is `tgk.js` (`tgk()`), run on 1H candles; 4H and Daily candles are built from them. Nothing uses a candle
before it has closed. Every rule in sections 1-6 is listed here. "Choice" means the video gives no number, so a
measurement choice in `TGKDEF` is used (section 9).

| Rule | How the code applies it | Kind of signal |
|---|---|---|
| D1-D3 pro, counter, pro; H4 and Daily | Daily trend (3-candle swings) sets the side; the H4 is "pro" when it trends with the Daily, else "counter" | – |
| D4 direction is almost everything | Only trades in the Daily direction; no clear Daily trend = no trades | – |
| D5 price first | Every limit order must have its entry at or beyond the value price (`makeLimit`) | all limit kinds |
| D6 T-shirt example: early/late sellers, 55 never again | Value prices (M3, H3) and floors (M6, H5) | – |
| D7 Daily counter turns the H4 the other way | When the Daily trend flips, all counters reset and the new side is traded | – |
| POI0 entry around a POI, not the exact turn | Entries are limit orders at a POI, never at the swing extreme | – |
| POI #1-#6, #8 | `findPOIs()` on 1H, 4H and Daily (choice: sizes in TGKDEF) | – |
| POI #7 institutional reversal | On hold in the video: not used | – |
| POI-L / FVG "just above, not into it" | FVG, shadow block, hidden POI, liquidity grab, range order block: entry at the near edge. Order and breaker blocks: 50% (user plan) | – |
| E-FS flag sweep | 1H and 4H flag sweeps of the last retracement, any sweep type | small, nonStd |
| E-RE re-entry | A filled limit trade's POI gets swept (direct, indirect or takeout): enter again | reentry |
| E-SW sweeps of previous lows/highs | While a limit order waits, a sweep of an untouched previous 1H low inside its value zone replaces it with a market entry | sweep |
| Sweep types (direct, indirect, takeout) | `sweptAt()`; used by every sweep above, and a POI closed through but swept back on the next candle stays alive | – |
| Small counter: no previous POI | Flag sweeps in the pro-trend while no medium counter is waiting for value | small |
| Medium counter: starts at a previous H4/Daily POI | A new 1H swing turns at a live 4H/Daily POI of the other side, formed before the current H4 trend and at a turn of that structure | – |
| Medium counter ends at an H1 or H4 POI | Entry POI is from the 1H or 4H only | medium |
| H4 counter ends only at an H4 POI | Entry POI is from the 4H only | h4, h4ext |
| S2 inner structure of the H4 counter | Not traded: it runs against the Daily direction | – |
| S3 simple vs complex | Counters are told apart by the POI they react to, never by size | – |
| M1-M4 medium counter targets the small counter; value = its low; POIs above are void | Limit order only at or below the last 1H swing low before the turn | medium |
| M5 exit small entries when a medium counter starts | A small trade closes the moment price reaches a POI that would start a medium counter | small |
| M6 next medium counter not below the previous one's low | That low is the floor: no POI below it; the stop goes beyond it | all medium kinds |
| M7 standard conditions | Normal case: wait for the value price | medium |
| M8 non-standard (fast move) | Fast leg or huge candle (choice: size): no value wait; a flag sweep after the reaction is the entry | nonStd |
| M9.1 small counter, buy, small counter, buy | Once value is reached, flag sweeps in the minor pro-trend are allowed | small |
| M9.2 inner structure | A swing fails to pass the previous small counter high: limit order at that small counter's low and below | inner |
| M9.3 sweep of the medium counter high | Confirmation: small counter flag sweeps. Extension: limit order at the medium counter low and below, cancelled if price goes past the sweep | small, extension |
| M9.4 H4 reaction before the medium counter high | A 4H POI is touched, or a 4H pullback made during the medium counter is swept on the 4H: limit order at the medium counter low and below | reeval |
| H6 no medium inside a medium | While a medium counter is open (its high not broken), no new one starts | – |
| H1-H3 H4 counter targets the medium counter low; buying above it is "suicide" | 4H limit order only at or below the last medium counter low | h4 |
| H4.1 react at an H4 POI and buy again | The h4 order above | h4 |
| H4.2 fails before the H4 counter high, comes back | After a 1H swing turns at a 4H/1H POI below the H4 counter high: limit order near the H4 counter low (choice: within 25% of the bounce) or below it | h4re |
| H4.3 extension (complex H4 counter) | H4 counter high swept: limit order at the H4 counter low and below with a 4H POI | h4ext |
| H5 H4 counter not below the previous H4 counter low | That low is the floor and the stop for H4 kinds | all H4 kinds |
| H6 no H4 counter inside an H4 counter | One H4 counter at a time; it ends when the H4 trend returns to the Daily direction | – |
| SL, TP, size, management | Not in Parts 1-3. Built from the strategy's structure and the user's plan: stop beyond the floor (M6/H5) or the structure; TP at the next opposite zone (where price may turn back) that pays at least 2R; close early when the POI is liquidated (a close through it, not a sweep); skip stops under 6 spreads; the plan's daily/weekly limits. Tested in `research/tgk_improve.js` | – |

## 9. What the videos do NOT define (gaps; do not invent silently)

The code needs a number for each of these. Each number used is a **measurement choice** written in
`tgk.js` (`TGKDEF`) and checked for sensitivity. It is not a TGK rule.

- How many candles, and how tight, make a "range order block"; what counts as "packed tightly".
- How long a wick must be for "longer than usual" (liquidity grab), and for "short" vs "taller" (shadow/hidden).
- What counts as a "big buying candle" or a "series of buying candles" (order block); "aggressively" (breaker block).
- How big a swing must be to count as a pro/counter on each timeframe; how to measure "corrective" vs "covered a lot of prices in a short time" (standard vs non-standard).
- **Stop loss, take profit, position size and trade management.** Not covered in Parts 1-3; probably Part 4 (Market Approach). Until the user supplies it, the user's own plan is used: 1% risk, minimum 2R, take profit at the next zone, close on an opposing break of structure, partials, 3%/5% daily/weekly limits.
- Exact entry trigger inside the POI ("around" the POI). The examples show the entry as price trades into the POI.
- How far above the H4 counter low is "slightly above" (H4.2). Choice: within 25% of the bounce.
- How many failures make option 2 ("fails multiple times"). Choice: the first failure places the order.
- The exact moment "the medium counter starts" for the small-counter exit (M5). Choice: when price first reaches a POI that would start one.
- Which timeframe confirms an "H4 reaction" beyond the given example (a sweep of an H4 pullback on the H4 timeframe, M9.4).
- **Intraday.** The videos use the Daily / 4H / 1H stack and say "every timeframe has its own pro, counter, pro" [P1 0:10] (D2), but they never show trades on a 15M chart. At the user's request (Dec 2026) the SAME rules, all of them unchanged, also run one timeframe down, in proportion: 4H plays the Daily's role, 1H the 4H's, 15M the 1H's (`bar`/`mid`/`top` in `TGKDEF`; `STACK` in `index.html`). Counts in candles (pivots, order life 120 bars, time limit 240 bars, non-standard size) scale with it, so an intraday order lives 30 hours instead of 5 days. The site's "enter now" window is 2 entry candles (2 hours swing, 30 minutes intraday). Results: `research/tgk_intraday_output.txt`.

## 10. Support layers (lower priority than TGK)

- Chart patterns (`engine.js patterns`) are shown as ✓/⚠ context only. In testing they did not improve results (`research/patterns_layer_output.txt`).
- The 24h forecast (`research/forecast.js`) is about 52% right on direction. Use it only as a tie-breaker.
- The original plan (liquidity sweep then break of structure, Daily and 4H agree) no longer makes signals. On each strategy signal it shows whether it found the same setup in the 24 entry candles before (agrees / against / no setup). For intraday, "agrees" did better in 5 of 7 tests, not all, so it is not a filter (`research/tgk_intraday_output.txt`).
- The Daily trend swing (`research/trend_swing.js`) is the only rule so far with a small, validated historical edge. It stays as a separate signal type.
