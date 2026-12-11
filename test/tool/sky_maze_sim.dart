// 개발용 시뮬레이션 (flutter test test/tool/sky_maze_sim.dart). CI 대상 아님.
// 구름 미로 (#609): 층마다 계단까지 걷은 칸 (= 든 바람) · 깃털 수.
import 'dart:math' as math;

import 'package:isekai_reality/core/rules/rules.dart';

/// 알고 걸을 때 가장 적게 걷는 칸 (문은 공짜)
int best(SkyBoard b, int target) {
  final cost = List<int>.filled(b.cells.length, 1 << 20);
  cost[b.entrance] = 0;
  final dq = <int>[b.entrance];
  while (dq.isNotEmpty) {
    dq.sort((p, q) => cost[p] - cost[q]);
    final i = dq.removeAt(0);
    final nx = <(int, int)>[
      for (final j in b.neighbors4(i)) (j, 1),
      if (b.doors[i] != null) (b.doors[i]!, 0),
    ];
    for (final (j, w) in nx) {
      if (cost[i] + w < cost[j]) {
        cost[j] = cost[i] + w;
        dq.add(j);
      }
    }
  }
  return cost[target];
}

/// 모르고 걸을 때 (문을 찾으면 안 가 본 섬부터, 아니면 아무 구름)
(int reveals, bool shard) walk(SkyBoard b, math.Random rng, {bool wantShard = false}) {
  final opened = {b.entrance};
  var here = 0;
  var n = 0;
  var shard = false;
  while (!(opened.contains(b.goal) && (!wantShard || shard))) {
    final visited = {for (final i in opened) b.isletOf(i)};
    final go = opened.where((d) => b.doors[d] != null && !visited.contains(b.isletOf(b.doors[d]!))).toList();
    if (go.isNotEmpty) {
      final to = b.doors[go.first]!;
      opened.add(to);
      here = b.isletOf(to);
      continue;
    }
    var front = [for (final i in b.cellsOf(here)) if (b.canReveal(i, opened)) i];
    if (front.isEmpty) {
      front = [for (var i = 0; i < b.cells.length; i++) if (b.canReveal(i, opened)) i];
      if (front.isEmpty) break;
    }
    final i = front[rng.nextInt(front.length)];
    opened.add(i);
    here = b.isletOf(i);
    n++;
    if (b.at(i) == SkyCell.shard) shard = true;
  }
  return (n, shard);
}

void main() {
  const seeds = 3000;
  final rng = math.Random(7);
  for (var f = 1; f <= 3; f++) {
    final info = SkyWalkRules.floor(f);
    final bests = <int>[], walks = <int>[], walksShard = <int>[], springs = <int>[];
    for (var s = 0; s < seeds; s++) {
      final b = SkyBoard.generate(s, f, isle: Isle.values[s % 5]);
      bests.add(best(b, b.goal));
      walks.add(walk(b, rng).$1);
      walksShard.add(walk(b, rng, wantShard: true).$1);
      springs.add(b.cells.where((c) => c == SkyCell.spring).length);
    }
    int pct(List<int> l, double p) => (l.toList()..sort())[((l.length - 1) * p).round()];
    double avg(List<int> l) => l.reduce((a, c) => a + c) / l.length;
    String feathers(List<int> l) {
      // 오를 때 바람만 (앞 층 남은 바람 · 바람 샘 빼고), 모자라면 깃털 하나에 그 층 바람
      int fe(int n) => n <= info.wind ? 0 : ((n - info.wind) / info.wind).ceil();
      return '평균 ${(l.map(fe).reduce((a, c) => a + c) / l.length).toStringAsFixed(2)} · 90% ${fe(pct(l, .9))}';
    }
    // ignore: avoid_print
    print('${f}층 ${info.name} (칸 ${SkyBoard.generate(0, f).count} · 바람 ${info.wind}) '
        '| 알고 걸을 때 최소 ${avg(bests).toStringAsFixed(1)} (최대 ${pct(bests, 1)}) '
        '| 모르고 계단까지 평균 ${avg(walks).toStringAsFixed(1)} · 중간 ${pct(walks, .5)} · 90% ${pct(walks, .9)} · 깃털 ${feathers(walks)} '
        '| 계단+유물 조각 평균 ${avg(walksShard).toStringAsFixed(1)} · 90% ${pct(walksShard, .9)} · 깃털 ${feathers(walksShard)}');
  }
}
