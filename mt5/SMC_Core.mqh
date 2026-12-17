//+------------------------------------------------------------------+
//| SMC_Core.mqh: your strategy (tgk.js on the site), rule for rule, |
//| plus the Daily trend swing (engine.js trendSwing).               |
//| Rules: research/tgk/TGK_RULES.md. This file is checked against   |
//| tgk.js candle by candle: research/mt5_check (same file, compiled |
//| as C++ through a small shim).                                     |
//| Times are UTC milliseconds, as on the site.                       |
//+------------------------------------------------------------------+
#ifndef SMC_CORE_MQH
#define SMC_CORE_MQH

#ifdef __MQL5__
  #define ARR(T, n)   T n[]
  #define AREF(T, n)  T &n[]
  #define CAREF(T, n) const T &n[]
#endif

#define NA DBL_MAX
#define NOTIME LONG_MAX
bool IsNA(double x) { return x == NA; }

//--- candles
struct Bar { long t; double o; double h; double l; double c; long end; };
struct Piv { int i; double p; int conf; };
struct Struc { int trend; double hi; double lo; long end; };

//--- POI types (TGK POI table) and timeframe roles
#define T_RANGEOB 1
#define T_SHADOW 2
#define T_HIDDEN 3
#define T_LIQGRAB 4
#define T_BREAKER 5
#define T_FVG 6
#define T_ORDERBLOCK 7
#define TF_ENTRY 1
#define TF_MID 4
#define TF_TOP 24
struct POI { int type; int dir; int i; int tf; long t; long avail; long dead; double top; double bot; bool turn; int trendAt; int sw0; int swn; };

//--- signal kinds, states, exit reasons
#define K_MEDIUM 1
#define K_INNER 2
#define K_EXTENSION 3
#define K_REEVAL 4
#define K_H4 5
#define K_H4RE 6
#define K_H4EXT 7
#define K_SMALL 8
#define K_NONSTD 9
#define K_REENTRY 10
#define K_SWEEP 11
#define ST_PENDING 1
#define ST_FILLED 2
#define ST_CLOSED 3
#define ST_EXPIRED 4
#define RS_NONE 0
#define RS_SL 1
#define RS_TP 2
#define RS_POI 3
#define RS_OPPBOS 4
#define RS_MEDSTART 5
#define RS_TIME 6
#define RS_BE 7
#define RS_TRAIL 8
struct Signal {
  int kind; int dir; int status; int result; int stopWhy; int poi; int from; int of; int tfm; int i; int fillI; int exitI;
  double entry; double sl; double tp; double risk; double rr; double zoneHi; double floorv; double killAbove; double exitPx; double r; double mfe; double stop;
  long bosT; long validUntil; long fillT; long exitT;
  bool market; bool partDone; bool reent; bool expiredBySweep; bool killedByCounter;
};

//--- measurement choices and plan options (TGKDEF in tgk.js). The videos give no numbers for these.
#define TP_ZONE 0
#define TP_HTF 1
#define TP_TURN 2
#define TP_TARGET 3
#define TP_R 4
struct TGKOpt {
  int h1Piv; int poiPiv; double wickRatio; double lgWickX; int robMin; int robMax; double robAtr; double moveAtr; int brkRun;
  double obBigAtr; int obSeries; double nsAtr; int nsBars; double nsCandleAtr; double slBufAtr; bool stopStructure; double minRR;
  double entryPct; int orderBars; int maxBars; double spread; bool smallEntries; bool tpZonesAll; bool prevStructure; bool turnOnly;
  bool oppStructure; int edgeMask; int h4Piv; double h4Slight; bool reentry; bool sweepEntries; bool fsH4; bool opt2; bool opt3; bool opt4;
  bool h4opt2; bool h4opt3; int tpMode; double tpR; double beAt; double partAt; double partPct; double trailAt; bool oppBos; bool poiExit;
  double minRiskSpread; long bar; long mid; long top; int nSess; int sessFrom[4]; int sessTo[4];
};
int EdgeBit(int type) { return 1 << type; }
void TGKDefaults(TGKOpt &o) {
  o.h1Piv = 3; o.poiPiv = 2; o.wickRatio = 1.5; o.lgWickX = 2.5; o.robMin = 3; o.robMax = 8; o.robAtr = 1.0; o.moveAtr = 0.5; o.brkRun = 2;
  o.obBigAtr = 1.5; o.obSeries = 3; o.nsAtr = 8; o.nsBars = 16; o.nsCandleAtr = 3; o.slBufAtr = 0.1; o.stopStructure = true; o.minRR = 2;
  o.entryPct = 0.5; o.orderBars = 120; o.maxBars = 240; o.spread = 0; o.smallEntries = true; o.tpZonesAll = true; o.prevStructure = true; o.turnOnly = true;
  o.oppStructure = true; o.edgeMask = EdgeBit(T_FVG) | EdgeBit(T_SHADOW) | EdgeBit(T_HIDDEN) | EdgeBit(T_LIQGRAB) | EdgeBit(T_RANGEOB);
  o.h4Piv = 3; o.h4Slight = 0.25; o.reentry = true; o.sweepEntries = true; o.fsH4 = true; o.opt2 = true; o.opt3 = true; o.opt4 = true;
  o.h4opt2 = true; o.h4opt3 = true; o.tpMode = TP_ZONE; o.tpR = 3; o.beAt = 0; o.partAt = 0; o.partPct = 0.5; o.trailAt = 0; o.oppBos = false; o.poiExit = true;
  o.minRiskSpread = 6; o.bar = 3600000; o.mid = 4 * 3600000; o.top = 86400000; o.nSess = 0;
  for (int k = 0; k < 4; k++) { o.sessFrom[k] = 0; o.sessTo[k] = 0; }
}

// NASDAQ 100 swing settings (research/tgk_round6.js): measurement choices only, chosen on NASDAQ 2021-23 and passed on 2023-26
// and the chance test. Same as tgk.js MARKET_OPT.NAS100.
void NasdaqPreset(TGKOpt &o) {
  o.minRR = 4; o.slBufAtr = 1; o.tpZonesAll = false; o.h4Slight = 0; o.maxBars = 120; o.poiPiv = 3; o.orderBars = 24; o.wickRatio = 3;
  o.nsCandleAtr = 2; o.nSess = 1; o.sessFrom[0] = 7; o.sessTo[0] = 17; o.moveAtr = 1; o.h4Piv = 5; o.obSeries = 2;
}

TGKOpt gO;

//--- time helpers (UTC, from milliseconds)
int UtcHour(long ms) { return (int)((ms / 3600000) % 24); }
int UtcWeekday(long ms) { return (int)(((ms / 86400000) + 4) % 7); } // 0 = Sunday, as getUTCDay()
long UtcDayKey(long ms) { return ms / 86400000; }

//--- engine.js helpers
void Resample(CAREF(Bar, c), int n, long ms, AREF(Bar, out)) {
  ArrayResize(out, 0, n);
  int m = 0; long cur = -1;
  for (int i = 0; i < n; i++) {
    long k = (c[i].t / ms) * ms;
    if (m == 0 || cur != k) {
      m++; ArrayResize(out, m, n);
      out[m - 1].t = k; out[m - 1].o = c[i].o; out[m - 1].h = c[i].h; out[m - 1].l = c[i].l; out[m - 1].c = c[i].c; out[m - 1].end = k + ms; cur = k;
    } else {
      out[m - 1].h = MathMax(out[m - 1].h, c[i].h); out[m - 1].l = MathMin(out[m - 1].l, c[i].l); out[m - 1].c = c[i].c;
    }
  }
}
// pivot at i confirmed at i+n (usable from bar i+n on)
void Pivots(CAREF(Bar, c), int n, int len, AREF(Piv, ph), AREF(Piv, pl)) {
  int a = 0, b = 0; ArrayResize(ph, 0, len / 2 + 1); ArrayResize(pl, 0, len / 2 + 1);
  for (int i = len; i < n - len; i++) {
    bool hi = true, lo = true;
    for (int j = i - len; j <= i + len; j++) {
      if (j == i) continue;
      if (c[j].h >= c[i].h) hi = false;
      if (c[j].l <= c[i].l) lo = false;
    }
    if (hi) { a++; ArrayResize(ph, a, n / 2 + 1); ph[a - 1].i = i; ph[a - 1].p = c[i].h; ph[a - 1].conf = i + len; }
    if (lo) { b++; ArrayResize(pl, b, n / 2 + 1); pl[b - 1].i = i; pl[b - 1].p = c[i].l; pl[b - 1].conf = i + len; }
  }
}
void HtfStructure(CAREF(Bar, c), int n, int len, AREF(Struc, res)) {
  ARR(Piv, ph); ARR(Piv, pl); Pivots(c, n, len, ph, pl);
  ArrayResize(res, n);
  int trend = 0, a = 0, b = 0, na = ArraySize(ph), nb = ArraySize(pl); double hi = NA, lo = NA;
  for (int i = 0; i < n; i++) {
    while (a < na && ph[a].conf <= i) { hi = ph[a].p; a++; }
    while (b < nb && pl[b].conf <= i) { lo = pl[b].p; b++; }
    if (!IsNA(hi) && c[i].c > hi) trend = 1;
    if (!IsNA(lo) && c[i].c < lo) trend = -1;
    res[i].trend = trend; res[i].hi = hi; res[i].lo = lo; res[i].end = c[i].end;
  }
}
// Wilder ATR(14); 0 where the site has null
void Atr(CAREF(Bar, c), int n, int len, AREF(double, out)) {
  ArrayResize(out, n); for (int k = 0; k < n; k++) out[k] = 0;
  double s = 0;
  for (int i = 1; i < n; i++) {
    double tr = MathMax(c[i].h - c[i].l, MathMax(MathAbs(c[i].h - c[i - 1].c), MathAbs(c[i].l - c[i - 1].c)));
    s = i <= len ? s + tr : s - s / len + tr;
    if (i >= len) out[i] = s / len;
  }
}

//--- candle helpers
bool IsBull(const Bar &b) { return b.c > b.o; }
bool IsBear(const Bar &b) { return b.c < b.o; }
double LowWick(const Bar &b) { return MathMin(b.o, b.c) - b.l; }
double UpWick(const Bar &b) { return b.h - MathMax(b.o, b.c); }
double WickD(const Bar &b, int d) { return d > 0 ? LowWick(b) : UpWick(b); }
double ExtD(const Bar &b, int d) { return d > 0 ? b.l : b.h; }
double BodyD(const Bar &b, int d) { return d > 0 ? MathMin(b.o, b.c) : MathMax(b.o, b.c); }
bool OppD(const Bar &b, int d) { return d > 0 ? IsBear(b) : IsBull(b); }
bool SameD(const Bar &b, int d) { return d > 0 ? IsBull(b) : IsBear(b); }
// end of candle i; the entry candles have no end field, so they end one entry bar after they open
long BarEnd(CAREF(Bar, c), int i) { return c[i].end != 0 ? c[i].end : c[i].t + gO.bar; }

// ---------- sweeps [P3.2 2:45-3:20]. 0 = none, 1 = direct, 2 = indirect, 3 = takeout
#define SW_NONE 0
#define SW_DIRECT 1
#define SW_INDIRECT 2
#define SW_TAKEOUT 3
bool PastD(double x, double y, int d) { return d * (x - y) < 0; }
int SweptAt(CAREF(Bar, c), int n, int k, double lvl, int d) {
  if (k < 0 || k >= n || IsNA(lvl)) return SW_NONE;
  if (PastD(ExtD(c[k], d), lvl, d) && d * (c[k].c - lvl) > 0) return SW_DIRECT;
  if (k >= 1 && PastD(ExtD(c[k - 1], d), lvl, d) && PastD(c[k - 1].c, lvl, d)) {
    if (PastD(ExtD(c[k], d), ExtD(c[k - 1], d), d) && d * (c[k].c - ExtD(c[k - 1], d)) > 0) return SW_INDIRECT;
    if (c[k].h >= c[k - 1].h && c[k].l <= c[k - 1].l && d * (c[k].c - lvl) >= 0) return SW_TAKEOUT;
  }
  return SW_NONE;
}

//--- engine state (one run at a time)
ARR(Bar, gE); ARR(Bar, gM); ARR(Bar, gT);           // entry, counter (mid) and direction (top) candles
ARR(double, gA);                                    // ATR of the entry candles
ARR(Struc, gS4); ARR(Struc, gSD);                   // structure of the mid and top timeframes
ARR(POI, gPOI); ARR(long, gSw);                     // all POIs: entry [0,gN1), mid [gN1,gN1+gN4), top [gN1+gN4,end); their sweep times
int gN1 = 0, gN4 = 0, gND = 0;
ARR(Piv, gPh); ARR(Piv, gPl); ARR(Piv, gV4h); ARR(Piv, gV4l);
ARR(Signal, gSig); ARR(int, gAct);
long gH4Start = 0;
int gCtxDir = 0, gCtxPhase = 0; double gCtxLastMedLow = NA, gCtxPrevMedLow = NA, gCtxPrevH4cLow = NA; long gCtxT = 0;
bool gCtxMedOn = false, gCtxMedReached = false; double gCtxMedHigh = NA, gCtxMedValue = NA; // the medium counter at the last candle, for the wait text
int gNE = 0;

void PushPOI(int tf, int type, int dir, int i, long t, long avail, double top, double bot, int n) {
  if (!(top > bot) || i >= n) return;
  int k = ArraySize(gPOI); ArrayResize(gPOI, k + 1, 4096);
  gPOI[k].tf = tf; gPOI[k].type = type; gPOI[k].dir = dir; gPOI[k].i = i; gPOI[k].t = t; gPOI[k].avail = avail; gPOI[k].top = top; gPOI[k].bot = bot;
  gPOI[k].turn = false; gPOI[k].trendAt = 0; gPOI[k].dead = NOTIME; gPOI[k].sw0 = 0; gPOI[k].swn = 0;
}
double AvgWick(CAREF(Bar, c), int i, int d) { double s = 0; int k = 0; for (int j = (int)MathMax(0, i - 20); j < i; j++) { s += WickD(c[j], d); k++; } return k > 0 ? s / k : 0; }

// ---------- POI formations [POI table]
void FindPOIs(CAREF(Bar, c), int n, int tf, const TGKOpt &o) {
  int start = ArraySize(gPOI);
  ARR(double, A); Atr(c, n, 14, A);
  ARR(Piv, ph); ARR(Piv, pl); Pivots(c, n, o.poiPiv, ph, pl);
  // shadow block / hidden POI / liquidity grab on 2-bar swings (lows first, then highs, as the site)
  for (int pass = 0; pass < 2; pass++) {
    int d = pass == 0 ? 1 : -1, cnt = pass == 0 ? ArraySize(pl) : ArraySize(ph);
    for (int q = 0; q < cnt; q++) {
      int j = pass == 0 ? pl[q].i : ph[q].i, conf = pass == 0 ? pl[q].conf : ph[q].conf;
      if (j < 21 || conf >= n) continue;
      double prevExt = d > 0 ? DBL_MAX : -DBL_MAX;
      for (int k = j - 10; k < j - 1; k++) prevExt = d > 0 ? MathMin(prevExt, c[k].l) : MathMax(prevExt, c[k].h);
      double usual = AvgWick(c, j, d); long av = BarEnd(c, conf);
      double Wb = WickD(c[j], d), Wa = WickD(c[j - 1], d);
      if (Wb >= o.wickRatio * Wa && Wb > 0 && d * (ExtD(c[j - 1], d) - ExtD(c[j], d)) > 0) {
        bool lg = Wb >= o.lgWickX * usual && d * (prevExt - ExtD(c[j], d)) > 0;
        PushPOI(tf, lg ? T_LIQGRAB : T_SHADOW, d, j, c[j].t, av, d > 0 ? BodyD(c[j], d) : ExtD(c[j], d), d > 0 ? ExtD(c[j], d) : BodyD(c[j], d), n);
      }
      if (j + 1 < n) {
        double W2 = WickD(c[j + 1], d);
        if (Wb >= o.wickRatio * W2 && Wb > 0 && d * (ExtD(c[j + 1], d) - ExtD(c[j], d)) > 0) {
          bool lg2 = Wb >= o.lgWickX * usual && d * (prevExt - ExtD(c[j], d)) > 0;
          PushPOI(tf, lg2 ? T_LIQGRAB : T_HIDDEN, d, j, c[j].t, av, d > 0 ? ExtD(c[j + 1], d) : ExtD(c[j], d), d > 0 ? ExtD(c[j], d) : ExtD(c[j + 1], d), n);
        }
      }
    }
  }
  for (int i = 25; i < n - 1; i++) {
    double a = A[i]; if (a == 0) continue;
    // range order block: candles packed tightly, then price moves away [POI #1]
    for (int k = o.robMin; k <= o.robMax; k++) {
      int s = i - k + 1; if (s < 1) break;
      double hi = -DBL_MAX, lo = DBL_MAX; for (int j = s; j <= i; j++) { hi = MathMax(hi, c[j].h); lo = MathMin(lo, c[j].l); }
      if (hi - lo > o.robAtr * a) break;
      if (k < o.robMin) continue;
      bool done = false;
      int jm = (int)MathMin(n - 1, i + 3);
      for (int j = i + 1; j <= jm; j++) {
        if (c[j].c > hi + o.moveAtr * a) { PushPOI(tf, T_RANGEOB, 1, s, c[s].t, BarEnd(c, j), hi, lo, n); done = true; break; }
        if (c[j].c < lo - o.moveAtr * a) { PushPOI(tf, T_RANGEOB, -1, s, c[s].t, BarEnd(c, j), hi, lo, n); done = true; break; }
      }
      if (done) break;
    }
    // breaker block: run of selling candles, then an aggressive buy above where the selling started [POI #5]
    for (int pass = 0; pass < 2; pass++) {
      int d = pass == 0 ? 1 : -1;
      if (!OppD(c[i], d) || OppD(c[i - 1], d)) continue;
      int e = i; while (e + 1 < n && OppD(c[e + 1], d)) e++;
      if (e - i + 1 < o.brkRun) continue;
      int jm = (int)MathMin(n - 1, e + 3);
      for (int j = e + 1; j <= jm; j++) if (SameD(c[j], d) && d * (c[j].c - c[i].o) > 0) { PushPOI(tf, T_BREAKER, d, i, c[i].t, BarEnd(c, j), c[i].h, c[i].l, n); break; }
    }
    // order block: a single opposite candle, then a big candle or a series in the trend direction [POI #8]
    for (int pass = 0; pass < 2; pass++) {
      int d = pass == 0 ? 1 : -1;
      if (!OppD(c[i], d) || OppD(c[i - 1], d)) continue;
      int ok = -1;
      if (SameD(c[i + 1], d) && MathAbs(c[i + 1].c - c[i + 1].o) >= o.obBigAtr * a) ok = i + 1;
      else { int j = i + 1; while (j < n && j <= i + o.obSeries && SameD(c[j], d)) j++; if (j - i - 1 >= o.obSeries && d * (c[j - 1].c - (d > 0 ? c[i].h : c[i].l)) > 0) ok = j - 1; }
      if (ok > 0) PushPOI(tf, T_ORDERBLOCK, d, i, c[i].t, BarEnd(c, ok), c[i].h, c[i].l, n);
    }
  }
  // fair value gap: the ONLY imbalance of a pro-trend leg [POI #6]. Swings of 3 bars, highs before lows at the same bar.
  ARR(Piv, L3h); ARR(Piv, L3l); Pivots(c, n, 3, L3h, L3l);
  int nh = ArraySize(L3h), nl = ArraySize(L3l), ih = 0, il = 0, prevI = -1, prevHi = -1;
  while (ih < nh || il < nl) {
    int curI, curHi, curConf;
    if (il >= nl || (ih < nh && L3h[ih].i <= L3l[il].i)) { curI = L3h[ih].i; curHi = 1; curConf = L3h[ih].conf; ih++; }
    else { curI = L3l[il].i; curHi = 0; curConf = L3l[il].conf; il++; }
    if (prevI >= 0 && prevHi != curHi && curConf < n) {
      int d = curHi == 1 ? 1 : -1, gaps = 0, gm = -1; double g0 = 0, g1 = 0;
      for (int m = prevI + 1; m < curI; m++) {
        if (d > 0 && c[m + 1].l > c[m - 1].h) { gaps++; if (gaps == 1) { g0 = c[m - 1].h; g1 = c[m + 1].l; gm = m; } }
        if (d < 0 && c[m + 1].h < c[m - 1].l) { gaps++; if (gaps == 1) { g0 = c[m + 1].h; g1 = c[m - 1].l; gm = m; } }
      }
      if (gaps == 1) PushPOI(tf, T_FVG, d, gm, c[gm].t, BarEnd(c, curConf), g1, g0, n);
    }
    prevI = curI; prevHi = curHi;
  }
  int end = ArraySize(gPOI);
  // at a turn of this timeframe's structure (3-bar swing of the same side, within 2 bars)
  for (int k = start; k < end; k++) {
    bool turn = false;
    if (gPOI[k].dir > 0) { for (int q = 0; q < nl && !turn; q++) if (MathAbs(L3l[q].i - gPOI[k].i) <= 2) turn = true; }
    else { for (int q = 0; q < nh && !turn; q++) if (MathAbs(L3h[q].i - gPOI[k].i) <= 2) turn = true; }
    gPOI[k].turn = turn;
  }
  // life of a POI: until a candle of its timeframe closes through its far side; sweeps of the far side are kept (re-entries)
  for (int k = start; k < end; k++) {
    gPOI[k].dead = NOTIME; gPOI[k].sw0 = ArraySize(gSw); gPOI[k].swn = 0;
    int pd = gPOI[k].dir; double farE = pd > 0 ? gPOI[k].bot : gPOI[k].top;
    int j = gPOI[k].i + 1; while (j < n && BarEnd(c, j) <= gPOI[k].avail) j++;
    for (; j < n; j++) {
      if (SweptAt(c, n, j, farE, pd) != SW_NONE) { int q = ArraySize(gSw); ArrayResize(gSw, q + 1, 8192); gSw[q] = BarEnd(c, j); gPOI[k].swn++; }
      if (pd > 0 ? c[j].c < gPOI[k].bot : c[j].c > gPOI[k].top) {
        if (j + 1 >= n) break;
        if (SweptAt(c, n, j + 1, farE, pd) != SW_NONE) continue;
        gPOI[k].dead = BarEnd(c, j + 1); break;
      }
    }
  }
  // stable sort of this timeframe's POIs by avail (as Array.sort on the site)
  for (int x = start + 1; x < end; x++) {
    POI key = gPOI[x]; int y = x - 1;
    while (y >= start && gPOI[y].avail > key.avail) { gPOI[y + 1] = gPOI[y]; y--; }
    gPOI[y + 1] = key;
  }
}

// swing point x of: 0 = entry highs, 1 = entry lows, 2 = mid highs, 3 = mid lows (MQL5 has no ternary on structs)
void PivAt(int which, int x, Piv &out) {
  if (which == 0) out = gPh[x]; else if (which == 1) out = gPl[x]; else if (which == 2) out = gV4h[x]; else out = gV4l[x];
}
bool PoiLive(int p, long t) { return gPOI[p].avail <= t && t < gPOI[p].dead; }
bool PoiSweptAt(int p, long t) { for (int k = 0; k < gPOI[p].swn; k++) if (gSw[gPOI[p].sw0 + k] == t) return true; return false; }
bool InSess(long t) {
  if (gO.nSess == 0) return true;
  int hr = UtcHour(t);
  for (int k = 0; k < gO.nSess; k++) if (hr >= gO.sessFrom[k] && hr < gO.sessTo[k]) return true;
  return false;
}
// a swing (index sw into pivots of the entry tf) reached POI p of the other side
bool Touched(int p, int d, const Piv &sw) { return d > 0 ? (sw.p >= gPOI[p].bot && gE[sw.i].c <= gPOI[p].top) : (sw.p <= gPOI[p].top && gE[sw.i].c >= gPOI[p].bot); }
// a previous-structure mid/top POI of the other side: where a medium counter (and the H4 counter) starts
bool MedPOI(int p, int d, long t) {
  return gPOI[p].dir == -d && (!gO.prevStructure || gPOI[p].avail <= gH4Start) && (!gO.turnOnly || gPOI[p].turn) && (!gO.oppStructure || gPOI[p].trendAt == -d) && PoiLive(p, t);
}
double FarEdge(int p, int d) { return d > 0 ? gPOI[p].bot : gPOI[p].top; }
// nearest candidate that pays at least minRR: candidates (cands), then POIs per the TP mode
double TpPick(int d, double entry, double risk, long t, CAREF(double, cands), int nc) {
  if (gO.tpMode == TP_R) return entry + d * gO.tpR * risk;
  if (gO.tpMode == TP_TARGET && nc > 0 && !IsNA(cands[0]) && d * (cands[0] - entry) >= gO.minRR * risk) return cands[0];
  double best = NA, bestKey = DBL_MAX; int nAll = ArraySize(gPOI);
  for (int k = 0; k < nc; k++) { double v = cands[k]; if (IsNA(v)) continue; if (d * (v - entry) >= gO.minRR * risk && d * v < bestKey) { bestKey = d * v; best = v; } }
  bool htfOnly = gO.tpMode == TP_HTF || gO.tpMode == TP_TURN;
  for (int p = gN1; p < nAll; p++) {
    bool ok = gO.tpMode == TP_TURN ? MedPOI(p, d, t) : (gPOI[p].dir == -d && PoiLive(p, t));
    if (!ok) continue; double v = FarEdge(p, d);
    if (d * (v - entry) >= gO.minRR * risk && d * v < bestKey) { bestKey = d * v; best = v; }
  }
  if (!htfOnly && gO.tpZonesAll) for (int p = 0; p < gN1; p++) {
    if (!(gPOI[p].dir == -d && PoiLive(p, t))) continue; double v = FarEdge(p, d);
    if (d * (v - entry) >= gO.minRR * risk && d * v < bestKey) { bestKey = d * v; best = v; }
  }
  return best;
}
void NewSignal(Signal &s) {
  s.kind = 0; s.dir = 0; s.status = 0; s.result = RS_NONE; s.stopWhy = RS_NONE; s.poi = -1; s.from = -1; s.of = 0; s.tfm = 0; s.i = 0; s.fillI = -1; s.exitI = -1;
  s.entry = 0; s.sl = 0; s.tp = 0; s.risk = 0; s.rr = 0; s.zoneHi = NA; s.floorv = NA; s.killAbove = NA; s.exitPx = 0; s.r = 0; s.mfe = 0; s.stop = NA;
  s.bosT = 0; s.validUntil = 0; s.fillT = 0; s.exitT = 0; s.market = false; s.partDone = false; s.reent = false; s.expiredBySweep = false; s.killedByCounter = false;
}
void AddSignal(Signal &s) { int k = ArraySize(gSig); ArrayResize(gSig, k + 1, 1024); gSig[k] = s; int a = ArraySize(gAct); ArrayResize(gAct, a + 1, 256); gAct[a] = k; }
double EntryOf(int p, int d) { return (gO.edgeMask & EdgeBit(gPOI[p].type)) != 0 ? (d > 0 ? gPOI[p].top : gPOI[p].bot) : gPOI[p].bot + (gPOI[p].top - gPOI[p].bot) * gO.entryPct; }
// limit order at the first live POI of the desired zone ("price first") [M3] [M4]. tfMid: only mid-timeframe POIs.
bool MakeLimit(int i, int d, int kind, double zoneHi, double floorv, bool tfMid, CAREF(double, cands), int nc, double stopLvl, double kill, bool hasKill, int from) {
  long t = gE[i].t + gO.bar; double at = gA[i];
  if (IsNA(zoneHi)) return false;
  int lo = tfMid ? gN1 : 0, hi = gN1 + gN4;
  ARR(int, pool); ArrayResize(pool, 0, 64); int np = 0;
  for (int p = lo; p < hi; p++) {
    if (gPOI[p].dir != d || !PoiLive(p, t) || d * (EntryOf(p, d) - zoneHi) > 0) continue;
    if (!IsNA(floorv) && !(d > 0 ? gPOI[p].bot > floorv : gPOI[p].top < floorv)) continue;
    np++; ArrayResize(pool, np, 64); pool[np - 1] = p;
  }
  for (int x = 1; x < np; x++) { int key = pool[x]; int y = x - 1; while (y >= 0 && d * EntryOf(pool[y], d) < d * EntryOf(key, d)) { pool[y + 1] = pool[y]; y--; } pool[y + 1] = key; }
  for (int q = 0; q < np; q++) {
    int p = pool[q]; double entry = EntryOf(p, d);
    if (d * (gE[i].c - entry) <= 0) continue;
    double edge = d > 0 ? gPOI[p].bot : gPOI[p].top;
    double lvl = gO.stopStructure && !IsNA(stopLvl) && d * (stopLvl - edge) < 0 ? stopLvl : edge;
    double sl = lvl - d * gO.slBufAtr * at, risk = MathAbs(entry - sl);
    if (!(risk > 0)) continue;
    if (gO.spread != 0 && risk < gO.minRiskSpread * gO.spread) continue;
    double tp = TpPick(d, entry, risk, t, cands, nc); if (IsNA(tp)) continue;
    Signal s; NewSignal(s);
    s.kind = kind; s.dir = d; s.entry = entry; s.sl = sl; s.tp = tp; s.risk = risk; s.rr = MathAbs(tp - entry) / risk; s.poi = p; s.i = i; s.bosT = t;
    s.validUntil = t + gO.orderBars * gO.bar; s.status = ST_PENDING; s.zoneHi = zoneHi; s.floorv = floorv; s.killAbove = hasKill ? kill : (nc > 0 ? cands[0] : NA); s.from = from;
    AddSignal(s);
    return true;
  }
  return false;
}
// enter at the close of candle i
bool MarketEntry(int i, int d, int kind, double sl, CAREF(double, cands), int nc, int poi, int from, int of, int tfm, double zoneHi) {
  long t = gE[i].t + gO.bar; double px = gE[i].c, risk = MathAbs(px - sl);
  if (!(risk > 0) || d * (px - sl) <= 0 || !InSess(t) || (gO.spread != 0 && risk < gO.minRiskSpread * gO.spread)) return false;
  double tp = TpPick(d, px, risk, t, cands, nc); if (IsNA(tp)) return false;
  Signal s; NewSignal(s);
  s.kind = kind; s.dir = d; s.entry = px; s.sl = sl; s.tp = tp; s.risk = risk; s.rr = MathAbs(tp - px) / risk; s.poi = poi; s.from = from; s.of = of; s.tfm = tfm; s.zoneHi = zoneHi;
  s.i = i; s.bosT = t; s.fillT = t; s.fillI = i; s.status = ST_FILLED; s.market = true;
  AddSignal(s);
  return true;
}
void CloseSig(int k, int i, double px, int why) {
  gSig[k].status = ST_CLOSED; gSig[k].result = why; gSig[k].exitPx = px; gSig[k].exitT = gE[i].t; gSig[k].exitI = i;
  double r = gSig[k].dir * (px - gSig[k].entry) / gSig[k].risk;
  gSig[k].r = (gSig[k].partDone ? gO.partPct * gO.partAt + (1 - gO.partPct) * r : r) - gO.spread / gSig[k].risk;
}
int LastClosed(CAREF(Bar, arr), int n, long t) { int lo = 0, hi = n - 1, a = -1; while (lo <= hi) { int m = (lo + hi) >> 1; if (arr[m].end <= t) { a = m; lo = m + 1; } else hi = m - 1; } return a; }

//--- medium counter and H4 counter state [M6] [H5]
struct MedState { bool on; int start; int lowI; int reachI; bool hasReach; int poi; int inner; int brk; double value; double high; double low; bool reached; bool nonStd; bool ext; bool o4; };
struct H4cState { bool on; int start; int lowI; int reachI; double high; double low; double target; bool placed; bool reached; bool o2set; int o2; bool ext; };
void MedOff(MedState &m) { m.on = false; m.start = 0; m.lowI = 0; m.reachI = 0; m.hasReach = false; m.poi = -1; m.inner = -1; m.brk = -1; m.value = NA; m.high = 0; m.low = 0; m.reached = false; m.nonStd = false; m.ext = false; m.o4 = false; }
void H4cOff(H4cState &h) { h.on = false; h.start = 0; h.lowI = 0; h.reachI = 0; h.high = 0; h.low = 0; h.target = NA; h.placed = false; h.reached = false; h.o2set = false; h.o2 = -1; h.ext = false; }
double CandExt(int i, int dir) { return dir > 0 ? gE[i].l : gE[i].h; }
bool Beyond(double x, double y, int dir) { return dir * (x - y) < 0; }

// ---------- the engine, in the order of the videos (tgk() in tgk.js)
void RunTGK(CAREF(Bar, h1), int n, const TGKOpt &opt) {
  gO = opt; gNE = n;
  ArrayResize(gE, n); for (int k = 0; k < n; k++) { gE[k] = h1[k]; gE[k].end = 0; }
  ArrayResize(gPOI, 0, 4096); ArrayResize(gSw, 0, 8192); ArrayResize(gSig, 0, 1024); ArrayResize(gAct, 0, 256);
  gCtxDir = 0; gCtxPhase = 0; gCtxLastMedLow = NA; gCtxPrevMedLow = NA; gCtxPrevH4cLow = NA; gCtxT = 0; gCtxMedOn = false; gCtxMedReached = false; gCtxMedHigh = NA; gCtxMedValue = NA; gH4Start = 0;
  if (n < 2) return;
  Resample(gE, n, gO.mid, gM); Resample(gE, n, gO.top, gT);
  int n4 = ArraySize(gM), nD = ArraySize(gT);
  HtfStructure(gM, n4, 3, gS4); HtfStructure(gT, nD, 3, gSD);
  FindPOIs(gE, n, TF_ENTRY, gO); gN1 = ArraySize(gPOI);
  FindPOIs(gM, n4, TF_MID, gO); gN4 = ArraySize(gPOI) - gN1;
  FindPOIs(gT, nD, TF_TOP, gO); gND = ArraySize(gPOI) - gN1 - gN4;
  for (int p = gN1; p < gN1 + gN4; p++) gPOI[p].trendAt = gPOI[p].i < n4 ? gS4[gPOI[p].i].trend : 0;
  for (int p = gN1 + gN4; p < gN1 + gN4 + gND; p++) gPOI[p].trendAt = gPOI[p].i < nD ? gSD[gPOI[p].i].trend : 0;
  Atr(gE, n, 14, gA);
  Pivots(gE, n, gO.h1Piv, gPh, gPl); Pivots(gM, n4, gO.h4Piv, gV4h, gV4l);
  int nPh = ArraySize(gPh), nPl = ArraySize(gPl), nV4h = ArraySize(gV4h), nV4l = ArraySize(gV4l), nAll = ArraySize(gPOI);
  int a = 0, b = 0, a4 = 0, b4 = 0;            // confirmed pivots so far: windows are the last 50 (entry) / 30 (mid)
  int dirPrev = 0, phasePrev = 0;              // phase: 1 = pro, -1 = counter, 0 = none yet
  MedState med; MedOff(med); H4cState h4c; H4cOff(h4c);
  double prevMedLow = NA, lastMedLow = NA, prevH4cLow = NA;
  int lastFS[2]; lastFS[0] = -1; lastFS[1] = -1;
  ARR(double, cd); ArrayResize(cd, 3);
  for (int i = 30; i < n; i++) {
    long t = gE[i].t + gO.bar;
    // ---- manage open signals with this candle (orders were placed before it)
    int na = ArraySize(gAct), keep = 0;
    for (int q = 0; q < na; q++) { int k = gAct[q]; int st = gSig[k].status;
      if (st == ST_PENDING || st == ST_FILLED || (st == ST_CLOSED && gSig[k].result == RS_SL && i - gSig[k].exitI <= 2)) { gAct[keep] = k; keep++; } }
    ArrayResize(gAct, keep, 256);
    int hsFrom = (int)MathMax(0, a - 50), lsFrom = (int)MathMax(0, b - 50);
    for (int q = 0; q < keep; q++) {
      int k = gAct[q]; int d = gSig[k].dir;
      if (gSig[k].status == ST_PENDING) {
        if (!IsNA(gSig[k].killAbove) && d * ((d > 0 ? gE[i].h : gE[i].l) - gSig[k].killAbove) >= 0) { gSig[k].status = ST_EXPIRED; gSig[k].killedByCounter = true; continue; }
        if (gE[i].t >= gSig[k].validUntil || gPOI[gSig[k].poi].dead <= gE[i].t) { gSig[k].status = ST_EXPIRED; continue; }
        if ((d > 0 ? gE[i].l <= gSig[k].entry : gE[i].h >= gSig[k].entry) && InSess(gE[i].t)) {
          gSig[k].status = ST_FILLED; gSig[k].fillT = gE[i].t; gSig[k].fillI = i;
          if (d > 0 ? gE[i].l <= gSig[k].sl : gE[i].h >= gSig[k].sl) CloseSig(k, i, gSig[k].sl, RS_SL);
        }
        continue;
      }
      if (gSig[k].status != ST_FILLED || gSig[k].fillI == i) continue;
      double stop = !IsNA(gSig[k].stop) ? gSig[k].stop : gSig[k].sl, fav = d > 0 ? gE[i].h : gE[i].l;
      if (d > 0 ? gE[i].l <= stop : gE[i].h >= stop) { CloseSig(k, i, stop, !IsNA(gSig[k].stop) ? gSig[k].stopWhy : RS_SL); continue; }
      double rf = d * (fav - gSig[k].entry) / gSig[k].risk;
      if (gO.partAt != 0 && !gSig[k].partDone && rf >= gO.partAt) gSig[k].partDone = true;
      gSig[k].mfe = MathMax(gSig[k].mfe, rf);
      // last opposite swing made after the fill
      int lastOpp = -1;
      if (d > 0) { for (int x = b - 1; x >= lsFrom; x--) if (gPl[x].i > gSig[k].fillI) { lastOpp = x; break; } }
      else { for (int x = a - 1; x >= hsFrom; x--) if (gPh[x].i > gSig[k].fillI) { lastOpp = x; break; } }
      double lastOppP = lastOpp >= 0 ? (d > 0 ? gPl[lastOpp].p : gPh[lastOpp].p) : NA;
      bool medStarted = false;
      if (gSig[k].kind == K_SMALL) for (int p = gN1; p < nAll && !medStarted; p++) if (MedPOI(p, d, t) && (d > 0 ? gE[i].h >= gPOI[p].bot : gE[i].l <= gPOI[p].top)) medStarted = true;
      if (d > 0 ? gE[i].h >= gSig[k].tp : gE[i].l <= gSig[k].tp) CloseSig(k, i, gSig[k].tp, RS_TP);
      else if (gO.poiExit && !gSig[k].market && gSig[k].poi >= 0 && gPOI[gSig[k].poi].dead <= t) CloseSig(k, i, gE[i].c, RS_POI);
      else if (gO.oppBos && lastOpp >= 0 && d * (gE[i].c - lastOppP) < 0) CloseSig(k, i, gE[i].c, RS_OPPBOS);
      else if (medStarted) CloseSig(k, i, gE[i].c, RS_MEDSTART);
      else if (i - gSig[k].fillI >= gO.maxBars) CloseSig(k, i, gE[i].c, RS_TIME);
      if (gSig[k].status == ST_FILLED) {
        double curStop = !IsNA(gSig[k].stop) ? gSig[k].stop : gSig[k].sl;
        if (gO.beAt != 0 && gSig[k].mfe >= gO.beAt && d * (gSig[k].entry - stop) > 0) { gSig[k].stop = gSig[k].entry; gSig[k].stopWhy = RS_BE; curStop = gSig[k].stop; }
        if (gO.trailAt != 0 && gSig[k].mfe >= gO.trailAt && lastOpp >= 0) {
          double Lv = lastOppP - d * gO.slBufAtr * gA[i];
          if (d * (Lv - curStop) > 0 && d * (gE[i].c - Lv) > 0) { gSig[k].stop = Lv; gSig[k].stopWhy = RS_TRAIL; }
        }
      }
    }
    // ---- [E-RE] every POI can be swept for a re-entry [P2 3:07]
    if (gO.reentry) { int cnt = ArraySize(gAct);
      for (int q = 0; q < cnt; q++) { int k = gAct[q];
        if (gSig[k].market || gSig[k].poi < 0 || gSig[k].reent) continue;
        bool fl = gSig[k].status == ST_FILLED, rec = gSig[k].status == ST_CLOSED && gSig[k].result == RS_SL && i - gSig[k].exitI <= 2;
        if (!(fl || rec) || !PoiSweptAt(gSig[k].poi, t)) continue;
        gSig[k].reent = true; int d = gSig[k].dir;
        double sl = fl ? gSig[k].sl : (d > 0 ? MathMin(gE[i].l, gE[i - 1].l) : MathMax(gE[i].h, gE[i - 1].h)) - d * gO.slBufAtr * gA[i];
        cd[0] = gSig[k].tp;
        MarketEntry(i, d, K_REENTRY, sl, cd, 1, gSig[k].poi, gSig[k].from >= 0 ? gSig[k].from : gSig[k].poi, gSig[k].kind, 0, NA);
      } }
    // ---- [E-SW] a previous low inside the desired zone of a waiting order gets swept [P2 3:14]
    if (gO.sweepEntries) { int cnt = ArraySize(gAct);
      for (int q = 0; q < cnt; q++) { int k = gAct[q];
        if (gSig[k].status != ST_PENDING || gSig[k].market) continue;
        int d = gSig[k].dir, from = d > 0 ? lsFrom : hsFrom, to = d > 0 ? b : a, hit = -1;
        for (int x = from; x < to && hit < 0; x++) {
          Piv pv; PivAt(d > 0 ? 1 : 0, x, pv);
          if (!(pv.conf < i - 1 && d * (pv.p - gSig[k].zoneHi) <= 0 && d * (pv.p - gSig[k].entry) > 0 && (IsNA(gSig[k].floorv) || d * (pv.p - gSig[k].floorv) > 0))) continue;
          bool clean = true; for (int z = pv.i + 1; z < i - 1 && clean; z++) if (!(d > 0 ? gE[z].l > pv.p : gE[z].h < pv.p)) clean = false;
          if (!clean || SweptAt(gE, n, i, pv.p, d) == SW_NONE) continue;
          hit = x;
        }
        if (hit < 0) continue;
        double sl = gO.stopStructure ? gSig[k].sl : (d > 0 ? MathMin(gE[i].l, gE[i - 1].l) : MathMax(gE[i].h, gE[i - 1].h)) - d * gO.slBufAtr * gA[i];
        cd[0] = gSig[k].killAbove;
        if (MarketEntry(i, d, K_SWEEP, sl, cd, 1, -1, gSig[k].from, gSig[k].kind, 0, gSig[k].zoneHi)) { gSig[k].status = ST_EXPIRED; gSig[k].expiredBySweep = true; }
      } }
    // ---- structure at the close of this candle
    while (a < nPh && gPh[a].conf <= i) a++;
    while (b < nPl && gPl[b].conf <= i) b++;
    hsFrom = (int)MathMax(0, a - 50); lsFrom = (int)MathMax(0, b - 50);
    int kD = LastClosed(gT, nD, t), k4 = LastClosed(gM, n4, t); if (kD < 20 || k4 < 20) continue;
    bool h4Close = gM[k4].end == t;
    while (a4 < nV4h && gV4h[a4].conf <= k4) a4++;
    while (b4 < nV4l && gV4l[b4].conf <= k4) b4++;
    int h4sFrom = (int)MathMax(0, a4 - 30), l4sFrom = (int)MathMax(0, b4 - 30);
    // Part 1: direction = the Daily pro-trend; the H4 is either with it (pro) or in its counter [D1-D3]
    int dir = gSD[kD].trend; double at = gA[i]; if (dir == 0 || at == 0) { dirPrev = dir; continue; }
    int phase = gS4[k4].trend == dir ? 1 : -1;
    if (k4 > 0 && gS4[k4].trend != gS4[k4 - 1].trend) gH4Start = gM[k4].end;
    if (dir != dirPrev) { MedOff(med); prevMedLow = NA; lastMedLow = NA; H4cOff(h4c); prevH4cLow = NA; }
    // pivots in the trend direction (SW) and against it (SWo); entry tf and mid tf
    int swFrom = dir > 0 ? hsFrom : lsFrom, swTo = dir > 0 ? a : b, swoFrom = dir > 0 ? lsFrom : hsFrom, swoTo = dir > 0 ? b : a;
    int sw4From = dir > 0 ? h4sFrom : l4sFrom, sw4To = dir > 0 ? a4 : b4, swo4From = dir > 0 ? l4sFrom : h4sFrom, swo4To = dir > 0 ? b4 : a4;
    bool hasTop = swTo > swFrom; Piv top; top.i = 0; top.p = 0; top.conf = -1;
    if (hasTop) PivAt(dir > 0 ? 0 : 1, swTo - 1, top);
    bool newTop = hasTop && top.conf == i;
    double floorTmp, stopTmp;
    // ================= Part 3.3: the H4 counter [H1-H6]
    if (phase == -1) {
      if (!h4c.on || phasePrev != -1) {
        if (med.on) { lastMedLow = med.low; MedOff(med); }
        double hiP = dir > 0 ? -DBL_MAX : DBL_MAX;
        for (int j = (int)MathMax(0, i - 120); j <= i; j++) hiP = dir > 0 ? MathMax(hiP, gE[j].h) : MathMin(hiP, gE[j].l);
        H4cOff(h4c); h4c.on = true; h4c.start = i; h4c.high = hiP; h4c.low = CandExt(i, dir); h4c.lowI = i; h4c.target = lastMedLow;
      }
      if (Beyond(CandExt(i, dir), h4c.low, dir)) { h4c.low = CandExt(i, dir); h4c.lowI = i; }
      if (!h4c.reached && !IsNA(h4c.target) && dir * (CandExt(i, dir) - h4c.target) <= 0) { h4c.reached = true; h4c.reachI = i; }
      double stopH4 = !IsNA(prevH4cLow) ? prevH4cLow : (dir > 0 ? gSD[kD].lo : gSD[kD].hi);
      // option 1: price reaches the medium counter low; only an H4 POI ends the H4 counter [H1-H4.1]
      if (!h4c.placed && !IsNA(h4c.target)) {
        cd[0] = h4c.high;
        h4c.placed = MakeLimit(i, dir, K_H4, h4c.target, prevH4cLow, true, cd, 1, stopH4, NA, false, -1);
        if (!h4c.placed && i - h4c.start > 240) h4c.placed = true;
      }
      // option 2: failed below the H4 counter high at an H4 (or H1) POI -> slightly above the low [H4.2]
      if (gO.h4opt2 && h4c.reached && !h4c.o2set && newTop && top.i > h4c.reachI && dir * (top.p - h4c.high) < 0) {
        bool any = false; long tt = gE[top.i].t;
        for (int p = gN1; p < gN1 + gN4 && !any; p++) if (gPOI[p].dir == -dir && gPOI[p].avail <= tt && gPOI[p].dead > tt && Touched(p, dir, top)) any = true;
        for (int p = 0; p < gN1 && !any; p++) if (gPOI[p].dir == -dir && gPOI[p].avail <= tt && gPOI[p].dead > tt && Touched(p, dir, top)) any = true;
        if (any) {
          h4c.o2set = true; h4c.o2 = top.i;
          cd[0] = top.p; cd[1] = h4c.high;
          MakeLimit(i, dir, K_H4RE, h4c.low + dir * gO.h4Slight * MathAbs(top.p - h4c.low), prevH4cLow, false, cd, 2, stopH4, h4c.high, true, -1);
        }
      }
      // option 3: the H4 counter high is swept, then the extension to the H4 counter low [H4.3]
      if (gO.h4opt3 && !h4c.ext && SweptAt(gE, n, i, h4c.high, -dir) != SW_NONE) {
        double sx = dir > 0 ? MathMax(gE[i].h, gE[i - 1].h) : MathMin(gE[i].l, gE[i - 1].l);
        cd[0] = sx;
        MakeLimit(i, dir, K_H4EXT, h4c.low, prevH4cLow, true, cd, 1, stopH4, sx, true, -1);
        h4c.ext = true;
      }
    } else if (phasePrev == -1 && h4c.on) { prevH4cLow = h4c.low; H4cOff(h4c); MedOff(med); prevMedLow = NA; }

    // ================= Part 3.1 / 3.2: medium counters inside the H4 pro-trend
    if (phase == 1) {
      if (med.on) {
        if (Beyond(CandExt(i, dir), med.low, dir)) { med.low = CandExt(i, dir); med.lowI = i; }
        if (!med.reached && !IsNA(med.value) && dir * (CandExt(i, dir) - med.value) <= 0) { med.reached = true; med.reachI = i; med.hasReach = true; }
        int sw = med.reached ? SweptAt(gE, n, i, med.high, -dir) : SW_NONE;
        if (sw != SW_NONE) {
          med.brk = -1; double sx = dir > 0 ? MathMax(gE[i].h, gE[i - 1].h) : MathMin(gE[i].l, gE[i - 1].l);
          if (gO.opt3 && !med.ext) {
            floorTmp = !IsNA(prevMedLow) && dir * (prevMedLow - med.low) < 0 ? prevMedLow : NA;
            stopTmp = !IsNA(floorTmp) ? floorTmp : (dir > 0 ? gS4[k4].lo : gS4[k4].hi);
            cd[0] = sx; MakeLimit(i, dir, K_EXTENSION, med.low, floorTmp, false, cd, 1, stopTmp, sx, true, med.poi); med.ext = true;
          }
        } else if (med.brk >= 0) { lastMedLow = med.low; prevMedLow = med.low; MedOff(med); }
        else if (dir * (gE[i].c - med.high) > 0) med.brk = i;
      }
      // option 4: an H4 reaction before the medium counter high (an H4 pullback swept on the H4) [M9.4]
      if (gO.opt4 && med.on && med.reached && !med.o4 && h4Close) {
        int pb = -1;
        for (int x = sw4From; x < sw4To && pb < 0; x++) {
          Piv v; PivAt(dir > 0 ? 2 : 3, x, v);
          if (gM[v.i].t >= gE[med.start].t && gM[v.i].end <= gE[med.lowI].t + gO.bar && v.conf < k4 && SweptAt(gM, n4, k4, v.p, -dir) != SW_NONE) pb = x;
        }
        if (pb >= 0) {
          floorTmp = !IsNA(prevMedLow) && dir * (prevMedLow - med.low) < 0 ? prevMedLow : NA;
          stopTmp = !IsNA(floorTmp) ? floorTmp : (dir > 0 ? gS4[k4].lo : gS4[k4].hi);
          cd[0] = dir > 0 ? gM[k4].h : gM[k4].l;
          MakeLimit(i, dir, K_REEVAL, med.low, floorTmp, false, cd, 1, stopTmp, med.high, true, med.poi); med.o4 = true;
        }
      }
      if (newTop) {
        int reacted = -1; long tt = gE[top.i].t;
        for (int p = gN1; p < nAll && reacted < 0; p++) if (MedPOI(p, dir, tt) && Touched(p, dir, top)) reacted = p;
        if (med.on) {
          // [H6] no medium counter inside a medium counter: this swing is part of its minor pro-trend
          if (med.reached && med.hasReach && top.i > med.reachI && dir * (top.p - med.high) < 0) {
            int h4r = -1;
            for (int p = gN1; p < gN1 + gN4 && h4r < 0; p++) if (gPOI[p].dir == -dir && gPOI[p].avail <= tt && gPOI[p].dead > tt && Touched(p, dir, top)) h4r = p;
            if (gO.opt4 && h4r >= 0 && !med.o4) {
              floorTmp = !IsNA(prevMedLow) && dir * (prevMedLow - med.low) < 0 ? prevMedLow : NA;
              stopTmp = !IsNA(floorTmp) ? floorTmp : (dir > 0 ? gS4[k4].lo : gS4[k4].hi);
              cd[0] = top.p; MakeLimit(i, dir, K_REEVAL, med.low, floorTmp, false, cd, 1, stopTmp, med.high, true, med.poi); med.o4 = true;
            } else if (gO.opt2) {
              // inner structure: failed to buy beyond the small counter high -> wait for the small counter low
              int pt = -1, sc = -1;
              for (int x = swTo - 1; x >= swFrom && pt < 0; x--) { Piv v; PivAt(dir > 0 ? 0 : 1, x, v); if (v.i < top.i && v.i > med.reachI) pt = x; }
              if (pt >= 0) { Piv pv; PivAt(dir > 0 ? 0 : 1, pt, pv);
                for (int x = swoTo - 1; x >= swoFrom && sc < 0; x--) { Piv v; PivAt(dir > 0 ? 1 : 0, x, v); if (v.i > pv.i && v.i < top.i) sc = x; } }
              if (pt >= 0 && sc >= 0) {
                Piv pv; PivAt(dir > 0 ? 0 : 1, pt, pv); Piv sv; PivAt(dir > 0 ? 1 : 0, sc, sv);
                if (dir * (top.p - pv.p) < 0 && med.inner != sv.i) {
                  med.inner = sv.i;
                  floorTmp = !IsNA(prevMedLow) && dir * (prevMedLow - sv.p) < 0 ? prevMedLow : NA;
                  stopTmp = !IsNA(floorTmp) ? floorTmp : (dir > 0 ? gS4[k4].lo : gS4[k4].hi);
                  cd[0] = pv.p; cd[1] = med.high;
                  MakeLimit(i, dir, K_INNER, sv.p, floorTmp, false, cd, 2, stopTmp, pv.p, true, med.poi);
                }
              }
            }
          }
        } else if (reacted >= 0) {
          // a medium counter starts: it reacted to a previous 4H/Daily POI [P2 3:41]; price first: where buyers found value [M3]
          int vi = -1; for (int x = swoTo - 1; x >= swoFrom && vi < 0; x--) { Piv v; PivAt(dir > 0 ? 1 : 0, x, v); if (v.i < top.i) vi = x; }
          MedOff(med); med.on = true; med.start = top.i; med.high = top.p; med.low = CandExt(i, dir); med.lowI = i; med.poi = reacted; med.reached = false;
          if (vi >= 0) {
            Piv vv; PivAt(dir > 0 ? 1 : 0, vi, vv); med.value = vv.p;
            int legBars = top.i - vv.i; double legSize = MathAbs(top.p - vv.p) / at; bool big = false;
            for (int j = vv.i + 1; j <= top.i; j++) if (MathAbs(gE[j].c - gE[j].o) >= gO.nsCandleAtr * at) big = true;
            med.nonStd = big || (legSize >= gO.nsAtr && legBars <= gO.nsBars);   // [M7] [M8]
            if (med.nonStd) { med.reached = true; med.reachI = top.i; med.hasReach = true; }
            else {
              floorTmp = !IsNA(prevMedLow) && dir * (prevMedLow - vv.p) < 0 ? prevMedLow : NA;
              stopTmp = !IsNA(floorTmp) ? floorTmp : (dir > 0 ? gS4[k4].lo : gS4[k4].hi);
              cd[0] = top.p; MakeLimit(i, dir, K_MEDIUM, vv.p, floorTmp, false, cd, 1, stopTmp, NA, false, reacted);
            }
          } else med.reached = true;
        }
      }
      // ---- flag sweeps [E-FS]: non-standard medium counters [M8], small counters in the minor pro-trend [M9.1] [M9.3.1]
      int fsk = dir > 0 ? 0 : 1;
      if (i - lastFS[fsk] > 3 && swoTo > swoFrom) {
        Piv Lw; PivAt(dir > 0 ? 1 : 0, swoTo - 1, Lw);
        bool hiAfter = false; for (int x = swFrom; x < swTo && !hiAfter; x++) { Piv v; PivAt(dir > 0 ? 0 : 1, x, v); if (v.i > Lw.i && v.conf <= i) hiAfter = true; }
        int sw = hiAfter ? SweptAt(gE, n, i, Lw.p, dir) : SW_NONE;
        if (sw != SW_NONE) {
          bool ns = med.on && med.nonStd && Lw.i > med.start;
          if (ns || (gO.smallEntries && (!med.on || (med.reached && med.hasReach && Lw.i >= med.reachI - gO.h1Piv)))) {
            double sl = (dir > 0 ? MathMin(gE[i].l, sw == SW_DIRECT ? gE[i].l : gE[i - 1].l) : MathMax(gE[i].h, sw == SW_DIRECT ? gE[i].h : gE[i - 1].h)) - dir * gO.slBufAtr * at;
            int nc = 0; if (med.on) { cd[0] = med.high; nc = 1; }
            if (MarketEntry(i, dir, ns ? K_NONSTD : K_SMALL, sl, cd, nc, -1, -1, 0, TF_ENTRY, NA)) lastFS[fsk] = i;
          }
        }
      }
      // ---- 4H flag sweeps [P2 3:17]
      if (gO.fsH4 && h4Close && gO.smallEntries && (!med.on || med.reached) && i - lastFS[fsk] > 3 && swo4To > swo4From) {
        Piv Lw4; PivAt(dir > 0 ? 3 : 2, swo4To - 1, Lw4);
        bool hiAfter4 = false; for (int x = sw4From; x < sw4To && !hiAfter4; x++) { Piv v; PivAt(dir > 0 ? 2 : 3, x, v); if (v.i > Lw4.i) hiAfter4 = true; }
        int sw4 = hiAfter4 && Lw4.conf < k4 ? SweptAt(gM, n4, k4, Lw4.p, dir) : SW_NONE;
        if (sw4 != SW_NONE) {
          double sl = (dir > 0 ? MathMin(gM[k4].l, sw4 == SW_DIRECT ? gM[k4].l : gM[k4 - 1].l) : MathMax(gM[k4].h, sw4 == SW_DIRECT ? gM[k4].h : gM[k4 - 1].h)) - dir * gO.slBufAtr * at;
          int nc = 0; if (med.on) { cd[0] = med.high; nc = 1; }
          if (MarketEntry(i, dir, K_SMALL, sl, cd, nc, -1, -1, 0, TF_MID, NA)) lastFS[fsk] = i;
        }
      }
    }
    gCtxDir = dir; gCtxPhase = phase; gCtxLastMedLow = lastMedLow; gCtxPrevMedLow = prevMedLow; gCtxPrevH4cLow = prevH4cLow; gCtxT = t;
    gCtxMedOn = med.on; gCtxMedReached = med.reached; gCtxMedHigh = med.high; gCtxMedValue = med.value;
    dirPrev = dir; phasePrev = phase;
  }
}

string KindName(int k) {
  switch (k) { case K_MEDIUM: return "medium"; case K_INNER: return "inner"; case K_EXTENSION: return "extension"; case K_REEVAL: return "reeval";
    case K_H4: return "h4"; case K_H4RE: return "h4re"; case K_H4EXT: return "h4ext"; case K_SMALL: return "small"; case K_NONSTD: return "nonStd";
    case K_REENTRY: return "reentry"; case K_SWEEP: return "sweep"; }
  return "?";
}
string ResultName(int r) {
  switch (r) { case RS_SL: return "SL"; case RS_TP: return "TP"; case RS_POI: return "POI liquidated"; case RS_OPPBOS: return "opposing BOS";
    case RS_MEDSTART: return "medium counter started"; case RS_TIME: return "time"; case RS_BE: return "break-even"; case RS_TRAIL: return "trailing stop"; }
  return "";
}

// ================= Daily trend swing (engine.js trendSwing): Daily + 4H agree, price on the trend side of the daily EMA20
struct TSTrade { int dir; int i; long t; double entry; double risk; double sl; double tp; double rr; long until; double exitPx; long exitT; int why; double r; double atrD; };
ARR(TSTrade, gTS); TSTrade gTSOpen; bool gTSHasOpen = false;
long WeekdayHoursAfter(long t, int nh) { long u = t; while (nh > 0) { u += 3600000; int wd = UtcWeekday(u - 1); if (wd >= 1 && wd <= 5) nh--; } return u; }
bool DecisionBar(CAREF(Bar, h1), int i, int hourUTC) {
  int hr = UtcHour(h1[i].t); if (hr < hourUTC - 1) return false;
  if (i == 0) return true;
  return UtcDayKey(h1[i - 1].t) != UtcDayKey(h1[i].t) || UtcHour(h1[i - 1].t) < hourUTC - 1;
}
// h1: weekday 1H candles; dl: weekday daily candles (end = t + 1 day). sA/tA: stop/target in daily ATR.
void RunTrendSwing(CAREF(Bar, h1), int n, CAREF(Bar, dl), int nd, int hourUTC, double sA, double tA, int maxBars, double spread) {
  ArrayResize(gTS, 0, 256); gTSHasOpen = false;
  if (nd < 1) return;
  ARR(double, e20); ArrayResize(e20, nd); double k2 = 2.0 / 21, e = dl[0].c;
  for (int x = 0; x < nd; x++) { e = dl[x].c * k2 + e * (1 - k2); e20[x] = e; }
  ARR(double, dA); Atr(dl, nd, 14, dA);
  ARR(Struc, DS); HtfStructure(dl, nd, 3, DS);
  ARR(Bar, h4b); Resample(h1, n, 4 * 3600000, h4b); int n4 = ArraySize(h4b);
  ARR(Struc, H4); HtfStructure(h4b, n4, 3, H4);
  TSTrade pos; bool has = false;
  for (int i = 1; i < n; i++) {
    if (has) {
      int d = pos.dir; double ex = NA; int why = 0;
      if (d > 0 ? h1[i].l <= pos.sl : h1[i].h >= pos.sl) { ex = pos.sl; why = RS_SL; }
      else if (d > 0 ? h1[i].h >= pos.tp : h1[i].l <= pos.tp) { ex = pos.tp; why = RS_TP; }
      else if (h1[i].t >= pos.until - 3600000) { ex = h1[i].c; why = RS_TIME; }
      if (!IsNA(ex)) { pos.exitPx = ex; pos.exitT = h1[i].t; pos.why = why; pos.r = d * (ex - pos.entry) / pos.risk - spread / pos.risk;
        int k = ArraySize(gTS); ArrayResize(gTS, k + 1, 256); gTS[k] = pos; has = false; }
      continue;
    }
    if (!DecisionBar(h1, i, hourUTC)) continue;
    long t = h1[i].t + 3600000; int k = LastClosed(dl, nd, t), kk4 = LastClosed(h4b, n4, t);
    if (k < 30 || dA[k] == 0 || kk4 < 0) continue;
    int tr = DS[k].trend;
    if (tr == 0 || tr != H4[kk4].trend || !(tr > 0 ? h1[i].c > e20[k] : h1[i].c < e20[k])) continue;
    double risk = sA * dA[k];
    pos.dir = tr; pos.i = i; pos.t = t; pos.entry = h1[i].c; pos.risk = risk; pos.sl = h1[i].c - tr * risk; pos.tp = h1[i].c + tr * tA * dA[k];
    pos.rr = tA / sA; pos.until = WeekdayHoursAfter(t, maxBars); pos.atrD = dA[k]; pos.exitPx = 0; pos.exitT = 0; pos.why = 0; pos.r = 0; has = true;
  }
  if (has) { gTSOpen = pos; gTSHasOpen = true; }
}
#endif
