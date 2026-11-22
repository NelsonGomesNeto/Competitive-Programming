#include <bits/stdc++.h>
#define lli long long int

// Deltas not allowing offset
// const std::vector<std::pair<int, int>> kDeltas = {
//     {1, 1},  // |
//     {2, 2},  // =
//     {3, 3},  // 2 L blocks -> 3x2
//     {3, 3},  // 2 L blocks rotation -> 3x2
// };

// Deltas allowing offset
const std::vector<std::pair<int, int>> kDeltas = {
    {2, 0},  // up -
    {0, 2},  // down -
    {1, 2},  // actually this one has 2 reflections
    {2, 1},  // actually this one has 2 reflections
    {1, 1},  // |
};

struct TestCase {
  int n;

  std::vector<std::vector<lli>> memo;
  lli Solve(int a = 0, int b = 0) {
    if (a > n || b > n) return 0;
    if (a == n && b == n) return 1;

    lli& ans = memo[a][b];
    if (ans != -1) return ans;

    ans = 0;
    // TODO: Code some reconstruction for this?
    if (a == b) {
      ans += Solve(a + 1, b + 1) + Solve(a + 2, b + 2) + Solve(a + 1, b + 2) +
             Solve(a + 2, b + 1);
    } else if (a < b) {
      ans += Solve(a + 2, b) + Solve(a + 2, b + 1);
    } else {  // a > b
      ans += Solve(a, b + 2) + Solve(a + 1, b + 2);
    }

    // TODO: Why doesn't this work?
    // for (const auto [da, db] : kDeltas) {
    //   const int na = a + da, nb = b + db;
    //   // drop invalid
    //   if (na > n || nb > n) continue;
    //   if (std::abs(na - nb) > 2) continue;
    //   // force an order
    //   if (std::abs(a - b) == 2 && std::abs(na - nb) != 0) continue;
    //   if (a != b && da == db) continue;
    //   if (a <= b && da == 0) continue;
    //   ans += Solve(na, nb);
    // }

    return ans;
  }

  bool Run() {
    if (!(std::cin >> n)) {
      return false;
    }

    memo.resize(n + 1, std::vector<lli>(n + 1, -1));
    const lli ans = Solve();
    std::println("{}", ans);

    return true;
  }
};

int main() {
  while (true) {
    TestCase test_case;
    if (!test_case.Run()) break;
  }
  return 0;
}
