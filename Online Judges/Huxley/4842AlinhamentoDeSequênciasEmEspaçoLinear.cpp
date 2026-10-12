#include <bits/stdc++.h>
#define DEBUG if (0)
#define lli long long int
#define ldouble long double

const int kMaxN = 2e2;
const int kMatch = 0, kMismatch = 1, kGap = 2;

struct TestCase {
  std::string s, t;
  int n, m;
  std::array<std::array<int, kMaxN>, kMaxN> memo;
  std::array<std::array<char, kMaxN>, kMaxN> path;
  int Solve(const int i = 0, const int j = 0) {
    if (i == n || j == m) return kGap * (n - i + m - j);
    int& ans = memo[i][j];
    if (ans != -1) return ans;
    char& choice = path[i][j];

    const int match = Solve(i + 1, j + 1) + kMatch * (s[i] == t[j]) +
                      kMismatch * (s[i] != t[j]);
    const int gapl = Solve(i, j + 1) + kGap;
    const int gapr = Solve(i + 1, j) + kGap;
    const int mini = std::min({match, gapl, gapr});

    // mlr - bad
    // mrl - bad
    // lmr - good
    const std::vector<std::pair<int, char>> order{
        {gapl, 'l'},
        {match, 'm'},
        {gapr, 'r'},
    };
    for (const auto [v, c] : order) {
      if (mini == v) {
        choice = c;
        break;
      }
    }
    return ans = mini;
  }
  bool Run() {
    if (!(std::cin >> s >> t)) return false;
    n = s.size(), m = t.size();
    const int max_nm = std::max(n, m);
    for (auto& line : memo) line.fill(-1);
    const int ans = Solve();
    std::string as, at;
    int i = 0, j = 0;
    for (; i < n && j < m;) {
      const char choice = path[i][j];
      switch (choice) {
        case 'm':
          as.push_back(s[i++]), at.push_back(t[j++]);
          break;
        case 'l':
          as.push_back('-'), at.push_back(t[j++]);
          break;
        case 'r':
        default:
          as.push_back(s[i++]), at.push_back('-');
          break;
      }
    }
    while (i < n) as.push_back(s[i++]);
    while (j < m) at.push_back(t[j++]);
    while ((int)as.size() < (int)at.size()) as.push_back('-');
    while ((int)at.size() < (int)as.size()) at.push_back('-');
    std::cout << ans << "\n";
    std::cout << as << "\n";
    std::cout << at << "\n";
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
