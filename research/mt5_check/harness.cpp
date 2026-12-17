// usage: harness <candles.txt> <swing|intraday> <spread> [ts | pat <candle ms>]
// candles.txt: n, then n lines "t o h l c"; for ts also: m, then m daily lines.
#include "shim.h"
#include "../../mt5/SMC_Core.mqh"
#include "../../mt5/SMC_Patterns.mqh"
#include <cstdlib>
static void readBars(FILE *f, std::vector<Bar> &v) { int n; if (fscanf(f, "%d", &n) != 1) return; v.resize(n);
  for (int k = 0; k < n; k++) { if (fscanf(f, "%ld %lf %lf %lf %lf", &v[k].t, &v[k].o, &v[k].h, &v[k].l, &v[k].c) != 5) exit(3); v[k].end = 0; } }
static void pd(double x) { if (IsNA(x)) printf(" null"); else printf(" %.8g", x); }
int main(int argc, char **argv) {
  FILE *f = fopen(argv[1], "r"); if (!f) return 2;
  std::vector<Bar> h1, dl; readBars(f, h1);
  if (argc > 5 && string(argv[4]) == "pat") { // chart patterns (engine.js patterns)
    long dur = atol(argv[5]); PatternsRun(h1, h1.size(), dur, (int)(dur / 60000));
    for (auto &e : gPat) { printf("%s %d %d %d %ld", PatName(e.type).c_str(), e.dir, e.kind, e.i, e.avail); pd(e.level); pd(e.target); printf("\n"); }
    return 0; }
  if (argc > 4 && string(argv[4]) == "ts") { readBars(f, dl); for (auto &b : dl) b.end = b.t + 86400000;
    RunTrendSwing(h1, h1.size(), dl, dl.size(), 7, 1.5, 4.5, 240, atof(argv[3]));
    for (auto &x : gTS) { printf("%d %ld", x.dir, x.t); pd(x.entry); pd(x.sl); pd(x.tp); printf(" %ld", x.exitT); pd(x.exitPx); pd(x.r); printf("\n"); }
    if (gTSHasOpen) { printf("open %d %ld", gTSOpen.dir, gTSOpen.t); pd(gTSOpen.entry); pd(gTSOpen.sl); pd(gTSOpen.tp); printf(" %ld\n", gTSOpen.until); }
    return 0; }
  TGKOpt o; TGKDefaults(o); o.spread = atof(argv[3]);
  if (argc > 4 && string(argv[4]) == "nas") NasdaqPreset(o);
  if (string(argv[2]) == "intraday") { o.bar = 900000; o.mid = 3600000; o.top = 4 * 3600000; }
  RunTGK(h1, h1.size(), o);
  static const char *ST[] = {"", "pending", "filled", "closed", "expired"};
  for (auto &s : gSig) {
    printf("%s %d %s %s %ld", KindName(s.kind).c_str(), s.dir, ST[s.status], ResultName(s.result).c_str(), s.bosT);
    pd(s.entry); pd(s.sl); pd(s.tp); printf(" %ld %ld", s.status >= 2 && (s.fillI >= 0) ? s.fillT : 0L, s.exitT); pd(s.status == ST_CLOSED ? s.exitPx : NA); pd(s.status == ST_CLOSED ? s.r : NA); pd(s.killAbove);
    printf("\n");
  }
  printf("ctx %d %d", gCtxDir, gCtxPhase); pd(gCtxLastMedLow); pd(gCtxPrevMedLow); pd(gCtxPrevH4cLow); printf(" %ld\n", gCtxT);
  return 0;
}
