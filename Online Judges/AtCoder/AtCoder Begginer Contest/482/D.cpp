#include <bits/stdc++.h>
#define DEBUG if (0)
#define lli long long int
#define ldouble long double

struct TestCase {
  int n;
  std::vector<int> x;
  const int Dist(const int a, const int b) {
    return (std::max(a, b) - std::min(a, b)) >> 1;
  }
  bool Run() {
    if (!(std::cin >> n)) return false;
    x.resize(n);
    for (int& xi : x) std::cin >> xi;

    std::vector<int> ans(n);
    const int lo = x[0], hi = x.back();
    ans[0] = ans[n - 1] = (hi - lo) >> 1;
    for (int k = 1, end = n - 1; k < end; ++k) {
      // start right = infect right + max(finish left, finish right)
      const int right =
          Dist(x[k + 1], x[k]) + std::max(Dist(hi, x[k + 1]), Dist(x[k], lo));
      const int left =
          Dist(x[k], x[k - 1]) + std::max(Dist(x[k - 1], lo), Dist(hi, x[k]));
      DEBUG std::println("{} | {} {}", k, left, right);
      ans[k] = std::min(left, right);
    }
    std::println("{}", ans | std::views::transform([](const int ansi) {
                         return std::format("{}", ansi);
                       }) | std::views::join_with('\n') |
                           std::ranges::to<std::string>());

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
