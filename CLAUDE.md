# SMC Signals Centre: notes for Claude

**The trading strategy is TGK (The Golden Knowledge).** Before you change how signals are made, read
`research/tgk/TGK_RULES.md`. It holds every rule from the user's TGK videos, with the video and timestamp
for each. Word-for-word transcripts are in `research/tgk/transcripts/` and chart stills in `research/tgk/frames/`.

- TGK rules take precedence. Chart patterns, the 24h forecast and the trend-swing research are only support layers.
- Facts only: when a rule has no number in the videos, say so. Put measurement choices in `TGKDEF` in `tgk.js`,
  marked as choices, and test how sensitive results are to them.
- One strategy, two stacks (user, Dec 2026): swing (Daily/4H/1H) and intraday (4H/1H/15M) run the SAME rules, all of them, unchanged; only `bar`/`mid`/`top` differ. Never add rules to one stack only. Both must show limit orders and enter-now signals. The original plan (sweep + BOS) is a check shown on signals, not a signal source.
- Risk and exits come from the user's plan (README) until TGK Part 4 (Market Approach) is supplied.
- Never show the word "TGK" anywhere on the web interface (user request): call it "your strategy". Internal code names may keep it.
- Never commit API tokens. Prices are shown in rand (ZAR). Live site: GitHub Pages from `main`.
- Design follows unslop (github.com/heydamir/unslop, CC BY 4.0; keep the credit in the CSS comment). User's reference (Dec 2026): a navy-teal night scene drawn in code behind the header and hero, a solid dark market card in it, dark navy content below, no white backgrounds (user, Dec 2026: page #0a1826, cards #0f2132, hairlines), teal as the only accent (mint inside the scene), green/red only for gain/loss, Geist + Geist Mono, weights 400-600, sentence case, lucide-style line icons at 18px/1.5, no emoji, glows, frosted glass or looping animation, radius by size (controls 8-10, cards 16, no pills), spacing on a 4px grid, one easing curve, nothing stacked under the two hero buttons. New UI must keep to it.
