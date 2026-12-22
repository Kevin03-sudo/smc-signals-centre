//+------------------------------------------------------------------+
//| SMC_Signals_EA.mq5                                                |
//| The SMC Signals Centre site, automated in MetaTrader 5.           |
//|  - your strategy on two stacks: swing (Daily / 4H / 1H) and       |
//|    intraday (4H / 1H / 15M), the same rules on both               |
//|  - the Daily trend swing                                          |
//|  - three separate rules chosen by long price tests: index dip,    |
//|    index momentum and gold trend (SMC_Edge.mqh). These are what   |
//|    the EA trades by default; your strategy is on alerts only.     |
//| The engine (SMC_Core.mqh) is checked against the site's code      |
//| signal by signal: research/mt5_check. What the EA does with each  |
//| signal follows the site: waiting order, enter now, expired,       |
//| stand aside when swing and intraday disagree, 1% lots, plan       |
//| limits. Install: mt5/README.md.                                   |
//+------------------------------------------------------------------+
#property copyright   "SMC Signals Centre"
#property version     "3.00"
#property description "Trades your SMC strategy as improved by tests on 2003-2026 prices, plus index momentum, and shows and alerts its original signals."
#property description "Attach one copy to one chart of each market (gold, US 500, NASDAQ 100, US 30, Germany 40). Start on a demo account."

#include <Trade/Trade.mqh>
#include "SMC_Core.mqh"
#include "SMC_Patterns.mqh"
#include "SMC_Edge.mqh"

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
enum ENUM_MARKET { MARKET_AUTO = 0,       // Find it from the symbol's name
                   MARKET_GOLD = 1,       // Gold
                   MARKET_US500 = 2,      // US 500
                   MARKET_NAS100 = 3,     // NASDAQ 100
                   MARKET_US30 = 4,       // US 30
                   MARKET_GER40 = 5 };    // Germany 40

input group "Your SMC strategy, as improved by long price tests"
input ENUM_STACK_MODE SweepMode = STACK_TRADE;      // Liquidity sweep (US 500, NASDAQ 100, US 30): buy when the previous day's low is swept
input ENUM_STACK_MODE SmcTrendMode = STACK_TRADE;   // SMC trend buy (gold): your swing and intraday buys, in an uptrend, trailing stop
input double SweepRisk = 0.5;           // Liquidity sweep: risk per trade, % of balance (all three indices together: three times this)
input double SmcTrendRisk = 1.0;        // SMC trend buy: risk per trade, % of balance
input double SweepMaxSpread = 4.0;      // Liquidity sweep: widest spread to enter, in 1/100 of a percent of price

input group "Extra rules, not SMC"
input ENUM_STACK_MODE DipMode = STACK_OFF;          // Index dip (US 500, NASDAQ 100, US 30): buy weak closes, hold for days
input ENUM_STACK_MODE MomMode = STACK_TRADE;        // Index momentum (US 500, NASDAQ 100, Germany 40): intraday breakouts, flat by the close
input ENUM_STACK_MODE GoldTrendMode = STACK_OFF;    // Gold trend: buy 20-day highs in an uptrend, trailing stop
input double DipRisk = 0.35;            // Index dip: risk per trade, % of balance (all three indices together: three times this)
input double MomRisk = 0.5;             // Index momentum on US 500 and NASDAQ 100: risk per trade, % of balance (both together: twice this)
input double GerRisk = 0.25;            // Index momentum on Germany 40: risk per trade, % of balance (a thinner edge)
input double GoldTrendRisk = 1.0;       // Gold trend: risk per trade, % of balance
input double MinLotMaxRisk = 1.0;       // When the smallest lot risks more than that, still take it up to this % of balance (0: never)
input double DipMaxSpread = 4.0;        // Index dip: widest spread to enter, in 1/100 of a percent of price
input double MomMaxSpread = 1.5;        // Index momentum: widest spread to enter, in 1/100 of a percent of price
input double GoldMaxSpread = 5.0;       // Gold (SMC trend buy and gold trend): widest spread to enter, in 1/100 of a percent of price

input group "Your strategy with its original stops and targets (long tests lost money: see README)"
input ENUM_STACK_MODE SwingMode = STACK_ALERT;      // Swing: Daily direction, 4H counters, 1H entries
input ENUM_STACK_MODE IntradayMode = STACK_ALERT;   // Intraday: 4H direction, 1H counters, 15M entries
input ENUM_STACK_MODE TrendSwingMode = STACK_ALERT; // Daily trend swing
input bool   PlaceLimitOrders = true;   // Place limit orders for waiting orders (false: enter only at "enter now")
input int    MaxPerMarket = 3;          // Most trades and orders at once on this market (each stack: one at a time)
input bool   NoOppositeTrades = true;   // Never open against a trade the EA already holds on this market
input ENUM_PAIR_RULE IndexPairRule = PAIR_ONE; // US 500 and NASDAQ 100 in the same direction
input ENUM_MARKET ThisMarket = MARKET_AUTO; // Which market this chart is
input string IndexSymbols = "";         // Your broker's US 500 and NASDAQ 100 symbols, comma separated (empty: found by name)
input long   MagicBase = 730000;        // Magic numbers: this +1 swing, +2 intraday, +3 Daily trend swing, +11 index dip, +12 index momentum, +13 gold trend, +14 liquidity sweep, +15 SMC trend buy

input group "Risk and your plan's limits"
input double RiskPercent = 1.0;         // Your strategy: risk per trade, % of balance
input int    MaxTradesDay = 5;          // Most trades a day
input int    MaxLossesInRow = 3;        // Stop for the day after this many losses in a row
input double MaxDayLossPct = 3.0;       // Stop for the day at this loss, % of balance
input double MaxWeekLossPct = 5.0;      // Stop for the week at this loss, % of balance
input double MaxDrawdownPct = 20.0;     // Stop opening trades when the EA is this % below its best (0: never)
input datetime DrawdownFrom = 0;        // Count that drawdown only from this date (move it forward to start again)
input int    PlanUtcOffset = 2;         // Your clock for "today" and "this week" (South Africa = 2)

input group "Broker clock"
input ENUM_GMT_MODE GmtMode = GMT_AUTO; // Broker server time
input int    FixedGmtOffset = 0;        // Offset in hours, for "Fixed offset"

input group "Price history"
input int    BarsEntry = 2600;          // Candles for each stack (the site loads 2600)
input int    TrendDays = 300;           // Days for the Daily trend swing (the site loads 300)
input double EngineSpread = -1;         // Typical spread in price points (-1: as the site: gold 0.30, US 500 0.5, NASDAQ 1.5)

input group "Numbers of the tested rules (leave them unless you test again)"
input double SweepSellAbove = 0.60;     // Liquidity sweep: sell when a session closes above this part of its range
input int    SweepMaxSessions = 10;     // Liquidity sweep: sell after this many sessions
input double SweepStopAtr = 2.0;        // Liquidity sweep: stop, in daily ATR
input double SmcTrailAtr = 2.0;         // SMC trend buy: trailing stop, in daily ATR
input double DipBuyBelow = 0.20;        // Index dip: buy when the session closes in this lowest part of its range
input double DipSellAbove = 0.60;       // Index dip: sell when a session closes above this part of its range
input int    DipMaxSessions = 10;       // Index dip: sell after this many sessions
input double DipStopAtr = 2.0;          // Index dip: stop, in daily ATR
input int    MomDays = 30;              // Index momentum: sessions in the average move
input double MomBand = 1.5;             // Index momentum: band, times the average move at that time of day
input double MomStopAtr = 0.5;          // Index momentum: stop, in daily ATR
input int    GoldHighDays = 20;         // Gold trend: buy a daily close above the high of this many days
input int    GoldAvgDays = 200;         // Gold (both rules): only above the average close of this many days
input double GoldStopAtr = 3.0;         // Gold trend: trailing stop, in daily ATR

input group "Alerts"
input bool   PushAlerts = true;         // Push to the MetaTrader 5 app on your phone
input bool   PopupAlerts = false;       // Pop-up and sound in MetaTrader 5
input bool   Journal = true;            // Write every order, fill and exit to MQL5/Files/SMC_journal_<symbol>.csv (for analysing real results)
input bool   ShowPanel = true;          // Show the panel: price action, today, zones, signals

input group "Chart and price action (as the site's Analysis page)"
input bool   ChartColors = true;        // Black chart, green candles going up, red candles going down
input bool   ShowZones = true;          // Draw the nearest buy and sell zones on the chart
input int    ZonesOnChart = 8;          // Most zones drawn on the chart, newest first (only live zones on screen; overlapping ones left off)
input bool   ShowLevels = true;         // Draw the Daily swing high and low, the strategy's value level, and the signal's levels
input bool   ShowStructure = true;      // Draw the open timeframe's swing points (HH, HL, LH, LL), breaks of structure and sweeps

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
input bool   NasdaqSettings = true;     // NASDAQ 100 swing stack: use the settings tested for NASDAQ (research round 6); replaces the choices above there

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
bool UsDst(datetime utc) { return EdgeUsDst((long)utc); } // New York summer time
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
bool HasAny(string u, string list) { string w[]; int n = StringSplit(list, ',', w); for (int k = 0; k < n; k++) if (StringFind(u, w[k]) >= 0) return true; return false; }
int MarketKind(string sym) { // 1 gold, 2 US 500, 3 NASDAQ 100, 4 US 30, 5 Germany 40, 0 other
  if (sym == _Symbol && ThisMarket != MARKET_AUTO) return (int)ThisMarket;
  string u = UpperOf(sym);
  // Deriv's synthetic indices (Volatility 100, Boom 500, Crash 500, Jump 100, Step 500...) and FTSE 100 are not these markets
  if (HasAny(u, "VOLATILITY,BOOM,CRASH,JUMP,STEP,RANGE,DRIFT,FTSE,UK")) return 0;
  if (HasAny(u, "XAU,GOLD")) return 1;
  if (HasAny(u, "SPX,SPC") || (StringFind(u, "500") >= 0 && HasAny(u, "US,SP,S&P"))) return 2;
  if (HasAny(u, "NAS,NDX,USTEC,TECH") || (StringFind(u, "100") >= 0 && HasAny(u, "US,NQ"))) return 3;
  if (StringFind(u, "DJI") >= 0 || (StringFind(u, "30") >= 0 && StringFind(u, "300") < 0 && HasAny(u, "US,DJ,WS,WALL,DOW"))) return 4;
  if (HasAny(u, "MDAX,SDAX,TECDAX")) return 0;
  if (HasAny(u, "DAX,GERMANY,GER40,GER30,DE40,DE30")) return 5;
  return 0;
}
string NameOf(string sym) { int k = MarketKind(sym); return k == 1 ? "Gold" : k == 2 ? "US 500" : k == 3 ? "NASDAQ 100" : k == 4 ? "US 30" : k == 5 ? "Germany 40" : sym; }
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
// stacks 0 to 2 are your strategy; 10 to 14 are the rules in SMC_Edge.mqh (index dip, index momentum, gold trend, liquidity sweep, SMC trend buy)
string StkCode(int stk) { return stk == 0 ? "S" : stk == 1 ? "I" : stk == 2 ? "D" : stk == 10 ? "P" : stk == 11 ? "M" : stk == 12 ? "G" : stk == 13 ? "L" : "T"; }
string StkName(int stk) { return stk == 0 ? "Swing" : stk == 1 ? "Intraday" : stk == 2 ? "Daily trend swing" : stk == 10 ? "Index dip" : stk == 11 ? "Index momentum" : stk == 12 ? "Gold trend" : stk == 13 ? "Liquidity sweep" : "SMC trend buy"; }
string GKey(const SigRec &r, string what) { return StringFormat("SMC.%s.%s.%I64d.%s", _Symbol, StkCode(r.stk), r.bosT / 1000, what); }
bool   GHas(string k) { return GlobalVariableCheck(k); }
double GGet(string k) { return GlobalVariableGet(k); }
void   GSet(string k, double v) { GlobalVariableSet(k, v); }
void CleanMemory() { // forget signals older than 30 days
  datetime old = TimeCurrent() - 30 * 86400;
  for (int k = GlobalVariablesTotal() - 1; k >= 0; k--) {
    string n = GlobalVariableName(k);
    if ((StringFind(n, "SMC." + _Symbol + ".") == 0 || StringFind(n, "SMC.m.") == 0) && GlobalVariableTime(n) < old) GlobalVariableDel(n);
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
//| price action: the site's Analysis page, from the swing run        |
//| (Daily / 4H structure, Daily, 4H and 1H zones, closed 1H candles) |
//+------------------------------------------------------------------+
Bar   gPaH1[];
Bar   gPaH4[];
Bar   gPaDl[];
Struc gPaS4[];
Struc gPaSD[];
POI   gPaZ[];                 // zones in the site's order: Daily, then 4H, then 1H
int   gPaDir = 0, gPaPhase = 0;
double gPaLastMedLow = NA, gPaMedHigh = NA, gPaMedValue = NA;
bool  gPaMedOn = false, gPaMedReached = false, gPaReady = false;
void AddZone(const POI &p) { int n = ArraySize(gPaZ); ArrayResize(gPaZ, n + 1, 1024); gPaZ[n] = p; }
void SnapshotPA(const Bar &h1[], int n1) {
  ArrayResize(gPaH1, n1); for (int k = 0; k < n1; k++) gPaH1[k] = h1[k];
  int n4 = ArraySize(gM), nd = ArraySize(gT);
  ArrayResize(gPaH4, n4); ArrayResize(gPaS4, n4); for (int k = 0; k < n4; k++) { gPaH4[k] = gM[k]; gPaS4[k] = gS4[k]; }
  ArrayResize(gPaDl, nd); ArrayResize(gPaSD, nd); for (int k = 0; k < nd; k++) { gPaDl[k] = gT[k]; gPaSD[k] = gSD[k]; }
  int np = ArraySize(gPOI); ArrayResize(gPaZ, 0, np);
  for (int k = gN1 + gN4; k < np; k++) AddZone(gPOI[k]);
  for (int k = gN1; k < gN1 + gN4; k++) AddZone(gPOI[k]);
  for (int k = 0; k < gN1; k++) AddZone(gPOI[k]);
  gPaDir = gCtxDir; gPaPhase = gCtxPhase; gPaLastMedLow = gCtxLastMedLow;
  gPaMedOn = gCtxMedOn; gPaMedReached = gCtxMedReached; gPaMedHigh = gCtxMedHigh; gPaMedValue = gCtxMedValue;
  // chart patterns on 1H and 4H, as the site's pattern watch
  ArrayResize(gPat, 0);
  PatternsRun(h1, n1, 3600000, 60);
  PatternsRun(gPaH4, n4, 4 * 3600000, 240);
  gPaReady = true;
}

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
// the rules in SMC_Edge.mqh, by number
#define ED_DIP 0
#define ED_MOM 1
#define ED_GOLD 2
#define ED_SWP 3
#define ED_SMC 4
#define ED_N 5
bool EdgeHere(int m) { int k = MarketKind(_Symbol); return m == ED_GOLD || m == ED_SMC ? k == 1 : k == 2 || k == 3 || k == (m == ED_MOM ? 5 : 4); }
ENUM_STACK_MODE EdgeMode(int m) { return m == ED_DIP ? DipMode : m == ED_MOM ? MomMode : m == ED_GOLD ? GoldTrendMode : m == ED_SWP ? SweepMode : SmcTrendMode; }
bool EdgeOn(int m) { return EdgeHere(m) && EdgeMode(m) != STACK_OFF; }
bool RunEngines() {
  gDataNote = "";
  Bar h1[]; int n1 = LoadBars(PERIOD_H1, BarsEntry, h1);
  if (n1 < 300) { gDataNote = StringFormat("Waiting for 1H history (%d candles)", n1); return false; }
  TGKOpt o;
  // the swing run also feeds the price-action view (the site always reads it), so it runs even when the swing stack is off
  BaseOpt(o); if (NasdaqSettings && MarketKind(_Symbol) == 3) NasdaqPreset(o);
  RunTGK(h1, n1, o); SnapshotPA(h1, n1);
  if (SwingMode != STACK_OFF || EdgeOn(ED_SMC)) StoreTGK(0); else ClearStack(0);
  if (IntradayMode != STACK_OFF || EdgeOn(ED_SMC)) {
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
// your strategy was made for gold, US 500 and NASDAQ 100: it stays off on the two markets added for the tested rules
bool StackMarket() { int k = MarketKind(_Symbol); return k != 4 && k != 5; }
bool StackOn(int stk) { if (!StackMarket()) return false; return stk == 0 ? SwingMode != STACK_OFF : stk == 1 ? IntradayMode != STACK_OFF : TrendSwingMode != STACK_OFF; }
bool StackTrades(int stk) { if (!StackMarket()) return false; return stk == 0 ? SwingMode == STACK_TRADE : stk == 1 ? IntradayMode == STACK_TRADE : TrendSwingMode == STACK_TRADE; }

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
bool TgkMagic(long mg) { return mg == MagicBase + 1 || mg == MagicBase + 2 || mg == MagicBase + 3; }                 // your strategy
bool EdgeMagic(long mg) { return mg >= MagicBase + 11 && mg <= MagicBase + 15; }              // the tested rules
bool OurMagic(long mg) { return TgkMagic(mg) || EdgeMagic(mg); }
string OwnKey(long pid) { return "SMC.m." + IntegerToString(pid); }
// a trade closed by hand, or by the EA after a restart, has a closing deal without the EA's number: find it by its position
bool OurDeal(ulong deal, const long &ids[], int n) {
  if (OurMagic(HistoryDealGetInteger(deal, DEAL_MAGIC))) return true;
  long pid = HistoryDealGetInteger(deal, DEAL_POSITION_ID); if (pid == 0 || HistoryDealGetInteger(deal, DEAL_ENTRY) == DEAL_ENTRY_IN) return false;
  for (int k = n - 1; k >= 0; k--) if (ids[k] == pid) return true;
  return GHas(OwnKey(pid));
}
long PlanDay(long utcSec) { return (utcSec + PlanUtcOffset * 3600) / 86400; }
long PlanWeek(long utcSec) { return (PlanDay(utcSec) + 3) / 7; } // weeks start on Monday
string PlanText = "";
string gPlanKey = "";     // which limit, for one alert per limit and day
bool   gPlanDirty = true;  // recount at once (a new deal)
double OpenPnl() { // profit or loss of the EA's open trades, on all markets
  double v = 0;
  for (int k = PositionsTotal() - 1; k >= 0; k--) { ulong t = PositionGetTicket(k); if (t == 0 || !OurMagic(PositionGetInteger(POSITION_MAGIC))) continue; v += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP); }
  return v;
}
// how far the EA is below its best, from the results of its own trades (so deposits and withdrawals don't count)
double gDdCum = 0, gDdPeak = 0;
bool   gDdDirty = true;   // set again by every new deal on the account
double DrawdownPct(double open) {
  if (gDdDirty) {
    gDdDirty = false; gDdCum = 0; gDdPeak = 0;
    HistorySelect(DrawdownFrom, TimeTradeServer() + 86400);
    int n = HistoryDealsTotal(), np = 0; long ids[];
    for (int k = 0; k < n; k++) {
      ulong t = HistoryDealGetTicket(k); if (t == 0 || !OurDeal(t, ids, np)) continue;
      if (HistoryDealGetInteger(t, DEAL_ENTRY) == DEAL_ENTRY_IN) { np++; ArrayResize(ids, np, 1024); ids[np - 1] = HistoryDealGetInteger(t, DEAL_POSITION_ID); }
      gDdCum += HistoryDealGetDouble(t, DEAL_PROFIT) + HistoryDealGetDouble(t, DEAL_SWAP) + HistoryDealGetDouble(t, DEAL_COMMISSION) + HistoryDealGetDouble(t, DEAL_FEE);
      gDdPeak = MathMax(gDdPeak, gDdCum);
    }
  }
  double best = AccountInfoDouble(ACCOUNT_BALANCE) + gDdPeak - gDdCum, down = gDdPeak - gDdCum - MathMin(0, open);
  return best > 0 ? MathMax(0, down / best * 100) : 0;
}
void CheckPlan(long nowMs) {
  long nowS = nowMs / 1000, today = PlanDay(nowS), wk = PlanWeek(nowS);
  HistorySelect(TimeTradeServer() - 15 * 86400, TimeTradeServer() + 86400);
  int nd = HistoryDealsTotal();
  long ids[]; double net[]; long closeT[]; int np = 0; int opened = 0;
  for (int k = 0; k < nd; k++) {
    ulong tk = HistoryDealGetTicket(k); if (tk == 0) continue;
    if (!OurDeal(tk, ids, np)) continue;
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
  double bal = AccountInfoDouble(ACCOUNT_BALANCE), open = OpenPnl(), openLoss = MathMin(0, open);
  double dd = DrawdownPct(open);
  gPlanStop = ""; gPlanKey = "";
  if (opened >= MaxTradesDay) gPlanStop = StringFormat("%d trades today (limit %d)", opened, MaxTradesDay);
  else if (lossRow >= MaxLossesInRow) gPlanStop = StringFormat("%d losses in a row today: stopped for the day", lossRow);
  else if (dayPnl + openLoss <= -bal * MaxDayLossPct / 100) gPlanStop = StringFormat("daily loss limit reached (%.2f with open trades)", dayPnl + openLoss);
  else if (weekPnl + openLoss <= -bal * MaxWeekLossPct / 100) gPlanStop = StringFormat("weekly loss limit reached (%.2f with open trades): no trading until Monday", weekPnl + openLoss);
  if (gPlanStop != "") gPlanKey = StringFormat("%s%I64d", StringSubstr(gPlanStop, 0, 5) == "weekl" ? "w" : StringSubstr(gPlanStop, 0, 5) == "daily" ? "d" : "n", today);
  if (MaxDrawdownPct > 0 && dd >= MaxDrawdownPct) gPlanStop = StringFormat("the EA is %.1f%% below its best (limit %.0f%%). Its rules may have stopped working: check the results before you restart it", dd, MaxDrawdownPct);
  if (MaxDrawdownPct > 0 && dd >= MaxDrawdownPct) gPlanKey = StringFormat("x%I64d", today);
  string cur = AccountInfoString(ACCOUNT_CURRENCY);
  PlanText = StringFormat("Today: %d of %d trades, %d of %d losses in a row, %+.2f %s (stop at -%.2f). Week: %+.2f %s (stop at -%.2f). Open trades: %+.2f. Below its best: %.1f%% (stop at %.0f%%)",
    opened, MaxTradesDay, lossRow, MaxLossesInRow, dayPnl, cur, bal * MaxDayLossPct / 100, weekPnl, cur, bal * MaxWeekLossPct / 100, open, dd, MaxDrawdownPct);
}

//+------------------------------------------------------------------+
//| orders and positions                                              |
//+------------------------------------------------------------------+
double NormPx(double p) {
  double tick = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE); int dg = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
  if (tick > 0) p = MathRound(p / tick) * tick;
  return NormalizeDouble(p, dg);
}
// what one lot loses from entry to stop, in account money
double LossPerLot(int dir, double entry, double sl) {
  double loss = 0;
  if (!OrderCalcProfit(dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, _Symbol, 1.0, entry, sl, loss)) {
    double tv = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE), ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
    if (tv <= 0 || ts <= 0) return 0; loss = -MathAbs(entry - sl) / ts * tv;
  }
  return MathAbs(loss);
}
// lots for a risk in money: floor to the volume step; 0 if even the smallest lot risks more
double LotsFor(int dir, double entry, double sl, double riskMoney) {
  double loss = LossPerLot(dir, entry, sl); if (!(loss > 0)) return 0;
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
    ulong t = PositionGetTicket(k); if (t == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol || !TgkMagic(PositionGetInteger(POSITION_MAGIC))) continue;
    int stk = (int)(PositionGetInteger(POSITION_MAGIC) - MagicBase - 1), d = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1;
    if ((onlyStk >= 0 && stk != onlyStk) || (onlyDir != 0 && d != onlyDir)) continue;
    if (skipRec >= 0 && RecOf(stk, PositionGetString(POSITION_COMMENT), PositionGetInteger(POSITION_IDENTIFIER)) == skipRec) continue; n++;
  }
  for (int k = OrdersTotal() - 1; k >= 0; k--) {
    ulong t = OrderGetTicket(k); if (t == 0 || OrderGetString(ORDER_SYMBOL) != _Symbol || !TgkMagic(OrderGetInteger(ORDER_MAGIC))) continue;
    int stk = (int)(OrderGetInteger(ORDER_MAGIC) - MagicBase - 1); long ty = OrderGetInteger(ORDER_TYPE);
    int d = ty == ORDER_TYPE_BUY_LIMIT || ty == ORDER_TYPE_BUY_STOP || ty == ORDER_TYPE_BUY_STOP_LIMIT ? 1 : -1;
    if ((onlyStk >= 0 && stk != onlyStk) || (onlyDir != 0 && d != onlyDir)) continue;
    if (skipRec >= 0 && RecOf(stk, OrderGetString(ORDER_COMMENT), (long)t) == skipRec) continue; n++;
  }
  return n;
}
bool HasOrderFor(int rec) {
  for (int k = OrdersTotal() - 1; k >= 0; k--) {
    ulong t = OrderGetTicket(k); if (t == 0 || OrderGetString(ORDER_SYMBOL) != _Symbol || !TgkMagic(OrderGetInteger(ORDER_MAGIC))) continue;
    int stk = (int)(OrderGetInteger(ORDER_MAGIC) - MagicBase - 1);
    if (RecOf(stk, OrderGetString(ORDER_COMMENT), (long)t) == rec) return true;
  }
  return false;
}
bool MarketTaken() { // any trade on this market, for netting accounts
  for (int k = PositionsTotal() - 1; k >= 0; k--) { ulong t = PositionGetTicket(k); if (t > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol) return true; }
  return false;
}
// the other index (US 500 / NASDAQ 100) already has a trade or order in this direction?
bool PartnerSameDir(int dir) {
  if (!IsIndexSym(_Symbol)) return false;
  for (int k = PositionsTotal() - 1; k >= 0; k--) {
    ulong t = PositionGetTicket(k); if (t == 0) continue; string s = PositionGetString(POSITION_SYMBOL);
    if (s == _Symbol || !IsIndexSym(s) || !TgkMagic(PositionGetInteger(POSITION_MAGIC))) continue;
    if ((PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1) == dir) return true;
  }
  for (int k = OrdersTotal() - 1; k >= 0; k--) {
    ulong t = OrderGetTicket(k); if (t == 0) continue; string s = OrderGetString(ORDER_SYMBOL);
    if (s == _Symbol || !IsIndexSym(s) || !TgkMagic(OrderGetInteger(ORDER_MAGIC))) continue;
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
    long mg = PositionGetInteger(POSITION_MAGIC); if (!TgkMagic(mg)) continue;
    int stk = (int)(mg - MagicBase - 1);
    trade.SetExpertMagicNumber(mg);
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
//+------------------------------------------------------------------+
//| trade journal: one line per order, fill and exit, with what was true at the time, so real results can be analysed |
//+------------------------------------------------------------------+
string JFile() { return "SMC_journal_" + _Symbol + ".csv"; }
string JKey(ulong id, string f) { return "SMC.j." + IntegerToString((long)id) + "." + f; }
string JPx(double v) { return IsNA(v) ? "" : StringFormat("%.*f", (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS), v); }
void JLine(string ev, ulong id, double price, double lots, string rText, string money, string note) {
  if (!Journal) return;
  int h = FileOpen(JFile(), FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_SHARE_READ, ',');
  if (h == INVALID_HANDLE) return;
  if (FileSize(h) == 0) FileWrite(h, "server_time", "utc_hour", "symbol", "event", "ticket", "stack", "kind", "side", "planned_entry", "stop", "target",
                                  "price", "slippage", "lots", "spread", "daily_dir", "phase", "result_R", "profit", "note");
  FileSeek(h, 0, SEEK_END);
  int stk = (int)GGet(JKey(id, "stk")), dir = (int)GGet(JKey(id, "dir"));
  string kind = stk >= 10 ? "tested rule" : GGet(JKey(id, "ts")) == 1 ? "trend swing" : KindName((int)GGet(JKey(id, "kind")));
  double plan = GGet(JKey(id, "plan")), slip = price > 0 && plan > 0 ? dir * (price - plan) : 0;
  datetime now = TimeCurrent();
  FileWrite(h, TimeToString(now, TIME_DATE | TIME_SECONDS), IntegerToString((int)((TimeGMT() / 3600) % 24)), _Symbol, ev, IntegerToString((long)id),
            StkName(stk), kind, dir > 0 ? "buy" : "sell", JPx(plan), JPx(GGet(JKey(id, "sl"))), JPx(GGet(JKey(id, "tp"))),
            price > 0 ? JPx(price) : "", price > 0 && ev != "exit" ? JPx(slip) : "", lots > 0 ? StringFormat("%.2f", lots) : "",
            JPx(SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID)),
            IntegerToString(stk < 2 ? gStkDir[stk] : 0), IntegerToString(stk < 2 ? gStkPhase[stk] : 0), rText, money, note);
  FileClose(h);
}
// remember what an order was for, under its ticket (and later under its position)
void JRemember(ulong id, const SigRec &r, double plan, double sl, double tp, double riskMoney) {
  GSet(JKey(id, "stk"), r.stk); GSet(JKey(id, "kind"), r.kind); GSet(JKey(id, "ts"), r.ts ? 1 : 0); GSet(JKey(id, "dir"), r.dir);
  GSet(JKey(id, "plan"), plan); GSet(JKey(id, "sl"), sl); GSet(JKey(id, "tp"), tp); GSet(JKey(id, "risk"), riskMoney);
}
void JCopy(ulong from, ulong to) {
  string f[8] = { "stk", "kind", "ts", "dir", "plan", "sl", "tp", "risk" };
  for (int k = 0; k < 8; k++) if (GHas(JKey(from, f[k]))) GSet(JKey(to, f[k]), GGet(JKey(from, f[k])));
}
void JForget(ulong id) {
  string f[8] = { "stk", "kind", "ts", "dir", "plan", "sl", "tp", "risk" };
  for (int k = 0; k < 8; k++) GlobalVariableDel(JKey(id, f[k]));
}
// MetaTrader drops a global variable that nobody reads for 4 weeks, and a gold trend trade can last longer: read them
void JKeep(ulong id) {
  string f[8] = { "stk", "kind", "ts", "dir", "plan", "sl", "tp", "risk" };
  for (int k = 0; k < 8; k++) GGet(JKey(id, f[k]));
}
void ManageOrders(long now, int mainRec) {
  for (int k = OrdersTotal() - 1; k >= 0; k--) {
    ulong t = OrderGetTicket(k); if (t == 0 || OrderGetString(ORDER_SYMBOL) != _Symbol) continue;
    long mg = OrderGetInteger(ORDER_MAGIC); if (!TgkMagic(mg)) continue;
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
    bool del = trade.OrderDelete(t);
    if (del) { JLine("order cancelled", t, 0, 0, "", "", why); JForget(t); }
    if (del) Notify("deleted the " + (ri >= 0 ? What(gR[ri]) : StkName(stk)) + " order: " + why, why != "a newer signal replaced it");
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
  if (gNetting && MarketTaken()) { NotifyOnce("max" + GKey(r, ""), StringFormat("not taking %s: this netting account already has a trade on %s", What(r), gName), false); return; }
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
      JRemember(trade.ResultOrder(), r, price, sl, tp, risk); JLine("order placed", trade.ResultOrder(), 0, lots, "", "", "limit, until " + DHM(r.validUntil, PlanUtcOffset));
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
    JRemember(trade.ResultOrder(), r, at, sl, tp, risk);
    Notify(StringFormat("%s %.2f lots at market %s · %s · %s", side == "Buy" ? "bought" : "sold", lots, Px(trade.ResultPrice() > 0 ? trade.ResultPrice() : at), Levels(r), What(r)));
  } else NotifyOnce("err" + GKey(r, "") + (string)trade.ResultRetcode(), StringFormat("market order refused: %s (%d)", trade.ResultRetcodeDescription(), trade.ResultRetcode()));
}

//+------------------------------------------------------------------+
//| the rules in SMC_Edge.mqh: your improved SMC strategy (liquidity   |
//| sweep, SMC trend buy) and the extra rules (index momentum, index  |
//| dip, gold trend).                                                 |
//| (SMC_Edge.mqh). Each has its own trades, separate from your       |
//| strategy; your plan's limits count them all together.             |
//+------------------------------------------------------------------+
#define ED_M15 10000                    // 15M candles loaded: about 100 sessions
#define ED_H1 7800                      // 1H candles loaded: about 330 days
bool   gEdOk[ED_N];                        // enough history for this rule
long   gEdLast = 0, gEdRetry = 0;       // when the numbers were last worked out; when to try again without history
string gEdNote = "";
// index dip: the last complete session
double gDipIbs = NA, gDipAtr = 0;
long   gDipEnds[];                      // when each complete session ended, oldest first
// index momentum: the last half-hour check
double gMomUp = 0, gMomDn = 0, gMomPx = 0, gMomAtr = 0;
long   gMomT = 0;
// liquidity sweep: the last closed 1H candle against the day before it
double gSwLow = 0, gSwAtr = 0;
long   gSwT = 0, gSwLast = 0;           // when the candle that swept the low closed (0: it did not); when this was last worked out
// SMC trend buy: your strategy's newest buy
long   gSmT = 0;
string gSmWhat = "";
// gold: the last complete day (it ends at 17:00 New York)
Bar    gGoD[];
double gGoA[];
double gGoHi = 0, gGoAvg = 0;
long   gGoNext = 0;                     // when the day now running started

double GoldAtr(int m) { return m == ED_SMC ? SmcTrailAtr : GoldStopAtr; }
double EdgeRisk(int m) { return m == ED_DIP ? DipRisk : m == ED_MOM ? (gEdFra ? GerRisk : MomRisk) : m == ED_GOLD ? GoldTrendRisk : m == ED_SWP ? SweepRisk : SmcTrendRisk; }
double EdgeMaxSpread(int m) { return m == ED_DIP ? DipMaxSpread : m == ED_MOM ? MomMaxSpread : m == ED_SWP ? SweepMaxSpread : GoldMaxSpread; }
double EdgeStopDist(int m) { return m == ED_DIP ? DipStopAtr * gDipAtr : m == ED_MOM ? MomStopAtr * gMomAtr : m == ED_SWP ? SweepStopAtr * gSwAtr : ArraySize(gGoA) > 0 ? GoldAtr(m) * gGoA[ArraySize(gGoA) - 1] : 0; }
double SpreadBp() { double b = SymbolInfoDouble(_Symbol, SYMBOL_BID), a = SymbolInfoDouble(_Symbol, SYMBOL_ASK); return b > 0 ? (a - b) / b * 10000 : 0; }
string EdgeKey(int m, long sec, string what) { return StringFormat("SMC.%s.%s.%I64d.%s", _Symbol, StkCode(10 + m), sec, what); }
string ClockMin(int mn) { return StringFormat("%02d:%02d", mn / 60, mn % 60); }
string LocTime(long utcMs) { long n = EdgeLocMs(utcMs); return StringFormat("%02d:%02d", (int)(n / 3600000 % 24), (int)(n / 60000 % 60)); }
// our trade of this rule on this market (0: none)
ulong EdgeTicket(int m) {
  for (int k = PositionsTotal() - 1; k >= 0; k--) { ulong t = PositionGetTicket(k); if (t > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == MagicBase + 11 + m) return t; }
  return 0;
}
// closed candles, judged by the clock: at 16:00:00 the 15:45 candle counts even before the next price arrives
int LoadClosed(ENUM_TIMEFRAMES tf, int secs, int count, Bar &out[]) {
  MqlRates r[]; ArraySetAsSeries(r, false);
  int got = CopyRates(_Symbol, tf, 0, count, r); datetime now = TimeTradeServer();
  while (got > 0 && r[got - 1].time + secs > now) got--;
  if (got <= 0) { ArrayResize(out, 0); return 0; }
  ArrayResize(out, got);
  for (int k = 0; k < got; k++) { out[k].t = ToUtcMs(r[k].time); out[k].o = r[k].open; out[k].h = r[k].high; out[k].l = r[k].low; out[k].c = r[k].close; out[k].end = 0; }
  return got;
}
void EdgeIndexData(long now) {
  Bar b[]; int n = LoadClosed(PERIOD_M15, 900, ED_M15, b);
  EdgeSess all[]; int na = EdgeSessions(b, n, all);
  long today = EdgeLocDay(now); int mn = EdgeLocMin(now);
  EdgeSess full[]; ArrayResize(full, 0, na + 1); int nf = 0, ti = -1;
  for (int k = 1; k < na; k++) { // the first session can be cut off by the start of the history: skip it
    if (all[k].day == today && mn < gEdClose) { ti = k; continue; }
    if (all[k].n < gEdSlots - 2) continue; // holidays, early closes, gaps
    nf++; ArrayResize(full, nf, na + 1); full[nf - 1] = all[k];
  }
  gEdOk[ED_DIP] = EdgeDip(full, nf, gDipIbs, gDipAtr);
  ArrayResize(gDipEnds, nf); for (int k = 0; k < nf; k++) gDipEnds[k] = EdgeUtcOf(full[k].day, gEdClose);
  gEdOk[ED_MOM] = nf >= MathMax(MomDays, 14) + 1;
  if (!gEdOk[ED_DIP] || !gEdOk[ED_MOM]) { gEdNote = StringFormat("Waiting for 15M history: %d sessions, needs %d", nf, (int)MathMax(40, MomDays + 1)); return; }
  // the last half hour that has closed (New York 10:00 to 15:30, Frankfurt 9:30 to 17:00)
  gMomT = 0;
  if (ti >= 0 && all[ti].first == 0 && EdgeSession(today) == 1) {
    int slot = (all[ti].last + 1) / 2 * 2 - 1;
    if (slot >= 1 && slot < gEdSlots - 1 && EdgeBand(full, nf, all[ti].o, slot, MomDays, MomBand, gMomUp, gMomDn, gMomAtr)) { gMomPx = all[ti].cl[slot]; gMomT = EdgeUtcOf(today, gEdOpen + 15 * (slot + 1)); }
  }
}
// each hour: did the last closed 1H candle sweep the previous day's low?
void EdgeSweepData(long now) {
  if (gSwLast > 0 && gEdOk[ED_SWP] ? now / 3600000 == gSwLast / 3600000 : now < gSwLast + 15000) return;
  gSwLast = now; gSwT = 0;
  Bar h[];
  Bar d[];
  double a[];
  long nx; int n = LoadClosed(PERIOD_H1, 3600, 2400, h), nd = EdgeDaily(h, n, now, d, nx); EdgeAtr(d, nd, a);
  gEdOk[ED_SWP] = nd > 31 && gEdOk[ED_DIP]; if (!gEdOk[ED_SWP]) return;
  gSwLow = d[nd - 1].l; gSwAtr = a[nd - 1]; double lo, at;
  if (EdgeSweep(d, a, nd, h[n - 1], lo, at)) { gSwLow = lo; gSwAtr = at; gSwT = h[n - 1].t + 3600000; }
}
// the newest buy of your swing or intraday stack: at the close of the candle that gave it (a waiting order: the candle that reached it)
void SmcTrendData() {
  gSmT = 0; if (!EdgeOn(ED_SMC)) return;
  for (int k = 0; k < ArraySize(gR); k++) {
    if (gR[k].stk > 1 || gR[k].dir < 0 || gR[k].fillT <= 0 || (gR[k].status != ST_FILLED && gR[k].status != ST_CLOSED)) continue;
    long t = gR[k].fillT + (gR[k].market ? 0 : gR[k].stk == 1 ? 900000 : 3600000); if (t <= gSmT) continue;
    gSmT = t; gSmWhat = StkName(gR[k].stk) + " " + KindName(gR[k].kind);
  }
}
bool SmcUp() { int nd = ArraySize(gGoD); return gEdOk[ED_SMC] && nd > 0 && gGoD[nd - 1].c > gGoAvg; }
void EdgeGoldData(long now) {
  Bar h[]; int n = LoadClosed(PERIOD_H1, 3600, ED_H1, h);
  int nd = EdgeDaily(h, n, now, gGoD, gGoNext);
  if (nd > 1) { for (int k = 1; k < nd; k++) gGoD[k - 1] = gGoD[k]; nd--; ArrayResize(gGoD, nd); } // the first day can be cut off
  EdgeAtr(gGoD, nd, gGoA);
  gEdOk[ED_GOLD] = EdgeTrend(gGoD, nd, GoldHighDays, GoldAvgDays, gGoHi, gGoAvg);
  gEdOk[ED_SMC] = gEdOk[ED_GOLD];
  if (!gEdOk[ED_GOLD]) gEdNote = StringFormat("Waiting for 1H history: %d days, needs %d", nd, (int)MathMax(GoldAvgDays, GoldHighDays + 1));
}
// new numbers at start, then at each half hour of the session (indices) or each hour (gold)
void EdgeUpdateMain(long now) {
  bool ix = EdgeOn(ED_DIP) || EdgeOn(ED_MOM) || EdgeOn(ED_SWP), go = EdgeOn(ED_GOLD) || EdgeOn(ED_SMC); if (!ix && !go) return;
  long per = ix ? 1800000 : 3600000; bool first = gEdLast == 0, wait = StringLen(gEdNote) > 0;
  if (wait ? now < gEdRetry : now / per == gEdLast / per && !first) return;
  if (ix && !first && !wait) { // from an hour after the close to half an hour after the open nothing changes, once the last session is in
    int mn = EdgeLocMin(now); long shut = EdgeUtcOf(EdgeLocDay(now) - (mn < gEdClose ? 1 : 0), gEdClose);
    if ((mn < gEdOpen + 30 || mn >= gEdClose + 60) && gEdLast >= shut) return;
  }
  gEdLast = now; gEdNote = ""; gEdRetry = now + 15000;
  if (ix) EdgeIndexData(now); else EdgeGoldData(now);
}
void EdgeUpdate(long now) { EdgeUpdateMain(now); if (EdgeOn(ED_SWP)) EdgeSweepData(now); }
// a new trade is due: direction, or 0. sec: which signal it is; until: the last moment to take it
int EdgeSignal(int m, long now, long &sec, long &until, string &why) {
  sec = 0; until = 0; why = ""; if (!EdgeOn(m) || !gEdOk[m]) return 0;
  if (m == ED_DIP) {
    int n = ArraySize(gDipEnds); long end = gDipEnds[n - 1]; if (!(gDipIbs < DipBuyBelow)) return 0;
    sec = end / 1000; until = end + 30 * 60000; why = StringFormat("the session closed in the lowest %.0f%% of its range", MathMax(1, MathCeil(gDipIbs * 100)));
    return now >= end && now <= until ? 1 : 0;
  }
  if (m == ED_MOM) {
    if (gMomT == 0 || (gMomPx <= gMomUp && gMomPx >= gMomDn)) return 0;
    int d = gMomPx > gMomUp ? 1 : -1; sec = gMomT / 1000; until = gMomT + 10 * 60000; why = StringFormat("price is %s its normal range for this time of day (%s)", d > 0 ? "above" : "below", Px(d > 0 ? gMomUp : gMomDn));
    return now >= gMomT && now <= until ? d : 0;
  }
  if (m == ED_SWP) {
    if (gSwT == 0) return 0;
    sec = gSwT / 1000; until = gSwT + 10 * 60000; why = StringFormat("price swept the previous day's low (%s) and closed back above it", Px(gSwLow));
    return now >= gSwT && now <= until ? 1 : 0;
  }
  if (m == ED_SMC) {
    if (gSmT == 0 || !SmcUp()) return 0;
    sec = gSmT / 1000; until = gSmT + 10 * 60000; why = StringFormat("your strategy's buy (%s), with gold above its %d-day average", gSmWhat, GoldAvgDays);
    return now >= gSmT && now <= until ? 1 : 0;
  }
  int nd = ArraySize(gGoD); double c = gGoD[nd - 1].c; if (!(c > gGoHi && c > gGoAvg)) return 0;
  long start = gGoNext > 0 ? gGoNext : now; // the new day has no closed candle yet
  sec = gGoD[nd - 1].end / 1000; until = start + 12 * 3600000; why = StringFormat("the day closed above its %d-day high (%s)", GoldHighDays, Px(gGoHi));
  return now <= until && now - gGoD[nd - 1].end < 4 * ED_DAYMS ? 1 : 0;
}
string EdgeExitRule(int m) {
  return m == ED_DIP || m == ED_SWP ? StringFormat("sells when a session closes above %.0f%% of its range, or after %d sessions", (m == ED_DIP ? DipSellAbove : SweepSellAbove) * 100, m == ED_DIP ? DipMaxSessions : SweepMaxSessions)
       : m == ED_MOM ? "closes when price is back in its normal range, or at " + ClockMin(gEdClose) + " " + EdgeCity() : "the stop follows the price up";
}
void EdgeRec(int m, int dir, long sec, double entry, double sl, SigRec &r) {
  r.stk = 10 + m; r.kind = 0; r.dir = dir; r.status = ST_FILLED; r.result = 0; r.entry = entry; r.sl = sl; r.tp = NA; r.stop = NA; r.risk = MathAbs(entry - sl);
  r.bosT = sec * 1000; r.fillT = r.bosT; r.validUntil = r.bosT; r.exitT = 0; r.market = true; r.ts = false; r.partDone = false;
}
long gEdTry[ED_N];   // after a refusal, wait before trying again
void EdgeEnter(long now) {
  for (int m = 0; m < ED_N; m++) {
    long sec, until; string why; int dir = EdgeSignal(m, now, sec, until, why); if (dir == 0) continue;
    string nm = StkName(10 + m), key = EdgeKey(m, sec, "E"); if (GHas(key) || now < gEdTry[m]) continue;
    double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK), bid = SymbolInfoDouble(_Symbol, SYMBOL_BID), dist = EdgeStopDist(m);
    if (!(bid > 0) || !(ask >= bid) || !(dist > 0)) continue;
    double at = dir > 0 ? ask : bid, sl = NormPx(dir > 0 ? bid - dist : ask + dist); // the same distance on the side that triggers the stop
    string side = dir > 0 ? "buy" : "sell";
    if (EdgeMode(m) == STACK_ALERT) { // momentum: one alert a day per direction, not one each half hour
      string ak = m == ED_MOM ? EdgeKey(m, EdgeLocDay(now) * 10 + dir, "A") : EdgeKey(m, sec, "A"); if (GHas(ak)) continue;
      GSet(ak, 1); Notify(StringFormat("%s: %s at market ~%s, SL %s. %s; %s", nm, side, Px(at), Px(sl), why, EdgeExitRule(m))); continue;
    }
    if (EdgeTicket(m) > 0) continue;
    string tag = EdgeKey(m, sec, "");
    if (StringLen(gPlanStop) > 0) { NotifyOnce("plan" + tag, nm + ": not taking the " + side + ": " + gPlanStop); continue; }
    if (gNetting && MarketTaken()) { NotifyOnce("net" + tag, nm + ": not taking the " + side + ": this netting account already has a trade here", false); continue; }
    if (SpreadBp() > EdgeMaxSpread(m)) { NotifyOnce("spread" + tag, StringFormat("%s: waiting to %s, the spread is too wide (%.1f, limit %.1f, in 1/100 of a percent)", nm, side, SpreadBp(), EdgeMaxSpread(m)), false); continue; }
    double lvl = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
    if (dist <= lvl) { NotifyOnce("lvl" + tag, nm + ": not taking the " + side + ": the broker does not allow a stop this close"); GSet(key, 0); continue; }
    double bal = AccountInfoDouble(ACCOUNT_BALANCE), risk = bal * EdgeRisk(m) / 100, one = LossPerLot(dir, at, sl), lots = LotsFor(dir, at, sl, risk), mn = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
    if (lots <= 0 && one > 0 && one * mn <= bal * MinLotMaxRisk / 100) { lots = mn; risk = one * mn; }
    if (lots <= 0) {
      Notify(StringFormat("%s: not taking the %s: the smallest lot risks %.1f%% of the balance (limit %.1f%%)", nm, side, bal > 0 ? one * mn / bal * 100 : 0, MathMax(EdgeRisk(m), MinLotMaxRisk))); GSet(key, 0); continue;
    }
    double fm = 0;
    if (OrderCalcMargin(dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, _Symbol, lots, at, fm) && fm > AccountInfoDouble(ACCOUNT_MARGIN_FREE)) { NotifyOnce("margin" + tag, nm + ": not taking the " + side + ": not enough free margin"); gEdTry[m] = now + 60000; continue; }
    trade.SetExpertMagicNumber(MagicBase + 11 + m);
    string cm = StringFormat("SMC %s %I64d", StkCode(10 + m), sec);
    bool ok = dir > 0 ? trade.Buy(lots, _Symbol, 0, sl, 0, cm) : trade.Sell(lots, _Symbol, 0, sl, 0, cm);
    if (ok && (trade.ResultRetcode() == TRADE_RETCODE_DONE || trade.ResultRetcode() == TRADE_RETCODE_PLACED)) {
      GSet(key, 1); SigRec r; EdgeRec(m, dir, sec, at, sl, r); JRemember(trade.ResultOrder(), r, at, sl, NA, risk);
      Notify(StringFormat("%s: %s %.2f lots at %s, SL %s (risk %.2f %s). %s; %s", nm, dir > 0 ? "bought" : "sold", lots, Px(trade.ResultPrice() > 0 ? trade.ResultPrice() : at), Px(sl), one * lots, AccountInfoString(ACCOUNT_CURRENCY), why, EdgeExitRule(m)));
      gPlanDirty = true; CheckPlan(now); // the next rule sees this trade in the plan's limits
    } else { gEdTry[m] = now + 20000; NotifyOnce("err" + tag + (string)trade.ResultRetcode(), StringFormat("%s: order refused: %s (%d)", nm, trade.ResultRetcodeDescription(), trade.ResultRetcode())); }
  }
}
// close what the rule no longer holds, and move gold's stop up. Works after a restart: everything comes from the trade itself and the candles.
long gEdCloseTry = 0;
void EdgeManage(long now) {
  for (int k = PositionsTotal() - 1; k >= 0; k--) {
    ulong t = PositionGetTicket(k); if (t == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
    long mg = PositionGetInteger(POSITION_MAGIC); if (!EdgeMagic(mg)) continue;
    int m = (int)(mg - MagicBase - 11), dir = PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1;
    long openMs = ToUtcMs((datetime)PositionGetInteger(POSITION_TIME)); string why = ""; trade.SetExpertMagicNumber(mg); JKeep(t);
    if ((m == ED_DIP || m == ED_SWP) && gEdOk[ED_DIP]) {
      int held = 0; for (int q = ArraySize(gDipEnds) - 1; q >= 0 && gDipEnds[q] > openMs; q--) held++;
      if (held > 0 && gDipIbs > (m == ED_DIP ? DipSellAbove : SweepSellAbove)) why = StringFormat("the session closed at %.0f%% of its range", gDipIbs * 100);
      else if (held >= (m == ED_DIP ? DipMaxSessions : SweepMaxSessions)) why = StringFormat("held for %d sessions", held);
    }
    if (m == ED_MOM) {
      if (EdgeLocMin(now) >= gEdClose || EdgeLocDay(now) != EdgeLocDay(openMs)) why = "the session is over";
      else if (gMomT > openMs && (dir > 0 ? gMomPx < gMomUp : gMomPx > gMomDn)) why = "price is back in its normal range";
    }
    if ((m == ED_GOLD || m == ED_SMC) && gEdOk[ED_GOLD]) {
      double st = EdgeTrail(gGoD, gGoA, ArraySize(gGoD), GoldAtr(m), openMs), cur = PositionGetDouble(POSITION_SL), bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      if (!IsNA(st) && bid > 0 && now >= gEdCloseTry) {
        st = NormPx(st); double lvl = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
        if (st >= bid) why = "price is below the trailing stop";
        else if (st > cur + SymbolInfoDouble(_Symbol, SYMBOL_POINT) / 2 && st < bid - lvl && !trade.PositionModify(t, st, 0)) gEdCloseTry = now + 60000;
      }
    }
    if (why == "" || now < gEdCloseTry) continue;
    if (trade.PositionClose(t) && (trade.ResultRetcode() == TRADE_RETCODE_DONE || trade.ResultRetcode() == TRADE_RETCODE_PLACED)) Notify(StringFormat("%s: closed the %s: %s", StkName(10 + m), dir > 0 ? "buy" : "sell", why));
    else { gEdCloseTry = now + 30000; NotifyOnce("edclose" + (string)t, StringFormat("%s: could not close trade %I64u (%s). Trying again; close it yourself if it stays open.", StkName(10 + m), t, trade.ResultRetcodeDescription())); }
  }
}
// a signal is open and not dealt with yet (the Strategy Tester's fast path then checks every price)
bool EdgePending(long now) {
  for (int m = 0; m < ED_N; m++) { long sec, until; string why; if (EdgeMode(m) == STACK_TRADE && EdgeSignal(m, now, sec, until, why) != 0 && !GHas(EdgeKey(m, sec, "E")) && EdgeTicket(m) == 0) return true; }
  return false;
}
// what the smallest lot risks here, so you know beforehand which rules your balance can trade
string EdgeLotLine(int m) {
  double dist = EdgeStopDist(m), bid = SymbolInfoDouble(_Symbol, SYMBOL_BID), bal = AccountInfoDouble(ACCOUNT_BALANCE); if (!(dist > 0) || !(bid > 0) || !(bal > 0)) return "";
  double mn = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), pc = LossPerLot(1, bid, bid - dist) * mn / bal * 100, lim = MathMax(EdgeRisk(m), MinLotMaxRisk);
  return StringFormat("smallest lot (%.2f) risks %.2f%% of the balance%s", mn, pc, pc > lim ? StringFormat(": too much, it will not trade (limit %.1f%%)", lim) : "");
}
string EdgeLine(int m, long now) {
  string nm = StkName(10 + m); if (EdgeMode(m) == STACK_OFF) return nm + ": off";
  if (EdgeMode(m) == STACK_ALERT) nm += " (alerts only)";
  if (!gEdOk[m]) return nm + ": waiting for price history";
  ulong t = EdgeTicket(m); string s = "";
  if (t > 0 && PositionSelectByTicket(t))
    s = StringFormat("%s from %s, SL %s, %+.2f · %s", PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? "bought" : "sold", Px(PositionGetDouble(POSITION_PRICE_OPEN)), Px(PositionGetDouble(POSITION_SL)), PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP), EdgeExitRule(m));
  else if (m == ED_DIP) s = StringFormat("the last session closed at %.0f%% of its range (buys under %.0f%%)", gDipIbs * 100, DipBuyBelow * 100);
  else if (m == ED_MOM) s = gMomT == 0 ? StringFormat("checks every half hour from %s to %s %s on full trading days", ClockMin(gEdOpen + 30), ClockMin(gEdClose - 30), EdgeCity()) : StringFormat("normal range at %s %s: %s to %s, price was %s", LocTime(gMomT), EdgeCity(), Px(gMomDn), Px(gMomUp), Px(gMomPx));
  else if (m == ED_SWP) s = StringFormat("waits for a 1H candle to go below the previous day's low (%s) and close back above it", Px(gSwLow));
  else if (m == ED_SMC) s = SmcUp() ? StringFormat("gold is above its %d-day average (%s): waits for your strategy's next buy", GoldAvgDays, Px(gGoAvg)) : StringFormat("gold is below its %d-day average (%s): no buys", GoldAvgDays, Px(gGoAvg));
  else s = StringFormat("last daily close %s, %d-day high %s, %d-day average %s", Px(gGoD[ArraySize(gGoD) - 1].c), GoldHighDays, Px(gGoHi), GoldAvgDays, Px(gGoAvg));
  string lot = t > 0 ? "" : EdgeLotLine(m);
  return nm + ": " + s + (lot != "" ? " · " + lot : "");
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
//+------------------------------------------------------------------+
//| price action: what the site's Analysis page shows                 |
//+------------------------------------------------------------------+
// colours picked to read on a black chart
#define C_TEXT   C'236,236,236'
#define C_DETAIL C'196,196,202'
#define C_MUTED  C'150,150,158'
#define C_UP     C'0,230,118'
#define C_DOWN   C'255,82,82'
#define C_GOLD   C'255,196,0'
#define C_DSW    C'64,196,255'
#define C_BUYZ   C'0,40,24'
#define C_SELLZ  C'56,15,21'
#define C_BUYZL  C'0,140,80'
#define C_SELLZL C'160,50,60'
#define FONT     "Segoe UI"
#define FONTB    "Segoe UI Semibold"
// the panel is white with dark text (easy to read on any chart)
#define P_PANEL  C'255,255,255'
#define P_EDGE   C'200,200,206'
#define P_TEXT   C'20,20,24'
#define P_DETAIL C'58,58,66'
#define P_MUTED  C'104,104,114'
#define P_UP     C'0,125,58'
#define P_DOWN   C'196,28,40'
#define P_GOLD   C'150,92,0'
#define P_DSW    C'0,106,184'
#define P_YDAY   C'86,86,92'
#define P_TRACK  C'214,214,220'
#define P_VALUE  C'0,128,118'
#define P_BTN    C'240,240,244'
#define P_BTNON  C'0,112,100'
// Layout is written for a normal screen (96 dpi). Windows display scaling (125%, 150%...) makes MetaTrader's text
// bigger, so every position and size is multiplied by the same factor, and text widths are measured with the font.
double gK = 1;
int  S(double v) { return (int)MathRound(v * gK); }
void UiScale() { long dpi = TerminalInfoInteger(TERMINAL_SCREEN_DPI); gK = dpi > 96 ? dpi / 96.0 : 1.0; }
int  TW(string s, int fs = 9, bool bold = false) {
  if (s == "") return 0;
  TextSetFont(bold ? FONTB : FONT, -fs * 10);
  uint w = 0, h = 0; TextGetSize(s, w, h);
  return (int)MathCeil(w / gK) + 2;
}
int  TH(int fs = 9) { TextSetFont(FONT, -fs * 10); uint w = 0, h = 0; TextGetSize("Ag", w, h); return (int)MathCeil(h / gK); }

// the facts (the site's paFacts)
bool   gFOk = false;
double gFpx = 0, gFDayHi = 0, gFDayLo = 0, gFAtrD = NA, gFRng = NA;
Struc  gFD, gFF;
Bar    gFToday, gFYest;
bool   gFHasY = false;
int    gFPdh = 0, gFPdl = 0;     // yesterday's high / low today: 0 not reached, 1 swept, 2 broken
int    gRecent[];             // live zones, newest first, no repeats (for the chart)
int    gIn[];
int    gAb[];
int    gBe[];

int LastDoneIdx(const Bar &arr[], int n, long tEnd) { int k = n - 1; while (k > 0 && arr[k].end > tEnd) k--; return k; }
int TfRank(int tf) { return tf == TF_TOP ? 0 : tf == TF_MID ? 1 : 2; }
// stable sort of indexes by key, smallest first
void SortByKey(int &ix[], double &key[]) {
  int n = ArraySize(ix);
  for (int x = 1; x < n; x++) {
    int a = ix[x]; double ka = key[x]; int y = x - 1;
    while (y >= 0 && key[y] > ka) { ix[y + 1] = ix[y]; key[y + 1] = key[y]; y--; }
    ix[y + 1] = a; key[y + 1] = ka;
  }
}
void PushIK(int &ix[], double &key[], int i, double k) { int n = ArraySize(ix); ArrayResize(ix, n + 1); ArrayResize(key, n + 1); ix[n] = i; key[n] = k; }
int LiqState(double lvl, int d) {
  int n1 = ArraySize(gPaH1), st = 0;
  for (int k = 0; k < n1; k++) {
    if (gPaH1[k].t < gFToday.t) continue;
    if (SweptAt(gPaH1, n1, k, lvl, d) != SW_NONE) st = 1; else if (d * (gPaH1[k].c - lvl) < 0) st = 2;
  }
  return st;
}
bool PaFacts(long now, double px) {
  gFOk = false; ArrayResize(gRecent, 0); ArrayResize(gIn, 0); ArrayResize(gAb, 0); ArrayResize(gBe, 0);
  int n1 = ArraySize(gPaH1), n4 = ArraySize(gPaH4), nd = ArraySize(gPaDl);
  if (!gPaReady || n1 < 2 || n4 < 1 || nd < 1 || !(px > 0)) return false;
  gFpx = px;
  long tEnd = gPaH1[n1 - 1].t + 3600000;
  gFD = gPaSD[LastDoneIdx(gPaDl, nd, tEnd)]; gFF = gPaS4[LastDoneIdx(gPaH4, n4, tEnd)];
  // zones live now, newest first; the same zone found twice: keep the newer
  int zs[]; double ky[]; int nz = ArraySize(gPaZ);
  for (int k = 0; k < nz; k++) if (gPaZ[k].avail <= now && now < gPaZ[k].dead) PushIK(zs, ky, k, -(double)gPaZ[k].t);
  SortByKey(zs, ky);
  int uz[]; int u = 0, m = ArraySize(zs);
  for (int x = 0; x < m; x++) {
    int k = zs[x]; bool dup = false;
    for (int y = 0; y < u; y++) { int q = uz[y]; if (gPaZ[q].tf == gPaZ[k].tf && gPaZ[q].type == gPaZ[k].type && gPaZ[q].top == gPaZ[k].top) dup = true; }
    if (!dup) { u++; ArrayResize(uz, u); uz[u - 1] = k; }
  }
  ArrayResize(gRecent, u); for (int x = 0; x < u; x++) gRecent[x] = uz[x];
  double kIn[]; double kAb[]; double kBe[];
  for (int x = 0; x < u; x++) {
    int k = uz[x];
    if (gPaZ[k].bot <= px && px <= gPaZ[k].top) PushIK(gIn, kIn, k, TfRank(gPaZ[k].tf));
    if (gPaZ[k].dir < 0 && gPaZ[k].bot > px) PushIK(gAb, kAb, k, gPaZ[k].bot);
    if (gPaZ[k].dir > 0 && gPaZ[k].top < px) PushIK(gBe, kBe, k, -gPaZ[k].top);
  }
  SortByKey(gIn, kIn); SortByKey(gAb, kAb); SortByKey(gBe, kBe);
  if (ArraySize(gAb) > 3) ArrayResize(gAb, 3);
  if (ArraySize(gBe) > 3) ArrayResize(gBe, 3);
  gFToday = gPaDl[nd - 1]; gFHasY = nd >= 2; if (gFHasY) gFYest = gPaDl[nd - 2];
  gFPdh = gFHasY ? LiqState(gFYest.h, -1) : 0; gFPdl = gFHasY ? LiqState(gFYest.l, 1) : 0;
  gFAtrD = NA; if (nd - 1 > 14) { double aa[]; Atr(gPaDl, nd - 1, 14, aa); gFAtrD = aa[nd - 2]; }
  gFDayHi = MathMax(gFToday.h, px); gFDayLo = MathMin(gFToday.l, px);
  gFRng = !IsNA(gFF.hi) && !IsNA(gFF.lo) && gFF.hi > gFF.lo ? (px - gFF.lo) / (gFF.hi - gFF.lo) : NA;
  gFOk = true;
  return true;
}

//--- words, as on the site
string TfLbl(int tf) { return tf == TF_TOP ? "Daily" : tf == TF_MID ? "4H" : "1H"; }
string PoiName(int t) {
  return t == T_RANGEOB ? "range order block" : t == T_SHADOW ? "shadow block" : t == T_HIDDEN ? "hidden POI" : t == T_LIQGRAB ? "liquidity grab"
       : t == T_BREAKER ? "breaker block" : t == T_FVG ? "fair value gap" : "order block";
}
string ZoneShort(int t) {
  return t == T_RANGEOB ? "range OB" : t == T_SHADOW ? "shadow block" : t == T_HIDDEN ? "hidden POI" : t == T_LIQGRAB ? "liquidity grab"
       : t == T_BREAKER ? "breaker" : t == T_FVG ? "FVG" : "OB";
}
string PxN(double v) { return IsNA(v) ? "–" : Px(v); }
string PctOf(double v, double base) { return (v >= 0 ? "+" : "−") + DoubleToString(MathAbs(v / base * 100), 2) + "%"; }
string TShort(long utcMs) {
  MqlDateTime d; TimeToStruct((datetime)(utcMs / 1000 + PlanUtcOffset * 3600), d);
  string W[7] = {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"};
  return W[d.day_of_week] + StringFormat(" %02d:%02d", d.hour, d.min);
}
string UpWord(int t) { return t > 0 ? "Up" : t < 0 ? "Down" : "Unclear"; }
color  UpCol(int t) { return t > 0 ? P_UP : t < 0 ? P_DOWN : P_TEXT; }   // panel colours (white panel)
string PaSummary() {
  if (!gFOk) return "Reading the market…";
  int d = gFD.trend, h = gFF.trend;
  string lead = d > 0 ? "Buyers lead on the Daily" : d < 0 ? "Sellers lead on the Daily" : "The Daily has no clear direction";
  string hw = h > 0 ? "up" : h < 0 ? "down" : "unclear";
  string h4 = d == 0 ? "the 4H is " + hw : h == d ? "the 4H is moving with it" : "the 4H is pulling back against it";
  string z = "";
  if (ArraySize(gIn) > 0) z = "Price is inside a " + TfLbl(gPaZ[gIn[0]].tf) + " " + PoiName(gPaZ[gIn[0]].type);
  else if (!IsNA(gFRng)) { string part = gFRng > 1 ? "area above" : gFRng < 0 ? "area below" : gFRng >= 0.5 ? "upper half" : "lower half"; z = "Price is in the " + part + " of the 4H range"; }
  return lead + ", and " + h4 + "." + (z != "" ? " " + z + "." : "");
}
string Flip(const Struc &s, string name) {
  if (s.trend > 0 && !IsNA(s.lo)) return "A " + name + " close below " + Px(s.lo) + " turns it down";
  if (s.trend < 0 && !IsNA(s.hi)) return "A " + name + " close above " + Px(s.hi) + " turns it up";
  if (!IsNA(s.hi)) return "It turns up on a close above " + Px(s.hi) + ", down below " + PxN(s.lo);
  return "";
}
string WhereText() {
  double r = gFRng;
  if (r >= 0.5 && r <= 1) return "Upper half (premium): buyers usually wait for a dip";
  if (r < 0.5 && r >= 0) return "Lower half (discount): sellers usually wait for a rise";
  if (r > 1) return gFF.trend > 0 ? "Past the last confirmed 4H swing high (" + PxN(gFF.hi) + "): the move up is extending"
                                  : "Past the last 4H swing high (" + PxN(gFF.hi) + "): a 4H close above it turns the 4H up";
  return gFF.trend < 0 ? "Past the last confirmed 4H swing low (" + PxN(gFF.lo) + "): the move down is extending"
                       : "Past the last 4H swing low (" + PxN(gFF.lo) + "): a 4H close below it turns the 4H down";
}
// the site's wait text (what the strategy waits for), from the swing run
string TgkWait() {
  if (gPaDir == 0) return "No clear Daily direction: no trades on this market for now.";
  bool up = gPaDir > 0; string side = up ? "buys" : "sells", who = up ? "buyers" : "sellers", beyond = up ? "above" : "below", ud = up ? "up" : "down";
  if (gPaPhase == -1) return !IsNA(gPaLastMedLow)
    ? "Daily " + ud + ", 4H counter running. No " + side + " " + beyond + " " + Px(gPaLastMedLow) + " (the medium counter " + (up ? "low" : "high") + ", where " + who + " found value). Waiting for price to get there and react at a 4H POI."
    : "Daily " + ud + ", 4H counter running. Waiting for it to end at a 4H POI.";
  if (gPaMedOn && gPaMedReached) return "Daily and 4H " + ud + ". The medium counter reached where " + who + " found value; the minor pro-trend is running. Next: flag sweeps, or an order if price fails before " + Px(gPaMedHigh) + " or sweeps it.";
  if (gPaMedOn && !IsNA(gPaMedValue)) return "Daily and 4H " + ud + ". Medium counter running from " + Px(gPaMedHigh) + ": " + side + " only " + (up ? "at or below" : "at or above") + " " + Px(gPaMedValue) + ", where " + who + " found value.";
  return "Daily and 4H " + ud + " (pro-trend). Waiting for a medium counter (a reaction at a previous 4H/Daily POI) or a flag sweep.";
}
string LiqText(int st, double v) {
  return st == 1 ? "Swept today: price went past it and closed back" : st == 2 ? "Broken today: a 1H candle closed past it" : "Not reached today (" + PctOf(v - gFpx, gFpx) + " away)";
}
// chart patterns of the last 2 days, newest first (changes of character left out, as on the site)
int RecentPats(long now, int &ix[]) {
  double ky[]; ArrayResize(ix, 0); int n = ArraySize(gPat);
  for (int k = 0; k < n; k++) if (gPat[k].avail > now - 48 * 3600000L && !PatIsChoch(gPat[k].type)) PushIK(ix, ky, k, -(double)gPat[k].avail);
  SortByKey(ix, ky);
  return ArraySize(ix);
}
string PatLbl(int k) { return PatName(gPat[k].type) + " (" + (gPat[k].tf == 240 ? "4H" : "1H") + ")"; }
// the signal card's pattern line: patterns that agree with the signal, and those that point the other way
string PatLine(int dir, long now) {
  int ix[]; int n = RecentPats(now, ix); string f = "", a = ""; int nf = 0, na = 0;
  for (int j = 0; j < n; j++) {
    string l = PatLbl(ix[j]);
    if (gPat[ix[j]].dir == dir) { if (nf < 2 && StringFind(f, l) < 0) { f += (nf ? " · " : "") + l + " agrees"; nf++; } }
    else if (na < 2 && StringFind(a, l) < 0) { a += (na ? " · " : "") + l + " against"; na++; }
  }
  if (nf == 0 && na == 0) return "Chart patterns: none in the last 2 days";
  return "Chart patterns: " + f + (nf && na ? " · " : "") + a;
}

//+------------------------------------------------------------------+
//| chart: black, green up candles, red down candles                  |
//+------------------------------------------------------------------+
void ApplyChartColors() {
  if (!ChartColors) return;
  ChartSetInteger(0, CHART_MODE, CHART_CANDLES);
  ChartSetInteger(0, CHART_COLOR_BACKGROUND, clrBlack);
  ChartSetInteger(0, CHART_COLOR_FOREGROUND, C_TEXT);
  ChartSetInteger(0, CHART_COLOR_GRID, C'36,36,40');
  ChartSetInteger(0, CHART_SHOW_GRID, false);
  ChartSetInteger(0, CHART_COLOR_CHART_UP, C_UP);       // up candle outline and wick
  ChartSetInteger(0, CHART_COLOR_CANDLE_BULL, C_UP);    // up candle body
  ChartSetInteger(0, CHART_COLOR_CHART_DOWN, C_DOWN);   // down candle outline and wick
  ChartSetInteger(0, CHART_COLOR_CANDLE_BEAR, C_DOWN);  // down candle body
  ChartSetInteger(0, CHART_COLOR_CHART_LINE, C_TEXT);
  ChartSetInteger(0, CHART_COLOR_VOLUME, C'90,90,96');
  ChartSetInteger(0, CHART_COLOR_BID, C_GOLD);
  ChartSetInteger(0, CHART_COLOR_ASK, C'120,120,126');
  ChartSetInteger(0, CHART_COLOR_LAST, C_GOLD);
  ChartSetInteger(0, CHART_COLOR_STOP_LEVEL, C_DOWN);
  ChartSetInteger(0, CHART_SHOW_BID_LINE, true);
  ChartSetInteger(0, CHART_SHOW_ASK_LINE, false);
  ChartSetInteger(0, CHART_SHOW_VOLUMES, CHART_VOLUME_HIDE);
  ChartSetInteger(0, CHART_SHOW_PERIOD_SEP, false);
  ChartSetInteger(0, CHART_SHOW_OBJECT_DESCR, false);
  ChartSetInteger(0, CHART_SHOW_TRADE_LEVELS, true);
  ChartSetInteger(0, CHART_FOREGROUND, false);
  ChartSetInteger(0, CHART_SHIFT, true);                // room on the right for the level names
  ChartSetDouble(0, CHART_SHIFT_SIZE, 22);
}

// zones, levels and the open timeframe's structure on the chart. Objects are kept and updated in place (never
// deleted and drawn again), so nothing flashes; one is removed only when it no longer applies.
#define C_STRUC  C'170,170,178'
#define C_VALUE  C'0,206,190'
string gKeep[];
string CName(string kind, int n) { return "SMC.c." + kind + "." + IntegerToString(n); }
void CHide(string nm) { ObjectSetInteger(0, nm, OBJPROP_SELECTABLE, false); ObjectSetInteger(0, nm, OBJPROP_HIDDEN, true); }
int PriceY(double v) { int x = 0, y = 0; ChartTimePriceToXY(0, 0, TimeCurrent(), v, x, y); return y; }
void Keep(string nm) { int k = ArraySize(gKeep); ArrayResize(gKeep, k + 1, 64); gKeep[k] = nm; }
// make it if it is missing, else move it; then set what it looks like
void CObj(string nm, ENUM_OBJECT type, datetime t1, double p1, datetime t2 = 0, double p2 = 0) {
  Keep(nm);
  if (ObjectFind(0, nm) < 0) { ObjectCreate(0, nm, type, 0, t1, p1, t2, p2); CHide(nm); }
  else { ObjectMove(0, nm, 0, t1, p1); if (type == OBJ_RECTANGLE || type == OBJ_TREND) ObjectMove(0, nm, 1, t2, p2); }
}
void CText(string nm, datetime t, double p, string txt, color c, int fs, int anchor) {
  CObj(nm, OBJ_TEXT, t, p);
  ObjectSetString(0, nm, OBJPROP_TEXT, txt); ObjectSetString(0, nm, OBJPROP_FONT, FONT);
  ObjectSetInteger(0, nm, OBJPROP_FONTSIZE, fs); ObjectSetInteger(0, nm, OBJPROP_COLOR, c); ObjectSetInteger(0, nm, OBJPROP_ANCHOR, anchor);
}
void CRightLabel(string nm, int y, string txt, color c) {
  Keep(nm);
  if (ObjectFind(0, nm) < 0) { ObjectCreate(0, nm, OBJ_LABEL, 0, 0, 0); CHide(nm); }
  ObjectSetInteger(0, nm, OBJPROP_CORNER, CORNER_RIGHT_UPPER); ObjectSetInteger(0, nm, OBJPROP_ANCHOR, ANCHOR_RIGHT_LOWER);
  ObjectSetInteger(0, nm, OBJPROP_XDISTANCE, S(8)); ObjectSetInteger(0, nm, OBJPROP_YDISTANCE, y);
  ObjectSetString(0, nm, OBJPROP_TEXT, txt); ObjectSetString(0, nm, OBJPROP_FONT, FONT);
  ObjectSetInteger(0, nm, OBJPROP_FONTSIZE, 8); ObjectSetInteger(0, nm, OBJPROP_COLOR, c);
}
// remove the EA's chart objects that were not drawn this time
void Sweep() {
  for (int k = ObjectsTotal(0) - 1; k >= 0; k--) {
    string nm = ObjectName(0, k);
    if (StringFind(nm, "SMC.c.") != 0) continue;
    bool keep = false; for (int q = 0; q < ArraySize(gKeep); q++) if (gKeep[q] == nm) { keep = true; break; }
    if (!keep) ObjectDelete(0, nm);
  }
}
// the open timeframe's structure, as the strategy reads it: swing points (higher/lower highs and lows),
// breaks of structure (a candle closing past the last swing), and direct sweeps (past a swing, closing back)
void DrawStructure(double vmin, double vmax) {
  MqlRates r[]; ArraySetAsSeries(r, false);
  int n = CopyRates(_Symbol, _Period, 1, 300, r); if (n < 30) return;
  int len = InpH1Piv; datetime tFirst = r[MathMax(0, n - 160)].time;
  // swing points
  int pi[]; int pd[]; double pp[]; int np = 0;
  for (int i = len; i < n - len; i++) {
    bool hi = true, lo = true;
    for (int j = i - len; j <= i + len; j++) { if (j == i) continue; if (r[j].high >= r[i].high) hi = false; if (r[j].low <= r[i].low) lo = false; }
    if (hi) { np++; ArrayResize(pi, np); ArrayResize(pd, np); ArrayResize(pp, np); pi[np - 1] = i; pd[np - 1] = 1; pp[np - 1] = r[i].high; }
    if (lo) { np++; ArrayResize(pi, np); ArrayResize(pd, np); ArrayResize(pp, np); pi[np - 1] = i; pd[np - 1] = -1; pp[np - 1] = r[i].low; }
  }
  // names: each swing against the one before it on the same side; only the last 8 are written
  double lastH = NA, lastL = NA; int shown = 0;
  for (int k = 0; k < np; k++) {
    string nmk = "";
    if (pd[k] > 0) { if (!IsNA(lastH)) nmk = pp[k] > lastH ? "HH" : "LH"; lastH = pp[k]; }
    else { if (!IsNA(lastL)) nmk = pp[k] > lastL ? "HL" : "LL"; lastL = pp[k]; }
    if (nmk == "" || k < np - 8 || r[pi[k]].time < tFirst || pp[k] < vmin || pp[k] > vmax) continue;
    CText(CName("sp", shown++), r[pi[k]].time, pp[k], nmk, C_STRUC, 7, pd[k] > 0 ? ANCHOR_LOWER : ANCHOR_UPPER);
  }
  // walk forward: breaks and sweeps of the last confirmed swing high and low
  int bi[]; int bt[]; int bfrom[]; int bdir[]; double bp[]; int nb = 0;
  int si[]; int sd[]; int ns = 0;
  int a = 0, trend = 0; double hi = NA, lo = NA; int hiI = -1, loI = -1; bool hiSw = false, loSw = false;   // one sweep mark per swing
  for (int i = 0; i < n; i++) {
    while (a < np && pi[a] + len <= i) { if (pd[a] > 0) { hi = pp[a]; hiI = pi[a]; hiSw = false; } else { lo = pp[a]; loI = pi[a]; loSw = false; } a++; }
    if (!IsNA(hi) && r[i].close > hi) {
      nb++; ArrayResize(bi, nb); ArrayResize(bt, nb); ArrayResize(bfrom, nb); ArrayResize(bdir, nb); ArrayResize(bp, nb);
      bi[nb - 1] = i; bfrom[nb - 1] = hiI; bdir[nb - 1] = 1; bp[nb - 1] = hi; bt[nb - 1] = trend == 1 ? 0 : 1; trend = 1; hi = NA;
    } else if (!IsNA(hi) && !hiSw && r[i].high > hi && r[i].close < hi) { hiSw = true; ns++; ArrayResize(si, ns); ArrayResize(sd, ns); si[ns - 1] = i; sd[ns - 1] = -1; }
    if (!IsNA(lo) && r[i].close < lo) {
      nb++; ArrayResize(bi, nb); ArrayResize(bt, nb); ArrayResize(bfrom, nb); ArrayResize(bdir, nb); ArrayResize(bp, nb);
      bi[nb - 1] = i; bfrom[nb - 1] = loI; bdir[nb - 1] = -1; bp[nb - 1] = lo; bt[nb - 1] = trend == -1 ? 0 : 1; trend = -1; lo = NA;
    } else if (!IsNA(lo) && !loSw && r[i].low < lo && r[i].close > lo) { loSw = true; ns++; ArrayResize(si, ns); ArrayResize(sd, ns); si[ns - 1] = i; sd[ns - 1] = 1; }
  }
  // the last 3 breaks: a dotted line from the swing to the candle that closed past it
  int w = 0;
  for (int k = MathMax(0, nb - 3); k < nb; k++) {
    if (r[bfrom[k]].time < tFirst || bp[k] < vmin || bp[k] > vmax) continue;
    color c = bdir[k] > 0 ? C_UP : C_DOWN;
    string ln = CName("bl", w);
    CObj(ln, OBJ_TREND, r[bfrom[k]].time, bp[k], r[bi[k]].time, bp[k]);
    ObjectSetInteger(0, ln, OBJPROP_COLOR, c); ObjectSetInteger(0, ln, OBJPROP_STYLE, STYLE_DOT); ObjectSetInteger(0, ln, OBJPROP_WIDTH, 1);
    ObjectSetInteger(0, ln, OBJPROP_RAY_RIGHT, false); ObjectSetInteger(0, ln, OBJPROP_BACK, true);
    string tip = bt[k] ? "Change of trend: " : "Break of structure: "; string side = bdir[k] > 0 ? "above" : "below";
    ObjectSetString(0, ln, OBJPROP_TOOLTIP, tip + "a candle closed " + side + " the swing at " + Px(bp[k]));
    datetime tm = r[(bfrom[k] + bi[k]) / 2].time;
    CText(CName("bt", w), tm, bp[k], bt[k] ? "CHoCH" : "BOS", c, 7, bdir[k] > 0 ? ANCHOR_LOWER : ANCHOR_UPPER);
    w++;
  }
  // the last 3 direct sweeps: a small mark at the wick
  int v = 0, lastI = -100;
  for (int k = MathMax(0, ns - 3); k < ns; k++) {
    int i = si[k]; double p = sd[k] > 0 ? r[i].low : r[i].high;
    if (r[i].time < tFirst || p < vmin || p > vmax || i - lastI < 6) continue;   // marks closer than 6 candles would overlap
    lastI = i;
    string tn = CName("sw", v++);
    CText(tn, r[i].time, p, "sweep", C_GOLD, 7, sd[k] > 0 ? ANCHOR_UPPER : ANCHOR_LOWER);
    string where = sd[k] > 0 ? "below the last swing low" : "above the last swing high";
    ObjectSetString(0, tn, OBJPROP_TOOLTIP, "Direct sweep: price went " + where + " and closed back");
  }
}
void DrawChart() {
  UiScale();
  ArrayResize(gKeep, 0);
  if (!gFOk) { Sweep(); return; }
  double vmax = ChartGetDouble(0, CHART_PRICE_MAX), vmin = ChartGetDouble(0, CHART_PRICE_MIN), vr = vmax - vmin;
  int ps = PeriodSeconds(_Period); datetime tLast = iTime(_Symbol, _Period, 0); if (tLast == 0) tLast = TimeCurrent();
  datetime tRight = tLast + 200 * ps;
  if (ShowZones) {
    // up to ZonesOnChart live zones on screen, newest first, drawn from where they formed (all timeframes).
    // A zone mostly inside one of the same side already drawn is left off, so the candles stay easy to read.
    int nz = MathMax(0, ZonesOnChart);
    int zl[]; int nzl = ArraySize(gRecent); ArrayResize(zl, nzl);
    for (int j = 0; j < nzl; j++) zl[j] = gRecent[j];
    int used[]; int nu = 0; int drawn[]; int nd = 0;
    for (int j = 0; j < nzl && nd < nz; j++) {
      int k = zl[j]; double top = gPaZ[k].top, bot = gPaZ[k].bot; int d = gPaZ[k].dir;
      if (vr > 0 && (top < vmin || bot > vmax)) continue;
      bool covered = false;
      for (int q = 0; q < nd; q++) {
        int o = drawn[q]; if (gPaZ[o].dir != d) continue;
        double ov = MathMin(top, gPaZ[o].top) - MathMax(bot, gPaZ[o].bot);
        if (top > bot && ov > 0.5 * (top - bot)) covered = true;
      }
      if (covered) continue;
      nd++; ArrayResize(drawn, nd); drawn[nd - 1] = k;
      // a dark fill behind the candles, with a thin edge; a wide zone (often Daily) gets the edge only
      bool tall = vr > 0 && (MathMin(top, vmax) - MathMax(bot, vmin)) / vr > 0.3;
      string tip = TfLbl(gPaZ[k].tf) + " " + PoiName(gPaZ[k].type) + " (" + (d > 0 ? "buy" : "sell") + ") " + Px(bot) + "–" + Px(top);
      if (!tall) {
        string nf = CName("zf", j);
        CObj(nf, OBJ_RECTANGLE, ToServer(gPaZ[k].t), top, tRight, bot);
        ObjectSetInteger(0, nf, OBJPROP_COLOR, d > 0 ? C_BUYZ : C_SELLZ); ObjectSetInteger(0, nf, OBJPROP_FILL, true); ObjectSetInteger(0, nf, OBJPROP_BACK, true);
        ObjectSetString(0, nf, OBJPROP_TOOLTIP, tip);
      }
      string nm = CName("z", j);
      CObj(nm, OBJ_RECTANGLE, ToServer(gPaZ[k].t), top, tRight, bot);
      ObjectSetInteger(0, nm, OBJPROP_COLOR, d > 0 ? C_BUYZL : C_SELLZL);
      ObjectSetInteger(0, nm, OBJPROP_FILL, false);
      ObjectSetInteger(0, nm, OBJPROP_BACK, true);
      ObjectSetInteger(0, nm, OBJPROP_STYLE, STYLE_SOLID);
      ObjectSetInteger(0, nm, OBJPROP_WIDTH, 1);
      ObjectSetString(0, nm, OBJPROP_TOOLTIP, tip);
      // its name, just right of the last candle; skipped if it would sit on another name
      double ly = d > 0 ? bot : top; if (vr > 0) ly = d > 0 ? MathMax(ly, vmin + vr * 0.01) : MathMin(ly, vmax - vr * 0.01); // keep the name on screen
      int py = PriceY(ly); bool clash = false;
      for (int q = 0; q < nu; q++) if (MathAbs(used[q] - py) < S(14)) clash = true;
      if (clash) continue;
      nu++; ArrayResize(used, nu); used[nu - 1] = py;
      CText(CName("zt", j), tLast + 2 * ps, ly, TfLbl(gPaZ[k].tf) + " " + ZoneShort(gPaZ[k].type), d > 0 ? C_UP : C_DOWN, 8, d > 0 ? ANCHOR_LEFT_LOWER : ANCHOR_LEFT_UPPER);
    }
  }
  if (ShowStructure) DrawStructure(vr > 0 ? vmin : -DBL_MAX, vr > 0 ? vmax : DBL_MAX);
  if (ShowLevels) {
    // the Daily swing high and low, where the strategy says buyers or sellers found value, and the main signal's levels
    double lv[]; string ln[]; color lc[]; int ls[]; int n = 0;
    double v0[9]; string n0[9]; color c0[9]; int s0[9]; int m = 0;
    v0[m] = gFD.hi; n0[m] = "Daily swing high"; c0[m] = C_DSW; s0[m] = STYLE_DASH; m++;
    v0[m] = gFD.lo; n0[m] = "Daily swing low"; c0[m] = C_DSW; s0[m] = STYLE_DASH; m++;
    if (gPaDir != 0) {
      bool up = gPaDir > 0; string side = up ? "buys" : "sells";
      if (gPaPhase == -1 && !IsNA(gPaLastMedLow)) { v0[m] = gPaLastMedLow; n0[m] = "4H counter target: no " + side + " " + (up ? "above" : "below") + " here"; c0[m] = C_VALUE; s0[m] = STYLE_SOLID; m++; }
      else if (gPaMedOn && !gPaMedReached && !IsNA(gPaMedValue)) {
        v0[m] = gPaMedValue; n0[m] = "Value: " + side + " " + (up ? "at or below" : "at or above"); c0[m] = C_VALUE; s0[m] = STYLE_SOLID; m++;
        if (!IsNA(gPaMedHigh)) { v0[m] = gPaMedHigh; string hl = up ? "high" : "low"; n0[m] = "Medium counter " + hl; c0[m] = C_VALUE; s0[m] = STYLE_DOT; m++; }
      }
    }
    // the main signal (the EA's own orders and trades already show their levels in MetaTrader)
    if (ArraySize(gV) > 0 && OurCount(-1, gR[gV[0].rec].stk, gR[gV[0].rec].dir) == 0) {
      SigRec r = gR[gV[0].rec];
      v0[m] = r.entry; n0[m] = "Entry"; c0[m] = C_GOLD; s0[m] = STYLE_DASH; m++;
      v0[m] = r.sl; n0[m] = "Stop"; c0[m] = C_DOWN; s0[m] = STYLE_DASH; m++;
      v0[m] = r.tp; n0[m] = "Target"; c0[m] = C_UP; s0[m] = STYLE_DASH; m++;
    }
    for (int k = 0; k < m; k++) {
      if (IsNA(v0[k]) || (vr > 0 && (v0[k] < vmin || v0[k] > vmax))) continue;
      n++; ArrayResize(lv, n); ArrayResize(ln, n); ArrayResize(lc, n); ArrayResize(ls, n);
      lv[n - 1] = v0[k]; ln[n - 1] = n0[k]; lc[n - 1] = c0[k]; ls[n - 1] = s0[k];
    }
    // highest first; levels at the same price share one line and one name
    for (int x = 1; x < n; x++) {
      double a = lv[x]; string b = ln[x]; color c = lc[x]; int s = ls[x]; int y = x - 1;
      while (y >= 0 && lv[y] < a) { lv[y + 1] = lv[y]; ln[y + 1] = ln[y]; lc[y + 1] = lc[y]; ls[y + 1] = ls[y]; y--; }
      lv[y + 1] = a; ln[y + 1] = b; lc[y + 1] = c; ls[y + 1] = s;
    }
    int w = 0;
    for (int k = 0; k < n; k++) {
      if (w > 0 && MathAbs(lv[w - 1] - lv[k]) <= MathAbs(lv[k]) * 2e-5) { ln[w - 1] += " · " + ln[k]; continue; }
      lv[w] = lv[k]; ln[w] = ln[k]; lc[w] = lc[k]; ls[w] = ls[k]; w++;
    }
    int lastY = -100;
    for (int k = 0; k < w; k++) {
      string nm = CName("l", k);
      CObj(nm, OBJ_HLINE, 0, lv[k]);
      ObjectSetInteger(0, nm, OBJPROP_COLOR, lc[k]); ObjectSetInteger(0, nm, OBJPROP_STYLE, ls[k]); ObjectSetInteger(0, nm, OBJPROP_WIDTH, 1);
      ObjectSetInteger(0, nm, OBJPROP_BACK, true);
      ObjectSetString(0, nm, OBJPROP_TOOLTIP, ln[k] + " " + Px(lv[k]));
      // the name sits on its line at the right edge, pushed down when two would touch
      int y = (int)MathMax(PriceY(lv[k]), lastY + S(14)); lastY = y;
      CRightLabel(CName("lt", k), y, ln[k] + "  " + Px(lv[k]), lc[k]);
    }
  }
  Sweep();
}

//+------------------------------------------------------------------+
//| panel: one page at a time, so the chart stays clear               |
//+------------------------------------------------------------------+
#define PG_PA 0
#define PG_TODAY 1
#define PG_ZONES 2
#define PG_SIGNALS 3
#define PX0 8
#define PY0 28
#define PW0 540
int  gPage = PG_PA;
bool gHide = false;
int  gPt = 0, gPtPrev = 0, gPb = 0, gPbPrev = 0;
int  gPW = PW0, gMaxR = 0;   // panel width, and the right edge of the widest text drawn (layout units)
string PageKey() { return "SMC.ui." + _Symbol + ".page"; }
void PText(int x, int y, string text, color c, int fs = 9, bool bold = false, int anchor = ANCHOR_LEFT_UPPER) {
  string nm = "SMC.pt." + IntegerToString(gPt); gPt++;
  if (ObjectFind(0, nm) < 0) { ObjectCreate(0, nm, OBJ_LABEL, 0, 0, 0); CHide(nm); }
  ObjectSetInteger(0, nm, OBJPROP_CORNER, CORNER_LEFT_UPPER);
  ObjectSetInteger(0, nm, OBJPROP_ANCHOR, anchor);
  ObjectSetInteger(0, nm, OBJPROP_XDISTANCE, S(x));
  ObjectSetInteger(0, nm, OBJPROP_YDISTANCE, S(y));
  ObjectSetString(0, nm, OBJPROP_TEXT, text);
  ObjectSetString(0, nm, OBJPROP_FONT, bold ? FONTB : FONT);
  ObjectSetInteger(0, nm, OBJPROP_FONTSIZE, fs);
  ObjectSetInteger(0, nm, OBJPROP_COLOR, c);
  int r = anchor == ANCHOR_RIGHT_UPPER ? x : x + TW(text, fs, bold);
  if (r > gMaxR) gMaxR = r;
}
void PBox(int x, int y, int w, int h, color c) {
  string nm = "SMC.pb." + IntegerToString(gPb); gPb++;
  if (ObjectFind(0, nm) < 0) { ObjectCreate(0, nm, OBJ_RECTANGLE_LABEL, 0, 0, 0); CHide(nm); }
  ObjectSetInteger(0, nm, OBJPROP_CORNER, CORNER_LEFT_UPPER);
  ObjectSetInteger(0, nm, OBJPROP_XDISTANCE, S(x)); ObjectSetInteger(0, nm, OBJPROP_YDISTANCE, S(y));
  ObjectSetInteger(0, nm, OBJPROP_XSIZE, MathMax(1, S(w))); ObjectSetInteger(0, nm, OBJPROP_YSIZE, MathMax(1, S(h)));
  ObjectSetInteger(0, nm, OBJPROP_BGCOLOR, c); ObjectSetInteger(0, nm, OBJPROP_BORDER_TYPE, BORDER_FLAT); ObjectSetInteger(0, nm, OBJPROP_COLOR, c);
}
// split a text into lines no wider than width (layout units), measured with the font
int Wrap(string s, int width, string &out[], int fs = 9, bool bold = false) {
  string words[]; int nw = StringSplit(s, ' ', words); ArrayResize(out, 0); string cur = ""; int n = 0;
  for (int k = 0; k < nw; k++) {
    string w = words[k]; if (w == "") continue;
    string tryLine = cur == "" ? w : cur + " " + w;
    if (cur == "" || TW(tryLine, fs, bold) <= width) cur = tryLine;
    else { n++; ArrayResize(out, n); out[n - 1] = cur; cur = w; }
  }
  if (cur != "") { n++; ArrayResize(out, n); out[n - 1] = cur; }
  return n;
}
int PPara(int x, int y, string s, int width, color c, int lh = 16, int fs = 9, bool bold = false) {
  string l[]; int n = Wrap(s, width, l, fs, bold);
  int h = MathMax(lh, TH(fs) + 2);
  for (int k = 0; k < n; k++) { PText(x, y, l[k], c, fs, bold); y += h; }
  return y;
}
#define KX 12     // where the names of the facts start
#define VX 140    // where their values start
int FullW()  { return gPW - 2 * KX; }
int ValueW() { return gPW - VX - KX; }
// one fact: name on the left, the value (coloured), an optional note after it, then the explanation underneath
int PRow(int y, string key, string val, color vc, string note, string detail) {
  PText(PX0 + KX, y, key, P_MUTED);
  PText(PX0 + VX, y, val, vc, 9, true);
  int lh = MathMax(17, TH(9) + 4);
  if (note != "") {
    int nx = PX0 + VX + TW(val, 9, true) + 8;
    if (nx + TW(note) > PX0 + gPW - KX) { y += lh; nx = PX0 + VX; }   // no room on the line: the note goes under it
    PText(nx, y, note, P_MUTED);
  }
  y += lh;
  if (detail != "") y = PPara(PX0 + VX, y, detail, ValueW(), P_DETAIL, 15);
  return y + 7;
}
int gBtnW = 101;
void PButton(int k, string text, bool on) {
  string nm = "SMC.p.b" + IntegerToString(k);
  if (ObjectFind(0, nm) < 0) { ObjectCreate(0, nm, OBJ_BUTTON, 0, 0, 0); CHide(nm); }
  ObjectSetInteger(0, nm, OBJPROP_CORNER, CORNER_LEFT_UPPER);
  ObjectSetInteger(0, nm, OBJPROP_XDISTANCE, S(PX0 + 8 + k * (gBtnW + 4))); ObjectSetInteger(0, nm, OBJPROP_YDISTANCE, S(PY0 + 8));
  ObjectSetInteger(0, nm, OBJPROP_XSIZE, S(gBtnW)); ObjectSetInteger(0, nm, OBJPROP_YSIZE, S(MathMax(24, TH(9) + 8)));
  ObjectSetString(0, nm, OBJPROP_TEXT, text); ObjectSetString(0, nm, OBJPROP_FONT, FONT); ObjectSetInteger(0, nm, OBJPROP_FONTSIZE, 9);
  ObjectSetInteger(0, nm, OBJPROP_COLOR, on ? clrWhite : P_DETAIL);
  ObjectSetInteger(0, nm, OBJPROP_BGCOLOR, on ? P_BTNON : P_BTN);
  ObjectSetInteger(0, nm, OBJPROP_BORDER_COLOR, on ? P_BTNON : P_EDGE);
  ObjectSetInteger(0, nm, OBJPROP_STATE, false);
}
int PTitle(int y) {
  PText(PX0 + KX, y, gName, P_TEXT, 11, true);
  int sx = PX0 + KX + TW(gName, 11, true) + 8;
  PText(sx, y + 3, _Symbol, P_MUTED);
  if (gFOk) PText(PX0 + gPW - KX, y, Px(gFpx), P_GOLD, 11, true, ANCHOR_RIGHT_UPPER);
  return y + MathMax(26, TH(11) + 8);
}
// a row of coloured items that wraps onto a new line when it runs out of room
int PItems(int y, string &items[], color &cols[], int fs = 8) {
  int x = PX0 + KX, lh = MathMax(16, TH(fs) + 4);
  for (int k = 0; k < ArraySize(items); k++) {
    int w = TW(items[k], fs);
    if (x > PX0 + KX && x + w > PX0 + gPW - KX) { x = PX0 + KX; y += lh; }
    PText(x, y, items[k], cols[k], fs); x += w + 14;
  }
  return y + lh;
}
int PagePA(int y, long now) {
  y = PTitle(y);
  y = PPara(PX0 + KX, y, PaSummary(), FullW(), P_TEXT, 17) + 8;
  if (!gFOk) return y;
  int dT = gFD.trend, hT = gFF.trend;
  y = PRow(y, "Daily trend", UpWord(dT), UpCol(dT), "", "Swing high " + PxN(gFD.hi) + ", swing low " + PxN(gFD.lo) + ". " + Flip(gFD, "Daily"));
  y = PRow(y, "4H trend", UpWord(hT), UpCol(hT), dT != 0 ? (hT == dT ? "with the Daily" : "against the Daily") : "", "Swing high " + PxN(gFF.hi) + ", swing low " + PxN(gFF.lo) + ". " + Flip(gFF, "4H"));
  if (!IsNA(gFRng)) {
    string v = gFRng > 1 ? "Above the 4H range" : gFRng < 0 ? "Below the 4H range" : IntegerToString((int)MathRound(gFRng * 100)) + "% up the 4H range";
    PText(PX0 + KX, y, "Where price is", P_MUTED); PText(PX0 + VX, y, v, P_TEXT, 9, true); y += MathMax(19, TH(9) + 6);
    // the range bar: the 4H swing low on the left, the swing high on the right
    int th8 = TH(8);
    PBox(PX0 + VX, y + th8 / 2 - 2, 200, 4, P_TRACK);
    PBox(PX0 + VX + (int)MathRound(MathMax(0, MathMin(1, gFRng)) * 196), y + th8 / 2 - 6, 4, 12, P_GOLD);
    PText(PX0 + VX + 210, y, "low → high", P_MUTED, 8);
    y += MathMax(15, th8 + 4); y = PPara(PX0 + VX, y, WhereText(), ValueW(), P_DETAIL, 15) + 7;
  }
  if (ArraySize(gV) > 0) {
    SigRec r = gR[gV[0].rec];
    string side = r.dir > 0 ? "Buy " : "Sell ";
    y = PRow(y, "Strategy step", side + (gV[0].st == V_LIVE ? "signal live now" : "limit order out"), r.dir > 0 ? P_UP : P_DOWN, "",
             "Entry " + Px(r.entry) + ", stop " + Px(r.sl) + ", take profit " + Px(r.tp) + "." + (gClash ? " Swing and intraday point opposite ways: standing aside." : ""));
  } else y = PRow(y, "Strategy step", "Waiting", P_TEXT, "", TgkWait());
  // what the colours on the chart mean (the chart's own colours are brighter, for the black background)
  y += 2;
  string it[]; color ic[]; ArrayResize(it, 6); ArrayResize(ic, 6);
  it[0] = "■ Buy zone"; it[1] = "■ Sell zone"; it[2] = "— Daily swing"; it[3] = "— Value"; it[4] = "··· BOS"; it[5] = "— Signal";
  ic[0] = P_UP; ic[1] = P_DOWN; ic[2] = P_DSW; ic[3] = P_VALUE; ic[4] = P_TEXT; ic[5] = P_GOLD;
  return PItems(y, it, ic) + 2;
}
int PageToday(int y, long now) {
  y = PTitle(y);
  if (!gFOk) return PPara(PX0 + KX, y, "Reading the market…", FullW(), P_TEXT, 17);
  double mv = gFpx - gFToday.o, dr = gFDayHi - gFDayLo;
  y = PRow(y, "Today", PctOf(mv, gFToday.o), mv >= 0 ? P_UP : P_DOWN, "from the open",
           "Range " + Px(dr) + (!IsNA(gFAtrD) && gFAtrD > 0 ? ", " + IntegerToString((int)MathRound(dr / gFAtrD * 100)) + "% of a normal day (14-day average " + Px(gFAtrD) + ")" : ""));
  if (gFHasY) {
    y = PRow(y, "Yesterday's high", Px(gFYest.h), P_YDAY, "", LiqText(gFPdh, gFYest.h));
    y = PRow(y, "Yesterday's low", Px(gFYest.l), P_YDAY, "", LiqText(gFPdl, gFYest.l));
  }
  int ix[]; int n = RecentPats(now, ix); if (n > 4) n = 4;
  int lh = MathMax(17, TH(9) + 4);
  PText(PX0 + KX, y, "Chart patterns", P_MUTED); PText(PX0 + KX, y + lh - 2, "last 2 days", P_MUTED, 8);
  if (n == 0) { PText(PX0 + VX, y, "None", P_TEXT, 9, true); y += 2 * lh; }
  for (int j = 0; j < n; j++) {
    int k = ix[j];
    string dw = gPat[k].dir > 0 ? "up" : "down";
    string lb[]; int nl = Wrap(PatLbl(k), ValueW() - TW("down", 9, true) - 12, lb);
    for (int q = 0; q < nl; q++) { PText(PX0 + VX, y, lb[q], P_TEXT); if (q == 0) PText(PX0 + gPW - KX, y, dw, gPat[k].dir > 0 ? P_UP : P_DOWN, 9, true, ANCHOR_RIGHT_UPPER); y += lh; }
  }
  if (n == 1) y += lh / 2;   // room for "last 2 days"
  if (n > 0) y = PPara(PX0 + VX, y + 2, "Patterns are support, not a reason to trade.", ValueW(), P_MUTED, 15);
  return y + 6;
}
// the zones table: column positions come from the widest text in each column
int gZc[6];
void ZoneCells(int k, string away, string &c[]) {
  ArrayResize(c, 6);
  c[0] = TfLbl(gPaZ[k].tf) + " " + PoiName(gPaZ[k].type);
  c[1] = gPaZ[k].dir > 0 ? "buy" : "sell";
  c[2] = Px(gPaZ[k].bot) + "–" + Px(gPaZ[k].top);
  c[3] = away;
  c[4] = TShort(gPaZ[k].t);
  c[5] = gPaZ[k].swn > 0 ? IntegerToString(gPaZ[k].swn) + "×" : "–";
}
void ZoneMeasure(int k, string away, int &w[]) {
  string c[]; ZoneCells(k, away, c);
  for (int q = 0; q < 6; q++) w[q] = MathMax(w[q], TW(c[q]));
}
void ZoneRow(int y, int k, string away) {
  int d = gPaZ[k].dir; string c[]; ZoneCells(k, away, c);
  PText(PX0 + KX, y, "■", d > 0 ? P_UP : P_DOWN, 8);
  PText(gZc[0], y, c[0], P_TEXT);
  PText(gZc[1], y, c[1], d > 0 ? P_UP : P_DOWN);
  PText(gZc[2], y, c[2], P_TEXT);
  PText(gZc[3], y, c[3], away == "inside" ? P_GOLD : P_DETAIL);
  PText(gZc[4], y, c[4], P_DETAIL);
  PText(gZc[5], y, c[5], P_DETAIL);
}
int PageZones(int y, long now) {
  y = PTitle(y);
  if (!gFOk) return PPara(PX0 + KX, y, "Reading the market…", FullW(), P_TEXT, 17);
  int na = ArraySize(gAb), ni = ArraySize(gIn), nb = ArraySize(gBe);
  if (na + ni + nb == 0) return PPara(PX0 + KX, y, "No untouched zones near price right now.", FullW(), P_TEXT, 17) + 4;
  string hd[6] = { "Zone", "", "Price", "Away", "Formed", "Swept" };
  int w[]; ArrayResize(w, 6); for (int q = 0; q < 6; q++) w[q] = TW(hd[q], 8);
  for (int j = 0; j < na; j++) ZoneMeasure(gAb[j], PctOf(gPaZ[gAb[j]].bot - gFpx, gFpx), w);
  for (int j = 0; j < ni; j++) ZoneMeasure(gIn[j], "inside", w);
  for (int j = 0; j < nb; j++) ZoneMeasure(gBe[j], PctOf(gPaZ[gBe[j]].top - gFpx, gFpx), w);
  gZc[0] = PX0 + KX + 14;
  for (int q = 1; q < 6; q++) gZc[q] = gZc[q - 1] + w[q - 1] + (q == 1 ? 10 : 16);
  int right = gZc[5] + w[5] + KX - PX0; if (right > gPW) gPW = right;   // the panel widens to fit the table
  for (int q = 0; q < 6; q++) if (hd[q] != "") PText(gZc[q], y, hd[q], P_MUTED, 8);
  int lh = MathMax(18, TH(9) + 5);
  y += lh;
  // sell zones above price (farthest first), zones price is inside, then buy zones below
  for (int j = na - 1; j >= 0; j--) { ZoneRow(y, gAb[j], PctOf(gPaZ[gAb[j]].bot - gFpx, gFpx)); y += lh; }
  // where price is now, between the zones above and below
  string pn = "price now " + Px(gFpx);
  PText(gZc[0], y + 1, pn, P_GOLD, 8);
  int lx = gZc[0] + TW(pn, 8) + 10;
  PBox(lx, y + TH(8) / 2 + 1, PX0 + gPW - KX - lx, 1, P_EDGE); y += lh + 2;
  for (int j = 0; j < ni; j++) { ZoneRow(y, gIn[j], "inside"); y += lh; }
  for (int j = 0; j < nb; j++) { ZoneRow(y, gBe[j], PctOf(gPaZ[gBe[j]].top - gFpx, gFpx)); y += lh; }
  y = PPara(PX0 + KX, y + 4, "Formed is your time. Swept: how often price ran through the zone's far edge and closed back.", FullW(), P_MUTED, 15);
  return y + 4;
}
int PageSignals(int y, long now) {
  bool algo = TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED);
  PText(PX0 + KX, y, "Signals", P_TEXT, 11, true);
  y += MathMax(24, TH(11) + 6);
  y = PPara(PX0 + KX, y, algo ? "Auto trading on" : "ALGO TRADING OFF: drawing only, no trades or alerts", FullW(), algo ? P_UP : P_DOWN, 17, 9, true);
  y = PPara(PX0 + KX, y, "Broker clock " + ClockText(), FullW(), P_MUTED, 15, 8) + 4;
  if (StringLen(gDataNote) > 0) y = PPara(PX0 + KX, y, gDataNote, FullW(), P_GOLD, 16) + 4;
  int ord[ED_N]; ord[0] = ED_SWP; ord[1] = ED_SMC; ord[2] = ED_MOM; ord[3] = ED_DIP; ord[4] = ED_GOLD; // your SMC rules first
  for (int o = 0; o < ED_N; o++) { int m = ord[o]; if (EdgeHere(m)) y = PPara(PX0 + KX, y, EdgeLine(m, now), FullW(), EdgeTicket(m) > 0 ? P_UP : EdgeMode(m) != STACK_OFF ? P_TEXT : P_MUTED, 16) + 4; }
  if (StringLen(gEdNote) > 0) y = PPara(PX0 + KX, y, gEdNote, FullW(), P_GOLD, 16) + 4;
  PText(PX0 + KX, y + 2, "Your strategy's signals, original stops and targets", P_MUTED, 8); y += MathMax(18, TH(8) + 6);
  for (int stk = 0; stk < 3; stk++) y = PPara(PX0 + KX, y, StackLine(stk, now), FullW(), StackOn(stk) ? P_TEXT : P_MUTED, 16) + 4;
  y += 4;
  if (gClash) y = PPara(PX0 + KX, y, "Stand aside: swing and intraday point opposite ways", FullW(), P_GOLD, 16);
  else if (ArraySize(gV) > 0) {
    SigRec r = gR[gV[0].rec];
    string t = StringFormat("%s: %s %s · %s · don't enter past %s", gV[0].st == V_LIVE ? "Enter now" : "Order waiting", r.dir > 0 ? "buy" : "sell", gV[0].st == V_LIVE ? "at market" : "limit " + Px(r.entry), Levels(r), Px(RunLevel(r)));
    y = PPara(PX0 + KX, y, t, FullW(), r.dir > 0 ? P_UP : P_DOWN, 16);
    y = PPara(PX0 + KX, y, PatLine(r.dir, now), FullW(), P_DETAIL, 15);
  } else y = PPara(PX0 + KX, y, "Original signals: nothing to do now", FullW(), P_TEXT, 16);
  y += 6;
  y = PPara(PX0 + KX, y, PlanText, FullW(), P_DETAIL, 15);
  if (StringLen(gPlanStop) > 0) y = PPara(PX0 + KX, y, "PLAN LIMIT: " + gPlanStop, FullW(), P_DOWN, 16);
  if (StringLen(gLastAction) > 0) y = PPara(PX0 + KX, y + 4, "Last: " + gLastAction, FullW(), P_MUTED, 15);
  return y + 6;
}
void DrawPanel(long now) {
  if (!ShowPanel) { ObjectsDeleteAll(0, "SMC.p"); return; }
  UiScale();
  string bg = "SMC.p.bg";
  if (ObjectFind(0, bg) < 0) { ObjectCreate(0, bg, OBJ_RECTANGLE_LABEL, 0, 0, 0); CHide(bg); } // made first, so it stays under the text
  // tabs as wide as their longest name needs, and the panel at least as wide as the tabs
  string bt[5] = { "Price action", "Today", "Zones", "Signals", "Hide" };
  int mw = 0; for (int k = 0; k < 5; k++) mw = MathMax(mw, TW(bt[k]));
  gBtnW = MathMax(101, mw + 20);
  gPW = MathMax(PW0, 5 * (gBtnW + 4) + 12);
  PButton(0, "Price action", !gHide && gPage == PG_PA);
  PButton(1, "Today", !gHide && gPage == PG_TODAY);
  PButton(2, "Zones", !gHide && gPage == PG_ZONES);
  PButton(3, "Signals", !gHide && gPage == PG_SIGNALS);
  PButton(4, gHide ? "Show" : "Hide", false);
  gPt = 0; gPb = 0; gMaxR = 0;
  int top = PY0 + 8 + MathMax(24, TH(9) + 8);
  int y = top + 12;
  if (!gHide) y = gPage == PG_TODAY ? PageToday(y, now) : gPage == PG_ZONES ? PageZones(y, now) : gPage == PG_SIGNALS ? PageSignals(y, now) : PagePA(y, now);
  // the white box covers every word: as wide as the widest line, as tall as the page
  int w = MathMax(gPW, gMaxR - PX0 + KX);
  ObjectSetInteger(0, bg, OBJPROP_CORNER, CORNER_LEFT_UPPER);
  ObjectSetInteger(0, bg, OBJPROP_XDISTANCE, S(PX0)); ObjectSetInteger(0, bg, OBJPROP_YDISTANCE, S(PY0));
  ObjectSetInteger(0, bg, OBJPROP_XSIZE, S(w));
  ObjectSetInteger(0, bg, OBJPROP_YSIZE, S(gHide ? top - PY0 + 8 : y - PY0 + 6));
  ObjectSetInteger(0, bg, OBJPROP_BGCOLOR, P_PANEL); ObjectSetInteger(0, bg, OBJPROP_BORDER_TYPE, BORDER_FLAT); ObjectSetInteger(0, bg, OBJPROP_COLOR, P_EDGE);
  for (int k = gPt; k < gPtPrev; k++) ObjectDelete(0, "SMC.pt." + IntegerToString(k));
  for (int k = gPb; k < gPbPrev; k++) ObjectDelete(0, "SMC.pb." + IntegerToString(k));
  gPtPrev = gPt; gPbPrev = gPb;
}
void Draw(long now) {
  double px = SymbolInfoDouble(_Symbol, SYMBOL_BID);
  PaFacts(now, px);
  DrawChart();
  DrawPanel(now);
  ChartRedraw();
}

//+------------------------------------------------------------------+
//| events                                                            |
//+------------------------------------------------------------------+
// Strategy Tester without a chart: skip the drawing, and skip your strategy's engines while they are not set to trade
bool Fast() { return MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE); }
bool StacksTrade() { return StackTrades(0) || StackTrades(1) || StackTrades(2); }
datetime gLastSlot = 0;
void Process(bool force) {
  datetime m15 = iTime(_Symbol, PERIOD_M15, 1), srv = TimeTradeServer();
  bool newBar = m15 != 0 && m15 != gLastM15, stacks = !Fast() || StacksTrade();
  if (!force && !newBar && srv == gLastProc) return;
  gLastProc = srv; long now = NowUtcMs();
  // in the fast path nothing can change between two 15-minute marks unless a signal still waits for its entry
  if (!stacks) { datetime slot = srv / 900; if (!force && slot == gLastSlot && !gPlanDirty && StringLen(gEdNote) == 0 && !EdgePending(now)) return; gLastSlot = slot; gLastM15 = m15; }
  EdgeUpdate(now);
  if (stacks && (newBar || !gReady)) { if (RunEngines()) { gReady = true; gLastM15 = m15; SmcTrendData(); } }
  else if (!stacks && newBar && EdgeOn(ED_SMC) && SmcUp() && EdgeTicket(ED_SMC) == 0 && RunEngines()) SmcTrendData(); // the Strategy Tester: only when a buy could be taken
  double px = SymbolInfoDouble(_Symbol, SYMBOL_BID);
  if (gReady) BuildView(now, px);
  CheckPlan(now); gPlanDirty = false;
  // Algo Trading off (the toolbar button or the EA's own tick box): the EA only draws, it neither trades nor alerts.
  // This also keeps a second copy (e.g. your own MT5 next to a virtual server) from sending every alert twice.
  if (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED)) {
    EdgeManage(now);
    if (gReady) { ManagePositions(now); ManageOrders(now, TradeRec()); }
    if (StringLen(gPlanStop) > 0) NotifyOnce("planstop" + gPlanKey, "plan limit reached: " + gPlanStop + ". No new trades.");
    EdgeEnter(now);
    if (gReady) NewEntries(now, px);
  }
  if (!Fast()) Draw(now);
}
// the tests charged the US interest rate plus 3% a year on buys held overnight: say so when this broker charges much more
void SwapNote() {
  double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID), sw = SymbolInfoDouble(_Symbol, SYMBOL_SWAP_LONG), yr = 0; long md = SymbolInfoInteger(_Symbol, SYMBOL_SWAP_MODE); if (!(bid > 0)) return;
  if (md == SYMBOL_SWAP_MODE_POINTS) yr = sw * SymbolInfoDouble(_Symbol, SYMBOL_POINT) * 365 / bid * 100;
  else if (md == SYMBOL_SWAP_MODE_INTEREST_CURRENT || md == SYMBOL_SWAP_MODE_INTEREST_OPEN) yr = sw;
  else { Print("SMC: overnight charge on buys: ", DoubleToString(sw, 2), " (this broker states it in money or another way; see the symbol's Specification)"); return; }
  Print("SMC: holding a buy overnight costs about ", DoubleToString(-yr, 1), "% a year here", -yr > 10 ? ". That is more than the tests charged: the index dip and gold trend rules will earn less than the README shows" : "");
}
int OnInit() {
  DetectClock();
  gName = NameOf(_Symbol); EdgeMarket(MarketKind(_Symbol) == 5);
  gSpread = EngineSpread >= 0 ? EngineSpread : (MarketKind(_Symbol) == 1 ? 0.30 : MarketKind(_Symbol) == 2 ? 0.5 : MarketKind(_Symbol) == 3 ? 1.5 : 0);
  if (EngineSpread < 0 && MarketKind(_Symbol) == 0) Print("SMC: ", _Symbol, " is not a market this EA knows (gold, US 500, NASDAQ 100, US 30, Germany 40): the tested rules do not trade here, engine spread 0. If it is one of them, set 'Which market this chart is'.");
  gNetting = AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING;
  gMaxPer = gNetting ? 1 : MathMax(1, MaxPerMarket);
  if (gNetting && MaxPerMarket > 1) Print("SMC: this is a netting account: one trade per market.");
  trade.SetTypeFillingBySymbol(_Symbol);
  trade.SetDeviationInPoints(50);
  trade.LogLevel(LOG_LEVEL_ERRORS);
  CleanMemory();
  Comment("");
  ApplyChartColors();
  if (GlobalVariableCheck(PageKey())) { int pg = (int)GlobalVariableGet(PageKey()); gHide = pg >= 10; gPage = pg % 10; }
  gStkDir[0] = 0; gStkDir[1] = 0; gStkPhase[0] = 0; gStkPhase[1] = 0;
  Print("SMC: ", gName, " (", _Symbol, ") · broker clock ", ClockText(), " · engine spread ", DoubleToString(gSpread, 2), " · your strategy's risk ", DoubleToString(RiskPercent, 2), "%");
  if (!MQLInfoInteger(MQL_TESTER) && PushAlerts && !TerminalInfoInteger(TERMINAL_NOTIFICATIONS_ENABLED))
    Print("SMC: push alerts are off in MetaTrader 5. Tools > Options > Notifications: enable them and enter your MetaQuotes ID (from the MT5 app on your phone).");
  for (int m = 0; m < ED_N; m++) { gEdOk[m] = false; gEdTry[m] = 0; }
  gEdLast = 0; gSwLast = 0; gSwT = 0; gSmT = 0; gDdDirty = true; gPlanDirty = true;
  EventSetTimer(1);
  Process(true);
  for (int m = 0; m < ED_N; m++) if (EdgeOn(m)) Print("SMC: ", EdgeLine(m, NowUtcMs()));
  SwapNote();
  return INIT_SUCCEEDED;
}
void OnDeinit(const int reason) { EventKillTimer(); Comment(""); ObjectsDeleteAll(0, "SMC.p"); ObjectsDeleteAll(0, "SMC.c."); ChartRedraw(); }
// panel buttons, and redraw the zones and level names when the chart is scrolled or zoomed
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam) {
  if (id == CHARTEVENT_OBJECT_CLICK && StringFind(sparam, "SMC.p.b") == 0) {
    int b = (int)StringToInteger(StringSubstr(sparam, 7));
    if (b == 4) gHide = !gHide; else { gPage = b; gHide = false; }
    GlobalVariableSet(PageKey(), gPage + (gHide ? 10 : 0));
    DrawPanel(NowUtcMs()); ChartRedraw();
  }
  if (id == CHARTEVENT_CHART_CHANGE && gFOk) { DrawChart(); ChartRedraw(); }
}
void OnTick() { Process(false); }
void OnTimer() { Process(false); }
// stop loss / take profit hits at the broker
void OnTradeTransaction(const MqlTradeTransaction &tr, const MqlTradeRequest &req, const MqlTradeResult &res) {
  if (tr.type == TRADE_TRANSACTION_DEAL_ADD) { gDdDirty = true; gPlanDirty = true; } // any market: the plan's limits count them all
  if (tr.type != TRADE_TRANSACTION_DEAL_ADD || tr.symbol != _Symbol) return;
  if (!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) || !MQLInfoInteger(MQL_TRADE_ALLOWED)) return; // drawing only: no alerts
  if (!HistoryDealSelect(tr.deal)) return;
  long en = HistoryDealGetInteger(tr.deal, DEAL_ENTRY), own = HistoryDealGetInteger(tr.deal, DEAL_POSITION_ID);
  if (!OurMagic(HistoryDealGetInteger(tr.deal, DEAL_MAGIC)) && (en == DEAL_ENTRY_IN || !GHas(JKey((ulong)own, "stk")))) return;
  if (en != DEAL_ENTRY_OUT && en != DEAL_ENTRY_OUT_BY) {
    if (en != DEAL_ENTRY_IN) return;
    ulong ord = (ulong)HistoryDealGetInteger(tr.deal, DEAL_ORDER);
    if (!HistoryOrderSelect(ord)) return;
    long ty = HistoryOrderGetInteger(ord, ORDER_TYPE);
    ulong pid = (ulong)HistoryDealGetInteger(tr.deal, DEAL_POSITION_ID);
    if (pid != ord) JCopy(ord, pid);
    JLine(ty == ORDER_TYPE_BUY_LIMIT || ty == ORDER_TYPE_SELL_LIMIT ? "limit filled" : "market entry", pid, HistoryDealGetDouble(tr.deal, DEAL_PRICE), HistoryDealGetDouble(tr.deal, DEAL_VOLUME), "", "", "");
    if (ty == ORDER_TYPE_BUY_LIMIT || ty == ORDER_TYPE_SELL_LIMIT) Notify(StringFormat("%s limit order filled at %s", ty == ORDER_TYPE_BUY_LIMIT ? "buy" : "sell", Px(HistoryDealGetDouble(tr.deal, DEAL_PRICE))));
    return;
  }
  long why = HistoryDealGetInteger(tr.deal, DEAL_REASON);
  double pnl = HistoryDealGetDouble(tr.deal, DEAL_PROFIT) + HistoryDealGetDouble(tr.deal, DEAL_SWAP) + HistoryDealGetDouble(tr.deal, DEAL_COMMISSION);
  string w = why == DEAL_REASON_SL ? "stop loss hit" : why == DEAL_REASON_TP ? "take profit hit" : why == DEAL_REASON_SO ? "stop out" : "";
  ulong pid = (ulong)HistoryDealGetInteger(tr.deal, DEAL_POSITION_ID); double rm = GGet(JKey(pid, "risk"));
  JLine("exit", pid, HistoryDealGetDouble(tr.deal, DEAL_PRICE), HistoryDealGetDouble(tr.deal, DEAL_VOLUME), rm > 0 ? StringFormat("%.2f", pnl / rm) : "",
        StringFormat("%.2f", pnl), w != "" ? w : why == DEAL_REASON_EXPERT ? "closed by the EA (strategy exit or time limit)" : "closed by hand");
  if (!PositionSelectByTicket(pid)) { JForget(pid); GSet(OwnKey((long)pid), 1); }
  if (w != "") Notify(StringFormat("%s at %s · %+.2f %s", w, Px(HistoryDealGetDouble(tr.deal, DEAL_PRICE)), pnl, AccountInfoString(ACCOUNT_CURRENCY)));
}
//+------------------------------------------------------------------+
