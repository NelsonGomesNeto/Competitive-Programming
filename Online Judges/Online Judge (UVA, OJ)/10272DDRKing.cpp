#include <bits/stdc++.h>
#define DEBUG if (0)
#define DEBUG2 if (0)
#define lli long long int
#define ldouble long double

/*
Let's divide the scores by 100 for simplicity and keeping things in an int32 :)
great = floor(c / 4)^2 + 1
perfect = great * 3

0 <= n, k <= 500
0 <= m <= 1e7

Let's ignore the k combo requirement for now.
Consider a comboing with all "great" (min) and all "perfect" (max).
Two key info:
  max = min * 3, they have the same parity
  AND
  every x is reachable if min <= x <= max and x and min has the same parity :)
Proof attempt:
  combo | great | perfect | min | max | all possible
      1 |     1 |       3 |   1 |   3 | 1 3
      2 |     1 |       3 |   2 |   6 | 2 4 6
      3 |     1 |       3 |   3 |   9 | 3 5 7 9
      4 |     2 |       6 |   5 |  15 | 5 7 9 11 13 15
      5 |     2 |       6 |   7 |  21 | 7 9 11 13 15 17 19 21
  The scoring function has a step change every 4 notes.
  If we flip ANY great by perfect, that note will be worth exactly 3 times.
  But how can we guarantee that the step change won't make us run out of flips
  to reach all values?
  For example,
    + 2 -> flip 1st
    + 4 -> flip 1 2
    + 6 -> 1 2 3
    + 8 -> 4 1 2
    +10 -> 4 1 2 3
    +12 -> 4 5 1 2
  Well, as long as the previous step sum is bigger than the note after the step:
  we can always represent the next step with notes from the previous step.
  In other words, 4*(x^2 + 1) >= (x + 1)^2 + 1
  Since (3x^2 - 2x + 2) is always >= 0: it's proven \o/.

Now, what about requiring a combo k and multiple combos?
We can view it as a chain of combos up to k with at least one being k.
This way, we model the search with just (i, min, max) and prune by min and max.

Wait, how can we guarantee that the merging of combos won't break the property
that all values between min and max (and same parity) are reachable?
Because both combos have that property, you can view the merge as a shift.
For example (it doesn't even need to follow the score function),
  [2 4 6] + [20 22 24] ->
    looking at the min at [2 4 6] all of [20 22 24] is shifted by 2 [22 24 26]
    then, we just add the remaining cases from: [22 24 26 28 30]
So, (max - min) will increase but the property will remain \o/

To honest, I'm still baffled at how much the pruning is strong. That one I don't
have a good intuition but it makes sense that bounding the scores is quite
limiting.
*/

const int kMaxK = 500;

int Great(const int c) {
  const int c4 = c / 4;
  return c4 * c4 + 1;
}
int Perfect(const int c) { return Great(c) * 3; }

const std::array<int, kMaxK + 1> kMinScoreByCombo = []() {
  std::array<int, kMaxK + 1> a;
  a[0] = 0;
  for (int i = 1; i <= kMaxK; ++i) {
    a[i] = a[i - 1] + Great(i);
  }
  return a;
}();
const std::array<std::array<int, kMaxK + 1>, kMaxK + 1> kMaxPossibleByRemAndK =
    []() {
      std::array<std::array<int, kMaxK + 1>, kMaxK + 1> a;
      for (int k = 0; k <= kMaxK; ++k) {
        int score = 0;
        a[0][k] = 0;
        for (int i = 1, c = 0; i <= kMaxK; ++i) {
          ++c;
          if (c > k) {
            c = 0;
          } else {
            score += Perfect(c);
          }
          a[i][k] = score;
        }
      }
      return a;
    }();

struct TestCase {
  int n, k, m;

  int it = 0;
  bool Search(const int i, const int min, const int max) {
    ++it;
    // std::println("\t{} {} {} {}", c, i, min, max);
    // Reachable
    if (m >= min && m <= max && ((m & 1) == (min & 1))) return true;
    // Unreachable
    if (i >= n) return false;
    if (min > m) return false;
    if (max + kMaxPossibleByRemAndK[n - i - 1][k] < m) return false;

    // Try all combos :)
    // The prunes above are INCREDIBLE! I'm talking less than O(100) Search
    // calls regardless of the answer!
    for (int nc = std::min(n - i - 1, k); nc >= 0; --nc) {
      const bool ans = Search(i + nc + 1, min + kMinScoreByCombo[nc],
                              max + 3 * kMinScoreByCombo[nc]);
      if (ans) return true;
    }
    return false;
  }
  bool Search() {
    return Search(k, kMinScoreByCombo[k], 3 * kMinScoreByCombo[k]);
  }
  bool Solve() {
    if (k > n || m % 100 != 0) return false;
    if (n == 0 || k == 0) return m == 0;
    m /= 100;
    const bool ans = Search();
    return ans;
  }
  bool Run() {
    if (!(std::cin >> n >> k >> m)) return false;
    const bool ans = Solve();
    DEBUG std::cout << n << " " << k << " " << m << "\n";
    DEBUG2 std::cout << "\tit: " << it << "\n";
    std::cout << (ans ? "Yes" : "No") << "\n";
    // std::println("{}", (ans ? "Yes" : "No"));
    return true;
  }
};
TestCase test_case;

int main() {
  DEBUG {}
  else {
    std::ios::sync_with_stdio(false);
    std::cin.tie(nullptr);
  }

  int test_cases;
  std::cin >> test_cases;
  for (int t = 1; t <= test_cases; ++t) {
    test_case = TestCase{};
    test_case.Run();
  }

  return 0;
}
