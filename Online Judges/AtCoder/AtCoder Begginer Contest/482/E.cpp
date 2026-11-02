#include <bits/stdc++.h>
#define DEBUG if (0)
#define lli long long int
#define ldouble long double

/*
My initial idea was to find the diameter and then from the corners divide the
leafs in 2 groups (A, B).
However, there are cases where
  a in A, b in B
  and dist(a, b) < diameter
Here is the smallest case I found:
2-6
|\3
'-1-7-8
  '-4-5
diameter = 4
corner 8 -> 3 5 6
corner 5 -> 3 6 8
however, dist(3,6) = 2
In this case, the center is 1 and it branches into 3 groups: [3 6], [5], [8]
All of which are have distance equal to the diameter \o/
If the diameter is odd, then the center is an edge and we can only have 2 groups
*/

struct TestCase {
  int n;
  std::vector<std::vector<int>> tree;
  std::vector<int> color;

  std::pair<int, int> Bfs(const int start) {
    std::queue<std::tuple<int, int, int>> q;
    q.emplace(start, -1, 0);
    int last = -1, max_d = -1;
    while (!q.empty()) {
      const auto [u, prv, d] = q.front();
      q.pop();
      last = u, max_d = d;

      for (const int v : tree[u]) {
        if (v == prv) continue;
        q.emplace(v, u, d + 1);
      }
    }
    assert(last != -1);
    return {last, max_d};
  }

  std::pair<int, int> FindCenter(const int corner1, const int corner2) {
    std::vector<int> prv_memo(n, -1);
    std::queue<std::tuple<int, int>> q;
    q.emplace(corner1, -1);
    while (!q.empty()) {
      const auto [u, prv] = q.front();
      q.pop();

      for (const int v : tree[u]) {
        if (v == prv) continue;
        prv_memo[v] = u;
        q.emplace(v, u);
      }
    }
    std::vector<int> path;
    for (int u = corner2; u != corner1; u = prv_memo[u]) {
      path.push_back(u);
    }
    path.push_back(corner1);
    DEBUG std::println(
        "\tpath: {}",
        path | std::views::transform([](const int x) { return x + 1; }));
    if (path.size() & 1) {
      return {path[path.size() >> 1], -1};
    } else {
      return {path[path.size() >> 1], path[(path.size() >> 1) - 1]};
    }
  }

  void LeafsAtDistRec(const int u, const int prv, const int budget,
                      std::unordered_map<int, int>& cnt_by_color) {
    if (budget == 0) {
      if ((int)tree[u].size() == 1 && tree[u][0] == prv) {
        ++cnt_by_color[color[u]];
      }
      return;
    }
    for (const int v : tree[u]) {
      if (v == prv) continue;
      LeafsAtDistRec(v, u, budget - 1, cnt_by_color);
    }
  }
  std::unordered_map<int, int> LeafsAtDist(const int u, const int prv,
                                           const int budget) {
    std::unordered_map<int, int> cnt_by_color;
    LeafsAtDistRec(u, prv, budget, cnt_by_color);
    return cnt_by_color;
  }

  bool Run() {
    if (!(std::cin >> n)) return false;
    tree.resize(n);
    color.resize(n);
    for (int i = 1; i < n; ++i) {
      int u, v;
      std::cin >> u >> v;
      --u, --v;
      tree[u].push_back(v), tree[v].push_back(u);
    }
    for (int& ci : color) {
      std::cin >> ci;
      --ci;
    }

    const auto [corner1, _] = Bfs(0);
    const auto [corner2, diameter] = Bfs(corner1);
    const auto [center1, center2] = FindCenter(corner1, corner2);
    std::vector<std::unordered_map<int, int>> leafs_by_branch_by_color;
    DEBUG std::println("\tc1 {} | c2 {} | d {}", center1 + 1, center2 + 1,
                       diameter);
    if (diameter & 1) {
      assert(center2 != -1);
      // 2 centers
      leafs_by_branch_by_color.push_back(
          LeafsAtDist(center1, center2, (diameter >> 1)));
      leafs_by_branch_by_color.push_back(
          LeafsAtDist(center2, center1, (diameter >> 1)));
    } else {
      assert(center2 == -1);
      // 1 center
      for (const int v : tree[center1]) {
        leafs_by_branch_by_color.push_back(
            LeafsAtDist(v, center1, (diameter >> 1) - 1));
      }
    }
    DEBUG std::println("\tleafs_by_branch: {}", leafs_by_branch_by_color);

    lli ans = 0;
    std::vector<int> total_by_color(n, 0);
    for (const auto& cnt_by_color : leafs_by_branch_by_color) {
      for (const auto& [c, cnt] : cnt_by_color) {
        total_by_color[c] += cnt;
      }
    }
    for (const auto& cnt_by_color : leafs_by_branch_by_color) {
      for (const auto& [c, cnt] : cnt_by_color) {
        ans += (lli)cnt * (total_by_color[c] - cnt);
      }
    }
    ans >>= 1;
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
