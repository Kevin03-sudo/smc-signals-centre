// Runs the EA (converted by ea_to_cpp.py) on historical 15M candles with a simulated broker.
// usage: sim <m15.txt> <months> <gmt: 0 = GMT+0 server, 2 = GMT+2/+3 server> [quiet]
// m15.txt: n, then n lines "t o h l c" (t = UTC ms). Prints every alert the EA sends, then a summary.
#include "ea_gen.cpp"
MBroker B;
bool gMockQuiet = false;
long SimServerOffset(datetime s) { return B.offsetMode == 0 ? 0 : (UsDst(s - 2 * 3600) ? 3 : 2); }
static long UtcToServerOff(datetime u) { return B.offsetMode == 0 ? 0 : (UsDst(u) ? 3 : 2); }

static void Deliver() {
  std::vector<ulong> nd; nd.swap(B.newDeals);
  for (ulong d : nd) { MqlTradeTransaction tr; tr.type = TRADE_TRANSACTION_DEAL_ADD; tr.deal = d; tr.symbol = B.sym; tr.order = 0; MqlTradeRequest rq; MqlTradeResult rs; OnTradeTransaction(tr, rq, rs); }
}
static void BrokerTick() {
  for (int k = (int)B.ord.size() - 1; k >= 0; k--) { // expiry, then fills
    MOrd o = B.ord[k];
    if (o.tt == ORDER_TIME_SPECIFIED && o.exp > 0 && B.now >= o.exp) { B.ord.erase(B.ord.begin() + k); continue; }
    bool buy = o.type == ORDER_TYPE_BUY_LIMIT;
    if (buy ? B.ask <= o.price : B.bid >= o.price) {
      B.ord.erase(B.ord.begin() + k);
      B.pos.push_back(MPos{o.ticket, buy ? 1 : -1, o.vol, o.price, o.sl, o.tp, o.magic, o.comment, B.now});
      AddDeal(o.ticket, o.ticket, DEAL_ENTRY_IN, DEAL_REASON_EXPERT, buy ? 1 : -1, o.magic, o.price, o.vol, 0);
    }
  }
  for (int k = (int)B.pos.size() - 1; k >= 0; k--) {
    MPos p = B.pos[k];
    if (p.dir > 0) { if (p.sl > 0 && B.bid <= p.sl) ClosePos(k, p.sl, DEAL_REASON_SL); else if (p.tp > 0 && B.bid >= p.tp) ClosePos(k, p.tp, DEAL_REASON_TP); }
    else { if (p.sl > 0 && B.ask >= p.sl) ClosePos(k, p.sl, DEAL_REASON_SL); else if (p.tp > 0 && B.ask <= p.tp) ClosePos(k, p.tp, DEAL_REASON_TP); }
  }
}

// the panel's text, page by page (labels in reading order)
static string PanelText() {
  std::vector<std::pair<std::pair<long, long>, string>> L;
  for (auto &kv : CH().obj) if (kv.second.type == OBJ_LABEL && kv.first.compare(0, 7, "SMC.pt.") == 0) L.push_back({{kv.second.in[OBJPROP_YDISTANCE], kv.second.in[OBJPROP_XDISTANCE]}, kv.second.st[OBJPROP_TEXT]});
  std::sort(L.begin(), L.end()); string out; long y = -1;
  for (auto &l : L) { if (l.first.first != y) { if (y >= 0) out += "\n"; y = l.first.first; } else out += "  |  "; out += l.second; }
  return out + "\n";
}
static string JStr(const string &s) { string o = "\""; for (char c : s) { if (c == '"' || c == '\\') o += '\\'; o += c; } return o + "\""; }
// everything on the chart, for draw_chart.py
static void ChartJson(const char *path) {
  FILE *f = fopen(path, "w"); if (!f) return;
  fprintf(f, "{\"dpi\":%ld,\"W\":%d,\"H\":%d,\"n\":%d,\"hi\":%.6f,\"lo\":%.6f,\"bid\":%.6f,\"bars\":[", SimDpi(), CH().W, CH().H, CH().nBars, ChartGetDouble(0, CHART_PRICE_MAX), ChartGetDouble(0, CHART_PRICE_MIN), B.bid);
  int f1 = B.f1; bool first = true;
  for (int k = std::max(0, f1 - CH().nBars + 1); k <= f1; k++) { const MqlRates &r = k == f1 ? B.p1 : B.h1[k]; int x, y; ChartTimePriceToXY(0, 0, r.time, r.close, x, y);
    fprintf(f, "%s[%d,%.6f,%.6f,%.6f,%.6f]", first ? "" : ",", x, r.open, r.high, r.low, r.close); first = false; }
  fprintf(f, "],\"objs\":[");
  std::vector<std::pair<int, string>> ord; for (auto &kv : CH().obj) ord.push_back({kv.second.seq, kv.first}); std::sort(ord.begin(), ord.end());
  first = true;
  for (auto &q : ord) { MObj &o = CH().obj[q.second]; int x1 = 0, y1 = 0, x2 = 0, y2 = 0; ChartTimePriceToXY(0, 0, o.t1, o.p1, x1, y1); ChartTimePriceToXY(0, 0, o.t2, o.p2, x2, y2);
    fprintf(f, "%s{\"name\":%s,\"type\":%d,\"x1\":%d,\"y1\":%d,\"x2\":%d,\"y2\":%d", first ? "" : ",", JStr(q.second).c_str(), o.type, x1, y1, x2, y2); first = false;
    for (auto &kv : o.in) fprintf(f, ",\"i%d\":%ld", kv.first, kv.second);
    for (auto &kv : o.st) fprintf(f, ",\"s%d\":%s", kv.first, JStr(kv.second).c_str());
    fprintf(f, "}"); }
  fprintf(f, "]}\n"); fclose(f);
}
int main(int argc, char **argv) {
  FILE *f = fopen(argv[1], "r"); int n; if (!f || fscanf(f, "%d", &n) != 1) return 2;
  double months = atof(argv[2]); B.offsetMode = atoi(argv[3]); gMockQuiet = argc > 4;
  GmtMode = B.offsetMode == 0 ? GMT_ZERO : GMT_NYCLOSE;
  if (getenv("SIM_MODES") == nullptr) { SwingMode = IntradayMode = TrendSwingMode = STACK_TRADE; DipMode = MomMode = GoldTrendMode = SweepMode = SmcTrendMode = STACK_OFF; } // your strategy only; SIM_MODES=1 keeps the EA's defaults
  if (getenv("SIM_SYMBOL")) { B.sym = getenv("SIM_SYMBOL"); B.contract = MarketKind(B.sym) == 1 ? 100 : 1; }
  for (int k = 0; k < n; k++) { long t; MqlRates r{}; if (fscanf(f, "%ld %lf %lf %lf %lf", &t, &r.open, &r.high, &r.low, &r.close) != 5) return 3;
    datetime u = t / 1000; r.time = u + UtcToServerOff(u) * 3600; B.m15.push_back(r); }
  for (auto &r : B.m15) { datetime h = r.time / 3600 * 3600;
    if (B.h1.empty() || B.h1.back().time != h) { MqlRates x = r; x.time = h; B.h1.push_back(x); }
    else { auto &x = B.h1.back(); x.high = std::max(x.high, r.high); x.low = std::min(x.low, r.low); x.close = r.close; } }
  // start once 2600 1H candles of history exist (as the site loads), run for the months asked
  int start = 0, hcount = 0; for (int k = 0; k < n; k++) { if (k == 0 || B.m15[k].time / 3600 != B.m15[k - 1].time / 3600) hcount++; if (hcount > (getenv("SIM_SKIP") ? atoi(getenv("SIM_SKIP")) : 2650) && k > 2650) { start = k; break; } }
  datetime endT = B.m15[start].time + (datetime)(months * 30.4 * 86400);
  B.now = B.m15[start].time; B.f15 = start; B.f1 = 0; while (B.f1 + 1 < (int)B.h1.size() && B.h1[B.f1 + 1].time <= B.now) B.f1++;
  B.bid = B.m15[start].open; B.ask = B.bid + B.spread; B.p15 = B.m15[start]; B.p1 = B.h1[B.f1];
  OnInit();
  int curH = -1;
  for (int k = start; k < n && B.m15[k].time < endT; k++) {
    const MqlRates &c = B.m15[k]; bool bull = c.close >= c.open;
    double px[4] = {c.open, bull ? c.low : c.high, bull ? c.high : c.low, c.close}; int dt[4] = {1, 300, 600, 899};
    B.f15 = k; int h = B.f1; while (h + 1 < (int)B.h1.size() && B.h1[h + 1].time <= c.time) h++; B.f1 = h;
    for (int q = 0; q < 4; q++) {
      B.now = c.time + dt[q]; B.bid = px[q]; B.ask = px[q] + B.spread;
      if (q == 0) { B.p15 = c; B.p15.high = B.p15.low = B.p15.close = c.open; }
      B.p15.high = std::max(B.p15.high, px[q]); B.p15.low = std::min(B.p15.low, px[q]); B.p15.close = px[q];
      if (curH != h) { curH = h; B.p1 = B.p15; B.p1.time = B.h1[h].time; }
      B.p1.high = std::max(B.p1.high, px[q]); B.p1.low = std::min(B.p1.low, px[q]); B.p1.close = px[q];
      BrokerTick(); Deliver();
      OnTick(); Deliver();
    }
    if (k % 2000 == 0) fprintf(stderr, "%s\n", TimeToString(B.now).c_str());
  }
  string panel;
  { const char *pages[] = {"Price action", "Today", "Zones", "Signals"}; long now = NowUtcMs();
    for (int pg = 0; pg < 4; pg++) { gPage = pg; gHide = false; DrawPanel(now); panel += string("--- page: ") + pages[pg] + "\n" + PanelText(); }
    gPage = getenv("SIM_PAGE") ? atoi(getenv("SIM_PAGE")) : 0; Draw(now);
    if (getenv("SIM_CHART_JSON")) ChartJson(getenv("SIM_CHART_JSON")); }
  OnDeinit(0);
  // summary: every closed trade, by the comment of its opening
  std::map<ulong, std::pair<MDeal, std::vector<MDeal>>> P;
  for (auto &d : B.deals) { if (d.entry == DEAL_ENTRY_IN) P[d.pos].first = d; else P[d.pos].second.push_back(d); }
  int nTr = 0, wins = 0; double net = 0;
  printf("\n== trades\n");
  for (auto &kv : P) {
    auto &in = kv.second.first; double pr = 0; string why; datetime t1 = 0; double px1 = 0;
    for (auto &o : kv.second.second) { pr += o.profit; why = o.reason == DEAL_REASON_SL ? "SL" : o.reason == DEAL_REASON_TP ? "TP" : "EA close"; t1 = o.time; px1 = o.price; }
    string cm; for (auto &o : B.ordHist) if (o.ticket == in.order) cm = o.comment;
    if (kv.second.second.empty()) { printf("%s %s %s %.2f lots at %.2f  still open\n", TimeToString(in.time).c_str(), cm.c_str(), in.dir > 0 ? "buy" : "sell", in.vol, in.price); continue; }
    nTr++; net += pr; if (pr > 0) wins++;
    printf("%s %-16s %s %.2f lots at %.2f -> %s %.2f (%s) %+.2f\n", TimeToString(in.time).c_str(), cm.c_str(), in.dir > 0 ? "buy " : "sell", in.vol, in.price, TimeToString(t1).c_str(), px1, why.c_str(), pr);
  }
  // the engine on the whole history, to check each trade against the signal it came from
  std::vector<Bar> eh, em; for (auto &r : B.m15) { Bar b{ToUtcMs(r.time), r.open, r.high, r.low, r.close, 0}; em.push_back(b); }
  for (auto &r : B.h1) { Bar b{ToUtcMs(r.time), r.open, r.high, r.low, r.close, 0}; eh.push_back(b); }
  TGKOpt o; BaseOpt(o); RunTGK(eh, eh.size(), o); std::vector<Signal> sS = gSig;
  BaseOpt(o); o.bar = 900000; o.mid = 3600000; o.top = 4 * 3600000; RunTGK(em, em.size(), o); std::vector<Signal> sI = gSig;
  int matched = 0, same = 0; double rEA = 0, rEng = 0;
  printf("\n== each trade next to the engine's signal (R = result / risk at the engine's stop)\n");
  for (auto &kv : P) {
    auto &in = kv.second.first; if (kv.second.second.empty()) continue; string cm; for (auto &oo : B.ordHist) if (oo.ticket == in.order) cm = oo.comment;
    int stk; long sec; if (!ParseComm(cm, stk, sec) || stk == 2) continue;
    auto &v = stk == 0 ? sS : sI; const Signal *e = nullptr; for (auto &x : v) if (x.bosT / 1000 == sec) e = &x;
    double pr = 0; for (auto &oo : kv.second.second) pr += oo.profit;
    if (!e) { printf("%s not found in the whole-history run\n", cm.c_str()); continue; }
    matched++; double rr = pr / (in.vol * std::fabs(e->entry - e->sl) * B.contract); rEA += rr; rEng += e->status == ST_CLOSED ? e->r : 0;
    bool ok = e->status == ST_CLOSED && std::fabs(rr - e->r) < 0.15; same += ok;
    printf("%-18s EA %+.2fR  engine %s %+.2fR %s\n", cm.c_str(), rr, e->status == ST_CLOSED ? ResultName(e->result).c_str() : "open", e->status == ST_CLOSED ? e->r : 0.0, ok ? "" : " <-- differs");
  }
  printf("%d of the EA's swing/intraday trades found in the engine's run; %d end within 0.15R of it. Sum: EA %+.2fR, engine %+.2fR\n", matched, same, rEA, rEng);
  printf("\n%d closed trades, %d wins, net %+.2f, balance %.2f, open orders %d, open trades %d\n", nTr, wins, net, B.balance, (int)B.ord.size(), (int)B.pos.size());
  printf("\npanel at the end:\n%s\n", panel.c_str());
  return 0;
}
