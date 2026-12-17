// Lets mt5/SMC_Core.mqh compile as C++ so it can be checked against tgk.js (research/mt5_check/compare.js).
#pragma once
#include <vector>
#include <string>
#include <cmath>
#include <cfloat>
#include <climits>
#include <cstdio>
typedef std::string string;
#define ARR(T, n)   std::vector<T> n
#define AREF(T, n)  std::vector<T> &n
#define CAREF(T, n) const std::vector<T> &n
template <class T> int ArrayResize(std::vector<T> &a, int n, int reserve = 0) { if (reserve > 0 && (int)a.capacity() < reserve) a.reserve(reserve); a.resize(n); return n; }
template <class T> int ArraySize(const std::vector<T> &a) { return (int)a.size(); }
inline double MathMax(double a, double b) { return a > b ? a : b; }
inline double MathMin(double a, double b) { return a < b ? a : b; }
inline double MathAbs(double a) { return std::fabs(a); }
inline double MathRound(double x) { return std::round(x); }
inline double MathFloor(double x) { return std::floor(x); }
