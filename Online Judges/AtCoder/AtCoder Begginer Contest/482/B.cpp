#include <bits/stdc++.h>
#define DEBUG if (0)
#define lli long long int
#define ldouble long double

struct TestCase {
  int n = 5;
  std::vector<std::string> grid;
  bool Run() {
    grid.resize(n);
    if (!(std::cin >> grid[0])) return false;
    for (int i = 1; i < n; ++i) std::cin >> grid[i];

    int ans = 5;
    for (int i = 0; i < n; ++i) {
      int o = 0;
      for (int j = 0; j < n; ++j) {
        o += grid[i][j] == 'o';
      }
      ans = std::min(ans, n - o);
    }
    for (int j = 0; j < n; ++j) {
      int o = 0;
      for (int i = 0; i < n; ++i) {
        o += grid[i][j] == 'o';
      }
      ans = std::min(ans, n - o);
    }
    {
      int o = 0;
      for (int i = 0; i < n; ++i) {
        o += grid[i][i] == 'o';
      }
      ans = std::min(ans, n - o);
    }
    {
      int o = 0;
      for (int i = 0; i < n; ++i) {
        o += grid[n - i - 1][i] == 'o';
      }
      ans = std::min(ans, n - o);
    }
    std::println("{}", ans);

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
