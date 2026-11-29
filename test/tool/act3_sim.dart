// 개발용: 묶음 87 #438 3막 난이도 표 (flutter test test/tool/act3_sim.dart). CI 대상 아님.
// (나) 새 기준 각성자 + 그 지역 이야기 동료 둘(내 레벨). 필드 · 요새 층 · 중간 보스 · 등불(턴제) · 숨은 보스 이김%.
import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart' show A3Kind;
import 'package:isekai_reality/core/rules/rules.dart';

import 'lamp_sim.dart' as lamp;
import 'level_sim.dart' show profile;

BattleAlly ally(StoryAlly s, int lv) {
  final st = Act3Rules.story(s);
  final magic = st.role == AllyJob.mage || st.role == AllyJob.priest;
  final atk = (magic ? st.stats[3] : st.stats[0]) / Act3Rules.baseStat;
  return BattleAlly(
    id: s.name,
    name: st.name,
    maxHp: (BattleRules.baselineMaxHp(lv) * Act3Rules.allyHp * st.stats[1] / Act3Rules.baseStat).round(),
    attack: (BattleRules.baselineAttack(lv) * Act3Rules.allyAttack * atk).round(),
    skill: st.skills.first,
    crit: (0.05 + (st.stats[2] - Act3Rules.baseStat) * 0.01).clamp(0.0, 0.5),
    element: st.element,
  );
}

/// 시험용 덮어쓰기 (종류 → (HP ×, 공격 ×))
Map<A3Kind, (double, double)> over = {};

Foe foe(MonsterId m, A3Kind k, int lv, int region) {
  final (hpX, atkX) = over[k] ?? switch (k) {
    A3Kind.mid => (BaldrinRules.midHp, BaldrinRules.midAtk),
    A3Kind.lamp => (BaldrinRules.lampHp, BaldrinRules.lampAtk),
    A3Kind.den => (BaldrinRules.denHp, BaldrinRules.denAtk),
    _ => (Act3Rules.fieldHp, Act3Rules.fieldAttack),
  };
  final regLv = Act3Rules.regions[region].level;
  final b = BattleRules.fieldFoe(level: Act3Rules.foeLevel(lv, regLv), monster: m);
  final scale = region == 0 ? 1.0 : RegionRules.hpScale(Region.values[region]);
  final tune = over.containsKey(k) || const bool.fromEnvironment('BEFORE')
      ? 1.0
      : switch (k) {
          A3Kind.floor => Act3Rules.floorTune[region],
          A3Kind.mid => Act3Rules.midTune[region],
          A3Kind.den => Act3Rules.hiddenTune[region],
          _ => 1.0,
        };
  return Foe(
    monster: m,
    maxHp: math.max(1, (b.maxHp * hpX * scale * tune).round()),
    attack: math.max(1, (b.attack * atkX * (1 + (scale - 1) / 2) * tune).round()),
    defense: b.defense,
    speed: b.speed,
  );
}

double rate(int region, int lv, A3Kind k, List<List<MonsterId>> groups, {int n = 120}) {
  final p = profile('B', lv);
  var w = 0;
  for (var s = 0; s < n; s++) {
    final g = groups[s % groups.length];
    final b = Battle.forPlayer(
      level: lv,
      stats: p.stats,
      gear: p.gear,
      rng: math.Random(s),
      floors: [for (final m in g) foe(m, k, lv, region)],
      potions: const [BattlePotion(key: 'p', name: '물약', count: 3, hpRatio: 0.4)],
      autoHp: 35,
      telegraphs: true,
      heroSkills: true,
      allies: [for (final a in lamp.regionAllies[region]) ally(a, lv)],
    ).runToEnd();
    if (b.phase == BattlePhase.cleared) w++;
  }
  return w / n;
}

double lampRate(int region, int lv, {int n = 300}) {
  var w = 0;
  for (var s = 0; s < n; s++) {
    final t = lamp.make(region, lv, s);
    while (!t.isOver && t.turn < 80) {
      t.act(lamp.pick(t)!);
    }
    if (t.won) w++;
  }
  return w / n;
}

void main() {
  if (const bool.fromEnvironment("SEARCH")) return searchMain();
  test('act3 sim', () {
    for (final arg in const String.fromEnvironment('OVER').split(';')) {
      if (arg.isEmpty) continue;
      final [k, h, a] = arg.split(',');
      over[A3Kind.values.byName(k)] = (double.parse(h), double.parse(a));
    }
    print('지역 | Lv | 필드 | 요새 층 | 중간 보스 | 등불(턴제) | 숨은 보스');
    for (var r = 0; r < 5; r++) {
      final reg = r == 0 ? null : RegionRules.all[r - 1];
      final fields = [
        for (final pl in Act3Rules.regions[r].places)
          if (pl.monster != null) [pl.monster!, if (pl.monster == MonsterId.goblinRaider) pl.monster!],
      ];
      final fl = reg?.floors ?? BaldrinRules.floors;
      final floors = [for (final f in fl) if (!f.boss) f.foes];
      final mid = [for (final f in fl) if (f.boss && !f.lamp) f.foes];
      final den = [reg?.hidden.boss ?? MonsterId.ashWolfAlpha];
      for (final lv in {Act3Rules.regions[r].level, Act3Rules.regions[r].level + 5, 31}) {
        String pc(double x) => '${(100 * x).round()}%';
        print('${r + 1} | $lv | ${pc(rate(r, lv, A3Kind.field, fields))} | ${pc(rate(r, lv, A3Kind.floor, floors))} | '
            '${pc(rate(r, lv, A3Kind.mid, mid))} | ${pc(lampRate(r, lv))} (실시간 ${pc(rate(r, lv, A3Kind.lamp, [reg?.floors[4].foes ?? BaldrinRules.floors[4].foes]))}) | ${pc(rate(r, lv, A3Kind.den, [den]))}');
      }
    }
  });
}

/// 지역마다 목표 이김%에 맞는 배수 찾기 (HP · 공격 모두 × k)
void searchMain() {
  test('act3 search', () {
    const targets = {A3Kind.floor: 0.9, A3Kind.mid: 0.8, A3Kind.den: 0.4};
    const base = {A3Kind.floor: (1.8, 1.3), A3Kind.mid: (3.5, 1.5), A3Kind.den: (5.0, 1.8)};
    for (var r = 0; r < 5; r++) {
      final reg = r == 0 ? null : RegionRules.all[r - 1];
      final fl = reg?.floors ?? BaldrinRules.floors;
      final groups = {
        A3Kind.floor: [for (final f in fl) if (!f.boss) f.foes],
        A3Kind.mid: [for (final f in fl) if (f.boss && !f.lamp) f.foes],
        A3Kind.den: [
          [reg?.hidden.boss ?? MonsterId.ashWolfAlpha]
        ],
      };
      final lv = Act3Rules.regions[r].level;
      final out = <String>[];
      for (final k in targets.keys) {
        var lo = 0.5, hi = 4.0;
        for (var it = 0; it < 12; it++) {
          final m = (lo + hi) / 2;
          over[k] = (base[k]!.$1 * m, base[k]!.$2 * m);
          final w = rate(r, lv, k, groups[k]!, n: 100);
          if (w > targets[k]!) {
            lo = m;
          } else {
            hi = m;
          }
        }
        final m = (lo + hi) / 2;
        over[k] = (base[k]!.$1 * m, base[k]!.$2 * m);
        out.add('${k.name} ×${m.toStringAsFixed(2)} → ${(100 * rate(r, lv, k, groups[k]!, n: 200)).round()}% / Lv31 ${(100 * rate(r, 31, k, groups[k]!, n: 200)).round()}%');
        over.remove(k);
      }
      print('지역 ${r + 1}: ${out.join(' · ')}');
    }
  });
}
