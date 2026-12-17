//+------------------------------------------------------------------+
//| SMC_Signals_EA.mq5                                                |
//| The SMC Signals Centre site, automated in MetaTrader 5.           |
//|  - your strategy on two stacks: swing (Daily / 4H / 1H) and       |
//|    intraday (4H / 1H / 15M), the same rules on both               |
//|  - the Daily trend swing                                          |
//| The engine (SMC_Core.mqh) is checked against the site's code      |
//| signal by signal: research/mt5_check. What the EA does with each  |
//| signal follows the site: waiting order, enter now, expired,       |
//| stand aside when swing and intraday disagree, 1% lots, plan       |
//| limits. Install: mt5/README.md.                                   |
//+------------------------------------------------------------------+
#property copyright   "SMC Signals Centre"
#property version     "1.00"
#property description "Your strategy (swing and intraday) and the Daily trend swing, as on the SMC Signals Centre site."
#property description "Attach one copy to one chart of each market (gold, US 500, NASDAQ 100). Start on a demo account."

#include <Trade/Trade.mqh>
#include "SMC_Core.mqh"

//--- choices
enum ENUM_STACK_MODE { STACK_TRADE = 0,   // Trade it
                       STACK_ALERT = 1,   // Alerts only (no trades)
                       STACK_OFF = 2 };   // Off
enum ENUM_GMT_MODE { GMT_AUTO = 0,        // Find it automatically
                     GMT_ZERO = 1,        // GMT+0 all year (Deriv)
                     GMT_NYCLOSE = 2,     // GMT+2 winter, GMT+3 summer (most brokers)
                     GMT_FIXED = 3 };     // Fixed offset (below)
enum ENUM_PAIR_RULE { PAIR_ONE = 0,       // Take only the first one
                      PAIR_HALF = 1,      // Take the second at half size
                      PAIR_BOTH = 2 };    // Take both at full size

input group "What to run"
input ENUM_STACK_MODE SwingMode = STACK_TRADE;      // Swing: Daily direction, 4H counters, 1H entries
input ENUM_STACK_MODE IntradayMode = STACK_TRADE;   // Intraday: 4H direction, 1H counters, 15M entries
input ENUM_STACK_MODE TrendSwingMode = STACK_TRADE; // Daily trend swing
input bool   PlaceLimitOrders = true;   // Place limit orders for waiting orders (false: enter only at "enter now")
input int    MaxPerMarket = 3;          // Most trades and orders at once on this market (each stack: one at a time)
input bool   NoOppositeTrades = true;   // Never open against a trade the EA already holds on this market
input ENUM_PAIR_RULE IndexPairRule = PAIR_ONE; // US 500 and NASDAQ 100 in the same direction
input string IndexSymbols = "";         // Your broker's US 500 and NASDAQ 100 symbols, comma separated (empty: found by name)
input long   MagicBase = 730000;        // Magic numbers: this +1 swing, +2 intraday, +3 Daily trend swing

input group "Risk and your plan's limits"
input double RiskPercent = 1.0;         // Risk per trade, % of balance
input int    MaxTradesDay = 5;          // Most trades a day
input int    MaxLossesInRow = 3;        // Stop for the day after this many losses in a row
input double MaxDayLossPct = 3.0;       // Stop for the day at this loss, % of balance
input double MaxWeekLossPct = 5.0;      // Stop for the week at this loss, % of balance
input int    PlanUtcOffset = 2;         // Your clock for "today" and "this week" (South Africa = 2)

input group "Broker clock"
input ENUM_GMT_MODE GmtMode = GMT_AUTO; // Broker server time
input int    FixedGmtOffset = 0;        // Offset in hours, for "Fixed offset"

input group "Price history"
input int    BarsEntry = 2600;          // Candles for each stack (the site loads 2600)
input int    TrendDays = 300;           // Days for the Daily trend swing (the site loads 300)
input double EngineSpread = -1;         // Typical spread in price points (-1: as the site: gold 0.30, US 500 0.5, NASDAQ 1.5)

input group "Alerts"
input bool   PushAlerts = true;         // Push to the MetaTrader 5 app on your phone
input bool   PopupAlerts = false;       // Pop-up and sound in MetaTrader 5
input bool   ShowPanel = true;          // Show the status panel on the chart

input group "Measurement choices (the videos give no numbers; defaults = the site)"
input int    InpH1Piv = 3;              // Swing point: candles each side (entry timeframe)
input int    InpPoiPiv = 2;             // Turn for shadow, hidden and liquidity grab blocks: candles each side
input double InpWickRatio = 1.5;        // Taller wick: at least this many times the shorter one
input double InpLgWickX = 2.5;          // Liquidity grab wick: this many times the usual wick
input double InpRobAtr = 1.0;           // Range order block: candles packed inside this many ATR
input double InpMoveAtr = 0.5;          // Range order block: move away of this many ATR
input double InpSlBufAtr = 0.1;         // Stop: this many ATR beyond its level
input double InpMinRR = 2.0;            // Take profit at least this many R (your plan: 2)
input double InpEntryPct = 0.5;         // Entry inside other POIs (your plan: 50%)
input int    InpOrderBars = 120;        // A limit order lives this many entry candles
input int    InpMaxBars = 240;          // A trade is closed after this many entry candles
input int    InpH4Piv = 3;              // Swing point on the counter timeframe: candles each side
input double InpH4Slight = 0.25;        // H4 counter option 2, "slightly above the low": share of the bounce
input int    InpSessFrom = -1;          // Only enter from this UTC hour (-1: any time)
input int    InpSessTo = -1;            // ...until this UTC hour

input group "Daily trend swing"
input int    TsHourUTC = 7;             // Decision hour, UTC (09:00 in South Africa)
input double TsStopAtr = 1.5;           // Stop, daily ATR
input double TsTargetAtr = 4.5;         // Target, daily ATR (3R)
input int    TsMaxBars = 240;           // Close after this many weekday hours

//--- the site's entry rules
#define LIVE_R 0.3                     // a signal you did not take expires once price runs 0.3R past the entry
#define V_EXPIRED 0
#define V_ORDER 1
#define V_LIVE 2

struct SigRec {
  int stk; int kind; int dir; int status; int result;
  double entry; double sl; double tp; double stop; double risk;
  long bosT; long fillT; long validUntil; long exitT;
  bool market; bool ts; bool partDone;
};
struct ViewItem { int rec; int st; };

CTrade   trade;
SigRec   gR[];
ViewItem gV[];
bool     gClash = false;
bool     gReady = false;
int      gGmt = GMT_ZERO, gFixed = 0;
datetime gLastM15 = 0, gLastProc = 0;
double   gSpread = 0;
string   gName = "";
int      gStkDir[2], gStkPhase[2];   // the engine's trend and phase of each stack, for the panel
string   gSent[];
string   gLastAction = "";
string   gPlanStop = "";
string   gDataNote = "";
bool     gNetting = false;
int      gMaxPer = 1;

//+------------------------------------------------------------------+
//| time: the strategy works in UTC, as the site                     |
//+------------------------------------------------------------------+
datetime NthSunday(int y, int mon, int nth) {
  MqlDateTime d; ZeroMemory(d); d.year = y; d.mon = mon; d.day = 1;
  datetime t = StructToTime(d); MqlDateTime e; TimeToStruct(t, e);
  int first = 1 + (7 - e.day_of_week) % 7;
  return t + (datetime)((first - 1 + 7 * (nth - 1)) * 86400);
}
// New York summer time: second Sunday of March 07:00 UTC to first Sunday of November 06:00 UTC
bool UsDst(datetime utc) {
  MqlDateTime d; TimeToStruct(utc, d);
  return utc >= NthSunday(d.year, 3, 2) + 7 * 3600 && utc < NthSunday(d.year, 11, 1) + 6 * 3600;
}
int OffsetAtServer(datetime s) {
  if (gGmt == GMT_ZERO) return 0;
  if (gGmt == GMT_FIXED) return gFixed;
  return UsDst(s - 2 * 3600) ? 3 : 2;
}
int OffsetAtUtc(datetime u) {
  if (gGmt == GMT_ZERO) return 0;
  if (gGmt == GMT_FIXED) return gFixed;
  return UsDst(u) ? 3 : 2;
}
long ToUtcMs(datetime s) { return ((long)s - (long)OffsetAtServer(s) * 3600) * 1000; }
datetime ToServer(long utcMs) { datetime u = (datetime)(utcMs / 1000); return u + OffsetAtUtc(u) * 3600; }
long NowUtcMs() { return ToUtcMs(TimeTradeServer()); }
string HM(long utcMs, int off) { return TimeToString((datetime)(utcMs / 1000 + off * 3600), TIME_MINUTES); }
string DHM(long utcMs, int off) { return TimeToString((datetime)(utcMs / 1000 + off * 3600), TIME_DATE | TIME_MINUTES); }

void DetectClock() {
  if (GmtMode != GMT_AUTO) { gGmt = GmtMode; gFixed = FixedGmtOffset; return; }
  bool deriv = StringFind(AccountInfoString(ACCOUNT_COMPANY), "Deriv") >= 0;
  if (MQLInfoInteger(MQL_TESTER)) {
    gGmt = deriv ? GMT_ZERO : GMT_NYCLOSE;
    Print("SMC: in the Strategy Tester the broker clock cannot be measured; using ", deriv ? "GMT+0 (Deriv)" : "GMT+2/+3 (New York close)", ". Set 'Broker server time' if your broker differs.");
    return;
  }
  int diff = (int)MathRound((double)(TimeTradeServer() - TimeGMT()) / 3600.0);
  bool dst = UsDst(TimeGMT());
  if (diff == 0) gGmt = GMT_ZERO;
  else if ((diff == 3 && dst) || (diff == 2 && !dst)) gGmt = GMT_NYCLOSE;
  else { gGmt = GMT_FIXED; gFixed = diff; }
}
string ClockText() {
  if (gGmt == GMT_ZERO) return "GMT+0";
  if (gGmt == GMT_NYCLOSE) return "GMT+2/+3 (New York close)";
  return StringFormat("GMT%+d", gFixed);
}

//+------------------------------------------------------------------+
//| names, spread, index pair                                         |
//+------------------------------------------------------------------+
string UpperOf(string s) { string u = s; StringToUpper(u); return u; }
int MarketKind(string sym) { // 1 gold, 2 US 500, 3 NASDAQ 100, 0 other
  string u = UpperOf(sym);
  if (StringFind(u, "XAU") >= 0 || StringFind(u, "GOLD") >= 0) return 1;
  if (StringFind(u, "500") >= 0 || StringFind(u, "SPX") >= 0 || StringFind(u, "SPC") >= 0) return 2;
  if (StringFind(u, "NAS") >= 0 || StringFind(u, "NDX") >= 0 || StringFind(u, "USTEC") >= 0 || StringFind(u, "TECH") >= 0 || StringFind(u, "100") >= 0) return 3;
  return 0;
}
string NameOf(string sym) { int k = MarketKind(sym); return k == 1 ? "Gold" : k == 2 ? "US 500" : k == 3 ? "NASDAQ 100" : sym; }
bool IsIndexSym(string sym) {
  if (StringLen(IndexSymbols) > 0) {
    string parts[]; int n = StringSplit(IndexSymbols, ',', parts);
    for (int k = 0; k < n; k++) { string p = parts[k]; StringTrimLeft(p); StringTrimRight(p); if (p == sym) return true; }
    return false;
  }
  int k = MarketKind(sym); return k == 2 || k == 3;
}

//+------------------------------------------------------------------+
//| alerts                                                            |
//+------------------------------------------------------------------+
bool Sent(string key) { int n = ArraySize(gSent); for (int k = 0; k < n; k++) if (gSent[k] == key) return true; return false; }
void Notify(string msg, bool push = true) {
  string m = "SMC " + gName + ": " + msg;
  if (StringLen(m) > 255) m = StringSubstr(m, 0, 255);
  Print(m); gLastAction = TimeToString(TimeTradeServer(), TIME_MINUTES) + " " + msg;
  if (MQLInfoInteger(MQL_TESTER) || !push) return;
  if (PushAlerts && TerminalInfoInteger(TERMINAL_NOTIFICATIONS_ENABLED)) { if (!SendNotification(m)) Print("SMC: push not sent (", GetLastError(), "). Check Tools > Options > Notifications."); }
  if (PopupAlerts) Alert(m);
}
void NotifyOnce(string key, string msg, bool push = true) {
  if (Sent(key)) return;
  int n = ArraySize(gSent); if (n > 500) { ArrayRemove(gSent, 0, 250); n = ArraySize(gSent); }
  ArrayResize(gSent, n + 1); gSent[n] = key; Notify(msg, push);
}

//+------------------------------------------------------------------+
//| memory that survives a restart (MT5 global variables)             |
//+------------------------------------------------------------------+
string StkCode(int stk) { return stk == 0 ? "S" : stk == 1 ? "I" : "D"; }
string StkName(int stk) { return stk == 0 ? "Swing" : stk == 1 ? "Intraday" : "Daily trend swing"; }
string GKey(const SigRec &r, string what) { return StringFormat("SMC.%s.%s.%I64d.%s", _Symbol, StkCode(r.stk), r.bosT / 1000, what); }
bool   GHas(string k) { return GlobalVariableCheck(k); }
double GGet(string k) { return GlobalVariableGet(k); }
void   GSet(string k, double v) { GlobalVariableSet(k, v); }
void CleanMemory() { // forget signals older than 30 days
  datetime old = TimeCurrent() - 30 * 86400;
  for (int k = GlobalVariablesTotal() - 1; k >= 0; k--) {
    string n = GlobalVariableName(k);
    if (StringFind(n, "SMC." + _Symbol + ".") == 0 && GlobalVariableTime(n) < old) GlobalVariableDel(n);
  }
}

//+------------------------------------------------------------------+
//| candles: closed candles only, times in UTC                        |
//+------------------------------------------------------------------+
int LoadBars(ENUM_TIMEFRAMES tf, int count, Bar &out[]) {
  MqlRates r[]; ArraySetAsSeries(r, false);
  int got = CopyRates(_Symbol, tf, 1, count, r);
  if (got <= 0) { ArrayResize(out, 0); return 0; }
  ArrayResize(out, got);
  for (int k = 0; k < got; k++) { out[k].t = ToUtcMs(r[k].time); out[k].o = r[k].open; out[k].h = r[k].high; out[k].l = r[k].low; out[k].c = r[k].close; out[k].end = 0; }
  return got;
}
bool IsWeekday(long ms) { int w = UtcWeekday(ms); return w >= 1 && w <= 5; }

//+------------------------------------------------------------------+
//| the engines                                                       |
//+------------------------------------------------------------------+
void BaseOpt(TGKOpt &o) {
  TGKDefaults(o);
  o.h1Piv = InpH1Piv; o.poiPiv = InpPoiPiv; o.wickRatio = InpWickRatio; o.lgWickX = InpLgWickX; o.robAtr = InpRobAtr; o.moveAtr = InpMoveAtr;
  o.slBufAtr = InpSlBufAtr; o.minRR = InpMinRR; o.entryPct = InpEntryPct; o.orderBars = InpOrderBars; o.maxBars = InpMaxBars;
  o.h4Piv = InpH4Piv; o.h4Slight = InpH4Slight; o.spread = gSpread;
  if (InpSessFrom >= 0 && InpSessTo > InpSessFrom) { o.nSess = 1; o.sessFrom[0] = InpSessFrom; o.sessTo[0] = InpSessTo; }
}
void ClearStack(int stk) {
  int n = ArraySize(gR), w = 0;
  for (int k = 0; k < n; k++) if (gR[k].stk != stk) { if (w != k) gR[w] = gR[k]; w++; }
  ArrayResize(gR, w);
}
void PushRec(SigRec &r) { int n = ArraySize(gR); ArrayResize(gR, n + 1, 512); gR[n] = r; }
void StoreTGK(int stk) {
  ClearStack(stk);
  int n = ArraySize(gSig);
  for (int k = 0; k < n; k++) {
    SigRec r; r.stk = stk; r.kind = gSig[k].kind; r.dir = gSig[k].dir; r.status = gSig[k].status; r.result = gSig[k].result;
    r.entry = gSig[k].entry; r.sl = gSig[k].sl; r.tp = gSig[k].tp; r.stop = gSig[k].stop; r.risk = gSig[k].risk;
    r.bosT = gSig[k].bosT; r.fillT = gSig[k].fillT; r.validUntil = gSig[k].validUntil; r.exitT = gSig[k].exitT;
    r.market = gSig[k].market; r.ts = false; r.partDone = gSig[k].partDone;
    PushRec(r);
  }
  gStkDir[stk] = gCtxDir; gStkPhase[stk] = gCtxPhase;
}
void TsRec(const TSTrade &x, int status, SigRec &r) {
  r.stk = 2; r.kind = 0; r.dir = x.dir; r.status = status; r.result = x.why; r.entry = x.entry; r.sl = x.sl; r.tp = x.tp; r.stop = NA; r.risk = x.risk;
  r.bosT = x.t; r.fillT = x.t; r.validUntil = x.until; r.exitT = x.exitT; r.market = false; r.ts = true; r.partDone = false;
}
bool RunEngines() {
  gDataNote = "";
  Bar h1[]; int n1 = LoadBars(PERIOD_H1, BarsEntry, h1);
  if (n1 < 300) { gDataNote = StringFormat("Waiting for 1H history (%d candles)", n1); return false; }
  TGKOpt o;
  if (SwingMode != STACK_OFF) { BaseOpt(o); RunTGK(h1, n1, o); StoreTGK(0); } else ClearStack(0);
  if (IntradayMode != STACK_OFF) {
    Bar m15[]; int n15 = LoadBars(PERIOD_M15, BarsEntry, m15);
    if (n15 < 300) { gDataNote = StringFormat("Waiting for 15M history (%d candles)", n15); return false; }
    BaseOpt(o); o.bar = 900000; o.mid = 3600000; o.top = 4 * 3600000; RunTGK(m15, n15, o); StoreTGK(1);
  } else ClearStack(1);
  ClearStack(2);
  if (TrendSwingMode != STACK_OFF) {
    // the site: weekday 1H candles, and UTC daily candles (weekdays, closed) with 300 days of history
    Bar hw[]; ArrayResize(hw, 0, n1); int nw = 0;
    for (int k = 0; k < n1; k++) if (IsWeekday(h1[k].t)) { nw++; ArrayResize(hw, nw, n1); hw[nw - 1] = h1[k]; }
    Bar hl[]; int nl = LoadBars(PERIOD_H1, TrendDays * 24 + 48, hl);
    Bar dAll[]; Resample(hl, nl, 86400000, dAll);
    long now = NowUtcMs(); Bar dl[]; int nd = 0; int na = ArraySize(dAll);
    for (int k = 1; k < na; k++) // the first day can be cut off by the start of the history: skip it
      if (dAll[k].end <= now && IsWeekday(dAll[k].t)) { nd++; ArrayResize(dl, nd, na); dl[nd - 1] = dAll[k]; }
    if (nd >= 40) {
      RunTrendSwing(hw, nw, dl, nd, TsHourUTC, TsStopAtr, TsTargetAtr, TsMaxBars, gSpread);
      int nt = ArraySize(gTS);
      for (int k = 0; k < nt; k++) { SigRec r; TsRec(gTS[k], ST_CLOSED, r); PushRec(r); }
      if (gTSHasOpen) { SigRec r; TsRec(gTSOpen, ST_FILLED, r); PushRec(r); }
    } else gDataNote = StringFormat("Daily trend swing needs 40 days of 1H history (has %d)", nd);
  }
  return true;
}
bool StackOn(int stk) { return stk == 0 ? SwingMode != STACK_OFF : stk == 1 ? IntradayMode != STACK_OFF : TrendSwingMode != STACK_OFF; }
bool StackTrades(int stk) { return stk == 0 ? SwingMode == STACK_TRADE : stk == 1 ? IntradayMode == STACK_TRADE : TrendSwingMode == STACK_TRADE; }

//+------------------------------------------------------------------+
//| the site's states: order (waiting), live (enter now), expired     |
//+------------------------------------------------------------------+
// the last signal of a stack, if it is waiting or open (old expired signals are dropped first, as on the site)
int ActiveOf(int stk, long now) {
  for (int k = ArraySize(gR) - 1; k >= 0; k--) {
    if (gR[k].stk != stk) continue;
    if (gR[k].status == ST_EXPIRED && gR[k].bosT <= now - 7 * 86400000L) continue;
    return gR[k].status == ST_PENDING || gR[k].status == ST_FILLED ? k : -1;
  }
  return -1;
}
long WinOf(int stk) { return 2 * (stk == 1 ? 900000L : 3600000L); } // 2 entry candles
double RunLevel(const SigRec &r) { return r.entry + r.dir * LIVE_R * MathAbs(r.entry - r.sl); }
// did any candle since the entry reach the run-away level? (15M candles, the newest one too)
bool RanPast(const SigRec &r, long t0) {
  long from = r.ts ? t0 : t0 + 1; double lvl = RunLevel(r);
  MqlRates q[]; ArraySetAsSeries(q, false);
  datetime start = ToServer(((from + 999) / 1000) * 1000);
  int got = CopyRates(_Symbol, PERIOD_M15, start, TimeTradeServer() + 3600, q);
  if (got <= 0) got = CopyRates(_Symbol, PERIOD_H1, start, TimeTradeServer() + 3600, q);
  for (int k = 0; k < got; k++) {
    if (ToUtcMs(q[k].time) < from) continue;
    if (r.dir > 0 ? q[k].high >= lvl : q[k].low <= lvl) return true;
  }
  return false;
}
int Kill(const SigRec &r, long now) { GSet(GKey(r, "X"), (double)now); return V_EXPIRED; }
int StateOf(int k, long now, double px) {
  SigRec r = gR[k]; int d = r.dir; double risk = MathAbs(r.entry - r.sl);
  if (GHas(GKey(r, "X"))) return V_EXPIRED;
  if (!(px > 0) || !(risk > 0)) return r.status == ST_PENDING ? V_ORDER : V_LIVE;
  if (d > 0 ? px <= r.sl : px >= r.sl) return Kill(r, now);
  if (d > 0 ? px >= r.tp : px <= r.tp) return Kill(r, now);
  string tk = GKey(r, "T");
  if (r.status == ST_PENDING && (d > 0 ? px <= r.entry : px >= r.entry) && !GHas(tk)) GSet(tk, (double)now);
  if (r.status == ST_PENDING && !GHas(tk)) return V_ORDER;
  long t0 = r.ts || r.market ? r.bosT : r.status == ST_FILLED ? r.fillT : (long)GGet(tk);
  if (now > t0 + WinOf(r.stk)) return Kill(r, now);
  if (d * (px - RunLevel(r)) >= 0) return Kill(r, now);
  if (RanPast(r, t0)) return Kill(r, now);
  return V_LIVE;
}
// one thing per market: live first, then the newest; two directions at once = stand aside
void BuildView(long now, double px) {
  int act[3]; int na = 0;
  for (int stk = 0; stk < 3; stk++) {
    if (!StackOn(stk)) continue;
    int k = ActiveOf(stk, now); if (k < 0) continue;
    bool dup = false;
    for (int j = 0; j < na; j++) if (gR[act[j]].dir == gR[k].dir && MathAbs(gR[act[j]].entry - gR[k].entry) < 1e-9) dup = true;
    if (!dup) { act[na] = k; na++; }
  }
  ArrayResize(gV, 0);
  for (int j = 0; j < na; j++) {
    int st = StateOf(act[j], now, px);
    if (st == V_LIVE || st == V_ORDER) { int m = ArraySize(gV); ArrayResize(gV, m + 1); gV[m].rec = act[j]; gV[m].st = st; }
  }
  int m = ArraySize(gV);
  for (int x = 1; x < m; x++) { // live before order, then newest first (stable)
    ViewItem key = gV[x]; int y = x - 1;
    while (y >= 0 && (gV[y].st < key.st || (gV[y].st == key.st && gR[gV[y].rec].bosT < gR[key.rec].bosT))) { gV[y + 1] = gV[y]; y--; }
    gV[y + 1] = key;
  }
  gClash = false;
  for (int j = 1; j < m; j++) if (gR[gV[j].rec].dir != gR[gV[0].rec].dir) gClash = true;
}

//+------------------------------------------------------------------+
//| your plan's limits, from this account's history (all markets)     |
//+------------------------------------------------------------------+
bool OurMagic(long mg) { return mg == MagicBase + 1 || mg == MagicBase + 2 || mg == MagicBase + 3; }
long PlanDay(long utcSec) { return (utcSec + PlanUtcOffset * 3600) / 86400; }
long PlanWeek(long utcSec) { return (PlanDay(utcSec) + 3) / 7; } // weeks start on Monday
string PlanText = "";
void CheckPlan(long nowMs) {
  long nowS = nowMs / 1000, today = PlanDay(nowS), wk = PlanWeek(nowS);
  HistorySelect(TimeTradeServer() - 15 * 86400, TimeTradeServer() + 86400);
  int nd = HistoryDealsTotal();
  long ids[]; double net[]; long closeT[]; int np = 0; int opened = 0;
  for (int k = 0; k < nd; k++) {
    ulong tk = HistoryDealGetTicket(k); if (tk == 0) continue;
    if (!OurMagic(HistoryDealGetInteger(tk, DEAL_MAGIC))) continue;
    long entry = HistoryDealGetInteger(tk, DEAL_ENTRY);
    long ts = ToUtcMs((datetime)HistoryDealGetInteger(tk, DEAL_TIME)) / 1000;
    long pid = HistoryDealGetInteger(tk, DEAL_POSITION_ID);
    double v = HistoryDealGetDouble(tk, DEAL_PROFIT) + HistoryDealGetDouble(tk, DEAL_SWAP) + HistoryDealGetDouble(tk, DEAL_COMMISSION) + HistoryDealGetDouble(tk, DEAL_FEE);
    if (entry == DEAL_ENTRY_IN && PlanDay(ts) == today) opened++;
    int j = -1; for (int q = 0; q < np; q++) if (ids[q] == pid) { j = q; break; }
    if (j < 0) { np++; ArrayResize(ids, np); ArrayResize(net, np); ArrayResize(closeT, np); j = np - 1; ids[j] = pid; net[j] = 0; closeT[j] = 0; }
    net[j] += v;
    if (entry == DEAL_ENTRY_OUT || entry == DEAL_ENTRY_INOUT || entry == DEAL_ENTRY_OUT_BY) closeT[j] = MathMax(closeT[j], ts);
  }
  // closed trades, oldest first
  double dayPnl = 0, weekPnl = 0; int lossRow = 0;
  long ct[]; double cn[]; int nc = 0;
  for (int j = 0; j < np; j++) {
    if (closeT[j] == 0 || PositionSelectByTicket((ulong)ids[j])) continue; // still open
    if (PlanWeek(closeT[j]) == wk) weekPnl += net[j];
    if (PlanDay(closeT[j]) != today) continue;
    dayPnl += net[j]; nc++; ArrayResize(ct, nc); ArrayResize(cn, nc); ct[nc - 1] = closeT[j]; cn[nc - 1] = net[j];
  }
  for (int x = 1; x < nc; x++) { long a = ct[x]; double b = cn[x]; int y = x - 1; while (y >= 0 && ct[y] > a) { ct[y + 1] = ct[y]; cn[y + 1] = cn[y]; y--; } ct[y + 1] = a; cn[y + 1] = b; }
  for (int x = nc - 1; x >= 0 && cn[x] < 0; x--) lossRow++;
  double bal = AccountInfoDouble(ACCOUNT_BALANCE);
  gPlanStop = "";
  if (opened >= MaxTradesDay) gPlanStop = StringFormat("%d trades today (limit %d)", opened, MaxTradesDay);
  else if (lossRow >= MaxLossesInRow) gPlanStop = StringFormat("%d losses in a row today: stopped for the day", lossRow);
  else if (dayPnl <= -bal * MaxDayLossPct / 100) gPlanStop = StringFormat("daily loss limit reached (%.2f)", dayPnl);
  else if (weekPnl <= -bal * MaxWeekLossPct / 100) gPlanStop = StringFormat("weekly loss limit reached (%.2f): no trading until Monday", weekPnl);
  string cur = AccountInfoString(ACCOUNT_CURRENCY);
  PlanText = StringFormat("Today: %d of %d trades, %d of %d losses in a row, %+.2f %s (stop at -%.2f). Week: %+.2f %s (stop at -%.2f)",
    opened, MaxTradesDay, lossRow, MaxLossesInRow, dayPnl, cur, bal * MaxDayLossPct / 100, weekPnl, cur, bal * MaxWeekLossPct / 100);
}

//+------------------------------------------------------------------+
//| orders and positions                                              |
//+------------------------------------------------------------------+
double NormPx(double p) {
  double tick = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE); int dg = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
  if (tick > 0) p = MathRound(p / tick) * tick;
  return NormalizeDouble(p, dg);
}
// lots for a risk in money: floor to the volume step; 0 if even the smallest lot risks more
double LotsFor(int dir, double entry, double sl, double riskMoney) {
  double loss = 0;
  if (!OrderCalcProfit(dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, _Symbol, 1.0, entry, sl, loss)) {
    double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE), ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
    if (tv <= 0 || ts <= 0) return 0; loss = -MathAbs(entry - sl) / ts * tv;
  }
  loss = MathAbs(loss); if (!(loss > 0)) return 0;
  double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP), mn = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), mx = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
  if (step <= 0) step = 0.01;
  double lots = MathFloor(riskMoney / loss / step + 1e-9) * step;
  if (lots < mn - 1e-9) return 0;
  lots = MathMin(lots, mx);
  int dg = (int)MathMax(0, MathCeil(-MathLog10(step) - 1e-9));
  return NormalizeDouble(lots, dg);
}
string Comm(const SigRec &r) { return StringFormat("SMC %s %I64d", StkCode(r.stk), r.bosT / 1000); }
// which signal an order or position belongs to: "SMC <S|I|D> <seconds>"
bool ParseComm(string c, int &stk, long &sec) {
  string p[]; if (StringSplit(c, ' ', p) < 3 || p[0] != "SMC") return false;
  stk = p[1] == "S" ? 0 : p[1] == "I" ? 1 : p[1] == "D" ? 2 : -1; sec = StringToInteger(p[2]);
  return stk >= 0 && sec > 0;
}
int FindRec(int stk, long sec) { for (int k = ArraySize(gR) - 1; k >= 0; k--) if (gR[k].stk == stk && gR[k].bosT / 1000 == sec) return k; return -1; }
// the record for an order/position: by its comment, else by the ticket we saved when it was sent
int RecOf(int stk, string comment, long ticket) {
  int s; long sec;
  if (ParseComm(comment, s, sec) && s == stk) return FindRec(stk, sec);
  for (int k = ArraySize(gR) - 1; k >= 0; k--) if (gR[k].stk == stk && GHas(GKey(gR[k], "O")) && (long)GGet(GKey(gR[k], "O")) == ticket) return k;
  return -1;
}
// open trades and orders of ours on this market (except those of rec skip); stk -1 = any stack, dir 0 = either way
int OurCount(int skipRec, int onlyStk, int onlyDir) {
  int n = 0;
  for (int k = PositionsTotal() - 1; k >= 0; k--) {
    ulong t = PositionGetTicket(k); if (t == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol || !OurMagic(PositionGetInteger(POSITION_MAGIC))) continue;
    int stk = (int)(PositionGetInteger(POSITION_MAGIC) - MagicBase - 1), d = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1;
    if ((onlyStk >= 0 && stk != onlyStk) || (onlyDir != 0 && d != onlyDir)) continue;
    if (skipRec >= 0 && RecOf(stk, PositionGetString(POSITION_COMMENT), PositionGetInteger(POSITION_IDENTIFIER)) == skipRec) continue; n++;
  }
  for (int k = OrdersTotal() - 1; k >= 0; k--) {
    ulong t = OrderGetTicket(k); if (t == 0 || OrderGetString(ORDER_SYMBOL) != _Symbol || !OurMagic(OrderGetInteger(ORDER_MAGIC))) continue;
    int stk = (int)(OrderGetInteger(ORDER_MAGIC) - MagicBase - 1); long ty = OrderGetInteger(ORDER_TYPE);
    int d = ty == ORDER_TYPE_BUY_LIMIT || ty == ORDER_TYPE_BUY_STOP || ty == ORDER_TYPE_BUY_STOP_LIMIT ? 1 : -1;
    if ((onlyStk >= 0 && stk != onlyStk) || (onlyDir != 0 && d != onlyDir)) continue;
    if (skipRec >= 0 && RecOf(stk, OrderGetString(ORDER_COMMENT), (long)t) == skipRec) continue; n++;
  }
  return n;
}
bool HasOrderFor(int rec) {
  for (int k = OrdersTotal() - 1; k >= 0; k--) {
    ulong t = OrderGetTicket(k); if (t == 0 || OrderGetString(ORDER_SYMBOL) != _Symbol || !OurMagic(OrderGetInteger(ORDER_MAGIC))) continue;
    int stk = (int)(OrderGetInteger(ORDER_MAGIC) - MagicBase - 1);
    if (RecOf(stk, OrderGetString(ORDER_COMMENT), (long)t) == rec) return true;
  }
  return false;
}
// the other index (US 500 / NASDAQ 100) already has a trade or order in this direction?
bool PartnerSameDir(int dir) {
  if (!IsIndexSym(_Symbol)) return false;
  for (int k = PositionsTotal() - 1; k >= 0; k--) {
    ulong t = PositionGetTicket(k); if (t == 0) continue; string s = PositionGetString(POSITION_SYMBOL);
    if (s == _Symbol || !IsIndexSym(s) || !OurMagic(PositionGetInteger(POSITION_MAGIC))) continue;
    if ((PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1) == dir) return true;
  }
  for (int k = OrdersTotal() - 1; k >= 0; k--) {
    ulong t = OrderGetTicket(k); if (t == 0) continue; string s = OrderGetString(ORDER_SYMBOL);
    if (s == _Symbol || !IsIndexSym(s) || !OurMagic(OrderGetInteger(ORDER_MAGIC))) continue;
    long ty = OrderGetInteger(ORDER_TYPE);
    int d = ty == ORDER_TYPE_BUY_LIMIT || ty == ORDER_TYPE_BUY_STOP || ty == ORDER_TYPE_BUY_STOP_LIMIT ? 1 : -1;
    if (d == dir) return true;
  }
  return false;
}
string Px(double p) { return DoubleToString(p, (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS)); }
string Levels(const SigRec &r) { return StringFormat("SL %s · TP %s", Px(r.sl), Px(r.tp)); }
string What(const SigRec &r) { return r.ts ? "Daily trend swing" : StkName(r.stk) + " " + KindName(r.kind); }

// manage our open trades with the engine: its stop moves, partials, and exits
void ManagePositions(long now) {
  for (int k = PositionsTotal() - 1; k >= 0; k--) {
    ulong t = PositionGetTicket(k); if (t == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
    long mg = PositionGetInteger(POSITION_MAGIC); if (!OurMagic(mg)) continue;
    int stk = (int)(mg - MagicBase - 1);
    int ri = RecOf(stk, PositionGetString(POSITION_COMMENT), PositionGetInteger(POSITION_IDENTIFIER));
    long openMs = ToUtcMs((datetime)PositionGetInteger(POSITION_TIME));
    if (ri < 0 || gR[ri].status == ST_PENDING || gR[ri].status == ST_EXPIRED) {
      // the engine has no open trade for it (e.g. the broker filled it a moment before the candle closed, or its history is gone):
      // keep the broker's stop and target, and close it after the same maximum time
      long maxMs = stk == 2 ? (long)TsMaxBars * 3600000 : (long)InpMaxBars * (stk == 1 ? 900000 : 3600000);
      if (now >= openMs + maxMs && trade.PositionClose(t)) Notify(StringFormat("closed %s trade after the maximum time", StkName(stk)));
      continue;
    }
    SigRec r = gR[ri];
    if (r.status == ST_CLOSED) {
      if (trade.PositionClose(t)) Notify(StringFormat("closed %s %s: %s", r.dir > 0 ? "buy" : "sell", What(r), r.ts ? (r.result == RS_TIME ? "time limit" : ResultName(r.result)) : ResultName(r.result)));
      else NotifyOnce("closefail" + (string)t, StringFormat("could not close trade %I64u (%d). Close it yourself.", t, trade.ResultRetcode()));
      continue;
    }
    // filled: the engine's stop moves (break-even / trailing, off by default) and partials (off by default)
    double cur = PositionGetDouble(POSITION_SL), tp = PositionGetDouble(POSITION_TP);
    if (!IsNA(r.stop)) { double ns = NormPx(r.stop); if (MathAbs(ns - cur) > SymbolInfoDouble(_Symbol, SYMBOL_POINT) / 2 && (r.dir > 0 ? ns > cur : ns < cur)) trade.PositionModify(t, ns, tp); }
    if (r.partDone && !GHas(GKey(r, "P"))) {
      double vol = PositionGetDouble(POSITION_VOLUME), step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
      double part = MathFloor(vol * 0.5 / step + 1e-9) * step; // partPct default 0.5
      if (part >= SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN) && trade.PositionClosePartial(t, part)) { GSet(GKey(r, "P"), 1); Notify("took partial profit on " + What(r)); }
      else GSet(GKey(r, "P"), 0);
    }
  }
}
// delete waiting orders that the site would no longer show
void ManageOrders(long now, int mainRec) {
  for (int k = OrdersTotal() - 1; k >= 0; k--) {
    ulong t = OrderGetTicket(k); if (t == 0 || OrderGetString(ORDER_SYMBOL) != _Symbol) continue;
    long mg = OrderGetInteger(ORDER_MAGIC); if (!OurMagic(mg)) continue;
    int stk = (int)(mg - MagicBase - 1), ri = RecOf(stk, OrderGetString(ORDER_COMMENT), (long)t);
    string why = "";
    if (ri < 0) why = "its signal is gone";
    else if (gR[ri].status == ST_EXPIRED) why = "the setup was cancelled before the entry";
    else if (gR[ri].status == ST_CLOSED) why = "the setup ended";
    else if (GHas(GKey(gR[ri], "X"))) why = "the entry window ended or price ran away";
    else if (now >= gR[ri].validUntil) why = "the order's time ran out";
    else if (gClash) why = "swing and intraday disagree: standing aside";
    else if (StringLen(gPlanStop) > 0) why = "plan limit: " + gPlanStop;
    else if (!StackTrades(stk)) why = "this stack is set to alerts only";
    else if (ri != mainRec) why = "a newer signal replaced it";
    if (why == "") continue;
    if (trade.OrderDelete(t)) Notify("deleted the " + (ri >= 0 ? What(gR[ri]) : StkName(stk)) + " order: " + why, why != "a newer signal replaced it");
  }
}
// the signal to trade: the first one shown for this market whose stack is set to trade
int TradeRec() { if (gClash) return -1; for (int j = 0; j < ArraySize(gV); j++) if (StackTrades(gR[gV[j].rec].stk)) return gV[j].rec; return -1; }
// enter the main signal: a limit order while it waits, at market once it is live
void NewEntries(long now, double px) {
  if (ArraySize(gV) == 0) return;
  SigRec m0 = gR[gV[0].rec];
  if (gClash) { NotifyOnce("clash" + (string)m0.bosT, "swing and intraday point opposite ways: standing aside (no new trades) until one of them ends"); return; }
  // alerts, as on the site, for the main signal when the EA does not trade it itself (alerts-only stacks)
  if (StackTrades(m0.stk) || (GHas(GKey(m0, "E")) && GGet(GKey(m0, "E")) == 1)) {}
  else if (gV[0].st == V_LIVE) NotifyOnce("live" + GKey(m0, ""), StringFormat("Enter now: %s %s at market ~%s · %s · %s", m0.dir > 0 ? "Buy" : "Sell", gName, Px(px), Levels(m0), What(m0)));
  else NotifyOnce("order" + GKey(m0, ""), StringFormat("Order: %s limit %s at %s · %s · %s", m0.dir > 0 ? "Buy" : "Sell", gName, Px(m0.entry), Levels(m0), What(m0)));
  // trades: the first signal (same order) from a stack set to trade
  int ri = TradeRec(); if (ri < 0) return;
  int st = V_ORDER; for (int j = 0; j < ArraySize(gV); j++) if (gV[j].rec == ri) st = gV[j].st;
  SigRec r = gR[ri]; string side = r.dir > 0 ? "Buy" : "Sell";
  if (GHas(GKey(r, "E"))) return;
  if (StringLen(gPlanStop) > 0) { NotifyOnce("plan" + GKey(r, ""), "not taking it: " + gPlanStop); return; }
  if (st == V_LIVE && HasOrderFor(ri)) return;                   // our limit order is waiting at the entry
  if (OurCount(ri, -1, 0) >= gMaxPer) { NotifyOnce("max" + GKey(r, ""), StringFormat("not taking %s: already %d trade(s) or order(s) on %s", What(r), gMaxPer, gName), false); return; }
  if (OurCount(ri, r.stk, 0) > 0) { NotifyOnce("stk" + GKey(r, ""), StringFormat("not taking %s: a %s trade or order is already open on %s", What(r), StkName(r.stk), gName), false); return; }
  if (NoOppositeTrades && OurCount(ri, -1, -r.dir) > 0) { NotifyOnce("opp" + GKey(r, ""), StringFormat("not taking %s: it is against a trade the EA holds on %s", What(r), gName), false); return; }
  double risk = AccountInfoDouble(ACCOUNT_BALANCE) * RiskPercent / 100;
  if (PartnerSameDir(r.dir)) {
    if (IndexPairRule == PAIR_ONE) { NotifyOnce("pair" + GKey(r, ""), "not taking " + What(r) + ": US 500 and NASDAQ 100 move almost together and the other one already has a trade this way", false); return; }
    if (IndexPairRule == PAIR_HALF) risk /= 2;
  }
  double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK), bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
  double stopsLvl = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
  double sl = NormPx(r.sl), tp = NormPx(r.tp);
  trade.SetExpertMagicNumber(MagicBase + 1 + r.stk);
  if (st == V_ORDER) {
    if (!PlaceLimitOrders) return;
    double price = NormPx(r.entry);
    if (r.dir > 0 ? price >= ask - stopsLvl : price <= bid + stopsLvl) return; // too close: it will turn live
    double lots = LotsFor(r.dir, price, sl, risk);
    if (lots <= 0) { NotifyOnce("lots" + GKey(r, ""), StringFormat("not taking it: even the smallest lot risks more than %.1f%% (stop %s away)", RiskPercent, Px(MathAbs(price - sl)))); GSet(GKey(r, "E"), 0); return; }
    ENUM_ORDER_TYPE_TIME tt = ORDER_TIME_GTC; datetime exp = 0;
    if ((SymbolInfoInteger(_Symbol, SYMBOL_EXPIRATION_MODE) & SYMBOL_EXPIRATION_SPECIFIED) != 0) { tt = ORDER_TIME_SPECIFIED; exp = ToServer(r.validUntil); }
    bool ok = r.dir > 0 ? trade.BuyLimit(lots, price, _Symbol, sl, tp, tt, exp, Comm(r)) : trade.SellLimit(lots, price, _Symbol, sl, tp, tt, exp, Comm(r));
    if (ok && trade.ResultOrder() > 0) {
      GSet(GKey(r, "E"), 1); GSet(GKey(r, "O"), (double)trade.ResultOrder());
      Notify(StringFormat("placed %s limit %.2f lots at %s · %s · until %s (your time) · %s", side, lots, Px(price), Levels(r), DHM(r.validUntil, PlanUtcOffset), What(r)));
    } else NotifyOnce("err" + GKey(r, "") + (string)trade.ResultRetcode(), StringFormat("limit order refused: %s (%d)", trade.ResultRetcodeDescription(), trade.ResultRetcode()));
    return;
  }
  // live: enter at market
  double at = r.dir > 0 ? ask : bid;
  if (r.dir > 0 ? (sl >= bid - stopsLvl || tp <= ask + stopsLvl) : (sl <= ask + stopsLvl || tp >= bid - stopsLvl)) return;
  double lots = LotsFor(r.dir, at, sl, risk);
  if (lots <= 0) { NotifyOnce("lots" + GKey(r, ""), StringFormat("not taking it: even the smallest lot risks more than %.1f%% (stop %s away)", RiskPercent, Px(MathAbs(at - sl)))); GSet(GKey(r, "E"), 0); return; }
  double fm = 0;
  if (OrderCalcMargin(r.dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, _Symbol, lots, at, fm) && fm > AccountInfoDouble(ACCOUNT_MARGIN_FREE)) { NotifyOnce("margin" + GKey(r, ""), "not taking it: not enough free margin"); return; }
  bool ok = r.dir > 0 ? trade.Buy(lots, _Symbol, 0, sl, tp, Comm(r)) : trade.Sell(lots, _Symbol, 0, sl, tp, Comm(r));
  if (ok && (trade.ResultRetcode() == TRADE_RETCODE_DONE || trade.ResultRetcode() == TRADE_RETCODE_PLACED)) {
    GSet(GKey(r, "E"), 1); GSet(GKey(r, "O"), (double)trade.ResultOrder());
    Notify(StringFormat("%s %.2f lots at market %s · %s · %s", side == "Buy" ? "bought" : "sold", lots, Px(trade.ResultPrice() > 0 ? trade.ResultPrice() : at), Levels(r), What(r)));
  } else NotifyOnce("err" + GKey(r, "") + (string)trade.ResultRetcode(), StringFormat("market order refused: %s (%d)", trade.ResultRetcodeDescription(), trade.ResultRetcode()));
}

//+------------------------------------------------------------------+
//| panel                                                             |
//+------------------------------------------------------------------+
string TrendWord(int d) { return d > 0 ? "up" : d < 0 ? "down" : "not clear"; }
string StackLine(int stk, long now) {
  if (!StackOn(stk)) return StkName(stk) + ": off";
  string mode = StackTrades(stk) ? "" : " (alerts only)";
  string head = stk == 0 ? StringFormat("Swing%s: Daily %s, 4H %s", mode, TrendWord(gStkDir[0]), gStkPhase[0] == 1 ? "with it" : gStkPhase[0] == -1 ? "in its counter" : "-")
              : stk == 1 ? StringFormat("Intraday%s: 4H %s, 1H %s", mode, TrendWord(gStkDir[1]), gStkPhase[1] == 1 ? "with it" : gStkPhase[1] == -1 ? "in its counter" : "-")
              : "Daily trend swing" + mode;
  int k = ActiveOf(stk, now); if (k < 0) return head + " · no signal";
  SigRec r = gR[k];
  return head + StringFormat(" · %s %s at %s, %s · %s%s", r.dir > 0 ? "buy" : "sell", r.ts ? "trend swing" : KindName(r.kind), Px(r.entry), Levels(r),
    r.status == ST_PENDING ? "limit order waiting" : "running in the strategy", OurCount(-1, stk, 0) > 0 ? " · the EA has a trade or order" : "");
}
void Panel(long now) {
  if (!ShowPanel) return;
  string s = StringFormat("SMC Signals · %s · broker clock %s · %s\n", gName, ClockText(), TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED) ? "auto trading on" : "AUTO TRADING OFF (press Algo Trading)");
  if (StringLen(gDataNote) > 0) s += gDataNote + "\n";
  for (int stk = 0; stk < 3; stk++) s += StackLine(stk, now) + "\n";
  string now1 = "Nothing to do now";
  if (gClash) now1 = "Stand aside: swing and intraday point opposite ways";
  else if (ArraySize(gV) > 0) { SigRec r = gR[gV[0].rec]; now1 = StringFormat("%s: %s %s · %s · don't enter past %s", gV[0].st == V_LIVE ? "Enter now" : "Order waiting", r.dir > 0 ? "buy" : "sell", gV[0].st == V_LIVE ? "at market" : "limit " + Px(r.entry), Levels(r), Px(RunLevel(r))); }
  s += now1 + "\n" + PlanText + "\n";
  if (StringLen(gPlanStop) > 0) s += "PLAN LIMIT: " + gPlanStop + "\n";
  if (StringLen(gLastAction) > 0) s += "Last: " + gLastAction + "\n";
  Comment(s);
}

//+------------------------------------------------------------------+
//| events                                                            |
//+------------------------------------------------------------------+
void Process(bool force) {
  datetime m15 = iTime(_Symbol, PERIOD_M15, 1);
  bool newBar = m15 != 0 && m15 != gLastM15;
  if (!force && !newBar && TimeTradeServer() == gLastProc) return;
  gLastProc = TimeTradeServer();
  long now = NowUtcMs();
  if (newBar || !gReady) { if (RunEngines()) { gReady = true; gLastM15 = m15; } }
  if (!gReady) { Panel(now); return; }
  double px = SymbolInfoDouble(_Symbol, SYMBOL_BID);
  BuildView(now, px);
  CheckPlan(now);
  ManagePositions(now);
  ManageOrders(now, TradeRec());
  if (StringLen(gPlanStop) > 0) NotifyOnce("planstop" + gPlanStop, "plan limit reached: " + gPlanStop + ". No new trades.");
  NewEntries(now, px);
  Panel(now);
}
int OnInit() {
  DetectClock();
  gName = NameOf(_Symbol);
  gSpread = EngineSpread >= 0 ? EngineSpread : (MarketKind(_Symbol) == 1 ? 0.30 : MarketKind(_Symbol) == 2 ? 0.5 : MarketKind(_Symbol) == 3 ? 1.5 : 0);
  if (EngineSpread < 0 && MarketKind(_Symbol) == 0) Print("SMC: ", _Symbol, " is not gold, US 500 or NASDAQ 100: engine spread 0. Set 'Typical spread' for this market.");
  gNetting = AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING;
  gMaxPer = gNetting ? 1 : MathMax(1, MaxPerMarket);
  if (gNetting && MaxPerMarket > 1) Print("SMC: this is a netting account: one trade per market.");
  trade.SetTypeFillingBySymbol(_Symbol);
  trade.SetDeviationInPoints(50);
  trade.LogLevel(LOG_LEVEL_ERRORS);
  CleanMemory();
  gStkDir[0] = 0; gStkDir[1] = 0; gStkPhase[0] = 0; gStkPhase[1] = 0;
  Print("SMC: ", gName, " (", _Symbol, ") · broker clock ", ClockText(), " · engine spread ", DoubleToString(gSpread, 2), " · risk ", DoubleToString(RiskPercent, 2), "%");
  if (!MQLInfoInteger(MQL_TESTER) && PushAlerts && !TerminalInfoInteger(TERMINAL_NOTIFICATIONS_ENABLED))
    Print("SMC: push alerts are off in MetaTrader 5. Tools > Options > Notifications: enable them and enter your MetaQuotes ID (from the MT5 app on your phone).");
  EventSetTimer(1);
  Process(true);
  return INIT_SUCCEEDED;
}
void OnDeinit(const int reason) { EventKillTimer(); Comment(""); }
void OnTick() { Process(false); }
void OnTimer() { Process(false); }
// stop loss / take profit hits at the broker
void OnTradeTransaction(const MqlTradeTransaction &tr, const MqlTradeRequest &req, const MqlTradeResult &res) {
  if (tr.type != TRADE_TRANSACTION_DEAL_ADD || tr.symbol != _Symbol) return;
  if (!HistoryDealSelect(tr.deal)) return;
  if (!OurMagic(HistoryDealGetInteger(tr.deal, DEAL_MAGIC))) return;
  long en = HistoryDealGetInteger(tr.deal, DEAL_ENTRY);
  if (en != DEAL_ENTRY_OUT && en != DEAL_ENTRY_OUT_BY) {
    if (en != DEAL_ENTRY_IN) return;
    ulong ord = (ulong)HistoryDealGetInteger(tr.deal, DEAL_ORDER);
    if (!HistoryOrderSelect(ord)) return;
    long ty = HistoryOrderGetInteger(ord, ORDER_TYPE);
    if (ty == ORDER_TYPE_BUY_LIMIT || ty == ORDER_TYPE_SELL_LIMIT) Notify(StringFormat("%s limit order filled at %s", ty == ORDER_TYPE_BUY_LIMIT ? "buy" : "sell", Px(HistoryDealGetDouble(tr.deal, DEAL_PRICE))));
    return;
  }
  long why = HistoryDealGetInteger(tr.deal, DEAL_REASON);
  double pnl = HistoryDealGetDouble(tr.deal, DEAL_PROFIT) + HistoryDealGetDouble(tr.deal, DEAL_SWAP) + HistoryDealGetDouble(tr.deal, DEAL_COMMISSION);
  string w = why == DEAL_REASON_SL ? "stop loss hit" : why == DEAL_REASON_TP ? "take profit hit" : why == DEAL_REASON_SO ? "stop out" : "";
  if (w != "") Notify(StringFormat("%s at %s · %+.2f %s", w, Px(HistoryDealGetDouble(tr.deal, DEAL_PRICE)), pnl, AccountInfoString(ACCOUNT_CURRENCY)));
}
//+------------------------------------------------------------------+
