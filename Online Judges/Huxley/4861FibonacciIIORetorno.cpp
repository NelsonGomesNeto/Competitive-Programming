#include <bits/stdc++.h>
#define DEBUG if (0)
#define lli long long int
#define ldouble long double

const int kMaxN = 100;
std::array<lli, kMaxN + 1> memo;
void PrecalcFibonacci() {
  memo[0] = 0, memo[1] = 1;
  for (int i = 2; i <= kMaxN; ++i) {
    memo[i] = memo[i - 1] + memo[i - 2];
  }
}
lli Fib(const int n) { return memo[n]; }

struct TestCase {
  int n;
  bool Run() {
    if (!(std::cin >> n)) return false;
    const lli ans = Fib(n);
    std::cout << ans << "\n";
    return true;
  }
};
TestCase test_case;

int main() {
  std::ios::sync_with_stdio(false);
  std::cin.tie(nullptr);
  PrecalcFibonacci();

  do {
    test_case = TestCase{};
  } while (test_case.Run());

  return 0;
}
