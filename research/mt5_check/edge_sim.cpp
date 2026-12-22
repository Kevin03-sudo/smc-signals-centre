// Runs the whole EA (converted by ea_to_cpp.py) on years of 15M candles in its fast Strategy Tester mode, with a simulated
// broker that charges spread and overnight interest, and writes every trade of the tested rules to a file.
// usage: edge_sim <m15.txt> <symbol> <spread in 1/100 %> <balance> <from year> <to year> <out.csv> [name=value ...]
//   m15.txt: n, then n lines "t o h l c" (t = UTC ms). Values: gmt=0|2 (broker clock), netting=1, minlot=, contract=, swap=0,
//   restart=<hours> (start the EA again every so many hours), quiet=0, journal=1, hand=<n> (close every nth trade by hand), dip= mom= gold= sweep= smc= swing= (0 trade, 1 alerts, 2 off), risk settings: rd= rm= rg= mlr= mdd=
#include "ea_gen.cpp"
MBroker B;
bool gMockQuiet = true;
long SimServerOffset(datetime s) { return B.offsetMode == 0 ? 0 : (UsDst(s - 2 * 3600) ? 3 : 2); }
static long UtcToServerOff(datetime u) { return B.offsetMode == 0 ? 0 : (UsDst(u) ? 3 : 2); }
static void Deliver() {
  std::vector<ulong> nd; nd.swap(B.newDeals);
  for (ulong d : nd) { MqlTradeTransaction tr; tr.type = TRADE_TRANSACTION_DEAL_ADD; tr.deal = d; tr.symbol = B.sym; tr.order = 0; MqlTradeRequest rq; MqlTradeResult rs; OnTradeTransaction(tr, rq, rs); }
}
// average US interest rate per year, % (2025-26 approximate); buys pay it plus 3%, sells pay what is left of 3%
static double Fed(int y) { static const double r[] = {1.67, 1.13, 1.35, 3.21, 4.96, 5.02, 1.93, .16, .18, .10, .14, .11, .09, .13, .40, 1.0, 1.83, 2.16, .37, .08, 1.68, 5.02, 5.14, 4.2, 3.6}; return r[std::max(0, std::min(24, y - 2002))]; }
static int YearOf(datetime t) { MqlDateTime d; TimeToStruct(t, d); return d.year; }
int main(int argc, char **argv) {
  std::map<string, double> o; for (int k = 8; k < argc; k++) { string a = argv[k]; size_t p = a.find('='); if (p != string::npos) o[a.substr(0, p)] = atof(a.c_str() + p + 1); }
  auto opt = [&](const char *n, double d) { return o.count(n) ? o[n] : d; };
  FILE *f = fopen(argv[1], "r"); int n; if (!f || fscanf(f, "%d", &n) != 1) return 2;
  B.sym = argv[2]; double bp = atof(argv[3]) / 1e4; B.balance = atof(argv[4]); int y0 = atoi(argv[5]), y1 = atoi(argv[6]);
  B.offsetMode = (long)opt("gmt", 0); B.hedging = opt("netting", 0) == 0; B.minLot = B.lotStep = opt("minlot", 0.01); B.contract = opt("contract", MarketKind(B.sym) == 1 ? 100 : 1); B.tester = true; B.visual = opt("visual", 0) != 0; gMockQuiet = opt("quiet", 1) != 0;
  GmtMode = B.offsetMode == 0 ? GMT_ZERO : GMT_NYCLOSE;
  DipMode = (ENUM_STACK_MODE)(int)opt("dip", DipMode); MomMode = (ENUM_STACK_MODE)(int)opt("mom", MomMode); GoldTrendMode = (ENUM_STACK_MODE)(int)opt("gold", GoldTrendMode); SweepMode = (ENUM_STACK_MODE)(int)opt("sweep", SweepMode); SmcTrendMode = (ENUM_STACK_MODE)(int)opt("smc", SmcTrendMode);
  SwingMode = IntradayMode = TrendSwingMode = (ENUM_STACK_MODE)(int)opt("swing", STACK_ALERT);
  DipRisk = opt("rd", DipRisk); MomRisk = opt("rm", MomRisk); GoldTrendRisk = opt("rg", GoldTrendRisk); MinLotMaxRisk = opt("mlr", MinLotMaxRisk); MaxDrawdownPct = opt("mdd", MaxDrawdownPct); Journal = opt("journal", 0) != 0; // written to the folder in SIM_FILES
  if (o.count("dl")) MaxTradesDay = (int)o["dl"]; if (o.count("lr")) MaxLossesInRow = (int)o["lr"]; if (o.count("ld")) MaxDayLossPct = o["ld"]; if (o.count("lw")) MaxWeekLossPct = o["lw"];
  B.m15.reserve(n);
  for (int k = 0; k < n; k++) { long t; MqlRates r{}; if (fscanf(f, "%ld %lf %lf %lf %lf", &t, &r.open, &r.high, &r.low, &r.close) != 5) return 3;
    datetime u = t / 1000; r.time = u + UtcToServerOff(u) * 3600; B.m15.push_back(r); }
  for (auto &r : B.m15) { datetime h = r.time / 3600 * 3600;
    if (B.h1.empty() || B.h1.back().time != h) { MqlRates x = r; x.time = h; B.h1.push_back(x); }
    else { auto &x = B.h1.back(); x.high = std::max(x.high, r.high); x.low = std::min(x.low, r.low); x.close = r.close; } }
  int start = 0; while (start < n && YearOf(B.m15[start].time) < y0) start++;
  ulong hand = (ulong)opt("hand", 0); int byHand = 0; double restart = opt("restart", 0); datetime lastStart = 0; double peak = B.balance, maxDd = 0; long lastNight = -1; bool on = false; int curH = -1;
  std::vector<std::pair<datetime, double>> eq;
  for (int k = start; k < n && YearOf(B.m15[k].time) <= y1; k++) {
    const MqlRates &c = B.m15[k]; bool bull = c.close >= c.open;
    double px[4] = {c.open, bull ? c.low : c.high, bull ? c.high : c.low, c.close}; int dt[4] = {1, 300, 600, 899};
    B.f15 = k; int h = B.f1 < 0 ? 0 : B.f1; while (h + 1 < (int)B.h1.size() && B.h1[h + 1].time <= c.time) h++; B.f1 = h;
    for (int q = 0; q < 4; q++) {
      B.now = c.time + dt[q]; B.bid = px[q]; B.ask = px[q] * (1 + bp);
      if (q == 0) { B.p15 = c; B.p15.high = B.p15.low = B.p15.close = c.open; }
      B.p15.high = std::max(B.p15.high, px[q]); B.p15.low = std::min(B.p15.low, px[q]); B.p15.close = px[q];
      if (curH != h) { curH = h; B.p1 = B.p15; B.p1.time = B.h1[h].time; }
      B.p1.high = std::max(B.p1.high, px[q]); B.p1.low = std::min(B.p1.low, px[q]); B.p1.close = px[q];
      long utc = B.now - SimServerOffset(B.now) * 3600, night = (utc - 22 * 3600) / 86400;
      if (lastNight >= 0 && night > lastNight && opt("swap", 1) != 0) for (auto &p : B.pos) { double r = Fed(YearOf(p.time)); p.swap -= (night - lastNight) * (p.dir > 0 ? r + 3 : std::max(0.0, 3 - r)) / 100 / 365 * p.price * p.vol * B.contract; }
      lastNight = night;
      for (int z = (int)B.pos.size() - 1; z >= 0; z--) { MPos p = B.pos[z]; // a gap through the stop fills at the open
        if (p.dir > 0 && p.sl > 0 && B.bid <= p.sl) ClosePos(z, q == 0 ? std::min(p.sl, B.bid) : p.sl, DEAL_REASON_SL);
        else if (p.dir < 0 && p.sl > 0 && B.ask >= p.sl) ClosePos(z, q == 0 ? std::max(p.sl, B.ask) : p.sl, DEAL_REASON_SL); }
      Deliver();
      if (!on || (restart > 0 && B.now - lastStart >= restart * 3600)) { gSent.clear(); OnInit(); on = true; lastStart = B.now; }
      OnTick(); Deliver();
      if (hand > 0 && q == 1 && !B.pos.empty() && B.pos[0].ticket % hand == 0) { ClosePos(0, B.pos[0].dir > 0 ? B.bid : B.ask, DEAL_REASON_CLIENT, 0); byHand++; Deliver(); }
    }
    double e = B.balance; for (auto &p : B.pos) e += ProfitOf(p.dir, p.vol, p.price, p.dir > 0 ? B.bid : B.ask) + p.swap;
    peak = std::max(peak, e); maxDd = std::max(maxDd, (peak - e) / peak); if (eq.empty() || c.time / 86400 != eq.back().first / 86400) eq.push_back({c.time, e}); else eq.back() = {c.time, e};
  }
  // every trade: rule, opened, closed (server time), direction, prices, stop, lots, profit, overnight charge, how it closed
  FILE *w = fopen(argv[7], "w"); fprintf(w, "rule,t0,t1,dir,entry,exit,sl,lots,profit,swap,why,risk\n");
  std::map<ulong, const MOrd *> om; for (auto &x : B.ordHist) om[x.ticket] = &x;
  std::map<ulong, std::vector<const MDeal *>> P; for (auto &d : B.deals) P[d.pos].push_back(&d);
  int cnt = 0; for (auto &kv : P) { auto &v = kv.second; const MDeal *a = v.front(), *z = v.back(); const MOrd *x = om[a->order]; if (v.size() < 2) continue; cnt++; double pr = 0, sw = 0; for (auto *d : v) { pr += d->profit; sw += d->swap; }
    fprintf(w, "%s,%ld,%ld,%d,%.5f,%.5f,%.5f,%.2f,%.4f,%.4f,%s,%.4f\n", x->comment.substr(4, 1).c_str(), a->time, z->time, a->dir, a->price, z->price, x->sl, a->vol, pr, sw, z->reason == DEAL_REASON_SL ? "stop" : "rule", std::fabs(a->price - x->sl) * a->vol * B.contract); }
  fclose(w); string ep = string(argv[7]) + ".eq"; w = fopen(ep.c_str(), "w"); for (auto &e : eq) fprintf(w, "%ld,%.2f\n", e.first, e.second); fclose(w);
  printf("%s: %d closed trades, %d open, balance %.2f, largest fall from the best (with open trades) %.1f%%\n", B.sym.c_str(), cnt, (int)B.pos.size(), B.balance, maxDd * 100);
  if (hand > 0) printf("closed by hand %d; the EA counts %.2f from its own trades, the account changed by %.2f\n", byHand, gDdCum, B.balance - atof(argv[4]));
  if (gMockQuiet == false) printf("%s\n", PlanText.c_str());
  return 0;
}
