// A small stand-in for MetaTrader 5, enough to compile mt5/SMC_Signals_EA.mq5 as C++ and run it on
// historical candles with a simulated broker (sim.cpp). Not MetaTrader: fills are simple (limit at its
// price, stop and target at their level), one symbol, hedging account. It checks the EA's logic, not MQL5 syntax.
#pragma once
#include "shim.h"
#include <map>
#include <cstdarg>
#include <ctime>
#include <cstring>
#include <algorithm>
#include <iostream>
typedef long datetime;
#include <sys/types.h> // ulong = unsigned long (64-bit here)
typedef unsigned int uint;
typedef unsigned short ushort;

// ---------- strings
inline string ToStr(const string &s) { return s; }
inline string ToStr(const char *s) { return s; }
inline string ToStr(double v) { char b[64]; snprintf(b, 64, "%.8g", v); return b; }
inline string ToStr(int v) { return std::to_string(v); }
inline string ToStr(long v) { return std::to_string(v); }
inline string ToStr(ulong v) { return std::to_string(v); }
inline string ToStr(uint v) { return std::to_string(v); }
inline string ToStr(bool v) { return v ? "true" : "false"; }
inline const char *Conv(const string &s) { return s.c_str(); }
template <class T> T Conv(T v) { return v; }
template <class... A> string StringFormat(const string &f0, A... a) {
  string f = f0; size_t p; while ((p = f.find("I64")) != string::npos) f.replace(p, 3, "ll");
  char b[4096]; snprintf(b, sizeof b, f.c_str(), Conv(a)...); return b;
}
inline void PrintAll(std::ostream &) {}
template <class T, class... A> void PrintAll(std::ostream &o, T v, A... a) { o << ToStr(v); PrintAll(o, a...); }
extern bool gMockQuiet;
template <class... A> void Print(A... a) { if (!gMockQuiet) { PrintAll(std::cout, a...); std::cout << "\n"; } }
inline int StringLen(const string &s) { return (int)s.size(); }
inline int StringFind(const string &s, const string &w, int from = 0) { size_t p = s.find(w, from); return p == string::npos ? -1 : (int)p; }
inline string StringSubstr(const string &s, int a, int n = -1) { if (a >= (int)s.size()) return ""; return n < 0 ? s.substr(a) : s.substr(a, n); }
inline bool StringToUpper(string &s) { for (auto &c : s) c = toupper(c); return true; }
inline int StringTrimLeft(string &s) { size_t k = s.find_first_not_of(" \t"); s = k == string::npos ? "" : s.substr(k); return 0; }
inline int StringTrimRight(string &s) { size_t k = s.find_last_not_of(" \t"); s = k == string::npos ? "" : s.substr(0, k + 1); return 0; }
inline long StringToInteger(const string &s) { return atol(s.c_str()); }
inline int StringSplit(const string &s, ushort sep, std::vector<string> &out) { out.clear(); string cur; for (char c : s) { if (c == (char)sep) { out.push_back(cur); cur.clear(); } else cur += c; } out.push_back(cur); return (int)out.size(); }
inline string DoubleToString(double v, int dg) { char b[64]; snprintf(b, 64, "%.*f", dg, v); return b; }
#define TIME_DATE 1
#define TIME_SECONDS 4
#define TIME_MINUTES 2
inline string TimeToString(datetime t, int mode = TIME_DATE | TIME_MINUTES) { time_t tt = t; struct tm g; gmtime_r(&tt, &g); char b[64];
  if ((mode & TIME_DATE) && (mode & TIME_SECONDS)) strftime(b, 64, "%Y.%m.%d %H:%M:%S", &g); else if ((mode & TIME_DATE) && (mode & TIME_MINUTES)) strftime(b, 64, "%Y.%m.%d %H:%M", &g); else if (mode & TIME_DATE) strftime(b, 64, "%Y.%m.%d", &g); else strftime(b, 64, "%H:%M", &g); return b; }
struct MqlDateTime { int year, mon, day, hour, min, sec, day_of_week, day_of_year; };
template <class T> void ZeroMemory(T &x) { memset(&x, 0, sizeof x); }
inline bool TimeToStruct(datetime t, MqlDateTime &d) { time_t tt = t; struct tm g; gmtime_r(&tt, &g); d.year = g.tm_year + 1900; d.mon = g.tm_mon + 1; d.day = g.tm_mday; d.hour = g.tm_hour; d.min = g.tm_min; d.sec = g.tm_sec; d.day_of_week = g.tm_wday; d.day_of_year = g.tm_yday; return true; }
inline datetime StructToTime(MqlDateTime &d) { struct tm g; memset(&g, 0, sizeof g); g.tm_year = d.year - 1900; g.tm_mon = d.mon - 1; g.tm_mday = d.day; g.tm_hour = d.hour; g.tm_min = d.min; g.tm_sec = d.sec; return timegm(&g); }
inline double MathCeil(double x) { return std::ceil(x); }
inline double MathLog10(double x) { return std::log10(x); }
inline double NormalizeDouble(double x, int dg) { double m = std::pow(10.0, dg); return std::round(x * m) / m; }
template <class T> bool ArraySetAsSeries(std::vector<T> &, bool) { return true; }
template <class T> int ArrayRemove(std::vector<T> &a, int from, int n) { a.erase(a.begin() + from, a.begin() + std::min((int)a.size(), from + n)); return 1; }

// ---------- enums
enum ENUM_TIMEFRAMES { PERIOD_M15 = 15, PERIOD_H1 = 60 };
enum ENUM_ORDER_TYPE { ORDER_TYPE_BUY, ORDER_TYPE_SELL, ORDER_TYPE_BUY_LIMIT, ORDER_TYPE_SELL_LIMIT, ORDER_TYPE_BUY_STOP, ORDER_TYPE_SELL_STOP, ORDER_TYPE_BUY_STOP_LIMIT, ORDER_TYPE_SELL_STOP_LIMIT };
enum ENUM_ORDER_TYPE_TIME { ORDER_TIME_GTC, ORDER_TIME_DAY, ORDER_TIME_SPECIFIED };
enum { POSITION_TYPE_BUY = 0, POSITION_TYPE_SELL = 1 };
enum { DEAL_ENTRY_IN, DEAL_ENTRY_OUT, DEAL_ENTRY_INOUT, DEAL_ENTRY_OUT_BY };
enum { DEAL_REASON_CLIENT, DEAL_REASON_EXPERT = 3, DEAL_REASON_SL, DEAL_REASON_TP, DEAL_REASON_SO };
enum PROP { POSITION_SYMBOL, POSITION_MAGIC, POSITION_COMMENT, POSITION_IDENTIFIER, POSITION_TIME, POSITION_SL, POSITION_TP, POSITION_VOLUME, POSITION_TYPE, POSITION_PRICE_OPEN, POSITION_PROFIT, POSITION_SWAP,
  ORDER_SYMBOL, ORDER_MAGIC, ORDER_COMMENT, ORDER_TYPE,
  DEAL_MAGIC, DEAL_ENTRY, DEAL_TIME, DEAL_POSITION_ID, DEAL_PROFIT, DEAL_SWAP, DEAL_COMMISSION, DEAL_FEE, DEAL_PRICE, DEAL_REASON, DEAL_ORDER, DEAL_VOLUME,
  SYMBOL_BID, SYMBOL_ASK, SYMBOL_POINT, SYMBOL_DIGITS, SYMBOL_TRADE_TICK_SIZE, SYMBOL_TRADE_TICK_VALUE, SYMBOL_VOLUME_MIN, SYMBOL_VOLUME_MAX, SYMBOL_VOLUME_STEP, SYMBOL_TRADE_STOPS_LEVEL, SYMBOL_EXPIRATION_MODE, SYMBOL_SWAP_LONG, SYMBOL_SWAP_MODE,
  ACCOUNT_BALANCE, ACCOUNT_MARGIN_FREE, ACCOUNT_CURRENCY, ACCOUNT_COMPANY, ACCOUNT_MARGIN_MODE,
  TERMINAL_NOTIFICATIONS_ENABLED, TERMINAL_TRADE_ALLOWED, TERMINAL_SCREEN_DPI, MQL_TESTER, MQL_VISUAL_MODE, MQL_TRADE_ALLOWED };
enum { SYMBOL_SWAP_MODE_POINTS = 1, SYMBOL_SWAP_MODE_INTEREST_CURRENT = 5, SYMBOL_SWAP_MODE_INTEREST_OPEN = 6 };
#define SYMBOL_EXPIRATION_SPECIFIED 4
#define ACCOUNT_MARGIN_MODE_RETAIL_HEDGING 2
#define TRADE_RETCODE_DONE 10009u
#define TRADE_RETCODE_PLACED 10008u
#define INIT_SUCCEEDED 0
enum ENUM_LOG_LEVELS { LOG_LEVEL_NO, LOG_LEVEL_ERRORS, LOG_LEVEL_ALL };
enum { TRADE_TRANSACTION_DEAL_ADD = 6 };
struct MqlRates { datetime time; double open, high, low, close; long tick_volume; int spread; long real_volume; };
struct MqlTradeTransaction { ulong deal; ulong order; string symbol; int type; };
struct MqlTradeRequest { int x; };
struct MqlTradeResult { int x; };

// ---------- the simulated broker
struct MPos { ulong ticket; int dir; double vol, price, sl, tp; long magic; string comment; datetime time; double swap = 0; };
struct MOrd { ulong ticket; int type; double vol, price, sl, tp; long magic; string comment; datetime exp; int tt; datetime setup; };
struct MDeal { ulong ticket, order, pos; datetime time; int entry, reason, dir; long magic; double price, vol, profit; string sym; double swap = 0; };
struct MBroker {
  string sym = "XAUUSD"; double contract = 100, spread = 0.30, balance = 90000, leverage = 100; int digits = 2; double minLot = 0.01, lotStep = 0.01; long offsetMode = 0; // 0 = server = UTC
  datetime now = 0; double bid = 0, ask = 0; ulong next = 1000;
  std::vector<MqlRates> m15, h1; int f15 = -1, f1 = -1; MqlRates p15, p1; // forming candles so far
  std::vector<MPos> pos; std::vector<MOrd> ord; std::vector<MDeal> deals; std::vector<MOrd> ordHist;
  std::vector<ulong> newDeals; std::map<string, std::pair<double, datetime>> gv; string comment;
  int selPos = -1, selOrd = -1; std::vector<MDeal> sel; bool tester = false, visual = false; bool hedging = true;
};
extern MBroker B;
inline const string &SymRef() { return B.sym; }
#define _Symbol (SymRef())
inline double ProfitOf(int dir, double vol, double open, double close) { return dir * (close - open) * vol * B.contract; }
inline ulong NewTicket() { return B.next++; }
inline void AddDeal(ulong order, ulong posId, int entry, int reason, int dir, long magic, double price, double vol, double profit, double swap = 0) {
  MDeal d{NewTicket(), order, posId, B.now, entry, reason, dir, magic, price, vol, profit, B.sym, swap}; B.deals.push_back(d); B.newDeals.push_back(d.ticket); B.balance += profit + swap;
}
// as in MetaTrader: a stop or target keeps the trade's magic number, a close by an EA or by hand has the number of that request
inline void ClosePos(int k, double px, int reason, long magic = -1) { MPos p = B.pos[k]; AddDeal(0, p.ticket, DEAL_ENTRY_OUT, reason, -p.dir, magic < 0 ? p.magic : magic, px, p.vol, ProfitOf(p.dir, p.vol, p.price, px), p.swap); B.pos.erase(B.pos.begin() + k); }

// ---------- account, symbol, terminal
inline double SymbolInfoDouble(const string &, int p) {
  switch (p) { case SYMBOL_BID: return B.bid; case SYMBOL_ASK: return B.ask; case SYMBOL_POINT: return 0.01; case SYMBOL_TRADE_TICK_SIZE: return 0.01; case SYMBOL_TRADE_TICK_VALUE: return 0.01 * B.contract;
    case SYMBOL_VOLUME_MIN: return B.minLot; case SYMBOL_VOLUME_MAX: return 100; case SYMBOL_VOLUME_STEP: return B.lotStep; case SYMBOL_SWAP_LONG: return -8; } return 0; }
inline long SymbolInfoInteger(const string &, int p) { switch (p) { case SYMBOL_DIGITS: return B.digits; case SYMBOL_TRADE_STOPS_LEVEL: return 0; case SYMBOL_EXPIRATION_MODE: return 1 | 2 | 4 | 8; case SYMBOL_SWAP_MODE: return SYMBOL_SWAP_MODE_INTEREST_CURRENT; } return 0; }
inline double AccountInfoDouble(int p) { if (p == ACCOUNT_BALANCE) return B.balance; if (p == ACCOUNT_MARGIN_FREE) { double m = 0; for (auto &x : B.pos) m += x.vol * x.price * B.contract / B.leverage; return B.balance - m; } return 0; }
inline string AccountInfoString(int p) { return p == ACCOUNT_CURRENCY ? "ZAR" : "Sim broker"; }
inline long AccountInfoInteger(int p) { return p == ACCOUNT_MARGIN_MODE ? (B.hedging ? ACCOUNT_MARGIN_MODE_RETAIL_HEDGING : 0) : 0; }
// SIM_DPI: the screen's dpi (96 = no Windows display scaling, 144 = 150%)
inline long SimDpi() { const char *e = getenv("SIM_DPI"); return e ? atol(e) : 96; }
inline long TerminalInfoInteger(int p) { return p == TERMINAL_SCREEN_DPI ? SimDpi() : 1; }
#include "textwidths.h"
struct MFont { bool bold = false; double px = 12; };
inline MFont &CurFont() { static MFont f; return f; }
inline bool TextSetFont(const string &name, int size) {
  CurFont().bold = name.find("Semibold") != string::npos;
  CurFont().px = size < 0 ? (-size / 10.0) * SimDpi() / 72.0 : size;
  return true;
}
inline bool TextGetSize(const string &t, uint &w, uint &h) {
  long sum = 0; int b = CurFont().bold ? 1 : 0;
  for (size_t i = 0; i < t.size();) {
    unsigned char c = t[i]; uint cp; int n;
    if (c < 0x80) { cp = c; n = 1; } else if ((c >> 5) == 6) { cp = c & 31; n = 2; } else if ((c >> 4) == 14) { cp = c & 15; n = 3; } else { cp = c & 7; n = 4; }
    for (int k = 1; k < n && i + k < t.size(); k++) cp = (cp << 6) | (t[i + k] & 63);
    i += n;
    int a = 600;
    if (cp >= 32 && cp < 127) a = TW_ASC[b][cp - 32];
    else for (int k = 0; k < (int)(sizeof(TW_CP) / sizeof(int)); k++) if ((uint)TW_CP[k] == cp) a = TW_EX[b][k];
    sum += a;
  }
  w = (uint)std::ceil(sum * CurFont().px / 1000.0); h = (uint)std::ceil(CurFont().px * 1.21);
  return true;
}
inline long MQLInfoInteger(int p) { return p == MQL_TESTER ? (B.tester ? 1 : 0) : p == MQL_VISUAL_MODE ? (B.visual ? 1 : 0) : 1; }
inline datetime TimeTradeServer() { return B.now; }
inline datetime TimeCurrent() { return B.now; }
inline datetime TimeGMT() { long off = B.offsetMode == 0 ? 0 : 0; (void)off; extern long SimServerOffset(datetime); return B.now - SimServerOffset(B.now) * 3600; }
inline int GetLastError() { return 0; }
inline bool SendNotification(const string &m) { (void)m; return true; }
inline void Alert(const string &m) { (void)m; }
inline void Comment(const string &s) { B.comment = s; }
inline bool EventSetTimer(int) { return true; }
inline void EventKillTimer() {}
// ---------- global variables
inline bool GlobalVariableCheck(const string &k) { return B.gv.count(k) > 0; }
inline double GlobalVariableGet(const string &k) { auto it = B.gv.find(k); return it == B.gv.end() ? 0 : it->second.first; }
inline datetime GlobalVariableSet(const string &k, double v) { B.gv[k] = {v, B.now}; return B.now; }
inline int GlobalVariablesTotal() { return (int)B.gv.size(); }
inline string GlobalVariableName(int i) { auto it = B.gv.begin(); std::advance(it, i); return it->first; }
inline datetime GlobalVariableTime(const string &k) { return B.gv.count(k) ? B.gv[k].second : 0; }
inline bool GlobalVariableDel(const string &k) { return B.gv.erase(k) > 0; }
// ---------- candles: closed ones by shift, and by time (the forming one with the ticks so far)
inline std::vector<MqlRates> &Bars(int tf) { return tf == PERIOD_M15 ? B.m15 : B.h1; }
inline int FormIdx(int tf) { return tf == PERIOD_M15 ? B.f15 : B.f1; }
inline int CopyRates(const string &, int tf, int shift, int count, std::vector<MqlRates> &r) {
  auto &a = Bars(tf); int last = FormIdx(tf) - shift; if (last < 0) return -1; int first = std::max(0, last - count + 1);
  r.assign(a.begin() + first, a.begin() + last + 1); return (int)r.size();
}
inline int CopyRates(const string &, int tf, datetime start, datetime stop, std::vector<MqlRates> &r) {
  auto &a = Bars(tf); int f = FormIdx(tf); r.clear();
  for (int k = std::max(0, f - 400); k <= f; k++) { if (a[k].time < start || a[k].time > stop) continue; r.push_back(k == f ? (tf == PERIOD_M15 ? B.p15 : B.p1) : a[k]); }
  return (int)r.size();
}
inline datetime iTime(const string &, int tf, int shift) { int k = FormIdx(tf) - shift; return k >= 0 ? Bars(tf)[k].time : 0; }
// ---------- positions and orders
inline int PositionsTotal() { return (int)B.pos.size(); }
inline ulong PositionGetTicket(int i) { if (i < 0 || i >= (int)B.pos.size()) return 0; B.selPos = i; return B.pos[i].ticket; }
inline bool PositionSelectByTicket(ulong t) { for (int i = 0; i < (int)B.pos.size(); i++) if (B.pos[i].ticket == t) { B.selPos = i; return true; } return false; }
inline string PositionGetString(int p) { auto &x = B.pos[B.selPos]; return p == POSITION_SYMBOL ? B.sym : x.comment; }
inline long PositionGetInteger(int p) { auto &x = B.pos[B.selPos]; switch (p) { case POSITION_MAGIC: return x.magic; case POSITION_IDENTIFIER: return (long)x.ticket; case POSITION_TIME: return x.time; case POSITION_TYPE: return x.dir > 0 ? POSITION_TYPE_BUY : POSITION_TYPE_SELL; } return 0; }
inline double PositionGetDouble(int p) { auto &x = B.pos[B.selPos]; switch (p) { case POSITION_SL: return x.sl; case POSITION_TP: return x.tp; case POSITION_VOLUME: return x.vol; case POSITION_PRICE_OPEN: return x.price; case POSITION_PROFIT: return ProfitOf(x.dir, x.vol, x.price, x.dir > 0 ? B.bid : B.ask); case POSITION_SWAP: return x.swap; } return 0; }
inline int OrdersTotal() { return (int)B.ord.size(); }
inline ulong OrderGetTicket(int i) { if (i < 0 || i >= (int)B.ord.size()) return 0; B.selOrd = i; return B.ord[i].ticket; }
inline string OrderGetString(int p) { auto &x = B.ord[B.selOrd]; return p == ORDER_SYMBOL ? B.sym : x.comment; }
inline long OrderGetInteger(int p) { auto &x = B.ord[B.selOrd]; return p == ORDER_MAGIC ? x.magic : p == ORDER_TYPE ? x.type : 0; }
inline bool HistorySelect(datetime a, datetime b) { B.sel.clear(); auto i = std::lower_bound(B.deals.begin(), B.deals.end(), a, [](const MDeal &d, datetime t) { return d.time < t; }); for (; i != B.deals.end() && i->time <= b; ++i) B.sel.push_back(*i); return true; }
inline int HistoryDealsTotal() { return (int)B.sel.size(); }
inline ulong HistoryDealGetTicket(int i) { return B.sel[i].ticket; }
inline const MDeal *DealOf(ulong t) { auto i = std::lower_bound(B.deals.begin(), B.deals.end(), t, [](const MDeal &d, ulong x) { return d.ticket < x; }); return i != B.deals.end() && i->ticket == t ? &*i : nullptr; }
inline bool HistoryDealSelect(ulong t) { return DealOf(t) != nullptr; }
inline long HistoryDealGetInteger(ulong t, int p) { const MDeal *d = DealOf(t); if (!d) return 0; switch (p) { case DEAL_MAGIC: return d->magic; case DEAL_ENTRY: return d->entry; case DEAL_TIME: return d->time; case DEAL_POSITION_ID: return (long)d->pos; case DEAL_REASON: return d->reason; case DEAL_ORDER: return (long)d->order; } return 0; }
inline double HistoryDealGetDouble(ulong t, int p) { const MDeal *d = DealOf(t); if (!d) return 0; switch (p) { case DEAL_PROFIT: return d->profit; case DEAL_PRICE: return d->price; case DEAL_VOLUME: return d->vol; case DEAL_SWAP: return d->swap; } return 0; }
inline bool HistoryOrderSelect(ulong t) { for (auto &o : B.ordHist) if (o.ticket == t) return true; return false; }
inline long HistoryOrderGetInteger(ulong t, int p) { for (auto &o : B.ordHist) if (o.ticket == t) return p == ORDER_TYPE ? o.type : 0; return 0; }
inline bool OrderCalcProfit(int type, const string &, double vol, double open, double close, double &profit) { profit = ProfitOf(type == ORDER_TYPE_BUY ? 1 : -1, vol, open, close); return true; }
inline bool OrderCalcMargin(int, const string &, double vol, double price, double &m) { m = vol * price * B.contract / B.leverage; return true; }

class CTrade {
  long magic = 0; uint rc = 0; ulong rorder = 0; double rprice = 0;
  bool Ok(ulong o, double px) { rc = TRADE_RETCODE_DONE; rorder = o; rprice = px; return true; }
  bool Fail(uint c) { rc = c; rorder = 0; return false; }
 public:
  void SetExpertMagicNumber(long m) { magic = m; }
  void SetTypeFillingBySymbol(const string &) {}
  void SetDeviationInPoints(ulong) {}
  void LogLevel(int) {}
  uint ResultRetcode() const { return rc; }
  string ResultRetcodeDescription() const { return rc == TRADE_RETCODE_DONE ? "done" : "invalid stops"; }
  ulong ResultOrder() const { return rorder; }
  double ResultPrice() const { return rprice; }
  bool Market(int dir, double vol, double sl, double tp, const string &c) {
    double px = dir > 0 ? B.ask : B.bid;
    if (dir > 0 ? (sl >= B.bid || (tp > 0 && tp <= B.ask)) : (sl <= B.ask || (tp > 0 && tp >= B.bid))) return Fail(10016);
    ulong t = NewTicket(); B.ordHist.push_back(MOrd{t, dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, vol, px, sl, tp, magic, c, 0, 0, B.now});
    B.pos.push_back(MPos{t, dir, vol, px, sl, tp, magic, c, B.now}); AddDeal(t, t, DEAL_ENTRY_IN, DEAL_REASON_EXPERT, dir, magic, px, vol, 0); return Ok(t, px);
  }
  bool Buy(double vol, const string &, double, double sl, double tp, const string &c) { return Market(1, vol, sl, tp, c); }
  bool Sell(double vol, const string &, double, double sl, double tp, const string &c) { return Market(-1, vol, sl, tp, c); }
  bool Limit(int dir, double vol, double price, double sl, double tp, ENUM_ORDER_TYPE_TIME tt, datetime exp, const string &c) {
    if (dir > 0 ? (price >= B.ask || sl >= price || tp <= price) : (price <= B.bid || sl <= price || tp >= price)) return Fail(10015);
    ulong t = NewTicket(); MOrd o{t, dir > 0 ? ORDER_TYPE_BUY_LIMIT : ORDER_TYPE_SELL_LIMIT, vol, price, sl, tp, magic, c, exp, (int)tt, B.now};
    B.ord.push_back(o); B.ordHist.push_back(o); return Ok(t, price);
  }
  bool BuyLimit(double vol, double price, const string &, double sl, double tp, ENUM_ORDER_TYPE_TIME tt, datetime exp, const string &c) { return Limit(1, vol, price, sl, tp, tt, exp, c); }
  bool SellLimit(double vol, double price, const string &, double sl, double tp, ENUM_ORDER_TYPE_TIME tt, datetime exp, const string &c) { return Limit(-1, vol, price, sl, tp, tt, exp, c); }
  bool PositionClose(ulong t) { for (int k = 0; k < (int)B.pos.size(); k++) if (B.pos[k].ticket == t) { double px = B.pos[k].dir > 0 ? B.bid : B.ask; ClosePos(k, px, DEAL_REASON_EXPERT, magic); return Ok(t, px); } return Fail(10013); }
  bool PositionClosePartial(ulong t, double v) { for (auto &p : B.pos) if (p.ticket == t && v < p.vol) { double px = p.dir > 0 ? B.bid : B.ask; AddDeal(0, p.ticket, DEAL_ENTRY_OUT, DEAL_REASON_EXPERT, -p.dir, magic, px, v, ProfitOf(p.dir, v, p.price, px)); p.vol -= v; return Ok(t, px); } return Fail(10013); }
  bool PositionModify(ulong t, double sl, double tp) { for (auto &p : B.pos) if (p.ticket == t) { p.sl = sl; p.tp = tp; return Ok(t, 0); } return Fail(10013); }
  bool OrderDelete(ulong t) { for (int k = 0; k < (int)B.ord.size(); k++) if (B.ord[k].ticket == t) { B.ord.erase(B.ord.begin() + k); return Ok(t, 0); } return Fail(10013); }
};

// ---------- chart and objects: stored so sim.cpp can print the panel and draw a picture of the chart
typedef unsigned int color;
#define clrBlack ((color)0)
#define clrWhite ((color)0xFFFFFF)
#define clrNONE ((color)0xFFFFFFFF)
enum ENUM_OBJECT { OBJ_HLINE = 1, OBJ_TREND = 2, OBJ_RECTANGLE = 16, OBJ_TEXT = 101, OBJ_LABEL = 102, OBJ_BUTTON = 103, OBJ_RECTANGLE_LABEL = 110 };
enum { OBJPROP_COLOR, OBJPROP_STYLE, OBJPROP_WIDTH, OBJPROP_BACK, OBJPROP_FILL, OBJPROP_SELECTABLE, OBJPROP_HIDDEN, OBJPROP_CORNER, OBJPROP_ANCHOR,
  OBJPROP_XDISTANCE, OBJPROP_YDISTANCE, OBJPROP_XSIZE, OBJPROP_YSIZE, OBJPROP_FONTSIZE, OBJPROP_BGCOLOR, OBJPROP_BORDER_TYPE, OBJPROP_BORDER_COLOR, OBJPROP_STATE,
  OBJPROP_TEXT, OBJPROP_FONT, OBJPROP_TOOLTIP, OBJPROP_RAY_RIGHT };
enum { CORNER_LEFT_UPPER, CORNER_LEFT_LOWER, CORNER_RIGHT_LOWER, CORNER_RIGHT_UPPER };
enum { ANCHOR_LEFT_UPPER, ANCHOR_LEFT, ANCHOR_LEFT_LOWER, ANCHOR_LOWER, ANCHOR_RIGHT_LOWER, ANCHOR_RIGHT, ANCHOR_RIGHT_UPPER, ANCHOR_UPPER, ANCHOR_CENTER };
enum { STYLE_SOLID, STYLE_DASH, STYLE_DOT, STYLE_DASHDOT, STYLE_DASHDOTDOT };
enum { BORDER_FLAT };
enum { CHART_MODE, CHART_COLOR_BACKGROUND, CHART_COLOR_FOREGROUND, CHART_COLOR_GRID, CHART_SHOW_GRID, CHART_COLOR_CHART_UP, CHART_COLOR_CANDLE_BULL, CHART_COLOR_CHART_DOWN,
  CHART_COLOR_CANDLE_BEAR, CHART_COLOR_CHART_LINE, CHART_COLOR_VOLUME, CHART_COLOR_BID, CHART_COLOR_ASK, CHART_COLOR_LAST, CHART_COLOR_STOP_LEVEL, CHART_SHOW_BID_LINE,
  CHART_SHOW_ASK_LINE, CHART_SHOW_VOLUMES, CHART_SHOW_PERIOD_SEP, CHART_SHOW_OBJECT_DESCR, CHART_SHOW_TRADE_LEVELS, CHART_FOREGROUND, CHART_SHIFT, CHART_SHIFT_SIZE,
  CHART_PRICE_MAX, CHART_PRICE_MIN };
enum { CHART_CANDLES = 1 };
enum { CHART_VOLUME_HIDE = 0 };
enum { CHARTEVENT_OBJECT_CLICK = 1, CHARTEVENT_CHART_CHANGE = 9 };
#define _Period PERIOD_H1
inline int PeriodSeconds(int tf) { return tf * 60; }
inline string IntegerToString(long v) { return std::to_string(v); }
inline int StringReplace(string &s, const string &a, const string &b) { int n = 0; size_t p = 0; while ((p = s.find(a, p)) != string::npos) { s.replace(p, a.size(), b); p += b.size(); n++; } return n; }
struct MObj { int type; datetime t1, t2; double p1, p2; std::map<int, long> in; std::map<int, string> st; int seq; };
struct MChart { std::map<int, long> in; std::map<int, double> db; std::map<string, MObj> obj; int seq = 0; int W = 1400, H = 720, nBars = 110; };
inline MChart &CH() { static MChart c; return c; }
inline bool ChartSetInteger(long, int p, long v) { CH().in[p] = v; return true; }
inline bool ChartSetDouble(long, int p, double v) { CH().db[p] = v; return true; }
inline void ChartRedraw(long = 0) {}
// the visible chart: the last nBars 1H candles, 22% empty space on the right, 6% padding above and below
inline double ChartGetDouble(long, int p) {
  double hi = -1e18, lo = 1e18; int f = B.f1;
  for (int k = std::max(0, f - CH().nBars + 1); k <= f; k++) { const MqlRates &r = k == f ? B.p1 : B.h1[k]; hi = std::max(hi, r.high); lo = std::min(lo, r.low); }
  double pad = (hi - lo) * 0.06; return p == CHART_PRICE_MAX ? hi + pad : lo - pad;
}
inline bool ChartTimePriceToXY(long, int, datetime t, double v, int &x, int &y) {
  double hi = ChartGetDouble(0, CHART_PRICE_MAX), lo = ChartGetDouble(0, CHART_PRICE_MIN); int W = CH().W, H = CH().H;
  y = (int)std::lround((hi - v) / (hi - lo) * H);
  // MetaTrader spaces candles by number, not by time (no gaps for nights and weekends)
  double bw = W * 0.78 / CH().nBars; int f = B.f1; datetime last = B.h1[f].time; double bars;
  if (t >= last) bars = (double)(t - last) / 3600.0;
  else { int k = f; while (k > 0 && B.h1[k].time > t) k--; bars = -(double)(f - k); }
  x = (int)std::lround(W * 0.78 - bw / 2 + bars * bw); return true;
}
inline int ObjectFind(long, const string &n) { return CH().obj.count(n) ? 0 : -1; }
inline bool ObjectCreate(long, const string &n, ENUM_OBJECT type, int, datetime t1, double p1, datetime t2 = 0, double p2 = 0) {
  if (CH().obj.count(n)) return false; MObj o; o.type = type; o.t1 = t1; o.p1 = p1; o.t2 = t2; o.p2 = p2; o.seq = CH().seq++; CH().obj[n] = o; return true; }
inline bool ObjectDelete(long, const string &n) { return CH().obj.erase(n) > 0; }
inline bool ObjectMove(long, const string &n, int pt, datetime t, double p) { auto it = CH().obj.find(n); if (it == CH().obj.end()) return false; if (pt == 0) { it->second.t1 = t; it->second.p1 = p; } else { it->second.t2 = t; it->second.p2 = p; } return true; }
inline int ObjectsTotal(long) { return (int)CH().obj.size(); }
inline string ObjectName(long, int i) { auto it = CH().obj.begin(); std::advance(it, i); return it->first; }
inline int ObjectsDeleteAll(long, const string &pre) { int c = 0; for (auto it = CH().obj.begin(); it != CH().obj.end();) { if (it->first.compare(0, pre.size(), pre) == 0) { it = CH().obj.erase(it); c++; } else ++it; } return c; }
inline bool ObjectSetInteger(long, const string &n, int p, long v) { auto it = CH().obj.find(n); if (it == CH().obj.end()) return false; it->second.in[p] = v; return true; }
inline bool ObjectSetString(long, const string &n, int p, const string &v) { auto it = CH().obj.find(n); if (it == CH().obj.end()) return false; it->second.st[p] = v; return true; }

// ---------- files (the trade journal): written to SIM_FILES (a folder), else not written
#ifndef SEEK_END
#include <cstdio>
#endif
enum { FILE_READ = 1, FILE_WRITE = 2, FILE_CSV = 8, FILE_ANSI = 32, FILE_SHARE_READ = 128 };
#define INVALID_HANDLE (-1)
inline std::map<int, FILE *> &MFiles() { static std::map<int, FILE *> m; return m; }
inline int FileOpen(const string &n, int, char = ',') {
  const char *d = getenv("SIM_FILES"); if (!d) return INVALID_HANDLE;
  FILE *f = fopen((string(d) + "/" + n).c_str(), "a+"); if (!f) return INVALID_HANDLE;
  int h = (int)MFiles().size() + 1; while (MFiles().count(h)) h++; MFiles()[h] = f; return h; }
inline ulong FileSize(int h) { FILE *f = MFiles()[h]; fseek(f, 0, SEEK_END); return (ulong)ftell(f); }
inline bool FileSeek(int h, long o, int w) { return fseek(MFiles()[h], o, w) == 0; }
template <class... A> inline uint FileWrite(int h, const A &...a) { string s; int k = 0; ((s += (k++ ? "," : "") + string(a)), ...); fprintf(MFiles()[h], "%s\n", s.c_str()); return (uint)s.size(); }
inline void FileClose(int h) { fclose(MFiles()[h]); MFiles().erase(h); }
