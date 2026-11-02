#include <bits/stdc++.h>
#define DEBUG if (0)
#define lli long long int
#define ldouble long double

struct TestCase {
  int h, w, n, q;
  std::vector<std::pair<int, int>> rc;
  std::vector<int> rows, columns;

  bool Run() {
    if (!(std::cin >> h >> w >> n >> q)) return false;
    rc.resize(n);
    for (auto& [i, j] : rc) {
      std::cin >> i >> j;
      rows.push_back(i);
      columns.push_back(j);
    }

    std::ranges::sort(rows);
    std::ranges::sort(columns);

    std::ostringstream sout;
    for (int qi = 0; qi < q; ++qi) {
      int op, lo, hi;
      std::cin >> op >> lo >> hi;
      const std::vector<int>& el = op == 1 ? rows : columns;
      auto loit = std::ranges::lower_bound(el, lo);
      auto hiit = std::ranges::upper_bound(el, hi);
      const int ans = std::distance(loit, hiit);
      std::println(sout, "{}", ans);
    }
    std::print("{}", sout.str());

    return true;
  }
};
TestCase test_case;

int main() {
  std::ios::sync_with_stdio(false);
  std::cin.tie(nullptr);

  do {
    test_case = TestCase{};
  } while (test_case.Run());

  return 0;
}
