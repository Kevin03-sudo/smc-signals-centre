//+------------------------------------------------------------------+
//| SMC_Patterns.mqh: the site's chart patterns (engine.js patterns),|
//| line for line. A support layer only, as on the site: it is shown |
//| in the price-action view and never decides a trade.              |
//| Every pattern is reported at the candle where it is CONFIRMED    |
//| (neckline or breakout close), from swings already confirmed then.|
//| Checked against engine.js event by event: research/mt5_check.    |
//+------------------------------------------------------------------+
#ifndef SMC_PATTERNS_MQH
#define SMC_PATTERNS_MQH
#include "SMC_Core.mqh"

//--- pattern types (engine.js type names in comments)
#define PT_BEARDIV 1        // bearDiv
#define PT_BULLDIV 2        // bullDiv
#define PT_TRIPLETOP 3      // tripleTop
#define PT_TRIPLEBOTTOM 4   // tripleBottom
#define PT_RECTUP 5         // rectUp
#define PT_RECTDOWN 6       // rectDown
#define PT_ASCTRI 7         // ascTriangle
#define PT_DESCTRI 8        // descTriangle
#define PT_SYMTRIUP 9       // symTriUp
#define PT_SYMTRIDOWN 10    // symTriDown
#define PT_FALLWEDGE 11     // fallingWedge
#define PT_RISEWEDGE 12     // risingWedge
#define PT_CUPHANDLE 13     // cupHandle
#define PT_INVCUPHANDLE 14  // invCupHandle
#define PT_DOUBLETOP 15     // doubleTop
#define PT_DOUBLEBOTTOM 16  // doubleBottom
#define PT_HS 17            // headShoulders
#define PT_INVHS 18         // invHeadShoulders
#define PT_CHOCHBEAR 19     // chochBear
#define PT_CHOCHBULL 20     // chochBull
#define PT_BULLFLAG 21      // bullFlag
#define PT_BEARFLAG 22      // bearFlag
#define PT_BULLPENNANT 23   // bullPennant
#define PT_BEARPENNANT 24   // bearPennant

string PatName(int t) {
  switch (t) {
    case PT_BEARDIV: return "Bearish RSI divergence";
    case PT_BULLDIV: return "Bullish RSI divergence";
    case PT_TRIPLETOP: return "Triple top";
    case PT_TRIPLEBOTTOM: return "Triple bottom";
    case PT_RECTUP: return "Rectangle breakout up";
    case PT_RECTDOWN: return "Rectangle breakout down";
    case PT_ASCTRI: return "Ascending triangle";
    case PT_DESCTRI: return "Descending triangle";
    case PT_SYMTRIUP: return "Symmetrical triangle (break up)";
    case PT_SYMTRIDOWN: return "Symmetrical triangle (break down)";
    case PT_FALLWEDGE: return "Falling wedge";
    case PT_RISEWEDGE: return "Rising wedge";
    case PT_CUPHANDLE: return "Cup and handle";
    case PT_INVCUPHANDLE: return "Inverse cup and handle";
    case PT_DOUBLETOP: return "Double top (M)";
    case PT_DOUBLEBOTTOM: return "Double bottom (W)";
    case PT_HS: return "Head and shoulders";
    case PT_INVHS: return "Inverse head and shoulders";
    case PT_CHOCHBEAR: return "Change of character (bearish)";
    case PT_CHOCHBULL: return "Change of character (bullish)";
    case PT_BULLFLAG: return "Bull flag";
    case PT_BEARFLAG: return "Bear flag";
    case PT_BULLPENNANT: return "Bull pennant";
    case PT_BEARPENNANT: return "Bear pennant";
  }
  return "";
}
bool PatIsChoch(int t) { return t == PT_CHOCHBEAR || t == PT_CHOCHBULL; }

// one confirmed pattern; kind: 0 reversal, 1 continuation; tf: minutes of its candles (60 = 1H, 240 = 4H)
struct PatEv { int type; int dir; int kind; int i; long t; long avail; double level; double target; int tf; };
// a swing of the zigzag
struct ZPt { int i; double p; int conf; bool hi; };
// a pattern waiting for its neckline break. Lines are p(j) = p0 + sl * (j - i0); a flat line has sl = 0.
struct PatArm { int type; int dir; int kind; int ni; double np; double nsl; int ii; double ip; double isl; double target; double height; double until; int grp; };

// engine.js PDEF
#define PD_ZZPIVOT 3
#define PD_TOLATR 0.6
#define PD_MINDEPTHATR 2.0
#define PD_MAXSPAN 90
#define PD_FLAGPOLEATR 3.0
#define PD_FLAGPOLEBARS 12
#define PD_FLAGMIN 4
#define PD_FLAGMAX 20
#define PD_RSILEN 14
#define PD_DIVMINRSI 3.0
#define PD_GEOMINSPAN 10
#define PD_CUPMINSPAN 20
#define PD_CUPDEPTHATR 3.0

void Rsi(CAREF(Bar, c), int n, int len, AREF(double, out)) {
  ArrayResize(out, n); for (int k = 0; k < n; k++) out[k] = NA;
  double g = 0, l = 0;
  for (int i = 1; i < n; i++) {
    double d = c[i].c - c[i - 1].c, up = MathMax(d, 0), dn = MathMax(-d, 0);
    if (i <= len) { g += up; l += dn; if (i == len) { g /= len; l /= len; out[i] = l == 0 ? 100 : 100 - 100 / (1 + g / l); } }
    else { g = (g * (len - 1) + up) / len; l = (l * (len - 1) + dn) / len; out[i] = l == 0 ? 100 : 100 - 100 / (1 + g / l); }
  }
}

ARR(PatEv, gPat);       // all patterns found by the last PatternsRun calls (appended)
ARR(PatArm, gArm);
ARR(ZPt, gZ);
int gArmGrp = 0;

double ArmNeck(const PatArm &q, int j) { return q.np + q.nsl * (j - q.ni); }
double ArmInval(const PatArm &q, int j) { return q.ip + q.isl * (j - q.ii); }
void PatPush(CAREF(Bar, c), int i, long dur, int type, int dir, int kind, double level, double target, int tf) {
  int m = ArraySize(gPat); ArrayResize(gPat, m + 1, 256);
  gPat[m].type = type; gPat[m].dir = dir; gPat[m].kind = kind; gPat[m].i = i; gPat[m].t = c[i].t; gPat[m].avail = c[i].t + dur;
  gPat[m].level = level; gPat[m].target = target; gPat[m].tf = tf;
}
void ArmRemoveAt(int j) { int n = ArraySize(gArm); for (int k = j; k < n - 1; k++) gArm[k] = gArm[k + 1]; ArrayResize(gArm, n - 1); }
void ArmAdd(const PatArm &q) { int n = ArraySize(gArm); ArrayResize(gArm, n + 1, 64); gArm[n] = q; }
// engine.js arm(): a newer pattern of the same type and direction replaces the waiting one
void ArmReplace(const PatArm &q) {
  for (int j = ArraySize(gArm) - 1; j >= 0; j--) if (gArm[j].type == q.type && gArm[j].dir == q.dir) ArmRemoveAt(j);
  ArmAdd(q);
}
void ArmSet(PatArm &q, int type, int dir, int kind, int ni, double np, double nsl, int ii, double ip, double isl, double target, double height, double until, int grp) {
  q.type = type; q.dir = dir; q.kind = kind; q.ni = ni; q.np = np; q.nsl = nsl; q.ii = ii; q.ip = ip; q.isl = isl; q.target = target; q.height = height; q.until = until; q.grp = grp;
}
double ZMaxP(int from, int to) { double m = -DBL_MAX; for (int k = from; k < to; k++) m = MathMax(m, gZ[k].p); return m; }
double ZMinP(int from, int to) { double m = DBL_MAX; for (int k = from; k < to; k++) m = MathMin(m, gZ[k].p); return m; }

// engine.js patterns(c, {dur}); appends to gPat with tf
void PatternsRun(CAREF(Bar, c), int n, long dur, int tf) {
  if (n < 30) return;
  ARR(double, A); Atr(c, n, 14, A);
  ARR(double, R); Rsi(c, n, PD_RSILEN, R);
  ARR(Piv, ph); ARR(Piv, pl); Pivots(c, n, PD_ZZPIVOT, ph, pl);
  // swings in the order they are confirmed (the same confirm delay for both: by candle, highs first)
  int nh = ArraySize(ph), nl = ArraySize(pl), np = nh + nl;
  ARR(ZPt, piv); ArrayResize(piv, np);
  int a = 0, b = 0;
  for (int k = 0; k < np; k++) {
    bool takeH = b >= nl || (a < nh && (ph[a].conf < pl[b].conf || (ph[a].conf == pl[b].conf && ph[a].i <= pl[b].i)));
    if (takeH) { piv[k].i = ph[a].i; piv[k].p = ph[a].p; piv[k].conf = ph[a].conf; piv[k].hi = true; a++; }
    else { piv[k].i = pl[b].i; piv[k].p = pl[b].p; piv[k].conf = pl[b].conf; piv[k].hi = false; b++; }
  }
  ArrayResize(gArm, 0); ArrayResize(gZ, 0);
  int k = 0, lastFlagUp = -99, lastFlagDn = -99, trend = 0;
  bool hasH = false, hasL = false; ZPt lastH, lastL; lastH.i = 0; lastH.p = 0; lastH.conf = 0; lastH.hi = true; lastL = lastH; lastL.hi = false;
  for (int i = 0; i < n; i++) {
    if (i < 14) continue;               // ATR not known yet (null on the site)
    double at = A[i];
    // 1) add newly confirmed swings to the zigzag (alternating highs and lows)
    while (k < np && piv[k].conf <= i) {
      ZPt z = piv[k]; k++;
      int nz = ArraySize(gZ);
      if (nz > 0 && gZ[nz - 1].hi == z.hi) { if (z.hi ? z.p > gZ[nz - 1].p : z.p < gZ[nz - 1].p) gZ[nz - 1] = z; else continue; }
      else { ArrayResize(gZ, nz + 1, 16); gZ[nz] = z; }
      if (ArraySize(gZ) > 12) { for (int q = 0; q < ArraySize(gZ) - 1; q++) gZ[q] = gZ[q + 1]; ArrayResize(gZ, ArraySize(gZ) - 1); }
      int zn = ArraySize(gZ); double tol = MathMax(PD_TOLATR * at, c[i].c * 0.0012);
      if (z.hi) { lastH = z; hasH = true; } else { lastL = z; hasL = true; }
      // RSI divergence between the last two swing highs / lows
      if (zn >= 3) {
        ZPt pv = gZ[zn - 3];
        if (pv.hi == z.hi && !IsNA(R[z.i]) && !IsNA(R[pv.i]) && z.i - pv.i <= PD_MAXSPAN) {
          if (z.hi && z.p > pv.p && R[z.i] < R[pv.i] - PD_DIVMINRSI) PatPush(c, i, dur, PT_BEARDIV, -1, 0, z.p, NA, tf);
          if (!z.hi && z.p < pv.p && R[z.i] > R[pv.i] + PD_DIVMINRSI) PatPush(c, i, dur, PT_BULLDIV, 1, 0, z.p, NA, tf);
        }
      }
      // triple top / triple bottom: X1, T1, X2, T2, X3 at about the same level, neckline = the outer trough
      bool triple = false;
      if (zn >= 6) {
        ZPt p0 = gZ[zn - 6], x1 = gZ[zn - 5], t1 = gZ[zn - 4], x2 = gZ[zn - 3], t2 = gZ[zn - 2], x3 = gZ[zn - 1]; int d = z.hi ? -1 : 1;
        double xmax = MathMax(x1.p, MathMax(x2.p, x3.p)), xmin = MathMin(x1.p, MathMin(x2.p, x3.p));
        double ext = d < 0 ? xmax : xmin, neckP = d < 0 ? MathMin(t1.p, t2.p) : MathMax(t1.p, t2.p);
        double depth = d < 0 ? xmin - neckP : neckP - xmax;
        if (xmax - xmin <= tol && depth >= PD_MINDEPTHATR * at && x3.i - x1.i <= 2 * PD_MAXSPAN && (d < 0 ? p0.p < neckP : p0.p > neckP)) {
          triple = true; PatArm q; gArmGrp++;
          ArmSet(q, d < 0 ? PT_TRIPLETOP : PT_TRIPLEBOTTOM, d, 0, i, neckP, 0, i, ext, 0, neckP + d * depth, NA, i + (x3.i - x1.i) / 2.0 + 10, gArmGrp);
          ArmReplace(q);
        }
      }
      // triangles, wedges and rectangles: two boundary lines through the last 5 swings (3 touches + 2)
      if (zn >= 5) {
        int w0 = zn - 5; int span = gZ[zn - 1].i - gZ[w0].i;
        int hF = -1, hL = -1, lF = -1, lL = -1;
        for (int q = w0; q < zn; q++) { if (gZ[q].hi) { if (hF < 0) hF = q; hL = q; } else { if (lF < 0) lF = q; lL = q; } }
        if (span >= PD_GEOMINSPAN && span <= 2 * PD_MAXSPAN) {
          double uSl = hL == hF ? 0 : (gZ[hL].p - gZ[hF].p) / (gZ[hL].i - gZ[hF].i), dSl = lL == lF ? 0 : (gZ[lL].p - gZ[lF].p) / (gZ[lL].i - gZ[lF].i);
          int uI = gZ[hF].i, dI = gZ[lF].i; double uP = gZ[hF].p, dP = gZ[lF].p;
          bool fit = true;
          for (int q = w0; q < zn; q++) {
            double lv = gZ[q].hi ? uP + uSl * (gZ[q].i - uI) : dP + dSl * (gZ[q].i - dI);
            if (MathAbs(gZ[q].p - lv) > tol) fit = false;
          }
          int i0 = gZ[w0].i, i1 = gZ[zn - 1].i;
          double up0 = uP + uSl * (i0 - uI), up1 = uP + uSl * (i1 - uI), dn0 = dP + dSl * (i0 - dI), dn1 = dP + dSl * (i1 - dI);
          double dU = up1 - up0, dD = dn1 - dn0, h0 = up0 - dn0, h1 = up1 - dn1;
          bool flatU = MathAbs(dU) <= tol, flatD = MathAbs(dD) <= tol;
          if (fit && h0 >= PD_MINDEPTHATR * at && h1 > 0) {
            int kind = 0; // 1 rect, 2 asc, 3 desc, 4 sym, 5 falling wedge, 6 rising wedge
            if (flatU && flatD) kind = 1;
            else if (h1 < 0.85 * h0) {
              if (flatU && dD > tol) kind = 2;
              else if (flatD && dU < -tol) kind = 3;
              else if (dU < -tol && dD > tol) kind = 4;
              else if (dU < -tol && dD < -tol) kind = 5;
              else if (dU > tol && dD > tol) kind = 6;
            }
            double until = i + MathMax(10, MathRound(span * 0.75));
            if (kind > 0) {
              gArmGrp++; PatArm q;
              // a break up uses the upper line as its neckline and the lower one as its cancel level; a break down the reverse
              if (kind == 1 || kind == 2 || kind == 4 || kind == 5) {
                int ty = kind == 1 ? PT_RECTUP : kind == 2 ? PT_ASCTRI : kind == 4 ? PT_SYMTRIUP : PT_FALLWEDGE;
                ArmSet(q, ty, 1, kind == 5 ? 0 : 1, uI, uP, uSl, dI, dP, dSl, NA, h0, until, gArmGrp); ArmReplace(q);
              }
              if (kind == 1 || kind == 3 || kind == 4 || kind == 6) {
                int ty = kind == 1 ? PT_RECTDOWN : kind == 3 ? PT_DESCTRI : kind == 4 ? PT_SYMTRIDOWN : PT_RISEWEDGE;
                ArmSet(q, ty, -1, kind == 6 ? 0 : 1, dI, dP, dSl, uI, uP, uSl, NA, h0, until, gArmGrp); ArmReplace(q);
              }
            }
          }
        }
      }
      // cup and handle / inverse: two rims at about the same level around a rounded base, then a shallow handle
      if (zn >= 6) {
        ZPt hd = z, rimR = gZ[zn - 2]; int d = z.hi ? -1 : 1;
        for (int q = zn - 6; q >= 0; q--) {
          ZPt rimL = gZ[q]; if (rimL.hi == hd.hi) continue;
          int f0 = q + 1, f1 = zn - 2; if (f1 - f0 < 3) continue;
          double bottom = d > 0 ? ZMinP(f0, f1) : ZMaxP(f0, f1); int bk = f0; for (int x = f0; x < f1; x++) if (gZ[x].p == bottom) { bk = x; break; }
          int bi = gZ[bk].i;
          double rim = d > 0 ? MathMin(rimL.p, rimR.p) : MathMax(rimL.p, rimR.p), depth = d * (rim - bottom); int span = rimR.i - rimL.i;
          if (depth < PD_CUPDEPTHATR * at || span < PD_CUPMINSPAN || span > 2 * PD_MAXSPAN) continue;
          if (MathAbs(rimL.p - rimR.p) > MathMax(tol, 0.15 * depth)) continue;
          bool poke = false; for (int x = f0; x < f1; x++) if (d * (gZ[x].p - rim) > 0) poke = true;
          if (poke) continue;                                                                  // nothing pokes above the rims
          if ((double)(bi - rimL.i) / span < 0.25 || (double)(bi - rimL.i) / span > 0.75) continue; // rounded, centred base
          double hDepth = d * (rimR.p - hd.p);
          if (hDepth < 0.3 * at || hDepth > 0.5 * depth || hd.i - rimR.i > span / 2.0) continue;
          double neckP = d > 0 ? MathMax(rimL.p, rimR.p) : MathMin(rimL.p, rimR.p);
          gArmGrp++; PatArm a2;
          ArmSet(a2, d > 0 ? PT_CUPHANDLE : PT_INVCUPHANDLE, d, 1, i, neckP, 0, i, hd.p, 0, neckP + d * depth, NA, i + MathRound(span / 2.0), gArmGrp);
          ArmReplace(a2);
          break;
        }
      }
      // double top (M) / double bottom (W): X1, T, X2 with X1 ~ X2, preceded by a trend into X1
      if (zn >= 4 && !triple) {
        ZPt p0 = gZ[zn - 4], x1 = gZ[zn - 3], t = gZ[zn - 2], x2 = gZ[zn - 1]; int d = z.hi ? -1 : 1;
        double depth = d < 0 ? MathMin(x1.p, x2.p) - t.p : t.p - MathMax(x1.p, x2.p);
        bool trendIn = d < 0 ? p0.p < t.p : p0.p > t.p;
        if (MathAbs(x1.p - x2.p) <= tol && depth >= PD_MINDEPTHATR * at && x2.i - x1.i >= 6 && x2.i - x1.i <= PD_MAXSPAN && trendIn) {
          double ext = d < 0 ? MathMax(x1.p, x2.p) : MathMin(x1.p, x2.p);
          gArmGrp++; PatArm q;
          ArmSet(q, d < 0 ? PT_DOUBLETOP : PT_DOUBLEBOTTOM, d, 0, i, t.p, 0, i, ext, 0, t.p + d * depth, NA, i + (x2.i - x1.i) + 10, gArmGrp);
          ArmAdd(q);
        }
      }
      // head and shoulders / inverse: S1, N1, H, N2, S2
      if (zn >= 6) {
        ZPt p0 = gZ[zn - 6], s1 = gZ[zn - 5], n1 = gZ[zn - 4], h = gZ[zn - 3], n2 = gZ[zn - 2], s2 = gZ[zn - 1]; int d = z.hi ? -1 : 1;
        bool headOk = d < 0 ? h.p > s1.p + 0.5 * at && h.p > s2.p + 0.5 * at : h.p < s1.p - 0.5 * at && h.p < s2.p - 0.5 * at;
        double height = MathAbs(h.p - (n1.p + n2.p) / 2);
        bool shouldersOk = MathAbs(s1.p - s2.p) <= MathMax(1.5 * at, 0.4 * height);
        bool neckOk = MathAbs(n1.p - n2.p) <= 0.5 * height && (d < 0 ? MathMin(s1.p, s2.p) > MathMax(n1.p, n2.p) : MathMax(s1.p, s2.p) < MathMin(n1.p, n2.p));
        bool trendIn = d < 0 ? p0.p < n1.p : p0.p > n1.p;
        if (headOk && shouldersOk && neckOk && trendIn && height >= PD_MINDEPTHATR * at && s2.i - s1.i <= 2 * PD_MAXSPAN) {
          double sl = (n2.p - n1.p) / (n2.i - n1.i);
          gArmGrp++; PatArm q;
          ArmSet(q, d < 0 ? PT_HS : PT_INVHS, d, 0, n1.i, n1.p, sl, i, s2.p, 0, NA, height, i + (s2.i - s1.i), gArmGrp);
          ArmAdd(q);
        }
      }
    }
    // 2) waiting patterns: confirmed on a close through the neckline, cancelled beyond the cancel level or when too old
    for (int j = ArraySize(gArm) - 1; j >= 0; j--) {
      if (j >= ArraySize(gArm)) continue;
      PatArm q = gArm[j];
      double nk = ArmNeck(q, i), iv = ArmInval(q, i);
      if (q.dir < 0 ? c[i].c < nk : c[i].c > nk) {
        PatPush(c, i, dur, q.type, q.dir, q.kind, nk, !IsNA(q.target) ? q.target : nk + q.dir * q.height, tf);
        for (int k2 = ArraySize(gArm) - 1; k2 >= 0; k2--) if (k2 == j || gArm[k2].grp == q.grp) ArmRemoveAt(k2); // the other side of a range or triangle goes too
        j = (int)MathMin(j, ArraySize(gArm));
      } else if ((q.dir < 0 ? c[i].c > iv : c[i].c < iv) || i > q.until) ArmRemoveAt(j);
    }
    // 3) change of character: the first close against the swing structure
    if (hasH && hasL) {
      if (trend >= 0 && c[i].c < lastL.p && lastL.i < i) { if (trend > 0) PatPush(c, i, dur, PT_CHOCHBEAR, -1, 0, lastL.p, NA, tf); trend = -1; }
      else if (trend <= 0 && c[i].c > lastH.p && lastH.i < i) { if (trend < 0) PatPush(c, i, dur, PT_CHOCHBULL, 1, 0, lastH.p, NA, tf); trend = 1; }
    }
    // 4) flags and pennants: impulse pole, tight counter-drift, breakout close
    for (int s = 0; s < 2; s++) {
      int d = s == 0 ? 1 : -1;
      if (i - (d > 0 ? lastFlagUp : lastFlagDn) < 6) continue;
      double hi = -DBL_MAX, lo = DBL_MAX;
      for (int m = 1; m <= PD_FLAGMAX && i - m - 1 >= PD_FLAGPOLEBARS; m++) {
        hi = MathMax(hi, c[i - m].h); lo = MathMin(lo, c[i - m].l);
        if (m < PD_FLAGMIN) continue;
        int e = i - m - 1; double top = d > 0 ? c[e].h : c[e].l; if (e < 14) continue; double ae = A[e];
        if (d > 0 ? hi > top + 0.1 * ae : lo < top - 0.1 * ae) continue;   // the flag stays inside the pole's end
        double base = top; int bi = e;
        for (int q = e; q >= e - PD_FLAGPOLEBARS; q--) { double v = d > 0 ? c[q].l : c[q].h; if (d > 0 ? v < base : v > base) { base = v; bi = q; } }
        double pole = d * (top - base);
        if (pole < PD_FLAGPOLEATR * ae || e - bi < 2) continue;
        double retr = d > 0 ? (top - lo) / pole : (hi - top) / pole;
        if (retr > 0.5 || hi - lo > 0.6 * pole) continue;
        if (!(d > 0 ? c[i].c > hi : c[i].c < lo)) break;                  // the smallest valid flag decides
        // shape: a pennant if highs fall and lows rise, else a flag
        double sx = 0, sh = 0, slw = 0, sxx = 0; int n0 = m;
        for (int q = 0; q < n0; q++) { double x = q - (n0 - 1) / 2.0; sx += x; sh += x * c[i - n0 + q].h; slw += x * c[i - n0 + q].l; sxx += x * x; }
        bool pen = sh / sxx < 0 && slw / sxx > 0;
        PatPush(c, i, dur, d > 0 ? (pen ? PT_BULLPENNANT : PT_BULLFLAG) : (pen ? PT_BEARPENNANT : PT_BEARFLAG), d, 1, d > 0 ? hi : lo, c[i].c + d * pole, tf);
        if (d > 0) lastFlagUp = i; else lastFlagDn = i;
        break;
      }
    }
  }
}
#endif
