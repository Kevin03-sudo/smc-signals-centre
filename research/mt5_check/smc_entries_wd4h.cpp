// all entries of the strategy engine, with what was known. usage: sig <m15 or h1 file> <swing|intraday> <spread> <startMs> <endMs> (file: n, then t o h l c)
#include "shim.h"
#include "../../mt5/SMC_Core.mqh"
#include <cstdlib>
int main(int c, char **v) { FILE *f = fopen(v[1], "r"); int n; if (!f || fscanf(f, "%d", &n) != 1) return 2; long t0 = atol(v[4]), t1 = atol(v[5]); bool sw = true; long bar = 4*3600000L;
  std::vector<Bar> b; b.reserve(200000); long warm = 0; long SH = 4*86400000L;
  for (int k = 0; k < n; k++) { Bar x; if (fscanf(f, "%ld %lf %lf %lf %lf", &x.t, &x.o, &x.h, &x.l, &x.c) != 5) return 3; x.end = 0; x.t -= SH; if (x.t < warm || x.t + SH >= t1) continue;
    long k0 = x.t / bar * bar; if (!b.empty() && b.back().t == k0) { b.back().h = std::max(b.back().h, x.h); b.back().l = std::min(b.back().l, x.l); b.back().c = x.c; } else { x.t = k0; b.push_back(x); } }
  TGKOpt o; TGKDefaults(o); o.spread = atof(v[3]); o.bar = bar; o.mid = 86400000L; o.top = 7*86400000L;
  RunTGK(b, b.size(), o);
  for (auto &s : gSig) { if (s.fillI < 0 || s.fillT + SH < t0) continue; printf("%s %d %d %ld %ld %.6g %.6g %.6g %ld %.6g %.5f %d %d %d\n", KindName(s.kind).c_str(), s.dir, (int)s.market, s.bosT + SH, s.fillT + SH, s.entry, s.sl, s.tp, s.status == ST_CLOSED ? s.exitT + SH : 0L, s.exitPx, s.r, s.result, s.poi >= 0 ? gPOI[s.poi].type : 0, s.poi >= 0 ? gPOI[s.poi].tf : 0); }
}
