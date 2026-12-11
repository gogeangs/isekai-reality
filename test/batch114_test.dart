// 묶음 114 (1.0.6): #588 납품 의뢰 · #589 주점 요리 · #590 세공 · #591 펫 간식 · #594 분해 덤 ·
// #592/#593 대장간 첫 화면 · #596 잡화상 칸 · #598 펫 심부름 길
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Element;
import 'package:flutter_test/flutter_test.dart';
import 'package:isekai_reality/app_controller.dart';
import 'package:isekai_reality/core/models/armory.dart';
import 'package:isekai_reality/core/models/board_state.dart';
import 'package:isekai_reality/core/models/fetch_trip.dart';
import 'package:isekai_reality/core/models/pet_state.dart';
import 'package:isekai_reality/core/rules/rules.dart';
import 'package:isekai_reality/features/smithy/smithy_screen.dart';
import 'package:isekai_reality/theme/ornaments.dart';
import 'package:isekai_reality/theme/top_notice.dart';

import 'batch51_test.dart' as b51;
import 'support/village_seed.dart';

EquipItem _it(String uid, EquipBase b, EquipGrade g,
        {int enh = 0, Map<String, int> ex = const {}, Map<String, int> used = const {}, Element? el}) =>
    EquipItem(uid: uid, base: b, grade: g, enhance: enh, extras: ex, materialsUsed: used, element: el);

Future<AppController> _smith(List<EquipItem> items, {Map<EquipSlot, String> worn = const {}, Map<String, int> gains = const {}}) =>
    startVillage(30,
        more: {'armory': Armory(items: items, equipped: worn, nextId: 50).toJson()},
        gains: {'gold': 20000, ...gains});

void main() {
  group('#590 세공', () {
    test('흰색 · 추가 능력 없는 장비는 세공할 수 없고, 한 줄짜리는 잠글 수 없다', () {
      expect(RefineRules.canRefine(_it('a', EquipBase.dagger, EquipGrade.white)), isFalse);
      expect(RefineRules.canRefine(_it('a', EquipBase.dagger, EquipGrade.green, ex: {'atkP': 2})), isTrue);
      expect(RefineRules.canLock(_it('a', EquipBase.dagger, EquipGrade.green, ex: {'atkP': 2})), isFalse);
      expect(RefineRules.gold(EquipGrade.green), 400);
      expect(RefineRules.gold(EquipGrade.blue), 1000);
      expect(RefineRules.gold(EquipGrade.purple), 2400);
      expect(RefineRules.gold(EquipGrade.orange), 6000);
      expect(RefineRules.starIron(EquipGrade.orange), 1);
      expect(RefineRules.starIron(EquipGrade.purple), 0);
    });

    test('다시 굴려도 줄 수 · 희귀 줄 수는 그대로, 잠근 줄은 그대로', () {
      final it = _it('b', EquipBase.armor, EquipGrade.purple, ex: {'defP': 3, 'hpP': 4, 'rShield': 1});
      for (var s = 0; s < 60; s++) {
        final r = RefineRules.reroll(it, math.Random(s), lock: 'hpP', fallbackAct: 1);
        expect(r.length, 3);
        expect(r.keys.where(ExtraRules.isRare).length, 1);
        expect(r['hpP'], 4);
        for (final e in r.entries) {
          if (e.key == 'hpP') continue;
          final (lo, hi) = ExtraRules.rangeOf(e.key, 1, EquipGrade.purple);
          expect(e.value, inInclusiveRange(lo, hi));
        }
      }
    });

    test('세공: 보석 2 · 금화 · 잠그면 금 광석 1 · 줄이 바뀜', () async {
      final c = await _smith([
        _it('w', EquipBase.hornDagger, EquipGrade.blue, ex: {'atkP': 4, 'critP': 2}),
      ], gains: {'gemFire': 1, 'gemWater': 2, 'goldOre': 1});
      final it = c.armory.byUid('w')!;
      expect(c.canRefine(it, gems: {MaterialId.gemFire: 1}), RefineCheck.gems);
      expect(c.canRefine(it, gems: {MaterialId.gemFire: 1, MaterialId.gemWater: 1}, lock: 'critP'), RefineCheck.ok);
      final gold0 = c.player.gold;
      final next = await c.refine('w', gems: {MaterialId.gemFire: 1, MaterialId.gemWater: 1}, lock: 'critP');
      expect(next, isNotNull);
      expect(next!.extras.length, 2);
      expect(next.extras['critP'], 2);
      expect(c.player.gold, gold0 - 1000);
      expect(c.player.materialExact(MaterialId.gemFire), 0);
      expect(c.player.materialExact(MaterialId.gemWater), 1);
      expect(c.player.materialExact(MaterialId.goldOre), 0);
      // 금 광석이 없으면 잠글 수 없음
      expect(c.canRefine(c.armory.byUid('w')!, gems: {MaterialId.gemWater: 1, MaterialId.gemFire: 1}, lock: 'critP'),
          isNot(RefineCheck.ok));
    });
  });

  group('#594 분해 덤', () {
    test('등급마다 확률 · 보스 재료는 덤 후보가 아님 · 기록이 없으면 마석 2 또는 몬스터 재료', () {
      expect(SalvageRules.chance(EquipGrade.white), 0.10);
      expect(SalvageRules.chance(EquipGrade.orange), 0.30);
      final boss = _it('x', EquipBase.dagger, EquipGrade.white, used: {'bossShard': 4});
      final noRec = _it('y', EquipBase.dagger, EquipGrade.white);
      final mon = _it('z', EquipBase.monGoblinDagger, EquipGrade.white);
      var hits = 0;
      for (var s = 0; s < 400; s++) {
        final b = SalvageRules.roll(boss, math.Random(s));
        if (b != null) {
          hits++;
          expect(b.material, isNull);
          expect(b.manaStones, 1);
        }
        final n = SalvageRules.roll(noRec, math.Random(s));
        if (n != null) expect(n.manaStones, 2);
        final m = SalvageRules.roll(mon, math.Random(s));
        if (m != null) expect(LootRules.dropsOf(MonsterId.goblinRaider).common, contains(m.material));
      }
      expect(hits, inInclusiveRange(20, 70));
    });

    test('파랑 이상은 절반 보석 (속성이 있으면 그 속성 보석)', () {
      final it = _it('a', EquipBase.dagger, EquipGrade.orange, used: {'ironShard': 3}, el: Element.fire);
      final seen = <MaterialId?>{};
      for (var s = 0; s < 400; s++) {
        seen.add(SalvageRules.roll(it, math.Random(s))?.material);
      }
      expect(seen, containsAll([MaterialId.gemFire, MaterialId.ironShard]));
      expect(seen.where((m) => m != null && m.name.startsWith('gem') && m != MaterialId.gemFire), isEmpty);
    });

    test('여러 개를 한꺼번에 분해 · 입은 장비에서 멈춤', () async {
      final c = await _smith([
        _it('a', EquipBase.dagger, EquipGrade.white, used: {'ironShard': 4}),
        _it('b', EquipBase.gloves, EquipGrade.white, used: {'ratHide': 2}),
        _it('w', EquipBase.staff, EquipGrade.white),
        _it('c', EquipBase.boots, EquipGrade.white),
      ], worn: {EquipSlot.weapon: 'w'});
      final r = await c.salvageMany(['a', 'b', 'w', 'c']);
      expect(r.count, 2);
      expect(r.materials[MaterialId.ironShard], 2);
      expect(r.materials[MaterialId.ratHide], 1);
      expect(r.manaStones, 2);
      expect(c.armory.byUid('a'), isNull);
      expect(c.armory.byUid('w'), isNotNull);
      expect(c.armory.byUid('c'), isNotNull);
    });
  });

  group('#588 납품 의뢰', () {
    test('재료 후보: 그 단계 재료 · 나오지 않는 것은 빠짐', () {
      final p = DeliverRules.pool(level: 30, openKinds: HarvestKind.values.toSet(), oreAct: 2);
      final all = [...p.common, ...p.rare];
      expect(all, containsAll([MaterialId.poisonMushroom, MaterialId.batWing, MaterialId.wardenShard, MaterialId.silverOre]));
      for (final m in all) {
        expect(DeliverRules.excluded(m), isFalse);
        expect(Materials.info(m).processed, isFalse);
      }
      expect(all, isNot(contains(MaterialId.mithrilOre)));
      expect(all, isNot(contains(MaterialId.stardust)));
      expect(p.rare.every((m) => Materials.info(m).rare), isTrue);
      final low = DeliverRules.pool(level: 3, openKinds: const {}, oreAct: 1);
      expect([...low.common, ...low.rare], isNot(contains(MaterialId.shadeMushroom)));
    });

    test('목표 수: 흔한 재료 5 × 난도 · 귀한 재료 1 → Lv.50 부터 2', () {
      expect(DeliverRules.target(MaterialId.ratHide, 10), 5);
      expect(DeliverRules.target(MaterialId.ratHide, 30), 7);
      expect(DeliverRules.target(MaterialId.ratHide, 50), 9);
      expect(DeliverRules.target(MaterialId.ratHide, 70), 10);
      expect(DeliverRules.target(MaterialId.batFang, 49), 1);
      expect(DeliverRules.target(MaterialId.batFang, 50), 2);
      final t = BoardRules.template('deliver:ratHide', level: 30)!;
      expect(t.title, '쥐 가죽 7개 건네기');
      expect(DeliverRules.bonusGold(MaterialId.ratHide, 7), (BagRules.materialPrice(MaterialId.ratHide) * 7 * 1.5).round());
    });

    test('조합 의뢰 칸에 다른 종류와 같은 몫 · 한 번에 하나', () {
      final p = DeliverRules.pool(level: 30, openKinds: HarvestKind.values.toSet(), oreAct: 2);
      var n = 0;
      for (var d = 1; d <= 28; d++) {
        final s = BoardRules.refresh(const BoardState(), DateTime(2026, 12, d, 10), deliver: p);
        final k = s.slots.where((x) => DeliverRules.isDeliver(x.templateId)).length;
        expect(k, lessThanOrEqualTo(1));
        n += k;
      }
      expect(n, greaterThan(0));
    });

    test('건네기: 모자라면 못 받고, 넉넉하면 재료가 빠지고 금화를 더 받음', () async {
      const id = 'deliver:ratHide';
      final c2 = await startVillage(30, gains: {'ratHide': 3}, more: {
        'board': BoardState(day: '2026-11-16', slots: [const ErrandSlot(templateId: id)]).toJson(),
      });
      await c2.acceptErrand(0);
      expect(await c2.claimErrand(0), isFalse);
      await c2.gainRawForTest({'ratHide': 10});
      final gold0 = c2.player.gold;
      expect(c2.errandProgress(0), 7);
      expect(await c2.claimErrand(0), isTrue);
      expect(c2.player.materialExact(MaterialId.ratHide), 6);
      expect(c2.player.gold - gold0, greaterThanOrEqualTo(DeliverRules.bonusGold(MaterialId.ratHide, 7)));
    });
  });

  group('#589 주점 요리', () {
    test('재료로 요리 · 하루 한 끼와 합쳐 하나 · 사냥꾼 스튜는 최대 HP 조금 더', () async {
      final c = await b51.start(b51.account(seen: ['meet'], mats: {'boarMeat': 2, 'rabbitMeat': 2, 'springPetal': 1, 'autumnPetal': 2}));
      final hp0 = c.maxHp;
      expect(c.canCook(Meal.hunterStew), isTrue);
      expect(c.canCook(Meal.petalTea), isTrue);
      expect(c.dishCost(Meal.petalTea).values.fold<int>(0, (a, b) => a + b), 3);
      expect(await c.cookMeal(Meal.hunterStew), isTrue);
      expect(c.player.materialExact(MaterialId.boarMeat), 0);
      expect(c.maxHp, (hp0 * 1.05).round());
      expect(await c.cookMeal(Meal.petalTea), isFalse);
      expect(await c.eatMeal(Meal.skewer), isFalse);
    });

    test('사 먹은 날에는 요리도 못 함 · 재료가 모자라면 못 함', () async {
      final c = await b51.start(b51.account(seen: ['meet'], mats: {'shadeMushroom': 2}));
      expect(c.canCook(Meal.mushroomGrill), isFalse);
      expect(await c.eatMeal(Meal.stew), isTrue);
      expect(c.canCook(Meal.hunterStew), isFalse);
    });
  });

  group('#591 펫 간식', () {
    test('정령과 헤어진 뒤 레시피를 앎 · 누구나 · 쪽지 없이', () async {
      final c = await b51.start(b51.account());
      expect(c.knownRecipes, containsAll([PotionId.meatSnack, PotionId.hornGum]));
      expect(AlchemyRules.alchemistOnly(PotionId.meatSnack), isFalse);
      expect(AlchemyRules.info(PotionId.meatSnack).yields, 2);
      expect(AlchemyRules.info(PotionId.hornGum).minutes, 20);
      expect(AlchemyRules.meatSnackExp(PotionQuality.best), 45);
    });

    test('고기 간식은 경험치 · 친밀도, 뿔 껌은 지친 펫만 바로 회복', () async {
      final store = b51.account();
      final pets = PetState.fromJson({
        ...((await store.loadJson('pets'))!),
        'tired': {'p1': DateTime(2026, 11, 16, 12).toIso8601String()},
      });
      await store.saveJson('pets', pets.toJson());
      await store.saveJson('alchemy', {
        'potions': {'meatSnack': 1, 'hornGum': 2},
      });
      final c = await b51.start(store);
      expect(c.treatCount(PotionId.hornGum), 2);
      expect(c.petTired('p1'), isTrue);
      final bond0 = c.pets.byUid('p1')!.bond;
      expect(await c.feedCraftedSnack('p1', 'hornGum'), isTrue);
      expect(c.petTired('p1'), isFalse);
      expect(await c.feedCraftedSnack('p1', 'hornGum'), isFalse);
      final exp0 = c.pets.byUid('p1')!.exp;
      expect(await c.feedCraftedSnack('p1', 'meatSnack'), isTrue);
      expect(c.pets.byUid('p1')!.exp, greaterThan(exp0));
      expect(c.pets.byUid('p1')!.bond, greaterThan(bond0));
    });
  });

  group('#598 펫 심부름 길', () {
    test('떠난 자리 · 길 · 나는 펫 저장 · 앞 절반은 물건 쪽', () {
      final t = FetchTrip(
        spotId: 'a3mat-1',
        petUid: 'p1',
        petName: '부엉',
        lat: 37.33,
        lng: 126.84,
        startedAt: DateTime(2026, 12, 11, 10),
        returnAt: DateTime(2026, 12, 11, 10, 20),
        fromLat: 37.32,
        fromLng: 126.83,
        route: const [(37.32, 126.83), (37.325, 126.835), (37.33, 126.84)],
        distanceM: 1400,
      );
      final back = FetchTrip.fromJson(t.toJson())!;
      expect(back.route.length, 3);
      expect(back.fromLat, 37.32);
      expect(back.arriveAt, DateTime(2026, 12, 11, 10, 10));
      final p = back.asPath();
      expect(p.goingAt(DateTime(2026, 12, 11, 10, 5)), isTrue);
      expect(p.goingAt(DateTime(2026, 12, 11, 10, 15)), isFalse);
      expect(p.positionAt(DateTime(2026, 12, 11, 10, 10)).$1, closeTo(37.33, 1e-6));
      // 떠난 자리가 없는 옛 기록 → 지금 내 자리
      final old = FetchTrip.fromJson({...t.toJson()..remove('fromLat')..remove('fromLng')})!;
      expect(old.asPath(nowLat: 37.1, nowLng: 126.1).fromLat, 37.1);
    });

    test('펫 종류마다 고유한 점선 색 · 그림', () {
      expect(PetRules.trailColor(PetSpecies.drake), 0xFFFF9A4D);
      expect(PetRules.trailColor(null), 0xFFF5D06A);
      expect(PetRules.trailDot(PetSpecies.owl), 'assets/images/map_dot_owl.webp');
      expect({for (final s in PetSpecies.values) PetRules.trailColor(s)}.length, PetSpecies.values.length);
    });
  });

  group('#593 대장간 첫 화면', () {
    testWidgets('iPhone SE 에서도 여섯 칸 · 분해 칸이 스크롤 없이 · 칸 크기', (tester) async {
      tester.view.physicalSize = const Size(750, 1334);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final c = await _smith([_it('h', EquipBase.cap, EquipGrade.white)], worn: {EquipSlot.head: 'h'});
      await tester.pumpWidget(MaterialApp(
          builder: (context, child) => TopNoticeHost(child: child!), home: SmithyScreen(controller: c)));
      await tester.pump(const Duration(milliseconds: 300));
      for (final fn in SmithyFn.values) {
        final r = tester.getRect(find.byKey(Key('smithyCell_${fn.name}')));
        expect(r.bottom, lessThanOrEqualTo(667));
        if (fn != SmithyFn.salvage) expect(r.height, greaterThanOrEqualTo(100));
      }
      expect(tester.getRect(find.byKey(const Key('smithyCell_salvage'))).height, greaterThanOrEqualTo(56));
      await tester.tap(find.byKey(const Key('smithyCell_craft')));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('smithyFn_craft')), findsOneWidget);
      expect(find.byKey(const Key('tierChips')), findsNothing);
      // 칩 줄과 첫 카드 사이는 카드끼리보다 넓게
      final chips = tester.getRect(find.byKey(const Key('slotChips')));
      // 첫 칸 (첫 채집 도구 · 첫 무기 · 장비 카드 가운데 맨 위)
      final first = tester.getRect(find.byType(OrnatePanel).first);
      expect(first.top - chips.bottom, greaterThanOrEqualTo(18));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('제작 목록: 만들 수 있는 장비가 위 · 「만들 수 있어요」 표지 없음', (tester) async {
      final c = await _smith(const [], gains: {'ironShard': 6, 'ratHide': 2, 'manaStone': 0});
      await tester.pumpWidget(MaterialApp(
          builder: (context, child) => TopNoticeHost(child: child!),
          home: SmithyFnScreen(controller: c, fn: SmithyFn.craft)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('만들 수 있어요'), findsNothing);
      expect(find.text('제작'), findsWidgets);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('분해: 고르면 아래 칸 「N개 분해」 · 「흰색 모두」는 강화 · 이름 있는 장비를 빼고 고름', (tester) async {
      final c = await _smith([
        _it('a', EquipBase.dagger, EquipGrade.white, used: {'ironShard': 4}),
        _it('b', EquipBase.gloves, EquipGrade.white, enh: 1),
        _it('m', EquipBase.monGoblinDagger, EquipGrade.white),
        _it('g', EquipBase.boots, EquipGrade.green, ex: {'walkP': 4}),
      ]);
      await tester.pumpWidget(MaterialApp(
          builder: (context, child) => TopNoticeHost(child: child!),
          home: SmithyFnScreen(controller: c, fn: SmithyFn.salvage)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('salvageSheet')), findsNothing);
      await tester.tap(find.byKey(const Key('salvageAllWhite')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('1개 분해'), findsOneWidget);
      await tester.tap(find.byKey(const Key('salvageCard_g')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('2개 분해'), findsOneWidget);
      await tester.tap(find.byKey(const Key('salvageGo')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('salvageConfirm')), findsOneWidget);
      await tester.tap(find.byKey(const Key('salvageYes')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const Key('salvageResult')), findsOneWidget);
      expect(find.text('2개를 분해했어요'), findsOneWidget);
      expect(c.armory.byUid('a'), isNull);
      expect(c.armory.byUid('b'), isNotNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });
  });
}
