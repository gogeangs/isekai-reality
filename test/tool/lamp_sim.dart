// 개발용: 묶음 87 #438 · #439 3막 등불 보스 턴제 시뮬 (flutter test test/tool/lamp_sim.dart). CI 대상 아님.
import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/core/rules/rules.dart';

import 'level_sim.dart' show profile;

const regionAllies = [
  [StoryAlly.lian, StoryAlly.garen],
  [StoryAlly.barkan, StoryAlly.nia],
  [StoryAlly.popo, StoryAlly.lian],
  [StoryAlly.sera, StoryAlly.garen],
  [StoryAlly.teo, StoryAlly.sera],
];

LampAlly storyAlly(StoryAlly s, int lv) {
  final st = Act3Rules.story(s);
  final magic = st.role == AllyJob.mage || st.role == AllyJob.priest;
  final atk = (magic ? st.stats[3] : st.stats[0]) / Act3Rules.baseStat;
  return LampAlly(
    name: st.name,
    story: s.name,
    maxHp: (BattleRules.baselineMaxHp(lv) * Act3Rules.allyHp * st.stats[1] / Act3Rules.baseStat).round(),
    attack: (BattleRules.baselineAttack(lv) * Act3Rules.allyAttack * atk).round(),
    skill: st.skills.first,
    light: st.element == Element.light,
    priest: st.role == AllyJob.priest,
  );
}

LampTurn make(int region, int lv, int seed, {bool allies = true, List<StoryAlly>? pair}) {
  final p = profile('B', lv);
  final hero = Battle.forPlayer(level: lv, stats: p.stats, gear: p.gear,
      floors: [BattleRules.fieldFoe(level: lv, monster: MonsterId.giantRat)]);
  final regLv = Act3Rules.regions[region].level;
  return LampTurn(
    boss: LampBoss.values[region],
    level: Act3Rules.foeLevel(lv, regLv),
    region: region,
    heroMaxHp: hero.playerMaxHp,
    heroHp: hero.playerMaxHp,
    heroAttack: hero.playerAttack,
    crit: hero.playerCrit,
    evade: hero.playerEvade,
    damageTaken: hero.damageTaken,
    mp: 60,
    mpMax: 60,
    skills: const [AshTurnSkill(key: 'x', name: '내려베기', mp: 20, attack: true)],
    allies: allies ? [for (final s in pair ?? regionAllies[region]) storyAlly(s, lv)] : const [],
    hasPet: true,
    potions: const [BattlePotion(key: 'p', name: '물약', count: 3, hpRatio: 0.4)],
    rng: math.Random(seed),
  );
}

/// 예고를 보고 싸움
LampCmd? pick(LampTurn t, {bool smart = true}) {
  LampCmd? ally({bool attackOk = true}) {
    for (var i = 0; i < t.allies.length; i++) {
      final c = i == 0 ? LampCmd.ally0 : LampCmd.ally1;
      if (t.can(c) && (attackOk || !t.allies[i].skillAttacks)) return c;
    }
    return null;
  }
  if (t.bound) {
    for (final c in [LampCmd.skill1, LampCmd.ally0, LampCmd.ally1]) {
      if (t.can(c) && (c == LampCmd.skill1 ? t.skills.first.key == 'bookPurify' : t.allyOf(c)!.skillCleanses)) return c;
    }
    if (t.hp < t.heroMaxHp * 0.6 && t.can(LampCmd.potion)) return LampCmd.potion;
    return LampCmd.guard;
  }
  if (t.hp < t.heroMaxHp * 0.35 && t.can(LampCmd.potion)) return LampCmd.potion;
  if (smart) {
    if (t.intent == LampIntent.counter) return ally(attackOk: false) ?? LampCmd.guard;
    if (t.bigNext && t.intent != LampIntent.steal && t.intent != LampIntent.harden && t.intent != LampIntent.spore) {
      return LampCmd.guard;
    }
    if (t.armor > 0 && t.can(LampCmd.skill1)) return LampCmd.skill1;
  }
  final a = ally();
  if (a != null) return a;
  if (t.can(LampCmd.skill1) && (t.mp >= 40 || !smart)) return LampCmd.skill1;
  return LampCmd.strike;
}

void main() {
  if (const bool.fromEnvironment('PAIRS')) return pairMain();
  test('lamp sim', () {
    for (final smart in [true, false]) {
      print(smart ? '== 예고를 보고' : '== 예고 무시');
      print('지역 | Lv | 이김% | 평균 턴(이긴 판) | 남은 HP% | 동료 둘 다 쉼% ');
      for (var r = 0; r < 5; r++) {
        for (final lv in {Act3Rules.regions[r].level, Act3Rules.regions[r].level + 5, 31}) {
          var w = 0, turns = 0, rest = 0;
          var hpLeft = 0.0;
          const n = 400;
          for (var s = 0; s < n; s++) {
            final t = make(r, lv, s);
            while (!t.isOver && t.turn < 80) {
              t.act(pick(t, smart: smart)!);
            }
            if (t.won) {
              w++;
              turns += t.turn;
              hpLeft += t.hp / t.heroMaxHp;
            }
            if (t.allies.every((a) => a.down)) rest++;
          }
          print('${r + 1} | $lv | ${(100 * w / n).round()}% | ${w == 0 ? '-' : (turns / w).toStringAsFixed(1)} | '
              '${w == 0 ? '-' : (100 * hpLeft / w).round()}% | ${(100 * rest / n).round()}%');
        }
      }
    }
  });
}

void pairMain() {
  test('lamp pairs', () {
    print('보스 | ${[for (final a in StoryAlly.values) Act3Rules.story(a).name].join(' | ')} | 동료 없음');
    for (var r = 0; r < 5; r++) {
      final lv = Act3Rules.regions[r].level;
      String one(List<StoryAlly>? pair, {bool allies = true}) {
        var w = 0, turns = 0;
        const n = 300;
        for (var s = 0; s < n; s++) {
          final t = make(r, lv, s, pair: pair, allies: allies);
          while (!t.isOver && t.turn < 80) {
            t.act(pick(t)!);
          }
          if (t.won) {
            w++;
            turns += t.turn;
          }
        }
        return '${w == 0 ? '-' : (turns / w).toStringAsFixed(1)}턴 ${(100 * w / n).round()}%';
      }
      print('${LampBoss.values[r].name} | ${[
        for (final a in StoryAlly.values) one([a, a == StoryAlly.lian ? StoryAlly.garen : StoryAlly.lian])
      ].join(' | ')} | ${one(null, allies: false)}');
    }
  });
}
