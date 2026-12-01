// 개발용: 묶음 90 #448 계속 누를 때 3막 판 시간 (flutter test test/tool/tap_sim.dart)
import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart' show A3Kind;
import 'package:isekai_reality/core/rules/rules.dart';

import 'act3_sim.dart' as a3;
import 'lamp_sim.dart' as lamp;
import 'level_sim.dart' show profile;

/// [perSec] 초당 누르기 (틱 0.9초)
(double ticks, double win) run(int r, A3Kind k, List<List<MonsterId>> groups, double perSec, {int n = 200}) {
  final lv = Act3Rules.regions[r].level;
  final p = profile('B', lv);
  var t = 0, w = 0;
  for (var s = 0; s < n; s++) {
    final b = Battle.forPlayer(
      level: lv, stats: p.stats, gear: p.gear, rng: math.Random(s),
      floors: [for (final m in groups[s % groups.length]) a3.foe(m, k, lv, r)],
      potions: const [BattlePotion(key: 'p', name: '물약', count: 3, hpRatio: 0.4)],
      autoHp: 35, telegraphs: true, heroSkills: true,
      allies: [for (final a in lamp.regionAllies[r]) a3.ally(a, lv)],
    );
    var combo = 0;
    var carry = 0.0;
    while (!b.isOver && b.ticks < 2000) {
      b.tick();
      carry += perSec * 0.9;
      while (carry >= 1 && !b.isOver) {
        carry -= 1;
        combo++;
        b.tapStrike(combo);
        if (b.phase == BattlePhase.floorCleared) break;
      }
    }
    t += b.ticks;
    if (b.phase == BattlePhase.cleared) w++;
  }
  return (t / n, w / n);
}

void main() {
  test('tap', () {
    print('지역 | 종류 | 안 누름 (틱 · 이김) | 초당 3번 | 초당 6번(최대)');
    for (var r = 0; r < 5; r++) {
      final reg = r == 0 ? null : RegionRules.all[r - 1];
      final fields = [
        for (final pl in Act3Rules.regions[r].places)
          if (pl.monster != null) [pl.monster!, if (pl.monster == MonsterId.goblinRaider) pl.monster!],
      ];
      final fl = reg?.floors ?? BaldrinRules.floors;
      final groups = {
        A3Kind.field: fields,
        A3Kind.floor: [for (final f in fl) if (!f.boss) f.foes],
        A3Kind.mid: [for (final f in fl) if (f.boss && !f.lamp) f.foes],
        A3Kind.den: [[reg?.hidden.boss ?? MonsterId.ashWolfAlpha]],
      };
      for (final e in groups.entries) {
        String f((double, double) x) => '${x.$1.toStringAsFixed(1)} · ${(100 * x.$2).round()}%';
        final a = run(r, e.key, e.value, 0), b = run(r, e.key, e.value, 3), c = run(r, e.key, e.value, 6);
        print('${r + 1} | ${e.key.name} | ${f(a)} | ${f(b)} (${(100 * (1 - b.$1 / a.$1)).round()}%↓) | ${f(c)} (${(100 * (1 - c.$1 / a.$1)).round()}%↓)');
      }
    }
  });
}
