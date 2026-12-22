//+------------------------------------------------------------------+
//| SMC_Edge.mqh: the rules the EA trades, chosen by long price tests. |
//| From your strategy:                                               |
//|  - Liquidity sweep: US 500, NASDAQ 100, US 30: price goes below    |
//|    the previous day's low and closes back above it: buy           |
//|  - SMC trend buy:   gold: your strategy's own buys (SMC_Core.mqh), |
//|    in an uptrend, with a trailing stop                            |
//| Separate rules, not from your strategy:                           |
//|  - Index dip:      US 500, NASDAQ 100, US 30: buys weak closes     |
//|  - Index momentum: US 500, NASDAQ 100, Germany 40: intraday        |
//|  - Gold trend:     buys 20-day highs in an uptrend                 |
//| The numbers and every test: research/edge2 and mt5/README.md.      |
//| Only calculations live here; orders are in SMC_Signals_EA.mq5.     |
//| Times are UTC milliseconds. "Day number" = days since 1 Jan 1970.  |
//+------------------------------------------------------------------+
#ifndef SMC_EDGE_MQH
#define SMC_EDGE_MQH

#define ED_MAXSLOTS 34     // most 15-minute candles in one session
#define ED_DAYMS 86400000L

// this chart's stock-market session, in minutes of its own local time. New York: 9:30 to 16:00. Frankfurt (Germany 40): 9:00 to 17:30
bool gEdFra = false;
int  gEdOpen = 570, gEdClose = 960, gEdSlots = 26; // gEdSlots: 15-minute candles in the session; it counts with at most 2 missing
void EdgeMarket(bool frankfurt) { gEdFra = frankfurt; gEdOpen = frankfurt ? 540 : 570; gEdClose = frankfurt ? 1050 : 960; gEdSlots = (gEdClose - gEdOpen) / 15; }
string EdgeCity() { return gEdFra ? "Frankfurt" : "New York"; }

//+------------------------------------------------------------------+
//| calendar                                                          |
//+------------------------------------------------------------------+
long EdgeDayNo(int y, int m, int d) {
  long yy = m <= 2 ? y - 1 : y, era = yy / 400, yoe = yy - era * 400, mp = (m + 9) % 12;
  long doy = (153 * mp + 2) / 5 + d - 1, doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
  return era * 146097 + doe - 719468;
}
void EdgeDate(long day, int &y, int &m, int &d) {
  long z = day + 719468, era = z / 146097, doe = z - era * 146097;
  long yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
  long doy = doe - (365 * yoe + yoe / 4 - yoe / 100), mp = (5 * doy + 2) / 153;
  d = (int)(doy - (153 * mp + 2) / 5 + 1); m = (int)(mp < 10 ? mp + 3 : mp - 9); y = (int)(yoe + era * 400 + (m <= 2 ? 1 : 0));
}
int EdgeWday(long day) { return (int)((day + 4) % 7); } // 0 Sunday ... 6 Saturday
// the nth weekday of a month (nth 1..4), or the last one (nth 0)
long EdgeNth(int y, int m, int wd, int nth) {
  if (nth > 0) { long a = EdgeDayNo(y, m, 1); return a + (wd - EdgeWday(a) + 7) % 7 + 7 * (nth - 1); }
  long b = (m == 12 ? EdgeDayNo(y + 1, 1, 1) : EdgeDayNo(y, m + 1, 1)) - 1; return b - (EdgeWday(b) - wd + 7) % 7;
}
// New York summer time. Since 2007: second Sunday of March to first Sunday of November; before: first Sunday of April to last Sunday of October
bool EdgeUsDst(long utcSec) {
  int y, m, d; EdgeDate(utcSec / 86400, y, m, d);
  long a = y >= 2007 ? EdgeNth(y, 3, 0, 2) : EdgeNth(y, 4, 0, 1), b = y >= 2007 ? EdgeNth(y, 11, 0, 1) : EdgeNth(y, 10, 0, 0);
  return utcSec >= a * 86400 + 7 * 3600 && utcSec < b * 86400 + 6 * 3600;
}
// European summer time: last Sunday of March to last Sunday of October, 01:00 UTC
bool EdgeEuDst(long utcSec) {
  int y, m, d; EdgeDate(utcSec / 86400, y, m, d);
  return utcSec >= EdgeNth(y, 3, 0, 0) * 86400 + 3600 && utcSec < EdgeNth(y, 10, 0, 0) * 86400 + 3600;
}
int  EdgeHours(long utcSec) { return gEdFra ? (EdgeEuDst(utcSec) ? 2 : 1) : (EdgeUsDst(utcSec) ? -4 : -5); } // the market's clock against UTC
long EdgeLocMs(long utcMs) { return utcMs + EdgeHours(utcMs / 1000) * 3600000L; } // the market's clock, as milliseconds
long EdgeLocDay(long utcMs) { return EdgeLocMs(utcMs) / ED_DAYMS; }
int  EdgeLocMin(long utcMs) { return (int)((EdgeLocMs(utcMs) % ED_DAYMS) / 60000); }
// UTC time of a local minute on a day (never used inside the clock-change hour)
long EdgeUtcOf(long day, int mins) { long loc = day * ED_DAYMS + mins * 60000L; return loc - EdgeHours(loc / 1000 - (gEdFra ? 1 : -5) * 3600) * 3600000L; }
long EdgeEaster(int y) {
  int a = y % 19, b = y / 100, c = y % 100, d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3, h = (19 * a + b - d - g + 15) % 30;
  int i = c / 4, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7, m = (a + 11 * h + 22 * l) / 451;
  return EdgeDayNo(y, (h + l - 7 * m + 114) / 31, (h + l - 7 * m + 114) % 31 + 1);
}
// a fixed-date holiday moves to Friday when it falls on Saturday, and to Monday when it falls on Sunday
long EdgeObserved(long day) { int w = EdgeWday(day); return w == 6 ? day - 1 : w == 0 ? day + 1 : day; }
// the New York stock market on a day: 0 closed, 1 full session, 2 closes early (13:00). One-off closures are not known here.
int EdgeUsSession(long day) {
  int w = EdgeWday(day); if (w == 0 || w == 6) return 0;
  int y, m, d; EdgeDate(day, y, m, d);
  if (m == 1 && ((d == 1) || (d == 2 && w == 1))) return 0;                 // New Year's Day (a Saturday one is not moved)
  if (day == EdgeNth(y, 1, 1, 3) || day == EdgeNth(y, 2, 1, 3)) return 0;   // Martin Luther King Day, Presidents' Day
  if (day == EdgeEaster(y) - 2) return 0;                                   // Good Friday
  if (day == EdgeNth(y, 5, 1, 0) || day == EdgeNth(y, 9, 1, 1)) return 0;   // Memorial Day, Labor Day
  if (y >= 2022 && day == EdgeObserved(EdgeDayNo(y, 6, 19))) return 0;      // Juneteenth
  if (day == EdgeObserved(EdgeDayNo(y, 7, 4)) || day == EdgeObserved(EdgeDayNo(y, 12, 25))) return 0;
  long tg = EdgeNth(y, 11, 4, 4);
  if (day == tg) return 0;                                                  // Thanksgiving
  if (day == tg + 1 || (m == 7 && d == 3) || (m == 12 && d == 24)) return 2;
  return 1;
}

// the Frankfurt stock market, the same way. Closed days only change what is traded: the candles decide which days count
int EdgeDeSession(long day) {
  int w = EdgeWday(day); if (w == 0 || w == 6) return 0;
  int y, m, d; EdgeDate(day, y, m, d); long e = EdgeEaster(y);
  if ((m == 1 && d == 1) || day == e - 2 || day == e + 1 || (m == 5 && d == 1) || (m == 12 && (d == 24 || d == 25 || d == 26 || d == 31))) return 0;
  if (m == 12 && (d == 30 || (w == 5 && d >= 28))) return 2;                // the last trading day of the year closes at 14:00
  return 1;
}
int EdgeSession(long day) { return gEdFra ? EdgeDeSession(day) : EdgeUsSession(day); }

//+------------------------------------------------------------------+
//| stock-market sessions from 15-minute candles                      |
//+------------------------------------------------------------------+
struct EdgeSess { long day; double o; double h; double l; double c; int n; int first; int last; double cl[ED_MAXSLOTS]; };
// b: closed 15M candles, oldest first. cl[k]: the close 15 x (k + 1) minutes after the open (a missing candle repeats the close before it)
int EdgeSessions(CAREF(Bar, b), int nb, AREF(EdgeSess, out)) {
  ArrayResize(out, 0, 200); int ns = 0; long off = 0, offDay = -1;
  for (int k = 0; k < nb; k++) {
    long u = b[k].t / ED_DAYMS;
    if (u != offDay || EdgeWday(u) == 0) { off = -EdgeHours(b[k].t / 1000) * 3600000L; offDay = u; } // the clock only changes on a Sunday
    long loc = b[k].t - off, day = loc / ED_DAYMS; int mn = (int)((loc % ED_DAYMS) / 60000), w = EdgeWday(day);
    if (mn < gEdOpen || mn >= gEdClose || w == 0 || w == 6) continue;
    int s = (mn - gEdOpen) / 15;
    if (ns == 0 || out[ns - 1].day != day) {
      ns++; ArrayResize(out, ns, 200); int z = ns - 1;
      out[z].day = day; out[z].o = b[k].o; out[z].h = b[k].h; out[z].l = b[k].l; out[z].c = b[k].c; out[z].n = 1; out[z].first = s; out[z].last = s;
      for (int q = 0; q < gEdSlots; q++) out[z].cl[q] = b[k].c;
      continue;
    }
    int z = ns - 1; if (s <= out[z].last) continue;
    out[z].h = MathMax(out[z].h, b[k].h); out[z].l = MathMin(out[z].l, b[k].l); out[z].c = b[k].c; out[z].n++; out[z].last = s;
    for (int q = s; q < gEdSlots; q++) out[z].cl[q] = b[k].c;
  }
  return ns;
}
double EdgeRange(CAREF(EdgeSess, s), int k) { double pc = k > 0 ? s[k - 1].c : s[k].o; return MathMax(s[k].h, pc) - MathMin(s[k].l, pc); }

//+------------------------------------------------------------------+
//| Index dip: where the last session closed in its own range         |
//+------------------------------------------------------------------+
// s: complete sessions, oldest first. ibs 0 = closed at its low, 1 = at its high. atr: Wilder, 14 sessions
bool EdgeDip(CAREF(EdgeSess, s), int ns, double &ibs, double &atr) {
  if (ns < 40) return false;
  atr = 0; for (int k = 0; k < ns; k++) { double pc = k > 0 ? s[k - 1].c : s[k].c, tr = MathMax(s[k].h, pc) - MathMin(s[k].l, pc); atr = k == 0 ? tr : atr + (tr - atr) / 14; }
  double r = s[ns - 1].h - s[ns - 1].l; if (!(r > 0) || !(atr > 0)) return false;
  ibs = (s[ns - 1].c - s[ns - 1].l) / r; return true;
}

//+------------------------------------------------------------------+
//| Index momentum: how far price normally is from the open by now    |
//+------------------------------------------------------------------+
// s: complete sessions before today. slot: today's last closed 15M candle. Band = the higher (lower) of today's open and
// yesterday's close, plus (minus) mult x the average move from the open at this time of day over the last nAvg sessions
bool EdgeBand(CAREF(EdgeSess, s), int ns, double open, int slot, int nAvg, double mult, double &up, double &dn, double &atr) {
  if (ns < MathMax(nAvg, 14) + 1 || slot < 0 || slot >= gEdSlots || !(open > 0)) return false;
  double sum = 0; for (int k = ns - nAvg; k < ns; k++) sum += MathAbs(s[k].cl[slot] / s[k].o - 1);
  double sg = sum / nAvg, pc = s[ns - 1].c;
  up = MathMax(open, pc) * (1 + mult * sg); dn = MathMin(open, pc) * (1 - mult * sg);
  atr = 0; for (int k = ns - 14; k < ns; k++) atr += EdgeRange(s, k) / 14;
  return atr > 0 && sg > 0;
}

//+------------------------------------------------------------------+
//| Gold trend: daily candles that end at 17:00 New York              |
//+------------------------------------------------------------------+
// out: complete days (oldest first), t = first candle, end = 17:00 New York. next: when the day now running started (0: not yet)
int EdgeDaily(CAREF(Bar, h1), int n1, long now, AREF(Bar, out), long &next) {
  ArrayResize(out, 0, 400); next = 0; int nd = 0, hours = 0; long cur = -1; Bar x; x.t = 0; x.o = 0; x.h = 0; x.l = 0; x.c = 0; x.end = 0;
  for (int k = 0; k <= n1; k++) {
    long day = k < n1 ? (EdgeLocMs(h1[k].t) + 7 * 3600000L) / ED_DAYMS : -2;
    if (day != cur) {
      if (cur >= 0) {
        int w = EdgeWday(cur); x.end = EdgeUtcOf(cur, 17 * 60);
        if (x.end > now) next = x.t;
        else if (w >= 1 && w <= 5 && hours >= 8) { nd++; ArrayResize(out, nd, 400); out[nd - 1] = x; }
      }
      if (k == n1) break;
      cur = day; x = h1[k]; hours = 0;
    }
    hours++; x.h = MathMax(x.h, h1[k].h); x.l = MathMin(x.l, h1[k].l); x.c = h1[k].c;
  }
  return nd;
}
void EdgeAtr(CAREF(Bar, d), int nd, AREF(double, a)) { // Wilder, 14 days
  ArrayResize(a, nd);
  for (int k = 0; k < nd; k++) { double pc = k > 0 ? d[k - 1].c : d[k].c, tr = MathMax(d[k].h, pc) - MathMin(d[k].l, pc); a[k] = k == 0 ? tr : a[k - 1] + (tr - a[k - 1]) / 14; }
}
// Liquidity sweep: the last closed 1H candle c went below the low of the trading day before it and closed back above that low.
// d, a: complete days and their ATR. low, atr: from the day before the candle's own day
bool EdgeSweep(CAREF(Bar, d), CAREF(double, a), int nd, const Bar &c, double &low, double &atr) {
  int i = nd - 1; while (i >= 0 && d[i].end > c.t) i--;
  if (i < 30) return false;
  low = d[i].l; atr = a[i]; return atr > 0 && c.l < low && c.c > low;
}
// the high of the nHigh days before the last one, and the average close of the last nAvg days
bool EdgeTrend(CAREF(Bar, d), int nd, int nHigh, int nAvg, double &hi, double &avg) {
  if (nd < nAvg || nd < nHigh + 1) return false;
  hi = 0; for (int k = nd - 1 - nHigh; k < nd - 1; k++) hi = MathMax(hi, d[k].h);
  avg = 0; for (int k = nd - nAvg; k < nd; k++) avg += d[k].c / nAvg;
  return true;
}
// where the trailing stop is now for a trade opened at openMs: the highest daily close since, minus mult x that day's ATR; it never moves down
double EdgeTrail(CAREF(Bar, d), CAREF(double, a), int nd, double mult, long openMs) {
  int i = nd - 1; while (i >= 0 && d[i].end > openMs) i--;
  if (i < 0) return NA;
  double best = d[i].c, st = NA;
  for (int k = i + 1; k < nd; k++) { best = MathMax(best, d[k].c); double s = best - mult * a[k]; if (IsNA(st) || s > st) st = s; }
  return st;
}
#endif
