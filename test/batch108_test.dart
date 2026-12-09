// 묶음 108: #553-2 레벨 표 0.10 · #560 조합 의뢰 3칸 · #561 지도 몬스터 재료 단계 ·
// #562 펫 간식 그림 · #563 연금술사만 회복 물약 · #564 얼굴 자리

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/board_state.dart';
import 'package:isekai_reality/data/storage/record_store.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/profile/profile_screen.dart';

import 'batch52_test.dart' as b52;
import 'batch56_test.dart' as b56;
import 'batch98_test.dart' as t98;

/// 7천 보 하루 ≈ 400 (Lv.21부터 배율) + #552 의뢰 몫
int _day(int lv, {int base = 400, bool quest = true}) {
  final more = quest
      ? (3 * QuestRules.rewardExpAt(lv) + QuestRules.allDoneBonusExpAt(lv)) -
          (3 * QuestRules.rewardExp + QuestRules.allDoneBonusExp) +
          (BoardRules.weeklyExpAt(lv) - BoardRules.weeklyExp) / 7
      : 0;
  return ((base + more) * WalkRewardRules.levelMult(lv)).round();
}

int _days(int target, int curve, {int base = 400, bool quest = true}) {
  var exp = 0, d = 0;
  while (true) {
    final lv = LevelRules.fromTotalExp(exp, curve: curve).level;
    if (lv >= target) return d;
    exp += _day(lv, base: base, quest: quest);
    d++;
  }
}

void main() {
  setUp(() => b56.now = b52.t0);

  group('#553-2 레벨 표 0.10', () {
    test('Lv.20 이하 그대로 · 0.10 · Lv.70까지 예전(270일)보다 늦게', () {
      expect(LevelRules.current, greaterThanOrEqualTo(100)); // 묶음 111 #572: 101
      expect(LevelRules.steepStep, 0.10);
      expect(LevelRules.expRequiredFor(20), LevelRules.expRequiredFor(20, curve: 98));
      expect(LevelRules.expRequiredFor(50), greaterThan(LevelRules.expRequiredFor(50, curve: 99)));
      expect(LevelRules.expRequiredFor(30, curve: 99), 1726, reason: '0.08 표는 99');
      final old = _days(70, 98, quest: false);
      expect(old, 270);
      // 묶음 111 #572: 보상을 올리고 레벨 표 101 (Lv.30부터 더 가파름)
      expect(_days(70, 101), greaterThan(old));
    });
  });

  group('#560 조합 의뢰 3칸 · 하루 한도 없음', () {
    test('끝낸 수가 많아도 빈 칸은 2시간 뒤 다시 붙음', () {
      final now = DateTime(2026, 12, 8, 9);
      var s = BoardRules.refresh(const BoardState(), now);
      expect(s.slots.length, 3);
      expect(s.slots.every((x) => !x.empty), isTrue);
      s = s.copyWith(
        doneToday: 12,
        slots: [ErrandSlot(readyAt: now.add(const Duration(hours: 2))), ...s.slots.skip(1)],
      );
      expect(BoardRules.refresh(s, now.add(const Duration(hours: 1))).slots.first.empty, isTrue);
      expect(BoardRules.refresh(s, now.add(const Duration(hours: 2))).slots.first.empty, isFalse);
      expect(BoardRules.refresh(s, now, extra: 2).slots.length, 5, reason: '게시판 ★2 · 상인');
    });

    test('상인은 조합 의뢰 칸 하나 더 · 오늘의 의뢰는 그대로 3개', () async {
      final m = await t98.awakened(main: 'merchant');
      expect(m.errandSlotCount, 4);
      expect(m.board.slots.length, 4);
      expect(QuestRules.forDay(m.player.today!).length, 3);
      final w = await t98.awakened();
      expect(w.errandSlotCount, 3);
    });
  });

  group('#561 지도 몬스터 재료 단계', () {
    Map<MaterialId, double> avg(int tier, {bool mod = false, int n = 20000}) {
      final r = math.Random(3);
      final sum = <MaterialId, double>{};
      for (var i = 0; i < n; i++) {
        LootRules.field(MonsterId.harpy, r, tier: tier, rareMod: mod).forEach((k, v) => sum[k] = (sum[k] ?? 0) + v / n);
      }
      return sum;
    }

    test('1단계 그대로 · 단계마다 기본 재료 · 귀한 재료 · 광석 · 빛나는 코어', () {
      final t1 = avg(1);
      final common = LootRules.dropsOf(MonsterId.harpy).common;
      expect(common.fold<double>(0, (t, m) => t + (t1[m] ?? 0)), closeTo(1, 1e-9));
      expect(t1[MaterialId.silverOre], isNull);
      final rare = LootRules.dropsOf(MonsterId.harpy).rare;
      expect(t1[rare]!, closeTo(0.10, 0.01));
      final t2 = avg(2), t3 = avg(3), t4 = avg(4), t5 = avg(5);
      double commons(Map<MaterialId, double> m) => common.fold<double>(0, (t, x) => t + (m[x] ?? 0));
      expect(commons(t2), closeTo(1.5, 0.05));
      expect(commons(t4), closeTo(2, 0.05));
      expect(commons(t5), closeTo(2.5, 0.05));
      expect(t2[rare]!, closeTo(0.12, 0.01));
      expect(t5[rare]!, closeTo(0.20, 0.01));
      expect((t3[MaterialId.silverOre] ?? 0), closeTo(0.15, 0.01));
      expect((t4[MaterialId.darkIronOre] ?? 0) + (t4[MaterialId.silverOre] ?? 0), closeTo(0.15, 0.01));
      expect((t5[MaterialId.mithrilOre] ?? 0), greaterThan(0.09));
      final glow = LootRules.glowCores.fold<double>(0, (t, g) => t + (t5[g] ?? 0));
      expect(glow, closeTo(0.03, 0.006));
      final m5 = avg(5, mod: true);
      expect(m5[rare]!, greaterThan(t5[rare]!), reason: '희귀 · 전설 수식어는 더');
    });

    test('처음(Lv.5까지)은 단계와 상관없이 1개 · 도감 단계 재료', () {
      final r = math.Random(1);
      for (var i = 0; i < 200; i++) {
        final out = LootRules.field(MonsterId.ashSlime, r, early: true, tier: 5);
        expect(out.values.fold<int>(0, (a, b) => a + b), lessThanOrEqualTo(2));
      }
      expect(LootRules.codexTierMats(MonsterId.ashSlime, 1), isEmpty);
      expect(LootRules.codexTierMats(MonsterId.ashSlime, 3), [MaterialId.silverOre]);
      expect(LootRules.codexTierMats(MonsterId.fireSlime, 5), contains(MaterialId.glowFireCore));
    });
  });

  group('#562 헤어진 뒤 정령 물약 = 펫 간식 (이름 · 그림)', () {
    test('한 곳에서', () {
      AlchemyRules.petSnackLook = false;
      expect(AlchemyRules.displayAsset(PotionId.spiritPotion), isNot(AlchemyRules.petSnackAsset));
      AlchemyRules.petSnackLook = true;
      expect(AlchemyRules.displayName(PotionId.spiritPotion), '펫 간식');
      expect(AlchemyRules.displayAsset(PotionId.spiritPotion), 'assets/images/item_pet_snack.webp');
      expect(AlchemyRules.displayName(PotionId.heal), AlchemyRules.info(PotionId.heal).name);
      AlchemyRules.petSnackLook = false;
    });
  });

  group('#563 40% 넘게 회복하는 물약은 연금술사만', () {
    test('목록', () {
      for (final id in [
        PotionId.heal3, PotionId.heal4, PotionId.heal5, PotionId.mana3, PotionId.mana4, PotionId.mana5,
        PotionId.healBig, PotionId.dawnLight,
      ]) {
        expect(AlchemyRules.alchemistOnly(id), isTrue, reason: id.name);
      }
      for (final id in [PotionId.heal, PotionId.mana, PotionId.healSmall, PotionId.manaSmall]) {
        expect(AlchemyRules.alchemistOnly(id), isFalse, reason: id.name);
      }
    });

    test('연금술사가 아니면 쪽지로 얻지 않음 · 아는 것은 흐리게', () async {
      final w = await t98.awakened();
      expect(w.canBrewKind(PotionId.heal3), isFalse);
      expect(w.knownRecipes, isNot(contains(PotionId.heal3)));
      expect(w.lockedRecipes.every(AlchemyRules.alchemistOnly), isTrue);
      expect(w.lockedRecipes, isNot(contains(PotionId.heal3)), reason: '알아내지 않은 것은 보이지 않음');
      final a = await t98.awakened(main: 'alchemist');
      expect(a.canBrewKind(PotionId.heal3), isTrue);
      expect(a.lockedRecipes, isEmpty);
      expect(a.alchemistOnlyCount, 0);
      expect(w.alchemistOnlyCount, greaterThan(0));
      // 연금술사였을 때 알아낸 치유의 물약 → 흐리게 남음
      final store = w.store as InMemoryRecordStore;
      final alc = Map<String, dynamic>.from((await store.loadJson('alchemy')) ?? {});
      alc['discovered'] = [...((alc['discovered'] as List?) ?? const []), PotionId.heal3.name];
      await store.saveJson('alchemy', alc);
      final w2 = (await b52.start(store)).$1;
      expect(w2.lockedRecipes, contains(PotionId.heal3));
      expect(w2.knownRecipes, isNot(contains(PotionId.heal3)));
    });
  });

  group('#564 얼굴 자리', () {
    test('그림 윗변은 늘 동그라미 밖', () {
      for (final look in HeroLook.values) {
        for (final s in [30.0, 40.0, 44.0, 88.0, 120.0]) {
          final at = PortraitFace.placeOf(look, s);
          expect(at.dy, lessThanOrEqualTo(-PortraitFace.topHidden * s * PortraitFace.zoom + 1e-9), reason: '$look $s');
          expect(at.dx, lessThanOrEqualTo(0));
          expect(at.dx + s * PortraitFace.zoom, greaterThanOrEqualTo(s - 1e-9));
          expect(at.dy + s * PortraitFace.zoom, greaterThanOrEqualTo(s - 1e-9));
        }
      }
    });
  });
}
