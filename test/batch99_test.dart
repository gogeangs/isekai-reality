// 묶음 99: #515 조각 확률 · #516 지역 세기 · #518 길의 단서 · 마차 임무 · #512 단계 장비 · #511 보스 세트 거래 ·
// #513 추가 능력 · #509 연금술사 물약 · #519 얻는 곳 줄

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/armory.dart';
import 'package:isekai_reality/core/rules/rules.dart';

import 'batch52_test.dart' as b52;
import 'batch53_test.dart' as b53;
import 'batch56_test.dart' as b56;
import 'batch95_test.dart' as t95;
import 'batch98_test.dart' as t98;
import 'support/village_seed.dart';

void main() {
  setUp(() => b56.now = b52.t0);

  group('#515 희귀 책 조각 확률 (하루 1개 한도는 그대로)', () {
    test('새 확률', () {
      expect(BookDropRules.bossMeteor, 0.27);
      expect(BookDropRules.floorGuard, 0.19);
      expect(BookDropRules.lampGuard, 0.4);
      expect(BookDropRules.nightShadow, 0.1);
      expect(BookDropRules.chestLucky, 0.4);
      expect(BookDropRules.guardianWind, 0.4);
      expect(BookDropRules.harvestEarth, 0.08);
    });
  });

  group('#516 지역마다 몬스터 세기 · 경험치 +7%', () {
    test('지역 배율', () {
      expect(Act3Rules.regionPower(0), 1);
      expect(Act3Rules.regionPower(1), closeTo(Act3Rules.stepPower, 1e-9));
      expect(Act3Rules.regionPower(4), closeTo(math.pow(Act3Rules.stepPower, 4), 1e-9));
    });
  });

  group('#518 길의 단서', () {
    test('규칙: 단서 3 · 2만 보 · 싸움 걸음 · 마차', () {
      expect(Act3Rules.clueCount, 3);
      expect(Act3Rules.roadSteps, 20000);
      expect(Act3Rules.roadFieldWin, 400);
      expect(Act3Rules.roadFloorWin, 800);
      expect(Act3Rules.roadMidWin, 1200);
      expect(Act3Rules.roadDenWin, 1500);
      expect(Act3Rules.roadLampWin, 2000);
      expect(Act3Rules.cartPerDay, 2);
      expect(Act3Rules.cartGold(0), 300);
      expect(Act3Rules.cartGold(3), 600);
    });

    test('3막 계정은 단서 표시가 붙고 0 / 3 · 들판에서 이기면 길 +400보', () async {
      final c = await t95.act3With();
      expect(c.act3.has('clue99'), isTrue);
      expect(c.cluesFound, 0);
      final r = await t95.fieldWin(c);
      expect(r.won, isTrue);
      expect(c.roadToday[Act3Rules.srcFight], 400);
      expect(c.act3.roadSteps, 400);
    });

    test('마차: 동료 없이는 못 보냄', () async {
      final c = await t95.act3With();
      expect(c.cartBlock('explore', const []), isNotNull);
      expect(c.cartRunsToday, 0);
      expect(c.cartAway, isFalse);
    });

    test('걷기 퀘스트는 사냥 · 호위 목표로', () {
      final all = [for (final r in RegionRules.all) ...r.quests];
      expect(all.where((q) => q.kind == RQKind.walk), isEmpty);
      expect(all.where((q) => q.kind == RQKind.escort), isNotEmpty);
    });
  });

  group('#512 단계 장비', () {
    test('은 · 흑철 · 미스릴 × 14부위 = 42 (묶음 115 반지 · 귀걸이 · 부적) · 그림 이름', () {
      expect(TierGearRules.infos.length, 42);
      expect(TierGearRules.listOf(GearTier.silver).length, 14);
      final sword = EquipmentRules.info(EquipBase.mithrilSword);
      expect(sword.asset, 'equip_mithrilSword');
      expect(sword.gold, 1500);
      expect(TierGearRules.weaponKindOf(EquipBase.silverBow), 'bow');
      expect(MasteryRules.weaponKind(EquipBase.darkironAxe), 'axe');
    });

    test('세기: 단계마다 오름 · 미스릴 무기 > 흑철 > 은', () {
      double atk(EquipBase b) => EquipmentRules.info(b).attack;
      expect(atk(EquipBase.silverSword) < atk(EquipBase.darkironSword), isTrue);
      expect(atk(EquipBase.darkironSword) < atk(EquipBase.mithrilSword), isTrue);
    });

    test('잠김: 1막 계정은 은도 못 만듦 · 3막은 흑철까지', () async {
      final c1 = await startVillage(14, gains: {'gold': 5000});
      expect(c1.tierOpen(GearTier.iron), isTrue);
      expect(c1.tierOpen(GearTier.silver), isFalse);
      final c3 = await b53.opened(level: 30);
      expect(c3.tierOpen(GearTier.darkIron), isTrue);
      expect(c3.tierOpen(GearTier.mithril), isFalse);
    });

    test('금화가 모자라면 못 만듦 · 있으면 금화를 씀', () async {
      final c = await t98.awakened(bag: {'darkIronIngot': 5, 'manaOre': 5, 'hardWood': 5, 'tannedLeather': 5});
      expect(c.oreAct, 3);
      final before = c.player.gold;
      final need = EquipmentRules.info(EquipBase.darkironSword).gold;
      if (before < need) {
        expect(c.canCraft(EquipBase.darkironSword), CraftCheck.gold);
        await c.gainRawForTest({'gold': need});
      }
      expect(c.canCraft(EquipBase.darkironSword), CraftCheck.ok);
      final g0 = c.player.gold;
      final item = await c.craft(EquipBase.darkironSword);
      expect(item, isNotNull);
      expect(c.player.gold, g0 - need);
    });
  });

  group('#511 보스 세트 거래소', () {
    test('보스 세트는 올림 · 잿빛 유품은 안 됨', () {
      EquipItem e(EquipBase b) => EquipItem(uid: 'x', base: b, grade: EquipGrade.purple);
      expect(MarketRules.equipTradable(e(EquipBase.wardenWeapon)), isTrue);
      expect(MarketRules.equipTradable(e(EquipBase.skyWeapon)), isTrue);
      expect(MarketRules.equipTradable(e(EquipBase.ashCrown)), isFalse);
      expect(MarketRules.equipTradable(e(EquipBase.mithrilBody)), isTrue);
    });

    test('기준 값: 보스는 세트 · 부위 · 강화 · 단계는 등급 × 배율', () {
      expect(MarketRules.bossValue(EquipBase.wardenWeapon), 780);
      expect(
          MarketRules.equipBase(EquipItem(uid: 'x', base: EquipBase.wardenWeapon, grade: EquipGrade.purple, enhance: 5)),
          1170);
      // 묶음 111 #573 파랑 200 · #574 미스릴 ×4
      expect(MarketRules.equipBase(EquipItem(uid: 'x', base: EquipBase.mithrilSword, grade: EquipGrade.blue)), 800);
      expect(MarketRules.equipBase(EquipItem(uid: 'x', base: EquipBase.cap, grade: EquipGrade.blue)), 200);
    });
  });

  group('#513 추가 능력', () {
    test('등급마다 개수 · 막마다 커짐', () {
      final rng = math.Random(3);
      for (var i = 0; i < 50; i++) {
        expect(ExtraRules.roll(EquipGrade.green, rng).length, 1);
        final o = ExtraRules.roll(EquipGrade.orange, rng);
        expect(o.length, inInclusiveRange(1, 4));
      }
      final (lo1, hi1) = ExtraRules.rangeOf(ExtraRules.crit, 1, EquipGrade.green);
      final (lo5, hi5) = ExtraRules.rangeOf(ExtraRules.crit, 5, EquipGrade.orange);
      expect(lo5 > lo1 && hi5 > hi1, isTrue);
    });

    test('몬스터가 잘 주는 능력 · 도감 한 줄', () {
      expect(ExtraRules.favoredOf(MonsterId.values.firstWhere((m) => m.name.toLowerCase().contains('wolf'))),
          contains(ExtraRules.crit));
      expect(ExtraRules.favoredLine(MonsterId.values.first), isNotEmpty);
    });

    test('짧은 이름 · 희귀 줄', () {
      expect(ExtraRules.label(ExtraRules.crit, 6), '치명 +6%');
      expect(ExtraRules.label(ExtraRules.shield, 1), '첫 피해 막기');
      expect(ExtraRules.isRare(ExtraRules.twice), isTrue);
      expect(ExtraRules.isRare(ExtraRules.atk), isFalse);
    });

    test('장비 능력 합이 전투에 붙음 (치명 피해 · 흡혈 · 첫 피해 막기)', () {
      final b = Battle.forPlayer(
        level: 10,
        stats: BattleRules.expectedStats(10),
        floors: [Foe(monster: MonsterId.values.first, maxHp: 100, attack: 5)],
        gear: const GearBonus(ex: {'critD': 20, 'steal': 3, 'rShield': 1}),
      );
      expect(b.critMult, closeTo(StatRules.critMultiplier + 0.2, 1e-9));
      expect(b.lifeSteal, closeTo(0.03, 1e-9));
      expect(b.firstShield, 1);
    });

    test('예전 장비는 그대로 · 보스 제작은 예전 5능력', () {
      final rng = math.Random(1);
      for (var i = 0; i < 30; i++) {
        final ex = EquipmentRules.rollExtras(EquipGrade.purple, rng, legacy: true);
        expect(ex.keys.every((k) => StatKindInfo.parse(k) != null), isTrue);
      }
    });
  });

  group('#509 연금술사만 만드는 물약', () {
    test('나눔: 회복 · 기력 · 상태 풀기 · 정령 물약은 누구나', () {
      expect(AlchemyRules.alchemistOnly(PotionId.heal), isFalse);
      expect(AlchemyRules.alchemistOnly(PotionId.jobMana), isFalse);
      expect(AlchemyRules.alchemistOnly(PotionId.antidote), isFalse);
      expect(AlchemyRules.alchemistOnly(PotionId.spiritPotion), isFalse);
      expect(AlchemyRules.alchemistOnly(PotionId.strength), isTrue);
      expect(AlchemyRules.alchemistOnly(PotionId.resistFire), isTrue);
      expect(AlchemyRules.alchemistOnly(PotionId.weaponFire), isTrue);
      expect(AlchemyRules.alchemistOnly(PotionId.steps), isTrue);
    });

    test('전사는 숨김 · 연금술사는 보임 · 각성 전은 모두', () async {
      final w = await t98.awakened();
      expect(w.canBrewKind(PotionId.strength), isFalse);
      expect(w.canBrewKind(PotionId.heal), isTrue);
      expect(w.alchemistOnlyCount, greaterThan(0));
      expect(w.knownRecipes.any(AlchemyRules.alchemistOnly), isFalse);
      final a = await t98.awakened(main: 'alchemist');
      expect(a.canBrewKind(PotionId.strength), isTrue);
      expect(a.alchemistOnlyCount, 0);
      final pre = await startVillage(14);
      expect(pre.canBrewKind(PotionId.strength), isTrue);
    });

    test('직업 고르기 설명', () {
      expect(JobRules.info(JobId.alchemist).trait, contains('능력 · 저항 · 공격 물약을 만들 수 있어요'));
    });
  });
}
